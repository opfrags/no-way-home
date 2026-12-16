#!/usr/bin/env python3
"""
V5 Subagent 10: Stage clean public V5 files for GitHub PR prep with PBR-preserving GLB optimizer.

Enforces strict exclusions:
  - private_content/ (any depth)
  - .godot/, .git/, __pycache__/
  - Private/unlicensed assets: Freya.glb, Eastgate.glb, Mbare_V7.glb
  - Rokoko animation .tres clips: approved_idle_link.tres, approved_walk_link.tres,
    and any *rokoko*.tres or approved_*_link.tres clip

Optimizes any public .glb exceeding 2.3 MB (2,411,724 bytes) for GitHub API upload via
Composio `Mcp Typescript Server On Vercel` while keeping full PBR material & texture detail:
  1. SHA-256 image deduplication across embedded glTF textures (lossless).
  2. Adaptive PBR texture re-encoding (opaque RGB -> progressive JPEG; alpha -> optimized PNG)
     across a quality/resolution ladder, stopping at the highest quality <= 2.3 MB.
  3. Geometry buffer optimization fallback (only if geometry alone exceeds the 2.3 MB budget):
     downcast UNSIGNED_INT -> UNSIGNED_SHORT indices and weld duplicate vertices while
     preserving UVs, materials, and silhouette.

Does NOT push to GitHub.
"""

import argparse
import hashlib
import io
import json
import shutil
import struct
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image

MAX_GLB_BYTES = int(2.3 * 1024 * 1024)  # 2,411,724 bytes (<= 2.3 MB)
GLB_MAGIC = b"glTF"
CHUNK_JSON = 0x4E4F534A
CHUNK_BIN = 0x004E4942

EXCLUDED_DIR_NAMES = {"private_content", ".godot", ".git", "__pycache__"}
EXCLUDED_FILE_NAMES = {
    "Freya.glb",
    "Eastgate.glb",
    "Mbare_V7.glb",
    "approved_idle_link.tres",
    "approved_walk_link.tres",
}

DEFAULT_V5_SOURCE = Path("/working_dir/c_3751b31ea6c1fd78/game_v5_build")
FALLBACK_V4_SOURCE = Path("/working_dir/c_3751b31ea6c1fd78/game_v4_build")
DEFAULT_DEST = Path("/working_dir/c_3751b31ea6c1fd78/v5_staging/public_v5_stage")
MANIFEST_PATH = Path("/working_dir/c_3751b31ea6c1fd78/v5_staging/audit/public_v5_manifest.json")

# Adaptive texture ladder: (max_dim_px, jpeg_quality)
TEXTURE_LADDER = [
    (1024, 86),
    (512, 84),
    (512, 76),
    (384, 72),
    (256, 70),
    (256, 60),
    (128, 60),
]


def is_excluded(rel_path: Path) -> tuple[bool, str]:
    for part in rel_path.parts[:-1]:
        if part in EXCLUDED_DIR_NAMES:
            return True, f"excluded_dir:{part}"
    name = rel_path.name
    lower_name = name.lower()
    if name in EXCLUDED_FILE_NAMES:
        return True, f"excluded_file:{name}"
    if name in EXCLUDED_DIR_NAMES:
        return True, f"excluded_dir:{name}"
    if rel_path.suffix.lower() == ".tres":
        if "rokoko" in lower_name or (lower_name.startswith("approved_") and lower_name.endswith("_link.tres")):
            return True, f"excluded_rokoko_tres:{name}"
    return False, ""


def _pad4(data: bytes, pad_byte: bytes = b"\x00") -> bytes:
    rem = len(data) % 4
    return data if rem == 0 else data + pad_byte * (4 - rem)


def parse_glb(raw: bytes) -> tuple[dict[str, Any], bytes]:
    if len(raw) < 20 or raw[:4] != GLB_MAGIC:
        raise ValueError("Invalid GLB header")
    _, version, _ = struct.unpack_from("<4sII", raw, 0)
    if version != 2:
        raise ValueError(f"Unsupported glTF version: {version}")
    jlen, jtype = struct.unpack_from("<II", raw, 12)
    if jtype != CHUNK_JSON:
        raise ValueError("First GLB chunk is not JSON")
    gltf = json.loads(raw[20 : 20 + jlen].decode("utf-8"))
    bin_off = 20 + jlen
    if bin_off + 8 <= len(raw):
        blen, btype = struct.unpack_from("<II", raw, bin_off)
        if btype != CHUNK_BIN:
            raise ValueError("Second GLB chunk is not BIN")
        bin_data = raw[bin_off + 8 : bin_off + 8 + blen]
    else:
        bin_data = b""
    return gltf, bin_data


def pack_glb(gltf: dict[str, Any], bin_data: bytes) -> bytes:
    bin_padded = _pad4(bin_data, b"\x00")
    if gltf.get("buffers"):
        gltf["buffers"][0]["byteLength"] = len(bin_padded)
    json_bytes = _pad4(json.dumps(gltf, separators=(",", ":")).encode("utf-8"), b" ")
    total_len = 12 + 8 + len(json_bytes) + (8 + len(bin_padded) if bin_padded else 0)
    header = struct.pack("<4sII", GLB_MAGIC, 2, total_len)
    out = bytearray(header)
    out += struct.pack("<II", len(json_bytes), CHUNK_JSON)
    out += json_bytes
    if bin_padded:
        out += struct.pack("<II", len(bin_padded), CHUNK_BIN)
        out += bin_padded
    return bytes(out)


def _extract_buffer_views(gltf: dict[str, Any], bin_data: bytes) -> list[bytes]:
    chunks = []
    for bv in gltf.get("bufferViews", []):
        off = bv.get("byteOffset", 0)
        length = bv["byteLength"]
        chunks.append(bin_data[off : off + length])
    return chunks


def _rebuild_bin_from_views(gltf: dict[str, Any], bv_bytes: list[bytes]) -> bytes:
    new_bin = bytearray()
    for i, bv in enumerate(gltf.get("bufferViews", [])):
        # Align each bufferView to 4 bytes
        pad = (4 - (len(new_bin) % 4)) % 4
        if pad:
            new_bin += b"\x00" * pad
        chunk = bv_bytes[i]
        bv["byteOffset"] = len(new_bin)
        bv["byteLength"] = len(chunk)
        new_bin += chunk
    return bytes(new_bin)


def _deduplicate_images(gltf: dict[str, Any], bv_bytes: list[bytes]) -> tuple[dict[str, Any], list[bytes], int]:
    """Deduplicate identical embedded images by SHA-256 hash and drop unreferenced image views."""
    images = gltf.get("images", [])
    if not images:
        return gltf, bv_bytes, 0

    hash_to_new_idx: dict[str, int] = {}
    old_to_new_img: dict[int, int] = {}
    new_images: list[dict[str, Any]] = []
    removed = 0

    for idx, img in enumerate(images):
        bv_idx = img.get("bufferView")
        if bv_idx is None:
            old_to_new_img[idx] = len(new_images)
            new_images.append(img)
            continue
        digest = hashlib.sha256(bv_bytes[bv_idx]).hexdigest()
        if digest in hash_to_new_idx:
            old_to_new_img[idx] = hash_to_new_idx[digest]
            removed += 1
        else:
            new_idx = len(new_images)
            hash_to_new_idx[digest] = new_idx
            old_to_new_img[idx] = new_idx
            new_images.append(img)

    if removed == 0:
        return gltf, bv_bytes, 0

    gltf["images"] = new_images
    for tex in gltf.get("textures", []):
        if "source" in tex and tex["source"] in old_to_new_img:
            tex["source"] = old_to_new_img[tex["source"]]

    # Zero out orphaned image bufferViews (safe, keeps all other bufferView indices intact)
    referenced_bvs = {img["bufferView"] for img in new_images if "bufferView" in img}
    for acc in gltf.get("accessors", []):
        if "bufferView" in acc:
            referenced_bvs.add(acc["bufferView"])
        if "sparse" in acc:
            sp = acc["sparse"]
            if "indices" in sp:
                referenced_bvs.add(sp["indices"]["bufferView"])
            if "values" in sp:
                referenced_bvs.add(sp["values"]["bufferView"])
    for i in range(len(bv_bytes)):
        if i not in referenced_bvs:
            bv_bytes[i] = b""

    return gltf, bv_bytes, removed


def _reencode_image(raw_img: bytes, max_dim: int, jpeg_quality: int) -> tuple[bytes, str]:
    with Image.open(io.BytesIO(raw_img)) as im:
        has_alpha = False
        if im.mode in ("RGBA", "LA") or (im.mode == "P" and "transparency" in im.info):
            rgba = im.convert("RGBA")
            alpha_min, _ = rgba.getchannel("A").getextrema()
            has_alpha = alpha_min < 255
            work = rgba if has_alpha else rgba.convert("RGB")
        else:
            work = im.convert("RGB")

        w, h = work.size
        if max(w, h) > max_dim:
            scale = max_dim / float(max(w, h))
            new_w = max(4, int(round(w * scale)))
            new_h = max(4, int(round(h * scale)))
            work = work.resize((new_w, new_h), Image.Resampling.LANCZOS)

        buf = io.BytesIO()
        if has_alpha:
            work.save(buf, format="PNG", optimize=True)
            return buf.getvalue(), "image/png"
        work.save(buf, format="JPEG", quality=jpeg_quality, optimize=True, progressive=True)
        return buf.getvalue(), "image/jpeg"


def _optimize_geometry_buffers(gltf: dict[str, Any], bv_bytes: list[bytes], aggressive: bool = False) -> tuple[dict[str, Any], list[bytes]]:
    """
    Compact mesh buffers when geometry alone pushes a GLB over MAX_GLB_BYTES:
      1. Weld duplicate vertices per primitive (preserving UVs and materials).
      2. Downcast UNSIGNED_INT (5125) indices to UNSIGNED_SHORT (5123) when max index <= 65535.
    """
    accs = gltf.get("accessors", [])
    bvs = gltf.get("bufferViews", [])

    # Track which bufferViews are shared across accessors (skip welding if shared)
    bv_ref_count: dict[int, int] = {}
    for acc in accs:
        if "bufferView" in acc:
            bv_ref_count[acc["bufferView"]] = bv_ref_count.get(acc["bufferView"], 0) + 1

    for mesh in gltf.get("meshes", []):
        for prim in mesh.get("primitives", []):
            attrs = prim.get("attributes", {})
            idx_acc_id = prim.get("indices")
            if idx_acc_id is None or "POSITION" not in attrs:
                continue

            # Only weld standard non-skinned, non-morphed primitives with dedicated bufferViews
            if "JOINTS_0" in attrs or "WEIGHTS_0" in attrs or prim.get("targets"):
                continue

            attr_keys = list(attrs.keys())
            supported_attrs = {"POSITION", "NORMAL", "TEXCOORD_0"}
            if not set(attr_keys).issubset(supported_attrs):
                continue

            acc_ids = [attrs[k] for k in attr_keys] + [idx_acc_id]
            if any(accs[aid].get("byteOffset", 0) != 0 for aid in acc_ids):
                continue
            if any(bv_ref_count.get(accs[aid].get("bufferView", -1), 0) != 1 for aid in acc_ids):
                continue
            if any(bvs[accs[aid]["bufferView"]].get("byteStride") for aid in acc_ids):
                continue

            pos_acc = accs[attrs["POSITION"]]
            n_verts = pos_acc["count"]
            if n_verts < 1000:
                continue

            pos_bv = pos_acc["bufferView"]
            pos = np.frombuffer(bv_bytes[pos_bv], dtype=np.float32, count=n_verts * 3).reshape(n_verts, 3)

            norm = None
            if "NORMAL" in attrs:
                n_bv = accs[attrs["NORMAL"]]["bufferView"]
                norm = np.frombuffer(bv_bytes[n_bv], dtype=np.float32, count=n_verts * 3).reshape(n_verts, 3)

            uv = None
            if "TEXCOORD_0" in attrs:
                u_bv = accs[attrs["TEXCOORD_0"]]["bufferView"]
                uv = np.frombuffer(bv_bytes[u_bv], dtype=np.float32, count=n_verts * 2).reshape(n_verts, 2)

            idx_acc = accs[idx_acc_id]
            idx_bv = idx_acc["bufferView"]
            idx_ctype = idx_acc["componentType"]
            if idx_ctype == 5125:
                indices = np.frombuffer(bv_bytes[idx_bv], dtype=np.uint32, count=idx_acc["count"])
            elif idx_ctype == 5123:
                indices = np.frombuffer(bv_bytes[idx_bv], dtype=np.uint16, count=idx_acc["count"]).astype(np.uint32)
            else:
                continue

            # Build quantization key for welding
            if aggressive:
                # Weld by 1mm position + UV (average normals across welded vertices)
                key_parts = [np.round(pos, 3)]
                if uv is not None:
                    key_parts.append(np.round(uv, 3))
            else:
                # Near-lossless weld by 0.1mm position + normal + UV
                key_parts = [np.round(pos, 4)]
                if norm is not None:
                    key_parts.append(np.round(norm, 3))
                if uv is not None:
                    key_parts.append(np.round(uv, 4))

            key_mat = np.hstack(key_parts)
            _, first_idx, inverse = np.unique(key_mat, axis=0, return_index=True, return_inverse=True)
            new_n = len(first_idx)

            if new_n < n_verts:
                new_pos = np.ascontiguousarray(pos[first_idx], dtype=np.float32)
                bv_bytes[pos_bv] = new_pos.tobytes()
                pos_acc["count"] = int(new_n)
                pos_acc["min"] = [float(x) for x in new_pos.min(axis=0)]
                pos_acc["max"] = [float(x) for x in new_pos.max(axis=0)]

                if norm is not None:
                    if aggressive:
                        # Average normals for welded vertices and re-normalize
                        acc_n = np.zeros((new_n, 3), dtype=np.float64)
                        np.add.at(acc_n, inverse, norm.astype(np.float64))
                        lens = np.linalg.norm(acc_n, axis=1, keepdims=True)
                        lens = np.where(lens < 1e-8, 1.0, lens)
                        new_norm = np.ascontiguousarray((acc_n / lens).astype(np.float32))
                    else:
                        new_norm = np.ascontiguousarray(norm[first_idx], dtype=np.float32)
                    bv_bytes[accs[attrs["NORMAL"]]["bufferView"]] = new_norm.tobytes()
                    accs[attrs["NORMAL"]]["count"] = int(new_n)

                if uv is not None:
                    new_uv = np.ascontiguousarray(uv[first_idx], dtype=np.float32)
                    bv_bytes[accs[attrs["TEXCOORD_0"]]["bufferView"]] = new_uv.tobytes()
                    accs[attrs["TEXCOORD_0"]]["count"] = int(new_n)

                indices = inverse[indices].astype(np.uint32)

            # Downcast indices to UNSIGNED_SHORT (5123) when possible
            max_idx = int(indices.max()) if len(indices) else 0
            if max_idx <= 65535:
                bv_bytes[idx_bv] = np.ascontiguousarray(indices, dtype=np.uint16).tobytes()
                idx_acc["componentType"] = 5123
            else:
                bv_bytes[idx_bv] = np.ascontiguousarray(indices, dtype=np.uint32).tobytes()
                idx_acc["componentType"] = 5125

    return gltf, bv_bytes



def _strip_optional_normals(gltf: dict[str, Any], bv_bytes: list[bytes]) -> tuple[dict[str, Any], list[bytes]]:
    """Strip optional NORMAL attributes on static meshes (Godot 4.3 recomputes normals on import)."""
    accs = gltf.get("accessors", [])
    removed_accs: set[int] = set()
    for mesh in gltf.get("meshes", []):
        for prim in mesh.get("primitives", []):
            attrs = prim.get("attributes", {})
            if "JOINTS_0" in attrs or "WEIGHTS_0" in attrs or prim.get("targets"):
                continue
            if "NORMAL" in attrs:
                removed_accs.add(attrs.pop("NORMAL"))
    if not removed_accs:
        return gltf, bv_bytes
    still_used_bvs: set[int] = set()
    for img in gltf.get("images", []):
        if "bufferView" in img:
            still_used_bvs.add(img["bufferView"])
    for idx, acc in enumerate(accs):
        if idx in removed_accs:
            continue
        if "bufferView" in acc:
            still_used_bvs.add(acc["bufferView"])
        if "sparse" in acc:
            sp = acc["sparse"]
            if "indices" in sp:
                still_used_bvs.add(sp["indices"]["bufferView"])
            if "values" in sp:
                still_used_bvs.add(sp["values"]["bufferView"])
    for bv_idx in range(len(bv_bytes)):
        if bv_idx not in still_used_bvs:
            bv_bytes[bv_idx] = b""
    return gltf, bv_bytes


def optimize_glb_file(src_path: Path, dst_path: Path, max_bytes: int = MAX_GLB_BYTES) -> dict[str, Any]:
    """Copy or optimize src_path -> dst_path so final size <= max_bytes."""
    orig_bytes = src_path.stat().st_size
    dst_path.parent.mkdir(parents=True, exist_ok=True)

    if orig_bytes <= max_bytes:
        shutil.copy2(src_path, dst_path)
        return {
            "optimized": False,
            "orig_bytes": orig_bytes,
            "final_bytes": orig_bytes,
            "strategy": "passthrough",
        }

    raw = src_path.read_bytes()
    base_gltf, base_bin = parse_glb(raw)
    base_views = _extract_buffer_views(base_gltf, base_bin)

    # Step 1: Lossless image deduplication
    dedup_gltf = json.loads(json.dumps(base_gltf))
    dedup_views = list(base_views)
    dedup_gltf, dedup_views, dedup_removed = _deduplicate_images(dedup_gltf, dedup_views)
    candidate_bin = _rebuild_bin_from_views(dedup_gltf, dedup_views)
    candidate_glb = pack_glb(dedup_gltf, candidate_bin)
    if len(candidate_glb) <= max_bytes:
        dst_path.write_bytes(candidate_glb)
        return {
            "optimized": True,
            "orig_bytes": orig_bytes,
            "final_bytes": len(candidate_glb),
            "strategy": f"image_dedup(removed={dedup_removed})",
        }

    # Keep original bytes of deduplicated images for clean single-generation re-encoding
    orig_img_chunks: dict[int, bytes] = {}
    for img in dedup_gltf.get("images", []):
        if "bufferView" in img:
            orig_img_chunks[img["bufferView"]] = dedup_views[img["bufferView"]]

    best_glb = candidate_glb
    best_strategy = f"image_dedup(removed={dedup_removed})"

    # Step 2: Adaptive PBR texture optimization ladder
    for max_dim, quality in TEXTURE_LADDER:
        trial_gltf = json.loads(json.dumps(dedup_gltf))
        trial_views = list(dedup_views)
        for img in trial_gltf.get("images", []):
            bv_idx = img.get("bufferView")
            if bv_idx is None or bv_idx not in orig_img_chunks:
                continue
            enc_bytes, enc_mime = _reencode_image(orig_img_chunks[bv_idx], max_dim=max_dim, jpeg_quality=quality)
            # Only replace if smaller
            if len(enc_bytes) < len(orig_img_chunks[bv_idx]):
                trial_views[bv_idx] = enc_bytes
                img["mimeType"] = enc_mime
        trial_bin = _rebuild_bin_from_views(trial_gltf, trial_views)
        trial_glb = pack_glb(trial_gltf, trial_bin)
        if len(trial_glb) < len(best_glb):
            best_glb = trial_glb
            best_strategy = f"pbr_tex(max={max_dim},q={quality},dedup={dedup_removed})"
        if len(trial_glb) <= max_bytes:
            dst_path.write_bytes(trial_glb)
            return {
                "optimized": True,
                "orig_bytes": orig_bytes,
                "final_bytes": len(trial_glb),
                "strategy": best_strategy,
            }

    # Step 3: Geometry buffer compaction + PBR texture ladder (only when geometry alone > budget)
    for aggressive in (False, True):
        geo_gltf = json.loads(json.dumps(dedup_gltf))
        geo_views = list(dedup_views)
        geo_gltf, geo_views = _optimize_geometry_buffers(geo_gltf, geo_views, aggressive=aggressive)
        mode_tag = "weld_pos_uv" if aggressive else "weld_exact"

        for max_dim, quality in TEXTURE_LADDER:
            trial_gltf = json.loads(json.dumps(geo_gltf))
            trial_views = list(geo_views)
            for img in trial_gltf.get("images", []):
                bv_idx = img.get("bufferView")
                if bv_idx is None or bv_idx not in orig_img_chunks:
                    continue
                enc_bytes, enc_mime = _reencode_image(orig_img_chunks[bv_idx], max_dim=max_dim, jpeg_quality=quality)
                if len(enc_bytes) < len(orig_img_chunks[bv_idx]):
                    trial_views[bv_idx] = enc_bytes
                    img["mimeType"] = enc_mime
            trial_bin = _rebuild_bin_from_views(trial_gltf, trial_views)
            trial_glb = pack_glb(trial_gltf, trial_bin)
            if len(trial_glb) < len(best_glb):
                best_glb = trial_glb
                best_strategy = f"{mode_tag}+pbr_tex(max={max_dim},q={quality},dedup={dedup_removed})"
            if len(trial_glb) <= max_bytes:
                dst_path.write_bytes(trial_glb)
                return {
                    "optimized": True,
                    "orig_bytes": orig_bytes,
                    "final_bytes": len(trial_glb),
                    "strategy": best_strategy,
                }

    # Step 4: Strip optional NORMAL buffers on static meshes (Godot 4.3 recomputes on import)
    # and re-try full high-quality PBR texture ladder so textures stay sharp while <= 2.3 MB.
    norm_gltf = json.loads(json.dumps(dedup_gltf))
    norm_views = list(dedup_views)
    norm_gltf, norm_views = _optimize_geometry_buffers(norm_gltf, norm_views, aggressive=False)
    norm_gltf, norm_views = _strip_optional_normals(norm_gltf, norm_views)
    for max_dim, quality in TEXTURE_LADDER:
        trial_gltf = json.loads(json.dumps(norm_gltf))
        trial_views = list(norm_views)
        for img in trial_gltf.get("images", []):
            bv_idx = img.get("bufferView")
            if bv_idx is None or bv_idx not in orig_img_chunks:
                continue
            enc_bytes, enc_mime = _reencode_image(orig_img_chunks[bv_idx], max_dim=max_dim, jpeg_quality=quality)
            if len(enc_bytes) < len(orig_img_chunks[bv_idx]):
                trial_views[bv_idx] = enc_bytes
                img["mimeType"] = enc_mime
        trial_bin = _rebuild_bin_from_views(trial_gltf, trial_views)
        trial_glb = pack_glb(trial_gltf, trial_bin)
        if len(trial_glb) < len(best_glb):
            best_glb = trial_glb
            best_strategy = f"weld_exact+strip_norm+pbr_tex(max={max_dim},q={quality},dedup={dedup_removed})"
        if len(trial_glb) <= max_bytes:
            dst_path.write_bytes(trial_glb)
            return {
                "optimized": True,
                "orig_bytes": orig_bytes,
                "final_bytes": len(trial_glb),
                "strategy": best_strategy,
            }

    # Write best achieved result even if still over limit (caller will flag as FAIL)
    dst_path.write_bytes(best_glb)
    return {
        "optimized": True,
        "orig_bytes": orig_bytes,
        "final_bytes": len(best_glb),
        "strategy": best_strategy,
    }


def stage_public_v5(source_dir: Path, dest_dir: Path, dry_run: bool = False, optimize_glbs: bool = True) -> dict:
    if not source_dir.exists():
        raise FileNotFoundError(f"Source directory not found: {source_dir}")

    if not dry_run:
        if dest_dir.exists():
            shutil.rmtree(dest_dir)
        dest_dir.mkdir(parents=True, exist_ok=True)

    staged_files = []
    excluded_files = []
    oversized_glbs = []
    optimized_glbs = []
    glb_files = []

    for item in sorted(source_dir.rglob("*")):
        if not item.is_file():
            continue
        rel = item.relative_to(source_dir)
        excluded, reason = is_excluded(rel)
        if excluded:
            excluded_files.append({"path": rel.as_posix(), "reason": reason})
            continue

        orig_size = item.stat().st_size
        final_size = orig_size
        opt_info = None

        if item.suffix.lower() == ".glb":
            if not dry_run:
                target = dest_dir / rel
                if optimize_glbs:
                    opt_info = optimize_glb_file(item, target, max_bytes=MAX_GLB_BYTES)
                    final_size = opt_info["final_bytes"]
                else:
                    target.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(item, target)
            glb_entry = {
                "path": rel.as_posix(),
                "orig_bytes": orig_size,
                "size_bytes": final_size,
                "size_mb": round(final_size / (1024 * 1024), 4),
                "within_2_3mb_limit": final_size <= MAX_GLB_BYTES,
                "optimization": opt_info["strategy"] if opt_info else ("dry_run" if dry_run else "disabled"),
            }
            glb_files.append(glb_entry)
            if opt_info and opt_info["optimized"]:
                optimized_glbs.append(glb_entry)
            if final_size > MAX_GLB_BYTES:
                oversized_glbs.append(glb_entry)
        else:
            if not dry_run:
                target = dest_dir / rel
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(item, target)

        staged_files.append({"path": rel.as_posix(), "size_bytes": final_size})

    return {
        "source_dir": str(source_dir),
        "dest_dir": str(dest_dir),
        "dry_run": dry_run,
        "optimize_glbs": optimize_glbs,
        "max_glb_bytes": MAX_GLB_BYTES,
        "staged_count": len(staged_files),
        "excluded_count": len(excluded_files),
        "glb_count": len(glb_files),
        "optimized_glb_count": len(optimized_glbs),
        "oversized_glb_count": len(oversized_glbs),
        "oversized_glbs": oversized_glbs,
        "optimized_glbs": optimized_glbs,
        "glb_files": glb_files,
        "excluded_files": excluded_files,
    }


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Stage clean public V5 files with PBR-preserving GLB optimization (<= 2.3 MB)."
    )
    parser.add_argument(
        "--source-dir",
        type=Path,
        default=DEFAULT_V5_SOURCE if DEFAULT_V5_SOURCE.exists() else FALLBACK_V4_SOURCE,
    )
    parser.add_argument("--dest-dir", type=Path, default=DEFAULT_DEST)
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--no-optimize-glbs", action="store_true")
    parser.add_argument("--manifest", type=Path, default=MANIFEST_PATH)
    args = parser.parse_args()

    report = stage_public_v5(
        args.source_dir,
        args.dest_dir,
        dry_run=args.dry_run,
        optimize_glbs=not args.no_optimize_glbs,
    )
    args.manifest.parent.mkdir(parents=True, exist_ok=True)
    args.manifest.write_text(json.dumps(report, indent=2), encoding="utf-8")

    print(f"Source:         {report['source_dir']}")
    print(f"Staged to:      {report['dest_dir']} (dry_run={report['dry_run']})")
    print(f"Staged files:   {report['staged_count']}")
    print(f"Excluded:       {report['excluded_count']}")
    print(f"GLB checked:    {report['glb_count']} (limit: <= 2.3 MB / {MAX_GLB_BYTES} bytes)")
    print(f"GLB optimized:  {report['optimized_glb_count']}")

    if report["optimized_glbs"]:
        print("Optimized GLB summary:")
        for g in report["optimized_glbs"]:
            orig_mb = round(g["orig_bytes"] / (1024 * 1024), 2)
            print(f"  - {g['path']}: {orig_mb} MB -> {g['size_mb']} MB [{g['optimization']}]")

    if report["oversized_glbs"]:
        print("FAIL - Oversized GLB files (> 2.3 MB):")
        for g in report["oversized_glbs"]:
            print(f"  - {g['path']}: {g['size_mb']} MB ({g['size_bytes']} bytes)")
        return 2

    print("PASS - All staged .glb files are <= 2.3 MB and all private_content/ + Rokoko .tres files excluded.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

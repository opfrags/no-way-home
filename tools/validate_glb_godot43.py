#!/usr/bin/env python3
"""Godot 4.3 pure-core glTF 2.0 texture optimizer and strict compatibility validator.

Guarantees:
- ZERO glTF extensions (forbids KHR_mesh_quantization, KHR_texture_transform, etc.)
- Strictly FLOAT32 (5126) POSITION, NORMAL, TEXCOORD_0 vertex attributes
- UNSIGNED_SHORT (5123) or UNSIGNED_INT (5125) indices
- Valid 4-byte aligned bufferViews and decodable PIL albedo (JPEG) + normal/ORM (PNG) textures
- Preserves exact world-space geometry, dimensions, UVs, normal maps, and PBR materials
"""
import io
import json
import os
import struct
import sys
from PIL import Image


def parse_glb(path: str):
    raw = open(path, "rb").read()
    magic, version, _ = struct.unpack_from("<III", raw, 0)
    if magic != 0x46546C67 or version != 2:
        raise ValueError(f"Invalid GLB header in {path}")
    json_len, json_type = struct.unpack_from("<II", raw, 12)
    if json_type != 0x4E4F534A:
        raise ValueError(f"Missing JSON chunk in {path}")
    gltf = json.loads(raw[20 : 20 + json_len].decode("utf-8"))
    bin_off = 20 + json_len
    bin_len, bin_type = struct.unpack_from("<II", raw, bin_off)
    if bin_type != 0x004E4942:
        raise ValueError(f"Missing BIN chunk in {path}")
    bin_data = raw[bin_off + 8 : bin_off + 8 + bin_len]
    return gltf, bin_data, len(raw)


def validate_godot43_glb(path: str, max_bytes: int = 3_400_000) -> dict:
    gltf, bin_data, size_bytes = parse_glb(path)
    errors = []
    ext_req = gltf.get("extensionsRequired", [])
    ext_used = gltf.get("extensionsUsed", [])
    if ext_req:
        errors.append(f"Disallowed extensionsRequired: {ext_req}")
    if ext_used:
        errors.append(f"Disallowed extensionsUsed: {ext_used}")

    accessors = gltf.get("accessors", [])
    buffer_views = gltf.get("bufferViews", [])
    for idx, bv in enumerate(buffer_views):
        if bv.get("byteOffset", 0) % 4 != 0:
            errors.append(f"bufferView {idx} not 4-byte aligned")

    total_tris = 0
    pos_min = [1e9, 1e9, 1e9]
    pos_max = [-1e9, -1e9, -1e9]
    for mesh in gltf.get("meshes", []):
        for prim in mesh.get("primitives", []):
            attrs = prim.get("attributes", {})
            for attr_name in ("POSITION", "NORMAL", "TEXCOORD_0"):
                if attr_name in attrs:
                    acc = accessors[attrs[attr_name]]
                    if acc.get("componentType") != 5126:
                        errors.append(f"{attr_name} componentType={acc.get('componentType')} (must be 5126 FLOAT)")
                    if attr_name == "POSITION":
                        mn, mx = acc.get("min"), acc.get("max")
                        if not mn or not mx:
                            errors.append("POSITION accessor missing min/max")
                        else:
                            for i in range(3):
                                pos_min[i] = min(pos_min[i], mn[i])
                                pos_max[i] = max(pos_max[i], mx[i])
            if "indices" in prim:
                iacc = accessors[prim["indices"]]
                if iacc.get("componentType") not in (5123, 5125):
                    errors.append(f"Unsupported index componentType={iacc.get('componentType')}")
                total_tris += iacc.get("count", 0) // 3

    for i, img in enumerate(gltf.get("images", [])):
        bv = buffer_views[img["bufferView"]]
        chunk = bin_data[bv.get("byteOffset", 0) : bv.get("byteOffset", 0) + bv["byteLength"]]
        try:
            im = Image.open(io.BytesIO(chunk))
            im.verify()
        except Exception as exc:
            errors.append(f"Corrupt embedded image {i}: {exc}")

    if size_bytes > max_bytes:
        errors.append(f"File size {size_bytes/1e6:.2f} MB exceeds {max_bytes/1e6:.2f} MB limit")

    dims = [round(pos_max[i] - pos_min[i], 2) for i in range(3)] if pos_min[0] < 1e8 else [0, 0, 0]
    return {
        "path": path,
        "ok": len(errors) == 0,
        "errors": errors,
        "size_mb": round(size_bytes / (1024 * 1024), 2),
        "triangles": total_tris,
        "materials": len(gltf.get("materials", [])),
        "images": len(gltf.get("images", [])),
        "dims_xyz_m": dims,
        "extensionsRequired": ext_req,
        "extensionsUsed": ext_used,
    }


def optimize_glb_godot43(src_path: str, dst_path: str, max_dim: int = 256, jpeg_quality: int = 84) -> dict:
    gltf, bin_data, _ = parse_glb(src_path)
    if gltf.get("extensionsRequired") or gltf.get("extensionsUsed"):
        raise ValueError(
            f"Source GLB {src_path} contains disallowed extensions "
            f"(req={gltf.get('extensionsRequired')}, used={gltf.get('extensionsUsed')}). "
            "Re-export from source instead of stripping extension flags."
        )

    non_color_imgs = set()
    textures = gltf.get("textures", [])
    for mat in gltf.get("materials", []):
        for key in ("normalTexture", "occlusionTexture"):
            t = mat.get(key)
            if isinstance(t, dict) and "index" in t:
                src_i = textures[t["index"]].get("source")
                if src_i is not None:
                    non_color_imgs.add(src_i)
        mr = mat.get("pbrMetallicRoughness", {}).get("metallicRoughnessTexture")
        if isinstance(mr, dict) and "index" in mr:
            src_i = textures[mr["index"]].get("source")
            if src_i is not None:
                non_color_imgs.add(src_i)

    img_bv_map = {img["bufferView"]: idx for idx, img in enumerate(gltf.get("images", [])) if "bufferView" in img}
    accessors = gltf.get("accessors", [])
    buffer_views = gltf.get("bufferViews", [])
    uint16_bv_overrides = {}
    for mesh in gltf.get("meshes", []):
        for prim in mesh.get("primitives", []):
            if "indices" in prim and "POSITION" in prim.get("attributes", {}):
                vcount = accessors[prim["attributes"]["POSITION"]]["count"]
                iacc = accessors[prim["indices"]]
                if iacc.get("componentType") == 5125 and vcount <= 65535:
                    bv_i = iacc["bufferView"]
                    bv = buffer_views[bv_i]
                    raw_idx = bin_data[bv.get("byteOffset", 0) : bv.get("byteOffset", 0) + bv["byteLength"]]
                    vals = struct.unpack(f"<{iacc['count']}I", raw_idx)
                    uint16_bv_overrides[bv_i] = struct.pack(f"<{iacc['count']}H", *vals)
                    iacc["componentType"] = 5123

    new_bin = bytearray()
    for bv_idx, bv in enumerate(buffer_views):
        chunk = uint16_bv_overrides[bv_idx] if bv_idx in uint16_bv_overrides else bin_data[bv.get("byteOffset", 0) : bv.get("byteOffset", 0) + bv["byteLength"]]
        if bv_idx in img_bv_map:
            img_idx = img_bv_map[bv_idx]
            im = Image.open(io.BytesIO(chunk))
            if max(im.size) > max_dim:
                im = im.resize((min(im.width, max_dim), min(im.height, max_dim)), Image.Resampling.LANCZOS)
            buf = io.BytesIO()
            if img_idx in non_color_imgs:
                im.convert("RGB").save(buf, format="PNG", optimize=True)
                gltf["images"][img_idx]["mimeType"] = "image/png"
            else:
                im.convert("RGB").save(buf, format="JPEG", quality=jpeg_quality, optimize=True)
                gltf["images"][img_idx]["mimeType"] = "image/jpeg"
            chunk = buf.getvalue()
        while len(new_bin) % 4 != 0:
            new_bin.append(0)
        bv["byteOffset"] = len(new_bin)
        bv["byteLength"] = len(chunk)
        new_bin.extend(chunk)

    while len(new_bin) % 4 != 0:
        new_bin.append(0)
    if gltf.get("buffers"):
        gltf["buffers"][0]["byteLength"] = len(new_bin)
    json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    while len(json_bytes) % 4 != 0:
        json_bytes += b" "
    total_len = 12 + 8 + len(json_bytes) + 8 + len(new_bin)
    out = bytearray()
    out.extend(struct.pack("<III", 0x46546C67, 2, total_len))
    out.extend(struct.pack("<II", len(json_bytes), 0x4E4F534A))
    out.extend(json_bytes)
    out.extend(struct.pack("<II", len(new_bin), 0x004E4942))
    out.extend(new_bin)
    os.makedirs(os.path.dirname(os.path.abspath(dst_path)), exist_ok=True)
    with open(dst_path, "wb") as f:
        f.write(out)
    return validate_godot43_glb(dst_path)


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: validate_glb_godot43.py [--validate <glb> | <src.glb> <dst.glb> [max_dim]]")
        sys.exit(1)
    if sys.argv[1] == "--validate":
        res = validate_godot43_glb(sys.argv[2])
        print(json.dumps(res, indent=2))
        sys.exit(0 if res["ok"] else 1)
    res = optimize_glb_godot43(sys.argv[1], sys.argv[2], max_dim=int(sys.argv[3]) if len(sys.argv) > 3 else 256)
    print(json.dumps(res, indent=2))
    sys.exit(0 if res["ok"] else 1)

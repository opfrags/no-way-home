#!/usr/bin/env python3
"""Optimize embedded PBR textures inside glTF 2.0 (.glb) files without altering geometry or UVs.

Converts embedded PNG textures to compact JPEG (albedo/emissive) or resized quantized PNG
(normal/ORM) and rebuilds the binary GLB bufferViews with 4-byte alignment so each Harare
landmark GLB fits cleanly under the 2.5 MB MAP-30 LFS/runtime budget.
"""
import io
import json
import os
import struct
import sys
from PIL import Image


def optimize_glb(src_path: str, dst_path: str, max_dim: int = 256, jpeg_quality: int = 82) -> tuple[int, int]:
    raw = open(src_path, "rb").read()
    magic, version, _ = struct.unpack_from("<III", raw, 0)
    if magic != 0x46546C67 or version != 2:
        raise ValueError(f"Not a valid glTF 2.0 GLB: {src_path}")

    json_len, json_type = struct.unpack_from("<II", raw, 12)
    gltf = json.loads(raw[20 : 20 + json_len].decode("utf-8"))
    bin_off = 20 + json_len
    bin_len, bin_type = struct.unpack_from("<II", raw, bin_off)
    bin_data = raw[bin_off + 8 : bin_off + 8 + bin_len]

    # Identify which image indices are used as normal/ORM vs color
    non_color_imgs = set()
    textures = gltf.get("textures", [])
    for mat in gltf.get("materials", []):
        for key in ("normalTexture", "occlusionTexture"):
            t = mat.get(key)
            if isinstance(t, dict) and "index" in t:
                src_i = textures[t["index"]].get("source")
                if src_i is not None:
                    non_color_imgs.add(src_i)
        pbr = mat.get("pbrMetallicRoughness", {})
        mr = pbr.get("metallicRoughnessTexture")
        if isinstance(mr, dict) and "index" in mr:
            src_i = textures[mr["index"]].get("source")
            if src_i is not None:
                non_color_imgs.add(src_i)

    img_bv_map = {}
    for idx, img in enumerate(gltf.get("images", [])):
        if "bufferView" in img:
            img_bv_map[img["bufferView"]] = idx

    new_bin = bytearray()
    for bv_idx, bv in enumerate(gltf.get("bufferViews", [])):
        off = bv.get("byteOffset", 0)
        length = bv["byteLength"]
        chunk = bin_data[off : off + length]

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
    with open(dst_path, "wb") as fh:
        fh.write(out)
    return len(raw), len(out)


if __name__ == "__main__":
    if len(sys.argv) < 3:
        print("Usage: optimize_glb_textures.py <src.glb> <dst.glb> [max_dim=256]")
        sys.exit(2)
    md = int(sys.argv[3]) if len(sys.argv) > 3 else 256
    before, after = optimize_glb(sys.argv[1], sys.argv[2], max_dim=md)
    print(f"{os.path.basename(sys.argv[1])}: {before/1e6:.2f} MB -> {after/1e6:.2f} MB ({100*(1 - after/before):.1f}% smaller)")

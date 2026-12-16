#!/usr/bin/env python3
"""
V5 Subagent 10: Side-by-Side Real Harare Reference vs V5 Godot 4.3 Render Auditor.

Produces crisp side-by-side `Real Harare Reference | V5 Godot 4.3 Render` contact sheets
for all hero landmarks, streetscapes, interiors, and animations under
/tmp/v5_ref_check/comparisons/.
"""

import argparse
import json
from pathlib import Path
from typing import Optional
from PIL import Image, ImageDraw, ImageFont

DEFAULT_REFS_DIR = Path("/tmp/v5_ref_check/refs")
DEFAULT_OUT_DIR = Path("/tmp/v5_ref_check/comparisons")
DEFAULT_RENDER_SEARCH_DIRS = [
    Path("/tmp/v5_ref_check/renders"),
    Path("/tmp/v5_ref_check"),
    Path("/working_dir/c_3751b31ea6c1fd78/v5_staging/renders"),
    Path("/working_dir/c_3751b31ea6c1fd78/game_v5_build/screenshots"),
    Path("/working_dir/c_3751b31ea6c1fd78/game_v5_build/preview"),
]

# Hero landmarks with verified real-world Harare reference photos
HERO_LANDMARKS = [
    {
        "key": "rbz_tower",
        "title": "Reserve Bank of Zimbabwe (RBZ) Tower",
        "ref_filename": "ref_rbz_tower.png",
        "render_globs": ["*rbz_tower*.png", "*rbz*.png", "*reserve_bank*.png"],
    },
    {
        "key": "joina_city",
        "title": "Joina City Tower",
        "ref_filename": "ref_joina_city.jpg",
        "render_globs": ["*joina_city*.png", "*joina*.png", "*joina*.jpg"],
    },
    {
        "key": "eastgate_centre",
        "title": "Eastgate Centre (Biomimetic Atrium)",
        "ref_filename": "ref_eastgate_centre.jpg",
        "render_globs": ["*eastgate*.png", "*eastgate*.jpg"],
    },
    {
        "key": "meikles_hotel",
        "title": "Meikles Hotel (Hyatt Regency Harare)",
        "ref_filename": "ref_meikles_hotel.jpg",
        "render_globs": ["*meikles*.png", "*meikles*.jpg"],
    },
    {
        "key": "karigamombe_centre",
        "title": "Karigamombe Centre",
        "ref_filename": "ref_karigamombe_centre.jpg",
        "render_globs": ["*karigamombe*.png", "*karigamombe*.jpg"],
    },
    {
        "key": "old_mutual_centre",
        "title": "Old Mutual Centre",
        "ref_filename": "ref_old_mutual_centre.jpg",
        "render_globs": ["*old_mutual*.png", "*old_mutual*.jpg"],
    },
    {
        "key": "parliament_zimbabwe",
        "title": "Parliament of Zimbabwe (Harare CBD)",
        "ref_filename": "ref_parliament_zimbabwe.jpg",
        "render_globs": ["*parliament*.png", "*parliament*.jpg"],
    },
    {
        "key": "anglican_cathedral",
        "title": "Anglican Cathedral Harare (St Mary & All Saints)",
        "ref_filename": "ref_anglican_cathedral.jpg",
        "render_globs": ["*anglican*.png", "*cathedral*.png", "*anglican*.jpg"],
    },
]

STREETSCAPES = [
    {
        "key": "samora_machel",
        "title": "Samora Machel Ave / Harare CBD Streetscape",
        "ref_filename": "ref_samora_machel.jpg",
        "render_globs": ["*samora*.png", "*cbd_aerial*.png", "*harare_cbd*.png"],
    },
    {
        "key": "africa_unity_square",
        "title": "Africa Unity Square & Fountain",
        "ref_filename": "ref_samora_machel.jpg",
        "render_globs": ["*africa_unity_square*.png", "*unity_square*.png"],
    },
    {
        "key": "first_street_mall",
        "title": "First Street Mall & Eastgate Approach",
        "ref_filename": "ref_eastgate_centre.jpg",
        "render_globs": ["*first_st*.png", "*first_street*.png"],
    },
    {
        "key": "fourth_street_kombi_rank",
        "title": "Fourth Street Kombi Rank",
        "ref_filename": "ref_samora_machel.jpg",
        "render_globs": ["*fourth_street*.png", "*kombi_rank*.png"],
    },
]

INTERIORS = [
    {
        "key": "interior_eastgate",
        "title": "Eastgate Centre Interior Atrium",
        "ref_filename": "ref_eastgate_centre.jpg",
        "render_globs": ["*eastgate*interior*.png", "*interior*eastgate*.png", "*atrium*.png"],
    },
    {
        "key": "interior_joina_city",
        "title": "Joina City Interior Mall / Lobby",
        "ref_filename": "ref_joina_city.jpg",
        "render_globs": ["*joina*interior*.png", "*interior*joina*.png"],
    },
    {
        "key": "interior_rbz_lobby",
        "title": "RBZ Tower Interior Lobby",
        "ref_filename": "ref_rbz_tower.png",
        "render_globs": ["*rbz*interior*.png", "*interior*rbz*.png", "*lobby*.png"],
    },
]

ANIMATIONS = [
    {
        "key": "gta6_walk",
        "title": "Player Walk Cycle (GTA 6 Lucia Reference)",
        "ref_filename": "ref_gta6_walk.png",
        "render_globs": [
            "*character_walk_closeup*.png",
            "*walk_cycle_check*.png",
            "*player_walk*.png",
            "*walk*.png",
        ],
    },
]


def load_font(size: int) -> ImageFont.ImageFont:
    candidates = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    ]
    for path in candidates:
        if Path(path).exists():
            return ImageFont.truetype(path, size=size)
    return ImageFont.load_default()


def find_render(globs: list[str], search_dirs: list[Path], exclude_dir: Path) -> Optional[Path]:
    exclude_resolved = exclude_dir.resolve()
    for directory in search_dirs:
        if not directory.exists():
            continue
        for pattern in globs:
            # Prefer shallow matches in /tmp/v5_ref_check/renders first, avoid recursive self-matches
            if directory == Path("/tmp/v5_ref_check"):
                matches = sorted(directory.glob(pattern))
            else:
                matches = sorted(directory.rglob(pattern))
            filtered = []
            for m in matches:
                if not m.is_file():
                    continue
                if exclude_resolved in m.resolve().parents:
                    continue
                if "refs" in m.parts or m.name.startswith("ref_") or m.name.startswith("compare_") or m.name.startswith("sheet_"):
                    continue
                filtered.append(m)
            if filtered:
                # Prefer newest render if multiple exist
                filtered.sort(key=lambda p: p.stat().st_mtime, reverse=True)
                return filtered[0]
    return None


def fit_to_box(img: Image.Image, target_w: int, target_h: int, bg=(18, 20, 24)) -> Image.Image:
    rgb = img.convert("RGB")
    src_w, src_h = rgb.size
    scale = min(target_w / max(src_w, 1), target_h / max(src_h, 1))
    new_w = max(1, int(round(src_w * scale)))
    new_h = max(1, int(round(src_h * scale)))
    resized = rgb.resize((new_w, new_h), Image.Resampling.LANCZOS)
    canvas = Image.new("RGB", (target_w, target_h), bg)
    offset_x = (target_w - new_w) // 2
    offset_y = (target_h - new_h) // 2
    canvas.paste(resized, (offset_x, offset_y))
    return canvas


def make_placeholder(target_w: int, target_h: int, title: str, patterns: list[str]) -> Image.Image:
    canvas = Image.new("RGB", (target_w, target_h), (24, 27, 34))
    draw = ImageDraw.Draw(canvas)
    font_lg = load_font(24)
    font_md = load_font(17)
    font_sm = load_font(14)
    draw.rectangle([20, 20, target_w - 20, target_h - 20], outline=(80, 92, 114), width=2)
    lines = [
        ("AWAITING V5 GODOT 4.3 RENDER", font_lg, (245, 195, 85)),
        (title, font_md, (215, 222, 235)),
        (f"Expected patterns: {', '.join(patterns[:3])}", font_sm, (145, 158, 178)),
    ]
    y = target_h // 2 - 48
    for text, fnt, col in lines:
        bbox = draw.textbbox((0, 0), text, font=fnt)
        tw = bbox[2] - bbox[0]
        draw.text(((target_w - tw) // 2, y), text, fill=col, font=fnt)
        y += 36
    return canvas


def build_pair(
    ref_path: Path,
    render_path: Optional[Path],
    title: str,
    patterns: list[str],
    left_prefix: str = "REAL HARARE REFERENCE",
    panel_w: int = 800,
    panel_h: int = 560,
) -> Image.Image:
    header_h = 58
    divider_w = 6
    total_w = panel_w * 2 + divider_w
    total_h = header_h + panel_h

    sheet = Image.new("RGB", (total_w, total_h), (14, 16, 20))
    draw = ImageDraw.Draw(sheet)
    font_title = load_font(19)
    font_sub = load_font(13)

    # Header bar
    draw.rectangle([0, 0, total_w, header_h], fill=(22, 26, 34))
    draw.line([(0, header_h - 1), (total_w, header_h - 1)], fill=(55, 64, 80), width=1)
    draw.text((16, 8), f"{left_prefix}  |  {title}", fill=(125, 210, 255), font=font_title)
    draw.text((16, 34), f"Source: {ref_path.name}", fill=(165, 175, 192), font=font_sub)

    if render_path:
        right_label = f"V5 GODOT 4.3 RENDER  |  {render_path.name}"
        right_color = (120, 240, 155)
        sub_right = str(render_path)
    else:
        right_label = "V5 GODOT 4.3 RENDER  |  PENDING"
        right_color = (245, 195, 85)
        sub_right = "Place verified render in /tmp/v5_ref_check/renders/ and re-run"

    draw.text((panel_w + divider_w + 16, 8), right_label[:72], fill=right_color, font=font_title)
    draw.text((panel_w + divider_w + 16, 34), sub_right[:92], fill=(165, 175, 192), font=font_sub)

    # Left panel
    with Image.open(ref_path) as ref_img:
        left_panel = fit_to_box(ref_img, panel_w, panel_h)
    sheet.paste(left_panel, (0, header_h))

    # Center divider
    draw.rectangle([panel_w, 0, panel_w + divider_w, total_h], fill=(58, 66, 82))

    # Right panel
    if render_path and render_path.exists():
        with Image.open(render_path) as ren_img:
            right_panel = fit_to_box(ren_img, panel_w, panel_h)
    else:
        right_panel = make_placeholder(panel_w, panel_h, title, patterns)
    sheet.paste(right_panel, (panel_w + divider_w, header_h))

    return sheet


def stack_contact_sheet(banner_title: str, sheets: list[Image.Image], out_path: Path) -> Optional[Path]:
    if not sheets:
        return None
    banner_h = 64
    gap = 8
    total_w = sheets[0].width
    total_h = banner_h + sum(s.height for s in sheets) + gap * max(0, len(sheets) - 1)
    canvas = Image.new("RGB", (total_w, total_h), (10, 12, 16))
    draw = ImageDraw.Draw(canvas)
    draw.rectangle([0, 0, total_w, banner_h], fill=(16, 20, 28))
    draw.line([(0, banner_h - 1), (total_w, banner_h - 1)], fill=(90, 140, 210), width=2)
    font_banner = load_font(26)
    draw.text((20, 17), banner_title, fill=(240, 245, 255), font=font_banner)

    y = banner_h
    for s in sheets:
        canvas.paste(s, (0, y))
        y += s.height + gap
    canvas.save(out_path, "PNG", optimize=True)
    return out_path


def build_animation_strip(renders_dir: Path, out_path: Path) -> Optional[Path]:
    """Assemble an idle / walk / run pose turntable contact strip if frames exist."""
    if not renders_dir.exists():
        return None
    picks = [
        ("IDLE (3/4)", "idle_threeq.png"),
        ("WALK 0 (3/4)", "walk_0_threeq.png"),
        ("WALK 2 (3/4)", "walk_2_threeq.png"),
        ("WALK 4 (3/4)", "walk_4_threeq.png"),
        ("WALK 6 (3/4)", "walk_6_threeq.png"),
        ("RUN 0 (3/4)", "run_0_threeq.png"),
        ("RUN 1 (3/4)", "run_1_threeq.png"),
        ("WALK SIDE", "walk_2_side.png"),
    ]
    found = [(label, renders_dir / fname) for label, fname in picks if (renders_dir / fname).exists()]
    if not found:
        return None

    cols = 4
    rows = (len(found) + cols - 1) // cols
    cell_w, cell_h = 396, 320
    label_h = 32
    banner_h = 56
    gap = 8
    total_w = cols * cell_w + (cols + 1) * gap
    total_h = banner_h + rows * (cell_h + label_h + gap) + gap

    canvas = Image.new("RGB", (total_w, total_h), (14, 16, 20))
    draw = ImageDraw.Draw(canvas)
    draw.rectangle([0, 0, total_w, banner_h], fill=(22, 26, 34))
    draw.text((16, 14), "V5 GODOT 4.3 CHARACTER LOCOMOTION FRAMES (IDLE / WALK / RUN)", fill=(120, 240, 155), font=load_font(22))

    font_lbl = load_font(15)
    for idx, (label, path) in enumerate(found):
        r, c = divmod(idx, cols)
        x = gap + c * (cell_w + gap)
        y = banner_h + gap + r * (cell_h + label_h + gap)
        draw.rectangle([x, y, x + cell_w, y + label_h], fill=(28, 33, 44))
        draw.text((x + 10, y + 7), f"{label}  ({path.name})", fill=(215, 225, 240), font=font_lbl)
        with Image.open(path) as im:
            tile = fit_to_box(im, cell_w, cell_h)
        canvas.paste(tile, (x, y + label_h))

    canvas.save(out_path, "PNG", optimize=True)
    return out_path


def process_category(
    category_name: str,
    banner_title: str,
    items: list[dict],
    refs_dir: Path,
    out_dir: Path,
    search_dirs: list[Path],
    left_prefix: str = "REAL HARARE REFERENCE",
) -> tuple[list[Image.Image], list[dict]]:
    sheets: list[Image.Image] = []
    records: list[dict] = []

    for item in items:
        ref_path = refs_dir / item["ref_filename"]
        if not ref_path.exists():
            print(f"[MISSING REF] {ref_path}")
            records.append({
                "category": category_name,
                "key": item["key"],
                "title": item["title"],
                "ref": str(ref_path),
                "render": None,
                "status": "missing_ref",
            })
            continue

        render_path = find_render(item["render_globs"], search_dirs, out_dir)
        sheet = build_pair(
            ref_path=ref_path,
            render_path=render_path,
            title=item["title"],
            patterns=item["render_globs"],
            left_prefix=left_prefix,
        )
        out_path = out_dir / f"compare_{item['key']}.png"
        sheet.save(out_path, "PNG", optimize=True)
        sheets.append(sheet)

        status = "matched" if render_path else "pending_render"
        records.append({
            "category": category_name,
            "key": item["key"],
            "title": item["title"],
            "ref": str(ref_path),
            "render": str(render_path) if render_path else None,
            "comparison_file": str(out_path),
            "status": status,
        })
        print(f"[OK] {out_path.name:36s} | {item['title']:46s} | {status.upper()}")

    sheet_path = out_dir / f"sheet_{category_name}.png"
    if stack_contact_sheet(banner_title, sheets, sheet_path):
        print(f"[SHEET] {sheet_path} ({len(sheets)} rows)")

    return sheets, records


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate V5 Real Harare Reference vs Godot 4.3 Render contact sheets.")
    parser.add_argument("--refs-dir", type=Path, default=DEFAULT_REFS_DIR)
    parser.add_argument("--out-dir", type=Path, default=DEFAULT_OUT_DIR)
    parser.add_argument("--render-dir", type=Path, action="append", default=[])
    args = parser.parse_args()

    search_dirs = args.render_dir + DEFAULT_RENDER_SEARCH_DIRS
    args.out_dir.mkdir(parents=True, exist_ok=True)

    all_records: list[dict] = []
    hero_sheets, hero_recs = process_category(
        "hero_landmarks",
        "V5 AUDIT: REAL HARARE REFERENCE  |  V5 GODOT 4.3 RENDER  —  HERO LANDMARKS",
        HERO_LANDMARKS,
        args.refs_dir,
        args.out_dir,
        search_dirs,
    )
    all_records.extend(hero_recs)

    street_sheets, street_recs = process_category(
        "streetscapes",
        "V5 AUDIT: REAL HARARE REFERENCE  |  V5 GODOT 4.3 RENDER  —  STREETSCAPES",
        STREETSCAPES,
        args.refs_dir,
        args.out_dir,
        search_dirs,
    )
    all_records.extend(street_recs)

    interior_sheets, interior_recs = process_category(
        "interiors",
        "V5 AUDIT: REAL HARARE REFERENCE  |  V5 GODOT 4.3 RENDER  —  INTERIORS",
        INTERIORS,
        args.refs_dir,
        args.out_dir,
        search_dirs,
    )
    all_records.extend(interior_recs)

    anim_sheets, anim_recs = process_category(
        "animations",
        "V5 AUDIT: ANIMATION REFERENCE  |  V5 GODOT 4.3 RENDER  —  CHARACTER LOCOMOTION",
        ANIMATIONS,
        args.refs_dir,
        args.out_dir,
        search_dirs,
        left_prefix="ANIMATION REFERENCE",
    )
    all_records.extend(anim_recs)

    anim_strip = build_animation_strip(Path("/tmp/v5_ref_check/renders"), args.out_dir / "sheet_animation_frames.png")
    if anim_strip:
        print(f"[SHEET] {anim_strip}")

    # Master overview grid (matched hero landmarks + streetscapes + walk)
    master_sheets = hero_sheets + street_sheets[:2] + anim_sheets
    if master_sheets:
        master_path = args.out_dir / "compare_all_grid.png"
        stack_contact_sheet(
            "NO WAY HOME V5 — MASTER REAL HARARE REFERENCE  |  V5 GODOT 4.3 RENDER AUDIT",
            master_sheets,
            master_path,
        )
        print(f"[SHEET] {master_path} ({len(master_sheets)} rows)")

    matched = sum(1 for r in all_records if r["status"] == "matched")
    pending = sum(1 for r in all_records if r["status"] == "pending_render")
    missing = sum(1 for r in all_records if r["status"] == "missing_ref")

    report = {
        "refs_dir": str(args.refs_dir),
        "out_dir": str(args.out_dir),
        "summary": {
            "total_items": len(all_records),
            "matched_renders": matched,
            "pending_renders": pending,
            "missing_refs": missing,
        },
        "items": all_records,
    }
    report_path = args.out_dir / "audit_report.json"
    report_path.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(f"[REPORT] {report_path} | matched={matched}, pending={pending}, missing_ref={missing}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

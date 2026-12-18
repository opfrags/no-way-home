import os
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

OUT_DIR = "/tmp/veh_v3/zupco_bus"
os.makedirs(OUT_DIR, exist_ok=True)

FONT_ARCHIVO = "/usr/share/fonts/truetype/remy-style-packs/ArchivoBlack-Regular.ttf"
FONT_ANTON = "/usr/share/fonts/truetype/remy-style-packs/Anton-Regular.ttf"
FONT_BEBAS = "/usr/share/fonts/truetype/remy-style-packs/BebasNeue-Regular.ttf"
FONT_DMSANS = "/usr/share/fonts/truetype/remy-style-packs/DMSans-Bold.ttf"
FONT_DEJAVU = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"

# Authentic ZUPCO Colors
ZUPCO_WHITE = (244, 246, 244)
ZUPCO_GREEN = (0, 122, 61)       # #007A3D
ZUPCO_GREEN_DARK = (0, 82, 40)
ZUPCO_GOLD = (244, 196, 48)      # #F4C430
GLASS_DARK = (10, 16, 15)
RUBBER_BLACK = (24, 26, 28)
PANEL_LINE = (165, 170, 168)
CHROME_LIGHT = (225, 230, 235)

# ==============================================================================
# 1. GENERATE 2K BODY LIVERY + ROUGHNESS + METALLIC MAPS (EXACT UV LAYOUT)
# ==============================================================================
base_1k = Image.open("/tmp/veh_v3/extra_glbs/gazebo_bus/materials/textures/bus.png").convert("L")
base_2k = base_1k.resize((2048, 2048), Image.Resampling.BICUBIC)
base_arr = np.array(base_2k, dtype=np.float32) / 255.0

W, H = 2048, 2048
col = Image.new("RGB", (W, H), ZUPCO_WHITE)
rough = Image.new("L", (W, H), 38)   # ~0.15 gloss automotive paint
metal = Image.new("L", (W, H), 10)   # ~0.04 non-metal paint

d_col = ImageDraw.Draw(col)
d_rough = ImageDraw.Draw(rough)
d_metal = ImageDraw.Draw(metal)

# --- UNDERSIDE (bottom right) ---
d_col.rectangle([1400, 740, 2048, 2048], fill=(22, 24, 26))
d_rough.rectangle([1400, 740, 2048, 2048], fill=220)
d_metal.rectangle([1400, 740, 2048, 2048], fill=20)

# --- ROOF & AC POD (top left: x=0..1180, y=0..680) ---
d_col.rectangle([0, 0, 1180, 680], fill=(242, 244, 242))
d_rough.rectangle([0, 0, 1180, 680], fill=48)
# Subtle roof hatch borders (top two islands)
d_col.rectangle([590, 80, 840, 220], outline=(185, 190, 188), width=4)
d_col.rectangle([170, 310, 415, 450], outline=(185, 190, 188), width=4)
# AC pod island (y=440..670, x=0..980): light white/silver pod with dark vent slats
d_col.rectangle([10, 445, 980, 665], fill=(232, 236, 235))
# Vent slats on AC pod
for sx in range(180, 360, 16):
    d_col.rectangle([sx, 472, sx + 8, 520], fill=(32, 36, 38))
    d_rough.rectangle([sx, 472, sx + 8, 520], fill=180)
for sx in range(520, 740, 18):
    d_col.rectangle([sx, 472, sx + 9, 520], fill=(32, 36, 38))
    d_rough.rectangle([sx, 472, sx + 9, 520], fill=180)

# --- WHEEL ARCH INTERIORS & MIRRORS (top right: x=1160..2048, y=0..760) ---
# Wheel well linings (dark matte black)
d_col.rectangle([1160, 200, 1820, 460], fill=(20, 22, 24))
d_rough.rectangle([1160, 200, 1820, 460], fill=225)
# Mirrors & stalks (clean white mirror caps with dark black stalks)
d_col.rectangle([1820, 0, 2048, 760], fill=(240, 242, 240))
d_col.rectangle([1520, 490, 1820, 760], fill=(30, 32, 34))
d_rough.rectangle([1520, 490, 1820, 760], fill=140)

# ==============================================================================
# HELPER: Draw ZUPCO Dynamic Green + Gold Swoosh on Side Body
# Continuous across Front-half (x=0..880, mid=0, front=880) and Rear-half (x=1430..320, mid=1430, rear=320)
# Let s in [0.0 (front) .. 0.5 (mid) .. 1.0 (rear)]
# ==============================================================================
def swoosh_y_norm(s):
    """Returns (y_gold_top, y_green_top, y_green_bot) in normalized [0..1] below window."""
    # Dynamic upward-sweeping coach swoosh from front toward rear!
    # At front (s=0.0): lower band starts around 0.58
    # At mid (s=0.5): sweeps gently up to 0.44
    # At rear (s=1.0): rises boldly to 0.14
    wave = 0.58 - 0.16 * s - 0.28 * (s ** 2.1) + 0.03 * math.sin(s * math.pi * 2.0)
    y_green_top = max(0.08, min(0.75, wave))
    y_gold_top = max(0.02, y_green_top - (0.095 + 0.035 * s))
    y_green_bot = 0.90  # lower rocker skirt stays dark/green
    return y_gold_top, y_green_top, y_green_bot

# --- FRONT HALF SIDE (x=0..1060, window_bot=928, bus_bot=1300, height=372) ---
F_Y0, F_H = 928, 372
# Draw per-column for ultra-smooth curved swoosh
for px in range(0, 1060):
    # x=0 -> mid (s=0.50), x=1040 -> front corner (s=0.00)
    s = max(0.0, 0.50 * (1.0 - px / 1040.0))
    yg0, ygr0, ygr1 = swoosh_y_norm(s)
    py_gold0 = int(F_Y0 + yg0 * F_H)
    py_green0 = int(F_Y0 + ygr0 * F_H)
    py_green1 = int(F_Y0 + ygr1 * F_H)
    # White upper body above gold
    d_col.line([(px, F_Y0), (px, py_gold0)], fill=ZUPCO_WHITE)
    # Thin dark green accent pinstripe above gold
    d_col.line([(px, py_gold0 - 4), (px, py_gold0)], fill=ZUPCO_GREEN_DARK)
    # Golden yellow swoosh
    d_col.line([(px, py_gold0), (px, py_green0)], fill=ZUPCO_GOLD)
    # Thin white gap between gold & green for crisp modern coach graphic
    d_col.line([(px, py_green0 - 5), (px, py_green0)], fill=ZUPCO_WHITE)
    # Emerald green main swoosh
    d_col.line([(px, py_green0), (px, py_green1)], fill=ZUPCO_GREEN)
    # Deep emerald / charcoal lower rocker skirt
    d_col.line([(px, py_green1), (px, 1345)], fill=(26, 36, 30))

# --- REAR HALF SIDE (x=310..1440, window_bot=1640, bus_bot=2012, height=372) ---
R_Y0, R_H = 1640, 372
for px in range(310, 1440):
    # x=1430 -> mid (s=0.50), x=310 -> rear corner (s=1.00)
    s = min(1.0, 0.50 + 0.50 * (1430.0 - px) / (1430.0 - 310.0))
    yg0, ygr0, ygr1 = swoosh_y_norm(s)
    py_gold0 = int(R_Y0 + yg0 * R_H)
    py_green0 = int(R_Y0 + ygr0 * R_H)
    py_green1 = int(R_Y0 + ygr1 * R_H)
    d_col.line([(px, R_Y0), (px, py_gold0)], fill=ZUPCO_WHITE)
    d_col.line([(px, py_gold0 - 4), (px, py_gold0)], fill=ZUPCO_GREEN_DARK)
    d_col.line([(px, py_gold0), (px, py_green0)], fill=ZUPCO_GOLD)
    d_col.line([(px, py_green0 - 5), (px, py_green0)], fill=ZUPCO_WHITE)
    d_col.line([(px, py_green0), (px, py_green1)], fill=ZUPCO_GREEN)
    d_col.line([(px, py_green1), (px, 2048)], fill=(26, 36, 30))

# Subtle luggage compartment door seams on both halves
for lx in [120, 360, 480]:
    d_col.line([(lx, F_Y0 + 75), (lx, F_Y0 + 340)], fill=(70, 95, 80), width=3)
d_col.line([(0, F_Y0 + 75), (880, F_Y0 + 75)], fill=(120, 130, 125), width=2)
for lx in [560, 1080, 1290]:
    d_col.line([(lx, R_Y0 + 75), (lx, R_Y0 + 340)], fill=(70, 95, 80), width=3)
d_col.line([(310, R_Y0 + 75), (1430, R_Y0 + 75)], fill=(120, 130, 125), width=2)

# --- FRONT FACE (x=1040..1460, y=580..1360) ---
# White front nose with green + gold wrap-around bumper accent
d_col.rectangle([1040, 580, 1460, 1360], fill=ZUPCO_WHITE)
# Green lower front accent band + gold stripe matching side swoosh front height
d_col.rectangle([1040, 1140, 1460, 1165], fill=ZUPCO_GOLD)
d_col.rectangle([1040, 1170, 1460, 1275], fill=ZUPCO_GREEN)
d_col.rectangle([1040, 1275, 1460, 1360], fill=(26, 30, 32))
# Dark lower bumper air intake grille
d_col.rectangle([1260, 1185, 1410, 1250], fill=(20, 22, 24))
d_rough.rectangle([1260, 1185, 1410, 1250], fill=170)
# Chrome grille slats inside intake
for gy in range(1196, 1244, 14):
    d_col.rectangle([1270, gy, 1405, gy + 5], fill=CHROME_LIGHT)
    d_metal.rectangle([1270, gy, 1405, gy + 5], fill=220)
    d_rough.rectangle([1270, gy, 1405, gy + 5], fill=25)

# Realistic projector headlights (matching exact UV white regions around x=1100..1415, y=1075..1160)
# Outer turn signal (amber)
d_col.rounded_rectangle([1105, 1098, 1230, 1138], radius=10, fill=(235, 165, 35), outline=(40, 45, 48), width=4)
d_rough.rounded_rectangle([1105, 1098, 1230, 1138], radius=10, fill=18)
# Main crystal projector headlamp
d_col.rounded_rectangle([1235, 1078, 1415, 1152], radius=16, fill=(225, 232, 240), outline=(45, 50, 55), width=5)
d_col.ellipse([1260, 1090, 1320, 1142], fill=(180, 195, 210), outline=(90, 100, 110), width=4)
d_col.ellipse([1335, 1090, 1395, 1142], fill=(240, 246, 255), outline=(90, 100, 110), width=4)
d_rough.rounded_rectangle([1235, 1078, 1415, 1152], radius=16, fill=12)
d_metal.rounded_rectangle([1235, 1078, 1415, 1152], radius=16, fill=190)

# --- REAR FACE (x=0..310, y=1300..2048) ---
d_col.rectangle([0, 1300, 310, 2048], fill=ZUPCO_WHITE)
# Green + gold rear band matching rear side swoosh
d_col.rectangle([0, 1650, 310, 1705], fill=ZUPCO_GOLD)
d_col.rectangle([0, 1712, 310, 1965], fill=ZUPCO_GREEN)
d_col.rectangle([0, 1965, 310, 2048], fill=(26, 32, 30))
# Rear engine vent grilles
for vy in [1670, 1700, 1730]:
    d_col.rectangle([10, vy, 165, vy + 14], fill=(28, 32, 30))
    d_rough.rectangle([10, vy, 165, vy + 14], fill=190)
# Rear vertical coach taillights (red + amber + reverse white)
d_col.rounded_rectangle([196, 1680, 265, 1855], radius=10, fill=(185, 20, 20), outline=(30, 30, 32), width=4)
d_col.rectangle([204, 1730, 258, 1775], fill=(235, 155, 20))
d_col.rectangle([204, 1782, 258, 1815], fill=(235, 238, 240))
d_rough.rounded_rectangle([196, 1680, 265, 1855], radius=10, fill=18)

# ==============================================================================
# DETECT EXACT WINDOW POLYGONS FROM bus.png (pure white regions) & PAINT TINTED GLASS
# ==============================================================================
# Windows in bus.png:
# 1. Front-half side window: x=0..890, y=694..928
# 2. Passenger front door: x=890..1072, y=820..1248 (glass upper y=820..1030, frame lower)
# 3. Front windshield: x=1030..1430, y=600..1040 (where base_arr > 0.96)
# 4. Rear-half side window: x=320..1422, y=1400..1642
# 5. Rear window: x=0..255, y=1310..1620 (where base_arr > 0.94 or dark inner)

col_arr = np.array(col, dtype=np.float32)
rough_arr = np.array(rough, dtype=np.float32)
metal_arr = np.array(metal, dtype=np.float32)

# Subtle AO shading from base_2k ONLY on painted body (not windows) so panels have gentle 3D depth
# Normalize base_arr gently around 0.92..1.02 so white stays bright crisp white!
ao_factor = np.clip(0.84 + 0.18 * base_arr, 0.84, 1.02)
col_arr *= ao_factor[:, :, None]

col = Image.fromarray(np.clip(col_arr, 0, 255).astype(np.uint8))
rough = Image.fromarray(np.clip(rough_arr, 0, 255).astype(np.uint8))
metal = Image.fromarray(np.clip(metal_arr, 0, 255).astype(np.uint8))

d_col = ImageDraw.Draw(col)
d_rough = ImageDraw.Draw(rough)
d_metal = ImageDraw.Draw(metal)

# 1. Front-half side windows (crisp dark tinted automotive glass + black rubber seal + vertical mullions)
d_col.rectangle([0, 692, 892, 932], fill=(22, 26, 28))  # black frame
d_col.rectangle([0, 704, 882, 920], fill=GLASS_DARK)
d_rough.rectangle([0, 704, 882, 920], fill=6)          # ~0.024 mirror-smooth glass
d_metal.rectangle([0, 704, 882, 920], fill=55)         # ~0.22 metallic sky sheen
# Mullion pillars on front-half side window
for mx in [290, 585]:
    d_col.rectangle([mx - 10, 700, mx + 10, 924], fill=(18, 20, 22))
    d_rough.rectangle([mx - 10, 700, mx + 10, 924], fill=50)
    d_metal.rectangle([mx - 10, 700, mx + 10, 924], fill=15)

# 2. Passenger front door (sleek glass coach entrance door)
d_col.rectangle([892, 822, 1072, 1252], fill=(24, 28, 30))
d_col.rectangle([904, 836, 1058, 1055], fill=GLASS_DARK)
d_col.rectangle([904, 1072, 1058, 1238], fill=(16, 22, 20))
d_rough.rectangle([904, 836, 1058, 1238], fill=8)
d_metal.rectangle([904, 836, 1058, 1238], fill=50)

# 3. Rear-half side windows
d_col.rectangle([318, 1398, 1426, 1642], fill=(22, 26, 28))
d_col.rectangle([330, 1410, 1416, 1630], fill=GLASS_DARK)
d_rough.rectangle([330, 1410, 1416, 1630], fill=6)
d_metal.rectangle([330, 1410, 1416, 1630], fill=55)
for mx in [600, 880, 1155]:
    d_col.rectangle([mx - 10, 1406, mx + 10, 1634], fill=(18, 20, 22))
    d_rough.rectangle([mx - 10, 1406, mx + 10, 1634], fill=50)
    d_metal.rectangle([mx - 10, 1406, mx + 10, 1634], fill=15)

# 4. Front windshield (exact tilted quadrilateral from bus.png UV layout)
ws_outer = [(1032, 720), (1302, 622), (1446, 995), (1098, 1052)]
ws_inner = [(1046, 732), (1294, 642), (1430, 984), (1110, 1038)]
d_col.polygon(ws_outer, fill=(20, 22, 24))
d_rough.polygon(ws_outer, fill=140)
d_col.polygon(ws_inner, fill=(10, 16, 18))
d_rough.polygon(ws_inner, fill=5)
d_metal.polygon(ws_inner, fill=60)

# 5. Rear window (exact quadrilateral from bus.png UV layout)
rw_outer = [(50, 1326), (252, 1384), (176, 1632), (0, 1602)]
rw_inner = [(60, 1344), (236, 1396), (166, 1616), (12, 1590)]
d_col.polygon(rw_outer, fill=(20, 22, 24))
d_rough.polygon(rw_outer, fill=140)
d_col.polygon(rw_inner, fill=GLASS_DARK)
d_rough.polygon(rw_inner, fill=6)
d_metal.polygon(rw_inner, fill=55)

col.save(f"{OUT_DIR}/zupco_bus_2k.png")
rough.save(f"{OUT_DIR}/zupco_bus_rough_2k.png")
metal.save(f"{OUT_DIR}/zupco_bus_metal_2k.png")
print("Saved 2K body livery, roughness, and metallic maps.")

# ==============================================================================
# 2. SIDE BRANDING PANEL (2048x512 RGBA - Non-mirrored!)
# ==============================================================================
side_logo = Image.new("RGBA", (2048, 512), (0, 0, 0, 0))
ds = ImageDraw.Draw(side_logo)
f_zupco = ImageFont.truetype(FONT_ARCHIVO, 230)
f_sub = ImageFont.truetype(FONT_DMSANS, 54)
f_route = ImageFont.truetype(FONT_DMSANS, 44)

# Slight crisp white glow/outline behind text so it pops over white/green/gold
text_main = "ZUPCO"
bbox = ds.textbbox((0, 0), text_main, font=f_zupco)
tw = bbox[2] - bbox[0]
tx = (2048 - tw) // 2
ty = 40

# Subtle drop shadow
ds.text((tx + 6, ty + 6), text_main, font=f_zupco, fill=(0, 40, 20, 95))
# Bold ZUPCO emerald green with gold inner-accent bar
ds.text((tx, ty), text_main, font=f_zupco, fill=(0, 122, 61, 255))

# Gold + Green sleek accent underline
ds.rounded_rectangle([tx - 30, ty + 258, tx + tw + 30, ty + 278], radius=8, fill=(244, 196, 48, 255))
ds.rounded_rectangle([tx + 80, ty + 286, tx + tw - 80, ty + 298], radius=5, fill=(0, 122, 61, 255))

# Subtitle: ZIMBABWE UNITED PASSENGER COMPANY
sub_txt = "ZIMBABWE UNITED PASSENGER COMPANY"
sb = ds.textbbox((0, 0), sub_txt, font=f_sub)
sw = sb[2] - sb[0]
ds.text(((2048 - sw) // 2, ty + 314), sub_txt, font=f_sub, fill=(18, 45, 28, 255))

# Route pill badge
route_txt = "ROUTE 42  •  HARARE CBD – HIGHFIELD"
rb = ds.textbbox((0, 0), route_txt, font=f_route)
rw = rb[2] - rb[0]
rx = (2048 - rw) // 2
ds.rounded_rectangle([rx - 36, ty + 390, rx + rw + 36, ty + 452], radius=24, fill=(0, 122, 61, 245))
ds.text((rx, ty + 396), route_txt, font=f_route, fill=(244, 196, 48, 255))

side_logo.save(f"{OUT_DIR}/side_logo_zupco.png")
print("Saved side_logo_zupco.png")

# ==============================================================================
# 3. FRONT BROW BRANDING (1024x256 RGBA)
# ==============================================================================
brow = Image.new("RGBA", (1024, 256), (0, 0, 0, 0))
db = ImageDraw.Draw(brow)
f_brow = ImageFont.truetype(FONT_ARCHIVO, 148)
bb = db.textbbox((0, 0), "ZUPCO", font=f_brow)
bw = bb[2] - bb[0]
bx = (1024 - bw) // 2
by = 34
# Gold accent wings on left & right of ZUPCO
db.polygon([(bx - 165, by + 62), (bx - 24, by + 62), (bx - 42, by + 98), (bx - 190, by + 98)], fill=(244, 196, 48, 255))
db.polygon([(bx - 135, by + 108), (bx - 30, by + 108), (bx - 45, by + 132), (bx - 155, by + 132)], fill=(0, 122, 61, 255))
db.polygon([(bx + bw + 24, by + 62), (bx + bw + 165, by + 62), (bx + bw + 190, by + 98), (bx + bw + 42, by + 98)], fill=(244, 196, 48, 255))
db.polygon([(bx + bw + 30, by + 108), (bx + bw + 135, by + 108), (bx + bw + 155, by + 132), (bx + bw + 45, by + 132)], fill=(0, 122, 61, 255))

db.text((bx + 4, by + 4), "ZUPCO", font=f_brow, fill=(0, 40, 20, 80))
db.text((bx, by), "ZUPCO", font=f_brow, fill=(0, 122, 61, 255))
brow.save(f"{OUT_DIR}/front_brow_zupco.png")
print("Saved front_brow_zupco.png")

# ==============================================================================
# 4. AMBER LED DESTINATION SIGN (2048x320 RGB - Dot-Matrix Glowing Amber)
# ==============================================================================
led = Image.new("RGB", (2048, 320), (8, 9, 10))
dl = ImageDraw.Draw(led)
# Subtle dark LED matrix grid background
for gy in range(8, 312, 10):
    for gx in range(16, 2032, 10):
        dl.ellipse([gx, gy, gx + 4, gy + 4], fill=(18, 15, 10))

# Render crisp bold text onto mask, then sample onto LED dots for authentic dot-matrix glow!
mask_img = Image.new("L", (2048, 320), 0)
dm = ImageDraw.Draw(mask_img)
f_num = ImageFont.truetype(FONT_ANTON, 215)
f_dest = ImageFont.truetype(FONT_BEBAS, 210)

# Centered route number "42" + "HARARE CBD - HIGHFIELD"
nb = dm.textbbox((0, 0), "42", font=f_num)
db_led = dm.textbbox((0, 0), "HARARE CBD - HIGHFIELD", font=f_dest)
total_w = (nb[2] - nb[0]) + 70 + (db_led[2] - db_led[0])
start_x = (2048 - total_w) // 2
dm.text((start_x, 30), "42", font=f_num, fill=255)
sep_x = start_x + (nb[2] - nb[0]) + 28
dm.rectangle([sep_x, 52, sep_x + 12, 268], fill=210)
dm.text((sep_x + 42, 46), "HARARE CBD - HIGHFIELD", font=f_dest, fill=255)

mask_arr = np.array(mask_img)
# Draw glowing amber LED dots where mask is lit
for gy in range(10, 310, 10):
    for gx in range(16, 2032, 10):
        val = mask_arr[gy + 2, gx + 2]
        if val > 90:
            # Bright warm amber-gold LED core
            dl.ellipse([gx - 1, gy - 1, gx + 6, gy + 6], fill=(255, 165, 15))
            dl.ellipse([gx + 1, gy + 1, gx + 4, gy + 4], fill=(255, 225, 110))

# Slight bloom pass blended over LED board
bloom = led.filter(ImageFilter.GaussianBlur(radius=4))
led_final = Image.blend(led, bloom, alpha=0.35)
# Re-sharpen crisp LED cores on top
led_arr = np.maximum(np.array(led), np.array(led_final))
Image.fromarray(led_arr).save(f"{OUT_DIR}/led_sign.png")
print("Saved led_sign.png")

# ==============================================================================
# 5. AUTHENTIC ZIMBABWE LICENSE PLATES: AFC 2841 (White Front, Yellow Rear)
# ==============================================================================
def make_zw_plate(bg_color, filename):
    p = Image.new("RGB", (1024, 256), bg_color)
    dp = ImageDraw.Draw(p)
    # Outer black border + thin inner embossed frame
    dp.rounded_rectangle([8, 8, 1015, 247], radius=16, outline=(18, 20, 22), width=10)
    # Small Zimbabwe flag badge on left (green, gold, red, black, red, gold, green + white triangle)
    fx0, fy0, fw, fh = 34, 42, 108, 104
    stripes = [
        (0, 122, 61), (244, 196, 48), (206, 17, 38),
        (15, 15, 15), (206, 17, 38), (244, 196, 48), (0, 122, 61)
    ]
    sh = fh / 7.0
    for i, sc in enumerate(stripes):
        dp.rectangle([fx0, int(fy0 + i * sh), fx0 + fw, int(fy0 + (i + 1) * sh)], fill=sc)
    dp.polygon([(fx0, fy0), (fx0 + 48, fy0 + fh // 2), (fx0, fy0 + fh)], fill=(250, 250, 250), outline=(15, 15, 15))
    dp.ellipse([fx0 + 10, fy0 + fh // 2 - 12, fx0 + 30, fy0 + fh // 2 + 12], fill=(206, 17, 38))
    dp.rectangle([fx0, fy0, fx0 + fw, fy0 + fh], outline=(20, 20, 20), width=3)

    f_zw = ImageFont.truetype(FONT_DMSANS, 46)
    dp.text((fx0 + 18, fy0 + fh + 14), "ZW", font=f_zw, fill=(18, 20, 22))

    # Registration text: AFC 2841
    f_reg = ImageFont.truetype(FONT_ANTON, 176)
    reg_txt = "AFC 2841"
    rb = dp.textbbox((0, 0), reg_txt, font=f_reg)
    rw = rb[2] - rb[0]
    rh = rb[3] - rb[1]
    rx = 165 + (830 - rw) // 2
    ry = (256 - rh) // 2 - rb[1] - 4
    dp.text((rx, ry), reg_txt, font=f_reg, fill=(14, 16, 18))
    p.save(f"{OUT_DIR}/{filename}")
    print(f"Saved {filename}")

make_zw_plate((246, 247, 244), "plate_front.png")
make_zw_plate((244, 198, 42), "plate_rear.png")

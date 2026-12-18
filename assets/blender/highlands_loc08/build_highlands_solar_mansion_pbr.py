"""LOC-08 Builder 1: Highlands Fortified Solar Mansion (3m electric durawall, gatehouse, PV roof, leaf-card foliage).
Exports: assets/models/highlands_loc08/highlands_solar_mansion.glb (<= 2.5 MB)
Preview: 01_solar_mansion_durawall.png (960x540 Cycles AgX, 24 samples, denoised)
"""
import argparse
import math
import os
import sys
import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import highlands_pbr_common as C


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--out", required=True)
    p.add_argument("--preview", default="")
    p.add_argument("--samples", type=int, default=24)
    return p.parse_args(argv)


def build_solar_mansion() -> None:
    C.clear_scene()
    root = bpy.data.objects.new("HighlandsSolarMansionRoot", None)
    bpy.context.collection.objects.link(root)

    # Materials (using repo Harare PBR textures downscaled to compact JPEGs + procedural PBR)
    mat_plaster = C.make_repo_pbr_mat(
        "MansionPlaster", "facades/modern_concrete", uv_scale=(2.0, 2.0, 1.0),
        tint=(0.94, 0.91, 0.85, 1.0), tint_fac=0.58, roughness_mult=1.08, normal_strength=0.45, tex_size=384,
    )
    mat_durawall = C.make_repo_pbr_mat(
        "DurawallPlaster", "facades/modern_concrete", uv_scale=(1.5, 1.5, 1.0),
        tint=(0.82, 0.78, 0.71, 1.0), tint_fac=0.48, roughness_mult=1.15, normal_strength=0.55, tex_size=384,
    )
    mat_sandstone = C.make_repo_pbr_mat(
        "HighlandsSandstone", "facades/sandstone", uv_scale=(1.2, 1.2, 1.0),
        roughness_mult=1.05, normal_strength=0.85, tex_size=384,
    )
    mat_brick = C.make_repo_pbr_mat(
        "GatehouseBrick", "facades/brick_terracotta", uv_scale=(1.6, 1.6, 1.0),
        roughness_mult=1.0, normal_strength=0.8, tex_size=384,
    )
    mat_pavers = C.make_repo_pbr_mat(
        "DrivewayPavers", "harare_sidewalk_slabs", uv_scale=(2.2, 2.2, 1.0),
        albedo_file="plaza_albedo.jpg", normal_file="plaza_normal.jpg", rough_file="plaza_roughness.jpg",
        roughness_mult=1.0, normal_strength=0.75, tex_size=384,
    )
    mat_kerb = C.make_repo_pbr_mat(
        "CompoundKerb", "kerb_stone", uv_scale=(1.5, 1.5, 1.0),
        roughness_mult=1.0, normal_strength=0.65, tex_size=384, use_rough_map=False,
    )
    mat_lawn = C.make_repo_pbr_mat(
        "HighlandsLawn", "grass_highveld", uv_scale=(3.0, 3.0, 1.0),
        tint=(0.24, 0.42, 0.16, 1.0), tint_fac=0.35, roughness_mult=1.1, normal_strength=0.45,
        tex_size=384, use_rough_map=False,
    )
    mat_roof = C.make_repo_pbr_mat(
        "ConcealedRoof", "facades/roof_concrete", uv_scale=(2.0, 2.0, 1.0),
        tint=(0.28, 0.30, 0.32, 1.0), tint_fac=0.4, roughness_mult=1.0, normal_strength=0.5,
        tex_size=384, use_rough_map=False,
    )
    mat_solar = C.make_solar_panel_mat("MansionMonoSolarPV")
    mat_timber = C.make_timber_plank_mat("MansionMukwaTimber", base_rgb=(0.36, 0.20, 0.10), roughness=0.44, seed=19)
    mat_glass = C.make_clear_glass_mat("MansionClearGlass", tint=(0.82, 0.92, 0.96, 1.0), alpha=0.22, roughness=0.05)
    mat_steel = C.make_solid_pbr_mat("CharcoalSteel", (0.11, 0.12, 0.14, 1.0), roughness=0.36, metallic=0.82)
    mat_galv = C.make_solid_pbr_mat("GalvanizedPost", (0.64, 0.67, 0.70, 1.0), roughness=0.32, metallic=0.88)
    mat_wire = C.make_solid_pbr_mat("ElectricFenceWire", (0.78, 0.82, 0.85, 1.0), roughness=0.22, metallic=0.95)
    mat_insulator = C.make_solid_pbr_mat("FenceBobbinBlack", (0.04, 0.04, 0.05, 1.0), roughness=0.35, metallic=0.05)
    mat_jojo = C.make_solid_pbr_mat("JoJoTankGreen", (0.08, 0.28, 0.14, 1.0), roughness=0.42, metallic=0.05)
    mat_interior_glow = C.make_solid_pbr_mat(
        "MansionInteriorWarm", (0.28, 0.22, 0.16, 1.0), roughness=0.72,
        emission=(0.95, 0.72, 0.42, 1.0), emission_strength=0.45,
    )
    mat_sconce = C.make_solid_pbr_mat(
        "WarmSconceGlow", (1.0, 0.90, 0.68, 1.0), roughness=0.2,
        emission=(1.0, 0.82, 0.48, 1.0), emission_strength=4.5,
    )
    mat_warning = C.make_signage_mat(
        "ElectricFenceWarning",
        ["DANGER", "ELECTRIC FENCE", "HIGH VOLTAGE"],
        bg_rgb=(0.94, 0.76, 0.08),
        fg_rgb=(0.05, 0.05, 0.05),
        border_rgb=(0.05, 0.05, 0.05),
        w=256, h=192,
    )
    mat_bark = C.make_solid_pbr_mat("MsasaBark", (0.20, 0.15, 0.11, 1.0), roughness=0.88)
    mat_msasa = C.make_leaf_card_mat("MsasaLeafCard", leaf_rgb=(0.15, 0.32, 0.11), seed=21)
    mat_jacaranda = C.make_leaf_card_mat(
        "JacarandaLeafCard", leaf_rgb=(0.14, 0.30, 0.13), blossom_rgb=(0.46, 0.34, 0.72), seed=33
    )

    # -------------------------------------------------------------------------
    # 1. Compound Ground Plinth, Paved Driveway & Manicured Highlands Lawn
    # Compound footprint: X in [-16, 16] (32m), Y in [-13, 13] (26m)
    # South gate faces -Y (Godot +Z). Mansion centered at (0, +4.2).
    # -------------------------------------------------------------------------
    C.add_box("CompoundLawnBase", (0.0, 0.0, -0.06), (31.6, 25.6, 0.12), mat_lawn, uv_scale=0.25, parent=root)
    # Paved driveway & motor court (center & south entry)
    C.add_box("MotorCourtPavers", (-1.0, -6.2, 0.015), (14.5, 13.0, 0.03), mat_pavers, uv_scale=0.35, parent=root)
    C.add_box("EastServiceWalk", (11.2, 1.5, 0.015), (7.6, 20.0, 0.03), mat_pavers, uv_scale=0.35, parent=root)
    # Kerb borders along motor court
    C.add_box("DriveKerbWest", (-8.35, -6.2, 0.07), (0.24, 13.0, 0.14), mat_kerb, bevel=0.02, parent=root)
    C.add_box("DriveKerbEast", (6.35, -8.5, 0.07), (0.24, 8.4, 0.14), mat_kerb, bevel=0.02, parent=root)

    # -------------------------------------------------------------------------
    # 2. 3m Plastered Brick/Stone Perimeter Durawall + 6-Strand Electric Fence
    # -------------------------------------------------------------------------
    def build_durawall_run(tag: str, x0: float, y0: float, x1: float, y1: float, plaques: int = 2) -> None:
        dx, dy = x1 - x0, y1 - y0
        length = math.hypot(dx, dy)
        ang = math.atan2(dy, dx)
        mx, my = (x0 + x1) * 0.5, (y0 + y1) * 0.5
        # Sandstone base plinth (0.55m), plastered wall body (2.35m), coping cap (0.14m) => total 3.04m
        C.add_box(f"{tag}_Plinth", (mx, my, 0.275), (length, 0.42, 0.55), mat_sandstone, rot=(0, 0, ang), bevel=0.02, parent=root)
        C.add_box(f"{tag}_Body", (mx, my, 1.725), (length, 0.32, 2.35), mat_durawall, rot=(0, 0, ang), parent=root)
        C.add_box(f"{tag}_Coping", (mx, my, 2.97), (length + 0.08, 0.46, 0.14), mat_kerb, rot=(0, 0, ang), bevel=0.02, parent=root)

        # Piers & angled electric-fence insulator brackets every ~3.2m
        n_bays = max(2, int(round(length / 3.2)))
        ux, uy = dx / length, dy / length
        nx, ny = -uy, ux  # perpendicular
        for i in range(n_bays + 1):
            t = i / n_bays
            px, py = x0 + dx * t, y0 + dy * t
            C.add_box(f"{tag}_Pier_{i}", (px, py, 1.54), (0.52, 0.52, 3.08), mat_sandstone, rot=(0, 0, ang), bevel=0.02, parent=root)
            C.add_box(f"{tag}_PierCap_{i}", (px, py, 3.13), (0.60, 0.60, 0.10), mat_kerb, rot=(0, 0, ang), bevel=0.015, parent=root)
            # Electric fence galvanized upright + angled upper arm (height 3.05 -> 3.92m)
            C.add_box(f"{tag}_FencePost_{i}", (px, py, 3.50), (0.045, 0.045, 0.88), mat_galv, rot=(0, 0, ang), parent=root)
            # 6 black insulator bobbins along post
            for si in range(6):
                sz = 3.16 + si * 0.14
                C.add_box(f"{tag}_Bob_{i}_{si}", (px, py, sz), (0.06, 0.075, 0.032), mat_insulator, rot=(0, 0, ang), parent=root)

        # 6 taut energized electric-fence strands running end-to-end
        for si in range(6):
            sz = 3.16 + si * 0.14
            C.add_tube_between(f"{tag}_Strand_{si}", (x0, y0, sz), (x1, y1, sz), 0.008, mat_wire, segments=4, parent=root)

        # High-voltage yellow warning plaques facing outward
        for pi in range(plaques):
            t = (pi + 0.5) / plaques
            wx, wy = x0 + dx * t - nx * 0.19, y0 + dy * t - ny * 0.19
            C.add_box(
                f"{tag}_WarnPlaque_{pi}", (wx, wy, 3.45), (0.34, 0.025, 0.24),
                mat_warning, rot=(0, 0, ang), fit_uv=True, parent=root,
            )

    # South durawall split around 6.4m motorized driveway gate (X in [-4.2, +2.2])
    build_durawall_run("Durawall_SouthWest", -16.0, -13.0, -4.4, -13.0, plaques=2)
    build_durawall_run("Durawall_SouthEast", 2.4, -13.0, 16.0, -13.0, plaques=2)
    # West, North, East perimeter walls (East wall leaves a 3.6m access gateway at Y in [-9.5, -5.9] toward Genset House)
    build_durawall_run("Durawall_West", -16.0, -13.0, -16.0, 13.0, plaques=3)
    build_durawall_run("Durawall_North", -16.0, 13.0, 16.0, 13.0, plaques=3)
    build_durawall_run("Durawall_EastSouth", 16.0, -13.0, 16.0, -9.5, plaques=1)
    build_durawall_run("Durawall_EastNorth", 16.0, -5.5, 16.0, 13.0, plaques=2)

    # -------------------------------------------------------------------------
    # 3. Motorized Steel Sliding Driveway Gate & Brick Guardhouse Kiosk
    # -------------------------------------------------------------------------
    # Heavy gate piers
    for gx, gname in [(-4.4, "GatePierW"), (2.4, "GatePierE")]:
        C.add_box(gname, (gx, -13.0, 1.72), (0.85, 0.85, 3.44), mat_sandstone, bevel=0.03, parent=root)
        C.add_box(f"{gname}_Lamp", (gx, -13.0, 3.62), (0.34, 0.34, 0.32), mat_sconce, bevel=0.02, parent=root)
    # Sliding gate (partially open by 2.4m so players/vehicles can also see the motor track & enter freely)
    C.add_box("GateTrackRail", (-1.0, -12.65, 0.03), (12.8, 0.14, 0.06), mat_steel, parent=root)
    gate_cx = -3.8  # slid left so driveway opening x in [-0.6, 2.2] is walkable
    C.add_box("SlidingGateFrameTop", (gate_cx, -12.65, 2.65), (6.4, 0.12, 0.12), mat_steel, bevel=0.015, parent=root)
    C.add_box("SlidingGateFrameBot", (gate_cx, -12.65, 0.20), (6.4, 0.12, 0.16), mat_steel, bevel=0.015, parent=root)
    C.add_box("SlidingGateLowerPanel", (gate_cx, -12.65, 0.82), (6.2, 0.06, 1.12), mat_steel, parent=root)
    for bi in range(18):
        bx = gate_cx - 2.95 + bi * 0.345
        C.add_box(f"GatePicket_{bi}", (bx, -12.65, 1.96), (0.045, 0.045, 1.28), mat_steel, parent=root)
    # Electric gate motor housing + rack + intercom pedestal
    C.add_box("GateMotorUnit", (-5.2, -12.15, 0.34), (0.48, 0.38, 0.56), mat_steel, bevel=0.02, parent=root)
    C.add_box("IntercomPedestal", (3.25, -13.55, 0.68), (0.24, 0.24, 1.36), mat_steel, bevel=0.015, parent=root)
    C.add_box("IntercomScreen", (3.25, -13.68, 1.16), (0.14, 0.03, 0.20), mat_sconce, parent=root)

    # Guardhouse Kiosk (east of gate at X=5.0, Y=-11.1)
    C.add_box("GuardhouseBase", (5.0, -11.0, 0.08), (3.6, 3.2, 0.16), mat_kerb, parent=root)
    C.add_box("GuardhouseWalls", (5.0, -11.0, 1.48), (3.2, 2.8, 2.64), mat_brick, bevel=0.02, parent=root)
    C.add_box("GuardhouseWindow", (5.0, -12.42, 1.72), (1.85, 0.06, 1.05), mat_glass, parent=root)
    C.add_box("GuardhouseWinFrame", (5.0, -12.43, 1.18), (1.96, 0.12, 0.08), mat_steel, parent=root)
    C.add_box("GuardhouseRoof", (5.0, -11.0, 2.96), (4.1, 3.7, 0.26), mat_roof, bevel=0.03, parent=root)
    C.add_box("GuardhouseFascia", (5.0, -11.0, 2.86), (4.16, 3.76, 0.10), mat_steel, parent=root)
    # CCTV Security Pole + Bullet Camera at SW guard corner
    C.add_cylinder("CCTVPole", (3.2, -12.1, 2.1), 0.055, 4.2, mat_galv, segments=8, parent=root)
    C.add_box("CCTVCamHousing", (3.2, -12.38, 4.05), (0.14, 0.36, 0.14), mat_plaster, rot=(math.radians(-18), 0, 0), bevel=0.02, parent=root)

    # -------------------------------------------------------------------------
    # 4. Double-Storey Luxury Harare Solar-Roofed Mansion (16m x 11.5m x 7.4m)
    # Centered at X=-0.5, Y=+4.2 (south facade at Y=-1.55)
    # -------------------------------------------------------------------------
    mx, my = -0.5, 4.2
    # Raised sandstone podium & veranda deck
    C.add_box("MansionPodium", (mx, my - 0.5, 0.20), (17.2, 13.4, 0.40), mat_sandstone, bevel=0.03, parent=root)
    C.add_box("VerandaTimberDeck", (mx - 1.2, my - 6.3, 0.41), (10.5, 3.2, 0.08), mat_timber, uv_scale=0.4, parent=root)
    # Wide front entry steps
    for si in range(3):
        C.add_box(f"EntryStep_{si}", (mx + 3.2, my - 7.35 - si * 0.34, 0.33 - si * 0.11), (3.4, 0.36, 0.12), mat_kerb, bevel=0.015, parent=root)

    # Ground-floor architectural volumes (west lounge wing, central foyer, east stone wing)
    C.add_box("GF_MainBody", (mx, my + 0.4, 2.05), (15.6, 10.2, 3.30), mat_plaster, bevel=0.03, parent=root)
    C.add_box("GF_EastStoneFeature", (mx + 5.6, my - 4.75, 3.85), (4.6, 0.72, 6.90), mat_sandstone, bevel=0.03, parent=root)
    C.add_box("GF_WestStonePier", (mx - 7.55, my - 4.75, 2.05), (1.1, 0.82, 3.30), mat_sandstone, bevel=0.03, parent=root)
    # Recessed crystal-clear living room sliding glass facade + warm backlit interior room behind glass
    C.add_box("GF_InteriorBackglow", (mx - 2.2, my - 4.55, 1.95), (8.2, 0.20, 2.75), mat_interior_glow, parent=root)
    C.add_box("GF_SlidingGlass", (mx - 2.2, my - 4.74, 1.95), (8.4, 0.06, 2.82), mat_glass, parent=root)
    # Bronze-charcoal aluminum mullions
    for mi in range(5):
        m_x = (mx - 6.35) + mi * 2.08
        C.add_box(f"GF_Mullion_{mi}", (m_x, my - 4.76, 1.95), (0.08, 0.14, 2.86), mat_steel, parent=root)
    C.add_box("GF_GlassHeader", (mx - 2.2, my - 4.76, 3.38), (8.55, 0.18, 0.12), mat_steel, parent=root)

    # Veranda Timber Pergola Beams & Steel Columns
    C.add_box("PergolaBeamFront", (mx - 2.2, my - 7.65, 3.46), (9.6, 0.20, 0.24), mat_steel, bevel=0.02, parent=root)
    for cx in [mx - 6.8, mx - 2.2, mx + 2.4]:
        C.add_box(f"PergolaCol_{cx:.1f}", (cx, my - 7.65, 1.94), (0.20, 0.20, 3.02), mat_steel, bevel=0.015, parent=root)
    for ri in range(13):
        rx = (mx - 6.6) + ri * 0.74
        C.add_box(f"PergolaRafter_{ri}", (rx, my - 6.2, 3.54), (0.08, 3.1, 0.16), mat_timber, parent=root)

    # Double-Height Entry Portico & Pivot Door
    C.add_box("PivotDoorTimber", (mx + 3.2, my - 4.76, 1.88), (1.75, 0.12, 2.85), mat_timber, bevel=0.02, parent=root)
    C.add_box("PivotDoorHandle", (mx + 2.65, my - 4.86, 1.55), (0.05, 0.08, 1.35), mat_galv, parent=root)
    C.add_box("PorticoCanopy", (mx + 3.2, my - 5.95, 3.68), (3.8, 2.4, 0.22), mat_steel, bevel=0.02, parent=root)

    # Upper Storey + Cantilevered Concrete Balcony Slab & Glass Balustrade
    C.add_box("UF_CantileverSlab", (mx - 0.6, my - 1.2, 3.82), (16.4, 13.8, 0.36), mat_plaster, bevel=0.03, parent=root)
    C.add_box("UF_MainVolume", (mx - 0.8, my + 0.6, 5.56), (14.8, 9.6, 3.12), mat_plaster, bevel=0.03, parent=root)
    # Upper-floor warm bedroom glass doors & recessed terrace
    C.add_box("UF_InteriorGlow", (mx - 1.8, my - 4.05, 5.45), (9.2, 0.20, 2.65), mat_interior_glow, parent=root)
    C.add_box("UF_SlidingGlass", (mx - 1.8, my - 4.24, 5.45), (9.4, 0.06, 2.70), mat_glass, parent=root)
    for mi in range(5):
        C.add_box(f"UF_Mullion_{mi}", ((mx - 6.4) + mi * 2.3, my - 4.26, 5.45), (0.08, 0.14, 2.74), mat_steel, parent=root)
    # Cantilevered balcony glass balustrade & handrail (Y = my - 7.95)
    bal_y = my - 7.95
    C.add_box("BalconyGlassFront", (mx - 1.4, bal_y, 4.54), (13.6, 0.04, 1.08), mat_glass, parent=root)
    C.add_box("BalconyHandrailFront", (mx - 1.4, bal_y, 5.10), (13.7, 0.08, 0.06), mat_steel, bevel=0.01, parent=root)
    for pi in range(8):
        px = (mx - 8.1) + pi * 1.92
        C.add_box(f"BalconyPost_{pi}", (px, bal_y, 4.54), (0.055, 0.055, 1.12), mat_steel, parent=root)
    # Warm vertical timber privacy louver screen on upper west wing
    for li in range(11):
        lx = (mx - 8.2) + li * 0.26
        C.add_box(f"UpperTimberLouver_{li}", (lx, my - 5.2, 5.52), (0.07, 0.22, 3.05), mat_timber, parent=root)

    # Rooftop Fascia Parapet & Flat Concealed Roof Slab
    C.add_box("RoofSlabMain", (mx - 0.5, my + 0.1, 7.22), (16.8, 12.2, 0.26), mat_roof, bevel=0.03, parent=root)
    C.add_box("RoofFasciaTrim", (mx - 0.5, my + 0.1, 7.36), (16.95, 12.35, 0.14), mat_steel, bevel=0.02, parent=root)

    # -------------------------------------------------------------------------
    # 5. Rooftop Angled Monocrystalline PV Solar Arrays (24 Panels + Racking)
    # Tilted north (+Y in Blender = north in Harare Southern Hemisphere for max winter sun!)
    # Also include a prominent south-facing pitched bank so both angles showcase PV arrays
    # -------------------------------------------------------------------------
    tilt_rad = math.radians(-18.0)  # angled facing south-west/north showcase
    panel_w, panel_d, panel_t = 1.12, 1.85, 0.055
    for row_idx, ry in enumerate([my - 3.0, my + 0.2, my + 3.4]):
        # Longitudinal aluminum racking rails
        C.add_box(f"SolarRailA_{row_idx}", (mx - 0.5, ry - 0.45, 7.52), (13.4, 0.07, 0.07), mat_galv, parent=root)
        C.add_box(f"SolarRailB_{row_idx}", (mx - 0.5, ry + 0.45, 7.82), (13.4, 0.07, 0.07), mat_galv, parent=root)
        for col_idx in range(8):
            px = (mx - 6.4) + col_idx * 1.68
            C.add_box(
                f"SolarPanel_R{row_idx}_C{col_idx}",
                (px, ry, 7.72),
                (panel_w, panel_d, panel_t),
                mat_solar,
                rot=(tilt_rad, 0.0, 0.0),
                fit_uv=True,
                parent=root,
            )
            # Support strut legs
            C.add_box(f"SolarLeg_{row_idx}_{col_idx}", (px, ry + 0.55, 7.56), (0.06, 0.06, 0.46), mat_galv, parent=root)

    # Solar Inverter Combiner Box + Dual Green 5000L JoJo Borehole Tanks on Rear West Stand
    C.add_box("RoofSolarCombiner", (mx + 6.9, my + 4.4, 7.75), (0.75, 0.45, 0.85), mat_galv, bevel=0.02, parent=root)
    # JoJo Water Tank Stand (NW yard at X=-12.2, Y=9.2)
    C.add_box("JoJoStandDeck", (-12.2, 9.2, 2.25), (4.6, 2.5, 0.14), mat_steel, parent=root)
    for sx in [-14.3, -10.1]:
        for sy in [8.1, 10.3]:
            C.add_box(f"JoJoLeg_{sx:.0f}_{sy:.0f}", (sx, sy, 1.12), (0.14, 0.14, 2.24), mat_steel, parent=root)
    for ti, tx in enumerate([-13.3, -11.1]):
        C.add_cylinder(f"JoJoTank_{ti}", (tx, 9.2, 3.45), 0.98, 2.25, mat_jojo, segments=16, parent=root)
        C.add_cylinder(f"JoJoLid_{ti}", (tx, 9.2, 4.62), 0.32, 0.14, mat_steel, segments=10, parent=root)

    # Architectural exterior wall sconces
    for sx in [mx - 7.55, mx + 4.2, mx + 7.2]:
        C.add_box(f"FacadeSconce_{sx:.1f}", (sx, my - 5.15, 2.45), (0.16, 0.14, 0.34), mat_sconce, bevel=0.015, parent=root)

    # -------------------------------------------------------------------------
    # 6. Leaf-Card Msasa & Jacaranda Trees (NO spheres/cones!)
    # -------------------------------------------------------------------------
    C.add_leaf_card_tree("MsasaTree_SW", (-12.4, -7.8, 0.0), mat_bark, mat_msasa, height=6.4, canopy_radius=2.9, seed=101, parent=root)
    C.add_leaf_card_tree("JacarandaTree_SE", (11.8, -8.8, 0.0), mat_bark, mat_jacaranda, height=6.8, canopy_radius=3.1, seed=202, parent=root)
    C.add_leaf_card_tree("MsasaTree_NW", (-12.6, 3.4, 0.0), mat_bark, mat_msasa, height=7.2, canopy_radius=3.2, seed=303, parent=root)
    C.add_leaf_card_tree("JacarandaTree_NE", (12.8, 9.2, 0.0), mat_bark, mat_jacaranda, height=6.6, canopy_radius=2.8, seed=404, parent=root)


def main() -> None:
    args = parse_args()
    build_solar_mansion()
    C.export_glb(args.out)
    if args.preview:
        C.render_cycles_agx_preview(
            out_png=args.preview,
            cam_loc=(-16.2, -22.5, 7.6),
            target_loc=(0.5, 1.2, 3.6),
            lens=30.0,
            night_mode=False,
            samples=args.samples,
            extra_lights=[
                {"loc": (-2.0, -3.2, 2.4), "energy": 240.0, "color": (1.0, 0.80, 0.48)},
            ],
        )


if __name__ == "__main__":
    main()

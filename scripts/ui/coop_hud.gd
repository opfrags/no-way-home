extends CanvasLayer
class_name CoopHUD
## =============================================================================
## No Way Home — CoopHUD (SYS-02)
## Displays active character(s), Harare district banner, ZRP heat stars (0-5),
## and current mission objective in solo or 2-player split-screen co-op.
## =============================================================================

@onready var district_label: Label = $TopBar/DistrictLabel
@onready var objective_label: Label = $TopBar/ObjectiveLabel
@onready var heat_label: Label = $TopBar/HeatLabel
@onready var crew_label: Label = $BottomBar/CrewLabel

func set_district_name(dname: String) -> void:
	if district_label != null:
		district_label.text = dname.to_upper()

func set_objective_text(text: String) -> void:
	if objective_label != null:
		objective_label.text = text

func set_heat_level(stars: int) -> void:
	if heat_label != null:
		var clamped := clampi(stars, 0, 5)
		heat_label.text = "ZRP HEAT: " + ("*".repeat(clamped) if clamped > 0 else "CLEAR")

func set_crew_status(p1: String, p2: String = "") -> void:
	if crew_label != null:
		crew_label.text = ("P1: %s | P2: %s" % [p1.capitalize(), p2.capitalize()]) if p2 != "" else ("ACTIVE: %s [TAB TO SWITCH]" % p1.capitalize())

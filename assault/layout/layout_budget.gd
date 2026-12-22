@tool
class_name LayoutBudget
extends Resource
## The owner-editable limits a layout is linted against (Phase 15 t8, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.9). An
## `AssaultLayout.budget`; a layout with none is linted against a default `LayoutBudget.new()`. Flat apart from the allowlists,
## the class groups and the per-section peaks. `@tool` because the editor-side lint and dock call its methods.

## L1: the longest route (s).
@export var max_route_seconds: float = 60.0
## L2 / L3: how far (px) beyond its hull extent point 0 / the last point must lie outside the view.
@export var edge_margin: float = 16.0
## L3: the slowest final leg (px/s) an author may draw. (L8 / L10's exit overrun uses the runtime's own floor,
## `LayoutLint.FOLLOWER_MIN_EXIT_SPEED`.)
@export var min_exit_speed: float = 120.0
## L6: a firing ship's centre stays this far (px) inside the view frame.
@export var fire_margin: float = 24.0
## L6 / L9: the sampling step (s) of a swept check (one physics tick at 60 Hz).
@export var sweep_step: float = 1.0 / 60.0
## L7: root classes (the scene's root script's `class_name` or any base's) that may spawn with `LayoutMotion.OWN`. The heavy
## emplacement (`heavy_emplacement.tscn`) has no class of its own: its root script is `DefenseTurret`'s, so that entry covers it;
## the jammer variants (`sector_jammer.tscn`, `pulsed_jammer.tscn`) are `JammingStructure`s.
@export var own_allowlist: Array[StringName] = [
	&"SpaceFortress", &"Dreadnought", &"TurretGroup", &"LaserFence", &"JammingStructure", &"DefenseTurret", &"LaserRay",
]
## L8 (b): OWN classes allowed in an ENEMIES_CLEARED section (their tails are checked by `test_layout_boss_tails.gd`, t20b).
@export var cleared_own_allowlist: Array[StringName] = [&"SpaceFortress"]
## L10: `{ group: [root classes] }`. A ship counts in the first group one of its classes is listed in.
@export var class_groups: Dictionary = {
	&"fighters": [&"Fighter", &"GatlingInterceptor"],
	&"drones": [&"SwarmDrone", &"RazorDrone"],
	&"specialists": [&"Sniper", &"RamCorvette", &"Bomber", &"MissileCorvette", &"SupportShip", &"MineLayer",
			&"HackerFrigate", &"TwinLaserDrone", &"LaserTender"],
	&"heavies": [&"HeavyGunship", &"Carrier"],
}
## L10: `{ section_name: { group: ceiling } }`, the most ships of a group alive at once. A section not listed is not checked;
## a group missing from a listed section has ceiling 0.
@export var peak: Dictionary = {}


## The L10 group of a ship whose root classes are `classes`, or &"" (not counted).
func group_of(classes: Array) -> StringName:
	for group in class_groups:
		for cls in class_groups[group]:
			if classes.has(StringName(cls)):
				return StringName(group)
	return &""


## L10's ceiling for `group` in `section`: INF for a section `peak` does not list, 0 for a group its entry does not list.
func ceiling(section: StringName, group: StringName) -> float:
	var entry: Variant = peak.get(section, peak.get(String(section), null))
	if not (entry is Dictionary):
		return INF
	var d := entry as Dictionary
	return float(d.get(group, d.get(String(group), 0.0)))

## One line of an `EncounterDefinition`: a scene, how many of it, and the squad they share
## (docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.7). Code-built immutable data, like `WaveBuilder`'s: nothing writes to
## an entry after `EncounterCatalog` builds it.
class_name EncounterEntry
extends RefCounted

var scene: PackedScene
var count: int = 1
## Non-empty: every member of every entry with this key in one encounter shares one `SquadController`, set as
## `node.squad` before `add_child()`.
var squad: StringName = &""
## Where a DYNAMIC / EVENT member is placed (§2.10); an AMBIENT member always spawns on the anchor.
var relative_to: int = SpawnPlacement.RelativeTo.ANCHOR
var distance: float = 0.0
var spread_deg: float = 30.0
## AMBIENT only: the global draw order over every ambient entry (§2.8), so the hub's seeds never move.
var order: int = -1


func _init(p_scene: PackedScene = null, p_count: int = 1, p_squad: StringName = &"", p_order: int = -1) -> void:
	scene = p_scene
	count = p_count
	squad = p_squad
	order = p_order


## How many members this entry adds: a `TwinLaserPairSpawn` entry adds two drones per spawner.
func member_count() -> int:
	return count * (2 if EncounterCatalog.is_twin_spawn(scene) else 1)

## What an encounter is: its entries, where its anchor is and how its members pursue, search and give up
## (docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.7). Code-built immutable data (the `WaveBuilder` precedent, never a
## hand-written nested `.tres`): nothing writes to a definition after `EncounterCatalog` builds it.
class_name EncounterDefinition
extends RefCounted

## Append-only.
enum Kind { AMBIENT, DYNAMIC, EVENT }

var id: StringName = &""
var kind: int = Kind.AMBIENT
var entries: Array[EncounterEntry] = []
## AMBIENT: the fixed world point every member patrols.
var anchor: Vector2 = Vector2.ZERO
## DYNAMIC / EVENT: where the anchor is placed (`SpawnPlacement.RelativeTo`, §2.10).
var anchor_rule: int = SpawnPlacement.RelativeTo.PLAYER_AHEAD
var anchor_distance: float = 0.0
var anchor_spread_deg: float = 40.0
## The definition's leash (0 = none); an encounter instance may widen it (`Encounter.leash_for_placement()`).
var leash_radius: float = 0.0
var track_grace: float = 0.0
var search_seconds: float = 0.0
## AMBIENT: seconds before a destroyed group returns (0 = never).
var respawn_seconds: float = 0.0
## DYNAMIC: the weight of this definition in the roll.
var weight: float = 1.0
var engage_on_spawn: bool = false
## DYNAMIC: the encounter this one summons once when its formation breaks (`EncounterDirector.request_reinforcement()`, Phase 14 t10);
## null = none. A reinforcement is never in the roll and joins the summoning encounter.
var reinforcement: EncounterDefinition = null
## True: a member spawned by a reinforcement request is placed already fighting (`start_engaged` on its brain, its `patrol_anchor` its own
## spawn point), not inbound or idle.
var start_engaged: bool = false
## The farthest an anchor / reinforcement may be placed from the player (0 = the director's `anchor_max_player_distance`).
var max_from_player: float = 0.0


## The sum of `EncounterCatalog.threat_of(entry.scene) x entry.count` (a twin spawner already counts its two drones).
func threat() -> int:
	var total := 0
	for e: EncounterEntry in entries:
		total += EncounterCatalog.threat_of(e.scene) * e.count
	return total


## How many ships the definition puts in the world (a twin spawner is two drones).
func member_count() -> int:
	var total := 0
	for e: EncounterEntry in entries:
		total += e.member_count()
	return total


## The largest `EncounterCatalog.reach_of()` over the entries' scenes: the reach an anchor is validated with (§2.10).
func reach() -> float:
	var best := 0.0
	for e: EncounterEntry in entries:
		best = maxf(best, EncounterCatalog.reach_of(e.scene))
	return best


## Every entry's scene, in entry order.
func scenes() -> Array[PackedScene]:
	var out: Array[PackedScene] = []
	for e: EncounterEntry in entries:
		out.append(e.scene)
	return out

## The encounter tables and the per-scene numbers the director budgets with (docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md
## §2.6-§2.8). Static only: the definitions are code-built immutable data (the `WaveBuilder` precedent), never a hand-written
## nested `.tres`. A scene's numbers are read **off-tree**, once per scene per run (instantiate, read `config`, `free()`,
## cache by `resource_path`); the config is read first because an off-tree instance never runs `_ready()`, so a brain export
## a root copies from its config there (the swarm and razor drones) would still hold its script default.
##
## Scenes are loaded by path at call time, never preloaded here, so nothing an enemy scene references can close a load
## cycle through the catalog.
class_name EncounterCatalog
extends RefCounted

const SWARM_DRONE := "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn"
const RAZOR_DRONE := "res://assault/scenes/enemies/razor_drone/razor_drone.tscn"
const FIGHTER := "res://assault/scenes/enemies/fighter/fighter.tscn"
const GATLING_INTERCEPTOR := "res://assault/scenes/enemies/gatling_interceptor/gatling_interceptor.tscn"
const SNIPER := "res://assault/scenes/enemies/sniper/sniper.tscn"
const BOMBER := "res://assault/scenes/enemies/bomber/bomber.tscn"
const RAM_CORVETTE := "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn"
const MISSILE_CORVETTE := "res://assault/scenes/enemies/missile_corvette/missile_corvette.tscn"
const SUPPORT_SHIP := "res://assault/scenes/enemies/support_ship/support_ship.tscn"
const MINE_LAYER := "res://assault/scenes/enemies/mine_layer/mine_layer.tscn"
const LASER_TENDER := "res://assault/scenes/enemies/laser_tender/laser_tender.tscn"
const TWIN_LASER_DRONE := "res://assault/scenes/enemies/twin_laser_drone/twin_laser_drone.tscn"
const TWIN_LASER_PAIR_SPAWN := "res://assault/scenes/enemies/twin_laser_drone/twin_laser_pair_spawn.tscn"
const HACKER_FRIGATE := "res://assault/scenes/enemies/hacker_frigate/hacker_frigate.tscn"
const HEAVY_GUNSHIP := "res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn"
const CARRIER := "res://assault/scenes/enemies/carrier/carrier.tscn"
const SPACE_FORTRESS := "res://assault/scenes/enemies/space_fortress/space_fortress.tscn"
const DREADNOUGHT := "res://assault/scenes/enemies/dreadnought/dreadnought.tscn"
const SALVAGE_DRONE := "res://assault/scenes/enemies/salvage_drone/salvage_drone.tscn"

## Families that keep their own return / leash rules in **every** encounter: `tether_for()` gives them an all-default tether.
const BESPOKE_SCENES: PackedStringArray = [CARRIER, SPACE_FORTRESS, DREADNOUGHT, TWIN_LASER_DRONE, TWIN_LASER_PAIR_SPAWN]
## Never pulled in by a noticing mate (`Encounter.tick()`, unit re-engage): only a twin pair's leader updates its own
## `AnchorIdle`, so a `force_notice()` on the follower would leave it NOTICING for good (DECISIONS, Phase 13 t5).
const UNIT_NOTICE_EXEMPT_SCENES: PackedStringArray = [TWIN_LASER_DRONE]
## Live **dynamic** members per scene (§2.11).
const TYPE_CAPS := {CARRIER: 1, HEAVY_GUNSHIP: 1, SNIPER: 2, MINE_LAYER: 1}

## The definition leash = clamp(largest non-bespoke `lose_radius` + LEASH_LOSE_MARGIN, LEASH_MIN, LEASH_MAX).
const LEASH_LOSE_MARGIN := 800.0
const LEASH_MIN := 1800.0
const LEASH_MAX := 3000.0
const TRACK_GRACE := 2.0
const SEARCH_SECONDS := 5.0
const REENGAGE_NOTICE_FACTOR := 0.5
## No member tracks or searches inside this disc round the director's origin (the hub centre).
const NO_SEARCH_RADIUS := 1000.0
const AMBIENT_RESPAWN_SECONDS := 150.0
## The Salvage event's anchor lies this far ahead of the player (spread 40 degrees, so at most 1562 px: inside the 2000 px bound).
const SALVAGE_ANCHOR_DISTANCE := 1250.0
const SALVAGE_ANCHOR_SPREAD_DEG := 40.0
## The convoy's anchor jitters over 160 degrees round the objective (§2.11); a member round its anchor over the full circle.
const CONVOY_ANCHOR_SPREAD_DEG := 160.0
const ANCHOR_ENTRY_SPREAD_DEG := 360.0
## Fighters and Gatlings patrol in pairs, a squad of two each (Phase 3 plan §2.10).
const SHOOTER_SQUAD_SIZE := 2
## The carrier reinforcement (Phase 14 t10, plan §2.10): placed OUTSIDE_VIEW at 1300 px, spread 120 degrees, never beyond 1600 px.
const CARRIER_REINFORCE_DISTANCE := 1300.0
const CARRIER_REINFORCE_SPREAD_DEG := 120.0
const CARRIER_REINFORCE_MAX_DISTANCE := 1600.0

## resource_path -> {threat, reach, lose}
static var _info_cache: Dictionary = {}


static func is_bespoke(scene_path: String) -> bool:
	return BESPOKE_SCENES.has(scene_path)


static func is_twin_spawn(scene: PackedScene) -> bool:
	return scene != null and scene.resource_path == TWIN_LASER_PAIR_SPAWN


## The director's difficulty weight of one instance of [param scene] (§2.6); a `TwinLaserPairSpawn` is its two drones.
static func threat_of(scene: PackedScene) -> int:
	return int(_info(scene).threat)


## `idle_radius` + `perceive_radius` of [param scene]'s config (a twin spawner reads its drone's); a missing field reads 0.
static func reach_of(scene: PackedScene) -> float:
	return float(_info(scene).reach)


## `lose_radius` of [param scene]'s config (the brain's export where the config lacks it); 0 when neither has it.
static func lose_of(scene: PackedScene) -> float:
	return float(_info(scene).lose)


## The largest `lose_radius` over the **non-bespoke** scenes; 0 when every scene is bespoke.
static func max_lose_of(scenes: Array) -> float:
	var best := 0.0
	for s: Variant in scenes:
		var scene := s as PackedScene
		if scene == null or is_bespoke(scene.resource_path):
			continue
		best = maxf(best, lose_of(scene))
	return best


## The definition leash: clamp(max non-bespoke `lose_radius` + 800, 1800, 3000); 0 when every scene is bespoke.
static func leash_for(scenes: Array) -> float:
	var any_plain := false
	for s: Variant in scenes:
		var scene := s as PackedScene
		if scene != null and not is_bespoke(scene.resource_path):
			any_plain = true
	if not any_plain:
		return 0.0
	return clampf(max_lose_of(scenes) + LEASH_LOSE_MARGIN, LEASH_MIN, LEASH_MAX)


## The **only** place a member's tether is built. A bespoke scene gets an all-default tether whatever [param enc]'s numbers
## (leash, grace and search 0, not inbound, one slot); any other scene gets the encounter's leash, the definition's grace /
## search / inbound flag, the re-engage factor, the no-search disc round the encounter's origin, its slot and the idle cost tier
## (Phase 14 t14, plan cmug256ua004pm52wdvir9jd0 §2.14: a calm far IDLE member thinks every `EnemyBrain.IDLE_THINK_TICKS` ticks).
static func tether_for(scene_path: String, enc: Encounter, slot_index: int, slot_count: int) -> EncounterTether:
	var t := EncounterTether.new()
	if is_bespoke(scene_path) or enc == null:
		return t
	var def := enc.definition
	t.leash_radius = enc.leash_radius
	t.track_grace = def.track_grace if def != null else 0.0
	t.search_seconds = def.search_seconds if def != null else 0.0
	t.engage_on_spawn = def.engage_on_spawn if def != null else false
	t.reengage_notice_factor = REENGAGE_NOTICE_FACTOR
	t.no_search_center = enc.no_search_center
	t.no_search_radius = NO_SEARCH_RADIUS
	t.slot_index = slot_index
	t.slot_count = maxi(1, slot_count)
	t.idle_tier = true
	return t


## The hub's 17 ambient groups as 16 definitions (Ram and Support share one), in §2.8 order. `order` on each entry is
## the global draw order the hub has always used (22 seed draws), so every seed is unchanged. Anchors are read from the
## hub's ring / bearing exports.
static func hub_ambient(hub: Node) -> Array[EncounterDefinition]:
	var ring := func(radius_prop: StringName, bearing_prop: StringName) -> Vector2:
		return Vector2.RIGHT.rotated(deg_to_rad(float(hub.get(bearing_prop)))) * float(hub.get(radius_prop))
	var squad_size := int(hub.get(&"squad_size"))
	var ram_anchor: Vector2 = ring.call(&"specialist_ring_radius", &"ram_anchor_bearing_deg")
	var defs: Array[EncounterDefinition] = []
	defs.append(_ambient(&"swarm", ring.call(&"patrol_ring_radius", &"swarm_anchor_bearing_deg"),
			[_entry(SWARM_DRONE, squad_size, &"swarm", 0)]))
	defs.append(_ambient(&"razor", ring.call(&"patrol_ring_radius", &"razor_anchor_bearing_deg"),
			[_entry(RAZOR_DRONE, 1, &"", 1)]))
	defs.append(_ambient(&"fighters", ring.call(&"shooter_ring_radius", &"fighter_anchor_bearing_deg"),
			[_entry(FIGHTER, SHOOTER_SQUAD_SIZE, &"fighters", 2)]))
	defs.append(_ambient(&"gatlings", ring.call(&"shooter_ring_radius", &"gatling_anchor_bearing_deg"),
			[_entry(GATLING_INTERCEPTOR, SHOOTER_SQUAD_SIZE, &"gatlings", 3)]))
	defs.append(_ambient(&"sniper", ring.call(&"specialist_ring_radius", &"sniper_anchor_bearing_deg"),
			[_entry(SNIPER, 1, &"", 4)]))
	defs.append(_ambient(&"bomber", ring.call(&"specialist_ring_radius", &"bomber_anchor_bearing_deg"),
			[_entry(BOMBER, 1, &"", 5)]))
	# Draws 6 and 8: the Support Ship shares the Ram's anchor and its encounter (the Support + Ram combination, §37).
	defs.append(_ambient(&"ram_support", ram_anchor, [_entry(RAM_CORVETTE, 1, &"", 6), _entry(SUPPORT_SHIP, 1, &"", 8)]))
	defs.append(_ambient(&"missile_corvette",
			ring.call(&"missile_corvette_ring_radius", &"missile_corvette_anchor_bearing_deg"), [_entry(MISSILE_CORVETTE, 1, &"", 7)]))
	defs.append(_ambient(&"mine_layer", ring.call(&"mine_layer_ring_radius", &"mine_layer_anchor_bearing_deg"),
			[_entry(MINE_LAYER, 1, &"", 9)]))
	defs.append(_ambient(&"laser_tender", ring.call(&"laser_tender_ring_radius", &"laser_tender_anchor_bearing_deg"),
			[_entry(LASER_TENDER, 1, &"", 10)]))
	defs.append(_ambient(&"twin_pair", ring.call(&"twin_pair_ring_radius", &"twin_pair_anchor_bearing_deg"),
			[_entry(TWIN_LASER_PAIR_SPAWN, 1, &"", 11)]))
	defs.append(_ambient(&"hacker", ring.call(&"hacker_ring_radius", &"hacker_anchor_bearing_deg"),
			[_entry(HACKER_FRIGATE, 1, &"", 12)]))
	defs.append(_ambient(&"heavy_gunship", ring.call(&"heavy_gunship_ring_radius", &"heavy_gunship_anchor_bearing_deg"),
			[_entry(HEAVY_GUNSHIP, 1, &"", 13)]))
	defs.append(_ambient(&"carrier", ring.call(&"carrier_ring_radius", &"carrier_anchor_bearing_deg"),
			[_entry(CARRIER, 1, &"", 14)]))
	defs.append(_ambient(&"space_fortress", ring.call(&"fortress_ring_radius", &"fortress_anchor_bearing_deg"),
			[_entry(SPACE_FORTRESS, 1, &"", 15)]))
	defs.append(_ambient(&"dreadnought", ring.call(&"dreadnought_ring_radius", &"dreadnought_anchor_bearing_deg"),
			[_entry(DREADNOUGHT, 1, &"", 16)]))
	return defs


## The thirteen DYNAMIC encounters in roll order: the four of §2.11 / IDEAS §19, the eight of Phase 14 (§2.9 / IDEAS §37), then
## Phase 20's `carrier_missiles`. Append only: the roll walks this order. Every one starts inbound (`engage_on_spawn`), keeps a 2 s
## track grace and a 5 s search, and takes the definition leash `leash_for()` over its non-bespoke scenes; `Encounter.
## leash_for_placement()` widens it per instance. The convoy's Carrier is bespoke, so `tether_for()` gives it none of that.
## An ANCHOR entry's spread is the full circle: its exact point lies on the player's side of the anchor, which can sit under the
## view floor, and a jitter confined to +-15 degrees of that bearing would never leave it.
static func hub_dynamic() -> Array[EncounterDefinition]:
	var ahead := SpawnPlacement.RelativeTo.PLAYER_AHEAD
	var round_anchor := SpawnPlacement.RelativeTo.ANCHOR
	var defs: Array[EncounterDefinition] = []
	defs.append(_dynamic(&"scout", 4.0, ahead, 1400.0, 40.0, [
		_placed(SWARM_DRONE, 2, &"swarm", round_anchor, 120.0),
		_placed(RAZOR_DRONE, 1, &"", round_anchor, 120.0),
	]))
	# The two flank fighters are one squad across two entries (one controller per key per encounter).
	defs.append(_dynamic(&"sniper_ambush", 2.0, ahead, 1300.0, 40.0, [
		_placed(SNIPER, 1, &"", SpawnPlacement.RelativeTo.PLAYER_BEHIND, 1400.0),
		_placed(FIGHTER, 1, &"fighters", SpawnPlacement.RelativeTo.PLAYER_LEFT, 1300.0),
		_placed(FIGHTER, 1, &"fighters", SpawnPlacement.RelativeTo.PLAYER_RIGHT, 1300.0),
		_placed(MINE_LAYER, 1, &"", round_anchor, 0.0),
	]))
	defs.append(_dynamic(&"heavy_patrol", 2.0, ahead, 1600.0, 40.0, [
		_placed(HEAVY_GUNSHIP, 1, &"", round_anchor, 0.0),
		_placed(MISSILE_CORVETTE, 1, &"", round_anchor, 160.0),
		_placed(FIGHTER, SHOOTER_SQUAD_SIZE, &"fighters", round_anchor, 160.0),
	]))
	defs.append(_dynamic(&"convoy", 1.0, SpawnPlacement.RelativeTo.OBJECTIVE, 1300.0, CONVOY_ANCHOR_SPREAD_DEG, [
		_placed(CARRIER, 1, &"", round_anchor, 0.0),
		_placed(FIGHTER, SHOOTER_SQUAD_SIZE, &"fighters", round_anchor, 160.0),
		_placed(SUPPORT_SHIP, 1, &"", round_anchor, 160.0),
		_placed(SWARM_DRONE, 2, &"swarm", round_anchor, 160.0),
	]))
	# The seven §37 combinations and the rare full strike group (plan §2.9, Phase 14 t9), appended in plan order so the four above
	# keep their slots. A PLAYER_BEHIND sniper stays outside the view like the ambush's; the squad keys give one controller per
	# key per encounter.
	var behind := SpawnPlacement.RelativeTo.PLAYER_BEHIND
	defs.append(_dynamic(&"swarm_sniper", 0.5, ahead, 1400.0, 40.0, [
		_placed(SWARM_DRONE, 3, &"swarm", round_anchor, 120.0),
		_placed(SNIPER, 1, &"", behind, 1400.0),
	]))
	defs.append(_dynamic(&"bomber_fighters", 0.5, ahead, 1400.0, 40.0, [
		_placed(BOMBER, 1, &"", round_anchor, 0.0),
		_placed(FIGHTER, SHOOTER_SQUAD_SIZE, &"fighters", round_anchor, 160.0),
	]))
	defs.append(_dynamic(&"support_ram", 0.5, ahead, 1400.0, 40.0, [
		_placed(RAM_CORVETTE, 1, &"", round_anchor, 0.0),
		_placed(SUPPORT_SHIP, 1, &"", round_anchor, 160.0),
	]))
	defs.append(_dynamic(&"carrier_sniper", 0.5, ahead, 1600.0, 40.0, [
		_placed(CARRIER, 1, &"", round_anchor, 0.0),
		_placed(SNIPER, 1, &"", behind, 1400.0),
	]))
	defs.append(_dynamic(&"gunship_swarm", 0.5, ahead, 1600.0, 40.0, [
		_placed(HEAVY_GUNSHIP, 1, &"", round_anchor, 0.0),
		_placed(SWARM_DRONE, 3, &"swarm", round_anchor, 160.0),
	]))
	defs.append(_dynamic(&"corvette_fighters", 0.5, ahead, 1400.0, 40.0, [
		_placed(MISSILE_CORVETTE, 1, &"", round_anchor, 0.0),
		_placed(FIGHTER, SHOOTER_SQUAD_SIZE, &"fighters", round_anchor, 160.0),
	]))
	defs.append(_dynamic(&"carrier_escort", 0.5, SpawnPlacement.RelativeTo.OBJECTIVE, 1300.0, CONVOY_ANCHOR_SPREAD_DEG, [
		_placed(CARRIER, 1, &"", round_anchor, 0.0),
		_placed(SUPPORT_SHIP, 1, &"", round_anchor, 160.0),
		_placed(SWARM_DRONE, 3, &"swarm", round_anchor, 160.0),
	]))
	var strike := _dynamic(&"strike_group", 0.25, ahead, 1400.0, 40.0, [
		_placed(SWARM_DRONE, 3, &"swarm", round_anchor, 120.0),
		_placed(FIGHTER, SHOOTER_SQUAD_SIZE, &"fighters", round_anchor, 160.0),
		_placed(BOMBER, 1, &"", round_anchor, 160.0),
		_placed(SNIPER, 1, &"", behind, 1400.0),
		_placed(MISSILE_CORVETTE, 1, &"", round_anchor, 160.0),
		_placed(RAZOR_DRONE, 1, &"", round_anchor, 120.0),
		_placed(SUPPORT_SHIP, 1, &"", round_anchor, 160.0),
	])
	strike.reinforcement = carrier_reinforcement()
	defs.append(strike)
	# Phase 20: the escort bait (IDEAS §6.1) - a Corvette's guided rockets can be led into the Carrier's own drones. Threat 21, one over
	# Easy's budget, so Easy never rolls it.
	defs.append(_dynamic(&"carrier_missiles", 0.5, ahead, 1600.0, 40.0, [
		_placed(CARRIER, 1, &"", round_anchor, 0.0),
		_placed(MISSILE_CORVETTE, 1, &"", round_anchor, 160.0),
	]))
	return defs


## The strike group's reinforcement (Phase 14 t10, plan §2.10): one Carrier placed on the player's course 1300 px away (spread 120 degrees,
## never beyond 1600 px, so its 900 px SCREEN leash reaches the 775 px band), already fighting. Not in `hub_dynamic()`: it is never rolled.
static func carrier_reinforcement() -> EncounterDefinition:
	var def := _dynamic(&"carrier_reinforcement", 0.0, SpawnPlacement.RelativeTo.OUTSIDE_VIEW, CARRIER_REINFORCE_DISTANCE,
			CARRIER_REINFORCE_SPREAD_DEG, [_placed(CARRIER, 1, &"", SpawnPlacement.RelativeTo.ANCHOR, 0.0)])
	def.max_from_player = CARRIER_REINFORCE_MAX_DISTANCE
	def.start_engaged = true
	return def


## The Salvage / Emergency Cache event (§2.14): one drone on its anchor, 1250 px ahead of the player. Kind EVENT: it never
## holds a threat (the drone's `threat_cost` is 0), never counts toward combat clearance and takes no leash, grace or search, so
## `leash_for_placement()` leaves it at 0. Its placement reach is the drone's `idle_radius` + `perceive_radius` (780).
static func salvage_event() -> EncounterDefinition:
	var def := EncounterDefinition.new()
	def.id = &"salvage"
	def.kind = EncounterDefinition.Kind.EVENT
	def.anchor_rule = SpawnPlacement.RelativeTo.PLAYER_AHEAD
	def.anchor_distance = SALVAGE_ANCHOR_DISTANCE
	def.anchor_spread_deg = SALVAGE_ANCHOR_SPREAD_DEG
	def.entries.append(_placed(SALVAGE_DRONE, 1, &"", SpawnPlacement.RelativeTo.ANCHOR, 0.0))
	return def


## An AMBIENT definition with the §2.8 rule: the leash from `leash_for()`, grace 2.0, search 5.0 and a 150 s respawn, or
## 0 / 0 / 0 and no respawn for an all-bespoke group (the twin pair keeps its 150 s respawn).
static func _ambient(id: StringName, anchor: Vector2, entries: Array) -> EncounterDefinition:
	var def := EncounterDefinition.new()
	def.id = id
	def.kind = EncounterDefinition.Kind.AMBIENT
	def.anchor = anchor
	for e: EncounterEntry in entries:
		def.entries.append(e)
	def.leash_radius = leash_for(def.scenes())
	var plain := def.leash_radius > 0.0
	def.track_grace = TRACK_GRACE if plain else 0.0
	def.search_seconds = SEARCH_SECONDS if plain else 0.0
	var boss := id == &"carrier" or id == &"space_fortress" or id == &"dreadnought"
	def.respawn_seconds = 0.0 if boss else AMBIENT_RESPAWN_SECONDS
	return def


static func _entry(path: String, count: int, squad: StringName, order: int) -> EncounterEntry:
	return EncounterEntry.new(load(path) as PackedScene, count, squad, order)


## A DYNAMIC / EVENT entry: placed [param rel] at [param distance] when the encounter spawns (no draw order).
static func _placed(path: String, count: int, squad: StringName, rel: int, distance: float) -> EncounterEntry:
	var e := EncounterEntry.new(load(path) as PackedScene, count, squad, -1)
	e.relative_to = rel
	e.distance = distance
	if rel == SpawnPlacement.RelativeTo.ANCHOR:
		e.spread_deg = ANCHOR_ENTRY_SPREAD_DEG
	return e


## A DYNAMIC definition (§2.11): inbound members, the shared grace and search, the leash over its non-bespoke scenes.
static func _dynamic(id: StringName, weight: float, anchor_rule: int, anchor_distance: float, anchor_spread_deg: float,
		entries: Array) -> EncounterDefinition:
	var def := EncounterDefinition.new()
	def.id = id
	def.kind = EncounterDefinition.Kind.DYNAMIC
	def.weight = weight
	def.anchor_rule = anchor_rule
	def.anchor_distance = anchor_distance
	def.anchor_spread_deg = anchor_spread_deg
	for e: EncounterEntry in entries:
		def.entries.append(e)
	def.leash_radius = leash_for(def.scenes())
	def.track_grace = TRACK_GRACE
	def.search_seconds = SEARCH_SECONDS
	def.engage_on_spawn = true
	return def


static func _info(scene: PackedScene) -> Dictionary:
	if scene == null:
		return {"threat": 0, "reach": 0.0, "lose": 0.0}
	var key := scene.resource_path
	if _info_cache.has(key):
		return _info_cache[key]
	var info := {"threat": 0, "reach": 0.0, "lose": 0.0}
	var node := scene.instantiate()
	var times := 1
	if node is TwinLaserPairSpawn:
		var drone_scene := (node as TwinLaserPairSpawn).drone_scene
		node.free()
		node = drone_scene.instantiate() if drone_scene != null else null
		times = 2
	if node != null:
		var cfg: Variant = node.get(&"config")
		var brain := node.get_node_or_null("Brain")
		if cfg is ShipConfig:
			info.threat = (cfg as ShipConfig).threat_cost * times
		info.reach = _radius(cfg, brain, &"idle_radius") + _radius(cfg, brain, &"perceive_radius")
		info.lose = _radius(cfg, brain, &"lose_radius")
		node.free()
	_info_cache[key] = info
	return info


## Config first, the brain's export only where the config lacks the field; 0 when neither has it.
static func _radius(cfg: Variant, brain: Node, field: StringName) -> float:
	if cfg is Object:
		var v: Variant = (cfg as Object).get(field)
		if v != null:
			return float(v)
	if brain != null:
		var b: Variant = brain.get(field)
		if b != null:
			return float(b)
	return 0.0

extends GutTest
## Cleanup and respawn (Phase 13 t9, docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.12, §4.9).
##
## Rows: (1) the dynamic dwell: cleaned at 30 s (29.9 / 30.1 boundary), the reach + 1199 / + 1201 boundary, a hit, a member in view and an
## engaged member each reset it, and a sniper ambush (instance leash >> reach) starts it with the player at reach + 1300; (2) a CLEARED
## dynamic encounter leaves the list and releases its budget the same tick; (3) an ambient member 20 000 px away is never freed over
## 600 ticks, an ambient CLEARED group respawns after 150 s only while the player is beyond reach + 1200 (dynamic-rng seeds, same anchor,
## fresh tethers, a twin pair owns both new drones); (4) the bosses never respawn; (5) a cleaned Mine Layer's mine survives, registered.
##
## Hand-ticked: the director is `manual_tick`, its `tick()` takes large deltas (the dwell and the respawn clock are plain accumulators).

const HARNESS := preload("res://tests/helpers/enemy_ai_harness.gd")

const DT := 1.0 / 60.0
const PLAYER_POS := Vector2(3000.0, 0.0)
const FLOOR := 1200.0

var _roots: Array[Node] = []


## A member with no brain: engaged while within 1500 px of the player, otherwise calm.
class Stub extends Node2D:
	var counts_toward_wave_clear := true
	var config := ShipConfig.new()


func after_each() -> void:
	for r: Node in _roots:
		if is_instance_valid(r):
			if r.get_parent() != null:
				r.get_parent().remove_child(r)
			r.free()
	_roots.clear()


# ── Worlds ───────────────────────────────────────────────────────────────────────────────────────

func _world(seed_value: int = 7, player_pos: Vector2 = PLAYER_POS) -> Dictionary:
	var h: RefCounted = HARNESS.open_space()
	add_child(h.root)
	_roots.append(h.root)
	h.player.global_position = player_pos
	var container := Node2D.new()
	container.name = "EnemyContainer"
	h.root.add_child(container)
	var director := EncounterDirector.new()
	director.manual_tick = true
	director.dynamic_enabled = false
	director.encounter_seed = seed_value
	h.root.add_child(director)
	director.setup(container, h.root)
	return {"h": h, "container": container, "director": director}


func _quiet(enc: Encounter) -> void:
	for m: Node2D in enc.live_members():
		m.set_physics_process(false)
		if m is CollisionObject2D:
			(m as CollisionObject2D).collision_mask = 0


func _def(id: StringName, kind: int, anchor: Vector2, respawn: float = 0.0) -> EncounterDefinition:
	var def := EncounterDefinition.new()
	def.id = id
	def.kind = kind
	def.anchor = anchor
	def.respawn_seconds = respawn
	return def


## A DYNAMIC encounter holding [param n] brainless stubs at [param at], registered with the director. Its `reach` is set by hand.
func _stub_encounter(w: Dictionary, anchor: Vector2, reach: float, n: int = 2, at: Vector2 = Vector2.INF) -> Encounter:
	var enc := Encounter.new(_def(&"stub_dyn", EncounterDefinition.Kind.DYNAMIC, anchor), anchor)
	enc.reach = reach
	w.director._encounters.append(enc)
	for i in n:
		var s := Stub.new()
		s.position = anchor if at == Vector2.INF else at
		w.h.root.add_child(s)
		enc.add_member(s, EncounterTether.new(), false)
	return enc


func _player_at(w: Dictionary, p: Vector2) -> void:
	w.h.player.global_position = p


func _spawned(w: Dictionary, id: StringName, anchor: Vector2) -> Encounter:
	var def: EncounterDefinition
	for d: EncounterDefinition in EncounterCatalog.hub_dynamic():
		if d.id == id:
			def = d
	var enc: Encounter = w.director.spawn_at(def, anchor)
	_quiet(enc)
	return enc


# ── Row 1: the dwell ─────────────────────────────────────────────────────────────────────────────

func test_a_dynamic_encounter_is_cleaned_at_30_s_of_dwell() -> void:
	var w := _world()
	var anchor := Vector2(0.0, 4000.0)
	var enc := _stub_encounter(w, anchor, 1000.0)
	var members := enc.live_members()
	_player_at(w, anchor + Vector2(1000.0 + FLOOR + 1000.0, 0.0))
	w.director.tick(29.9)
	assert_eq(enc.status, Encounter.Status.ACTIVE, "29.9 s: still there")
	assert_true(w.director.encounters().has(enc))
	w.director.tick(0.2)
	assert_eq(enc.status, Encounter.Status.CLEANED, "30.1 s: cleaned")
	for m: Node2D in members:
		assert_true(m.is_queued_for_deletion(), "every member freed")
	assert_false(w.director.encounters().has(enc), "and the encounter leaves the list")


func test_the_dwell_starts_beyond_reach_plus_1200_and_not_at_1199() -> void:
	var w := _world()
	var anchor := Vector2(0.0, 4000.0)
	var enc := _stub_encounter(w, anchor, 1000.0)
	_player_at(w, anchor + Vector2(1000.0 + FLOOR - 1.0 + 0.0, 0.0))
	w.director.tick(60.0)
	assert_eq(enc.status, Encounter.Status.ACTIVE, "reach + 1199: no dwell")
	assert_eq(enc.dwell, 0.0)
	_player_at(w, anchor + Vector2(1000.0 + FLOOR + 1.0, 0.0))
	w.director.tick(29.9)
	assert_eq(enc.status, Encounter.Status.ACTIVE)
	assert_almost_eq(enc.dwell, 29.9, 0.001, "reach + 1201: the dwell runs")
	w.director.tick(0.2)
	assert_eq(enc.status, Encounter.Status.CLEANED)


func test_the_dwell_resets_when_the_player_comes_back_inside() -> void:
	var w := _world()
	var anchor := Vector2(0.0, 4000.0)
	var enc := _stub_encounter(w, anchor, 1000.0)
	_player_at(w, anchor + Vector2(5000.0, 0.0))
	w.director.tick(20.0)
	assert_almost_eq(enc.dwell, 20.0, 0.001)
	_player_at(w, anchor + Vector2(1000.0 + FLOOR - 1.0, 0.0))
	w.director.tick(1.0)
	assert_eq(enc.dwell, 0.0, "back inside reach + 1200: reset")
	_player_at(w, anchor + Vector2(5000.0, 0.0))
	w.director.tick(29.9)
	assert_eq(enc.status, Encounter.Status.ACTIVE, "and it starts over")


func test_a_member_in_view_blocks_the_dwell() -> void:
	var w := _world()
	var anchor := Vector2(0.0, 4000.0)
	var player := anchor + Vector2(5000.0, 0.0)
	var enc := _stub_encounter(w, anchor, 1000.0, 1)
	var far := Stub.new()
	far.position = anchor
	w.h.root.add_child(far)
	enc.add_member(far, EncounterTether.new(), false)
	_player_at(w, player)
	w.director.tick(20.0)
	assert_almost_eq(enc.dwell, 20.0, 0.001)
	(enc.live_members()[0] as Node2D).position = player + Vector2(FLOOR - 1.0, 0.0)
	w.director.tick(1.0)
	assert_eq(enc.dwell, 0.0, "a member 1199 px from the player resets it")
	(enc.live_members()[0] as Node2D).position = player + Vector2(1600.0, 0.0)
	w.director.tick(29.9)
	assert_eq(enc.status, Encounter.Status.ACTIVE)
	w.director.tick(0.2)
	assert_eq(enc.status, Encounter.Status.CLEANED, "1600 px away and calm: 30 s again from zero")


func test_an_engaged_member_blocks_the_dwell() -> void:
	var w := _world()
	var anchor := Vector2(0.0, 4000.0)
	var player := anchor + Vector2(5000.0, 0.0)
	var enc := _stub_encounter(w, anchor, 1000.0, 1)
	_player_at(w, player)
	w.director.tick(10.0)
	assert_almost_eq(enc.dwell, 10.0, 0.001)
	# A brainless member within 1500 px of the player counts as engaged (and is inside the 1200 floor only past it).
	(enc.live_members()[0] as Node2D).position = player + Vector2(1300.0, 0.0)
	w.director.tick(60.0)
	assert_eq(enc.status, Encounter.Status.ACTIVE, "engaged: never cleaned")
	assert_eq(enc.dwell, 0.0)


func test_a_hit_on_a_member_resets_the_dwell() -> void:
	var w := _world()
	var anchor := Vector2(0.0, 4000.0)
	var enc := _spawned(w, &"scout", anchor)
	for m: Node2D in enc.live_members():
		m.global_position = anchor
	_player_at(w, anchor + Vector2(enc.reach + FLOOR + 400.0, 0.0))
	w.director.tick(20.0)
	assert_almost_eq(enc.dwell, 20.0, 0.001, "the dwell runs for the scout")
	var health := enc.live_members()[0].get_node("Health") as Health
	health.decrease(1)
	assert_eq(enc.dwell, 0.0, "a member hit at 20 s resets it")
	w.director.tick(0.0)
	_player_at(w, anchor + Vector2(enc.reach + FLOOR + 400.0, 0.0))
	for m: Node2D in enc.live_members():
		m.global_position = anchor
	w.director.tick(29.9)
	assert_eq(enc.status, Encounter.Status.ACTIVE, "30 s again from the hit")


## Review m1: the dwell is measured from the reach, not from the instance leash.
func test_a_sniper_ambush_starts_its_dwell_inside_its_instance_leash() -> void:
	var w := _world()
	var anchor := Vector2(0.0, 4000.0)
	var enc := _spawned(w, &"sniper_ambush", anchor)
	assert_gte(enc.leash_radius, 3425.0, "precondition: the instance leash is wide")
	var dist := enc.reach + 1300.0
	assert_lt(dist, enc.leash_radius, "the player is inside the leash round the anchor")
	_player_at(w, anchor + Vector2(dist, 0.0))
	for m: Node2D in enc.live_members():
		m.global_position = anchor
		assert_gte(m.global_position.distance_to(PLAYER_POS * 0 + anchor + Vector2(dist, 0.0)), FLOOR)
	w.director.tick(29.9)
	assert_almost_eq(enc.dwell, 29.9, 0.001, "dwell running at reach + 1300")
	assert_false(enc.engaged(), "calm")
	w.director.tick(0.2)
	assert_eq(enc.status, Encounter.Status.CLEANED)


# ── Row 2: CLEARED ───────────────────────────────────────────────────────────────────────────────

func test_a_cleared_dynamic_encounter_leaves_the_list_and_releases_its_budget_the_same_tick() -> void:
	var w := _world()
	var anchor := Vector2(0.0, 4000.0)
	var enc := _stub_encounter(w, anchor, 1000.0, 2)
	_player_at(w, anchor)
	assert_eq(w.director.dynamic_member_count(), 2)
	for m: Node2D in enc.live_members():
		m.free()
	w.director.tick(DT)
	assert_eq(enc.status, Encounter.Status.CLEARED)
	assert_false(w.director.encounters().has(enc), "dropped at once")
	assert_eq(w.director.dynamic_member_count(), 0)
	assert_eq(w.director.owned_count(), 0)
	assert_eq(w.director.dynamic_threat_not_engaged(), 0)


func test_a_cleared_dynamic_encounter_still_relaxes_the_pacing_clock() -> void:
	var w := _world()
	w.director.dynamic_enabled = true
	var anchor := Vector2(0.0, 4000.0)
	var enc := _stub_encounter(w, anchor, 1000.0, 1)
	_player_at(w, anchor)
	w.director.tick(10.0)
	assert_almost_eq(w.director.seconds_until_dynamic(), 35.0, 0.001)
	enc.live_members()[0].free()
	w.director.tick(1.0)
	assert_almost_eq(w.director.seconds_until_dynamic(), 40.0, 0.001, "relaxed to 40 even though it was dropped")


# ── Row 3: ambient ───────────────────────────────────────────────────────────────────────────────

func _ambient_swarm(w: Dictionary, anchor: Vector2, respawn: float = 150.0) -> Encounter:
	var def := _def(&"swarm_test", EncounterDefinition.Kind.AMBIENT, anchor, respawn)
	def.leash_radius = 1800.0
	def.track_grace = 2.0
	def.search_seconds = 5.0
	def.entries.append(EncounterEntry.new(load(EncounterCatalog.SWARM_DRONE) as PackedScene, 2, &"swarm", 0))
	var defs: Array[EncounterDefinition] = [def]
	w.director.spawn_ambient(defs, 11)
	var encs: Array[Encounter] = w.director.encounters()
	var enc: Encounter = encs[encs.size() - 1]
	_quiet(enc)
	return enc


func test_an_ambient_member_20000_px_away_is_never_freed_in_600_ticks() -> void:
	var w := _world(7, Vector2(20000.0, 0.0))
	var enc := _ambient_swarm(w, Vector2(0.0, 0.0))
	var members := enc.live_members()
	for i in 600:
		w.director.tick(DT)
	for m: Node2D in members:
		assert_true(is_instance_valid(m) and m.is_inside_tree() and not m.is_queued_for_deletion(), "still in the tree")
	assert_eq(enc.status, Encounter.Status.ACTIVE)
	w.director.tick(600.0)
	assert_eq(enc.live_members().size(), 2, "even a long dwell never cleans an ambient encounter")
	assert_true(w.director.encounters().has(enc))


func test_a_cleared_ambient_group_respawns_after_150_s_only_beyond_reach_plus_1200() -> void:
	var anchor := Vector2.ZERO
	var w := _world(7, anchor)
	var enc := _ambient_swarm(w, anchor)
	var seeds_before: Array = []
	for m: Node2D in enc.live_members():
		seeds_before.append(m.get_node("Brain").get("rng_seed"))
	for m: Node2D in enc.live_members():
		m.free()
	w.director.tick(DT)
	assert_eq(enc.status, Encounter.Status.CLEARED)
	assert_true(w.director.encounters().has(enc), "an ambient group stays on the list")
	# Parked inside the reach: the clock runs out and nothing happens.
	_player_at(w, anchor + Vector2(enc.reach + FLOOR - 1.0, 0.0))
	w.director.tick(200.0)
	assert_eq(enc.live_members().size(), 0)
	assert_true(w.director.encounters().has(enc), "held at reach + 1199")
	# Leaving releases it the next tick.
	_player_at(w, anchor + Vector2(enc.reach + FLOOR + 1.0, 0.0))
	w.director.tick(DT)
	assert_false(w.director.encounters().has(enc), "replaced")
	var fresh: Encounter = w.director.encounter_of(w.container.get_child(w.container.get_child_count() - 1))
	assert_not_null(fresh)
	assert_ne(fresh, enc)
	assert_eq(fresh.anchor, anchor, "the same anchor")
	assert_eq(fresh.definition, enc.definition, "the same definition")
	assert_eq(fresh.live_members().size(), 2)
	var seeds: Array = []
	for m: Node2D in fresh.live_members():
		var brain := m.get_node("Brain")
		seeds.append(brain.get("rng_seed"))
		assert_eq(brain.get("patrol_anchor"), anchor)
		var tether: EncounterTether = brain.get("tether")
		assert_not_null(tether)
		assert_eq(tether.leash_radius, 1800.0, "a fresh tether from tether_for()")
		assert_eq(tether.search_seconds, 5.0)
		assert_same(tether, fresh.tether_of(m))
	assert_ne(seeds, seeds_before, "seeds come from the dynamic stream, not the frame-0 one")
	assert_eq(fresh.status, Encounter.Status.ACTIVE)
	_quiet(fresh)


func test_respawn_is_not_before_150_s() -> void:
	var anchor := Vector2.ZERO
	var w := _world(7, Vector2(9000.0, 0.0))
	var enc := _ambient_swarm(w, anchor)
	for m: Node2D in enc.live_members():
		m.free()
	w.director.tick(DT)
	w.director.tick(149.0)
	assert_true(w.director.encounters().has(enc), "149 s: not yet")
	w.director.tick(1.0)
	assert_false(w.director.encounters().has(enc), "150 s: respawned")
	for e: Encounter in w.director.encounters():
		_quiet(e)


func test_a_respawned_twin_pair_owns_both_new_drones() -> void:
	var anchor := Vector2.ZERO
	var w := _world(7, Vector2(9000.0, 0.0))
	var def := _def(&"twin_pair", EncounterDefinition.Kind.AMBIENT, anchor, 150.0)
	def.entries.append(EncounterEntry.new(load(EncounterCatalog.TWIN_LASER_PAIR_SPAWN) as PackedScene, 1, &"", 0))
	var defs: Array[EncounterDefinition] = [def]
	w.director.spawn_ambient(defs, 11)
	var enc: Encounter = w.director.encounters()[0]
	_quiet(enc)
	assert_eq(enc.live_members().size(), 2, "precondition: the pair's two drones")
	for m: Node2D in enc.live_members():
		m.free()
	w.director.tick(DT)
	assert_eq(enc.status, Encounter.Status.CLEARED)
	w.director.tick(150.0)
	var fresh: Encounter = w.director.encounters()[0]
	assert_ne(fresh, enc)
	assert_eq(fresh.live_members().size(), 2, "both new drones belong to the respawned encounter")
	for m: Node2D in fresh.live_members():
		assert_true(fresh.is_adopted(m), "captured through _with_capture()")
		var tether := fresh.tether_of(m)
		assert_eq(tether.leash_radius, 0.0, "a drone keeps the all-default tether")
	_quiet(fresh)


func test_a_respawn_waits_for_room_under_the_owned_cap() -> void:
	var anchor := Vector2.ZERO
	var w := _world(7, Vector2(9000.0, 0.0))
	var enc := _ambient_swarm(w, anchor)
	w.director.max_owned_members = 1
	for m: Node2D in enc.live_members():
		m.free()
	w.director.tick(200.0)
	assert_true(w.director.encounters().has(enc), "2 new members would pass the cap of 1")
	w.director.max_owned_members = 48
	w.director.tick(DT)
	assert_false(w.director.encounters().has(enc))
	for e: Encounter in w.director.encounters():
		_quiet(e)


# ── Row 4: bosses ────────────────────────────────────────────────────────────────────────────────

func test_the_carrier_fortress_and_dreadnought_encounters_never_respawn() -> void:
	# The hub catalog's own bosses carry `respawn_seconds` 0 (test_encounter_director.gd); here the director rule on such a definition.
	var w := _world(7, Vector2(9000.0, 0.0))
	var def := _def(&"carrier", EncounterDefinition.Kind.AMBIENT, Vector2.ZERO, 0.0)
	var stubs := Encounter.new(def, Vector2.ZERO)
	w.director._encounters.append(stubs)
	var s := Stub.new()
	w.h.root.add_child(s)
	stubs.add_member(s, EncounterTether.new(), false)
	s.free()
	w.director.tick(DT)
	assert_eq(stubs.status, Encounter.Status.CLEARED)
	w.director.tick(10000.0)
	assert_true(w.director.encounters().has(stubs), "no respawn, no replacement")
	assert_eq(w.director.owned_count(), 0)


# ── Row 5: what cleanup leaves ───────────────────────────────────────────────────────────────────

func test_a_cleaned_mine_layers_mine_survives_and_stays_registered() -> void:
	var w := _world()
	var anchor := Vector2(0.0, 4000.0)
	var enc := _spawned(w, &"sniper_ambush", anchor)
	var layers: Array[Node2D] = []
	for m: Node2D in enc.live_members():
		if m.scene_file_path == EncounterCatalog.MINE_LAYER:
			layers.append(m)
	assert_eq(layers.size(), 1, "the ambush carries its Mine Layer")
	var layer := layers[0]
	var mine: EnemyMine = layer.drop_mine(EnemyMine.Variant.PROXIMITY, layer.global_position + Vector2(150.0, 0.0))
	assert_not_null(mine, "precondition: a mine was laid")
	assert_eq(mine.get_parent(), w.container, "in the container beside its ship")
	enc.cleanup()
	assert_eq(enc.status, Encounter.Status.CLEANED)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(not is_instance_valid(layer) or layer.is_queued_for_deletion(), "the layer is gone")
	assert_true(is_instance_valid(mine) and not mine.is_queued_for_deletion(), "the mine outlives it")
	assert_eq(mine.get_parent(), w.container, "still in EnemyContainer")
	var registered := false
	for info: HazardInfo in Hazards.around(mine.global_position, 1.0):
		registered = registered or info.source == mine
	assert_true(registered, "and still registered as a hazard")

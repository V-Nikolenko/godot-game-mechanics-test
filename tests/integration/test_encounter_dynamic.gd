extends GutTest
## Dynamic encounters (Phase 13 t8, docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.11, §4.8).
##
## Rows: (1) each of the four definitions places its members where the entries say, >= 1200 px from a scripted player, inbound members
## reach COMBAT and stay there; (2, 3) one row and one boundary per `SpawnResult` refusal, and a refusal consumes no seed (except
## NO_PLACEMENT); (4) pacing on manual ticks; (5) the seed reproduces 600 s; (6) B1: nobody is LEASHED on the first tick and every
## non-bespoke member starts >= 800 px inside the instance leash, the analytic worst case stays under the 4500 cap; (7) per-member
## tethers, no anchor near an ambient one, `try_spawn` captures; (8) the convoy's OBJECTIVE bound; (9) the reach pin; (10) the leash
## covers the fight (N1, analytic); (11) a sustained 15 s fight of the scout and the heavy patrol never leashes anyone.
##
## Hand-ticked with the position-reset `_tick` (tests/README.md, the idle-delta trap): motion is exactly `velocity x DT`.

const HARNESS := preload("res://tests/helpers/enemy_ai_harness.gd")

const DT := 1.0 / 60.0
const PLAYER_POS := Vector2(3000.0, 0.0)
const PLAYER_VEL := Vector2(300.0, 0.0)
const AHEAD := Vector2.RIGHT
const OBJECTIVE_POS := Vector2(2520.0, 1040.0)
const SEEDS := 32
## Row 8 sweeps one definition (the convoy, the heaviest to build), so fewer seeds.
const OBJECTIVE_SEEDS := 16
const DYNAMIC_IDS: Array[StringName] = [&"scout", &"sniper_ambush", &"heavy_patrol", &"convoy"]
const COMBAT: Array[int] = [AnchorIdle.Lifecycle.VISIBLE, AnchorIdle.Lifecycle.FAR]

var _roots: Array[Node] = []
var _defs: Dictionary = {}
## The B1 / N1 sweep, run once and read by rows 6 and 10.
var _sweep: Array = []


## A tiny hazard: a placement candidate within its radius + the 200 px pad is refused, so the exact point of a request is blocked
## and `find()` has to jitter. No pull, no slow, no avoidance weight.
class Blocker extends Node2D:
	var info := HazardInfo.new()

	func _init(p: Vector2 = Vector2.ZERO, r: float = 5.0) -> void:
		position = p
		info.position = p
		info.radius = r
		info.kind = &"anomaly"
		info.source = self

	func hazard_info() -> HazardInfo:
		return info

	func _enter_tree() -> void:
		Hazards.register(self)

	func _exit_tree() -> void:
		Hazards.unregister(self)


## A member with no brain: it counts as engaged while within 1500 px of the player, carries a threat and can be killed.
class Stub extends Node2D:
	var counts_toward_wave_clear := true
	var config := ShipConfig.new()

	func _init(threat: int = 0) -> void:
		config.threat_cost = threat


func before_all() -> void:
	for d: EncounterDefinition in EncounterCatalog.hub_dynamic():
		_defs[d.id] = d


func after_each() -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.NORMAL)
	for r: Node in _roots:
		if is_instance_valid(r):
			if r.get_parent() != null:
				r.get_parent().remove_child(r)
			r.free()
	_roots.clear()


# ── Worlds ───────────────────────────────────────────────────────────────────────────────────────

func _world(seed_value: int = 7, dynamic: bool = false, player_pos: Vector2 = PLAYER_POS, player_vel: Vector2 = PLAYER_VEL) -> Dictionary:
	var h: RefCounted = HARNESS.open_space()
	add_child(h.root)
	_roots.append(h.root)
	h.player.global_position = player_pos
	h.player.velocity = player_vel
	var container := Node2D.new()
	container.name = "EnemyContainer"
	h.root.add_child(container)
	var director := EncounterDirector.new()
	director.manual_tick = true
	director.dynamic_enabled = dynamic
	director.encounter_seed = seed_value
	h.root.add_child(director)
	director.setup(container, h.root)
	return {"h": h, "container": container, "director": director}


func _free_world(w: Dictionary) -> void:
	var root: Node = w.h.root
	_roots.erase(root)
	if root.get_parent() != null:
		root.get_parent().remove_child(root)
	root.free()


func _blocker(w: Dictionary, p: Vector2) -> void:
	w.h.root.add_child(Blocker.new(p))


func _objective(w: Dictionary, p: Vector2) -> void:
	var o := Node2D.new()
	o.position = p
	o.add_to_group(&"encounter_objective")
	w.h.root.add_child(o)


## An AMBIENT encounter with no entries at [param anchor]: stubs join it with `add_member()`.
func _ambient(w: Dictionary, anchor: Vector2, id: StringName = &"ambient_stub") -> Encounter:
	var def := EncounterDefinition.new()
	def.id = id
	def.kind = EncounterDefinition.Kind.AMBIENT
	def.anchor = anchor
	var defs: Array[EncounterDefinition] = [def]
	w.director.spawn_ambient(defs, 1)
	var encs: Array[Encounter] = w.director.encounters()
	return encs[encs.size() - 1]


func _add_stubs(w: Dictionary, enc: Encounter, n: int, threat: int = 0, at: Vector2 = PLAYER_POS) -> Array[Stub]:
	var out: Array[Stub] = []
	for i in n:
		var s := Stub.new(threat)
		s.position = at
		w.h.root.add_child(s)
		enc.add_member(s, EncounterTether.new(), false)
		out.append(s)
	return out


func _quiet(enc: Encounter) -> void:
	for m: Node2D in enc.live_members():
		m.set_physics_process(false)
		if m is CollisionObject2D:
			(m as CollisionObject2D).collision_mask = 0


func _quiet_all(w: Dictionary) -> void:
	for enc: Encounter in w.director.encounters():
		_quiet(enc)


func _tick(e: Node2D) -> void:
	if not is_instance_valid(e) or e.is_queued_for_deletion():
		return
	var before := e.global_position
	e._physics_process(DT)
	e.global_position = before + (e as CharacterBody2D).velocity * DT


func _idle(e: Node) -> AnchorIdle:
	return e.get_node("Brain").get("anchor_idle") as AnchorIdle


func _lifecycle(e: Node) -> int:
	var idle := _idle(e)
	return -1 if idle == null else idle.lifecycle()


func _spawned(w: Dictionary, id: StringName) -> Encounter:
	var res: int = w.director.try_spawn(_defs[id])
	assert_eq(res, EncounterDirector.SpawnResult.SPAWNED, "%s spawned" % id)
	var encs: Array[Encounter] = w.director.encounters()
	var enc: Encounter = encs[encs.size() - 1]
	_quiet(enc)
	return enc


func _members_of(enc: Encounter, path: String) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for m: Node2D in enc.live_members():
		if m.scene_file_path == path:
			out.append(m)
	return out


func _seeds(enc: Encounter) -> Array:
	var out: Array = []
	for m: Node2D in enc.live_members():
		out.append(m.get_node("Brain").get("rng_seed"))
	return out


func _farthest_plain(enc: Encounter) -> float:
	var far := 0.0
	for m: Node2D in enc.live_members():
		if not EncounterCatalog.is_bespoke(m.scene_file_path):
			far = maxf(far, enc.anchor.distance_to(m.global_position))
	return far


# ── The catalog ──────────────────────────────────────────────────────────────────────────────────

func test_the_catalog_holds_the_phase_13_four_first_of_its_thirteen_dynamic_definitions() -> void:
	var defs := EncounterCatalog.hub_dynamic()
	var ids: Array[StringName] = []
	for d: EncounterDefinition in defs:
		ids.append(d.id)
		assert_eq(d.kind, EncounterDefinition.Kind.DYNAMIC)
		assert_true(d.engage_on_spawn, "%s starts inbound" % d.id)
		assert_eq(d.track_grace, 2.0)
		assert_eq(d.search_seconds, 5.0)
		assert_gt(d.leash_radius, 0.0)
		assert_eq(d.respawn_seconds, 0.0, "a dynamic encounter never respawns")
	assert_eq(ids.size(), 13, "thirteen ids: the Phase 14 eight and Phase 20's carrier_missiles are pinned by the row below")
	assert_eq(ids.slice(0, 4), DYNAMIC_IDS)
	var expect := {&"scout": [4.0, 4, 3], &"sniper_ambush": [2.0, 13, 4], &"heavy_patrol": [2.0, 19, 4], &"convoy": [1.0, 25, 6]}
	for id: StringName in expect:
		var d: EncounterDefinition = _defs[id]
		assert_eq(d.weight, expect[id][0], "%s weight" % id)
		assert_eq(d.threat(), expect[id][1], "%s threat" % id)
		assert_eq(d.member_count(), expect[id][2], "%s members" % id)
	assert_eq((_defs[&"convoy"] as EncounterDefinition).anchor_rule, SpawnPlacement.RelativeTo.OBJECTIVE)
	assert_eq((_defs[&"convoy"] as EncounterDefinition).anchor_spread_deg, 160.0)
	var squads := {}
	for e: EncounterEntry in (_defs[&"sniper_ambush"] as EncounterDefinition).entries:
		if e.squad != &"":
			squads[e.squad] = int(squads.get(e.squad, 0)) + e.count
	assert_eq(squads, {&"fighters": 2}, "the two flank fighters are one squad across two entries")


# ── Row 1: where the members appear, inbound ─────────────────────────────────────────────────────

func test_scout_members_appear_round_an_anchor_ahead() -> void:
	var w := _world()
	var enc := _spawned(w, &"scout")
	assert_eq(enc.anchor, PLAYER_POS + AHEAD * 1400.0, "PLAYER_AHEAD 1400")
	assert_eq(enc.live_members().size(), 3)
	for m: Node2D in enc.live_members():
		assert_almost_eq(m.global_position.distance_to(enc.anchor), 120.0, 0.01, "%s: ANCHOR 120" % m.name)
		assert_gte(m.global_position.distance_to(PLAYER_POS), 1200.0)
		assert_true(enc.tether_of(m).engage_on_spawn)


func test_sniper_ambush_places_its_sniper_behind_and_its_fighters_on_the_flanks() -> void:
	var w := _world()
	var enc := _spawned(w, &"sniper_ambush")
	assert_eq(enc.anchor, PLAYER_POS + AHEAD * 1300.0)
	var sniper := _members_of(enc, EncounterCatalog.SNIPER)
	assert_eq(sniper.size(), 1)
	assert_eq(sniper[0].global_position, PLAYER_POS - AHEAD * 1400.0, "PLAYER_BEHIND 1400")
	var fighters := _members_of(enc, EncounterCatalog.FIGHTER)
	assert_eq(fighters.size(), 2)
	var positions: Array[Vector2] = [fighters[0].global_position, fighters[1].global_position]
	assert_true(PLAYER_POS + Vector2.UP * 1300.0 in positions, "PLAYER_LEFT 1300 (screen left of travel)")
	assert_true(PLAYER_POS + Vector2.DOWN * 1300.0 in positions, "PLAYER_RIGHT 1300")
	assert_eq(fighters[0].get("squad"), fighters[1].get("squad"), "one squad across both entries")
	assert_not_null(fighters[0].get("squad"))
	var mine_layers := _members_of(enc, EncounterCatalog.MINE_LAYER)
	assert_eq(mine_layers[0].global_position, enc.anchor, "ANCHOR 0")
	for m: Node2D in enc.live_members():
		assert_gte(m.global_position.distance_to(PLAYER_POS), 1200.0, "%s clear of the view" % m.name)


func test_heavy_patrol_and_convoy_members_stand_round_their_anchors() -> void:
	for id: StringName in [&"heavy_patrol", &"convoy"]:
		var w := _world()
		var enc := _spawned(w, id)
		var distance := 1600.0 if id == &"heavy_patrol" else 1300.0
		assert_eq(enc.anchor, PLAYER_POS + AHEAD * distance, "%s anchor (no objective: PLAYER_AHEAD)" % id)
		var carrier_or_gunship := _members_of(enc, EncounterCatalog.HEAVY_GUNSHIP if id == &"heavy_patrol" else EncounterCatalog.CARRIER)
		assert_eq(carrier_or_gunship.size(), 1)
		assert_eq(carrier_or_gunship[0].global_position, enc.anchor, "ANCHOR 0")
		for m: Node2D in enc.live_members():
			assert_lte(m.global_position.distance_to(enc.anchor), 160.0 * 1.25 + 0.01, "%s within its ANCHOR ring" % m.name)
			assert_gte(m.global_position.distance_to(PLAYER_POS), 1200.0, "%s outside the view" % m.name)
		assert_eq(enc.live_members().size(), (_defs[id] as EncounterDefinition).member_count())
		_free_world(w)


func test_inbound_members_reach_combat_in_their_notice_time_and_stay_there_far_from_the_player() -> void:
	for id: StringName in DYNAMIC_IDS:
		var w := _world()
		var enc := _spawned(w, id)
		w.h.player.velocity = Vector2.ZERO
		var seen_far := {}
		var combat_tick := {}
		for t in 180:
			for m: Node2D in enc.live_members():
				_tick(m)
			w.director.tick(DT)
			for m: Node2D in enc.live_members():
				var idle := _idle(m)
				if idle == null:
					continue
				var bespoke := EncounterCatalog.is_bespoke(m.scene_file_path)
				var lc := idle.lifecycle()
				if lc in COMBAT and not combat_tick.has(m):
					combat_tick[m] = t
					if not bespoke:
						assert_lte(t, int(idle.notice_time / DT) + 3, "%s %s: COMBAT within its notice time" % [id, m.name])
				if bespoke or not combat_tick.has(m):
					continue
				assert_true(lc in COMBAT, "%s %s stays COMBAT (is %d at t=%d)" % [id, m.name, lc, t])
				if m.global_position.distance_to(PLAYER_POS) > idle.lose_radius:
					seen_far[m] = true
		for m: Node2D in enc.live_members():
			if not EncounterCatalog.is_bespoke(m.scene_file_path):
				assert_true(combat_tick.has(m), "%s %s reached COMBAT" % [id, m.name])
		if id == &"sniper_ambush":
			var sniper := _members_of(enc, EncounterCatalog.SNIPER)[0]
			assert_true(seen_far.has(sniper), "the sniper fought on while beyond its lose_radius: inbound is what kept it")
		_free_world(w)


# ── Row 2: the budgets, one row and one boundary each ────────────────────────────────────────────

func test_safe_zone_refuses_a_player_inside_2000_of_the_origin() -> void:
	var w := _world(7, false, Vector2(1999.0, 0.0))
	assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.SAFE_ZONE, "1999 px")
	assert_eq(w.director.encounters().size(), 0)
	w.h.player.global_position = Vector2(2001.0, 0.0)
	assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.SPAWNED, "2001 px")
	_quiet_all(w)


func test_safe_zone_also_refuses_a_player_beyond_the_sector() -> void:
	var w := _world(7, false, Vector2(6001.0, 0.0), Vector2(-300.0, 0.0))
	assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.SAFE_ZONE, "6001 px")
	w.h.player.global_position = Vector2(5999.0, 0.0)
	assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.SPAWNED, "5999 px")
	_quiet_all(w)


func test_no_player_refuses() -> void:
	var w := _world()
	w.h.player.remove_from_group(&"player")
	assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.NO_PLAYER)
	w.h.player.add_to_group(&"player")
	assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.SPAWNED)
	_quiet_all(w)


func test_concurrency_allows_two_live_dynamic_encounters() -> void:
	var w := _world()
	assert_eq(w.director.max_dynamic_encounters, 2)
	var first := w.director.spawn_at(_defs[&"scout"], PLAYER_POS + AHEAD * 1400.0) as Encounter
	_quiet(first)
	assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.SPAWNED, "one live: a second is allowed")
	_quiet_all(w)
	assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.CONCURRENCY, "two live")
	assert_eq(w.director.encounters().size(), 2)


func test_a_cleared_dynamic_encounter_frees_its_concurrency_slot() -> void:
	var w := _world()
	var a := w.director.spawn_at(_defs[&"scout"], PLAYER_POS + AHEAD * 1400.0) as Encounter
	var b := w.director.spawn_at(_defs[&"scout"], PLAYER_POS + Vector2.UP * 1500.0) as Encounter
	assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.CONCURRENCY)
	for m: Node2D in a.live_members():
		m.free()
	assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.SPAWNED)
	_quiet(b)
	_quiet_all(w)


func test_live_cap_on_dynamic_members_is_12() -> void:
	var w := _world()
	assert_eq(w.director.max_dynamic_members, 12)
	var scout := w.director.spawn_at(_defs[&"scout"], PLAYER_POS + AHEAD * 1400.0) as Encounter
	_quiet(scout)
	_add_stubs(w, scout, 9)
	assert_eq(scout.live_members().size(), 12)
	assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.LIVE_CAP, "12 live + 3 > 12")
	for m: Node2D in scout.live_members().slice(3, 6):
		m.free()
	assert_eq(scout.live_members().size(), 9)
	assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.SPAWNED, "9 live + 3 = 12 is allowed")
	_quiet_all(w)


func test_live_cap_on_owned_members_is_48_and_counts_ambient_ones() -> void:
	var w := _world()
	assert_eq(w.director.max_owned_members, 48)
	var ambient := _ambient(w, Vector2(-4000.0, 3000.0))
	var stubs := _add_stubs(w, ambient, 46, 0, Vector2(-4000.0, 3000.0))
	assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.LIVE_CAP, "46 owned + 3 > 48")
	stubs[0].free()
	assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.SPAWNED, "45 owned + 3 = 48 is allowed")
	_quiet_all(w)


func test_type_cap_refuses_a_second_dynamic_carrier_but_not_an_ambient_one() -> void:
	var w := _world()
	var convoy := w.director.spawn_at(_defs[&"convoy"], PLAYER_POS + AHEAD * 1300.0) as Encounter
	_quiet(convoy)
	assert_eq(w.director.try_spawn(_defs[&"convoy"]), EncounterDirector.SpawnResult.TYPE_CAP, "a live dynamic carrier")
	assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.SPAWNED, "the cap is per scene")
	_quiet_all(w)
	_free_world(w)
	# Boundary: an ambient carrier is not a dynamic member.
	var w2 := _world()
	var def := EncounterDefinition.new()
	def.id = &"ambient_carrier"
	def.kind = EncounterDefinition.Kind.AMBIENT
	def.anchor = Vector2(-4000.0, 3000.0)
	def.entries.append(EncounterEntry.new(load(EncounterCatalog.CARRIER) as PackedScene, 1, &"", 0))
	var defs: Array[EncounterDefinition] = [def]
	w2.director.spawn_ambient(defs, 3)
	_quiet_all(w2)
	assert_eq(w2.director.try_spawn(_defs[&"convoy"]), EncounterDirector.SpawnResult.SPAWNED)
	_quiet_all(w2)


func test_type_caps_pin_the_catalog_numbers() -> void:
	assert_eq(EncounterCatalog.TYPE_CAPS[EncounterCatalog.CARRIER], 1)
	assert_eq(EncounterCatalog.TYPE_CAPS[EncounterCatalog.HEAVY_GUNSHIP], 1)
	assert_eq(EncounterCatalog.TYPE_CAPS[EncounterCatalog.SNIPER], 2)
	assert_eq(EncounterCatalog.TYPE_CAPS[EncounterCatalog.MINE_LAYER], 1)
	var w := _world()
	var heavy := w.director.spawn_at(_defs[&"heavy_patrol"], PLAYER_POS + AHEAD * 1600.0) as Encounter
	_quiet(heavy)
	assert_eq(w.director.try_spawn(_defs[&"heavy_patrol"]), EncounterDirector.SpawnResult.TYPE_CAP, "a live dynamic heavy gunship")


func test_threat_budget_allows_30_and_refuses_31() -> void:
	assert_eq(_defs[&"convoy"].threat(), 25)
	# Engaged ambient threat 6 + convoy 25 = 31 > 30.
	var w := _world()
	assert_eq(w.director.difficulty_budget, 30)
	var ambient := _ambient(w, Vector2(-4000.0, 3000.0))
	var stub := _add_stubs(w, ambient, 1, 6)[0]
	w.director.tick(DT)
	assert_true(ambient.engaged(), "precondition: the stub is engaged (within 1500 px of the player)")
	assert_eq(w.director.engaged_threat(), 6)
	assert_eq(w.director.try_spawn(_defs[&"convoy"]), EncounterDirector.SpawnResult.THREAT, "6 + 25 = 31")
	stub.config.threat_cost = 5
	assert_eq(w.director.try_spawn(_defs[&"convoy"]), EncounterDirector.SpawnResult.SPAWNED, "5 + 25 = 30 (equality allowed)")
	_quiet_all(w)


func test_a_live_dynamic_encounter_holds_budget_even_when_not_engaged() -> void:
	var w := _world()
	var scout := w.director.spawn_at(_defs[&"scout"], PLAYER_POS + AHEAD * 1400.0) as Encounter
	_quiet(scout)
	# No director tick yet and no brain: nothing is engaged, but a live dynamic encounter's threat still counts.
	assert_eq(w.director.engaged_threat(), 0)
	assert_eq(w.director.dynamic_threat_not_engaged(), 4)
	var ambient := _ambient(w, Vector2(-4000.0, 3000.0))
	_add_stubs(w, ambient, 1, 2)
	w.director.tick(DT)
	# 4 (scout) + 2 (engaged stub) + 25 = 31.
	assert_eq(w.director.try_spawn(_defs[&"convoy"]), EncounterDirector.SpawnResult.THREAT)
	_quiet_all(w)


func test_no_placement_when_every_candidate_is_blocked() -> void:
	var w := _world()
	var ring: Array[Vector2] = []
	for i in 24:
		ring.append(PLAYER_POS + Vector2.RIGHT.rotated(TAU * float(i) / 24.0) * 1600.0)
	var kept: Array[Vector2] = w.director.interactables.duplicate()
	w.director.interactables = ring
	assert_gte((_defs[&"scout"] as EncounterDefinition).reach(), 600.0, "precondition: the ring covers the whole 1200-2000 band")
	assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.NO_PLACEMENT)
	assert_eq(w.director.encounters().size(), 0)
	w.director.interactables = kept
	assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.SPAWNED, "unblocked, the same call places")
	_quiet_all(w)


# ── Row 3: a refusal adds nothing and (except NO_PLACEMENT) draws nothing ────────────────────────

## A world with the refusing state arranged by [param arrange] (called with the world), one `try_spawn(scout)` that must return
## [param expected] when [param refuse] is true, then [param relieve] and the real spawn. Returns the spawned encounter's anchor and seeds.
func _spawn_after(arrange: Callable, relieve: Callable, expected: int, refuse: bool) -> Array:
	var w := _world(99)
	arrange.call(w)
	if refuse:
		assert_eq(w.director.try_spawn(_defs[&"scout"]), expected)
		assert_eq(w.container.get_child_count(), 0, "a refusal adds no child")
		assert_eq(w.director.encounters().size(), 0)
	relieve.call(w)
	assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.SPAWNED)
	var encs: Array[Encounter] = w.director.encounters()
	var enc: Encounter = encs[encs.size() - 1]
	var out := [enc.anchor, _seeds(enc)]
	_quiet_all(w)
	_free_world(w)
	return out


func test_a_refusal_consumes_no_seed() -> void:
	var S := EncounterDirector.SpawnResult
	var cases := {
		"SAFE_ZONE": [S.SAFE_ZONE,
			func(w: Dictionary) -> void: w.h.player.global_position = Vector2(1000.0, 0.0),
			func(w: Dictionary) -> void: w.h.player.global_position = PLAYER_POS],
		"NO_PLAYER": [S.NO_PLAYER,
			func(w: Dictionary) -> void: w.h.player.remove_from_group(&"player"),
			func(w: Dictionary) -> void: w.h.player.add_to_group(&"player")],
		"CONCURRENCY": [S.CONCURRENCY,
			func(w: Dictionary) -> void: w.director.max_dynamic_encounters = 0,
			func(w: Dictionary) -> void: w.director.max_dynamic_encounters = 2],
		"LIVE_CAP": [S.LIVE_CAP,
			func(w: Dictionary) -> void: w.director.max_dynamic_members = 0,
			func(w: Dictionary) -> void: w.director.max_dynamic_members = 12],
		"THREAT": [S.THREAT,
			func(w: Dictionary) -> void: w.director.difficulty_budget = 0,
			func(w: Dictionary) -> void: w.director.difficulty_budget = 30],
	}
	var noop := func(_w: Dictionary) -> void: pass
	for key: String in cases:
		var c: Array = cases[key]
		var refused := _spawn_after(c[1], c[2], c[0], true)
		var control := _spawn_after(noop, noop, c[0], false)
		assert_eq(refused[0], control[0], "%s: the next anchor is the control's" % key)
		assert_eq(refused[1], control[1], "%s: the next member seeds are the control's" % key)
		assert_false((refused[1] as Array).is_empty())


func test_a_refusal_after_a_live_carrier_consumes_no_seed_for_the_type_cap() -> void:
	var run := func(refuse: bool) -> Array:
		var w := _world(99)
		_quiet(w.director.spawn_at(_defs[&"convoy"], PLAYER_POS + AHEAD * 1300.0))
		if refuse:
			assert_eq(w.director.try_spawn(_defs[&"convoy"]), EncounterDirector.SpawnResult.TYPE_CAP)
		var enc: Encounter = w.director.encounters()[0]
		for m: Node2D in _members_of(enc, EncounterCatalog.CARRIER):
			m.free()
		assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.SPAWNED)
		var encs: Array[Encounter] = w.director.encounters()
		var out := [encs[1].anchor, _seeds(encs[1])]
		_quiet_all(w)
		_free_world(w)
		return out
	assert_eq(run.call(true), run.call(false))


func test_no_placement_does_consume_its_placement_draws() -> void:
	var run := func(refuse: bool) -> Array:
		var w := _world(99)
		var kept: Array[Vector2] = w.director.interactables.duplicate()
		if refuse:
			var ring: Array[Vector2] = []
			for i in 24:
				ring.append(PLAYER_POS + Vector2.RIGHT.rotated(TAU * float(i) / 24.0) * 1600.0)
			w.director.interactables = ring
			assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.NO_PLACEMENT)
			w.director.interactables = kept
		# Block the exact anchor so the next placement draws from the stream.
		_blocker(w, PLAYER_POS + AHEAD * 1400.0)
		assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.SPAWNED)
		var enc: Encounter = w.director.encounters()[0]
		var out := [enc.anchor, _seeds(enc)]
		_quiet_all(w)
		_free_world(w)
		return out
	assert_ne(run.call(true), run.call(false), "the failed placement drew from the stream")


# ── Row 4: pacing, on manual ticks ───────────────────────────────────────────────────────────────

## Rolls only [param ids]: the budgets of a mixed roll would make a pacing row depend on which definition the seed picks.
func _roll_only(w: Dictionary, ids: Array[StringName]) -> void:
	var only: Array[EncounterDefinition] = []
	for id: StringName in ids:
		only.append(_defs[id])
	w.director.dynamic_defs = only


func _ring_block(w: Dictionary) -> void:
	var ring: Array[Vector2] = []
	for i in 24:
		ring.append(PLAYER_POS + Vector2.RIGHT.rotated(TAU * float(i) / 24.0) * 1600.0)
	w.director.interactables = ring


func test_nothing_spawns_before_45_s_and_one_attempt_happens_at_45_s() -> void:
	var w := _world(5, true)
	_roll_only(w, [&"scout"])
	assert_almost_eq(w.director.seconds_until_dynamic(), 45.0, 0.001)
	for i in 44:
		w.director.tick(1.0)
	assert_eq(w.director.encounters().size(), 0, "nothing at 44 s")
	w.director.tick(1.0)
	assert_eq(w.director.encounters().size(), 1, "one spawn at 45 s")
	var next: float = w.director.seconds_until_dynamic()
	assert_gte(next, 90.0)
	assert_lte(next, 150.0)
	_quiet_all(w)


func test_the_next_spawn_comes_90_to_150_s_after_a_spawned() -> void:
	var w := _world(5, true)
	_roll_only(w, [&"scout"])
	for i in 45:
		w.director.tick(1.0)
	var wait: float = w.director.seconds_until_dynamic()
	assert_true(wait >= 90.0 and wait <= 150.0)
	for i in int(wait) - 1:
		w.director.tick(1.0)
	assert_eq(w.director.encounters().size(), 1, "not yet")
	w.director.tick(2.0)
	assert_eq(w.director.encounters().size(), 2, "the second spawn is due")
	_quiet_all(w)


func test_the_interval_after_a_spawned_takes_both_ends_of_90_to_150_s() -> void:
	var lo := INF
	var hi := -INF
	for i in 24:
		var w := _world(2000 + i, true)
		_roll_only(w, [&"scout"])
		for t in 45:
			w.director.tick(1.0)
		var wait: float = w.director.seconds_until_dynamic()
		lo = minf(lo, wait)
		hi = maxf(hi, wait)
		_quiet_all(w)
		_free_world(w)
	assert_gte(lo, 90.0)
	assert_lte(hi, 150.0)
	assert_lt(lo, 110.0, "the draws spread over the interval (low end %.1f)" % lo)
	assert_gt(hi, 130.0, "the draws spread over the interval (high end %.1f)" % hi)


func test_a_refusal_retries_5_s_later() -> void:
	var w := _world(5, true, Vector2(1000.0, 0.0))
	_roll_only(w, [&"scout"])
	for i in 45:
		w.director.tick(1.0)
	assert_eq(w.director.encounters().size(), 0, "SAFE_ZONE at 45 s")
	assert_almost_eq(w.director.seconds_until_dynamic(), 5.0, 0.001)
	w.h.player.global_position = PLAYER_POS
	for i in 4:
		w.director.tick(1.0)
	assert_eq(w.director.encounters().size(), 0, "not before the retry")
	w.director.tick(1.0)
	assert_eq(w.director.encounters().size(), 1, "5 s after the refusal")
	_quiet_all(w)


func test_a_no_placement_retries_the_same_definition() -> void:
	var w := _world(5, true)
	_roll_only(w, [&"scout", &"sniper_ambush"])
	var kept: Array[Vector2] = w.director.interactables.duplicate()
	_ring_block(w)
	for i in 45:
		w.director.tick(1.0)
	assert_eq(w.director.encounters().size(), 0, "NO_PLACEMENT at 45 s")
	assert_almost_eq(w.director.seconds_until_dynamic(), 5.0, 0.001)
	var rolled: StringName = w.director.pending_dynamic_id()
	assert_true(rolled in [&"scout", &"sniper_ambush"], "the definition waits for its retry")
	w.director.interactables = kept
	for i in 5:
		w.director.tick(1.0)
	assert_eq(w.director.encounters().size(), 1)
	assert_eq(w.director.encounters()[0].definition.id, rolled, "the retry is the same definition")
	assert_eq(w.director.pending_dynamic_id(), &"")
	_quiet_all(w)


func test_another_refusal_rolls_afresh() -> void:
	var w := _world(5, true, Vector2(1000.0, 0.0))
	_roll_only(w, [&"scout"])
	for i in 45:
		w.director.tick(1.0)
	assert_eq(w.director.pending_dynamic_id(), &"", "a SAFE_ZONE refusal keeps nothing: the next try rolls again")


func test_a_cleared_encounter_pushes_the_clock_to_at_least_40_s() -> void:
	var w := _world(5, true)
	var ambient := _ambient(w, Vector2(-4000.0, 3000.0))
	var stub := _add_stubs(w, ambient, 1)[0]
	for i in 10:
		w.director.tick(1.0)
	assert_almost_eq(w.director.seconds_until_dynamic(), 35.0, 0.001)
	stub.free()
	w.director.tick(1.0)
	assert_eq(ambient.status, Encounter.Status.CLEARED)
	assert_almost_eq(w.director.seconds_until_dynamic(), 40.0, 0.001, "35 - 1 s relaxed to 40")
	w.director.tick(10.0)
	assert_almost_eq(w.director.seconds_until_dynamic(), 30.0, 0.001, "the same CLEARED encounter does not relax the clock again")


func test_a_clear_never_shortens_a_longer_clock() -> void:
	var w := _world(5, true)
	_roll_only(w, [&"scout"])
	for i in 45:
		w.director.tick(1.0)
	var before: float = w.director.seconds_until_dynamic()
	assert_gte(before, 90.0)
	var ambient := _ambient(w, Vector2(-4000.0, 3000.0))
	var stub := _add_stubs(w, ambient, 1)[0]
	w.director.tick(1.0)
	stub.free()
	w.director.tick(1.0)
	assert_eq(ambient.status, Encounter.Status.CLEARED)
	assert_almost_eq(w.director.seconds_until_dynamic(), before - 2.0, 0.001)
	_quiet_all(w)


func test_a_disabled_director_runs_no_clock() -> void:
	var w := _world(5, false)
	var before: float = w.director.seconds_until_dynamic()
	for i in 100:
		w.director.tick(1.0)
	assert_eq(w.director.seconds_until_dynamic(), before)
	assert_eq(w.director.encounters().size(), 0)


# ── Row 5: the seed ──────────────────────────────────────────────────────────────────────────────

func _log_600(seed_value: int, enabled: bool) -> Array:
	var w := _world(seed_value, enabled)
	for i in 600:
		w.director.tick(1.0)
	var trace: Array = []
	for enc: Encounter in w.director.encounters():
		trace.append([enc.definition.id, enc.anchor, enc.leash_radius, _seeds(enc)])
	trace.append(w.director.seconds_until_dynamic())
	_quiet_all(w)
	_free_world(w)
	return trace


func test_the_same_encounter_seed_reproduces_600_s() -> void:
	var a := _log_600(31337, true)
	var b := _log_600(31337, true)
	assert_gt(a.size(), 2, "precondition: something spawned in 600 s")
	assert_eq(a, b)
	assert_ne(a, _log_600(31338, true), "another seed gives another run")


func test_dynamic_disabled_spawns_nothing() -> void:
	var a := _log_600(31337, false)
	assert_eq(a.size(), 1, "only the clock is left")


# ── Row 7: tethers, anchors, capture ─────────────────────────────────────────────────────────────

func test_the_convoy_carrier_has_the_all_default_tether_and_its_escorts_the_instance_numbers() -> void:
	var w := _world()
	var enc := _spawned(w, &"convoy")
	var slots := {}
	for m: Node2D in enc.live_members():
		var t := enc.tether_of(m)
		if m.scene_file_path == EncounterCatalog.CARRIER:
			var d := EncounterTether.new()
			assert_eq([t.leash_radius, t.track_grace, t.search_seconds, t.engage_on_spawn, t.slot_count],
					[d.leash_radius, d.track_grace, d.search_seconds, d.engage_on_spawn, d.slot_count], "the Carrier keeps the default tether")
			assert_eq(t.leash_radius, 0.0)
			assert_false(t.engage_on_spawn, "the Carrier is not inbound")
			continue
		assert_eq(t.leash_radius, enc.leash_radius, "%s: the instance leash" % m.name)
		assert_eq(t.track_grace, 2.0)
		assert_eq(t.search_seconds, 5.0)
		assert_true(t.engage_on_spawn)
		assert_eq(t.slot_count, 6)
		slots[t.slot_index] = true
		assert_eq(m.get_node("Brain").get("patrol_anchor"), enc.anchor)
	assert_eq(slots.size(), 5, "five plain members hold five distinct slots")


func test_no_dynamic_anchor_lands_within_1200_of_an_ambient_one() -> void:
	for i in 16:
		var w := _world(500 + i)
		# The exact scout anchor and the two jitter flanks are an ambient post.
		var ambient := _ambient(w, PLAYER_POS + AHEAD * 1400.0)
		var enc := _spawned(w, &"scout")
		assert_gte(enc.anchor.distance_to(ambient.anchor), 1200.0, "seed %d" % (500 + i))
		_free_world(w)


func test_try_spawn_captures_the_orphans_a_member_announces() -> void:
	var def := EncounterDefinition.new()
	def.id = &"twin"
	def.kind = EncounterDefinition.Kind.DYNAMIC
	def.anchor_rule = SpawnPlacement.RelativeTo.PLAYER_AHEAD
	def.anchor_distance = 1400.0
	def.engage_on_spawn = true
	def.leash_radius = 2000.0
	var e := EncounterEntry.new(load(EncounterCatalog.TWIN_LASER_PAIR_SPAWN) as PackedScene, 1)
	e.relative_to = SpawnPlacement.RelativeTo.ANCHOR
	def.entries.append(e)
	var w := _world()
	assert_eq(w.director.try_spawn(def), EncounterDirector.SpawnResult.SPAWNED)
	var enc: Encounter = w.director.encounters()[0]
	var drones := _members_of(enc, EncounterCatalog.TWIN_LASER_DRONE)
	assert_eq(drones.size(), 2, "the pair's two drones were captured by the spawn call")
	for d: Node2D in drones:
		assert_true(enc.is_adopted(d))
		assert_eq(enc.tether_of(d).leash_radius, 0.0, "a twin drone keeps the all-default tether")
	_quiet_all(w)


# ── Row 8: the convoy's OBJECTIVE bound ──────────────────────────────────────────────────────────

func test_the_convoy_anchors_round_the_objective_when_it_is_within_2500() -> void:
	var player := OBJECTIVE_POS + Vector2(2400.0, 0.0)
	var round_it := 0
	for i in OBJECTIVE_SEEDS:
		var w := _world(700 + i, false, player, Vector2(300.0, 0.0))
		_objective(w, OBJECTIVE_POS)
		var enc := _spawned(w, &"convoy")
		var d := enc.anchor.distance_to(player)
		assert_gte(d, 1200.0, "seed %d: outside the view floor" % i)
		assert_lte(d, 2000.0, "seed %d: inside the anchor bound" % i)
		assert_lte(enc.leash_radius, 3600.0 + 0.01, "seed %d: instance leash" % i)
		var from_objective := enc.anchor.distance_to(OBJECTIVE_POS)
		if from_objective >= 1299.0 and from_objective <= 1300.0 * 1.25 + 1.0:
			round_it += 1
		_free_world(w)
	assert_gte(round_it, int(OBJECTIVE_SEEDS * 0.75), "most anchors sit round the objective (the rest took the OUTSIDE_VIEW fallback): %d of %d" % [round_it, OBJECTIVE_SEEDS])


func test_the_convoy_anchors_ahead_of_a_player_far_from_the_objective() -> void:
	var player := Vector2(-3500.0, 0.0)
	assert_gt(player.distance_to(OBJECTIVE_POS), 6000.0, "precondition")
	var w := _world(7, false, player, Vector2(-300.0, 0.0))
	_objective(w, OBJECTIVE_POS)
	var enc := _spawned(w, &"convoy")
	assert_eq(enc.anchor, player + Vector2.LEFT * 1300.0, "PLAYER_AHEAD at the same distance")
	assert_lte(enc.anchor.distance_to(player), 1625.0)
	assert_lte(enc.leash_radius, 3600.0 + 0.01)


# ── Row 9: the reach pin ─────────────────────────────────────────────────────────────────────────

func test_no_dynamic_scene_reaches_beyond_1320() -> void:
	var best := 0.0
	for id: StringName in DYNAMIC_IDS:
		var d: EncounterDefinition = _defs[id]
		for e: EncounterEntry in d.entries:
			assert_lte(EncounterCatalog.reach_of(e.scene), 1320.0, "%s: %s" % [id, e.scene.resource_path])
			best = maxf(best, EncounterCatalog.reach_of(e.scene))
	assert_eq(best, 1320.0, "the Carrier is the largest")
	assert_eq((_defs[&"convoy"] as EncounterDefinition).reach(), 1320.0)


# ── Rows 6 and 10: the leash covers the spawn and the fight ──────────────────────────────────────

## Over 32 seeds per definition, a player moving at 300 px/s round the compass, the exact candidates of the anchor and of every
## player-relative member blocked so `find()` jitters; one director + brain tick after `try_spawn`.
func _run_sweep() -> Array:
	if not _sweep.is_empty():
		return _sweep
	for id: StringName in DYNAMIC_IDS:
		var def: EncounterDefinition = _defs[id]
		for i in SEEDS:
			var heading := Vector2.RIGHT.rotated(TAU * float(i) / float(SEEDS))
			var w := _world(1000 + i, false, PLAYER_POS, heading * 300.0)
			_blocker(w, PLAYER_POS + heading * def.anchor_distance)
			for e: EncounterEntry in def.entries:
				match e.relative_to:
					SpawnPlacement.RelativeTo.PLAYER_BEHIND:
						_blocker(w, PLAYER_POS - heading * e.distance)
					SpawnPlacement.RelativeTo.PLAYER_LEFT:
						_blocker(w, PLAYER_POS + heading.rotated(-PI / 2.0) * e.distance)
					SpawnPlacement.RelativeTo.PLAYER_RIGHT:
						_blocker(w, PLAYER_POS + heading.rotated(PI / 2.0) * e.distance)
			var res: int = w.director.try_spawn(def)
			var rec := {"id": id, "seed": i, "result": res, "members": []}
			if res == EncounterDirector.SpawnResult.SPAWNED:
				var enc: Encounter = w.director.encounters()[0]
				_quiet(enc)
				rec.anchor = enc.anchor
				rec.leash = enc.leash_radius
				rec.def_leash = def.leash_radius
				rec.max_lose = EncounterCatalog.max_lose_of(def.scenes())
				for m: Node2D in enc.live_members():
					rec.members.append({"bespoke": EncounterCatalog.is_bespoke(m.scene_file_path),
							"pos": m.global_position, "tether_leash": enc.tether_of(m).leash_radius})
				for m: Node2D in enc.live_members():
					_tick(m)
				w.director.tick(DT)
				for k in enc.live_members().size():
					rec.members[k].lifecycle = _lifecycle(enc.live_members()[k])
			_sweep.append(rec)
			_free_world(w)
	return _sweep


func test_b1_no_member_is_leashed_on_its_first_tick_and_all_start_800_inside_the_leash() -> void:
	var jittered := 0
	for rec: Dictionary in _run_sweep():
		assert_eq(rec.result, EncounterDirector.SpawnResult.SPAWNED, "%s seed %d" % [rec.id, rec.seed])
		for m: Dictionary in rec.members:
			assert_ne(m.lifecycle, AnchorIdle.Lifecycle.LEASHED, "%s seed %d: not leashed on its first tick" % [rec.id, rec.seed])
			if not m.bespoke:
				assert_gte(rec.leash - rec.anchor.distance_to(m.pos), 800.0 - 0.01, "%s seed %d: 800 px inside the leash" % [rec.id, rec.seed])
		var heading := Vector2.RIGHT.rotated(TAU * float(rec.seed) / float(SEEDS))
		var def: EncounterDefinition = _defs[rec.id]
		if rec.anchor.distance_to(PLAYER_POS + heading * def.anchor_distance) > 1.0:
			jittered += 1
	assert_eq(jittered, DYNAMIC_IDS.size() * SEEDS, "every anchor was jittered off its blocked exact point")


## The largest distance between an anchor and a member over both jitter cones: the anchor at `anchor_scale` x its distance and
## +-spread/2, the member at `member_scale` x its entry distance and +-spread/2 (a 21-step grid of each cone).
func _worst_far(def: EncounterDefinition, entry: EncounterEntry, ctx: PlacementContext) -> float:
	var worst := 0.0
	for sa: float in [1.0, SpawnPlacement.JITTER_DISTANCE_MAX]:
		for ka in 21:
			var oa := lerpf(-def.anchor_spread_deg * 0.5, def.anchor_spread_deg * 0.5, float(ka) / 20.0)
			var a := SpawnPlacement.point(def.anchor_rule, def.anchor_distance * sa, oa, ctx)
			if a.distance_to(ctx.player.position) > 2000.0 or a.distance_to(ctx.player.position) < 1200.0:
				continue
			ctx.anchor = a
			if entry.relative_to == SpawnPlacement.RelativeTo.ANCHOR:
				worst = maxf(worst, entry.distance * SpawnPlacement.JITTER_DISTANCE_MAX)
				continue
			for sm: float in [1.0, SpawnPlacement.JITTER_DISTANCE_MAX]:
				for km in 21:
					var om := lerpf(-entry.spread_deg * 0.5, entry.spread_deg * 0.5, float(km) / 20.0)
					worst = maxf(worst, a.distance_to(SpawnPlacement.point(entry.relative_to, entry.distance * sm, om, ctx)))
	return worst


func test_b1_analytic_worst_case_leash_stays_under_the_4500_cap() -> void:
	var ctx := PlacementContext.new()
	ctx.player = TargetInfo.new()
	ctx.player.has_target = true
	ctx.player.position = PLAYER_POS
	ctx.player.velocity = PLAYER_VEL
	var worst := {}
	for id: StringName in DYNAMIC_IDS:
		var def: EncounterDefinition = _defs[id]
		var far := 0.0
		for e: EncounterEntry in def.entries:
			if not EncounterCatalog.is_bespoke(e.scene.resource_path):
				far = maxf(far, _worst_far(def, e, ctx))
		var max_lose := EncounterCatalog.max_lose_of(def.scenes())
		# The anchor lies at most 2000 px from the player: an OBJECTIVE anchor may use the whole band, any other its jittered distance.
		var anchor_far := 2000.0
		if def.anchor_rule != SpawnPlacement.RelativeTo.OBJECTIVE:
			anchor_far = minf(def.anchor_distance * SpawnPlacement.JITTER_DISTANCE_MAX, 2000.0)
		var fight := anchor_far + max_lose + Encounter.LEASH_FIGHT_MARGIN
		var leash := minf(maxf(def.leash_radius, maxf(far + Encounter.LEASH_SPAWN_MARGIN, fight)), Encounter.DYNAMIC_LEASH_MAX)
		worst[id] = leash
		assert_lt(far + Encounter.LEASH_SPAWN_MARGIN, Encounter.DYNAMIC_LEASH_MAX, "%s: the 4500 cap never binds" % id)
	assert_almost_eq(worst[&"sniper_ambush"] as float, 4175.0, 1.0, "the sniper behind an anchor ahead: 1625 + 1750 + 800")
	var flank := EncounterDefinition.new()
	flank.anchor_rule = SpawnPlacement.RelativeTo.PLAYER_AHEAD
	flank.anchor_distance = 1300.0
	flank.anchor_spread_deg = 40.0
	var flank_entry := EncounterEntry.new()
	flank_entry.relative_to = SpawnPlacement.RelativeTo.PLAYER_LEFT
	flank_entry.distance = 1300.0
	assert_almost_eq(_worst_far(flank, flank_entry, ctx) + 800.0, 3683.0, 2.0, "the flank fighters, 125 degrees apart")
	assert_almost_eq(worst[&"scout"] as float, 2750.0, 1.0)
	assert_almost_eq(worst[&"heavy_patrol"] as float, 3800.0, 1.0)
	assert_almost_eq(worst[&"convoy"] as float, 3600.0, 1.0)


func test_n1_every_anchor_is_1200_to_2000_from_the_player_and_the_leash_covers_the_fight() -> void:
	for rec: Dictionary in _run_sweep():
		var d: float = rec.anchor.distance_to(PLAYER_POS)
		assert_gte(d, 1200.0, "%s seed %d: anchor outside the view floor" % [rec.id, rec.seed])
		assert_lte(d, 2000.0, "%s seed %d: anchor inside the 2000 bound" % [rec.id, rec.seed])
		assert_gte(rec.leash, d + rec.max_lose + 300.0 - 0.01, "%s seed %d: the fight term" % [rec.id, rec.seed])
		var far := 0.0
		for m: Dictionary in rec.members:
			if not m.bespoke:
				far = maxf(far, rec.anchor.distance_to(m.pos))
		assert_gte(rec.leash, far + 800.0 - 0.01, "%s seed %d: the spawn term" % [rec.id, rec.seed])
		assert_lte(rec.leash, Encounter.DYNAMIC_LEASH_MAX)


func test_n1_spawn_at_far_end_anchors_give_the_documented_leashes() -> void:
	var cases := {&"scout": [1750.0, 2750.0], &"heavy_patrol": [2000.0, 3800.0], &"convoy": [2000.0, 3600.0]}
	for id: StringName in cases:
		var w := _world()
		var enc: Encounter = w.director.spawn_at(_defs[id], PLAYER_POS + AHEAD * float(cases[id][0]))
		_quiet(enc)
		assert_almost_eq(enc.leash_radius, float(cases[id][1]), 1.0, "%s at %d px" % [id, int(cases[id][0])])
		_free_world(w)
	var w2 := _world()
	var amb: Encounter = w2.director.spawn_at(_defs[&"sniper_ambush"], PLAYER_POS + AHEAD * 1625.0)
	_quiet(amb)
	var expect := maxf(1625.0 + 1500.0 + 300.0, _farthest_plain(amb) + 800.0)
	assert_almost_eq(amb.leash_radius, expect, 1.0, "sniper ambush: max(3425, farthest placed point + 800)")
	assert_gte(amb.leash_radius, 3425.0)
	assert_eq(EncounterCatalog.max_lose_of((_defs[&"sniper_ambush"] as EncounterDefinition).scenes()), 1500.0)
	assert_eq(EncounterCatalog.max_lose_of((_defs[&"scout"] as EncounterDefinition).scenes()), 700.0)
	assert_eq(EncounterCatalog.max_lose_of((_defs[&"heavy_patrol"] as EncounterDefinition).scenes()), 1500.0)
	assert_eq(EncounterCatalog.max_lose_of((_defs[&"convoy"] as EncounterDefinition).scenes()), 1300.0)


# ── Row 11: a sustained fight never leashes anyone ───────────────────────────────────────────────

## A hand-ticked round never flies, so a 15 s fight would run every shooter's pool dry: expire the pooled ordnance in flight, as a
## lifetime would (the pool recycles on a deferred call, hence the frame the caller yields).
func _expire_ordnance(container: Node, enc: Encounter) -> void:
	for c: Node in container.get_children():
		if not enc.has_member(c) and c.has_signal(&"expired"):
			c.emit_signal(&"expired")


func _fight(id: StringName, anchor_distance: float, old_leash: float) -> void:
	var w := _world()
	var enc: Encounter = w.director.spawn_at(_defs[id], PLAYER_POS + AHEAD * anchor_distance)
	_quiet(enc)
	w.h.player.velocity = Vector2.ZERO
	var farthest := 0.0
	var reached := {}
	for t in 900:
		for m: Node2D in enc.live_members():
			_tick(m)
		w.director.tick(DT)
		if t % 30 == 29:
			_expire_ordnance(w.container, enc)
			await get_tree().process_frame
		assert_true(enc.engaged(), "%s: the encounter stays engaged (tick %d)" % [id, t])
		for m: Node2D in enc.live_members():
			var lc := _lifecycle(m)
			assert_ne(lc, AnchorIdle.Lifecycle.LEASHED, "%s: %s leashed at tick %d" % [id, m.name, t])
			if lc in COMBAT:
				reached[m] = true
			farthest = maxf(farthest, m.global_position.distance_to(enc.anchor))
	for m: Node2D in enc.live_members():
		assert_true(reached.has(m), "%s: %s reached COMBAT" % [id, m.name])
	print("fight %s: farthest member %.0f px from the anchor; old leash %.0f, instance leash %.0f" % [id, farthest, old_leash, enc.leash_radius])
	assert_lt(farthest, enc.leash_radius, "%s: under the instance leash" % id)
	assert_gt(farthest, old_leash, "%s: the fight reaches past the revision-2 leash, or the row proves nothing" % id)
	_free_world(w)


func test_a_scout_fighting_a_stationary_player_1750_px_away_is_never_leashed() -> void:
	await _fight(&"scout", 1750.0, 1800.0)


func test_a_heavy_patrol_fighting_a_stationary_player_2000_px_away_is_never_leashed() -> void:
	await _fight(&"heavy_patrol", 2000.0, 2300.0)


# ── Salvage event (Phase 13 t11, §2.14, §4.11) ───────────────────────────────────────────────────

const SALVAGE_SCENE := "res://assault/scenes/enemies/salvage_drone/salvage_drone.tscn"


## A dynamic roll that finds nothing (one definition of weight 0), so a clock row sees only the event.
func _no_dynamic(w: Dictionary) -> void:
	var zero := EncounterCatalog.hub_dynamic()[0]
	zero.weight = 0.0
	var only: Array[EncounterDefinition] = [zero]
	w.director.dynamic_defs = only


func _live_events(w: Dictionary) -> Array[Encounter]:
	var out: Array[Encounter] = []
	for enc: Encounter in w.director.encounters():
		if enc.definition.kind == EncounterDefinition.Kind.EVENT:
			out.append(enc)
	return out


func _drone_of(enc: Encounter) -> Node2D:
	var members := enc.live_members()
	return members[0] if not members.is_empty() else null


func test_the_salvage_definition_is_an_event_with_no_threat_leash_or_search() -> void:
	var def := EncounterCatalog.salvage_event()
	assert_eq(def.kind, EncounterDefinition.Kind.EVENT)
	assert_eq(def.anchor_rule, SpawnPlacement.RelativeTo.PLAYER_AHEAD)
	assert_eq(def.anchor_distance, 1250.0)
	assert_eq(def.member_count(), 1)
	assert_eq(def.threat(), 0, "a reward, never budgeted")
	assert_eq(def.leash_radius, 0.0)
	assert_eq(def.search_seconds, 0.0)
	assert_false(def.engage_on_spawn)
	assert_eq(def.entries[0].scene.resource_path, SALVAGE_SCENE)


func test_the_event_spawns_one_drone_1250_px_ahead_after_the_rolled_interval() -> void:
	var w := _world(5, true)
	_no_dynamic(w)
	var wait: float = w.director.seconds_until_salvage()
	assert_gte(wait, 120.0)
	assert_lte(wait, 200.0)
	for i in int(wait) - 1:
		w.director.tick(1.0)
	assert_eq(_live_events(w).size(), 0, "not before the interval")
	w.director.tick(2.0)
	var events := _live_events(w)
	assert_eq(events.size(), 1, "one event at the interval")
	var drone := _drone_of(events[0])
	assert_not_null(drone)
	assert_eq(drone.scene_file_path, SALVAGE_SCENE)
	assert_eq(events[0].anchor, PLAYER_POS + AHEAD * 1250.0, "PLAYER_AHEAD 1250 of the moving player")
	assert_eq(drone.global_position, events[0].anchor, "ANCHOR 0")
	assert_gte(drone.global_position.distance_to(PLAYER_POS), 1200.0, "outside the view")
	var next: float = w.director.seconds_until_salvage()
	assert_gte(next, 120.0)
	assert_lte(next, 200.0)
	_quiet_all(w)


func test_the_event_interval_takes_both_ends_of_120_to_200_s() -> void:
	var lo := INF
	var hi := -INF
	for i in 24:
		var w := _world(3000 + i)
		var wait: float = w.director.seconds_until_salvage()
		lo = minf(lo, wait)
		hi = maxf(hi, wait)
		_free_world(w)
	assert_gte(lo, 120.0)
	assert_lte(hi, 200.0)
	assert_lt(lo, 140.0, "the draws spread over the interval (low end %.1f)" % lo)
	assert_gt(hi, 180.0, "the draws spread over the interval (high end %.1f)" % hi)


func test_the_event_is_never_spawned_while_an_encounter_is_engaged() -> void:
	var w := _world(5)
	var enc := _ambient(w, PLAYER_POS + Vector2(0.0, 600.0))
	var stubs := _add_stubs(w, enc, 1)
	w.director.tick(0.0)
	assert_true(enc.engaged(), "a stub within 1500 px of the player is engaged")
	assert_eq(w.director.try_spawn_event(), EncounterDirector.SpawnResult.PACING)
	assert_eq(_live_events(w).size(), 0)
	stubs[0].position = PLAYER_POS + Vector2(0.0, 9000.0)
	w.director.tick(0.0)
	assert_false(enc.engaged())
	assert_eq(w.director.try_spawn_event(), EncounterDirector.SpawnResult.SPAWNED)
	_quiet_all(w)


func test_the_event_is_never_spawned_inside_the_safe_radius_or_beyond_the_sector() -> void:
	var w := _world(5, false, Vector2(1999.0, 0.0))
	assert_eq(w.director.try_spawn_event(), EncounterDirector.SpawnResult.SAFE_ZONE, "1999 px")
	w.h.player.global_position = Vector2(6001.0, 0.0)
	assert_eq(w.director.try_spawn_event(), EncounterDirector.SpawnResult.SAFE_ZONE, "6001 px")
	assert_eq(_live_events(w).size(), 0)
	w.h.player.global_position = Vector2(2001.0, 0.0)
	assert_eq(w.director.try_spawn_event(), EncounterDirector.SpawnResult.SPAWNED, "2001 px")
	_quiet_all(w)


func test_at_most_one_event_is_live() -> void:
	var w := _world(5)
	assert_eq(w.director.try_spawn_event(), EncounterDirector.SpawnResult.SPAWNED)
	_quiet_all(w)
	assert_eq(w.director.try_spawn_event(), EncounterDirector.SpawnResult.CONCURRENCY)
	assert_eq(_live_events(w).size(), 1)


func test_a_refused_event_retries_10_s_later() -> void:
	var w := _world(5, true, Vector2(1000.0, 0.0))
	_no_dynamic(w)
	for i in int(w.director.seconds_until_salvage()) + 1:
		w.director.tick(1.0)
	assert_eq(_live_events(w).size(), 0, "SAFE_ZONE at the interval")
	assert_almost_eq(w.director.seconds_until_salvage(), 10.0, 0.001)
	w.h.player.global_position = PLAYER_POS
	for i in 9:
		w.director.tick(1.0)
	assert_eq(_live_events(w).size(), 0, "not before the retry")
	w.director.tick(1.0)
	assert_eq(_live_events(w).size(), 1, "10 s after the refusal")
	_quiet_all(w)


func test_the_event_counts_toward_the_owned_cap() -> void:
	var w := _world(5)
	w.director.max_owned_members = 0
	assert_eq(w.director.try_spawn_event(), EncounterDirector.SpawnResult.LIVE_CAP)
	w.director.max_owned_members = 1
	assert_eq(w.director.try_spawn_event(), EncounterDirector.SpawnResult.SPAWNED)
	assert_eq(w.director.owned_count(), 1)
	_quiet_all(w)


func test_the_event_adds_no_threat_and_blocks_no_dynamic_spawn() -> void:
	var w := _world(5)
	assert_eq(w.director.try_spawn_event(), EncounterDirector.SpawnResult.SPAWNED)
	_quiet_all(w)
	w.director.tick(0.0)
	assert_eq(w.director.engaged_threat(), 0)
	assert_eq(w.director.dynamic_threat_not_engaged(), 0)
	assert_eq(w.director.dynamic_member_count(), 0, "not a dynamic member")
	assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.SPAWNED, "a first dynamic encounter")
	assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.SPAWNED, "a second: the event holds no slot")
	assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.CONCURRENCY, "the cap is the dynamic one")
	_quiet_all(w)


func test_the_event_is_never_engaged_even_beside_the_player_and_never_cleared() -> void:
	var w := _world(5)
	assert_eq(w.director.try_spawn_event(), EncounterDirector.SpawnResult.SPAWNED)
	_quiet_all(w)
	var enc := _live_events(w)[0]
	_drone_of(enc).global_position = PLAYER_POS + Vector2(100.0, 0.0)
	w.director.tick(0.0)
	assert_false(enc.engaged())
	assert_eq(w.director.engaged_threat(), 0)
	assert_ne(enc.status, Encounter.Status.CLEARED)
	assert_eq(enc.combat_alive(), 0, "never counted as combat")


func test_the_event_ends_when_its_drone_is_gone_and_never_clears() -> void:
	var w := _world(5, true)
	_no_dynamic(w)
	assert_eq(w.director.try_spawn_event(), EncounterDirector.SpawnResult.SPAWNED)
	_quiet_all(w)
	var enc := _live_events(w)[0]
	var dynamic_clock: float = w.director.seconds_until_dynamic()
	_drone_of(enc).queue_free()
	w.director.tick(0.0)
	assert_eq(enc.status, Encounter.Status.ENDED)
	assert_eq(_live_events(w).size(), 0, "dropped from the active list")
	assert_almost_eq(w.director.seconds_until_dynamic(), dynamic_clock, 0.001, "an ended event relaxes no pacing clock")
	assert_eq(w.director.try_spawn_event(), EncounterDirector.SpawnResult.SPAWNED, "the next event may come")
	_quiet_all(w)


func test_an_unnoticed_event_is_cleaned_after_its_life_and_a_10_s_dwell() -> void:
	var w := _world(5)
	assert_eq(w.director.try_spawn_event(), EncounterDirector.SpawnResult.SPAWNED)
	_quiet_all(w)
	var enc := _live_events(w)[0]
	var drone := _drone_of(enc)
	w.h.player.global_position = enc.anchor + Vector2(2500.0, 0.0)
	for i in 98:
		w.director.tick(1.0)
	assert_eq(enc.status, Encounter.Status.ACTIVE, "90 s of life + 8 s of dwell")
	assert_false(drone.is_queued_for_deletion())
	w.director.tick(1.0)
	assert_eq(enc.status, Encounter.Status.CLEANED, "90 s of life + 10 s of dwell")
	assert_true(drone.is_queued_for_deletion())
	assert_eq(_live_events(w).size(), 0)


func test_an_event_with_the_player_still_near_is_never_cleaned() -> void:
	var w := _world(5)
	assert_eq(w.director.try_spawn_event(), EncounterDirector.SpawnResult.SPAWNED)
	_quiet_all(w)
	var enc := _live_events(w)[0]
	w.h.player.global_position = enc.anchor + Vector2(1900.0, 0.0)
	for i in 200:
		w.director.tick(1.0)
	assert_eq(enc.status, Encounter.Status.ACTIVE, "inside reach 780 + 1200")


func test_the_drone_pays_into_the_hub_and_the_event_reaches_780() -> void:
	var w := _world(5)
	assert_eq(w.director.try_spawn_event(), EncounterDirector.SpawnResult.SPAWNED)
	_quiet_all(w)
	var drone := _drone_of(_live_events(w)[0])
	assert_eq(drone.get("reward_parent"), w.h.root, "reward_parent is the hub")
	var scene := load(SALVAGE_SCENE) as PackedScene
	assert_eq(EncounterCatalog.reach_of(scene), 780.0, "idle_radius 80 + perceive_radius 700")
	assert_eq(EncounterCatalog.salvage_event().reach(), 780.0)
	assert_eq(_live_events(w)[0].reach, 780.0)


func test_the_event_anchor_is_1200_to_2000_px_from_the_player_and_clear_of_interactables_by_780() -> void:
	for s in 12:
		var w := _world(40 + s)
		# The exact point (1250 px ahead) lies 700 px from this interactable: inside the 780 reach, so the placement must jitter.
		var thing := PLAYER_POS + AHEAD * 1250.0 + Vector2(0.0, 700.0)
		var things: Array[Vector2] = [thing]
		w.director.interactables = things
		assert_eq(w.director.try_spawn_event(), EncounterDirector.SpawnResult.SPAWNED, "seed %d" % s)
		var enc := _live_events(w)[0]
		var from_player := enc.anchor.distance_to(PLAYER_POS)
		assert_gte(from_player, 1200.0, "seed %d" % s)
		assert_lte(from_player, 2000.0, "seed %d" % s)
		assert_gte(enc.anchor.distance_to(thing), 780.0, "seed %d: the placement reach is 780" % s)
		_quiet_all(w)
		_free_world(w)


# ── Phase 14 t9: the seven combinations and the strike group (plan §2.9) ─────────────────────────

const PH14_IDS: Array[StringName] = [&"swarm_sniper", &"bomber_fighters", &"support_ram", &"carrier_sniper", &"gunship_swarm",
		&"corvette_fighters", &"carrier_escort", &"strike_group", &"carrier_missiles"]
## id -> [weight, threat, members, anchor distance, squads {key: members}], the plan §2.9 table.
const PH14_TABLE := {
	&"swarm_sniper": [0.5, 7, 4, 1400.0, {&"swarm": 3}],
	&"bomber_fighters": [0.5, 8, 3, 1400.0, {&"fighters": 2}],
	&"support_ram": [0.5, 7, 2, 1400.0, {}],
	&"carrier_sniper": [0.5, 20, 2, 1600.0, {}],
	&"gunship_swarm": [0.5, 13, 4, 1600.0, {&"swarm": 3}],
	&"corvette_fighters": [0.5, 9, 3, 1400.0, {&"fighters": 2}],
	&"carrier_escort": [0.5, 22, 5, 1300.0, {&"swarm": 3}],
	&"strike_group": [0.25, 25, 10, 1400.0, {&"swarm": 3, &"fighters": 2}],
	&"carrier_missiles": [0.5, 21, 2, 1600.0, {}],
}
const ROLL_DRAWS := 10000
const ROLL_SIGMAS := 5.0
const FOUR_SHARE_MIN := 0.60


func test_the_catalog_rolls_thirteen_definitions_the_phase_13_four_first() -> void:
	var defs := EncounterCatalog.hub_dynamic()
	assert_eq(defs.size(), 13)
	var ids: Array[StringName] = []
	var total := 0.0
	for d: EncounterDefinition in defs:
		ids.append(d.id)
		total += d.weight
	assert_eq(ids, DYNAMIC_IDS + PH14_IDS, "the Phase 13 four keep their slots; the rest are appended in plan order")
	assert_almost_eq(total, 13.25, 1e-9)
	for id: StringName in PH14_IDS:
		var d: EncounterDefinition = _defs[id]
		assert_eq(d.weight, PH14_TABLE[id][0], "%s weight" % id)
		assert_eq(d.threat(), PH14_TABLE[id][1], "%s threat" % id)
		assert_eq(d.member_count(), PH14_TABLE[id][2], "%s members" % id)
		assert_eq(d.anchor_distance, PH14_TABLE[id][3], "%s anchor distance" % id)
		assert_eq(d.anchor_rule, SpawnPlacement.RelativeTo.OBJECTIVE if id == &"carrier_escort" else SpawnPlacement.RelativeTo.PLAYER_AHEAD)
		var squads := {}
		for e: EncounterEntry in d.entries:
			if e.squad != &"":
				squads[e.squad] = int(squads.get(e.squad, 0)) + e.count
		assert_eq(squads, PH14_TABLE[id][4], "%s squads" % id)


## One new definition through `spawn_at()`: every member placed outside the view, the squads sharing one controller each, one
## shared channel, the table's threat, nobody leashed on the first tick and the leash inside the 4500 cap.
func _check_combination(id: StringName) -> void:
	var t: Array = PH14_TABLE[id]
	var def: EncounterDefinition = _defs[id]
	var w := _world()
	var anchor: Vector2 = PLAYER_POS + AHEAD * float(t[3])
	var enc := w.director.spawn_at(def, anchor) as Encounter
	_quiet(enc)
	var members := enc.live_members()
	assert_eq(members.size(), int(t[2]), "%s: every member placed" % id)
	assert_eq(enc.threat(), int(t[1]), "%s: threat as tabled" % id)
	for e: EncounterEntry in def.entries:
		assert_eq(_members_of(enc, e.scene.resource_path).size(), _count_of(def, e.scene.resource_path), "%s: %s members" % [id, e.scene.resource_path.get_file()])
	assert_not_null(enc.comms, "%s: a channel" % id)
	var boards := {}
	for m: Node2D in members:
		assert_same(m.get_node("Brain").get("comms"), enc.comms, "%s %s: the encounter's channel" % [id, m.name])
		assert_gte(m.global_position.distance_to(PLAYER_POS), 1200.0, "%s %s: outside the view" % [id, m.name])
		var board: Variant = m.get("squad")
		if board != null:
			boards[board] = int(boards.get(board, 0)) + 1
	var sizes: Array = boards.values()
	sizes.sort()
	var want: Array = (t[4] as Dictionary).values()
	want.sort()
	assert_eq(sizes, want, "%s: each squad key shares one SquadController, distinct keys do not" % id)
	assert_gt(enc.leash_radius, 0.0)
	assert_lte(enc.leash_radius, 4500.0, "%s: leash within the cap" % id)
	for m: Node2D in members:
		_tick(m)
	w.director.tick(DT)
	for m: Node2D in enc.live_members():
		assert_ne(_lifecycle(m), AnchorIdle.Lifecycle.LEASHED, "%s %s: not leashed on its first tick" % [id, m.name])
	_free_world(w)


func _count_of(def: EncounterDefinition, path: String) -> int:
	var n := 0
	for e: EncounterEntry in def.entries:
		if e.scene.resource_path == path:
			n += e.count
	return n


func test_swarm_sniper_spawns_as_tabled() -> void:
	_check_combination(&"swarm_sniper")


func test_bomber_fighters_spawns_as_tabled() -> void:
	_check_combination(&"bomber_fighters")


func test_support_ram_spawns_as_tabled() -> void:
	_check_combination(&"support_ram")


func test_carrier_sniper_spawns_as_tabled() -> void:
	_check_combination(&"carrier_sniper")


func test_gunship_swarm_spawns_as_tabled() -> void:
	_check_combination(&"gunship_swarm")


func test_corvette_fighters_spawns_as_tabled() -> void:
	_check_combination(&"corvette_fighters")


func test_carrier_escort_spawns_as_tabled() -> void:
	_check_combination(&"carrier_escort")


func test_strike_group_spawns_as_tabled() -> void:
	_check_combination(&"strike_group")


## Phase 20 (§2.12): where the escort bait (test_escort_bait.gd) can happen in play.
func test_carrier_missiles_spawns_as_tabled() -> void:
	_check_combination(&"carrier_missiles")


func test_carrier_missiles_is_a_carrier_and_a_corvette_clear_of_the_player() -> void:
	var def: EncounterDefinition = _defs[&"carrier_missiles"]
	var w := _world()
	var anchor := PLAYER_POS + AHEAD * 1600.0
	var enc := w.director.spawn_at(def, anchor) as Encounter
	_quiet(enc)
	var carriers := _members_of(enc, EncounterCatalog.CARRIER)
	var corvettes := _members_of(enc, EncounterCatalog.MISSILE_CORVETTE)
	assert_eq([carriers.size(), corvettes.size()], [1, 1])
	assert_eq(carriers[0].global_position, anchor, "the Carrier at the anchor")
	assert_almost_eq(corvettes[0].global_position.distance_to(anchor), 160.0, 0.01, "the Corvette 160 px from it")
	for m: Node2D in enc.live_members():
		assert_gte(m.global_position.distance_to(PLAYER_POS), 1200.0, "%s clear of the view" % m.name)


## Threat 16 + 5 = 21: every budget takes it but Easy's 20.
func test_carrier_missiles_is_never_met_on_easy() -> void:
	for level: int in [EnemyDifficulty.Level.EASY, EnemyDifficulty.Level.NORMAL]:
		EnemyDifficulty.set_override(level)
		var w := _world()
		var expected := EncounterDirector.SpawnResult.THREAT if level == EnemyDifficulty.Level.EASY else EncounterDirector.SpawnResult.SPAWNED
		assert_eq(w.director.try_spawn(_defs[&"carrier_missiles"]), expected, "level %d" % level)
		_quiet_all(w)
		_free_world(w)


func test_the_sniper_of_a_combination_stands_behind_the_player() -> void:
	for id: StringName in [&"swarm_sniper", &"carrier_sniper", &"strike_group"]:
		var w := _world()
		var enc := w.director.spawn_at(_defs[id], PLAYER_POS + AHEAD * float(PH14_TABLE[id][3])) as Encounter
		_quiet(enc)
		var sniper := _members_of(enc, EncounterCatalog.SNIPER)
		assert_eq(sniper.size(), 1, id)
		assert_eq(sniper[0].global_position, PLAYER_POS - AHEAD * 1400.0, "%s: PLAYER_BEHIND 1400" % id)
		_free_world(w)


func test_the_carrier_combinations_are_refused_while_a_carrier_lives() -> void:
	for live: StringName in [&"convoy", &"carrier_sniper", &"carrier_escort", &"carrier_missiles"]:
		var w := _world()
		var first := w.director.spawn_at(_defs[live], PLAYER_POS + AHEAD * 1300.0) as Encounter
		_quiet(first)
		for id: StringName in [&"carrier_sniper", &"carrier_escort", &"convoy", &"carrier_missiles"]:
			assert_eq(w.director.try_spawn(_defs[id]), EncounterDirector.SpawnResult.TYPE_CAP, "%s while %s lives" % [id, live])
		assert_eq(w.director.try_spawn(_defs[&"scout"]), EncounterDirector.SpawnResult.SPAWNED, "the cap is per scene: %s" % live)
		_quiet_all(w)
		_free_world(w)


func test_the_gunship_and_sniper_caps_hold_for_the_new_combinations() -> void:
	var w := _world()
	_quiet(w.director.spawn_at(_defs[&"heavy_patrol"], PLAYER_POS + AHEAD * 1600.0) as Encounter)
	assert_eq(w.director.try_spawn(_defs[&"gunship_swarm"]), EncounterDirector.SpawnResult.TYPE_CAP, "a live heavy gunship")
	_free_world(w)


# ── Roll frequencies ─────────────────────────────────────────────────────────────────────────────

## The ids whose observed frequency is more than [constant ROLL_SIGMAS] binomial standard deviations from weight / total, plus
## `&"four"` when the Phase 13 four together fall under [constant FOUR_SHARE_MIN]. [param freq] is id -> share of n.
func _frequency_failures(freq: Dictionary, defs: Array[EncounterDefinition], n: int) -> Array[StringName]:
	var total := 0.0
	for d: EncounterDefinition in defs:
		total += d.weight
	var bad: Array[StringName] = []
	var four := 0.0
	for d: EncounterDefinition in defs:
		var p := d.weight / total
		var f: float = freq.get(d.id, 0.0)
		if absf(f - p) > ROLL_SIGMAS * sqrt(p * (1.0 - p) / float(n)):
			bad.append(d.id)
		if d.id in DYNAMIC_IDS:
			four += f
	if four < FOUR_SHARE_MIN:
		bad.append(&"four")
	return bad


func test_ten_thousand_rolls_match_the_weights_per_id() -> void:
	var w := _world(20261214)
	var counts := {}
	for i in ROLL_DRAWS:
		var d: EncounterDefinition = w.director._roll_dynamic()
		counts[d.id] = int(counts.get(d.id, 0)) + 1
	var defs := EncounterCatalog.hub_dynamic()
	var freq := {}
	for id: StringName in counts:
		freq[id] = float(counts[id]) / float(ROLL_DRAWS)
	assert_eq(_frequency_failures(freq, defs, ROLL_DRAWS), [] as Array[StringName], "every id within 5 sigma; frequencies %s" % [freq])
	assert_eq(counts.size(), 13, "every definition rolls")
	_free_world(w)


func test_the_frequency_check_rejects_an_id_six_sigma_off() -> void:
	var defs := EncounterCatalog.hub_dynamic()
	var freq := {}
	for d: EncounterDefinition in defs:
		freq[d.id] = d.weight / 13.25
	assert_eq(_frequency_failures(freq, defs, ROLL_DRAWS), [] as Array[StringName], "the exact table passes")
	for d: EncounterDefinition in defs:
		var p := d.weight / 13.25
		var off := 6.0 * sqrt(p * (1.0 - p) / float(ROLL_DRAWS))
		for dir: float in [-1.0, 1.0]:
			var skewed := freq.duplicate()
			skewed[d.id] = p + dir * off
			assert_true(d.id in _frequency_failures(skewed, defs, ROLL_DRAWS), "%s %+d sigma-6 fails" % [d.id, int(dir)])
	# The four's share on its own: a table that keeps every id inside 5 sigma but starves the four cannot exist, so a hand-made
	# one with the four at 0.5 in total must still fail on the share.
	var thin := {}
	for d: EncounterDefinition in defs:
		thin[d.id] = 0.5 / 4.0 if d.id in DYNAMIC_IDS else 0.5 / 9.0
	assert_true(&"four" in _frequency_failures(thin, defs, ROLL_DRAWS))

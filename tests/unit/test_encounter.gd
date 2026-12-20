extends GutTest
## Encounter data and registry rules (Phase 13 t5, docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.6, §2.7, §4.5): the instance
## leash `Encounter.leash_for_placement()` (each term wins in its own case, a 0 definition leash stays 0, the 4500 cap), the catalog's
## off-tree reads (`leash_for()`, `max_lose_of()`, `reach_of()`, `threat_of()`, all read from the shipped `.tres`), `tether_for()` (the
## only place a member tether is built: bespoke scenes get an all-default one), and the registry (`live_members()` pruning, CLEARED,
## `cleanup()`) on stub members that need no brain.

const SWARM_CONFIG: Resource = preload("res://assault/scenes/enemies/swarm_drone/swarm_drone_config.tres")
const BOMBER_CONFIG: Resource = preload("res://assault/scenes/enemies/bomber/bomber_config.tres")
const FIGHTER_CONFIG: Resource = preload("res://assault/scenes/enemies/fighter/fighter_config.tres")
const TWIN_CONFIG: Resource = preload("res://assault/scenes/enemies/twin_laser_drone/twin_laser_drone_config.tres")

const ANCHOR := Vector2(1000.0, -2000.0)


class StubShip extends Node2D:
	var counts_toward_wave_clear: bool = true


func _scene(path: String) -> PackedScene:
	return load(path) as PackedScene


func _def(leash: float = 1800.0, kind: int = EncounterDefinition.Kind.AMBIENT) -> EncounterDefinition:
	var def := EncounterDefinition.new()
	def.id = &"stub"
	def.kind = kind
	def.anchor = ANCHOR
	def.leash_radius = leash
	def.track_grace = 2.0
	def.search_seconds = 5.0
	return def


func _stub(counts: bool = true) -> StubShip:
	var s := StubShip.new()
	s.counts_toward_wave_clear = counts
	add_child_autofree(s)
	return s


# ── leash_for_placement() ────────────────────────────────────────────────────────────────────────

func test_the_definition_leash_wins_when_both_terms_are_smaller() -> void:
	var pts: Array[Vector2] = [ANCHOR + Vector2(500.0, 0.0)]
	# spawn term 500 + 800 = 1300; fight term 300 + 900 + 300 = 1500; definition 1800.
	assert_eq(Encounter.leash_for_placement(1800.0, ANCHOR, pts, ANCHOR + Vector2(0.0, 300.0), 900.0), 1800.0)


func test_the_spawn_term_wins_for_a_member_placed_far_from_the_anchor() -> void:
	var pts: Array[Vector2] = [ANCHOR + Vector2(200.0, 0.0), ANCHOR + Vector2(0.0, -1500.0)]
	# spawn term 1500 + 800 = 2300 > fight term 0 + 900 + 300 = 1200 and the definition 1800.
	assert_eq(Encounter.leash_for_placement(1800.0, ANCHOR, pts, ANCHOR, 900.0), 2300.0)


func test_the_fight_term_wins_when_the_player_was_far_from_the_anchor() -> void:
	var pts: Array[Vector2] = [ANCHOR + Vector2(200.0, 0.0)]
	# fight term 1800 + 900 + 300 = 3000 > spawn term 1000 and the definition 1800.
	assert_eq(Encounter.leash_for_placement(1800.0, ANCHOR, pts, ANCHOR + Vector2(1800.0, 0.0), 900.0), 3000.0)


func test_a_zero_definition_leash_stays_zero() -> void:
	var pts: Array[Vector2] = [ANCHOR + Vector2(3000.0, 0.0)]
	assert_eq(Encounter.leash_for_placement(0.0, ANCHOR, pts, ANCHOR + Vector2(1800.0, 0.0), 900.0), 0.0,
			"no leash (the Salvage event) is never widened into one")


func test_no_placed_points_returns_the_definition_leash() -> void:
	var none: Array[Vector2] = []
	assert_eq(Encounter.leash_for_placement(1800.0, ANCHOR, none, ANCHOR + Vector2(1800.0, 0.0), 900.0), 1800.0)


func test_the_4500_cap_binds_on_a_far_point() -> void:
	var pts: Array[Vector2] = [ANCHOR + Vector2(9000.0, 0.0)]
	assert_eq(Encounter.leash_for_placement(1800.0, ANCHOR, pts, ANCHOR, 900.0), Encounter.DYNAMIC_LEASH_MAX)
	var at_anchor: Array[Vector2] = [ANCHOR]
	assert_eq(Encounter.leash_for_placement(1800.0, ANCHOR, at_anchor, ANCHOR + Vector2(8000.0, 0.0), 900.0),
			Encounter.DYNAMIC_LEASH_MAX, "the fight term is capped too")


# ── The catalog's off-tree reads ─────────────────────────────────────────────────────────────────

func test_leash_for_reads_lose_radius_from_the_shipped_config() -> void:
	assert_eq(EncounterCatalog.leash_for([_scene(EncounterCatalog.SWARM_DRONE)]),
			clampf(float(SWARM_CONFIG.lose_radius) + 800.0, 1800.0, 3000.0), "swarm: read from the .tres, clamped up")
	assert_eq(EncounterCatalog.leash_for([_scene(EncounterCatalog.BOMBER)]), float(BOMBER_CONFIG.lose_radius) + 800.0,
			"bomber: inside the clamp, so the config value shows through")


func test_leash_for_ignores_bespoke_scenes_and_is_zero_with_only_bespoke_ones() -> void:
	var carrier := _scene(EncounterCatalog.CARRIER)
	assert_eq(EncounterCatalog.leash_for([carrier]), 0.0)
	assert_eq(EncounterCatalog.leash_for([_scene(EncounterCatalog.TWIN_LASER_PAIR_SPAWN), _scene(EncounterCatalog.DREADNOUGHT)]), 0.0)
	# The Carrier's 1800 lose radius would give 2600; only the fighter's 900 counts.
	assert_eq(EncounterCatalog.leash_for([carrier, _scene(EncounterCatalog.FIGHTER)]), 1800.0)
	assert_eq(EncounterCatalog.max_lose_of([carrier, _scene(EncounterCatalog.FIGHTER)]), float(FIGHTER_CONFIG.lose_radius))
	assert_eq(EncounterCatalog.max_lose_of([carrier]), 0.0)


func test_reach_and_threat_are_read_off_tree() -> void:
	var fighter := _scene(EncounterCatalog.FIGHTER)
	assert_eq(EncounterCatalog.reach_of(fighter), float(FIGHTER_CONFIG.idle_radius) + float(FIGHTER_CONFIG.perceive_radius))
	assert_eq(EncounterCatalog.threat_of(fighter), int(FIGHTER_CONFIG.threat_cost))
	var pair := _scene(EncounterCatalog.TWIN_LASER_PAIR_SPAWN)
	assert_eq(EncounterCatalog.threat_of(pair), 2 * int(TWIN_CONFIG.threat_cost), "a twin spawner costs its two drones")
	assert_eq(EncounterCatalog.reach_of(pair), float(TWIN_CONFIG.idle_radius) + float(TWIN_CONFIG.perceive_radius))
	assert_eq(EncounterCatalog.threat_of(null), 0)


func test_definition_threat_and_member_count() -> void:
	var def := _def()
	def.entries.append(EncounterEntry.new(_scene(EncounterCatalog.FIGHTER), 2))
	def.entries.append(EncounterEntry.new(_scene(EncounterCatalog.TWIN_LASER_PAIR_SPAWN), 1))
	assert_eq(def.member_count(), 4, "two fighters + a pair's two drones")
	assert_eq(def.threat(), 2 * int(FIGHTER_CONFIG.threat_cost) + 2 * int(TWIN_CONFIG.threat_cost))


# ── tether_for() ─────────────────────────────────────────────────────────────────────────────────

func _assert_default_tether(t: EncounterTether, label: String) -> void:
	var d := EncounterTether.new()
	for f: String in ["leash_radius", "track_grace", "search_seconds", "reengage_notice_factor", "engage_on_spawn", "slot_index",
			"slot_count", "no_search_center", "no_search_radius"]:
		assert_eq(t.get(f), d.get(f), "%s: %s is the default" % [label, f])


func test_a_bespoke_scene_gets_an_all_default_tether_whatever_the_encounter() -> void:
	var def := _def(2400.0)
	def.engage_on_spawn = true
	var enc := Encounter.new(def, ANCHOR, Vector2(5.0, 5.0))
	for path: String in EncounterCatalog.BESPOKE_SCENES:
		_assert_default_tether(EncounterCatalog.tether_for(path, enc, 3, 6), path)


func test_a_plain_scene_gets_the_encounters_numbers_and_its_slot() -> void:
	var def := _def(2400.0)
	def.engage_on_spawn = true
	var enc := Encounter.new(def, ANCHOR, Vector2(5.0, 5.0))
	var t := EncounterCatalog.tether_for(EncounterCatalog.FIGHTER, enc, 1, 2)
	assert_eq(t.leash_radius, 2400.0)
	assert_eq(t.track_grace, 2.0)
	assert_eq(t.search_seconds, 5.0)
	assert_true(t.engage_on_spawn)
	assert_eq(t.reengage_notice_factor, 0.5)
	assert_eq(t.no_search_center, Vector2(5.0, 5.0))
	assert_eq(t.no_search_radius, 1000.0)
	assert_eq(t.slot_index, 1)
	assert_eq(t.slot_count, 2)
	enc.leash_radius = 3100.0  # an instance leash (DYNAMIC) is what the tether carries, not the definition's
	assert_eq(EncounterCatalog.tether_for(EncounterCatalog.FIGHTER, enc, 0, 1).leash_radius, 3100.0)


# ── The registry ─────────────────────────────────────────────────────────────────────────────────

func test_live_members_prunes_freed_and_queued_members() -> void:
	var enc := Encounter.new(_def(), ANCHOR)
	var a := _stub()
	var b := _stub()
	var c := _stub()
	for s: StubShip in [a, b, c]:
		enc.add_member(s, EncounterTether.new(), false)
	enc.add_member(a, EncounterTether.new(), false)  # a second add is ignored
	assert_eq(enc.live_members().size(), 3)
	b.free()
	c.queue_free()
	var live := enc.live_members()
	assert_eq(live.size(), 1)
	assert_eq(live[0], a)
	assert_true(enc.has_member(a))


func test_cleared_once_every_combat_member_is_dead_and_a_non_combatant_does_not_hold_it_open() -> void:
	var enc := Encounter.new(_def(), ANCHOR)
	var fighter := _stub(true)
	var cache := _stub(false)
	enc.add_member(fighter, EncounterTether.new(), false)
	enc.add_member(cache, EncounterTether.new(), false)
	enc.tick(0.1, TargetInfo.new())
	assert_eq(enc.status, Encounter.Status.ACTIVE, "a combat member alive")
	assert_eq(enc.combat_alive(), 1)
	fighter.free()
	enc.tick(0.1, TargetInfo.new())
	assert_eq(enc.status, Encounter.Status.CLEARED, "the non-combatant left alive does not hold it open")


func test_an_encounter_that_never_had_a_combat_member_is_never_cleared() -> void:
	var enc := Encounter.new(_def(), ANCHOR)
	enc.tick(0.1, TargetInfo.new())
	assert_eq(enc.status, Encounter.Status.ACTIVE)


func test_an_event_ends_when_no_member_is_left() -> void:
	var enc := Encounter.new(_def(0.0, EncounterDefinition.Kind.EVENT), ANCHOR)
	var cache := _stub(false)
	enc.add_member(cache, EncounterTether.new(), false)
	enc.tick(0.1, TargetInfo.new())
	assert_eq(enc.status, Encounter.Status.ACTIVE)
	cache.free()
	enc.tick(0.1, TargetInfo.new())
	assert_eq(enc.status, Encounter.Status.ENDED)


func test_cleanup_queues_every_member_and_marks_it_cleaned() -> void:
	var enc := Encounter.new(_def(), ANCHOR)
	var mine := _stub()
	var adopted := _stub()
	var outsider := _stub()
	enc.add_member(mine, EncounterTether.new(), false)
	enc.add_member(adopted, EncounterTether.new(), true)
	enc.cleanup()
	assert_true(mine.is_queued_for_deletion())
	assert_true(adopted.is_queued_for_deletion(), "adopted members are cleaned with it")
	assert_false(outsider.is_queued_for_deletion())
	assert_eq(enc.status, Encounter.Status.CLEANED)


func test_engaged_without_an_idle_needs_a_seen_player_within_1500_px() -> void:
	var enc := Encounter.new(_def(), ANCHOR)
	var s := _stub()
	s.global_position = Vector2(0.0, 1300.0)
	enc.add_member(s, EncounterTether.new(), false)
	assert_false(enc.engaged(), "before any tick there is no player")
	var near := TargetInfo.new()
	near.has_target = true
	near.position = Vector2.ZERO
	enc.tick(0.1, near)
	assert_true(enc.engaged(), "1300 px from the player seen by tick()")
	var far := TargetInfo.new()
	far.has_target = true
	far.position = Vector2(0.0, -400.0)
	enc.tick(0.1, far)
	assert_false(enc.engaged(), "1700 px")

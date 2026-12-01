## The Dreadnought's reinforcements (docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.11; Phase 12 t11): destroying a WEAPON part breaches its wreck and two Gatling
## Interceptors burst out of the part's own `Bay` (`ReinforcementBay.Trigger.ON_OWN_DESTROYED`, Ph12 §2.2) through a `Mouth` outside the hull rectangle. Intent
## tests, every row in both harnesses (IDEAS §40) except the Assault fire row.
##
## Spawned through `tests/helpers/dreadnought_fixture.gd` quiet (its guns silent) with the escort caps written back (`CAPS`) and BRAIN-TICKED through
## `FIXTURE.hand_tick()` (the brain ticks the bays while engaged); parts die through their real damage path (`kill_part`). The escorts' own physics does not run
## between synchronous ticks, so a launch's positions are exactly where the bay put them. Row 8 (the fire row) is the one real-physics row (16x, tick-paced:
## tests/README.md -> Gate time rule 1).
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const FIXTURE: GDScript = preload("res://tests/helpers/dreadnought_fixture.gd")
const GATLING_PATH := "res://assault/scenes/enemies/gatling_interceptor/gatling_interceptor.tscn"

const MODES := ["open_space", "assault"]
const DT := 1.0 / 60.0
const TUBE := &"torpedo_tube"
const RACK := &"missile_rack"
const PORT := &"broadside_port"
const STARBOARD := &"broadside_starboard"
const WEAPONS: Array[StringName] = [TUBE, RACK, PORT, STARBOARD]
## Each weapon's Mouth in the hull's local frame (plan §2.11), every one outside the 208 x 448 rectangle.
const MOUTHS := {
	TUBE: Vector2(0.0, 250.0), RACK: Vector2(130.0, 110.0), PORT: Vector2(132.0, 20.0), STARBOARD: Vector2(-132.0, 20.0),
}
const HULL_HALF := Vector2(104.0, 224.0)
## The shipped escort caps with the guns and the ram silenced (the fixture's `quiet` would also zero the escort caps, and its writes win over `props`).
const CAPS := {"escort_cap_open_space": 6, "escort_cap_assault": 4, "max_concurrent_attacks": 0, "critical_max_concurrent_attacks": 0, "ram_first_delay": 1e6}
## Seconds from launch to the first round in the escort container (Assault): the plan's 3 s (the pair measures about 1.8 s).
const FIRST_FIRE := 3.0
const _SPEEDUP := 16

var _roots: Array[Node] = []
var _saved_time_scale: float = 1.0
var _saved_ticks: int = 60
var _saved_max_steps: int = 8
var _clock_scaled: bool = false


func after_each() -> void:
	_restore_clock()
	_roots.clear()


func _scale_clock() -> void:
	if _clock_scaled:
		return
	_saved_time_scale = Engine.time_scale
	_saved_ticks = Engine.physics_ticks_per_second
	_saved_max_steps = Engine.max_physics_steps_per_frame
	_clock_scaled = true
	Engine.physics_ticks_per_second = _saved_ticks * _SPEEDUP
	Engine.max_physics_steps_per_frame = _saved_max_steps * _SPEEDUP
	Engine.time_scale = _saved_time_scale * _SPEEDUP


func _restore_clock() -> void:
	if not _clock_scaled:
		return
	_clock_scaled = false
	Engine.time_scale = _saved_time_scale
	Engine.physics_ticks_per_second = _saved_ticks
	Engine.max_physics_steps_per_frame = _saved_max_steps


# ── Helpers ──────────────────────────────────────────────────────────────────────────────────────

func _world(mode: String):
	for old in _roots:
		if is_instance_valid(old) and old.is_inside_tree():
			old.get_parent().remove_child(old)
	var h = HARNESS.open_space() if mode == "open_space" else HARNESS.assault()
	add_child_autofree(h.root)
	_roots.append(h.root)
	h.player.global_position = Vector2(640.0, 6000.0) if mode == "open_space" else Vector2(640.0, 560.0)
	return h


## A quiet Dreadnought with the escort caps back, its own physics off, and one tick run so the brain is engaged.
func _spawn(h, props: Dictionary = {}) -> Dreadnought:
	var writes := CAPS.duplicate()
	writes.merge(props, true)
	var d: Dreadnought = FIXTURE.spawn(h, {"quiet": false, "props": writes})
	FIXTURE.hand_tick(d, DT)
	return d


func _run(d: Dreadnought, seconds: float) -> void:
	for i in roundi(seconds / DT):
		FIXTURE.hand_tick(d, DT)


func _bay(d: Dreadnought, id: StringName) -> ReinforcementBay:
	return d.part(id).get_node("Bay") as ReinforcementBay


func _light(d: Dreadnought, id: StringName) -> StateLight:
	return d.part(id).get_node("Light") as StateLight


func _cap(d: Dreadnought) -> int:
	return d.config.escort_cap_assault if d.is_assault() else d.config.escort_cap_open_space


# ══ 1. The bays as authored ═════════════════════════════════════════════════════════════════════

func test_each_weapon_carries_an_on_own_destroyed_bay_of_two_gatling_interceptors(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	for id in WEAPONS:
		var bay := _bay(d, id)
		assert_not_null(bay, "%s: %s has a Bay" % [mode, id])
		assert_eq(bay.bay_id, id, "%s: bay_id is the part id" % mode)
		assert_eq(bay.trigger, ReinforcementBay.Trigger.ON_OWN_DESTROYED, "%s: %s breaches on its own death" % [mode, id])
		assert_eq(bay.payload_scene.resource_path, GATLING_PATH)
		assert_eq(bay.assault_payload_scene.resource_path, GATLING_PATH)
		assert_eq(bay.count_for(false), 2)
		assert_eq(bay.count_for(true), 2)
		assert_almost_eq(bay.door_seconds, 0.8, 1e-6)
		assert_almost_eq(bay.open_hold_seconds, 0.6, 1e-6)
		var mouth := d.to_local(bay.mouth_position())
		assert_almost_eq(mouth.x, (MOUTHS[id] as Vector2).x, 0.01, "%s: %s Mouth x" % [mode, id])
		assert_almost_eq(mouth.y, (MOUTHS[id] as Vector2).y, 0.01, "%s: %s Mouth y" % [mode, id])
		assert_true(absf(mouth.x) > HULL_HALF.x or absf(mouth.y) > HULL_HALF.y, "%s: %s Mouth is outside the hull rectangle" % [mode, id])
	for id in [Dreadnought.SHIELD_GENERATOR, Dreadnought.CORE, Dreadnought.ENGINE_PORT, Dreadnought.ENGINE_STARBOARD]:
		assert_null(d.part(id).get_node_or_null(^"Bay"), "%s: %s has no bay" % [mode, id])
	assert_eq(d.reinforcements().bay_ids().size(), 4, "%s: exactly the four weapon bays" % mode)
	assert_eq(d.reinforcements().live_count(), 0, "%s: nothing is out until a weapon dies" % mode)


# ══ 2. A weapon's death breaches its own wreck ══════════════════════════════════════════════════

func test_each_weapons_death_launches_two_interceptors_from_its_own_mouth_after_the_door_time(mode: String = use_parameters(MODES)) -> void:
	for id in WEAPONS:
		var h = _world(mode)
		var d := _spawn(h)
		assert_true(d.brain().is_engaged(), "%s: precondition: the brain is engaged" % mode)
		var launched: Array = []
		# Measured in the launch call itself: the hull keeps moving through the ticks after it.
		var on_launch := func(bay_id: StringName, escorts: Array) -> void:
			var seen: Array = []
			for escort in escorts:
				seen.append([d.to_local(escort.global_position), escort.global_position.distance_to(_bay(d, bay_id).mouth_position())])
			launched.append([bay_id, escorts.duplicate(), seen])
		d.reinforcements().launched.connect(on_launch)
		FIXTURE.kill_part(d, id)
		assert_true(d.reinforcements().is_breaching(id), "%s: %s: the bay is breaching" % [mode, id])
		_run(d, 0.7)
		assert_eq(d.reinforcements().live_count(), 0, "%s: %s: nothing out before the 0.8 s door time" % [mode, id])
		_run(d, 0.15)
		assert_eq(launched.size(), 1, "%s: %s: one launch" % [mode, id])
		assert_eq(launched[0][0], id)
		var escorts: Array = launched[0][1]
		assert_eq(escorts.size(), 2, "%s: %s: two escorts" % [mode, id])
		for k in escorts.size():
			var escort: Node = escorts[k]
			assert_eq(escort.scene_file_path, GATLING_PATH, "%s: %s: a Gatling Interceptor" % [mode, id])
			var local: Vector2 = launched[0][2][k][0]
			assert_true(absf(local.x) > HULL_HALF.x or absf(local.y) > HULL_HALF.y, "%s: %s: spawned outside the hull rectangle (%s)" % [mode, id, local])
			assert_lt(float(launched[0][2][k][1]), 15.0, "%s: %s: at its own Mouth" % [mode, id])
			assert_true(escort.is_in_group(d.owner_group()), "%s: %s: in the Dreadnought's owner group" % [mode, id])
			assert_eq(escort.get_parent(), EscortContainer.of(d), "%s: %s: in the escort container" % [mode, id])
		_run(d, 1.0)
		assert_true(d.reinforcements().is_dead(id), "%s: %s: one breach, then the bay is dead for good" % [mode, id])
		assert_eq(d.reinforcements().launches(id), 1)
		d.queue_free()


func test_the_wrecks_light_is_charging_through_the_breach_and_off_after(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	FIXTURE.kill_part(d, PORT)
	assert_eq(_light(d, PORT).get_state(), StateLight.State.OFF, "%s: precondition: the wreck's light is out" % mode)
	_run(d, 0.4)
	assert_eq(_light(d, PORT).get_state(), StateLight.State.CHARGING, "%s: CHARGING while the doors open" % mode)
	_run(d, 0.5)
	assert_eq(d.reinforcements().live_count(), 2, "%s: precondition: launched" % mode)
	assert_eq(_light(d, PORT).get_state(), StateLight.State.CHARGING, "%s: and while they stay open" % mode)
	_run(d, 0.7)
	assert_eq(_light(d, PORT).get_state(), StateLight.State.OFF, "%s: OFF once they close" % mode)


# ══ 3. The cap ══════════════════════════════════════════════════════════════════════════════════

func test_four_weapons_killed_in_a_second_never_put_more_than_the_cap_out(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	var cap := _cap(d)
	assert_eq(cap, 4 if mode == "assault" else 6, "%s: the shipped cap" % mode)
	var peak := 0
	for i in WEAPONS.size():
		FIXTURE.kill_part(d, WEAPONS[i])
		for j in roundi(0.25 / DT):
			FIXTURE.hand_tick(d, DT)
			peak = maxi(peak, d.reinforcements().live_count())
	_run(d, 2.5)
	peak = maxi(peak, d.reinforcements().live_count())
	assert_eq(d.reinforcements().live_count(), cap, "%s: filled to the cap" % mode)
	assert_lte(peak, cap, "%s: never above it" % mode)
	var skipped := 0
	for id in WEAPONS:
		skipped += d.reinforcements().skipped(id)
		assert_true(d.reinforcements().is_dead(id), "%s: %s: spent, no retry" % [mode, id])
	assert_eq(skipped, 1 if mode == "open_space" else 2, "%s: the breaches the cap refused are counted" % mode)


# ══ 4. Death ════════════════════════════════════════════════════════════════════════════════════

func test_a_weapon_killed_during_the_death_sequence_launches_nothing(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	d.death_duration = 30.0
	FIXTURE.kill_part(d, Dreadnought.CORE)
	assert_true(d.is_dying(), "%s: precondition: the death started" % mode)
	FIXTURE.kill_part(d, TUBE)
	FIXTURE.kill_part(d, PORT)
	_run(d, 3.0)
	assert_eq(d.reinforcements().live_count(), 0, "%s: no escort" % mode)
	assert_null(EscortContainer.of(d), "%s: nothing ever spawned (no container was made)" % mode)


func test_the_core_killed_mid_breach_launches_nothing_and_scuttles_the_live_ones(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	d.death_duration = 30.0
	FIXTURE.kill_part(d, TUBE)
	_run(d, 1.0)
	var out := d.reinforcements().escorts()
	assert_eq(out.size(), 2, "%s: precondition: the tube's pair is out" % mode)
	var died: Array[int] = [0]
	for escort in out:
		(escort as BaseEnemy).died.connect(func() -> void: died[0] += 1)
	FIXTURE.kill_part(d, RACK)
	_run(d, 0.4)
	FIXTURE.kill_part(d, Dreadnought.CORE)
	assert_eq(died[0], 2, "%s: the live pair was scuttled in the death call" % mode)
	_run(d, 2.0)
	assert_eq(d.reinforcements().launches(RACK), 0, "%s: the rack's breach, caught mid-OPENING, never launches" % mode)
	assert_eq(d.reinforcements().live_count(), 0, "%s: nothing is alive" % mode)


# ══ 5. Brain gating ═════════════════════════════════════════════════════════════════════════════

func test_an_emp_holds_a_breach_mid_opening_and_it_goes_on_after(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	FIXTURE.kill_part(d, STARBOARD)
	_run(d, 0.4)
	d.brain().on_emp_started()
	assert_eq(_light(d, STARBOARD).get_state(), StateLight.State.OFF, "%s: the held doors closed" % mode)
	assert_eq(d.reinforcements().live_count(), 0, "%s: nothing out" % mode)
	# The brain is not ticked through the window: the bays are held. Ticking them with `active` false (what a ticked brain would never do) changes nothing.
	d.reinforcements().tick(2.0, false)
	assert_eq(d.reinforcements().live_count(), 0, "%s: a held breach never launches" % mode)
	_run(d, 0.9)
	assert_eq(d.reinforcements().live_count(), 2, "%s: the brain's tick resumes the cycle and it launches after the full door time" % mode)


func test_the_shield_generator_engines_and_core_have_no_bay_so_losing_them_launches_nothing(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	for id in [Dreadnought.SHIELD_GENERATOR, Dreadnought.ENGINE_PORT, Dreadnought.ENGINE_STARBOARD]:
		FIXTURE.kill_part(d, id)
	_run(d, 3.0)
	assert_eq(d.reinforcements().live_count(), 0, "%s: no escort from a generator or an engine" % mode)
	for id in WEAPONS:
		assert_false(d.reinforcements().is_breaching(id), "%s: %s untouched" % [mode, id])


# ══ 6. Scoring and the wake ═════════════════════════════════════════════════════════════════════

func test_a_bay_launched_escort_is_announced_on_boss_escort_spawned_and_pays_score(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	var announced: Array = []
	var orphans: Array = []
	var on_escort := func(e: Node, boss: Node) -> void: announced.append([e, boss])
	var on_orphan := func(e: Node) -> void: orphans.append(e)
	EventBus.boss_escort_spawned.connect(on_escort)
	EventBus.enemy_spawned_orphan.connect(on_orphan)
	var tracker := ScoreTracker.new()
	add_child_autofree(tracker)
	tracker.start_tracking()
	tracker.set_process(false)
	tracker.set("_combo", 2.0)
	FIXTURE.kill_part(d, RACK)
	_run(d, 1.0)
	EventBus.boss_escort_spawned.disconnect(on_escort)
	EventBus.enemy_spawned_orphan.disconnect(on_orphan)
	assert_eq(announced.size(), 2, "%s: one announcement per escort" % mode)
	for pair in announced:
		assert_eq(pair[1], d, "%s: with the Dreadnought as the boss" % mode)
	assert_eq(orphans.size(), 0, "%s: never enemy_spawned_orphan" % mode)
	var escort := announced[0][0] as BaseEnemy
	var value := escort.score_value
	assert_gt(value, 0, "%s: precondition: worth something" % mode)
	escort.health.set_health(0)
	assert_eq(tracker.get_total_score(), int(floor(value * 2.0)), "%s: a kill pays score_value x combo" % mode)


func test_the_wake_exempts_the_group_a_bay_launched_escort_is_in(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	FIXTURE.kill_part(d, TUBE)
	_run(d, 1.0)
	var escorts := d.reinforcements().escorts()
	assert_eq(escorts.size(), 2, "%s: precondition" % mode)
	for escort in escorts:
		assert_true(escort.is_in_group(d.owner_group()), "%s: the escort is in the group every puff exempts (test_dreadnought_wake.gd row: the owner set takes no damage)" % mode)


# ══ 7. The escorts fire soon after launch (Assault, 16x) ════════════════════════════════════════

func test_assault_escorts_fire_within_three_seconds_of_launch() -> void:
	_scale_clock()
	var h = _world("assault")
	var d := _spawn(h)
	FIXTURE.kill_part(d, RACK)
	var waited := 0.0
	while d.reinforcements().live_count() == 0 and waited < 3.0:
		d.reinforcements().tick(DT, true)
		waited += DT
	var escorts := d.reinforcements().escorts()
	assert_eq(escorts.size(), 2, "precondition: the pair is out")
	var first := -1.0
	var elapsed := 0.0
	while elapsed < 8.0 and first < 0.0:
		await get_tree().physics_frame
		elapsed += 1.0 / Engine.physics_ticks_per_second * Engine.time_scale
		var box := EscortContainer.of(d)
		if box == null:
			continue
		for child in box.get_children():
			if child is EnemyBullet:
				for escort in escorts:
					if is_instance_valid(escort) and _owned_by(child, escort):
						first = elapsed
	assert_between(first, 0.0, FIRST_FIRE, "the pair put a round into the escort container within %.1f s of launch" % FIRST_FIRE)


## True when [param bullet] came out of one of [param escort]'s own pools.
func _owned_by(bullet: Node, escort: Node) -> bool:
	for pool in escort.find_children("*", "BulletPool", true, false):
		if (pool as BulletPool)._active.has(bullet):
			return true
	return false

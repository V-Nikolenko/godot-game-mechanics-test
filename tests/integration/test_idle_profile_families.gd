## The six solo families' idle profiles and their handover to combat (Phase 14 t12, plan cmug256ua004pm52wdvir9jd0 §2.12;
## task cmxl2g0v702ruqs2yo5mo26kj). Intent tests, hand-ticked in the Open Space harness (`brain.tick` through the entity's
## `_physics_process`, the position integrated by the test, the way `test_missile_corvette.gd` does).
##
## Per family (Bomber LOOP, Missile Corvette LOOP, Heavy Gunship LOOP, Mine Layer FIGURE_EIGHT, Sniper BURSTS PERCH, Ram Corvette
## BURSTS ENGINE_TEST): the profile built from the shipped config; reach (the ship stays within `idle_radius` + 30 px once settled,
## 60 s idle); and the handover rows, each from two profile moments (a LOOP end, a lobe crossing, mid-hop and mid-hold):
##   1. the profile is never ticked after NOTICING entry, and the whole run after the moment - phases, velocity, position and
##      the next `rng` draw - equals the RING control's from the same ship state (so the first combat decision is the combat
##      code's, not a leftover profile leg and not a moved brain `rng`);
##   2. no boost from NOTICING entry to 0.5 s into combat;
##   3. |dv| per tick <= max(acceleration, braking) x delta + 1e-3.
## A snapping stub profile (a boost on its last IDLE tick, still ticked into NOTICING) must fail rows 1 and 2.
##
## The RING control sets `config.idle_profile = RING` on the brain's private config copy (the shipped `.tres` value is read-only).
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")

const DT := 1.0 / 60.0
const REACH_DT := 1.0 / 15.0
const REACH_SECONDS := 60.0
const SETTLE_SECONDS := 6.0
const WINDOW_TICKS := 90
const COMBAT_BOOST_FREE_SECONDS := 0.5
const SEED := 4242



var _roster: Array[Dictionary] = []


func before_all() -> void:
	_roster = [
		{
			"name": "bomber", "scene": preload("res://assault/scenes/enemies/bomber/bomber.tscn"),
			"shipped": preload("res://assault/scenes/enemies/bomber/bomber_config.tres"),
			"kind": IdleProfile.Kind.LOOP, "burst": IdleProfile.Burst.PERCH, "moments": _loop_moments(),
		},
		{
			"name": "missile_corvette", "scene": preload("res://assault/scenes/enemies/missile_corvette/missile_corvette.tscn"),
			"shipped": preload("res://assault/scenes/enemies/missile_corvette/missile_corvette_config.tres"),
			"kind": IdleProfile.Kind.LOOP, "burst": IdleProfile.Burst.PERCH, "moments": _loop_moments(),
		},
		{
			"name": "heavy_gunship", "scene": preload("res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn"),
			"shipped": preload("res://assault/scenes/enemies/heavy_gunship/heavy_gunship_config.tres"),
			"kind": IdleProfile.Kind.LOOP, "burst": IdleProfile.Burst.PERCH, "moments": _loop_moments(),
		},
		{
			"name": "mine_layer", "scene": preload("res://assault/scenes/enemies/mine_layer/mine_layer.tscn"),
			"shipped": preload("res://assault/scenes/enemies/mine_layer/mine_layer_config.tres"),
			"kind": IdleProfile.Kind.FIGURE_EIGHT, "burst": IdleProfile.Burst.PERCH, "moments": _eight_moments(),
		},
		{
			"name": "sniper", "scene": preload("res://assault/scenes/enemies/sniper/sniper.tscn"),
			"shipped": preload("res://assault/scenes/enemies/sniper/sniper_config.tres"),
			"kind": IdleProfile.Kind.BURSTS, "burst": IdleProfile.Burst.PERCH, "moments": _burst_moments(),
		},
		{
			"name": "ram_corvette", "scene": preload("res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn"),
			"shipped": preload("res://assault/scenes/enemies/ram_corvette/ram_corvette_config.tres"),
			"kind": IdleProfile.Kind.BURSTS, "burst": IdleProfile.Burst.ENGINE_TEST, "moments": _burst_moments(),
		},
	]


# ── Profile moments ─────────────────────────────────────────────────────────────────────────────────

func _loop_moments() -> Array:
	return [
		[2.0, func(_p: IdleProfile) -> bool: return true],
		[2.0, func(p: IdleProfile) -> bool: return cos(2.0 * p._theta) > 0.9],  # an end of the long axis
	]


func _eight_moments() -> Array:
	return [
		[2.0, func(_p: IdleProfile) -> bool: return true],
		[2.0, func(p: IdleProfile) -> bool: return absf(sin(p._theta)) < 0.1],  # the crossing at the centre
	]


func _burst_moments() -> Array:
	return [
		[1.0, func(p: IdleProfile) -> bool: return p._leg == IdleProfile.Leg.HOP and p._leg_time > 0.3],  # mid-leg
		[1.0, func(p: IdleProfile) -> bool: return p._leg == IdleProfile.Leg.HOLD and p._leg_time >= 0.1],  # mid-HOLD
	]


# ── Probe profiles ──────────────────────────────────────────────────────────────────────────────────

## The real profile with a call counter.
class CountingProfile extends IdleProfile:
	var calls := 0

	func _init(k: int, a: Vector2, r: float, s: float, c: float, sd: int, b: int) -> void:
		super(k, a, r, s, c, sd, b)

	func tick(delta: float, mover: EnemyMover, pos: Vector2) -> void:
		calls += 1
		super.tick(delta, mover, pos)


## The negative control: a snap (a boost) once `snap` is set.
class SnapProfile extends CountingProfile:
	var snap := false

	func tick(delta: float, mover: EnemyMover, pos: Vector2) -> void:
		if snap:
			calls += 1
			mover.boost(Vector2.RIGHT, 500.0, 0.6)
			return
		super.tick(delta, mover, pos)


# ── Harness ─────────────────────────────────────────────────────────────────────────────────────────

func _spawn(h, entry: Dictionary, anchor: Vector2, ring: bool) -> CharacterBody2D:
	h.player.global_position = Vector2(100000.0, 100000.0)
	h.player.velocity = Vector2.ZERO
	var ship := (entry.scene as PackedScene).instantiate() as CharacterBody2D
	var brain := ship.get_node("Brain")
	brain.rng_seed = SEED
	brain.patrol_anchor = anchor
	ship.global_position = anchor + Vector2(entry.shipped.idle_radius, 0.0)
	h.root.add_child(ship)
	ship.set_physics_process(false)
	ship.set_process(false)
	if ring:
		# The control flies today's ring line: the profile is off on this private config copy (the .tres is shared and read only).
		ship.get_node("Brain").config.idle_profile = IdleProfile.Kind.RING
	return ship


func _radius(entry: Dictionary) -> float:
	return entry.shipped.idle_radius


func _tick(ship: CharacterBody2D, delta: float) -> void:
	var before := ship.global_position
	ship._physics_process(delta)
	ship.global_position = before + ship.velocity * delta


## Ticks once so the brain starts (and builds its profile), then swaps a counting copy of that profile in.
func _start_counting(ship: CharacterBody2D, snapping := false) -> CountingProfile:
	_tick(ship, DT)
	var brain := ship.get_node("Brain")
	var p: IdleProfile = brain.idle_profile
	var counting: CountingProfile
	if snapping:
		counting = SnapProfile.new(p.kind, p.anchor, p.radius, p.idle_speed, p.cap_speed, SEED, p.burst)
	else:
		counting = CountingProfile.new(p.kind, p.anchor, p.radius, p.idle_speed, p.cap_speed, SEED, p.burst)
	brain.idle_profile = counting
	return counting


func _calm(brain) -> bool:
	return brain.phase == brain.Phase.IDLE or brain.phase == brain.Phase.NOTICING or brain.phase == brain.Phase.RETURNING


## One handover run. `profile_run` true: the shipped profile (counting, or `snapping`); false: the RING control. Ticks idle until
## `moment` (profile run: until the predicate holds; control: `ticks_to_moment` ticks), puts the player within perceive range, then
## records `WINDOW_TICKS` ticks. `state` (control only) is the profile run's ship state at the moment, applied before the player moves.
func _run(entry: Dictionary, moment: Array, profile_run: bool, state: Dictionary, snapping := false) -> Dictionary:
	var h = HARNESS.open_space()
	add_child_autofree(h.root)
	var anchor := Vector2(800.0, -600.0)
	var ship := _spawn(h, entry, anchor, not profile_run)
	var brain := ship.get_node("Brain")
	var counting: CountingProfile = _start_counting(ship, snapping) if profile_run else null
	if not profile_run:
		_tick(ship, DT)
	var ticks := 1
	var out := {"state": {}, "ticks_to_moment": 0}
	if profile_run:
		while true:
			var t := float(ticks) * DT
			if t >= float(moment[0]) and (moment[1] as Callable).call(counting):
				break
			assert_lt(t, 40.0, "%s: the moment came" % entry.name)
			if t >= 40.0:
				break
			_tick(ship, DT)
			ticks += 1
		out.ticks_to_moment = ticks
		out.state = {"pos": ship.global_position, "vel": ship.velocity, "rot": ship.rotation}
	else:
		for _i in int(state.ticks) - ticks:
			_tick(ship, DT)
		ship.global_position = state.state.pos
		ship.velocity = state.state.vel
		ship.rotation = state.state.rot
	var moment_calls := counting.calls if profile_run else 0
	h.player.global_position = ship.global_position + Vector2(entry.shipped.perceive_radius * 0.5, 0.0)
	var rec := {
		"phases": [], "vel": [], "pos": [], "boosting": [], "calls": [], "calls_before": [], "excess": [],
		"noticing_tick": -1, "combat_tick": -1, "moment_calls": moment_calls,
	}
	var mover: EnemyMover = brain.mover
	var prev_v := ship.velocity
	var peak_rate := maxf(mover.acceleration, mover.braking)
	var leaked := false
	for i in WINDOW_TICKS:
		rec.calls_before.append(counting.calls if counting != null else 0)
		_tick(ship, DT)
		peak_rate = maxf(peak_rate, maxf(mover.acceleration, mover.braking))
		if snapping and profile_run and brain.phase == brain.Phase.NOTICING and not leaked:
			# The stub keeps being ticked one tick into NOTICING, and its last IDLE tick snapped.
			leaked = true
			counting.snap = true
			counting.tick(DT, mover, ship.global_position)
		if rec.noticing_tick < 0 and brain.phase == brain.Phase.NOTICING:
			rec.noticing_tick = i
		if rec.noticing_tick >= 0 and rec.combat_tick < 0 and not _calm(brain):
			rec.combat_tick = i
		rec.phases.append(brain.phase)
		rec.vel.append(ship.velocity)
		rec.pos.append(ship.global_position)
		rec.boosting.append(mover.is_boosting())
		rec.calls.append(counting.calls if counting != null else 0)
		var dv := (ship.velocity - prev_v).length()
		rec.excess.append(dv - peak_rate * DT)
		prev_v = ship.velocity
	rec.rng_next = brain.rng.randi()
	rec.ticks_to_moment = out.ticks_to_moment
	rec.state = out.state
	h.root.free()
	return rec


## Row 1: the profile call count is flat from NOTICING entry on.
func _profile_stopped(rec: Dictionary) -> bool:
	if rec.noticing_tick < 0:
		return false
	var at_notice: int = rec.calls_before[rec.noticing_tick]
	for i in range(rec.noticing_tick, WINDOW_TICKS):
		if rec.calls[i] != at_notice:
			return false
	return true


## Row 3: every tick from the moment to 0.5 s into combat changes the velocity by at most max(acceleration, braking) x delta + 1e-3.
func _dv_within_rate(rec: Dictionary) -> bool:
	if rec.combat_tick < 0:
		return false
	var last := mini(rec.combat_tick + int(COMBAT_BOOST_FREE_SECONDS / DT), WINDOW_TICKS - 1)
	for i in range(0, last + 1):
		if rec.excess[i] > 1e-3:
			return false
	return true


## Row 2: not boosting from NOTICING entry to 0.5 s into combat.
func _boost_free(rec: Dictionary) -> bool:
	if rec.noticing_tick < 0 or rec.combat_tick < 0:
		return false
	var last := mini(rec.combat_tick + int(COMBAT_BOOST_FREE_SECONDS / DT), WINDOW_TICKS - 1)
	for i in range(rec.noticing_tick, last + 1):
		if rec.boosting[i]:
			return false
	return true


# ── Rows ────────────────────────────────────────────────────────────────────────────────────────────

func test_each_family_builds_the_profile_its_shipped_config_names() -> void:
	for entry in _roster:
		assert_eq(entry.shipped.idle_profile, entry.kind, "%s: the shipped idle_profile" % entry.name)
		if entry.kind == IdleProfile.Kind.BURSTS:
			assert_eq(entry.shipped.idle_burst_preset, entry.burst, "%s: the shipped burst preset" % entry.name)
		var h = HARNESS.open_space()
		add_child_autofree(h.root)
		var ship := _spawn(h, entry, Vector2(800.0, -600.0), false)
		var brain := ship.get_node("Brain")
		assert_null(brain.idle_profile, "%s: nothing is built before the first tick" % entry.name)
		_tick(ship, DT)
		assert_not_null(brain.idle_profile, "%s: built on the first IDLE tick" % entry.name)
		if brain.idle_profile != null:
			assert_eq(brain.idle_profile.kind, entry.kind, "%s: kind" % entry.name)
			assert_eq(brain.idle_profile.radius, entry.shipped.idle_radius, "%s: radius is idle_radius" % entry.name)
			assert_eq(brain.idle_profile.idle_speed, entry.shipped.idle_speed, "%s: speed is idle_speed" % entry.name)
			if entry.kind == IdleProfile.Kind.BURSTS:
				assert_eq(brain.idle_profile.burst, entry.burst, "%s: burst" % entry.name)
		h.root.free()


func test_a_ring_config_builds_no_profile() -> void:
	var h = HARNESS.open_space()
	add_child_autofree(h.root)
	var ship := _spawn(h, _roster[0], Vector2(800.0, -600.0), true)
	_tick(ship, DT)
	assert_null(ship.get_node("Brain").idle_profile, "RING is the brain's own line: no profile object")
	h.root.free()


func test_each_family_stays_within_its_idle_radius_over_60_seconds() -> void:
	for entry in _roster:
		var h = HARNESS.open_space()
		add_child_autofree(h.root)
		var anchor := Vector2(800.0, -600.0)
		var ship := _spawn(h, entry, anchor, false)
		var brain := ship.get_node("Brain")
		var worst := 0.0
		var ticks := int(REACH_SECONDS / REACH_DT)
		for i in ticks:
			_tick(ship, REACH_DT)
			assert_eq(brain.phase, brain.Phase.IDLE, "%s stays IDLE with the player far away" % entry.name)
			if float(i) * REACH_DT >= SETTLE_SECONDS:
				worst = maxf(worst, ship.global_position.distance_to(anchor))
		assert_lte(worst, entry.shipped.idle_radius + 30.0, "%s: worst %.1f px from the anchor" % [entry.name, worst])
		h.root.free()


func test_the_handover_rows_hold_for_every_family_from_two_profile_moments() -> void:
	for entry in _roster:
		for m in (entry.moments as Array).size():
			var moment: Array = entry.moments[m]
			var label := "%s moment %d" % [entry.name, m]
			var with_profile := _run(entry, moment, true, {})
			var control := _run(entry, moment, false, {"ticks": with_profile.ticks_to_moment, "state": with_profile.state})
			# Row 1: stopped at NOTICING, and the run from the moment equals the RING control's.
			assert_true(_profile_stopped(with_profile), "%s: the profile is never ticked after NOTICING entry" % label)
			assert_gte(with_profile.noticing_tick, 0, "%s: the player was noticed" % label)
			assert_gte(with_profile.combat_tick, 0, "%s: and the fight began" % label)
			assert_eq(with_profile.phases, control.phases, "%s: same phases as the RING control" % label)
			assert_eq(with_profile.vel, control.vel, "%s: the combat requests equal the RING control's" % label)
			assert_eq(with_profile.rng_next, control.rng_next, "%s: the brain rng did not move" % label)
			# Row 2: no boost in the handover.
			assert_true(_boost_free(with_profile), "%s: no boost from NOTICING to 0.5 s into combat" % label)
			# Row 3: the sanity bound.
			assert_true(_dv_within_rate(with_profile), "%s: |dv| per tick within max(acceleration, braking) x delta + 1e-3" % label)


func test_a_snapping_profile_fails_rows_1_and_2() -> void:
	var entry := _roster[0]
	var moment: Array = entry.moments[0]
	var snap := _run(entry, moment, true, {}, true)
	assert_false(_profile_stopped(snap), "a profile still ticked in NOTICING is caught by row 1")
	assert_false(_boost_free(snap), "a snap in the handover is caught by row 2")
	var control := _run(entry, moment, true, {})
	assert_true(_profile_stopped(control), "control: the real profile passes row 1 on the same run")
	assert_true(_boost_free(control), "control: and row 2")

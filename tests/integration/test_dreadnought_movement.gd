## The Dreadnought's movement: the hunt on long arcs, jets, the leash, engine loss as a path property and the Assault stadium
## (docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.7, rows §2.7.4; Phase 12 t7, task plan docs/plans/cmwxe0eec01ctqs2ydguzy9tj/3-plan.md, whose row numbers
## the section headers follow). Intent tests; rows 1-3 run in both harnesses, 4-6 are the Open Space hunt, 7 the Assault stadium (row 8 is
## test_dreadnought.gd's §25 row, which now builds `movement`).
##
## Section 8 is Phase 19 t8 (docs/plans/cmug2tp2h00abm52wh93kw10d/3-plan.md §2.8): in Open Space the brain bends its wanted heading round a wreck or a well
## (`EnemyMover.steer_clear()`), never its velocity alone.
##
## Every row spawns through `tests/helpers/dreadnought_fixture.gd` (quiet, physics off) and hand-ticks with its `hand_tick` (the position written from the
## velocity), so positions are the brain's model integrated exactly. Engine loss is measured on POSITIONS (fitted circles, displacement), never the sprite.
## Rows 1-2 drive the brain's `turn_request` test seam ("a fixed full turn request"); every number is read from the shipped config.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const FIXTURE: GDScript = preload("res://tests/helpers/dreadnought_fixture.gd")
const SHIPPED: DreadnoughtConfig = preload("res://assault/scenes/enemies/dreadnought/dreadnought_config.tres")  # read only
const WRECK: GDScript = preload("res://tests/helpers/fixture_wreck.gd")
const WELL_SCENE: PackedScene = preload("res://assault/scenes/hazards/gravity_well/gravity_well.tscn")
const Phase := DreadnoughtBrain.Phase
const TurnRequest := DreadnoughtBrain.TurnRequest

const MODES := ["open_space", "assault"]
const DT := 1.0 / 60.0
const HULL_HALF := Vector2(104.0, 224.0)
## A player far from everything (no jets, no lose clock: the fixture spawns engaged).
const FAR := Vector2(640.0, 6000.0)
## A player this far dead ahead of a hull at the origin: the hunt's wanted heading is straight down (+y), at the danger.
const DEAD_AHEAD := Vector2(0.0, 1.0e6)
const DANGER_Y := 1100.0
## Hull centre to a danger's edge, px (half the hull's width is 104).
const CLEARANCE := 105.0
## A jinking player steps this far either side of dead ahead (≈ 2 degrees at `DEAD_AHEAD`'s distance) every `JINK_PERIOD` s.
const JINK_X := 35000.0
const JINK_PERIOD := 0.25

var _roots: Array[Node] = []


func after_each() -> void:
	_roots.clear()


# ── Helpers ──────────────────────────────────────────────────────────────────────────────────────

## A fresh harness world with the player at [param player_pos]; an earlier world of this test leaves the tree first (its player and camera would still resolve).
func _world(mode: String, player_pos: Vector2 = FAR):
	for old in _roots:
		if is_instance_valid(old) and old.is_inside_tree():
			old.get_parent().remove_child(old)
	var h = HARNESS.open_space() if mode == "open_space" else HARNESS.assault()
	add_child_autofree(h.root)
	_roots.append(h.root)
	h.player.global_position = player_pos
	return h


## Every movement row spawns BARE (the fixture frees the mount slots; Ph12 t8's pre-approved gate-time lever, tests/README.md -> Gate time): these rows
## assert nothing about weapons, and eight quiet mounts aiming on every hand tick cost ≈ 4 s of gate time here.
func _spawn(h, opts: Dictionary = {}) -> Dreadnought:
	var o := {"bare": true}
	o.merge(opts, true)
	return FIXTURE.spawn(h, o)


## The mode's engaged speed and turn rate, from the config (Open Space `cruise_speed` / `turn_rate`, Assault `assault_*`).
func _speed(mode: String) -> float:
	return SHIPPED.cruise_speed if mode == "open_space" else SHIPPED.assault_cruise_speed


func _rate(mode: String) -> float:
	return SHIPPED.turn_rate if mode == "open_space" else SHIPPED.assault_turn_rate


## [param seconds] of hand ticks; returns the hull centre after each.
func _run(d: Dreadnought, seconds: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in roundi(seconds / DT):
		FIXTURE.hand_tick(d, DT)
		out.append(d.global_position)
	return out


## An algebraic least-squares circle (Kåsa) through [param pts]: `{centre, radius}`.
func _fit_circle(pts: PackedVector2Array) -> Dictionary:
	var mean := Vector2.ZERO
	for p in pts:
		mean += p
	mean /= pts.size()
	# Centred coordinates; solve [suu suv; suv svv] [uc; vc] = 0.5 [suuu + suvv; svvv + svuu].
	var suu := 0.0
	var suv := 0.0
	var svv := 0.0
	var suuu := 0.0
	var svvv := 0.0
	var suvv := 0.0
	var svuu := 0.0
	for p in pts:
		var u := p.x - mean.x
		var v := p.y - mean.y
		suu += u * u
		suv += u * v
		svv += v * v
		suuu += u * u * u
		svvv += v * v * v
		suvv += u * v * v
		svuu += v * u * u
	var det := suu * svv - suv * suv
	var bu := 0.5 * (suuu + suvv)
	var bv := 0.5 * (svvv + svuu)
	var uc := (bu * svv - bv * suv) / det
	var vc := (suu * bv - suv * bu) / det
	var radius := sqrt(uc * uc + vc * vc + (suu + svv) / pts.size())
	return {"centre": mean + Vector2(uc, vc), "radius": radius}


## A fresh Dreadnought (default (640, 200): in Assault already on the stadium's upper leg, so no ENTER) making a full turn [param request] for [param seconds].
func _turn_radius(h, request: TurnRequest, seconds: float, kill: StringName = &"", pos := Vector2(640.0, 200.0)) -> Dictionary:
	var d := _spawn(h, {"pos": pos})
	if kill != &"":
		FIXTURE.kill_part(d, kill)
	d.brain().turn_request = request
	var fit := _fit_circle(_run(d, seconds))
	fit["start"] = pos
	return fit


## The signed angular direction of [param d]'s motion about [param centre]: +1 clockwise on screen (the angle increasing), -1 counter-clockwise.
func _orbit_sign(d: Dreadnought, centre: Vector2) -> float:
	var r := d.global_position - centre
	return signf(r.x * d.velocity.y - r.y * d.velocity.x)


## The fraction of the next [param seconds] whose ticks orbit [param centre] with sign [param want].
func _orbit_share(d: Dreadnought, centre: Vector2, want: float, seconds: float) -> float:
	var hits := 0
	var n := roundi(seconds / DT)
	for i in n:
		FIXTURE.hand_tick(d, DT)
		if _orbit_sign(d, centre) == want:
			hits += 1
	return float(hits) / n


# ══ 1. Two engines turn alike both ways ═════════════════════════════════════════════════════════

func test_twin_engines_turn_equally_both_ways(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var port := _turn_radius(h, TurnRequest.PORT, 6.0)
	var starboard := _turn_radius(h, TurnRequest.STARBOARD, 6.0)
	var expected := _speed(mode) / _rate(mode)
	assert_almost_eq(port.radius / starboard.radius, 1.0, 0.02, "%s: port %.1f vs starboard %.1f px" % [mode, port.radius, starboard.radius])
	assert_almost_eq(port.radius / expected, 1.0, 0.03, "%s: port radius = speed / turn rate (%.1f)" % [mode, expected])
	assert_almost_eq(starboard.radius / expected, 1.0, 0.03, "%s: starboard radius = speed / turn rate" % mode)
	# Nose down at spawn: port is world +x, starboard world -x.
	assert_gt(port.centre.x, 640.0, "%s: a port turn circles to the port side" % mode)
	assert_lt(starboard.centre.x, 640.0, "%s: a starboard turn circles to the starboard side" % mode)


# ══ 2. One engine: lopsided turns, yaw and drift toward the dead side ═══════════════════════════

func test_one_engine_lists_toward_its_dead_side(params = use_parameters([["open_space", 1], ["open_space", -1], ["assault", 1], ["assault", -1]])) -> void:
	var mode: String = params[0]
	var dead: int = params[1]
	var engine := &"engine_port" if dead > 0 else &"engine_starboard"
	var label := "%s, %s dead" % [mode, engine]
	var h = _world(mode)
	var rate := _rate(mode)
	var bias := SHIPPED.one_engine_yaw_bias
	var w_dead := rate + bias
	var w_live := rate * SHIPPED.one_engine_live_turn - bias
	var v := _speed(mode) * SHIPPED.one_engine_speed
	var crab := sqrt(v * v + SHIPPED.one_engine_drift * SHIPPED.one_engine_drift)

	var toward_dead := _turn_radius(h, TurnRequest.PORT if dead > 0 else TurnRequest.STARBOARD, 6.0, engine)
	var toward_live := _turn_radius(h, TurnRequest.STARBOARD if dead > 0 else TurnRequest.PORT, 6.0, engine)
	assert_almost_eq((toward_live.radius / toward_dead.radius) / (w_dead / w_live), 1.0, 0.05,
			"%s: radius ratio %.3f = (turn_rate + bias) / (turn_rate x live - bias) = %.3f" % [label, toward_live.radius / toward_dead.radius, w_dead / w_live])
	assert_almost_eq(toward_dead.radius / (crab / w_dead), 1.0, 0.05, "%s: toward the dead side %.1f px = sqrt(v² + drift²) / w_dead" % [label, toward_dead.radius])
	assert_almost_eq(toward_live.radius / (crab / w_live), 1.0, 0.05, "%s: toward the live side %.1f px = sqrt(v² + drift²) / w_live" % [label, toward_live.radius])

	# Straight ahead: the heading holds (the bias is corrected), the hull crabs toward the dead side at the drift speed.
	var d := _spawn(h, {"pos": Vector2(640.0, 200.0)})
	FIXTURE.kill_part(d, engine)
	d.brain().turn_request = TurnRequest.STRAIGHT
	var start := d.global_position
	var nose := Vector2.DOWN
	var worst := 0.0
	for i in roundi(5.0 / DT):
		FIXTURE.hand_tick(d, DT)
		worst = maxf(worst, absf(nose.angle_to(d.brain().heading())))
	assert_lt(worst, bias * DT + 1e-4, "%s: the heading stays on the captured one (worst %.6f rad)" % [label, worst])
	var dead_dir := DreadnoughtBrain.port_of(nose) * dead
	assert_almost_eq((d.global_position - start).dot(dead_dir) / (SHIPPED.one_engine_drift * 5.0), 1.0, 0.05,
			"%s: the drift moved it %.1f px toward the dead side in 5 s" % [label, (d.global_position - start).dot(dead_dir)])
	assert_almost_eq(d.velocity.dot(d.brain().heading()) / v, 1.0, 0.01, "%s: along the nose at one_engine_speed x cruise" % label)


func test_engine_loss_config_invariants() -> void:
	for rate in [SHIPPED.turn_rate, SHIPPED.assault_turn_rate]:
		assert_gt(rate * SHIPPED.one_engine_live_turn - SHIPPED.one_engine_yaw_bias, 0.0, "it can still turn toward the live side (rate %.2f)" % rate)
	var w_dead := SHIPPED.turn_rate + SHIPPED.one_engine_yaw_bias
	assert_gte(w_dead, SHIPPED.one_engine_speed * SHIPPED.cruise_speed / SHIPPED.loiter_radius,
			"the forced dead-side orbit at loiter_radius fits the dead-side turn rate")


# ══ 3. Both engines: no translation, thrusters only ═════════════════════════════════════════════

func test_both_engines_dead_stops_and_slews_on_thrusters(mode: String = use_parameters(MODES)) -> void:
	# The player abeam to port (+x): with both broadsides wrecked the thrusters bring the BOW round to it (90 degrees to go).
	var h = _world(mode, Vector2(1440.0, 300.0))
	var d := _spawn(h, {"pos": Vector2(640.0, 300.0)})
	for id in [&"broadside_port", &"broadside_starboard", &"engine_port", &"engine_starboard"]:
		FIXTURE.kill_part(d, id)
	var brain := d.brain()
	var to_player := Vector2.RIGHT
	var start := d.global_position
	FIXTURE.hand_tick(d, DT)
	assert_eq(brain.phase, Phase.HOLD, "%s: crippled -> HOLD" % mode)
	var error_before := absf(brain.heading().angle_to(to_player))
	var turned := 0.0
	var moved := 0.0
	for i in roundi(5.0 / DT) - 1:
		var before := brain.heading()
		FIXTURE.hand_tick(d, DT)
		turned += absf(before.angle_to(brain.heading()))
		moved = maxf(moved, d.global_position.distance_to(start))
	assert_lte(moved, 1.0, "%s: no translation over 5 s (%.3f px)" % [mode, moved])
	assert_almost_eq(turned / (5.0 - DT), SHIPPED.thruster_turn_rate, SHIPPED.thruster_turn_rate * 0.02, "%s: it slews at thruster_turn_rate" % mode)
	assert_lt(absf(brain.heading().angle_to(to_player)), error_before - 0.5, "%s: toward the player" % mode)
	assert_almost_eq(d.rotation, brain.heading().angle() - PI / 2.0, 1e-3, "%s: the hull faces the brain's heading" % mode)

	FIXTURE.ladder(d, [[&"core", SHIPPED.critical_core_ratio]])
	turned = 0.0
	for i in roundi(1.0 / DT):
		var before := brain.heading()
		FIXTURE.hand_tick(d, DT)
		turned += absf(before.angle_to(brain.heading()))
	var critical_rate := SHIPPED.thruster_turn_rate * SHIPPED.critical_thruster_factor
	assert_almost_eq(turned, critical_rate, critical_rate * 0.02, "%s: x critical_thruster_factor once critical" % mode)
	assert_lte(d.global_position.distance_to(start), 1.0, "%s: still not translating" % mode)

	# Boundary: one engine left still flies.
	var e := _spawn(h, {"pos": Vector2(640.0, 300.0)})
	FIXTURE.kill_part(e, &"engine_port")
	var e_start := e.global_position
	_run(e, 1.0)
	assert_gt(e.global_position.distance_to(e_start), 0.5 * _speed(mode) * SHIPPED.one_engine_speed, "%s: boundary: listing still translates" % mode)
	assert_ne(e.brain().phase, Phase.HOLD, "%s: boundary: and is not holding" % mode)


# ══ 4. The Open Space hunt ══════════════════════════════════════════════════════════════════════

## An engaged Open Space Dreadnought at the origin, ticked once (the side seeded), with the player [param distance] px abeam on its engaged side.
func _hunt_setup(distance: float):
	var h = _world("open_space")
	var d := _spawn(h, {"pos": Vector2.ZERO})
	FIXTURE.hand_tick(d, DT)
	var side := d.brain().engaged_side()
	h.player.global_position = d.global_position + DreadnoughtBrain.port_of(d.brain().heading()) * side * distance
	return [h, d, side]


func test_open_space_hunt_closes_on_a_curve_then_orbits() -> void:
	var setup = _hunt_setup(1600.0)
	var h = setup[0]
	var d: Dreadnought = setup[1]
	var side: int = setup[2]
	var player: Vector2 = h.player.global_position
	var brain := d.brain()
	var closest_bearing := INF
	var ticks := 0
	while d.global_position.distance_to(player) > SHIPPED.loiter_radius + SHIPPED.close_band and ticks < roundi(30.0 / DT):
		closest_bearing = minf(closest_bearing, rad_to_deg(absf(brain.heading().angle_to(player - d.global_position))))
		FIXTURE.hand_tick(d, DT)
		ticks += 1
	assert_lt(ticks, roundi(30.0 / DT), "it closed to loiter + close band")
	assert_gt(closest_bearing, 10.0, "it closes on a curve: the nose never within 10 degrees of the player beyond 1000 px (closest %.1f)" % closest_bearing)

	_run(d, 12.0)
	var worst_d := 0.0
	var worst_abeam := 0.0
	for i in roundi(20.0 / DT):
		FIXTURE.hand_tick(d, DT)
		worst_d = maxf(worst_d, absf(d.global_position.distance_to(player) - SHIPPED.loiter_radius))
		var broadside := DreadnoughtBrain.port_of(brain.heading()) * side
		worst_abeam = maxf(worst_abeam, rad_to_deg(absf(broadside.angle_to(player - d.global_position))))
	assert_lte(worst_d, 150.0, "it holds 700 +- 150 px for 20 s (worst off by %.1f)" % worst_d)
	assert_lte(worst_abeam, 30.0, "the engaged broadside stays within 30 degrees of abeam (worst %.1f)" % worst_abeam)
	assert_eq(brain.engaged_side(), side, "the side held")
	assert_eq(_orbit_sign(d, player), -float(side), "clockwise engages starboard, counter-clockwise port")


func test_the_orbit_side_follows_the_live_broadside() -> void:
	var setup = _hunt_setup(SHIPPED.loiter_radius)
	var d: Dreadnought = setup[1]
	var side: int = setup[2]
	var player: Vector2 = setup[0].player.global_position
	_run(d, 10.0)
	assert_gt(_orbit_share(d, player, -float(side), 2.0), 0.99, "precondition: orbiting with the engaged side in")
	FIXTURE.kill_part(d, &"broadside_port" if side > 0 else &"broadside_starboard")
	FIXTURE.hand_tick(d, DT)
	assert_eq(d.brain().engaged_side(), -side, "the engaged broadside died: the side switched at once")
	_run(d, 22.0)
	assert_gt(_orbit_share(d, player, float(side), 3.0), 0.99, "the orbit reversed within 25 s")


func test_listing_orbits_toward_the_dead_side(dead: int = use_parameters([1, -1])) -> void:
	var setup = _hunt_setup(SHIPPED.loiter_radius)
	var d: Dreadnought = setup[1]
	var player: Vector2 = setup[0].player.global_position
	var brain := d.brain()
	# Force the pre-listing side away from the dead side (never a hunted seed): wreck the dead side's broadside first.
	FIXTURE.kill_part(d, &"broadside_port" if dead > 0 else &"broadside_starboard")
	FIXTURE.hand_tick(d, DT)
	assert_eq(brain.engaged_side(), -dead, "precondition: engaged on the side opposite the engine about to die")
	FIXTURE.kill_part(d, &"engine_port" if dead > 0 else &"engine_starboard")
	FIXTURE.hand_tick(d, DT)
	assert_eq(brain.engaged_side(), dead, "listing forces the dead side at once, its broadside dead or not")
	_run(d, 37.0)
	assert_gt(_orbit_share(d, player, -float(dead), 3.0), 0.99,
			"the orbit runs toward the dead side (%s)" % ("port dead: counter-clockwise" if dead > 0 else "starboard dead: clockwise"))


# ══ 5. Jets ═════════════════════════════════════════════════════════════════════════════════════

## Ticks [param seconds] with the player kept [param distance] px dead astern; returns per tick [jets_active, heading turn (rad)].
func _astern(h, d: Dreadnought, seconds: float, distance: float) -> Array:
	var out := []
	for i in roundi(seconds / DT):
		h.player.global_position = d.global_position - d.brain().heading() * distance
		var before := d.brain().heading()
		FIXTURE.hand_tick(d, DT)
		out.append([d.brain().jets_active(), absf(before.angle_to(d.brain().heading()))])
	return out


func test_jets_fire_from_the_stern_arc() -> void:
	var h = _world("open_space")
	var d := _spawn(h, {"pos": Vector2.ZERO})
	var trace := _astern(h, d, 11.0, 600.0)
	var starts: Array[int] = []
	for i in trace.size():
		if trace[i][0] and (i == 0 or not trace[i - 1][0]):
			starts.append(i)
	assert_eq(starts.size(), 2, "two firings in 11 s with the player parked astern (%s)" % [starts])
	if starts.size() < 2:
		return
	assert_almost_eq(starts[0] * DT, SHIPPED.jets_trigger, 2.5 * DT, "jets after jets_trigger in the stern arc")
	var burn := 0
	while starts[0] + burn < trace.size() and trace[starts[0] + burn][0]:
		burn += 1
	assert_almost_eq(burn * DT, SHIPPED.jets_seconds, 1.5 * DT, "for jets_seconds")
	var boosted: float = trace[starts[0] + 10][1] / DT
	var plain: float = trace[starts[0] - 10][1] / DT
	assert_almost_eq(plain, SHIPPED.turn_rate, SHIPPED.turn_rate * 0.02, "before: the plain turn rate")
	assert_almost_eq(boosted, SHIPPED.turn_rate * SHIPPED.jets_turn_factor, SHIPPED.turn_rate * SHIPPED.jets_turn_factor * 0.02, "x jets_turn_factor")
	assert_almost_eq((starts[1] - starts[0]) * DT, SHIPPED.jets_cooldown, 1.5 * DT, "not again before jets_cooldown")

	# Boundary: a crippled hull never fires jets.
	var c := _spawn(h, {"pos": Vector2(3000.0, 0.0)})
	FIXTURE.kill_part(c, &"engine_port")
	FIXTURE.kill_part(c, &"engine_starboard")
	var fired := _astern(h, c, 5.0, 600.0).any(func(t) -> bool: return t[0])
	assert_false(fired, "boundary: never while crippled")


# ══ 6. Leash and return ═════════════════════════════════════════════════════════════════════════

func test_lost_player_sends_it_home() -> void:
	var h = _world("open_space", Vector2(500.0, 0.0))
	var d := _spawn(h, {"pos": Vector2.ZERO, "engaged": false, "anchor": Vector2.ZERO})
	var brain := d.brain()
	FIXTURE.hand_tick(d, DT)
	assert_eq(brain.phase, Phase.NOTICING, "the player within perceive_radius is noticed")
	var ticks := 0
	while brain.phase != Phase.HUNT and ticks < roundi(3.0 / DT):
		FIXTURE.hand_tick(d, DT)
		ticks += 1
	assert_eq(brain.phase, Phase.HUNT, "then hunted")
	h.player.global_position = d.global_position + Vector2(2600.0, 0.0)
	_run(d, SHIPPED.lose_seconds - 0.1)
	assert_eq(brain.phase, Phase.HUNT, "boundary: still hunting 0.1 s before lose_seconds")
	_run(d, 0.2)
	assert_eq(brain.phase, Phase.RETURNING, "the player lost for lose_seconds -> RETURNING")
	assert_false(brain.is_engaged(), "weapons cold on the way home")
	var start_d := d.global_position.distance_to(brain.patrol_anchor)
	ticks = 0
	while brain.phase == Phase.RETURNING and ticks < roundi(40.0 / DT):
		FIXTURE.hand_tick(d, DT)
		if ticks == 30:
			assert_almost_eq(d.velocity.length(), SHIPPED.return_speed, 0.01, "home at return_speed")
		ticks += 1
	assert_eq(brain.phase, Phase.IDLE, "IDLE once home (from %.0f px)" % start_d)
	assert_lte(d.global_position.distance_to(brain.patrol_anchor), SHIPPED.idle_radius + 1.0, "within idle_radius of the anchor")


func test_the_leash_sends_it_home() -> void:
	var anchor := Vector2.ZERO
	var h = _world("open_space", Vector2(SHIPPED.hunt_leash_radius + 600.0, 0.0))
	var d := _spawn(h, {"pos": Vector2(SHIPPED.hunt_leash_radius + 100.0, 0.0), "engaged": false, "anchor": anchor})
	var brain := d.brain()
	var hunted := 0
	for i in roundi((SHIPPED.notice_time + 0.5) / DT):
		FIXTURE.hand_tick(d, DT)
		if brain.phase == Phase.HUNT:
			hunted += 1
	assert_eq(brain.phase, Phase.RETURNING, "beyond hunt_leash_radius of its anchor -> RETURNING, the player near or not")
	assert_lte(hunted, 1, "no more than the one tick of HUNT that noticed the leash")


func test_start_engaged_never_returns() -> void:
	var h = _world("open_space", Vector2(2600.0, 0.0))
	var d := _spawn(h, {"pos": Vector2.ZERO})
	_run(d, SHIPPED.lose_seconds + 2.0)
	assert_eq(d.brain().phase, Phase.HUNT, "start_engaged is never leashed")


# ══ 7. The Assault stadium ══════════════════════════════════════════════════════════════════════

## The four corners of the hull rectangle in world space.
func _corners(d: Dreadnought) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(d.global_transform * (HULL_HALF * c))
	return out


func test_assault_stadium() -> void:
	var h = _world("assault", Vector2(640.0, 650.0))
	var d := _spawn(h, {"pos": Vector2(640.0, -300.0)})
	var brain := d.brain()
	FIXTURE.hand_tick(d, DT)
	assert_eq(brain.phase, Phase.ENTER, "spawned above the upper leg: ENTER")
	var cx := brain.stadium_centre_x()
	assert_almost_eq(cx, 640.0, 0.001, "the stadium is centred on the spawn x")
	var ticks := 0
	while brain.phase == Phase.ENTER and ticks < roundi(10.0 / DT):
		assert_lt(d.velocity.distance_to(Vector2(0.0, SHIPPED.assault_enter_speed)), 0.001, "ENTER: straight down at assault_enter_speed")
		FIXTURE.hand_tick(d, DT)
		ticks += 1
	assert_eq(brain.phase, Phase.HUNT, "then HUNT")
	assert_almost_eq(d.global_position.y, SHIPPED.assault_leg_high_y, 8.0, "ENTER ends on the upper leg")

	var rect := EnemyWorld.projectile_world_rect(get_tree())
	var lap := (4.0 * SHIPPED.assault_sweep_half_width + PI * (SHIPPED.assault_leg_low_y - SHIPPED.assault_leg_high_y)) / SHIPPED.assault_cruise_speed
	var y_range := Vector2(INF, -INF)
	var x_off := 0.0
	var corners_out := 0
	var legs := {"right_starboard": 0, "right_port": 0, "left_port": 0, "left_starboard": 0}
	var last_leg := ""
	for i in roundi(2.0 * lap / DT):
		FIXTURE.hand_tick(d, DT)
		var p := d.global_position
		y_range = Vector2(minf(y_range.x, p.y), maxf(y_range.y, p.y))
		x_off = maxf(x_off, absf(p.x - cx))
		for c in _corners(d):
			if not rect.has_point(c):
				corners_out += 1
		var hd := brain.heading()
		if absf(hd.y) < 0.1:
			var down := "starboard" if (-DreadnoughtBrain.port_of(hd)).y > 0.0 else "port"
			var leg := ("right_" if hd.x > 0.0 else "left_") + down
			if leg != last_leg:
				legs[leg] += 1
				last_leg = leg
		else:
			last_leg = ""
	assert_gte(y_range.x, SHIPPED.assault_leg_high_y - 8.0, "two laps: never above the upper leg by more than 8 px (min y %.1f)" % y_range.x)
	assert_lte(y_range.y, SHIPPED.assault_leg_low_y + 8.0, "nor below the lower leg (max y %.1f)" % y_range.y)
	var r := (SHIPPED.assault_leg_low_y - SHIPPED.assault_leg_high_y) * 0.5
	assert_lte(x_off, SHIPPED.assault_sweep_half_width + r + 8.0, "x within the stadium ends (worst %.1f)" % x_off)
	assert_eq(corners_out, 0, "every hull corner inside projectile_world_rect() from the end of ENTER")
	assert_gte(legs["right_starboard"], 2, "starboard faces down on the rightward legs (%s)" % [legs])
	assert_gte(legs["left_port"], 2, "port faces down on the leftward legs (%s)" % [legs])
	assert_eq(legs["right_port"] + legs["left_starboard"], 0, "never the other way round (%s)" % [legs])


## A listing hull flown round the stadium for 80 s from the upper leg; after the first 15 s (its loop settled): `lowest` (the minimum hull y) and
## `overshoot` = the settled upper-leg y (the mean over the leg's middle half) minus `lowest`, the end turn's overshoot past the leg the hull actually flies.
func _listing_loop(engine: StringName, props: Dictionary = {}) -> Dictionary:
	var h = _world("assault", Vector2(640.0, 650.0))
	var d := _spawn(h, {"pos": Vector2(640.0, SHIPPED.assault_leg_high_y + 40.0), "props": props})
	FIXTURE.kill_part(d, engine)
	var brain := d.brain()
	_run(d, 15.0)
	var cx := brain.stadium_centre_x()
	var half := SHIPPED.assault_sweep_half_width * 0.5
	var cy := (SHIPPED.assault_leg_high_y + SHIPPED.assault_leg_low_y) * 0.5
	var lowest := INF
	var settled := 0.0
	var samples := 0
	for p in _run(d, 65.0):
		lowest = minf(lowest, p.y)
		if p.y < cy and absf(p.x - cx) < half:
			settled += p.y
			samples += 1
	assert_gt(samples, 0, "%s: it flew the upper leg's middle half" % engine)
	return {"lowest": lowest, "overshoot": settled / maxi(samples, 1) - lowest}


func test_assault_listing_overshoots_only_toward_its_live_side() -> void:
	# The loop turns are port turns: with the starboard engine dead they are toward the LIVE side (slow), with the port engine dead toward the dead side.
	# As shipped (the epic row): the starboard-dead loop overshoots the upper leg by more than 8 px, the port-dead one never reaches past it. The drift
	# moves the whole loop ≈ 40 px toward the dead side (outward with the starboard engine dead, inward with the port one) and the slow end turn then
	# fits between the two drifted legs, so ...
	var starboard_dead := _listing_loop(&"engine_starboard")
	var port_dead := _listing_loop(&"engine_port")
	var leg := SHIPPED.assault_leg_high_y
	assert_lt(starboard_dead.lowest, leg - 8.0, "starboard engine dead: past the upper leg by more than 8 px (min y %.1f)" % starboard_dead.lowest)
	assert_gte(port_dead.lowest, leg - 8.0, "port engine dead: it holds inside the upper leg (min y %.1f)" % port_dead.lowest)
	# ... the TURN asymmetry is isolated with the drift zeroed: the slow live-side end turn overshoots the leg it flies, the fast dead-side one does not,
	# and the control (the same hull with a fast live side) does not either, so this measure sees the turn rate, not the drift.
	var still := {"one_engine_drift": 0.0}
	var live_turns := _listing_loop(&"engine_starboard", still)
	var dead_turns := _listing_loop(&"engine_port", still)
	var control := _listing_loop(&"engine_starboard", {"one_engine_drift": 0.0, "one_engine_live_turn": 1.0})
	assert_gt(live_turns.overshoot, 8.0, "no drift, starboard dead: the slow end turn overshoots (%.1f px)" % live_turns.overshoot)
	assert_lte(dead_turns.overshoot, 8.0, "no drift, port dead: the dead-side end turn holds the track (%.1f px)" % dead_turns.overshoot)
	assert_lte(control.overshoot, 8.0, "control: a fast live side holds it too (%.1f px)" % control.overshoot)


func test_assault_stadium_fits_its_turn_rate() -> void:
	var r := (SHIPPED.assault_leg_low_y - SHIPPED.assault_leg_high_y) * 0.5
	assert_almost_eq(r, 120.0, 0.001, "the end radius is derived from the legs")
	assert_lte(SHIPPED.assault_cruise_speed / r, SHIPPED.assault_turn_rate, "the stadium's end turn fits assault_turn_rate")
	assert_lte(SHIPPED.assault_cruise_speed * SHIPPED.critical_speed_factor / r, SHIPPED.assault_turn_rate, "and in critical")


# ══ 8. Steering round danger ════════════════════════════════════════════════════════════════════

## A wreck of [param radius] at [param at]; a [param radius] of 0 is the hub's gravity well. Returns the radius its edge is measured from.
func _danger(h, at: Vector2, radius: float) -> float:
	if radius > 0.0:
		var wreck: Node2D = WRECK.new()
		wreck.info.radius = radius
		wreck.position = at
		h.root.add_child(wreck)
		return radius
	var well := WELL_SCENE.instantiate() as HazardField
	well.position = at
	h.root.add_child(well)
	return well.radius


func _mover(d: Dreadnought) -> EnemyMover:
	return d.get_node("EnemyMover") as EnemyMover


## A hunt from the origin straight at a danger 1100 px ahead and [param offset] px off the line, until 200 px past it. `clearance`: the closest the hull
## centre came to the edge; `sides`: the sides the wanted heading turned before the ship was past; `off_nose`: the worst angle of the ship's own velocity
## (drift excluded) off its nose, degrees. [param memory] false forgets the chosen side every tick; [param by_heading] false leaves the avoidance to the
## mover's own stage (the brain holds its heading), which only bends the velocity; [param jink] makes the player step left and right of dead ahead.
func _fly_at(radius: float, offset: float, memory := true, by_heading := true, jink := false) -> Dictionary:
	var h = _world("open_space", DEAD_AHEAD)
	var d := _spawn(h, {"pos": Vector2.ZERO})
	var at := Vector2(offset, DANGER_Y)
	var edge := _danger(h, at, radius)
	var mover := _mover(d)
	if not by_heading:
		FIXTURE.hand_tick(d, DT)
		mover.avoid_by_heading = false
		d.brain().turn_request = TurnRequest.STRAIGHT
	var out := {"clearance": INF, "sides": {}, "off_nose": 0.0, "end_y": 0.0}
	for i in roundi(30.0 / DT):
		if jink:
			h.player.global_position = DEAD_AHEAD + Vector2(JINK_X if int(i * DT / JINK_PERIOD) % 2 == 0 else -JINK_X, 0.0)
		if not memory:
			mover._avoid_prev = Vector2.ZERO
		FIXTURE.hand_tick(d, DT)
		var p := d.global_position
		out.clearance = minf(out.clearance, p.distance_to(at) - edge)
		out.off_nose = maxf(out.off_nose, rad_to_deg(absf(mover.own_velocity().angle_to(d.brain().heading()))))
		var turn := Vector2.DOWN.angle_to(mover._avoid_prev) if mover._avoid_prev != Vector2.ZERO else 0.0
		if p.y < DANGER_Y and absf(turn) > deg_to_rad(5.0):
			out.sides[signf(turn)] = true
		out.end_y = p.y
		if p.y > DANGER_Y + 200.0:
			break
	d.free()
	return out


func test_it_turns_away_from_a_wreck_and_a_well_along_its_nose() -> void:
	for radius: float in [25.0, 65.0, 0.0]:
		for offset: float in [0.0, 30.0, 80.0]:
			var run := _fly_at(radius, offset)
			var what := "%s, %.0f px off the line" % ["the well" if radius == 0.0 else "wreck r %.0f" % radius, offset]
			assert_gte(run.clearance, CLEARANCE, "%s: hull centre to edge" % what)
			assert_eq(run.sides.size(), 1, "%s: one side, never flipped (%s)" % [what, run.sides.keys()])
			assert_lt(run.off_nose, 1.0, "%s: no sideways slide" % what)
			assert_gt(run.end_y, DANGER_Y + 200.0, "%s: and it got past" % what)


func test_the_steering_needs_its_memory_and_the_heading() -> void:
	# A player jinking dead ahead moves the wanted heading to either side of the wreck: only the remembered side keeps the hull from dithering into it.
	var held := _fly_at(25.0, 0.0, true, true, true)
	assert_eq(held.sides.size(), 1, "a jinking player: one side, never flipped (%s)" % [held.sides.keys()])
	assert_gte(held.clearance, CLEARANCE, "and still clear")
	var forgetful := _fly_at(25.0, 0.0, false, true, true)
	assert_eq(forgetful.sides.size(), 2, "control: the side forgotten every tick, it changes its mind")
	assert_lt(forgetful.clearance, HULL_HALF.x, "control: and the hull clips the wreck (%.0f px)" % forgetful.clearance)
	var sliding := _fly_at(65.0, 0.0, true, false)
	assert_gt(sliding.off_nose, 1.0, "control: the mover's own stage slides the hull sideways (%.1f degrees)" % sliding.off_nose)


## 20 s of hunting a near player inside a world with a hazard container, so its own exhaust burns all the way; positions and headings, and the live puffs.
## [param wreck] finite: a wreck there too.
func _exhaust_run(avoidance: float, wreck: Vector2 = Vector2.INF) -> Dictionary:
	var h = _world("open_space", Vector2(900.0, 500.0))
	var container := Node2D.new()
	container.add_to_group(Hazards.CONTAINER_GROUP)
	h.root.add_child(container)
	var d := _spawn(h, {"pos": Vector2.ZERO})
	_mover(d).hazard_avoidance = avoidance
	if wreck.is_finite():
		_danger(h, wreck, 65.0)
	var out := {"path": [], "puffs": 0}
	for i in roundi(20.0 / DT):
		FIXTURE.hand_tick(d, DT)
		out.path.append([d.global_position, d.brain().heading()])
		if i % 120 == 119:
			await get_tree().process_frame  # the puffs attach deferred
	out.puffs = container.get_child_count()
	d.free()
	return out


func test_its_own_exhaust_leaves_the_path_bit_identical() -> void:
	var steering: Dictionary = await _exhaust_run(SHIPPED.hazard_avoidance)
	var blind: Dictionary = await _exhaust_run(0.0)
	assert_gte(steering.puffs, 30, "precondition: its own puffs are alive (%d)" % steering.puffs)
	assert_eq(var_to_bytes(steering.path), var_to_bytes(blind.path), "heading and position, bit for bit")
	var blocked: Dictionary = await _exhaust_run(SHIPPED.hazard_avoidance, blind.path[roundi(12.0 / DT)][0])
	assert_ne(var_to_bytes(blocked.path), var_to_bytes(blind.path), "control: a wreck on that path does change it")


## A listing hull flown dead ahead for [param seconds]; [param at] finite: a wreck of [param radius] there.
func _listing_run(avoidance: float, at: Vector2 = Vector2.INF, radius: float = 0.0, seconds: float = 18.0) -> PackedVector2Array:
	var h = _world("open_space", DEAD_AHEAD)
	var d := _spawn(h, {"pos": Vector2.ZERO})
	FIXTURE.kill_part(d, &"engine_port")
	_mover(d).hazard_avoidance = avoidance
	if at.is_finite():
		_danger(h, at, radius)
	var path := _run(d, seconds)
	d.free()
	return path


func test_a_listing_hull_still_turns_away() -> void:
	# The wreck goes where the unhindered path is at DANGER_Y: on the curve a listing hull flies.
	var at := Vector2.INF
	for p in _listing_run(SHIPPED.hazard_avoidance):
		if p.y >= DANGER_Y:
			at = p
			break
	assert_true(at.is_finite(), "precondition: it flew %.0f px" % DANGER_Y)
	for radius: float in [25.0, 65.0]:
		for avoidance: float in [SHIPPED.hazard_avoidance, 0.0]:
			var clearance := INF
			for p in _listing_run(avoidance, at, radius):
				clearance = minf(clearance, p.distance_to(at) - radius)
			if avoidance > 0.0:
				assert_gte(clearance, 55.0, "wreck r %.0f: hull centre to edge (%.0f px)" % [radius, clearance])
			else:
				assert_lt(clearance, 0.0, "control, wreck r %.0f: without avoidance it passes over the centre" % radius)


func test_a_crippled_hull_is_dragged_toward_a_well() -> void:
	var h = _world("open_space", DEAD_AHEAD)
	var d := _spawn(h, {"pos": Vector2.ZERO})
	FIXTURE.kill_part(d, &"engine_port")
	FIXTURE.kill_part(d, &"engine_starboard")
	var centre := Vector2(300.0, 0.0)  # outer field: a pull the snap would eat without `hazard_fine_drift`
	_danger(h, centre, 0.0)
	_run(d, 8.0)
	assert_eq(d.brain().phase, Phase.HOLD, "precondition: crippled")
	assert_lt(d.global_position.distance_to(centre), 250.0, "it cannot steer away (%.0f px left)" % d.global_position.distance_to(centre))


## The positions of a ram at a player 900 px ahead, to the end of its charge; [param wreck]: a wreck across the line.
func _ram_run(wreck: bool) -> Dictionary:
	var h = _world("open_space", Vector2(0.0, 900.0))
	var d := _spawn(h, {"pos": Vector2.ZERO, "ram": true, "props": {"ram_first_delay": 0.0}})
	FIXTURE.ladder(d, [[&"core", SHIPPED.critical_core_ratio]])
	var at := Vector2(0.0, 450.0)
	if wreck:
		_danger(h, at, 65.0)
	var out := {"path": PackedVector2Array(), "charged": false, "closest": INF}
	for i in roundi(20.0 / DT):
		FIXTURE.hand_tick(d, DT)
		out.path.append(d.global_position)
		out.closest = minf(out.closest, d.global_position.distance_to(at))
		out.charged = out.charged or d.brain().phase == Phase.CHARGE
		if d.brain().phase == Phase.RECOVER:
			break
	d.free()
	return out


func test_its_ram_ignores_a_wreck() -> void:
	var clear := _ram_run(false)
	var blocked := _ram_run(true)
	assert_true(blocked.charged, "precondition: it charged")
	assert_lt(blocked.closest, 65.0, "straight through the wreck (%.0f px from its centre)" % blocked.closest)
	assert_eq(blocked.path, clear.path, "LINE_UP, WIND_UP and CHARGE fly as if it were not there")


func test_assault_never_steers_round() -> void:
	var paths := []
	var at := Vector2.INF
	for wreck in [false, true]:
		var h = _world("assault", Vector2(640.0, 650.0))
		var d := _spawn(h, {"pos": Vector2(640.0, 200.0)})
		if wreck:
			_danger(h, at, 65.0)
		paths.append(_run(d, 8.0))
		at = paths[0][roundi(4.0 / DT)]  # on the loop it flies
		d.free()
	assert_eq(paths[1], paths[0], "the loop is fixed to the corridor: identical with a wreck on it")

## INTENT tests for the Carrier's side beam and its attack gate (Phase 18 t6, docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.6, §4.5; task plan
## docs/plans/cmy1juvpu01pkpk2xo1qwdpm2/3-plan.md).
##
## Hand-ticked at 1/60 in both harnesses (the `test_carrier.gd` driver); the route rows fly a real `WaveManager` spawn through its follower. A hand-ticked beam
## never casts for cover. Frame: nose = local +y, port = local +x. A "pinned" row writes the hull's place (and rotation) back after every tick; in the crossing
## the pin is at view y 60, inside the view and above the beam's floor line, where a beam may start.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const SCENE: PackedScene = preload("res://assault/scenes/enemies/carrier/carrier.tscn")
const BEAM_SCENE: PackedScene = preload("res://assault/scenes/enemies/carrier/carrier_side_beam.tscn")
const SHIPPED: CarrierConfig = preload("res://assault/scenes/enemies/carrier/carrier_config.tres")  # read only
const FIXTURE_ENEMY: PackedScene = preload("res://tests/helpers/fixture_enemy.tscn")
const FIGHTER_SCENE: PackedScene = preload("res://assault/scenes/player/player_fighter.tscn")
const SHIP_SCENE: PackedScene = preload("res://open_space/scenes/entities/player/player_ship.tscn")
const INEQUALITIES: GDScript = preload("res://tests/helpers/difficulty_inequalities.gd")
const BeamPhase := EnemyBeam.Phase
const MountPhase := TurretMount.Phase

const DT := 1.0 / 60.0
const MODES := ["open_space", "assault"]
const PORT := &"gun_port"
const STARBOARD := &"gun_starboard"
const GUNS := {PORT: "GunPort", STARBOARD: "GunStarboard"}
## The slowest player's cruise speed (px/s) and the reaction time the beam family's rules use (BEAMS.md).
const SLOW_PLAYER := 360.0
const REACTION := 0.25
const VICTIM_RADIUS := 14.0
const QUIET := 1.0e6
## A burst: charge 0.4 + three gaps of 0.12 s (burst_cannon_mount.tscn).
const BURST_TICKS := 46

var _root: Node
## Rounds fired since the last tick: nothing flies in a hand-ticked row, so each goes back to its pool at once.
var _fired: Array[Node] = []


func after_each() -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.NORMAL)
	_root = null
	_fired.clear()


# ── Helpers ──────────────────────────────────────────────────────────────────────────────────────

func _world(mode: String):
	if _root != null and is_instance_valid(_root) and _root.is_inside_tree():
		_root.get_parent().remove_child(_root)  # its player and camera leave their groups; it is still freed with the test
	var h = HARNESS.open_space() if mode == "open_space" else HARNESS.assault()
	add_child_autofree(h.root)
	_root = h.root
	h.player.global_position = Vector2(640.0, 620.0) if h.is_assault else Vector2.ZERO
	return h


func _pin(h) -> Vector2:
	return Vector2(500.0, 60.0) if h.is_assault else Vector2.ZERO


## A hand-ticked, engaged carrier with quiet hangars; [param props] on its private config.
func _spawn(h, pos: Vector2, props: Dictionary = {}) -> Carrier:
	var c := SCENE.instantiate() as Carrier
	_brain(c).start_engaged = true
	c.config.first_launch_delay = QUIET
	c.config.launch_count = 0
	c.config.assault_launch_count = 0
	for key in props:
		c.config.set(key, props[key])
	c.global_position = pos
	h.root.add_child(c)
	c.set_physics_process(false)
	for mount in _mounts(c):
		mount.round_fired.connect(func(p: Node2D) -> void: _fired.append(p))
	return c


func _return_rounds(c: Carrier) -> void:
	if _fired.is_empty():
		return
	for pool in c.get_children():
		if pool is BulletPool:
			for round in _fired:
				(pool as BulletPool)._recycle(round)  # ignores a round of another pool
	_fired.clear()


func _tick(c: Carrier) -> void:
	var before := c.global_position
	c._physics_process(DT)
	c.global_position = before + c.velocity * DT


func _tick_pinned(c: Carrier, at: Vector2, rot: float = 0.0) -> void:
	c._physics_process(DT)
	_return_rounds(c)
	c.global_position = at
	if not is_nan(rot):
		c.rotation = rot


func _brain(c: Carrier) -> CarrierBrain:
	return c.get_node("Brain") as CarrierBrain


func _mover(c: Carrier) -> EnemyMover:
	return c.get_node("EnemyMover") as EnemyMover


func _part(c: Node, part_name: String) -> EnemyModule:
	return c.get_node("Modules/" + part_name) as EnemyModule


func _wreck(c: Carrier, part_names: Array) -> void:
	for part_name in part_names:
		_part(c, part_name).destroy()


## `underway` with both guns and both engines alive.
func _get_underway(c: Carrier) -> void:
	_wreck(c, ["HangarPort", "HangarStarboard"])


## No battery or hull mount ever commits: the row is about the beam alone.
func _quiet_mounts(c: Carrier) -> void:
	for mount in _mounts(c):
		mount.telegraph_gate = func() -> bool: return false


func _mounts(c: Carrier) -> Array[TurretMount]:
	var out: Array[TurretMount] = []
	out.append_array(c.battery_mounts())
	out.append(c.bow_mount())
	out.append(c.missile_mount())
	out.append(c.stern_mount())
	return out


func _committed(mount: TurretMount) -> bool:
	return mount.phase() == MountPhase.TELEGRAPH or mount.phase() == MountPhase.FIRE


## Warning or lit.
func _on(beam: EnemyBeam) -> bool:
	return beam.phase() == BeamPhase.TELEGRAPH or beam.phase() == BeamPhase.ACTIVE


func _battery(c: Carrier, id: StringName) -> TurretMount:
	return c.modular_hull().mounts_of(id)[0]


## `[tick index of every TELEGRAPH entry]` of [param beam], read through [param clock].
func _starts(beam: EnemyBeam, clock: Array) -> Array:
	var out: Array = []
	beam.phase_changed.connect(func(p: int) -> void:
		if p == BeamPhase.TELEGRAPH:
			out.append(clock[0]))
	return out


## Counts how often [param mount] enters TELEGRAPH.
func _salvos(mount: TurretMount) -> Array:
	var n := [0]
	mount.phase_changed.connect(func(p: int) -> void:
		if p == MountPhase.TELEGRAPH:
			n[0] += 1)
	return n


## +1 for port, -1 for starboard: the sign of that side's normal in the hull frame.
func _sign(id: StringName) -> float:
	return 1.0 if id == PORT else -1.0


func _side_dir(c: Node2D, id: StringName) -> Vector2:
	return Vector2(_sign(id), 0.0).rotated(c.rotation)


## Gives [param node] a round hurtbox; the returned log gets `[clock[0], damage]` per hit.
func _give_hurtbox(node: Node2D, clock: Array) -> Array:
	var log: Array = []
	var hurt := node.get_node_or_null("HurtBox") as HurtBox
	if hurt == null:
		hurt = HurtBox.new()
		hurt.name = "HurtBox"
		node.add_child(hurt)
	var cs := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = VICTIM_RADIUS
	cs.shape = circle
	hurt.add_child(cs)
	hurt.received_damage.connect(func(d: int) -> void: log.append([clock[0], d]))
	return log


func _victim(at: Vector2, group: StringName, clock: Array) -> Array:
	var n := Node2D.new()
	n.add_to_group(group)
	_root.add_child(n)
	n.global_position = at
	return _give_hurtbox(n, clock)


func _lines_hidden(beam: EnemyBeam) -> bool:
	for line in beam.get_children():
		if line is Line2D and (line as Line2D).visible:
			return false
	return true


func _is_out(beam: EnemyBeam) -> bool:
	return beam.phase() == BeamPhase.OFF and _lines_hidden(beam) and beam.hazard_info() == null and beam.hit_segments().is_empty()


## Ticks a pinned [param c] until [param id]'s beam reaches [param phase]; false after [param limit] ticks.
func _until(c: Carrier, id: StringName, phase: int, at: Vector2, limit: int = 400) -> bool:
	for i in limit:
		if c.side_beam(id).phase() == phase:
			return true
		_tick_pinned(c, at)
	return c.side_beam(id).phase() == phase


# ══ 1. Scene, config, fairness ══════════════════════════════════════════════════════════════════

func test_the_beam_sits_on_each_gun_and_burns_away_from_the_hull() -> void:
	var numbers := {"kind": EnemyBeam.Kind.BEAM, "telegraph_seconds": 1.2, "commit_seconds": 0.0, "active_seconds": 2.5, "fade_seconds": 0.15,
		"ignite_grace": 0.1, "length": 900.0, "hit_half_width": 12.0, "draw_half_width": 16.0, "tip_grace_px": 24.0, "telegraph_width": 4.0,
		"damage": 14, "rehit_interval": 0.55, "blocked_by_cover": true, "registers_hazard": true, "self_tick": false}
	for key: String in numbers:
		if key != "self_tick":
			assert_eq(EnemyBeamScenes.export_of_scene(BEAM_SCENE, key, null), numbers[key], "authored in carrier_side_beam.tscn: %s" % key)
	var tuning := {"side_beam_first_delay": 1.0, "side_beam_period": 9.0, "side_beam_arc_deg": 20.0, "side_beam_range": 1000.0, "assault_side_beam_floor": 240.0,
		"side_beam_turn_cap": 0.25, "max_concurrent_attacks": 2}
	for key in tuning:
		assert_eq(SHIPPED.get(key), tuning[key], "carrier_config.tres %s" % key)
	var c := _spawn(_world("open_space"), Vector2.ZERO)
	for id: StringName in GUNS:
		var beam := c.side_beam(id)
		assert_eq(beam.scene_file_path, BEAM_SCENE.resource_path)
		for key in numbers:
			assert_eq(beam.get(key), numbers[key], "%s: %s" % [id, key])
		assert_almost_eq(c.to_local(beam.global_position), Vector2(88.0 * _sign(id), 40.0), Vector2.ONE * 0.01, "%s: at the hull's flank" % id)
		assert_almost_eq(beam.global_transform.basis_xform(Vector2.RIGHT), Vector2(_sign(id), 0.0), Vector2.ONE * 1e-4, "%s: points out of its own side" % id)
		var lens := beam.get_parent().get_node("Emitter") as Sprite2D
		assert_eq(lens.texture.resource_path, "res://assault/assets/sprites/enemies/carrier/beam_emitter.png")
		# The art's right edge faces outboard and its top toward the stern on both sides: the starboard one is the port one's mirror image.
		var t := lens.global_transform
		var x := t.basis_xform(Vector2.LEFT if lens.flip_h else Vector2.RIGHT)
		var y := t.basis_xform(Vector2.UP if lens.flip_v else Vector2.DOWN)
		assert_almost_eq(x, Vector2(_sign(id), 0.0), Vector2.ONE * 1e-4, "%s: the lens looks outboard" % id)
		assert_almost_eq(y, Vector2.DOWN, Vector2.ONE * 1e-4, "%s: and is not upside down" % id)
	assert_null(c.side_beam(&"core"), "no beam on any other part")


func _tip_speed(c: Carrier, id: StringName, cap: float) -> float:
	var beam := c.side_beam(id)
	return cap * (absf(c.to_local(beam.global_position).x) + beam.length - beam.tip_grace_px) + c.config.max_speed


func test_the_beam_never_turns_faster_than_the_slower_player_flies() -> void:
	var c := _spawn(_world("open_space"), Vector2.ZERO)
	for id: StringName in GUNS:
		var beam := c.side_beam(id)
		assert_lte(_tip_speed(c, id, c.config.side_beam_turn_cap), SLOW_PLAYER, "%s: the tip" % id)
		assert_gt(_tip_speed(c, id, 0.35), SLOW_PLAYER, "%s: boundary: the hull's normal 0.35 rad/s would outrun the player" % id)
		assert_gte(beam.telegraph_seconds, REACTION + (beam.hit_half_width + 20.1) / SLOW_PLAYER, "%s: the warning is long enough to step aside" % id)
		assert_gte(beam.telegraph_width, 3.0)
		assert_gt(beam.rehit_interval, 0.5, "%s: a re-hit outlasts the player's i-frames" % id)
	for scene: PackedScene in [FIGHTER_SCENE, SHIP_SCENE]:
		var player := scene.instantiate() as PlayerBase
		assert_gte(player.cruise_speed(), SLOW_PLAYER, "precondition: no player is slower than the rule's %.0f px/s" % SLOW_PLAYER)
		player.free()


func test_the_period_outlasts_the_beam_at_every_difficulty() -> void:
	var rules: Array = INEQUALITIES.rules().filter(func(r: Dictionary) -> bool: return r["name"] == "carrier_side_beam_fits_period")
	assert_eq(rules.size(), 1, "registered once")
	if rules.is_empty():
		return
	assert_eq(rules[0]["levels"], EnemyDifficulty.MASK_ALL)
	var h = _world("open_space")
	for level in 4:
		var c := SCENE.instantiate() as Carrier
		c.difficulty_override = level
		h.root.add_child(c)
		c.set_physics_process(false)
		assert_eq(INEQUALITIES.evaluate(rules[0], c), "", EnemyDifficulty.NAMES[level])
		c.config.side_beam_period = 3.0
		assert_ne(INEQUALITIES.evaluate(rules[0], c), "", "boundary: 3.0 s is shorter than a beam")
		c.free()


# ══ 2. The warning and the hit ══════════════════════════════════════════════════════════════════

func test_it_warns_then_burns_what_stands_on_the_line(mode: String = use_parameters(MODES)) -> void:
	for id: StringName in GUNS:
		var h = _world(mode)
		var at := _pin(h) if id == PORT else _pin(h) + (Vector2(280.0, 0.0) if h.is_assault else Vector2.ZERO)
		var c := _spawn(h, at, {"side_beam_first_delay": 0.0})
		_quiet_mounts(c)
		if id == STARBOARD:
			h.player.global_position = at + Vector2.LEFT * 500.0
		var clock := [0]
		var line := at + Vector2(0.0, 40.0)
		var dir := Vector2(_sign(id), 0.0)
		h.player.global_position = line + dir * 500.0
		var player_hits := _give_hurtbox(h.player, clock)
		var reach: float = c.side_beam(id).hit_half_width + VICTIM_RADIUS
		var inside := _victim(line + dir * 400.0 + Vector2(0.0, reach - 1.0), &"allies", clock)
		var outside := _victim(line + dir * 300.0 + Vector2(0.0, reach + 1.0), &"allies", clock)
		var beyond := _victim(line + dir * (88.0 + 900.0 - 24.0 + VICTIM_RADIUS + 1.0), &"allies", clock)
		var behind := _victim(line - dir * 300.0, &"allies", clock)
		var enemy := FIXTURE_ENEMY.instantiate() as Node2D
		enemy.global_position = line + dir * 200.0
		h.root.add_child(enemy)
		enemy.set_physics_process(false)
		enemy.add_to_group(&"enemies")
		var enemy_hits := _give_hurtbox(enemy, clock)
		var drone := _victim(line + dir * 250.0, c.owner_group(), clock)
		_root.get_child(_root.get_child_count() - 1).add_to_group(&"enemies")
		_get_underway(c)
		var parts_hp: Array = c.modular_hull().modules().map(func(m: EnemyModule) -> int: return m.health.current_health)
		var starts := _starts(c.side_beam(id), clock)
		for i in 260:
			clock[0] = i
			_tick_pinned(c, at)
		assert_eq(starts, [0], "%s %s: precondition: one beam, started on the first tick" % [mode, id])
		assert_true(_is_out(c.side_beam(id)), "%s %s: burnt out" % [mode, id])
		var ticks: Array = player_hits.map(func(e: Array) -> int: return e[0])
		assert_eq(player_hits.size(), 5, "%s %s: 2.4 s of fire at one hit per 0.55 s" % [mode, id])
		if not ticks.is_empty():
			assert_eq(ticks[0], 78, "%s %s: nothing before the 1.2 s warning and the 0.1 s grace" % [mode, id])
			assert_lte(ticks[-1] * DT, 1.2 + 2.5 + DT, "%s %s: nor after 2.5 s of fire" % [mode, id])
			assert_eq(player_hits[0][1], 14, "%s %s: damage" % [mode, id])
		assert_eq(inside.size(), 5, "%s %s: control: 1 px inside the band" % [mode, id])
		assert_eq(outside.size(), 0, "%s %s: 1 px outside it" % [mode, id])
		assert_eq(beyond.size(), 0, "%s %s: beyond the tip" % [mode, id])
		assert_eq(behind.size(), 0, "%s %s: the other side" % [mode, id])
		assert_gt(enemy_hits.size(), 0, "%s %s: another enemy burns" % [mode, id])
		assert_eq(drone.size(), 0, "%s %s: the carrier's own drone does not" % [mode, id])
		assert_eq(c.health.current_health, 600, "%s %s: nor the hull" % [mode, id])
		assert_eq(c.modular_hull().modules().map(func(m: EnemyModule) -> int: return m.health.current_health), parts_hp, "%s %s: nor its parts" % [mode, id])


## Phase 20 t7: the warning is `side_beam_telegraph`, per difficulty; the scene keeps its 1.2 s for the route cue (a route ship is always Normal).
func test_the_warning_is_the_configs_at_every_level(mode: String = use_parameters(MODES)) -> void:
	var warnings := [1.56, 1.2, 1.02, 1.0]
	for level in 4:
		var at_text := "%s at %s" % [mode, EnemyDifficulty.NAMES[level]]
		EnemyDifficulty.set_override(level)
		var h = _world(mode)
		var at := _pin(h)
		var c := _spawn(h, at, {"side_beam_first_delay": 0.0})
		_quiet_mounts(c)
		h.player.global_position = at + Vector2.RIGHT * 500.0
		_get_underway(c)
		var beam := c.side_beam(PORT)
		var clock := [0]
		var entered: Array = []
		beam.phase_changed.connect(func(p: int) -> void: entered.append([p, clock[0]]))
		var wanted := 4 if level == EnemyDifficulty.Level.NORMAL else 2  # the whole life at Normal, the warning elsewhere
		for i in 260:
			clock[0] = i
			_tick_pinned(c, at)
			if entered.size() >= wanted:
				break
		assert_eq(entered.size(), wanted, "%s: precondition: one beam" % at_text)
		if entered.size() < wanted:
			continue
		assert_almost_eq((entered[1][1] - entered[0][1]) * DT, float(warnings[level]), DT + 1e-6, "%s: warned for" % at_text)
		if level == EnemyDifficulty.Level.NORMAL:
			assert_eq(entered.map(func(e: Array) -> int: return e[1]), [0, 72, 222, 231], "%s: the scene's beam, tick for tick" % at_text)
			assert_eq(c.config.side_beam_telegraph, EnemyBeamScenes.export_of_scene(BEAM_SCENE, &"telegraph_seconds", null),
					"a route cue's plain start() is the Normal warning")


# ══ 3. Endings ══════════════════════════════════════════════════════════════════════════════════

## The beam's own gun dies in every state it can be in: out in the same call, never back; the other side still burns.
func test_a_lost_gun_ends_its_beam_for_good(mode: String = use_parameters(MODES)) -> void:
	for id: StringName in GUNS:
		var other := STARBOARD if id == PORT else PORT
		for state in ["due", BeamPhase.TELEGRAPH, BeamPhase.ACTIVE, BeamPhase.FADE]:
			var at_text := "%s %s in state %s" % [mode, id, state]
			var h = _world(mode)
			var at := Vector2(640.0, 60.0) if h.is_assault else Vector2.ZERO
			var c := _spawn(h, at, {"side_beam_first_delay": 0.0, "side_beam_period": 4.0})
			_quiet_mounts(c)
			var beam := c.side_beam(id)
			var place := at + Vector2(_sign(id) * 500.0, 0.0)
			h.player.global_position = place
			_get_underway(c)
			if state is String:
				c.config.max_concurrent_attacks = 0  # holds a due beam in both harnesses
				for i in 5:
					_tick_pinned(c, at)
				assert_eq(beam.phase(), BeamPhase.OFF, "precondition: due and held")
			else:
				assert_true(_until(c, id, state, at), "precondition: %s" % at_text)
			var clock := [0]
			var starts := _starts(beam, clock)
			var others := _starts(c.side_beam(other), clock)
			_wreck(c, [GUNS[id]])
			assert_true(_is_out(beam), "%s: out in the call" % at_text)
			assert_false((beam.get_parent() as Node2D).visible, "%s: no lens on a wreck" % at_text)
			c.config.max_concurrent_attacks = 2
			if not h.is_assault:
				for i in 250:  # still on the dead side: no beam from anywhere
					_tick_pinned(c, at)
				assert_eq(starts.size() + others.size(), 0, "%s: the dead side is safe" % at_text)
			else:
				for i in 250:  # the crossing has no arc test: the gun that is left burns its own side, away from them
					_tick_pinned(c, at)
					if not others.is_empty():
						break
				assert_eq([starts.size(), others.size()], [0, 1], "%s: only the living side burns" % at_text)
			h.player.global_position = at - Vector2(_sign(id) * 500.0, 0.0)
			for i in 250:
				_tick_pinned(c, at)
				if not others.is_empty():
					break
			assert_eq(starts.size(), 0, "%s: it never comes back" % at_text)
			assert_eq(others.size(), 1, "%s: the other side still fires" % at_text)


func test_an_emp_a_suspension_and_death_put_the_beam_out(mode: String = use_parameters(MODES)) -> void:
	for how in ["emp", "suspend", "death"]:
		for state in [BeamPhase.TELEGRAPH, BeamPhase.ACTIVE, BeamPhase.FADE]:
			var at_text := "%s: %s in state %d" % [mode, how, state]
			var h = _world(mode)
			var at := _pin(h)
			var c := _spawn(h, at, {"side_beam_first_delay": 0.0})
			_quiet_mounts(c)
			h.player.global_position = at + Vector2.RIGHT * 500.0
			_get_underway(c)
			assert_true(_until(c, PORT, state, at), "precondition: %s" % at_text)
			match how:
				"emp": c.apply_emp(1.0, null)
				"suspend": c.suspend_ai()
				"death": _wreck(c, ["Core"])
			assert_true(_is_out(c.side_beam(PORT)), "%s: out in the call" % at_text)
			if how == "death":
				continue
			assert_almost_eq(_mover(c).max_turn_rate, 0.35, 1e-6, "%s: the turn cap is lifted" % at_text)
			for i in 30:
				_tick_pinned(c, at)
			assert_true(_is_out(c.side_beam(PORT)), "%s: and stays out" % at_text)


# ══ 4. The clock ════════════════════════════════════════════════════════════════════════════════

func test_the_beam_wakes_underway_and_comes_every_period(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var at := _pin(h)
	var c := _spawn(h, at)
	_quiet_mounts(c)
	h.player.global_position = at + Vector2.RIGHT * 600.0
	var clock := [0]
	var starts := _starts(c.side_beam(PORT), clock)
	var step := func(n: int) -> void:
		for i in n:
			clock[0] += 1
			_tick_pinned(c, at)
	_wreck(c, ["HangarPort"])
	step.call(600)
	assert_eq(starts, [], "%s: none in `screen`" % mode)
	_wreck(c, ["HangarStarboard"])
	clock[0] = 0
	step.call(100)
	_wreck(c, ["EnginePort"])  # `core_exposed` does not start the clock over
	step.call(505)
	assert_eq(starts, [60, 600], "%s: 1.0 s after getting underway, then 9.0 s from start to start" % mode)

	# Both rungs in one call arm it once.
	var both := _spawn(h, at)
	_quiet_mounts(both)
	var clock2 := [0]
	var starts2 := _starts(both.side_beam(PORT), clock2)
	_wreck(both, ["HangarPort", "HangarStarboard", "EnginePort"])
	for i in 330:
		clock2[0] += 1
		_tick_pinned(both, at)
	assert_eq(starts2, [60], "%s: both rungs at once" % mode)


func test_in_open_space_it_needs_the_player_off_its_side_and_in_range() -> void:
	var h = _world("open_space")
	var c := _spawn(h, Vector2.ZERO, {"side_beam_first_delay": 0.0})
	_quiet_mounts(c)
	_get_underway(c)
	for id: StringName in GUNS:
		for row in [[20.5, 600.0, false], [-20.5, 600.0, false], [0.0, 1001.0, false], [90.0, 600.0, false], [19.5, 600.0, true], [-19.5, 600.0, true], [0.0, 999.0, true]]:
			h.player.global_position = Vector2(_sign(id), 0.0).rotated(deg_to_rad(row[0])) * float(row[1])
			_brain(c)._beam_left = 0.0  # due
			for i in 3:
				_tick_pinned(c, Vector2.ZERO)
			var what := "%s: %.1f degrees off, %.0f px" % [id, row[0], row[1]]
			assert_eq(_on(c.side_beam(id)), row[2], what)
			c.cancel_side_beams()
	# A due beam waits at zero and starts on the very tick the player comes inside.
	h.player.global_position = Vector2(0.0, 600.0)
	_brain(c)._beam_left = 0.5
	for i in 200:
		_tick_pinned(c, Vector2.ZERO)
	h.player.global_position = Vector2(600.0, 0.0)
	_tick_pinned(c, Vector2.ZERO)
	assert_true(_on(c.side_beam(PORT)), "it waited, and did not skip its turn")


func test_only_one_side_burns_at_a_time(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var at := Vector2(640.0, 60.0) if h.is_assault else Vector2.ZERO
	# A period shorter than the beam: the clock is due again while a beam still burns.
	var c := _spawn(h, at, {"side_beam_first_delay": 0.0, "side_beam_period": 1.0})
	_quiet_mounts(c)
	_get_underway(c)
	var clock := [0]
	var starts := {PORT: _starts(c.side_beam(PORT), clock), STARBOARD: _starts(c.side_beam(STARBOARD), clock)}
	var both := 0
	for i in 1200:
		clock[0] = i
		h.player.global_position = at + Vector2(500.0 if int(i / 180.0) % 2 == 0 else -500.0, 0.0)
		_tick_pinned(c, at)
		if c.side_beam(PORT).phase() != BeamPhase.OFF and c.side_beam(STARBOARD).phase() != BeamPhase.OFF:
			both += 1
	assert_eq(both, 0, "%s: never both" % mode)
	assert_gt(starts[PORT].size(), 0, "%s: precondition: port fired" % mode)
	assert_gt(starts[STARBOARD].size(), 0, "%s: precondition: starboard fired" % mode)


# ══ 5. The beam and its own battery ═════════════════════════════════════════════════════════════

func test_the_beam_and_its_battery_take_turns(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var at := _pin(h)
	var c := _spawn(h, at)
	h.player.global_position = at + Vector2.RIGHT * 600.0
	_get_underway(c)
	var battery := _battery(c, PORT)
	var beam := c.side_beam(PORT)
	var clock := [0]
	var starts := _starts(beam, clock)
	var salvos := _salvos(battery)
	var overlap := 0
	for i in 3600:
		clock[0] += 1
		_tick_pinned(c, at)
		if _on(beam) and _committed(battery):
			overlap += 1
	assert_eq(overlap, 0, "%s: never both committed" % mode)
	assert_gte(starts.size(), 6, "%s: the battery does not starve the beam" % mode)
	assert_gte(salvos[0], 10, "%s: nor the beam the battery" % mode)
	var due := 60
	for tick: int in starts:
		assert_between(tick - due, 0, BURST_TICKS + 2, "%s: a beam due at tick %d waits for one burst at most" % [mode, due])
		due = tick + 540


## A due beam waits while its battery charges and fires, then goes first.
func test_a_burst_under_way_holds_the_beam_back(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var at := _pin(h)
	var c := _spawn(h, at, {"side_beam_first_delay": QUIET})
	h.player.global_position = at + Vector2.RIGHT * 600.0
	_get_underway(c)
	var battery := _battery(c, PORT)
	battery.cooldown_seconds = 0.0  # it wants to fire again at once
	for i in 300:
		if _committed(battery):
			break
		_tick_pinned(c, at)
	assert_true(_committed(battery), "precondition: %s: a burst" % mode)
	_brain(c)._beam_left = 0.0
	var held := 0
	for i in 120:
		_tick_pinned(c, at)
		if _on(c.side_beam(PORT)):
			break
		held += 1
	assert_between(held, 10, BURST_TICKS + 1, "%s: held through the burst, then lit before the next one" % mode)
	assert_true(_on(c.side_beam(PORT)), mode)


## With room for one attack, a slot freed by the port battery goes to the waiting starboard beam, not to the starboard battery that asks on the same tick.
func test_a_freed_slot_goes_to_the_waiting_beam() -> void:
	var h = _world("open_space")
	var c := _spawn(h, Vector2.ZERO, {"side_beam_first_delay": QUIET, "max_concurrent_attacks": 1})
	_get_underway(c)
	var port := _battery(c, PORT)
	var starboard := _battery(c, STARBOARD)
	c.bow_mount().telegraph_gate = func() -> bool: return false
	port.telegraph_gate = func() -> bool: return false
	starboard.telegraph_gate = func() -> bool: return false
	h.player.global_position = Vector2(-600.0, 0.0)
	for i in 120:  # the starboard battery is on target and ready
		_tick_pinned(c, Vector2.ZERO)
	assert_eq(starboard.phase(), MountPhase.TRACK, "precondition: ready")
	starboard.telegraph_gate = _brain(c).attack_gate_for.bind(STARBOARD)
	port._enter(MountPhase.TELEGRAPH)  # the slot is taken until the port battery's own tick, which drops an off-arc target
	_brain(c)._beam_left = 0.0
	_tick_pinned(c, Vector2.ZERO)
	assert_false(_committed(port), "precondition: the slot came free inside this tick")
	assert_false(_committed(starboard), "the battery does not snatch it")
	_tick_pinned(c, Vector2.ZERO)
	assert_true(_on(c.side_beam(STARBOARD)), "the beam takes it")


# ══ 6. Turning and aiming (Open Space) ══════════════════════════════════════════════════════════

func test_the_hull_turns_slowly_while_the_beam_is_lit() -> void:
	var h = _world("open_space")
	var c := _spawn(h, Vector2.ZERO, {"side_beam_first_delay": 0.0, "side_beam_period": 60.0})
	_quiet_mounts(c)
	_get_underway(c)
	var beam := c.side_beam(PORT)
	var lit := 0.0
	var free := 0.0
	var warning := 0.0
	var bearing := 0.0
	for i in 480:
		bearing += (0.1 if beam.phase() == BeamPhase.OFF and i < 5 else 0.6) * DT
		h.player.global_position = Vector2.from_angle(bearing) * 700.0
		var before := c.rotation
		_tick_pinned(c, Vector2.ZERO, NAN)
		var was_lit := beam.phase() == BeamPhase.ACTIVE
		var turned := absf(angle_difference(before, c.rotation)) / DT
		if was_lit:
			lit = maxf(lit, turned)
		elif beam.phase() == BeamPhase.TELEGRAPH:
			warning = maxf(warning, turned)
		else:
			free = maxf(free, turned)
	assert_almost_eq(lit, 0.25, 0.002, "0.25 rad/s at most on every lit tick, and it reaches it")
	assert_almost_eq(warning, 0.35, 0.002, "a warning line hurts nobody and does not slow it")
	assert_almost_eq(free, 0.35, 0.002, "control: 0.35 without a beam")


func test_an_engine_lost_under_a_lit_beam_does_not_lift_the_cap() -> void:
	var h = _world("open_space")
	# Twice the shipped turn rate, so that half of it is still above the cap.
	var c := _spawn(h, Vector2.ZERO, {"side_beam_first_delay": 0.0, "max_turn_rate": 0.7})
	_quiet_mounts(c)
	h.player.global_position = Vector2(600.0, 0.0)
	_get_underway(c)
	assert_true(_until(c, PORT, BeamPhase.ACTIVE, Vector2.ZERO), "precondition: lit")
	_wreck(c, ["EnginePort"])
	assert_almost_eq(_mover(c).max_turn_rate, 0.25, 1e-6, "in the call")
	_tick_pinned(c, Vector2.ZERO)
	assert_almost_eq(_mover(c).max_turn_rate, 0.25, 1e-6, "and after it")
	_wreck(c, ["GunPort"])
	assert_almost_eq(_mover(c).max_turn_rate, 0.35, 1e-6, "the beam's end lifts it, to the one engine's rate")


## The beam lies 40 px nose-ward of the hull centre: the hull aims the LINE at the player, so standing still is punished, from either side, listing or not.
func test_a_player_who_stands_still_is_hit() -> void:
	for id: StringName in GUNS:
		for lost in [["HangarPort", "HangarStarboard"], ["EnginePort", "HangarPort"], ["EngineStarboard", "HangarPort"]]:
			var h = _world("open_space")
			var c := _spawn(h, Vector2.ZERO)
			_quiet_mounts(c)
			var clock := [0]
			h.player.global_position = Vector2(_sign(id) * 775.0, 0.0)
			var hits := _give_hurtbox(h.player, clock)
			_wreck(c, lost)
			c.rotation = deg_to_rad(10.0 if lost[0] != "EnginePort" else -10.0)
			var worst := 0.0
			for i in 300:
				_tick_pinned(c, Vector2.ZERO, NAN)
				var beam := c.side_beam(id)
				if beam.phase() == BeamPhase.ACTIVE and hits.size() >= 1:
					var seg := beam.hit_segments()
					if not seg.is_empty():
						worst = maxf(worst, h.player.global_position.distance_to(Geometry2D.get_closest_point_to_segment(h.player.global_position, seg[0][0], seg[0][1])))
			assert_eq(hits.size(), 5, "%s with %s lost: hit once per re-hit interval, all the way" % [id, lost])
			assert_lt(worst, 30.0, "%s with %s lost: once found, the line stays on them" % [id, lost])


# ══ 7. The Assault crossing ═════════════════════════════════════════════════════════════════════

func test_a_crossing_carrier_taken_apart_above_the_view_burns_once(player_x: float = use_parameters([900.0, 380.0])) -> void:
	var h = _world("assault")
	h.player.global_position = Vector2(player_x, 620.0)
	var c := _spawn(h, Vector2(640.0, -110.0))
	_get_underway(c)
	var id := PORT if player_x > 640.0 else STARBOARD
	var beam := c.side_beam(id)
	var started: Array = []
	var last_lit := -INF
	for gun: StringName in GUNS:
		c.side_beam(gun).phase_changed.connect(func(p: int) -> void:
			if p == BeamPhase.TELEGRAPH:
				started.append([gun, c.global_position.y]))
	for i in 700:
		_tick(c)
		if beam.phase() == BeamPhase.ACTIVE:
			last_lit = beam.global_position.y
	assert_gt(c.global_position.y, 720.0, "precondition: it crossed")
	assert_eq(started.size(), 1, "one beam per crossing")
	if started.size() == 1:
		assert_eq(started[0][0], id, "on the player's side")
		assert_between(started[0][1], 0.0, 107.0, "started inside the short window")
	assert_between(last_lit, 300.0, 480.0, "the gun is still above the floor line on the last lit tick")


func test_a_crossing_carrier_taken_apart_too_low_never_burns() -> void:
	var h = _world("assault")
	h.player.global_position = Vector2(900.0, 620.0)
	var c := _spawn(h, Vector2(640.0, 110.0))
	_get_underway(c)
	for i in 480:
		_tick(c)
		if _on(c.side_beam(PORT)) or _on(c.side_beam(STARBOARD)):
			fail_test("a beam started with the hull centre at y %.0f" % c.global_position.y)
			return
	assert_gt(c.global_position.y, 720.0, "crossed without a beam")


func test_the_window_of_the_crossing_and_a_held_beam_leaves_its_battery_alone() -> void:
	for row in [[-0.5, false], [0.0, true], [107.0, true], [107.5, false]]:
		var h = _world("assault")
		h.player.global_position = Vector2(1000.0, 200.0)
		var c := _spawn(h, Vector2(500.0, row[0]), {"side_beam_first_delay": 0.0})
		_quiet_mounts(c)
		_get_underway(c)
		_tick(c)
		assert_eq(_on(c.side_beam(PORT)), row[1], "due with the hull centre at y %.1f" % row[0])

	var h2 = _world("assault")
	var at := Vector2(500.0, 108.0)
	h2.player.global_position = at + Vector2.RIGHT * 500.0
	var c2 := _spawn(h2, at, {"side_beam_first_delay": 0.0})
	_get_underway(c2)
	var salvos := _salvos(_battery(c2, PORT))
	var rounds := [0]
	_battery(c2, PORT).round_fired.connect(func(_p: Node2D) -> void: rounds[0] += 1)
	for i in 480:
		_tick_pinned(c2, at)
	assert_eq(_brain(c2)._beam_left, 0.0, "precondition: the beam is due and stays blocked")
	assert_gte(salvos[0], 3, "a blocked beam does not silence its battery")
	assert_gte(rounds[0], 9, "its bursts leave")


## Phase 20 t7: the floor rule counts the config's warning, so Easy's 1.56 s needs the hull higher (74.6 against Normal's 107).
func test_a_longer_warning_needs_the_crossing_higher() -> void:
	for row in [[EnemyDifficulty.Level.NORMAL, 90.0, true], [EnemyDifficulty.Level.EASY, 90.0, false], [EnemyDifficulty.Level.EASY, 74.0, true]]:
		EnemyDifficulty.set_override(row[0])
		var h = _world("assault")
		h.player.global_position = Vector2(1000.0, 200.0)
		var c := _spawn(h, Vector2(500.0, row[1]), {"side_beam_first_delay": 0.0})
		_quiet_mounts(c)
		_get_underway(c)
		_tick(c)
		assert_eq(_on(c.side_beam(PORT)), row[2], "%s with the hull centre at y %.0f" % [EnemyDifficulty.NAMES[row[0]], row[1]])


# ══ 8. The cap ══════════════════════════════════════════════════════════════════════════════════

## Counted from the weapons themselves, never from the brain.
func _count_committed(c: Carrier) -> int:
	var n := 0
	for mount in _mounts(c):
		n += 1 if _committed(mount) else 0
	for id: StringName in GUNS:
		n += 1 if _on(c.side_beam(id)) else 0
	return n


## 22 degrees off the nose, 600 px out: battery, bow and (core open) bank all bear.
const CROWDED := Vector2(225.0, 556.0)


func _most_committed(h, c: Carrier, at: Vector2, ticks: int, stop_above: int = 99) -> int:
	var most := 0
	for i in ticks:
		# Five seconds off the bow, five off the side, where the Open Space beam bears.
		h.player.global_position = at + (CROWDED if int(i / 300.0) % 2 == 0 else Vector2(600.0, 0.0))
		_tick_pinned(c, at)
		most = maxi(most, _count_committed(c))
		if most > stop_above:
			break
	return most


func test_never_more_than_two_attacks_at_once_in_any_phase(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var at := _pin(h)
	var c := _spawn(h, at)
	var clock := [0]
	var starts := _starts(c.side_beam(PORT), clock)
	for rung in [["screen", []], ["underway", ["HangarPort", "HangarStarboard"]], ["core_exposed", ["EngineStarboard"]]]:
		_wreck(c, rung[1])
		assert_eq(c.phase_driver().current_id(), StringName(rung[0]), "precondition")
		starts.clear()
		assert_eq(_most_committed(h, c, at, 3600), 2, "%s %s: the cap, reached and kept" % [mode, rung[0]])
		assert_eq(starts.is_empty(), rung[0] == "screen", "%s %s: beams from `underway` on" % [mode, rung[0]])
	# Control: without the gate the open core lets three commit.
	for mount in _mounts(c):
		mount.telegraph_gate = Callable()
	assert_gt(_most_committed(h, c, at, 3600, 2), 2, "%s: control: the gate is what holds them" % mode)


func test_a_beam_counts_as_an_attack(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var at := _pin(h)
	var c := _spawn(h, at, {"max_concurrent_attacks": 1})
	h.player.global_position = at + Vector2.RIGHT * 600.0
	_wreck(c, ["HangarPort", "HangarStarboard", "EnginePort"])
	var clock := [0]
	var beams := _starts(c.side_beam(PORT), clock)
	var bank := _salvos(c.missile_mount())
	var battery := _salvos(_battery(c, PORT))
	var most := 0
	for i in 2700:
		_tick_pinned(c, at)
		most = maxi(most, _count_committed(c))
	assert_eq(most, 1, "%s: one at a time" % mode)
	assert_gte(beams.size(), 3, "%s: the beam still comes" % mode)
	assert_gte(bank[0], 3, "%s: so do the missiles" % mode)
	assert_gte(battery[0], 6, "%s: and the battery" % mode)


# ══ 9. Lights and the ladder ════════════════════════════════════════════════════════════════════

func test_the_hull_light_warns_for_the_beam_and_the_snapshot_arms_it(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var at := _pin(h)
	var c := _spawn(h, at, {"side_beam_first_delay": 0.0})
	_quiet_mounts(c)
	h.player.global_position = at + Vector2.RIGHT * 600.0
	assert_eq(c.phase_snapshot()[&"attacks"], [1.0, false, false, false], "%s: `screen`" % mode)
	_get_underway(c)
	assert_eq(c.phase_snapshot()[&"attacks"], [0.85, false, true, false], "%s: `underway` arms the beam" % mode)
	var light := c.get_node("StateLight") as StateLight
	assert_true(_until(c, PORT, BeamPhase.TELEGRAPH, at), "precondition")
	assert_eq(light.get_state(), StateLight.State.CHARGING, "%s: yellow while it warns" % mode)
	for mount in _mounts(c):
		mount.power_down()  # nothing else lights the hull
	assert_true(_until(c, PORT, BeamPhase.ACTIVE, at), "precondition")
	assert_eq(light.get_state(), StateLight.State.ARMED, "%s: red while it burns" % mode)
	assert_true(_until(c, PORT, BeamPhase.OFF, at), "precondition")
	assert_eq(light.get_state(), StateLight.State.OFF, "%s: then dark" % mode)


# ══ 10. The route cue ═══════════════════════════════════════════════════════════════════════════

func _route_carrier(h, at: Vector2, cues: Array = [], length: float = 40.0) -> Carrier:
	(h.root.get_node("ArenaCamera") as ArenaCamera).set_physics_process(false)
	var wm := WaveManager.new()
	wm.enemy_container = h.root
	h.root.add_child(wm)
	wm.set_physics_process(false)
	var r := EnemyRoute.new()
	r.curve = Curve2D.new()
	r.curve.add_point(at)
	r.curve.add_point(at + Vector2(0.0, length))
	r.speed = 4.0
	r.cues.assign(cues)
	var c := wm.spawn_now({"ship": {"scene": SCENE}, "route": r, "rng_seed": 7171}) as Carrier
	(c.get_node("RouteFollower") as RouteFollower).set_physics_process(false)
	return c


func _fly(c: Carrier, ticks: int, each: Callable = Callable()) -> void:
	for i in ticks:
		(c.get_node("RouteFollower") as RouteFollower)._physics_process(DT)
		if each.is_valid():
			each.call(i)


func _actions(c: Carrier) -> RouteActions:
	return (c.get_node("RouteFollower") as RouteFollower).actions() as RouteActions


func _cue(time: float, action: StringName, params: Dictionary) -> RouteCue:
	var cue := RouteCue.new()
	cue.time = time
	cue.action = action
	cue.params = params
	return cue


func test_a_cue_burns_the_named_side_in_any_phase() -> void:
	var described: Dictionary = RouteActions.describe_scene(SCENE)
	assert_true(described.has(&"side_beam"))
	if described.has(&"side_beam"):
		var d: Dictionary = described[&"side_beam"]
		assert_almost_eq(float(d["duration"]), 1.2 + 2.5 + 0.15, 1e-6, "from the beam scene")
		assert_eq([d["fires"], d["ends_route"], d["needs_stop"]], [true, false, false])
	var logs: Array = []
	for run in 2:
		var h = _world("assault")
		var c := _route_carrier(h, Vector2(640.0, 200.0), [_cue(0.5, &"side_beam", {}), _cue(5.0, &"side_beam", {"side": "starboard"})])
		var log: Array = []
		var clock := [0]
		for id: StringName in GUNS:
			c.side_beam(id).phase_changed.connect(func(p: int) -> void: log.append([clock[0], id, p]))
		h.player.global_position = Vector2(640.0, 240.0) + Vector2.RIGHT * 400.0
		var hits := _give_hurtbox(h.player, clock)
		_fly(c, 600, func(i: int) -> void: clock[0] = i + 1)
		log.append(hits)
		logs.append(log)
		assert_eq(c.phase_driver().current_id(), &"screen", "precondition: nothing was lost")
	var phases: Array = logs[0].slice(0, -1)
	assert_eq(phases.map(func(e: Array) -> Array: return [e[1], e[2]]),
			[[PORT, 1], [PORT, 2], [PORT, 3], [PORT, 0], [STARBOARD, 1], [STARBOARD, 2], [STARBOARD, 3], [STARBOARD, 0]], "port, the default, then starboard")
	if phases.size() == 8:
		assert_almost_eq((phases[1][0] - phases[0][0]) * DT, 1.2, DT * 1.01, "the warning")
		assert_almost_eq((phases[3][0] - phases[0][0]) * DT, 3.85, DT * 1.01, "the described duration")
	assert_gt((logs[0][-1] as Array).size(), 2, "it hurts the player on its line")
	assert_eq(logs[0], logs[1], "the same script gives the same beams")


func test_the_cue_is_refused_when_it_cannot_fire_and_nothing_fires_uncued() -> void:
	var h = _world("assault")
	var c := _route_carrier(h, Vector2(640.0, 200.0))
	h.player.global_position = Vector2(1100.0, 240.0)
	_fly(c, 2)
	var acts := _actions(c)
	assert_false(acts.start(&"side_beam", {"side": "dorsal"}), "an unknown side")
	assert_true(acts.start(&"battery", {"side": "port"}))
	assert_false(acts.start(&"side_beam", {"side": "port"}), "its battery's cue runs")
	assert_true(acts.start(&"side_beam", {"side": "starboard"}), "the other side's battery does not matter")
	assert_false(acts.start(&"side_beam", {"side": "starboard"}), "a beam runs already")
	assert_false(acts.start(&"battery", {"side": "starboard"}), "nor may its battery start under it")
	_fly(c, 1)
	assert_true(_on(c.side_beam(STARBOARD)))
	_wreck(c, ["GunStarboard"])
	assert_true(_is_out(c.side_beam(STARBOARD)), "a gun lost under a cued beam ends it")
	assert_false(acts.start(&"side_beam", {"side": "starboard"}), "a wreck")
	acts.cancel()
	assert_true(acts.start(&"side_beam", {"side": "port"}), "control: port may")
	assert_false(acts.start(&"side_beam", {"side": "port"}))
	assert_false(acts.start(&"battery", {"side": "port"}), "its battery waits for its end")
	_fly(c, 90)
	assert_eq(c.side_beam(PORT).phase(), BeamPhase.ACTIVE, "precondition: lit")
	acts.cancel()
	assert_true(_is_out(c.side_beam(PORT)), "the route's end puts it out at once")
	assert_true(acts.start(&"side_beam", {"side": "port"}))
	_fly(c, 90)
	c.apply_emp(1.0, null)
	_fly(c, 1)
	assert_true(_is_out(c.side_beam(PORT)), "so does an EMP")
	_fly(c, 70)

	_wreck(c, ["HangarPort"])  # `underway`
	assert_eq(c.phase_driver().current_id(), &"underway")
	assert_eq(c.phase_snapshot()[&"attacks"][2], false, "on a route no phase arms the beam")
	var clock := [0]
	var starts := _starts(c.side_beam(PORT), clock)
	_fly(c, 180)
	assert_eq(starts, [], "no beam without a cue")
	for mount in _mounts(c):
		assert_false(mount.telegraph_gate.is_valid(), "on a route the cue is the gate")

	var above := _route_carrier(h, Vector2(640.0, -20.0), [], 1.0)
	_fly(above, 2)
	assert_false(_actions(above).start(&"side_beam", {"side": "port"}), "out of view")


# ══ 9. The answer (Phase 20 t8): at Very Hard, crossing over while a beam burns brings the other one ═════════════════════════

## Seconds from start to start in these rows (written after `add_child()`: difficulty has tuned the private copy by then).
const PERIOD := 3.0
## The player's places round the pin: on each side's normal, and on the starboard side but out of its arc.
const ON_PORT := Vector2(600.0, 0.0)
const ON_STARBOARD := Vector2(-600.0, 0.0)
const ASTERN_OF_ARC := Vector2(-100.0, 600.0)

var _now := 0
## `[tick, gun]` of every side beam warning.
var _log: Array = []


## An underway carrier at [param level] with quiet mounts, the player on port and a beam due at once. [param active] shortens the lit time, so that a row is
## cheap: warning 0..59 (Very Hard), lit to 89, out at about 99, the next ordinary beam due at 180.
func _duel(h, level: int, active: float = 0.5, period: float = PERIOD) -> Carrier:
	EnemyDifficulty.set_override(level)
	var at := _pin(h)
	var c := _spawn(h, at, {"side_beam_first_delay": 0.0})
	c.config.side_beam_period = period
	_quiet_mounts(c)
	_get_underway(c)
	_now = 0
	_log = []
	for id: StringName in GUNS:
		c.side_beam(id).active_seconds = active
		c.side_beam(id).phase_changed.connect(func(p: int) -> void:
			if p == BeamPhase.TELEGRAPH:
				_log.append([_now, id]))
	h.player.global_position = at + ON_PORT
	return c


## Ticks up to and including [param tick].
func _run(h, c: Carrier, tick: int) -> void:
	while _now <= tick:
		_tick_pinned(c, _pin(h))
		_now += 1


func _put(h, offset: Vector2) -> void:
	h.player.global_position = _pin(h) + offset


func test_only_very_hard_answers() -> void:
	assert_false(SHIPPED.side_beam_answer, "carrier_config.tres")
	var h = _world("open_space")
	for level in 4:
		var c := SCENE.instantiate() as Carrier
		c.difficulty_override = level
		h.root.add_child(c)
		c.set_physics_process(false)
		assert_eq(c.config.side_beam_answer, level == EnemyDifficulty.Level.VERY_HARD, EnemyDifficulty.NAMES[level])
		c.free()


## The whole story on the real beam: carried across at 700 px/s, answered once, and crossing back during the answer earns nothing. Assault never answers.
func test_a_player_carried_across_is_answered_once(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var c := _duel(h, EnemyDifficulty.Level.VERY_HARD, 2.5, 6.0)
	var port := c.side_beam(PORT)
	var starboard := c.side_beam(STARBOARD)
	var out_at := -1
	var both := 0
	var warned := 0
	var angle := 0.0
	var last := 600 if mode == "open_space" else 360  # Assault: up to the ordinary beam is the whole story
	while _now <= last:
		if not _log.is_empty() and port.phase() != BeamPhase.TELEGRAPH:
			angle = minf(angle + 700.0 / 600.0 * DT, PI)
		if _now < 320:
			_put(h, ON_PORT.rotated(angle))
		elif mode == "open_space":
			_put(h, ON_PORT)  # back across, while the answer burns
		_tick_pinned(c, _pin(h))
		if out_at < 0 and _now > 60 and port.phase() == BeamPhase.OFF:
			out_at = _now
		if port.phase() != BeamPhase.OFF and starboard.phase() != BeamPhase.OFF:
			both += 1
		if _now < 320 and starboard.phase() == BeamPhase.TELEGRAPH:
			warned += 1
		_now += 1
	assert_eq(both, 0, "%s: never both" % mode)
	assert_between(out_at, 200, 240, "%s: precondition: the first beam went out" % mode)
	if mode == "assault":
		assert_eq(_log, [[0, PORT], [360, STARBOARD]], "assault: the ordinary clock only")
		return
	assert_eq(_log.map(func(e: Array) -> StringName: return e[1]), [PORT, STARBOARD, PORT], "one answer, then an ordinary beam")
	if _log.size() != 3:
		return
	assert_between(_log[1][0] - out_at, 0, 1, "the answer warns as soon as the first is out")
	assert_between(warned, 60, 61, "with its full 1.0 s warning")
	assert_between(_log[2][0] - _log[1][0], 360, 361, "one full period from the answer's start")


func test_a_player_who_crosses_and_returns_gets_nothing(how: String = use_parameters(["before_it_is_out", "after_it_is_out", "in_the_fade"])) -> void:
	var h = _world("open_space")
	var c := _duel(h, EnemyDifficulty.Level.VERY_HARD)
	match how:
		"before_it_is_out":
			_run(h, c, 69)
			_put(h, ON_STARBOARD)
			_run(h, c, 79)
			_put(h, ON_PORT)
			_run(h, c, 180)
			assert_eq(_log, [[0, PORT], [180, PORT]], how)
		"after_it_is_out":
			_run(h, c, 69)
			_put(h, ASTERN_OF_ARC)  # across, where the other gun cannot bear: the answer waits
			_run(h, c, 130)
			assert_true(_is_out(c.side_beam(PORT)), "precondition: the first is out")
			_put(h, ON_PORT)
			_run(h, c, 139)
			_put(h, ON_STARBOARD)
			_run(h, c, 180)
			assert_eq(_log, [[0, PORT], [180, STARBOARD]], how)
		"in_the_fade":
			_run(h, c, 60)
			while c.side_beam(PORT).phase() != BeamPhase.FADE and _now < 120:
				_run(h, c, _now)
			assert_eq(c.side_beam(PORT).phase(), BeamPhase.FADE, "precondition: fading")
			_put(h, ON_STARBOARD)
			_run(h, c, 180)
			assert_eq(_log, [[0, PORT], [180, STARBOARD]], how)


func test_the_answer_waits_for_the_arc_until_the_ordinary_beam_is_due(arrives: int = use_parameters([140, 200])) -> void:
	var h = _world("open_space")
	var c := _duel(h, EnemyDifficulty.Level.VERY_HARD)
	_run(h, c, 69)
	_put(h, ASTERN_OF_ARC)
	_run(h, c, arrives - 1)
	assert_eq(_log.size(), 1, "precondition: nothing while the player is out of the arc")
	_put(h, ON_STARBOARD)
	_run(h, c, arrives + 180)
	# At 140 it is the answer; at 200 the ordinary beam was already due, and the answer is dropped. Either way one beam, and the next a period later.
	assert_eq(_log, [[0, PORT], [arrives, STARBOARD], [arrives + 180, STARBOARD]], "arrives at %d" % arrives)


func test_no_answer_without_a_reason(why: String = use_parameters(["normal", "hard", "stays", "dead_gun", "gun_dies_waiting"])) -> void:
	var h = _world("open_space")
	var level: int = {"normal": EnemyDifficulty.Level.NORMAL, "hard": EnemyDifficulty.Level.HARD}.get(why, EnemyDifficulty.Level.VERY_HARD)
	var c := _duel(h, level)
	if why == "dead_gun":
		_wreck(c, ["GunStarboard"])
	_run(h, c, 79)
	match why:
		"normal", "hard", "dead_gun":
			_put(h, ON_STARBOARD)
		"gun_dies_waiting":
			_put(h, ASTERN_OF_ARC)
			_run(h, c, 130)
			_wreck(c, ["GunStarboard"])
			_put(h, ON_STARBOARD)
	_run(h, c, 180)
	var wanted: Array = [[0, PORT]]
	if why in ["normal", "hard"]:
		wanted.append([180, STARBOARD])
	elif why == "stays":
		wanted.append([180, PORT])
	assert_eq(_log, wanted, "%s: the ordinary clock only" % why)


func test_an_emp_drops_the_answer(when: String = use_parameters(["during_the_first_beam", "while_it_waits"])) -> void:
	var h = _world("open_space")
	var c := _duel(h, EnemyDifficulty.Level.VERY_HARD)
	_run(h, c, 69)
	if when == "during_the_first_beam":
		_put(h, ON_STARBOARD)
		_run(h, c, 75)
		assert_eq(c.side_beam(PORT).phase(), BeamPhase.ACTIVE, "precondition: lit")
	else:
		_put(h, ASTERN_OF_ARC)
		_run(h, c, 130)
	c.apply_emp(1.0, null)
	_put(h, ON_STARBOARD)
	_run(h, c, 242)
	assert_eq(_log.map(func(e: Array) -> StringName: return e[1]), [PORT, STARBOARD], "%s: one beam after it" % when)
	if _log.size() == 2:
		assert_between(_log[1][0], 239, 241, "%s: the ordinary one, a period plus the EMP after the first" % when)


func test_a_ram_due_while_the_answer_waits_comes_first() -> void:
	var h = _world("open_space")
	var c := _duel(h, EnemyDifficulty.Level.VERY_HARD, 0.5, 20.0)
	var params: RamCycle.Params = _brain(c).ram()._params
	params.line_up_cap = 0.2
	params.wind_up_seconds = 0.2
	params.max_time = 0.2
	params.recover_seconds = 0.2
	_run(h, c, 69)
	_put(h, ASTERN_OF_ARC)
	_run(h, c, 130)
	_wreck(c, ["EngineStarboard"])
	_part(c, "Core").health.set_health(int(c.config.overload_ratio * _part(c, "Core").health.max_health))
	assert_eq(c.phase_driver().current_id(), &"overload", "precondition")
	while _brain(c).phase < CarrierBrain.Phase.RAM_LINE_UP and _now < 300:
		_run(h, c, _now)
	assert_gte(_brain(c).phase, CarrierBrain.Phase.RAM_LINE_UP, "precondition: ramming")
	_put(h, ON_STARBOARD)
	while _brain(c).phase >= CarrierBrain.Phase.RAM_LINE_UP and _now < 400:
		_run(h, c, _now)
	assert_eq(_brain(c).phase, CarrierBrain.Phase.PANIC, "precondition: recovered")
	_run(h, c, _now + 30)
	assert_eq(_log, [[0, PORT]], "no beam in the ram, and no answer left after it")


func test_a_route_carrier_never_answers() -> void:
	var h = _world("open_space")
	var c := _duel(h, EnemyDifficulty.Level.VERY_HARD)
	c.suspend_ai()  # what a RouteFollower does
	var port := c.side_beam(PORT)
	port.start()  # the `side_beam` cue; the route actions tick the beam
	for i in 200:
		if i == 80:
			_put(h, ON_STARBOARD)
		c._physics_process(DT)
		port.tick(DT)
		_now += 1
	assert_eq(_log, [[0, PORT]], "only the cue's beam")


## Twenty seconds with the player inside the pulse ring's range, so that the brain draws, crossing over while the first beam burns. The branch draws nothing:
## the built carrier and one with the answer forced on end with the same generator state, at Normal and at Hard.
func test_the_answer_draws_no_random_numbers() -> void:
	for level: int in [EnemyDifficulty.Level.NORMAL, EnemyDifficulty.Level.HARD]:
		var states: Array = []
		var beams: Array = []
		for forced in [false, true]:
			var h = _world("open_space")
			var c := _duel(h, level, 2.5, 9.0)
			c.config.side_beam_answer = forced
			_brain(c).rng.seed = 4242
			var before := _brain(c).rng.state
			for i in 200:
				_put(h, ON_PORT * 0.5 if i < 20 else ON_STARBOARD * 0.5)
				c._physics_process(0.1)
				_return_rounds(c)
				c.global_position = _pin(h)
				c.rotation = 0.0
				_now += 1
			assert_ne(_brain(c).rng.state, before, "precondition: the pulse ring drew")
			states.append(_brain(c).rng.state)
			beams.append(_log.map(func(e: Array) -> int: return e[0]))
		assert_lt(beams[1][1], beams[0][1], "%s: control: the forced one answered, long before the next ordinary beam" % EnemyDifficulty.NAMES[level])
		assert_eq(states[0], states[1], "%s: and drew the same numbers" % EnemyDifficulty.NAMES[level])

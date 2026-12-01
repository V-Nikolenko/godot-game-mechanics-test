## The Dreadnought's incoming damage paths through the real collision layers: player rockets, asteroid contact and the player's mining laser
## (docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.6.8; Phase 12 t6, task plan docs/plans/cmwxe0ee801cpqs2ygkhtpp09/3-plan.md). A mirror of
## `test_fortress_incoming_damage_paths.gd`, same structure, the constants kept duplicated on purpose.
##
## Intent tests. `test_dreadnought.gd` proves the BULLET (64) path with real bullets; three more paths reach the boss, each with its own way of failing
## silently:
##
## | Path | What is under test | What a wrong value costs |
## |---|---|---|
## | player rockets | `HurtBox.collision_mask & 32` on the hull and the parts | homing and warhead missiles fly through the boss |
## | asteroid contact | `HurtBox.collision_mask & 1024` on the hull and the parts | the boss is immune to the debris the level throws at it |
## | player mining laser | root `collision_layer == 0` and `is_laser_blocking()` false | the hull blocks the beam AND shields every part behind it |
##
## The hull is armour (`deflects_hit()` / `is_armored()` true): a rocket or an asteroid that reaches it is refused (`armor_deflected`) and a rocket flies on,
## so it reaches the part behind the hull edge. Only the core and the engines are bubbled; every row here targets an unshielded WEAPON part, so no
## generator is destroyed.
##
## Real physics at the 16x clock (tests/README.md -> Gate time, rule 1), both harnesses, the Dreadnought's own physics off (the fixture's default), so every
## shot meets the authored geometry exactly. Frame: nose local +y (down on screen), port local +x; the Dreadnought spawns at rotation 0. Lanes are measured
## from the spawned hull's `global_position` (the Assault anchor may shift x).
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const FIXTURE: GDScript = preload("res://tests/helpers/dreadnought_fixture.gd")
const HOMING_SCENE: PackedScene = preload("res://assault/scenes/projectiles/missiles/homing/homing_missile.tscn")
const WARHEAD_SCENE: PackedScene = preload("res://assault/scenes/projectiles/missiles/warhead/warhead_missile.tscn")
const ASTEROID_SCENE: PackedScene = preload("res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn")
const LASER_MODE: WeaponModeResource = preload("res://assault/scenes/player/weapons/modes/mining_laser.tres")

const MODES := ["open_space", "assault"]
const SPAWN := Vector2(640.0, 360.0)
const HULL := Vector2(208.0, 448.0)

## Damage each source deals, duplicated here on purpose rather than read back off the instance: the point is to fail if one of them
## changes, so it must not track it.
const HOMING_DAMAGE: int = 100
const WARHEAD_DAMAGE: int = 50
const ASTEROID_CONTACT_DAMAGE: int = 40

## Ray length in `beam_behavior.gd`. Duplicated deliberately, same reason as the damage values.
const RAY_LENGTH: float = 1200.0
## Distance below the hull centre the beam is fired from (the bow edge is at +224).
const BEAM_STANDOFF: float = 300.0

const _SPEEDUP := 16  # tests/README.md -> Gate time rule 1: tick-paced

var _roots: Array[Node] = []
var _saved_time_scale: float = 1.0
var _saved_ticks: int = 60
var _saved_max_steps: int = 8
var _clock_scaled: bool = false


func before_each() -> void:
	_scale_clock()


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

## A fresh harness world; an earlier world of this test leaves the tree first (its player would still be in group `player`).
func _world(mode: String):
	for old in _roots:
		if is_instance_valid(old) and old.is_inside_tree():
			old.get_parent().remove_child(old)
	var h = HARNESS.open_space() if mode == "open_space" else HARNESS.assault()
	add_child_autofree(h.root)
	_roots.append(h.root)
	h.player.global_position = Vector2(640.0, 1400.0)
	return h


func _spawn_dreadnought(h) -> Dreadnought:
	return FIXTURE.spawn(h, {"pos": SPAWN})


## A projectile or hazard parented to the world root, never to the Dreadnought, so no hull transform moves it.
func _spawn(h, d: Dreadnought, scene: PackedScene, local: Vector2) -> Node2D:
	var n := scene.instantiate() as Node2D
	h.root.add_child(n)
	n.global_position = d.global_position + local
	return n


## Counts emissions of a one-int signal carrying exactly [param amount].
func _count_damage(sig: Signal, amount: int) -> Array[int]:
	var n: Array[int] = [0]
	sig.connect(func(v: int) -> void:
		if v == amount:
			n[0] += 1)
	return n


func _hp(d: Dreadnought, id: StringName) -> int:
	return d.part(id).health.current_health


## Every part's current HP, by id.
func _all_hp(d: Dreadnought) -> Dictionary:
	var out := {}
	for p in d.modular_hull().modules():
		out[p.module_id] = p.health.current_health
	return out


# ── Rockets: HurtBox.collision_mask & 32 ─────────────────────────────────────────────────────────

## (a) A homing rocket from local (300, 260) steers at `homing_point()`: the torpedo tube (306.7 px, against the port broadside's 322.9). Its straight path
## enters the hull at x +104 (y ≈ 218), where the armour refuses it without consuming it, and meets the tube at x +20, 84 px later, for its full damage.
## 60 frames at 500 px/s = 500 px; contact at ~34.
func test_a_homing_rocket_crosses_the_armoured_hull_and_hits_the_part_it_steers_at(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn_dreadnought(h)
	var refused := _count_damage(d.armor_deflected, HOMING_DAMAGE)
	var tube_before := _hp(d, &"torpedo_tube")
	var launch := Vector2(300.0, 260.0)
	assert_eq(d.homing_point(d.global_position + launch), d.part(&"torpedo_tube").homing_point(),
		"%s: precondition: the rocket's aim point is the torpedo tube" % mode)

	var missile := _spawn(h, d, HOMING_SCENE, launch)
	missile.set(&"locked_target", d)
	await wait_physics_frames(60)

	assert_gte(refused[0], 1, "%s: the hull refused the rocket through bit 32 (armor_deflected %d)" % [mode, HOMING_DAMAGE])
	assert_eq(_hp(d, &"torpedo_tube"), tube_before - HOMING_DAMAGE, "%s: the tube behind the hull edge takes the rocket's full damage" % mode)
	assert_eq(d.health.current_health, d.health.max_health, "%s: the armoured hull's bar never moves" % mode)
	assert_false(is_instance_valid(missile), "%s: the rocket detonates on the tube, not on the hull" % mode)


## (b) The warhead is the second rocket source and carries its own damage value. Straight up the x +84 lane from local (84, 400): the hull edge at y +224,
## the port broadside's bottom at y +108 (116 px apart). 60 frames at 640 px/s = 640 px; contact at ~27.
func test_a_warhead_crosses_the_armoured_hull_and_hits_the_broadside(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn_dreadnought(h)
	var refused := _count_damage(d.armor_deflected, WARHEAD_DAMAGE)
	var broadside_before := _hp(d, &"broadside_port")

	var missile := _spawn(h, d, WARHEAD_SCENE, Vector2(84.0, 400.0))
	await wait_physics_frames(60)

	assert_gte(refused[0], 1, "%s: the hull refused the warhead through bit 32" % mode)
	assert_eq(_hp(d, &"broadside_port"), broadside_before - WARHEAD_DAMAGE, "%s: the broadside takes the warhead's damage" % mode)
	assert_eq(d.health.current_health, d.health.max_health, "%s: the armoured hull's bar never moves" % mode)
	assert_false(is_instance_valid(missile), "%s: the warhead detonates on the broadside" % mode)


# ── Asteroid contact: HurtBox.collision_mask & 1024 ──────────────────────────────────────────────
#
# `big_asteroid.tscn` puts its `ContactHitBox` on layer 1024 with `collision_mask = 0`, so the asteroid detects nothing itself: the
# overlap is found by the boss's hurtboxes alone, and bit 1024 is the only thing that makes it happen.

## (c) Local (60, 160), radius 28: on the hull and clear of every part rect (tube 41.8 px, rack 41.2, port broadside 52.2).
func test_a_real_asteroid_is_refused_by_the_armoured_hull_rather_than_missing_it(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn_dreadnought(h)
	var refused := _count_damage(d.armor_deflected, ASTEROID_CONTACT_DAMAGE)
	var parts_before := _all_hp(d)

	_spawn(h, d, ASTEROID_SCENE, Vector2(60.0, 160.0))
	await wait_physics_frames(4)

	assert_gte(refused[0], 1, "%s: the hull registered the asteroid through bit 1024 and refused it" % mode)
	assert_eq(d.health.current_health, d.health.max_health, "%s: the armoured hull loses nothing to asteroid contact" % mode)
	assert_eq(_all_hp(d), parts_before, "%s: and no part was touched" % mode)


## (d) Over the port broadside (84, 20), unshielded: the part's own mask (1120) carries bit 1024. The asteroid also overlaps the hull edge
## (84 + 28 > 104), so a hull refusal may happen too and is not asserted either way.
func test_a_real_asteroid_damages_a_bare_weapon_part_through_the_collision_layers(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn_dreadnought(h)
	var broadside_before := _hp(d, &"broadside_port")

	_spawn(h, d, ASTEROID_SCENE, Vector2(84.0, 20.0))
	await wait_physics_frames(4)

	assert_eq(_hp(d, &"broadside_port"), broadside_before - ASTEROID_CONTACT_DAMAGE,
		"%s: asteroid contact reaches a bare broadside through bit 1024 of the part mask" % mode)
	assert_eq(d.health.current_health, d.health.max_health, "%s: the hull bar never moves" % mode)


# ── Incoming mining laser: the root body's layer and is_laser_blocking() ─────────────────────────

## Drives `BeamBehavior.tick()` from a real `_physics_process`, the only place `direct_space_state` may be queried. It doubles as the
## behaviour's `state` and as the actor itself.
class BeamDriver extends Node2D:
	var actor: Node2D
	var behavior: BeamBehavior
	var mode: WeaponModeResource
	var muzzles: Array[Marker2D] = []
	var frames: int = 0

	func _physics_process(delta: float) -> void:
		if behavior == null:
			return
		behavior.tick(self, mode, muzzles, delta)
		frames += 1


## A beam fired straight up from [param local] (relative to the hull centre).
func _fire_beam_up(h, origin: Vector2, local: Vector2) -> BeamDriver:
	var b := BeamDriver.new()
	b.behavior = BeamBehavior.new()
	b.mode = LASER_MODE
	var muzzle := Marker2D.new()
	b.add_child(muzzle)
	b.muzzles = [muzzle]
	b.actor = b
	h.root.add_child(b)
	b.global_position = origin + local
	return b


## The far endpoint the behaviour last drew to, in world space.
func _beam_endpoint(b: BeamDriver) -> Vector2:
	for child in b.get_children():
		var beam := child as PiercingBeam
		if beam != null:
			var line := beam.get_node("Line2D") as Line2D
			if line.points.size() >= 2:
				return line.points[1]
	return Vector2.INF


func _stop_beam(b: BeamDriver) -> void:
	b.behavior.release(b)
	b.behavior = null


## (e) 60 frames, not 4: the endpoint is drawn on the first tick, but `beam_dps` 12 over a 1/60 s frame is 0.2 a tick and only whole points are
## forwarded, so the first damage on a part lands around frame 30.
func test_the_dreadnought_does_not_block_the_players_mining_laser(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn_dreadnought(h)
	var c := d.global_position
	var tube_before := _hp(d, &"torpedo_tube")
	var b := _fire_beam_up(h, c, Vector2(0.0, BEAM_STANDOFF))
	await wait_physics_frames(60)

	assert_gt(b.frames, 0, "%s: precondition: the beam actually ticked" % mode)
	assert_almost_eq(_beam_endpoint(b).y, c.y + BEAM_STANDOFF - RAY_LENGTH, 1.0,
		"%s: the beam runs its full length through the Dreadnought — a blocking hull would shield every part behind it" % mode)
	assert_lt(_hp(d, &"torpedo_tube"), tube_before, "%s: the tube on the line is burnt, not skipped" % mode)
	_stop_beam(b)


## (f) Up the x +84 lane: the port broadside, inside the hull edge, is burnt.
func test_the_mining_laser_burns_a_part_inside_the_hull(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn_dreadnought(h)
	var before := _hp(d, &"broadside_port")
	var b := _fire_beam_up(h, d.global_position, Vector2(84.0, BEAM_STANDOFF))
	await wait_physics_frames(60)

	assert_lt(_hp(d, &"broadside_port"), before, "%s: the beam crosses the hull and burns the broadside on its line" % mode)
	assert_eq(d.health.current_health, d.health.max_health, "%s: the hull bar never moves" % mode)
	_stop_beam(b)


## (e2) The second guard: even on body layer 1, the Dreadnought answers `is_laser_blocking()` false, so the ray passes it.
func test_a_layer_1_dreadnought_still_lets_the_beam_through(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn_dreadnought(h)
	d.collision_layer = 1
	var c := d.global_position
	var tube_before := _hp(d, &"torpedo_tube")
	var b := _fire_beam_up(h, c, Vector2(0.0, BEAM_STANDOFF))
	await wait_physics_frames(60)

	assert_almost_eq(_beam_endpoint(b).y, c.y + BEAM_STANDOFF - RAY_LENGTH, 1.0,
		"%s: is_laser_blocking() false keeps a layer-1 Dreadnought from truncating the beam" % mode)
	assert_lt(_hp(d, &"torpedo_tube"), tube_before, "%s: and the part on the line is still burnt" % mode)
	_stop_beam(b)


## (g) BOUNDARY, and the reason (e) and (e2) are not vacuous: a plain layer-1 body of the hull's size, which does not answer `is_laser_blocking()`, stops
## the beam dead at its near edge.
func test_a_plain_layer_1_hull_sized_body_would_block_the_beam(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var body := StaticBody2D.new()
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = HULL
	cs.shape = rect
	body.add_child(cs)
	h.root.add_child(body)
	body.global_position = SPAWN
	assert_eq(body.collision_layer, 1, "precondition: the default body layer")

	var b := _fire_beam_up(h, SPAWN, Vector2(0.0, BEAM_STANDOFF))
	await wait_physics_frames(4)

	assert_almost_eq(_beam_endpoint(b).y, SPAWN.y + HULL.y * 0.5, 2.0, "%s: a layer-1 body truncates the beam at its near edge, y +224" % mode)
	_stop_beam(b)

## Enemy ordnance (docs/plans/cmufs7ele0015nm2xvag3vrwc/3-plan.md §2.3, task t6): the gravity bomb,
## the mine and the pursuit bomb. Intent tests, driven by a fixture dropper that does what the
## Bomber's brain will do in t9/t10: acquire/instantiate, set the config-derived exports, `launch()`.
##
## Every case whose outcome the physics server decides runs through real physics: a player stand-in carries a real layer-128
## area, so the ordnance's proximity trigger, and a player `HitBox` standing in for a bullet or rocket, go through
## the same overlap queries the game uses. A row about flight or a clock only is flown by hand (`_fly()`). The blast is counted as the `ContactBlast` nodes that
## enter the container.
##
## Config values come from the shipped `BomberConfig` (bomber_config.tres), read only, never a typed number.
##
## Every case runs sped up `_SPEEDUP`x with the physics step kept at 1/60 game-second (the pattern
## test_level1_fighter_fire_density.gd established): `Engine.time_scale`, `physics_ticks_per_second` and
## `max_physics_steps_per_frame` are scaled together in `before_each` and restored in `after_each`. `_seconds()`
## counts frames at the UNSCALED tick rate, so a wait is still that many game seconds. At 1x this file cost about
## 50 s of wall clock, which the verification gate cannot spare.
extends GutTest

const JAMMER: GDScript = preload("res://tests/helpers/jammer_fixture.gd")
const CFG: BomberConfig = preload("res://assault/scenes/enemies/bomber/bomber_config.tres")

const KINDS: Array[EnemyOrdnance.Kind] = [
	EnemyOrdnance.Kind.GRAVITY_BOMB, EnemyOrdnance.Kind.MINE, EnemyOrdnance.Kind.PURSUIT_BOMB]

var _cfg: BomberConfig = CFG  # shared resource: read, never write
var _container: Node2D
var _blasts: Array[ContactBlast] = []
## radius and damage of each blast, read as it enters the tree (it frees itself after a few frames)
var _blast_info: Array[Dictionary] = []
var _expired: Dictionary = {}

const _SPEEDUP := 16
var _saved_time_scale: float = 1.0
var _saved_ticks: int = 60
var _saved_max_steps: int = 8
var _clock_scaled: bool = false


func before_each() -> void:
	_scale_clock()
	_blasts = []
	_blast_info = []
	_expired = {}
	_container = Node2D.new()
	add_child_autofree(_container)
	_container.child_entered_tree.connect(_on_container_child)


func after_each() -> void:
	_restore_clock()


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


## One physics step in game seconds: unchanged by `_scale_clock()`.
func _game_step() -> float:
	return 1.0 / float(_saved_ticks if _clock_scaled else Engine.physics_ticks_per_second)


func _on_container_child(node: Node) -> void:
	if node is ContactBlast:
		_blasts.append(node)
		_blast_info.append({
			"radius": ((node.get_child(0) as CollisionShape2D).shape as CircleShape2D).radius,
			"damage": (node as ContactBlast).damage,
			"layer": (node as ContactBlast).collision_layer,
		})


# ---------------------------------------------------------------------------------------------
# Fixture dropper
# ---------------------------------------------------------------------------------------------

func _seconds(s: float) -> void:
	await wait_physics_frames(roundi(s / _game_step()))


signal _deferred_flushed


## Flies `o` and its backstop for `s` game seconds by hand: the ticks `_seconds(s)` would wait for, in no wall time. Only for a
## row that asserts nothing the physics server decides (no trigger, no shot). The deferred emit resumes the row once a blast's
## own deferred attach has run.
func _fly(o: EnemyOrdnance, s: float) -> void:
	var lifetime := o.get_node("ProjectileLifetime") as ProjectileLifetime
	o.set_physics_process(false)
	lifetime.set_physics_process(false)
	var dt := _game_step()
	for i in roundi(s / dt):
		o._physics_process(dt)
		if _expired[o] == 0:  # `_mark_done()` stops the backstop's tick; a hand tick has to stop with it
			lifetime._physics_process(dt)
	_deferred_flushed.emit.call_deferred()
	await _deferred_flushed


## Config-derived exports and the launch, per kind - the dropper's whole job.
func _configure_and_launch(o: EnemyOrdnance, dir: Vector2, target: Vector2) -> void:
	match o.kind:
		EnemyOrdnance.Kind.GRAVITY_BOMB:
			o.trigger_radius = _cfg.trigger_radius
			o.arm_delay = _cfg.gravity_bomb_arm_delay
			o.warning_time = _cfg.gravity_bomb_fuse
			o.blast_radius = _cfg.gravity_blast_radius
			o.blast_damage = _cfg.gravity_blast_damage
			o.launch(dir, _cfg.gravity_bomb_speed, target)
		EnemyOrdnance.Kind.MINE:
			o.trigger_radius = _cfg.trigger_radius
			o.arm_delay = _cfg.mine_arm_delay
			o.warning_time = _cfg.mine_warning
			o.mine_life = _cfg.mine_life
			o.blast_radius = _cfg.mine_blast_radius
			o.blast_damage = _cfg.mine_blast_damage
			o.launch(dir, _cfg.mine_eject_speed, target)
		EnemyOrdnance.Kind.PURSUIT_BOMB:
			o.trigger_radius = _cfg.pursuit_trigger_radius
			o.steer_window = _cfg.pursuit_steer_window
			o.turn_rate = _cfg.pursuit_turn_rate
			o.steer_lead = _cfg.pursuit_lead
			o.final_speed = _cfg.pursuit_final_speed
			o.blast_radius = _cfg.pursuit_blast_radius
			o.blast_damage = _cfg.pursuit_blast_damage
			o.launch(dir, _cfg.pursuit_launch_speed, target)


## An unpooled drop: the dropper frees the ordnance on `expired`, the one-owner rule's other half.
func _drop(kind: EnemyOrdnance.Kind, at: Vector2, dir: Vector2, target: Vector2) -> EnemyOrdnance:
	var o: EnemyOrdnance = EnemyOrdnanceScenes.scene_for(kind).instantiate()
	_container.add_child(o)
	o.global_position = at
	_expired[o] = 0
	o.expired.connect(func() -> void: _expired[o] += 1)
	o.expired.connect(o.queue_free)
	_configure_and_launch(o, dir, target)
	return o


## A player stand-in: a CharacterBody2D in group `player` (so `TargetInfo.player()` finds it, with a
## velocity) carrying a layer-128 area like a real player HurtBox.
func _player(at: Vector2, velocity := Vector2.ZERO) -> CharacterBody2D:
	var p := CharacterBody2D.new()
	p.add_to_group(&"player")
	p.collision_layer = 0
	p.collision_mask = 0
	p.position = at
	p.velocity = velocity
	var hurt := Area2D.new()
	hurt.collision_layer = CollisionLayers.PLAYER_HURTBOX
	hurt.collision_mask = 0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 12.0
	shape.shape = circle
	hurt.add_child(shape)
	p.add_child(hurt)
	_container.add_child(p)
	return p


## A player projectile stand-in: a real `HitBox` on the bullet layer (64) or rocket layer (32).
func _shot(at: Vector2, layer := CollisionLayers.PLAYER_HITBOX, dmg := 50) -> HitBox:
	var hb := HitBox.new()
	hb.collision_layer = layer
	hb.collision_mask = 0
	hb.damage = dmg
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 6.0
	shape.shape = circle
	hb.add_child(shape)
	_container.add_child(hb)
	hb.global_position = at
	return hb


func _live_blasts() -> int:
	return _blasts.size()


# ---------------------------------------------------------------------------------------------
# Detonation: exactly one blast, with the configured radius and damage
# ---------------------------------------------------------------------------------------------

func _expected_blast(kind: EnemyOrdnance.Kind) -> Array:
	match kind:
		EnemyOrdnance.Kind.GRAVITY_BOMB:
			return [_cfg.gravity_blast_radius, _cfg.gravity_blast_damage]
		EnemyOrdnance.Kind.MINE:
			return [_cfg.mine_blast_radius, _cfg.mine_blast_damage]
		_:
			return [_cfg.pursuit_blast_radius, _cfg.pursuit_blast_damage]


func test_each_kind_blasts_exactly_once_with_its_configured_radius_and_damage() -> void:
	for kind in KINDS:
		_blasts = []
		_blast_info = []
		_player(Vector2(0, 20))
		var o := _drop(kind, Vector2.ZERO, Vector2.DOWN, Vector2(0, 20))
		await _seconds(2.5)
		assert_eq(_blasts.size(), 1, "kind %d: exactly one blast" % kind)
		if _blast_info.size() == 1:
			var info := _blast_info[0]
			assert_almost_eq(info["radius"] as float, _expected_blast(kind)[0] as float, 0.001, "kind %d radius" % kind)
			assert_eq(info["damage"], _expected_blast(kind)[1] as int, "kind %d damage" % kind)
			assert_eq(info["layer"], CollisionLayers.ENEMY_HITBOX, "the player's hurtbox sees it")
		assert_eq(_expired[o], 1, "kind %d: expired once" % kind)
		for n in get_tree().get_nodes_in_group(&"player"):
			n.remove_from_group(&"player")
			n.queue_free()
		await wait_physics_frames(1)


func test_a_blast_is_not_repeated_after_the_ordnance_is_gone() -> void:
	_player(Vector2(0, 20))
	_drop(EnemyOrdnance.Kind.MINE, Vector2.ZERO, Vector2.DOWN, Vector2.ZERO)
	await _seconds(2.5)
	assert_eq(_blasts.size(), 1)
	await _seconds(1.0)
	assert_eq(_blasts.size(), 1, "nothing detonates a second time")


func test_the_gravity_bomb_warns_for_its_fuse_before_it_blasts() -> void:
	_player(Vector2(0, 30))
	var o := _drop(EnemyOrdnance.Kind.GRAVITY_BOMB, Vector2.ZERO, Vector2.DOWN, Vector2(0, 600))
	# Armed at gravity_bomb_arm_delay; the player is already inside, so the warning starts then.
	await _seconds(_cfg.gravity_bomb_arm_delay + _cfg.gravity_bomb_fuse * 0.6)
	assert_true(o.is_warning(), "mid-fuse the bomb is blinking its warning")
	assert_eq(_blasts.size(), 0, "no blast before the fuse runs out")
	await _seconds(_cfg.gravity_bomb_fuse * 0.4 + 0.3)
	assert_eq(_blasts.size(), 1)


func test_a_gravity_bomb_with_nobody_near_detonates_at_the_end_of_its_drop() -> void:
	var drop := 100.0
	var o := _drop(EnemyOrdnance.Kind.GRAVITY_BOMB, Vector2.ZERO, Vector2.DOWN, Vector2(0, drop))
	var travel_time: float = (drop + o.max_travel_margin) / _cfg.gravity_bomb_speed
	await _fly(o, travel_time * 0.8)
	assert_eq(_blasts.size(), 0, "still falling")
	await _fly(o, travel_time * 0.4)
	assert_eq(_blasts.size(), 1, "it detonates when it has travelled to its aim point plus the margin")
	assert_eq(_expired[o], 1)


func test_a_player_outside_the_trigger_radius_never_sets_a_mine_off() -> void:
	_player(Vector2(0, 400))
	_drop(EnemyOrdnance.Kind.MINE, Vector2.ZERO, Vector2.DOWN, Vector2.ZERO)
	await _seconds(2.0)
	assert_eq(_blasts.size(), 0)


## Review round 2 B1(b): arming counts from release, and the trigger is a poll of the overlaps, so a
## player who is already inside the radius when the mine arms still sets it off.
func test_a_player_already_inside_when_the_mine_arms_still_sets_it_off() -> void:
	_player(Vector2(0, 30))
	var o := _drop(EnemyOrdnance.Kind.MINE, Vector2.ZERO, Vector2.DOWN, Vector2.ZERO)
	await _seconds(_cfg.mine_arm_delay * 0.6)
	assert_false(o.is_armed(), "not armed before its delay")
	assert_false(o.is_warning())
	await _seconds(_cfg.mine_arm_delay * 0.4 + 0.2)
	assert_true(o.is_armed())
	assert_true(o.is_warning(), "armed with a player inside: the warning starts")
	assert_eq(_blasts.size(), 0)
	await _seconds(_cfg.mine_warning + 0.3)
	assert_eq(_blasts.size(), 1)


func test_a_player_entering_after_the_mine_is_armed_sets_it_off() -> void:
	var p := _player(Vector2(0, 500))
	_drop(EnemyOrdnance.Kind.MINE, Vector2.ZERO, Vector2.DOWN, Vector2.ZERO)
	await _seconds(_cfg.mine_arm_delay + 0.3)
	assert_eq(_blasts.size(), 0)
	p.position = Vector2(0, 20)
	await _seconds(_cfg.mine_warning + 0.4)
	assert_eq(_blasts.size(), 1)


# ---------------------------------------------------------------------------------------------
# Defuse: any player hit pops it, no blast
# ---------------------------------------------------------------------------------------------

func test_a_player_bullet_defuses_every_kind_with_no_blast() -> void:
	for kind in KINDS:
		_blasts = []
		_blast_info = []
		_player(Vector2(0, 20))
		var at := Vector2(300.0 + 400.0 * kind, 0.0)
		var o := _drop(kind, at, Vector2.DOWN, at + Vector2(0, 300))
		# The player is inside the trigger radius only for the mine and the pursuit bomb at the
		# start; the shot lands on whichever kind it is, within its first 0.2 s.
		await wait_physics_frames(3)
		var shot := _shot(o.global_position)
		await _seconds(2.5)
		shot.queue_free()
		assert_eq(_blasts.size(), 0, "kind %d: a shot ordnance never blasts" % kind)
		assert_eq(_expired[o], 1, "kind %d: expired exactly once" % kind)
		assert_false(is_instance_valid(o) and not o.is_queued_for_deletion(), "kind %d freed" % kind)
		for n in get_tree().get_nodes_in_group(&"player"):
			n.remove_from_group(&"player")
			n.queue_free()
		await wait_physics_frames(1)


func test_a_rocket_defuses_too() -> void:
	var o := _drop(EnemyOrdnance.Kind.MINE, Vector2.ZERO, Vector2.DOWN, Vector2.ZERO)
	await wait_physics_frames(3)
	_shot(o.global_position, CollisionLayers.PLAYER_ROCKETS, 100)
	await _seconds(1.0)
	assert_eq(_blasts.size(), 0)
	assert_eq(_expired[o], 1)


func test_a_shot_after_the_warning_started_still_defuses() -> void:
	_player(Vector2(0, 30))
	var o := _drop(EnemyOrdnance.Kind.MINE, Vector2.ZERO, Vector2.DOWN, Vector2.ZERO)
	await _seconds(_cfg.mine_arm_delay + _cfg.mine_warning * 0.5)
	assert_true(o.is_warning())
	_shot(o.global_position)
	await _seconds(1.0)
	assert_eq(_blasts.size(), 0, "defusing wins even mid-warning")
	assert_eq(_expired[o], 1)


# ---------------------------------------------------------------------------------------------
# Mine: stays put, fizzles
# ---------------------------------------------------------------------------------------------

func test_a_mine_is_stationary_after_its_ejection() -> void:
	var o := _drop(EnemyOrdnance.Kind.MINE, Vector2.ZERO, Vector2.DOWN, Vector2.ZERO)
	await _fly(o, o.eject_time + 0.1)
	var rest := o.global_position
	assert_gt(rest.y, 1.0, "it was ejected along its launch direction")
	await _fly(o, 2.0)
	assert_lt(o.global_position.distance_to(rest), 1.0, "drift under 1 px over 2 s")


func test_a_mine_fizzles_at_the_end_of_its_life_with_no_blast() -> void:
	var o := _drop(EnemyOrdnance.Kind.MINE, Vector2.ZERO, Vector2.DOWN, Vector2.ZERO)
	o.mine_life = 1.0
	await _fly(o, o.mine_life * 0.8)
	assert_eq(_expired[o], 0, "still live")
	await _fly(o, 0.2 + o.fizzle_time + 0.2)
	assert_eq(_expired[o], 1, "fizzled and expired once")
	assert_eq(_blasts.size(), 0, "a fizzle is not a blast")


# ---------------------------------------------------------------------------------------------
# Gravity bomb keeps its heading
# ---------------------------------------------------------------------------------------------

func test_a_gravity_bomb_keeps_its_launch_direction_and_speed() -> void:
	var dir := Vector2(1, 2).normalized()
	var o := _drop(EnemyOrdnance.Kind.GRAVITY_BOMB, Vector2.ZERO, dir, Vector2(500, 1000))
	_player(Vector2(-900, 0))
	await _fly(o, 1.0)
	assert_almost_eq(o.heading().dot(dir), 1.0, 0.0001)
	var expected: Vector2 = dir * _cfg.gravity_bomb_speed * 1.0
	assert_lt(o.global_position.distance_to(expected), _cfg.gravity_bomb_speed * 0.1,
			"about one second of flight at gravity_bomb_speed")


# ---------------------------------------------------------------------------------------------
# Pursuit bomb: steers for a window, then freezes
# ---------------------------------------------------------------------------------------------

func test_a_pursuit_bomb_hits_a_player_who_holds_still() -> void:
	_player(Vector2(0, 500))
	var o := _drop(EnemyOrdnance.Kind.PURSUIT_BOMB, Vector2.ZERO, Vector2.DOWN, Vector2(0, 500))
	await _seconds(5.0)
	assert_eq(_blasts.size(), 1)
	assert_eq(_expired[o], 1)


func test_a_pursuit_bomb_turns_no_faster_than_its_rate_then_freezes_its_heading() -> void:
	var p := _player(Vector2(0, 500))
	var o := _drop(EnemyOrdnance.Kind.PURSUIT_BOMB, Vector2.ZERO, Vector2.RIGHT, Vector2(0, 500))
	var dt := _game_step()
	var prev := o.heading()
	var worst_step := 0.0
	var window_frames := roundi(_cfg.pursuit_steer_window / dt)
	o.set_physics_process(false)
	for i in window_frames:
		o._physics_process(dt)
		worst_step = maxf(worst_step, absf(prev.angle_to(o.heading())))
		prev = o.heading()
	assert_lte(worst_step, _cfg.pursuit_turn_rate * dt + 0.001, "never turns faster than pursuit_turn_rate")
	assert_gt(absf(Vector2.RIGHT.angle_to(o.heading())), 0.5, "it did steer toward the player below it")
	await _fly(o, 3 * dt)
	var frozen := o.heading()
	# Now the target moves somewhere else entirely: the heading must not follow.
	p.position = Vector2(-600, 100)
	p.velocity = Vector2(-300, 0)
	await _fly(o, 0.8)
	assert_almost_eq(o.heading().dot(frozen), 1.0, 0.0001, "heading frozen after the steer window")


func test_a_player_who_turns_at_full_rate_after_the_window_escapes_a_pursuit_bomb() -> void:
	var p := _player(Vector2(0, 500))
	var o := _drop(EnemyOrdnance.Kind.PURSUIT_BOMB, Vector2.ZERO, Vector2.DOWN, Vector2(0, 500))
	var closest := INF
	var dt := _game_step()
	var window_frames := roundi((_cfg.pursuit_steer_window + 0.1) / dt)
	await wait_physics_frames(window_frames)
	# Heading is frozen: step sideways at a sustained 300 px/s.
	p.velocity = Vector2(300, 0)
	for i in roundi(4.0 / dt):
		await get_tree().physics_frame
		p.position += p.velocity * dt
		if is_instance_valid(o) and not o.is_queued_for_deletion():
			closest = minf(closest, o.global_position.distance_to(p.position))
	assert_gt(closest, _cfg.pursuit_trigger_radius, "closest approach stays outside the trigger radius")
	assert_eq(_blasts.size(), 0, "no blast on the escaped bomb")


# ---------------------------------------------------------------------------------------------
# Lifetime backstop, reset, pool, structure
# ---------------------------------------------------------------------------------------------

func test_the_lifetime_backstop_expires_ordnance_without_a_blast() -> void:
	var o := _drop(EnemyOrdnance.Kind.GRAVITY_BOMB, Vector2.ZERO, Vector2.DOWN, Vector2(0, 5000))
	(o.get_node("ProjectileLifetime") as ProjectileLifetime).max_time = 0.5
	await _fly(o, 0.9)
	assert_eq(_expired[o], 1, "the backstop expired it exactly once")
	assert_eq(_blasts.size(), 0, "a timed-out bomb does not blast")


func test_reset_restores_the_authored_exports_and_health() -> void:
	for kind in KINDS:
		var o: EnemyOrdnance = EnemyOrdnanceScenes.scene_for(kind).instantiate()
		_container.add_child(o)
		var damage := o.blast_damage
		var radius := o.blast_radius
		var warning := o.warning_time
		var trigger := o.trigger_radius
		o.blast_damage = 999
		o.blast_radius = 999.0
		o.warning_time = 99.0
		o.trigger_radius = 999.0
		(o.get_node("Health") as Health).set_health(0)
		o.reset()
		assert_eq(o.blast_damage, damage, "kind %d damage" % kind)
		assert_eq(o.blast_radius, radius, "kind %d radius" % kind)
		assert_eq(o.warning_time, warning, "kind %d warning" % kind)
		assert_eq(o.trigger_radius, trigger, "kind %d trigger" % kind)
		assert_eq((o.get_node("Health") as Health).current_health, 1, "kind %d health" % kind)
		o.queue_free()


func test_a_pooled_ordnance_is_reusable_after_a_defuse_and_blasts_once_on_its_next_life() -> void:
	var ship := Node2D.new()
	_container.add_child(ship)
	var pool := BulletPool.new()
	pool.bullet_scene = EnemyOrdnanceScenes.MINE
	pool.pool_size = 1
	pool.persist_after_owner_death = true
	ship.add_child(pool)
	var o := pool.acquire(Vector2(100, 100)) as EnemyOrdnance
	assert_not_null(o)
	_configure_and_launch(o, Vector2.DOWN, Vector2.ZERO)
	await wait_physics_frames(3)
	var shot := _shot(o.global_position)
	await _seconds(0.5)
	shot.queue_free()
	assert_eq(_blasts.size(), 0)
	await wait_physics_frames(2)
	var again := pool.acquire(Vector2(100, 100)) as EnemyOrdnance
	assert_eq(again, o, "the single-slot pool recycled the defused ordnance")
	_configure_and_launch(again, Vector2.DOWN, Vector2.ZERO)
	_player(Vector2(100, 120))
	await _seconds(_cfg.mine_arm_delay + _cfg.mine_warning + 0.5)
	assert_eq(_blasts.size(), 1, "its second life detonates exactly once")


func test_a_pooled_ordnance_outlives_its_ship_and_still_detonates() -> void:
	var ship := Node2D.new()
	_container.add_child(ship)
	var pool := BulletPool.new()
	pool.bullet_scene = EnemyOrdnanceScenes.MINE
	pool.pool_size = 2
	pool.persist_after_owner_death = true
	ship.add_child(pool)
	var o := pool.acquire(Vector2(100, 100)) as EnemyOrdnance
	_configure_and_launch(o, Vector2.DOWN, Vector2.ZERO)
	ship.queue_free()
	await wait_physics_frames(3)
	assert_true(is_instance_valid(o) and not o.is_queued_for_deletion(), "the mine outlives its ship")
	var p := _player(o.global_position + Vector2(0, 10))
	await _seconds(_cfg.mine_arm_delay + _cfg.mine_warning + 0.5)
	assert_eq(_blasts.size(), 1, "and still goes off")
	assert_not_null(p)


func test_ordnance_is_not_an_enemy() -> void:
	for kind in KINDS:
		var o: EnemyOrdnance = EnemyOrdnanceScenes.scene_for(kind).instantiate()
		_container.add_child(o)
		assert_false(o.is_in_group(&"enemies"), "kind %d is not in enemies" % kind)
		assert_false((o as Object) is BaseEnemy)
		o.queue_free()


func test_scene_structure_and_authored_lifetimes() -> void:
	var expected: Dictionary = {
		EnemyOrdnance.Kind.GRAVITY_BOMB: [16.0, 1800.0],
		EnemyOrdnance.Kind.MINE: [10.0, 0.0],
		EnemyOrdnance.Kind.PURSUIT_BOMB: [10.0, 2400.0],
	}
	for kind in KINDS:
		var o: EnemyOrdnance = EnemyOrdnanceScenes.scene_for(kind).instantiate()
		_container.add_child(o)
		assert_eq(o.kind, kind)
		var hurt := o.get_node("HurtBox") as HurtBox
		assert_eq(hurt.collision_layer, CollisionLayers.ENEMY_HURTBOX, "HurtBox layer 512")
		assert_eq(hurt.collision_mask, CollisionLayers.PLAYER_HITBOX | CollisionLayers.PLAYER_ROCKETS,
				"HurtBox mask 96")
		assert_true(hurt.accepted_damage_types.is_empty(), "accepts every damage type")
		assert_eq((o.get_node("Health") as Health).max_health, 1)
		var prox := o.get_node("ProximityArea") as Area2D
		assert_eq(prox.collision_layer, 0)
		assert_eq(prox.collision_mask, CollisionLayers.PLAYER_HURTBOX)
		var lt := o.get_node("ProjectileLifetime") as ProjectileLifetime
		assert_eq(lt.max_time, (expected[kind] as Array)[0] as float, "kind %d max_time" % kind)
		assert_eq(lt.max_distance, (expected[kind] as Array)[1] as float, "kind %d max_distance" % kind)
		o.queue_free()


func test_the_proximity_radius_is_per_instance() -> void:
	var a: EnemyOrdnance = EnemyOrdnanceScenes.scene_for(EnemyOrdnance.Kind.MINE).instantiate()
	var b: EnemyOrdnance = EnemyOrdnanceScenes.scene_for(EnemyOrdnance.Kind.MINE).instantiate()
	_container.add_child(a)
	_container.add_child(b)
	a.trigger_radius = 30.0
	a.launch(Vector2.DOWN, 100.0, Vector2.ZERO)
	var ra := ((a.get_node("ProximityArea/CollisionShape2D") as CollisionShape2D).shape as CircleShape2D).radius
	var rb := ((b.get_node("ProximityArea/CollisionShape2D") as CollisionShape2D).shape as CircleShape2D).radius
	assert_almost_eq(ra, 30.0, 0.001)
	assert_ne(rb, 30.0, "a sibling instance does not share the shape")
	a.queue_free()
	b.queue_free()


# ---------------------------------------------------------------------------------------------
# Sizing, source sweeps
# ---------------------------------------------------------------------------------------------

func test_pool_size_for_mines_uses_the_run_cadence_and_life() -> void:
	var n := EnemyOrdnanceScenes.pool_size_for(EnemyOrdnance.Kind.MINE, _cfg)
	assert_eq(n, _cfg.max_mines_per_run * int(ceil(_cfg.mine_life / _cfg.min_run_period)))


func test_pool_size_for_bombs_is_four() -> void:
	assert_eq(EnemyOrdnanceScenes.pool_size_for(EnemyOrdnance.Kind.GRAVITY_BOMB, _cfg), 4)
	assert_eq(EnemyOrdnanceScenes.pool_size_for(EnemyOrdnance.Kind.PURSUIT_BOMB, _cfg), 4)


func test_scene_for_maps_each_kind_to_its_constant() -> void:
	assert_eq(EnemyOrdnanceScenes.scene_for(EnemyOrdnance.Kind.GRAVITY_BOMB), EnemyOrdnanceScenes.GRAVITY_BOMB)
	assert_eq(EnemyOrdnanceScenes.scene_for(EnemyOrdnance.Kind.MINE), EnemyOrdnanceScenes.MINE)
	assert_eq(EnemyOrdnanceScenes.scene_for(EnemyOrdnance.Kind.PURSUIT_BOMB), EnemyOrdnanceScenes.PURSUIT_BOMB)


const _ORDNANCE_DIR := "res://assault/scenes/projectiles/enemy_ordnance/"


## Own accumulated clock only: no Timer node and no create_timer anywhere in the ordnance family
## (a timer outlives a freed test tree and leaks - tests/README.md).
func test_the_ordnance_uses_no_timer_node_and_no_create_timer() -> void:
	var files := ["enemy_ordnance.gd", "gravity_bomb.tscn", "mine.tscn", "pursuit_bomb.tscn"]
	for f in files:
		var text := FileAccess.get_file_as_string(_ORDNANCE_DIR + f)
		assert_ne(text, "", f + " readable")
		assert_false(text.contains("create_timer"), f + " has no create_timer")
		assert_false(text.contains("Timer"), f + " mentions no Timer")


# ---------------------------------------------------------------------------------------------
# Phase 6, t17 (plan §2.15): a gravity bomb's burst leaves a short-lived slowing field
# ---------------------------------------------------------------------------------------------

const GRAVITY_FIELD_SCENE: PackedScene = preload("res://assault/scenes/hazards/gravity_field/gravity_field.tscn")
const OPEN_SPACE_SHIP: PackedScene = preload("res://open_space/scenes/entities/player/player_ship.tscn")
const ASSAULT_FIGHTER: PackedScene = preload("res://assault/scenes/player/player_fighter.tscn")

var _hazard_box: Node2D = null


## The level's hazard container: group `hazard_container`, where runtime hazards are spawned.
func _make_hazard_container() -> Node2D:
	_hazard_box = Node2D.new()
	_hazard_box.add_to_group(Hazards.CONTAINER_GROUP)
	add_child_autofree(_hazard_box)
	return _hazard_box


func _fields_in(box: Node) -> Array[GravityField]:
	var out: Array[GravityField] = []
	for c in box.get_children():
		if c is GravityField:
			out.append(c)
	return out


## Drops a bomb of [param kind] and waits until it has expired; returns where it did.
func _burst(kind: EnemyOrdnance.Kind, at: Vector2) -> Vector2:
	var o := _drop(kind, at, Vector2.DOWN, at + Vector2(0, 100))
	var where := [at]
	o.expired.connect(func() -> void: where[0] = o.global_position)
	var guard := 0
	while _expired[o] == 0 and guard < 600:
		await wait_physics_frames(1)
		guard += 1
	await wait_physics_frames(2)  # the field is attached by a deferred call
	return where[0]


func test_a_gravity_bomb_leaves_one_field_at_the_blast_point() -> void:
	var box := _make_hazard_container()
	var where := await _burst(EnemyOrdnance.Kind.GRAVITY_BOMB, Vector2(200, 50))
	var fields := _fields_in(box)
	assert_eq(fields.size(), 1, "exactly one field")
	assert_eq(_blasts.size(), 1, "and the blast it always had")
	if fields.size() == 1:
		assert_eq(fields[0].global_position, where, "at the detonation point")
		assert_eq(fields[0].kind, &"gravity_field")
		assert_eq(fields[0].radius, 150.0)
		assert_eq(fields[0].movement_penalty, 0.4)
		assert_eq(fields[0].duration, 3.5)
		assert_eq(fields[0].avoid_weight, 0.6)
		assert_eq(fields[0].pull_force, 0.0, "no pull")
		assert_eq(fields[0].stress_damage, 0, "no damage")
		assert_true(Hazards.container(get_tree()) == box and fields[0].get_parent() == box, "in the hazard container")


func test_the_field_frees_at_3_5_seconds() -> void:
	var box := _make_hazard_container()
	await _burst(EnemyOrdnance.Kind.GRAVITY_BOMB, Vector2(200, 50))
	var fields := _fields_in(box)
	assert_eq(fields.size(), 1)
	if fields.size() != 1:
		return
	var f := fields[0]
	f.set_physics_process(false)  # hand-ticked from here
	assert_eq(Hazards.count(), 1, "registered while alive")
	for _i in 34:
		f._physics_process(0.1)
	assert_false(f.is_queued_for_deletion(), "alive at 3.4 s")
	assert_gt(f.fade_alpha(), 0.0, "still faintly visible")
	for _i in 2:
		f._physics_process(0.1)
	assert_true(f.is_queued_for_deletion(), "freed by 3.6 s")
	assert_eq(f.fade_alpha(), 0.0)


func test_the_sprite_fades_over_the_last_half_second_only() -> void:
	var f: GravityField = GRAVITY_FIELD_SCENE.instantiate()
	add_child_autofree(f)
	f.set_physics_process(false)
	for _i in 29:
		f._physics_process(0.1)  # 2.9 s
	assert_eq(f.fade_alpha(), 1.0, "opaque until 3.0 s")
	assert_eq((f.get_node("Sprite") as Sprite2D).modulate.a, 1.0)
	for _i in 3:
		f._physics_process(0.1)  # 3.2 s
	assert_almost_eq(f.fade_alpha(), 0.6, 0.001)
	assert_almost_eq((f.get_node("Sprite") as Sprite2D).modulate.a, 0.6, 0.001)


func test_mines_and_pursuit_bombs_leave_no_field() -> void:
	var box := _make_hazard_container()
	_player(Vector2(0, 20))
	for kind in [EnemyOrdnance.Kind.MINE, EnemyOrdnance.Kind.PURSUIT_BOMB]:
		_blasts = []
		await _burst(kind, Vector2.ZERO)
		assert_eq(_blasts.size(), 1, "kind %d did blast" % kind)
		assert_eq(_fields_in(box).size(), 0, "kind %d leaves no field" % kind)
		assert_eq(Hazards.count(), 0)
		for n in get_tree().get_nodes_in_group(&"player"):
			n.remove_from_group(&"player")
			n.queue_free()
		await wait_physics_frames(1)
		_player(Vector2(0, 20))


func test_a_shot_down_gravity_bomb_leaves_no_field() -> void:
	var box := _make_hazard_container()
	var o := _drop(EnemyOrdnance.Kind.GRAVITY_BOMB, Vector2.ZERO, Vector2.DOWN, Vector2(0, 100))
	_shot(Vector2.ZERO)
	await wait_physics_frames(3)
	assert_eq(_expired[o], 1, "defused")
	await wait_physics_frames(2)
	assert_eq(_fields_in(box).size(), 0, "a defuse is not a burst")


func test_without_a_hazard_container_no_field_is_made_and_the_blast_is_unchanged() -> void:
	assert_null(Hazards.container(get_tree()), "sanity: no container")
	var orphans_before := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	await _burst(EnemyOrdnance.Kind.GRAVITY_BOMB, Vector2(200, 50))
	assert_eq(_blasts.size(), 1, "the blast is as before")
	assert_eq(Hazards.count(), 0, "no field")
	for c in _container.get_children():
		assert_false(c is GravityField, "nothing field-shaped anywhere")
	assert_eq(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), orphans_before, "and nothing orphaned")


func test_two_overlapping_fields_slow_by_0_4_not_0_64() -> void:
	var box := _make_hazard_container()
	var a: GravityField = GRAVITY_FIELD_SCENE.instantiate()
	var b: GravityField = GRAVITY_FIELD_SCENE.instantiate()
	box.add_child(a)
	box.add_child(b)
	a.global_position = Vector2(0, 0)
	b.global_position = Vector2(80, 0)
	assert_almost_eq(Hazards.penalty_at(Vector2(0, 0)), 0.4, 0.0001, "one field")
	assert_almost_eq(Hazards.penalty_at(Vector2(40, 0)), 0.4, 0.0001, "in both: still 0.4, strongest only")
	assert_ne(Hazards.penalty_at(Vector2(40, 0)), 1.0 - 0.6 * 0.6, "not stacked multiplicatively")
	assert_eq(Hazards.penalty_at(Vector2(1000, 0)), 0.0, "none outside")


## The player feels 0.4 in both modes: the Open Space ship and the Assault fighter both read it through
## `hazard_speed_factor()` (plan §2.3), here for a field made by a real burst.
func test_the_player_is_slowed_by_0_4_in_a_burst_field() -> void:
	var box := _make_hazard_container()
	var where := await _burst(EnemyOrdnance.Kind.GRAVITY_BOMB, Vector2(200, 50))
	assert_eq(_fields_in(box).size(), 1)
	var ship := OPEN_SPACE_SHIP.instantiate() as OpenSpacePlayerShip
	var fighter := ASSAULT_FIGHTER.instantiate() as AssaultPlayer
	for p in [ship, fighter]:
		add_child_autofree(p)
		p.set_physics_process(false)
		p.global_position = where + Vector2(50, 0)
		assert_almost_eq(p.hazard_speed_factor(), 0.6, 0.0001, "%s: slowed by 0.4" % p.name)
		p.global_position = where + Vector2(400, 0)
		assert_eq(p.hazard_speed_factor(), 1.0, "%s: free outside the radius" % p.name)


# ---------------------------------------------------------------------------------------------
# Energy torpedo (Phase 12 t4, docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.4): a PURSUIT_BOMB scene whose Health is in damage units
# ---------------------------------------------------------------------------------------------

const BULLET_SCENE: PackedScene = preload("res://assault/scenes/projectiles/bullets/bullet.tscn")
const MODES_DIR := "res://assault/scenes/player/weapons/modes/"
## Weapon mode file -> hits to defuse a 120-damage-unit torpedo (Ph12 owner choice 9); the damage itself is read from the file.
const TORPEDO_HITS := {"default.tres": 3, "sniper_shot.tres": 3, "spread.tres": 5, "gatling.tres": 9}


func _torpedo(at: Vector2, dir: Vector2, target: Vector2, speed := -1.0) -> EnemyOrdnance:
	var o: EnemyOrdnance = EnemyOrdnanceScenes.ENERGY_TORPEDO.instantiate()
	_container.add_child(o)
	o.global_position = at
	_expired[o] = 0
	o.expired.connect(func() -> void: _expired[o] += 1)
	o.expired.connect(o.queue_free)
	var launch_speed := speed if speed >= 0.0 else float(TurretMountScenes.export_of(TurretMount.Variant.TORPEDO_TUBE, &"launch_speed", 160.0))
	o.launch(dir, launch_speed, target)
	return o


func _mode_damage(file: String) -> int:
	return int((load(MODES_DIR + file) as Resource).get("damage"))


func test_the_energy_torpedo_scene_is_a_pursuit_bomb_with_its_authored_numbers() -> void:
	var o: EnemyOrdnance = EnemyOrdnanceScenes.ENERGY_TORPEDO.instantiate()
	_container.add_child(o)
	assert_eq(o.kind, EnemyOrdnance.Kind.PURSUIT_BOMB)
	assert_eq((o.get_node("Health") as Health).max_health, 120, "Health is in damage units (Ph12 owner choice 9)")
	assert_eq((o.get_node("Health") as Health).current_health, 120)
	assert_eq(o.steer_window, 3.0)
	assert_eq(o.blast_radius, 72.0)
	assert_eq(o.blast_damage, 25)
	assert_eq(o.trigger_radius, 70.0)
	var lt := o.get_node("ProjectileLifetime") as ProjectileLifetime
	assert_eq(lt.max_time, 10.0)
	assert_eq(lt.max_distance, 2400.0)
	assert_ne(EnemyOrdnanceScenes.ENERGY_TORPEDO, EnemyOrdnanceScenes.PURSUIT_BOMB)
	assert_eq(EnemyOrdnanceScenes.scene_for(EnemyOrdnance.Kind.PURSUIT_BOMB), EnemyOrdnanceScenes.PURSUIT_BOMB, "scene_for() does not know the torpedo")
	o.queue_free()


func test_two_real_standard_shots_leave_a_torpedo_live_and_the_third_defuses_it_with_no_blast() -> void:
	var dmg := _mode_damage("default.tres")
	var o := _torpedo(Vector2.ZERO, Vector2.DOWN, Vector2(0, 3000), 0.0)
	var health := o.get_node("Health") as Health
	for shot in 3:
		var b: Bullet = BULLET_SCENE.instantiate()
		b.damage = dmg
		b.expired.connect(b.queue_free)
		_container.add_child(b)
		b.global_position = o.global_position + Vector2(0, 80)
		await _seconds(0.3)
		if shot < 2:
			assert_eq(health.current_health, 120 - dmg * (shot + 1), "shot %d took its damage" % shot)
			assert_eq(_expired[o], 0, "shot %d: not defused" % shot)
	assert_eq(_expired[o], 1, "the third real shot defuses it")
	assert_eq(_blasts.size(), 0, "a shot torpedo never blasts")


func test_hits_read_from_each_weapon_mode_defuse_after_exactly_ceil_health_over_damage_hits(file: String = use_parameters(TORPEDO_HITS.keys())) -> void:
	var dmg := _mode_damage(file)
	var o := _torpedo(Vector2.ZERO, Vector2.DOWN, Vector2(0, 3000), 0.0)
	var health := o.get_node("Health") as Health
	var hits := ceili(float(health.max_health) / float(dmg))
	assert_eq(hits, int(TORPEDO_HITS[file]), "%s: %d damage is %d hits" % [file, dmg, TORPEDO_HITS[file]])
	var hurt := o.get_node("HurtBox") as HurtBox
	for i in hits - 1:
		hurt.received_damage.emit(dmg)
	assert_eq(_expired[o], 0, "%s: one hit short leaves it live" % file)
	assert_gt(health.current_health, 0, "%s: one hit short leaves health" % file)
	hurt.received_damage.emit(dmg)
	assert_eq(_expired[o], 1, "%s: the last hit defuses it" % file)
	assert_eq(_blasts.size(), 0)


func test_a_torpedo_steers_for_its_window_then_flies_straight() -> void:
	var p := _player(Vector2(0, 3000))
	var o := _torpedo(Vector2.ZERO, Vector2.RIGHT, Vector2(0, 3000))
	var dt := _game_step()
	var prev := o.heading()
	var worst_step := 0.0
	o.set_physics_process(false)
	for i in roundi(o.steer_window / dt):
		o._physics_process(dt)
		worst_step = maxf(worst_step, absf(prev.angle_to(o.heading())))
		prev = o.heading()
	assert_lte(worst_step, o.turn_rate * dt + 0.001, "never turns faster than turn_rate")
	assert_gt(absf(Vector2.RIGHT.angle_to(o.heading())), 0.5, "it steered toward the player")
	await _fly(o, 3 * dt)
	var frozen := o.heading()
	p.position = Vector2(-3000, 100)
	p.velocity = Vector2(-300, 0)
	await _fly(o, 0.8)
	assert_almost_eq(o.heading().dot(frozen), 1.0, 0.0001, "frozen after the window")


func test_a_torpedo_blasts_once_with_the_scenes_radius_and_damage() -> void:
	_player(Vector2(0, 20))
	var o := _torpedo(Vector2.ZERO, Vector2.DOWN, Vector2(0, 20))
	await _seconds(2.5)
	assert_eq(_blasts.size(), 1)
	assert_eq(_expired[o], 1)
	assert_eq(_blast_info[0]["radius"], 72.0)
	assert_eq(_blast_info[0]["damage"], 25)


# ---------------------------------------------------------------------------------------------
# Jammer fields (Phase 19 §2.4): a pursuit bomb is a seeker, so it flies straight inside a lit one
# ---------------------------------------------------------------------------------------------

## A torpedo launched east at a player far to the south, ticked by hand so no frame passes (both take the same path every run).
func _hand_torpedo() -> EnemyOrdnance:
	var o := _torpedo(Vector2.ZERO, Vector2.RIGHT, Vector2(0, 3000))
	o.set_physics_process(false)
	return o


## Ticks `o` `n` times; returns how far its heading turned, in radians.
func _turned(o: EnemyOrdnance, n: int) -> float:
	var total := 0.0
	for i in n:
		var before := o.heading()
		o._physics_process(_game_step())
		total += absf(before.angle_to(o.heading()))
	return total


func test_a_torpedo_crossing_a_lit_jammer_holds_its_heading_inside_and_turns_again_outside() -> void:
	_player(Vector2(0, 3000))
	var o := _hand_torpedo()
	assert_gt(_turned(o, 30), 0.1, "precondition: it steers before the field")
	var field: HazardField = JAMMER.lit(_container, o.global_position, 60.0)
	var held := o.heading()
	var inside := 0
	while Hazards.jammer_at(o.global_position) != null and inside < 60:
		var at := o.global_position
		o._physics_process(_game_step())
		inside += 1
		assert_eq(o.heading(), held, "inside tick %d: the heading is held" % inside)
		assert_almost_eq(o.global_position.distance_to(at), 160.0 * _game_step(), 0.001, "and so is the launch speed")
	assert_between(inside, 15, 40, "it flew the field's 60 px radius")
	assert_gt(_turned(o, 30), 0.1, "outside again, inside its window: it steers")
	field.free()

	# The window keeps running inside a field: one that covers the whole of it leaves the bomb on its launch heading for good.
	var covered := _hand_torpedo()
	field = JAMMER.lit(_container, Vector2.ZERO, 2000.0)
	assert_eq(_turned(covered, ceili(covered.steer_window / _game_step()) + 1), 0.0, "no steering in the field")
	field.free()
	assert_eq(_turned(covered, 30), 0.0, "the window is over: leaving the field gives it no more")


func test_a_suppressed_jammer_changes_nothing_for_a_torpedo() -> void:
	_player(Vector2(0, 3000))
	var control := _hand_torpedo()
	_turned(control, 90)
	var field: HazardField = JAMMER.lit(_container, Vector2.ZERO, 2000.0)
	field.suppress(10.0)
	var o := _hand_torpedo()
	_turned(o, 90)
	assert_eq(o.heading(), control.heading(), "the same heading, bit for bit")
	assert_eq(o.global_position, control.global_position, "on the same path")
	field.free()

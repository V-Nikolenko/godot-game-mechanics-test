## The Salvage / Emergency Cache Drone (docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.13 and §4.10; task t10). Intent tests.
##
## Pins the scene (one r 22 circle shared by body and hurtbox, no `ContactHitBox`, one scene-authored `ContactProfile` in
## mode NONE), the config, the four phases and their clocks (the `perceive_radius` boundary, the 18 s / 2 s escape, the
## interrupt burst and the 6 s reset, the quiet 60 s warp-out), the deferred seeded payout, and that the Support Ship
## never wards it. Hand-stepped with a fixed delta (`set_physics_process(false)`), never a `Timer`.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const SALVAGE_SCENE: PackedScene = preload("res://assault/scenes/enemies/salvage_drone/salvage_drone.tscn")
const SHIPPED: SalvageDroneConfig = preload("res://assault/scenes/enemies/salvage_drone/salvage_drone_config.tres")  # read only
const SUPPORT_SCENE: PackedScene = preload("res://assault/scenes/enemies/support_ship/support_ship.tscn")

const DT := 1.0 / 60.0
const SPEED_SLACK := 0.01

## Plan §2.13's table, field by field.
const CONFIG_VALUES := {
	&"max_health": 120, &"collision_damage": 0, &"score_value": 0,
	&"counts_toward_wave_clear": false, &"counts_as_escape": false, &"threat_cost": 0,
	&"idle_speed": 60.0, &"idle_radius": 80.0, &"perceive_radius": 700.0,
	&"flee_speed": 370.0, &"burst_speed": 520.0, &"burst_seconds": 1.5, &"roam_radius": 1500.0,
	&"escape_after": 18.0, &"escape_telegraph": 2.0, &"interrupt_reset": 6.0,
	&"idle_life": 60.0, &"idle_warp_distance": 1200.0, &"payout_min": 1, &"payout_max": 2,
}

const PAYOUT_PATHS := [
	"res://global/pickups/scenes/health_tank_pickup.tscn",
	"res://global/pickups/scenes/armor_tank_pickup.tscn",
	"res://global/pickups/scenes/temporary_shield_up_pickup.tscn",
	"res://global/pickups/scenes/temporary_damage_up_pickup.tscn",
	"res://global/pickups/scenes/temporary_health_up_pickup.tscn",
]


func _harness(mode: String):
	var harness = HARNESS.open_space() if mode == "open_space" else HARNESS.assault()
	add_child_autofree(harness.root)
	return harness


func _spawn(harness, pos: Vector2, rewards: Node = null, seed_value: int = 11) -> SalvageDrone:
	var drone := SALVAGE_SCENE.instantiate() as SalvageDrone
	(drone.get_node("Brain") as SalvageDroneBrain).rng_seed = seed_value
	drone.reward_parent = rewards
	drone.global_position = pos
	harness.root.add_child(drone)
	drone.set_physics_process(false)  # hand-ticked
	drone.set_process(false)
	return drone


func _brain(drone: SalvageDrone) -> SalvageDroneBrain:
	return drone.get_node("Brain") as SalvageDroneBrain


func _tick(drone: BaseEnemy, delta: float = DT) -> void:
	var before := drone.global_position
	drone._physics_process(delta)
	drone.global_position = before + drone.velocity * delta


## Ticks until `phase` is entered; returns the seconds ticked (-1.0 if it never was within `max_seconds`).
func _run_until(drone: SalvageDrone, phase: int, max_seconds: float) -> float:
	var brain := _brain(drone)
	var ticks := 0
	while brain.phase != phase and ticks <= int(max_seconds / DT):
		_tick(drone)
		ticks += 1
	return ticks * DT if brain.phase == phase else -1.0


## A drone already fleeing (player 300 px away), the flee entered on this tick.
func _fleeing(harness, rewards: Node = null) -> SalvageDrone:
	harness.player.global_position = Vector2(300.0, 0.0)
	var drone := _spawn(harness, Vector2.ZERO, rewards)
	_tick(drone)
	assert_eq(_brain(drone).phase, SalvageDroneBrain.Phase.FLEE)
	return drone


# ── Scene, config, rosters ──────────────────────────────────────────────────────────────────────

func test_one_r22_circle_is_shared_by_body_and_hurtbox_and_nothing_hurts_on_touch() -> void:
	var harness = _harness("open_space")
	var drone := _spawn(harness, Vector2.ZERO)
	var body := drone.get_node("CollisionShape2D") as CollisionShape2D
	var hurt := drone.get_node("HurtBox/CollisionShape2D") as CollisionShape2D
	assert_true(body.shape is CircleShape2D)
	assert_eq((body.shape as CircleShape2D).radius, 22.0)
	assert_eq(hurt.shape, body.shape, "hurtbox shares the body shape")
	assert_null(drone.get_node_or_null("ContactHitBox"), "no ContactHitBox")
	assert_null(drone.contact_hit_box)
	var profiles := drone.get_children().filter(func(c: Node) -> bool: return c is ContactProfile)
	assert_eq(profiles.size(), 1, "exactly one ContactProfile")
	assert_eq(drone.contact_profile.mode, ContactProfile.Mode.NONE)
	assert_not_null(drone.get_node_or_null("StateLight") as StateLight)
	assert_not_null(drone.get_node_or_null("EnemyMover") as EnemyMover)
	assert_true(drone.is_in_group("enemies"), "player weapons target it")
	# Art (t12): its own 48 x 48 cargo-drone sprite at scale 1, not the shared combat-drone texture.
	var sprite := drone.get_node("Sprite2D") as Sprite2D
	assert_eq(sprite.texture.get_size(), Vector2(48.0, 48.0))
	assert_eq(sprite.scale, Vector2.ONE)
	assert_eq(sprite.texture.resource_path, "res://assault/assets/sprites/enemies/salvage_drone/salvage_drone.png")


func test_every_config_field_of_plan_2_13_is_authored() -> void:
	for field: StringName in CONFIG_VALUES:
		assert_eq(SHIPPED.get(field), CONFIG_VALUES[field], "%s" % field)
	assert_eq(Array(SHIPPED.payout_scenes), PAYOUT_PATHS, "payout_scenes")
	assert_lt(SHIPPED.flee_speed, 420.0, "below the player's cruise, so a chase closes")
	assert_eq(SHIPPED.idle_radius + SHIPPED.perceive_radius, 780.0, "placement reach")


func test_the_live_drone_carries_its_config_and_counts_for_nothing() -> void:
	var harness = _harness("open_space")
	var drone := _spawn(harness, Vector2.ZERO)
	assert_eq(drone.health.max_health, 120)
	assert_eq(drone.health.current_health, 120)
	assert_false(drone.counts_toward_wave_clear)
	assert_false(drone.counts_as_escape)
	assert_eq(drone.score_value, 0)
	assert_ne(drone.config, SHIPPED, "a private copy of the shipped config")


func test_the_support_ship_never_wards_it() -> void:
	var harness = _harness("open_space")
	var drone := _spawn(harness, Vector2(300.0, 0.0))
	var support := SUPPORT_SCENE.instantiate() as SupportShip
	(support.get_node("Brain") as SupportShipBrain).start_engaged = true
	harness.root.add_child(support)
	support.set_physics_process(false)
	assert_false((support.get_node("Brain") as SupportShipBrain).is_candidate(drone), "not a ward candidate")


# ── IDLE ────────────────────────────────────────────────────────────────────────────────────────

func test_it_idles_on_its_ring_at_no_more_than_idle_speed() -> void:
	var harness = _harness("open_space")
	harness.player.global_position = Vector2(5000.0, 0.0)
	var spawn := Vector2(100.0, 50.0)
	var drone := _spawn(harness, spawn)
	var farthest := 0.0
	var fastest := 0.0
	for i in 900:
		_tick(drone)
		farthest = maxf(farthest, drone.global_position.distance_to(spawn))
		fastest = maxf(fastest, drone.velocity.length())
	assert_eq(_brain(drone).phase, SalvageDroneBrain.Phase.IDLE)
	assert_lte(farthest, SHIPPED.idle_radius + 4.0, "stays within idle_radius of its spawn")
	assert_gt(farthest, SHIPPED.idle_radius * 0.5, "it does drift")
	assert_lte(fastest, SHIPPED.idle_speed + SPEED_SLACK, "never faster than idle_speed")


func test_the_perceive_radius_boundary_699_flees_701_stays_idle(mode: String = use_parameters(["open_space", "assault"])) -> void:
	var harness = _harness(mode)
	harness.player.global_position = Vector2(699.0, 0.0)
	var near := _spawn(harness, Vector2.ZERO)
	_tick(near)
	assert_eq(_brain(near).phase, SalvageDroneBrain.Phase.FLEE, "%s: 699 px" % mode)
	harness.player.global_position = Vector2(701.0, 0.0)
	var far := _spawn(harness, Vector2.ZERO)
	_tick(far)
	assert_eq(_brain(far).phase, SalvageDroneBrain.Phase.IDLE, "%s: 701 px" % mode)


func test_a_hit_in_idle_starts_the_flee() -> void:
	var harness = _harness("open_space")
	harness.player.global_position = Vector2(5000.0, 0.0)
	var drone := _spawn(harness, Vector2.ZERO)
	_tick(drone)
	assert_eq(_brain(drone).phase, SalvageDroneBrain.Phase.IDLE)
	drone.health.decrease(10)
	assert_eq(_brain(drone).phase, SalvageDroneBrain.Phase.FLEE)
	assert_true(is_instance_valid(drone) and not drone.is_queued_for_deletion(), "it survived")


func test_never_noticed_for_60_s_and_beyond_1200_px_it_warps_out_quietly() -> void:
	var harness = _harness("open_space")
	var rewards := Node2D.new()
	harness.root.add_child(rewards)
	harness.player.global_position = Vector2(3000.0, 0.0)
	var drone := _spawn(harness, Vector2.ZERO, rewards)
	for i in 3590:  # 59.83 s
		_tick(drone)
	assert_false(drone.is_queued_for_deletion(), "still here just short of 60 s")
	for i in 20:
		_tick(drone)
	assert_true(drone.is_queued_for_deletion(), "gone after 60 s")
	assert_eq(_brain(drone).phase, SalvageDroneBrain.Phase.GONE)
	assert_false(drone.was_killed)
	await get_tree().process_frame
	assert_eq(rewards.get_child_count(), 0, "no payout for a warp-out")


func test_the_idle_warp_waits_while_the_player_is_within_1200_px() -> void:
	var harness = _harness("open_space")
	harness.player.global_position = Vector2(1100.0, 0.0)
	var drone := _spawn(harness, Vector2.ZERO)
	_tick(drone)
	_brain(drone).idle_left = 0.0
	for i in 60:
		_tick(drone)
	assert_false(drone.is_queued_for_deletion(), "inside 1200 px it stays")
	harness.player.global_position = Vector2(1300.0, 0.0)
	_tick(drone)
	assert_true(drone.is_queued_for_deletion(), "beyond 1200 px it goes")


# ── FLEE ────────────────────────────────────────────────────────────────────────────────────────

func test_flee_opens_the_distance_at_no_more_than_flee_speed() -> void:
	var harness = _harness("open_space")
	var drone := _fleeing(harness)
	var start := drone.global_position.distance_to(harness.player.global_position)
	var fastest := 0.0
	for i in 120:
		_tick(drone)
		fastest = maxf(fastest, drone.velocity.length())
	assert_gt(drone.global_position.distance_to(harness.player.global_position), start + 200.0, "it ran")
	assert_lte(fastest, SHIPPED.flee_speed + SPEED_SLACK, "never faster than flee_speed")
	assert_gt(fastest, SHIPPED.flee_speed * 0.9, "and it does reach it")


func test_flee_turns_back_toward_its_spawn_beyond_roam_radius() -> void:
	var harness = _harness("open_space")
	var drone := _spawn(harness, Vector2.ZERO)
	_brain(drone).home = Vector2.ZERO
	drone.global_position = Vector2(1000.0, 0.0)
	harness.player.global_position = Vector2(900.0, 0.0)  # home side of it: fleeing runs outward
	_tick(drone)
	_tick(drone)
	assert_gt(drone.velocity.x, 0.0, "inside roam_radius it flees away from the player")
	drone.global_position = Vector2(1600.0, 0.0)
	drone.velocity = Vector2.ZERO
	harness.player.global_position = Vector2(1500.0, 0.0)
	_tick(drone)
	_tick(drone)
	assert_lt(drone.velocity.x, 0.0, "beyond roam_radius it heads home, though that is toward the player")


# ── ESCAPE ──────────────────────────────────────────────────────────────────────────────────────

func test_escape_after_18_s_of_flee_and_gone_2_s_later() -> void:
	var harness = _harness("open_space")
	var rewards := Node2D.new()
	harness.root.add_child(rewards)
	var drone := _fleeing(harness, rewards)
	var light := drone.get_node("StateLight") as StateLight
	assert_eq(light.get_state(), StateLight.State.OFF)
	var to_escape := _run_until(drone, SalvageDroneBrain.Phase.ESCAPE, 20.0)
	assert_almost_eq(to_escape, SHIPPED.escape_after, DT * 1.5, "18 s of FLEE")
	assert_eq(light.get_state(), StateLight.State.CHARGING, "the telegraph")
	assert_false(drone.is_queued_for_deletion(), "not gone yet")
	var to_gone := _run_until(drone, SalvageDroneBrain.Phase.GONE, 3.0)
	assert_almost_eq(to_gone, SHIPPED.escape_telegraph, DT * 1.5, "2 s of telegraph")
	assert_true(drone.is_queued_for_deletion(), "freed")
	assert_false(drone.was_killed)
	await get_tree().process_frame
	assert_eq(rewards.get_child_count(), 0, "no pickups")


func test_a_hit_during_the_telegraph_cancels_it_with_a_burst_and_the_next_comes_6_s_later() -> void:
	var harness = _harness("open_space")
	var drone := _fleeing(harness)
	_run_until(drone, SalvageDroneBrain.Phase.ESCAPE, 20.0)
	for i in 30:
		_tick(drone)  # half a second into the telegraph
	drone.health.decrease(5)
	# Repose the chase so the burst is measured on a straight run: at its home, at rest, the player close behind.
	drone.global_position = _brain(drone).home
	drone.velocity = Vector2.ZERO
	harness.player.global_position = _brain(drone).home + Vector2(-100.0, 0.0)
	var brain := _brain(drone)
	assert_eq(brain.phase, SalvageDroneBrain.Phase.FLEE, "cancelled")
	assert_eq((drone.get_node("StateLight") as StateLight).get_state(), StateLight.State.OFF)
	assert_false(drone.is_queued_for_deletion())
	var fastest_burst := 0.0
	for i in int(SHIPPED.burst_seconds / DT) - 1:
		_tick(drone)
		fastest_burst = maxf(fastest_burst, drone.velocity.length())
	assert_gt(fastest_burst, SHIPPED.flee_speed + 20.0, "it bursts faster than flee_speed")
	assert_lte(fastest_burst, SHIPPED.burst_speed + SPEED_SLACK, "but not past burst_speed")
	var after_burst := 0.0
	for i in 90:
		_tick(drone)
		if i >= 15:  # the ship brakes from 520 at 1200 px/s² first
			after_burst = maxf(after_burst, drone.velocity.length())
	assert_lte(after_burst, SHIPPED.flee_speed + SPEED_SLACK, "the burst is over after burst_seconds")
	# The 6 s countdown started on the hit; `_run_until` continues after the ticks above.
	var elapsed := (int(SHIPPED.burst_seconds / DT) - 1 + 90) * DT
	var rest := _run_until(drone, SalvageDroneBrain.Phase.ESCAPE, 8.0)
	assert_almost_eq(elapsed + rest, SHIPPED.interrupt_reset, DT * 1.5, "the next telegraph 6 s after the hit")


# ── Kill ────────────────────────────────────────────────────────────────────────────────────────

func test_a_kill_pays_one_or_two_seeded_pickups_into_reward_parent_the_next_frame() -> void:
	var harness = _harness("open_space")
	var rewards := Node2D.new()
	harness.root.add_child(rewards)
	harness.player.global_position = Vector2(5000.0, 0.0)
	var drone := _spawn(harness, Vector2(40.0, 60.0), rewards, 3)
	_tick(drone)
	var death_at := drone.global_position
	drone.health.decrease(drone.health.max_health)
	assert_true(drone.was_killed)
	assert_eq(rewards.get_child_count(), 0, "deferred: nothing inside the damage signal")
	await get_tree().process_frame
	var count := rewards.get_child_count()
	assert_between(count, 1, 2)
	for pickup in rewards.get_children():
		assert_true(pickup is PickupBase)
		assert_true(PAYOUT_PATHS.has((pickup as Node).scene_file_path), "from payout_scenes: %s" % (pickup as Node).scene_file_path)
		assert_eq((pickup as PickupBase).persistent_id, &"", "never recorded by PickupState")
		assert_eq((pickup as Node2D).global_position, death_at, "at the death position")


func test_the_payout_is_reproducible_per_seed_and_covers_both_counts() -> void:
	var seen: Dictionary = {}
	for seed_value in [1, 2, 3, 4, 5, 6, 7, 8]:
		var run: Array = []
		for attempt in 2:
			var harness = _harness("open_space")
			var rewards := Node2D.new()
			harness.root.add_child(rewards)
			harness.player.global_position = Vector2(5000.0, 0.0)
			var drone := _spawn(harness, Vector2.ZERO, rewards, seed_value)
			_tick(drone)
			drone.health.decrease(drone.health.max_health)
			await get_tree().process_frame
			run.append(rewards.get_children().map(func(n: Node) -> String: return n.scene_file_path))
			harness.root.queue_free()
		assert_eq(run[0], run[1], "seed %d reproduces its payout" % seed_value)
		seen[run[0].size()] = true
	assert_true(seen.has(1) and seen.has(2), "both 1 and 2 pickups occur across seeds: %s" % [seen.keys()])


func test_with_no_reward_parent_the_pickups_land_in_the_drones_parent() -> void:
	var harness = _harness("open_space")
	harness.player.global_position = Vector2(5000.0, 0.0)
	var drone := _spawn(harness, Vector2.ZERO)
	_tick(drone)
	drone.health.decrease(drone.health.max_health)
	await get_tree().process_frame
	var pickups: Array = harness.root.get_children().filter(func(n: Node) -> bool: return n is PickupBase)
	assert_between(pickups.size(), 1, 2)


## Two lethal hits in one frame (Phase 20 t6): one death, one payout drawn and delivered.
func test_two_lethal_hits_in_one_frame_pay_out_once(mode: String = use_parameters(["open_space", "assault"])) -> void:
	var harness = _harness(mode)
	var rewards := Node2D.new()
	harness.root.add_child(rewards)
	harness.player.global_position = Vector2(5000.0, 0.0)
	var drone := _spawn(harness, Vector2.ZERO, rewards, 3)
	_tick(drone)
	var rng := RandomNumberGenerator.new()
	rng.state = _brain(drone).rng.state
	var count := rng.randi_range(SHIPPED.payout_min, SHIPPED.payout_max)
	var deaths := [0]
	drone.died.connect(func() -> void: deaths[0] += 1)
	drone.health.decrease(drone.health.max_health)
	drone.health.decrease(drone.health.max_health)
	await get_tree().process_frame
	assert_eq(deaths[0], 1, "%s: one death" % mode)
	assert_eq(rewards.get_child_count(), count, "%s: one payout" % mode)


# ── Assault (a dual-mode row only: the director never places it there) ──────────────────────────

func test_assault_the_brain_runs_never_hurts_and_warps_out_on_its_timers() -> void:
	var harness = _harness("assault")
	harness.player.global_position = Vector2(640.0, 500.0)
	var drone := _spawn(harness, Vector2(640.0, 300.0))
	assert_null(drone.contact_hit_box)
	assert_eq(drone.contact_profile.mode, ContactProfile.Mode.NONE)
	_tick(drone)
	assert_eq(_brain(drone).phase, SalvageDroneBrain.Phase.FLEE)
	assert_gt(_run_until(drone, SalvageDroneBrain.Phase.ESCAPE, 20.0), 0.0)
	assert_gt(_run_until(drone, SalvageDroneBrain.Phase.GONE, 3.0), 0.0)
	assert_true(drone.is_queued_for_deletion())
	assert_false(drone.was_killed)

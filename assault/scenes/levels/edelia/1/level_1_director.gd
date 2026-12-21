## Level1Director — wires four LevelSections for Level 1 and handles level completion.
##
## Section 1 (Deep Space)      — 30 s timed section, fighters/drones, no asteroids.
## Section 2 (Asteroid Belt)   — 30 s timed section, asteroid gauntlet, no enemies.
## Section 3 (Planet Approach) — 110 s cinematic, light enemy harassment.
## Section 4 (Cloud Descent)   — ENEMIES_CLEARED boss-area section with ally escort + Heavy Gunship waves.
##
## Also boots scoring: starts the ScoreTracker, schedules per-section bonus
## drones + skill challenges, and runs the post-mission debrief screen.
##
## Drone lines (`b.drone()`) carry no `.move()`: the Swarm Drone arrives at its `.at()` / `.delay()`
## and then fights as a squad inside the Assault corridor, leaving by the nearest edge when its
## `EngagementBudget` expires. A formation is one squad; loose drone lines in one wave share
## `.squad(&"w<n>")` (n = the wave's index in its section) when there are 2–7 of them. The wave
## comments below still name each group's legacy path, as a description of where it enters.
## Pinned by tests/integration/test_level1_drone_spawns.gd and test_level1_drone_exit.gd.
##
## Sniper, ram and bomber lines (`b.sniper()` / `b.sniper_enemy()`, `b.ram()`, `b.bomber()`) carry no `.move()`,
## `.free_after()` or `shoot_*()` either (Phase 4 t21: Deep Space and Planet Approach; t22: Cloud Descent): each
## arrives at its `.at()` / `.delay()`, runs its own AI and leaves when its config's `engage_seconds` budget is spent.
## Pinned, with their density gate, by tests/integration/test_level1_specialist_spawns.gd; Cloud Descent's are also
## gated per entry against its ENEMIES_CLEARED timeout by test_engagement_deadline.gd and replayed by
## test_level1_specialist_exit.gd. No Bomber may go into an ENEMIES_CLEARED section (its mines outlive it).
##
## The Mine Layer lines (`b.mine_layer()`, Phase 7 t15: Deep Space 16.0 s from the left, Planet Approach 47.0 s from the right) follow the
## same rule: AI spawns inside existing waves, pinned as `EXPECTED_PH7` and counted as specialists in the same density gate. No Mine Layer
## may go into an ENEMIES_CLEARED section (its mines outlive it); test_engagement_deadline.gd gates that.
##
## The Phase 8 lines (t19: `b.turret_group(WaveBuilder.TURRET_GROUP_ASSAULT_PAIR)` in Deep Space's 3.0 s wave, `b.twin_laser_pair()` in its
## 29.0 s wave, `b.laser_tender()` in Planet Approach's 2.0 s wave) follow it too: inside existing waves, no rail, pinned as `EXPECTED_PH8`
## and every member / drone / tender counted in the same density gate. The group is world-anchored, so its members sit at world x 718 / 768 /
## 818, clear of every laser column lit while they drift and of the LaserWallWave lit at level start over x 0–672
## (`test_ph8_static_members_clear_every_lit_column`); none of the three may go into an
## ENEMIES_CLEARED section (persistent fire, a held wall); test_engagement_deadline.gd gates that and test_level1_ph8_attacks.gd replays
## each attack inside its budget.
##
## The Phase 9 lines (t14: `b.hacker_frigate()` in Planet Approach's 42.0 s wave, `b.jammer()` (local) in its 62.0 s wave) follow it too:
## inside existing waves, no rail, pinned as `EXPECTED_PH9` and counted in the same density gate. Their lives never overlap (the Hacker is
## gone at 58.3 s, the jammer arrives at 62.0 s: a jammed player cannot launch, so a hijack would have nothing to take), both end before
## the section's 98.0 s peak, and the world-anchored jammer drifts at x 480, clear of every column lit while it lives
## (`test_ph8_static_members_clear_every_lit_column`). No jammer, Hacker, Disruptor or EMP zone may go into an ENEMIES_CLEARED section,
## and no sector jammer, EMP zone, placed EMP mine or EMP-laying Minefield into any Assault level (test_engagement_deadline.gd);
## test_level1_ph9_attacks.gd replays the Hacker's pulse and the jammer's lock.
##
## The four Heavy Gunship lines (Phase 10: `b.heavy_gunship()`, Deep Space 3.5 s at `.at(160, -500)`, Cloud Descent 50.0 s and the 62.0 s pair)
## carry no `.move()` since t11: a rail suspends the brain, so the Cloud Descent three used to drift down without firing. Each keeps its
## distance, turns a battery side-on, fires and leaves by itself when its `engage_seconds` budget is spent; its rear missiles close with the
## budget. Pinned and counted (never more alive at once than the legacy gunships) by tests/integration/test_level1_heavy_spawns.gd, which
## also replays the Deep Space heavy with the real LaserWallWave and columns lit (only it meets lasers: every Cloud Descent column set is
## dark before 50 s) and every heavy's first battery shot inside its budget; the Cloud Descent three are gated against the 10 s
## ENEMIES_CLEARED net, exit and last rocket, by test_engagement_deadline.gd. The Deep Space offset keeps the heavy out of the wall's strip
## at spawn (at (0, -500) it spawned 32 px into it).
##
## The Carrier line (Phase 10 t12: `b.carrier().at(55, -260)` in Planet Approach's 65.0 s wave, option A of epic plan §2.13) carries no rail:
## it crosses straight down at its constant speed, world-anchored at x 750 and swaying at most 30 px, so its parts sweep x 620–880 and it is
## gone by 85.61 s at worst. That puts it between the 55.0 s column set (dark at 63.4 s) and the 98.0 s one, and the 78.0 s set it shares
## (x 150 / 550 / 950) stays 70 px outside its sweep. Its four swarm drones count in the drone gate (`test_level1_drone_spawns.gd`). Pinned,
## lane-checked and replayed with the real lasers lit by tests/integration/test_level1_heavy_spawns.gd; never in an ENEMIES_CLEARED section
## (test_engagement_deadline.gd).
extends Node

const _MISSION_NUMBER: int = 1
const _MISSION_CONFIG_PATH := "res://open_space/scenes/mission_data/planets/edelia/edelia_01_assault_mission_break_enemy_blockade_resource.tres"
const _DEBRIEF_SCENE: PackedScene = preload("res://assault/scenes/gui/level_debrief.tscn")
const _LASER_SCENE: PackedScene = preload("res://assault/scenes/hazards/laser_ray/laser_ray.tscn")
## A laser column's warning line and its lethal span (s): `_spawn_laser_columns()`'s defaults, read by the lit slice replay
## (`tests/helpers/level1_slice_replay.gd`) so its timeline is the level's own.
const COLUMN_WARN_SECONDS := 3.0
const COLUMN_ACTIVE_SECONDS := 4.0
@export var director: LevelDirector
@export var wave_manager: WaveManager
@export var score_tracker: ScoreTracker

# Section-relative timers (StringName → Array[Dictionary] of pending events).
# Each event: { "time": float, "callable": Callable }.
var _section_schedules: Dictionary = {}
var _current_section_name: StringName = &""
var _section_elapsed: float = 0.0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS

	# ── HUD ──────────────────────────────────────────────────────────────────
	var existing: Node = get_tree().root.get_node_or_null("HUD")
	if existing:
		existing.queue_free()
	get_tree().root.call_deferred("add_child",
		(preload("res://assault/scenes/gui/hud.tscn") as PackedScene).instantiate())

	# ── Build sections ────────────────────────────────────────────────────────
	for section: LevelSection in _build_sections():
		director.add_section(section)

	# Per-section bonus drone + skill challenge schedules (section-relative time).
	# Wave manager handles enemy spawns from wave lists; everything else
	# (bonus drones, skill challenges, laser columns) is scheduled here so it stays decoupled.
	_section_schedules = _build_schedules()

	director.section_started.connect(_on_section_started)
	director.level_complete.connect(_on_level_complete)

	if score_tracker:
		score_tracker.start_tracking()
	director.start()


## Level 1's laser-column schedule as data: `{ section_name: [ { "time": float, "columns": Array[int] }, … ] }` —
## section-relative seconds and world-x columns (the camera keeps x pinned, so a column is a fixed screen column).
## `_build_schedules()` binds `_spawn_laser_columns` to exactly these rows, so a test or a measurement reads the
## schedule without instantiating a director (Phase 8 t17).
static func laser_column_schedule() -> Dictionary:
	return {
		&"deep_space": [
			{"time":  6.0, "columns": [128, 640, 1152]},
			{"time": 14.0, "columns": [384, 896]},
			{"time": 22.0, "columns": [256, 640, 1024]},
		],
		&"planet_approach": [
			{"time": 10.0, "columns": [200, 600, 1000]},
			{"time": 25.0, "columns": [400, 800]},
			{"time": 38.0, "columns": [128, 384, 640, 896, 1152]},
			{"time": 55.0, "columns": [300, 700, 1100]},
			{"time": 78.0, "columns": [150, 550, 950]},
			{"time": 98.0, "columns": [450, 850]},
		],
		&"cloud_descent": [
			{"time":  8.0, "columns": [256, 768]},
			{"time": 18.0, "columns": [128, 512, 896]},
			{"time": 34.0, "columns": [384, 768, 1152]},
		],
	}


## The per-section event lists `_physics_process` drains: bonus drones and skill challenges, then one
## `_spawn_laser_columns` event per row of `laser_column_schedule()`. Pure (touches no tree), so a director built
## off-tree can be asked for it.
func _build_schedules() -> Dictionary:
	var out: Dictionary = {
		&"deep_space": [
			{"time": 10.0, "callable": _trigger_skill_challenge_asteroid_corridor},
			{"time": 15.0, "callable": _spawn_bonus_drone_left_to_right},
		],
		&"planet_approach": [
			{"time": 40.0, "callable": _spawn_bonus_drone_right_to_left},
			{"time": 70.0, "callable": _trigger_skill_challenge_bullet_weave},
			{"time": 90.0, "callable": _spawn_bonus_drone_left_to_right},
		],
		&"cloud_descent": [
			{"time": 25.0, "callable": _spawn_bonus_drone_right_to_left},
		],
	}
	var columns: Dictionary = laser_column_schedule()
	for section_name: StringName in columns:
		for row: Dictionary in columns[section_name]:
			(out[section_name] as Array).append(
				{"time": row["time"], "callable": _spawn_laser_columns.bind(row["columns"])})
	return out


## Level time runs on physics ticks (Phase 15 t5, epic plan §2.6), like the `WaveManager`'s, so a column lights on the same
## tick against the waves at any frame rate. The director is `PROCESS_MODE_ALWAYS` (kept for whatever needs it), so it skips
## a paused tree itself: without that a pause would shift every column against the paused `WaveManager`.
func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	if _current_section_name == &"":
		return
	var pending: Array = _section_schedules.get(_current_section_name, [])
	if pending.is_empty():
		return
	_section_elapsed += delta
	# Iterate in place; pop entries whose time has elapsed.
	var i: int = 0
	while i < pending.size():
		var event: Dictionary = pending[i]
		if float(event["time"]) - _section_elapsed <= 1e-6:  # the level clock's rule (x <= 1e-6), like the WaveManager's
			(event["callable"] as Callable).call()
			pending.remove_at(i)
		else:
			i += 1


func _on_section_started(_index: int, section_name: StringName) -> void:
	_current_section_name = section_name
	_section_elapsed = 0.0


# ── Bonus drone spawners (section-side, independent of waves) ─────────────────

func _spawn_bonus_drone_left_to_right() -> void:
	_spawn_bonus_drone(Vector2(-680, 60), PI / 2)

func _spawn_bonus_drone_right_to_left() -> void:
	_spawn_bonus_drone(Vector2(680, 60), -PI / 2)

## The Bonus Drone's pace and life (Phase 15 t10): 560 design units/s (1120 px/s), freed exactly 4.0 s after it appears.
const _BONUS_DRONE_SPEED := 560.0 * ArenaCamera.WORLD_SCALE
const _BONUS_DRONE_LIFE := 4.0

func _spawn_bonus_drone(camera_offset: Vector2, angle: float) -> void:
	if not wave_manager:
		return
	# Spawn directly into the enemy container, bypassing the wave registry (the wave clock stays undisturbed; wave index -1 = part
	# of no wave-clear bonus). `spawn_now()` still emits enemy_spawned, so ScoreTracker hooks the medal's score signal.
	if not wave_manager.enemy_container:
		return
	if not AssaultFrame.has_camera(get_tree()):
		return
	wave_manager.spawn_now({
		"ship": {"scene": preload("res://assault/scenes/enemies/bonus_drone/bonus_drone.tscn")},
		"route": _bonus_drone_route(camera_offset, angle),
		"overrun": false,
	}, -1)
	_trace("[Level1Director] Spawned BonusDrone at offset (%.0f, %.0f)" % [camera_offset.x, camera_offset.y])


## A two-point route from `camera_offset` (world px from the camera centre, as today's spawn) along `angle` (from straight down),
## long enough that `total_time` is exactly `_BONUS_DRONE_LIFE`. The follower's `overrun` is off for it (it is freed at the end).
func _bonus_drone_route(camera_offset: Vector2, angle: float) -> EnemyRoute:
	var p0 := Vector2(640.0, 360.0) + camera_offset
	var r := EnemyRoute.new()
	var c := Curve2D.new()
	c.add_point(p0)
	c.add_point(p0 + Vector2(sin(angle), cos(angle)) * _BONUS_DRONE_SPEED * _BONUS_DRONE_LIFE)
	r.curve = c
	r.speed = _BONUS_DRONE_SPEED
	r.face = EnemyRoute.RouteFace.TRAVEL
	return r


# ── Laser hazard columns (section-side, telegraphed) ─────────────────────────

## Lights a vertical laser at each given screen-x column. The ArenaCamera keeps
## global_position pinned at (640, 360), so fixed world coordinates map straight
## to screen columns. Origin y = -380 (top of the play area) makes each beam
## extend down through the full screen height. Each beam telegraphs for `warn`
## seconds (small red line) before charging up, then auto-dissolves after `active`. Every phase runs on the ray's physics
## clock, and a column hits only the player (owner choice 10, Phase 15 t5): a route ship cannot dodge, so level lasers are
## the player's hazard alone.
func _spawn_laser_columns(columns: Array, warn: float = COLUMN_WARN_SECONDS, active: float = COLUMN_ACTIVE_SECONDS) -> void:
	var level: Node = get_parent()
	if level == null:
		return
	for col in columns:
		var laser := _LASER_SCENE.instantiate() as LaserRay
		laser.auto_start      = false
		laser.warn_duration   = warn
		laser.active_duration = active
		laser.registers_hazard = true
		laser.physics_clock    = true
		laser.hit_mask_override = CollisionLayers.PLAYER_HURTBOX
		level.add_child(laser)
		laser.global_position = Vector2(float(col), -380.0)
		laser.start()
	_trace("[Level1Director] Laser columns lit: %s" % str(columns))


# ── Skill challenges ──────────────────────────────────────────────────────────

func _trigger_skill_challenge_asteroid_corridor() -> void:
	var res := SkillChallengeResource.new()
	res.challenge_name = "ASTEROID CORRIDOR"
	res.duration = 4.0
	res.clean_bonus = 500
	res.partial_bonus = 150
	_launch_skill_challenge(res)

func _trigger_skill_challenge_bullet_weave() -> void:
	var res := SkillChallengeResource.new()
	res.challenge_name = "BULLET WEAVE"
	res.duration = 5.0
	res.clean_bonus = 700
	res.partial_bonus = 200
	_launch_skill_challenge(res)

func _launch_skill_challenge(res: SkillChallengeResource) -> void:
	# SkillChallengeRunner.new() already attaches the script via class_name.
	var runner := SkillChallengeRunner.new()
	runner.challenge = res
	get_parent().add_child(runner)


# ── Section builders ──────────────────────────────────────────────────────────

## The section sequence, in order. Split out of _ready() so it can be asserted without booting
## the level: every _build_* body touches only LevelSection.new(), preload and WaveBuilder (a
## RefCounted), so this is safe to call on a bare instance that never entered the tree.
func _build_sections() -> Array[LevelSection]:
	var out: Array[LevelSection] = []
	out.assign([
		_build_section_1(),
		_build_section_asteroid(),
		_build_station_assault(),
		_build_section_2(),
		_build_section_3(),
	])
	return out


## Section 3 (Station Assault; the section keeps its internal name) — the Space Fortress boss (Phase 11 t10, replacing the legacy station). ENEMIES_CLEARED, so the level
## cannot continue to the planet approach until the fortress is destroyed.
##
## Three details are load-bearing and must not be "tidied":
##
##  - No .delay(). waves_complete fires as soon as the last wave TRIGGERS. Since Phase 15 t5 the
##    ENEMIES_CLEARED wait also waits for WaveManager.pending_count() == 0, so a delay no longer lets
##    the director advance past an empty container, but the boss must still be there from the start.
##  - No .move(). WaveManager attaches an EnemyPathMover only for a real MovementResource
##    (wave_manager.gd:194); without one the station is stationary and nothing but death removes
##    it. An exit mode would free the boss mid-fight.
##  - 240 s timeout (Ph11 owner choice 5). Genre floor for a boss timer (G-Darius); a safety net a competent player never touches, not a balance knob. The fortress's tail (death_duration + its persistent rocket's max_time) stays inside it: test_engagement_deadline.gd.
##  - No laser column is scheduled in this section (laser_column_schedule()); none may be added while the fortress lives.
##
## Placement: at() is in 640x360 design units, scaled by ArenaCamera.WORLD_SCALE (2.0) against a
## camera pinned at the level origin. at(0, -230) -> world (640, -100): the fortress is world_anchored_x and
## descends to its Assault hold (y about 180) under its own brain.
func _build_station_assault() -> LevelSection:
	var s := LevelSection.new()
	s.section_name            = &"station_assault"
	s.background_phase        = preload("res://assault/scenes/levels/edelia/1/phases/phase_station_assault.tres")
	s.transition_in_duration  = 2.0
	s.end_condition           = LevelSection.EndCondition.ENEMIES_CLEARED
	s.duration                = 0.0
	s.enemies_cleared_timeout = 240.0

	var b := WaveBuilder.new()
	var raw_waves: Array = [
		b.wave(0.0, [ b.space_fortress().at(0, -230) ]),
	]
	s.waves.assign(raw_waves)
	return s


func _build_section_1() -> LevelSection:
	var s := LevelSection.new()
	s.section_name        = &"deep_space"
	s.background_phase    = preload("res://assault/scenes/levels/edelia/1/phases/phase_deep_space.tres")
	s.transition_in_duration = 0.0
	s.end_condition       = LevelSection.EndCondition.DURATION
	s.duration            = 30.0

	var b := WaveBuilder.new()
	var L: ArcMovement.ArcDirection = WaveBuilder.LEFT
	var R: ArcMovement.ArcDirection = WaveBuilder.RIGHT

	var raw_waves: Array = [
		# 0.0 s — Gatling Interceptor pair (squad w0g): converge on the player in pressure windows
		b.wave(0.0, [
			b.gatling_interceptor().at(-200, -420).squad(&"w0g"),
			b.gatling_interceptor().at( 200, -420).delay(0.4).squad(&"w0g"),
		]),

		# 0.5 s — sniper pair drops in from high above the top corners and starts its relocate-and-shoot loop
		b.wave(0.5, [
			b.sniper_enemy().at(-120, -500),
			b.sniper_enemy().at( 120, -500).delay(0.5),
		]),

		# 1.0 s — opening drone pair, fast straight angles into the field
		b.wave(1.0, [
			b.drone().at(-260, -400).squad(&"w2"),
			b.drone().at( 260, -400).delay(0.2).squad(&"w2"),
		]),

		# 1.5 s — razor drone pair for testing; self-managed AI, no .move() needed
		b.wave(1.5, [
			b.razor_drone().at(-160, -420),
			b.razor_drone().at( 160, -420).delay(0.35),
		]),

		# 3.5 s — Heavy Gunship (Phase 10 t4; t11: .at(160, -500), clear of the LaserWallWave strip at spawn): AI, no rail
		b.wave(3.5, [
			b.heavy_gunship().at(160, -500),
		]),

		# 2.0 s — V of 5 fighters from the top (+ side drone screen from above)
		b.wave(2.0, [
			b.fighter().formation(b.v_formation(5)).at(-150, -400).delay(0.5),
			b.drone().at(-220, -400).delay(0.1).squad(&"w5"),
			b.drone().at( 220, -400).delay(0.1).squad(&"w5"),
		]),

		# 3.0 s — drone trio sine from right side
		b.wave(3.0, [
			b.drone().at(120, -400).squad(&"w6"),
			b.drone().at(180, -400).delay(0.25).squad(&"w6"),
			b.drone().at(240, -400).delay(0.5).squad(&"w6"),
			# Phase 8 t19: a two-turret group with its power source, drifting down between the LaserWallWave's right
			# edge (x 672) / the 640 column and the 896 column (world-anchored: members at world x 718 / 768 / 818).
			b.turret_group(WaveBuilder.TURRET_GROUP_ASSAULT_PAIR).at(64, -220),
		]),

		# 4.0 s — pair of drones from edges (sine weave) + cluster center
		b.wave(4.0, [
			b.drone().at(-220, -400).squad(&"w7"),
			b.drone().at( 220, -400).delay(0.3).squad(&"w7"),
			b.drone().formation(b.cluster_formation(3, 30)).at(0, -400).delay(0.4),
		]),

		# 5.0 s — V of 3 fighters from the top right + ally support from below
		b.wave(5.0, [
			b.fighter().formation(b.v_formation(3)).at(260, -400).delay(0.5),
			b.ally().route(b.straight_route(165, PI - 0.2, -180, 400)).delay(0.4),
		]),

		# 6.5 s — fighter pair entering from off-screen sides
		b.wave(6.5, [
			b.fighter().at(-500, -30).squad(&"w9f"),
			b.fighter().at( 500, -30).delay(0.3).squad(&"w9f"),
		]),

		# 7.5 s — single ram from center as a wake-up
		b.wave(7.5, [
			b.ram().at(0, -400),
		]),

		# 8.0 s — 5 fighters diagonal + 1 ally + drone screen behind
		b.wave(8.0, [
			b.fighter().formation(b.diagonal_formation(5, 30, 35)).at(370, -400),
			b.ally().route(b.straight_route(155, PI, 0, 400)).delay(0.2),
			b.drone().at(-140, -400).delay(0.5).squad(&"w11"),
			b.drone().at( 140, -400).delay(0.7).squad(&"w11"),
		]),

		# 9.5 s — drone harassment trio before snipers arrive
		b.wave(9.5, [
			b.drone().at(-100, -400).squad(&"w12"),
			b.drone().at(   0, -400).delay(0.2).squad(&"w12"),
			b.drone().at( 100, -400).delay(0.4).squad(&"w12"),
		]),

		# 11.0 s — sniper pair from above corners + drone cover
		b.wave(11.0, [
			b.sniper().at(-185, -400),
			b.sniper().at( 185, -400).delay(0.3),
			b.drone().at(   0, -400).delay(0.5),
			b.missile_corvette().at(0, -400).delay(1.0),  # AI, no rail; never in an ENEMIES_CLEARED section (rockets persist)
		]),

		# 12.5 s — wedge of drones rushing down the middle
		b.wave(12.5, [
			b.drone().formation(b.wedge_formation(3, 45, 18)).at(0, -400),
		]),

		# 13.5 s — single fighter entering from the left while snipers persist
		b.wave(13.5, [
			b.fighter().at(-500, 30),
		]),

		# 14.0 s — 5 fighters diagonal (mirrored) + drone bracket
		b.wave(14.0, [
			b.fighter().formation(b.diagonal_formation(5, -30, 35)).at(-370, -400),
			b.drone().at( 200, -400).delay(0.5).squad(&"w16"),
			b.drone().at(-200, -400).delay(0.5).squad(&"w16"),
		]),

		# 15.5 s — surprise ram coming up from the bottom
		b.wave(15.5, [
			b.ram().at(0, 400),
		]),

		# 16.0 s — line-formation drones across the top
		b.wave(16.0, [
			b.drone().formation(b.line_formation(4, 60)).at(0, -400),
			b.mine_layer().at(-400, -160),  # AI, no rail; enters from the left; never in an ENEMIES_CLEARED section (mines persist)
		]),

		# 17.0 s — 4 drone cluster center + side fighter
		b.wave(17.0, [
			b.drone().formation(b.cluster_formation(4, 40)).at(0, -400),
			b.fighter().at(-500, 30).delay(0.4),
		]),

		# 18.5 s — side fighter pair entering from off-screen
		b.wave(18.5, [
			b.fighter().at(-500, 0).squad(&"w20f"),
			b.fighter().at( 500, 0).delay(0.3).squad(&"w20f"),
		]),

		# 19.5 s — sniper from below right
		b.wave(19.5, [
			b.sniper().at(220, 400),
		]),

		# 20.0 s — fighter pair from both upper flanks + drone chasers
		b.wave(20.0, [
			b.fighter().at( 260, -400).delay(0.5).squad(&"w22f"),
			b.fighter().at(-260, -400).delay(0.5).squad(&"w22f"),
			b.drone().at(0, -400).delay(0.3),
		]),

		# 21.0 s — drone cluster off-center
		b.wave(21.0, [
			b.drone().formation(b.cluster_formation(3, 35)).at(-110, -400),
		]),

		# 22.0 s — 3 + 1 drones, sine weave (extended with 2 more)
		b.wave(22.0, [
			b.drone().at(-60, -400).squad(&"w24"),
			b.drone().at(  0, -400).squad(&"w24"),
			b.drone().at( 60, -400).squad(&"w24"),
			b.drone().at( 30, -400).delay(0.2).squad(&"w24"),
			b.drone().at(-120, -400).delay(0.35).squad(&"w24"),
			b.drone().at( 120, -400).delay(0.35).squad(&"w24"),
		]),

		# 23.0 s — diagonal drone wash from upper-right
		b.wave(23.0, [
			b.drone().at(-180, -400).squad(&"w25"),
			b.drone().at( 180, -400).delay(0.15).squad(&"w25"),
		]),

		# 24.0 s — wedge of 5 fighters + ally support
		b.wave(24.0, [
			b.fighter().formation(b.wedge_formation(5, 38, 14)).at(0, -400),
			b.ally().route(b.straight_route(170, PI - 0.15, -60, 400)).delay(0.5),
			b.ally().route(b.straight_route(170, PI + 0.15, 60, 400)).delay(0.5),
		]),

		# 25.0 s — side fighters entering from off-screen, mid-altitude
		b.wave(25.0, [
			b.fighter().at(-500, -30).squad(&"w27f"),
			b.fighter().at( 500, -30).delay(0.4).squad(&"w27f"),
		]),

		# 26.0 s — 2 ram ships from each flank + drone interlace
		b.wave(26.0, [
			b.ram().at(-255, -400),
			b.support_ship().at(-255, -460),  # rides 60 units behind the ram above and wards it
			b.ram().at( 255, -400).delay(0.5),
			b.drone().at(   0, -400).delay(0.3),
		]),

		# 27.0 s — column of drones straight down
		b.wave(27.0, [
			b.drone().at(-100, -400).squad(&"w29"),
			b.drone().at(   0, -400).delay(0.15).squad(&"w29"),
			b.drone().at( 100, -400).delay(0.3).squad(&"w29"),
		]),

		# 28.0 s — final drone swarm (extended)
		b.wave(28.0, [
			b.drone().at(-200, -400).squad(&"w30"),
			b.drone().at(-100, -400).delay(0.1).squad(&"w30"),
			b.drone().at( -50, -400).delay(0.15).squad(&"w30"),
			b.drone().at(   0, -400).delay(0.25).squad(&"w30"),
			b.drone().at(  50, -400).delay(0.3).squad(&"w30"),
			b.drone().at( 100, -400).delay(0.35).squad(&"w30"),
			b.drone().at( 200, -400).delay(0.45).squad(&"w30"),
		]),

		# 29.0 s — last burst: sniper pair from the top corners + a fighter
		b.wave(29.0, [
			b.sniper().at(-260, -400),
			b.sniper().at( 260, -400),
			b.fighter().at(0, -400).delay(0.3),
			b.twin_laser_pair().at(-250, -220),  # Phase 8 t19: one closing-laser attack, then out
		]),
	]
	s.waves.assign(raw_waves)
	return s


func _build_section_asteroid() -> LevelSection:
	var s := LevelSection.new()
	s.section_name           = &"asteroid_belt"
	s.background_phase       = preload("res://assault/scenes/levels/edelia/1/phases/phase_asteroid_belt.tres")
	s.transition_in_duration = 0.0
	s.end_condition          = LevelSection.EndCondition.DURATION
	s.duration               = 30.0

	var b := WaveBuilder.new()

	var raw_waves: Array = [
		# 0.0 s — left cluster, staggered
		b.wave(0.0, [
			b.big_asteroid().route(b.straight_route(210, 0.0, -195, -400)),
			b.big_asteroid().route(b.straight_route(225, 0.0, -110, -400)).delay(0.5),
			b.big_asteroid().route(b.straight_route(240, 0.0, -155, -400)).delay(1.0),
			b.small_asteroid().route(b.straight_route(330, 0.0, -65, -400)).delay(0.3),
		]),

		# 4.0 s — right side + small chaser
		b.wave(4.0, [
			b.big_asteroid().route(b.straight_route(210, 0.0, 85, -245)),
			b.big_asteroid().route(b.straight_route(235, 0.0, 195, -400)).delay(0.4),
			b.small_asteroid().route(b.straight_route(320, 0.0, 140, -400)).delay(0.2),
			b.small_asteroid().route(b.straight_route(350, 0.0, 225, -400)).delay(0.8),
		]),

		# 8.0 s — center column spread
		b.wave(8.0, [
			b.big_asteroid().route(b.straight_route(205, 0.0, -215, -400)),
			b.big_asteroid().route(b.straight_route(220, 0.0, 0, -400)).delay(0.3),
			b.big_asteroid().route(b.straight_route(210, 0.0, 215, -400)).delay(0.6),
			b.small_asteroid().route(b.straight_route(300, 0.0, -110, -400)),
			b.small_asteroid().route(b.straight_route(315, 0.0, 110, -400)).delay(0.5),
		]),

		# 12.0 s — four-column wall
		b.wave(12.0, [
			b.big_asteroid().route(b.straight_route(230, 0.0, -175, -400)),
			b.big_asteroid().route(b.straight_route(215, 0.0, -45, -400)).delay(0.4),
			b.big_asteroid().route(b.straight_route(245, 0.0, 85, -400)).delay(0.2),
			b.big_asteroid().route(b.straight_route(225, 0.0, 195, -400)).delay(0.6),
			b.small_asteroid().route(b.straight_route(290, 0.0, -110, -400)).delay(1.0),
			b.small_asteroid().route(b.straight_route(305, 0.0, 35, -400)).delay(0.7),
		]),

		# 17.0 s — full-width sweep, peak density
		b.wave(17.0, [
			b.big_asteroid().route(b.straight_route(210, 0.0, -215, -400)),
			b.big_asteroid().route(b.straight_route(230, 0.0, -110, -400)).delay(0.3),
			b.big_asteroid().route(b.straight_route(220, 0.0, 0, -400)).delay(0.6),
			b.big_asteroid().route(b.straight_route(235, 0.0, 110, -400)).delay(0.9),
			b.big_asteroid().route(b.straight_route(215, 0.0, 215, -400)).delay(0.3),
			b.small_asteroid().route(b.straight_route(300, 0.0, -55, -400)).delay(0.5),
			b.small_asteroid().route(b.straight_route(320, 0.0, 55, -400)).delay(1.2),
		]),

		# 22.0 s — staggered columns, gaps narrow
		b.wave(22.0, [
			b.big_asteroid().route(b.straight_route(240, 0.0, -165, -400)),
			b.big_asteroid().route(b.straight_route(225, 0.0, -55, -400)).delay(0.8),
			b.big_asteroid().route(b.straight_route(235, 0.0, 55, -400)).delay(0.4),
			b.big_asteroid().route(b.straight_route(230, 0.0, 165, -400)).delay(1.2),
			b.small_asteroid().route(b.straight_route(310, 0.0, -215, -400)).delay(0.6),
			b.small_asteroid().route(b.straight_route(330, 0.0, 215, -400)).delay(0.2),
			b.small_asteroid().route(b.straight_route(305, 0.0, 0, -400)).delay(1.0),
		]),

		# 27.0 s — closing barrage
		b.wave(27.0, [
			b.big_asteroid().route(b.straight_route(250, 0.0, -195, -400)),
			b.big_asteroid().route(b.straight_route(230, 0.0, -65, -400)).delay(0.5),
			b.big_asteroid().route(b.straight_route(245, 0.0, 65, -400)).delay(0.3),
			b.big_asteroid().route(b.straight_route(225, 0.0, 195, -400)).delay(0.8),
			b.small_asteroid().route(b.straight_route(310, 0.0, -130, -400)),
			b.small_asteroid().route(b.straight_route(295, 0.0, 0, -400)).delay(0.7),
			b.small_asteroid().route(b.straight_route(325, 0.0, 130, -400)).delay(1.0),
		]),
	]
	s.waves.assign(raw_waves)
	return s


func _build_section_2() -> LevelSection:
	var s := LevelSection.new()
	s.section_name           = &"planet_approach"
	s.background_phase       = preload("res://assault/scenes/levels/edelia/1/phases/phase_planet_approach.tres")
	s.transition_in_duration = 110.0
	s.end_condition          = LevelSection.EndCondition.DURATION
	s.duration               = 110.0

	var b := WaveBuilder.new()
	var L: ArcMovement.ArcDirection = WaveBuilder.LEFT
	var R: ArcMovement.ArcDirection = WaveBuilder.RIGHT

	var raw_waves: Array = [
		# 2.0 s — opening drone screen
		b.wave(2.0, [
			b.drone().at(-180, -400).squad(&"w0"),
			b.drone().at( 180, -400).delay(0.2).squad(&"w0"),
			b.laser_tender().at(-300, -200),  # Phase 8 t19: launches one twin pair into a moving wall, then leaves
		]),

		# 5.0 s — 3 fighters from the left flank (+ drone screen)
		b.wave(5.0, [
			b.fighter().formation(b.v_formation(3)).at(-260, -400),
			b.drone().at(160, -400).delay(0.4),
		]),

		# 8.0 s — drone cluster harassment
		b.wave(8.0, [
			b.drone().formation(b.cluster_formation(3, 35)).at(0, -400),
		]),

		# 11.0 s — fighter entering from off-screen left
		b.wave(11.0, [
			b.fighter().at(-500, -30),
		]),

		# 13.0 s — drone pair sine weave (+ ram surprise)
		b.wave(13.0, [
			b.drone().at(-60, -400).squad(&"w4"),
			b.drone().at( 60, -400).delay(0.25).squad(&"w4"),
			b.ram().at(  0, -400).delay(0.6),
		]),

		# 16.0 s — sniper from upper-right + drone column
		b.wave(16.0, [
			b.sniper().at(220, -400),
			b.drone().at(-80, -400).delay(0.4).squad(&"w5"),
			b.drone().at(  0, -400).delay(0.5).squad(&"w5"),
			b.drone().at( 80, -400).delay(0.6).squad(&"w5"),
		]),

		# 20.0 s — 3 fighters from the right flank (+ a lone fighter from the left side)
		b.wave(20.0, [
			b.fighter().formation(b.v_formation(3)).at(260, -400),
			b.fighter().at(-500, 30).delay(0.5),
		]),

		# 24.0 s — wedge of drones rushing center
		b.wave(24.0, [
			b.drone().formation(b.wedge_formation(4, 42, 16)).at(0, -400),
		]),

		# 28.0 s — ram from above (extended with side rams)
		b.wave(28.0, [
			b.ram().at(0, -400),
			b.support_ship().at(0, -460),  # rides 60 units behind the ram above and wards it
			b.ram().at(-220, -400).delay(0.4),
			b.ram().at( 220, -400).delay(0.4),
		]),

		# 32.0 s — sniper from upper-left, drone cover
		b.wave(32.0, [
			b.sniper().at(-220, -400),
			b.drone().at(120, -400).delay(0.3),
		]),

		# 35.0 s — 4 drones, sine weave from left (+ 2 extras from right)
		b.wave(35.0, [
			b.drone().at(-95, -400).squad(&"w10"),
			b.drone().at(-36, -400).delay(0.3).squad(&"w10"),
			b.drone().at( 24, -400).delay(0.6).squad(&"w10"),
			b.drone().at( 84, -400).delay(0.9).squad(&"w10"),
			b.drone().at(180, -400).delay(0.4).squad(&"w10"),
			b.drone().at(240, -400).delay(0.7).squad(&"w10"),
		]),

		# 39.0 s — fighter pair entering from off-screen sides
		b.wave(39.0, [
			b.fighter().at(-500, 50).squad(&"w11f"),
			b.fighter().at( 500, 50).delay(0.4).squad(&"w11f"),
			b.missile_corvette().at(0, -400).delay(1.0),  # AI, no rail; never in an ENEMIES_CLEARED section (rockets persist)
		]),

		# 42.0 s — drone cluster from upper-right
		b.wave(42.0, [
			b.drone().formation(b.cluster_formation(3, 32)).at(140, -400),
			b.hacker_frigate().at(-400, -180),  # Phase 9 t14: enters from the left; gone (58.3 s) before the jammer arrives; never in an ENEMIES_CLEARED section
		]),

		# 44.0 s — sniper duo + drone screen (extended)
		b.wave(44.0, [
			b.sniper().at(-145, -400),
			b.sniper().at( 145, -400).delay(0.2),
			b.drone().at(0, -400).delay(0.6).squad(&"w13"),
			b.drone().at(-80, -400).delay(0.8).squad(&"w13"),
			b.drone().at( 80, -400).delay(0.8).squad(&"w13"),
		]),

		# 47.0 s — fighter finisher entering from off-screen right
		b.wave(47.0, [
			b.fighter().at(500, -30),
			b.mine_layer().at(400, -160),  # AI, no rail; enters from the right; never in an ENEMIES_CLEARED section (mines persist)
		]),

		# 50.0 s — 5 fighters V formation down the middle (+ flanking drones)
		b.wave(50.0, [
			b.fighter().formation(b.v_formation(5)).at(0, -400),
			b.drone().at(-200, -400).delay(0.3).squad(&"w15"),
			b.drone().at( 200, -400).delay(0.3).squad(&"w15"),
		]),

		# 53.0 s — wedge drones rolling in
		b.wave(53.0, [
			b.drone().formation(b.wedge_formation(3, 38, 14)).at(0, -400),
		]),

		# 55.0 s — twin rams from below corners
		b.wave(55.0, [
			b.ram().at(-200, 400),
			b.ram().at( 200, 400).delay(0.3),
		]),

		# 58.0 s — bomber + escort drones + side fighters entering from off-screen
		b.wave(58.0, [
			b.bomber().at(0, -400),
			b.drone().at(-72, -400).delay(0.4).squad(&"w18"),
			b.drone().at( 72, -400).delay(0.4).squad(&"w18"),
			b.fighter().at(-500, -30).delay(0.6).squad(&"w18f"),
			b.fighter().at( 500, -30).delay(0.6).squad(&"w18f"),
		]),

		# 62.0 s — drone weave during bomber harassment
		b.wave(62.0, [
			b.drone().at(-150, -400).squad(&"w19"),
			b.drone().at( 150, -400).delay(0.3).squad(&"w19"),
			b.jammer().at(-80, -220),  # Phase 9 t14: world-anchored at x 480, clear of every column lit while it drifts; lives never overlap the Hacker's
		]),

		# 65.0 s — 2 snipers from top corners (+ ram chaser, + the Carrier crossing)
		b.wave(65.0, [
			b.sniper().at(-240, -400),
			b.sniper().at( 240, -400),
			b.ram().at(0, -400).delay(0.7),
			b.carrier().at(55, -260),  # Phase 10 t12: crosses at world x 750 between the 55.0 s and 98.0 s column sets, clear of the 78.0 s set
		]),

		# 68.0 s — drone screen sweep
		b.wave(68.0, [
			b.drone().at(-220, -400).squad(&"w21"),
			b.drone().at(-110, -400).delay(0.15).squad(&"w21"),
			b.drone().at(   0, -400).delay(0.3).squad(&"w21"),
			b.drone().at( 110, -400).delay(0.45).squad(&"w21"),
			b.drone().at( 220, -400).delay(0.6).squad(&"w21"),
		]),

		# 72.0 s — fighter pair, diagonal formations
		b.wave(72.0, [
			b.fighter().formation(b.diagonal_formation(3, 35, 30)).at(-220, -400),
			b.fighter().formation(b.diagonal_formation(3, -35, 30)).at( 220, -400).delay(0.3),
		]),

		# 75.0 s — 4 drones cluster down center (+ snipers from top corners)
		b.wave(75.0, [
			b.drone().formation(b.cluster_formation(4, 50)).at(0, -400),
			b.sniper().at(-260, -400).delay(0.5),
			b.sniper().at( 260, -400).delay(0.5),
		]),

		# 78.0 s — fighter pair entering from off-screen sides
		b.wave(78.0, [
			b.fighter().at(-500, 60).squad(&"w24f"),
			b.fighter().at( 500, 60).delay(0.3).squad(&"w24f"),
		]),

		# 80.0 s — 5 fighters diagonal from the right (+ left mirror small)
		b.wave(80.0, [
			b.fighter().formation(b.diagonal_formation(5, -30, 35)).at(375, -400),
			b.fighter().formation(b.diagonal_formation(3, 30, 35)).at(-280, -400).delay(0.4),
		]),

		# 84.0 s — drone swarm wedge
		b.wave(84.0, [
			b.drone().formation(b.wedge_formation(5, 40, 14)).at(0, -400),
			b.missile_corvette().at(0, -400).delay(1.0),  # AI, no rail; never in an ENEMIES_CLEARED section (rockets persist)
		]),

		# 88.0 s — dual ram closers from sides (+ middle ram)
		b.wave(88.0, [
			b.ram().at(-270, -400),
			b.ram().at( 270, -400).delay(0.4),
			b.ram().at(   0, -400).delay(0.8),
		]),

		# 92.0 s — sniper pair entering from off-screen left and right
		b.wave(92.0, [
			b.sniper().at(-500, 50),
			b.sniper().at( 500, 50),
		]),

		# 95.0 s — 4 drones, sine weave from right (extended)
		b.wave(95.0, [
			b.drone().at( 95, -400).squad(&"w29"),
			b.drone().at( 36, -400).delay(0.3).squad(&"w29"),
			b.drone().at(-24, -400).delay(0.6).squad(&"w29"),
			b.drone().at(-84, -400).delay(0.9).squad(&"w29"),
			b.drone().at(-150, -400).delay(1.1).squad(&"w29"),
			b.drone().at( 150, -400).delay(1.1).squad(&"w29"),
		]),

		# 98.0 s — second bomber pressure
		b.wave(98.0, [
			b.bomber().at(0, -400),
			b.fighter().at(-180, -400).delay(0.4).squad(&"w30f"),
			b.fighter().at( 180, -400).delay(0.4).squad(&"w30f"),
		]),

		# 102.0 s — final fighter wedge into the clouds (+ ram sandwich)
		b.wave(102.0, [
			b.fighter().formation(b.wedge_formation(5, 36, 14)).at(0, -400),
			b.ram().at(-260, -400).delay(0.3),
			b.ram().at( 260, -400).delay(0.3),
		]),

		# 106.0 s — closing drone swarm before clouds
		b.wave(106.0, [
			b.drone().at(-220, -400).squad(&"w32"),
			b.drone().at(-110, -400).delay(0.15).squad(&"w32"),
			b.drone().at(   0, -400).delay(0.3).squad(&"w32"),
			b.drone().at( 110, -400).delay(0.45).squad(&"w32"),
			b.drone().at( 220, -400).delay(0.6).squad(&"w32"),
		]),
	]
	s.waves.assign(raw_waves)
	return s


func _build_section_3() -> LevelSection:
	var s := LevelSection.new()
	s.section_name           = &"cloud_descent"
	s.background_phase       = preload("res://assault/scenes/levels/edelia/1/phases/phase_cloud_descent.tres")
	s.transition_in_duration = 2.0
	s.end_condition          = LevelSection.EndCondition.ENEMIES_CLEARED
	s.duration               = 0.0

	var b := WaveBuilder.new()

	var raw_waves: Array = [
		# 0.0 s — 5-ship ally escort arrowhead arriving from below
		# Front pair at y=400 (closer to camera), back trio at y=500 (further).
		b.wave(0.0, [
			b.ally().route(b.straight_route(185, PI, 0, 500)),
			b.ally().route(b.straight_route(160, PI - 0.18, -50, 400)).delay(0.2),
			b.ally().route(b.straight_route(160, PI + 0.18, 50, 400)).delay(0.2),
			b.ally().route(b.straight_route(145, PI - 0.32, -100, 500)).delay(0.4),
			b.ally().route(b.straight_route(145, PI + 0.32, 100, 500)).delay(0.4),
		]),

		# 2.0 s — drone screen rising with the allies
		b.wave(2.0, [
			b.drone().at(-130, -400).squad(&"w1"),
			b.drone().at( 130, -400).delay(0.3).squad(&"w1"),
		]),

		# 5.0 s — 3 fighters entering from the left (+ drone chasers)
		b.wave(5.0, [
			b.fighter().at(-500,  20).squad(&"w2f"),
			b.fighter().at(-500,  60).delay(0.3).squad(&"w2f"),
			b.fighter().at(-500, 100).delay(0.6).squad(&"w2f"),
			b.drone().at(-500, 150).delay(0.9),
		]),

		# 9.0 s — drone trio diving from top
		b.wave(9.0, [
			b.drone().formation(b.wedge_formation(3, 40, 16)).at(0, -400),
		]),

		# 11.0 s — sniper from below-left as ambush
		b.wave(11.0, [
			b.sniper().at(-260, 400),
		]),

		# 14.0 s — 3 fighters entering from the right (+ drone chasers)
		b.wave(14.0, [
			b.fighter().at(500,  20).squad(&"w5f"),
			b.fighter().at(500,  60).delay(0.3).squad(&"w5f"),
			b.fighter().at(500, 100).delay(0.6).squad(&"w5f"),
			b.drone().at(500, 150).delay(0.9),
		]),

		# 18.0 s — drone cluster sine from top
		b.wave(18.0, [
			b.drone().formation(b.cluster_formation(4, 38)).at(0, -400),
		]),

		# 22.0 s — 3 drones rising from behind (extended)
		b.wave(22.0, [
			b.drone().at(-150, 400).squad(&"w7"),
			b.drone().at( -75, 400).delay(0.2).squad(&"w7"),
			b.drone().at(   0, 400).delay(0.4).squad(&"w7"),
			b.drone().at(  75, 400).delay(0.6).squad(&"w7"),
			b.drone().at( 150, 400).delay(0.8).squad(&"w7"),
		]),

		# 26.0 s — fighter pair from above
		b.wave(26.0, [
			b.fighter().at(-260, -400).squad(&"w8f"),
			b.fighter().at( 260, -400).delay(0.3).squad(&"w8f"),
		]),

		# 28.0 s — ram pair from the lower corners (surprise)
		b.wave(28.0, [
			b.ram().at(-180, 400),
			b.ram().at( 180, 400).delay(0.4),
		]),

		# 32.0 s — 2 snipers from sides + 2 from top (+ drone screen)
		b.wave(32.0, [
			b.sniper().at(-500,  50),
			b.sniper().at( 500,  50),
			b.sniper().at(-120, -400),
			b.sniper().at( 120, -400),
			b.drone().at(   0, -400).delay(0.5),
		]),

		# 36.0 s — drone wedge straight down center
		b.wave(36.0, [
			b.drone().formation(b.wedge_formation(4, 44, 16)).at(0, -400),
		]),

		# 38.0 s — fighter pair from off-screen sides + ram support
		b.wave(38.0, [
			b.fighter().at(-500, 0).squad(&"w12f"),
			b.fighter().at( 500, 0).delay(0.3).squad(&"w12f"),
			b.ram().at(0, -400).delay(0.6),
		]),

		# 42.0 s — 4 fighters from both flanks (+ 2 extras)
		b.wave(42.0, [
			b.fighter().at(-500,   0).squad(&"w13f"),
			b.fighter().at(-500,  60).delay(0.4).squad(&"w13f"),
			b.fighter().at( 500,   0).squad(&"w13f"),
			b.fighter().at( 500,  60).delay(0.4).squad(&"w13f"),
			b.fighter().at(-500, 120).delay(0.8).squad(&"w13f"),
			b.fighter().at( 500, 120).delay(0.8).squad(&"w13f"),
		]),

		# 46.0 s — drone burst from below
		b.wave(46.0, [
			b.drone().at(-100, 400).squad(&"w14"),
			b.drone().at(   0, 400).delay(0.2).squad(&"w14"),
			b.drone().at( 100, 400).delay(0.4).squad(&"w14"),
		]),

		# 50.0 s — Heavy Gunship (AI, no rail since Phase 10 t11) + 3 covering fighters (+ ram chaser)
		b.wave(50.0, [
			b.heavy_gunship().at(  0, -400),
			b.fighter().at(-65, -400).delay(0.8).squad(&"w15f"),
			b.fighter().at(  0, -400).delay(0.8).squad(&"w15f"),
			b.fighter().at( 65, -400).delay(0.8).squad(&"w15f"),
			b.ram().at(-220, -400).delay(1.5),
			b.ram().at( 220, -400).delay(1.5),
		]),

		# 53.0 s — sniper pair entering from the sides during the Heavy Gunship fight
		b.wave(53.0, [
			b.sniper().at(-500,  20),
			b.sniper().at( 500,  20),
		]),

		# 56.0 s — drones rising from behind (extended)
		b.wave(56.0, [
			b.drone().at(-130, 400).squad(&"w17"),
			b.drone().at( -65, 400).delay(0.2).squad(&"w17"),
			b.drone().at(   0, 400).delay(0.4).squad(&"w17"),
			b.drone().at(  65, 400).delay(0.6).squad(&"w17"),
			b.drone().at( 130, 400).delay(0.8).squad(&"w17"),
		]),

		# 59.0 s — fighter wedge support
		b.wave(59.0, [
			b.fighter().formation(b.wedge_formation(3, 40, 14)).at(0, -400),
		]),

		# 62.0 s — Heavy Gunship pair (AI, no rail since Phase 10 t11) with snipers (+ drone screen)
		b.wave(62.0, [
			b.heavy_gunship().at(-100, -400),
			b.heavy_gunship().at( 100, -400).delay(0.8),
			b.sniper().at(-225, -400).delay(1.2),
			b.sniper().at( 225, -400).delay(1.2),
			b.drone().at(0, -400).delay(0.5).squad(&"w19"),
			b.drone().at(-150, -400).delay(0.7).squad(&"w19"),
			b.drone().at( 150, -400).delay(0.7).squad(&"w19"),
		]),

		# 66.0 s — fighter pair finisher from both sides
		b.wave(66.0, [
			b.fighter().at(-500,  40).squad(&"w20f"),
			b.fighter().at( 500,  40).squad(&"w20f"),
		]),

		# 68.0 s — drones from below
		b.wave(68.0, [
			b.drone().at(-100, 400).squad(&"w21"),
			b.drone().at( 100, 400).delay(0.3).squad(&"w21"),
		]),

		# 72.0 s — final fighter assault from all directions (extended)
		b.wave(72.0, [
			b.fighter().at(-500,  40).squad(&"w22f"),
			b.fighter().at( 500,  40).squad(&"w22f"),
			b.fighter().formation(b.v_formation(3)).at(0, -400).delay(0.5),
			b.fighter().at(-500, 100).delay(0.8).squad(&"w22f"),
			b.fighter().at( 500, 100).delay(0.8).squad(&"w22f"),
			b.ram().at(0, 400).delay(1.2),
		]),

		# 76.0 s — drone swarm closer
		b.wave(76.0, [
			b.drone().at(-180, -400).squad(&"w23"),
			b.drone().at( -90, -400).delay(0.2).squad(&"w23"),
			b.drone().at(   0, -400).delay(0.4).squad(&"w23"),
			b.drone().at(  90, -400).delay(0.6).squad(&"w23"),
			b.drone().at( 180, -400).delay(0.8).squad(&"w23"),
		]),
	]
	s.waves.assign(raw_waves)
	return s


# ── Callbacks ─────────────────────────────────────────────────────────────────

func _on_level_complete() -> void:
	_trace("[Level1Director] Level complete — showing debrief dialog")
	if score_tracker:
		score_tracker.stop_tracking()

	DialogPlayer.play(preload("res://dialog/scripts/level1_debrief.tres"))
	await DialogPlayer.dialog_finished
	if not is_instance_valid(self):
		return

	# ── Score debrief ────────────────────────────────────────────────────────
	var final_score: int = 0
	var breakdown: Dictionary = {}
	if score_tracker:
		final_score = score_tracker.get_total_score()
		breakdown = score_tracker.get_breakdown()

	var mission_cfg: MissionConfigResource = load(_MISSION_CONFIG_PATH) as MissionConfigResource
	var stars_earned: int = mission_cfg.stars_for_score(final_score) if mission_cfg else 1

	var debrief: LevelDebriefScreen = _DEBRIEF_SCENE.instantiate() as LevelDebriefScreen
	get_tree().root.add_child(debrief)
	debrief.show_debrief(final_score, breakdown, stars_earned)
	await debrief.dismissed
	if not is_inside_tree():
		return

	# ── Persist & exit ───────────────────────────────────────────────────────
	LevelExitCutscene.go_to_hub = MissionState.is_complete(_MISSION_NUMBER)
	MissionState.record_score(_MISSION_NUMBER, final_score)
	MissionState.complete(_MISSION_NUMBER, stars_earned)
	_trace("[Level1Director] Saved score=%d stars=%d (mission %d)" % [final_score, stars_earned, _MISSION_NUMBER])

	var hud: Node = get_tree().root.get_node_or_null("HUD")
	if hud:
		hud.queue_free()
	get_tree().change_scene_to_file("res://cutscenes/level_exit/level_exit_cutscene.tscn")


## Off unless Godot was started with `--verbose`.
func _trace(message: String) -> void:
	if OS.is_stdout_verbose():
		print(message)

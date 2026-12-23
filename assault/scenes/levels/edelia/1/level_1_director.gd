## Level1Director — plays Level 1 from its drawn layout and handles level completion.
##
## The level is `level_1_layout.tscn` (Phase 15 t20a drew it; t20b made it the level): an `AssaultLayout` of five sections —
## deep_space (30 s), asteroid_belt (30 s), station_assault (the Space Fortress, ENEMIES_CLEARED, 240 s net), planet_approach
## (110 s) and cloud_descent (ENEMIES_CLEARED) — whose waves spawn every non-boss ship on an authored route
## (`RouteFollower`, brain suspended, cues only) and the fortress, turret group and jammer with their own motion (OWN).
## `_build_sections()` compiles it through `LayoutCompiler.compile()`; its `LayoutEvent`s (laser columns, skill challenges, bonus
## drones and the opening laser wall) become the per-section schedule `_physics_process` drains on the level clock. The layout
## is checked by `LayoutLint` (`test_layout_lint.gd` sweeps it: zero errors); nothing pins its content (plan §2.21.2).
##
## Also boots scoring: starts the ScoreTracker and runs the post-mission debrief screen.
extends Node

const _MISSION_NUMBER: int = 1
const _MISSION_CONFIG_PATH := "res://open_space/scenes/mission_data/planets/edelia/edelia_01_assault_mission_break_enemy_blockade_resource.tres"
const _DEBRIEF_SCENE: PackedScene = preload("res://assault/scenes/gui/level_debrief.tscn")
const _LASER_SCENE: PackedScene = preload("res://assault/scenes/hazards/laser_ray/laser_ray.tscn")
## The drawn level. Loaded on demand (never preloaded: that would load every enemy scene with this script).
const LAYOUT_PATH := "res://assault/scenes/levels/edelia/1/level_1_layout.tscn"
## The view centre: a `BONUS_DRONE` event's point minus this is the drone's spawn offset from the camera centre.
const _VIEW_CENTRE := Vector2(640.0, 360.0)
## A laser column's warning line and its lethal span (s): `_spawn_laser_columns()`'s defaults, equal to `LayoutEvent.DEFAULT_WARN` /
## `DEFAULT_ACTIVE` (`test_layout_compiler.gd` keeps them equal).
const COLUMN_WARN_SECONDS := 3.0
const COLUMN_ACTIVE_SECONDS := 4.0
@export var director: LevelDirector
@export var wave_manager: WaveManager
@export var score_tracker: ScoreTracker

## Test seams (Phase 16 t10a). The mission's difficulty (an `EnemyDifficulty.Level`), -1 = the game's; and the layout it plays.
var difficulty_override: int = -1
var layout_path: String = LAYOUT_PATH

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

	# ── Sections and their event schedules, from one instance of the layout ──
	# The difficulty is read once, here: the whole mission plays at it, whatever Settings says later.
	var difficulty := _mission_difficulty()
	if wave_manager:
		wave_manager.difficulty = difficulty
	var layout := _layout(layout_path)
	for section: LevelSection in _sections_from(layout, difficulty):
		director.add_section(section)
	# Wave manager handles enemy spawns from wave lists; everything else (bonus drones, skill challenges, laser columns, the
	# opening wall) is scheduled here, section-relative, so it stays decoupled.
	_section_schedules = _schedules_from(layout, difficulty)
	if layout != null:
		layout.free()

	director.section_started.connect(_on_section_started)
	director.level_complete.connect(_on_level_complete)

	if score_tracker:
		score_tracker.start_tracking()
	director.start()


## A fresh, off-tree instance of the drawn level (the caller frees it); null if the scene is missing or not an `AssaultLayout`.
static func _layout(path: String = LAYOUT_PATH) -> AssaultLayout:
	var packed := load(path) as PackedScene
	if packed == null:
		push_error("[Level1Director] cannot load %s" % path)
		return null
	var layout := packed.instantiate() as AssaultLayout
	if layout == null:
		push_error("[Level1Director] %s is not an AssaultLayout" % path)
	return layout


## The difficulty this mission plays at: the override, else the game's.
func _mission_difficulty() -> int:
	return difficulty_override if difficulty_override >= 0 else EnemyDifficulty.current()


## Level 1's laser-column schedule as data: `{ section_name: [ { "time": float, "columns": Array[int] }, … ] }` — section-relative
## seconds and the columns' view x, read from the layout's `LASER_COLUMNS` events (a section is listed only when it has one).
## Static and off-tree, so a test reads it without a director.
static func laser_column_schedule() -> Dictionary:
	var out: Dictionary = {}
	var layout := _layout()
	if layout == null:
		return out
	var events := LayoutCompiler.events(layout)
	layout.free()
	for section_name: StringName in events:
		var rows: Array = []
		for ev: Dictionary in events[section_name]:
			if int(ev["kind"]) == LayoutEvent.LayoutEventKind.LASER_COLUMNS:
				rows.append({"time": ev["time"], "columns": ev["columns"]})
		if not rows.is_empty():
			out[section_name] = rows
	return out


## The section sequence, in order, compiled from the layout at the mission's difficulty. Safe on a bare instance that never
## entered the tree.
func _build_sections() -> Array[LevelSection]:
	var layout := _layout(layout_path)
	var out := _sections_from(layout, _mission_difficulty())
	if layout != null:
		layout.free()
	return out


## The per-section event lists `_physics_process` drains. Pure (touches no tree), so a director built off-tree can be asked for it.
func _build_schedules() -> Dictionary:
	var layout := _layout(layout_path)
	var out := _schedules_from(layout, _mission_difficulty())
	if layout != null:
		layout.free()
	return out


## `LayoutCompiler.compile()` of `layout`, with resources no other call shares: the compiler builds every section, wave, entry and
## route new, but hands back the layout's own `formation` sub-resource (one object for every instance of the cached scene), and a
## caller may write to what it gets (`test_level_1_sequence.gd` zeroes each stagger), so each formation is duplicated here.
func _sections_from(layout: AssaultLayout, difficulty: int) -> Array[LevelSection]:
	var issues: Array = []
	var out := LayoutCompiler.compile(layout, issues, difficulty)
	for issue: Dictionary in issues:
		push_error("[Level1Director] %s: %s" % [issue["node_path"], issue["message"]])
	for section in out:
		for wave in section.waves:
			for entry in wave.entries:
				if entry.formation != null:
					entry.formation = entry.formation.duplicate()
	return out


## One callable per `LayoutEvent` of `layout`, by kind, in time order per section; a section is listed only when it has an event.
## A 0.0 s event (the opening wall) fires on the section's first physics tick, the tick the `WaveManager` triggers its 0.0 s wave.
func _schedules_from(layout: AssaultLayout, difficulty: int) -> Dictionary:
	var out: Dictionary = {}
	if layout == null:
		return out
	var events := LayoutCompiler.events(layout, difficulty)
	for section_name: StringName in events:
		var rows: Array = []
		for ev: Dictionary in events[section_name]:
			var callable := Callable()
			match int(ev["kind"]):
				LayoutEvent.LayoutEventKind.LASER_COLUMNS:
					callable = _spawn_laser_columns.bind(ev["columns"], float(ev["warn"]), float(ev["active"]))
				LayoutEvent.LayoutEventKind.SKILL_CHALLENGE:
					var challenge := ev["challenge"] as SkillChallengeResource
					if challenge != null:
						callable = _launch_skill_challenge.bind(challenge.duplicate())
				LayoutEvent.LayoutEventKind.BONUS_DRONE:
					callable = _spawn_bonus_drone_at.bind(ev["position"] as Vector2)
				LayoutEvent.LayoutEventKind.LASER_WALL:
					if ev["scene"] != null:
						callable = _spawn_laser_wall.bind(ev["scene"] as PackedScene, ev["position"] as Vector2)
			if callable.is_valid():
				rows.append({"time": float(ev["time"]), "callable": callable})
		if not rows.is_empty():
			out[section_name] = rows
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

## A `BONUS_DRONE` event at `point` (view px of its section's frame): it spawns at `point` - the view centre from the camera centre and
## flies toward the far side (rightwards from a point left of centre), exactly the two spawners above for level 1's two points.
func _spawn_bonus_drone_at(point: Vector2) -> void:
	var offset := point - _VIEW_CENTRE
	_spawn_bonus_drone(offset, PI / 2 if offset.x < 0.0 else -PI / 2)

## The Bonus Drone's pace and life (Phase 15 t10): 560 design units/s (1120 px/s), freed exactly 4.0 s after it appears.
const _BONUS_DRONE_SPEED := 1120.0  # px/s: the old 560 design units/s x 2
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


## The opening laser wall (a `LASER_WALL` event; Phase 15 t20b, it used to be a `LaserWallWave` node in `level_1.tscn`): the event's scene
## at `at` (anchor WORLD: the level root's own coordinates, as the node sat), added to the level root just after this director's node,
## the index the scene node had, so it draws under the player as before. Its rays carry `physics_clock`, `hit_mask_override` and
## `registers_hazard` from `laser_wall.tscn` and start in their own `_ready()`, inside this physics tick.
func _spawn_laser_wall(scene: PackedScene, at: Vector2) -> void:
	var level: Node = get_parent()
	if level == null or scene == null:
		return
	var wall := scene.instantiate() as Node2D
	if wall == null:
		return
	wall.name = "LaserWallWave"
	wall.position = at
	level.add_child(wall)
	level.move_child(wall, get_index() + 1)
	_trace("[Level1Director] Laser wall lit at (%.0f, %.0f)" % [at.x, at.y])


# ── Skill challenges ──────────────────────────────────────────────────────────

func _launch_skill_challenge(res: SkillChallengeResource) -> void:
	# SkillChallengeRunner.new() already attaches the script via class_name.
	var runner := SkillChallengeRunner.new()
	runner.challenge = res
	get_parent().add_child(runner)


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

class_name RouteActions
extends RefCounted
## What a route ship can do on a cue (Phase 15 t4, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.5): the base of the per-family
## action sets. A cue (`RouteCue`) names an action and carries flat params; the `RouteFollower` calls `start()` when its route
## clock reaches the cue, `tick()` on its own physics tick, and `cancel()` on route end, on the actor leaving the tree and at the
## start of an EMP window. Actions aim at the player's position **when they fire**, release rounds only while the hull is inside
## the shake-free `EnemyWorld.view_rect()` (`in_view()`), and draw no random numbers.
##
## **Finding a ship's actions without instantiating it (editor-safe).** An enemy root script is not `@tool`, so in the editor an
## instantiated enemy root is a placeholder whose methods cannot be called. The compiler, the lint, the timeline model and every
## `describe()` therefore go through `script_for_scene()` / `describe_scene()`, which read the scene through `PackedScene.get_state()`
## and never call `instantiate()` on an enemy scene. The naming rule is `<root script basename>_route_actions.gd` beside the root
## script (`fighter.gd` -> `fighter_route_actions.gd`): `script_for_script()` walks the root script and its base scripts and returns
## the first such file that exists; a chain that reaches `BaseEnemy` with none gets this base class; any other chain (allies,
## asteroids, structures) gets null (no actions). Runtime and editor share that one rule.
##
## **Subclass protocol.** Override `describe()` (merge `super.describe()`; static data only: no actor, no config instance, no tree,
## so it works on a fresh off-tree instance), `start()` (handle the family's actions, fall back to `super.start()` for the generic
## ones), `tick()` and `cancel()`. A motion-taking action overrides `motion_override()`, `override_position()` and
## `override_rotation()`; one that ends the route lists `ends_route` in `describe()` and calls `follower.finish_route()` itself.

## Where the base-enemy chain ends; a chain reaching it with no actions file gets the base class.
const BASE_ENEMY_PATH := "res://assault/scenes/enemies/base_enemy.gd"
const BASE_ACTIONS_PATH := "res://assault/scenes/systems/routes/route_actions.gd"
const ACTIONS_SUFFIX := "_route_actions.gd"
## Clock rule shared with the follower: a time is reached when `target - t <= 1e-6`.
const CLOCK_EPSILON := 1e-6

var actor: Node2D
var follower: RouteFollower

var _face_left := 0.0
var _face_active := false


# --- finding the actions (static, never instantiates an enemy scene) ---------------------------------------------------------

## The actions script for an enemy root script, or null (see the class doc).
static func script_for_script(root: Script) -> Script:
	var s := root
	while s != null:
		var path := s.resource_path
		if path != "":
			var candidate := path.get_base_dir().path_join(path.get_file().get_basename() + ACTIONS_SUFFIX)
			if candidate != path and ResourceLoader.exists(candidate):
				return load(candidate) as Script
			if path == BASE_ENEMY_PATH:
				return load(BASE_ACTIONS_PATH) as Script
		s = s.get_base_script()
	return null


## The actions script for an enemy scene: the root node's `script` property read through `get_state()` (walking an inherited base
## scene when the root has none), then `script_for_script()`. Never `instantiate()`.
static func script_for_scene(scene: PackedScene) -> Script:
	if scene == null:
		return null
	var state := scene.get_state()
	while state != null:
		for i in state.get_node_property_count(0):
			if state.get_node_property_name(0, i) == &"script":
				return script_for_script(state.get_node_property_value(0, i) as Script)
		state = state.get_base_scene_state()
	return null


## `describe()` of a scene's actions, built from a fresh off-tree instance of the actions script; empty when the scene has none.
static func describe_scene(scene: PackedScene) -> Dictionary:
	var script := script_for_scene(scene)
	if script == null:
		return {}
	return (script.new() as RouteActions).describe()


## One `describe()` entry. `duration` seconds the action runs; `needs_stop` (must sit on a stop); `fires` (releases rounds);
## `ends_route` (finishes the route); `ordnance_tail` seconds its ordnance outlives the action (INF = never ends).
static func entry(duration := 0.0, needs_stop := false, fires := false, ends_route := false, ordnance_tail := 0.0,
		params: Dictionary = {}) -> Dictionary:
	return {
		"duration": duration, "needs_stop": needs_stop, "fires": fires, "ends_route": ends_route,
		"ordnance_tail": ordnance_tail, "params": params,
	}


# --- the interface the follower drives ----------------------------------------------------------------------------------------

func setup(a: Node2D, f: RouteFollower) -> void:
	actor = a
	follower = f


## `{ action: entry() }`. The generic actions every `BaseEnemy` ship has; a family merges its own on top.
func describe() -> Dictionary:
	return {
		&"face_player": entry(1.0, false, false, false, 0.0, {"seconds": 1.0}),
		&"light": entry(0.0, false, false, false, 0.0, {"state": &"OFF"}),
		&"wait": entry(),
	}


## Lint L8's ordnance tail of one cue (Phase 15 t16): seconds the action's ordnance (or the ships it launches) outlives the cue.
## Default: the action's static `describe()` `ordnance_tail` (0 for an unknown action). A launcher whose ships fly the spawn's
## launch routes overrides it, since a static `describe()` cannot know them: [param launch_routes] is the entry's
## `SpawnEntryResource.launch_routes` (StringName -> `EnemyRoute`), [param params] the cue's. Static data only, like `describe()`.
func cue_tail(action: StringName, _params: Dictionary, _launch_routes: Dictionary) -> float:
	var info: Variant = describe().get(action)
	return float((info as Dictionary).get("ordnance_tail", 0.0)) if info is Dictionary else 0.0


## True when the ships [param action] launches are destroyed or removed with their launcher, so lint L15 makes the cue's
## `cue_tail()` end inside the launcher's route. False when nothing is launched or the children outlive it (the Laser Tender's).
func children_die_with_ship(_action: StringName) -> bool:
	return false


## Starts an action. False = refused (an unknown action, a busy one-at-a-time action, no light on the ship): the follower skips
## it and never retries.
func start(action: StringName, params: Dictionary) -> bool:
	match action:
		&"face_player":
			_face_left = maxf(float(params.get("seconds", 1.0)), 0.0)
			_face_active = true
			follower.set_face_player(true)
			return true
		&"light":
			var light := _state_light()
			if light == null:
				return false
			var state: Variant = params.get("state", &"OFF")
			if state is int:
				light.set_state(state)
				return true
			var named: Variant = StateLight.State.get(String(state).to_upper())
			if named == null:
				return false
			light.set_state(named)
			return true
		&"wait":
			return true
	if OS.is_stdout_verbose():
		print("[RouteActions] %s refused unknown action '%s'" % [actor.name if actor != null else "?", action])
	return false


func tick(delta: float) -> void:
	if _face_active:
		_face_left -= delta
		if _face_left <= CLOCK_EPSILON:
			_end_face()


## Stops whatever is running; idempotent. Called on route end, when the actor leaves the tree and at the start of an EMP window.
func cancel() -> void:
	_end_face()


func busy() -> bool:
	return _face_active


## An action that takes over motion returns true here; the follower then writes `override_position()` / `override_rotation()`
## instead of sampling the route (the route clock still advances).
func motion_override() -> bool:
	return false


func override_position(_delta: float) -> Vector2:
	return actor.global_position


func override_rotation() -> float:
	return actor.rotation


# --- helpers every family uses ------------------------------------------------------------------------------------------------

## The player (group `player`), or null.
func player() -> Node2D:
	if actor == null or not actor.is_inside_tree():
		return null
	return actor.get_tree().get_first_node_in_group(&"player") as Node2D


## The player's position plus its `velocity` x `lead_seconds` (when it exposes one). With no player: straight down from the ship.
func aim_point(lead_seconds := 0.0) -> Vector2:
	var p := player()
	if p == null:
		return actor.global_position + Vector2.DOWN
	var at := p.global_position
	if lead_seconds != 0.0 and "velocity" in p:
		at += (p.get("velocity") as Vector2) * lead_seconds
	return at


## The hull centre is inside the shake-free `EnemyWorld.view_rect()`.
func in_view() -> bool:
	if actor == null or not actor.is_inside_tree():
		return false
	return EnemyWorld.view_rect(actor.get_tree()).has_point(actor.global_position)


## `count` directions fanned symmetrically about `dir` across `spread_deg` in total. Fixed, no RNG.
func fan(dir: Vector2, count: int, spread_deg: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if count <= 0:
		return out
	if count == 1:
		out.append(dir)
		return out
	var spread := deg_to_rad(spread_deg)
	for i in count:
		out.append(dir.rotated(-spread * 0.5 + spread * float(i) / float(count - 1)))
	return out


## Releases one round from `pool`: acquire at `from`, set direction, speed and damage. The pool's `acquire()` re-arms the round's
## own `ProjectileLifetime` from its scene (`EnemyBullet.reset()`), so the world-aware lifetime applies unchanged. False with a
## dry pool.
func pool_fire(pool: BulletPool, from: Vector2, dir: Vector2, speed: float, damage: int) -> bool:
	if pool == null:
		return false
	var bullet := pool.acquire(from)
	if bullet == null:
		return false
	if bullet.has_method(&"set_direction"):
		bullet.call(&"set_direction", dir)
	if "speed" in bullet:
		bullet.set("speed", speed)
	var hit_box := bullet.get_node_or_null("HitBox")
	if hit_box != null and "damage" in hit_box:
		hit_box.set("damage", damage)
	return true


## The compiled launch route the spawn carries under `name` (points relative to the launch point), or null (logged when verbose).
func launch_route(route_name: StringName) -> EnemyRoute:
	var found: Variant = follower.launch_routes.get(route_name) if follower != null else null
	if found is EnemyRoute:
		return found
	if OS.is_stdout_verbose():
		print("[RouteActions] no launch route '%s' on %s" % [route_name, actor.name if actor != null else "?"])
	return null


## The live ship spawned under `spawn_name` by the `WaveManager` that spawned this one (`WaveManager.live_spawn()`: a mirrored copy is
## `<name>_m`, train member k `<name>_t<k>`), or null: no such ship alive, or no manager (a follower built by hand; logged when verbose).
func live_spawn(spawn_name: StringName) -> Node:
	var manager: Variant = follower.get(&"wave_manager") if follower != null and is_instance_valid(follower) else null
	if manager == null or not is_instance_valid(manager):
		if OS.is_stdout_verbose():
			print("[RouteActions] %s has no WaveManager to find '%s'" % [actor.name if actor != null else "?", spawn_name])
		return null
	return (manager as WaveManager).live_spawn(spawn_name)


# --- internals ------------------------------------------------------------------------------------------------------------------

func _state_light() -> StateLight:
	if actor == null:
		return null
	for c in actor.get_children():
		if c is StateLight:
			return c
	return null


func _end_face() -> void:
	if not _face_active:
		return
	_face_active = false
	_face_left = 0.0
	if follower != null and is_instance_valid(follower):
		follower.set_face_player(false)

class_name WaveManager
extends Node

signal wave_triggered(wave_index: int)
signal waves_complete
## Emitted at the start of load_section() before any new waves are processed.
## ScoreTracker listens to this to clear the per-wave tally table so that
## wave indices from different sections don't collide.
signal section_loaded

## Emitted at the end of _spawn_ship() after add_child. Lets ScoreTracker
## attach per-wave bookkeeping to each spawned enemy.
signal enemy_spawned(enemy: Node, wave_index: int)

## Where spawned ships live. Joins `BulletPool.CONTAINER_GROUP`, so a shooter's pool resolves it by group (Phase 15 t24).
@export var enemy_container: Node2D:
	set(value):
		enemy_container = value
		if value != null:
			value.add_to_group(BulletPool.CONTAINER_GROUP)

## The level's seed (Phase 15 t5, epic plan §2.6): every spawned node with a `Brain` child that has an `rng_seed`, or an
## `rng_seed` property itself, gets `spawn_seed(level_seed, section, wave, entry, slot)` before `add_child()`, so the same
## level spawns the same machines on every run. A node that spawns brained members itself forwards `member_seed()`.
@export var level_seed: int = 0x5EED15

## Tracks the wave currently being processed in _trigger_wave so spawn
## callbacks can stamp the wave index on each enemy.
var _current_wave_index: int = -1

# ── Wave registry ─────────────────────────────────────────────────────────────
# Each wave dict:
# {
#   "trigger": float,   — seconds after level start that fires this wave
#   "spawns": Array     — spawn descriptors
# }
#
# Each spawn dict:
# {
#   "ship":                     Dictionary        — must contain "scene": PackedScene
#   "offset":                   Vector2           — camera-relative position offset
#   "delay":                    float             — seconds after wave trigger before this spawn
#   "on_spawned":               Callable          — optional, receives the instantiated node
#   "movement":                 MovementResource  — optional, attaches EnemyPathMover
#   "exit_mode":                EnemyPathMover.ExitMode  — optional, defaults to FREE_ON_SCREEN_EXIT
#   "look_in_moving_direction": bool              — optional, defaults to true
#   "squad_id":                 String            — optional, shared by loose entries in one wave
#   "squad_key":                String            — written by _trigger_wave(), never by callers
#   "route":                    EnemyRoute        — optional (Phase 15 t6): a RouteFollower flies it, `movement` / `offset` are ignored
#   "anchor", "spawn_name", "mirror", "train_count", "train_spacing", "seed_override", "launch_routes" — route entries only
# }
#
# Ships self-configure from their own ShipConfig resource on _ready().
# WaveManager does not apply stats, health, or shooting settings.

var _waves: Array[Dictionary] = []
var _next_wave_index: int = 0
var _time_elapsed: float = 0.0

## Delayed spawns (a `.delay()`, a formation slot's stagger), each `{ "time_left": float, "spawn": Dictionary }`, in the order
## they were triggered. Counted down by `advance()` independently of the section clock: `load_section()` keeps it, so a spawn
## pending across a section boundary still appears on its tick. Phase 15 t5: replaces one `SceneTreeTimer` per delayed spawn.
var _pending: Array[Dictionary] = []
## Counted by `load_section()` (-1 before the first; a wave registered before any section counts as section 0). Seeds only.
var _section_index: int = -1

## A clock edge is reached when what is left is at most this (`x -= delta`, over at `x <= 1e-6`, the project rule).
const CLOCK_EPSILON := 1e-6

## Squad boards, keyed by squad key (String) -> WeakRef(SquadController). The spawn dicts
## themselves never hold a board (docs/plans/cmufs7ek60001nm2x6d0bt2et/3-plan.md §2.4.1) — only
## this map does, and only weakly, so a squad whose members have all died is released even while
## its section is still running. Cleared in load_section().
var _squads: Dictionary = {}

## Live named spawns (`spawn_name` -> WeakRef), per section load (cleared by `load_section()`), pruned on `tree_exited`.
var _named: Dictionary = {}
## Distinguishes the seeds of successive `spawn_now()` calls.
var _now_count := 0

# ── Time-based wave triggering ────────────────────────────────────────────────
#
# Level time advances only on physics ticks (Phase 15 t5): the same level triggers every wave and spawns every delayed ship on
# the same tick at any frame rate. There is no `_process`; an idle frame advances nothing.

func _physics_process(delta: float) -> void:
	advance(delta)


## Advances the level clock by one physics tick (hand-tickable). First the pending delayed spawns count down and the due ones
## spawn, in the order they were triggered; then the section clock advances and every wave whose trigger it reached fires.
func advance(delta: float) -> void:
	_advance_pending(delta)
	_time_elapsed += delta
	while _next_wave_index < _waves.size():
		var wave: Dictionary = _waves[_next_wave_index]
		if float(wave.trigger) - _time_elapsed <= CLOCK_EPSILON:
			_trigger_wave(wave, _next_wave_index)
			_next_wave_index += 1
			if _next_wave_index >= _waves.size():
				waves_complete.emit()
		else:
			break


## Delayed spawns still waiting for their tick (formation slots included).
func pending_count() -> int:
	return _pending.size()


func _advance_pending(delta: float) -> void:
	if _pending.is_empty():
		return
	var due: Array[Dictionary] = []
	var i := 0
	while i < _pending.size():
		var entry: Dictionary = _pending[i]
		entry["time_left"] = float(entry["time_left"]) - delta
		if float(entry["time_left"]) <= CLOCK_EPSILON:
			due.append(entry["spawn"])
			_pending.remove_at(i)
		else:
			i += 1
	for spawn in due:
		_spawn_ship(spawn)

func register_wave(trigger_time: float, spawns: Array) -> void:
	_waves.append({"trigger": trigger_time, "spawns": spawns})

## Loads all waves from a LevelResource. Call this from a level node's _ready()
## as a replacement for manual register_wave() calls.
func load_level(level: LevelResource) -> void:
	for wave: WaveResource in level.waves:
		var spawns: Array = []
		for entry: SpawnEntryResource in wave.entries:
			spawns.append(_entry_to_dict(entry))
		register_wave(wave.trigger_time, spawns)
	_trace("[WaveManager] Loaded '%s' — %d waves" % [level.level_name, level.waves.size()])

## Clears current waves and loads a new batch with a reset clock.
## Call this when LevelDirector advances to a new section.
## trigger_time on each WaveResource is SECTION-RELATIVE.
func load_section(waves: Array[WaveResource]) -> void:
	_waves.clear()
	_next_wave_index = 0
	_time_elapsed    = 0.0
	_squads.clear()
	_named.clear()
	_section_index  += 1
	## `_pending` is kept on purpose: a delayed spawn triggered in the last section still appears on its tick (today's
	## `SceneTreeTimer` outlived a load too). The clock keeps running after the last wave, so physics processing stays on.
	for wave: WaveResource in waves:
		var spawns: Array = []
		for entry: SpawnEntryResource in wave.entries:
			spawns.append(_entry_to_dict(entry))
		_waves.append({"trigger": wave.trigger_time, "spawns": spawns})
	_trace("[WaveManager] Loaded section — %d waves" % _waves.size())
	## Notify listeners (e.g. ScoreTracker) that a new section is starting so
	## they can clear state that is keyed by wave_index.  Emit BEFORE the new
	## waves are processed so listeners reset before any enemy_spawned fires.
	section_loaded.emit()

## Converts a SpawnEntryResource to the Dictionary format _spawn_ship() understands.
func _entry_to_dict(entry: SpawnEntryResource) -> Dictionary:
	var d: Dictionary = {
		"ship": {"scene": entry.ship_scene},
		"offset": entry.base_offset,
		"delay": entry.spawn_delay,
		"movement": entry.movement,
		"exit_mode": entry.exit_mode,
		"exit_time": entry.exit_time,
		"look_in_moving_direction": entry.look_in_moving_direction,
		"look_angle": entry.look_angle,
		"squad_id": String(entry.squad_id),
	}
	if entry.formation:
		d["formation"] = entry.formation
	if entry.is_route_entry():
		d["route"] = entry.route
		d["anchor"] = entry.anchor
		d["spawn_name"] = entry.spawn_name
		d["mirror"] = entry.mirror
		d["train_count"] = entry.train_count
		d["train_spacing"] = entry.train_spacing
		d["seed_override"] = entry.rng_seed
		d["launch_routes"] = entry.launch_routes
	if not entry.initial_props.is_empty():
		# Convert initial_props dict to on_spawned Callable
		var props: Dictionary = entry.initial_props.duplicate()
		d["on_spawned"] = func(e: Node) -> void:
			for key: String in props:
				e.set(key, props[key])
	return d

func _trigger_wave(wave: Dictionary, index: int) -> void:
	_trace("[Wave %d] TRIGGERED at %.1fs — %d spawns" % [index, _time_elapsed, wave.spawns.size()])
	wave_triggered.emit(index)
	_current_wave_index = index
	for spawn_index in wave.spawns.size():
		var spawn: Dictionary = wave.spawns[spawn_index]
		# The squad key (docs/plans/cmufs7ek60001nm2x6d0bt2et/3-plan.md §2.4.1) is computed once
		# per spawn entry, BEFORE formation expansion, so every slot a formation expands into
		# shares it automatically. A loose entry's own squad() id is shared across entries that
		# ask for it; a loose entry with no id falls back to its own index, which no other entry
		# in this wave can share, giving it a squad of one.
		var squad_id: String = spawn.get("squad_id", "")
		var squad_key: String = "%d:%s" % [index, squad_id if not squad_id.is_empty() else str(spawn_index)]
		# Stamp the wave index and squad key on each expanded entry so the deferred
		# spawn callable (delayed by .delay()) knows which wave/squad it belongs
		# to even after _current_wave_index advances to a later wave.
		var slot := 0
		for slot_entry in _expand_formation(spawn):
			# A route entry fans out again into its train members and mirrored copies; every copy is its own seed slot.
			for entry in _expand_copies(slot_entry):
				entry["wave_index"] = index
				entry["squad_key"] = squad_key
				entry["rng_seed"] = spawn_seed(level_seed, maxi(_section_index, 0), index, spawn_index, slot)
				if int(entry.get("seed_override", 0)) != 0:
					entry["rng_seed"] = member_seed(int(entry["seed_override"]), slot)
				slot += 1
				_spawn_with_delay(entry, maxf(_time_elapsed - float(wave.trigger), 0.0))

## Expands a spawn dict that has a "formation" key into one dict per slot.
## Slots add their offset to the entry's base offset and their delay to the base delay.
## If no formation is present, returns [spawn] unchanged.
func _expand_formation(spawn: Dictionary) -> Array:
	if not spawn.has("formation"):
		return [spawn]
	var formation: FormationResource = spawn["formation"] as FormationResource
	if not formation:
		return [spawn]
	var slots: Array = formation.compute_slots()
	# Direct typed assignment — 'as Vector2' is invalid on built-in value types in GDScript 4.
	var base_offset: Vector2 = spawn.get("offset", Vector2.ZERO)
	var base_delay: float = spawn.get("delay", 0.0)
	var expanded: Array = []
	for slot: FormationResource.FormationSlot in slots:
		# Shallow duplicate is intentional: MovementResource is pure data with no mutable runtime
		# state — all expanded slots sharing the same resource reference is safe.
		var entry: Dictionary = spawn.duplicate()
		entry["offset"] = base_offset + slot.offset
		entry["delay"] = base_delay + slot.delay
		entry.erase("formation")
		# The one place a formation (design units) meets WORLD_SCALE: a route is view pixels, so each slot's route moves by
		# the slot offset x 2 (plan §2.7). `launch_routes` are relative to the launch point and do not move.
		if entry.get("route") is EnemyRoute:
			entry["route"] = (entry["route"] as EnemyRoute).translated(slot.offset * ArenaCamera.WORLD_SCALE)
		expanded.append(entry)
	return expanded


## Fans a route entry out into its train members (`train_count` ships `train_spacing` s apart, same route) and, for each, a
## mirrored copy (`route.mirrored()`, launch routes `mirrored(0.0)`) when `mirror` is set. Names: the slot's own name, `_t<k>`
## for train member k > 0, `_m` for a mirror (`<name>_t1_m`). Any other entry is returned as it is (one copy, today's path).
func _expand_copies(entry: Dictionary) -> Array:
	var route := entry.get("route") as EnemyRoute
	if route == null:
		return [entry]
	var out: Array = []
	var base_name := String(entry.get("spawn_name", &""))
	var base_delay: float = entry.get("delay", 0.0)
	var spacing: float = entry.get("train_spacing", 0.0)
	for k in maxi(int(entry.get("train_count", 1)), 1):
		var member: Dictionary = entry.duplicate()
		member["delay"] = base_delay + float(k) * spacing
		var member_name := base_name
		if not member_name.is_empty() and k > 0:
			member_name += "_t%d" % k
		member["spawn_name"] = StringName(member_name)
		out.append(member)
		if entry.get("mirror", false):
			var twin: Dictionary = member.duplicate()
			twin["route"] = route.mirrored()
			var launches: Dictionary = {}
			for key in entry.get("launch_routes", {}):
				var lr := entry["launch_routes"][key] as EnemyRoute
				launches[key] = lr.mirrored(0.0) if lr != null else null
			twin["launch_routes"] = launches
			twin["mirror"] = false
			twin["spawn_name"] = StringName(member_name + "_m") if not member_name.is_empty() else &""
			out.append(twin)
	return out

## A spawn with no delay spawns now; a delayed one joins `_pending`. Its wait is the delay less the trigger tick's overshoot
## (the section time already past the wave's trigger), so it lands on the first tick at which section time reaches
## trigger + delay whatever the tick length; one whose overshoot already covers its delay spawns now.
func _spawn_with_delay(spawn: Dictionary, overshoot: float = 0.0) -> void:
	var delay: float = spawn.get("delay", 0.0)
	if delay > 0.0:
		var left := delay - overshoot
		if left > CLOCK_EPSILON:
			_pending.append({"time_left": left, "spawn": spawn})
			return
	_spawn_ship(spawn)


# ── Seeds and the spawn anchor (static, Phase 15 t5) ──────────────────────────

## The seed of one spawned ship: `hash([level_seed, section, wave, entry, slot]) & 0x7FFFFFFF`, never 0 (0 means "randomize").
static func spawn_seed(seed_of_level: int, section: int, wave: int, entry: int, slot: int) -> int:
	return _nonzero(hash([seed_of_level, section, wave, entry, slot]) & 0x7FFFFFFF)


## The forwarding rule for a node that spawns brained members itself (a turret group, later bays, hangars and splits):
## `hash([parent_seed, member_index]) & 0x7FFFFFFF`, never 0.
static func member_seed(parent_seed: int, member_index: int) -> int:
	return _nonzero(hash([parent_seed, member_index]) & 0x7FFFFFFF)


## Writes `value` to `node`'s `Brain` child when that child has an `rng_seed`, and to `node` itself when it has one. Call it
## before the node's `add_child()` (a brain reads its seed in `_ready()`).
static func stamp_seed(node: Node, value: int) -> void:
	if node == null:
		return
	var brain := node.get_node_or_null(^"Brain")
	if brain != null and "rng_seed" in brain:
		brain.set(&"rng_seed", value)
	if "rng_seed" in node:
		node.set(&"rng_seed", value)


static func _nonzero(value: int) -> int:
	return 1 if value == 0 else value


## Where a design-space offset (640 x 360 units, scaled by `ArenaCamera.WORLD_SCALE`) lands in the world: the active camera's
## position plus its pan, **shake excluded** (`AssaultFrame.view_offset()`: `ArenaCamera.follow_offset()`, or a plain
## `Camera2D.offset`). `world_anchored_x` drops the pan's x part. With no camera, the bare scaled offset.
static func spawn_position(tree: SceneTree, design_offset: Vector2, world_anchored_x := false) -> Vector2:
	var scaled := design_offset * ArenaCamera.WORLD_SCALE
	var cam := AssaultFrame.camera(tree)
	if cam == null:
		return scaled
	var pan := AssaultFrame.view_offset(cam)
	if world_anchored_x:
		pan.x = 0.0
	return cam.global_position + pan + scaled

# ── Spawning ──────────────────────────────────────────────────────────────────

## Spawns one entry dict at once through the normal path (container, seed, follower, `enemy_spawned`) and returns the ship, or
## null when nothing spawned (no camera, no scene). The director's bonus drone and the launchers use it. Formation, mirror and
## train are not expanded here (one dict = one ship); a dict with no `rng_seed` gets a derived one, distinct per call.
func spawn_now(spawn: Dictionary, wave_index: int = -1) -> Node:
	var d: Dictionary = spawn.duplicate()
	d["wave_index"] = wave_index
	if int(d.get("rng_seed", 0)) == 0:
		d["rng_seed"] = spawn_seed(level_seed, maxi(_section_index, 0), wave_index, -1, _now_count)
		_now_count += 1
	return _spawn_ship(d)


## The live ship spawned under `spawn_name` in this section (a route entry's `spawn_name`, `<name>_m` for a mirror, `<name>_t<k>` for
## train member k), or null when there is none, it was freed, or it is dying. An action finds its partner through it.
func live_spawn(spawn_name: StringName) -> Node:
	var ref: WeakRef = _named.get(spawn_name)
	if ref == null:
		return null
	var node := ref.get_ref() as Node
	if node == null or node.is_queued_for_deletion() or not node.is_inside_tree():
		return null
	return node


func _register_named(entity: Node, spawn_name: StringName) -> void:
	_named[spawn_name] = weakref(entity)
	entity.set_meta(&"spawn_name", spawn_name)
	entity.tree_exited.connect(func() -> void:
		var ref: WeakRef = _named.get(spawn_name)
		if ref != null and ref.get_ref() == entity:
			_named.erase(spawn_name),
		CONNECT_ONE_SHOT)


func _spawn_ship(spawn: Dictionary) -> Node:
	if not is_inside_tree() or not AssaultFrame.has_camera(get_tree()):
		return null

	# Resolve scene from ship dict
	var ship_dict: Dictionary = spawn.get("ship", {})
	var scene: PackedScene = ship_dict.get("scene") as PackedScene
	if not scene:
		return null

	# Position: offset from the camera's CURRENT view, not its resting position. `cam.global_position`
	# is pinned at the level origin forever (arena_camera.gd:5-12) — all panning happens through
	# `cam.offset` — so a spawn meant to land just off the visible edge has to add the pan, or a panned
	# player can see it appear. The pan is read without camera shake (`spawn_position()`).
	# A route entry starts at its route's point 0 in the anchored frame (`base_offset` is ignored, plan §2.7).
	var route := spawn.get("route") as EnemyRoute
	var anchor: AssaultFrame.RouteSpawnAnchor = spawn.get("anchor", AssaultFrame.RouteSpawnAnchor.VIEW_AT_SPAWN)
	var spawn_pos: Vector2
	if route != null and route.curve != null and route.curve.point_count > 0:
		spawn_pos = AssaultFrame.origin(get_tree(), anchor) + route.curve.get_point_position(0)
	else:
		route = null
		spawn_pos = spawn_position(get_tree(), spawn.get("offset", Vector2.ZERO))

	var entity: Node = scene.instantiate()
	entity.global_position = spawn_pos

	# The level seed, before on_spawned (an explicit prop wins) and before add_child (a brain reads it in _ready()).
	if int(spawn.get("rng_seed", 0)) != 0:
		stamp_seed(entity, int(spawn["rng_seed"]))

	# Apply initial props BEFORE add_child so values are readable during _ready().
	if spawn.has("on_spawned"):
		spawn.on_spawned.call(entity)

	# Same window as on_spawned: set BEFORE add_child so the squad is readable during _ready().
	# Duck-typed through `in` — an entity with no "squad" property (most non-drone spawns) ignores
	# this entirely (§2.4.1).
	if spawn.has("squad_key") and "squad" in entity:
		entity.set("squad", _resolve_squad(spawn["squad_key"]))

	# The follower goes in before the ship does (it awaits the ship's `ready`), so the route is fixed on the spawn tick.
	if route != null:
		var follower := RouteFollower.new()
		follower.name = &"RouteFollower"
		follower.route = route
		follower.anchor = anchor
		follower.overrun = bool(spawn.get("overrun", true))
		follower.launch_routes = (spawn.get("launch_routes", {}) as Dictionary).duplicate()
		follower.wave_manager = self
		entity.add_child(follower)

	enemy_container.add_child(entity)
	var spawn_name := StringName(spawn.get("spawn_name", &""))
	if route != null and spawn_name != &"":
		_register_named(entity, spawn_name)
	_trace("[Spawn] %s at (%.0f, %.0f)" % [scene.resource_path.get_file(), spawn_pos.x, spawn_pos.y])

	# Announce the spawn for ScoreTracker / other systems that need to
	# associate this enemy with the wave that produced it.
	var wave_idx: int = spawn.get("wave_index", _current_wave_index)
	enemy_spawned.emit(entity, wave_idx)

	# A route ship never gets a path mover: the follower is its only motion writer.
	if route != null:
		return entity

	# Attach movement controller only when a real MovementResource was supplied.
	# _entry_to_dict always writes "movement" into the dict (even as null), so
	# checking spawn.has("movement") alone is not enough — we must also verify
	# the value is a valid resource, otherwise EnemyPathMover._ready() would
	# call set_physics_process(false) on the actor and kill its AI.
	if spawn.get("movement") is MovementResource:
		var mover := EnemyPathMover.new()
		mover.movement = spawn["movement"] as MovementResource
		if spawn.has("exit_mode"):
			mover.exit_mode = spawn["exit_mode"]
		if spawn.has("exit_time"):
			mover.exit_time = spawn["exit_time"]
		if spawn.has("look_in_moving_direction"):
			mover.look_in_moving_direction = spawn["look_in_moving_direction"]  # bool — direct assignment
		if spawn.has("look_angle"):
			mover.look_angle = spawn["look_angle"]
		entity.add_child(mover)
	return entity


## Reuses the live board for `key`, or replaces a dead/missing one with a new board. The map holds
## only a WeakRef, so a squad whose members have all died is released even while this section is
## still running — nothing here keeps a board alive on its own.
func _resolve_squad(key: String) -> SquadController:
	if _squads.has(key):
		var board: SquadController = (_squads[key] as WeakRef).get_ref()
		if board != null:
			return board
	var board := SquadController.new()
	_squads[key] = weakref(board)
	return board


## Off unless Godot was started with `--verbose` — fires once per spawned enemy, which is
## several lines a second in a dense wave.
func _trace(message: String) -> void:
	if OS.is_stdout_verbose():
		print(message)

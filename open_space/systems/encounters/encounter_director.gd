## The Open Space spawner: it owns every encounter of the sector and ticks their group rules
## (docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.8, §2.9). `SectorHub` builds it in `_ready()` as a child of the hub
## (never of `EnemyContainer`), calls `setup()`, then `spawn_ambient()` with `EncounterCatalog.hub_ambient()`.
##
## Ships live flat in the container; an encounter is a registry of them. **Runtime children** (§2.9), first match wins:
## (1) **capture**: an orphan announced on `EventBus.enemy_spawned_orphan` while the director is inside its own spawn call
## (`_with_capture()`) belongs to that encounter: the twin pair's two drones; every later spawn path (dynamic, respawn, the
## Salvage event) goes through `_with_capture()` too; (2) `EventBus.boss_escort_spawned(escort, boss)` -> the boss's encounter;
## (3) an orphan with meta `LAUNCHED_BY_META` -> its launcher's encounter (carrier hangar payloads, a tender's twin pair);
## (4) anything else (asteroid shards, turret-group members, fence posts) is ignored.
##
## Clocks: `tick(delta)` is the public clock, called from `_physics_process` unless `manual_tick`. Open Space only:
## `tick()` returns at once while an `ArenaCamera` is in the tree (Assault), and `spawn_ambient()` is only ever called by
## the hub. Single writer: it sets `global_position` only before `add_child()` and brain fields only before the first tick.
class_name EncounterDirector
extends Node

## Meta a launcher sets on a child it announces on `enemy_spawned_orphan`, naming itself (route 3).
const LAUNCHED_BY_META := &"launched_by"

## Tests tick it by hand.
@export var manual_tick: bool = false
@export var dynamic_enabled: bool = true
## The dynamic / respawn / event stream; 0 = randomize. The ambient spawn draws from `patrol_seed` only.
@export var encounter_seed: int = 0

## The hub centre: every member's no-search disc is centred here.
var origin: Vector2 = Vector2.ZERO

var _container: Node2D
var _reward_parent: Node2D
var _encounters: Array[Encounter] = []
## The encounter whose spawn call is running (null outside one): every orphan announced meanwhile is adopted by it.
var _capturing: Encounter = null
var _rng := RandomNumberGenerator.new()


func setup(container: Node2D, reward_parent: Node2D, p_origin: Vector2 = Vector2.ZERO) -> void:
	_container = container
	_reward_parent = reward_parent
	origin = p_origin
	if encounter_seed != 0:
		_rng.seed = encounter_seed
	else:
		_rng.randomize()
	if not EventBus.enemy_spawned_orphan.is_connected(_on_orphan):
		EventBus.enemy_spawned_orphan.connect(_on_orphan)
	if not EventBus.boss_escort_spawned.is_connected(_on_escort):
		EventBus.boss_escort_spawned.connect(_on_escort)


func _exit_tree() -> void:
	_disconnect()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_disconnect()


func _physics_process(delta: float) -> void:
	if not manual_tick:
		tick(delta)


## Synchronous, frame 0: reproduces the hub's ambient spawn exactly. One rng seeded with [param patrol_seed] (randomized
## when 0); every entry of every definition is visited in ascending `order`, each ship seeded with `_next_seed()` before
## `add_child()`, so the draws and the container order are the hub's own.
func spawn_ambient(defs: Array[EncounterDefinition], patrol_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	if patrol_seed != 0:
		rng.seed = patrol_seed
	else:
		rng.randomize()
	var jobs: Array = []
	for def: EncounterDefinition in defs:
		var enc := Encounter.new(def, def.anchor, origin)
		_encounters.append(enc)
		for entry: EncounterEntry in def.entries:
			jobs.append([entry.order, enc, entry])
	jobs.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	var squads: Dictionary = {}
	var slots: Dictionary = {}
	for job: Array in jobs:
		_spawn_ambient_entry(job[1], job[2], rng, squads, slots)


func tick(delta: float) -> void:
	if not is_inside_tree() or EnemyWorld.arena(get_tree()) != null:
		return
	var player := TargetInfo.player(get_tree())
	for enc: Encounter in _encounters:
		enc.tick(delta, player)


func encounters() -> Array[Encounter]:
	return _encounters.duplicate()


## The encounter [param node] is a member of, or null.
func encounter_of(node: Node) -> Encounter:
	if node == null or not is_instance_valid(node):
		return null
	for enc: Encounter in _encounters:
		if enc.has_member(node):
			return enc
	return null


func _spawn_ambient_entry(enc: Encounter, entry: EncounterEntry, rng: RandomNumberGenerator, squads: Dictionary,
		slots: Dictionary) -> void:
	var def := enc.definition
	if EncounterCatalog.is_twin_spawn(entry.scene):
		for i: int in entry.count:
			var spawner := entry.scene.instantiate() as TwinLaserPairSpawn
			spawner.global_position = enc.anchor
			spawner.rng_seed = _next_seed(rng)
			_container.add_child(spawner)
			# Its own deferred call is then a no-op; the drones it announces are captured (route 1).
			_with_capture(enc, spawner.spawn_pair)
		return
	var squad: SquadController = null
	if entry.squad != &"":
		var key := "%d:%s" % [enc.get_instance_id(), entry.squad]
		if not squads.has(key):
			squads[key] = SquadController.new()
		squad = squads[key]
	for i: int in entry.count:
		var node := entry.scene.instantiate() as Node2D
		node.global_position = enc.anchor
		var slot: int = slots.get(enc, 0)
		slots[enc] = slot + 1
		var tether := EncounterCatalog.tether_for(entry.scene.resource_path, enc, slot, def.member_count())
		var brain := node.get_node_or_null("Brain")
		if brain != null:
			brain.set(&"rng_seed", _next_seed(rng))
			brain.set(&"patrol_anchor", enc.anchor)
			brain.set(&"tether", tether)
		if squad != null:
			node.set(&"squad", squad)
		_container.add_child(node)
		enc.add_member(node, tether, false)


## Runs [param spawn] with [param enc] capturing: every orphan announced meanwhile is adopted by it.
func _with_capture(enc: Encounter, spawn: Callable) -> void:
	var outer := _capturing
	_capturing = enc
	spawn.call()
	_capturing = outer


func _on_orphan(enemy: Node) -> void:
	if _capturing != null:
		_adopt(enemy, _capturing)
		return
	if enemy == null or not is_instance_valid(enemy) or not enemy.has_meta(LAUNCHED_BY_META):
		return
	var launcher: Variant = enemy.get_meta(LAUNCHED_BY_META)
	# A freed launcher is a freed instance: `is_instance_valid()` first, a type test on it would error.
	if typeof(launcher) == TYPE_OBJECT and is_instance_valid(launcher) and launcher is Node:
		var enc := encounter_of(launcher)
		if enc != null:
			_adopt(enemy, enc)


func _on_escort(escort: Node, boss: Node) -> void:
	if escort == null or not is_instance_valid(escort):
		return
	var enc := encounter_of(boss)
	if enc != null:
		_adopt(escort, enc)


## An adopted child joins before its first tick: the encounter anchor, its own `tether_for()` tether (one slot, never
## inbound: a `start_engaged` child enters COMBAT through `force_combat()`).
func _adopt(enemy: Node, enc: Encounter) -> void:
	var node := enemy as Node2D
	if node == null or enc.has_member(node):
		return
	var tether := EncounterCatalog.tether_for(node.scene_file_path, enc, 0, 1)
	tether.engage_on_spawn = false
	var brain := node.get_node_or_null("Brain")
	if brain != null:
		brain.set(&"patrol_anchor", enc.anchor)
		brain.set(&"tether", tether)
	enc.add_member(node, tether, true)


func _disconnect() -> void:
	if EventBus.enemy_spawned_orphan.is_connected(_on_orphan):
		EventBus.enemy_spawned_orphan.disconnect(_on_orphan)
	if EventBus.boss_escort_spawned.is_connected(_on_escort):
		EventBus.boss_escort_spawned.disconnect(_on_escort)


## A nonzero seed: 0 means "randomize" to `EnemyBrain._ready()`, which would silently un-seed the one draw in 2^32 that
## lands on it.
func _next_seed(rng: RandomNumberGenerator) -> int:
	var s := rng.randi()
	return s if s != 0 else 1

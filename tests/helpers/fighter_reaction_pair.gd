## A fighter pair spawned by a real `EncounterDirector.spawn_at()` into an Open Space harness world, hand-ticked, with the §42 player script
## (Phase 14 t4, docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md §2.4 rows 15 / 17, and the `REACTION_HOLD` calibration).
##
## No `class_name`: test-only, like every other `tests/helpers/` fixture. Preload it:
##     const PAIR := preload("res://tests/helpers/fighter_reaction_pair.gd")
##     var pair = PAIR.make(self, layout)
##
## The definition is built like the catalog's `_dynamic()` entries: two fighters, squad key `fighters`, `engage_on_spawn`, the shared
## `track_grace` 2.0 and `search_seconds` 5.0, so each fighter's `AnchorIdle` can lose the player and search. The encounter is the one
## the director built: its `comms` channel, its sensors (the boost edge) and its flush are the real ones.
extends RefCounted

const HARNESS := preload("res://tests/helpers/enemy_ai_harness.gd")
const DT := 1.0 / 60.0
const PLAYER_START := Vector2(3000.0, 0.0)
## The anchor's distance from the player and the three layouts' bearings (deg).
const ANCHOR_DISTANCE := 1300.0
const LAYOUT_DEG: Array[float] = [0.0, 50.0, -50.0]
const SEED := 7

var harness: RefCounted
var director: EncounterDirector
var encounter: Encounter
var player: CharacterBody2D
var fighters: Array[Fighter] = []
## Every other member (the support ship of `make(..., true)`), hand-ticked with the fighters.
var others: Array[Node2D] = []
var t: float = 0.0
var tick_count: int = 0
## Per fighter: { latches: Array[Dictionary], was: bool }.
var traces: Array[Dictionary] = []
## The run time the boost sensor first reported a boost (-1 before).
var boost_t: float = -1.0

# The §42 script state.
var _script_boost_at: float = 3.0
var _script_turn_back: float = 4.0
var _script_started: float = -1.0
var _script_h: Vector2 = Vector2.ZERO


static func definition(with_support: bool = false) -> EncounterDefinition:
	var def := EncounterDefinition.new()
	def.id = &"fighter_reactions_pair"
	def.kind = EncounterDefinition.Kind.DYNAMIC
	var entry := EncounterEntry.new(load(EncounterCatalog.FIGHTER) as PackedScene, 2, &"fighters", -1)
	entry.relative_to = SpawnPlacement.RelativeTo.ANCHOR
	entry.distance = 160.0
	entry.spread_deg = EncounterCatalog.ANCHOR_ENTRY_SPREAD_DEG
	def.entries.append(entry)
	if with_support:  # Phase 14 t7: the formation's linchpin (a kill breaks it)
		var sup := EncounterEntry.new(load(EncounterCatalog.SUPPORT_SHIP) as PackedScene, 1, &"", -1)
		sup.relative_to = SpawnPlacement.RelativeTo.ANCHOR
		sup.distance = 160.0
		sup.spread_deg = EncounterCatalog.ANCHOR_ENTRY_SPREAD_DEG
		def.entries.append(sup)
	def.leash_radius = EncounterCatalog.leash_for(def.scenes())
	def.track_grace = EncounterCatalog.TRACK_GRACE
	def.search_seconds = EncounterCatalog.SEARCH_SECONDS
	def.engage_on_spawn = true
	return def


## Builds the world under [param host] and spawns the pair at [param layout] (0-2). With [param comms] false the encounter's channel is
## dropped (the comms-null control); the pair is the same either way. [param support] adds a Support Ship to the encounter.
static func make(host: Node, layout: int, comms: bool = true, support: bool = false) -> RefCounted:
	var pair: RefCounted = (load("res://tests/helpers/fighter_reaction_pair.gd") as GDScript).new()
	pair.build(host, layout, comms, support)
	return pair


func build(host: Node, layout: int, comms: bool, support: bool = false) -> void:
	harness = HARNESS.open_space()
	host.add_child(harness.root)
	player = harness.player
	player.global_position = PLAYER_START
	var container := Node2D.new()
	container.name = "EnemyContainer"
	harness.root.add_child(container)
	director = EncounterDirector.new()
	director.manual_tick = true
	director.dynamic_enabled = false
	director.encounter_seed = SEED
	director.comms_enabled = comms
	harness.root.add_child(director)
	director.setup(container, harness.root)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var anchor := PLAYER_START + Vector2.RIGHT.rotated(deg_to_rad(LAYOUT_DEG[layout])) * ANCHOR_DISTANCE
	encounter = director.spawn_at(definition(support), anchor, rng)
	for m: Node2D in encounter.live_members():
		m.set_physics_process(false)
		(m as CollisionObject2D).collision_mask = 0
		if m is Fighter:
			fighters.append(m as Fighter)
			traces.append({"latches": [], "was": false})
		else:
			others.append(m)


func root() -> Node:
	return harness.root


func brain(k: int) -> FighterBrain:
	return fighters[k].get_node("Brain") as FighterBrain


func alive(k: int) -> bool:
	return is_instance_valid(fighters[k]) and not fighters[k].is_queued_for_deletion()


func lifecycle(k: int) -> int:
	var idle := brain(k).anchor_idle
	return -1 if idle == null else idle.lifecycle()


func centroid() -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for k in fighters.size():
		if alive(k):
			sum += fighters[k].global_position
			n += 1
	return sum / float(maxi(n, 1))


## The §42 player: holds until `boost_at` and the encounter is engaged, then boosts H x 700 px/s for 1.5 s and H x 420 px/s for 1.0 s
## (H perpendicular to player -> squad), turns back -H x 300 px/s for `turn_back` s and holds still for good.
func script_42(boost_at: float, turn_back: float) -> void:
	_script_boost_at = boost_at
	_script_turn_back = turn_back


func _player_velocity() -> Vector2:
	if _script_started < 0.0:
		if t >= _script_boost_at and encounter.engaged():
			_script_started = t
			var to_squad := centroid() - player.global_position
			_script_h = to_squad.normalized().rotated(PI / 2.0) if to_squad.length() > 1.0 else Vector2.UP
		else:
			return Vector2.ZERO
	var e := t - _script_started
	if e < 1.5:
		return _script_h * 700.0
	if e < 2.5:
		return _script_h * 420.0
	if e < 2.5 + _script_turn_back:
		return -_script_h * 300.0
	return Vector2.ZERO


## One tick: the player (the §42 script unless [param velocity] is given), every live fighter, then the director (which flushes the channel).
func step(velocity: Variant = null) -> void:
	player.velocity = _player_velocity() if velocity == null else (velocity as Vector2)
	player.global_position += player.velocity * DT
	tick_count += 1
	t += DT
	for k in fighters.size():
		if not alive(k):
			continue
		var f := fighters[k]
		var before := f.global_position
		f._physics_process(DT)
		f.global_position = before + f.velocity * DT
		var b := brain(k)
		var tr: Dictionary = traces[k]
		if b._latched and not tr.was:
			(tr.latches as Array).append({"t": t, "kind": b.pass_kind, "lead": b._lead, "breach": b.latch_was_breach,
					"skipped": b.latch_skipped_slot, "flown": b.reactions_flown})
		tr.was = b._latched
		_recycle(f)
	for o in others:
		if is_instance_valid(o) and not o.is_queued_for_deletion():
			var o_before := o.global_position
			o._physics_process(DT)
			(o as CharacterBody2D).global_position = o_before + (o as CharacterBody2D).velocity * DT
	director.tick(DT)
	if boost_t < 0.0 and encounter.comms != null and encounter.comms.boost_started_at > -INF:
		boost_t = t


func _recycle(f: Fighter) -> void:
	for pool_name in ["AimedPool", "ForwardPool"]:
		var pool := f.get_node(pool_name) as BulletPool
		for bullet in pool._active.duplicate():
			pool._recycle(bullet)


func free_world() -> void:
	var r: Node = harness.root
	if r.get_parent() != null:
		r.get_parent().remove_child(r)
	r.free()

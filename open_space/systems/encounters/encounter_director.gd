## The Open Space spawner: it owns every encounter of the sector and ticks their group rules
## (docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.8, §2.9, §2.11). `SectorHub` builds it in `_ready()` as a child of the hub
## (never of `EnemyContainer`), calls `setup()`, then `spawn_ambient()` with `EncounterCatalog.hub_ambient()`.
##
## Ships live flat in the container; an encounter is a registry of them. **Runtime children** (§2.9), first match wins:
## (1) **capture**: an orphan announced on `EventBus.enemy_spawned_orphan` while the director is inside its own spawn call
## (`_with_capture()`) belongs to that encounter: the twin pair's two drones; every later spawn path (dynamic, respawn, the
## Salvage event) goes through `_with_capture()` too; (2) `EventBus.boss_escort_spawned(escort, boss)` -> the boss's encounter;
## (3) an orphan with meta `LAUNCHED_BY_META` -> its launcher's encounter (a tender's twin pair);
## (4) anything else (asteroid shards, turret-group members, fence posts) is ignored.
##
## **Dynamic encounters** (§2.11): `try_spawn(def)` checks the spawn budget (owned / dynamic member caps, concurrency, type caps) and the
## difficulty budget (threat), places the anchor 1200-2000 px from the player through `SpawnPlacement` and calls `spawn_at()`, which
## places every member first, then sizes the instance leash to cover every spawn point and the fight round the player, builds the
## tethers and spawns inside `_with_capture()`. `tick()` runs the pacing clock (`dynamic_enabled` only): the first attempt after 45 s,
## the next 90-150 s after a spawn, a refusal retried after 5 s, a cleared encounter relaxing the clock to at least 40 s. Everything
## dynamic draws from one rng seeded by `encounter_seed`, never from the ambient `patrol_seed` stream.
##
## **Difficulty** (Phase 16 t9, `difficulty()`, read at each use): the one budget and the reinforcement allowance are scaled, the
## dynamic interval is scaled after its draw (the draw count never changes), the first dynamic time is picked at `setup()`, and a new
## encounter's channel takes that level's `react_cooldown` / `claim_slots`. Caps and lifecycle numbers never change. At Normal every
## value is the export or const itself.
##
## Clocks: `tick(delta)` is the public clock, called from `_physics_process` unless `manual_tick`. Open Space only:
## `tick()` returns at once while an `ArenaCamera` is in the tree (Assault), and `spawn_ambient()` is only ever called by
## the hub. Single writer: it sets `global_position` only before `add_child()` and brain fields only before the first tick.
class_name EncounterDirector
extends Node

## Append-only. `PACING` is reserved for a pacing clock that refuses on its own (the Salvage event's cooldown, §2.14): `try_spawn()` never
## returns it, the dynamic clock lives in `tick()`.
enum SpawnResult { SPAWNED, NO_PLAYER, PACING, SAFE_ZONE, CONCURRENCY, LIVE_CAP, TYPE_CAP, THREAT, NO_PLACEMENT, ALREADY_REINFORCED }

## Meta a launcher sets on a child it announces on `enemy_spawned_orphan`, naming itself (route 3).
const LAUNCHED_BY_META := &"launched_by"
const OBJECTIVE_GROUP := &"encounter_objective"
const PLAYER_SPAWN_NODE := "PlayerShip"
## Hazards within this of the player are handed to the placement (candidates lie <= 2000 x 1.25 + 200 pad from it).
const HAZARD_GATHER_RADIUS := 3200.0
const FIRST_DYNAMIC_SECONDS := 45.0
const DYNAMIC_INTERVAL_MIN := 90.0
const DYNAMIC_INTERVAL_MAX := 150.0
const RETRY_SECONDS := 5.0
const RELAX_SECONDS := 40.0
const SALVAGE_INTERVAL_MIN := 120.0
const SALVAGE_INTERVAL_MAX := 200.0
const SALVAGE_RETRY_SECONDS := 10.0
## A broken formation asks for its reinforcement for this long (retrying a refusal every `RETRY_SECONDS`), then gives up (Phase 14 t10).
const REINFORCEMENT_WINDOW := 30.0
const REINFORCE_SEED_SALT := 0x2E1F0C3

## Tests tick it by hand.
@export var manual_tick: bool = false
@export var dynamic_enabled: bool = true
## The dynamic / respawn / event stream; 0 = randomize. The ambient spawn draws from `patrol_seed` only.
@export var encounter_seed: int = 0
## Test seam: the difficulty this director runs at instead of `EnemyDifficulty.current()`; -1 = none. Set before `setup()` for the
## first dynamic time. It does not touch the ships it spawns: they resolve their own.
var difficulty_override: int = -1
## Test-only: false hands no squad channel to anyone (`Encounter.comms` is null and every member's `comms` stays null).
@export var comms_enabled: bool = true
## Threat above `difficulty_budget` a reinforcement may add (the Carrier is 16). The Normal value: see `effective_reinforcement_allowance()`.
@export var reinforcement_allowance: int = 16

@export_group("Spawn budget")
## A dynamic spawn is refused while the player is this near the hub centre (the sector's safe zone) or beyond `sector_radius`.
@export var safe_radius: float = 2000.0
@export var sector_radius: float = 6000.0
## Live owned members, ambient ones included (the first ambient population is exempt: it is never refused).
@export var max_owned_members: int = 48
@export var max_dynamic_encounters: int = 2
@export var max_dynamic_members: int = 12
## Threat points the engaged encounters plus the live dynamic ones may add up to (§2.6). The Normal value: see `effective_budget()`.
@export var difficulty_budget: int = 30

@export_group("Cleanup")
## A dynamic encounter is cleaned after this many seconds of the dwell rule (`Encounter.tick_dwell()`, §2.12).
@export var cleanup_seconds: float = 30.0
## The view floor: the dwell needs the player this far beyond the encounter's reach and every member this far from the player.
@export var view_floor: float = 1200.0

@export_group("Salvage event")
## An EVENT encounter older than this becomes eligible for the cleanup dwell (an unnoticed drone), which then needs `event_cleanup_seconds`.
@export var event_life: float = 90.0
@export var event_cleanup_seconds: float = 10.0

## The hub centre: every member's no-search disc is centred here.
var origin: Vector2 = Vector2.ZERO
## Every MissionTrigger, PickupBase and the player spawn point of `reward_parent`, read once by `setup()`: a placement keeps
## `reach` px clear of each. The player's own position is never in it (a live ship would block the whole 1200-2000 band).
var interactables: Array[Vector2] = []
## The definitions a dynamic roll draws from, by `weight`; `EncounterCatalog.hub_dynamic()` until a caller sets its own.
var dynamic_defs: Array[EncounterDefinition] = []

var _container: Node2D
var _reward_parent: Node2D
var _encounters: Array[Encounter] = []
## The encounter whose spawn call is running (null outside one): every orphan announced meanwhile is adopted by it.
var _capturing: Encounter = null
var _rng := RandomNumberGenerator.new()
var _dynamic_clock: float = FIRST_DYNAMIC_SECONDS
## A definition whose anchor could not be placed: retried as it is, the next time the clock runs out.
var _retry_def: EncounterDefinition = null
## Instance ids of the encounters whose CLEARED has already relaxed the clock.
var _relaxed: Dictionary = {}
## An encounter turned CLEARED since the pacing clock last ran.
var _cleared_pending: bool = false
## The Salvage event's own stream (never the dynamic one: its draws must not move a dynamic seed) and clock.
var _event_rng := RandomNumberGenerator.new()
var _salvage_clock: float = SALVAGE_INTERVAL_MAX
## The reinforcement placement stream (never the dynamic one: no seeded roll moves), seeded `encounter_seed ^ REINFORCE_SEED_SALT`.
var _reinforce_rng := RandomNumberGenerator.new()
## The definition the event clock spawns; `EncounterCatalog.salvage_event()` until a caller sets its own.
var salvage_def: EncounterDefinition = null


func setup(container: Node2D, reward_parent: Node2D, p_origin: Vector2 = Vector2.ZERO) -> void:
	_container = container
	_reward_parent = reward_parent
	origin = p_origin
	interactables = _collect_interactables()
	var level := difficulty()
	_dynamic_clock = FIRST_DYNAMIC_SECONDS if level == EnemyDifficulty.Level.NORMAL \
			else float(EnemyDifficulty.DIRECTOR[&"first_dynamic"][level])
	if encounter_seed != 0:
		_rng.seed = encounter_seed
	else:
		_rng.randomize()
	if encounter_seed != 0:
		_event_rng.seed = encounter_seed ^ 0x5A17A6E
	else:
		_event_rng.randomize()
	if encounter_seed != 0:
		_reinforce_rng.seed = encounter_seed ^ REINFORCE_SEED_SALT
	else:
		_reinforce_rng.randomize()
	_salvage_clock = _event_rng.randf_range(SALVAGE_INTERVAL_MIN, SALVAGE_INTERVAL_MAX)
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
		var enc := _new_encounter(def, def.anchor)
		_encounters.append(enc)
		for entry: EncounterEntry in def.entries:
			jobs.append([entry.order, enc, entry])
	jobs.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	var squads: Dictionary = {}
	var slots: Dictionary = {}
	for job: Array in jobs:
		var enc: Encounter = job[1]
		var entry: EncounterEntry = job[2]
		for i: int in entry.count:
			_spawn_instance(enc, entry, enc.anchor, rng, squads, slots)


func tick(delta: float) -> void:
	if not is_inside_tree() or EnemyWorld.arena(get_tree()) != null:
		return
	var player := TargetInfo.player(get_tree())
	var cruise := _player_cruise()
	for enc: Encounter in _encounters.duplicate():
		enc.tick(delta, player, cruise)
	_tick_reinforcements(delta)
	_tick_cleanup(delta, player)
	_tick_pacing(delta)
	_tick_event(delta)


## The player's cruise speed for the squad channel's boost sensor: the player node's duck-typed `cruise_speed()` when it answers
## one above 0 (the Open Space ship: its `max_speed`), else `SquadComms.DEFAULT_CRUISE`. Read once per director tick.
func _player_cruise() -> float:
	var node := get_tree().get_first_node_in_group(&"player")
	if node != null and node.has_method(&"cruise_speed"):
		var v: Variant = node.call(&"cruise_speed")
		if (v is float or v is int) and float(v) > 0.0:
			return float(v)
	return SquadComms.DEFAULT_CRUISE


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


## Seconds until the next dynamic attempt.
func seconds_until_dynamic() -> float:
	return _dynamic_clock


## The id of the definition waiting for a retry after a NO_PLACEMENT, `&""` when none.
func pending_dynamic_id() -> StringName:
	return _retry_def.id if _retry_def != null else &""


# ── Difficulty ───────────────────────────────────────────────────────────────────────────────────

## The level in force, read at each use, so a Settings change takes effect at the next check.
func difficulty() -> int:
	return difficulty_override if difficulty_override >= 0 else EnemyDifficulty.current()


## `difficulty_budget` at `difficulty()`.
func effective_budget() -> int:
	return _scaled_threat(difficulty_budget)


## `reinforcement_allowance` at `difficulty()`.
func effective_reinforcement_allowance() -> int:
	return _scaled_threat(reinforcement_allowance)


func _scaled_threat(normal: int) -> int:
	var level := difficulty()
	if level == EnemyDifficulty.Level.NORMAL:
		return normal
	return roundi(normal * float(EnemyDifficulty.DIRECTOR[&"budget"][level]))


# ── Budgets ──────────────────────────────────────────────────────────────────────────────────────

## Live members of every encounter, ambient ones included (F4: all owned members count wherever they are).
func owned_count() -> int:
	var n := 0
	for enc: Encounter in _encounters:
		n += enc.live_members().size()
	return n


## Live members of the DYNAMIC encounters.
func dynamic_member_count() -> int:
	var n := 0
	for enc: Encounter in _live_dynamic():
		n += enc.live_members().size()
	return n


## The sum of `threat()` over every engaged encounter, ambient or dynamic.
func engaged_threat() -> int:
	var total := 0
	for enc: Encounter in _encounters:
		if enc.engaged():
			total += enc.threat()
	return total


## The threat a live dynamic encounter holds while it is not (yet) engaged: a spawned encounter counts from the moment it exists.
func dynamic_threat_not_engaged() -> int:
	var total := 0
	for enc: Encounter in _live_dynamic():
		if not enc.engaged():
			total += enc.threat()
	return total


## Spawns [param def] if the budgets allow, else returns the first refusal (checked in this order): no player, the safe zone,
## concurrency, the member caps, a type cap, threat, then the anchor placement. A refusal changes nothing and draws nothing from the
## dynamic stream, except NO_PLACEMENT, whose placement draws are spent.
func try_spawn(def: EncounterDefinition) -> int:
	var player := TargetInfo.player(get_tree())
	if not player.has_target:
		return SpawnResult.NO_PLAYER
	var from_origin := player.position.distance_to(origin)
	if from_origin <= safe_radius or from_origin > sector_radius:
		return SpawnResult.SAFE_ZONE
	if _live_dynamic().size() >= max_dynamic_encounters:
		return SpawnResult.CONCURRENCY
	var added := def.member_count()
	if owned_count() + added > max_owned_members or dynamic_member_count() + added > max_dynamic_members:
		return SpawnResult.LIVE_CAP
	if _over_type_cap(def):
		return SpawnResult.TYPE_CAP
	if engaged_threat() + dynamic_threat_not_engaged() + def.threat() > effective_budget():
		return SpawnResult.THREAT
	var ctx := _placement_context(player)
	var found := SpawnPlacement.find(def.anchor_rule, def.anchor_distance, def.anchor_spread_deg, def.reach(), ctx, _rng, 8,
			ctx.anchor_max_player_distance)
	if not found.ok:
		return SpawnResult.NO_PLACEMENT
	spawn_at(def, found.point)
	return SpawnResult.SPAWNED


## Spawns the Salvage event (§2.14) if it may: no player -> `NO_PLAYER`; inside `safe_radius` or beyond `sector_radius` ->
## `SAFE_ZONE`; one already live -> `CONCURRENCY`; any encounter engaged -> `PACING` (the event waits for calm); the owned cap ->
## `LIVE_CAP`; no anchor 1200-2000 px from the player -> `NO_PLACEMENT`. It ignores the difficulty budget and the dynamic caps (its
## threat is 0, and it is not a DYNAMIC encounter) and draws from the event stream only.
func try_spawn_event(def: EncounterDefinition = null) -> int:
	if def == null:
		def = salvage_definition()
	var player := TargetInfo.player(get_tree())
	if not player.has_target:
		return SpawnResult.NO_PLAYER
	var from_origin := player.position.distance_to(origin)
	if from_origin <= safe_radius or from_origin > sector_radius:
		return SpawnResult.SAFE_ZONE
	if not _live_events().is_empty():
		return SpawnResult.CONCURRENCY
	for enc: Encounter in _encounters:
		if enc.engaged():
			return SpawnResult.PACING
	if owned_count() + def.member_count() > max_owned_members:
		return SpawnResult.LIVE_CAP
	var ctx := _placement_context(player)
	var found := SpawnPlacement.find(def.anchor_rule, def.anchor_distance, def.anchor_spread_deg, def.reach(), ctx, _event_rng, 8,
			ctx.anchor_max_player_distance)
	if not found.ok:
		return SpawnResult.NO_PLACEMENT
	spawn_at(def, found.point, _event_rng)
	return SpawnResult.SPAWNED


## The definition the event clock spawns.
func salvage_definition() -> EncounterDefinition:
	if salvage_def == null:
		salvage_def = EncounterCatalog.salvage_event()
	return salvage_def


## Seconds until the next Salvage attempt.
func seconds_until_salvage() -> float:
	return _salvage_clock


## Spawns [param def] round [param anchor] with no budget check (`try_spawn()`'s last step, and the seam a test pins a worst-case
## anchor through). Every member is placed first; the instance leash then covers every non-bespoke spawn point (+ 800) and the fight
## round the player (anchor -> player + the members' largest `lose_radius` + 300); only then are the tethers built and the members
## spawned, inside `_with_capture()`. A member whose placement fails takes the anchor itself.
func spawn_at(def: EncounterDefinition, anchor: Vector2, rng: RandomNumberGenerator = null) -> Encounter:
	if rng == null:
		rng = _rng
	var player := TargetInfo.player(get_tree())
	var ctx := _placement_context(player)
	ctx.anchor = anchor
	var jobs: Array = []
	var points: Array[Vector2] = []
	for entry: EncounterEntry in def.entries:
		for i: int in entry.count:
			var point := _place_member(entry, ctx, rng)
			jobs.append([entry, point])
			if not EncounterCatalog.is_bespoke(entry.scene.resource_path):
				points.append(point)
	var enc := _new_encounter(def, anchor)
	var player_pos := player.position if player.has_target else anchor
	enc.leash_radius = Encounter.leash_for_placement(def.leash_radius, anchor, points, player_pos,
			EncounterCatalog.max_lose_of(def.scenes()))
	_encounters.append(enc)
	_with_capture(enc, _spawn_placed.bind(enc, jobs, rng))
	return enc


# ── Reinforcements (Phase 14 t10, plan §2.10) ────────────────────────────────────────────────────

## For every ACTIVE encounter whose formation broke (`comms.formation_broken`), with a `definition.reinforcement` and none summoned yet:
## asks `request_reinforcement()` in the tick the break was flushed, retries a refusal every `RETRY_SECONDS` and gives up
## `REINFORCEMENT_WINDOW` seconds after the break. Runs after the encounters' ticks, so the carrier it spawns is handed a channel on which the
## summoning FORMATION_BROKEN is already history (the `EnemyBrain.comms` setter floors its cursor at `last_seq`).
func _tick_reinforcements(delta: float) -> void:
	if not comms_enabled:
		return
	for enc: Encounter in _encounters.duplicate():
		if enc.reinforced or enc.status != Encounter.Status.ACTIVE or enc.comms == null or not enc.comms.formation_broken \
				or enc.definition == null or enc.definition.reinforcement == null:
			continue
		if enc.age - enc.broken_at >= REINFORCEMENT_WINDOW:
			continue
		enc.reinforce_retry -= delta
		if enc.reinforce_retry > 0.0:
			continue
		if request_reinforcement(enc) != SpawnResult.SPAWNED:
			enc.reinforce_retry = RETRY_SECONDS


## Spawns [param enc]'s reinforcement into it if the budgets allow, else returns the first refusal: no player, one already summoned
## (`ALREADY_REINFORCED`), the member caps, a type cap, threat (engaged + live dynamic threat + the reinforcement's over `effective_budget()`
## + `effective_reinforcement_allowance()`), the placement (`_reinforce_rng` only). A refusal changes nothing. The new members join [param enc]
## (its `comms`, leash and capture) and are placed already fighting when the definition says `start_engaged`.
func request_reinforcement(enc: Encounter) -> int:
	var player := TargetInfo.player(get_tree())
	if not player.has_target:
		return SpawnResult.NO_PLAYER
	if enc == null or enc.reinforced or enc.definition == null or enc.definition.reinforcement == null:
		return SpawnResult.ALREADY_REINFORCED
	var def := enc.definition.reinforcement
	var added := def.member_count()
	if owned_count() + added > max_owned_members or dynamic_member_count() + added > max_dynamic_members:
		return SpawnResult.LIVE_CAP
	if _over_type_cap(def):
		return SpawnResult.TYPE_CAP
	if engaged_threat() + dynamic_threat_not_engaged() + def.threat() > effective_budget() + effective_reinforcement_allowance():
		return SpawnResult.THREAT
	var ctx := _placement_context(player)
	var max_dist := def.max_from_player if def.max_from_player > 0.0 else ctx.anchor_max_player_distance
	var found := SpawnPlacement.find(def.anchor_rule, def.anchor_distance, def.anchor_spread_deg, def.reach(), ctx, _reinforce_rng, 8,
			max_dist)
	if not found.ok:
		return SpawnResult.NO_PLACEMENT
	enc.reinforced = true
	_with_capture(enc, _spawn_reinforcement.bind(enc, def, found.point))
	return SpawnResult.SPAWNED


func _spawn_reinforcement(enc: Encounter, def: EncounterDefinition, point: Vector2) -> void:
	var squads: Dictionary = {}
	var slots: Dictionary = {}
	for entry: EncounterEntry in def.entries:
		for i: int in entry.count:
			_spawn_instance(enc, entry, point, _reinforce_rng, squads, slots, def.start_engaged)


## The one place an `Encounter` is built: its squad channel is dropped here when `comms_enabled` is off.
func _new_encounter(def: EncounterDefinition, p_anchor: Vector2) -> Encounter:
	var enc := Encounter.new(def, p_anchor, origin, difficulty())
	if not comms_enabled:
		enc.comms = null
	return enc


# ── Placement ────────────────────────────────────────────────────────────────────────────────────

## The world a `SpawnPlacement` call reads. `anchor` is the caller's to set; every active encounter's anchor (the ambient ones
## included) keeps a dynamic one away.
func _placement_context(player: TargetInfo) -> PlacementContext:
	var ctx := PlacementContext.new()
	ctx.player = player
	ctx.origin = origin
	ctx.sector_radius = sector_radius
	ctx.interactables = interactables
	for o: Node in get_tree().get_nodes_in_group(OBJECTIVE_GROUP):
		if o is Node2D:
			ctx.objectives.append((o as Node2D).global_position)
	for enc: Encounter in _encounters:
		if enc.status in [Encounter.Status.ACTIVE, Encounter.Status.CLEARED] and (
				enc.definition == null or enc.definition.kind == EncounterDefinition.Kind.AMBIENT or not enc.live_members().is_empty()):
			ctx.other_anchors.append(enc.anchor)
	if Hazards.count() > 0 and player.has_target:
		ctx.hazard_infos = Hazards.around(player.position, HAZARD_GATHER_RADIUS)
	return ctx


func _place_member(entry: EncounterEntry, ctx: PlacementContext, rng: RandomNumberGenerator) -> Vector2:
	if entry.relative_to == SpawnPlacement.RelativeTo.ANCHOR and entry.distance <= 0.0:
		return ctx.anchor
	var found := SpawnPlacement.find(entry.relative_to, entry.distance, entry.spread_deg, EncounterCatalog.reach_of(entry.scene),
			ctx, rng)
	return found.point if found.ok else ctx.anchor


func _collect_interactables() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if _reward_parent == null:
		return out
	for child: Node in _reward_parent.get_children():
		if child is MissionTrigger or child is PickupBase:
			out.append(_point_of(child as Node2D))
	var ship := _reward_parent.get_node_or_null(PLAYER_SPAWN_NODE) as Node2D
	if ship != null:
		out.append(_point_of(ship))
	return out


func _point_of(node: Node2D) -> Vector2:
	return node.global_position if node.is_inside_tree() else node.position


# ── Budget helpers ───────────────────────────────────────────────────────────────────────────────

## DYNAMIC encounters that still hold a ship.
func _live_dynamic() -> Array[Encounter]:
	var out: Array[Encounter] = []
	for enc: Encounter in _encounters:
		if enc.definition != null and enc.definition.kind == EncounterDefinition.Kind.DYNAMIC \
				and enc.status in [Encounter.Status.ACTIVE, Encounter.Status.CLEARED] and not enc.live_members().is_empty():
			out.append(enc)
	return out


## EVENT encounters that still hold a ship.
func _live_events() -> Array[Encounter]:
	var out: Array[Encounter] = []
	for enc: Encounter in _encounters:
		if enc.definition != null and enc.definition.kind == EncounterDefinition.Kind.EVENT \
				and enc.status == Encounter.Status.ACTIVE and not enc.live_members().is_empty():
			out.append(enc)
	return out


## True when [param def] would put a scene over its `EncounterCatalog.TYPE_CAPS` (live DYNAMIC members of that scene + the entries').
func _over_type_cap(def: EncounterDefinition) -> bool:
	var wanted: Dictionary = {}
	for entry: EncounterEntry in def.entries:
		var path := entry.scene.resource_path
		if EncounterCatalog.TYPE_CAPS.has(path):
			wanted[path] = int(wanted.get(path, 0)) + entry.count
	for path: String in wanted:
		var live := 0
		for enc: Encounter in _live_dynamic():
			for m: Node2D in enc.live_members():
				if m.scene_file_path == path:
					live += 1
		if live + int(wanted[path]) > int(EncounterCatalog.TYPE_CAPS[path]):
			return true
	return false


# ── Cleanup and respawn (§2.12) ──────────────────────────────────────────────────────────────────

## The only non-death removal path of an Open Space enemy. A DYNAMIC encounter is dropped from the list the tick it is CLEARED (or
## ENDED / CLEANED) and cleaned once its dwell runs out; an AMBIENT one is never cleaned, only respawned.
func _tick_cleanup(delta: float, player: TargetInfo) -> void:
	if _note_cleared():
		_cleared_pending = true
	for enc: Encounter in _encounters.duplicate():
		var def := enc.definition
		if def == null:
			continue
		if def.kind == EncounterDefinition.Kind.DYNAMIC:
			if enc.status == Encounter.Status.ACTIVE and enc.tick_dwell(delta, player, view_floor, cleanup_seconds):
				enc.cleanup()
			if enc.status != Encounter.Status.ACTIVE:
				_relaxed.erase(enc.get_instance_id())
				_encounters.erase(enc)
		elif def.kind == EncounterDefinition.Kind.EVENT:
			# ENDED already (its drone is gone); an unnoticed one is cleaned once it outlives `event_life` and the dwell runs out.
			if enc.status == Encounter.Status.ACTIVE and enc.age >= event_life \
					and enc.tick_dwell(delta, player, view_floor, event_cleanup_seconds):
				enc.cleanup()
			if enc.status != Encounter.Status.ACTIVE:
				_encounters.erase(enc)
		elif def.kind == EncounterDefinition.Kind.AMBIENT and enc.status == Encounter.Status.CLEARED \
				and def.respawn_seconds > 0.0 and enc.cleared_seconds >= def.respawn_seconds \
				and player.has_target and player.position.distance_to(enc.anchor) > enc.reach + view_floor \
				and owned_count() + def.member_count() <= max_owned_members:
			_respawn(enc)


## A new encounter on the same definition and anchor takes the cleared one's place: dynamic-rng seeds, fresh tethers from
## `tether_for()`, spawned inside `_with_capture()` so a twin pair owns its two new drones. The 22 frame-0 seeds are never re-drawn.
func _respawn(old: Encounter) -> void:
	var def := old.definition
	var enc := _new_encounter(def, def.anchor)
	_encounters[_encounters.find(old)] = enc
	_relaxed.erase(old.get_instance_id())
	_with_capture(enc, _spawn_fresh.bind(enc))


func _spawn_fresh(enc: Encounter) -> void:
	var squads: Dictionary = {}
	var slots: Dictionary = {}
	for entry: EncounterEntry in enc.definition.entries:
		for i: int in entry.count:
			_spawn_instance(enc, entry, enc.anchor, _rng, squads, slots)


# ── Pacing ───────────────────────────────────────────────────────────────────────────────────────

func _tick_pacing(delta: float) -> void:
	if not dynamic_enabled:
		return
	_dynamic_clock -= delta
	if _cleared_pending:
		_cleared_pending = false
		_dynamic_clock = maxf(_dynamic_clock, RELAX_SECONDS)
	if _dynamic_clock > 0.0:
		return
	var def := _retry_def if _retry_def != null else _roll_dynamic()
	_retry_def = null
	if def == null:
		_dynamic_clock = RETRY_SECONDS
		return
	var result := try_spawn(def)
	if result == SpawnResult.SPAWNED:
		# Scaled after the draw: the stream is the same at every difficulty.
		var seconds := _rng.randf_range(DYNAMIC_INTERVAL_MIN, DYNAMIC_INTERVAL_MAX)
		var level := difficulty()
		_dynamic_clock = seconds if level == EnemyDifficulty.Level.NORMAL \
				else seconds * float(EnemyDifficulty.DIRECTOR[&"interval"][level])
		return
	if result == SpawnResult.NO_PLACEMENT:
		_retry_def = def
	_dynamic_clock = RETRY_SECONDS


## The Salvage event's own clock (§2.14), run only while `dynamic_enabled`: a spawn rolls the next 120-200 s, any refusal retries in 10 s.
func _tick_event(delta: float) -> void:
	if not dynamic_enabled:
		return
	_salvage_clock -= delta
	if _salvage_clock > 0.0:
		return
	if try_spawn_event() == SpawnResult.SPAWNED:
		_salvage_clock = _event_rng.randf_range(SALVAGE_INTERVAL_MIN, SALVAGE_INTERVAL_MAX)
	else:
		_salvage_clock = SALVAGE_RETRY_SECONDS


## True when an encounter turned CLEARED since the last call (each counts once).
func _note_cleared() -> bool:
	var fresh := false
	for enc: Encounter in _encounters:
		if enc.status == Encounter.Status.CLEARED and not _relaxed.has(enc.get_instance_id()):
			_relaxed[enc.get_instance_id()] = true
			fresh = true
	return fresh


## A definition by `weight` from the dynamic stream; null when there is none.
func _roll_dynamic() -> EncounterDefinition:
	if dynamic_defs.is_empty():
		dynamic_defs = EncounterCatalog.hub_dynamic()
	var total := 0.0
	for d: EncounterDefinition in dynamic_defs:
		total += d.weight
	if total <= 0.0:
		return null
	var roll := _rng.randf() * total
	for d: EncounterDefinition in dynamic_defs:
		roll -= d.weight
		if roll < 0.0:
			return d
	return dynamic_defs[dynamic_defs.size() - 1]


# ── Spawning ─────────────────────────────────────────────────────────────────────────────────────

## One instance of [param entry] at [param point]: instantiate, position, seed, anchor and tether on the brain, shared squad, then
## `add_child()` and registration. A `TwinLaserPairSpawn` is seeded on the spawner and its pair is spawned at once, captured.
func _spawn_instance(enc: Encounter, entry: EncounterEntry, point: Vector2, rng: RandomNumberGenerator, squads: Dictionary,
		slots: Dictionary, start_engaged: bool = false) -> void:
	if EncounterCatalog.is_twin_spawn(entry.scene):
		var spawner := entry.scene.instantiate() as TwinLaserPairSpawn
		spawner.global_position = point
		spawner.rng_seed = _next_seed(rng)
		_container.add_child(spawner)
		# Its own deferred call is then a no-op; the drones it announces are captured (route 1).
		_with_capture(enc, spawner.spawn_pair)
		return
	var node := entry.scene.instantiate() as Node2D
	node.global_position = point
	var slot: int = slots.get(enc, 0)
	slots[enc] = slot + 1
	var tether := EncounterCatalog.tether_for(entry.scene.resource_path, enc, slot, enc.definition.member_count())
	var brain := node.get_node_or_null("Brain")
	if brain != null:
		brain.set(&"rng_seed", _next_seed(rng))
		brain.set(&"patrol_anchor", enc.anchor)
		brain.set(&"tether", tether)
		brain.set(&"comms", enc.comms)
		if start_engaged:
			# Already fighting: the brain skips its idle and enters its combat phase on the first tick, its anchor the spawn point.
			brain.set(&"start_engaged", true)
			brain.set(&"patrol_anchor", point)
	if entry.scene.resource_path == EncounterCatalog.SALVAGE_DRONE:
		node.set(&"reward_parent", _reward_parent)
	if entry.squad != &"":
		var key :="%d:%s" % [enc.get_instance_id(), entry.squad]
		if not squads.has(key):
			squads[key] = SquadController.new()
		node.set(&"squad", squads[key])
	_container.add_child(node)
	enc.add_member(node, tether, false)


## The members of a dynamic encounter, in entry order, each at the point `spawn_at()` placed it for, seeded from the dynamic stream.
func _spawn_placed(enc: Encounter, jobs: Array, rng: RandomNumberGenerator) -> void:
	var squads: Dictionary = {}
	var slots: Dictionary = {}
	for job: Array in jobs:
		_spawn_instance(enc, job[0], job[1], rng, squads, slots)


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
		_adopt(escort, enc, boss)


## An adopted child joins before its first tick: the encounter anchor, its own `tether_for()` tether (one slot, never
## inbound: a `start_engaged` child enters COMBAT through `force_combat()`). [param boss]: the ship an escort was announced for; an orphan's launcher
## is read from its `LAUNCHED_BY_META`.
func _adopt(enemy: Node, enc: Encounter, boss: Node = null) -> void:
	var node := enemy as Node2D
	if node == null or enc.has_member(node):
		return
	var tether := EncounterCatalog.tether_for(node.scene_file_path, enc, 0, 1)
	tether.engage_on_spawn = false
	var brain := node.get_node_or_null("Brain")
	if brain != null:
		brain.set(&"patrol_anchor", enc.anchor)
		brain.set(&"tether", tether)
		brain.set(&"comms", enc.comms)
		# Phase 14 t13 (plan §2.13): a child of a launcher that answers duck-typed `dock_point(member)` (the Carrier) idles round it.
		var launcher: Variant = boss
		if boss == null and node.has_meta(LAUNCHED_BY_META):
			launcher = node.get_meta(LAUNCHED_BY_META)
		if typeof(launcher) == TYPE_OBJECT and is_instance_valid(launcher) and launcher is Node2D \
				and (launcher as Node).has_method(&"dock_point"):
			brain.set(&"idle_host", launcher)
			# Phase 14 t14: no idle cost tier for a child that idles round a moving host. A request held for up to 5 ticks drifts off
			# the moving escort ring and a dock leg's mouth.
			tether.idle_tier = false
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

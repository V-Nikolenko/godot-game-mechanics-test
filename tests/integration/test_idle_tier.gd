## The idle cost tier (Phase 14 t14, plan cmug256ua004pm52wdvir9jd0 §2.14; task cmxl2g0vb02s2qs2yo97mzsa7). Intent tests.
##
## A tethered (`EncounterTether.idle_tier`) IDLE member whose player is far beyond `max(1.5 x perceive_radius, 1400)` thinks once every
## `EnemyBrain.IDLE_THINK_TICKS` (6) ticks; on the ticks between, the mover repeats its last request and still steps (hazard drift
## included), and the next think gets the skipped time. Rows:
##   1. 3000 px from the player: at most 101 thinks in 600 ticks;
##   2. inside the band: 600 of 600;
##   3. a tether without `idle_tier`, and no tether: 600 of 600 and a position / rotation hash identical to today's machine (the pre-t14
##      `_physics_process` body, `brain.tick(delta)` then `mover.step(delta)`, replayed by hand);
##   4. a player closing at 900 px/s from outside the band is noticed no later than the unthrottled control + 1 tick;
##   5. a skipped tick keeps the profile motion: after 600 ticks the ship is within 12 px of the unthrottled run;
##   6. an Assault spawn never skips (no `AnchorIdle` there);
##   7. a gravity well at the anchor drags a far idle ship on every tick, skipped ones included;
##   8. one printed (not asserted) line: mean us per idle ship-tick on the real hub, throttled vs unthrottled.
##
## Hand-ticked in the enemy AI harness (`_physics_process` by hand, the position integrated by the test); the 600-tick unthrottled run
## is computed once in `before_all()` and shared by rows 1, 3 and 5 (tests/README.md rule 2). Every world is freed with `free()`.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const BOMBER_SCENE: PackedScene = preload("res://assault/scenes/enemies/bomber/bomber.tscn")
const BOMBER_CONFIG: Resource = preload("res://assault/scenes/enemies/bomber/bomber_config.tres")
const WELL_SCENE: PackedScene = preload("res://assault/scenes/hazards/gravity_well/gravity_well.tscn")
const HUB_SCRIPT := "res://open_space/scenes/levels/sector_hub.gd"

const DT := 1.0 / 60.0
const TICKS := 600
const SEED := 1414
const ANCHOR := Vector2(800.0, -600.0)
## Player distance for the throttled rows: far beyond the bomber's band (perceive 650 -> band 1400).
const FAR := 3000.0
## Inside the band, outside `perceive_radius`: the bomber stays IDLE and thinks every tick.
const NEAR := 1000.0
const CLOSING_SPEED := 900.0
## Row 5's bound (plan §2.14).
const DRIFT_BOUND := 12.0
const HUB_TIMING_TICKS := 60

enum Tier { NONE, TETHER, IDLE_TIER }

var _roots: Array[Node] = []
## The shared runs (before_all): the unthrottled 600-tick idle at FAR, through `_physics_process` with a tether whose `idle_tier`
## is off, with no tether, and the replayed pre-t14 body; plus the throttled run.
var _tether_run: Dictionary = {}
var _none_run: Dictionary = {}
var _replica_run: Dictionary = {}
var _tier_run: Dictionary = {}


func before_all() -> void:
	_tier_run = _idle_run(Tier.IDLE_TIER, FAR)
	_tether_run = _idle_run(Tier.TETHER, FAR)
	_none_run = _idle_run(Tier.NONE, FAR)
	_replica_run = _idle_run(Tier.NONE, FAR, true)


func after_each() -> void:
	_free_roots()


func after_all() -> void:
	_free_roots()


func _free_roots() -> void:
	for r: Node in _roots:
		if is_instance_valid(r):
			if r.get_parent() != null:
				r.get_parent().remove_child(r)
			r.free()
	_roots.clear()


# ── Harness ─────────────────────────────────────────────────────────────────────────────────────────

func _world(assault: bool = false) -> RefCounted:
	var h: RefCounted = HARNESS.assault() if assault else HARNESS.open_space()
	add_child(h.root)
	_roots.append(h.root)
	return h


func _tether(tier: Tier) -> EncounterTether:
	if tier == Tier.NONE:
		return null
	var t := EncounterTether.new()
	t.idle_tier = tier == Tier.IDLE_TIER
	return t


## A bomber idling round `anchor` the way the director spawns one: seed, anchor and tether before `add_child()`; physics off.
func _bomber(h: RefCounted, anchor: Vector2, tier: Tier) -> CharacterBody2D:
	var ship := BOMBER_SCENE.instantiate() as CharacterBody2D
	var brain := ship.get_node("Brain") as EnemyBrain
	brain.rng_seed = SEED
	brain.set(&"patrol_anchor", anchor)
	brain.tether = _tether(tier)
	ship.global_position = anchor + Vector2(BOMBER_CONFIG.idle_radius, 0.0)
	h.root.add_child(ship)
	ship.set_physics_process(false)
	ship.set_process(false)
	ship.collision_mask = 0
	return ship


func _tick(ship: CharacterBody2D) -> void:
	var before := ship.global_position
	ship._physics_process(DT)
	ship.global_position = before + ship.velocity * DT


## Today's `BaseEnemy._physics_process` body for a ship with no EMP and no rail, replayed by hand: the brain, then the mover.
func _tick_replica(ship: CharacterBody2D) -> void:
	var before := ship.global_position
	(ship.get_node("Brain") as EnemyBrain).tick(DT)
	(ship.get_node("EnemyMover") as EnemyMover).step(DT)
	ship.global_position = before + ship.velocity * DT


## `TICKS` idle ticks with the player `distance` px to the anchor's right; the counters, the thinks observed, the last position and
## the hashes. A think is observed as a tick on which the bomber's own phase clock (`_phase_time`, IDLE throughout) moved: the counters
## are kept only for a brain with a tether, so this is how a brain with none is counted.
func _idle_run(tier: Tier, distance: float, replica: bool = false) -> Dictionary:
	var h := _world()
	h.player.global_position = ANCHOR + Vector2(distance, 0.0)
	var ship := _bomber(h, ANCHOR, tier)
	var brain := ship.get_node("Brain") as EnemyBrain
	var positions := PackedVector2Array()
	var rotations := PackedFloat64Array()
	var calm := true
	var observed := 0
	for _i in TICKS:
		var clock: float = brain.get(&"_phase_time")
		if replica:
			_tick_replica(ship)
		else:
			_tick(ship)
		if brain.get(&"_phase_time") != clock:
			observed += 1
		positions.append(ship.global_position)
		rotations.append(ship.rotation)
		var idle := brain.get(&"anchor_idle") as AnchorIdle
		calm = calm and idle != null and idle.lifecycle() == AnchorIdle.Lifecycle.IDLE
	var out := {
		"thinks": brain.thinks, "skipped": brain.skipped, "observed": observed, "pos": ship.global_position, "calm": calm,
		"hash": hash([positions, rotations]), "positions": positions, "rotations": rotations,
	}
	_free_roots()
	return out


# ── Rows 1-3: think counts and the differential ─────────────────────────────────────────────────────

func test_a_far_tethered_idle_bomber_thinks_at_most_101_times_in_600_ticks() -> void:
	assert_true(_tier_run.calm, "sanity: IDLE throughout")
	assert_lte(_tier_run.thinks, 101, "throttled thinks")
	assert_eq(_tier_run.thinks + _tier_run.skipped, TICKS, "every tick is a think or a skip")
	assert_eq(_tier_run.observed, _tier_run.thinks, "the counter matches the thinks observed on the brain's own clock")
	assert_gt(_tier_run.thinks, 0)


func test_inside_the_band_every_tick_is_a_think() -> void:
	var run := _idle_run(Tier.IDLE_TIER, NEAR)
	assert_true(run.calm, "sanity: %d px is outside perceive_radius, so IDLE throughout" % NEAR)
	assert_lt(NEAR, maxf(1.5 * BOMBER_CONFIG.perceive_radius, EnemyBrain.IDLE_BAND_MIN), "sanity: inside the band")
	assert_eq(run.thinks, TICKS)
	assert_eq(run.observed, TICKS)
	assert_eq(run.skipped, 0)


func test_without_idle_tier_or_a_tether_every_tick_thinks_and_the_path_is_todays() -> void:
	assert_true(_tether_run.calm and _none_run.calm and _replica_run.calm, "sanity: IDLE throughout")
	assert_eq(_tether_run.thinks, TICKS, "a tether without idle_tier")
	assert_eq(_tether_run.observed, TICKS)
	assert_eq(_tether_run.skipped, 0)
	assert_eq(_none_run.observed, TICKS, "no tether: 600 of 600, observed (a brain with no tether keeps no counters)")
	assert_eq(_none_run.thinks + _none_run.skipped, 0, "and the tier never asked it")
	assert_eq(_replica_run.observed, TICKS, "sanity: the replay thinks every tick")
	assert_eq(_none_run.hash, _replica_run.hash, "no tether: bit-identical to the pre-t14 tick")
	assert_true(_none_run.positions == _replica_run.positions and _none_run.rotations == _replica_run.rotations)
	assert_eq(_tether_run.hash, _replica_run.hash, "a tether without idle_tier: bit-identical to the pre-t14 tick")
	# Control: the throttled run is not today's path, so the hash can tell them apart.
	assert_ne(_tier_run.hash, _replica_run.hash, "control: the throttled path differs")


## Who gets the tier: `tether_for()` turns it on for every plain scene and leaves it off for every bespoke one (their all-default tether).
func test_tether_for_turns_the_tier_on_for_plain_scenes_only() -> void:
	var def := EncounterDefinition.new()
	def.id = &"stub"
	def.anchor = ANCHOR
	def.leash_radius = 1800.0
	var enc := Encounter.new(def, ANCHOR, Vector2.ZERO)
	for path: String in [EncounterCatalog.BOMBER, EncounterCatalog.FIGHTER, EncounterCatalog.SWARM_DRONE, EncounterCatalog.LASER_TENDER,
			EncounterCatalog.SUPPORT_SHIP]:
		assert_true(EncounterCatalog.tether_for(path, enc, 0, 1).idle_tier, "%s: tiered" % path.get_file())
	for path: String in EncounterCatalog.BESPOKE_SCENES:
		assert_false(EncounterCatalog.tether_for(path, enc, 0, 1).idle_tier, "%s: never tiered" % path.get_file())
	assert_false(EncounterCatalog.tether_for(EncounterCatalog.BOMBER, null, 0, 1).idle_tier, "no encounter: the all-default tether")
	assert_false(EncounterTether.new().idle_tier, "off by default")


## A launcher that answers `dock_point(member)`, as the Carrier does: its adopted children idle round it.
class DockLauncher extends Node2D:
	func dock_point(_member: Node) -> Vector2:
		return global_position


## An adopted child is tiered like any plain member, except a hangar child that `_adopt()` gives an `idle_host` (DECISIONS, Phase 14
## t14): its escort ring and dock legs follow a moving host, which a request held for five ticks drifts off.
func test_an_adopted_child_is_tiered_unless_it_idles_round_a_dock_host() -> void:
	var h := _world()
	h.player.global_position = ANCHOR + Vector2(FAR, 0.0)
	var container := Node2D.new()
	container.name = "EnemyContainer"
	h.root.add_child(container)
	var director := EncounterDirector.new()
	director.manual_tick = true
	director.dynamic_enabled = false
	h.root.add_child(director)
	director.setup(container, h.root, Vector2(-100000.0, 0.0))
	var def := EncounterDefinition.new()
	def.id = &"stub"
	def.kind = EncounterDefinition.Kind.AMBIENT
	def.anchor = ANCHOR
	def.entries.append(EncounterEntry.new(load(EncounterCatalog.SWARM_DRONE) as PackedScene, 1, &"", 0))
	var defs: Array[EncounterDefinition] = [def]
	director.spawn_ambient(defs, 7)
	var enc: Encounter = director.encounters()[0]
	var docking := DockLauncher.new()
	var plain := Node2D.new()
	for launcher: Node2D in [docking, plain]:
		container.add_child(launcher)
		enc.add_member(launcher, EncounterTether.new(), false)
	var children := {}
	for launcher: Node2D in [docking, plain]:
		var child := (load(EncounterCatalog.SWARM_DRONE) as PackedScene).instantiate() as Node2D
		child.get_node("Brain").set("start_engaged", true)
		container.add_child(child)
		child.set_physics_process(false)
		child.set_meta(EncounterDirector.LAUNCHED_BY_META, launcher)
		EventBus.enemy_spawned_orphan.emit(child)
		assert_true(enc.has_member(child), "sanity: adopted")
		children[launcher] = child.get_node("Brain") as EnemyBrain
	assert_eq((children[docking] as EnemyBrain).idle_host, docking, "sanity: the dock launcher is the child's idle host")
	assert_false((children[docking] as EnemyBrain).tether.idle_tier, "a child idling round a dock host is never tiered")
	assert_null((children[plain] as EnemyBrain).idle_host)
	assert_true((children[plain] as EnemyBrain).tether.idle_tier, "control: any other adopted child is")


# ── Row 4: a closing player is noticed in time ──────────────────────────────────────────────────────

## The tick on which the bomber leaves IDLE with the player closing at `CLOSING_SPEED` from `FAR`; -1 if it never does.
func _notice_tick(tier: Tier) -> Dictionary:
	var h := _world()
	var ship := _bomber(h, ANCHOR, tier)
	var brain := ship.get_node("Brain") as EnemyBrain
	_tick(ship)  # the brain starts with the player far away
	var dir := Vector2.LEFT
	h.player.global_position = ship.global_position - dir * FAR
	h.player.velocity = dir * CLOSING_SPEED
	var max_ticks := int(ceil(FAR / CLOSING_SPEED / DT)) + 60
	var at := -1
	for i in max_ticks:
		h.player.global_position += h.player.velocity * DT
		_tick(ship)
		var idle := brain.get(&"anchor_idle") as AnchorIdle
		if idle.lifecycle() != AnchorIdle.Lifecycle.IDLE:
			at = i
			break
	var out := {"at": at, "skipped": brain.skipped}
	_free_roots()
	return out


func test_a_player_closing_at_900_px_s_is_noticed_no_later_than_the_unthrottled_control_plus_one_tick() -> void:
	var throttled := _notice_tick(Tier.IDLE_TIER)
	var control := _notice_tick(Tier.TETHER)
	assert_gt(control.at, 0, "sanity: the control notices")
	assert_gt(throttled.at, 0, "the throttled ship notices")
	assert_gt(throttled.skipped, 0, "sanity: the throttled ship skipped thinks while the player was far")
	assert_lte(throttled.at, control.at + 1, "noticed at tick %d, the control at %d" % [throttled.at, control.at])


# ── Row 5: a skipped tick keeps the profile motion ──────────────────────────────────────────────────

func test_after_600_ticks_the_throttled_ship_is_within_12_px_of_the_unthrottled_run() -> void:
	assert_eq(BOMBER_CONFIG.idle_profile, IdleProfile.Kind.LOOP, "sanity: the shipped bomber flies its LOOP")
	var gap: float = (_tier_run.pos as Vector2).distance_to(_tether_run.pos)
	assert_gt(_tier_run.skipped, 400, "sanity: most ticks were skipped")
	assert_lt(gap, DRIFT_BOUND, "%.2f px from the unthrottled run" % gap)
	var travelled: float = (_tether_run.positions[0] as Vector2).distance_to(_tether_run.positions[TICKS / 2])
	assert_gt(travelled, 4.0 * DRIFT_BOUND, "control: the ship really moved (%.1f px in 5 s)" % travelled)


# ── Row 6: Assault never skips ──────────────────────────────────────────────────────────────────────

func test_an_assault_spawn_never_skips() -> void:
	var h := _world(true)
	var at := Vector2(640.0, 200.0)
	h.player.global_position = at + Vector2(0.0, FAR)
	var ship := _bomber(h, at, Tier.IDLE_TIER)
	var brain := ship.get_node("Brain") as EnemyBrain
	for _i in 120:
		_tick(ship)
	assert_null(brain.get(&"anchor_idle"), "sanity: Assault builds no AnchorIdle")
	assert_eq(brain.skipped, 0)
	assert_eq(brain.thinks, 120)


# ── Row 7: a gravity well still drags a far idle ship every tick ────────────────────────────────────

func test_a_gravity_well_at_the_anchor_drags_a_far_idle_ship_on_every_tick() -> void:
	var h := _world()
	var well := WELL_SCENE.instantiate() as HazardField
	well.set_physics_process(false)
	h.root.add_child(well)
	well.global_position = ANCHOR
	h.player.global_position = ANCHOR + Vector2(FAR, 0.0)
	var ship := _bomber(h, ANCHOR, Tier.IDLE_TIER)
	var brain := ship.get_node("Brain") as EnemyBrain
	var mover := ship.get_node("EnemyMover") as EnemyMover
	var undragged := 0
	var dragged_skips := 0
	for _i in 120:
		var skipped_before := brain.skipped
		_tick(ship)
		var drift := ship.velocity - mover.own_velocity()
		if drift == Vector2.ZERO:
			undragged += 1
		elif brain.skipped > skipped_before:
			dragged_skips += 1
	assert_eq((brain.get(&"anchor_idle") as AnchorIdle).lifecycle(), AnchorIdle.Lifecycle.IDLE, "sanity: still IDLE")
	assert_gt(brain.skipped, 80, "sanity: the ship was throttled")
	assert_eq(undragged, 0, "the well's drift is applied on every tick")
	assert_eq(dragged_skips, brain.skipped, "skipped ticks included")


# ── Row 8: the printed timing line (not asserted) ───────────────────────────────────────────────────

## The real hub script on a bare Node2D with an `EnemyContainer` (`test_encounter_director.gd`'s harness), the player at the origin.
func _hub(h: RefCounted) -> Node2D:
	var hub := Node2D.new()
	hub.set_script(load(HUB_SCRIPT))
	var container := Node2D.new()
	container.name = "EnemyContainer"
	hub.add_child(container)
	h.root.add_child(hub)
	(hub.get("director") as EncounterDirector).manual_tick = true
	for c: Node in container.get_children():
		c.set_physics_process(false)
		if c is CollisionObject2D:
			(c as CollisionObject2D).collision_mask = 0
	return container


## The tiered ships' mean us per hand tick over `HUB_TIMING_TICKS`.
func _hub_us_per_tick(ships: Array[BaseEnemy]) -> float:
	var us := 0
	for _i in HUB_TIMING_TICKS:
		for s: BaseEnemy in ships:
			var before := s.global_position
			var t0 := Time.get_ticks_usec()
			s._physics_process(DT)
			us += Time.get_ticks_usec() - t0
			s.global_position = before + s.velocity * DT
	return float(us) / float(HUB_TIMING_TICKS * maxi(1, ships.size()))


func test_print_the_idle_tick_cost_on_the_real_hub() -> void:
	var h := _world()
	h.player.global_position = Vector2.ZERO
	var container := _hub(h)
	var tiered: Array[BaseEnemy] = []
	for c: Node in container.get_children():
		var brain := c.get_node_or_null(^"Brain") as EnemyBrain
		if c is BaseEnemy and brain != null and brain.tether != null and brain.tether.idle_tier:
			tiered.append(c as BaseEnemy)
	assert_gt(tiered.size(), 10, "sanity: the hub's non-bespoke ambient ships are tiered")
	var throttled := _hub_us_per_tick(tiered)
	var skipped := 0
	for s: BaseEnemy in tiered:
		skipped += (s.get_node(^"Brain") as EnemyBrain).skipped
		(s.get_node(^"Brain") as EnemyBrain).tether.idle_tier = false
	var unthrottled := _hub_us_per_tick(tiered)
	gut.p("idle tier on the real hub: %d tiered ships, %.1f us per idle ship-tick throttled vs %.1f us unthrottled (%d of %d ticks skipped)"
			% [tiered.size(), throttled, unthrottled, skipped, tiered.size() * HUB_TIMING_TICKS])
	assert_gt(skipped, 0, "sanity: the throttled pass skipped thinks")

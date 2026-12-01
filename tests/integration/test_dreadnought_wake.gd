## The Dreadnought's engine wake: a burning puff every `wake_spacing` px behind each live engine while it hunts
## (docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.9; Phase 12 t9). Intent tests, both harnesses.
##
## Every row spawns through `tests/helpers/dreadnought_fixture.gd` BARE (no mounts: nothing here asserts a weapon; tests/README.md -> Gate time) and hand-ticks
## with its `hand_tick`. The test adds the hazard container (`Hazards.CONTAINER_GROUP`); puffs attach deferred (`spawn_into`), so a row awaits one frame
## before it counts them. A puff is matched to its engine by the trail of that engine's `WakePoint`, sampled every tick, never by a local x (the hull turns).
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const FIXTURE: GDScript = preload("res://tests/helpers/dreadnought_fixture.gd")
const SHIPPED: DreadnoughtConfig = preload("res://assault/scenes/enemies/dreadnought/dreadnought_config.tres")  # read only
const Phase := DreadnoughtBrain.Phase

const MODES := ["open_space", "assault"]
const DT := 1.0 / 60.0
const FAR := Vector2(640.0, 6000.0)
const HULL_HALF := Vector2(104.0, 224.0)
## How far a puff's centre may lie from a sampled point of its engine's trail (one tick of travel is ≈ 2 px).
const TRAIL_TOLERANCE := 6.0

var _roots: Array[Node] = []
var _container: Node2D


func after_each() -> void:
	_roots.clear()


class FixtureShip extends Node2D:
	var taken: Array[int] = []
	func _on_damage(d: int) -> void:
		taken.append(d)


# ── Helpers ──────────────────────────────────────────────────────────────────────────────────────

## A fresh harness world (the earlier world of this test leaves the tree first) with the hazard container in it unless [param container] is false.
func _world(mode: String, container: bool = true):
	_container = null
	for old in _roots:
		if is_instance_valid(old) and old.is_inside_tree():
			old.get_parent().remove_child(old)
	var h = HARNESS.open_space() if mode == "open_space" else HARNESS.assault()
	add_child_autofree(h.root)
	_roots.append(h.root)
	h.player.global_position = FAR
	if container:
		var c := Node2D.new()
		c.name = "HazardContainer"
		c.add_to_group(Hazards.CONTAINER_GROUP)
		h.root.add_child(c)
		_container = c
	return h


func _spawn(h, opts: Dictionary = {}) -> Dreadnought:
	var o := {"bare": true}
	o.merge(opts, true)
	return FIXTURE.spawn(h, o)


func _wake_point(d: Dreadnought, id: StringName) -> Node2D:
	return d.part(id).get_node("WakePoint") as Node2D


## [param seconds] of hand ticks; returns {id: PackedVector2Array of that engine's WakePoint after each tick}.
func _run(d: Dreadnought, seconds: float) -> Dictionary:
	var trails := {Dreadnought.ENGINE_PORT: PackedVector2Array(), Dreadnought.ENGINE_STARBOARD: PackedVector2Array()}
	for i in roundi(seconds / DT):
		FIXTURE.hand_tick(d, DT)
		for id in trails:
			trails[id].append(_wake_point(d, id).global_position)
	return trails


func _frame() -> void:
	await get_tree().physics_frame


## The live puffs under the world's hazard container.
func _puffs(h) -> Array[EngineWake]:
	var out: Array[EngineWake] = []
	for child in _container.get_children():
		var w := child as EngineWake
		if w != null and not w.is_queued_for_deletion():
			out.append(w)
	return out


static func _dist_to_trail(p: Vector2, trail: PackedVector2Array) -> float:
	var best := INF
	for q in trail:
		best = minf(best, p.distance_to(q))
	return best


static func _trail_length(trail: PackedVector2Array) -> float:
	var n := 0.0
	for i in range(1, trail.size()):
		n += trail[i].distance_to(trail[i - 1])
	return n


# ══ Rows ════════════════════════════════════════════════════════════════════════════════════════

func test_config_numbers_are_the_plans() -> void:
	assert_eq(SHIPPED.wake_spacing, 48.0)
	assert_eq(SHIPPED.wake_max_live, 40)
	assert_eq(SHIPPED.listing_wake_radius_factor, 1.3)
	assert_eq(SHIPPED.listing_wake_life_factor, 1.3)


func test_each_live_engine_leaves_a_puff_every_48_px_behind_it(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	var trails := _run(d, 5.0)
	await _frame()
	var puffs := _puffs(h)
	var expected := 0
	for id in trails:
		expected += floori(_trail_length(trails[id]) / SHIPPED.wake_spacing)
	assert_gt(expected, 4, "%s: the hull travelled far enough to lay several puffs" % mode)
	assert_between(puffs.size(), expected - 2, expected + 2, "%s: one puff per 48 px per engine (%d)" % [mode, expected])
	var near := {Dreadnought.ENGINE_PORT: 0, Dreadnought.ENGINE_STARBOARD: 0}
	for w in puffs:
		for id in trails:
			if _dist_to_trail(w.global_position, trails[id]) <= TRAIL_TOLERANCE:
				near[id] += 1
	assert_gt(near[Dreadnought.ENGINE_PORT], 0, "%s: puffs on the port engine's trail" % mode)
	assert_gt(near[Dreadnought.ENGINE_STARBOARD], 0, "%s: puffs on the starboard engine's trail" % mode)
	assert_eq(near[Dreadnought.ENGINE_PORT] + near[Dreadnought.ENGINE_STARBOARD], puffs.size(), "%s: every puff sits on an engine trail" % mode)
	for w in puffs:
		assert_eq(w.radius, 40.0, "%s: an unlisted wake is the scene's radius" % mode)
		assert_eq(w.duration, 3.0)


func test_a_puff_never_starts_inside_the_hull(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	_run(d, 4.0)
	await _frame()
	var puffs := _puffs(h)
	assert_gt(puffs.size(), 0)
	for w in puffs:
		var at := d.to_local(w.global_position)
		assert_true(absf(at.x) > HULL_HALF.x or absf(at.y) > HULL_HALF.y, "%s: puff at %s is outside the hull rectangle" % [mode, at])


func test_nothing_in_idle_or_returning(mode: String = use_parameters(MODES)) -> void:
	if mode == "assault":
		pass_test("the Assault harness has no hub idle")
		return
	var h = _world(mode)
	var idle := _spawn(h, {"engaged": false, "pos": Vector2(0, 0)})
	_run(idle, 4.0)
	assert_eq(idle.brain().phase, Phase.IDLE, "far from the player it idles")
	await _frame()
	assert_eq(_puffs(h).size(), 0, "IDLE lays no wake")
	assert_eq(idle.brain().wakes_spawned() + idle.brain().wakes_skipped(), 0)
	idle.queue_free()
	var d := _spawn(h, {"pos": Vector2(3000, 3000)})
	FIXTURE.hand_tick(d, DT)
	d.brain().phase = Phase.RETURNING
	_run(d, 4.0)
	await _frame()
	assert_eq(_puffs(h).size(), 0, "RETURNING lays no wake")
	assert_eq(d.brain().arena_snapshot()[0], true, "the snapshot is phase-driven: RETURNING is not a boss phase")


func test_nothing_during_the_assault_entry() -> void:
	var h = _world("assault")
	var d := _spawn(h, {"pos": Vector2(640.0, -300.0)})
	for i in 60:
		FIXTURE.hand_tick(d, DT)
	assert_eq(d.brain().phase, Phase.ENTER, "still entering")
	await _frame()
	assert_eq(_puffs(h).size(), 0, "ENTER lays no wake")
	assert_eq(d.brain().wakes_spawned() + d.brain().wakes_skipped(), 0)


func test_one_engine_dead_only_the_live_engine_burns_and_it_overburns(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	FIXTURE.hand_tick(d, DT)
	FIXTURE.kill_part(d, Dreadnought.ENGINE_PORT)
	assert_eq(d.brain().boss_phase(&"engines"), &"listing")
	var trails := _run(d, 5.0)
	await _frame()
	var puffs := _puffs(h)
	var live: PackedVector2Array = trails[Dreadnought.ENGINE_STARBOARD]
	var one_engine := floori(_trail_length(live) / SHIPPED.wake_spacing)
	assert_between(puffs.size(), floori(_trail_length(live) / SHIPPED.wake_spacing) - 1, floori(_trail_length(live) / SHIPPED.wake_spacing) + 1,
			"%s: one engine's worth" % mode)
	for w in puffs:
		assert_lte(_dist_to_trail(w.global_position, live), TRAIL_TOLERANCE, "%s: on the live engine's trail" % mode)
		assert_almost_eq(w.radius, 40.0 * SHIPPED.listing_wake_radius_factor, 0.001, "%s: radius × 1.3" % mode)
		assert_almost_eq(w.damage_radius, 40.0 * SHIPPED.listing_wake_radius_factor, 0.001, "%s: damage radius × 1.3" % mode)
		assert_almost_eq(w.duration, 3.0 * SHIPPED.listing_wake_life_factor, 0.001, "%s: life × 1.3" % mode)


func test_crippled_lays_no_wake_and_stops_the_one_before(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	_run(d, 2.0)
	FIXTURE.ladder(d, [Dreadnought.ENGINE_PORT, Dreadnought.ENGINE_STARBOARD])
	assert_eq(d.brain().boss_phase(&"engines"), &"crippled")
	await _frame()
	var before := _puffs(h).size()
	var spawned := d.brain().wakes_spawned()
	assert_gt(before, 0, "the twin-engine wake was laid first")
	_run(d, 4.0)
	await _frame()
	assert_eq(d.brain().wakes_spawned(), spawned, "%s: crippled lays nothing more" % mode)
	assert_eq(d.brain().phase, Phase.HOLD)
	assert_eq(d.brain().arena_snapshot(), [false, 1.0, 1.0])


func test_no_container_means_no_puff_and_no_error(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode, false)
	var d := _spawn(h)
	_run(d, 3.0)
	await _frame()
	assert_eq(get_tree().get_nodes_in_group(Hazards.CONTAINER_GROUP).size(), 0)
	assert_eq(d.brain().wakes_spawned(), 0, "%s: nothing was made" % mode)
	assert_gt(d.brain().wakes_skipped(), 0, "%s: the skips are counted" % mode)
	var strays := 0
	for n in h.root.find_children("*", "Node", true, false):
		if n is EngineWake:
			strays += 1
	assert_eq(strays, 0, "%s: no orphan puff anywhere" % mode)


func test_the_wake_never_burns_its_owner_but_does_burn_the_player(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	_run(d, 2.0)
	await _frame()
	var puffs := _puffs(h)
	assert_gt(puffs.size(), 0)
	var w := puffs[0]
	assert_eq(w.damage_exempt_group, d.owner_group(), "%s: the puff exempts the Dreadnought's group" % mode)
	assert_eq(w.hazard_info().exempt_group, d.owner_group(), "%s: and so does avoidance" % mode)
	var escort := FixtureShip.new()
	var hb := HurtBox.new()
	hb.name = "HurtBox"
	hb.received_damage.connect(escort._on_damage)
	escort.add_child(hb)
	escort.add_to_group(&"enemies")
	escort.add_to_group(d.owner_group())
	h.root.add_child(escort)
	escort.global_position = w.global_position
	var pilot := FixtureShip.new()
	var hb2 := HurtBox.new()
	hb2.name = "HurtBox"
	hb2.received_damage.connect(pilot._on_damage)
	pilot.add_child(hb2)
	pilot.add_to_group(&"player")
	h.root.add_child(pilot)
	pilot.global_position = w.global_position + Vector2(10.0, 0.0)
	var hp := d.health.current_health
	w.set_physics_process(false)
	for i in 33:
		w._physics_process(1.0 / 64.0)
	assert_eq(escort.taken.size(), 0, "%s: its own escort is not burned" % mode)
	assert_gt(pilot.taken.size(), 0, "%s: the player is" % mode)
	assert_eq(pilot.taken[0], 5)
	assert_eq(d.health.current_health, hp, "%s: the hull loses no HP to its wake" % mode)


func test_the_cap_of_live_puffs_is_respected(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h, {"props": {"wake_max_live": 6}})
	_run(d, 8.0)
	await _frame()
	assert_lte(_puffs(h).size(), 6, "%s: never more than wake_max_live live puffs" % mode)
	assert_eq(d.brain().wakes_spawned(), 6, "%s: filled to the cap" % mode)
	assert_gt(d.brain().wakes_skipped(), 0, "%s: the rest were skipped and counted" % mode)


func test_arena_snapshot_follows_the_engine_track(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	var brain := d.brain()
	assert_eq(brain.arena_snapshot(), [true, 1.0, 1.0], "%s: twin engines" % mode)
	FIXTURE.kill_part(d, Dreadnought.ENGINE_STARBOARD)
	assert_eq(brain.arena_snapshot(), [true, SHIPPED.listing_wake_radius_factor, SHIPPED.listing_wake_life_factor], "%s: listing overburns" % mode)
	FIXTURE.ladder(d, [[&"core", 0.35]])
	assert_eq(brain.arena_snapshot(), [true, SHIPPED.listing_wake_radius_factor, SHIPPED.listing_wake_life_factor], "%s: critical changes no arena field" % mode)
	FIXTURE.kill_part(d, Dreadnought.ENGINE_PORT)
	assert_eq(brain.arena_snapshot(), [false, 1.0, 1.0], "%s: crippled" % mode)

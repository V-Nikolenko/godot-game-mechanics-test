## The Heavy Gunship's boss ladder `controlled` -> `overheat` (hull at or below 60 %) -> `emergency` (at or below 30 %), its
## `phase_snapshot()` and the two hull overlays (docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.12, §4.10; Phase 18 t12), and the broadside
## wall each rung arms (§2.13, §4.11; t13). Intent tests.
##
## Hand-ticked at 1/60 (`_tick`, the `test_heavy_gunship.gd` driver) in both harnesses with the brain running; the route row flies a real
## `WaveManager` spawn through its follower (the `test_route_actions_heavy.gd` fixture). Damage goes in through the root `HurtBox`, the path a
## player's shot takes. Nothing here depends on the hull's facing, so no row needs `test_heavy_gunship.gd`'s frozen idle clock.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const SCENE: PackedScene = preload("res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn")
const SHIPPED: HeavyGunshipConfig = preload("res://assault/scenes/enemies/heavy_gunship/heavy_gunship_config.tres")  # read only
const Phase := HeavyGunshipBrain.Phase
const HullPhase := HeavyGunshipBrain.HullPhase

const DT := 1.0 / 60.0
const MODES := ["open_space", "assault"]
const ART := "res://assault/assets/sprites/enemies/heavy_gunship/"
const RUNGS: Array[StringName] = [&"controlled", &"overheat", &"emergency"]
const KEYS := {
	BossPhase.Change.MOVEMENT: &"movement", BossPhase.Change.ATTACKS: &"attacks", BossPhase.Change.VULNERABLE: &"vulnerable",
	BossPhase.Change.ARENA: &"arena", BossPhase.Change.REINFORCEMENTS: &"reinforcements", BossPhase.Change.VISUALS: &"visuals",
}
## The route row's hull spot (nose down, port = world +x) and a player inside the port battery's arc.
const ROUTE_AT := Vector2(500.0, 200.0)
const PORT_SPOT := Vector2(656.3, 568.2)
const ROUTE_DT := 1.0 / 64.0

var _root: Node


func after_each() -> void:
	_root = null


# ── Helpers ──────────────────────────────────────────────────────────────────────────────────────

func _world(mode: String):
	if _root != null and is_instance_valid(_root) and _root.is_inside_tree():
		_root.get_parent().remove_child(_root)  # its player and camera leave their groups; it is still freed with the test
	var h = HARNESS.open_space() if mode == "open_space" else HARNESS.assault()
	add_child_autofree(h.root)
	_root = h.root
	h.player.global_position = Vector2(640.0, 620.0) if h.is_assault else Vector2.ZERO
	return h


## A hand-ticked, engaged gunship inside the view (Assault) or at its held range (Open Space).
func _spawn(h, props: Dictionary = {}) -> HeavyGunship:
	var g := SCENE.instantiate() as HeavyGunship
	_brain(g).start_engaged = true
	_brain(g).rng_seed = 1
	g.config.engage_seconds = 1000.0
	for key in props:
		g.config.set(key, props[key])
	g.global_position = Vector2(560.0, 200.0) if h.is_assault else Vector2(0.0, -560.0)
	h.root.add_child(g)
	g.set_physics_process(false)
	return g


func _tick(g: HeavyGunship) -> void:
	var before := g.global_position
	g._physics_process(DT)
	g.global_position = before + g.velocity * DT


func _brain(g: HeavyGunship) -> HeavyGunshipBrain:
	return g.get_node("Brain") as HeavyGunshipBrain


## One hit through the root hurtbox that leaves the hull at [param hp].
func _hit_to(g: HeavyGunship, hp: int) -> void:
	g.hurt_box.received_damage.emit(g.health.current_health - hp)
	assert_eq(g.health.current_health, hp, "precondition: the hit left %d HP" % hp)


func _overlays(g: HeavyGunship) -> Array:
	return [(g.get_node("HeatOverlay") as Sprite2D).visible, (g.get_node("CriticalOverlay") as Sprite2D).visible]


func _vents_open(g: HeavyGunship) -> Array:
	return HeavyGunshipBrain.VENT_PARTS.map(func(id: StringName) -> bool: return g.modular_hull().module(id).is_vulnerable())


func _rungs(g: HeavyGunship) -> Array[StringName]:
	var out: Array[StringName] = []
	g.phase_driver().phase_entered.connect(func(_i: int, id: StringName) -> void: out.append(id))
	return out


func _changed(before: Dictionary, after: Dictionary) -> Array:
	var out: Array = after.keys().filter(func(k: StringName) -> bool: return before[k] != after[k])
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return out


func _declared(phase: BossPhase) -> Array:
	var out: Array = KEYS.keys().filter(func(bit: int) -> bool: return phase.changes & bit != 0).map(func(bit: int) -> StringName: return KEYS[bit])
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return out


# ══ The ladder ═══════════════════════════════════════════════════════════════════════════════════

func test_the_ladder_takes_its_thresholds_from_the_config() -> void:
	var h = _world("open_space")
	var d := _spawn(h).phase_driver()
	assert_eq(range(3).map(func(i: int) -> StringName: return d.phase(i).phase_id), RUNGS, "in `HullPhase` order")
	assert_eq(d.current_id(), &"controlled", "entered in _ready()")
	assert_eq([d.phase(1).health_ratio, d.phase(2).health_ratio], [SHIPPED.overheat_ratio, SHIPPED.emergency_ratio])
	assert_eq(_declared(d.phase(1)), [&"attacks", &"visuals"])
	assert_eq(_declared(d.phase(2)), [&"attacks", &"movement", &"visuals"])

	var early := _spawn(h, {"overheat_ratio": 0.8, "emergency_ratio": 0.5})
	_hit_to(early, 560)
	assert_eq(early.phase_driver().current_id(), &"overheat", "a private 0.8")
	_hit_to(early, 350)
	assert_eq(early.phase_driver().current_id(), &"emergency", "a private 0.5")
	var fresh := SCENE.instantiate() as HeavyGunship
	var shared := fresh.get_node("PhaseDriver") as BossPhaseDriver
	assert_eq([shared.phase(1).health_ratio, shared.phase(2).health_ratio], [0.6, 0.3], "the scene's shared phases were never written")
	fresh.free()


func test_a_band_starts_at_its_ratio_and_a_repair_changes_nothing(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var g := _spawn(h)
	var brain := _brain(g)
	_tick(g)
	for row in [[421, HullPhase.CONTROLLED], [420, HullPhase.OVERHEAT], [211, HullPhase.OVERHEAT], [210, HullPhase.EMERGENCY]]:
		_hit_to(g, row[0])
		assert_eq(g.phase_driver().current_index(), row[1], "%s: %d / 700, in the hit" % [mode, row[0]])
		assert_eq(_overlays(g), [row[1] >= HullPhase.OVERHEAT, row[1] >= HullPhase.EMERGENCY], "%s: %d / 700 overlays" % [mode, row[0]])
		_tick(g)
		assert_eq(brain.hull_phase, row[1], "%s: %d / 700: the brain's band" % [mode, row[0]])
	var before := g.phase_snapshot()
	assert_eq(g.repair(300), 300, "%s: precondition: a Support Ship's repair lands" % mode)
	_tick(g)
	assert_eq(g.phase_driver().current_id(), &"emergency", "%s: 510 / 700 after a repair: one way" % mode)
	assert_eq(brain.hull_phase, HullPhase.EMERGENCY, mode)
	assert_eq(_overlays(g), [true, true], "%s: both overlays stay" % mode)
	assert_eq(g.phase_snapshot(), before, "%s: and nothing else changes" % mode)


func test_one_hit_across_both_edges_is_one_band_signal(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var g := _spawn(h)
	var bands: Array = []
	_brain(g).hull_phase_changed.connect(func(p: int) -> void: bands.append(p))
	var rungs := _rungs(g)
	_tick(g)
	_hit_to(g, 100)
	_tick(g)
	_tick(g)
	assert_eq(rungs, [&"overheat", &"emergency"] as Array[StringName], "%s: the ladder enters both, in order" % mode)
	assert_eq(bands, [HullPhase.EMERGENCY], "%s: the brain emits once" % mode)
	assert_eq(_overlays(g), [true, true], mode)


## A write to `current_health` emits nothing, so the driver only learns of it from the brain's `evaluate()`.
func test_the_brain_reads_a_silent_health_write_on_its_tick() -> void:
	var h = _world("open_space")
	var g := _spawn(h)
	_tick(g)
	g.health.current_health = 420
	assert_eq(g.phase_driver().current_id(), &"controlled")
	_tick(g)
	assert_eq([g.phase_driver().current_id(), _brain(g).hull_phase], [&"overheat", HullPhase.OVERHEAT])


# ══ §25 ══════════════════════════════════════════════════════════════════════════════════════════

func test_each_rung_changes_exactly_its_declared_aspects(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var g := _spawn(h)
	var fresh := g.phase_snapshot()
	assert_eq(fresh.keys(), [&"movement", &"attacks", &"vulnerable", &"arena", &"reinforcements", &"visuals"], "%s: the six keys" % mode)
	_tick(g)
	assert_eq(g.phase_snapshot(), fresh, "%s: the first tick changes nothing" % mode)
	var before := fresh
	for step in [[420, 1], [210, 2]]:
		_hit_to(g, step[0])
		var phase := g.phase_driver().phase(step[1])
		var after := g.phase_snapshot()
		assert_eq(g.phase_driver().current_id(), phase.phase_id)
		assert_eq(_changed(before, after), _declared(phase), "%s: %s" % [mode, phase.phase_id])
		for i in 90:  # tracking, bursts and boosts: cycles inside a phase, not changes of it
			_tick(g)
		assert_eq(g.phase_snapshot(), after, "%s: %s: steady inside the phase" % [mode, phase.phase_id])
		before = after
	assert_eq(before[&"movement"], [_brain(g).held_range(), true], "%s: the snapshot's range is the one the brain holds" % mode)
	assert_eq(before[&"attacks"].slice(2), [TurretMount.Variant.BROADSIDE_WALL, 2], "%s: emergency: the wall, twice a burst" % mode)
	assert_eq(fresh[&"attacks"].slice(2), [TurretMount.Variant.BURST_CANNON, 0], "%s: controlled: the aimed burst" % mode)


# ══ The broadside wall (§2.13 / §4.11) ═══════════════════════════════════════════════════════════

## The hull held nose down with the player off its port beam: inside the port battery's arc and outside the cannon's and the starboard's.
func _wall_world(mode: String) -> Array:
	var h = _world(mode)
	var at := Vector2(560.0, 200.0) if h.is_assault else Vector2.ZERO
	h.player.global_position = at + Vector2(SHIPPED.assault_preferred_range, 0.0)
	var g := _spawn(h)
	g.global_position = at
	return [g, at]


func _held_tick(g: HeavyGunship, at: Vector2) -> void:
	_tick(g)
	g.global_position = at
	g.rotation = 0.0
	g.velocity = Vector2.ZERO


func _battery(g: HeavyGunship, slot: int, id := HeavyGunshipBrain.BATTERY_PORT) -> TurretMount:
	return g.modular_hull().mounts_of(id)[slot]


## `[tick, rounds]` for every tick on which [param mount] released any, filled as the run goes; the caller advances `tick[0]`.
func _volleys(mount: TurretMount, tick: Array) -> Array:
	var out: Array = []
	mount.round_fired.connect(func(_p: Node2D) -> void:
		if out.is_empty() or out[-1][0] != tick[0]:
			out.append([tick[0], 0])
		out[-1][1] += 1)
	return out


func test_each_rung_fires_its_own_weapon(mode: String = use_parameters(MODES)) -> void:
	var w := _wall_world(mode)
	var g: HeavyGunship = w[0]
	var at: Vector2 = w[1]
	var tick := [0]
	var live: Array = []
	for slot in 2:
		_battery(g, slot).round_fired.connect(func(p: Node2D) -> void: live.append(p))
	var aimed := _volleys(_battery(g, 0), tick)
	var walls := _volleys(_battery(g, 1), tick)
	for i in 240:
		tick[0] += 1
		_held_tick(g, at)
	assert_gt(aimed.size(), 0, "%s: controlled: the aimed burst fires" % mode)
	assert_eq(walls, [], "%s: controlled: no wall" % mode)

	for rung: Array in [[420, 1], [210, 2]]:
		# Let a burst in progress finish before the hit, so every round counted below belongs to the new rung.
		while _battery(g, 0).phase() == TurretMount.Phase.FIRE or _battery(g, 1).phase() == TurretMount.Phase.FIRE:
			tick[0] += 1
			_held_tick(g, at)
		_hit_to(g, rung[0])
		# Hand-ticked rounds never expire: hand them back between the rungs, so no pool runs dry.
		for p: Node2D in live:
			p.emit_signal(&"expired")
		live.clear()
		await get_tree().process_frame
		aimed.clear()
		walls.clear()
		var heat_before := _brain(g).heat
		for i in 10 * 60:
			tick[0] += 1
			_held_tick(g, at)
		var label := "%s: %s" % [mode, g.phase_driver().current_id()]
		assert_eq(aimed, [], "%s: the aimed burst is silent" % label)
		assert_gte(walls.size(), 2 * rung[1], "%s: at least two bursts in 10 s" % label)
		for volley: Array in walls:
			assert_eq(volley[1], 5, "%s: five rounds at once" % label)
		# The walls of one burst are a burst gap apart, bursts a cooldown apart.
		var bursts: Array[int] = [1]
		for i in range(1, walls.size()):
			if float(walls[i][0] - walls[i - 1][0]) * DT < 1.0:
				assert_almost_eq(float(walls[i][0] - walls[i - 1][0]) * DT, 0.35, DT + 1e-6, "%s: the gap inside a burst" % label)
				bursts[-1] += 1
			else:
				bursts.append(1)
		assert_eq(bursts.slice(0, bursts.size() - 1).filter(func(n: int) -> bool: return n != rung[1]), [], "%s: %d wall(s) a burst %s" % [label, rung[1], bursts])
		assert_eq(bursts[0], rung[1], "%s: walls per burst" % label)
		if rung[1] == 1:
			assert_eq(_brain(g).heat - heat_before, walls.size(), "%s: one heat per burst" % label)
		else:
			assert_eq(_brain(g).heat, heat_before, "%s: no heat in emergency" % label)


func test_a_dead_battery_fires_neither_weapon(mode: String = use_parameters(MODES)) -> void:
	for hp: int in [700, 420, 210]:
		var w := _wall_world(mode)
		var g: HeavyGunship = w[0]
		var port := g.modular_hull().module(HeavyGunshipBrain.BATTERY_PORT)
		var n := [0]
		for mount in port.mounts():
			mount.round_fired.connect(func(_p: Node2D) -> void: n[0] += 1)
		port.destroy()
		if hp < 700:
			_hit_to(g, hp)
		for i in 360:
			_held_tick(g, w[1])
		assert_eq(n[0], 0, "%s: %d HP: nothing from the wreck" % [mode, hp])
		for mount in port.mounts():
			assert_eq(mount.phase(), TurretMount.Phase.UNPOWERED, mode)


func test_a_burst_firing_at_overheat_finishes_and_a_charge_is_cancelled(mode: String = use_parameters(MODES)) -> void:
	for want: int in [TurretMount.Phase.FIRE, TurretMount.Phase.TELEGRAPH]:
		var w := _wall_world(mode)
		var g: HeavyGunship = w[0]
		var at: Vector2 = w[1]
		var aimed := _battery(g, 0)
		var n := [0]
		aimed.round_fired.connect(func(_p: Node2D) -> void: n[0] += 1)
		var guard := 0
		while guard < 600 and not (aimed.phase() == want and (want != TurretMount.Phase.FIRE or n[0] == 1)):
			_held_tick(g, at)
			guard += 1
		assert_eq(aimed.phase(), want, "%s: precondition" % mode)
		_hit_to(g, 420)
		for i in 300:
			_held_tick(g, at)
		assert_eq(n[0], 4 if want == TurretMount.Phase.FIRE else 0, "%s: %s at the switch" % [mode, TurretMount.Phase.keys()[want]])


## The wall mounts draw from their own generators, so the brain's sequence (and every fight built on it) is what it was without them.
func test_the_brains_generator_is_not_moved_by_the_wall_mounts() -> void:
	var states: Array = []
	var mounts: Array[int] = []
	for strip: bool in [false, true]:
		var h = _world("open_space")
		var g := SCENE.instantiate() as HeavyGunship
		_brain(g).rng_seed = 9
		if strip:
			for id: String in ["BatteryPort", "BatteryStarboard"]:
				var slot := g.get_node("Modules/%s/MountSlots/Slot1" % id)
				slot.get_parent().remove_child(slot)
				slot.free()
		h.root.add_child(g)
		g.set_physics_process(false)
		states.append(_brain(g).rng.state)
		mounts.append(g.modular_hull().mounts_of(HeavyGunshipBrain.BATTERY_PORT).size())
	assert_eq(mounts, [2, 1], "precondition: the second world has no wall slot")
	assert_eq(states[0], states[1], "the same state after _ready()")


# ══ Vents and overlays ═══════════════════════════════════════════════════════════════════════════

func test_off_a_route_the_vents_open_only_in_vent(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var g := _spawn(h)
	var brain := _brain(g)
	for hp in [700, 420]:
		g.health.set_health(hp)
		for i in 30:
			_tick(g)
			assert_ne(brain.phase, Phase.VENT, "%s: precondition" % mode)
		assert_eq(_vents_open(g), [false, false], "%s: %d HP outside VENT" % [mode, hp])
	brain.heat = SHIPPED.heat_limit
	_tick(g)
	assert_eq(brain.phase, Phase.VENT, "%s: a full heat vents" % mode)
	assert_eq(_vents_open(g), [true, true], mode)
	_hit_to(g, 210)
	_tick(g)
	assert_eq(brain.phase, Phase.EMERGENCY, "%s: emergency ends a VENT" % mode)
	for i in 30:
		_tick(g)
		assert_eq(_vents_open(g), [false, false], "%s: and no vent opens again" % mode)


func test_the_overlays_lie_over_the_hull_and_under_the_parts() -> void:
	var h = _world("open_space")
	var g := _spawn(h)
	var order := ["Sprite2D", "HeatOverlay", "CriticalOverlay", "Modules"].map(func(n: String) -> int: return g.get_node(n).get_index())
	assert_eq(order, [order[0], order[0] + 1, order[0] + 2, order[3]])
	assert_gt(order[3], order[2], "parts draw over the overlays")
	assert_eq((g.get_node("HeatOverlay") as Sprite2D).texture.resource_path, ART + "heat_overlay.png")
	assert_eq((g.get_node("CriticalOverlay") as Sprite2D).texture.resource_path, ART + "critical_overlay.png")
	assert_eq(_overlays(g), [false, false], "a fresh hull shows neither")


# ══ On a route ═══════════════════════════════════════════════════════════════════════════════════

## The brain is suspended on a route, so the root's ladder is all that hears the damage. A four-burst battery cue runs in OVERHEAT (off a route it
## would vent); its bursts are walls. Each route rung changes ATTACKS (the armed weapon and its walls) and VISUALS.
func test_on_a_route_each_rung_changes_two_aspects_and_the_vents_never_open() -> void:
	var h = _world("assault")
	h.player.global_position = PORT_SPOT
	(h.root.get_node("ArenaCamera") as ArenaCamera).set_physics_process(false)
	var wm := WaveManager.new()
	wm.enemy_container = h.root
	h.root.add_child(wm)
	wm.set_physics_process(false)
	var cue := RouteCue.new()
	cue.time = 1.0
	cue.action = &"battery"
	cue.params = {"side": "port", "bursts": 4}
	var route := EnemyRoute.new()
	route.curve = Curve2D.new()
	route.curve.add_point(ROUTE_AT)
	route.curve.add_point(ROUTE_AT + Vector2(0.0, 40.0))
	route.speed = 1.0
	route.cues.assign([cue])
	var g := wm.spawn_now({"ship": {"scene": SCENE}, "route": route, "rng_seed": 4242}) as HeavyGunship
	var follower := g.get_node("RouteFollower") as RouteFollower
	follower.set_physics_process(false)
	var fired: Array = follower.actions().get(&"fired")
	var port := g.modular_hull().mounts_of(HeavyGunshipBrain.BATTERY_PORT)[1]
	follower._physics_process(ROUTE_DT)
	assert_true(g.is_ai_suspended(), "precondition: the brain is suspended")

	var before := g.phase_snapshot()
	_hit_to(g, 420)
	assert_eq(_overlays(g), [true, false], "on the hit, before any tick")
	var after := g.phase_snapshot()
	assert_eq(_changed(before, after), [&"attacks", &"visuals"], "route: overheat")
	var opened := [false, false]
	while follower.route_time() < 1.0 + 4.0 * 0.6 + 3.0 * 2.6 + 0.6:
		follower._physics_process(ROUTE_DT)
		opened = [opened[0] or _vents_open(g)[0], opened[1] or _vents_open(g)[1]]
	# Hand-ticked rounds never expire, so the pool could run dry: a refused round still counts as a shot of the burst.
	assert_eq(fired.size() + int(port.get(&"shots_refused")), 20, "precondition: four walls went out in OVERHEAT")
	assert_eq(opened, [false, false], "the vents never open on a route")
	assert_eq(g.phase_snapshot(), after, "steady inside the phase")

	_hit_to(g, 210)
	assert_eq(_overlays(g), [true, true])
	assert_eq(_changed(after, g.phase_snapshot()), [&"attacks", &"visuals"], "route: emergency")
	for i in 400:
		follower._physics_process(ROUTE_DT)
		assert_eq(_vents_open(g), [false, false])
	assert_eq([_brain(g).emergency_boosts, _brain(g).vents_opened], [0, 0], "no boost and no VENT: the phase never flies the ship")


# ── Wreck sparks (§4.12) ─────────────────────────────────────────────────────────────────────────

func test_a_wrecked_gun_sparks_and_an_intact_gun_or_wrecked_vent_does_not(mode: String = use_parameters(MODES)) -> void:
	var g := _spawn(_world(mode))
	var hull := g.modular_hull()
	for id in [&"battery_port", &"battery_starboard", &"cannon", &"missiles"]:
		var sparks := hull.module(id).get_node("WreckSparks") as WreckSparks
		assert_false(sparks.is_running(), "%s intact" % id)
	hull.module(&"battery_port").destroy()
	hull.module(&"vent_port").destroy()  # the gunship has no engine part; a vent is its non-weapon one
	assert_true((hull.module(&"battery_port").get_node("WreckSparks") as WreckSparks).is_running(), "the wrecked battery")
	assert_false((hull.module(&"cannon").get_node("WreckSparks") as WreckSparks).is_running(), "an intact gun")
	assert_null(hull.module(&"vent_port").get_node_or_null("WreckSparks"), "a vent never sparks")

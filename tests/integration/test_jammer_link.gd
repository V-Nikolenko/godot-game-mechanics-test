## A jamming tower linked to a turret group (docs/plans/cmug352ue00egm52wcypbbwit/3-plan.md §2.2; Phase 20 t2). INTENT tests.
##
## Phase 20 t3 adds the two places that author a link: the hub's defense site and the `jammed_pair` Assault preset (plan §2.3).
##
## While the linked tower is lit every member turret's cooldown is shorter; killing it ends the bonus for good and stuns the
## group; an EMP, a pulsed field's quiet part or the tower leaving only switch the bonus off. Behaviour rows run in both
## harnesses, hand-ticked, built like `test_turret_group.gd`'s (the group, every member and the towers' fields are ticked by
## the row, in the engine's parent-first order).
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const TURRET: PackedScene = preload("res://assault/scenes/enemies/defense_turret/defense_turret.tscn")
const SOURCE: PackedScene = preload("res://assault/scenes/enemies/power_source/power_source.tscn")
const GENERATOR: PackedScene = preload("res://assault/scenes/enemies/shield_generator/shield_generator.tscn")
const FENCE: PackedScene = preload("res://assault/scenes/structures/laser_fence/laser_fence.tscn")
const LOCAL: PackedScene = preload("res://assault/scenes/enemies/jamming_structure/jamming_structure.tscn")
const SECTOR: PackedScene = preload("res://assault/scenes/enemies/sector_jammer/sector_jammer.tscn")
const PULSED: PackedScene = preload("res://assault/scenes/enemies/pulsed_jammer/pulsed_jammer.tscn")
const TOWERS := [LOCAL, SECTOR, PULSED]
const HUB: PackedScene = preload("res://open_space/scenes/levels/sector_hub.tscn")

const MODES := ["open_space", "assault"]
const DT := 1.0 / 60.0
const G := Vector2(640.0, 250.0)
## Inside every turret's reach from `G` and inside the Assault view.
const PLAYER_AT := Vector2(640.0, 520.0)
const LETHAL := 10000
const SEED := 11
const LINKED_FACTOR := 0.75
const BURST := TurretMount.Variant.BURST_CANNON
const ROCKET := TurretMount.Variant.ROCKET_BATTERY
const RING := TurretMount.Variant.PULSE_RING
const SWEEP := TurretMount.Variant.SWEEP_BEAM
const LANCE := TurretMount.Variant.LANCE
const BEAM := TurretMount.Variant.BEAM_CANNON
## A tower's slot / spot clear of every turret-to-player line.
const TOWER_OFFSET := Vector2(-100.0, -130.0)


func after_each() -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.NORMAL)


func _world(mode: String):
	var h = HARNESS.open_space() if mode == "open_space" else HARNESS.assault()
	add_child_autofree(h.root)
	h.player.global_position = PLAYER_AT
	return h


## A code-built group: one `TurretGroupSlot` per `[scene, variant, offset]`.
func _group_of(specs: Array) -> TurretGroup:
	var g := TurretGroup.new()
	g.rng_seed = SEED
	for i in specs.size():
		var spec: Array = specs[i]
		var slot := TurretGroupSlot.new()
		slot.name = "Slot%d" % i
		slot.member_scene = spec[0]
		slot.variant = spec[1]
		slot.position = spec[2]
		g.add_child(slot)
	return g


func _spawn(h, g: TurretGroup) -> Array[Node2D]:
	g.position = G
	h.root.add_child(g)
	g.spawn_members()
	g.set_physics_process(false)
	var members := g.members()
	for m in members:
		_freeze(m)
	return members


## A tower standing beside a group (not one of its members), in the harness.
func _tower(h, at: Vector2 = G + TOWER_OFFSET, scene: PackedScene = LOCAL, node_name: String = "Tower") -> JammingStructure:
	var tower := scene.instantiate() as JammingStructure
	tower.name = node_name
	tower.position = at
	h.root.add_child(tower)
	_freeze(tower)
	return tower


func _freeze(m: Node) -> void:
	m.set_physics_process(false)
	var drift := m.get_node_or_null("AssaultDrift") as AssaultDrift
	if drift != null:
		drift.set_physics_process(false)
	if m is JammingStructure:
		m.set_process(false)
		(m as JammingStructure).field().set_physics_process(false)


func _alive(node: Variant) -> bool:
	return is_instance_valid(node) and not (node as Node).is_queued_for_deletion()


func _step(g: TurretGroup, drive: Array, n: int = 1) -> void:
	for i in n:
		g.tick(DT)
		for m in drive:
			if not _alive(m):
				continue
			m._physics_process(DT)
			if m is JammingStructure:
				(m as JammingStructure).field()._physics_process(DT)


func _ticks(seconds: float) -> int:
	return int(round(seconds / DT))


func _kill(e: BaseEnemy) -> void:
	e.hurt_box.received_damage.emit(LETHAL)


func _tower_in(members: Array) -> JammingStructure:
	for m in members:
		if m is JammingStructure:
			return m
	return null


func _turrets(members: Array) -> Array[DefenseTurret]:
	var out: Array[DefenseTurret] = []
	for m in members:
		if m is DefenseTurret:
			out.append(m)
	return out


func _mount(t: DefenseTurret) -> TurretMount:
	return t.mounts()[0]


func _factor(t: DefenseTurret) -> float:
	return _mount(t).cooldown_factor


## Makes every round of `mount` live exactly its `ProjectileLifetime.max_time` (the pool sizes' own worst case) on the row's
## clock: it is frozen as it leaves and expired when due. Fills `flying` with `[round, due tick]`.
func _hold_rounds(mount: TurretMount, clock: Array, flying: Array) -> void:
	mount.round_fired.connect(func(round_: Node2D) -> void:
		round_.process_mode = Node.PROCESS_MODE_DISABLED
		var life := round_.get_node("ProjectileLifetime") as ProjectileLifetime
		flying.append([round_, clock[0] + _ticks(life.max_time)]))


## The due rounds go back to their pools. A pool recycles on a deferred call; the row calls it at once instead of waiting a
## frame per tick (the queued call dies with the freed world, or finds the round already idle).
func _expire_due(clock: Array, flying: Array) -> void:
	for i in range(flying.size() - 1, -1, -1):
		if flying[i][1] > clock[0]:
			continue
		var round_ := flying[i][0] as Node
		flying.remove_at(i)
		var pools: Array = round_.get_signal_connection_list(&"expired") \
				.map(func(c: Dictionary) -> Object: return (c["callable"] as Callable).get_object()) \
				.filter(func(o: Object) -> bool: return o is BulletPool)
		round_.emit_signal(&"expired")
		for pool: BulletPool in pools:
			pool.call(&"_recycle", round_)


## The tick numbers of `mount`'s TELEGRAPH and FIRE starts and of its shots, filled while the row steps with `clock[0]`.
func _record(mount: TurretMount, clock: Array, flying: Array = []) -> Dictionary:
	var log := {"telegraphs": [], "fires": [], "shots": [], "speeds": [], "damage": [], "flying": flying}
	_hold_rounds(mount, clock, flying)
	mount.phase_changed.connect(func(p: int) -> void:
		if p == TurretMount.Phase.TELEGRAPH:
			log["telegraphs"].append(clock[0])
		elif p == TurretMount.Phase.FIRE:
			log["fires"].append(clock[0]))
	mount.round_fired.connect(func(round_: Node2D) -> void:
		log["shots"].append(clock[0])
		log["speeds"].append(round_.get("speed"))
		log["damage"].append((round_.get_node("HitBox") as HitBox).damage))
	return log


## [param log] is a `_record()` of one of the driven mounts; its rounds are recycled as they would expire.
func _run_logged(g: TurretGroup, drive: Array, clock: Array, log: Dictionary, seconds: float) -> void:
	for i in _ticks(seconds):
		clock[0] += 1
		_step(g, drive)
		_expire_due(clock, log["flying"])


func _gaps(at: Array) -> Array:
	var out: Array = []
	for i in range(1, at.size()):
		out.append(at[i] - at[i - 1])
	return out


## The unlinked run is the yardstick of three rows: one per mode.
var _lone_runs: Dictionary = {}


func _lone_run(mode: String) -> Dictionary:
	if not _lone_runs.has(mode):
		_lone_runs[mode] = _burst_run(mode, -1.0)
	return _lone_runs[mode]


## One burst turret for 30 s; `factor` < 0 places no tower, else a tower in the group with that link factor.
func _burst_run(mode: String, factor: float) -> Dictionary:
	var h = _world(mode)
	var specs := [[TURRET, BURST, Vector2.ZERO]]
	if factor >= 0.0:
		specs.append([LOCAL, -1, TOWER_OFFSET])
	var g := _group_of(specs)
	var members := _spawn(h, g)
	if factor >= 0.0:
		_tower_in(members).config.link_cooldown_factor = factor  # the tower's private copy
	var turret := _turrets(members)[0]
	var clock := [0]
	var log := _record(_mount(turret), clock)
	_run_logged(g, members, clock, log, 30.0)
	log["factor"] = _factor(turret)
	log["cooldown"] = _mount(turret).cooldown_seconds
	h.root.free()
	return log


# ── Lit ─────────────────────────────────────────────────────────────────────────────────────────────────────────────

func test_a_lit_tower_shortens_the_cooldown_and_nothing_else(mode: String = use_parameters(MODES)) -> void:
	var lone := _lone_run(mode)
	var linked := _burst_run(mode, LINKED_FACTOR)
	assert_eq(linked.factor, LINKED_FACTOR, "%s: the shipped factor reached the mount" % mode)
	assert_eq(lone.factor, 1.0, "%s: no tower, no factor" % mode)
	assert_gt(linked.telegraphs.size(), lone.telegraphs.size(), "%s: more bursts in 30 s" % mode)
	var shorter := (1.0 - LINKED_FACTOR) * float(lone.cooldown) / DT
	var lone_gaps := _gaps(lone.telegraphs)
	var linked_gaps := _gaps(linked.telegraphs)
	assert_gt(lone_gaps.size(), 3, "%s: enough bursts to compare" % mode)
	for i in mini(lone_gaps.size(), linked_gaps.size()):
		assert_almost_eq(float(lone_gaps[i] - linked_gaps[i]), shorter, 1.0, "%s: gap %d is shorter by the cooldown's quarter" % [mode, i])
	assert_eq(linked.fires[0] - linked.telegraphs[0], lone.fires[0] - lone.telegraphs[0], "%s: the warning is as long" % mode)
	assert_eq(linked.speeds[0], lone.speeds[0], "%s: rounds no faster" % mode)
	assert_eq(linked.damage[0], lone.damage[0], "%s: and no stronger" % mode)


func test_a_factor_of_one_fires_on_exactly_the_ticks_of_an_unlinked_turret(mode: String = use_parameters(MODES)) -> void:
	var lone := _lone_run(mode)
	var linked := _burst_run(mode, 1.0)
	assert_gt(lone.shots.size(), 20, "%s: sanity, it fires" % mode)
	assert_eq(linked.shots, lone.shots, "%s: identical shot ticks" % mode)


func test_the_tower_draws_a_line_to_each_turret_only_while_the_link_is_on(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var g := _group_of([[TURRET, BURST, Vector2(-120.0, 0.0)], [TURRET, RING, Vector2(120.0, 0.0)], [SOURCE, -1, Vector2.ZERO],
			[LOCAL, -1, TOWER_OFFSET]])
	var members := _spawn(h, g)
	var tower := _tower_in(members)
	_step(g, members)
	var lines := tower.link_lines()
	assert_eq(lines.size(), 2, "%s: one per turret, none to the reactor or itself" % mode)
	var ends := []
	for line in lines:
		assert_true(line.top_level)
		assert_eq(line.width, 2.0)
		assert_eq(line.default_color, Color(1.0, 0.92, 0.7, 0.6))
		assert_almost_eq(line.points[0].distance_to(tower.global_position), 0.0, 0.01)
		ends.append(line.points[1])
	for turret in _turrets(members):
		assert_has(ends, turret.global_position, "%s: a line ends on %s" % [mode, turret.name])
	tower.apply_emp(1.0, null)
	_step(g, members)
	assert_eq(tower.link_lines().size(), 0, "%s: no line while the link is off" % mode)


# ── Suppressed and pulsed ───────────────────────────────────────────────────────────────────────────────────────────

func test_an_emp_on_the_tower_cuts_the_link_for_its_window(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var g := _group_of([[TURRET, BURST, Vector2.ZERO], [LOCAL, -1, TOWER_OFFSET]])
	var changes: Array = []
	g.jammer_link_changed.connect(func(on: bool) -> void: changes.append(on))
	var members := _spawn(h, g)
	var turret := _turrets(members)[0]
	var tower := _tower_in(members)
	_step(g, members)
	assert_eq(_factor(turret), LINKED_FACTOR, "%s: lit" % mode)
	tower.apply_emp(1.0, null)
	_step(g, members)
	assert_eq(_factor(turret), 1.0, "%s: suppressed" % mode)
	_step(g, members, _ticks(0.8))
	assert_eq(_factor(turret), 1.0, "%s: still suppressed" % mode)
	_step(g, members, _ticks(0.3))
	assert_eq(_factor(turret), LINKED_FACTOR, "%s: back when lit again" % mode)
	assert_eq(changes, [true, false, true], "%s: told on each change, once" % mode)


func test_a_pulsed_tower_helps_only_while_its_field_is_lit(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var g := _group_of([[TURRET, BURST, Vector2.ZERO], [PULSED, -1, TOWER_OFFSET]])
	var members := _spawn(h, g)
	var turret := _turrets(members)[0]
	var field := _tower_in(members).field()
	var seen := {}
	var was: Array = []
	for i in _ticks(7.5):
		_step(g, members)
		var lit := field.phase() == HazardField.Phase.ACTIVE
		# The group ticks before the tower's field, so it reads the phase the field had a tick ago.
		if was.size() > 0:
			assert_eq(_factor(turret), LINKED_FACTOR if was.back() else 1.0, "%s: tick %d" % [mode, i])
		was.append(lit)
		seen[field.phase()] = true
	assert_eq(seen.size(), 3, "%s: the run saw the whole cycle" % mode)
	assert_eq(was.filter(func(lit: bool) -> bool: return lit).size() > 0, true)


# ── Killed, or gone ─────────────────────────────────────────────────────────────────────────────────────────────────

func test_killing_the_tower_stuns_the_group_for_two_seconds_and_ends_the_bonus(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var g := _group_of([[TURRET, BURST, Vector2.ZERO], [GENERATOR, -1, Vector2(160.0, -40.0)], [FENCE, -1, Vector2(0.0, -200.0)],
			[LOCAL, -1, TOWER_OFFSET]])
	var members := _spawn(h, g)
	var turret := _turrets(members)[0]
	var tower := _tower_in(members)
	var generator := members.filter(func(m: Node) -> bool: return m is ShieldGenerator)[0] as ShieldGenerator
	var fence := members.filter(func(m: Node) -> bool: return m is LaserFence)[0] as LaserFence
	var clock := [0]
	var log := _record(_mount(turret), clock)
	_run_logged(g, members, clock, log, 4.0)
	var fence_phase := fence.beam().phase()
	assert_eq(fence_phase, EnemyBeam.Phase.ACTIVE, "%s: sanity, the fence is lit" % mode)
	assert_eq(_factor(turret), LINKED_FACTOR, "%s: sanity, linked" % mode)

	_kill(tower)
	assert_true(turret.is_emp_disrupted(), "%s: the turret is stunned in the same call" % mode)
	assert_true(generator.is_emp_disrupted(), "%s: and the generator" % mode)
	assert_eq(_factor(turret), 1.0, "%s: the bonus is gone in the same call" % mode)
	assert_false(g.is_jammer_linked(), "%s: the tower is forgotten" % mode)
	assert_true(g.is_powered(), "%s: a jammer is no power source" % mode)

	var shots: int = log.shots.size()
	_run_logged(g, members, clock, log, 2.0 - 2.0 * DT)
	assert_true(turret.is_emp_disrupted(), "%s: still stunned just short of 2 s" % mode)
	assert_eq(log.shots.size(), shots, "%s: silent" % mode)
	assert_eq(fence.beam().phase(), fence_phase, "%s: the fence never stops" % mode)
	_run_logged(g, members, clock, log, 4.0 * DT)
	assert_false(turret.is_emp_disrupted(), "%s: over after 2 s" % mode)

	log.telegraphs.clear()
	_run_logged(g, members, clock, log, 10.0)
	assert_gt(log.shots.size(), shots, "%s: it fires again by itself" % mode)
	var lone_gaps := _gaps(_lone_run(mode).telegraphs)
	var gaps := _gaps(log.telegraphs)
	assert_gt(gaps.size(), 0, "%s: two bursts after the stun" % mode)
	for gap: int in gaps:
		assert_almost_eq(float(gap), float(lone_gaps[0]), 1.0, "%s: at the unlinked pace" % mode)


func test_a_tower_that_leaves_without_dying_is_only_forgotten(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var g := _group_of([[TURRET, BURST, Vector2.ZERO]])
	var tower := _tower(h)
	var members := _spawn(h, g)
	var turret := _turrets(members)[0]
	g.link_jammer(tower)
	_step(g, members)
	assert_eq(_factor(turret), LINKED_FACTOR, "%s: sanity" % mode)
	h.root.remove_child(tower)
	autofree(tower)
	assert_eq(_factor(turret), 1.0, "%s: no tower, no bonus" % mode)
	assert_false(turret.is_emp_disrupted(), "%s: and no stun" % mode)
	assert_false(g.is_jammer_linked())


## A turret, a ring turret, the reactor and the tower: `[group, members, turrets, source, tower]`.
func _powered_and_linked(mode: String) -> Array:
	var h = _world(mode)
	var g := _group_of([[TURRET, BURST, Vector2(-120.0, 0.0)], [TURRET, RING, Vector2(120.0, 0.0)], [SOURCE, -1, Vector2.ZERO],
			[LOCAL, -1, TOWER_OFFSET]])
	var members := _spawn(h, g)
	_step(g, members, 2)
	var source := members.filter(func(m: Node) -> bool: return m is PowerSource)[0] as PowerSource
	return [g, members, _turrets(members), source, _tower_in(members)]


func _assert_dark(g: TurretGroup, members: Array, turrets: Array, label: String) -> void:
	var shots := [0]
	for t: DefenseTurret in turrets:
		_mount(t).round_fired.connect(func(_r: Node2D) -> void: shots[0] += 1)
	_step(g, members, _ticks(6.0))
	assert_false(g.is_powered(), label)
	assert_eq(shots[0], 0, "%s: no shot ever again" % label)
	for t: DefenseTurret in turrets:
		assert_eq(_mount(t).phase(), TurretMount.Phase.UNPOWERED, "%s: %s stays down" % [label, t.name])
		assert_eq(_factor(t), 1.0, "%s: no bonus in the dark" % label)


func test_reactor_first_then_tower_is_dark_with_no_stun(mode: String = use_parameters(MODES)) -> void:
	var site := _powered_and_linked(mode)
	var g: TurretGroup = site[0]
	var tower: JammingStructure = site[4]
	assert_eq(tower.link_lines().size(), 2, "%s: sanity" % mode)
	_kill(site[3])
	assert_eq(_factor(site[2][0]), 1.0, "%s: the bonus goes with the power" % mode)
	assert_eq(tower.link_lines().size(), 0, "%s: and the lines" % mode)
	assert_eq(tower.field().phase(), HazardField.Phase.ACTIVE, "%s: the tower keeps jamming the player" % mode)
	assert_true(tower.field().hazard_info().disables_abilities)
	_kill(tower)
	for t: DefenseTurret in site[2]:
		assert_false(t.is_emp_disrupted(), "%s: a dark group is not stunned" % mode)
	_assert_dark(g, site[1], site[2], mode)


func test_tower_first_then_reactor_stays_dark_after_the_stun(mode: String = use_parameters(MODES)) -> void:
	var site := _powered_and_linked(mode)
	_kill(site[4])
	assert_true((site[2][0] as DefenseTurret).is_emp_disrupted(), "%s: stunned" % mode)
	_step(site[0], site[1], _ticks(0.5))
	_kill(site[3])
	_assert_dark(site[0], site[1], site[2], mode)


func test_both_in_one_frame_leave_the_group_dark(mode: String = use_parameters(MODES)) -> void:
	for tower_first: bool in [true, false]:
		var site := _powered_and_linked(mode)
		_kill(site[4] if tower_first else site[3])
		_kill(site[3] if tower_first else site[4])
		_assert_dark(site[0], site[1], site[2], "%s, tower first %s" % [mode, tower_first])


func test_a_turret_destroyed_while_linked_leaves_the_link_on_the_rest(mode: String = use_parameters(MODES)) -> void:
	var site := _powered_and_linked(mode)
	var g: TurretGroup = site[0]
	var tower: JammingStructure = site[4]
	var survivor: DefenseTurret = site[2][1]
	_kill(site[2][0])
	_step(g, site[1], 2)
	assert_eq(tower.link_lines().size(), 1, "%s: its line is gone" % mode)
	assert_eq(_factor(survivor), LINKED_FACTOR)
	_kill(tower)
	assert_true(survivor.is_emp_disrupted(), "%s: the rest is still stunned" % mode)


func test_two_towers_give_the_smaller_factor_and_never_multiply(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var g := _group_of([[TURRET, BURST, Vector2.ZERO]])
	var strong := _tower(h)
	var weak := _tower(h, G + Vector2(100.0, -130.0), LOCAL, "Weak")
	weak.config.link_cooldown_factor = 0.9  # its private copy
	var members := _spawn(h, g)
	var turret := _turrets(members)[0]
	g.link_jammer(weak)
	g.link_jammer(strong)
	g.link_jammer(strong)  # already linked: ignored
	_step(g, members)
	assert_eq(_factor(turret), LINKED_FACTOR, "%s: the smaller one, not the product" % mode)
	_kill(strong)
	assert_eq(_factor(turret), 0.9, "%s: the other still helps" % mode)
	assert_true(g.is_jammer_linked())
	assert_false(weak.is_emp_disrupted(), "%s: a tower is never stunned by the shock" % mode)


func test_a_tower_in_the_group_is_not_stunned_by_another_towers_death(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var g := _group_of([[TURRET, BURST, Vector2.ZERO], [LOCAL, -1, TOWER_OFFSET]])
	var outside := _tower(h, G + Vector2(100.0, -130.0))
	var members := _spawn(h, g)
	g.link_jammer(outside)
	_kill(outside)
	assert_true(_turrets(members)[0].is_emp_disrupted(), "%s: sanity, the shock landed" % mode)
	assert_false(_tower_in(members).is_emp_disrupted())


# ── Linking ─────────────────────────────────────────────────────────────────────────────────────────────────────────

func test_the_group_expects_a_link_from_a_tower_slot_a_path_or_a_link(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var plain := autofree(_group_of([[TURRET, BURST, Vector2.ZERO], [SOURCE, -1, Vector2.ZERO]])) as TurretGroup
	assert_false(plain.expects_jammer_link())
	for scene: PackedScene in TOWERS:
		var slotted := autofree(_group_of([[TURRET, BURST, Vector2.ZERO], [scene, -1, Vector2.ZERO]])) as TurretGroup
		assert_true(slotted.expects_jammer_link(), "%s: answered off-tree, before any member" % scene.resource_path)
	var pathed := autofree(_group_of([[TURRET, BURST, Vector2.ZERO]])) as TurretGroup
	pathed.jammer_path = NodePath("../Tower")
	assert_true(pathed.expects_jammer_link())
	var linked := autofree(_group_of([[TURRET, BURST, Vector2.ZERO]])) as TurretGroup
	linked.link_jammer(_tower(h))
	assert_true(linked.expects_jammer_link())


func test_a_jammer_path_links_the_tower_beside_the_group_as_it_spawns(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var tower := _tower(h)
	var g := _group_of([[TURRET, BURST, Vector2.ZERO]])
	g.jammer_path = NodePath("../Tower")
	var members := _spawn(h, g)
	assert_true(g.is_jammer_linked(), "%s: linked" % mode)
	assert_true(tower.is_in_group(g.owner_group), "%s: the group's weapons spare it" % mode)
	assert_eq(tower.get_parent(), h.root, "%s: and it stays where it was" % mode)
	assert_eq(members.size(), 1, "%s: not a member" % mode)
	assert_eq(_factor(_turrets(members)[0]), LINKED_FACTOR, "%s: the guns have the bonus before any tick" % mode)


func test_link_jammer_ignores_nothing_a_non_tower_and_a_dark_group(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var g := _group_of([[TURRET, BURST, Vector2.ZERO], [SOURCE, -1, Vector2(100.0, 0.0)]])
	var tower := _tower(h)
	var members := _spawn(h, g)
	g.link_jammer(null)
	g.link_jammer(members[1])  # a reactor is no jammer
	assert_false(g.is_jammer_linked(), mode)
	_kill(members[1])
	g.link_jammer(tower)
	assert_false(g.is_jammer_linked(), "%s: a dark group takes no link" % mode)
	assert_false(tower.is_in_group(g.owner_group))


func test_the_groups_beam_passes_the_linked_tower(mode: String = use_parameters(MODES)) -> void:
	var lost := {}
	for linked: bool in [true, false]:
		var h = _world(mode)
		var g := _group_of([[TURRET, BEAM, Vector2.ZERO]])
		var tower := _tower(h, G + Vector2(0.0, 130.0))  # between the turret and the player
		var members := _spawn(h, g)
		if linked:
			g.link_jammer(tower)
		var full := tower.health.current_health
		var clock := [0]
		var log := _record(_mount(_turrets(members)[0]), clock)
		_run_logged(g, members + [tower], clock, log, 6.0)
		assert_gt(log.fires.size(), 0, "%s: sanity, the beam fired" % mode)
		lost[linked] = full - tower.health.current_health
		h.root.free()
	assert_eq(lost[true], 0, "%s: the linked tower is spared" % mode)
	assert_gt(lost[false], 0, "%s: control: an unlinked one is burnt" % mode)


# ── Pools ───────────────────────────────────────────────────────────────────────────────────────────────────────────

func _pool_sizes(t: DefenseTurret) -> Array:
	return t.get_children().filter(func(c: Node) -> bool: return c is BulletPool).map(func(p: BulletPool) -> int: return p.pool_size)


func test_a_linked_group_never_runs_out_at_very_hard(mode: String = use_parameters(MODES)) -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.VERY_HARD)
	var h = _world(mode)
	var g := _group_of([[TURRET, BURST, Vector2(-150.0, 40.0)], [TURRET, ROCKET, Vector2(150.0, 40.0)],
			[TURRET, LANCE, Vector2(-300.0, -60.0)], [TURRET, BEAM, Vector2(300.0, -60.0)], [TURRET, SWEEP, Vector2(0.0, 90.0)],
			[TURRET, RING, Vector2(80.0, 150.0)], [LOCAL, -1, TOWER_OFFSET]])
	var members := _spawn(h, g)
	var turrets := _turrets(members)
	var clock := [0]
	var flying: Array = []
	var logs: Array = []
	for t in turrets:
		logs.append(_record(_mount(t), clock, flying))  # one list of rounds in the air for the group
	# A beam or ring whose weapon is still fading refuses `start()`: count the telegraphs whose weapon did not take it.
	var starts := {}
	var refused := {}
	for i in range(2, turrets.size()):
		starts[i] = 0
		refused[i] = 0
	var drive: Array = members
	for n in _ticks(60.0):
		# The guns with pools run the whole minute; a beam or ring has nothing to run out of and has cycled often enough by 30 s.
		if n == _ticks(30.0):
			drive = [turrets[0], turrets[1], _tower_in(members)]
		clock[0] += 1
		var before := turrets.map(func(t: DefenseTurret) -> int: return _mount(t).phase())
		_step(g, drive)
		for i in range(2, turrets.size()):
			var mount := _mount(turrets[i])
			if mount.phase() == TurretMount.Phase.TELEGRAPH and before[i] != TurretMount.Phase.TELEGRAPH:
				starts[i] += 1
				var live: bool = (mount as PulseRingMount).ring().phase() == EnergyRing.Phase.TELEGRAPH if mount is PulseRingMount \
						else (mount as BeamTurretMount).beam().phase() == EnemyBeam.Phase.TELEGRAPH
				if not live:
					refused[i] += 1
		_expire_due(clock, flying)
	for t in turrets:
		assert_eq(_factor(t), 0.65, "%s: sanity, %s is linked" % [mode, t.name])
	var burst := _mount(turrets[0]) as BurstCannonMount
	var rocket := _mount(turrets[1]) as RocketBatteryMount
	assert_gt(logs[0].shots.size(), 4 * 20, "%s: sanity, the burst turret kept firing" % mode)
	assert_gt(logs[1].shots.size(), 2 * 8, "%s: and the rocket turret" % mode)
	assert_eq(burst.shots_refused, 0, "%s: no round refused" % mode)
	assert_eq(rocket.rockets_refused, 0, "%s: no rocket refused" % mode)
	for i: int in starts:
		assert_gt(starts[i], 5, "%s: %s kept cycling" % [mode, turrets[i].name])
		assert_eq(refused[i], 0, "%s: %s: every cycle started a shot" % [mode, turrets[i].name])


func test_only_a_turret_expecting_a_link_gets_the_bigger_pools(mode: String = use_parameters(MODES)) -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.VERY_HARD)
	var h = _world(mode)
	for variant: int in [BURST, ROCKET]:
		var lone := TURRET.instantiate() as DefenseTurret
		lone.variant = variant
		h.root.add_child(lone)
		var unlinked := _turrets(_spawn(h, _group_of([[TURRET, variant, Vector2.ZERO]])))[0]
		var linked := _turrets(_spawn(h, _group_of([[TURRET, variant, Vector2.ZERO], [LOCAL, -1, TOWER_OFFSET]])))[0]
		var sizes := _pool_sizes(lone)
		assert_gt(sizes.size(), 0, "%s: sanity" % mode)
		assert_eq(_pool_sizes(unlinked), sizes, "%s: an unlinked group keeps today's pools" % mode)
		# A pool is a whole number of bursts, so a shorter period does not always add one.
		var bigger := _pool_sizes(linked)
		for i in sizes.size():
			assert_gte(bigger[i], sizes[i], "%s: pool %d is never smaller" % [mode, i])
		assert_gt(bigger[0], sizes[0], "%s: variant %d's first pool is bigger" % [mode, variant])


## The control for the row above the sizes: today's pool at the linked pace runs dry.
func test_an_unlinked_sized_pool_would_run_dry_at_the_linked_pace() -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.VERY_HARD)
	var h = _world("open_space")
	var g := _group_of([[TURRET, BURST, Vector2.ZERO]])
	var members := _spawn(h, g)
	var turret := _turrets(members)[0]
	turret.set_cooldown_factor(TurretGroup.LINK_POOL_FACTOR)
	var clock := [0]
	var flying: Array = []
	_hold_rounds(_mount(turret), clock, flying)
	var burst := _mount(turret) as BurstCannonMount
	while clock[0] < _ticks(60.0) and burst.shots_refused == 0:
		clock[0] += 1
		_step(g, members)
		_expire_due(clock, flying)
	assert_gt(burst.shots_refused, 0)


# ── Difficulty ──────────────────────────────────────────────────────────────────────────────────────────────────────

func test_the_link_factor_per_difficulty_on_the_built_tower(mode: String = use_parameters(MODES)) -> void:
	var expected := [0.9, 0.75, 0.7, 0.65]
	for level in expected.size():
		EnemyDifficulty.set_override(level)
		for scene: PackedScene in TOWERS:
			var h = _world(mode)
			var g := _group_of([[TURRET, BURST, Vector2.ZERO]])
			var tower := _tower(h, G + TOWER_OFFSET, scene)
			var members := _spawn(h, g)
			g.link_jammer(tower)
			_step(g, members + [tower], _ticks(1.0))  # past the pulsed tower's warning
			var label := "%s %s level %d" % [mode, scene.resource_path.get_file(), level]
			assert_eq(tower.config.link_cooldown_factor, expected[level], label)
			assert_eq(_factor(_turrets(members)[0]), expected[level], label)
			assert_eq(tower.config.link_shock_seconds, 2.0, "%s: the shock is not tuned" % label)
			assert_gte(expected[level], TurretGroup.LINK_POOL_FACTOR, "%s: pools are sized for it" % label)
			h.root.free()


func test_every_shipped_tower_config_holds_the_normal_values() -> void:
	for dir in ["jamming_structure/jamming_structure", "sector_jammer/sector_jammer", "pulsed_jammer/pulsed_jammer"]:
		var path := "res://assault/scenes/enemies/%s_config.tres" % dir
		var text := FileAccess.get_file_as_string(path)
		assert_string_contains(text, "link_cooldown_factor = 0.75", path)
		assert_string_contains(text, "link_shock_seconds = 2.0", path)


# ── The hub's site and the sector jammer beside it (plan §2.3; Phase 20 t3) ─────────────────────────────────────────

## The real `sector_hub.tscn`'s `EnemyContainer`, with its authored nodes, positions and `jammer_path`, lifted into an Open
## Space world (running the whole hub costs far more and proves no more here) and stopped: the row hand-ticks the site.
## Once the turret group has spawned: `[world, site, members, sector jammer, container]`.
func _hub_site() -> Array:
	var h = _world("open_space")
	var hub := HUB.instantiate()
	var container := hub.get_node("EnemyContainer") as Node2D
	hub.remove_child(container)
	hub.free()
	container.process_mode = Node.PROCESS_MODE_DISABLED
	h.root.add_child(container)
	await get_tree().process_frame  # the group's deferred `spawn_members()`
	var site := container.get_node("HubDefenseSite") as TurretGroup
	return [h, site, site.members(), container.get_node("SectorJammer") as JammingStructure, container]


func test_the_hubs_sector_jammer_is_linked_to_the_defense_site() -> void:
	var hub_site: Array = await _hub_site()
	var site: TurretGroup = hub_site[1]
	var tower: JammingStructure = hub_site[3]
	_step(site, [])
	assert_true(site.is_jammer_linked())
	assert_true(tower.is_in_group(site.owner_group), "the site's beams and rings spare it")
	assert_eq(tower.get_parent(), hub_site[4], "still where the hub's clearance sweep reads jammers")
	var turrets := _turrets(hub_site[2])
	assert_eq(turrets.size(), 4, "sanity: the site's turret members")
	for t in turrets:
		assert_eq(_factor(t), LINKED_FACTOR, "%s is helped" % t.name)


## The bug this link fixes: a player west of the site draws the sweep turret's beam across the tower. The control takes the
## tower back out of the owner group, so the row cannot pass by the beam missing it.
func test_the_hub_sites_beam_costs_the_sector_jammer_nothing() -> void:
	var hub_site: Array = await _hub_site()
	var site: TurretGroup = hub_site[1]
	var members: Array = hub_site[2]
	var tower: JammingStructure = hub_site[3]
	hub_site[0].player.global_position = site.global_position + Vector2(-480.0, 0.0)
	var sweepers := _turrets(members).filter(func(t: DefenseTurret) -> bool: return t.variant == SWEEP)
	assert_eq(sweepers.size(), 1, "sanity: one sweep turret")
	var clock := [0]
	var flying: Array = []  # every mount's rounds, so the stopped hub's pools do not run dry
	var log := {}
	for t in _turrets(members):
		for mount: TurretMount in t.mounts():
			var recorded := _record(mount, clock, flying)
			if t == sweepers[0]:
				log = recorded
	var full := tower.health.current_health
	_run_logged(site, members, clock, log, 6.0)
	assert_gt(log.fires.size(), 0, "sanity: the sweep beam fired")
	assert_eq(tower.health.current_health, full, "no HP lost")

	tower.remove_from_group(site.owner_group)
	_run_logged(site, members, clock, log, 6.0)
	assert_lt(tower.health.current_health, full, "control: the beam does sweep over the tower from there")


# ── The `jammed_pair` Assault preset (plan §2.3; Phase 20 t3) ───────────────────────────────────────────────────────

func test_assault_the_jammed_pair_spawns_linked_and_scored_and_drifts_out_without_a_stun() -> void:
	var h = _world("assault")
	var cam := h.root.get_node("ArenaCamera") as ArenaCamera
	cam.set_physics_process(false)
	var container := Node2D.new()
	h.root.add_child(container)
	var wm := WaveManager.new()
	wm.enemy_container = container
	h.root.add_child(wm)
	var tracker := ScoreTracker.new()
	tracker.wave_manager = wm
	add_child_autofree(tracker)
	tracker.start_tracking()
	tracker.set_process(false)
	tracker.set("_combo", 4.0)
	var announced: Array = []
	var on_announced := func(e: Node) -> void: announced.append(e)
	EventBus.enemy_spawned_orphan.connect(on_announced)
	var b := WaveBuilder.new()
	var w := b.wave(0.0, [b.turret_group(WaveBuilder.TURRET_GROUP_JAMMED_PAIR).at(-64.0, -100.0)])
	wm.load_section([w] as Array[WaveResource])
	for i in 4:
		await get_tree().process_frame
	EventBus.enemy_spawned_orphan.disconnect(on_announced)

	var groups := container.get_children().filter(func(c: Node) -> bool: return c is TurretGroup)
	assert_eq(groups.size(), 1, "one group")
	var g := groups[0] as TurretGroup
	g.set_physics_process(false)
	var members := g.members()
	for m in members:
		_freeze(m)
	assert_eq(members.size(), 3)
	assert_eq(announced, members, "each member is announced")
	for m in members:
		assert_true((m as BaseEnemy).died.get_connections().any(
				func(c: Dictionary) -> bool: return (c["callable"] as Callable).get_object() == tracker), "%s is scored" % m.name)
	var tower := _tower_in(members)
	var turrets := _turrets(members)
	assert_eq([turrets.size(), tower != null], [2, true], "two turrets and the tower")
	assert_eq(turrets.map(func(t: DefenseTurret) -> int: return t.variant), [BURST, RING])
	assert_eq(g.coverage_radius, 180.0)
	_step(g, [])
	assert_true(g.is_jammer_linked())
	for t in turrets:
		assert_eq(_factor(t), LINKED_FACTOR, "%s is helped" % t.name)

	var from: Array = members.map(func(m: Node2D) -> Vector2: return m.global_position)
	for i in _ticks(1.0):
		for m in members:
			(m.get_node("AssaultDrift") as AssaultDrift).step(DT)
	for i in members.size():
		assert_almost_eq((members[i] as Node2D).global_position, from[i] + Vector2(0.0, 60.0), Vector2(0.01, 0.01),
				"%s drifts 60 px in a second" % members[i].name)
	# The tower sits between the two turrets, so it leaves while the ring turret is still in view.
	var ring := turrets[1]
	while _alive(tower):
		for m in members:
			if _alive(m):
				(m.get_node("AssaultDrift") as AssaultDrift).step(DT)
	await get_tree().process_frame
	assert_true(_alive(ring), "sanity: one turret is still there")
	_step(g, [])
	assert_false(ring.is_emp_disrupted(), "a tower that drifts out stuns nobody")
	assert_eq(_factor(ring), 1.0, "and its bonus ends")
	while _alive(ring):
		(ring.get_node("AssaultDrift") as AssaultDrift).step(DT)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(g), "the group freed itself after its last member")
	assert_almost_eq(float(tracker.get("_combo")), 4.0, 0.0001, "drifting out costs no combo")
	assert_eq(tracker.get_total_score(), 0, "nothing was killed")

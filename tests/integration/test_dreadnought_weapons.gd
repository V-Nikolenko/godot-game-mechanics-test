## The Dreadnought's weapons (docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.8; Phase 12 t8, task plan docs/plans/cmwxe0eef01cxqs2y4y9uilmo/3-plan.md,
## whose test plan rows 1-12 the section headers follow): two broadside batteries of three HEAVY_CANNON mounts, the MISSILE_FAN rack and the TORPEDO_TUBE
## bow-chaser, built by `ModularHull.build_mounts()` and bound by `DreadnoughtBrain.wire_mounts()` to the per-part gate. Intent tests.
##
## Spawned through `tests/helpers/dreadnought_fixture.gd` with `quiet` false and the escort caps 0, physics off, BRAIN-TICKED (`brain().tick(DT)`) with
## `turn_request = STRAIGHT`: the brain's heading holds and the hull (whose mover is never stepped) keeps the bearings of the part table, so a player placed
## in a local frame stays there. Rounds get no physics step here, so `_expire` returns each round to its pool at its own `max_time` (the fortress rows'
## pattern; conservative: a real round ends no later). Row 12 is the one real-physics row (16x, tick-paced: Ph12 t1 rule 1).
## Frame: nose local +y, port local +x; the Dreadnought spawns at rotation 0 at (640, 360) (Assault: HUNT, below the upper leg).
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const FIXTURE: GDScript = preload("res://tests/helpers/dreadnought_fixture.gd")
const SHIPPED: DreadnoughtConfig = preload("res://assault/scenes/enemies/dreadnought/dreadnought_config.tres")  # read only
const SHIP_SCENE: PackedScene = preload("res://open_space/scenes/entities/player/player_ship.tscn")
const FIGHTER_SCENE: PackedScene = preload("res://assault/scenes/player/player_fighter.tscn")
const Phase := TurretMount.Phase
const Variant := TurretMount.Variant
const BrainPhase := DreadnoughtBrain.Phase
const TurnRequest := DreadnoughtBrain.TurnRequest
const Change := BossPhase.Change

const MODES := ["open_space", "assault"]
const DT := 1.0 / 60.0
const COARSE := 0.05
## The orbit row's step (1/30 s); the long stresses (60 s, 30 s) count launches and committed parts over windows of >= 0.35 s and step at COARSE.
const STRESS_DT := 1.0 / 30.0
const TUBE := &"torpedo_tube"
const RACK := &"missile_rack"
const PORT := &"broadside_port"
const STARBOARD := &"broadside_starboard"
const WEAPONS: Array[StringName] = [TUBE, RACK, PORT, STARBOARD]
## Player positions in the hull's local frame (rotation 0: local = world offset from the hull centre).
const PORT_ABEAM := Vector2(600.0, 20.0)
const STARBOARD_ABEAM := Vector2(-600.0, 20.0)
## 600 px dead ahead of the tube's pivot (local (0, 196)).
const AHEAD := Vector2(0.0, 796.0)
## The port bow quarter, 600 px from the hull centre: every mount wants it once the arcs are opened.
const WRECK_MEDIUM: PackedScene = preload("res://assault/scenes/hazards/wreck/wreck_medium.tscn")
const PORT_BOW_QUARTER := Vector2(424.0, 424.0)
const _SPEEDUP := 16  # tests/README.md -> Gate time rule 1: tick-paced

var _roots: Array[Node] = []
var _saved_time_scale: float = 1.0
var _saved_ticks: int = 60
var _saved_max_steps: int = 8
var _clock_scaled: bool = false


func after_each() -> void:
	_restore_clock()
	_roots.clear()


func _scale_clock() -> void:
	if _clock_scaled:
		return
	_saved_time_scale = Engine.time_scale
	_saved_ticks = Engine.physics_ticks_per_second
	_saved_max_steps = Engine.max_physics_steps_per_frame
	_clock_scaled = true
	Engine.physics_ticks_per_second = _saved_ticks * _SPEEDUP
	Engine.max_physics_steps_per_frame = _saved_max_steps * _SPEEDUP
	Engine.time_scale = _saved_time_scale * _SPEEDUP


func _restore_clock() -> void:
	if not _clock_scaled:
		return
	_clock_scaled = false
	Engine.time_scale = _saved_time_scale
	Engine.physics_ticks_per_second = _saved_ticks
	Engine.max_physics_steps_per_frame = _saved_max_steps


# ── Helpers ──────────────────────────────────────────────────────────────────────────────────────

## A fresh harness world; an earlier world of this test leaves the tree first (its player would still be in group `player`, its camera an arena).
func _world(mode: String):
	for old in _roots:
		if is_instance_valid(old) and old.is_inside_tree():
			old.get_parent().remove_child(old)
	var h = HARNESS.open_space() if mode == "open_space" else HARNESS.assault()
	add_child_autofree(h.root)
	_roots.append(h.root)
	h.player.global_position = Vector2(640.0, 6000.0)  # far: nothing wants it until a row places it
	return h


## A loud Dreadnought (no bays), heading held. [param props] are written on its private config copy.
func _spawn(h, props: Dictionary = {}) -> Dreadnought:
	var writes := {"escort_cap_open_space": 0, "escort_cap_assault": 0}
	writes.merge(props, true)
	var d: Dreadnought = FIXTURE.spawn(h, {"quiet": false, "props": writes})
	d.brain().turn_request = TurnRequest.STRAIGHT
	return d


func _place(h, d: Dreadnought, local: Vector2) -> void:
	h.player.global_position = d.to_global(local)
	h.player.velocity = Vector2.ZERO


func _mounts(d: Dreadnought, id: StringName) -> Array[TurretMount]:
	return d.modular_hull().mounts_of(id)


func _all_mounts(d: Dreadnought) -> Array[TurretMount]:
	var out: Array[TurretMount] = []
	for id in WEAPONS:
		out.append_array(_mounts(d, id))
	return out


func _kill_others(d: Dreadnought, keep: Array) -> void:
	for id in WEAPONS:
		if not keep.has(id):
			FIXTURE.kill_part(d, id)


## Widens every mount's arc to a full circle on the INSTANCED mounts (never the scene), so every gun wants the same target.
func _open_arcs(d: Dreadnought) -> void:
	for mount in _all_mounts(d):
		mount.traverse_deg = 360.0


func _life(round_node: Node) -> float:
	if round_node is EnemyRocket:
		return (round_node as EnemyRocket).max_time
	var lifetime := round_node.get_node_or_null(^"ProjectileLifetime")
	return float(lifetime.max_time) if lifetime != null else 18.0


## The record of one Dreadnought: the sim clock, per part the launches and the TELEGRAPH entries (`[t, mount index]`), and every projectile in flight
## with the sim time it expires at (dropped at once when it ends early, so a recycled round is never expired twice).
func _watch(d: Dreadnought) -> Dictionary:
	var rec := {"t": 0.0, "live": {}, "fired": {}, "tele": {}, "shots": {}}
	for id in WEAPONS:
		rec["fired"][id] = 0
		rec["tele"][id] = []
		rec["shots"][id] = []
		var mounts := _mounts(d, id)
		for i in mounts.size():
			var mount := mounts[i]
			mount.phase_changed.connect(func(p: int) -> void:
				if p == Phase.TELEGRAPH:
					rec["tele"][id].append([rec["t"], i]))
			mount.round_fired.connect(func(r: Node2D) -> void:
				rec["fired"][id] += 1
				rec["shots"][id].append([rec["t"], i])
				rec["live"][r] = rec["t"] + _life(r)
				r.connect(&"expired", func() -> void: rec["live"].erase(r), CONNECT_ONE_SHOT))
	return rec


## Returns every round whose life is over to its pool at once (the real round does this on its own physics step, which a brain-ticked row never runs).
func _expire(d: Dreadnought, rec: Dictionary) -> void:
	var live: Dictionary = rec["live"]
	for r in live.keys():
		if not live.has(r) or rec["t"] < float(live[r]):
			continue
		live.erase(r)
		if not is_instance_valid(r):
			continue
		r.expired.emit()
		for child in d.get_children():
			if child is BulletPool:
				(child as BulletPool)._recycle(r)


## [param seconds] of brain ticks of [param step] s; [param until] (a Callable returning bool) ends it early once true, and the result says whether it did.
func _run(d: Dreadnought, rec: Dictionary, seconds: float, until: Callable = Callable(), step: float = DT) -> bool:
	for i in int(round(seconds / step)):
		d.brain().tick(step)
		rec["t"] += step
		_expire(d, rec)
		if until.is_valid() and until.call():
			return true
	return false


func _total_fired(rec: Dictionary) -> int:
	var n := 0
	for id in rec["fired"]:
		n += int(rec["fired"][id])
	return n


func _committed(d: Dreadnought, id: StringName) -> bool:
	for mount in _mounts(d, id):
		if mount.phase() == Phase.TELEGRAPH or mount.phase() == Phase.FIRE:
			return true
	return false


## Both engines lost (`crippled`) and the core at the critical ratio (`critical`), through the real damage paths.
func _critical_and_crippled(d: Dreadnought) -> void:
	FIXTURE.ladder(d, [&"engine_port", &"engine_starboard", [&"core", SHIPPED.critical_core_ratio]])


## The mount's refusals: a dry pool's count, whatever the variant calls it.
func _refused(mount: TurretMount) -> int:
	if mount is BurstCannonMount:
		return (mount as BurstCannonMount).shots_refused
	if mount is RocketBatteryMount:
		return (mount as RocketBatteryMount).rockets_refused
	if mount is TorpedoTubeMount:
		return (mount as TorpedoTubeMount).torpedoes_refused
	return 0


func _player_speed(scene: PackedScene) -> float:
	var p := scene.instantiate()
	var speed: float = p.cruise_speed()
	p.free()
	return speed


# ══ 0. The mounts as built ═══════════════════════════════════════════════════════════════════════

func test_eight_mounts_built_on_the_four_weapon_parts_and_bound_per_part(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	var want := {TUBE: [Variant.TORPEDO_TUBE, 1, 90.0, 110.0], RACK: [Variant.MISSILE_FAN, 1, 90.0, 360.0],
			PORT: [Variant.HEAVY_CANNON, 3, 0.0, 40.0], STARBOARD: [Variant.HEAVY_CANNON, 3, 180.0, 40.0]}
	var scene_of := {Variant.TORPEDO_TUBE: TorpedoTubeMount, Variant.MISSILE_FAN: RocketBatteryMount, Variant.HEAVY_CANNON: BurstCannonMount}
	for id in WEAPONS:
		var row: Array = want[id]
		var mounts := _mounts(d, id)
		assert_eq(mounts.size(), row[1], "%s %s: mount count" % [mode, id])
		for mount in mounts:
			assert_true(is_instance_of(mount, scene_of[row[0]]), "%s %s: variant script" % [mode, id])
			assert_almost_eq(mount.rest_bearing_deg, float(row[2]), 0.001, "%s %s: rest bearing" % [mode, id])
			assert_almost_eq(mount.traverse_deg, float(row[3]), 0.001, "%s %s: traverse" % [mode, id])
			assert_true(mount.telegraph_gate.is_valid(), "%s %s: a gate is bound" % [mode, id])
			assert_eq(mount.owner_group(), d.owner_group(), "%s %s: the Dreadnought's owner group" % [mode, id])
	for id in [&"shield_generator", &"core", &"engine_port", &"engine_starboard"]:
		assert_eq(_mounts(d, id).size(), 0, "%s %s carries no gun" % [mode, id])
	# A side's mounts tick bow -> mid -> stern (slot order) and the tube's pivot is 196 px ahead of the hull centre.
	var port := _mounts(d, PORT)
	assert_eq([port[0].get_parent().name, port[1].get_parent().name, port[2].get_parent().name], [&"Bow", &"Mid", &"Stern"], "%s: tick order" % mode)
	assert_almost_eq(_mounts(d, TUBE)[0].global_position, d.to_global(Vector2(0.0, 196.0)), Vector2.ONE * 0.01, "%s: the tube's pivot" % mode)
	# The gate is bound per part: a quiet cap refuses every part, and each Callable carries its own part id.
	for id in WEAPONS:
		assert_eq(_mounts(d, id)[0].telegraph_gate.get_bound_arguments(), [id], "%s %s: the gate knows the part" % [mode, id])


# ══ 1. Module death disables its attack (epic must-have) ═════════════════════════════════════════

const ROW1_CASES := [
	["open_space", TUBE], ["open_space", RACK], ["open_space", PORT], ["open_space", STARBOARD],
	["assault", TUBE], ["assault", RACK], ["assault", PORT], ["assault", STARBOARD],
]
const ROW1_PLAYER := {TUBE: AHEAD, RACK: PORT_BOW_QUARTER, PORT: PORT_ABEAM, STARBOARD: STARBOARD_ABEAM}


func test_a_weapon_part_fires_while_alive_and_never_after_it_dies(params = use_parameters(ROW1_CASES)) -> void:
	var mode: String = params[0]
	var id: StringName = params[1]
	var h = _world(mode)
	var d := _spawn(h)
	_kill_others(d, [id])  # the cap never blocks it
	_place(h, d, ROW1_PLAYER[id])
	var rec := _watch(d)
	var fired := _run(d, rec, 20.0, func() -> bool: return rec["fired"][id] > 0)
	assert_true(fired, "%s %s: CONTROL - alive, it launches within 20 s" % [mode, id])
	FIXTURE.kill_part(d, id)
	for mount in _mounts(d, id):
		assert_eq(mount.phase(), Phase.UNPOWERED, "%s %s: every mount UNPOWERED in the destroy call" % [mode, id])
	var before := _total_fired(rec)
	_run(d, rec, 20.0, Callable(), COARSE)
	assert_eq(_total_fired(rec), before, "%s %s: nothing from any mount for 20 s with the player still in its arc" % [mode, id])
	if id == PORT or id == STARBOARD:
		assert_eq(int(rec["fired"][PORT]) + int(rec["fired"][STARBOARD]), before, "%s %s: the dead side gets no broadside round" % [mode, id])


# ══ 2. The ripple ════════════════════════════════════════════════════════════════════════════════

## Every port mount aimed and ready with the cap shut (the config's own cap at 0: the gate refuses at rule 5 while each mount tracks in its arc), then the
## cap reopened: the three are ready on the same tick, so the side ripples bow -> mid -> stern (§2.8 "with all three ready"). Without this the mounts'
## seeded scan offsets make them ready up to ~0.8 s apart in a seed-dependent order.
func _aimed_port_volley(h, d: Dreadnought, rec: Dictionary) -> void:
	_place(h, d, PORT_ABEAM)
	d.config.max_concurrent_attacks = 0
	_run(d, rec, 2.0)
	assert_eq(rec["tele"][PORT].size(), 0, "the shut cap refuses every telegraph while the mounts aim")
	for mount in _mounts(d, PORT):
		assert_eq(mount.phase(), Phase.TRACK, "%s waits in TRACK" % mount.get_parent().name)
		assert_lte(mount.cooldown_left(), 0.0, "%s: cooldown over" % mount.get_parent().name)
		assert_lte(mount.aim_error(), deg_to_rad(mount.fire_cone_deg) * 0.5, "%s: aimed inside its cone" % mount.get_parent().name)
	d.config.max_concurrent_attacks = SHIPPED.max_concurrent_attacks


func test_a_side_volley_ripples_bow_mid_stern_six_shells() -> void:
	var h = _world("open_space")
	var d := _spawn(h)
	_kill_others(d, [PORT, STARBOARD])
	var rec := _watch(d)
	_aimed_port_volley(h, d, rec)
	var t0: float = rec["t"]
	_run(d, rec, 3.0)
	var per_shell := 0
	for mount in _mounts(d, PORT):
		per_shell += (mount as BurstCannonMount).burst_count
	assert_eq(per_shell, 6, "3 mounts x burst_count 2")
	assert_eq(rec["shots"][PORT].size(), per_shell, "one side volley = 3 x burst_count shells")
	assert_eq(rec["fired"][STARBOARD], 0, "the far side stays out of its arc")
	var gap := SHIPPED.broadside_ripple_gap
	var tele: Array = rec["tele"][PORT]
	assert_eq(tele.map(func(e) -> int: return e[1]), [0, 1, 2], "telegraph entries bow, mid, stern")
	for k in [1, 2]:
		assert_gte(float(tele[k][0]) - float(tele[k - 1][0]), gap - DT - 1e-6, "telegraph %d at least the ripple gap after %d" % [k, k - 1])
	var first := {}
	for s in rec["shots"][PORT]:
		if not first.has(s[1]):
			first[s[1]] = float(s[0])
	assert_eq(first.keys(), [0, 1, 2], "first shells leave bow, mid, stern in that order")
	for k in [1, 2]:
		assert_gte(float(first[k]) - float(first[k - 1]), gap - DT - 1e-6, "first shell %d at least the ripple gap after %d" % [k, k - 1])
	assert_almost_eq(float(tele[0][0]), t0, 1e-9, "the bow telegraphs on the tick the cap opens (recorded at the tick's start time)")


# ══ 3. The volley stays whole while another weapon is busy ═══════════════════════════════════════

func test_the_volley_stays_whole_with_the_rack_in_telegraph() -> void:
	var h = _world("open_space")
	var d := _spawn(h)
	_kill_others(d, [PORT, STARBOARD, RACK])
	var rec := _watch(d)
	_aimed_port_volley(h, d, rec)
	var rack: TurretMount = _mounts(d, RACK)[0]
	assert_eq(rack.phase(), Phase.TRACK, "the rack is aimed and waiting too")
	rack._cooldown_left = 0.1  # held by its cooldown until 0.1 s after the port bow's entry
	var t0: float = rec["t"]
	var peak := [0]
	var overlap := [0]
	_run(d, rec, 2.0, func() -> bool:
		peak[0] = maxi(peak[0], d.brain().committed_parts())
		if rack.phase() == Phase.TELEGRAPH and _committed(d, PORT):
			overlap[0] += 1
		return false)
	assert_eq(rec["tele"][RACK].size(), 1, "the rack telegraphs once")
	var rack_t := float(rec["tele"][RACK][0][0]) - t0
	assert_almost_eq(rack_t, 0.1, 2.0 * DT, "the rack enters TELEGRAPH about 0.1 s after the port bow")
	var port_tele: Array = rec["tele"][PORT]
	assert_eq(port_tele.size(), 3, "all three port mounts telegraph")
	var charge := float(TurretMountScenes.export_of(Variant.MISSILE_FAN, &"charge_seconds", 0.5))
	for k in [1, 2]:
		var at := float(port_tele[k][0]) - t0
		assert_true(at > rack_t and at < rack_t + charge, "port mount %d telegraphs while the rack is in TELEGRAPH (%.3f in (%.3f, %.3f))" % [k, at, rack_t, rack_t + charge])
	assert_gt(overlap[0], 0, "the rack and the port side were committed together")
	assert_eq(peak[0], 2, "the cap of 2 was reached and held")
	assert_eq(rec["shots"][PORT].size(), 6, "the port volley still leaves all three mounts: 6 shells")


## Rack and starboard side both committed through the real cycle: the player starboard abeam (in the rack's 360 and the starboard ±20 degrees, outside
## the port arc), every mount aimed with the cap shut, then the cap reopened: the rack and the starboard bow telegraph on the same tick.
func _rack_and_side_committed(h, kill: Array) -> Dreadnought:
	var d := _spawn(h)
	FIXTURE.kill_part(d, TUBE)
	for id in kill:
		FIXTURE.kill_part(d, id)
	_place(h, d, STARBOARD_ABEAM)
	var rec := _watch(d)
	d.config.max_concurrent_attacks = 0
	_run(d, rec, 2.0)
	d.config.max_concurrent_attacks = SHIPPED.max_concurrent_attacks
	_run(d, rec, DT)
	return d


func test_boundary_the_cap_refuses_an_uncommitted_side() -> void:
	var h = _world("open_space")
	var d := _rack_and_side_committed(h, [])
	var brain := d.brain()
	assert_eq(_mounts(d, RACK)[0].phase(), Phase.TELEGRAPH, "the rack is in TELEGRAPH")
	assert_true(_committed(d, STARBOARD), "the starboard side is committed")
	assert_eq(brain.committed_parts(), 2, "cap 2 reached")
	assert_false(_committed(d, PORT), "the port side is not")
	assert_false(brain.attack_gate_for(PORT), "BOUNDARY: cap 2 reached -> an uncommitted port side gets no telegraph")
	var h2 = _world("open_space")
	var d2 := _rack_and_side_committed(h2, [STARBOARD])
	assert_eq(_mounts(d2, RACK)[0].phase(), Phase.TELEGRAPH, "CONTROL: the rack is in TELEGRAPH")
	assert_eq(d2.brain().committed_parts(), 1, "CONTROL: without the starboard commit")
	assert_true(d2.brain().attack_gate_for(PORT), "CONTROL: the port side may telegraph")


# ══ 4. The fan ═══════════════════════════════════════════════════════════════════════════════════

func test_one_rack_salvo_is_five_rockets_over_forty_degrees() -> void:
	var h = _world("open_space")
	var d := _spawn(h)
	_kill_others(d, [RACK])
	_place(h, d, PORT_BOW_QUARTER)
	var rack: TurretMount = _mounts(d, RACK)[0]
	var offsets: Array[float] = []
	rack.round_fired.connect(func(r: Node2D) -> void:
		offsets.append(rad_to_deg(angle_difference(rack.global_rotation, (r as EnemyRocket).heading().angle()))))
	var rec := _watch(d)
	_run(d, rec, 10.0, func() -> bool: return rec["fired"][RACK] > 0)
	var fan := int(rack.get(&"fan_count"))
	var spread := float(rack.get(&"fan_spread_deg"))
	assert_eq([fan, spread], [5, 40.0], "the instanced MISSILE_FAN mount")
	assert_eq(rec["shots"][RACK].size(), fan, "five rockets ...")
	assert_eq(rec["shots"][RACK].map(func(s) -> float: return s[0]), _same_tick(rec["shots"][RACK]), "... on one tick")
	offsets.sort()
	for k in fan:
		assert_almost_eq(offsets[k], -spread * 0.5 + spread * k / (fan - 1), 0.01, "rocket %d's heading about the barrel" % k)


## Phase 19 §2.5: the other launchers swap a blocked plain rocket for a guided one. The fan never does: its "own fire never hits me" rule
## needs rockets that never turn.
func test_a_blocked_rack_salvo_is_still_five_plain_rockets() -> void:
	var h = _world("open_space")
	var d := _spawn(h)
	_kill_others(d, [RACK])
	_place(h, d, PORT_BOW_QUARTER)
	var rack: TurretMount = _mounts(d, RACK)[0]
	var wreck := WRECK_MEDIUM.instantiate() as Wreck
	h.root.add_child(wreck)
	wreck.set_physics_process(false)
	wreck.global_position = rack.global_position.lerp(h.player.global_position, 0.6)
	await wait_physics_frames(2)
	await get_tree().physics_frame  # the whole run below is this physics step, so the launch casts for real
	assert_false(LineOfSight.clear(d.get_world_2d().direct_space_state, rack.global_position, h.player.global_position, [d.get_rid()]),
			"precondition: the line from the rack is blocked")
	var kinds: Array = []
	rack.round_fired.connect(func(r: Node2D) -> void: kinds.append((r as EnemyRocket).kind))
	var rec := _watch(d)
	_run(d, rec, 10.0, func() -> bool: return rec["fired"][RACK] > 0)
	assert_eq(kinds.size(), 5, "the fan left")
	assert_eq(kinds.count(EnemyRocket.Kind.DUMB), 5, "all plain")


func _same_tick(shots: Array) -> Array:
	var out := []
	for s in shots:
		out.append(shots[0][0])
	return out


# ══ 5. The gate's cap over a stress ══════════════════════════════════════════════════════════════

func test_never_more_than_two_committed_parts_then_three_once_critical_and_crippled() -> void:
	var h = _world("open_space")
	var d := _spawn(h)
	_open_arcs(d)
	_place(h, d, PORT_BOW_QUARTER)
	var rec := _watch(d)
	var peak := [0, 0]
	_run(d, rec, 60.0, func() -> bool:
		var n := d.brain().committed_parts()
		peak[0] = maxi(peak[0], n)
		peak[1] += 1 if n > 2 else 0
		return false, COARSE)
	assert_eq(peak[1], 0, "never more than max_concurrent_attacks 2 committed parts on any tick")
	assert_eq(peak[0], 2, "and the cap is reached (non-vacuous)")
	_critical_and_crippled(d)
	assert_eq(d.brain().attack_cap(), SHIPPED.critical_max_concurrent_attacks, "the cap rises to 3")
	peak = [0, 0]
	_run(d, rec, 60.0, func() -> bool:
		var n := d.brain().committed_parts()
		peak[0] = maxi(peak[0], n)
		peak[1] += 1 if n > 3 else 0
		return false, COARSE)
	assert_eq(peak[1], 0, "never more than 3 in critical + crippled")
	assert_eq(peak[0], 3, "and 3 is reached")


# ══ 6. Extreme weapons ═══════════════════════════════════════════════════════════════════════════

func _cooldowns(d: Dreadnought) -> Dictionary:
	var out := {}
	for mount in _all_mounts(d):
		out[mount] = mount.cooldown_seconds
	return out


func test_crippled_and_critical_cut_each_live_cooldown_once(order: Array = use_parameters([["crippled", "critical"], ["critical", "crippled"]])) -> void:
	var h = _world("open_space")
	var d := _spawn(h)
	var brain := d.brain()
	FIXTURE.kill_part(d, TUBE)  # a dead part's mount is never cut
	var tube: TurretMount = _mounts(d, TUBE)[0]
	var base := _cooldowns(d)
	var factor := {"crippled": SHIPPED.crippled_cooldown_factor, "critical": SHIPPED.critical_cooldown_factor}
	var product := 1.0
	for step in order:
		if step == "crippled":
			FIXTURE.ladder(d, [&"engine_port", &"engine_starboard"])
			assert_eq(d.engine_driver().current_id(), &"crippled")
		else:
			FIXTURE.ladder(d, [[&"core", SHIPPED.critical_core_ratio]])
			assert_eq(d.phase_driver().current_id(), &"critical")
		product *= float(factor[step])
		assert_almost_eq(brain.cooldown_factor(), product, 1e-6, "%s: the factor so far" % step)
		for mount in _all_mounts(d):
			var want: float = base[mount] if mount == tube else base[mount] * product
			assert_almost_eq(mount.cooldown_seconds, want, 1e-5, "%s: %s" % [step, "the dead tube untouched" if mount == tube else "each live mount cut once"])
		# A second entry of the same phase cuts nothing more.
		brain.on_boss_phase(&"engines" if step == "crippled" else &"hull", &"crippled" if step == "crippled" else &"critical")
		assert_almost_eq(brain.cooldown_factor(), product, 1e-6, "%s: guarded, once" % step)
	assert_almost_eq(product, 0.45, 1e-6, "crippled x critical = 0.45 either order")
	assert_almost_eq(float(TurretMountScenes.export_of(Variant.HEAVY_CANNON, &"cooldown_seconds", -1.0)), 3.2, 1e-6, "the scene is untouched")


func test_slots_pools_and_broadside_cooldown_match_the_config() -> void:
	var h = _world("open_space")
	var d := _spawn(h)
	var product := SHIPPED.crippled_cooldown_factor * SHIPPED.critical_cooldown_factor
	for mount in _all_mounts(d):
		var slot := mount.get_parent() as TurretMountSlot
		assert_almost_eq(slot.pool_period_factor, product, 1e-6, "%s: the slot authors the config product" % slot.name)
		assert_almost_eq(mount.pool_period_factor, product, 1e-6, "and the builder copied it")
	var scene_cd := float(TurretMountScenes.export_of(Variant.HEAVY_CANNON, &"cooldown_seconds", -1.0))
	assert_gte(SHIPPED.broadside_cooldown_seconds, scene_cd, "broadside_cooldown_seconds >= the HEAVY_CANNON scene's (only written upward)")
	for id in [PORT, STARBOARD]:
		for mount in _mounts(d, id):
			assert_almost_eq(mount.cooldown_seconds, maxf(scene_cd, SHIPPED.broadside_cooldown_seconds), 1e-6, "%s carries max(scene, config)" % id)
	for id in [TUBE, RACK]:
		var variant := Variant.TORPEDO_TUBE if id == TUBE else Variant.MISSILE_FAN
		assert_almost_eq(_mounts(d, id)[0].cooldown_seconds, float(TurretMountScenes.export_of(variant, &"cooldown_seconds", -1.0)), 1e-6, "%s keeps its scene cooldown" % id)


func test_thirty_seconds_of_worst_case_fire_refuses_nothing(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	_open_arcs(d)
	_critical_and_crippled(d)
	_place(h, d, PORT_BOW_QUARTER)
	var rec := _watch(d)
	_run(d, rec, 30.0, Callable(), COARSE)
	for id in WEAPONS:
		assert_gt(rec["fired"][id], 0, "%s %s launched (non-vacuous)" % [mode, id])
		for mount in _mounts(d, id):
			assert_eq(_refused(mount), 0, "%s %s: no pool ran dry" % [mode, id])


# ══ 7. Broadsides hold fire under jets and a fast turn ═══════════════════════════════════════════

func test_broadsides_hold_while_the_jets_burn() -> void:
	var h = _world("open_space")
	var d := _spawn(h)
	_kill_others(d, [PORT, STARBOARD])
	var brain := d.brain()
	var rec := _watch(d)
	_place(h, d, Vector2(0.0, -600.0))  # astern: the real jets trigger
	var lit := _run(d, rec, 2.0, func() -> bool: return brain.jets_active())
	assert_true(lit, "the jets light from the stern arc")
	_place(h, d, PORT_ABEAM)
	var held := [0, 0]  # telegraphs on jet ticks, jet ticks with a port mount ready (aimed, cooled, in TRACK)
	var ok := _run(d, rec, 3.0, func() -> bool:
		if not brain.jets_active():
			return true
		held[0] = rec["tele"][PORT].size()
		for mount in _mounts(d, PORT):
			if mount.phase() == Phase.TRACK and mount.cooldown_left() <= 0.0 and mount.aim_error() <= deg_to_rad(mount.fire_cone_deg) * 0.5:
				held[1] += 1
				break
		return false)
	assert_true(ok, "the jets end")
	assert_eq(held[0], 0, "no broadside telegraph while jets_active()")
	assert_gt(held[1], 0, "a port mount sat ready while the jets burned: the jets were what held it (non-vacuous)")
	var t_end: float = rec["t"]
	var after: bool = rec["tele"][PORT].size() > 0 or _run(d, rec, 1.0, func() -> bool: return rec["tele"][PORT].size() > 0)
	assert_true(after, "CONTROL: the side telegraphs once the jets end ...")
	if after:
		assert_lte(float(rec["tele"][PORT][0][0]) - t_end, DT + 1e-6, "... within one tick")


func _turn_hold(rate: float) -> int:
	var h = _world("open_space")
	var d := _spawn(h, {"turn_rate": rate})
	_kill_others(d, [PORT, STARBOARD])
	var rec := _watch(d)
	_place(h, d, PORT_ABEAM)
	d.brain().turn_request = TurnRequest.PORT
	_run(d, rec, 6.0)
	assert_almost_eq(d.brain().commanded_turn_rate(), rate, 1e-4, "the commanded turn rate is the brain's heading turn")
	return rec["tele"][PORT].size()


func test_broadsides_hold_above_the_turn_cap() -> void:
	assert_eq(_turn_hold(SHIPPED.broadside_fire_turn_cap + 0.01), 0, "a 0.31 rad/s turn: no broadside telegraph in 6 s")
	assert_gt(_turn_hold(SHIPPED.broadside_fire_turn_cap - 0.01), 0, "BOUNDARY: a 0.29 rad/s turn telegraphs")


func test_a_telegraph_drops_back_when_a_fast_turn_starts() -> void:
	var h = _world("open_space")
	var d := _spawn(h)
	_kill_others(d, [PORT, STARBOARD])
	var rec := _watch(d)
	_place(h, d, PORT_ABEAM)
	var bow: TurretMount = _mounts(d, PORT)[0]
	assert_true(_run(d, rec, 5.0, func() -> bool: return bow.phase() == Phase.TELEGRAPH), "the bow telegraphs")
	d.brain().turn_request = TurnRequest.PORT  # the shipped turn_rate 0.35 > the cap
	_run(d, rec, DT)
	assert_eq(bow.phase(), Phase.TRACK, "the telegraph drops back to TRACK on the turn's first tick")
	_run(d, rec, 3.0)
	assert_eq(rec["fired"][PORT], 0, "and no shell leaves while it turns")


# ══ 8. Fairness ══════════════════════════════════════════════════════════════════════════════════

func test_the_broadside_sweep_is_fair_at_each_players_cruise_speed() -> void:
	var h = _world("open_space")
	var d := _spawn(h)
	var cap := d.config.broadside_fire_turn_cap
	var reach := _mounts(d, PORT)[0].fire_range
	var tip := cap * reach
	assert_almost_eq(tip, 270.0, 0.001, "0.30 x 900")
	for scene in [FIGHTER_SCENE, SHIP_SCENE]:
		var v := _player_speed(scene)
		assert_lte(tip, 0.8 * v, "lane tip %.0f px/s <= 0.8 x cruise_speed() %.0f of %s" % [tip, v, scene.resource_path.get_file()])
	var cfg := d.config
	assert_lt(cfg.cruise_speed / cfg.loiter_radius, cap, "the hunting orbit's commanded turn is under the cap (the orbit fires)")
	assert_lt(cfg.cruise_speed * cfg.one_engine_speed / cfg.loiter_radius, cap, "and the listing orbit's")
	assert_gt(cfg.turn_rate * cfg.jets_turn_factor, cap, "jets are over it (held anyway)")
	var r := (cfg.assault_leg_low_y - cfg.assault_leg_high_y) * 0.5
	assert_gt(cfg.assault_cruise_speed / r, cap, "the Assault U-turns are over it: the legs are the broadside windows")


# ══ 9. Own fire never hits the Dreadnought (static half) ════════════════════════════════════════

func test_no_round_it_fires_can_hit_its_own_parts_or_hull() -> void:
	var h = _world("open_space")
	var d := _spawn(h)
	var masks: Array[int] = [d.hurt_box.collision_mask]
	for p in d.modular_hull().modules():
		masks.append(p.hurt_box.collision_mask)
		assert_eq(p.hurt_box.collision_layer, CollisionLayers.ENEMY_HURTBOX if "ENEMY_HURTBOX" in CollisionLayers else 512, "%s hurtbox on 512" % p.module_id)
	# The Heavy Shell: no enemy-hurtbox bit.
	var shell_scene := _mounts(d, PORT)[0].get(&"round_scene") as PackedScene
	var shell := shell_scene.instantiate()
	assert_eq((shell.get_node("HitBox") as Area2D).collision_mask & 512, 0, "the Heavy Shell's HitBox never sees a part")
	shell.free()
	# The DUMB rocket arms only beyond the root's clear radius, and that clears every part's farthest corner.
	var clear := d.rocket_clear_radius()
	assert_almost_eq(clear, Vector2(104.0, 224.0).length() + 8.0, 0.001, "half the hull diagonal + 8")
	for p in d.modular_hull().modules():
		var rect := (p.hurt_box.get_node("CollisionShape2D") as CollisionShape2D).shape as RectangleShape2D
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var corner := p.position + Vector2(sx, sy) * rect.size * 0.5
				assert_lt(corner.length(), clear, "%s's corner inside the clear radius" % p.module_id)
	var pool := d.get_node("DumbPool_1") as BulletPool
	var rocket := pool.acquire(d.to_global(Vector2(0.0, 130.0))) as EnemyRocket
	rocket.launch(Vector2.DOWN, d.to_global(AHEAD), d)
	assert_almost_eq(rocket._clear_radius, clear, 0.001, "the rocket reads the launcher's clear radius")
	assert_false(rocket._armed, "and is unarmed at the muzzle")
	assert_false((rocket.get_node("HitBox") as Area2D).monitoring, "its impact box is closed")
	# The torpedo: proximity sees only the player, its hurtbox no part or contact box, its blast is PLAYER-hostile (256) and no part masks 256.
	var torpedo := EnemyOrdnanceScenes.ENERGY_TORPEDO.instantiate()
	assert_eq((torpedo.get_node("ProximityArea") as Area2D).collision_mask, 128, "the torpedo's proximity masks the player only")
	assert_eq((torpedo.get_node("HurtBox") as Area2D).collision_mask & (512 | 256), 0, "its HurtBox never sees a part (512) or the contact box (256)")
	torpedo.free()
	assert_eq(CollisionLayers.ENEMY_HITBOX, 256, "ContactBlast's layer")
	for m in masks:
		assert_eq(m & CollisionLayers.ENEMY_HITBOX, 0, "no part or hull hurtbox masks the blast layer")


# ══ 10. §25 attacks per phase ════════════════════════════════════════════════════════════════════

func test_the_attacks_key_per_phase(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	var gap := SHIPPED.broadside_ripple_gap
	assert_eq(d.phase_snapshot()[&"attacks"], [1.0, 2, gap], "%s twin_engines / hunting" % mode)
	FIXTURE.kill_part(d, &"engine_port")
	assert_eq(d.phase_snapshot()[&"attacks"], [1.0, 2, gap], "%s listing: no ATTACKS change (not declared)" % mode)
	FIXTURE.kill_part(d, &"engine_starboard")
	var after: Array = d.phase_snapshot()[&"attacks"]
	assert_almost_eq(float(after[0]), SHIPPED.crippled_cooldown_factor, 1e-6, "%s crippled: the cut" % mode)
	assert_eq(after.slice(1), [3, gap], "%s crippled: the cap" % mode)
	FIXTURE.ladder(d, [[&"core", SHIPPED.critical_core_ratio]])
	after = d.phase_snapshot()[&"attacks"]
	assert_almost_eq(float(after[0]), SHIPPED.crippled_cooldown_factor * SHIPPED.critical_cooldown_factor, 1e-6, "%s critical after crippled: 0.45" % mode)
	var declared := 0
	for driver in [d.phase_driver(), d.engine_driver()]:
		for p in driver.phases:
			if (p as BossPhase).changes & Change.ATTACKS:
				declared += 1
	assert_eq(declared, 2, "%s: crippled and critical declare ATTACKS" % mode)


# ══ 11. Own fan rockets and own torpedoes are never in flight together ═══════════════════════════

func test_rack_then_tube_waits_for_the_last_rocket(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	_kill_others(d, [RACK, TUBE])
	_place(h, d, AHEAD)
	var brain := d.brain()
	var tube: TurretMount = _mounts(d, TUBE)[0]
	tube._cooldown_left = 2.0  # the rack goes first
	var rec := _watch(d)
	var ended := [-1.0]
	var both := [0]
	_run(d, rec, 1.5, func() -> bool: return rec["fired"][RACK] > 0)
	assert_eq(rec["fired"][RACK], 5, "%s: the fan left" % mode)
	assert_eq(brain.live_own_rockets(), 5, "%s: five own rockets live" % mode)
	var refused_seen := [false]
	_run(d, rec, 6.0, func() -> bool:
		if brain.live_own_rockets() > 0:
			ended[0] = rec["t"]
			if tube.cooldown_left() <= 0.0 and tube.phase() == Phase.TRACK:
				refused_seen[0] = true
		if _committed(d, RACK) and _committed(d, TUBE):
			both[0] += 1
		return rec["tele"][TUBE].size() > 0)
	assert_true(refused_seen[0], "%s: the tube sat ready in TRACK while own rockets flew (refused)" % mode)
	assert_eq(rec["tele"][TUBE].size(), 1, "%s: the tube telegraphs" % mode)
	var last_expiry: float = ended[0] + DT  # the tick after the last tick a rocket was live
	assert_almost_eq(float(rec["tele"][TUBE][0][0]), last_expiry + DT, DT + 1e-6, "%s: within one tick of the last rocket's expired" % mode)
	assert_eq(both[0], 0, "%s: rack and tube never committed on the same tick" % mode)


func test_tube_then_rack_waits_for_the_torpedo_and_a_shot_down_torpedo_frees_it(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	_kill_others(d, [RACK, TUBE])
	_place(h, d, AHEAD)
	var brain := d.brain()
	var rack: TurretMount = _mounts(d, RACK)[0]
	rack._cooldown_left = 2.5  # the tube goes first
	var rec := _watch(d)
	var both := [0]
	var guard := func() -> bool:
		if _committed(d, RACK) and _committed(d, TUBE):
			both[0] += 1
		return false
	_run(d, rec, 2.5, func() -> bool:
		guard.call()
		return rec["fired"][TUBE] > 0)
	assert_eq(rec["fired"][TUBE], 1, "%s: one torpedo left" % mode)
	assert_eq(brain.live_own_torpedoes(), 1, "%s: one own torpedo live" % mode)
	_run(d, rec, 3.0, guard)
	assert_lte(rack.cooldown_left(), 0.0, "%s: the rack is ready ..." % mode)
	assert_eq(rack.phase(), Phase.TRACK, "%s: ... and refused while the torpedo flies" % mode)
	assert_eq(rec["tele"][RACK].size(), 0, "%s: no rack telegraph" % mode)
	var torpedo: EnemyOrdnance = rec["live"].keys()[0]
	var hp := (torpedo.get_node("Health") as Health).current_health
	(torpedo.get_node("HurtBox") as HurtBox).received_damage.emit(hp)  # shot down early
	assert_eq(brain.live_own_torpedoes(), 0, "%s: the shoot-down ends its life at once" % mode)
	_run(d, rec, DT)
	assert_eq(rec["tele"][RACK].size(), 1, "%s: the rack telegraphs on the next tick" % mode)
	_run(d, rec, 2.0, guard)
	assert_eq(both[0], 0, "%s: rack and tube never committed on the same tick" % mode)


## The epic's stress, plus the turn-taking that makes "both kinds launched" possible at the cut cooldowns (task plan D3 rule 2's turn): the launches
## alternate rack, tube, rack ... (a whole fan counts once). Without it the first to fire keeps the other silent for the whole minute. The player is
## parked (the epic's row), strafes (±100 px over 2 s across the bow line, peak 314 px/s, under either `cruise_speed()`) or jinks (±20 px every 1.5 s at
## 360 px/s): a moving player's lead point leaves a claimant's narrow cone for a few ticks, which `ordnance_turn_grace` rides over (review round 2 N1).
const MINUTE_CASES := [
	["open_space", "parked"], ["assault", "parked"], ["open_space", "strafe"], ["assault", "strafe"], ["open_space", "jink"], ["assault", "jink"],
]


## The player's offset across the bow line (local x) and its velocity at sim time [param t].
func _motion(kind: String, t: float, x: float) -> Vector2:
	match kind:
		"strafe":
			return Vector2(100.0 * sin(PI * t), 100.0 * PI * cos(PI * t))
		"jink":
			var want := 20.0 if int(floor(t / 1.5)) % 2 == 0 else -20.0
			var step := 360.0 * COARSE
			if absf(want - x) <= step:
				return Vector2(want, 0.0)
			return Vector2(x + signf(want - x) * step, signf(want - x) * 360.0)
	return Vector2.ZERO


func test_a_minute_of_extreme_fire_never_flies_rockets_and_torpedoes_together(params = use_parameters(MINUTE_CASES)) -> void:
	var mode: String = params[0]
	var motion: String = params[1]
	var label := "%s %s" % params
	var h = _world(mode)
	var d := _spawn(h)
	_critical_and_crippled(d)
	_place(h, d, AHEAD)
	var brain := d.brain()
	var rec := _watch(d)
	var order: Array[StringName] = []
	for id in [RACK, TUBE]:
		_mounts(d, id)[0].phase_changed.connect(func(p: int) -> void:
			if p == Phase.TELEGRAPH:
				order.append(id))
	var together := [0]
	var lateral := [0.0]
	_run(d, rec, 60.0, func() -> bool:
		if brain.live_own_rockets() > 0 and brain.live_own_torpedoes() > 0:
			together[0] += 1
		if _committed(d, RACK) and _committed(d, TUBE):
			together[0] += 1
		var m := _motion(motion, rec["t"], lateral[0])
		lateral[0] = m.x
		h.player.global_position = d.to_global(AHEAD + Vector2(m.x, 0.0))
		h.player.velocity = Vector2(m.y, 0.0)
		return false, COARSE)
	assert_eq(together[0], 0, "%s: on no tick a live own rocket and a live own torpedo (nor both committed)" % label)
	assert_gte(order.count(RACK), 2, "%s: the rack fired again and again (%s)" % [label, order])
	assert_gte(order.count(TUBE), 2, "%s: and so did the tube" % label)
	for k in range(1, order.size()):
		assert_ne(order[k], order[k - 1], "%s: launch %d alternates (%s)" % [label, k, order])


## The claim is bounded: the tube holds the turn (ready, refused while the fan flies), then the player leaves its ±55 degree arc for the port beam (still
## in the rack's 360 degrees): the tube stops asking, and the rack, ready and aimed, telegraphs once `ordnance_turn_grace` has run out, not before.
func test_a_claim_lapses_within_the_grace_once_the_claimant_stops_asking() -> void:
	var h = _world("open_space")
	var d := _spawn(h)
	_kill_others(d, [RACK, TUBE])
	_critical_and_crippled(d)
	_place(h, d, AHEAD)
	var brain := d.brain()
	var rack: TurretMount = _mounts(d, RACK)[0]
	var tube: TurretMount = _mounts(d, TUBE)[0]
	tube._cooldown_left = 2.0  # the rack goes first
	var rec := _watch(d)
	assert_true(_run(d, rec, 2.0, func() -> bool: return rec["fired"][RACK] > 0), "the fan left")
	assert_true(_run(d, rec, 3.5, func() -> bool: return brain._turn_claim == TUBE and rack.cooldown_left() <= 0.0),
			"the tube, refused while the rockets fly, holds the turn and the rack is cooled")
	assert_gt(brain.live_own_rockets(), 0, "the fan is still in flight")
	_place(h, d, PORT_ABEAM)
	var t_left: float = rec["t"]
	var grace := d.config.ordnance_turn_grace
	var aimed_at := [-1.0]  # the rack swings ≈ 0.8 s onto the port beam: it must be ready before the grace ends, or the row would time the turn, not the claim
	assert_true(_run(d, rec, grace + 1.0, func() -> bool:
		if aimed_at[0] < 0.0 and rack.phase() == Phase.TRACK and rack.aim_error() <= deg_to_rad(rack.fire_cone_deg) * 0.5:
			aimed_at[0] = rec["t"] - t_left
		return rec["tele"][RACK].size() > 1), "the rack telegraphs again")
	assert_true(aimed_at[0] >= 0.0 and aimed_at[0] < grace - DT, "precondition: the rack was aimed and waiting (%.3f s) before the grace ran out" % aimed_at[0])
	var at := float(rec["tele"][RACK][1][0]) - t_left
	assert_gte(at, grace - DT - 1e-6, "not before the claim's grace runs out (%.3f s)" % at)
	assert_lte(at, grace + 2.0 * DT, "and within a tick or two of it")
	assert_eq(tube.phase(), Phase.TRACK, "the tube never telegraphed")


func test_gate_rule_one_the_ram_phases() -> void:
	var h = _world("open_space")
	var d := _spawn(h)
	var brain := d.brain()
	for id in WEAPONS:
		assert_true(brain.attack_gate_for(id), "CONTROL: HUNT lets %s ask" % id)
	brain.phase = BrainPhase.LINE_UP
	assert_false(brain.attack_gate_for(RACK), "LINE_UP: no fan into the ram's path")
	for id in [TUBE, PORT, STARBOARD]:
		assert_true(brain.attack_gate_for(id), "LINE_UP: %s may fire" % id)
	for p in [BrainPhase.WIND_UP, BrainPhase.CHARGE]:
		brain.phase = p
		for id in WEAPONS:
			assert_false(brain.attack_gate_for(id), "%s: %s refused" % [BrainPhase.keys()[p], id])
	brain.phase = BrainPhase.HUNT


# ══ 12. Why rule 2 is load-bearing (real physics) ════════════════════════════════════════════════

func test_its_own_fan_rocket_detonates_on_its_own_torpedo() -> void:
	var h = _world("assault")
	var d := _spawn(h)
	_kill_others(d, [RACK, TUBE])
	var brain := d.brain()
	var rack: TurretMount = _mounts(d, RACK)[0]
	var tube: TurretMount = _mounts(d, TUBE)[0]
	rack.telegraph_gate = func() -> bool: return true  # rule 2 bypassed for this row only
	tube.telegraph_gate = func() -> bool: return false
	_place(h, d, Vector2(0.0, 700.0))
	var pool := d.get_node("TorpedoPool_0") as BulletPool
	var torpedo := pool.acquire(d.to_global(Vector2(0.0, 400.0))) as EnemyOrdnance
	torpedo.launch(Vector2.DOWN, 0.0, d.to_global(Vector2(0.0, 400.0)))
	var health := torpedo.get_node("Health") as Health
	var hp0 := health.current_health
	assert_eq(hp0, health.max_health, "the parked torpedo starts whole")
	var impact := int(EnemyRocketScenes.export_of(EnemyRocket.Kind.DUMB, &"impact_damage", -1))
	var rockets: Array[EnemyRocket] = []
	var in_view := []
	rack.round_fired.connect(func(r: Node2D) -> void:
		rockets.append(r as EnemyRocket)
		in_view.append(EnemyWorld.view_rect(get_tree()).has_point(rack.global_position)))
	_scale_clock()
	var t := 0.0
	while t < 3.0 and health.current_health == hp0:
		await get_tree().physics_frame
		var step := 1.0 / float(Engine.physics_ticks_per_second) * Engine.time_scale
		brain.tick(step)
		t += step
	_restore_clock()
	assert_eq(rockets.size(), 5, "the fan left")
	assert_eq(in_view, [true, true, true, true, true], "precondition: the rack's pivot was inside the (player-following) Assault view at launch")
	assert_eq(hp0 - health.current_health, impact, "the torpedo lost exactly the DUMB rocket's impact_damage (%d)" % impact)


# ══ 13. Mode and engagement (task plan D4) ═══════════════════════════════════════════════════════

## Assault: the in-view rule is per mount pivot. The hull's centre in view with the tube's pivot below the view's bottom edge: the tube never telegraphs.
## Control: the same hull 236 px higher (its tube in view) telegraphs. The fortress's hull-centre test would let the first one fire.
func test_assault_a_mount_outside_the_view_holds_fire_while_the_hull_centre_is_in_view() -> void:
	var h = _world("assault")
	var d := _spawn(h)
	_kill_others(d, [TUBE])
	d.global_position = Vector2(640.0, 600.0)
	var tube: TurretMount = _mounts(d, TUBE)[0]
	var view := EnemyWorld.view_rect(get_tree())
	assert_true(view.has_point(d.global_position), "the hull centre (640, 600) is in view")
	assert_false(view.has_point(tube.global_position), "the tube's pivot %s is below the view %s" % [tube.global_position, view])
	_place(h, d, AHEAD)
	var rec := _watch(d)
	_run(d, rec, 5.0, Callable(), COARSE)
	assert_eq(rec["tele"][TUBE].size(), 0, "a mount whose own pivot is outside the view never telegraphs")
	d.global_position = Vector2(640.0, 364.0)
	assert_true(view.has_point(tube.global_position), "CONTROL: the tube's pivot is in view")
	_place(h, d, AHEAD)
	assert_true(_run(d, rec, 5.0, func() -> bool: return rec["tele"][TUBE].size() > 0), "CONTROL: then it telegraphs")


## Assault ENTER (spawned above the upper leg; the brain-ticked hull never moves, so it stays in ENTER): every mount scans and none telegraphs.
## Control: moved below the leg it enters HUNT and fires.
func test_assault_fires_nothing_until_enter_ends() -> void:
	var h = _world("assault")
	var d: Dreadnought = FIXTURE.spawn(h, {"quiet": false, "pos": Vector2(640.0, 40.0), "props": {"escort_cap_open_space": 0, "escort_cap_assault": 0}})
	d.brain().turn_request = TurnRequest.STRAIGHT
	_place(h, d, AHEAD)
	var rec := _watch(d)
	_run(d, rec, 5.0, Callable(), COARSE)
	assert_eq(d.brain().phase, BrainPhase.ENTER, "still in ENTER")
	for mount in _all_mounts(d):
		assert_eq(mount.phase(), Phase.SCAN, "every mount scans in ENTER")
	assert_eq(_total_fired(rec) + rec["tele"][TUBE].size() + rec["tele"][RACK].size(), 0, "nothing telegraphs or fires in ENTER")
	d.global_position = Vector2(640.0, 360.0)
	_place(h, d, AHEAD)
	assert_true(_run(d, rec, 5.0, func() -> bool: return _total_fired(rec) > 0), "CONTROL: in HUNT it fires")
	assert_eq(d.brain().phase, BrainPhase.HUNT)


## Open Space IDLE: the player inside the tube's reach (954 px from its pivot) but beyond `perceive_radius` (1150 px from the hull): no telegraph.
## Control: the player at 796 px is noticed and the tube fires.
func test_open_space_fires_nothing_while_idle() -> void:
	var h = _world("open_space")
	var d: Dreadnought = FIXTURE.spawn(h, {"quiet": false, "engaged": false, "props": {"escort_cap_open_space": 0, "escort_cap_assault": 0}})
	d.brain().turn_request = TurnRequest.STRAIGHT
	_place(h, d, Vector2(0.0, 1150.0))
	assert_gt(1150.0, d.config.perceive_radius, "beyond perceive_radius")
	assert_lte(1150.0 - 196.0, _mounts(d, TUBE)[0].fire_range, "within the tube's reach")
	var rec := _watch(d)
	_run(d, rec, 5.0, Callable(), COARSE)
	assert_lt(d.brain().phase, BrainPhase.HUNT, "still idle")
	for id in WEAPONS:
		assert_eq(rec["tele"][id].size(), 0, "%s never telegraphs while idle" % id)
	_place(h, d, AHEAD)
	assert_true(_run(d, rec, 10.0, func() -> bool: return _total_fired(rec) > 0), "CONTROL: noticed, it hunts and fires")


# ══ 14. The broadsides fire in the real hunt (measured, not computed) ════════════════════════════

## Hand-ticked (the hull really moves and turns) round a parked player in Open Space, twin engines and `listing`: after 15 s settling (1/30 s), over 15 s the
## brain's commanded turn stays under `broadside_fire_turn_cap` and the engaged side's broadside telegraphs. A steering or side-mapping regression that
## silenced the main weapon in the real orbit fails here.
func test_the_engaged_broadside_fires_in_the_settled_orbit(dead_engine: StringName = use_parameters([&"", &"engine_port", &"engine_starboard"])) -> void:
	var h = _world("open_space")
	var d := _spawn(h)
	d.brain().turn_request = TurnRequest.NONE
	if dead_engine != &"":
		FIXTURE.kill_part(d, dead_engine)
	h.player.global_position = d.global_position + Vector2(700.0, 0.0)
	var rec := _watch(d)
	for i in int(15.0 / STRESS_DT):  # settling onto the orbit (it starts on the 700 px ring)
		FIXTURE.hand_tick(d, STRESS_DT)
		rec["t"] += STRESS_DT
		_expire(d, rec)
	var side := d.brain().engaged_side()
	var id := PORT if side > 0 else STARBOARD
	var before: int = rec["tele"][id].size()
	var peak := 0.0
	for i in int(15.0 / STRESS_DT):
		FIXTURE.hand_tick(d, STRESS_DT)
		rec["t"] += STRESS_DT
		_expire(d, rec)
		peak = maxf(peak, d.brain().commanded_turn_rate())
	var label := "dead %s" % dead_engine if dead_engine != &"" else "twin engines"
	assert_eq(d.brain().engaged_side(), side, "%s: the side held" % label)
	assert_lte(peak, d.config.broadside_fire_turn_cap, "%s: the settled orbit's commanded turn %.3f rad/s stays under the cap" % [label, peak])
	assert_gt(rec["tele"][id].size(), before, "%s: the engaged %s telegraphs in the orbit" % [label, id])
	assert_gt(rec["shots"][id].size(), 0, "%s: and fires" % label)


# ── Part lights (Phase 20 t4) ────────────────────────────────────────────────────────────────────

func _part_light(d: Dreadnought, id: StringName) -> StateLight:
	return d.part(id).get_node("Light") as StateLight


## The parts whose light is wrong: a broadside is yellow while any of its mounts telegraphs, the tube and the rack keep their own lamps (part light off).
## [param seen] counts telegraph ticks per side.
func _wrong_lights(d: Dreadnought, seen: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for id in WEAPONS:
		var telegraphing := false
		if (id == PORT or id == STARBOARD) and not d.part(id).is_destroyed():
			telegraphing = _mounts(d, id).any(func(m: TurretMount) -> bool: return m.phase() == Phase.TELEGRAPH)
		if telegraphing:
			seen[id] = int(seen.get(id, 0)) + 1
		var want: int = StateLight.State.CHARGING if telegraphing else StateLight.State.OFF
		if _part_light(d, id).get_state() != want:
			out.append("%s is %d, wants %d" % [id, _part_light(d, id).get_state(), want])
	return out


func test_each_broadside_light_is_yellow_on_exactly_its_telegraph_ticks(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	_open_arcs(d)
	_place(h, d, PORT_ABEAM)
	for id in WEAPONS:
		assert_gt(_part_light(d, id).get_index(), d.part(id).get_node("MountSlots").get_index(), "%s: %s's light is over its guns" % [mode, id])
	var rec := _watch(d)
	var seen := {}
	var bad := PackedStringArray()
	var both := func() -> bool:
		bad.append_array(_wrong_lights(d, seen))
		return seen.size() == 2
	assert_true(_run(d, rec, 20.0, both), "%s: both broadsides telegraphed %s" % [mode, seen])
	var port_lit := func() -> bool:
		bad.append_array(_wrong_lights(d, seen))
		return _part_light(d, PORT).get_state() == StateLight.State.CHARGING
	assert_true(_run(d, rec, 10.0, func() -> bool:
		port_lit.call()
		return _part_light(d, STARBOARD).get_state() == StateLight.State.CHARGING), "%s: starboard telegraphs again" % mode)
	FIXTURE.kill_part(d, STARBOARD)
	_run(d, rec, 2.0, func() -> bool:
		port_lit.call()
		return false)
	assert_eq(bad, PackedStringArray(), "%s: yellow on the telegraph ticks only, the wreck off" % mode)

	assert_true(_run(d, rec, 10.0, port_lit), "%s: sanity: port is yellow before the EMP" % mode)
	d.apply_emp(1.0, null)
	assert_eq(_part_light(d, PORT).get_state(), StateLight.State.OFF, "%s: an EMP turns it off in the same call" % mode)
	d.step_emp(100.0)
	assert_true(_run(d, rec, 10.0, port_lit), "%s: sanity: yellow before the suspension" % mode)
	d.suspend_ai()
	assert_eq(_part_light(d, PORT).get_state(), StateLight.State.OFF, "%s: so does a suspension" % mode)

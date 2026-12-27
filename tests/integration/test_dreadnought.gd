## The Dreadnought shell: armoured 208 x 448 hull, eight parts in a free destruction order, the generator's bubble, two phase tracks and their visuals, death,
## EMP and homing (docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.1, §2.6.7; Phase 12 t6, task plan docs/plans/cmwxe0ee801cpqs2ygkhtpp09/3-plan.md, whose
## rows 1-8 the section headers follow). Intent tests, every behaviour row in both harnesses (IDEAS §40).
##
## Spawned through `tests/helpers/dreadnought_fixture.gd` (quiet, physics off). Row 2 runs on real physics at the 16x clock (tick-paced: Ph12 t1 rule 1); the
## rest is hand-driven. Frame: nose local +y, port local +x; the Dreadnought spawns at rotation 0 and is never ticked here (its movement is test_dreadnought_movement.gd's).
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const FIXTURE: GDScript = preload("res://tests/helpers/dreadnought_fixture.gd")
const SCENE: PackedScene = preload("res://assault/scenes/enemies/dreadnought/dreadnought.tscn")
const SHIPPED: DreadnoughtConfig = preload("res://assault/scenes/enemies/dreadnought/dreadnought_config.tres")  # read only
const BULLET_SCENE: PackedScene = preload("res://assault/scenes/projectiles/bullets/bullet.tscn")
const ESCORT_SCENE: PackedScene = preload("res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn")
const Role := EnemyModule.Role
const Change := BossPhase.Change

const MODES := ["open_space", "assault"]
const HULL := Vector2(208.0, 448.0)
const BULLET_DAMAGE := 50
## (node name, id, role, config HP field, local centre, hurtbox rect) in tree order (§2.6.2), typed here on purpose.
const PARTS := [
	["TorpedoTube", &"torpedo_tube", Role.WEAPON, "torpedo_tube_health", Vector2(0, 196), Vector2(40, 48)],
	["MissileRack", &"missile_rack", Role.WEAPON, "missile_rack_health", Vector2(0, 110), Vector2(56, 48)],
	["BroadsidePort", &"broadside_port", Role.WEAPON, "broadside_health", Vector2(84, 20), Vector2(40, 176)],
	["BroadsideStarboard", &"broadside_starboard", Role.WEAPON, "broadside_health", Vector2(-84, 20), Vector2(40, 176)],
	["ShieldGenerator", &"shield_generator", Role.WEAK_POINT, "shield_generator_health", Vector2(0, 30), Vector2(48, 48)],
	["Core", &"core", Role.CORE, "core_health", Vector2(0, -70), Vector2(72, 72)],
	["EnginePort", &"engine_port", Role.ENGINE, "engine_health", Vector2(56, -192), Vector2(64, 64)],
	["EngineStarboard", &"engine_starboard", Role.ENGINE, "engine_health", Vector2(-56, -192), Vector2(64, 64)],
]
const SHIELDED := [&"core", &"engine_port", &"engine_starboard"]
const BARE := [&"torpedo_tube", &"missile_rack", &"broadside_port", &"broadside_starboard", &"shield_generator"]
## The §25 keys whose snapshot fields are built so far: t6 `visuals`, t7 `movement`, t8 `attacks`, t9 `arena`. `vulnerable` and `reinforcements` are constant
## (no phase changes them) and declared by no phase.
const BUILT_KEYS := {Change.VISUALS: &"visuals", Change.MOVEMENT: &"movement", Change.ATTACKS: &"attacks", Change.ARENA: &"arena"}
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
	h.player.global_position = Vector2(640.0, 1400.0)
	return h


func _spawn(h, opts: Dictionary = {}) -> Dreadnought:
	return FIXTURE.spawn(h, opts)


func _hp(d: Dreadnought, id: StringName) -> int:
	return d.part(id).health.current_health


## Counts emissions of a signal with up to two arguments.
func _count(sig: Signal) -> Array[int]:
	var n: Array[int] = [0]
	sig.connect(func(_a = null, _b = null) -> void: n[0] += 1)
	return n


## Counts emissions of a one-int signal carrying exactly [param amount].
func _count_damage(sig: Signal, amount: int) -> Array[int]:
	var n: Array[int] = [0]
	sig.connect(func(v: int) -> void:
		if v == amount:
			n[0] += 1)
	return n


## One physics frame and one idle frame.
func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().process_frame


## One `HitBox` of [param damage] on [param part] through its hurtbox's `area_entered` (the absorb path), freed after.
func _hit(h, part: EnemyModule, damage: int) -> void:
	var hb := HitBox.new()
	hb.damage = damage
	h.root.add_child(hb)
	hb.global_position = part.global_position
	part.hurt_box.area_entered.emit(hb)
	hb.free()


## A real player bullet launched at [param target] from [param shot] px away along [param from_dir], whose `range_px` ends its flight [param beyond]
## px past the target. The record's `consumed` is set when it expires: true on a hit (it had range left), false at its range (it flew on).
func _shoot(target: Vector2, from_dir: Vector2, beyond: float, shot: float) -> Dictionary:
	var b := BULLET_SCENE.instantiate() as Bullet
	var notifier := b.get_node_or_null("VisibleOnScreenNotifier2D")
	if notifier != null:
		b.remove_child(notifier)
		notifier.free()
	b.range_px = shot + beyond
	var rec := {"done": false, "consumed": false}
	b.expired.connect(func() -> void:
		rec["done"] = true
		rec["consumed"] = b._traveled < b.range_px)
	b.expired.connect(b.queue_free)
	_roots[-1].add_child(b)
	b.global_position = target + from_dir * shot
	b.rotation = Vector2.UP.angle_to(-from_dir)
	return rec


## Waits (at most [param limit] physics frames) until [param rec]'s bullet expired.
func _until_done(rec: Dictionary, limit: int = 120) -> void:
	for i in limit:
		if rec["done"]:
			return
		await get_tree().physics_frame


## True when every corner of [param part]'s hurtbox rectangle lies inside the hull rectangle (local frame, unrotated parts).
func _inside_hull(d: Dreadnought, part: EnemyModule) -> bool:
	var cs := part.hurt_box.get_node("CollisionShape2D") as CollisionShape2D
	var centre := d.to_local(cs.global_position)
	var half := (cs.shape as RectangleShape2D).size * 0.5
	var limit := HULL * 0.5 + Vector2(0.001, 0.001)
	return absf(centre.x) + half.x <= limit.x and absf(centre.y) + half.y <= limit.y


## The keys of two snapshots whose values differ.
func _changed(before: Dictionary, after: Dictionary) -> Array:
	var out: Array = []
	for key in before:
		if before[key] != after[key]:
			out.append(key)
	return out


## Every declared change of [param phase] among the built keys shows between [param before] and [param after], and at least min(2, those) keys changed.
func _assert_declared_changes(phase: BossPhase, before: Dictionary, after: Dictionary, label: String) -> void:
	var changed := _changed(before, after)
	var owned := 0
	for bit in BUILT_KEYS:
		if phase.changes & bit == 0:
			continue
		owned += 1
		assert_has(changed, BUILT_KEYS[bit], "%s: the declared %s change shows in the snapshot" % [label, BUILT_KEYS[bit]])
	var seen := changed.filter(func(k) -> bool: return BUILT_KEYS.values().has(k)).size()
	assert_gte(seen, mini(2, owned), "%s: at least min(2, declared built) keys changed (%s)" % [label, changed])


## The driver and phase a ladder step enters: an engine kill steps the engine track, a core ratio the hull track.
func _phase_of(d: Dreadnought, step) -> BossPhase:
	var driver := d.phase_driver() if step is Array else d.engine_driver()
	return driver.phase(driver.current_index())


# ══ 1. Scene ════════════════════════════════════════════════════════════════════════════════════

func test_the_armoured_hull_and_its_eight_parts_as_authored(mode: String = use_parameters(MODES)) -> void:
	var expected := {
		"max_health": 900, "collision_damage": 25, "score_value": 1500, "counts_toward_wave_clear": true, "counts_as_escape": true,
		"hazard_avoidance": 1.0, "hazard_margin": 60.0, "avoid_lookahead": 4.0, "hazard_resistance": 0.85, "wreck_chance": 1.0, "capital_wreck": &"dreadnought",
		"torpedo_tube_health": 200, "missile_rack_health": 220, "broadside_health": 260, "shield_generator_health": 160, "core_health": 900,
		"engine_health": 240, "shield_capacity": 120, "shield_regen_delay": 3.0, "shield_regen_seconds": 4.0, "shield_reboot_seconds": 6.0,
		"shield_pad": 10.0, "critical_core_ratio": 0.35, "core_blink_period": 0.25, "emergency_strobe_period": 0.2, "death_sequence_duration": 2.4,
		"death_blast_count": 10, "emp_factor": 0.4, "max_concurrent_attacks": 2, "critical_max_concurrent_attacks": 3, "escort_cap_open_space": 6,
		"escort_cap_assault": 4, "escort_boost_speed": 300.0, "escort_boost_seconds": 0.4, "ram_first_delay": 2.0,
	}
	for key in expected:
		assert_almost_eq(float(SHIPPED.get(key)), float(expected[key]), 0.0001, "dreadnought_config.tres %s" % key)

	var h = _world(mode)
	var d := _spawn(h)
	var body := d.get_node("CollisionShape2D") as CollisionShape2D
	var hurt := d.get_node("HurtBox/CollisionShape2D") as CollisionShape2D
	var contact := d.get_node("ContactHitBox/CollisionShape2D") as CollisionShape2D
	assert_true(body.shape is RectangleShape2D and (body.shape as RectangleShape2D).size == HULL, "%s: the hull is a 208 x 448 rectangle" % mode)
	assert_eq(hurt.shape, body.shape, "%s: the hurtbox shares the body shape" % mode)
	assert_eq(contact.shape, body.shape, "%s: so does the contact box" % mode)
	assert_eq([body.scale, hurt.scale, contact.scale], [Vector2.ONE, Vector2.ONE, Vector2.ONE], "%s: unscaled" % mode)
	assert_eq([d.collision_layer, d.collision_mask], [0, 0], "%s: the root blocks nothing (the mining laser passes)" % mode)
	assert_eq(d.hull_size(), HULL)

	var parts := d.modular_hull().modules()
	assert_eq(parts.size(), PARTS.size(), "%s: eight parts" % mode)
	for i in mini(parts.size(), PARTS.size()):
		var row: Array = PARTS[i]
		var part := parts[i]
		var label := "%s: %s" % [mode, row[0]]
		assert_eq([String(part.name), part.module_id, part.role, part.is_vulnerable(), part.hull_share], [row[0], row[1], row[2], true, 0.0], label)
		assert_eq(part.get_parent().name, &"Modules", "%s under Modules" % label)
		assert_almost_eq(d.to_local(part.global_position).x, (row[4] as Vector2).x, 0.01, "%s centre x" % label)
		assert_almost_eq(d.to_local(part.global_position).y, (row[4] as Vector2).y, 0.01, "%s centre y" % label)
		assert_eq([part.max_health, part.health.current_health], [SHIPPED.get(row[3]), SHIPPED.get(row[3])], "%s HP from the config" % label)
		var shape := (part.hurt_box.get_node("CollisionShape2D") as CollisionShape2D).shape
		assert_true(shape is RectangleShape2D and (shape as RectangleShape2D).size == row[5], "%s: rect %s" % [label, row[5]])
		assert_true(_inside_hull(d, part), "%s lies inside the hull rectangle" % label)
		assert_not_null(part.get_node_or_null("HomingPoint"), "%s has a HomingPoint" % label)
		assert_true(part.get_node_or_null("Light") is StateLight, "%s has a state light" % label)
	for id in [&"engine_port", &"engine_starboard"]:
		var wake := d.part(id).get_node("WakePoint") as Node2D
		var at := d.to_local(wake.global_position)
		assert_true(absf(at.x) > HULL.x * 0.5 or absf(at.y) > HULL.y * 0.5, "%s: %s's WakePoint lies outside the hull (%s)" % [mode, id, at])
	assert_eq(d.contact_hit_box.damage, SHIPPED.collision_damage, "%s: contact 25" % mode)
	assert_eq([d.contact_profile.mode, d.contact_profile.shove_speed], [ContactProfile.Mode.ARMOR, 260.0], "%s: ARMOR, 260" % mode)
	var mover := d.get_node("EnemyMover") as EnemyMover
	assert_eq([mover.turn_lerp, mover.acceleration, mover.braking, mover.max_turn_rate], [0.0, 0.0, 0.0, 2.5], "%s: the mover as authored" % mode)
	assert_almost_eq(mover.hazard_avoidance, 1.0, 0.0001, "%s: hazard avoidance from the config" % mode)
	assert_almost_eq(mover.hazard_resistance, 0.85, 0.0001, "%s: a heavy dreadnought partially resists (IDEAS §18.6)" % mode)

	# The config wins over the scene, and the children read the private copy.
	var g := _spawn(h, {"pos": Vector2(640.0, -600.0), "props": {"broadside_health": 999, "core_health": 1234, "death_blast_count": 7}})
	assert_ne(g.config, SHIPPED, "%s: a private copy" % mode)
	assert_eq([_hp(g, &"broadside_port"), g.part(&"broadside_starboard").max_health], [999, 999], "%s: the config wins over the scene's part HP" % mode)
	assert_eq([_hp(g, &"core"), g.health.max_health, g.health.current_health], [1234, 1234, 1234], "%s: core and root bar" % mode)
	assert_eq((g.get_node("DeathSequence") as BossDeathSequence)._blast_count, 7, "%s: the death sequence read the private copy" % mode)
	assert_eq(autofree(BossDeathSequence.new())._blast_count, 3, "the script default differs, so the row can fail")
	assert_eq(SHIPPED.broadside_health, 260, "%s: the shipped resource is untouched" % mode)

	# Boundary: the inside-the-hull check reports a broadside moved out to x +90 (90 + 20 > 104).
	var moved := SCENE.instantiate() as Dreadnought
	moved.get_node("Modules/BroadsidePort").position = Vector2(90.0, 20.0)
	moved.global_position = Vector2(640.0, 1800.0)
	h.root.add_child(moved)
	moved.set_physics_process(false)
	assert_false(_inside_hull(moved, moved.part(&"broadside_port")), "%s: boundary: a broadside at x +90 pokes out" % mode)


# ══ 2. Armour (real physics, 16x) ═══════════════════════════════════════════════════════════════

func test_bullets_cross_the_armoured_hull_to_the_part_behind_it(mode: String = use_parameters(MODES)) -> void:
	_scale_clock()
	var h = _world(mode)
	var d := _spawn(h)
	var c := d.global_position
	var refused := _count_damage(d.armor_deflected, BULLET_DAMAGE)

	# Up the x +84 lane from below: the hull edge at y +224, the port broadside's bottom at y +108.
	var hit := _shoot(c + Vector2(84.0, 20.0), Vector2.DOWN, 0.0, 300.0)
	await _until_done(hit)
	assert_true(hit["done"] and hit["consumed"], "%s: the bullet is consumed by the broadside" % mode)
	assert_eq(_hp(d, &"broadside_port"), SHIPPED.broadside_health - BULLET_DAMAGE, "%s: the broadside behind the hull edge takes it" % mode)
	assert_gte(refused[0], 1, "%s: the hull refused it on the way in (armor_deflected 50)" % mode)
	assert_eq(d.health.current_health, SHIPPED.core_health, "%s: the root bar never moves" % mode)

	# Along y +150 from the port side: clear of every part (rack y <= 134, tube y >= 172, broadsides y <= 108) for the whole 208 px crossing.
	var before := refused[0]
	var bare := _shoot(c + Vector2(0.0, 150.0), Vector2.RIGHT, 260.0, 300.0)
	await _until_done(bare)
	assert_true(bare["done"] and not bare["consumed"], "%s: a bullet across bare hull flies on" % mode)
	assert_gt(refused[0], before, "%s: the hull refused it" % mode)
	var untouched := true
	for row in PARTS:
		if row[1] != &"broadside_port" and _hp(d, row[1]) != d.part(row[1]).max_health:
			untouched = false
	assert_true(untouched, "%s: no other part took anything" % mode)


# ══ 3. Free order: every part takes damage at spawn; the bubble first on the protected three ════

func test_every_part_can_be_hit_first_and_the_bubble_covers_core_and_engines(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var props := {"shield_capacity": 77, "shield_regen_delay": 1.5, "shield_regen_seconds": 0.75, "shield_reboot_seconds": 9.0, "shield_pad": 4.0}
	var d := _spawn(h, {"props": props})
	var sector := d.shield_sector()
	assert_eq(sector.generator(), d.part(&"shield_generator"), "%s: the generator" % mode)
	assert_eq(sector.protected_ids(), SHIELDED, "%s: the bubble covers the core and both engines" % mode)
	for id in SHIELDED:
		var s := sector.shield_of(id)
		assert_not_null(s, "%s: %s has a bubble" % [mode, id])
		if s == null:
			continue
		var rect: Vector2 = PARTS.filter(func(r: Array) -> bool: return r[1] == id)[0][5]
		assert_eq([s.arc_deg, s.capacity, s.regen_delay, s.regen_seconds, s.reboot_seconds],
				[360.0, 77, 1.5, 0.75, 9.0], "%s: %s bubble from the config" % [mode, id])
		assert_almost_eq(s.radius, rect.length() * 0.5 + 4.0, 0.001, "%s: %s radius = half-diagonal + pad" % [mode, id])
	for id in BARE:
		assert_false(d.part(id).hurt_box.has_absorber(), "%s: %s carries no bubble" % [mode, id])

	for id in BARE:
		_hit(h, d.part(id), 30)
		assert_eq(_hp(d, id), d.part(id).max_health - 30, "%s: %s takes a hit at spawn" % [mode, id])
	for id in SHIELDED:
		var absorbed := _count(d.part(id).hurt_box.hit_absorbed)
		_hit(h, d.part(id), 30)
		assert_eq([absorbed[0], _hp(d, id)], [1, d.part(id).max_health], "%s: %s's bubble absorbs the first hit" % [mode, id])

	FIXTURE.kill_part(d, &"shield_generator")
	assert_true(d.part(&"shield_generator").is_destroyed() and sector.is_exposed(), "%s: the generator's death exposes the three" % mode)
	for id in SHIELDED:
		assert_false(d.part(id).hurt_box.has_absorber(), "%s: %s bare in the same call" % [mode, id])
		_hit(h, d.part(id), 30)
		assert_eq(_hp(d, id), d.part(id).max_health - 30, "%s: %s takes the hit directly" % [mode, id])


# ══ 4. Core death = the Dreadnought's death ═════════════════════════════════════════════════════

func test_the_cores_death_is_the_dreadnoughts_with_a_timed_wreck(mode: String = use_parameters(MODES)) -> void:
	# The previous test's worlds (each Dreadnought with its t8 mount pools) are deleted at the end of the next frame: flush that first, so the long frame
	# it makes never lands inside the 0.2 s sequence below.
	await _settle()
	var h = _world(mode)
	var d := _spawn(h)
	d.death_duration = 0.2  # mid-sequence is checked two frames in, never by a timed wait one slow frame could overshoot
	var container := EscortContainer.ensure(d)
	var escort := ESCORT_SCENE.instantiate() as BaseEnemy
	container.add_child(escort)
	escort.set_physics_process(false)
	watch_signals(d)
	FIXTURE.kill_part(d, &"core")
	assert_true(d.part(&"core").is_destroyed(), "%s: the core is a wreck" % mode)
	assert_signal_emit_count(d, "died", 1, "%s: died once" % mode)
	assert_signal_emit_count(d, "death_started", 1, "%s: death_started once" % mode)
	assert_true(d.was_killed and d.is_dying(), "%s: killed and dying" % mode)
	assert_false(d.is_queued_for_deletion(), "%s: the wreck stays for the sequence" % mode)
	assert_true(d.is_ai_suspended(), "%s: the AI is suspended" % mode)
	assert_true(escort.is_queued_for_deletion(), "%s: every escort is scuttled when the death starts" % mode)
	d.health.set_health(0)
	assert_signal_emit_count(d, "died", 1, "%s: a later hit re-emits nothing" % mode)

	# A part killed during the sequence still steps its track, but no consequence is applied.
	var snapshot := d.phase_snapshot()
	FIXTURE.kill_part(d, &"engine_port")
	assert_eq(d.engine_driver().current_id(), &"listing", "%s: the engine track still steps" % mode)
	assert_eq(d.brain().boss_phase(&"engines"), &"twin_engines", "%s: the brain never hears it" % mode)
	assert_eq(d.phase_snapshot(), snapshot, "%s: and the snapshot is unchanged" % mode)
	assert_false((d.get_node("ListSmoke/Port") as CanvasItem).visible, "%s: no list smoke on a wreck" % mode)

	await _settle()
	assert_true(is_instance_valid(d), "%s: still in the tree mid-sequence" % mode)
	if not is_instance_valid(d):
		return
	assert_eq(d.contact_hit_box.collision_layer, 0, "%s: the corpse cannot ram (contact 256 -> 0)" % mode)
	assert_false(d.hurt_box.monitoring, "%s: nor take hits" % mode)
	await wait_seconds(0.25)
	assert_false(is_instance_valid(d), "%s: freed after death_duration" % mode)
	assert_false(is_instance_valid(container), "%s: the escort container goes with it" % mode)

	var g := _spawn(h, {"pos": Vector2(640.0, -600.0)})
	g.death_duration = 0.0
	FIXTURE.kill_part(g, &"core")
	assert_true(g.is_queued_for_deletion(), "%s: death_duration 0 frees in the same call" % mode)


# ══ 5. Two drivers ══════════════════════════════════════════════════════════════════════════════

func test_the_config_critical_ratio_wins_over_the_scenes(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h, {"props": {"critical_core_ratio": 0.6}})
	var other := _spawn(h, {"pos": Vector2(640.0, -900.0)})
	var core := d.part(&"core")
	var threshold := floori(0.6 * core.health.max_health)
	FIXTURE.damage_part(d, &"core", core.health.current_health - threshold - 1)
	assert_eq(d.phase_driver().current_id(), &"hunting", "%s: boundary: one point above 60 %%" % mode)
	FIXTURE.damage_part(d, &"core", 1)
	assert_eq(d.phase_driver().current_id(), &"critical", "%s: exactly 60 %% enters critical" % mode)
	assert_eq(other.phase_driver().phase(1).health_ratio, SHIPPED.critical_core_ratio, "%s: a second boss keeps its own" % mode)


func test_two_tracks_hull_and_engines(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h, {"quiet": false})
	var hull := d.phase_driver()
	var engines := d.engine_driver()
	var ids := func(drv: BossPhaseDriver) -> Array: return drv.phases.map(func(p: BossPhase) -> StringName: return p.phase_id)
	assert_eq(ids.call(hull), [&"hunting", &"critical"], "%s: the hull track" % mode)
	assert_eq(ids.call(engines), [&"twin_engines", &"listing", &"crippled"], "%s: the engine track" % mode)
	assert_eq(hull.validate(d.modular_hull()), PackedStringArray(), "%s: the hull track validates" % mode)
	assert_eq(engines.validate(d.modular_hull()), PackedStringArray(), "%s: the engine track validates" % mode)
	var critical := hull.phase(1)
	assert_eq([critical.trigger, critical.health_module, critical.changes], [BossPhase.Trigger.HEALTH_AT_OR_BELOW, &"core", Change.MOVEMENT | Change.ATTACKS | Change.VISUALS],
			"%s: critical on the core's health; movement, attacks, visuals" % mode)
	assert_almost_eq(critical.health_ratio, SHIPPED.critical_core_ratio, 0.000001, "%s: the scene's ratio is the config's" % mode)
	for i in [1, 2]:
		var p := engines.phase(i)
		assert_eq([p.trigger, p.module_ids, p.count], [BossPhase.Trigger.PARTS_DESTROYED, [&"engine_port", &"engine_starboard"] as Array[StringName], i],
				"%s: %s counts dead engines" % [mode, p.phase_id])
	assert_eq(engines.phase(1).changes, Change.MOVEMENT | Change.ARENA | Change.VISUALS, "%s: listing changes movement, arena, visuals" % mode)
	assert_eq(engines.phase(2).changes, Change.MOVEMENT | Change.ATTACKS | Change.ARENA | Change.VISUALS, "%s: crippled adds attacks" % mode)

	var brain := d.brain()
	assert_eq([hull.current_id(), engines.current_id()], [&"hunting", &"twin_engines"], "%s: at spawn" % mode)
	assert_eq([brain.boss_phase(&"hull"), brain.boss_phase(&"engines")], [&"hunting", &"twin_engines"], "%s: the brain heard both starts" % mode)
	assert_eq([d.engines_alive(), d.dead_engine_side(), brain.attack_cap()], [2, 0, 2], "%s: two engines, cap 2" % mode)

	FIXTURE.kill_part(d, &"engine_starboard")
	assert_eq(engines.current_id(), &"listing", "%s: one engine -> listing" % mode)
	assert_eq([d.engines_alive(), d.dead_engine_side(), brain.boss_phase(&"engines"), brain.attack_cap()], [1, -1, &"listing", 2],
			"%s: the starboard side is the dead one; the cap stays 2" % mode)
	FIXTURE.kill_part(d, &"engine_port")
	assert_eq(engines.current_id(), &"crippled", "%s: both -> crippled" % mode)
	assert_eq([d.engines_alive(), d.dead_engine_side(), brain.boss_phase(&"engines"), brain.attack_cap()], [0, 0, &"crippled", 3],
			"%s: none alive, side 0 (both), cap 3" % mode)

	FIXTURE.ladder(d, [[&"core", 0.36]])
	assert_eq(_hp(d, &"core"), 324, "%s: 36 %% of 900" % mode)
	assert_eq(hull.current_id(), &"hunting", "%s: boundary: 36 %% is not critical" % mode)
	FIXTURE.ladder(d, [[&"core", 0.35]])
	assert_eq([_hp(d, &"core"), FIXTURE.core_ratio_hp(d, 0.35)], [315, 315])
	assert_eq([hull.current_id(), brain.boss_phase(&"hull")], [&"critical", &"critical"], "%s: 35 %% enters critical" % mode)

	# The cap is never lowered by a later entry on the other track: critical, then listing, keeps 3.
	var e := _spawn(h, {"quiet": false, "pos": Vector2(640.0, -600.0)})
	FIXTURE.ladder(e, [[&"core", 0.35]])
	assert_eq(e.brain().attack_cap(), SHIPPED.critical_max_concurrent_attacks, "%s: critical -> 3" % mode)
	FIXTURE.kill_part(e, &"engine_port")
	assert_eq([e.engine_driver().current_id(), e.dead_engine_side()], [&"listing", 1], "%s: the port engine is the dead one" % mode)
	assert_eq(e.brain().attack_cap(), SHIPPED.critical_max_concurrent_attacks, "%s: boundary: listing after critical keeps 3" % mode)


# ══ 6. §25: each phase entry shows its declared changes ═════════════════════════════════════════

func _walk(h, mode: String, label: String, steps: Array, pos: Vector2) -> Dreadnought:
	var d := _spawn(h, {"pos": pos})
	for step in steps:
		var before := d.phase_snapshot()
		FIXTURE.ladder(d, [step])
		await _settle()
		_assert_declared_changes(_phase_of(d, step), before, d.phase_snapshot(), "%s %s after %s" % [mode, label, step])
	return d


func test_each_phase_entry_shows_its_declared_changes_on_every_path(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var core := [&"core", 0.35]
	var s := _spawn(h, {"pos": Vector2(640.0, -900.0)}).phase_snapshot()
	var keys := s.keys().map(func(k: StringName) -> String: return String(k))
	keys.sort()
	assert_eq(keys, ["arena", "attacks", "movement", "reinforcements", "visuals", "vulnerable"], "%s: six keys" % mode)
	assert_eq([s[&"vulnerable"], s[&"reinforcements"], s[&"visuals"]], [[], [[&"broadside_port", &"broadside_starboard", &"missile_rack", &"torpedo_tube"], 0], [0, &"off", &"off", false]], "%s: the start state" % mode)
	# t11: the four weapon bays are active from the start (no phase gate), so the constant `reinforcements` key lists them; no phase ever changes it.

	# P1: port engine, starboard engine, then the core (critical on a crippled hull: t7 raises the observed changes there to two).
	var p1: Dreadnought = await _walk(h, mode, "P1", [&"engine_port", &"engine_starboard", core], Vector2(640.0, 360.0))
	assert_eq(p1.phase_snapshot()[&"visuals"], [1, &"strobe", &"blink", true], "%s P1: every visual set" % mode)
	assert_true((p1.get_node("ListSmoke/Port") as CanvasItem).visible, "%s P1: the port smoke shows" % mode)
	assert_false((p1.get_node("ListSmoke/Starboard") as CanvasItem).visible, "%s P1: the starboard one does not" % mode)
	assert_true((p1.get_node("CriticalOverlay") as CanvasItem).visible, "%s P1: the critical overlay shows" % mode)
	var crippled_critical := [0.0, 0.0, 0.0, 0.0, false, SHIPPED.thruster_turn_rate * SHIPPED.critical_thruster_factor, false]
	assert_eq(p1.phase_snapshot()[&"movement"], crippled_critical, "%s P1: crippled then critical: thrusters only, × the critical factor" % mode)
	# P2: starboard engine, core, port engine.
	var p2: Dreadnought = await _walk(h, mode, "P2", [&"engine_starboard", core, &"engine_port"], Vector2(640.0, -600.0))
	assert_eq(p2.phase_snapshot()[&"visuals"], [-1, &"strobe", &"blink", true], "%s P2: the starboard side listed" % mode)
	assert_true((p2.get_node("ListSmoke/Starboard") as CanvasItem).visible, "%s P2: the starboard smoke shows" % mode)
	assert_false((p2.get_node("ListSmoke/Port") as CanvasItem).visible, "%s P2: the port one does not" % mode)
	# P3: core, port engine, starboard engine.
	var p3: Dreadnought = await _walk(h, mode, "P3", [core, &"engine_port", &"engine_starboard"], Vector2(640.0, 1800.0))
	assert_eq(p3.phase_snapshot()[&"visuals"], [1, &"strobe", &"blink", true], "%s P3" % mode)
	assert_eq([p2.phase_snapshot()[&"movement"], p3.phase_snapshot()[&"movement"]], [crippled_critical, crippled_critical], "%s P2 / P3: the same end state" % mode)

	# Boundary: hits that leave both engines alive (a weapon hit, a bubble broken on an engine, the generator killed) change no key.
	var b := _spawn(h, {"pos": Vector2(1800.0, 360.0)})
	var s0 := b.phase_snapshot()
	FIXTURE.damage_part(b, &"broadside_port", 30)
	FIXTURE.damage_part(b, &"engine_port", 10)
	FIXTURE.kill_part(b, &"missile_rack")
	FIXTURE.kill_part(b, &"shield_generator")
	await _settle()
	assert_eq(b.engines_alive(), 2, "precondition: both engines alive")
	assert_eq(b.phase_snapshot(), s0, "%s: boundary: parts lost with both engines alive change nothing in the snapshot" % mode)


func test_the_core_blink_and_the_emergency_strobe_never_touch_the_snapshot(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	FIXTURE.ladder(d, [&"engine_port", &"engine_starboard", [&"core", 0.35]])
	d.set_process(false)  # the steps are hand-driven from the entry state
	var light := d.part(&"core").get_node("Light") as StateLight
	var lights := d.get_node("EmergencyLights") as CanvasItem
	var during := d.phase_snapshot()
	d._blink_left = 0.0
	d._blink_lit = false
	d._strobe_left = 0.0
	lights.visible = false
	var blink: Array = []
	var strobe: Array = []
	var blink_period := SHIPPED.core_blink_period
	var strobe_period := SHIPPED.emergency_strobe_period
	# 0.05 s steps: the strobe (0.2) flips on steps 0, 4, 8; the blink (0.25) on steps 0, 5.
	for i in 10:
		d._process(0.0 if i == 0 else 0.05)
		blink.append(light.get_state())
		strobe.append(lights.visible)
	var on := StateLight.State.VENTING
	var off := StateLight.State.OFF
	assert_eq(blink, [on, on, on, on, on, off, off, off, off, off], "%s: the core blinks on %.2f s" % [mode, blink_period])
	assert_eq(strobe, [true, true, true, true, false, false, false, false, true, true], "%s: the lights strobe on %.2f s" % [mode, strobe_period])
	assert_eq(d.phase_snapshot(), during, "%s: neither toggle changes the snapshot" % mode)


# ══ 7. EMP, homing, refusals ════════════════════════════════════════════════════════════════════

func test_every_emp_is_scaled_and_one_while_dying_does_nothing(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	assert_true(d.answers_emp(), "%s: it answers EMP" % mode)
	d.velocity = Vector2(40.0, 0.0)
	assert_gte(EmpPulse.emit(get_tree(), d.global_position, 50.0, 5.0, null, EmpPulse.TARGET_ENEMIES), 1, "%s: an EMP pulse reaches it" % mode)
	assert_almost_eq(d.emp_seconds_left(), 5.0 * SHIPPED.emp_factor, 0.0001, "%s: a 5 s pulse is a 2 s window" % mode)
	assert_eq(d.velocity, Vector2.ZERO, "%s: the mover halted" % mode)
	var tube := d.part(&"torpedo_tube")
	assert_true(tube.hurt_box.monitoring and tube.hurt_box.monitorable, "%s: still tangible" % mode)
	_hit(h, tube, BULLET_DAMAGE)
	assert_eq(_hp(d, &"torpedo_tube"), SHIPPED.torpedo_tube_health - BULLET_DAMAGE, "%s: a part still takes a hit" % mode)
	d.apply_emp(10.0, null)
	assert_almost_eq(d.emp_seconds_left(), 10.0 * SHIPPED.emp_factor, 0.0001, "%s: every source is scaled (the longest window wins)" % mode)

	var g := _spawn(h, {"pos": Vector2(640.0, -600.0)})
	g.death_duration = 0.2
	FIXTURE.kill_part(g, &"core")
	assert_true(g.is_dying())
	assert_true(g.is_in_group(&"enemies") and g.answers_emp(), "%s: a dying Dreadnought still answers (else the blast would process-disable it)" % mode)
	assert_true(EMPBlastModule.new().try_activate(h.player), "%s: the blast fires" % mode)
	assert_eq(g.process_mode, Node.PROCESS_MODE_INHERIT, "%s: the wreck is not process-disabled" % mode)
	assert_false(g.is_emp_disrupted(), "%s: no EMP window starts on a wreck" % mode)
	await _settle()
	assert_true(is_instance_valid(g), "%s: mid-sequence" % mode)
	await wait_seconds(0.25)
	assert_false(is_instance_valid(g), "%s: freed death_duration after the core's death" % mode)


func test_homing_steers_at_the_nearest_live_part_and_every_refusal(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	var c := d.global_position
	var from := c + Vector2(0.0, 400.0)
	assert_eq(d.homing_point(from), d.part(&"torpedo_tube").homing_point(), "%s: ahead of the bow: the tube" % mode)
	d.part(&"torpedo_tube").destroy()
	assert_eq(d.homing_point(from), d.part(&"missile_rack").homing_point(), "%s: the tube a wreck: the rack behind it" % mode)
	for row in PARTS:
		if row[1] != &"core" and not d.part(row[1]).is_destroyed():
			d.part(row[1]).destroy()
	assert_eq(d.homing_point(from), d.part(&"core").homing_point(), "%s: only the core left" % mode)

	assert_true(d.deflects_hit(null) and d.is_armored(), "%s: the hull is armour" % mode)
	assert_false(d.is_laser_blocking(), "%s: the beam passes over it" % mode)
	assert_false(d.can_be_repaired() or d.accepts_ward(), "%s: never repaired or warded" % mode)
	var brain := d.brain()
	for phase_value in DreadnoughtBrain.Phase.values():
		brain.phase = phase_value
		assert_false(brain.accepts_tow() or d.accept_tow(Vector2(50.0, 0.0)), "%s: no tow in %s" % [mode, DreadnoughtBrain.Phase.keys()[phase_value]])
	assert_almost_eq(d.rocket_clear_radius(), HULL.length() * 0.5 + 8.0, 0.001, "%s: half the hull diagonal + 8" % mode)
	assert_eq(d.launch_velocity(), d.velocity)
	assert_true(d.is_in_group(&"enemies") and d.is_in_group(d.owner_group()), "%s: in enemies and its owner group" % mode)
	assert_eq(String(d.owner_group()), "dreadnought_%d" % d.get_instance_id())
	assert_eq(d.is_assault(), h.is_assault, "%s: the mode" % mode)


# ══ 8. Builder, brain shell and fixture ═════════════════════════════════════════════════════════

func test_the_builder_the_brain_shell_and_the_fixture() -> void:
	assert_eq(WaveBuilder.DREADNOUGHT, "res://assault/scenes/enemies/dreadnought/dreadnought.tscn")
	assert_not_null(WaveBuilder.new().dreadnought(), "dreadnought() builds a spawn config")
	var probe := (load(WaveBuilder.DREADNOUGHT) as PackedScene).instantiate()
	assert_true(probe is Dreadnought, "DREADNOUGHT loads a Dreadnought")
	assert_true((probe as Dreadnought).world_anchored_x, "world-anchored in x by default")
	probe.free()
	assert_eq(DreadnoughtBrain.Phase.keys(), ["IDLE", "NOTICING", "RETURNING", "ENTER", "HUNT", "LINE_UP", "WIND_UP", "CHARGE", "RECOVER", "HOLD"],
			"the append-only brain phases")

	var h = _world("open_space")
	var d := _spawn(h, {"quiet": false})
	var brain := d.brain()
	assert_true(brain.start_engaged, "the fixture starts it engaged")
	for phase_value in DreadnoughtBrain.Phase.values():
		brain.phase = phase_value
		assert_eq(brain.is_engaged(), phase_value >= DreadnoughtBrain.Phase.HUNT, "engaged in %s" % DreadnoughtBrain.Phase.keys()[phase_value])
	assert_eq(brain.heading(), Vector2.DOWN, "the nose is local +y")
	d.rotation = PI / 2.0
	assert_almost_eq(brain.heading().x, -1.0, 0.0001, "the heading turns with the hull")
	assert_eq([brain.committed_parts(), brain.attack_cap()], [0, 2])
	assert_true(brain.attack_gate_for(&"broadside_port"), "the shipped gate is open while nothing is committed")
	assert_false(brain.jets_active())
	assert_eq(brain.movement_snapshot(), [1.0, 1.0, 1.0, 0.0, true, 0.0, false], "t7: the twin-engine movement fields")
	assert_eq(brain.attacks_snapshot(), [1.0, 2, SHIPPED.broadside_ripple_gap], "t8: the shipped cooldown factor, cap and ripple gap")
	assert_eq(brain.arena_snapshot(), [true, 1.0, 1.0], "t9: the wake is on, unscaled")

	var quiet := _spawn(h, {"pos": Vector2(640.0, -600.0)})
	assert_eq([quiet.config.max_concurrent_attacks, quiet.config.critical_max_concurrent_attacks, quiet.config.escort_cap_open_space,
			quiet.config.escort_cap_assault, quiet.config.ram_first_delay], [0, 0, 0, 0, 1e6], "quiet writes the fields the brain reads")
	assert_false(quiet.brain().attack_gate_for(&"broadside_port"), "quiet closes the gate")
	var rammer := _spawn(h, {"pos": Vector2(640.0, 1800.0), "ram": true})
	assert_almost_eq(rammer.config.ram_first_delay, SHIPPED.ram_first_delay, 0.0001, "ram: the shipped delay stays")
	assert_eq(SHIPPED.max_concurrent_attacks, 2, "the shipped resource is untouched")
	var pools := func(x: Dreadnought) -> int: return x.get_children().filter(func(c) -> bool: return c is BulletPool).size()
	var mounts := func(x: Dreadnought) -> int:
		var n := 0
		for p in x.modular_hull().modules():
			n += p.mounts().size()
		return n
	assert_eq([mounts.call(d), pools.call(d)], [8, 9], "t8: a default spawn builds the eight mounts and their nine pools")
	var bare := _spawn(h, {"pos": Vector2(640.0, 3000.0), "bare": true})
	assert_eq([mounts.call(bare), pools.call(bare)], [0, 0], "bare (movement rows only): no mount, no pool")
	assert_eq(bare.modular_hull().modules().size(), 8, "bare: the eight parts stay")

	var before: int = h.root.get_child_count()
	assert_null(_spawn(h, {"props": {"no_such_field": 1}}), "an unknown config key is refused")
	assert_push_error("no field 'no_such_field'")
	assert_eq(h.root.get_child_count(), before, "and nothing was instantiated into the world")

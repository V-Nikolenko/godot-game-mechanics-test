extends GutTest
## Runtime children belong to their launcher's encounter (Phase 13 t6, docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.9, §4.6).
##
## Rows: (1) a director-owned ambient Carrier's hangar children join its encounter, start in COMBAT and are RETURNING within 1 s of the
## player passing their `lose_radius` (zero tether: grace 0, search 0), never SEARCHING or LEASHED; (2) a boss escort joins the boss's
## encounter and cleanup frees both; (3) a tender's launched pair joins the tender's encounter and still docks; (4) an unattributed
## orphan is not adopted; (5) capture beats proximity; (7) the adopted tethers: zeros for a child of a bespoke-only encounter, the
## encounter's numbers (damage-wired) for a child of a Carrier in an encounter that has some, the all-default tether for a twin drone.
##
## Hand-ticked with the position-reset `_tick` (tests/README.md, the idle-delta trap): a launched child boosts on launch, and a hand-ticked
## `move_and_slide()` moves by the idle delta, so the position is rewritten to `velocity x DT` after every step.

const HARNESS := preload("res://tests/helpers/enemy_ai_harness.gd")

const DT := 1.0 / 60.0
const ANCHOR := Vector2(6000.0, 4000.0)
const FAR_ORIGIN := Vector2(-100000.0, 0.0)
const PORT := &"hangar_port"
const STARBOARD := &"hangar_starboard"

var _roots: Array[Node] = []


func after_each() -> void:
	for r: Node in _roots:
		if is_instance_valid(r):
			if r.get_parent() != null:
				r.get_parent().remove_child(r)
			r.free()
	_roots.clear()


# ── Worlds ───────────────────────────────────────────────────────────────────────────────────────

## An Open Space harness with a director set up on its own container, hand-ticked, with a far no-search disc.
func _world() -> Dictionary:
	var h: RefCounted = HARNESS.open_space()
	add_child(h.root)
	_roots.append(h.root)
	h.player.global_position = ANCHOR
	var container := Node2D.new()
	container.name = "EnemyContainer"
	h.root.add_child(container)
	var director := EncounterDirector.new()
	director.manual_tick = true
	director.dynamic_enabled = false
	h.root.add_child(director)
	director.setup(container, h.root, FAR_ORIGIN)
	return {"h": h, "container": container, "director": director}


func _def(id: StringName, anchor: Vector2, paths: Array, leash: float = 0.0, grace: float = 0.0, search: float = 0.0) -> EncounterDefinition:
	var def := EncounterDefinition.new()
	def.id = id
	def.kind = EncounterDefinition.Kind.AMBIENT
	def.anchor = anchor
	def.leash_radius = leash
	def.track_grace = grace
	def.search_seconds = search
	var order := 0
	for p: String in paths:
		def.entries.append(EncounterEntry.new(load(p) as PackedScene, 1, &"", order))
		order += 1
	return def


## Spawns one ambient encounter and returns it; every member's own physics is off.
func _spawn(w: Dictionary, def: EncounterDefinition) -> Encounter:
	var defs: Array[EncounterDefinition] = [def]
	var before: int = w.director.encounters().size()
	w.director.spawn_ambient(defs, 7)
	var enc: Encounter = w.director.encounters()[before]
	_quiet(enc.live_members())
	return enc


func _quiet(nodes: Array) -> void:
	for n: Node in nodes:
		n.set_physics_process(false)
		if n is CollisionObject2D:
			(n as CollisionObject2D).collision_mask = 0


func _tick(e: Node2D) -> void:
	if not is_instance_valid(e) or e.is_queued_for_deletion():
		return
	var before := e.global_position
	e._physics_process(DT)
	e.global_position = before + (e as CharacterBody2D).velocity * DT


func _idle(e: Node) -> AnchorIdle:
	return e.get_node("Brain").get("anchor_idle") as AnchorIdle


func _carrier_children(c: Node) -> Array[Node2D]:
	var out: Array[Node2D] = []
	out.append_array(c.hangars().children_of(PORT))
	out.append_array(c.hangars().children_of(STARBOARD))
	return out


## An emergency deployment run to its launch: only the hangars are ticked, through the door warning.
func _deploy(carrier: Node2D) -> Array[Node2D]:
	carrier.hangars().emergency_deploy()
	for i in ceili(carrier.config.door_open_seconds / DT) + 2:
		carrier.hangars().tick(DT, true)
	return _carrier_children(carrier)


## Number of `amount_changed` connections whose target is [param enc] (its damage wiring).
func _wired_to(node: Node, enc: Encounter) -> int:
	var n := 0
	for conn: Dictionary in (node.get_node("Health") as Health).amount_changed.get_connections():
		if (conn.callable as Callable).get_object() == enc:
			n += 1
	return n


# ── Row 1: a carrier's children go home ──────────────────────────────────────────────────────────

func test_ambient_carrier_children_join_fight_at_once_and_return_within_a_second_of_losing_the_player() -> void:
	var w := _world()
	var enc := _spawn(w, _def(&"carrier", ANCHOR, [EncounterCatalog.CARRIER]))
	var carrier: Node2D = enc.live_members()[0]
	var kids := _deploy(carrier)
	assert_eq(kids.size(), 2 * carrier.config.launch_count, "precondition: both hangars launched")
	_quiet(kids)
	for k: Node2D in kids:
		assert_true(enc.has_member(k), "%s joined the carrier's encounter" % k.name)
		assert_true(enc.is_adopted(k))
		var brain := k.get_node("Brain")
		assert_eq(brain.get("patrol_anchor"), ANCHOR, "the encounter anchor, before the first tick")
		assert_not_null(brain.get("tether"))
		assert_eq(k.get_parent(), EscortContainer.of(carrier), "in the carrier's escort container")
		assert_eq(brain.get("idle_host"), carrier, "it idles round the carrier that launched it")
		assert_false(enc.tether_of(k).idle_tier, "and thinks on every tick while it does")
	for i in 5:
		for k: Node2D in kids:
			_tick(k)
	for k: Node2D in kids:
		var idle := _idle(k)
		assert_not_null(idle, "an idle helper exists after the first tick")
		assert_true(idle.lifecycle() in [AnchorIdle.Lifecycle.NOTICING, AnchorIdle.Lifecycle.VISIBLE, AnchorIdle.Lifecycle.FAR,
				AnchorIdle.Lifecycle.REENGAGE], "%s fights at once, never inbound or idle (is %d)" % [k.name, idle.lifecycle()])
	w.h.player.global_position = ANCHOR + Vector2(3000.0, 0.0)
	var returning := {}
	for i in 60:
		for k: Node2D in kids:
			_tick(k)
			var lc := _idle(k).lifecycle()
			assert_ne(lc, AnchorIdle.Lifecycle.SEARCHING, "never searches")
			assert_ne(lc, AnchorIdle.Lifecycle.LEASHED, "never leashed")
			if lc == AnchorIdle.Lifecycle.RETURNING:
				returning[k] = true
	assert_eq(returning.size(), kids.size(), "every child is RETURNING within 1 s of the player passing its lose_radius")


# ── Row 2: a boss escort ─────────────────────────────────────────────────────────────────────────

func test_a_boss_escort_joins_the_boss_encounter_and_cleanup_frees_boss_and_escorts() -> void:
	var w := _world()
	var enc := _spawn(w, _def(&"space_fortress", ANCHOR, [EncounterCatalog.SPACE_FORTRESS]))
	var boss: Node2D = enc.live_members()[0]
	var escorts: Array[Node2D] = []
	for i in 2:
		var escort := (load(EncounterCatalog.FIGHTER) as PackedScene).instantiate() as Node2D
		escort.get_node("Brain").set("start_engaged", true)
		w.container.add_child(escort)
		escort.set_physics_process(false)
		escorts.append(escort)
		EventBus.boss_escort_spawned.emit(escort, boss)
	for e: Node2D in escorts:
		assert_true(enc.has_member(e), "the escort joined the boss's encounter")
		assert_true(enc.is_adopted(e))
		assert_null(e.get_node("Brain").get("idle_host"), "a boss that offers no dock is no idle host")
	enc.cleanup()
	assert_true(boss.is_queued_for_deletion(), "boss freed")
	for e: Node2D in escorts:
		assert_true(e.is_queued_for_deletion(), "escort freed with it")
	assert_eq(enc.status, Encounter.Status.CLEANED)


# ── Row 3: a tender's pair ───────────────────────────────────────────────────────────────────────

func test_a_tenders_launched_pair_joins_its_encounter_and_still_docks() -> void:
	var w := _world()
	var enc := _spawn(w, _def(&"laser_tender", ANCHOR, [EncounterCatalog.LASER_TENDER]))
	var tender: Node2D = enc.live_members()[0]
	var rig: TwinLaserPair = tender.launch_pair(PackedVector2Array([ANCHOR + Vector2(-300, -400), ANCHOR + Vector2(300, -400)]))
	assert_not_null(rig, "precondition: the pair launched")
	var drones: Array[Node2D] = []
	drones.append_array(tender.launched_drones())
	assert_eq(drones.size(), 2)
	_quiet(drones)
	for d: Node2D in drones:
		assert_true(enc.has_member(d), "the launched drone joined the tender's encounter")
		assert_true(enc.is_adopted(d))
	tender.dock(drones[0])
	assert_true(drones[0].is_queued_for_deletion(), "the tender's dock still frees a drone")
	assert_false(enc.live_members().has(drones[0]), "a docked drone leaves the registry")


# ── Row 4: the unattributed ──────────────────────────────────────────────────────────────────────

func test_an_unattributed_orphan_is_not_adopted() -> void:
	var w := _world()
	var enc := _spawn(w, _def(&"carrier", ANCHOR, [EncounterCatalog.CARRIER]))
	var before := enc.live_members().size()
	var shard := Node2D.new()
	w.container.add_child(shard)
	EventBus.enemy_spawned_orphan.emit(shard)
	var member := Node2D.new()
	member.set_meta(&"launched_by", w.h.player)
	w.container.add_child(member)
	EventBus.enemy_spawned_orphan.emit(member)
	var freed := Node2D.new()
	freed.set_meta(&"launched_by", Node2D.new())
	(freed.get_meta(&"launched_by") as Node).free()
	w.container.add_child(freed)
	EventBus.enemy_spawned_orphan.emit(freed)
	for n: Node2D in [shard, member, freed]:
		assert_null(w.director.encounter_of(n), "%s is nobody's" % n.name)
	assert_eq(enc.live_members().size(), before)


# ── Row 5: capture first ─────────────────────────────────────────────────────────────────────────

func test_capture_beats_the_launcher_meta() -> void:
	var w := _world()
	var near := _spawn(w, _def(&"near", ANCHOR, [EncounterCatalog.CARRIER]))
	var other := _spawn(w, _def(&"other", ANCHOR + Vector2(9000.0, 0.0), [EncounterCatalog.LASER_TENDER]))
	var launcher: Node2D = near.live_members()[0]
	var child := (load(EncounterCatalog.SWARM_DRONE) as PackedScene).instantiate() as Node2D
	child.set_meta(EncounterDirector.LAUNCHED_BY_META, launcher)
	w.container.add_child(child)
	child.set_physics_process(false)
	w.director._with_capture(other, func() -> void: EventBus.enemy_spawned_orphan.emit(child))
	assert_true(other.has_member(child), "the encounter being spawned adopts it")
	assert_false(near.has_member(child), "not the launcher's")


# ── Row 7: adopted tethers ───────────────────────────────────────────────────────────────────────

func test_children_of_a_bespoke_only_encounter_get_a_zero_tether_and_no_damage_wiring() -> void:
	var w := _world()
	var enc := _spawn(w, _def(&"carrier", ANCHOR, [EncounterCatalog.CARRIER]))
	var carrier: Node2D = enc.live_members()[0]
	var kids := _deploy(carrier)
	assert_false(kids.is_empty())
	for k: Node2D in kids:
		var t := enc.tether_of(k)
		assert_eq(t.leash_radius, 0.0)
		assert_eq(t.track_grace, 0.0)
		assert_eq(t.search_seconds, 0.0)
		assert_false(t.engage_on_spawn)
		assert_eq(k.get_node("Brain").get("tether"), t, "the brain holds the same tether")
		assert_eq(_wired_to(k, enc), 0, "not damage-wired")
	var fort := _spawn(w, _def(&"space_fortress", ANCHOR, [EncounterCatalog.SPACE_FORTRESS]))
	var escort := (load(EncounterCatalog.GATLING_INTERCEPTOR) as PackedScene).instantiate() as Node2D
	w.container.add_child(escort)
	escort.set_physics_process(false)
	EventBus.boss_escort_spawned.emit(escort, fort.live_members()[0])
	var et := fort.tether_of(escort)
	assert_not_null(et)
	assert_eq([et.leash_radius, et.track_grace, et.search_seconds, et.engage_on_spawn], [0.0, 0.0, 0.0, false])
	assert_eq(_wired_to(escort, fort), 0)


func test_children_of_a_carrier_in_an_encounter_with_numbers_get_those_numbers_and_are_damage_wired() -> void:
	var w := _world()
	var enc := _spawn(w, _def(&"convoy", ANCHOR, [EncounterCatalog.CARRIER], 3600.0, 2.0, 5.0))
	var carrier: Node2D = enc.live_members()[0]
	var ct := enc.tether_of(carrier)
	assert_eq([ct.leash_radius, ct.track_grace, ct.search_seconds], [0.0, 0.0, 0.0], "the carrier itself stays bespoke")
	var kids := _deploy(carrier)
	assert_false(kids.is_empty())
	for k: Node2D in kids:
		var t := enc.tether_of(k)
		assert_eq(t.leash_radius, 3600.0)
		assert_eq(t.track_grace, 2.0)
		assert_eq(t.search_seconds, 5.0)
		assert_false(t.engage_on_spawn)
		assert_eq(_wired_to(k, enc), 1, "damage-wired")


func test_an_adopted_twin_drone_gets_the_all_default_tether() -> void:
	var w := _world()
	var enc := _spawn(w, _def(&"laser_tender", ANCHOR, [EncounterCatalog.LASER_TENDER], 3600.0, 2.0, 5.0))
	var tender: Node2D = enc.live_members()[0]
	tender.launch_pair(PackedVector2Array([ANCHOR + Vector2(-300, -400), ANCHOR + Vector2(300, -400)]))
	var drones: Array[Node2D] = []
	drones.append_array(tender.launched_drones())
	assert_eq(drones.size(), 2)
	_quiet(drones)
	var fresh := EncounterTether.new()
	for d: Node2D in drones:
		var t := enc.tether_of(d)
		assert_not_null(t)
		for prop: StringName in [&"leash_radius", &"track_grace", &"search_seconds", &"reengage_notice_factor", &"engage_on_spawn",
				&"slot_index", &"slot_count", &"no_search_center", &"no_search_radius"]:
			assert_eq(t.get(prop), fresh.get(prop), "twin drone tether.%s is the default" % prop)
		assert_eq(_wired_to(d, enc), 0)

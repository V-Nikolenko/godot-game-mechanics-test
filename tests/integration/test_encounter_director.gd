extends GutTest
## The encounter director owns the hub's patrols (Phase 13 t5, docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.7-§2.9, §4.5).
##
## Rows: (2, 3, 12) 16 ambient encounters holding 17 entries with their ids, members, anchors, squads, tethers and slots (the twin
## pair's drones captured, the bespoke ones all-default); (4) `engaged()`, unit re-engage, unit leash with no flap, the home hold and
## no hold on a bespoke member; (5) `cleanup()` frees exactly its members; (7) seed reproducibility; (8) Assault inertness against an
## Open Space control; (10) roster completeness against `test_sector_hub_patrol.gd::_patrol_groups()`; (11) damage wiring; (13) B-R3:
## the unit leash is edge-triggered, so a member re-engaged by a hit is not pulled back while a mate is still LEASHED.
##
## Hand-ticked: members first, then the encounter / director (the real tick order: the director is the hub's last child). Every
## world is freed with `free()` in `after_each`, so a stale fake player never answers the `player` group for the next row.

const HARNESS := preload("res://tests/helpers/enemy_ai_harness.gd")
const HUB_SCRIPT := "res://open_space/scenes/levels/sector_hub.gd"
const PATROL_TEST := "res://tests/integration/test_sector_hub_patrol.gd"
const FIGHTER_CONFIG: Resource = preload("res://assault/scenes/enemies/fighter/fighter_config.tres")

const DT := 1.0 / 60.0
const PATROL_SEED := 424242
const ANCHOR := Vector2(6000.0, 4000.0)
## A no-search disc far from every row, so a test's player is always trackable.
const FAR_ORIGIN := Vector2(-100000.0, 0.0)
const LEASH := 1800.0
const EXPECTED_IDS: Array[StringName] = [
	&"swarm", &"razor", &"fighters", &"gatlings", &"sniper", &"bomber", &"ram_support", &"missile_corvette", &"mine_layer",
	&"laser_tender", &"twin_pair", &"hacker", &"heavy_gunship", &"carrier", &"space_fortress", &"dreadnought",
]
const BESPOKE_IDS: Array[StringName] = [&"twin_pair", &"carrier", &"space_fortress", &"dreadnought"]

var _roots: Array[Node] = []


class SpyIdle extends AnchorIdle:
	var order_return_calls: int = 0

	func order_return() -> void:
		order_return_calls += 1
		super.order_return()


func after_each() -> void:
	for r: Node in _roots:
		if is_instance_valid(r):
			if r.get_parent() != null:
				r.get_parent().remove_child(r)
			r.free()
	_roots.clear()


# ── Worlds ───────────────────────────────────────────────────────────────────────────────────────

func _world(assault: bool = false) -> RefCounted:
	var h: RefCounted = HARNESS.assault() if assault else HARNESS.open_space()
	add_child(h.root)
	_roots.append(h.root)
	return h


## The real hub script on a bare Node2D with an `EnemyContainer` (the `test_sector_hub_patrol.gd` harness); physics off on
## every ship and the director ticked by hand.
func _hub(patrol_seed: int = PATROL_SEED, encounter_seed: int = 0, player_pos: Vector2 = Vector2.ZERO) -> Dictionary:
	var h := _world()
	h.player.global_position = player_pos
	var hub := Node2D.new()
	hub.set_script(load(HUB_SCRIPT))
	var container := Node2D.new()
	container.name = "EnemyContainer"
	hub.add_child(container)
	hub.set("patrol_seed", patrol_seed)
	hub.set("encounter_seed", encounter_seed)
	h.root.add_child(hub)
	var director: EncounterDirector = hub.get("director")
	director.manual_tick = true
	for c: Node in container.get_children():
		c.set_physics_process(false)
		if c is CollisionObject2D:
			(c as CollisionObject2D).collision_mask = 0
	return {"h": h, "hub": hub, "container": container, "director": director}




## One hub built once for the rows that only read it (never ticked, never cleaned); freed in `after_all`.
var _shared: Dictionary = {}


func _shared_hub() -> Dictionary:
	if _shared.is_empty():
		_shared = _hub()
		_roots.erase(_shared.h.root)
		# Out of the `player` group, so a later row's fake player is the one `TargetInfo.player()` finds.
		(_shared.h.player as Node).remove_from_group(&"player")
	return _shared


func after_all() -> void:
	if not _shared.is_empty() and is_instance_valid(_shared.h.root):
		_shared.h.root.get_parent().remove_child(_shared.h.root)
		_shared.h.root.free()
	_shared = {}
func _by_id(director: EncounterDirector) -> Dictionary:
	var out := {}
	for enc: Encounter in director.encounters():
		out[enc.definition.id] = enc
	return out


func _def(leash: float = LEASH, grace: float = 2.0, search: float = 5.0) -> EncounterDefinition:
	var def := EncounterDefinition.new()
	def.id = &"test"
	def.anchor = ANCHOR
	def.leash_radius = leash
	def.track_grace = grace
	def.search_seconds = search
	return def


## A member spawned the way the director spawns one: anchor, seed and tether before `add_child()`, then registered.
func _member(h: RefCounted, enc: Encounter, path: String, pos: Vector2, slot: int = 0, count: int = 1) -> CharacterBody2D:
	var e := (load(path) as PackedScene).instantiate() as CharacterBody2D
	var brain := e.get_node("Brain")
	brain.set("rng_seed", 9000 + slot)
	brain.set("patrol_anchor", enc.anchor)
	var t := EncounterCatalog.tether_for(path, enc, slot, count)
	brain.set("tether", t)
	e.global_position = pos
	h.root.add_child(e)
	e.set_physics_process(false)
	e.collision_mask = 0
	enc.add_member(e, t, false)
	return e


func _tick(e: CharacterBody2D) -> void:
	if not is_instance_valid(e):
		return
	var before := e.global_position
	e._physics_process(DT)
	e.global_position = before + e.velocity * DT


func _idle(e: Node) -> AnchorIdle:
	return e.get_node("Brain").get("anchor_idle") as AnchorIdle


## Replaces a built idle by a spy with the same numbers and the brain's own tether.
func _spy(e: Node) -> SpyIdle:
	var old := _idle(e)
	var spy := SpyIdle.new(old.anchor, old.perceive_radius, old.lose_radius, old.notice_time, old.home_radius)
	spy.apply_tether(e.get_node("Brain").get("tether"))
	e.get_node("Brain").set("anchor_idle", spy)
	return spy


func _player(h: RefCounted) -> TargetInfo:
	return TargetInfo.of(h.player)


# ── Rows 2, 3, 12: the ambient encounters ────────────────────────────────────────────────────────

func test_the_director_builds_16_ambient_encounters_with_the_planned_ids_and_members() -> void:
	var built := _shared_hub()
	var director: EncounterDirector = built.director
	assert_eq(built.hub.get_node("EncounterDirector"), director, "the director is a child of the hub")
	assert_ne(director.get_parent(), built.container, "never of the container")
	var encs := director.encounters()
	assert_eq(encs.size(), 16)
	var ids: Array[StringName] = []
	var entries := 0
	for enc: Encounter in encs:
		ids.append(enc.definition.id)
		entries += enc.definition.entries.size()
	assert_eq(ids, EXPECTED_IDS)
	assert_eq(entries, 17, "16 encounters hold 17 entries")
	var by := _by_id(director)
	var expected_members := {
		&"swarm": [4, "SwarmDrone"], &"razor": [1, "RazorDrone"], &"fighters": [2, "Fighter"], &"gatlings": [2, "GatlingInterceptor"],
		&"sniper": [1, "Sniper"], &"bomber": [1, "Bomber"], &"ram_support": [2, ""], &"missile_corvette": [1, "MissileCorvette"],
		&"mine_layer": [1, "MineLayer"], &"laser_tender": [1, "LaserTender"], &"twin_pair": [2, "TwinLaserDrone"],
		&"hacker": [1, "HackerFrigate"], &"heavy_gunship": [1, "HeavyGunship"], &"carrier": [1, "Carrier"],
		&"space_fortress": [1, "SpaceFortress"], &"dreadnought": [1, "Dreadnought"],
	}
	var total := 0
	for id: StringName in expected_members:
		var enc: Encounter = by[id]
		var live := enc.live_members()
		assert_eq(live.size(), int(expected_members[id][0]), "%s member count" % id)
		total += live.size()
		for m: Node2D in live:
			if String(expected_members[id][1]) != "":
				assert_true(m.is_class("Node2D") and (m.get_script() as Script).get_global_name() == expected_members[id][1],
						"%s member is a %s" % [id, expected_members[id][1]])
			assert_eq(director.encounter_of(m), enc, "encounter_of() finds %s's member" % id)
	assert_eq(total, 23, "every ambient ship is a member")
	var ram_support: Encounter = by[&"ram_support"]
	var kinds: Array = []
	for m: Node2D in ram_support.live_members():
		kinds.append((m.get_script() as Script).get_global_name())
	assert_eq(kinds, [&"RamCorvette", &"SupportShip"], "the Ram and the Support share one encounter")
	assert_null(director.encounter_of(built.h.player), "a non-member has no encounter")


func test_the_twin_pair_encounter_captured_both_drones() -> void:
	var built := _shared_hub()
	var pair: Encounter = _by_id(built.director)[&"twin_pair"]
	var drones := pair.live_members()
	assert_eq(drones.size(), 2)
	for d: Node2D in drones:
		assert_true(d is TwinLaserDrone)
		assert_true(pair.is_adopted(d), "the drones are adopted through capture (route 1)")
		assert_eq(d.get_node("Brain").get("patrol_anchor"), pair.anchor)
		assert_eq(d.get_node("Brain").get("tether"), pair.tether_of(d))


func test_squad_members_share_one_controller_per_encounter() -> void:
	var by := _by_id(_shared_hub().director)
	var seen: Array = []
	for id: StringName in [&"swarm", &"fighters", &"gatlings"]:
		var live := (by[id] as Encounter).live_members()
		var squad: Variant = live[0].get("squad")
		assert_not_null(squad, "%s has a squad" % id)
		for m: Node2D in live:
			assert_eq(m.get("squad"), squad, "%s shares one SquadController" % id)
		assert_false(seen.has(squad), "%s's squad is its own" % id)
		seen.append(squad)


func test_every_member_has_its_tether_anchor_and_a_distinct_slot() -> void:
	var by := _by_id(_shared_hub().director)
	for id: StringName in EXPECTED_IDS:
		var enc: Encounter = by[id]
		var slots: Array[int] = []
		for m: Node2D in enc.live_members():
			var brain := m.get_node("Brain")
			var t: EncounterTether = brain.get("tether")
			assert_not_null(t, "%s: tether set" % id)
			assert_eq(t, enc.tether_of(m), "%s: the brain holds the tether the encounter stored" % id)
			assert_eq(brain.get("patrol_anchor"), enc.anchor, "%s: patrol_anchor is the encounter anchor" % id)
			if not BESPOKE_IDS.has(id):
				slots.append(t.slot_index)
				assert_eq(t.slot_count, enc.definition.member_count(), "%s: slot_count" % id)
		if not BESPOKE_IDS.has(id):
			var want: Array[int] = []
			for i: int in slots.size():
				want.append(i)
			slots.sort()
			assert_eq(slots, want, "%s: slots 0..n-1" % id)


func test_plain_encounters_carry_the_catalog_leash_and_bespoke_ones_all_default_tethers() -> void:
	var by := _by_id(_shared_hub().director)
	var fresh := EncounterTether.new()
	for id: StringName in EXPECTED_IDS:
		var enc: Encounter = by[id]
		if BESPOKE_IDS.has(id):
			assert_eq(enc.leash_radius, 0.0, "%s: instance leash 0" % id)
			assert_eq(enc.definition.track_grace, 0.0)
			assert_eq(enc.definition.search_seconds, 0.0)
			for m: Node2D in enc.live_members():
				var t := enc.tether_of(m)
				for f: String in ["leash_radius", "track_grace", "search_seconds", "reengage_notice_factor", "engage_on_spawn",
						"slot_index", "slot_count", "no_search_radius"]:
					assert_eq(t.get(f), fresh.get(f), "%s: bespoke tether %s is the default" % [id, f])
		else:
			assert_eq(enc.leash_radius, EncounterCatalog.leash_for(enc.definition.scenes()), "%s: leash_for()" % id)
			assert_between(enc.leash_radius, 1800.0, 3000.0)
			for m: Node2D in enc.live_members():
				var t := enc.tether_of(m)
				assert_eq(t.leash_radius, enc.leash_radius)
				assert_eq(t.track_grace, 2.0)
				assert_eq(t.search_seconds, 5.0)
				assert_eq(t.reengage_notice_factor, 0.5)
				assert_false(t.engage_on_spawn)
				assert_eq(t.no_search_radius, 1000.0)
	assert_eq((by[&"carrier"] as Encounter).definition.respawn_seconds, 0.0, "a boss never respawns")
	assert_eq((by[&"twin_pair"] as Encounter).definition.respawn_seconds, 150.0)
	assert_eq((by[&"swarm"] as Encounter).definition.respawn_seconds, 150.0)


# ── Row 4: engaged, unit re-engage, unit leash, home hold ───────────────────────────────────────

func test_no_encounter_is_engaged_on_frame_0_nor_after_the_first_tick() -> void:
	var built := _hub()
	var director: EncounterDirector = built.director
	for enc: Encounter in director.encounters():
		assert_false(enc.engaged(), "%s engaged on frame 0" % enc.definition.id)
	for enc: Encounter in director.encounters():
		for m: Node2D in enc.live_members():
			_tick(m as CharacterBody2D)
	director.tick(DT)
	for enc: Encounter in director.encounters():
		assert_false(enc.engaged(), "%s engaged after the first tick" % enc.definition.id)


func test_the_ram_noticing_pulls_the_support_in_the_same_director_tick() -> void:
	var built := _hub(PATROL_SEED, 0, Vector2(50000.0, 0.0))
	var director: EncounterDirector = built.director
	var enc: Encounter = _by_id(director)[&"ram_support"]
	var live := enc.live_members()
	var ram := live[0] as CharacterBody2D
	var support := live[1] as CharacterBody2D
	_tick(ram)
	_tick(support)
	director.tick(DT)
	assert_eq(_idle(support).lifecycle(), AnchorIdle.Lifecycle.IDLE)
	assert_false(enc.engaged())
	built.h.player.global_position = ram.global_position + Vector2(40.0, 0.0)
	_tick(ram)  # only the Ram sees the player
	assert_eq(_idle(ram).lifecycle(), AnchorIdle.Lifecycle.NOTICING)
	assert_eq(_idle(support).lifecycle(), AnchorIdle.Lifecycle.IDLE, "control: nothing has told the support yet")
	director.tick(DT)
	assert_eq(_idle(support).lifecycle(), AnchorIdle.Lifecycle.NOTICING, "unit re-engage: the support notices with the Ram")
	assert_true(enc.engaged())


## Two fighters (no squad, so only the encounter couples them), both fighting; one is driven past the leash.
func _leash_pair(h: RefCounted) -> Dictionary:
	var enc := Encounter.new(_def(), ANCHOR, FAR_ORIGIN)
	var a := _member(h, enc, EncounterCatalog.FIGHTER, ANCHOR, 0, 2)
	var b := _member(h, enc, EncounterCatalog.FIGHTER, ANCHOR, 1, 2)
	h.player.global_position = ANCHOR + Vector2(0.0, 20000.0)
	_tick(a)
	_tick(b)
	enc.tick(DT, _player(h))
	return {"enc": enc, "a": a, "b": b}


func test_leashing_one_fighter_leashes_the_other_with_no_flap() -> void:
	var h := _world()
	var p := _leash_pair(h)
	var enc: Encounter = p.enc
	var a: CharacterBody2D = p.a
	var b: CharacterBody2D = p.b
	_idle(a).force_combat()
	_idle(b).force_combat()
	a.global_position = ANCHOR + Vector2(LEASH + 50.0, 0.0)
	b.global_position = ANCHOR + Vector2(-300.0, 0.0)
	h.player.global_position = ANCHOR + Vector2((LEASH + 50.0) * 0.5, 0.0)  # parked between them
	_tick(a)
	assert_true(_idle(a).is_leashed())
	_tick(b)
	assert_false(_idle(b).is_leashed(), "control: b is not leashed by itself")
	enc.tick(DT, _player(h))
	assert_true(_idle(b).is_leashed(), "unit leash: the mate is ordered home")
	assert_false(enc.engaged(), "a leashed pair is not engaged")
	var entries := {a: 1, b: 1}
	var flapped := -1
	var was := {a: true, b: true}
	for i: int in 400:
		_tick(a)
		_tick(b)
		enc.tick(DT, _player(h))
		for m: CharacterBody2D in [a, b]:
			var now := _idle(m).is_leashed()
			if now and not was[m]:
				entries[m] += 1
			was[m] = now
		if enc.engaged():
			flapped = i
	assert_eq(flapped, -1, "no tick flapped back into the fight")
	assert_eq(entries[a], 1, "a entered LEASHED once")
	assert_eq(entries[b], 1, "b entered LEASHED once")
	assert_false(enc.engaged())


func test_a_member_home_early_holds_until_the_leashed_mate_is_home_then_both_notice_together() -> void:
	var h := _world()
	var p := _leash_pair(h)
	var enc: Encounter = p.enc
	var a: CharacterBody2D = p.a
	var b: CharacterBody2D = p.b
	_idle(a).force_combat()
	_idle(b).force_combat()
	a.global_position = ANCHOR + Vector2(LEASH + 50.0, 0.0)
	_tick(a)
	_tick(b)
	enc.tick(DT, _player(h))
	assert_true(_idle(a).is_leashed())
	assert_true(_idle(b).is_leashed(), "ordered home at the anchor")
	_tick(a)
	_tick(b)
	enc.tick(DT, _player(h))
	assert_eq(_idle(b).lifecycle(), AnchorIdle.Lifecycle.IDLE, "b is home at once")
	assert_true(_idle(b).hold_home, "held home while a mate is LEASHED")
	# The player parks inside b's perceive radius while a is still flying home.
	h.player.global_position = ANCHOR + Vector2(-250.0, 0.0)
	var b_trace: Array[int] = []
	var guard := 0
	while _idle(a).is_leashed() and guard < 2000:
		_tick(a)
		_tick(b)
		enc.tick(DT, _player(h))
		b_trace.append(_idle(b).lifecycle())
		guard += 1
	assert_false(_idle(a).is_leashed(), "a reached home within %d ticks" % guard)
	assert_gt(b_trace.size(), 30, "sanity: the hold was exercised")
	for i: int in b_trace.size():
		if b_trace[i] != AnchorIdle.Lifecycle.IDLE:
			assert_eq(b_trace[i], AnchorIdle.Lifecycle.IDLE, "b left IDLE at tick %d while a was LEASHED" % i)
			break
	assert_false(_idle(a).hold_home, "released the tick no member is LEASHED")
	assert_false(_idle(b).hold_home)
	h.player.global_position = ANCHOR + Vector2(-60.0, 0.0)  # inside both perceive radii
	_tick(a)
	_tick(b)
	enc.tick(DT, _player(h))
	assert_true(_idle(a).lifecycle() in [AnchorIdle.Lifecycle.NOTICING, AnchorIdle.Lifecycle.REENGAGE], "a notices")
	assert_true(_idle(b).lifecycle() in [AnchorIdle.Lifecycle.NOTICING, AnchorIdle.Lifecycle.REENGAGE], "b notices with it")


func test_hold_home_is_never_set_on_a_bespoke_member() -> void:
	var h := _world()
	var enc := Encounter.new(_def(), ANCHOR, FAR_ORIGIN)
	h.player.global_position = ANCHOR + Vector2(0.0, 20000.0)
	var fighter := _member(h, enc, EncounterCatalog.FIGHTER, ANCHOR, 0, 2)
	var carrier := _member(h, enc, EncounterCatalog.CARRIER, ANCHOR + Vector2(0.0, 400.0), 1, 2)
	var cfg: Variant = carrier.get("config")
	cfg.first_launch_delay = 1e6
	_tick(fighter)
	_tick(carrier)
	enc.tick(DT, _player(h))
	assert_not_null(_idle(carrier), "sanity: the carrier built its idle")
	_idle(fighter).force_combat()
	fighter.global_position = ANCHOR + Vector2(LEASH + 50.0, 0.0)
	_tick(fighter)
	enc.tick(DT, _player(h))
	assert_true(_idle(fighter).is_leashed())
	assert_true(_idle(fighter).hold_home, "control: the plain member is held")
	assert_false(_idle(carrier).hold_home, "the Carrier keeps its own rules")


# ── Row 5: cleanup ───────────────────────────────────────────────────────────────────────────────

func test_cleanup_frees_exactly_its_members() -> void:
	var built := _hub()
	var by := _by_id(built.director)
	var container: Node2D = built.container
	var mine := Node2D.new()  # a stand-in for a persistent mine in the container
	container.add_child(mine)
	var hazards := Node2D.new()
	hazards.name = "HazardContainer"
	built.hub.add_child(hazards)
	var wreck := Node2D.new()  # a stand-in for a wreck in the hazard container
	hazards.add_child(wreck)
	var fighters: Encounter = by[&"fighters"]
	var pair: Encounter = by[&"twin_pair"]
	var members := fighters.live_members()
	var drones := pair.live_members()
	var others: Array[Node2D] = (by[&"gatlings"] as Encounter).live_members()
	fighters.cleanup()
	pair.cleanup()
	for m: Node2D in members:
		assert_true(m.is_queued_for_deletion(), "a fighter is freed")
	for d: Node2D in drones:
		assert_true(d.is_queued_for_deletion(), "an adopted drone is freed")
	for o: Node2D in others:
		assert_false(o.is_queued_for_deletion(), "another encounter's ship survives")
	assert_false(mine.is_queued_for_deletion(), "a mine survives")
	assert_false(wreck.is_queued_for_deletion(), "a wreck survives")
	assert_eq(fighters.status, Encounter.Status.CLEANED)
	var queued := 0
	for c: Node in container.get_children():
		if c.is_queued_for_deletion() and not c is TwinLaserPairSpawn:
			queued += 1
	assert_eq(queued, 4, "nothing else in the container is touched")


# ── Row 7: seeds ─────────────────────────────────────────────────────────────────────────────────

func _signature(director: EncounterDirector) -> Array:
	var out: Array = []
	for enc: Encounter in director.encounters():
		for m: Node2D in enc.live_members():
			out.append([enc.definition.id, m.scene_file_path, m.get_node("Brain").get("rng_seed"), m.global_position])
	return out


func test_the_same_patrol_seed_gives_identical_members_and_the_encounter_seed_changes_nothing() -> void:
	var one := _signature(_shared_hub().director)
	var two := _signature(_hub(PATROL_SEED, 99).director)
	assert_eq(one.size(), 23)
	assert_eq(one, two)
	var other := _signature(_hub(PATROL_SEED + 1, 7).director)
	assert_ne(one, other, "control: a different patrol seed changes the seeds")


# ── Row 8: Assault ───────────────────────────────────────────────────────────────────────────────

## A director in [param h]'s world with one ambient encounter of two fighters; the fighters are never ticked, so their idles
## are hand-installed: A leashed, B fighting.
func _inert_world(h: RefCounted) -> Dictionary:
	var container := Node2D.new()
	container.name = "EnemyContainer"
	h.root.add_child(container)
	var director := EncounterDirector.new()
	director.manual_tick = true
	h.root.add_child(director)
	director.setup(container, h.root, FAR_ORIGIN)
	var def := _def()
	def.anchor = Vector2(640.0, 200.0)
	def.entries.append(EncounterEntry.new(load(EncounterCatalog.FIGHTER), 2, &"", 0))
	var defs: Array[EncounterDefinition] = [def]
	director.spawn_ambient(defs, 5)
	var enc := director.encounters()[0]
	var idles: Array[AnchorIdle] = []
	for m: Node2D in enc.live_members():
		m.set_physics_process(false)
		var idle := AnchorIdle.new(def.anchor, 540.0, 900.0, 0.35, 150.0)
		idle.apply_tether(enc.tether_of(m))
		idle.force_combat()
		m.get_node("Brain").set("anchor_idle", idle)
		idles.append(idle)
	idles[0].order_return()
	return {"director": director, "enc": enc, "idles": idles}


func test_in_assault_the_director_ticks_and_touches_nothing() -> void:
	var h := _world(true)
	var w := _inert_world(h)
	var director: EncounterDirector = w.director
	var enc: Encounter = w.enc
	var idles: Array = w.idles
	for i: int in 100:
		director.tick(DT)
	assert_false((idles[1] as AnchorIdle).is_leashed(), "no unit leash order")
	assert_false((idles[1] as AnchorIdle).hold_home, "no home hold")
	for m: Node2D in enc.live_members():
		m.free()
	for i: int in 100:
		director.tick(DT)
	assert_eq(enc.status, Encounter.Status.ACTIVE, "no status change")


func test_the_open_space_control_changes_the_same_state_in_one_tick() -> void:
	var h := _world()
	var w := _inert_world(h)
	var director: EncounterDirector = w.director
	var enc: Encounter = w.enc
	var idles: Array = w.idles
	director.tick(DT)
	assert_true((idles[1] as AnchorIdle).is_leashed(), "ordered home")
	assert_true((idles[1] as AnchorIdle).hold_home, "held home")
	for m: Node2D in enc.live_members():
		m.free()
	director.tick(DT)
	assert_eq(enc.status, Encounter.Status.CLEARED)


# ── Row 10: roster completeness ──────────────────────────────────────────────────────────────────

## Every ambient entry's anchor must be one `_patrol_groups()` key's anchor, and the counts must match.
func _roster_violations(defs: Array[EncounterDefinition], groups: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var entries := 0
	for def: EncounterDefinition in defs:
		for e: EncounterEntry in def.entries:
			entries += 1
			var found := false
			for label: String in groups:
				if (groups[label][0] as Vector2).distance_to(def.anchor) <= 0.01:
					found = true
			if not found:
				out.append("%s (%s) at %s is not in _patrol_groups()" % [def.id, e.scene.resource_path, def.anchor])
	if entries != groups.size():
		out.append("%d ambient entries but %d patrol groups" % [entries, groups.size()])
	return out


func test_hub_ambient_matches_the_patrol_tests_groups_and_a_synthetic_extra_is_reported() -> void:
	var built := _shared_hub()
	var patrol_test: Node = load(PATROL_TEST).new()
	var groups: Dictionary = patrol_test.call("_patrol_groups", built.hub)
	patrol_test.free()
	var defs := EncounterCatalog.hub_ambient(built.hub)
	assert_eq(groups.size(), 17)
	var clean := _roster_violations(defs, groups)
	assert_eq(clean.size(), 0, "roster: %s" % [clean])
	var extra := EncounterDefinition.new()
	extra.id = &"synthetic"
	extra.anchor = Vector2(5555.0, -5555.0)
	extra.entries.append(EncounterEntry.new(load(EncounterCatalog.FIGHTER), 1, &"", 17))
	defs.append(extra)
	var v := _roster_violations(defs, groups)
	assert_eq(v.size(), 2, "the unlisted anchor and the count are both reported: %s" % [v])


# ── Row 11: damage wiring ────────────────────────────────────────────────────────────────────────

## A member taken into an ordinary RETURNING (grace and search 0) at [param offset] from the anchor, inside 0.75 x leash.
func _returning(h: RefCounted, enc: Encounter, path: String, offset: Vector2) -> CharacterBody2D:
	h.player.global_position = ANCHOR + Vector2(0.0, 20000.0)
	var e := _member(h, enc, path, ANCHOR + offset)
	_tick(e)
	_idle(e).force_combat()
	_tick(e)
	assert_eq(_idle(e).lifecycle(), AnchorIdle.Lifecycle.RETURNING, "sanity: %s returning" % path.get_file())
	return e


func _health(e: Node) -> Health:
	return e.get("health") as Health


func test_a_health_decrease_re_engages_a_returning_member_and_a_heal_or_no_op_does_not() -> void:
	var h := _world()
	var enc := Encounter.new(_def(LEASH, 0.0, 0.0), ANCHOR, FAR_ORIGIN)
	var f := _returning(h, enc, EncounterCatalog.FIGHTER, Vector2(600.0, 0.0))
	var hp := _health(f)
	hp.set_health(hp.current_health - 20)
	assert_eq(_idle(f).lifecycle(), AnchorIdle.Lifecycle.REENGAGE, "control: a decrease re-engages")
	var g := _returning(h, enc, EncounterCatalog.FIGHTER, Vector2(-600.0, 0.0))
	assert_eq(_idle(g).lifecycle(), AnchorIdle.Lifecycle.RETURNING)
	var g_hp := _health(g)
	g_hp.set_health(g_hp.current_health)  # a no-op emit
	hp.set_health(hp.current_health + 10)  # a heal on the mate
	assert_eq(_idle(g).lifecycle(), AnchorIdle.Lifecycle.RETURNING, "neither a heal nor a no-op re-engages")
	g_hp.set_health(g_hp.current_health - 5)
	assert_eq(_idle(g).lifecycle(), AnchorIdle.Lifecycle.REENGAGE, "a decrease does")


func test_a_hit_on_one_wired_member_re_engages_the_group() -> void:
	var h := _world()
	var enc := Encounter.new(_def(LEASH, 0.0, 0.0), ANCHOR, FAR_ORIGIN)
	var a := _returning(h, enc, EncounterCatalog.FIGHTER, Vector2(600.0, 0.0))
	var b := _returning(h, enc, EncounterCatalog.FIGHTER, Vector2(-600.0, 0.0))
	_health(a).set_health(_health(a).current_health - 5)
	assert_eq(_idle(b).lifecycle(), AnchorIdle.Lifecycle.REENGAGE, "the mate answers too")


func test_a_vent_hit_on_a_heavy_gunship_re_engages_it_and_a_battery_hit_does_not() -> void:
	var h := _world()
	var enc := Encounter.new(_def(LEASH, 0.0, 0.0), ANCHOR, FAR_ORIGIN)
	var ship := _returning(h, enc, EncounterCatalog.HEAVY_GUNSHIP, Vector2(600.0, 0.0))
	var before := _health(ship).current_health
	(ship.get_node("Modules/BatteryPort/HurtBox") as HurtBox).received_damage.emit(10)
	assert_eq(_health(ship).current_health, before, "sanity: a battery has no hull share")
	assert_eq(_idle(ship).lifecycle(), AnchorIdle.Lifecycle.RETURNING, "a part hit that never reaches the root Health does nothing")
	var vent := ship.get_node("Modules/VentPort") as EnemyModule
	vent.set_vulnerable(true)
	(vent.get_node("HurtBox") as HurtBox).received_damage.emit(10)
	assert_lt(_health(ship).current_health, before, "sanity: the vent forwards to the root Health")
	assert_eq(_idle(ship).lifecycle(), AnchorIdle.Lifecycle.REENGAGE, "a vent hit re-engages the gunship")


func test_a_hit_before_the_first_tick_is_safe() -> void:
	var h := _world()
	var enc := Encounter.new(_def(LEASH, 0.0, 0.0), ANCHOR, FAR_ORIGIN)
	var f := _member(h, enc, EncounterCatalog.FIGHTER, ANCHOR)
	assert_null(_idle(f), "sanity: the idle is built lazily")
	_health(f).set_health(_health(f).current_health - 5)
	assert_null(_idle(f))
	enc.tick(DT, _player(h))
	assert_eq(enc.status, Encounter.Status.ACTIVE)


func _connected_to(hp: Health, enc: Encounter) -> bool:
	for c: Dictionary in hp.amount_changed.get_connections():
		if (c.callable as Callable).get_object() == enc:
			return true
	return false


func test_a_bespoke_member_is_never_wired() -> void:
	var h := _world()
	var enc := Encounter.new(_def(), ANCHOR, FAR_ORIGIN)
	var fighter := _member(h, enc, EncounterCatalog.FIGHTER, ANCHOR, 0, 2)
	var carrier := _member(h, enc, EncounterCatalog.CARRIER, ANCHOR + Vector2(0.0, 400.0), 1, 2)
	assert_true(_connected_to(_health(fighter), enc), "control: a plain member is wired")
	assert_false(_connected_to(_health(carrier), enc), "the Carrier is not")


# ── Row 13 (B-R3): the unit leash is edge-triggered ──────────────────────────────────────────────

## A LEASHED fighter pair: A entered LEASHED itself and B was ordered home once; then A sits at [param a_frac] x leash and B at
## [param b_frac] x leash, still LEASHED, and A takes a hit.
func _br3(h: RefCounted, a_frac: float, b_frac: float) -> Dictionary:
	var p := _leash_pair(h)
	var enc: Encounter = p.enc
	var a: CharacterBody2D = p.a
	var b: CharacterBody2D = p.b
	var sa := _spy(a)
	var sb := _spy(b)
	sa.force_combat()
	sb.force_combat()
	a.global_position = ANCHOR + Vector2(LEASH + 50.0, 0.0)
	b.global_position = ANCHOR + Vector2(-0.9 * LEASH, 0.0)
	_tick(a)
	_tick(b)
	enc.tick(DT, _player(h))
	assert_true(sa.is_leashed() and sb.is_leashed(), "sanity: the pair is LEASHED")
	assert_eq(sb.order_return_calls, 1, "b was ordered once")
	a.global_position = ANCHOR + Vector2(a_frac * LEASH, 0.0)
	b.global_position = ANCHOR + Vector2(-b_frac * LEASH, 0.0)
	h.player.global_position = a.global_position + Vector2(0.0, 250.0)
	_health(a).set_health(_health(a).current_health - 5)
	return {"enc": enc, "a": a, "b": b, "sa": sa, "sb": sb}


func test_br3_a_hit_inside_0_75_leash_re_engages_a_and_the_leashed_mate_never_pulls_it_back() -> void:
	var h := _world()
	var w := _br3(h, 0.7, 0.9)
	var sa: SpyIdle = w.sa
	var sb: SpyIdle = w.sb
	assert_eq(sa.lifecycle(), AnchorIdle.Lifecycle.REENGAGE)
	assert_true(sb.is_leashed(), "b at 0.9 x leash refuses the hit")
	var a_leashed := false
	for i: int in 60:
		_tick(w.a)
		_tick(w.b)
		(w.enc as Encounter).tick(DT, _player(h))
		a_leashed = a_leashed or sa.is_leashed()
	assert_false(a_leashed, "a is never LEASHED again while b is")
	assert_true(sa.lifecycle() in [AnchorIdle.Lifecycle.REENGAGE, AnchorIdle.Lifecycle.NOTICING, AnchorIdle.Lifecycle.VISIBLE,
			AnchorIdle.Lifecycle.FAR], "a is still engaged 60 ticks later")
	assert_true(sb.is_leashed(), "b is still LEASHED")
	assert_eq(sb.order_return_calls, 1, "b's order was issued once, on a's entry, never every tick")
	assert_eq(sa.order_return_calls, 0, "a was never ordered: b's own LEASHED entry was not an edge")


func test_br3_a_mate_inside_0_75_leash_re_engages_with_it() -> void:
	var h := _world()
	var w := _br3(h, 0.7, 0.6)
	assert_eq((w.sa as SpyIdle).lifecycle(), AnchorIdle.Lifecycle.REENGAGE)
	assert_eq((w.sb as SpyIdle).lifecycle(), AnchorIdle.Lifecycle.REENGAGE, "the group answers together")


func test_br3_a_hit_at_0_8_leash_changes_nothing() -> void:
	var h := _world()
	var w := _br3(h, 0.8, 0.9)
	assert_true((w.sa as SpyIdle).is_leashed())
	assert_true((w.sb as SpyIdle).is_leashed())
	(w.enc as Encounter).tick(DT, _player(h))
	assert_eq((w.sb as SpyIdle).order_return_calls, 1)
	assert_eq((w.sa as SpyIdle).order_return_calls, 0)

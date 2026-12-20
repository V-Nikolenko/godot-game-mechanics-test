## Formation drift, the support's idle escort and a carrier's hangar children circling and docking (Phase 14 t13, plan
## cmug256ua004pm52wdvir9jd0 §2.12 / §2.13; task cmxl2g0v902ryqs2yrh7nqt86). Intent tests, hand-ticked in the Open Space harness
## (`_physics_process` by hand, the position integrated by the test: tests/README.md, the idle-delta trap).
##
## §2.13 rows, on one shared 75 s run of a director-adopted carrier's four children (two swarm drones, two fighters) round the idle,
## moving carrier, its port hangar wrecked first: every child circles within `escort_radius` +- 40 of the carrier; at most one is
## docked (and at most one holds the claim) at a time; a dock leg starts after 3-5 laps, reaches within 24 px of the live starboard
## mouth and backs out; the dead port mouth is never used; launches and live counts are unchanged; then the carrier is freed and the
## children circle its last position.
## §2.12 rows: the FORMATION wingman of a fighter pair and of a Gatling pair stays within slot spacing + 40 px of its slot while the
## LEAD loops; the support circles its best candidate within `idle_escort_radius` +- 40 and flies its ring with none.
## Handover rows 1-3 (as t12: the profile is never ticked after NOTICING entry and the run from the moment equals the RING control's;
## no boost from NOTICING to 0.5 s into combat; |dv| per tick within the mover's rates) for the fighter pair, the Gatling pair, the
## support and a fighter child from mid-dock (mid-IN and mid-HOLD, with the claim released at NOTICING); the snapping stub fails rows
## 1 and 2 once.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const FIGHTER: PackedScene = preload("res://assault/scenes/enemies/fighter/fighter.tscn")
const GATLING: PackedScene = preload("res://assault/scenes/enemies/gatling_interceptor/gatling_interceptor.tscn")
const SUPPORT: PackedScene = preload("res://assault/scenes/enemies/support_ship/support_ship.tscn")
const BOMBER: PackedScene = preload("res://assault/scenes/enemies/bomber/bomber.tscn")

const DT := 1.0 / 60.0
const LONG_DT := 1.0 / 15.0
const ESCORT_SECONDS := 75.0
const DEAD_SECONDS := 16.0
const SETTLE_SECONDS := 5.0
const REACH_SECONDS := 30.0
const RING_TOLERANCE := 40.0
const MOUTH_REACH := 24.0
const BACKED_OUT := 100.0
const WINDOW_TICKS := 90
const DOCK_AFTER := 2.0
const COMBAT_BOOST_FREE_SECONDS := 0.5
const SEED := 5151
const ANCHOR := Vector2(6000.0, 4000.0)
const FAR := Vector2(60000.0, 60000.0)
const FAR_ORIGIN := Vector2(-100000.0, 0.0)
const PORT := &"hangar_port"
const STARBOARD := &"hangar_starboard"

var _escort: Dictionary = {}
var _worlds: Array[Node] = []


func after_all() -> void:
	for r: Node in _worlds:
		if is_instance_valid(r):
			if r.get_parent() != null:
				r.get_parent().remove_child(r)
			r.free()
	_worlds.clear()


# ── Probe profiles (t12's) ──────────────────────────────────────────────────────────────────────────

class CountingProfile extends IdleProfile:
	var calls := 0

	func _init(k: int, a: Vector2, r: float, s: float, c: float, sd: int, b: int) -> void:
		super(k, a, r, s, c, sd, b)

	func tick(delta: float, mover: EnemyMover, pos: Vector2) -> void:
		calls += 1
		super.tick(delta, mover, pos)


class SnapProfile extends CountingProfile:
	var snap := false

	func tick(delta: float, mover: EnemyMover, pos: Vector2) -> void:
		if snap:
			calls += 1
			mover.boost(Vector2.RIGHT, 500.0, 0.6)
			return
		super.tick(delta, mover, pos)


## A counting copy of [param p] (same kind, numbers, seed, host, member and slot) swapped into [param brain].
func _swap_counting(brain: EnemyBrain, snapping := false) -> CountingProfile:
	var p := brain.idle_profile
	var c: CountingProfile
	if snapping:
		c = SnapProfile.new(p.kind, p.anchor, p.radius, p.idle_speed, p.cap_speed, p._seed, p.burst)
	else:
		c = CountingProfile.new(p.kind, p.anchor, p.radius, p.idle_speed, p.cap_speed, p._seed, p.burst)
	c.escort_radius = p.escort_radius
	c.host = p.host
	c.member = p.member
	c.slot_index = p.slot_index
	c.slot_count = p.slot_count
	brain.idle_profile = c
	return c


# ── Harness ─────────────────────────────────────────────────────────────────────────────────────────

func _tick(e: Node2D, dt: float) -> void:
	if not is_instance_valid(e) or e.is_queued_for_deletion():
		return
	var before := e.global_position
	e._physics_process(dt)
	e.global_position = before + (e as CharacterBody2D).velocity * dt


func _quiet(nodes: Array) -> void:
	for n: Node in nodes:
		n.set_physics_process(false)
		n.set_process(false)
		if n is CollisionObject2D:
			(n as CollisionObject2D).collision_mask = 0


func _harness():
	var h = HARNESS.open_space()
	add_child(h.root)
	_worlds.append(h.root)
	h.player.global_position = FAR
	h.player.velocity = Vector2.ZERO
	return h


func _free_world(h) -> void:
	_worlds.erase(h.root)
	h.root.get_parent().remove_child(h.root)
	h.root.free()


## A director-owned ambient Carrier at ANCHOR, its hangars emergency-deployed: {h, carrier, kids, enc}. The children are adopted
## (so `idle_host` is the carrier) and start in COMBAT; with the player at FAR they turn for home on their first ticks.
func _carrier_world() -> Dictionary:
	var h = _harness()
	var w := _carrier_world_on(h)
	w.h = h
	return w


func _carrier_world_on(h) -> Dictionary:
	var container := Node2D.new()
	container.name = "EnemyContainer"
	h.root.add_child(container)
	var director := EncounterDirector.new()
	director.manual_tick = true
	director.dynamic_enabled = false
	h.root.add_child(director)
	director.setup(container, h.root, FAR_ORIGIN)
	var def := EncounterDefinition.new()
	def.id = &"carrier"
	def.kind = EncounterDefinition.Kind.AMBIENT
	def.anchor = ANCHOR
	def.entries.append(EncounterEntry.new(load(EncounterCatalog.CARRIER) as PackedScene, 1, &"", 0))
	var defs: Array[EncounterDefinition] = [def]
	director.spawn_ambient(defs, 7)
	var enc: Encounter = director.encounters()[0]
	var carrier: Node2D = enc.live_members()[0]
	_quiet([carrier])
	carrier.hangars().emergency_deploy()
	var kids: Array[Node2D] = []
	kids.append_array(carrier.hangars().children_of(PORT))
	kids.append_array(carrier.hangars().children_of(STARBOARD))
	_quiet(kids)
	return {"carrier": carrier, "kids": kids, "enc": enc}


func _mouth(carrier: Node2D, id: StringName) -> Vector2:
	return (carrier.modular_hull().module(id).get_node("Mouth") as Node2D).global_position


# ── The shared escort run (§2.13) ───────────────────────────────────────────────────────────────────

func _escort_run() -> Dictionary:
	if not _escort.is_empty():
		return _escort
	var w := _carrier_world()
	var carrier: Node2D = w.carrier
	var kids: Array[Node2D] = w.kids
	var out := {
		"kids": kids.size(), "hosts_ok": true, "worst_ring": 0.0, "ring_samples": 0, "max_docked": 0, "max_claims": 0,
		"legs": [], "port_used": false, "laps_ok": true, "carrier_moved": 0.0, "launches_before": [], "launches_after": [],
		"live_before": 0, "live_after": 0, "all_members": true, "all_idle_at_end": true, "kinds_ok": true,
		"dead_worst": 0.0, "dead_samples": 0, "dead_anchor_ok": true, "dead_idle": true,
	}
	for k in kids:
		if k.get_node("Brain").idle_host != carrier:
			out.hosts_ok = false
	# The port hangar dies first: its mouth must never be used.
	(carrier.modular_hull().module(PORT) as EnemyModule).destroy()
	var hangars: CarrierHangars = carrier.hangars()
	out.launches_before = [hangars.launches(PORT), hangars.launches(STARBOARD)]
	out.live_before = hangars.live_count()
	var start: Vector2 = carrier.global_position
	var settled_at := {}
	var leg := {}
	var ticks := int(ESCORT_SECONDS / LONG_DT)
	for i in ticks:
		var t := float(i) * LONG_DT
		_tick(carrier, LONG_DT)
		var docked := 0
		var claims := 0
		for k in kids:
			_tick(k, LONG_DT)
			var brain = k.get_node("Brain")
			var p: IdleProfile = brain.idle_profile
			if p == null or brain.phase != brain.Phase.IDLE:
				settled_at.erase(k)
				continue
			if p.kind != IdleProfile.Kind.ESCORT:
				out.kinds_ok = false
			if p.is_docked():
				docked += 1
			if p.is_docking():
				claims += 1
				settled_at.erase(k)
				var l: Dictionary = leg.get(k, {})
				if l.is_empty():
					l = {"min_mouth": INF, "max_out": 0.0, "held": false, "laps": p._laps_to_dock, "lap_angle": p._lap_angle}
					leg[k] = l
					if p._laps_to_dock < IdleProfile.DOCK_LAPS_MIN or p._laps_to_dock > IdleProfile.DOCK_LAPS_MAX:
						out.laps_ok = false
				var starboard := _mouth(carrier, STARBOARD)
				if k.global_position.distance_to(_mouth(carrier, PORT)) < 60.0:
					out.port_used = true
				if p.is_docked():
					l.held = true
					l.min_mouth = minf(l.min_mouth, k.global_position.distance_to(starboard))
				elif l.held:
					l.max_out = maxf(l.max_out, k.global_position.distance_to(starboard))
				continue
			if leg.has(k):
				out.legs.append(leg[k])
				leg.erase(k)
			if not settled_at.has(k):
				settled_at[k] = t
			if t - float(settled_at[k]) >= SETTLE_SECONDS:
				out.worst_ring = maxf(out.worst_ring, absf(k.global_position.distance_to(carrier.global_position) - p.escort_radius))
				out.ring_samples += 1
		out.max_docked = maxi(out.max_docked, docked)
		out.max_claims = maxi(out.max_claims, claims)
		out.carrier_moved = maxf(out.carrier_moved, carrier.global_position.distance_to(start))
	out.launches_after = [hangars.launches(PORT), hangars.launches(STARBOARD)]
	out.live_after = hangars.live_count()
	for k in kids:
		if not is_instance_valid(k) or not (w.enc as Encounter).has_member(k):
			out.all_members = false
	# The carrier dies: its children keep its last position and circle it.
	var last: Vector2 = carrier.global_position
	carrier.get_parent().remove_child(carrier)
	carrier.free()
	for i in int(DEAD_SECONDS / LONG_DT):
		for k in kids:
			_tick(k, LONG_DT)
			var brain = k.get_node("Brain")
			if brain.phase != brain.Phase.IDLE:
				out.dead_idle = false
			if brain.patrol_anchor != last:
				out.dead_anchor_ok = false
			if float(i) * LONG_DT >= SETTLE_SECONDS:
				out.dead_worst = maxf(out.dead_worst, absf(k.global_position.distance_to(last) - brain.idle_profile.escort_radius))
				out.dead_samples += 1
	_free_world(w.h)
	_escort = out
	return out


func test_adopted_hangar_children_get_their_carrier_as_idle_host() -> void:
	var r := _escort_run()
	assert_eq(r.kids, 4, "precondition: both hangars launched two")
	assert_true(r.hosts_ok, "EncounterDirector._adopt() set idle_host to the launching carrier")
	assert_true(r.kinds_ok, "every idle child flies ESCORT")


func test_children_circle_the_moving_carrier_within_escort_radius() -> void:
	var r := _escort_run()
	assert_gt(r.carrier_moved, 100.0, "the idle carrier moved (%.0f px)" % r.carrier_moved)
	assert_gt(r.ring_samples, 1000, "children were sampled on the ring")
	assert_lte(r.worst_ring, RING_TOLERANCE, "worst %.1f px off escort_radius" % r.worst_ring)


func test_at_most_one_child_is_docked_at_a_time() -> void:
	var r := _escort_run()
	assert_eq(r.max_docked, 1, "one child docked at a time (and docking happened)")
	assert_eq(r.max_claims, 1, "and at most one dock leg in flight")


func test_a_dock_leg_reaches_the_live_mouth_and_backs_out_after_three_to_five_laps() -> void:
	var r := _escort_run()
	assert_gte((r.legs as Array).size(), 1, "a dock leg was flown")
	assert_true(r.laps_ok, "every leg began after 3-5 laps")
	for l: Dictionary in r.legs:
		assert_true(l.held, "the leg held at the mouth")
		assert_lte(l.min_mouth, MOUTH_REACH, "within %.0f px of the live mouth (%.1f)" % [MOUTH_REACH, l.min_mouth])
		assert_gte(l.max_out, BACKED_OUT, "backed out (%.0f px from the mouth)" % l.max_out)
		assert_gte(float(l.lap_angle), float(l.laps) * TAU - 1e-3, "after its laps")


func test_a_dead_hangars_mouth_is_never_used() -> void:
	var r := _escort_run()
	assert_false(r.port_used, "no dock leg went near the wrecked port hangar")


func test_docking_changes_no_launch_count_or_cap() -> void:
	var r := _escort_run()
	assert_eq(r.launches_after, r.launches_before, "launches() unchanged")
	assert_eq(r.live_after, r.live_before, "live children unchanged: docking frees nothing")
	assert_true(r.all_members, "every child is alive and still a member")


func test_children_of_a_dead_carrier_circle_its_last_position() -> void:
	var r := _escort_run()
	assert_true(r.dead_idle, "they stay idle")
	assert_true(r.dead_anchor_ok, "patrol_anchor stays at the carrier's last position")
	assert_gt(r.dead_samples, 100)
	assert_lte(r.dead_worst, RING_TOLERANCE, "worst %.1f px off the ring round it" % r.dead_worst)


func test_a_launcher_without_dock_point_sets_no_idle_host() -> void:
	var w := _carrier_world()
	var enc: Encounter = w.enc
	var drone := (load(EncounterCatalog.SWARM_DRONE) as PackedScene).instantiate() as Node2D
	drone.get_node("Brain").set("start_engaged", true)
	(w.carrier as Node).get_parent().add_child(drone)
	_quiet([drone])
	drone.set_meta(&"launched_by", w.h.player)  # in no encounter, and no dock_point: not adopted through it
	EventBus.enemy_spawned_orphan.emit(drone)
	assert_false(enc.has_member(drone))
	assert_null(drone.get_node("Brain").idle_host)
	var plain := Node2D.new()
	(w.carrier as Node).get_parent().add_child(plain)
	enc.add_member(plain, EncounterTether.new(), false)
	var drone2 := (load(EncounterCatalog.SWARM_DRONE) as PackedScene).instantiate() as Node2D
	drone2.get_node("Brain").set("start_engaged", true)
	plain.get_parent().add_child(drone2)
	_quiet([drone2])
	drone2.set_meta(&"launched_by", plain)
	EventBus.enemy_spawned_orphan.emit(drone2)
	assert_true(enc.has_member(drone2), "adopted by the launcher's encounter")
	assert_null(drone2.get_node("Brain").idle_host, "a launcher that answers no dock_point is no idle host")
	_free_world(w.h)


# ── Pairs and the support (§2.12) ───────────────────────────────────────────────────────────────────

## Two ships of [param scene] in one squad round [param anchor]: [lead, wingman] by the board.
func _pair(h, scene: PackedScene, anchor: Vector2, ring: bool) -> Array:
	var squad := SquadController.new()
	var ships: Array = []
	for i in 2:
		var s := scene.instantiate() as CharacterBody2D
		s.set(&"squad", squad)
		var brain := s.get_node("Brain")
		brain.rng_seed = SEED + i
		brain.patrol_anchor = anchor
		s.global_position = anchor + Vector2(150.0, 0.0).rotated(PI * float(i))
		h.root.add_child(s)
		_quiet([s])
		if ring:
			brain.config.idle_profile = IdleProfile.Kind.RING  # the private config copy
		ships.append(s)
	if squad.role_of(ships[0]) != SquadController.Role.LEAD:
		ships.reverse()
	return ships


func _formation_row(scene: PackedScene, label: String) -> void:
	var h = _harness()
	var ships := _pair(h, scene, ANCHOR, false)
	var lead: CharacterBody2D = ships[0]
	var wing: CharacterBody2D = ships[1]
	var lead_brain = lead.get_node("Brain")
	var wing_brain = wing.get_node("Brain")
	var worst_slot := 0.0
	var worst_lead := 0.0
	var idle := true
	for i in int(REACH_SECONDS / LONG_DT):
		_tick(lead, LONG_DT)
		_tick(wing, LONG_DT)
		if lead_brain.phase != lead_brain.Phase.IDLE or wing_brain.phase != wing_brain.Phase.IDLE:
			idle = false
		if float(i) * LONG_DT < SETTLE_SECONDS:
			continue
		var wp: IdleProfile = wing_brain.idle_profile
		var rank := (wp.slot_index >> 1) + 1
		var side := 1.0 if wp.slot_index % 2 == 0 else -1.0
		var slot := lead.global_position + Vector2(-IdleProfile.FORMATION_BACK * rank, side * IdleProfile.FORMATION_SPACING * rank).rotated(wp._heading.angle())
		worst_slot = maxf(worst_slot, wing.global_position.distance_to(slot))
		worst_lead = maxf(worst_lead, lead.global_position.distance_to(ANCHOR))
	assert_true(idle, "%s: both stay idle" % label)
	assert_eq(lead_brain.idle_profile.kind, IdleProfile.Kind.LOOP, "%s: the LEAD loops" % label)
	assert_eq(wing_brain.idle_profile.kind, IdleProfile.Kind.FORMATION, "%s: the wingman flies FORMATION" % label)
	assert_eq(wing_brain.idle_profile.host, lead, "%s: on the LEAD" % label)
	assert_lte(worst_slot, IdleProfile.FORMATION_SPACING + 40.0, "%s: wingman worst %.1f px off its slot" % [label, worst_slot])
	assert_lte(worst_lead, (lead_brain.config.idle_radius as float) + 30.0, "%s: the LEAD's loop stays in reach (%.1f)" % [label, worst_lead])
	_free_world(h)


func test_the_fighter_wingman_holds_its_formation_slot_while_the_lead_loops() -> void:
	_formation_row(FIGHTER, "fighter")


func test_the_gatling_wingman_holds_its_formation_slot_while_the_lead_loops() -> void:
	_formation_row(GATLING, "gatling")


func test_a_solo_fighter_loops_and_a_ring_config_keeps_the_ring_line() -> void:
	var h = _harness()
	var solo := FIGHTER.instantiate() as CharacterBody2D
	solo.get_node("Brain").rng_seed = SEED
	solo.get_node("Brain").patrol_anchor = ANCHOR
	solo.global_position = ANCHOR
	h.root.add_child(solo)
	_quiet([solo])
	_tick(solo, DT)
	assert_eq(solo.get_node("Brain").idle_profile.kind, IdleProfile.Kind.LOOP, "a fighter with no squad loops")
	var ringed := _pair(h, FIGHTER, ANCHOR + Vector2(2000.0, 0.0), true)
	_tick(ringed[0], DT)
	_tick(ringed[1], DT)
	assert_null(ringed[0].get_node("Brain").idle_profile, "RING builds no profile")
	assert_null(ringed[1].get_node("Brain").idle_profile)
	_free_world(h)


## A support and a bomber (its candidate) sharing [param anchor]; with [param ally] false the support is alone.
func _support_world(h, ring: bool, ally := true) -> Array:
	var ships: Array = []
	var support := SUPPORT.instantiate() as CharacterBody2D
	support.get_node("Brain").rng_seed = SEED
	support.get_node("Brain").patrol_anchor = ANCHOR
	support.global_position = ANCHOR + Vector2(150.0, 0.0)
	h.root.add_child(support)
	_quiet([support])
	if ring:
		support.get_node("Brain").config.idle_profile = IdleProfile.Kind.RING
	ships.append(support)
	if ally:
		var bomber := BOMBER.instantiate() as CharacterBody2D
		bomber.get_node("Brain").rng_seed = SEED + 1
		bomber.get_node("Brain").patrol_anchor = ANCHOR
		bomber.global_position = ANCHOR + Vector2(-150.0, 0.0)
		h.root.add_child(bomber)
		_quiet([bomber])
		ships.append(bomber)
	return ships


func test_the_support_circles_its_best_candidate_within_its_escort_radius() -> void:
	var h = _harness()
	var ships := _support_world(h, false)
	var support: CharacterBody2D = ships[0]
	var bomber: CharacterBody2D = ships[1]
	var brain: SupportShipBrain = support.get_node("Brain")
	var worst := 0.0
	for i in int(REACH_SECONDS / LONG_DT):
		_tick(support, LONG_DT)
		_tick(bomber, LONG_DT)
		assert_eq(brain.phase, brain.Phase.IDLE)
		if float(i) * LONG_DT >= SETTLE_SECONDS:
			worst = maxf(worst, absf(support.global_position.distance_to(bomber.global_position) - brain.config.idle_escort_radius))
	assert_eq(brain.idle_profile.kind, IdleProfile.Kind.ESCORT)
	assert_eq(brain.idle_profile.host, bomber, "the host is best_candidate()")
	assert_null(brain.ward, "no ward taken")
	assert_false(bomber.has_meta(SupportShipBrain.CLAIM_META), "and no claim on the host")
	assert_lte(worst, RING_TOLERANCE, "worst %.1f px off idle_escort_radius" % worst)
	_free_world(h)


func test_a_support_with_no_candidate_flies_its_ring_line() -> void:
	var h = _harness()
	var alone: CharacterBody2D = _support_world(h, false, false)[0]
	var ring: CharacterBody2D = _support_world(h, true, false)[0]
	ring.global_position = alone.global_position
	for i in 120:
		_tick(alone, DT)
		_tick(ring, DT)
		assert_eq(alone.velocity, ring.velocity, "the same ring line as a RING config")
	assert_null(alone.get_node("Brain").idle_profile, "no host: no profile built")
	_free_world(h)


# ── Handover rows 1-3 (§2.12) ───────────────────────────────────────────────────────────────────────

## One handover run. [param build] (h, ring) -> {ships, watched, players: [ships ticked], brains: [brains watched]}. Profile run: ticks
## until [param moment] holds (a Callable over the watched brains); control (RING): the same tick count, then the profile run's ship
## states. Then the player comes within perceive range of the first watched ship and `WINDOW_TICKS` are recorded.
func _handover(build: Callable, moment: Callable, profile_run: bool, state: Dictionary, snapping := false) -> Dictionary:
	var h = _harness()
	var world: Dictionary = build.call(h, not profile_run)
	var ticked: Array = world.ticked
	var watched: Array = world.watched
	var brains: Array = []
	for s in watched:
		brains.append(s.get_node("Brain"))
	for s in ticked:
		_tick(s, DT)
	var ticks := 1
	var counting: Array = []
	if profile_run:
		for b in brains:
			counting.append(_swap_counting(b, snapping) if b.idle_profile != null else null)
		while not moment.call(world, counting):
			assert_lt(ticks, 3000, "the moment came")
			if ticks >= 3000:
				break
			for s in ticked:
				_tick(s, DT)
			ticks += 1
	else:
		for _i in int(state.ticks) - ticks:
			for s in ticked:
				_tick(s, DT)
		for i in ticked.size():
			var st: Dictionary = state.ships[i]
			ticked[i].global_position = st.pos
			ticked[i].velocity = st.vel
			ticked[i].transform = st.xform  # the whole matrix: a rotation written back rebuilds it, off by an ulp
	var out := {"ticks": ticks, "ships": [], "claim_before": false, "claim_after": false, "claim_checked": false}
	for s in ticked:
		out.ships.append({"pos": s.global_position, "vel": s.velocity, "xform": s.transform})
	if world.has("carrier"):
		out.claim_before = world.carrier.docked_member() == watched[0]
	var first: Node2D = watched[0]
	h.player.global_position = first.global_position + Vector2((brains[0].config.perceive_radius as float) * 0.5, 0.0)
	var recs: Array = []
	for b in brains:
		recs.append({"phases": [], "vel": [], "boosting": [], "calls": [], "calls_before": [], "excess": [], "noticing": -1, "combat": -1})
	var prev: Array = []
	for s in watched:
		prev.append(s.velocity)
	var leaked := false
	for i in WINDOW_TICKS:
		for j in brains.size():
			recs[j].calls_before.append(counting[j].calls if profile_run and counting[j] != null else 0)
		for s in ticked:
			_tick(s, DT)
		for j in brains.size():
			var b = brains[j]
			var r: Dictionary = recs[j]
			var c: CountingProfile = counting[j] if profile_run else null
			if snapping and j == 0 and b.phase == b.Phase.NOTICING and not leaked:
				leaked = true
				(c as SnapProfile).snap = true
				c.tick(DT, b.mover, watched[0].global_position)
			if r.noticing < 0 and b.phase == b.Phase.NOTICING:
				r.noticing = i
			var calm: bool = b.phase == b.Phase.IDLE or b.phase == b.Phase.NOTICING or b.phase == b.Phase.RETURNING
			if r.noticing >= 0 and r.combat < 0 and not calm:
				r.combat = i
			r.phases.append(b.phase)
			r.vel.append(watched[j].velocity)
			r.boosting.append(b.mover.is_boosting())
			r.calls.append(c.calls if c != null else 0)
			var rate := maxf(b.mover.acceleration, b.mover.braking)
			r.excess.append((watched[j].velocity - prev[j]).length() - rate * DT)
			prev[j] = watched[j].velocity
		if world.has("carrier") and not out.claim_checked and recs[0].noticing >= 0:
			out.claim_after = world.carrier.docked_member() == null
			out.claim_checked = true
	for j in brains.size():
		recs[j].rng_next = (brains[j] as EnemyBrain).rng.randi()
	out.recs = recs
	_free_world(h)
	return out


func _profile_stopped(r: Dictionary) -> bool:
	if r.noticing < 0:
		return false
	var at: int = r.calls_before[r.noticing]
	for i in range(r.noticing, WINDOW_TICKS):
		if r.calls[i] != at:
			return false
	return true


func _boost_free(r: Dictionary) -> bool:
	if r.noticing < 0 or r.combat < 0:
		return false
	for i in range(r.noticing, mini(r.combat + int(COMBAT_BOOST_FREE_SECONDS / DT), WINDOW_TICKS - 1) + 1):
		if r.boosting[i]:
			return false
	return true


func _dv_within_rate(r: Dictionary) -> bool:
	if r.combat < 0:
		return false
	for i in range(0, mini(r.combat + int(COMBAT_BOOST_FREE_SECONDS / DT), WINDOW_TICKS - 1) + 1):
		if r.excess[i] > 1e-3:
			return false
	return true


func _handover_rows(label: String, build: Callable, moment: Callable) -> Dictionary:
	var run := _handover(build, moment, true, {})
	var control := _handover(build, moment, false, {"ticks": run.ticks, "ships": run.ships})
	for j in (run.recs as Array).size():
		var r: Dictionary = run.recs[j]
		var c: Dictionary = control.recs[j]
		var who := "%s ship %d" % [label, j]
		assert_true(_profile_stopped(r), "%s: the profile is never ticked after NOTICING entry" % who)
		assert_gte(r.combat, 0, "%s: the fight began" % who)
		assert_eq(r.phases, c.phases, "%s: same phases as the RING control" % who)
		assert_eq(r.vel, c.vel, "%s: the combat requests equal the RING control's" % who)
		assert_eq(r.rng_next, c.rng_next, "%s: the brain rng did not move" % who)
		assert_true(_boost_free(r), "%s: no boost from NOTICING to 0.5 s into combat" % who)
		assert_true(_dv_within_rate(r), "%s: |dv| per tick within max(acceleration, braking) x delta + 1e-3" % who)
	return run


func _build_pair(scene: PackedScene) -> Callable:
	return func(h, ring: bool) -> Dictionary:
		var ships := _pair(h, scene, ANCHOR, ring)
		return {"ticked": ships, "watched": ships}


func _at(seconds: float, extra := Callable()) -> Callable:
	return func(_world: Dictionary, counting: Array) -> bool:
		if counting.is_empty() or counting[0] == null or float(counting[0].calls) * DT < seconds:
			return false
		return not extra.is_valid() or extra.call(counting[0])


func test_the_fighter_pair_hands_over_from_two_moments() -> void:
	_handover_rows("fighter pair mid-loop", _build_pair(FIGHTER), _at(2.0))
	_handover_rows("fighter pair loop end", _build_pair(FIGHTER), _at(2.0, func(p: IdleProfile) -> bool: return cos(2.0 * p._theta) > 0.9))


func test_the_gatling_pair_hands_over() -> void:
	_handover_rows("gatling pair", _build_pair(GATLING), _at(2.5))


func test_the_support_hands_over_from_its_escort() -> void:
	var build := func(h, ring: bool) -> Dictionary:
		var ships := _support_world(h, ring)
		return {"ticked": ships, "watched": [ships[0]]}
	_handover_rows("support escort", build, _at(3.0))


## A fighter child of a stationary (unticked) carrier: only it is ticked; it goes home, idles, and docks at once (`dock_now()`).
func _build_dock_child(h, ring: bool) -> Dictionary:
	var w := _carrier_world_on(h)
	var fighter: Node2D = (w.carrier as Node).hangars().children_of(STARBOARD)[0]
	if ring:
		fighter.get_node("Brain").config.idle_profile = IdleProfile.Kind.RING
	return {"ticked": [fighter], "watched": [fighter], "carrier": w.carrier}


## The moment: the child has idled `DOCK_AFTER` s on the escort ring (its launch boost long over), was then sent to dock
## (`dock_now()`), and has been in IN (or HOLD) for at least 0.3 s.
func _dock_moment(in_hold: bool) -> Callable:
	return func(world: Dictionary, counting: Array) -> bool:
		var brain = world.watched[0].get_node("Brain")
		if brain.phase != brain.Phase.IDLE or brain.idle_profile == null:
			return false
		if counting.is_empty() or counting[0] == null:
			# The profile is built on the first IDLE tick: the counting copy goes in then.
			counting.clear()
			counting.append(_swap_counting(brain))
			return false
		var p: IdleProfile = counting[0]
		if not world.get("sent", false):
			if float(p.calls) * DT >= DOCK_AFTER:
				world.sent = true
				p.dock_now()
			return false
		var state := IdleProfile.Dock.HOLD if in_hold else IdleProfile.Dock.IN
		return p._dock == state and p._dock_time >= 0.3


func test_a_fighter_child_hands_over_from_mid_dock_and_releases_the_claim() -> void:
	for in_hold in [false, true]:
		var label := "dock child mid-%s" % ("HOLD" if in_hold else "IN")
		var run := _handover_rows(label, _build_dock_child, _dock_moment(in_hold))
		assert_true(run.claim_before, "%s: the child held the dock claim at the moment" % label)
		assert_true(run.claim_checked, "%s: NOTICING came" % label)
		assert_true(run.claim_after, "%s: the claim is released at NOTICING entry" % label)


func test_a_snapping_profile_fails_rows_1_and_2() -> void:
	var snap := _handover(_build_pair(FIGHTER), _at(2.0), true, {}, true)
	assert_false(_profile_stopped(snap.recs[0]), "a profile still ticked in NOTICING is caught by row 1")
	assert_false(_boost_free(snap.recs[0]), "a snap in the handover is caught by row 2")

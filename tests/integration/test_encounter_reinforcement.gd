extends GutTest
## The strike group's carrier reinforcement (Phase 14 t10, docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md §2.10).
##
## When a strike group's formation breaks (its support dies), `EncounterDirector._tick_reinforcements()` asks `request_reinforcement()` in the same
## tick the break is flushed; one Carrier is placed 1200-1600 px from the player on the course, joins the encounter (its `comms`, capture) and is
## already fighting (`start_engaged`, SCREEN on its first tick, no `anchor_idle`). It arrives and launches on `carrier_config.tres`'s schedule (port
## 3.8 s, starboard 7.8 s after spawn) and, being handed the channel after the break was flushed, reads no history: t8's FORMATION_BROKEN
## reaction does not pull its first launch forward.
##
## Hand-ticked at 1/60 (the carrier by `_tick`, the director by `tick()`), stationary player; members of the group are stubs with a `Health`, a `died`
## signal and a brain answering `comms_kind()` (the sensing rows' shape), parked. Nothing here was play-tested.

const HARNESS := preload("res://tests/helpers/enemy_ai_harness.gd")
const SHIPPED: CarrierConfig = preload("res://assault/scenes/enemies/carrier/carrier_config.tres")  # read only
const Door := CarrierHangars.Door
const T := SquadComms.Type

const DT := 1.0 / 60.0
const PLAYER_POS := Vector2(3000.0, 0.0)
const PORT := &"hangar_port"
const STARBOARD := &"hangar_starboard"
const CARRIER_PATH := "res://assault/scenes/enemies/carrier/carrier.tscn"
## The carrier's own numbers (`carrier_config.tres`): `max_speed` 70, `acceleration` 40 -> 70 / (2 x 40) = 0.875 s of ramp.
const SPEED := 70.0
const RAMP := 0.875
const BAND_FAR := 950.0

var _roots: Array[Node] = []


class Stub extends Node2D:
	signal died
	var counts_toward_wave_clear := true
	var health := Health.new()
	var config := ShipConfig.new()

	func _init(kind: StringName = &"", threat: int = 0) -> void:
		config.threat_cost = threat
		health.max_health = 60
		health.current_health = 60
		health.name = "Health"
		add_child(health)
		var b := KindBrain.new()
		b.kind = kind
		b.name = "Brain"
		add_child(b)


class KindBrain extends EnemyBrain:
	var kind: StringName = &""

	func comms_kind() -> StringName:
		return kind


func after_each() -> void:
	for r: Node in _roots:
		if is_instance_valid(r):
			if r.get_parent() != null:
				r.get_parent().remove_child(r)
			r.free()
	_roots.clear()


# ── Worlds ───────────────────────────────────────────────────────────────────────────────────────

func _world(assault: bool = false, comms_enabled: bool = true, allowance: int = 16) -> Dictionary:
	var h: RefCounted = HARNESS.assault() if assault else HARNESS.open_space()
	add_child(h.root)
	_roots.append(h.root)
	h.player.global_position = PLAYER_POS
	h.player.velocity = Vector2.ZERO
	var container := Node2D.new()
	container.name = "EnemyContainer"
	h.root.add_child(container)
	var director := EncounterDirector.new()
	director.manual_tick = true
	director.dynamic_enabled = false
	director.encounter_seed = 11
	director.comms_enabled = comms_enabled
	director.reinforcement_allowance = allowance
	h.root.add_child(director)
	director.setup(container, h.root)
	return {"h": h, "container": container, "director": director}


## A DYNAMIC group of stubs (a fighter pair, a bomber carrying [param threat] and a support), engaged by proximity, its definition's reinforcement
## [param reinforcement]. The director has ticked once, so the encounter has seen the player.
func _group(w: Dictionary, reinforcement: EncounterDefinition, threat: int = 4) -> Dictionary:
	var def := EncounterDefinition.new()
	def.id = &"strike_stub"
	def.kind = EncounterDefinition.Kind.DYNAMIC
	def.leash_radius = 3000.0
	def.reinforcement = reinforcement
	var enc: Encounter = w.director.spawn_at(def, PLAYER_POS + Vector2(0.0, -1400.0))
	var support := Stub.new(&"support", 0)
	support.counts_toward_wave_clear = false
	var members: Array[Stub] = [support, Stub.new(&"fighter", 0), Stub.new(&"fighter", 0), Stub.new(&"bomber", threat)]
	for s: Stub in members:
		s.position = PLAYER_POS + Vector2(200.0, 0.0)
		w.h.root.add_child(s)
		enc.add_member(s, EncounterTether.new(), false)
	w.director.tick(DT)
	return {"enc": enc, "support": support, "members": members}


func _break(g: Dictionary) -> void:
	(g.support as Stub).died.emit()
	(g.support as Stub).queue_free()


func _carriers(w: Dictionary) -> Array[Carrier]:
	var out: Array[Carrier] = []
	for c: Node in w.container.get_children():
		if c is Carrier and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _tick(c: Carrier) -> void:
	var before := c.global_position
	c._physics_process(DT)
	c.global_position = before + c.velocity * DT


func _ticks(seconds: float) -> int:
	return int(round(seconds / DT))


## A tick index within one of `seconds` at the carrier's own clock (its first `_physics_process` is tick 0, ending at DT).
func _near_tick(actual: int, seconds: float) -> bool:
	return absi(actual - (_ticks(seconds) - 1)) <= 1


func _spawned_carrier(w: Dictionary, g: Dictionary) -> Carrier:
	_break(g)
	w.director.tick(DT)
	var cs := _carriers(w)
	assert_eq(cs.size(), 1, "one carrier spawned in the break's director tick")
	if cs.is_empty():
		return null
	cs[0].set_physics_process(false)
	return cs[0]


func _door_log(c: Carrier, clock: Array[int]) -> Array:
	var log: Array = []
	c.hangars().door_changed.connect(func(id: StringName, d: int) -> void: log.append([id, d, clock[0]]))
	return log


func _door_tick(log: Array, id: StringName, d: int) -> int:
	for e: Array in log:
		if e[0] == id and e[1] == d:
			return e[2]
	return -1


# ── The data ─────────────────────────────────────────────────────────────────────────────────────

func test_the_strike_group_carries_the_carrier_reinforcement_and_nothing_else_does() -> void:
	var defs := EncounterCatalog.hub_dynamic()
	for d: EncounterDefinition in defs:
		if d.id == &"strike_group":
			assert_not_null(d.reinforcement, "the strike group summons")
		else:
			assert_null(d.reinforcement, "%s summons nothing" % d.id)
		assert_ne(d.id, &"carrier_reinforcement", "the reinforcement is never rolled")
		assert_false(d.start_engaged, "%s: its own members are placed inbound, not engaged" % d.id)
		assert_eq(d.max_from_player, 0.0)
	var r := EncounterCatalog.carrier_reinforcement()
	assert_eq(r.kind, EncounterDefinition.Kind.DYNAMIC)
	assert_eq(r.anchor_rule, SpawnPlacement.RelativeTo.OUTSIDE_VIEW)
	assert_eq(r.anchor_distance, 1300.0)
	assert_eq(r.anchor_spread_deg, 120.0)
	assert_eq(r.max_from_player, 1600.0)
	assert_true(r.start_engaged)
	assert_eq(r.threat(), 16)
	assert_eq(r.member_count(), 1)
	assert_eq(r.entries[0].scene.resource_path, CARRIER_PATH)


# ── The request ──────────────────────────────────────────────────────────────────────────────────

func test_the_support_kill_summons_one_carrier_in_the_same_director_tick() -> void:
	var w := _world()
	var g := _group(w, EncounterCatalog.carrier_reinforcement())
	var enc: Encounter = g.enc
	for i in 5:
		w.director.tick(DT)
	assert_true(_carriers(w).is_empty(), "no carrier while the formation holds")
	assert_false(enc.reinforced)
	_break(g)
	assert_true(enc.comms.formation_broken, "the kill broke the formation")
	assert_true(_carriers(w).is_empty(), "nothing yet: the director has not ticked")
	w.director.tick(DT)
	var cs := _carriers(w)
	assert_eq(cs.size(), 1, "the request ran in the director tick that flushed the break")
	assert_true(enc.reinforced)
	var c := cs[0]
	var d := c.global_position.distance_to(PLAYER_POS)
	assert_between(d, 1200.0, 1600.0, "placed 1200-1600 px from the player")
	assert_true(enc.has_member(c), "a member of the summoning encounter")
	assert_same(w.director.encounter_of(c), enc)
	var brain := c.get_node("Brain") as CarrierBrain
	assert_same(brain.comms, enc.comms, "on the same channel")
	assert_true(brain.start_engaged)
	assert_eq(brain.patrol_anchor, c.global_position, "its anchor is its own spawn point")
	c.set_physics_process(false)
	_tick(c)
	assert_eq(brain.phase, CarrierBrain.Phase.SCREEN, "SCREEN on its first tick")
	assert_null(brain.anchor_idle, "no idle helper: it never idles")


func test_the_real_strike_group_summons_its_carrier_when_the_support_dies() -> void:
	var w := _world()
	var def: EncounterDefinition = null
	for d: EncounterDefinition in EncounterCatalog.hub_dynamic():
		if d.id == &"strike_group":
			def = d
	assert_eq(w.director.try_spawn(def), EncounterDirector.SpawnResult.SPAWNED)
	var encs: Array[Encounter] = w.director.encounters()
	var enc: Encounter = encs[encs.size() - 1]
	var support: BaseEnemy = null
	for m: Node2D in enc.live_members():
		m.set_physics_process(false)
		if m.scene_file_path.ends_with("support_ship.tscn"):
			support = m as BaseEnemy
	assert_not_null(support)
	w.director.tick(DT)
	assert_true(_carriers(w).is_empty())
	support.health.decrease(support.health.current_health)
	assert_true(enc.comms.formation_broken)
	w.director.tick(DT)
	var cs := _carriers(w)
	assert_eq(cs.size(), 1, "the real group's support kill summons the carrier")
	if cs.size() == 1:
		assert_true(enc.has_member(cs[0]))
		assert_between(cs[0].global_position.distance_to(PLAYER_POS), 1200.0, 1600.0)


# ── Arrival and launch ───────────────────────────────────────────────────────────────────────────

func test_the_carrier_arrives_and_launches_on_its_schedule() -> void:
	var w := _world()
	var g := _group(w, EncounterCatalog.carrier_reinforcement())
	var enc: Encounter = g.enc
	var c := _spawned_carrier(w, g)
	if c == null:
		return
	var d0 := c.global_position.distance_to(PLAYER_POS)
	var clock: Array[int] = [0]
	var log := _door_log(c, clock)
	var bound := (d0 - BAND_FAR) / SPEED + RAMP + 1.0
	var prev := d0
	var arrived := -1
	var monotonic := true
	var children: Array = []
	c.hangars().launched.connect(func(id: StringName, out: Array) -> void: children.append([id, out]))
	for i in _ticks(8.5):
		clock[0] = i
		_tick(c)
		var d := c.global_position.distance_to(PLAYER_POS)
		if arrived < 0:
			if d > prev + 1e-3:
				monotonic = false
			if d <= BAND_FAR:
				arrived = i
		prev = d
	assert_true(monotonic, "its distance to a stationary player only falls until it is in the band")
	assert_gte(arrived, 0, "it reached 950 px")
	assert_lte(float(arrived + 1) * DT, bound, "in (D - 950) / 70 + 0.875 + 1 s (D = %.0f)" % d0)
	var port_open := _door_tick(log, PORT, Door.OPENING)
	assert_true(_near_tick(port_open, SHIPPED.first_launch_delay), "the port doors open at 3.0 s, not on its first tick (tick %d)" % port_open)
	assert_true(_near_tick(_door_tick(log, PORT, Door.LAUNCH), 3.8), "port LAUNCH at 3.8 s (tick %d)" % _door_tick(log, PORT, Door.LAUNCH))
	assert_true(_near_tick(_door_tick(log, STARBOARD, Door.LAUNCH), 7.8), "starboard LAUNCH at 7.8 s (tick %d)" % _door_tick(log, STARBOARD, Door.LAUNCH))
	assert_eq(children.size(), 2, "one launch per hangar")
	for entry: Array in children:
		assert_eq((entry[1] as Array).size(), 2, "a pair")
		for kid: Node in entry[1]:
			assert_true(enc.has_member(kid as Node2D), "%s: a member of the summoning encounter" % kid.name)
			assert_same(kid.get_node("Brain").get("comms"), enc.comms, "%s: on its channel" % kid.name)
	assert_eq(children[0][0], PORT)


# ── Not summoned early ───────────────────────────────────────────────────────────────────────────

func test_the_reinforcement_carrier_reads_no_history() -> void:
	var w := _world()
	var g := _group(w, EncounterCatalog.carrier_reinforcement())
	var enc: Encounter = g.enc
	var seq_before := enc.comms.last_seq
	var c := _spawned_carrier(w, g)
	if c == null:
		return
	var brain := c.get_node("Brain") as CarrierBrain
	var broken := enc.comms.unread(T.FORMATION_BROKEN, -1, 0)
	assert_eq(broken.size(), 1, "the summoning message is live on the channel")
	assert_gt(brain._comms_floor, seq_before, "the carrier's read floor is past what was posted before the kill")
	assert_gte(brain._comms_floor, (broken[0] as SquadComms.Message).seq, "at or past the FORMATION_BROKEN that summoned it")
	assert_true(brain.inbox(T.FORMATION_BROKEN).is_empty(), "its inbox holds no FORMATION_BROKEN on its first tick")
	var clock: Array[int] = [0]
	var log := _door_log(c, clock)
	for i in _ticks(2.9):
		clock[0] = i
		_tick(c)
	assert_eq(_door_tick(log, PORT, Door.OPENING), -1, "the port doors are shut at 2.9 s: nothing pulled the launch forward")
	assert_eq(c.hangars().door(PORT), Door.CLOSED)


func test_control_a_carrier_with_its_read_floor_at_zero_opens_its_doors_at_once() -> void:
	var w := _world()
	var g := _group(w, EncounterCatalog.carrier_reinforcement())
	var c := _spawned_carrier(w, g)
	if c == null:
		return
	var brain := c.get_node("Brain") as CarrierBrain
	brain._comms_floor = 0
	var clock: Array[int] = [0]
	var log := _door_log(c, clock)
	for i in 4:
		clock[0] = i
		_tick(c)
	var opened := _door_tick(log, PORT, Door.OPENING)
	assert_true(opened >= 0 and opened <= 2, "the history it should not read pulls the port hangar forward (tick %d)" % opened)


# ── Never a second, and the refusals ─────────────────────────────────────────────────────────────

func test_never_a_second_carrier() -> void:
	var w := _world()
	var g := _group(w, EncounterCatalog.carrier_reinforcement())
	var enc: Encounter = g.enc
	var c := _spawned_carrier(w, g)
	if c == null:
		return
	assert_eq(w.director.request_reinforcement(enc), EncounterDirector.SpawnResult.ALREADY_REINFORCED)
	for i in 60:
		w.director.tick(DT)
	assert_eq(_carriers(w).size(), 1, "still one")
	c.free()
	for i in 60:
		w.director.tick(DT)
	assert_true(_carriers(w).is_empty(), "and none after it is gone")
	assert_eq(w.director.request_reinforcement(enc), EncounterDirector.SpawnResult.ALREADY_REINFORCED)


func test_a_live_carrier_refuses_with_type_cap_retried_every_5_s_and_abandoned_after_30_s() -> void:
	var w := _world()
	w.director.difficulty_budget = 100
	var convoy: EncounterDefinition = null
	for d: EncounterDefinition in EncounterCatalog.hub_dynamic():
		if d.id == &"convoy":
			convoy = d
	assert_eq(w.director.try_spawn(convoy), EncounterDirector.SpawnResult.SPAWNED)
	var cenc: Encounter = w.director.encounters()[0]
	for m: Node2D in cenc.live_members():
		m.set_physics_process(false)
	var convoy_carrier: Node2D = null
	for m: Node2D in cenc.live_members():
		if m.scene_file_path == CARRIER_PATH:
			convoy_carrier = m
	assert_not_null(convoy_carrier)
	var g := _group(w, EncounterCatalog.carrier_reinforcement())
	var enc: Encounter = g.enc
	_break(g)
	w.director.tick(DT)
	assert_eq(_carriers(w).size(), 1, "only the convoy's carrier: refused")
	assert_false(enc.reinforced)
	assert_eq(w.director.request_reinforcement(enc), EncounterDirector.SpawnResult.TYPE_CAP)
	assert_almost_eq(enc.reinforce_retry, EncounterDirector.RETRY_SECONDS, 0.05, "retry armed at 5 s")
	# The cap lifts at 2 s: the next attempt is at 5 s, not before.
	var freed := false
	var spawned_at := -1.0
	for i in _ticks(6.0):
		if not freed and float(i) * DT >= 2.0:
			convoy_carrier.queue_free()
			freed = true
		w.director.tick(DT)
		if enc.reinforced:
			spawned_at = float(i + 1) * DT
			break
	assert_true(enc.reinforced, "retried and summoned once the cap lifted")
	assert_between(spawned_at, 4.9, 5.2, "on the 5 s retry, not as soon as the cap lifted (%.3f s)" % spawned_at)

	# Abandoned: the same refusal, with the window run out before the cap lifts.
	var w2 := _world()
	w2.director.difficulty_budget = 100
	assert_eq(w2.director.try_spawn(convoy), EncounterDirector.SpawnResult.SPAWNED)
	var cenc2: Encounter = w2.director.encounters()[0]
	for m: Node2D in cenc2.live_members():
		m.set_physics_process(false)
	var g2 := _group(w2, EncounterCatalog.carrier_reinforcement())
	var enc2: Encounter = g2.enc
	_break(g2)
	w2.director.tick(DT)
	assert_false(enc2.reinforced)
	enc2.age = enc2.broken_at + EncounterDirector.REINFORCEMENT_WINDOW - 0.01
	for m: Node2D in cenc2.live_members():
		if m.scene_file_path == CARRIER_PATH:
			m.queue_free()
	for i in _ticks(6.0):
		w2.director.tick(DT)
	assert_false(enc2.reinforced, "30 s after the break the request is abandoned even though nothing refuses it any more")
	assert_true(_carriers(w2).is_empty())


func test_threat_refuses_over_the_budget_plus_the_allowance_and_accepts_the_exact_boundary() -> void:
	# Budget 30, allowance 0: the carrier's 16 fits beside a group of threat 14 and not beside 15.
	for case: Array in [[14, EncounterDirector.SpawnResult.SPAWNED], [15, EncounterDirector.SpawnResult.THREAT]]:
		var w := _world(false, true, 0)
		var g := _group(w, EncounterCatalog.carrier_reinforcement(), case[0])
		var enc: Encounter = g.enc
		assert_eq(w.director.engaged_threat() + w.director.dynamic_threat_not_engaged(), case[0], "the group's threat is what the case says")
		_break(g)
		assert_eq(w.director.request_reinforcement(enc), case[1], "group threat %d + 16 against 30 + 0" % case[0])
		assert_eq(enc.reinforced, case[1] == EncounterDirector.SpawnResult.SPAWNED)
	# The default allowance (16) takes the heavier group.
	var w2 := _world()
	var g2 := _group(w2, EncounterCatalog.carrier_reinforcement(), 15)
	_break(g2)
	assert_eq(w2.director.request_reinforcement(g2.enc), EncounterDirector.SpawnResult.SPAWNED)


func test_the_other_refusals_change_nothing() -> void:
	var w := _world()
	var g := _group(w, EncounterCatalog.carrier_reinforcement())
	var enc: Encounter = g.enc
	_break(g)
	w.director.max_dynamic_members = 1
	assert_eq(w.director.request_reinforcement(enc), EncounterDirector.SpawnResult.LIVE_CAP)
	w.director.max_dynamic_members = 12
	w.director.sector_radius = 100.0
	assert_eq(w.director.request_reinforcement(enc), EncounterDirector.SpawnResult.NO_PLACEMENT)
	w.director.sector_radius = 6000.0
	w.h.player.remove_from_group(&"player")
	assert_eq(w.director.request_reinforcement(enc), EncounterDirector.SpawnResult.NO_PLAYER)
	w.h.player.add_to_group(&"player")
	assert_false(enc.reinforced)
	assert_true(_carriers(w).is_empty(), "no refusal spawned anything")
	assert_eq(w.director.request_reinforcement(enc), EncounterDirector.SpawnResult.SPAWNED, "and the request still goes through afterwards")


func test_no_request_without_a_reinforcement_or_without_a_channel() -> void:
	var w := _world()
	var g := _group(w, null)
	_break(g)
	for i in 30:
		w.director.tick(DT)
	assert_true(_carriers(w).is_empty(), "a definition without a reinforcement never asks")
	assert_false((g.enc as Encounter).reinforced)

	var w2 := _world(false, false)
	var g2 := _group(w2, EncounterCatalog.carrier_reinforcement())
	assert_null((g2.enc as Encounter).comms, "comms_enabled false: no channel")
	_break(g2)
	for i in 30:
		w2.director.tick(DT)
	assert_true(_carriers(w2).is_empty(), "no channel, no break, no request")
	assert_false((g2.enc as Encounter).reinforced)


func test_the_reinforcement_draws_from_its_own_stream() -> void:
	var w := _world()
	var g := _group(w, EncounterCatalog.carrier_reinforcement())
	var dynamic_state: int = w.director._rng.state
	var event_state: int = w.director._event_rng.state
	var reinforce_state: int = w.director._reinforce_rng.state
	_break(g)
	assert_eq(w.director.request_reinforcement(g.enc), EncounterDirector.SpawnResult.SPAWNED)
	assert_eq(w.director._rng.state, dynamic_state, "the dynamic stream did not move")
	assert_eq(w.director._event_rng.state, event_state, "nor the event stream")
	assert_ne(w.director._reinforce_rng.state, reinforce_state, "the carrier's seed came from the reinforcement stream")


func test_the_director_is_inert_in_assault() -> void:
	var w := _world(true)
	var g := _group(w, EncounterCatalog.carrier_reinforcement())
	_break(g)
	for i in 30:
		w.director.tick(DT)
	assert_true(_carriers(w).is_empty(), "the director never ticks in Assault: no reinforcement")
	assert_false((g.enc as Encounter).reinforced)

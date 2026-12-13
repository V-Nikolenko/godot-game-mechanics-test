extends GutTest
## The encounter-side sensors and the brain-side posts of the squad channel (Phase 14 t3, docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md §2.3).
## Still no reactions: this proves what gets posted, when, and that it is silent with no channel.
##
## Rows: PLAYER_BOOSTING (start boundary 1.149 / 1.151 x cruise, the 0.4 s dip vs the 0.5 s end, no second start before an end, nothing while
## not engaged, cruise 300 from a stub player and 420 from the harness player through the director); ALLY_DAMAGED (<= 2 per second per member
## under a 10 hit/s stream, the trailing post, a repair cancelling it, a single hit once); ALLY_DESTROYED (a kill, never cleanup()); FORMATION_BROKEN
## (a support kill, exactly 50 % but not 49 %, once, adopted members not counted); `support_alive`; every sensor silent with `comms == null`;
## one posting row per family with the message fields read back; one Assault row posting nothing.
##
## Hand-ticked: the encounter is built directly on `Stub` members (a `Health`, a `died` signal and, for a kind, a `Brain` child) and ticked with
## a hand-made `TargetInfo`; the family rows put a real ship in a harness world and force its phase. Every node is freed in `after_each`.

const HARNESS := preload("res://tests/helpers/enemy_ai_harness.gd")

const DT := 1.0 / 60.0
const CRUISE := 420.0
const PLAYER_AT := Vector2(100.0, 0.0)
const T := SquadComms.Type

var _roots: Array[Node] = []


## A member with a `Health`, a `died` signal and optionally a `Brain` that answers `comms_kind()`.
class Stub extends Node2D:
	signal died
	var counts_toward_wave_clear := true
	var health := Health.new()

	func _init(hp: int = 60, kind: StringName = &"") -> void:
		health.max_health = hp
		health.current_health = hp
		health.name = "Health"
		add_child(health)
		if kind != &"":
			var b := KindBrain.new()
			b.kind = kind
			b.name = "Brain"
			add_child(b)

	func hurt(amount: int) -> void:
		health.set_health(health.current_health - amount)

	func set_hp(hp: int) -> void:
		health.set_health(hp)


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


# ── Helpers ──────────────────────────────────────────────────────────────────────────────────────

func _stub(hp: int = 60, kind: StringName = &"", at: Vector2 = Vector2.ZERO) -> Stub:
	var s := Stub.new(hp, kind)
	s.position = at
	_roots.append(s)
	return s


func _enc(members: Array = [], adopted: bool = false) -> Encounter:
	var enc := Encounter.new(null, Vector2.ZERO)
	enc.comms.record = true
	for m: Node2D in members:
		enc.add_member(m, null, adopted)
	return enc


func _player(speed: float = 0.0) -> TargetInfo:
	var p := TargetInfo.new()
	p.has_target = true
	p.position = PLAYER_AT
	p.velocity = Vector2(speed, 0.0)
	return p


func _tick(enc: Encounter, player: TargetInfo, ticks: int, cruise: float = CRUISE) -> void:
	for _i in ticks:
		enc.tick(DT, player, cruise)


## The number of posts of [param type] on the channel's log.
func _posts(enc: Encounter, type: int) -> int:
	var n := 0
	for entry: Array in enc.comms.log:
		if entry[1] == "post" and entry[2] == type:
			n += 1
	return n


## Ticks [param enc] [param ticks] times and returns every message of [param type] that became readable, as [channel time, message].
func _collect(enc: Encounter, player: TargetInfo, ticks: int, type: int, hit: Callable = Callable()) -> Array:
	var out: Array = []
	var seen := 0
	for i in ticks:
		if hit.is_valid():
			hit.call(i)
		enc.tick(DT, player, CRUISE)
		for m: SquadComms.Message in enc.comms.unread(type, -1, seen):
			out.append([m.posted_at, m])
			seen = m.seq
	return out


# ── PLAYER_BOOSTING ──────────────────────────────────────────────────────────────────────────────

func test_boost_start_boundary_is_1_15_times_cruise() -> void:
	var below := _enc([_stub()])
	_tick(below, _player(CRUISE * 1.149), 10)
	assert_eq(_posts(below, T.PLAYER_BOOSTING), 0, "1.149 x cruise is not a boost")
	assert_false(below.comms.player_boosting)
	var above := _enc([_stub()])
	_tick(above, _player(CRUISE * 1.151), 10)
	assert_eq(_posts(above, T.PLAYER_BOOSTING), 1, "1.151 x cruise starts one")
	assert_true(above.comms.player_boosting)


func test_boost_start_message_carries_the_player_position_and_heading() -> void:
	var enc := _enc([_stub()])
	var got := _collect(enc, _player(700.0), 1, T.PLAYER_BOOSTING)
	assert_eq(got.size(), 1)
	var m: SquadComms.Message = got[0][1]
	assert_eq(m.position, PLAYER_AT)
	assert_eq(m.direction, Vector2.RIGHT)
	assert_eq(enc.comms.boost_direction, Vector2.RIGHT)
	assert_eq(enc.comms.boost_started_at, 0.0)
	assert_eq(m.sender_id, 0, "an encounter fact has no sender ship")


func test_a_dip_of_0_4_s_does_not_end_the_boost_but_0_5_s_does() -> void:
	var enc := _enc([_stub()])
	_tick(enc, _player(700.0), 3)
	_tick(enc, _player(300.0), 24)
	assert_true(enc.comms.player_boosting, "0.4 s below cruise holds")
	_tick(enc, _player(700.0), 3)
	assert_eq(_posts(enc, T.PLAYER_BOOSTING), 1, "the dip healed: still the one start")
	_tick(enc, _player(300.0), 29)
	assert_true(enc.comms.player_boosting, "0.483 s: not yet")
	_tick(enc, _player(300.0), 1)
	assert_false(enc.comms.player_boosting, "0.5 s ends it")
	assert_gt(enc.comms.boost_ended_at, enc.comms.boost_started_at)


func test_no_second_start_before_an_end_and_a_new_one_after() -> void:
	var enc := _enc([_stub()])
	_tick(enc, _player(700.0), 120)
	assert_eq(_posts(enc, T.PLAYER_BOOSTING), 1, "a boost held for 2 s posts once")
	_tick(enc, _player(800.0), 60)
	assert_eq(_posts(enc, T.PLAYER_BOOSTING), 1, "a faster one is still the same boost")
	_tick(enc, _player(100.0), 30)
	assert_false(enc.comms.player_boosting)
	_tick(enc, _player(700.0), 1)
	assert_eq(_posts(enc, T.PLAYER_BOOSTING), 2, "after an end, a start posts again")


func test_nothing_is_posted_while_the_encounter_is_not_engaged() -> void:
	var far := _enc([_stub(60, &"", Vector2(9000.0, 0.0))])
	_tick(far, _player(700.0), 30)
	assert_eq(_posts(far, T.PLAYER_BOOSTING), 0, "a member 9000 px away is not engaged")
	assert_false(far.comms.player_boosting)
	var empty := _enc()
	_tick(empty, _player(700.0), 30)
	assert_eq(_posts(empty, T.PLAYER_BOOSTING), 0, "no members")
	var near := _enc([_stub()])
	_tick(near, _player(700.0), 1)
	assert_eq(_posts(near, T.PLAYER_BOOSTING), 1, "control: the same player near a member posts")


func test_a_player_with_no_target_is_ignored() -> void:
	var enc := _enc([_stub()])
	var none := TargetInfo.new()
	none.velocity = Vector2(900.0, 0.0)
	_tick(enc, none, 10)
	assert_eq(_posts(enc, T.PLAYER_BOOSTING), 0)


func test_the_cruise_is_read_from_the_player_node_by_the_director() -> void:
	var h: RefCounted = HARNESS.open_space()
	add_child(h.root)
	_roots.append(h.root)
	var container := Node2D.new()
	container.name = "EnemyContainer"
	h.root.add_child(container)
	var director := EncounterDirector.new()
	director.manual_tick = true
	director.dynamic_enabled = false
	h.root.add_child(director)
	director.setup(container, h.root, Vector2(-100000.0, 0.0))
	assert_eq(director._player_cruise(), 420.0, "the harness player answers no cruise_speed(): 420")
	var stub_player := CruisePlayer.new()
	stub_player.cruise = 300.0
	stub_player.add_to_group(&"player")
	h.root.add_child(stub_player)
	h.player.remove_from_group(&"player")
	assert_eq(director._player_cruise(), 300.0, "a stub player's cruise_speed()")
	stub_player.cruise = 0.0
	assert_eq(director._player_cruise(), 420.0, "an answer of 0 is not a cruise")
	stub_player.cruise = 300.0
	var ch := Encounter.new(null, Vector2.ZERO)
	ch.comms.record = true
	ch.add_member(_stub(), null)
	_tick(ch, _player(344.0), 5, director._player_cruise())
	assert_eq(_posts(ch, T.PLAYER_BOOSTING), 0, "300 x 1.15 = 345: 344 is not a boost")
	_tick(ch, _player(346.0), 1, director._player_cruise())
	assert_eq(_posts(ch, T.PLAYER_BOOSTING), 1, "346 is")
	var dflt := _enc([_stub()])
	_tick(dflt, _player(480.0), 5)
	assert_eq(_posts(dflt, T.PLAYER_BOOSTING), 0, "the default cruise is 420: 480 < 483")
	_tick(dflt, _player(484.0), 1)
	assert_eq(_posts(dflt, T.PLAYER_BOOSTING), 1)


func test_director_tick_hands_the_cruise_to_its_encounters() -> void:
	var h: RefCounted = HARNESS.open_space()
	add_child(h.root)
	_roots.append(h.root)
	var container := Node2D.new()
	container.name = "EnemyContainer"
	h.root.add_child(container)
	var director := EncounterDirector.new()
	director.manual_tick = true
	director.dynamic_enabled = false
	h.root.add_child(director)
	director.setup(container, h.root, Vector2(-100000.0, 0.0))
	var def := EncounterDefinition.new()
	def.id = &"one"
	def.kind = EncounterDefinition.Kind.AMBIENT
	def.anchor = PLAYER_AT
	def.entries.append(EncounterEntry.new(load(EncounterCatalog.SWARM_DRONE) as PackedScene, 1, &"", 0))
	var defs: Array[EncounterDefinition] = [def]
	director.spawn_ambient(defs, 7)
	var enc: Encounter = director.encounters()[0]
	var ship: Node2D = enc.live_members()[0]
	ship.set_physics_process(false)
	ship.global_position = PLAYER_AT + Vector2(150.0, 0.0)
	h.player.global_position = PLAYER_AT
	var brain := ship.get_node("Brain") as EnemyBrain
	brain.tick(DT)
	var idle: AnchorIdle = brain.get(&"anchor_idle")
	idle.force_notice()
	assert_true(enc.engaged(), "a noticing member makes the encounter engaged")
	h.player.velocity = Vector2(500.0, 0.0)
	director.tick(DT)
	assert_true(enc.comms.player_boosting, "500 > 1.15 x 420 through the director")
	var started := enc.comms.boost_started_at
	assert_ne(started, -INF)


class CruisePlayer extends CharacterBody2D:
	var cruise := 420.0

	func cruise_speed() -> float:
		return cruise


# ── ALLY_DAMAGED ─────────────────────────────────────────────────────────────────────────────────

func test_a_ten_hit_per_second_stream_posts_at_most_two_per_second() -> void:
	var s := _stub(100)
	var enc := _enc([s])
	var fractions: Array[float] = []
	var hits := func(i: int) -> void:
		if i % 6 == 0:
			s.hurt(1)
		fractions.append(float(s.health.current_health) / 100.0)
	var got := _collect(enc, _player(), 119, T.ALLY_DAMAGED, hits)
	assert_gte(got.size(), 3, "a stream keeps posting")
	assert_lte(got.size(), 4, "<= 2 per second over ~2 s")
	for i in range(1, got.size()):
		var gap: float = got[i][0] - got[i - 1][0]
		assert_gte(gap, 0.5 - 1e-6, "no two posts of one member closer than the window")
	for entry: Array in got:
		var tick := int(round(float(entry[0]) / DT))
		assert_almost_eq((entry[1] as SquadComms.Message).value, fractions[tick], 1e-6, "each post carries the fraction left at its tick")


func test_the_trailing_post_carries_the_lowest_value_at_the_window_close() -> void:
	var s := _stub(60, &"fighter")
	var enc := _enc([s])
	var hits := func(i: int) -> void:
		if i == 0 or i == 12 or i == 24:
			s.hurt(8)
	var got := _collect(enc, _player(), 80, T.ALLY_DAMAGED, hits)
	assert_eq(got.size(), 2, "a leading and a trailing post, nothing else")
	assert_almost_eq((got[0][1] as SquadComms.Message).value, 52.0 / 60.0, 1e-6)
	assert_eq(got[0][0], 0.0, "the leading post is at the first hit")
	assert_almost_eq((got[1][1] as SquadComms.Message).value, 36.0 / 60.0, 1e-6, "0.60 at the close")
	assert_almost_eq(float(got[1][0]), 0.5, DT + 1e-6, "+0.5 s, +-1 tick")
	assert_eq((got[0][1] as SquadComms.Message).sender, s)
	assert_eq((got[0][1] as SquadComms.Message).kind, &"fighter")
	assert_eq((got[0][1] as SquadComms.Message).position, s.global_position)


func test_a_repair_above_the_last_post_inside_the_window_cancels_the_trailing_post() -> void:
	var s := _stub(60)
	var enc := _enc([s])
	var acts := func(i: int) -> void:
		if i == 0 or i == 12:
			s.hurt(8)
		elif i == 24:
			s.set_hp(58)
	var got := _collect(enc, _player(), 80, T.ALLY_DAMAGED, acts)
	assert_eq(got.size(), 1, "only the leading post")
	assert_almost_eq((got[0][1] as SquadComms.Message).value, 52.0 / 60.0, 1e-6)


func test_a_single_hit_posts_once() -> void:
	var s := _stub(60)
	var enc := _enc([s])
	var got := _collect(enc, _player(), 120, T.ALLY_DAMAGED, func(i: int) -> void:
		if i == 5:
			s.hurt(10))
	assert_eq(got.size(), 1)


func test_a_no_op_health_write_and_a_kill_post_no_damage() -> void:
	var s := _stub(60)
	var enc := _enc([s])
	s.set_hp(60)
	s.set_hp(0)
	_tick(enc, _player(), 3)
	assert_eq(_posts(enc, T.ALLY_DAMAGED), 0, "no decrease, and the kill is ALLY_DESTROYED's")


# ── ALLY_DESTROYED ───────────────────────────────────────────────────────────────────────────────

func test_a_kill_posts_ally_destroyed_with_the_brains_kind() -> void:
	var s := _stub(60, &"sniper", Vector2(40.0, 50.0))
	var enc := _enc([s])
	var got := _collect(enc, _player(), 1, T.ALLY_DESTROYED, func(_i: int) -> void:
		s.died.emit())
	assert_eq(got.size(), 1)
	var m: SquadComms.Message = got[0][1]
	assert_eq(m.kind, &"sniper")
	assert_eq(m.position, Vector2(40.0, 50.0))
	assert_eq(m.sender, s)
	s.died.emit()
	_tick(enc, _player(), 2)
	assert_eq(_posts(enc, T.ALLY_DESTROYED), 1, "one death, one post")


func test_cleanup_and_a_plain_free_post_nothing() -> void:
	var a := _stub()
	var b := _stub()
	var enc := _enc([a, b])
	b.free()
	_tick(enc, _player(), 2)
	assert_eq(_posts(enc, T.ALLY_DESTROYED), 0, "a free without died")
	enc.cleanup()
	assert_eq(enc.comms.last_seq, 0, "cleanup clears the channel and posts nothing into it")
	assert_eq(_posts(enc, T.ALLY_DESTROYED), 0)


# ── FORMATION_BROKEN ─────────────────────────────────────────────────────────────────────────────

func test_a_support_kill_breaks_the_formation_once_at_the_live_centroid() -> void:
	var sup := _stub(60, &"support", Vector2(0.0, 0.0))
	sup.counts_toward_wave_clear = false
	var a := _stub(60, &"fighter", Vector2(100.0, 0.0))
	var b := _stub(60, &"fighter", Vector2(300.0, 0.0))
	var enc := _enc([sup, a, b])
	_tick(enc, _player(), 2)
	assert_true(enc.comms.support_alive)
	assert_false(enc.comms.formation_broken)
	var got := _collect(enc, _player(), 1, T.FORMATION_BROKEN, func(_i: int) -> void:
		sup.died.emit())
	assert_eq(got.size(), 1)
	assert_eq((got[0][1] as SquadComms.Message).position, Vector2(200.0, 0.0), "the centroid of the live combat members")
	assert_true(enc.comms.formation_broken)
	a.died.emit()
	b.died.emit()
	_tick(enc, _player(), 2)
	assert_eq(_posts(enc, T.FORMATION_BROKEN), 1, "never twice")
	assert_false(enc.comms.support_alive, "the support is dead")


func test_fifty_percent_losses_break_the_formation_and_49_percent_do_not() -> void:
	var four: Array = []
	for i in 4:
		four.append(_stub(60, &"fighter"))
	var enc := _enc(four)
	four[0].died.emit()
	assert_eq(_posts(enc, T.FORMATION_BROKEN), 0, "1 of 4")
	four[1].died.emit()
	assert_eq(_posts(enc, T.FORMATION_BROKEN), 1, "2 of 4 is exactly 50 %")
	four[2].died.emit()
	four[3].died.emit()
	assert_eq(_posts(enc, T.FORMATION_BROKEN), 1, "once")
	var hundred: Array = []
	for i in 100:
		hundred.append(_stub(10, &"swarm"))
	var big := _enc(hundred)
	for i in 49:
		hundred[i].died.emit()
	assert_eq(_posts(big, T.FORMATION_BROKEN), 0, "49 of 100")
	assert_false(big.comms.formation_broken)
	hundred[49].died.emit()
	assert_eq(_posts(big, T.FORMATION_BROKEN), 1, "50 of 100")


func test_adopted_members_are_not_part_of_the_loss_count() -> void:
	var born := [_stub(60, &"fighter"), _stub(60, &"fighter")]
	var enc := _enc(born)
	var extra := _stub(60, &"swarm")
	var extra2 := _stub(60, &"swarm")
	enc.add_member(extra, null, true)
	enc.add_member(extra2, null, true)
	extra.died.emit()
	extra2.died.emit()
	assert_eq(_posts(enc, T.FORMATION_BROKEN), 0, "two adopted deaths against two born members")
	born[0].died.emit()
	assert_eq(_posts(enc, T.FORMATION_BROKEN), 1, "1 of 2 born")


# ── Every sensor is silent with no channel ───────────────────────────────────────────────────────

func test_every_sensor_is_silent_with_no_channel() -> void:
	var s := _stub(60, &"support")
	var enc := Encounter.new(null, Vector2.ZERO)
	enc.comms = null
	enc.add_member(s, null)
	assert_eq(s.health.amount_changed.get_connections().size(), 0, "nothing is wired")
	assert_eq(s.died.get_connections().size(), 0)
	_tick(enc, _player(900.0), 10)
	s.hurt(10)
	s.died.emit()
	_tick(enc, _player(), 40)
	assert_null(enc.comms)
	enc.cleanup()
	assert_eq(enc.status, Encounter.Status.CLEANED, "no error either")


# ── The brain-side posts: one row per family ─────────────────────────────────────────────────────

func _ship(path: String, harness: RefCounted, at: Vector2 = Vector2(400.0, 300.0)) -> Node2D:
	var ship := (load(path) as PackedScene).instantiate() as Node2D
	ship.position = at
	harness.root.add_child(ship)
	ship.set_physics_process(false)
	return ship


## A harness world, a ship of [param path], a channel handed to its brain and a plain reader brain on the same channel.
func _family(path: String, assault: bool = false) -> Dictionary:
	var h: RefCounted = HARNESS.assault() if assault else HARNESS.open_space()
	add_child(h.root)
	_roots.append(h.root)
	h.player.global_position = Vector2(400.0, 0.0)
	var ship := _ship(path, h)
	var brain := ship.get_node("Brain") as EnemyBrain
	var ch := SquadComms.new()
	var reader := autofree(EnemyBrain.new()) as EnemyBrain
	reader.comms = ch
	return {"ship": ship, "brain": brain, "ch": ch, "reader": reader}


func _read(f: Dictionary, type: int) -> SquadComms.Message:
	f.ch.flush(DT)
	var got: Array = f.reader.inbox(type)
	assert_eq(got.size(), 1, "exactly one message of type %d" % type)
	return got[0] if not got.is_empty() else null


func test_sniper_marks_on_lock_and_repositions_on_break_contact() -> void:
	var f := _family(EncounterCatalog.SNIPER)
	var b: SniperBrain = f.brain
	b.comms = f.ch
	f.reader.comms = f.ch
	b.aim_point = Vector2(900.0, 300.0)
	b.enter_phase(SniperBrain.Phase.LOCK)
	var m := _read(f, T.TARGET_MARKED)
	assert_eq(m.kind, &"sniper")
	assert_eq(m.position, Vector2(900.0, 300.0), "the locked aim point")
	assert_eq(m.direction, Vector2.RIGHT, "sniper -> aim point")
	assert_eq(m.claims, 2)
	b.enter_phase(SniperBrain.Phase.BREAK_CONTACT)
	var r := _read(f, T.REPOSITION)
	assert_eq(r.position, (f.ship as Node2D).global_position)
	assert_eq(r.kind, &"sniper")


func test_hacker_marks_on_telegraph_and_repositions_on_break_off() -> void:
	var f := _family(EncounterCatalog.HACKER_FRIGATE)
	var b: HackerFrigateBrain = f.brain
	b.comms = f.ch
	f.reader.comms = f.ch
	b.enter_phase(HackerFrigateBrain.Phase.TELEGRAPH)
	var m := _read(f, T.TARGET_MARKED)
	assert_eq(m.kind, &"hacker")
	assert_eq(m.position, Vector2(400.0, 0.0), "the player's position")
	assert_eq(m.claims, 2)
	b.enter_phase(HackerFrigateBrain.Phase.BREAK_OFF)
	assert_eq(_read(f, T.REPOSITION).position, (f.ship as Node2D).global_position)


func test_swarm_lead_announces_its_windup() -> void:
	var f := _family(EncounterCatalog.SWARM_DRONE)
	var b: SwarmDroneBrain = f.brain
	b.comms = f.ch
	f.reader.comms = f.ch
	b.enter_phase(SwarmDroneBrain.Phase.WINDUP)
	var m := _read(f, T.BEGIN_ATTACK)
	assert_eq(m.kind, &"swarm")
	assert_eq(m.position, (f.ship as Node2D).global_position)
	assert_almost_eq(m.direction.length(), 1.0, 1e-4)


func test_fighter_lead_announces_its_run_in() -> void:
	var f := _family(EncounterCatalog.FIGHTER)
	var b: FighterBrain = f.brain
	b.comms = f.ch
	f.reader.comms = f.ch
	b.enter_phase(FighterBrain.Phase.RUN_IN)
	var m := _read(f, T.BEGIN_ATTACK)
	assert_eq(m.kind, &"fighter")
	assert_eq(m.position, b.pass_start)
	assert_eq(m.direction, b.pass_dir)


func test_bomber_announces_its_run() -> void:
	var f := _family(EncounterCatalog.BOMBER)
	var b: BomberBrain = f.brain
	b.comms = f.ch
	f.reader.comms = f.ch
	b.line_start = Vector2(100.0, 200.0)
	b.line_dir = Vector2.DOWN
	b.enter_phase(BomberBrain.Phase.RUN)
	var m := _read(f, T.BEGIN_ATTACK)
	assert_eq(m.kind, &"bomber")
	assert_eq(m.position, Vector2(100.0, 200.0))
	assert_eq(m.direction, Vector2.DOWN)


func test_missile_corvette_announces_its_salvo() -> void:
	var f := _family(EncounterCatalog.MISSILE_CORVETTE)
	var b: MissileCorvetteBrain = f.brain
	b.comms = f.ch
	f.reader.comms = f.ch
	b.enter_phase(MissileCorvetteBrain.Phase.TELEGRAPH)
	var m := _read(f, T.BEGIN_ATTACK)
	assert_eq(m.kind, &"corvette")
	assert_almost_eq(m.direction.length(), 1.0, 1e-4)
	var tube := ((f.ship as MissileCorvette).next_tube_position())
	assert_almost_eq((m.position - tube).normalized().dot(m.direction), 1.0, 1e-3, "the direction runs tube -> aim point")


func test_ram_corvette_and_razor_announce_their_windups() -> void:
	var f := _family(EncounterCatalog.RAM_CORVETTE)
	var b: RamCorvetteBrain = f.brain
	b.comms = f.ch
	f.reader.comms = f.ch
	b.enter_phase(RamCorvetteBrain.Phase.WIND_UP)
	var m := _read(f, T.BEGIN_ATTACK)
	assert_eq(m.kind, &"ram")
	assert_eq(m.position, (f.ship as Node2D).global_position)
	var g := _family(EncounterCatalog.RAZOR_DRONE)
	var rb: RazorDroneBrain = g.brain
	rb.comms = g.ch
	g.reader.comms = g.ch
	rb.enter_phase(RazorDroneBrain.Phase.WINDUP)
	var r := _read(g, T.BEGIN_ATTACK)
	assert_eq(r.kind, &"razor")
	assert_eq(r.position, (g.ship as Node2D).global_position)


func test_mine_layer_repositions_on_break_off() -> void:
	var f := _family(EncounterCatalog.MINE_LAYER)
	var b: MineLayerBrain = f.brain
	b.comms = f.ch
	f.reader.comms = f.ch
	b.enter_phase(MineLayerBrain.Phase.BREAK_OFF)
	var m := _read(f, T.REPOSITION)
	assert_eq(m.kind, &"mine_layer")
	assert_eq(m.position, (f.ship as Node2D).global_position)


func test_gunship_and_carrier_retreat_on_their_emergency_phases() -> void:
	var f := _family(EncounterCatalog.HEAVY_GUNSHIP)
	var b: HeavyGunshipBrain = f.brain
	b.comms = f.ch
	f.reader.comms = f.ch
	b.enter_phase(HeavyGunshipBrain.Phase.EMERGENCY)
	var m := _read(f, T.RETREAT)
	assert_eq(m.kind, &"gunship")
	assert_eq(m.position, (f.ship as Node2D).global_position)
	var g := _family(EncounterCatalog.CARRIER)
	var cb: CarrierBrain = g.brain
	cb.comms = g.ch
	g.reader.comms = g.ch
	cb.enter_phase(CarrierBrain.Phase.PANIC)
	var r := _read(g, T.RETREAT)
	assert_eq(r.kind, &"carrier")


func test_every_family_names_its_kind() -> void:
	var expected := {
		EncounterCatalog.SWARM_DRONE: &"swarm", EncounterCatalog.RAZOR_DRONE: &"razor", EncounterCatalog.FIGHTER: &"fighter",
		EncounterCatalog.GATLING_INTERCEPTOR: &"gatling", EncounterCatalog.BOMBER: &"bomber", EncounterCatalog.SNIPER: &"sniper",
		EncounterCatalog.RAM_CORVETTE: &"ram", EncounterCatalog.MISSILE_CORVETTE: &"corvette", EncounterCatalog.SUPPORT_SHIP: &"support",
		EncounterCatalog.MINE_LAYER: &"mine_layer", EncounterCatalog.HACKER_FRIGATE: &"hacker", EncounterCatalog.HEAVY_GUNSHIP: &"gunship",
		EncounterCatalog.CARRIER: &"carrier",
	}
	for path: String in expected:
		var ship := (load(path) as PackedScene).instantiate() as Node2D
		var brain := ship.get_node("Brain") as EnemyBrain
		assert_eq(brain.comms_kind(), expected[path], path)
		ship.free()


func test_the_silent_families_post_nothing_this_phase() -> void:
	for path: String in [EncounterCatalog.GATLING_INTERCEPTOR, EncounterCatalog.SUPPORT_SHIP]:
		var f := _family(path)
		var b: EnemyBrain = f.brain
		b.comms = f.ch
		f.reader.comms = f.ch
		b.enter_phase(0)
		f.ch.flush(DT)
		assert_eq(f.ch.last_seq, 0, path)


# ── Assault ──────────────────────────────────────────────────────────────────────────────────────

func test_an_assault_phase_entry_with_no_channel_posts_nothing_and_errors_nothing() -> void:
	var f := _family(EncounterCatalog.SNIPER, true)
	var b: SniperBrain = f.brain
	assert_null(b.comms, "Assault hands no channel")
	b.aim_point = Vector2(900.0, 300.0)
	b.enter_phase(SniperBrain.Phase.LOCK)
	b.enter_phase(SniperBrain.Phase.BREAK_CONTACT)
	assert_eq(b.phase, SniperBrain.Phase.BREAK_CONTACT, "the entry still ran")
	f.ch.flush(DT)
	assert_eq(f.ch.last_seq, 0, "a channel that was never handed out hears nothing")
	assert_eq(f.reader.inbox(T.TARGET_MARKED), [])

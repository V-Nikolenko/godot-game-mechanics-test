extends GutTest
## Fighter reactions to the squad channel (Phase 14 t4, docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md §2.4). INTENT tests, Open Space only.
##
## Every run is hand-ticked at 1/60 s (fighters from a real `WaveManager`, as in `test_fighter_squad.gd`; rows 15 / 17 from a real
## `EncounterDirector`, `tests/helpers/fighter_reaction_pair.gd`), and its player is on the T_MOVE script: 200 px/s for 6.0 s, then still
## (rows 15 / 17: the §42 script, which also ends in a hold). A player that kept moving makes every squad-LEAD latch and almost every solo
## latch a breach pass, and a solo never loiters, so no row could reach a counting latch. Messages are posted by the test from stub senders
## (row 1's first run: a real sniper). Every "flies" is read at a RUN_IN latch (`pass_kind` and `_lead` on the tick `_latched` becomes true),
## never at derivation; "the next latch" is the next COUNTING latch (neither `latch_was_breach` nor `latch_skipped_slot`). Every reaction row
## has a comms-null control on the same seed that behaves differently; the controls (`_c`) are computed once in `before_all()`.
##
## Measured under T_MOVE on this file's layouts (latch times, s; b = breach, s = a loiter's run that began with the slot unused):
##   pair (LEAD, FLANK_LEFT)   LEAD 7.67b 20.82       FLANK 13.58 21.48
##   solo                      9.80b 20.00 31.60s 41.63        (the loiter starts at 30.1 s)
##   pair + solo + sniper      LEAD 7.67b 21.08       FLANK 13.58 21.70     solo as above     sniper LOCK 4.30
##   trio, FLANK_RIGHT killed at 4.0 s: the pair's times
## Deviations from the plan's row list (DECISIONS.md, Phase 14 t4): row 13 reads row 4's run (its boost lands before the breach pass that
## run already flies, so a private-config C-breach would only repeat it); row 14's far joiner arrives at 12.0 s, not 10.0 s (until about 12 s
## the old LEAD, flying to its reaction station, is farther from the target hint than its mate, so a join would hand the lead over).
const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")

const DT := 1.0 / 60.0
const SEED := 100
const LONG_ENGAGE := 600.0
const T_MOVE := 6.0
const PLAYER_SPEED := 200.0
const PLAYER_START := Vector2(640, 560)

const P := FighterBrain.Phase
const K := FighterBrain.PassKind
const R := SquadController.Role
const T := SquadComms.Type

var _roots: Array[Node] = []


func after_each() -> void:
	for r: Node in _roots:
		if is_instance_valid(r):
			if r.get_parent() != null:
				r.get_parent().remove_child(r)
			r.free()
	_roots.clear()


# ── Rigs ─────────────────────────────────────────────────────────────────────────────────────────

func _brain(f: Node) -> FighterBrain:
	return f.get_node("Brain") as FighterBrain


func _alive(f: Variant) -> bool:
	return is_instance_valid(f) and not f.is_queued_for_deletion()


func _tick(f: CharacterBody2D) -> void:
	var before := f.global_position
	f._physics_process(DT)
	f.global_position = before + f.velocity * DT




func _v(n: int) -> VFormation:
	return WaveBuilder.new().v_formation(n, 40.0, 12.0, 0.0)


func _new_trace() -> Dictionary:
	return {"was": false, "latches": [], "start": [], "lead": [], "kind": [], "phase": [], "pos": [], "latched": [], "side": [], "loiter": [], "slot": []}


## One world: a harness player, a wave manager and the fighters of [param formations] (one entry per formation, so one board each) spawned at
## [param ats] (design units, default (0, -230)), seeded [param seeds] (default SEED + index), `start_engaged`, a 600 s budget. With
## [param comms] a channel is handed to every brain. `t` is the run clock, `tick` the tick count; `tr[k]` is fighter k's trace.
func _rig(formations: Array, comms: bool, ats: Array = [], seeds: Array = [], config: Callable = Callable()) -> Dictionary:
	var h: RefCounted = HARNESS.open_space()
	add_child(h.root)
	_roots.append(h.root)
	h.player.global_position = PLAYER_START
	var cam := Camera2D.new()
	cam.global_position = Vector2(640, 360)
	h.root.add_child(cam)
	cam.make_current()
	var wm := WaveManager.new()
	wm.enemy_container = h.root
	h.root.add_child(wm)
	var rig := {"h": h, "wm": wm, "player": h.player, "t": 0.0, "tick": 0, "fighters": [], "tr": [], "ch": null, "stubs": {}, "sniper": null,
		"lock_t": -1.0, "hash": 0, "do_hash": false, "frozen": []}
	var b := WaveBuilder.new()
	var entries: Array = []
	for i in formations.size():
		var at: Vector2 = ats[i] if i < ats.size() else Vector2(0, -230)
		entries.append(b.fighter().at(at.x, at.y).formation(formations[i]))
	var waves: Array[WaveResource] = [b.wave(0.0, entries)]
	wm.load_section(waves)
	wm._process(0.0)
	var out: Array = []
	for c in h.root.get_children():
		if c is Fighter:
			c.set_physics_process(false)
			c.collision_mask = 0  # hand-ticked: the physics space is stale, so no body may meet another's spawn point
			_brain(c).rng.seed = int(seeds[out.size()]) if out.size() < seeds.size() else SEED + out.size()
			_brain(c).start_engaged = true
			c.config.engage_seconds = LONG_ENGAGE
			if config.is_valid():
				config.call(c.config)
			out.append(c)
	for a in out:
		for c in out:
			if a != c:
				a.add_collision_exception_with(c)
	rig.fighters = out
	for _f in out:
		rig.tr.append(_new_trace())
	if comms:
		var ch := SquadComms.new()
		rig.ch = ch
		for f in out:
			_brain(f).comms = ch
	return rig


## A late fighter on the squad of fighter [param like], spawned at [param pos] (joins the board in its `_ready()`).
func _join(rig: Dictionary, like: Fighter, pos: Vector2, seed_value: int) -> Fighter:
	var f := (load("res://assault/scenes/enemies/fighter/fighter.tscn") as PackedScene).instantiate() as Fighter
	f.squad = like.squad
	f.collision_mask = 0
	f.global_position = pos
	rig.h.root.add_child(f)
	f.set_physics_process(false)
	var br := _brain(f)
	br.rng.seed = seed_value
	br.start_engaged = true
	f.config.engage_seconds = LONG_ENGAGE
	for other in rig.fighters:
		if _alive(other):
			f.add_collision_exception_with(other)
			other.add_collision_exception_with(f)
	rig.fighters.append(f)
	var tr := _new_trace()
	for _i in int(rig.tick):
		tr.start.append(Vector2.INF)
		tr.lead.append(-1.0)
		tr.kind.append(-1)
		tr.phase.append(-1)
		tr.pos.append(Vector2.INF)
		tr.latched.append(false)
		tr.side.append(0.0)
		tr.loiter.append(false)
		tr.slot.append(-1.0)
	rig.tr.append(tr)
	if rig.ch != null:
		br.comms = rig.ch
	return f


func _add_sniper(rig: Dictionary, pos: Vector2) -> void:
	var s := (load(EncounterCatalog.SNIPER) as PackedScene).instantiate() as Sniper
	s.collision_mask = 0  # hand-ticked: the physics space is stale between ticks, so a body mask would meet other ships' spawn points
	(s.get_node("Brain") as SniperBrain).start_engaged = true
	(s.get_node("Brain") as SniperBrain).rng_seed = SEED
	s.global_position = pos
	rig.h.root.add_child(s)
	s.set_physics_process(false)
	if rig.ch != null:
		(s.get_node("Brain") as SniperBrain).comms = rig.ch
	rig.sniper = s


## A stub sender of [param kind] at [param pos], freed with the rig's world.
func _stub(rig: Dictionary, kind: StringName, pos: Vector2) -> Node2D:
	var s := Node2D.new()
	s.global_position = pos
	rig.h.root.add_child(s)
	rig.stubs[kind] = s
	return s


## Posts [param type] on the rig's channel from a stub of [param kind] (made on first use) during the current tick.
func _post(rig: Dictionary, type: int, kind: StringName, pos: Vector2, dir: Vector2 = Vector2.ZERO, claims: int = 0) -> SquadComms.Message:
	var stub: Node2D = rig.stubs.get(kind, null)
	if stub == null or not is_instance_valid(stub):
		stub = _stub(rig, kind, pos)
	return (rig.ch as SquadComms).post(type, stub, kind, pos, dir, 0.0, claims)


func _take_rounds(f: Fighter) -> int:
	var n := 0
	for pool_name in ["AimedPool", "ForwardPool"]:
		var pool := f.get_node(pool_name) as BulletPool
		for bullet in pool._active.duplicate():
			n += 1
			pool._recycle(bullet)
	return n


## One tick of the whole rig: the player on the T_MOVE script, the sniper, every live fighter (traced), then the channel's flush.
func _step(rig: Dictionary) -> void:
	var player: CharacterBody2D = rig.player
	player.velocity = Vector2(PLAYER_SPEED, 0.0) if rig.t < T_MOVE else Vector2.ZERO
	player.global_position += player.velocity * DT
	var sn: Sniper = rig.sniper
	if sn != null and _alive(sn):
		_tick(sn)
		if rig.lock_t < 0.0 and (sn.get_node("Brain") as SniperBrain).phase == SniperBrain.Phase.LOCK:
			rig.lock_t = rig.t + DT
		_take_sniper_rounds(sn)
	rig.tick += 1
	var t: float = rig.t + DT
	for k in rig.fighters.size():
		var f = rig.fighters[k]
		var tr: Dictionary = rig.tr[k]
		if not _alive(f) or k in rig.frozen:
			tr.start.append(Vector2.INF)
			tr.lead.append(-1.0)
			tr.kind.append(-1)
			tr.phase.append(-1)
			tr.pos.append(Vector2.INF)
			tr.latched.append(false)
			tr.side.append(0.0)
			tr.loiter.append(false)
			tr.slot.append(-1.0)
			continue
		_tick(f)
		var b := _brain(f)
		tr.start.append(b.pass_start)
		tr.lead.append(b._lead)
		tr.kind.append(b.pass_kind)
		tr.phase.append(b.phase)
		tr.pos.append(f.global_position)
		tr.latched.append(b._latched)
		tr.side.append(b.pass_side)
		tr.loiter.append(b._loiter_time >= 0.0)
		tr.slot.append(b._reaction_lead)
		if b._latched and not tr.was:
			tr.latches.append({"t": t, "i": rig.tick, "kind": b.pass_kind, "lead": b._lead, "breach": b.latch_was_breach, "skipped": b.latch_skipped_slot,
				"flown": b.reactions_flown, "start": b.pass_start, "dir": b.pass_dir, "lane": b.pass_lane, "side": b.pass_side})
		tr.was = b._latched
		var rounds := _take_rounds(f)
		if rig.do_hash:
			rig.hash = hash([rig.hash, f.global_position.x, f.global_position.y, f.velocity.x, f.velocity.y, b.phase, b.pass_kind, b._lead, rounds])
	rig.t = t
	if rig.ch != null:
		(rig.ch as SquadComms).flush(DT)


func _take_sniper_rounds(sn: Sniper) -> void:
	var pool := sn.get_node_or_null("RailPool") as BulletPool
	if pool != null:
		for bullet in pool._active.duplicate():
			pool._recycle(bullet)


## Steps the rig for up to [param seconds]; [param pre] runs before each tick, [param post] after it (returning true stops the run).
func _run(rig: Dictionary, seconds: float, pre: Callable = Callable(), post: Callable = Callable()) -> void:
	for _i in int(round(seconds / DT)):
		if pre.is_valid():
			pre.call(rig)
		_step(rig)
		if post.is_valid() and post.call(rig):
			break


func _drop(rig: Dictionary) -> void:
	var root: Node = rig.h.root
	_roots.erase(root)
	if root.get_parent() != null:
		root.get_parent().remove_child(root)
	root.free()


## The counting latches of a trace (neither a breach nor a loiter's run that began with the slot unused) after [param after_t].
func _counting(tr: Dictionary, after_t: float = 0.0) -> Array:
	return (tr.latches as Array).filter(func(l: Dictionary) -> bool: return not l.breach and not l.skipped and l.t > after_t)


func _breaches(tr: Dictionary) -> Array:
	return (tr.latches as Array).filter(func(l: Dictionary) -> bool: return l.breach)


func _hull(f: Fighter) -> float:
	var body := f.get_node("CollisionShape2D") as CollisionShape2D
	return (body.shape as CircleShape2D).radius * absf(body.scale.x)


## The nearest two fighters `a` and `b` come to each other over ticks [param from_i]..[param to_i] while either is in RUN_IN / EXTEND.
func _min_sep(rig: Dictionary, a: int, b: int, from_i: int, to_i: int) -> float:
	var ta: Dictionary = rig.tr[a]
	var tb: Dictionary = rig.tr[b]
	var best := INF
	for i in range(from_i, mini(to_i, ta.pos.size())):
		var pa: Vector2 = ta.pos[i]
		var pb: Vector2 = tb.pos[i]
		if not pa.is_finite() or not pb.is_finite():
			continue
		var on_run := func(ph: int) -> bool: return ph == P.RUN_IN or ph == P.EXTEND
		if on_run.call(ta.phase[i]) or on_run.call(tb.phase[i]):
			best = minf(best, pa.distance_to(pb))
	return best


func _id(f: Fighter) -> int:
	return _brain(f).get_instance_id()


func _role_idx(rig: Dictionary, role: int) -> int:
	var squad: SquadController = (rig.fighters[0] as Fighter).squad
	for k in rig.fighters.size():
		if _alive(rig.fighters[k]) and squad.role_of(rig.fighters[k]) == role:
			return k
	return -1



# ── The shared controls (comms null; computed once, read by every row on the same geometry) ─────────

const SNIPER_AT := Vector2(1500, 900)
## The tick FLANK_RIGHT dies in row 1b / 12's trio and its control.
const TRIO_KILL_T := 4.0

var _c := {}


func before_all() -> void:
	_c.pair = _control([_v(2)], 24.0, true)
	_c.solo = _control([_v(1)], 42.0)
	_c.trio = _control([_v(3)], 22.0, false, TRIO_KILL_T)
	_c.mark = _control([_v(2), _v(1)], 24.0, false, -1.0, SNIPER_AT)
	_c.director = _calibrated_interval()
	if OS.is_stdout_verbose():
		for k in _c:
			if _c[k].has("tr"):
				print("control %s: %s" % [k, _latch_summary(_c[k])])


func _latch_summary(c: Dictionary) -> String:
	var s := ""
	for k in c.tr.size():
		s += " [%d:" % k
		for l: Dictionary in c.tr[k].latches:
			s += " %.2f%s/%d" % [l.t, "b" if l.breach else ("s" if l.skipped else ""), l.kind]
		s += "]"
	return s + (" lock %.2f" % c.lock_t)


## Runs a comms-null rig for [param seconds] and keeps its traces. A [param kill_at] kills the last fighter of the first squad then.
func _control(formations: Array, seconds: float, hashed: bool = false, kill_at: float = -1.0, sniper_at: Vector2 = Vector2.INF) -> Dictionary:
	var seeds := [SEED, SEED + 1, SEED] if formations.size() == 2 and (formations[1] as VFormation).count == 1 else []
	var rig := _rig(formations, false, [], seeds)
	rig.do_hash = hashed
	if sniper_at.is_finite():
		_add_sniper(rig, sniper_at)
	var mark := {"hash20": 0}
	var killer := func(r: Dictionary) -> void:
		if kill_at >= 0.0 and absf(r.t - kill_at) < DT * 0.5 and _alive(r.fighters[2]):
			r.fighters[2].free()
	_run(rig, seconds, killer, func(r: Dictionary) -> bool:
		if hashed and r.tick == 1200:
			mark.hash20 = r.hash
		return false)
	var out := {"tr": rig.tr, "lock_t": rig.lock_t, "hash20": mark.hash20}
	_drop(rig)
	return out


# ── Row 1: the sniper's mark ────────────────────────────────────────────────────────────────────

## The live TARGET_MARKED on the channel (the first), or null.
func _mark_on(rig: Dictionary) -> SquadComms.Message:
	var got: Array = (rig.ch as SquadComms).unread(T.TARGET_MARKED, -1, 0)
	return got[0] if not got.is_empty() else null


func test_row1_real_sniper_mark_pair_and_solo() -> void:
	var rig := _rig([_v(2), _v(1)], true, [], [SEED, SEED + 1, SEED])
	_add_sniper(rig, SNIPER_AT)
	var squad: SquadController = rig.fighters[0].squad
	var lead: int = _role_idx2(rig, squad, R.LEAD)
	var flank: int = _role_idx2(rig, squad, R.FLANK_LEFT)
	var solo := 2
	var state := {"msg": null}
	_run(rig, 24.0, Callable(), func(r: Dictionary) -> bool:
		if state.msg == null:
			state.msg = _mark_on(r)
		return not _counting(r.tr[lead], 0.0).filter(func(l: Dictionary) -> bool: return r.lock_t > 0.0 and l.t > r.lock_t).is_empty() \
				and not _counting(r.tr[solo], 0.0).filter(func(l: Dictionary) -> bool: return r.lock_t > 0.0 and l.t > r.lock_t).is_empty())
	var msg: SquadComms.Message = state.msg
	assert_not_null(msg, "the real sniper posted its mark")
	if msg == null:
		_drop(rig)
		return
	var ch: SquadComms = rig.ch
	assert_eq(ch.claim_result(msg, _id(rig.fighters[flank])), -1, "the FLANK is granted its role side")
	assert_eq(ch.claim_result(msg, _id(rig.fighters[lead])), 1, "the LEAD the side opposite its mate")
	assert_eq(ch.claim_result(msg, _id(rig.fighters[solo])), SquadComms.CLAIM_NONE, "the solo, last in the flush, is refused")
	var ctrl: Dictionary = _c.mark
	var lock_t: float = rig.lock_t
	assert_almost_eq(lock_t, ctrl.lock_t, DT, "the sniper locks when the control's does (nothing reacts to the fighters)")
	var l_on := _counting(rig.tr[lead], lock_t)
	var l_ctl := _counting(ctrl.tr[lead], ctrl.lock_t)
	assert_false(l_on.is_empty())
	assert_false(l_ctl.is_empty())
	if l_on.is_empty() or l_ctl.is_empty():
		_drop(rig)
		return
	assert_eq(l_on[0].kind, K.FLANK_RIGHT, "the LEAD's next latch is the flank opposite its mate")
	assert_almost_eq(l_on[0].lead, FighterBrain.REACTION_LEAD, 1e-6)
	assert_gt(l_on[0].t, msg.posted_at + msg.ttl, "flown after the mark expired")
	assert_eq(l_ctl[0].kind, K.FRONTAL, "control: FRONTAL")
	assert_almost_eq(l_ctl[0].lead, FighterBrain.LEAD_MAX, 1e-6, "control: LEAD_MAX")
	var f_on := _counting(rig.tr[flank], lock_t)
	assert_eq(f_on[0].kind, K.FLANK_LEFT)
	assert_almost_eq(f_on[0].lead, FighterBrain.REACTION_LEAD, 1e-6, "the FLANK's grant shapes its lead")
	var s_on := _counting(rig.tr[solo], lock_t)
	var s_ctl := _counting(_c.solo.tr[0], 0.0)
	assert_eq(s_on[0].kind, s_ctl[0].kind, "the refused solo flies its own alternation")
	assert_almost_eq(s_on[0].lead, FighterBrain.LEAD_MAX, 1e-6)
	assert_almost_eq(s_on[0].t, s_ctl[0].t, DT, "and at the control's time")
	_drop(rig)


func _role_idx2(rig: Dictionary, squad: SquadController, role: int) -> int:
	for k in rig.fighters.size():
		if _alive(rig.fighters[k]) and squad.role_of(rig.fighters[k]) == role:
			return k
	return -1


## True when [param tr] has a counting latch after [param after_t].
func _has_counting(tr: Dictionary, after_t: float) -> bool:
	return not _counting(tr, after_t).is_empty()


func test_row1_other_order_solo_ticked_first_still_refused() -> void:
	var rig := _rig([_v(1), _v(2)], true, [], [SEED, SEED, SEED + 1])
	var squad: SquadController = rig.fighters[1].squad
	var lead := _role_idx2(rig, squad, R.LEAD)
	var flank := _role_idx2(rig, squad, R.FLANK_LEFT)
	var state := {"msg": null, "left": 4}
	_run(rig, 2.0, func(r: Dictionary) -> void:
		if state.msg == null and r.t >= 0.5:
			state.msg = _post(r, T.TARGET_MARKED, &"sniper", Vector2(1000, 500), Vector2.RIGHT, 2),
		func(r: Dictionary) -> bool:
			if state.msg != null:
				state.left -= 1
			return state.left <= 0)
	var msg: SquadComms.Message = state.msg
	var ch: SquadComms = rig.ch
	assert_eq(ch.claim_result(msg, _id(rig.fighters[0])), SquadComms.CLAIM_NONE, "the solo, ticked first, is refused")
	assert_eq(ch.claim_result(msg, _id(rig.fighters[flank])), -1)
	assert_eq(ch.claim_result(msg, _id(rig.fighters[lead])), 1)
	_drop(rig)


func test_row1_late_squad_solo_takes_minus_one_on_the_outer_lane() -> void:
	var rig := _rig([_v(1), _v(2)], true, [Vector2(0, -230), Vector2(-1500, -230)], [SEED, SEED, SEED + 1])
	var squad: SquadController = rig.fighters[1].squad
	var lead := _role_idx2(rig, squad, R.LEAD)
	var flank := _role_idx2(rig, squad, R.FLANK_LEFT)
	var solo := 0
	var cfg: FighterConfig = rig.fighters[0].config
	var state := {"msg": null, "post_i": -1, "checked": false}
	_run(rig, 40.0, func(r: Dictionary) -> void:
		if state.msg == null and r.t >= 0.3:
			state.msg = _post(r, T.TARGET_MARKED, &"sniper", Vector2(640, 400), Vector2.RIGHT, 2)
			state.post_i = r.tick
		elif state.msg != null and r.tick == state.post_i + 2:
			for k in [lead, flank]:
				(r.fighters[k] as Node2D).global_position += Vector2(3000, 0)
		,
		func(r: Dictionary) -> bool:
			if state.msg != null and not state.checked and r.tick == state.post_i + 4:
				state.checked = true
				var ch: SquadComms = r.ch
				assert_eq(ch.claim_result(state.msg, _id(r.fighters[solo])), -1, "the solo, on the left, read it first: -1")
				assert_eq(ch.claim_result(state.msg, _id(r.fighters[flank])), SquadComms.CLAIM_NONE, "the FLANK's required -1 is refused")
				assert_eq(ch.claim_result(state.msg, _id(r.fighters[lead])), 1, "the LEAD's required +1 is granted")
			var last := 0.0
			for k in [solo, lead, flank]:
				var c := _counting(r.tr[k], 0.0)
				if c.is_empty():
					return false
				last = maxf(last, c[0].t)
			return r.t > last + 3.0)
	var s: Dictionary = _counting(rig.tr[solo])[0]
	var f: Dictionary = _counting(rig.tr[flank])[0]
	var l: Dictionary = _counting(rig.tr[lead])[0]
	assert_eq(s.kind, K.FLANK_LEFT)
	assert_almost_eq(s.lead, FighterBrain.REACTION_LEAD, 1e-6)
	assert_almost_eq((s.lane as Vector2).length(), cfg.pass_offset + 2.0 * cfg.flank_lane_gap, 1e-3, "the solo flies the outer lane")
	assert_eq(f.kind, K.FLANK_LEFT, "the refused FLANK flies its role flank")
	assert_almost_eq((f.lane as Vector2).length(), cfg.pass_offset, 1e-3, "on its own lane")
	assert_almost_eq(f.lead, FighterBrain.LEAD_MAX, 1e-6, "with its clamped lead")
	assert_eq(l.kind, K.FLANK_RIGHT)
	assert_almost_eq(l.lead, FighterBrain.REACTION_LEAD, 1e-6)
	var sep := _min_sep(rig, solo, flank, mini(s.i, f.i), maxi(s.i, f.i) + 180)
	assert_gte(sep, 2.0 * _hull(rig.fighters[solo]), "the solo's and the FLANK's run lines stay 2 hull radii apart (%.1f)" % sep)
	_drop(rig)


# ── Row 1b: a trio, two marks ───────────────────────────────────────────────────────────────────

## The shift of S a reaction lead makes against a control's trace on the same tick: (REACTION_LEAD - the control's lead) x player velocity.
func _expected_shift(ctrl_tr: Dictionary, i: int) -> Vector2:
	return Vector2(PLAYER_SPEED, 0.0) * (FighterBrain.REACTION_LEAD - float(ctrl_tr.lead[i]))


func test_row1b_trio_two_marks_flanks_then_the_lead() -> void:
	var rig := _rig([_v(3)], true)
	var squad: SquadController = rig.fighters[0].squad
	var lead := _role_idx2(rig, squad, R.LEAD)
	var fl := _role_idx2(rig, squad, R.FLANK_LEFT)
	var fr := _role_idx2(rig, squad, R.FLANK_RIGHT)
	var ctrl: Dictionary = _c.trio
	assert_eq(fr, 2, "the killed fighter is the control's")
	var state := {"m1": null, "m2": null, "i1": -1, "checked1": false, "lead_ready": true}
	_run(rig, 30.0, func(r: Dictionary) -> void:
		if state.m1 == null and r.t >= 3.0:
			state.m1 = _post(r, T.TARGET_MARKED, &"sniper", Vector2(900, 500), Vector2.RIGHT, 2)
			state.i1 = r.tick
		if absf(r.t - TRIO_KILL_T) < DT * 0.5 and _alive(r.fighters[fr]):
			r.fighters[fr].free()
		if state.m2 == null and r.t >= 4.5:
			state.m2 = _post(r, T.TARGET_MARKED, &"sniper", Vector2(900, 500), Vector2.RIGHT, 2),
		func(r: Dictionary) -> bool:
			if state.m1 != null and not state.checked1 and r.tick == state.i1 + 4:
				state.checked1 = true
				var ch: SquadComms = r.ch
				assert_eq(ch.claim_result(state.m1, _id(r.fighters[fl])), -1, "FLANK_LEFT granted -1")
				assert_eq(ch.claim_result(state.m1, _id(r.fighters[fr])), 1, "FLANK_RIGHT granted +1")
				assert_eq(ch.claim_result(state.m1, _id(r.fighters[lead])), SquadComms.CLAIM_NONE, "the LEAD never asked")
				state.lead_ready = _brain(r.fighters[lead]).react_ready(T.TARGET_MARKED)
				for k in [fl, fr]:
					var i: int = state.i1 + 2
					var want: Vector2 = (ctrl.tr[k].start[i] as Vector2) + _expected_shift(ctrl.tr[k], i)
					assert_almost_eq((r.tr[k].start[i] as Vector2).distance_to(want), 0.0, 2.0, "flank %d: S shifted at its first post-grant derivation" % k)
					assert_eq(r.tr[k].kind[i], ctrl.tr[k].kind[i], "its kind is its role's")
			return _has_counting(r.tr[lead], 4.5) and _has_counting(r.tr[fl], 4.5) and r.t > (_counting(r.tr[lead], 4.5)[0].t + 3.0))
	assert_true(state.lead_ready, "the LEAD never called claim(), so its cooldown never started")
	var ch: SquadComms = rig.ch
	assert_eq(ch.claim_result(state.m2, _id(rig.fighters[fl])), SquadComms.CLAIM_NONE, "FLANK_LEFT ignores the second mark: its cooldown runs to 6.0 s")
	assert_eq(ch.claim_result(state.m2, _id(rig.fighters[lead])), 1, "the LEAD claims the side opposite its one flank")
	var l: Dictionary = _counting(rig.tr[lead], 4.5)[0]
	var f: Dictionary = _counting(rig.tr[fl], 4.5)[0]
	var lc: Dictionary = _counting(ctrl.tr[lead], 4.5)[0]
	var fc: Dictionary = _counting(ctrl.tr[fl], 4.5)[0]
	assert_eq(l.kind, K.FLANK_RIGHT)
	assert_almost_eq(l.lead, FighterBrain.REACTION_LEAD, 1e-6)
	assert_eq(f.kind, K.FLANK_LEFT, "FLANK_LEFT flies its role flank")
	assert_almost_eq(f.lead, FighterBrain.REACTION_LEAD, 1e-6, "with the lead its first grant gave it")
	assert_eq(lc.kind, K.FRONTAL, "control: the LEAD stays FRONTAL")
	assert_almost_eq(lc.lead, FighterBrain.LEAD_MAX, 1e-6)
	assert_almost_eq(fc.lead, FighterBrain.LEAD_MAX, 1e-6, "control: the flank's clamped lead")
	var sep := _min_sep(rig, lead, fl, mini(l.i, f.i), maxi(l.i, f.i) + 180)
	assert_gte(sep, 2.0 * _hull(rig.fighters[lead]), "the two run lines stay 2 hull radii apart (%.1f)" % sep)
	_drop(rig)


# ── Rows 2, 3, 9: marks out of range, late, in range ────────────────────────────────────────────

## A solo run with a mark 2500 px from it, posted at 0.3 s and expiring at 3.3 s; the solo is moved into range at 3.6 s. With
## [param relocation] the marker's REPOSITION at 2.0 s keeps the mark claimable. Returns the claim state at 4.0 s.
func _late_solo(relocation: bool) -> Dictionary:
	var rig := _rig([_v(1)], true)
	var f: Fighter = rig.fighters[0]
	var state := {"msg": null, "out": {}}
	_run(rig, 4.0, func(r: Dictionary) -> void:
		if state.msg == null and r.t >= 0.3:
			state.msg = _post(r, T.TARGET_MARKED, &"sniper", Vector2(3000, 400), Vector2.RIGHT, 2)
		if relocation and absf(r.t - 2.0) < DT * 0.5:
			_post(r, T.REPOSITION, &"sniper", Vector2(3000, 400))
		if absf(r.t - 3.6) < DT * 0.5:
			f.global_position = Vector2(2500, 300))
	var b := _brain(f)
	var res: int = (rig.ch as SquadComms).claim_result(state.msg, _id(f))
	var out := {"result": res, "ready": b.react_ready(T.TARGET_MARKED), "kind": b._reaction_kind}
	_drop(rig)
	return out


func test_row2_a_mark_after_its_ttl_is_not_claimed_unless_the_marker_relocated() -> void:
	var late := _late_solo(false)
	assert_eq(late.result, SquadComms.CLAIM_NONE, "the mark expired at 3.3 s: nothing to claim at 3.6 s")
	assert_true(late.ready, "and no request was made")
	assert_eq(late.kind, -1)
	var kept := _late_solo(true)
	assert_ne(kept.result, SquadComms.CLAIM_NONE, "the marker's REPOSITION kept the mark claimable: a late fighter still claims")
	assert_false(kept.ready)
	assert_gte(kept.kind, 0, "and the slot holds the flank")


func test_row9_the_response_range_is_1800_px_from_the_mark() -> void:
	for case in [[1799.0, true], [1801.0, false]]:
		var rig := _rig([_v(1)], true)
		var f: Fighter = rig.fighters[0]
		var state := {"msg": null}
		_run(rig, 0.5, func(r: Dictionary) -> void:
			if state.msg == null and r.t >= 0.1:
				var mark_pos: Vector2 = f.global_position + Vector2(float(case[0]) / 1.0, 0.0)
				state.msg = _post(r, T.TARGET_MARKED, &"sniper", mark_pos, Vector2.RIGHT, 2),
			func(r: Dictionary) -> bool:
				return state.msg != null and r.tick >= 18 + 5)
		var asked: bool = not _brain(f).react_ready(T.TARGET_MARKED)
		assert_eq(asked, bool(case[1]), "a mark %.0f px away: requested = %s" % [case[0], case[1]])
		_drop(rig)


func test_row3_a_mark_posted_on_the_runs_entry_leaves_that_pass_unchanged() -> void:
	var rig := _rig([_v(2)], true)
	var squad: SquadController = rig.fighters[0].squad
	var lead := _role_idx2(rig, squad, R.LEAD)
	var ctrl: Dictionary = _c.pair
	var state := {"posted": false, "from": -1}
	_run(rig, 24.0, func(r: Dictionary) -> void:
		if not state.posted and _has_counting(r.tr[lead], 0.0):
			state.posted = true
			state.from = r.tick - 1
			_post(r, T.TARGET_MARKED, &"sniper", Vector2(900, 500), Vector2.RIGHT, 2),
		func(r: Dictionary) -> bool:
			return state.posted and r.tr[lead].phase.back() == P.TURN)
	var tr: Dictionary = rig.tr[lead]
	var n: int = tr.phase.size()
	for i in range(state.from, n):
		assert_eq(tr.start[i], ctrl.tr[lead].start[i], "tick %d: the latched pass is the control's" % i)
		assert_almost_eq((tr.pos[i] as Vector2).distance_to(ctrl.tr[lead].pos[i]), 0.0, 1e-3, "and so is the fighter's track")
	_drop(rig)


# ── Rows 4, 7, 13: a boost, a second boost, a breach pass ───────────────────────────────────────

const T_BOOST := 3.0

## Row 4's run: G-pair, a boost at T_BOOST with the LEAD in APPROACH and the player still moving, a second one 2.0 s later; to the end of
## the first counting pass of both fighters. Computed once (rows 4, 7 and 13 read it).
var _boost_run := {}


func _boost_pair() -> Dictionary:
	if not _boost_run.is_empty():
		return _boost_run
	var rig := _rig([_v(2)], true)
	var squad: SquadController = rig.fighters[0].squad
	var lead := _role_idx2(rig, squad, R.LEAD)
	var flank := _role_idx2(rig, squad, R.FLANK_LEFT)
	var st := {"i1": -1, "i2": -1, "snap": {}, "after": {}, "at_salvo": {}}
	_run(rig, 30.0, func(r: Dictionary) -> void:
		if st.i1 < 0 and r.t >= T_BOOST:
			st.i1 = r.tick
			_post(r, T.PLAYER_BOOSTING, &"player", Vector2(900, 500), Vector2.RIGHT)
		if st.i1 >= 0 and st.i2 < 0 and r.t >= T_BOOST + 2.0:
			st.i2 = r.tick
			var b := _brain(r.fighters[lead])
			st.snap = {"kind": b._reaction_kind, "lead": b._reaction_lead, "at": b._reaction_read_at, "ready": b.react_ready(T.PLAYER_BOOSTING)}
			_post(r, T.PLAYER_BOOSTING, &"player", Vector2(900, 500), Vector2.RIGHT),
		func(r: Dictionary) -> bool:
			if st.i2 >= 0 and r.tick == st.i2 + 2:
				var b := _brain(r.fighters[lead])
				st.after = {"kind": b._reaction_kind, "lead": b._reaction_lead, "at": b._reaction_read_at, "ready": b.react_ready(T.PLAYER_BOOSTING)}
			if st.at_salvo.is_empty() and r.t >= T_BOOST + 0.8 + 3 * DT:
				var sb := _brain(r.fighters[lead])
				st.at_salvo = {"kind": sb._reaction_kind, "hold": sb._reaction_hold_until}
			var lc := _counting(r.tr[lead], T_BOOST)
			var fc := _counting(r.tr[flank], T_BOOST)
			return not lc.is_empty() and not fc.is_empty() and r.t > maxf(lc[0].t, fc[0].t) + 3.0)
	_boost_run = {"at_salvo": st.at_salvo, "tr": rig.tr, "lead": lead, "flank": flank, "i1": st.i1, "snap": st.snap, "after": st.after, "player": rig.player.global_position,
		"hull": _hull(rig.fighters[lead])}
	_drop(rig)
	return _boost_run


func test_row4_boost_turns_the_pair_into_a_pincer_with_the_reaction_lead() -> void:
	var run := _boost_pair()
	var ctrl: Dictionary = _c.pair
	var lead: int = run.lead
	var flank: int = run.flank
	var l: Dictionary = _counting(run.tr[lead], T_BOOST)[0]
	var f: Dictionary = _counting(run.tr[flank], T_BOOST)[0]
	var lc: Dictionary = _counting(ctrl.tr[lead], T_BOOST)[0]
	assert_eq(l.kind, K.FLANK_RIGHT, "the LEAD flies the flank opposite its FLANK_LEFT mate")
	assert_almost_eq(l.lead, FighterBrain.REACTION_LEAD, 1e-6)
	assert_eq(f.kind, K.FLANK_LEFT, "the FLANK keeps its role flank")
	assert_almost_eq(f.lead, FighterBrain.REACTION_LEAD, 1e-6)
	assert_eq(lc.kind, K.FRONTAL, "control: the LEAD attacks FRONTAL")
	assert_almost_eq(lc.lead, FighterBrain.LEAD_MAX, 1e-6)
	var i: int = run.i1 + 1
	var want: Vector2 = (ctrl.tr[flank].start[i] as Vector2) + _expected_shift(ctrl.tr[flank], i)
	assert_almost_eq((run.tr[flank].start[i] as Vector2).distance_to(want), 0.0, 2.0, "the FLANK's S shifted at its first post-read derivation")
	assert_eq(run.tr[flank].kind[i], ctrl.tr[flank].kind[i])
	assert_lt(((l.start as Vector2) - (run.player as Vector2)).x * ((f.start as Vector2) - (run.player as Vector2)).x, 0.0,
			"the two pass starts lie on opposite sides of the heading line")
	var sep: float = _min_sep_tr(run.tr, lead, flank, mini(l.i, f.i), maxi(l.i, f.i) + 180)
	assert_gte(sep, 2.0 * float(run.hull), "the two run lines stay 2 hull radii apart (%.1f)" % sep)


func test_row7_a_second_boost_inside_the_cooldown_changes_nothing() -> void:
	var run := _boost_pair()
	assert_false(run.snap.ready, "the cooldown was running when the second boost was posted")
	assert_eq(run.after.kind, run.snap.kind, "the slot's kind is unchanged")
	assert_eq(run.after.lead, run.snap.lead)
	assert_eq(run.after.at, run.snap.at, "and so is its write time")
	assert_false(run.after.ready, "no cooldown was restarted")


func test_row13_a_breach_latch_does_not_spend_the_slot() -> void:
	var run := _boost_pair()
	var ctrl: Dictionary = _c.pair
	var breach: Array = _breaches(run.tr[run.lead])
	assert_eq(breach.size(), 1)
	assert_eq(_breaches(ctrl.tr[run.lead]).size(), 1, "control: the same breach")
	assert_true(breach[0].breach)
	assert_eq(breach[0].kind, K.FRONTAL, "the breach pass is FRONTAL")
	assert_eq(breach[0].flown, 0, "and spent nothing")
	assert_gt(breach[0].t, T_BOOST, "the boost was read before it")
	var counting: Dictionary = _counting(run.tr[run.lead], T_BOOST)[0]
	assert_eq(counting.flown, 1, "the next counting latch flew the reaction")
	assert_eq(counting.kind, K.FLANK_RIGHT)
	assert_eq(_counting(ctrl.tr[run.lead], T_BOOST)[0].kind, K.FRONTAL, "control: FRONTAL")


func _min_sep_tr(tr: Array, a: int, b: int, from_i: int, to_i: int) -> float:
	return _min_sep({"tr": tr}, a, b, from_i, to_i)


# ── Rows 5, 6, 8, 10: bomber, corvette, a quiet channel, a boost read mid-run ───────────────────

## The bomber's run line start that puts the far side at [param far] (-1 = left of the heading the player moves along, +1 = right).
func _bomb_start(far: int) -> Vector2:
	return Vector2(940, 900) if far < 0 else Vector2(940, 150)


## G-solo, a bomber line at 1.5 s (the far side is the left); with [param second] a second one from the other side at 5.0 s, past the cooldown.
func _bomber_solo(second: bool) -> Dictionary:
	var rig := _rig([_v(1)], true)
	var f: Fighter = rig.fighters[0]
	var st := {"first": false, "second": false, "ready_before": false, "ready_after": false}
	_run(rig, 30.0, func(r: Dictionary) -> void:
		if not st.first and r.t >= 1.5:
			st.first = true
			_post(r, T.BEGIN_ATTACK, &"bomber", _bomb_start(-1), Vector2.UP)
		if second and not st.second and r.t >= 5.0:
			st.second = true
			st.ready_before = _brain(f).react_ready(T.BEGIN_ATTACK)
			_post(r, T.BEGIN_ATTACK, &"bomber", _bomb_start(1), Vector2.DOWN),
		func(r: Dictionary) -> bool:
			if st.second and r.tick == int(round(5.0 / DT)) + 3:
				st.ready_after = _brain(f).react_ready(T.BEGIN_ATTACK)
			return _has_counting(r.tr[0], 0.0))
	var out := {"latch": _counting(rig.tr[0])[0], "ready_before": st.ready_before, "ready_after": st.ready_after,
		"offset": (f.config as FighterConfig).pass_offset, "gap": (f.config as FighterConfig).flank_lane_gap}
	_drop(rig)
	return out


func test_row5_bomber_line_solo_flies_the_far_side_on_the_outer_lane() -> void:
	var run := _bomber_solo(false)
	var l: Dictionary = run.latch
	var cl: Dictionary = _counting(_c.solo.tr[0])[0]
	assert_eq(l.kind, K.FLANK_LEFT, "the far side of a line that starts on the right of the player")
	assert_almost_eq((l.lane as Vector2).length(), run.offset + 2.0 * run.gap, 1e-3, "on the outer lane")
	assert_almost_eq(l.t, cl.t, 3.0, "at about the control's time (the outer lane is a longer lead-in)")
	assert_eq(cl.kind, K.FLANK_RIGHT, "control: its own alternation")
	assert_almost_eq((cl.lane as Vector2).length(), run.offset, 1e-3, "on the inner lane")
	assert_eq(l.flown, 1)


func test_row19_a_second_bomber_line_from_the_other_side_changes_nothing() -> void:
	var one := _bomber_solo(false)
	var two := _bomber_solo(true)
	assert_true(two.ready_before, "the first reaction's cooldown had run out")
	assert_true(two.ready_after, "the second line spent no cooldown: no field landed")
	assert_eq(two.latch.kind, one.latch.kind, "the far side of the first line")
	assert_eq(two.latch.lane, one.latch.lane)
	assert_almost_eq(two.latch.t, one.latch.t, DT, "at the same latch")


func test_row5_bomber_line_pair_lead_attacks_from_the_far_side_sigma() -> void:
	var rig := _rig([_v(2)], true)
	var squad: SquadController = rig.fighters[0].squad
	var lead := _role_idx2(rig, squad, R.LEAD)
	var flank := _role_idx2(rig, squad, R.FLANK_LEFT)
	var ctrl: Dictionary = _c.pair
	var cl: Dictionary = _counting(ctrl.tr[lead])[0]
	var far := -1 if int(cl.side) > 0 else 1  # the side the control's LEAD does not take
	var state := {"posted": false}
	_run(rig, 30.0, func(r: Dictionary) -> void:
		if not state.posted and r.t >= 1.5:
			state.posted = true
			_post(r, T.BEGIN_ATTACK, &"bomber", _bomb_start(far), Vector2.UP),
		func(r: Dictionary) -> bool:
			return _has_counting(r.tr[lead], 0.0) and _has_counting(r.tr[flank], 0.0))
	var l: Dictionary = _counting(rig.tr[lead])[0]
	assert_eq(l.kind, K.FRONTAL, "the LEAD stays FRONTAL")
	assert_eq(int(l.side), far, "from the far side of the bomb line")
	assert_ne(int(cl.side), far, "control: the other side")
	var f: Dictionary = _counting(rig.tr[flank])[0]
	var fc: Dictionary = _counting(ctrl.tr[flank])[0]
	assert_eq(f.kind, fc.kind, "the FLANK is unchanged")
	assert_almost_eq(f.lead, fc.lead, 1e-6)
	_drop(rig)


func test_row6_a_corvette_salvo_holds_the_run_in_for_a_second() -> void:
	var rig := _rig([_v(1)], true)
	var ctrl: Dictionary = _c.solo
	var cl: Dictionary = _counting(ctrl.tr[0])[0]
	var state := {"posted_at": -1.0}
	_run(rig, 30.0, func(r: Dictionary) -> void:
		if state.posted_at < 0.0 and r.t >= cl.t - 0.5:
			state.posted_at = r.t
			_post(r, T.BEGIN_ATTACK, &"corvette", Vector2(900, 500), Vector2.RIGHT),
		func(r: Dictionary) -> bool:
			return _has_counting(r.tr[0], 0.0))
	var l: Dictionary = _counting(rig.tr[0])[0]
	assert_gte(l.t, state.posted_at + 1.0 - DT, "the counting latch waits for message + 1.0 s")
	assert_lt(cl.t, state.posted_at + 1.0 - 0.25, "control: its latch came at message + 0.5 s")
	assert_almost_eq(l.lead, FighterBrain.REACTION_LEAD, 1e-6)
	assert_almost_eq(cl.lead, FighterBrain.LEAD_MAX, 1e-6)
	assert_false(l.breach)
	_drop(rig)


func test_row8_a_quiet_channel_hashes_like_no_channel() -> void:
	var rig := _rig([_v(2)], true)
	rig.do_hash = true
	var out := {"hash": 0}
	_run(rig, 20.5, Callable(), func(r: Dictionary) -> bool:
		if r.tick == 1200:
			out.hash = r.hash
			return true
		return false)
	assert_ne(out.hash, 0)
	assert_eq(out.hash, _c.pair.hash20, "position, velocity, phase, pass_kind, lead and rounds of both fighters over 20 s")
	_drop(rig)


func test_row10_a_boost_read_mid_run_waits_for_the_next_counting_latch() -> void:
	var rig := _rig([_v(2)], true)
	var squad: SquadController = rig.fighters[0].squad
	var lead := _role_idx2(rig, squad, R.LEAD)
	var ctrl: Dictionary = _c.pair
	var state := {"posted": false, "from": -1}
	_run(rig, 34.0, func(r: Dictionary) -> void:
		if not state.posted and not (r.tr[lead].latches as Array).is_empty():
			state.posted = true
			state.from = r.tick - 1
			_post(r, T.PLAYER_BOOSTING, &"player", Vector2(900, 500), Vector2.RIGHT),
		func(r: Dictionary) -> bool:
			return (_counting(r.tr[lead]) as Array).size() >= 2)
	var tr: Dictionary = rig.tr[lead]
	var breach: Dictionary = (tr.latches as Array)[0]
	assert_true(breach.breach, "the first latch is the breach pass, mid-run when the boost was read")
	var i := int(state.from)
	while i < tr.phase.size() and tr.phase[i] != P.TURN:
		assert_eq(tr.start[i], ctrl.tr[lead].start[i], "tick %d: the latched pass is the control's" % i)
		i += 1
	var counting: Array = _counting(tr)
	var first: Dictionary = counting[0]
	var seen := 0
	for j in range(i + 1, int(first.i) - 1):
		if not tr.latched[j]:
			seen += 1
			assert_eq(tr.kind[j], K.FLANK_RIGHT, "tick %d: every unlatched derivation has the reacting flank" % j)
	assert_gt(seen, 100, "and there were plenty")
	assert_eq(first.kind, K.FLANK_RIGHT)
	assert_almost_eq(first.lead, FighterBrain.REACTION_LEAD, 1e-6)
	assert_eq(first.flown, 1, "spent")
	assert_eq(_counting(ctrl.tr[lead])[0].kind, K.FRONTAL, "control: FRONTAL at its first counting latch")
	var second: Dictionary = counting[1]
	assert_eq(second.kind, K.FRONTAL, "the one after is the role pass")
	assert_lte(second.lead, FighterBrain.LEAD_MAX + 1e-6, "with its clamped lead")
	assert_eq(second.flown, 1)
	_drop(rig)



# ── Row 11: the safety bound, through the seam ──────────────────────────────────────────────────

## A pair whose LEAD cannot latch (an open-ended squad hold, the flank never ticked), a boost at T_HELD, `reaction_hold` 3.0 s. With
## [param release] the LEAD is let go 2.9 s after the read. Returns the ticks the slot was set and cleared and the LEAD's latches.
const T_HELD := 7.5


func _held_lead(release: bool) -> Dictionary:
	var rig := _rig([_v(2)], true, [], [], func(c: FighterConfig) -> void:
		c.reposition_max = 600.0
		c.lead_wait_max = 600.0)
	var squad: SquadController = rig.fighters[0].squad
	var lead := _role_idx2(rig, squad, R.LEAD)
	var flank := _role_idx2(rig, squad, R.FLANK_LEFT)
	rig.frozen = [flank]
	var b := _brain(rig.fighters[lead])
	b.reaction_hold = 3.0
	var st := {"posted": false, "set": -1, "cleared": -1, "was_holding": false}
	_run(rig, 14.0, func(r: Dictionary) -> void:
		if not st.posted and r.t >= T_HELD:
			st.posted = true
			_post(r, T.PLAYER_BOOSTING, &"player", Vector2(900, 500), Vector2.RIGHT)
		if release and st.set >= 0 and r.tick == st.set + 173:
			b.config.lead_wait_max = 0.0,
		func(r: Dictionary) -> bool:
			if st.set < 0 and b._reaction_lead >= 0.0:
				st.set = r.tick
			elif st.set >= 0 and st.cleared < 0 and b._reaction_lead < 0.0:
				st.cleared = r.tick
			st.was_holding = st.was_holding or b.is_holding()
			if release:
				return st.set >= 0 and (not (r.tr[lead].latches as Array).is_empty() or r.tick > st.set + 200)
			return st.cleared >= 0 and r.tick > st.cleared + 5)
	var out := {"set": st.set, "cleared": st.cleared, "latches": rig.tr[lead].latches, "holding": st.was_holding,
		"kind_after": rig.tr[lead].kind.back(), "lead_after": b._reaction_lead}
	_drop(rig)
	return out


func test_row11_the_bound_drops_an_unspent_reaction_at_exactly_the_hold() -> void:
	var run := _held_lead(false)
	assert_true(run.holding, "the LEAD was held at its station all along")
	assert_gt(run.set, 0, "the boost landed")
	assert_eq(run.cleared - run.set, 180, "dropped at 3.0 s (2.99 s: still there)")
	assert_true((run.latches as Array).is_empty(), "never latched: nothing spent it")
	assert_ne(run.kind_after, K.FLANK_RIGHT, "the next derivation is the role pass")


func test_row11_released_to_latch_at_2_9_s_it_is_flown() -> void:
	var run := _held_lead(true)
	assert_eq((run.latches as Array).size(), 1, "released at 2.9 s: it ran")
	var l: Dictionary = run.latches[0]
	assert_eq(l.kind, K.FLANK_RIGHT)
	assert_almost_eq(l.lead, FighterBrain.REACTION_LEAD, 1e-6)
	assert_eq(l.flown, 1)
	assert_lt(l.i - run.set, 180, "inside the bound")


func test_row11_the_shipped_bound_is_the_calibrated_constant() -> void:
	var b := FighterBrain.new()
	assert_eq(b.reaction_hold, FighterBrain.REACTION_HOLD)
	assert_gte(FighterBrain.REACTION_HOLD, 24.0, "never below the round-4 measurement plus its margin")
	b.free()


# ── Row 14: a role change while a reaction is held ──────────────────────────────────────────────

const T_JOIN := 10.0
## The far joiner arrives later: the board re-sorts by distance to the target hint at a join, and until about 12 s the old LEAD (flying to
## its reaction station) is farther from it than its mate, so the LEAD would change hands.
const T_JOIN_FAR := 12.0


## A pair, a third fighter joining its squad at T_JOIN (near the target hint, or far from it), to the old LEAD's next counting latch + 3 s.
## With [param comms] a boost is posted at T_BOOST; without, it is the control.
func _join_run(near: bool, comms: bool) -> Dictionary:
	var join_t := T_JOIN if near else T_JOIN_FAR
	var rig := _rig([_v(2)], comms)
	var squad: SquadController = rig.fighters[0].squad
	var lead := _role_idx2(rig, squad, R.LEAD)
	var st := {"posted": false, "joined": false}
	_run(rig, 34.0, func(r: Dictionary) -> void:
		if comms and not st.posted and r.t >= T_BOOST:
			st.posted = true
			_post(r, T.PLAYER_BOOSTING, &"player", Vector2(900, 500), Vector2.RIGHT)
		if not st.joined and r.t >= join_t:
			st.joined = true
			var hint: Vector2 = squad.target_position_hint
			_join(r, r.fighters[0], hint + (Vector2(0, -60) if near else Vector2(0, -2500)), SEED + 5),
		func(r: Dictionary) -> bool:
			var c := _counting(r.tr[lead], join_t)
			return not c.is_empty() and r.t > c[0].t + 3.0)
	var out := {"tr": rig.tr, "lead": lead, "role": squad.role_of(rig.fighters[lead]), "roles": squad.member_count(), "join_t": join_t}
	_drop(rig)
	return out


func _role_kind(role: int) -> int:
	match role:
		R.FLANK_LEFT: return K.FLANK_LEFT
		R.FLANK_RIGHT: return K.FLANK_RIGHT
		R.REAR: return K.REAR
		_: return K.FRONTAL


func test_row14_a_demoted_lead_flies_its_new_role_pass_with_the_reaction_lead() -> void:
	var run := _join_run(true, true)
	var ctrl := _join_run(true, false)
	var l: Dictionary = _counting(run.tr[run.lead], T_JOIN)[0]
	var c: Dictionary = _counting(ctrl.tr[ctrl.lead], T_JOIN)[0]
	assert_true(run.role == R.FLANK_LEFT or run.role == R.FLANK_RIGHT, "the old LEAD became a FLANK")
	assert_eq(l.kind, _role_kind(run.role), "it flies its new role's kind, not the slot's")
	assert_almost_eq(l.lead, FighterBrain.REACTION_LEAD, 1e-6, "and the reaction lead still applies")
	assert_eq(c.kind, _role_kind(ctrl.role), "control: its role's kind")
	assert_almost_eq(c.lead, FighterBrain.LEAD_MAX, 1e-6, "with its clamped lead")


func test_row14_a_lead_with_both_flanks_manned_flies_frontal_with_the_reaction_lead() -> void:
	var run := _join_run(false, true)
	var ctrl := _join_run(false, false)
	var l: Dictionary = _counting(run.tr[run.lead], T_JOIN_FAR)[0]
	var c: Dictionary = _counting(ctrl.tr[ctrl.lead], T_JOIN_FAR)[0]
	assert_eq(run.role, R.LEAD, "the old LEAD is still the LEAD")
	assert_eq(l.kind, K.FRONTAL, "both flanks manned: it never changes its side")
	assert_almost_eq(l.lead, FighterBrain.REACTION_LEAD, 1e-6)
	assert_eq(c.kind, _role_kind(ctrl.role), "control: its role's kind")
	assert_eq(ctrl.role, R.LEAD)
	assert_almost_eq(c.lead, FighterBrain.LEAD_MAX, 1e-6)


# ── Rows 12, 16, 19 ─────────────────────────────────────────────────────────────────────────────

func test_row12_a_trio_boost_shifts_all_three_and_keeps_the_lead_frontal() -> void:
	var rig := _rig([_v(3)], true)
	var squad: SquadController = rig.fighters[0].squad
	var lead := _role_idx2(rig, squad, R.LEAD)
	var ctrl: Dictionary = _c.trio
	var st := {"i1": -1}
	_run(rig, 30.0, func(r: Dictionary) -> void:
		if st.i1 < 0 and r.t >= T_BOOST:
			st.i1 = r.tick
			_post(r, T.PLAYER_BOOSTING, &"player", Vector2(900, 500), Vector2.RIGHT),
		func(r: Dictionary) -> bool:
			var last := 0.0
			for k in 3:
				var c := _counting(r.tr[k], T_BOOST)
				if c.is_empty():
					return false
				last = maxf(last, c[0].t)
			return r.t > last + 3.0)
	var i: int = st.i1 + 1
	var latches: Array[Dictionary] = []
	for k in 3:
		var want: Vector2 = (ctrl.tr[k].start[i] as Vector2) + _expected_shift(ctrl.tr[k], i)
		assert_almost_eq((rig.tr[k].start[i] as Vector2).distance_to(want), 0.0, 2.0, "member %d: S shifted at its first post-read derivation" % k)
		assert_eq(rig.tr[k].kind[i], ctrl.tr[k].kind[i], "member %d keeps its kind" % k)
		var l: Dictionary = _counting(rig.tr[k], T_BOOST)[0]
		assert_almost_eq(l.lead, FighterBrain.REACTION_LEAD, 1e-6, "member %d: its next counting latch leads by the reaction lead" % k)
		latches.append(l)
	assert_eq(latches[lead].kind, K.FRONTAL, "both flanks manned: the LEAD keeps FRONTAL")
	for k in 3:
		for l: Dictionary in _counting(ctrl.tr[k]):
			assert_lte(l.lead, FighterBrain.LEAD_MAX + 1e-6, "control: every comms-off lead is the clamped one")
	var from_i := 99999
	var to_i := 0
	for l: Dictionary in latches:
		from_i = mini(from_i, int(l.i))
		to_i = maxi(to_i, int(l.i))
	for a in 3:
		for b in range(a + 1, 3):
			var sep := _min_sep(rig, a, b, from_i, to_i + 180)
			assert_gte(sep, 2.0 * _hull(rig.fighters[a]), "members %d and %d keep 2 hull radii over the pass (%.1f)" % [a, b, sep])
	_drop(rig)


func test_row16_a_boost_read_outside_combat_is_dropped() -> void:
	for phase in [P.DISENGAGE, P.IDLE, P.RETURNING]:
		var rig := _rig([_v(2)], true)
		for f in rig.fighters:
			_brain(f).enter_phase(phase)
		var st := {"posted": false, "dirty": 0}
		_run(rig, 3.0, func(r: Dictionary) -> void:
			if not st.posted and r.t >= 0.5:
				st.posted = true
				_post(r, T.PLAYER_BOOSTING, &"player", Vector2(900, 500), Vector2.RIGHT),
			func(r: Dictionary) -> bool:
				for f in r.fighters:
					if _alive(f) and (_brain(f)._reaction_lead >= 0.0 or _brain(f)._reaction_kind >= 0):
						st.dirty += 1
				return false)
		assert_eq(st.dirty, 0, "phase %s: the slot stays empty on every tick" % P.keys()[phase])
		for f in rig.fighters:
			if _alive(f):
				assert_true(_brain(f).react_ready(T.PLAYER_BOOSTING), "phase %s: no cooldown was spent" % P.keys()[phase])
		_drop(rig)


func test_row19_a_corvette_salvo_after_a_boost_keeps_the_pincer_and_adds_the_hold() -> void:
	var rig := _rig([_v(2)], true)
	var squad: SquadController = rig.fighters[0].squad
	var lead := _role_idx2(rig, squad, R.LEAD)
	var ctrl: Dictionary = _c.pair
	var st := {"boost": false, "salvo": false, "snap": {}}
	_run(rig, 30.0, func(r: Dictionary) -> void:
		if not st.boost and r.t >= T_BOOST:
			st.boost = true
			_post(r, T.PLAYER_BOOSTING, &"player", Vector2(900, 500), Vector2.RIGHT)
		if not st.salvo and r.t >= T_BOOST + 0.8:
			st.salvo = true
			_post(r, T.BEGIN_ATTACK, &"corvette", Vector2(900, 500), Vector2.RIGHT),
		func(r: Dictionary) -> bool:
			if st.salvo and st.snap.is_empty() and r.t >= T_BOOST + 0.8 + 3 * DT:
				var b := _brain(r.fighters[lead])
				st.snap = {"kind": b._reaction_kind, "side": b._reaction_side, "hold": b._reaction_hold_until, "lead": b._reaction_lead}
			return _has_counting(r.tr[lead], T_BOOST))
	assert_eq(st.snap.kind, K.FLANK_RIGHT, "the pincer kind is kept")
	assert_eq(st.snap.side, 1.0, "and its side")
	assert_gt(st.snap.hold, -INF, "and the salvo's hold was added")
	assert_almost_eq(st.snap.lead, FighterBrain.REACTION_LEAD, 1e-6)
	var l: Dictionary = _counting(rig.tr[lead], T_BOOST)[0]
	assert_eq(l.kind, K.FLANK_RIGHT)
	assert_almost_eq(l.lead, FighterBrain.REACTION_LEAD, 1e-6)
	var boost_only := _boost_pair()
	assert_eq(boost_only.at_salvo.kind, K.FLANK_RIGHT, "control: the boost alone holds the same pincer kind")
	assert_eq(boost_only.at_salvo.hold, -INF, "and has no hold field")
	assert_eq(_counting(ctrl.tr[lead], T_BOOST)[0].kind, K.FRONTAL, "control: FRONTAL")
	_drop(rig)


# ── Rows 18, 18b, 18c: a reaction and a solo's loiter ───────────────────────────────────────────

## C-solo's loiter: the index of its arrival tick, of the first tick of the REPOSITION that ends in it, and the loiter run's latch.
func _solo_loiter() -> Dictionary:
	var tr: Dictionary = _c.solo.tr[0]
	var arrive := -1
	for i in tr.loiter.size():
		if tr.loiter[i]:
			arrive = i
			break
	var repo := arrive
	while repo > 0 and tr.phase[repo - 1] == P.REPOSITION:
		repo -= 1
	var run: Dictionary = {}
	for l: Dictionary in tr.latches:
		if l.skipped:
			run = l
	var next: Dictionary = _counting(tr, run.t)[0]
	return {"arrive": arrive, "repo": repo, "run": run, "next": next}


## The far side of a line that starts [param right_of_player] px to the right of the (still) player: the left, FLANK_LEFT.
func _bomb_right_of(rig: Dictionary) -> Vector2:
	return (rig.player.global_position as Vector2) + Vector2(500, 0)


func test_row18_a_reaction_read_in_a_loiter_that_ignores_the_slot_waits_for_the_run_after() -> void:
	var geo := _solo_loiter()
	assert_gt(geo.arrive, 0, "C-solo loiters")
	assert_true(geo.run.skipped)
	var ctrl: Dictionary = _c.solo.tr[0]
	var rig := _rig([_v(1)], true)
	var f: Fighter = rig.fighters[0]
	var cfg: FighterConfig = f.config
	var st := {"posted": false}
	_run(rig, 45.0, func(r: Dictionary) -> void:
		if not st.posted and r.tick == int(geo.arrive) + 30:
			st.posted = true
			_post(r, T.BEGIN_ATTACK, &"bomber", _bomb_right_of(r), Vector2.UP),
		func(r: Dictionary) -> bool:
			return st.posted and _counting(r.tr[0], float(geo.run.t) + 0.1).size() >= 1)
	var tr: Dictionary = rig.tr[0]
	for i in range(int(geo.arrive) + 31, int(geo.run.i)):
		assert_eq(tr.start[i], ctrl.start[i], "tick %d: pass_start equals the control's through the loiter" % i)
	var run: Dictionary = {}
	for l: Dictionary in tr.latches:
		if l.skipped:
			run = l
	assert_true(run.skipped, "the loiter's run began with the slot unused")
	assert_eq(run.kind, geo.run.kind, "it latches from the held station with the control's kind")
	assert_eq(run.flown, 0, "and spends nothing")
	var next: Dictionary = _counting(tr, run.t)[0]
	assert_eq(next.kind, K.FLANK_LEFT, "the next counting latch flies the far side")
	assert_almost_eq((next.lane as Vector2).length(), cfg.pass_offset + 2.0 * cfg.flank_lane_gap, 1e-3, "on the outer lane")
	assert_eq(next.flown, 1)
	assert_eq(geo.next.kind, K.FLANK_RIGHT, "control: its own alternation")
	assert_almost_eq((geo.next.lane as Vector2).length(), cfg.pass_offset, 1e-3, "on the inner lane")
	_drop(rig)


## 18b / 18c: the bomber line on the REPOSITION's first tick; with [param claim] a mark read on the arrival tick; the inside-the-loiter probes.
func _stored_before_loiter(claim: bool, arrive_hint: int = -1) -> Dictionary:
	var geo := _solo_loiter()
	var rig := _rig([_v(1)], true)
	var f: Fighter = rig.fighters[0]
	var b := _brain(f)
	var st := {"bomb": false, "arrive": -1, "boost": false, "mark": false, "mark_early": false, "msg_early": null, "msg_in": null, "probe": {},
		"claims_before": 0}
	_run(rig, 45.0, func(r: Dictionary) -> void:
		if not st.bomb and r.tick == int(geo.repo):
			st.bomb = true
			_post(r, T.BEGIN_ATTACK, &"bomber", _bomb_right_of(r), Vector2.UP)
		if claim and not st.mark_early and r.tick == arrive_hint - 1:
			st.mark_early = true
			st.msg_early = _post(r, T.TARGET_MARKED, &"sniper", Vector2(1500, 500), Vector2.RIGHT, 2)
		if st.arrive >= 0 and not st.boost and r.tick == st.arrive + 30:
			st.boost = true
			_post(r, T.PLAYER_BOOSTING, &"player", Vector2(900, 500), Vector2.RIGHT)
		if st.arrive >= 0 and not claim and not st.mark and r.tick == st.arrive + 36:
			st.mark = true
			st.claims_before = (r.ch as SquadComms)._claim_queue.size()
			st.msg_in = _post(r, T.TARGET_MARKED, &"sniper", Vector2(1500, 500), Vector2.RIGHT, 2),
		func(r: Dictionary) -> bool:
			if st.arrive < 0 and b._loiter_time >= 0.0:
				st.arrive = r.tick - 1
				st.probe.uses_slot = b._loiter_uses_slot
				# edge (a): the bound falls due 0.5 s into the loiter.
				b.reaction_hold = ((r.ch as SquadComms).time - b._reaction_read_at) + 0.5
			if st.arrive >= 0 and r.tick == st.arrive + 30 + 4 and not claim:
				st.probe.lead_after_boost = b._reaction_lead
				st.probe.boost_ready = b.react_ready(T.PLAYER_BOOSTING)
				st.probe.kind_mid = b._reaction_kind
			if st.arrive >= 0 and r.tick == st.arrive + 36 + 4 and not claim:
				st.probe.claim_msg = b._claim_msg
				st.probe.mark_ready = b.react_ready(T.TARGET_MARKED)
				st.probe.kind_after_mark = b._reaction_kind
			if claim and st.arrive >= 0 and r.tick == st.arrive + 4:
				st.probe.claim_msg = b._claim_msg
				st.probe.granted = (r.ch as SquadComms).claim_result(st.msg_early, b.get_instance_id())
				st.probe.kind_after_claim = b._reaction_kind
			return st.arrive >= 0 and (r.tr[0].latches as Array).any(func(l: Dictionary) -> bool: return int(l.i) > int(st.arrive)))
	var latch: Dictionary = {}
	for l: Dictionary in rig.tr[0].latches:
		if int(l.i) > int(st.arrive):
			latch = l
	var out := {"tr": rig.tr[0], "arrive": st.arrive, "probe": st.probe, "latch": latch, "geo": geo, "cfg": f.config,
		"claim_queue_unchanged": true}
	_drop(rig)
	return out


func test_row18b_a_reaction_stored_before_the_loiter_freezes_s_through_it() -> void:
	var run := _stored_before_loiter(false)
	var tr: Dictionary = run.tr
	var a: int = run.arrive
	assert_gt(a, 0, "the REPOSITION still ended in the loiter")
	assert_true(run.probe.uses_slot, "the slot shaped S when the loiter began")
	assert_almost_eq((tr.start[a + 1] as Vector2).distance_to(tr.start[a]), 0.0, 2.0, "pass_start is continuous across loiter entry")
	var latch: Dictionary = run.latch
	for i in range(a + 1, int(latch.i)):
		assert_almost_eq((tr.start[i] as Vector2).distance_to(tr.start[a + 1]), 0.0, 2.0, "tick %d: constant through the loiter" % i)
	assert_eq(latch.kind, K.FLANK_LEFT, "the loiter's run flies the far side")
	assert_almost_eq((latch.lane as Vector2).length(), run.cfg.pass_offset + 2.0 * run.cfg.flank_lane_gap, 1e-3, "on the outer lane")
	assert_eq(latch.flown, 1, "and spends the slot")
	assert_false(latch.skipped)
	assert_eq(run.probe.lead_after_boost, -1.0, "(i) a boost inside the frozen loiter is ignored")
	assert_true(run.probe.boost_ready, "and spends no cooldown")
	assert_gte(run.probe.kind_mid, 0, "(ii) the bound falling due 0.5 s in does not clear the slot")
	assert_null(run.probe.claim_msg, "(iii) a mark inside the frozen loiter makes no claim")
	assert_true(run.probe.mark_ready)
	assert_eq(run.geo.run.kind, K.FLANK_LEFT)
	assert_almost_eq((run.geo.run.lane as Vector2).length(), run.cfg.pass_offset, 1e-3, "control: the inner lane")


func test_row18c_a_claim_granted_inside_the_frozen_loiter_changes_nothing() -> void:
	var plain := _stored_before_loiter(false)
	var run := _stored_before_loiter(true, plain.arrive)
	assert_eq(run.arrive, plain.arrive, "every tick before the arrival is 18b's")
	assert_null(run.probe.claim_msg, "the grant was read and dropped")
	assert_ne(run.probe.granted, SquadComms.CLAIM_NONE, "the channel keeps that side reserved")
	assert_eq(run.probe.kind_after_claim, FighterBrain.PassKind.FLANK_LEFT, "no slot field changed")
	assert_eq(run.latch.kind, plain.latch.kind, "the loiter's run latches as 18b's")
	assert_eq(run.latch.lane, plain.latch.lane)
	assert_almost_eq(run.latch.lead, plain.latch.lead, 1e-6)
	assert_eq(run.latch.t, plain.latch.t)


# ── Rows 15, 17: a director-spawned pair (tests/helpers/fighter_reaction_pair.gd) ──────────────────

const PAIR: GDScript = preload("res://tests/helpers/fighter_reaction_pair.gd")
## The calibration's longest case (DECISIONS.md, Phase 14 t4): layout 2, boost at 3.0 s, turn-back 4 s.
const LONGEST_LAYOUT := 2
const LONGEST_BOOST_AT := 3.0
const LONGEST_TURN_BACK := 4.0


## The §42 run on the longest calibrated case: boost -> the next counting latch of each fighter. Run once, in `before_all()`.
func _calibrated_interval() -> Dictionary:
	var pair = PAIR.make(self, LONGEST_LAYOUT)
	pair.script_42(LONGEST_BOOST_AT, LONGEST_TURN_BACK)
	var n: int = pair.fighters.size()
	var spent := [-1.0, -1.0]
	var flown0 := [0, 0]
	while pair.t < 90.0:
		pair.step()
		if pair.boost_t < 0.0:
			continue
		var done := true
		for k in n:
			if spent[k] < 0.0 and pair.alive(k):
				if pair.brain(k).reactions_flown > flown0[k]:
					spent[k] = pair.t
				else:
					done = false
		if done:
			break
	var out := {"boost_t": pair.boost_t, "spent": spent, "worst": maxf(spent[0], spent[1]) - pair.boost_t}
	pair.free_world()
	return out


func test_row15_the_boost_to_next_latch_interval_fits_the_safety_bound() -> void:
	var m: Dictionary = _c.director
	assert_gt(m.boost_t, 0.0, "the encounter's own sensor reported the boost")
	gut.p("row 15: boost at %.2f s, next counting latches at %.2f / %.2f s: interval %.2f s (REACTION_HOLD %.1f s)" %
			[m.boost_t, m.spent[0], m.spent[1], m.worst, FighterBrain.REACTION_HOLD])
	assert_gt(m.spent[0], 0.0, "the first fighter flew its reaction")
	assert_gt(m.spent[1], 0.0, "the second too")
	assert_lte(m.worst, FighterBrain.REACTION_HOLD - 2.0, "the bound is the measured interval + 2 s, never the interval itself")


## Row 17: the pair fights the holding player for 6 s, a stub boost is posted on the encounter's channel, then the player jumps 2000 px away
## for [param away] s and (with [param back]) returns beside the fighters. Returns what the fighters did.
func _search_run(comms: bool, away: float, back: bool) -> Dictionary:
	var pair = PAIR.make(self, 0, comms)
	var squad: SquadController = pair.fighters[0].squad
	var lead := 0 if squad.role_of(pair.fighters[0]) == R.LEAD else 1
	var out := {"slot_in_search": false, "phase_in_search": false, "reengaged": false, "lifecycles": [], "latches": [], "cleared_tick": -1,
		"returning_tick": -1, "empty_after": true, "lead": lead, "mate_role": squad.role_of(pair.fighters[1 - lead])}
	var stub := Node2D.new()
	pair.root().add_child(stub)
	var home: Vector2 = pair.player.global_position
	var st := {"posted": false, "gone_at": -1.0, "back": false, "back_at": -1.0, "hid": false}
	var t_end := 90.0
	while pair.t < t_end:
		pair.step(Vector2.ZERO)
		if not st.posted and pair.t >= 6.0:
			st.posted = true
			if comms:
				pair.encounter.comms.post(T.PLAYER_BOOSTING, stub, &"player", home, Vector2.RIGHT)
		if st.posted and st.gone_at < 0.0 and pair.t >= 6.1:
			st.gone_at = pair.t
			pair.player.global_position = home + Vector2(2000, 0)
		if st.gone_at >= 0.0 and back and not st.back and pair.t >= st.gone_at + away:
			st.back = true
			st.back_at = pair.t
			pair.player.global_position = pair.centroid() + Vector2(250, 0)
		for k in 2:
			var b: FighterBrain = pair.brain(k)
			var lc: int = pair.lifecycle(k)
			var has := b._reaction_lead >= 0.0 or b._reaction_kind >= 0
			if lc == AnchorIdle.Lifecycle.SEARCHING and not back and not st.hid:
				st.hid = true
				pair.player.global_position += Vector2(4000, 0)  # nowhere near where the search looks
			if lc == AnchorIdle.Lifecycle.SEARCHING and k == lead:
				out.slot_in_search = has
				out.phase_in_search = b.phase == P.RETURNING
			if lc == AnchorIdle.Lifecycle.REENGAGE:
				out.reengaged = true
			if lc == AnchorIdle.Lifecycle.RETURNING and k == lead and out.returning_tick < 0:
				out.returning_tick = pair.tick_count
			if out.returning_tick >= 0 and pair.tick_count > out.returning_tick + 2 and k == lead and has:
				out.empty_after = false
		if back:
			var c: Array = pair.traces[lead].latches.filter(func(l: Dictionary) -> bool: return st.back and l.t > st.back_at and not l.breach and not l.skipped)
			if not c.is_empty():
				out.latches = c
				break
		elif out.returning_tick >= 0 and pair.tick_count > out.returning_tick + 60:
			break
	pair.free_world()
	return out


func test_row17_a_search_keeps_the_slot_and_the_next_latch_flies_it() -> void:
	var on := _search_run(true, 2.5, true)
	var off := _search_run(false, 2.5, true)
	assert_true(on.slot_in_search, "the slot is held through SEARCHING")
	assert_true(on.phase_in_search, "while the fighter is in Phase.RETURNING")
	assert_true(on.reengaged, "REENGAGE followed")
	assert_false((on.latches as Array).is_empty())
	assert_false((off.latches as Array).is_empty())
	if (on.latches as Array).is_empty() or (off.latches as Array).is_empty():
		return
	var opposite: int = K.FLANK_RIGHT if on.mate_role == R.FLANK_LEFT else K.FLANK_LEFT
	assert_eq(on.latches[0].kind, opposite, "the LEAD's next counting latch flies the flank opposite its mate")
	assert_almost_eq(on.latches[0].lead, FighterBrain.REACTION_LEAD, 1e-6)
	assert_eq(on.latches[0].flown, 1)
	assert_eq(off.latches[0].kind, K.FRONTAL, "control: FRONTAL")


func test_row17_a_search_that_expires_into_a_home_bound_return_clears_the_slot() -> void:
	var run := _search_run(true, 0.0, false)
	assert_true(run.slot_in_search, "the slot was held while searching")
	assert_gt(run.returning_tick, 0, "the search expired into a home-bound RETURNING")
	assert_true(run.empty_after, "the slot is cleared and stays empty")



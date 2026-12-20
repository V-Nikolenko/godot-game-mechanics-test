extends GutTest
## The §42 acceptance replay (Phase 14 t15, docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md §2.16; task plan
## docs/plans/cmxl2g0ve02s6qs2yd3yoa3kk/3-plan.md): the final design scenario plays out by itself from ONE director-spawned
## `strike_group`, and provably because of the squad messages.
##
## "Without a level script": nothing here moves or spawns an enemy. Only the PLAYER is scripted (P1-P6 of §2.16, a reactive script, the
## same in both runs); damage is real `HurtBox.received_damage` emits standing in for shots. The replay runs twice on the same
## `encounter_seed`, once as shipped and once with `EncounterDirector.comms_enabled = false` (no channel: no sensor, post, reaction, regroup
## or reinforcement), both in `before_all()`; every message-driven row asserts the comms-on behaviour AND that the control did something
## observably different, except A8's control claim, dropped by owner decision (the test's comment). Form: FULL (both runs to their §2.16
## ends; the measurement that chose it is in DECISIONS.md, Phase 14 t15).
##
## Two owner-approved script details (2026-12-14): P1 also waits for the missile corvette to enter HOLD_ARC (it reads the boost only there;
## in APPROACH the drain rule drops it on every seed), and P3 is the approved -H x 300 px/s turn-back. Seed 9 is the first that shows
## every other row both ways (seed 7: the bomber is already MINE before the read, A4; seeds 8 / 10: no repair inside the 5.0 s hold, A9).
##
## Hand-ticked at 1/60 s in an Open Space harness world (physics off, `collision_mask` 0, position integrated from `velocity`, the director
## by `tick()`), never a frame yielded: pooled rounds are recycled synchronously every 30 ticks. The event log (channel posts and reactions,
## every phase change, doors, the fighters' RUN_IN latches) is kept in memory; each run prints ONE summary line, the first failing check
## of a run prints at most 200 log lines around its tick, and the whole log only under `--verbose`.
##
## Measured on the pinned seed (ticks of 1/60 s from the spawn; see the summary lines for the run's own figures): recorded in DECISIONS.md,
## Phase 14 t15. Nothing here was play-tested.
const HARNESS := preload("res://tests/helpers/enemy_ai_harness.gd")
const T := SquadComms.Type
const FK := FighterBrain.PassKind
const LC := AnchorIdle.Lifecycle
const Door := CarrierHangars.Door

const DT := 1.0 / 60.0
## The pinned seed (DECISIONS.md, Phase 14 t15: why this one).
const SEED := 9
const PLAYER_START := Vector2.ZERO
## The anchor 1400 px ahead of the player (the strike group's own `anchor_distance`).
const ANCHOR := Vector2(0.0, -1400.0)

# The player script (§2.16).
const P1_MAX := 8.0
const P1_NEAR := 900.0
const P1_NEAR_COUNT := 3
const BOOST_FAST := 700.0
const BOOST_FAST_S := 1.5
const BOOST_SLOW := 420.0
const BOOST_SLOW_S := 1.0
const TURN_BACK := 300.0
const P3_MAX := 6.0
const P4_NO_CANDIDATE_MAX := 4.0
const HIT_GAP_TICKS := 12  # 0.2 s
const HIT_FRACTION := 0.4  # of max health, in three hits
const WARD_HOLD := 5.0  # the support's `damaged_ward_hold`
const CONTROL_P5_AFTER_HIT := 5.5
const P6_AFTER_LAUNCH := 0.5
const P6_MAX_AFTER_P5 := 12.0
const CONTROL_END_AFTER_P5 := 1.0
## No run lasts longer than this (s); the longest the §2.16 caps allow is ≈ 3 + 24 + 6 + 5 + 12.
const RUN_MAX := 75.0

# The rows' numbers.
const SWARM_LEAD := 0.6
const SWARM_WINDOW := 3.0
const CORVETTE_TELEGRAPH_MAX := 1.0
const REAR_SECTOR_DEG := 60.0
const DAMAGED_WARD_FRACTION := 0.75
const CONTROL_WARD_S := 2.0
const SNIPER_FAR := 1200.0
const CARRIER_MIN := 1200.0
const CARRIER_MAX := 1600.0
const CARRIER_DOORS := 3.0
const CARRIER_LAUNCH := 3.8
const DUMP_HALF := 100

var _on: Dictionary = {}
var _off: Dictionary = {}
## The comms-on run's boost post tick: the control reads the swarm over the same window.
var _boost_post_on: int = -1


func before_all() -> void:
	_on = _replay(true)
	_off = _replay(false)
	for r: Dictionary in [_on, _off]:
		gut.p(_run_summary(r))
		if OS.is_stdout_verbose():
			for e: Array in r.events:
				print("[%s %d] %s" % [r.label, e[0], e[1]])


# ── The replay ───────────────────────────────────────────────────────────────────────────────────

class Run:
	extends RefCounted
	var comms_on: bool
	var harness: RefCounted
	var director: EncounterDirector
	var enc: Encounter
	var container: Node2D
	var player: CharacterBody2D
	var tick: int = 0
	var seen: Dictionary = {}  # Node -> label
	var labels: Dictionary = {}  # label -> Node
	var counts: Dictionary = {}  # family -> n
	var last_phase: Dictionary = {}  # label -> int
	var log_cursor: int = 0
	var damaged_cursor: int = 0
	var r: Dictionary = {}


func _replay(comms_on: bool) -> Dictionary:
	var run := Run.new()
	run.comms_on = comms_on
	var r := {
		"label": "on" if comms_on else "off", "fail": [], "events": [], "seed": SEED,
		"p2": -1, "p3_end": -1, "p4": -1, "p5": -1, "p6": -1, "end": -1, "h": Vector2.ZERO,
		"player_vel": [], "player_pos": [],
		"swarm": [], "latches": {}, "slots": {}, "fighters": [], "lead": "", "mate_role": -1, "lead_boost_read": -1,
		"marks": [], "mark_seen": {}, "first_grant": {}, "bomber": [], "bomber_read": -1, "telegraphs": [], "razor_attacks": [],
		"sniper_locks": [], "sniper_far": false, "wounded": "", "hits": [], "damaged_posts": [], "ward": [], "repairs": [],
		"kill": -1, "lc_before": {}, "lc_after": {}, "regrouping_ticks": [], "engaged_after_break": true,
		"posts": {}, "reacts": {}, "carrier": {}, "doors": [], "launches": [], "a3_cap": false, "a7_cap": false,
		"control_lock_latch": -1,
	}
	run.r = r
	_build(run)
	var script := {"stage": 1, "p4_wait": 0, "hit_k": 0, "no_cand": 0}
	var max_ticks := int(RUN_MAX / DT)
	while run.tick < max_ticks:
		run.tick += 1
		if not _script_step(run, script):
			break
		run.player.global_position += run.player.velocity * DT
		(r.player_vel as Array).append(run.player.velocity)
		(r.player_pos as Array).append(run.player.global_position)
		var live := run.enc.live_members()
		for m: Node2D in live:
			_adopt_seen(run, m)
		_record_pre(run, live)
		for m: Node2D in live:
			if is_instance_valid(m) and not m.is_queued_for_deletion():
				var before := m.global_position
				m._physics_process(DT)
				m.global_position = before + (m as CharacterBody2D).velocity * DT
		run.director.tick(DT)
		# A member that joined this tick (the reinforcement carrier, a hangar's children) is seen in the tick it joined.
		for m: Node2D in run.enc.live_members():
			_adopt_seen(run, m)
		_record_post(run, live)
		if run.tick % 30 == 0:
			_recycle(run)
	if run.tick >= max_ticks:
		(r.fail as Array).append([run.tick, "the run hit RUN_MAX %.0f s" % RUN_MAX])
	r.end = run.tick
	# The launched children: members of the summoning encounter, on its channel.
	var kids_ok := not (r.launches as Array).is_empty()
	for e: Array in r.launches:
		for kid: Variant in e[2]:
			if not is_instance_valid(kid) or not run.enc.has_member(kid as Node2D) or run.enc.comms == null \
					or _brain(kid as Node).comms != run.enc.comms:
				kids_ok = false
	r.kids_ok = kids_ok
	if run.comms_on:
		_boost_post_on = int(r.get("boost_post", -1))
	_free(run)
	return r


func _build(run: Run) -> void:
	run.harness = HARNESS.open_space()
	add_child(run.harness.root)
	run.player = run.harness.player
	run.player.global_position = PLAYER_START
	run.player.velocity = Vector2.ZERO
	run.container = Node2D.new()
	run.container.name = "EnemyContainer"
	run.harness.root.add_child(run.container)
	run.director = EncounterDirector.new()
	run.director.manual_tick = true
	run.director.dynamic_enabled = false
	run.director.encounter_seed = SEED
	run.director.comms_enabled = run.comms_on
	run.harness.root.add_child(run.director)
	run.director.setup(run.container, run.harness.root)
	var def: EncounterDefinition = null
	for d: EncounterDefinition in EncounterCatalog.hub_dynamic():
		if d.id == &"strike_group":
			def = d
	run.enc = run.director.spawn_at(def, PLAYER_START + ANCHOR)
	if run.enc.comms != null:
		run.enc.comms.record = true
	for m: Node2D in run.enc.live_members():
		_adopt_seen(run, m)


func _free(run: Run) -> void:
	var root: Node = run.harness.root
	if root.get_parent() != null:
		root.get_parent().remove_child(root)
	root.free()


## A member seen for the first time: hand-ticked from now on, labelled `<family><n>`, its signals recorded.
func _adopt_seen(run: Run, m: Node2D) -> void:
	if run.seen.has(m):
		return
	m.set_physics_process(false)
	(m as CollisionObject2D).collision_mask = 0
	var family := m.scene_file_path.get_file().get_basename()
	var n: int = run.counts.get(family, 0)
	run.counts[family] = n + 1
	var label := "%s%d" % [family, n]
	run.seen[m] = label
	run.labels[label] = m
	var b := _brain(m)
	run.last_phase[label] = -1 if b == null else int(b.get(&"phase"))
	if m is Fighter:
		(run.r.fighters as Array).append(label)
		run.r.latches[label] = []
		run.r.slots[label] = []
	if m is Carrier:
		var c := m as Carrier
		run.r.carrier = {"label": label, "spawn": run.tick, "first_phase": -1, "dist": [], "in_enc": run.enc.has_member(c),
				"same_comms": b.get(&"comms") == run.enc.comms and run.enc.comms != null,
				"d0": c.global_position.distance_to(run.player.global_position)}
		c.hangars().door_changed.connect(func(id: StringName, d: int) -> void:
			(run.r.doors as Array).append([id, d, run.tick])
			_event(run, "%s door %s -> %s" % [label, id, Door.keys()[d]]))
		c.hangars().launched.connect(func(id: StringName, kids: Array) -> void:
			(run.r.launches as Array).append([id, run.tick, kids.duplicate()])
			_event(run, "%s launched %d from %s" % [label, kids.size(), id]))
	if m is SupportShip:
		(b as SupportShipBrain).repaired.connect(func(ward: Node, amount: int) -> void:
			(run.r.repairs as Array).append([run.tick, run.seen.get(ward, "?"), amount])
			_event(run, "support repaired %s +%d" % [run.seen.get(ward, "?"), amount]))
	_event(run, "%s joins at (%.0f, %.0f)" % [label, m.global_position.x, m.global_position.y])


func _brain(m: Node) -> EnemyBrain:
	return m.get_node_or_null("Brain") as EnemyBrain


func _node(run: Run, label: String) -> Node2D:
	var n: Variant = run.labels.get(label)
	if n == null or not is_instance_valid(n) or (n as Node).is_queued_for_deletion():
		return null
	return n as Node2D


func _event(run: Run, text: String) -> void:
	(run.r.events as Array).append([run.tick, text])


# ── The player script (P1-P6) ────────────────────────────────────────────────────────────────────

## Sets the player's velocity for this tick and applies this tick's scripted damage. False ends the run.
func _script_step(run: Run, s: Dictionary) -> bool:
	var r := run.r
	var t := run.tick
	run.player.velocity = Vector2.ZERO
	match int(s.stage):
		1:  # P1 hold until engaged, >= 3 combat members within 900 px and the corvette holding at range (owner decision, DECISIONS t15)
			if run.enc.engaged() and _near_count(run) >= P1_NEAR_COUNT and int(r.get("corvette_holding", -1)) >= 0:
				s.stage = 2
				r.p2 = t
				r.h = (run.enc.anchor - run.player.global_position).normalized().rotated(PI / 2.0)
				_event(run, "P2 boost, H (%.2f, %.2f)" % [r.h.x, r.h.y])
			elif float(t) * DT > P1_MAX:
				return _script_fail(run, "P1: not engaged with %d within %.0f px and the corvette in HOLD_ARC after %.0f s" % [
						P1_NEAR_COUNT, P1_NEAR, P1_MAX])
	if int(s.stage) == 2:
		var e := float(t - int(r.p2)) * DT
		if e < BOOST_FAST_S - 1e-9:
			run.player.velocity = (r.h as Vector2) * BOOST_FAST
		elif e < BOOST_FAST_S + BOOST_SLOW_S - 1e-9:
			run.player.velocity = (r.h as Vector2) * BOOST_SLOW
		else:
			s.stage = 3
			r.p3 = t
			_event(run, "P3 turn back")
	if int(s.stage) == 3:
		if _razor_committed_since(run, int(r.p3)):
			s.stage = 4
			r.p3_end = t
			_event(run, "P3 ends: the Razor committed; the player holds")
		elif float(t - int(r.p3)) * DT > P3_MAX:
			return _script_fail(run, "P3: the Razor never entered WINDUP / FEINT_WINDUP within %.0f s" % P3_MAX)
		else:
			run.player.velocity = -(r.h as Vector2) * TURN_BACK
	if int(s.stage) == 4:
		if _p4_due(run):
			s.stage = 5
			_event(run, "P4 due")
	if int(s.stage) == 5:
		var f := _pick_wounded(run)
		if f == null:
			s.no_cand = int(s.no_cand) + 1
			if float(s.no_cand) * DT > P4_NO_CANDIDATE_MAX:
				return _script_fail(run, "P4: no live fighter other than the ward that the support accepts, for %.0f s" % P4_NO_CANDIDATE_MAX)
		else:
			r.wounded = run.seen[f]
			r.p4 = t
			r.ward_at_p4 = _ward_label(run)
			s.stage = 6
			_event(run, "P4 wounds %s (the support's ward is %s)" % [r.wounded, r.ward_at_p4])
	if int(s.stage) == 6:
		var k := int(s.hit_k)
		if k < 3 and t == int(r.p4) + k * HIT_GAP_TICKS:
			var f := _node(run, r.wounded)
			if f != null:
				var be := f as BaseEnemy
				var dmg := int(round(float(be.health.max_health) * HIT_FRACTION / 3.0))
				be.hurt_box.received_damage.emit(dmg)
				(r.hits as Array).append([t, be.health.current_health, be.health.max_health])
				_event(run, "hit %s for %d -> %d" % [r.wounded, dmg, be.health.current_health])
			s.hit_k = k + 1
		if _p5_due(run):
			var sup := _support(run)
			r.p5 = t
			if sup != null:
				r.lc_before = _lifecycles(run)
				r.kill = t
				var be := sup as BaseEnemy
				be.hurt_box.received_damage.emit(be.health.current_health)
				_event(run, "P5 kills the support")
			s.stage = 7
	if int(s.stage) == 7:
		if _p6_due(run):
			r.p6 = t
			_event(run, "P6 end")
			return false
	return true


func _script_fail(run: Run, msg: String) -> bool:
	(run.r.fail as Array).append([run.tick, msg])
	_event(run, "FAIL " + msg)
	return false


func _near_count(run: Run) -> int:
	var n := 0
	for m: Node2D in run.enc.live_members():
		if m.get(&"counts_toward_wave_clear") == true and m.global_position.distance_to(run.player.global_position) <= P1_NEAR:
			n += 1
	return n


func _razor_committed_since(run: Run, since: int) -> bool:
	for a: Dictionary in run.r.razor_attacks:
		if int(a.tick) >= since:
			return true
	return false


## The LEAD's first non-breach latch after its boost read (control: after P2) and every claimant's of the first granted mark, each
## capped at `REACTION_HOLD` after its message (a cap reached is recorded and fails A3 / A7 in the rows).
func _p4_due(run: Run) -> bool:
	var r := run.r
	var cap := int(ceil(FighterBrain.REACTION_HOLD / DT))
	var lead: String = r.lead
	if lead == "":
		return false
	var after: int = int(r.lead_boost_read) if run.comms_on else int(r.p2)
	if after < 0:
		after = int(r.p2)
	if _first_counting_latch(r, lead, after).is_empty():
		if run.tick - int(r.p2) < cap:
			return false
		r.a3_cap = true
	if run.comms_on and not (r.first_grant as Dictionary).is_empty():
		for label: String in r.first_grant.grantees:
			if _first_counting_latch(r, label, int(r.first_grant.tick)).is_empty():
				if run.tick - int(r.first_grant.posted) < cap:
					return false
				r.a7_cap = true
	return true


func _p5_due(run: Run) -> bool:
	var r := run.r
	if int(r.p4) < 0:
		return false
	if not run.comms_on:
		return run.tick >= int(r.p4) + int(round(CONTROL_P5_AFTER_HIT / DT))
	var post060 := _trailing_post(r)
	if post060.is_empty():
		return run.tick >= int(r.p4) + int(round(CONTROL_P5_AFTER_HIT / DT))  # no trailing post: A9 fails, the chain goes on
	if _ward_label(run) == r.wounded and not _repairs_of(r, r.wounded, int(post060.tick)).is_empty():
		return true
	return run.tick >= int(post060.tick) + int(round(WARD_HOLD / DT))


func _p6_due(run: Run) -> bool:
	var r := run.r
	var cap := int(ceil(FighterBrain.REACTION_HOLD / DT))
	if run.comms_on:
		var port := _door_tick(r, &"hangar_port", Door.LAUNCH)
		var done := port >= 0 and run.tick >= port + int(round(P6_AFTER_LAUNCH / DT))
		if not done and run.tick < int(r.p5) + int(round(P6_MAX_AFTER_P5 / DT)):
			return false
		if not done:
			(r.fail as Array).append([run.tick, "P6: no port LAUNCH within %.0f s of P5" % P6_MAX_AFTER_P5])
		# A mark first granted after P4 started: run on to its claimants' latches.
		if not (r.first_grant as Dictionary).is_empty() and int(r.first_grant.tick) >= int(r.p4):
			for label: String in r.first_grant.grantees:
				if _first_counting_latch(r, label, int(r.first_grant.tick)).is_empty() \
						and run.tick - int(r.first_grant.posted) < cap:
					return false
		return true
	if run.tick < int(r.p5) + int(round(CONTROL_END_AFTER_P5 / DT)):
		return false
	# Never before the LEAD's and every comms-on claimant's first non-breach latch after the first sniper LOCK, so A7 has control
	# latches (the comms-on run is replayed first; labels follow the spawn order, the same in both runs).
	if not (r.sniper_locks as Array).is_empty() and r.lead != "":
		var lock: int = r.sniper_locks[0]
		var labels: Array = [r.lead]
		labels.append_array(_on.get("first_grant", {}).get("grantees", []))
		for label: String in labels:
			if _first_counting_latch(r, label, lock).is_empty() and run.tick - lock < cap:
				return false
	return true


## P4's target: the live fighter other than the support's current ward that the support accepts, nearest the support.
func _pick_wounded(run: Run) -> Fighter:
	var sup := _support(run)
	if sup == null:
		return null
	var sb := _brain(sup) as SupportShipBrain
	var best: Fighter = null
	for label: String in run.r.fighters:
		var f := _node(run, label) as Fighter
		if f == null or f == sb.ward or not sb.is_candidate(f):
			continue
		if best == null or f.global_position.distance_to(sup.global_position) < best.global_position.distance_to(sup.global_position):
			best = f
	return best


func _support(run: Run) -> Node2D:
	for label: String in run.labels:
		if label.begins_with("support_ship"):
			return _node(run, label)
	return null


func _ward_label(run: Run) -> String:
	var sup := _support(run)
	if sup == null:
		return ""
	var w: Variant = (_brain(sup) as SupportShipBrain).ward
	if w == null or not is_instance_valid(w):
		return ""
	return run.seen.get(w, "?")


func _lifecycles(run: Run) -> Dictionary:
	var out := {}
	for m: Node2D in run.enc.live_members():
		var b := _brain(m)
		var idle: Variant = b.get(&"anchor_idle") if b != null else null
		out[run.seen.get(m, "?")] = -1 if idle == null else (idle as AnchorIdle).lifecycle()
	return out


# ── Recording ────────────────────────────────────────────────────────────────────────────────────

## Before the members tick: what a row compares against the brain's state after its tick.
func _record_pre(run: Run, live: Array[Node2D]) -> void:
	var r := run.r
	r.ship_ticks = int(r.get("ship_ticks", 0)) + live.size()
	for m: Node2D in live:
		var b := _brain(m)
		if b != null:
			b.set_meta(&"t15_phase_before", int(b.get(&"phase")))


func _record_post(run: Run, live: Array[Node2D]) -> void:
	var r := run.r
	var t := run.tick
	var comms := run.enc.comms
	# Channel log, ALLY_DAMAGED values and mark grants.
	if comms != null:
		while run.log_cursor < comms.log.size():
			var e: Array = comms.log[run.log_cursor]
			run.log_cursor += 1
			var key := "%s:%s" % [e[1], T.keys()[int(e[2])]]
			var bucket: Dictionary = r.posts if e[1] == "post" else r.reacts
			bucket[T.keys()[int(e[2])]] = int(bucket.get(T.keys()[int(e[2])], 0)) + 1
			_event(run, "%s by %s (%s)" % [key, _label_of_id(run, int(e[3])), e[4]])
			if e[1] == "post" and int(e[2]) == T.PLAYER_BOOSTING and not r.has("boost_post"):
				r.boost_post = t
		for msg: SquadComms.Message in comms.unread(T.ALLY_DAMAGED, -1, run.damaged_cursor):
			run.damaged_cursor = msg.seq
			(r.damaged_posts as Array).append({"tick": t, "label": _label_of_id(run, msg.sender_id), "value": msg.value})
	# Phase changes, by family.
	for m: Node2D in live:
		if not is_instance_valid(m):
			continue
		var label: String = run.seen.get(m, "?")
		var b := _brain(m)
		if b == null:
			continue
		var ph := int(b.get(&"phase"))
		var before := int(b.get_meta(&"t15_phase_before", -1))
		if ph != int(run.last_phase.get(label, -1)):
			run.last_phase[label] = ph
			_event(run, "%s -> %s" % [label, _phase_name(b, ph)])
			_on_phase_entered(run, m, b, label, ph)
		if m is SwarmDrone:
			_record_swarm(run, b as SwarmDroneBrain, label, before, ph)
		elif m is Bomber:
			var bb := b as BomberBrain
			(r.bomber as Array).append([t, ph, bb.ordnance_kind])
			if run.comms_on and r.bomber_read < 0 and bb._react_at.has(T.PLAYER_BOOSTING):
				r.bomber_read = t
				r.bomber_read_phase = before
		elif m is Sniper:
			# A6 (context): after its first LOCK the sniper is beyond 1200 px of the player at least once, in any phase (its RELOCATE is
			# cut short in the comms-on run by the swarm's BEGIN_ATTACK, the t5 reaction, so the phase alone is not the claim).
			if not (r.sniper_locks as Array).is_empty() and m.global_position.distance_to(run.player.global_position) > SNIPER_FAR:
				r.sniper_far = true
		elif m is Carrier and int(r.carrier.get("first_phase", 0)) == -1:
			r.carrier.first_phase = ph
	_record_fighters(run)
	# The support's ward, from P4 on.
	if int(r.p4) >= 0:
		(r.ward as Array).append([t, _ward_label(run)])
	# The carrier's distance.
	if not (r.carrier as Dictionary).is_empty():
		var c := _node(run, r.carrier.label)
		if c != null:
			(r.carrier.dist as Array).append(c.global_position.distance_to(run.player.global_position))
	# The collapse, from the kill on (the tick of the kill is the first tick after it: the kill lands before the members tick).
	if int(r.kill) >= 0:
		var lcs := _lifecycles(run)
		if t == int(r.kill):
			r.lc_after = lcs
		for label: String in lcs:
			if int(lcs[label]) == LC.REGROUPING:
				(r.regrouping_ticks as Array).append([t, label])
		if not run.enc.engaged():
			r.engaged_after_break = false


func _on_phase_entered(run: Run, m: Node2D, b: EnemyBrain, label: String, ph: int) -> void:
	var r := run.r
	var t := run.tick
	if m is RazorDrone and (ph == RazorDroneBrain.Phase.WINDUP or ph == RazorDroneBrain.Phase.FEINT_WINDUP):
		(r.razor_attacks as Array).append({"tick": t, "stop": (b as RazorDroneBrain)._hold_at,
				"ppos": run.player.global_position, "pvel": run.player.velocity, "kind": ph})
	elif m is MissileCorvette and ph == MissileCorvetteBrain.Phase.TELEGRAPH:
		(r.telegraphs as Array).append([t, (b as MissileCorvetteBrain).salvo_kind])
	elif m is MissileCorvette and ph == MissileCorvetteBrain.Phase.HOLD_ARC and int(r.get("corvette_holding", -1)) < 0:
		r.corvette_holding = t
	elif m is Sniper and ph == SniperBrain.Phase.LOCK:
		(r.sniper_locks as Array).append(t)


func _record_swarm(run: Run, b: SwarmDroneBrain, label: String, before: int, ph: int) -> void:
	var r := run.r
	var start := int(r.get("boost_post", _boost_post_on))
	if start < 0:
		return
	# Posted in tick `start`, read from `start + 1`; the window closes when channel time - posted_at reaches 3.0 s, at `start + 180`.
	var end := start + int(round(SWARM_WINDOW / DT)) - 1
	if run.tick <= start or run.tick > end:
		return
	if before == SwarmDroneBrain.Phase.APPROACH and ph == SwarmDroneBrain.Phase.APPROACH:
		(r.swarm as Array).append([run.tick, label, b.approach_aim, run.player.global_position, run.player.velocity])


func _record_fighters(run: Run) -> void:
	var r := run.r
	var t := run.tick
	var comms := run.enc.comms
	for label: String in r.fighters:
		var f := _node(run, label) as Fighter
		if f == null:
			continue
		var b := _brain(f) as FighterBrain
		var role := _role(f)
		var prev: Array = r.slots[label]
		var was_latched := not prev.is_empty() and bool(prev.back()[3])
		(r.slots[label] as Array).append([t, b._reaction_kind, b._pass_from_reaction, b._latched, b.pass_kind, role,
				b._reaction_type, b._reaction_lead])
		if b._latched and not was_latched:
			(r.latches[label] as Array).append({"tick": t, "kind": b.pass_kind, "lead": b._lead, "breach": b.latch_was_breach,
					"flown": b.reactions_flown, "role": role})
			_event(run, "%s latch %s lead %.2f%s flown %d" % [label, FK.keys()[b.pass_kind], b._lead,
					" BREACH" if b.latch_was_breach else "", b.reactions_flown])
		# The LEAD and its mate, fixed at the boost (control: at P2).
		if r.lead == "" and int(r.p2) >= 0 and role == SquadController.Role.LEAD:
			r.lead = label
		if run.comms_on and label == r.lead and int(r.lead_boost_read) < 0 and b._react_at.has(T.PLAYER_BOOSTING):
			r.lead_boost_read = t
			r.lead_boost_reaction_kind = b._reaction_kind
			r.mate_role = _mate_role(run, label)
		if not run.comms_on and label == r.lead and int(r.mate_role) < 0:
			r.mate_role = _mate_role(run, label)
		# Mark claims: the request in flight, then its grant after the flush.
		if comms != null and b._claim_msg != null:
			var msg: SquadComms.Message = b._claim_msg
			if not (r.marks as Array).has(msg):
				(r.marks as Array).append(msg)
				r.mark_seen[msg.seq] = t  # requested this tick: the mark was posted at most a tick before
	if comms != null and (r.first_grant as Dictionary).is_empty():
		for msg: SquadComms.Message in r.marks:
			if msg.grants.is_empty():
				continue
			var grantees: Array = []
			var sides: Array = []
			for id: int in msg.grants:
				grantees.append(_label_of_id(run, id))
				sides.append(int(msg.grants[id]))
			r.first_grant = {"tick": t, "posted": int(r.mark_seen[msg.seq]) - 1, "grantees": grantees,
					"sides": sides, "roles": grantees.map(func(l: String) -> int: return _role(_node(run, l)))}
			_event(run, "mark granted to %s on %s" % [grantees, sides])
			break


func _role(f: Node) -> int:
	if f == null:
		return -1
	var sq: Variant = f.get(&"squad")
	if sq == null:
		return SquadController.Role.NONE
	return (sq as SquadController).role_of(f)


func _mate_role(run: Run, lead: String) -> int:
	for label: String in run.r.fighters:
		if label != lead:
			return _role(_node(run, label))
	return -1


func _label_of_id(run: Run, id: int) -> String:
	for n: Node in run.seen:
		if is_instance_valid(n):
			if n.get_instance_id() == id:
				return run.seen[n]
			var b := _brain(n)
			if b != null and b.get_instance_id() == id:
				return run.seen[n]
	return "#%d" % id


func _phase_name(b: EnemyBrain, ph: int) -> String:
	var phases: Variant = (b.get_script() as Script).get_script_constant_map().get("Phase")
	if phases is Dictionary:
		for k: String in phases:
			if int(phases[k]) == ph:
				return k
	return str(ph)


## Pooled rounds never fly in a hand-ticked world: expire them as their lifetime would, and recycle at once (no frame is yielded, so the
## pool's deferred recycle that follows is a no-op).
func _recycle(run: Run) -> void:
	for p: Node in run.container.find_children("*", "BulletPool", true, false):
		var pool := p as BulletPool
		for b: Node in pool._active.duplicate():
			if b.has_signal(&"expired"):
				b.emit_signal(&"expired")
			pool._recycle(b)


# ── Reading the records ──────────────────────────────────────────────────────────────────────────

## The first RUN_IN latch of [param label] strictly after [param after] not made by a breach pass, or {}.
func _first_counting_latch(r: Dictionary, label: String, after: int) -> Dictionary:
	for l: Dictionary in r.latches.get(label, []):
		if int(l.tick) > after and not bool(l.breach):
			return l
	return {}


func _breaches_between(r: Dictionary, label: String, a: int, b: int) -> Array:
	var out: Array = []
	for l: Dictionary in r.latches.get(label, []):
		if int(l.tick) > a and int(l.tick) < b and bool(l.breach):
			out.append(int(l.tick))
	return out


func _trailing_post(r: Dictionary) -> Dictionary:
	for p: Dictionary in r.damaged_posts:
		if p.label == r.wounded and int(p.tick) > int(r.p4) and float(p.value) <= DAMAGED_WARD_FRACTION + 1e-6:
			return p
	return {}


func _repairs_of(r: Dictionary, label: String, after: int) -> Array:
	var out: Array = []
	for e: Array in r.repairs:
		if e[1] == label and int(e[0]) > after:
			out.append(e)
	return out


func _door_tick(r: Dictionary, id: StringName, d: int) -> int:
	for e: Array in r.doors:
		if e[0] == id and int(e[1]) == d:
			return int(e[2])
	return -1


func _flank_opposite(mate_role: int) -> int:
	return FK.FLANK_RIGHT if mate_role == SquadController.Role.FLANK_LEFT else FK.FLANK_LEFT


func _run_summary(r: Dictionary) -> String:
	var latches := ""
	for label: String in r.fighters:
		var ks: Array = []
		for l: Dictionary in r.latches[label]:
			ks.append("%d:%s%s/%.1f" % [l.tick, FK.keys()[l.kind].substr(0, 7), "b" if l.breach else "", l.lead])
		latches += " %s[%s]" % [label, ", ".join(ks)]
	return "§42 %s seed %d: %d ticks, %d ship-ticks; P2 %d P3 %d..%d P4 %d P5 %d end %d; posts %s reacts %s; latches%s; port launch %d%s" % [
		r.label, r.seed, r.end, r.ship_ticks, r.p2, r.get("p3", -1), r.p3_end, r.p4, r.p5, r.end, r.posts, r.reacts, latches,
		_door_tick(r, &"hangar_port", Door.LAUNCH), "" if (r.fail as Array).is_empty() else " FAIL %s" % [r.fail]]


# ── Checks: one dump per run ─────────────────────────────────────────────────────────────────────

var _dumped: Dictionary = {}


## Asserts [param cond]. The first failure of a run prints at most the 200 log lines around [param tick]; later ones one line each.
func _check(r: Dictionary, cond: bool, msg: String, tick: int) -> void:
	assert_true(cond, "[%s] %s" % [r.label, msg])
	if cond:
		return
	if _dumped.has(r.label):
		gut.p("[%s] also failed: %s (tick %d)" % [r.label, msg, tick])
		return
	_dumped[r.label] = true
	var ev: Array = r.events
	var at := ev.size()
	for i: int in ev.size():
		if int(ev[i][0]) >= tick:
			at = i
			break
	var lines: PackedStringArray = [_run_summary(r)]
	for i: int in range(maxi(at - DUMP_HALF, 0), mini(at + DUMP_HALF, ev.size())):
		lines.append("[%s %d] %s" % [r.label, ev[i][0], ev[i][1]])
	gut.p("\n".join(lines))


# ── The script itself ────────────────────────────────────────────────────────────────────────────

func test_both_runs_play_the_whole_script() -> void:
	for r: Dictionary in [_on, _off]:
		_check(r, (r.fail as Array).is_empty(), "every scripted step was reached: %s" % [r.fail], int(r.end))
		_check(r, int(r.p2) > 0 and int(r.p3_end) > 0 and int(r.p4) > 0 and int(r.p5) > 0, "P2-P5 happened", int(r.end))
	assert_eq(_on.p2, _off.p2, "the boost starts on the same tick in both runs (same seed, nothing differs before it)")
	# The control rows read the comms-on run's ticks (the boost post, the bomber's read), which is sound only while both runs are the
	# same world up to the boost: every phase change before it, channel lines aside, is identical.
	var a := _events_before(_on, int(_on.p2))
	var b := _events_before(_off, int(_off.p2))
	var first := -1
	for i: int in mini(a.size(), b.size()):
		if a[i] != b[i]:
			first = i
			break
	_check(_off, a.size() == b.size() and first < 0, "both runs are identical up to the boost (first difference at event %d: %s / %s)" % [
			first, a[first] if first >= 0 else "", b[first] if first >= 0 else ""], int(_off.p2))


func _events_before(r: Dictionary, tick: int) -> PackedStringArray:
	var out: PackedStringArray = []
	for e: Array in r.events:
		if int(e[0]) < tick and not String(e[1]).begins_with("post:") and not String(e[1]).begins_with("react:"):
			out.append("%d %s" % [e[0], e[1]])
	return out


func test_the_player_holds_still_from_the_turn_back_to_the_wound() -> void:
	for r: Dictionary in [_on, _off]:
		var bad := -1
		var n := 0
		for t: int in range(int(r.p3_end), int(r.p4) + 1):
			if (r.player_vel[t - 1] as Vector2) != Vector2.ZERO:
				n += 1
				if bad < 0:
					bad = t
		_check(r, n == 0, "the player is still from P3's end to P4 (first moving tick %d, %d ticks)" % [bad, n], bad)
		_check(r, int(r.p4) > int(r.p3_end), "P4 comes after P3's end", int(r.p4))


func test_p4_waits_for_the_flank_latches_and_never_wounds_the_ward() -> void:
	# Comms on: after the LEAD's A3 latch and every first-grant claimant's latch.
	var a3 := _first_counting_latch(_on, _on.lead, int(_on.lead_boost_read))
	_check(_on, not a3.is_empty() and int(a3.tick) < int(_on.p4), "P4 after the A3 latch", int(_on.p4))
	if not (_on.first_grant as Dictionary).is_empty() and int(_on.first_grant.tick) < int(_on.p4):
		for label: String in _on.first_grant.grantees:
			var l := _first_counting_latch(_on, label, int(_on.first_grant.tick))
			_check(_on, not l.is_empty() and int(l.tick) < int(_on.p4), "P4 after %s's A7 latch" % label, int(_on.p4))
	var c3 := _first_counting_latch(_off, _off.lead, int(_off.p2))
	_check(_off, not c3.is_empty() and int(c3.tick) < int(_off.p4), "control: P4 after the LEAD's first non-breach latch after P2", int(_off.p4))
	for r: Dictionary in [_on, _off]:
		_check(r, r.wounded != "" and r.wounded != r.ward_at_p4, "P4 wounds %s, not the support's ward %s" % [r.wounded, r.ward_at_p4], int(r.p4))


# ── A1 the player boosts away ────────────────────────────────────────────────────────────────────

func test_a1_the_boost_is_posted_within_two_ticks() -> void:
	_check(_on, _on.has("boost_post") and int(_on.boost_post) - int(_on.p2) <= 2,
			"PLAYER_BOOSTING posted %d ticks after P2" % (int(_on.get("boost_post", -99)) - int(_on.p2)), int(_on.p2))
	_check(_off, not _off.has("boost_post") and (_off.posts as Dictionary).is_empty(), "control: no channel, nothing posted", int(_off.p2))


# ── A2 the swarm predicts the new path ───────────────────────────────────────────────────────────

func test_a2_the_swarm_aims_at_the_predicted_path_through_the_window() -> void:
	for r: Dictionary in [_on, _off]:
		var lead := SWARM_LEAD if r == _on else 0.0
		var bad := -1
		var n := 0
		for e: Array in r.swarm:
			var expect: Vector2 = (e[3] as Vector2) + (e[4] as Vector2) * lead
			if (e[2] as Vector2).distance_to(expect) > 1e-3:
				n += 1
				if bad < 0:
					bad = int(e[0])
		_check(r, not (r.swarm as Array).is_empty(), "some swarm drone flew APPROACH ticks in the window", int(r.get("boost_post", r.p2)))
		_check(r, n == 0, "every APPROACH tick aims at %s (first wrong tick %d, %d of %d)" % [
				"predicted_position(0.6)" if r == _on else "target.position", bad, n, (r.swarm as Array).size()], bad)
	_check(_on, int((_on.reacts as Dictionary).get("PLAYER_BOOSTING", 0)) >= 1, "at least one boost reaction (swarm counted on the channel)", int(_on.p2))


# ── A3 the fighters turn for a flank ─────────────────────────────────────────────────────────────

func test_a3_the_lead_flies_the_pincer_at_its_first_non_breach_latch_after_the_boost() -> void:
	var r := _on
	var read := int(r.lead_boost_read)
	_check(r, read > 0, "the LEAD (%s) read the boost" % r.lead, int(r.p2))
	var l := _first_counting_latch(r, r.lead, read)
	_check(r, not l.is_empty() and not bool(r.a3_cap), "a non-breach latch after the read, inside REACTION_HOLD", read)
	if l.is_empty():
		return
	var want := _flank_opposite(int(r.mate_role))
	var breaches := _breaches_between(r, r.lead, read, int(l.tick))
	_check(r, int(l.kind) == want, "latch at %d flies %s, the flank opposite its mate (%s); breach latches before it: %s" % [
			l.tick, FK.keys()[l.kind], SquadController.Role.keys()[r.mate_role], breaches], int(l.tick))
	_check(r, is_equal_approx(float(l.lead), FighterBrain.REACTION_LEAD), "with REACTION_LEAD (%.3f)" % l.lead, int(l.tick))
	var prev_flown := 0
	for x: Dictionary in r.latches[r.lead]:
		if int(x.tick) < int(l.tick):
			prev_flown = int(x.flown)
	_check(r, int(l.flown) == prev_flown + 1, "that latch spent the reaction (flown %d -> %d)" % [prev_flown, l.flown], int(l.tick))
	_check(r, float(l.tick - read) * DT <= FighterBrain.REACTION_HOLD, "within REACTION_HOLD of the read (%.2f s)" % (float(l.tick - read) * DT), int(l.tick))
	# Between the read and the latch the slot holds the flank and every derivation that used it flew it: no FRONTAL derivation.
	var bad := -1
	var n := 0
	for s: Array in r.slots[r.lead]:
		var t := int(s[0])
		if t <= read or t >= int(l.tick):
			continue
		var slot_ok := int(s[1]) == want
		var derived_ok := bool(s[3]) or not bool(s[2]) or int(s[4]) == want
		if not slot_ok or not derived_ok:
			n += 1
			if bad < 0:
				bad = t
	_check(r, n == 0, "the slot kept %s and no derivation flew FRONTAL from read to latch (first bad tick %d, %d ticks)" % [
			FK.keys()[want], bad, n], bad)
	# The boost's own reaction, apart from anything merged into the slot later. On seed 9 the LEAD's own mark grant (tick 241, a higher
	# precedence, §2.4) takes the slot's type over with the SAME kind and lead, so the A3 latch spends both and is also its A7 latch;
	# this span (read .. the first tick the type changes, the latch at the latest) is where only the boost wrote the slot.
	var span := 0
	var span_end := int(l.tick)
	bad = -1
	n = 0
	for s: Array in r.slots[r.lead]:
		var t := int(s[0])
		if t < read or t >= span_end:
			continue
		if int(s[6]) != T.PLAYER_BOOSTING:
			span_end = t
			break
		span += 1
		if int(s[1]) != want or not is_equal_approx(float(s[7]), FighterBrain.REACTION_LEAD):
			n += 1
			if bad < 0:
				bad = t
	_check(r, span > 0 and n == 0, "the boost alone wrote %s with REACTION_LEAD from the read (%d) to tick %d (%d ticks; first bad tick %d, %d bad)" % [
			FK.keys()[want], read, span_end, span, bad, n], bad if bad >= 0 else read)


func test_a3_control_the_lead_flies_frontal_at_lead_max() -> void:
	var r := _off
	var l := _first_counting_latch(r, r.lead, int(r.p2))
	_check(r, not l.is_empty(), "control: the LEAD has a non-breach latch after P2", int(r.p2))
	if l.is_empty():
		return
	_check(r, int(l.kind) == FK.FRONTAL, "control latch at %d flies %s" % [l.tick, FK.keys()[l.kind]], int(l.tick))
	_check(r, is_equal_approx(float(l.lead), FighterBrain.LEAD_MAX), "control lead %.3f == LEAD_MAX" % l.lead, int(l.tick))


# ── A4 the bomber mines the retreat route ────────────────────────────────────────────────────────

func _bomber_kind_at(r: Dictionary, t: int) -> int:
	for e: Array in r.bomber:
		if int(e[0]) == t:
			return int(e[2])
	return -1


func test_a4_the_bomber_switches_to_mines_the_tick_after_reading_the_boost() -> void:
	var read := int(_on.bomber_read)
	_check(_on, read > 0 and int(_on.get("bomber_read_phase", -1)) == BomberBrain.Phase.APPROACH,
			"the bomber read the boost in APPROACH (read tick %d)" % read, int(_on.get("boost_post", _on.p2)))
	# The precondition is asserted, never skipped: the bomber reacts only in APPROACH short of the capture stretch, and its kind before
	# the read is not already MINE (both runs are identical up to the boost, so this is the control's kind too).
	var kind_before := _bomber_kind_at(_on, read - 1)
	_check(_on, kind_before >= 0 and kind_before != EnemyOrdnance.Kind.MINE,
			"its kind before the read is not already MINE (%d)" % kind_before, read - 1)
	_check(_on, _bomber_kind_at(_on, read + 1) == EnemyOrdnance.Kind.MINE, "MINE the tick after the read", read + 1)
	# The control's own kind before the read tick (the identical-before-boost guard compares phase changes, not the ordnance kind).
	var off_before := _bomber_kind_at(_off, read - 1)
	_check(_off, off_before == kind_before, "control: its own kind before the read is the comms-on one (%d / %d)" % [off_before, kind_before], read - 1)
	var after := _bomber_kind_at(_off, read + 1)
	_check(_off, after == off_before, "control: its kind is unchanged at that tick (%d -> %d)" % [off_before, after], read + 1)


# ── A5 the corvette fires a predicted salvo ──────────────────────────────────────────────────────

func _first_telegraph_after(r: Dictionary, t: int) -> Array:
	for e: Array in r.telegraphs:
		if int(e[0]) > t:
			return e
	return []


func test_a5_the_corvette_telegraphs_a_dumb_salvo_within_a_second() -> void:
	var post := int(_on.get("boost_post", -1))
	var on := _first_telegraph_after(_on, post)
	_check(_on, not on.is_empty() and int(on[1]) == EnemyRocket.Kind.DUMB, "next salvo after the boost is DUMB: %s" % [on], post)
	# "≤ 1.0 s after the message", read with the channel's one-tick delivery latency (§2.2): the corvette reads the post on the next
	# tick and cuts its cooldown to `boost_salvo_cooldown` 1.0 s there, so the earliest TELEGRAPH is the post + 1.0 s + 1 tick.
	_check(_on, not on.is_empty() and float(int(on[0]) - post) * DT <= CORVETTE_TELEGRAPH_MAX + DT + 1e-9,
			"TELEGRAPH %.3f s after the message (<= 1.0 s + the 1-tick delivery latency)" % (float(int(on[0]) - post) * DT if not on.is_empty() else INF), post)
	var off := _first_telegraph_after(_off, post)
	var later := not on.is_empty() and (off.is_empty() or int(off[0]) > int(on[0]))
	_check(_off, later, "control: the next TELEGRAPH comes later, its own seeded roll ([tick, kind] %s vs comms on %s)" % [off, on], post)


# ── A6 the sniper disappears off-screen (context) ────────────────────────────────────────────────

func test_a6_the_sniper_is_beyond_1200_px_after_its_first_lock() -> void:
	for r: Dictionary in [_on, _off]:
		_check(r, bool(r.sniper_far), "after its first LOCK the sniper is beyond %.0f px of the player at least once" % SNIPER_FAR, int(r.end))


# ── A7 the sniper marks, two fighters flank ──────────────────────────────────────────────────────

func test_a7_the_first_granted_mark_is_flown_by_its_claimants() -> void:
	var r := _on
	var g: Dictionary = r.first_grant
	_check(r, not g.is_empty(), "a TARGET_MARKED was granted to a fighter", int(r.end))
	if g.is_empty():
		return
	_check(r, (g.grantees as Array).size() <= 2, "granted to at most two: %s" % [g.grantees], int(g.tick))
	if (g.sides as Array).size() == 2:
		_check(r, int(g.sides[0]) == -int(g.sides[1]), "on opposite sides: %s" % [g.sides], int(g.tick))
	_check(r, not bool(r.a7_cap), "every claimant latched inside REACTION_HOLD", int(g.tick))
	for i: int in (g.grantees as Array).size():
		var label: String = g.grantees[i]
		var l := _first_counting_latch(r, label, int(g.tick))
		_check(r, not l.is_empty(), "%s latched after the grant" % label, int(g.tick))
		if l.is_empty():
			continue
		var want := FK.FLANK_LEFT if int(g.sides[i]) < 0 else FK.FLANK_RIGHT
		_check(r, int(l.kind) == want, "%s flies %s on its granted side (%s)" % [label, FK.keys()[l.kind], FK.keys()[want]], int(l.tick))
		_check(r, is_equal_approx(float(l.lead), FighterBrain.REACTION_LEAD), "%s with REACTION_LEAD (%.3f)" % [label, l.lead], int(l.tick))


## Without a channel nothing can claim, so the control's difference is read at the latches: the LEAD flies FRONTAL and every comms-on
## claimant flies its role pass (a FLANK keeps its role kind) with LEAD_MAX, never REACTION_LEAD.
func test_a7_control_the_claimants_fly_their_role_passes_at_lead_max_after_the_lock() -> void:
	var r := _off
	_check(r, not (r.sniper_locks as Array).is_empty(), "control: the sniper locked", int(r.end))
	if (r.sniper_locks as Array).is_empty():
		return
	var lock: int = r.sniper_locks[0]
	var l := _first_counting_latch(r, r.lead, lock)
	_check(r, not l.is_empty(), "control: a LEAD latch after the first LOCK (%d)" % lock, lock)
	if not l.is_empty():
		_check(r, int(l.kind) == FK.FRONTAL and is_equal_approx(float(l.lead), FighterBrain.LEAD_MAX),
				"control: the LEAD flies FRONTAL at LEAD_MAX (%s, %.3f)" % [FK.keys()[l.kind], l.lead], int(l.tick))
	for label: String in _on.first_grant.get("grantees", []):
		var c := _first_counting_latch(r, label, lock)
		_check(r, not c.is_empty(), "control: %s latched after the first LOCK" % label, lock)
		if c.is_empty():
			continue
		_check(r, int(c.kind) == _role_pass(int(c.role)) and is_equal_approx(float(c.lead), FighterBrain.LEAD_MAX),
				"control: %s flies its role pass at LEAD_MAX (%s, %.3f)" % [label, FK.keys()[c.kind], c.lead], int(c.tick))


func _role_pass(role: int) -> int:
	match role:
		SquadController.Role.FLANK_LEFT:
			return FK.FLANK_LEFT
		SquadController.Role.FLANK_RIGHT:
			return FK.FLANK_RIGHT
		SquadController.Role.REAR:
			return FK.REAR
	return FK.FRONTAL


# ── A8 the Razor strikes from the blind side ─────────────────────────────────────────────────────

func _razor_in_rear(a: Dictionary) -> bool:
	var v: Vector2 = a.pvel
	if v.length() < 1e-6:
		return false
	var off: Vector2 = (a.stop as Vector2) - (a.ppos as Vector2)
	return absf((-v.normalized()).angle_to(off)) <= deg_to_rad(REAR_SECTOR_DEG) + 1e-6


func _razor_after(r: Dictionary, t: int) -> Dictionary:
	for a: Dictionary in r.razor_attacks:
		if int(a.tick) >= t:
			return a
	return {}


## Comms on only (owner decision, 2026-12-14, DECISIONS.md Phase 14 t15): at the approved 300 px/s turn-back the player flies past the
## Razor, which then chases from behind, so the control's first attack also stops inside the rear sector on every seed measured (1-16).
## That the rear-sector rule is caused by the channel rests on `test_razor_drone.gd`'s eight-seed rows and their comms-null controls.
## The control's attack is still recorded (the summary line and a dump show it), never asserted.
func test_a8_the_razor_attacks_from_the_rear_sector() -> void:
	var on := _razor_after(_on, int(_on.p3))
	_check(_on, not on.is_empty() and _razor_in_rear(on), "the first attack after P3 starts stops inside ±60° of -v: %s" % [on], int(_on.p3))
	_check(_on, (_off.razor_attacks as Array).size() > 0 and not _razor_after(_off, int(_off.p3)).is_empty(),
			"the control's Razor attacked after P3 too (recorded, its sector not asserted)", int(_off.p3))


# ── A9 the support repairs the wounded fighter ───────────────────────────────────────────────────

func _ward_at(r: Dictionary, t: int) -> String:
	for e: Array in r.ward:
		if int(e[0]) == t:
			return e[1]
	return "?"


func test_a9_the_support_switches_to_the_wounded_fighter_and_holds_it_until_a_repair() -> void:
	var r := _on
	var post := _trailing_post(r)
	_check(r, not post.is_empty(), "ALLY_DAMAGED <= 0.75 from %s: %s" % [r.wounded, r.damaged_posts], int(r.p4))
	if post.is_empty():
		return
	_check(r, absi(int(post.tick) - (int(r.p4) + 30)) <= 1, "the trailing post at P4 + 0.5 s ± 1 tick (tick %d, P4 %d)" % [post.tick, r.p4], int(post.tick))
	_check(r, is_equal_approx(snappedf(float(post.value), 0.001), 0.6), "its value 0.60 (%.3f)" % post.value, int(post.tick))
	var switch := int(post.tick) + 1
	_check(r, _ward_at(r, switch) == r.wounded, "ward == %s the tick after it is read (%s)" % [r.wounded, _ward_at(r, switch)], switch)
	var repairs := _repairs_of(r, r.wounded, int(post.tick))
	_check(r, not repairs.is_empty() and int(repairs[0][0]) <= switch + int(round(WARD_HOLD / DT)),
			"a repair lands on it before the 5.0 s hold ends: %s" % [repairs], switch)
	var until: int = int(repairs[0][0]) if not repairs.is_empty() else switch + int(round(WARD_HOLD / DT))
	var bad := -1
	var n := 0
	for t: int in range(switch, until + 1):
		if _ward_at(r, t) != r.wounded:
			n += 1
			if bad < 0:
				bad = t
	_check(r, n == 0, "the ward stays %s until the repair (first other tick %d, %d ticks)" % [r.wounded, bad, n], bad)
	if not repairs.is_empty():
		var at := int(repairs[0][0])
		_check(r, int(repairs[0][2]) > 0, "the repair raised its health (+%d)" % int(repairs[0][2]), at)


func test_a9_control_the_ward_is_never_the_wounded_fighter_for_two_seconds() -> void:
	var r := _off
	var bad := -1
	for t: int in range(int(r.p4), int(r.p4) + int(round(CONTROL_WARD_S / DT)) + 1):
		if _ward_at(r, t) == r.wounded:
			bad = t
			break
	_check(r, bad < 0, "control: ward != %s on every tick of [P4, P4 + 2 s] (first tick %d)" % [r.wounded, bad], bad)


# ── A10 the support dies, the formation collapses ────────────────────────────────────────────────

const _REGROUPABLE := [LC.NOTICING, LC.VISIBLE, LC.FAR, LC.REENGAGE]


func test_a10_the_support_kill_breaks_the_formation_and_the_survivors_regroup() -> void:
	var r := _on
	var kill := int(r.kill)
	var destroyed := -1
	var broken := -1
	for e: Array in r.events:
		if int(e[0]) >= kill and destroyed < 0 and String(e[1]).begins_with("post:ALLY_DESTROYED"):
			destroyed = int(e[0])
		if int(e[0]) >= kill and broken < 0 and String(e[1]).begins_with("post:FORMATION_BROKEN"):
			broken = int(e[0])
	_check(r, destroyed >= 0 and destroyed - kill <= 1 and broken >= 0 and broken - kill <= 1,
			"ALLY_DESTROYED (%d) and FORMATION_BROKEN (%d) within 1 tick of the kill (%d)" % [destroyed, broken, kill], kill)
	var before: Dictionary = r.lc_before
	var after: Dictionary = r.lc_after
	var regrouped := 0
	var wrong: Array = []
	for label: String in before:
		if label.begins_with("support_ship") or not after.has(label) or int(before[label]) < 0:
			continue
		if int(before[label]) in _REGROUPABLE:
			if int(after[label]) == LC.REGROUPING:
				regrouped += 1
			else:
				wrong.append("%s %s -> %s" % [label, LC.keys()[before[label]], LC.keys()[after[label]]])
		elif int(after[label]) != int(before[label]):
			wrong.append("%s %s -> %s (should keep it)" % [label, LC.keys()[before[label]], LC.keys()[after[label]]])
	_check(r, wrong.is_empty(), "every engaged survivor regroups, the others keep their lifecycle: %s" % [wrong], kill)
	_check(r, regrouped >= 3, "at least 3 survivors regroup (%d)" % regrouped, kill)
	_check(r, bool(r.engaged_after_break), "engaged() true from the break to the end", kill)


func test_a10_control_nobody_regroups() -> void:
	_check(_off, (_off.regrouping_ticks as Array).is_empty(), "control: no member is ever REGROUPING: %s" % [
			(_off.regrouping_ticks as Array).slice(0, 3)], int(_off.kill))


# ── A11 the carrier arrives and launches ─────────────────────────────────────────────────────────

func test_a11_one_carrier_joins_in_the_break_tick_arrives_and_launches_on_schedule() -> void:
	var r := _on
	var c: Dictionary = r.carrier
	_check(r, not c.is_empty(), "a carrier joined", int(r.kill))
	if c.is_empty():
		return
	var spawn := int(c.spawn)
	_check(r, spawn == int(r.kill), "summoned in the break's director tick (spawn %d, kill %d)" % [spawn, r.kill], spawn)
	_check(r, bool(c.in_enc) and bool(c.same_comms), "a member of the encounter, on its channel", spawn)
	_check(r, float(c.d0) >= CARRIER_MIN and float(c.d0) <= CARRIER_MAX, "placed %.0f px from the player" % c.d0, spawn)
	_check(r, int(c.first_phase) == CarrierBrain.Phase.SCREEN, "SCREEN on its first tick (%d)" % c.first_phase, spawn + 1)
	var d: Array = c.dist
	var rising := -1
	for i: int in range(1, d.size()):
		if float(d[i]) > float(d[i - 1]) + 1e-3:
			rising = spawn + i
			break
	_check(r, rising < 0 and d.size() > 1 and float(d.back()) < float(c.d0), "its distance to the player falls (%.0f -> %.0f; rises at %d)" % [
			c.d0, d.back() if not d.is_empty() else -1.0, rising], rising)
	var opening := _door_tick(r, &"hangar_port", Door.OPENING)
	var launch := _door_tick(r, &"hangar_port", Door.LAUNCH)
	# The carrier's clock starts on its first tick (spawn + 1): an event at its own s lands on tick spawn + s / DT.
	_check(r, opening < 0 or float(opening - spawn) * DT >= CARRIER_DOORS - 1e-9,
			"the port doors do not open before 3.0 s (%.3f s)" % (float(opening - spawn) * DT), opening)
	_check(r, launch >= 0 and absi(launch - spawn - int(round(CARRIER_LAUNCH / DT))) <= 1,
			"port LAUNCH at 3.8 s ± 1 tick (%.3f s)" % (float(launch - spawn) * DT), launch)
	var kids := 0
	for e: Array in r.launches:
		for kid: Variant in e[2]:
			kids += 1
	_check(r, kids > 0 and bool(r.get("kids_ok", false)), "the launched children (%d) are members on the channel" % kids, launch)


func test_a11_control_no_carrier() -> void:
	_check(_off, (_off.carrier as Dictionary).is_empty(), "control: no carrier exists at P5 + 1.0 s", int(_off.end))

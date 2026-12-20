extends GutTest
## Bombers, mine layers and missile corvettes punish a player who boosts away (Phase 14 t6, docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md §2.6).
##
## Rows: the Bomber re-chooses MINE in APPROACH (its line at RUN entry crosses the boost track); the Mine Layer re-plans at once (REPOSITION ->
## APPROACH, a frozen FENCE plan unfrozen into a LEAD plan); the Missile Corvette's next salvo is a Dumb one after `boost_salvo_cooldown`. Every
## reaction row has a comms-null control that does something else (kind kept, REPOSITION kept, cooldown waited); a message read in RUN / LAY /
## TELEGRAPH changes nothing; a boost posted in the previous phase (ESCAPE / LAY / SALVO) and still live at the reacting phase's entry fires nothing,
## with a positive twin posted after the entry; and a quiet channel leaves each brain's seeded run bit-identical to a null one.
##
## Open Space only: Assault has no channel. Hand-ticked; the channel is flushed after every tick as `Encounter.tick()` does, so a message
## posted between two ticks is read on the next one. Every world is freed in `after_each`.

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const BOMBER_SCENE: PackedScene = preload("res://assault/scenes/enemies/bomber/bomber.tscn")
const LAYER_SCENE: PackedScene = preload("res://assault/scenes/enemies/mine_layer/mine_layer.tscn")
const CORVETTE_SCENE: PackedScene = preload("res://assault/scenes/enemies/missile_corvette/missile_corvette.tscn")

const DT := 1.0 / 60.0
const SEED := 4207
const T := SquadComms.Type

var _roots: Array[Node] = []


func after_each() -> void:
	for r in _roots:
		if is_instance_valid(r):
			r.free()
	_roots.clear()


## A world (the open-space harness) with an optional channel; the player stands at `player_at`. Returns {h, ch, sender}.
func _world(with_channel: bool, player_at: Vector2) -> Dictionary:
	# `TargetInfo.player()` takes the first node in group "player": retire the earlier worlds' stubs.
	for node in get_tree().get_nodes_in_group(&"player"):
		node.remove_from_group(&"player")
	var h = HARNESS.open_space()
	add_child(h.root)
	_roots.append(h.root)
	h.player.global_position = player_at
	var sender := Node.new()
	h.root.add_child(sender)
	return {"h": h, "ch": SquadComms.new() if with_channel else null, "sender": sender}


## One hand tick of `ship`, a flush, then the player stub moves on its velocity.
func _step(w: Dictionary, ship: CharacterBody2D) -> void:
	var before := ship.global_position
	ship._physics_process(DT)
	ship.global_position = before + ship.velocity * DT
	if w["ch"] != null:
		(w["ch"] as SquadComms).flush(DT)
	var p: CharacterBody2D = w["h"].player
	p.global_position += p.velocity * DT


func _steps(w: Dictionary, ship: CharacterBody2D, n: int) -> void:
	for _i in n:
		_step(w, ship)


## The player starts boosting along `v`: posts the message `Encounter` would, and sets the stub's velocity.
func _boost(w: Dictionary, v: Vector2) -> void:
	var p: CharacterBody2D = w["h"].player
	p.velocity = v
	if w["ch"] != null:
		(w["ch"] as SquadComms).post(T.PLAYER_BOOSTING, w["sender"], &"", p.global_position, v.normalized())


func _reactions(w: Dictionary) -> int:
	return (w["ch"] as SquadComms).reactions(T.PLAYER_BOOSTING)


# ── Bomber ────────────────────────────────────────────────────────────────────────────────────────

func _bomber(w: Dictionary, at: Vector2) -> Dictionary:
	var bomber := BOMBER_SCENE.instantiate() as Bomber
	var brain := bomber.get_node("Brain") as BomberBrain
	brain.start_engaged = true
	brain.rng_seed = SEED
	bomber.global_position = at
	brain.comms = w["ch"]
	(w["h"].root as Node).add_child(bomber)
	bomber.config.choice_jitter = 0.0
	bomber.set_physics_process(false)
	bomber.set_process(false)
	return {"ship": bomber, "brain": brain}
const BOOST := Vector2(520.0, 0.0)
## The bomber that is already nose-down on a PURSUIT line across a standing player at the origin: with the reaction its MINE wall is a
## line this close; without it, a boosting player outruns its pursuit line for the whole run (measured: no RUN in 10 s).
const BOMBER_AT := Vector2(500.0, -200.0)
const GRAVITY_AT := Vector2(300.0, -200.0)


func _kind_after_boost(with_channel: bool, at: Vector2) -> Array:
	var w := _world(with_channel, Vector2.ZERO)
	var b := _bomber(w, at)
	var brain: BomberBrain = b["brain"]
	_steps(w, b["ship"], 30)
	var before := brain.ordnance_kind
	_boost(w, BOOST)
	_steps(w, b["ship"], 2)
	return [before, brain.ordnance_kind, 0 if not with_channel else _reactions(w)]


func test_a_boost_read_in_approach_forces_a_mine_choice_whatever_it_had() -> void:
	for at in [GRAVITY_AT, BOMBER_AT]:
		var r := _kind_after_boost(true, at)
		assert_ne(r[0], EnemyOrdnance.Kind.MINE, "%s: sanity: a gravity / pursuit choice was made" % at)
		assert_eq(r[1], EnemyOrdnance.Kind.MINE, "%s: the boost makes the next choice a mine" % at)
		assert_eq(r[2], 1, "%s: one reaction" % at)
		var c := _kind_after_boost(false, at)
		assert_eq(c[1], c[0], "%s: control (comms null): the kind is kept" % at)


func test_the_bomber_message_is_read_the_tick_after_it_is_posted_not_on_it() -> void:
	var w := _world(true, Vector2.ZERO)
	var b := _bomber(w, BOMBER_AT)
	var brain: BomberBrain = b["brain"]
	_steps(w, b["ship"], 30)
	_boost(w, BOOST)
	_step(w, b["ship"])
	assert_ne(brain.ordnance_kind, EnemyOrdnance.Kind.MINE, "not on the tick it was posted")
	_step(w, b["ship"])
	assert_eq(brain.ordnance_kind, EnemyOrdnance.Kind.MINE, "on the next one")


func test_the_mine_line_at_run_entry_crosses_the_boost_track_and_without_the_message_there_is_no_such_run() -> void:
	var w := _world(true, Vector2.ZERO)
	var b := _bomber(w, BOMBER_AT)
	var brain: BomberBrain = b["brain"]
	_steps(w, b["ship"], 30)
	var p0: Vector2 = w["h"].player.global_position
	_boost(w, BOOST)
	var ran := false
	for _i in 240:  # a 4 s boost
		_step(w, b["ship"])
		if brain.phase == BomberBrain.Phase.RUN:
			ran = true
			break
	assert_true(ran, "the bomber reaches RUN inside the boost")
	assert_eq(brain.ordnance_kind, EnemyOrdnance.Kind.MINE, "with a mine wall")
	var line_end := brain.line_start + brain.line_dir * brain.line_length
	assert_not_null(Geometry2D.segment_intersects_segment(brain.line_start, line_end, p0, p0 + BOOST * 2.0),
		"the wall crosses the track the player flies in its next 2 s")
	var c := _world(false, Vector2.ZERO)
	var cb := _bomber(c, BOMBER_AT)
	var cbrain: BomberBrain = cb["brain"]
	_steps(c, cb["ship"], 30)
	_boost(c, BOOST)
	for _i in 240:
		_step(c, cb["ship"])
		assert_ne(cbrain.phase, BomberBrain.Phase.RUN, "control: no run across the boosting player's track")
		if cbrain.phase == BomberBrain.Phase.RUN:
			break
	assert_ne(cbrain.ordnance_kind, EnemyOrdnance.Kind.MINE, "control: its pursuit choice stands")


func test_a_boost_read_in_run_or_during_the_capture_stretch_changes_nothing() -> void:
	var w := _world(true, Vector2.ZERO)
	var b := _bomber(w, BOMBER_AT)
	var brain: BomberBrain = b["brain"]
	_steps(w, b["ship"], 30)
	# The capture stretch: on the line, pointing along it.
	var ship: Bomber = b["ship"]
	ship.global_position = brain.line_start - brain.line_dir * 40.0
	ship.velocity = brain.line_dir * 100.0
	assert_true(brain._capturing(), "sanity: capturing")
	var kind := brain.ordnance_kind
	_boost(w, BOOST)
	_steps(w, ship, 2)
	assert_eq(brain.ordnance_kind, kind, "capturing: the kind stands")
	assert_eq(_reactions(w), 0, "and no reaction is counted")
	# RUN: the line is frozen.
	var w2 := _world(true, Vector2.ZERO)
	var b2 := _bomber(w2, BOMBER_AT)
	var brain2: BomberBrain = b2["brain"]
	_steps(w2, b2["ship"], 30)
	brain2.enter_phase(BomberBrain.Phase.RUN)
	var snap := [brain2.ordnance_kind, brain2.line_start, brain2.line_dir, brain2.line_length]
	_boost(w2, BOOST)
	_steps(w2, b2["ship"], 6)
	assert_eq(brain2.phase, BomberBrain.Phase.RUN, "sanity: still running")
	assert_eq([brain2.ordnance_kind, brain2.line_start, brain2.line_dir, brain2.line_length], snap, "the run's kind and line are untouched")
	assert_eq(_reactions(w2), 0)


## Phase-entry backlog: a boost posted in ESCAPE is read there and dropped, so APPROACH's entry is not re-chosen; its twin, posted after.
func test_a_boost_posted_in_escape_does_not_re_choose_at_approach_entry_but_one_posted_after_does() -> void:
	var w := _world(true, Vector2.ZERO)
	var b := _bomber(w, BOMBER_AT)
	var brain: BomberBrain = b["brain"]
	_steps(w, b["ship"], 5)
	brain.enter_phase(BomberBrain.Phase.ESCAPE)
	_boost(w, BOOST)
	_steps(w, b["ship"], 2)  # read in ESCAPE
	assert_eq(brain.phase, BomberBrain.Phase.ESCAPE, "sanity: still escaping when it was read")
	assert_lt((w["ch"] as SquadComms).time, 1.5, "sanity: the message is still live")
	brain.enter_phase(BomberBrain.Phase.APPROACH)
	_steps(w, b["ship"], 3)
	assert_ne(brain.ordnance_kind, EnemyOrdnance.Kind.MINE, "the entry choice is the rule's, not the old boost's")
	assert_eq(_reactions(w), 0)
	_boost(w, BOOST)
	_steps(w, b["ship"], 2)
	assert_eq(brain.ordnance_kind, EnemyOrdnance.Kind.MINE, "twin: posted after the entry, it re-chooses")


func _bomber_trace(with_channel: bool) -> int:
	var w := _world(false, Vector2(100.0, 700.0))
	var b := _bomber(w, Vector2(1150.0, 150.0))
	w["h"].player.velocity = Vector2(220.0, 0.0)
	var brain: BomberBrain = b["brain"]
	if with_channel:
		brain.comms = SquadComms.new()  # quiet: no other member, nothing posted
	var trace := PackedStringArray()
	for _i in 420:
		var ship: Bomber = b["ship"]
		var before := ship.global_position
		ship._physics_process(DT)
		ship.global_position = before + ship.velocity * DT
		if with_channel:
			brain.comms.flush(DT)
		w["h"].player.global_position += w["h"].player.velocity * DT
		trace.append("%d %d %s" % [brain.phase, brain.ordnance_kind, ship.global_position])
	var seen := {}
	for line in trace:
		seen[line.get_slice(" ", 0)] = true
	assert_gt(seen.size(), 1, "sanity: the run went through more than one phase")
	var digest := "\n".join(trace).hash()
	_roots.erase(w["h"].root)
	(w["h"].root as Node).free()
	return digest


func test_a_quiet_channel_leaves_the_bomber_bit_identical() -> void:
	assert_eq(_bomber_trace(false), _bomber_trace(true), "null and quiet channel hash identically")


# ── Mine Layer ────────────────────────────────────────────────────────────────────────────────────

const LAYER_AT := Vector2(700.0, 0.0)
const LAYER_V := Vector2(300.0, 0.0)


func _layer(w: Dictionary, at: Vector2, period: float = 3.0) -> Dictionary:
	var layer := LAYER_SCENE.instantiate() as MineLayer
	var brain := layer.get_node("Brain") as MineLayerBrain
	brain.start_engaged = true
	brain.rng_seed = SEED
	brain.comms = w["ch"]
	layer.global_position = at
	(w["h"].root as Node).add_child(layer)
	layer.set_physics_process(false)
	layer.set_process(false)
	layer.config.pass_period_min = period
	layer.config.pass_period_max = period
	return {"ship": layer, "brain": brain}


## The player has been moving `lead` ticks when the message is posted, as the encounter's sensor needs a speed over 1.15 x cruise first.
func _boost_after(w: Dictionary, ship: CharacterBody2D, lead: int) -> void:
	var p: CharacterBody2D = w["h"].player
	p.velocity = LAYER_V
	_steps(w, ship, lead)
	if w["ch"] != null:
		(w["ch"] as SquadComms).post(T.PLAYER_BOOSTING, w["sender"], &"", p.global_position, LAYER_V.normalized())


func test_a_boost_read_in_reposition_goes_straight_to_a_lead_approach_and_without_it_the_layer_waits() -> void:
	var w := _world(true, Vector2.ZERO)
	var l := _layer(w, LAYER_AT)
	var brain: MineLayerBrain = l["brain"]
	brain.enter_phase(MineLayerBrain.Phase.REPOSITION)
	_steps(w, l["ship"], 3)
	_boost_after(w, l["ship"], 8)
	_step(w, l["ship"])
	assert_eq(brain.phase, MineLayerBrain.Phase.REPOSITION, "not on the tick it was posted")
	_step(w, l["ship"])
	assert_eq(brain.phase, MineLayerBrain.Phase.APPROACH, "read on the next tick: APPROACH with about 2.8 s of the period left")
	assert_eq(brain.pass_form, &"lead", "its own planner gives the moving player a LEAD line")
	assert_eq(_reactions(w), 1)
	var c := _world(false, Vector2.ZERO)
	var cl := _layer(c, LAYER_AT)
	var cbrain: MineLayerBrain = cl["brain"]
	cbrain.enter_phase(MineLayerBrain.Phase.REPOSITION)
	_steps(c, cl["ship"], 3)
	_boost_after(c, cl["ship"], 10)
	_steps(c, cl["ship"], 2)
	assert_eq(cbrain.phase, MineLayerBrain.Phase.REPOSITION, "control (comms null): it stays in REPOSITION until its timer")


## A FENCE plan frozen for a standing player is replaced by a LEAD plan for the moving one; the control keeps the frozen fence.
func test_a_boost_read_in_approach_unfreezes_a_fence_plan_into_a_lead_plan() -> void:
	var forms: Array = []
	for with_channel in [true, false]:
		var w := _world(with_channel, Vector2.ZERO)
		var l := _layer(w, LAYER_AT)
		var brain: MineLayerBrain = l["brain"]
		brain.enter_phase(MineLayerBrain.Phase.APPROACH)
		_steps(w, l["ship"], 2)
		assert_eq(brain.pass_form, &"fence", "sanity: a standing player gets a fence")
		brain.freeze_plan()
		assert_true(brain.plan_frozen)
		_boost_after(w, l["ship"], 8)
		_steps(w, l["ship"], 2)
		forms.append([brain.pass_form, brain.plan_frozen])
	assert_eq(forms[0], [&"lead", false], "the plan was replaced by a lead plan")
	assert_eq(forms[1], [&"fence", true], "control: the frozen fence stands")


func test_a_boost_read_in_lay_or_a_started_run_in_changes_nothing() -> void:
	var w := _world(true, Vector2.ZERO)
	var l := _layer(w, LAYER_AT)
	var brain: MineLayerBrain = l["brain"]
	brain.enter_phase(MineLayerBrain.Phase.APPROACH)
	_steps(w, l["ship"], 2)
	brain.freeze_plan()
	brain.enter_phase(MineLayerBrain.Phase.LAY)
	var plan := [brain.pass_centre, brain.pass_form, brain.plan_frozen]
	_boost_after(w, l["ship"], 4)
	_steps(w, l["ship"], 3)
	assert_eq(brain.phase, MineLayerBrain.Phase.LAY, "still laying")
	assert_eq([brain.pass_centre, brain.pass_form, brain.plan_frozen], plan, "the pass is untouched")
	assert_eq(_reactions(w), 0)
	# A run-in already started: nothing to unfreeze.
	var w2 := _world(true, Vector2.ZERO)
	var l2 := _layer(w2, LAYER_AT)
	var brain2: MineLayerBrain = l2["brain"]
	brain2.enter_phase(MineLayerBrain.Phase.APPROACH)
	_steps(w2, l2["ship"], 2)
	brain2.freeze_plan()
	brain2.run_in_active = true
	_boost_after(w2, l2["ship"], 4)
	_steps(w2, l2["ship"], 2)
	assert_true(brain2.plan_frozen, "a run-in in progress keeps its plan")
	assert_eq(_reactions(w2), 0)


## Phase-entry backlog: a boost posted in LAY is read there and dropped, so REPOSITION's entry stays put; the twin posted after goes on.
func test_a_boost_posted_in_lay_does_not_end_reposition_at_its_entry_but_one_posted_after_does() -> void:
	var w := _world(true, Vector2.ZERO)
	var l := _layer(w, LAYER_AT)
	var brain: MineLayerBrain = l["brain"]
	brain.enter_phase(MineLayerBrain.Phase.APPROACH)
	_steps(w, l["ship"], 2)
	brain.freeze_plan()
	brain.enter_phase(MineLayerBrain.Phase.LAY)
	_boost_after(w, l["ship"], 4)
	_steps(w, l["ship"], 2)  # read in LAY
	assert_eq(brain.phase, MineLayerBrain.Phase.LAY, "sanity: laying when it was read")
	brain.enter_phase(MineLayerBrain.Phase.REPOSITION)
	_steps(w, l["ship"], 30)
	assert_eq(brain.phase, MineLayerBrain.Phase.REPOSITION, "the old boost does not end it")
	assert_eq(_reactions(w), 0)
	_boost_after(w, l["ship"], 0)
	_steps(w, l["ship"], 2)
	assert_eq(brain.phase, MineLayerBrain.Phase.APPROACH, "twin: posted after the entry, it does")


func _layer_trace(with_channel: bool) -> int:
	var w := _world(false, Vector2.ZERO)
	var l := _layer(w, LAYER_AT, 6.0)
	var brain: MineLayerBrain = l["brain"]
	if with_channel:
		brain.comms = SquadComms.new()
	w["h"].player.velocity = LAYER_V
	var trace := PackedStringArray()
	for _i in 300:
		var ship: MineLayer = l["ship"]
		var before := ship.global_position
		ship._physics_process(DT)
		ship.global_position = before + ship.velocity * DT
		if with_channel:
			brain.comms.flush(DT)
		w["h"].player.global_position += w["h"].player.velocity * DT
		trace.append("%d %s %s" % [brain.phase, brain.pass_form, ship.global_position])
	var seen := {}
	for line in trace:
		seen[line.get_slice(" ", 0)] = true
	assert_gt(seen.size(), 1, "sanity: the run went through more than one phase")
	var digest := "\n".join(trace).hash()
	_roots.erase(w["h"].root)
	(w["h"].root as Node).free()
	return digest


func test_a_quiet_channel_leaves_the_mine_layer_bit_identical() -> void:
	assert_eq(_layer_trace(false), _layer_trace(true), "null and quiet channel hash identically")


# ── Missile Corvette ──────────────────────────────────────────────────────────────────────────────

const CORVETTE_AT := Vector2(620.0, 0.0)
const FLEE := Vector2(-350.0, 0.0)  # straight away from the corvette: radial speed > 0, 350 >= pursuit_flee_speed


func _corvette(w: Dictionary) -> Dictionary:
	var corvette := CORVETTE_SCENE.instantiate() as MissileCorvette
	var brain := corvette.get_node("Brain") as MissileCorvetteBrain
	brain.start_engaged = true
	brain.rng_seed = SEED
	brain.comms = w["ch"]
	corvette.global_position = CORVETTE_AT
	corvette.rotation = (Vector2.ZERO - CORVETTE_AT).angle() - corvette.sprite_forward_angle  # nose on the player
	(w["h"].root as Node).add_child(corvette)
	corvette.set_physics_process(false)
	corvette.set_process(false)
	return {"ship": corvette, "brain": brain}


## In HOLD_ARC with `cooldown` s until the next salvo, the player standing in the cone.
func _holding(with_channel: bool, cooldown: float = 4.0) -> Dictionary:
	var w := _world(with_channel, Vector2.ZERO)
	var c := _corvette(w)
	var brain: MissileCorvetteBrain = c["brain"]
	brain.enter_phase(MissileCorvetteBrain.Phase.HOLD_ARC)
	brain.salvo_cooldown = cooldown
	_steps(w, c["ship"], 10)
	return {"w": w, "ship": c["ship"], "brain": brain}


func _ticks_to_telegraph(s: Dictionary, limit: int) -> int:
	for i in limit:
		_step(s["w"], s["ship"])
		if (s["brain"] as MissileCorvetteBrain).phase == MissileCorvetteBrain.Phase.TELEGRAPH:
			return i + 1
	return -1


func test_a_boost_read_in_hold_arc_makes_the_next_salvo_dumb_within_a_second_and_without_it_the_corvette_waits() -> void:
	var s := _holding(true)
	_boost(s["w"], FLEE)
	var n := _ticks_to_telegraph(s, 90)
	assert_gt(n, 0, "the salvo starts")
	assert_lte(n, 62, "TELEGRAPH within 1.0 s of the message (one tick of delivery latency)")
	assert_eq((s["brain"] as MissileCorvetteBrain).salvo_kind, EnemyRocket.Kind.DUMB, "a Dumb salvo (predicted-path aim)")
	assert_eq(_reactions(s["w"]), 1)
	var c := _holding(false)
	_boost(c["w"], FLEE)
	assert_eq(_ticks_to_telegraph(c, 90), -1, "control (comms null): still waiting out its 4 s cooldown 1.5 s on")
	assert_gt((c["brain"] as MissileCorvetteBrain).salvo_cooldown, 1.5, "and the cooldown is the long one")
	assert_eq((c["brain"] as MissileCorvetteBrain)._roll_kind(), EnemyRocket.Kind.PURSUIT, "its roll for this fleeing player is Pursuit, not Dumb")


func test_the_reaction_only_shortens_a_longer_cooldown() -> void:
	var s := _holding(true, 0.4)
	_boost(s["w"], FLEE)
	_steps(s["w"], s["ship"], 2)
	assert_lte((s["brain"] as MissileCorvetteBrain).salvo_cooldown, 0.4, "minf: a shorter wait is not lengthened")


func test_a_boost_read_in_telegraph_changes_nothing_that_salvo() -> void:
	var s := _holding(true, 0.0)
	var brain: MissileCorvetteBrain = s["brain"]
	brain.force_next_kind(EnemyRocket.Kind.PURSUIT)
	brain.enter_phase(MissileCorvetteBrain.Phase.TELEGRAPH)
	brain.salvo_cooldown = 3.0
	_boost(s["w"], FLEE)
	_steps(s["w"], s["ship"], 5)
	assert_eq(brain.phase, MissileCorvetteBrain.Phase.TELEGRAPH, "sanity: still telegraphing")
	assert_eq(brain.salvo_kind, EnemyRocket.Kind.PURSUIT, "the telegraphed kind stands")
	assert_almost_eq(brain.salvo_cooldown, 3.0 - 5.0 * DT, 1e-4, "and the cooldown was not cut")
	assert_eq(brain._forced_kind, -1, "nothing is forced for the next salvo")
	assert_eq(_reactions(s["w"]), 0)


## Phase-entry backlog: a boost posted in SALVO is read there and dropped; HOLD_ARC's entry keeps its roll and cooldown. Twin: posted after.
func test_a_boost_posted_in_salvo_does_not_shorten_hold_arc_at_its_entry_but_one_posted_after_does() -> void:
	var s := _holding(true, 0.0)
	var brain: MissileCorvetteBrain = s["brain"]
	brain.force_next_kind(EnemyRocket.Kind.PURSUIT)
	brain.enter_phase(MissileCorvetteBrain.Phase.TELEGRAPH)
	brain.enter_phase(MissileCorvetteBrain.Phase.SALVO)
	_boost(s["w"], FLEE)
	_steps(s["w"], s["ship"], 2)  # read in SALVO
	assert_eq(brain.phase, MissileCorvetteBrain.Phase.SALVO, "sanity: firing when it was read")
	brain.enter_phase(MissileCorvetteBrain.Phase.HOLD_ARC)
	brain.salvo_cooldown = 4.0
	_steps(s["w"], s["ship"], 30)
	assert_almost_eq(brain.salvo_cooldown, 4.0 - 30.0 * DT, 1e-3, "the cooldown runs its own course")
	assert_eq(brain._forced_kind, -1, "and no roll is forced")
	assert_eq(_reactions(s["w"]), 0)
	_boost(s["w"], FLEE)
	_steps(s["w"], s["ship"], 2)
	assert_lte(brain.salvo_cooldown, 1.0, "twin: posted after the entry, it cuts the cooldown")
	assert_eq(brain._forced_kind, EnemyRocket.Kind.DUMB)


func _corvette_trace(with_channel: bool) -> int:
	var w := _world(false, Vector2.ZERO)
	var c := _corvette(w)
	var brain: MissileCorvetteBrain = c["brain"]
	if with_channel:
		brain.comms = SquadComms.new()
	brain.enter_phase(MissileCorvetteBrain.Phase.HOLD_ARC)
	w["h"].player.velocity = Vector2(120.0, 60.0)
	var trace := PackedStringArray()
	for _i in 300:
		var ship: MissileCorvette = c["ship"]
		var before := ship.global_position
		ship._physics_process(DT)
		ship.global_position = before + ship.velocity * DT
		if with_channel:
			brain.comms.flush(DT)
		w["h"].player.global_position += w["h"].player.velocity * DT
		trace.append("%d %d %.3f %s" % [brain.phase, brain.salvo_kind, brain.salvo_cooldown, ship.global_position])
	var seen := {}
	for line in trace:
		seen[line.get_slice(" ", 0)] = true
	assert_gt(seen.size(), 1, "sanity: the run went through more than one phase")
	var digest := "\n".join(trace).hash()
	_roots.erase(w["h"].root)
	(w["h"].root as Node).free()
	return digest


func test_a_quiet_channel_leaves_the_corvette_bit_identical() -> void:
	assert_eq(_corvette_trace(false), _corvette_trace(true), "null and quiet channel hash identically")


func test_the_boost_salvo_cooldown_ships_at_one_second() -> void:
	assert_eq(MissileCorvetteConfig.new().boost_salvo_cooldown, 1.0)

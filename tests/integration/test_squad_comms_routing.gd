extends GutTest
## The squad channel routed through brains, encounters and the director (Phase 14 t2, docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md §2.2,
## rows 3, 5-10). No brain reacts yet: this proves the plumbing every later reaction stands on.
##
## Rows: (3) `inbox()` returns each message once per reader, two readers each get it; (5) a freed sender's message is still delivered, no
## error; (6) two encounters of one director never hear each other; (7) hand-out: `spawn_at()` members, an adopted orphan, an ambient
## spawn share their encounter's channel, while a scene-placed enemy, an Assault spawn and a `comms_enabled == false` director have none;
## (8) `cleanup()` clears the channel; (9) `react_ready()` / `reacted()` at 3.0 s (2.99 / 3.0); (10) no history for a joiner (a live
## and an outbox message, a later post read once, `last_seq` counts the outbox, null-and-back re-floors; the floor forced to 0 reads both).
##
## Hand-ticked: members first, then the encounter / director. Every world is freed with `free()` in `after_each`.

const HARNESS := preload("res://tests/helpers/enemy_ai_harness.gd")

const DT := 1.0 / 60.0
const ANCHOR := Vector2(6000.0, 4000.0)
const FAR_ORIGIN := Vector2(-100000.0, 0.0)
const MARK := SquadComms.Type.TARGET_MARKED
const BOOST := SquadComms.Type.PLAYER_BOOSTING

var _roots: Array[Node] = []


func after_each() -> void:
	for r: Node in _roots:
		if is_instance_valid(r):
			if r.get_parent() != null:
				r.get_parent().remove_child(r)
			r.free()
	_roots.clear()


# ── Worlds ───────────────────────────────────────────────────────────────────────────────────────

func _brain() -> EnemyBrain:
	return autofree(EnemyBrain.new())


func _world(comms_enabled: bool = true, assault: bool = false) -> Dictionary:
	var h: RefCounted = HARNESS.assault() if assault else HARNESS.open_space()
	add_child(h.root)
	_roots.append(h.root)
	h.player.global_position = ANCHOR
	var container := Node2D.new()
	container.name = "EnemyContainer"
	h.root.add_child(container)
	var director := EncounterDirector.new()
	director.manual_tick = true
	director.dynamic_enabled = false
	director.comms_enabled = comms_enabled
	h.root.add_child(director)
	director.setup(container, h.root, FAR_ORIGIN)
	return {"h": h, "container": container, "director": director}


func _def(id: StringName, anchor: Vector2, paths: Array) -> EncounterDefinition:
	var def := EncounterDefinition.new()
	def.id = id
	def.kind = EncounterDefinition.Kind.AMBIENT
	def.anchor = anchor
	var order := 0
	for p: String in paths:
		def.entries.append(EncounterEntry.new(load(p) as PackedScene, 1, &"", order))
		order += 1
	return def


func _spawn(w: Dictionary, def: EncounterDefinition) -> Encounter:
	var defs: Array[EncounterDefinition] = [def]
	var before: int = w.director.encounters().size()
	w.director.spawn_ambient(defs, 7)
	var enc: Encounter = w.director.encounters()[before]
	for n: Node in enc.live_members():
		n.set_physics_process(false)
	return enc


func _brain_of(n: Node) -> EnemyBrain:
	return n.get_node("Brain") as EnemyBrain


# ── Row 3: once per reader ───────────────────────────────────────────────────────────────────────

func test_inbox_returns_each_message_once_per_reader() -> void:
	var ch := SquadComms.new()
	var a := _brain()
	var b := _brain()
	var c := _brain()
	a.comms = ch
	b.comms = ch
	c.comms = ch
	a.post(MARK, Vector2(5.0, 5.0))
	ch.flush(DT)
	assert_eq(a.inbox(MARK).size(), 0, "a sender never reads its own")
	assert_eq(b.inbox(MARK).size(), 1, "b reads it")
	assert_eq(b.inbox(MARK).size(), 0, "once")
	assert_eq(c.inbox(MARK).size(), 1, "c reads it too")
	a.post(MARK, Vector2.ZERO)
	ch.flush(DT)
	assert_eq(b.inbox(MARK).size(), 1, "a later message is read once more")
	assert_eq(b.inbox(BOOST).size(), 0, "another type")


func test_a_brain_stamps_its_kind_and_the_message_carries_the_post_fields() -> void:
	var ch := SquadComms.new()
	var a := _brain()
	var b := _brain()
	a.comms = ch
	b.comms = ch
	a.post(SquadComms.Type.BEGIN_ATTACK, Vector2(1.0, 2.0), Vector2.UP, 4.5, 2)
	ch.flush(DT)
	var m: SquadComms.Message = b.inbox(SquadComms.Type.BEGIN_ATTACK)[0]
	assert_eq(m.kind, &"", "the base brain's kind is empty")
	assert_eq(m.position, Vector2(1.0, 2.0))
	assert_eq(m.direction, Vector2.UP)
	assert_eq(m.value, 4.5)
	assert_eq(m.claims, 2)
	assert_eq(m.sender, a)


func test_a_brain_without_a_channel_posts_nothing_and_reads_nothing() -> void:
	var a := _brain()
	a.post(MARK, Vector2.ZERO)
	assert_eq(a.inbox(MARK), [])
	assert_false(a.react_ready(MARK))
	a.reacted(MARK)
	assert_null(a.comms)


# ── Row 5: a freed sender ────────────────────────────────────────────────────────────────────────

func test_a_message_from_a_freed_sender_is_still_delivered() -> void:
	var ch := SquadComms.new()
	var a := EnemyBrain.new()
	var b := _brain()
	a.comms = ch
	b.comms = ch
	a.post(MARK, Vector2(9.0, 9.0))
	a.free()
	ch.flush(DT)
	var got := b.inbox(MARK)
	assert_eq(got.size(), 1)
	var m: SquadComms.Message = got[0]
	assert_false(is_instance_valid(m.sender), "the sender is gone")
	assert_eq(m.position, Vector2(9.0, 9.0), "the fact is not")
	ch.flush(DT)


# ── Row 6: scope ─────────────────────────────────────────────────────────────────────────────────

func test_a_post_in_one_encounter_never_reaches_another() -> void:
	var w := _world()
	var one := _spawn(w, _def(&"one", ANCHOR, [EncounterCatalog.SWARM_DRONE, EncounterCatalog.SWARM_DRONE]))
	var two := _spawn(w, _def(&"two", ANCHOR + Vector2(3000.0, 0.0), [EncounterCatalog.SWARM_DRONE]))
	assert_ne(one.comms, two.comms, "one channel each")
	var a := _brain_of(one.live_members()[0])
	var b := _brain_of(one.live_members()[1])
	var other := _brain_of(two.live_members()[0])
	a.post(MARK, Vector2.ZERO)
	one.tick(DT, null)
	two.tick(DT, null)
	assert_eq(b.inbox(MARK).size(), 1, "its own squad hears it")
	assert_eq(other.inbox(MARK).size(), 0, "the other encounter does not")
	assert_eq(two.comms.last_seq, 0)


# ── Row 7: hand-out ──────────────────────────────────────────────────────────────────────────────

func test_every_spawned_member_shares_its_encounters_channel() -> void:
	var w := _world()
	var enc := _spawn(w, _def(&"pair", ANCHOR, [EncounterCatalog.SWARM_DRONE, EncounterCatalog.FIGHTER, EncounterCatalog.SNIPER]))
	assert_not_null(enc.comms)
	assert_eq(enc.live_members().size(), 3)
	for m: Node2D in enc.live_members():
		assert_eq(_brain_of(m).comms, enc.comms, "%s holds the encounter's channel" % m.name)


func test_spawn_at_hands_the_channel_out_too() -> void:
	var w := _world()
	var scout: EncounterDefinition
	for d: EncounterDefinition in EncounterCatalog.hub_dynamic():
		if d.id == &"scout":
			scout = d
	var enc: Encounter = w.director.spawn_at(scout, ANCHOR + Vector2(1400.0, 0.0))
	assert_not_null(enc.comms)
	assert_false(enc.live_members().is_empty())
	for m: Node2D in enc.live_members():
		m.set_physics_process(false)
		assert_eq(_brain_of(m).comms, enc.comms)


func test_an_adopted_orphan_gets_the_channel_of_the_encounter_that_adopts_it() -> void:
	var w := _world()
	var enc := _spawn(w, _def(&"carrier", ANCHOR, [EncounterCatalog.CARRIER]))
	var launcher: Node2D = enc.live_members()[0]
	var child := (load(EncounterCatalog.SWARM_DRONE) as PackedScene).instantiate() as Node2D
	child.set_meta(EncounterDirector.LAUNCHED_BY_META, launcher)
	w.container.add_child(child)
	child.set_physics_process(false)
	assert_null(_brain_of(child).comms, "before adoption")
	EventBus.enemy_spawned_orphan.emit(child)
	assert_true(enc.has_member(child))
	assert_eq(_brain_of(child).comms, enc.comms)


func test_a_scene_placed_enemy_has_no_channel() -> void:
	var w := _world()
	var placed := (load(EncounterCatalog.SWARM_DRONE) as PackedScene).instantiate() as Node2D
	w.container.add_child(placed)
	placed.set_physics_process(false)
	assert_null(_brain_of(placed).comms)


func test_an_assault_spawn_has_no_channel() -> void:
	var w := _world(true, true)
	var drone := (load(EncounterCatalog.SWARM_DRONE) as PackedScene).instantiate() as Node2D
	w.container.add_child(drone)
	drone.set_physics_process(false)
	assert_null(_brain_of(drone).comms, "no wave spawn is handed one")


func test_comms_enabled_false_hands_nothing_out() -> void:
	var w := _world(false)
	var enc := _spawn(w, _def(&"pair", ANCHOR, [EncounterCatalog.SWARM_DRONE, EncounterCatalog.FIGHTER]))
	assert_null(enc.comms, "the encounter has none")
	for m: Node2D in enc.live_members():
		assert_null(_brain_of(m).comms)
	enc.tick(DT, null)
	enc.cleanup()
	assert_eq(enc.status, Encounter.Status.CLEANED, "an encounter without a channel still ticks and cleans up")


func test_a_new_encounter_builds_its_own_channel() -> void:
	var enc := Encounter.new(EncounterDefinition.new(), Vector2.ZERO)
	assert_not_null(enc.comms)
	assert_eq(enc.comms.last_seq, 0)


# ── Row 8: cleanup ───────────────────────────────────────────────────────────────────────────────

func test_the_encounter_flushes_last_and_cleanup_clears_the_channel() -> void:
	var w := _world()
	var enc := _spawn(w, _def(&"pair", ANCHOR, [EncounterCatalog.SWARM_DRONE, EncounterCatalog.SWARM_DRONE]))
	var a := _brain_of(enc.live_members()[0])
	var b := _brain_of(enc.live_members()[1])
	a.post(MARK, Vector2.ZERO)
	assert_eq(b.inbox(MARK).size(), 0, "not before the encounter's tick")
	enc.tick(DT, null)
	assert_eq(enc.comms.time, DT, "the encounter ticks the channel clock")
	assert_eq(b.inbox(MARK).size(), 1)
	a.post(BOOST, Vector2.ZERO)
	enc.cleanup()
	assert_eq(enc.comms.last_seq, 0, "cleared")
	assert_eq(enc.comms.time, 0.0)
	enc.comms.flush(DT)
	assert_eq(b.inbox(BOOST).size(), 0, "the outbox went with it")


# ── Row 9: the reaction cooldown ─────────────────────────────────────────────────────────────────

func test_react_ready_comes_back_at_three_seconds() -> void:
	var ch := SquadComms.new()
	var a := _brain()
	a.comms = ch
	assert_true(a.react_ready(MARK), "never reacted")
	a.reacted(MARK)
	assert_eq(ch.reactions(MARK), 1, "counted on the channel")
	assert_false(a.react_ready(MARK), "0 s")
	ch.flush(2.99)
	assert_false(a.react_ready(MARK), "2.99 s")
	ch.flush(0.01)
	assert_true(a.react_ready(MARK), "3.0 s")
	assert_true(a.react_ready(BOOST), "another type has its own cooldown")


func test_the_cooldown_is_per_receiver() -> void:
	var ch := SquadComms.new()
	var a := _brain()
	var b := _brain()
	a.comms = ch
	b.comms = ch
	a.reacted(MARK)
	assert_false(a.react_ready(MARK))
	assert_true(b.react_ready(MARK))


# ── Row 10: no history for a joiner ──────────────────────────────────────────────────────────────

## A channel holding one live flushed message (seq 1) and one outbox message (seq 2).
func _history() -> SquadComms:
	var ch := SquadComms.new()
	var old := _brain()
	old.comms = ch
	old.post(MARK, Vector2(1.0, 1.0))
	ch.flush(DT)
	old.post(MARK, Vector2(2.0, 2.0))
	return ch


func test_a_brain_handed_a_channel_reads_none_of_its_history() -> void:
	var ch := _history()
	assert_eq(ch.last_seq, 2, "the outbox post counts")
	var joiner := _brain()
	joiner.comms = ch
	assert_eq(joiner.inbox(MARK).size(), 0, "neither the live message nor the outbox one, before the flush")
	ch.flush(DT)
	assert_eq(joiner.inbox(MARK).size(), 0, "nor after it")
	var poster := _brain()
	poster.comms = ch
	poster.post(MARK, Vector2(3.0, 3.0))
	ch.flush(DT)
	var got := joiner.inbox(MARK)
	assert_eq(got.size(), 1, "a message posted after the hand-out is read")
	assert_eq((got[0] as SquadComms.Message).position, Vector2(3.0, 3.0))
	assert_eq(joiner.inbox(MARK).size(), 0, "once")


func test_setting_the_channel_to_null_and_back_refloors() -> void:
	var ch := _history()
	var joiner := _brain()
	joiner.comms = ch
	ch.flush(DT)
	joiner.comms = null
	assert_eq(joiner.inbox(MARK), [], "no channel, no inbox")
	var poster := _brain()
	poster.comms = ch
	poster.post(MARK, Vector2.ZERO)
	ch.flush(DT)
	joiner.comms = ch
	assert_eq(joiner.inbox(MARK).size(), 0, "the message posted while it was away is history now")


func test_negative_control_a_floor_forced_to_zero_reads_both_old_messages() -> void:
	var ch := _history()
	var joiner := _brain()
	joiner.comms = ch
	joiner._comms_floor = 0
	ch.flush(DT)
	assert_eq(joiner.inbox(MARK).size(), 2, "the floor is what stops it")


func test_a_reinforcement_added_by_the_director_reads_no_history() -> void:
	var w := _world()
	var enc := _spawn(w, _def(&"pair", ANCHOR, [EncounterCatalog.SWARM_DRONE]))
	var first := _brain_of(enc.live_members()[0])
	first.post(MARK, Vector2.ZERO)
	enc.tick(DT, null)
	var child := (load(EncounterCatalog.SWARM_DRONE) as PackedScene).instantiate() as Node2D
	child.set_meta(EncounterDirector.LAUNCHED_BY_META, enc.live_members()[0])
	w.container.add_child(child)
	child.set_physics_process(false)
	EventBus.enemy_spawned_orphan.emit(child)
	assert_eq(_brain_of(child).inbox(MARK).size(), 0, "the mark that was live when it was adopted is history")

extends GutTest
## The squad channel (Phase 14 t2, docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md §2.2, rows 1-4 and the small API).
##
## Rows: (1) a post is not readable on its own tick, is after `flush()`, and is gone at its ttl (boundary `ttl - 2e-6` live, `ttl`
## gone); (2) post order, and a sender never reads its own; (3) `unread()` honours the read cursor; (4) claims are two side slots resolved at
## `flush()`: pending before it, required before preferred in one flush, a refused required request takes no slot, one request per
## reader, an expired message ignores a request, and no order of {required -1, required +1, preferred -1} ever shares a side, in one
## flush or in three. Plus `refresh()`, the counters and the record log, `last_seq` and `clear()`.
##
## Pure data: no scene is loaded. The senders are bare `Node`s freed by `autofree()`.

const DT := 1.0 / 60.0
const MARK := SquadComms.Type.TARGET_MARKED
const BOOST := SquadComms.Type.PLAYER_BOOSTING

var _ch: SquadComms


func before_each() -> void:
	_ch = SquadComms.new()


func _sender() -> Node:
	return autofree(Node.new())


func _ids(msgs: Array) -> Array[int]:
	var out: Array[int] = []
	for m: SquadComms.Message in msgs:
		out.append(m.seq)
	return out


# ── Row 1: latency and ttl ───────────────────────────────────────────────────────────────────────

func test_a_post_is_not_readable_until_the_flush() -> void:
	var a := _sender()
	_ch.post(MARK, a, &"sniper", Vector2(1.0, 2.0))
	assert_eq(_ch.unread(MARK, 0, 0).size(), 0, "same tick: nothing")
	_ch.flush(DT)
	var got := _ch.unread(MARK, 0, 0)
	assert_eq(got.size(), 1, "next tick: delivered")
	var m: SquadComms.Message = got[0]
	assert_eq(m.position, Vector2(1.0, 2.0))
	assert_eq(m.kind, &"sniper")
	assert_eq(m.sender_id, a.get_instance_id())
	assert_eq(m.ttl, SquadComms.DEFAULT_TTL[MARK], "a negative ttl takes the type's default")


func test_the_default_ttls_are_the_planned_ones() -> void:
	var want := {
		SquadComms.Type.TARGET_MARKED: 3.0, SquadComms.Type.BEGIN_ATTACK: 1.5, SquadComms.Type.PLAYER_BOOSTING: 1.5,
		SquadComms.Type.ALLY_DAMAGED: 1.0, SquadComms.Type.ALLY_DESTROYED: 3.0, SquadComms.Type.RETREAT: 3.0,
		SquadComms.Type.REPOSITION: 3.0, SquadComms.Type.FORMATION_BROKEN: 5.0,
	}
	assert_eq(SquadComms.DEFAULT_TTL, want)
	assert_eq(SquadComms.Type.size(), 8)
	assert_eq(SquadComms.Type.FORMATION_BROKEN, 7, "append-only: the eighth type is 7")


func test_a_message_is_live_at_ttl_minus_two_micro_and_gone_at_ttl() -> void:
	_ch.post(MARK, _sender(), &"", Vector2.ZERO, Vector2.ZERO, 0.0, 0, 1.0)
	_ch.flush(1.0 - 2e-6)
	assert_eq(_ch.unread(MARK, 0, 0).size(), 1, "ttl - 2e-6: still live")
	_ch.flush(2e-6)
	assert_eq(_ch.unread(MARK, 0, 0).size(), 0, "ttl: gone")


func test_an_explicit_ttl_overrides_the_default() -> void:
	_ch.post(MARK, _sender(), &"", Vector2.ZERO, Vector2.ZERO, 0.0, 0, 0.5)
	_ch.flush(0.4)
	assert_eq(_ch.unread(MARK, 0, 0).size(), 1)
	_ch.flush(0.2)
	assert_eq(_ch.unread(MARK, 0, 0).size(), 0)


func test_a_message_posted_before_a_flush_is_not_aged_by_the_flush_that_delivers_it_past_its_ttl() -> void:
	# A post at time 0 with ttl 1: the first flush is 5 s long. The message is delivered by it (the expiry pass runs before the
	# outbox joins the inbox) and is gone at the next flush.
	_ch.post(MARK, _sender(), &"", Vector2.ZERO, Vector2.ZERO, 0.0, 0, 1.0)
	_ch.flush(5.0)
	assert_eq(_ch.unread(MARK, 0, 0).size(), 1, "delivered")
	_ch.flush(DT)
	assert_eq(_ch.unread(MARK, 0, 0).size(), 0, "dropped by the next flush")


# ── Row 2: order, and no self-read ───────────────────────────────────────────────────────────────

func test_three_posts_read_back_in_post_order() -> void:
	var a := _sender()
	var b := _sender()
	var c := _sender()
	_ch.post(MARK, b, &"", Vector2.ZERO)
	_ch.post(MARK, a, &"", Vector2.ZERO)
	_ch.post(MARK, c, &"", Vector2.ZERO)
	_ch.flush(DT)
	assert_eq(_ids(_ch.unread(MARK, 0, 0)), [1, 2, 3])
	var senders: Array[int] = []
	for m: SquadComms.Message in _ch.unread(MARK, 0, 0):
		senders.append(m.sender_id)
	assert_eq(senders, [b.get_instance_id(), a.get_instance_id(), c.get_instance_id()])


func test_a_sender_never_reads_its_own_message() -> void:
	var a := _sender()
	var b := _sender()
	_ch.post(MARK, a, &"", Vector2.ZERO)
	_ch.post(MARK, b, &"", Vector2.ZERO)
	_ch.flush(DT)
	assert_eq(_ids(_ch.unread(MARK, a.get_instance_id(), 0)), [2], "a reads only b's")
	assert_eq(_ids(_ch.unread(MARK, b.get_instance_id(), 0)), [1], "b reads only a's")


func test_unread_filters_by_type() -> void:
	_ch.post(MARK, _sender(), &"", Vector2.ZERO)
	_ch.post(BOOST, _sender(), &"", Vector2.ZERO)
	_ch.flush(DT)
	assert_eq(_ids(_ch.unread(BOOST, 0, 0)), [2])
	assert_eq(_ids(_ch.unread(MARK, 0, 0)), [1])


# ── Row 3: once per reader (the cursor) ──────────────────────────────────────────────────────────

func test_unread_after_a_seq_returns_only_newer_messages() -> void:
	for i in 3:
		_ch.post(MARK, _sender(), &"", Vector2.ZERO)
	_ch.flush(DT)
	assert_eq(_ids(_ch.unread(MARK, 0, 1)), [2, 3])
	assert_eq(_ids(_ch.unread(MARK, 0, 3)), [])


func test_last_seq_counts_the_outbox_and_survives_a_flush() -> void:
	assert_eq(_ch.last_seq, 0, "a new channel")
	_ch.post(MARK, _sender(), &"", Vector2.ZERO)
	assert_eq(_ch.last_seq, 1, "an outbox post counts")
	_ch.flush(DT)
	assert_eq(_ch.last_seq, 1)
	_ch.flush(10.0)
	assert_eq(_ch.last_seq, 1, "an expired message does not lower it")
	_ch.post(BOOST, _sender(), &"", Vector2.ZERO)
	assert_eq(_ch.last_seq, 2)


# ── Row 4: claims ────────────────────────────────────────────────────────────────────────────────

## A delivered, claimable message.
func _claimable(ttl: float = -1.0) -> SquadComms.Message:
	var m := _ch.post(MARK, _sender(), &"", Vector2.ZERO, Vector2.ZERO, 0.0, 2, ttl)
	_ch.flush(DT)
	return m


func test_claim_result_is_pending_until_the_flush() -> void:
	var m := _claimable()
	_ch.claim(m, 11, -1)
	assert_eq(_ch.claim_result(m, 11), SquadComms.CLAIM_PENDING)
	assert_eq(_ch.claim_result(m, 12), SquadComms.CLAIM_NONE, "a reader that never asked")
	_ch.flush(DT)
	assert_eq(_ch.claim_result(m, 11), -1)


func test_two_preferred_claims_for_one_side_split_and_a_third_is_refused() -> void:
	var m := _claimable()
	_ch.claim(m, 11, -1)
	_ch.claim(m, 12, -1)
	_ch.claim(m, 13, -1)
	_ch.flush(DT)
	assert_eq(_ch.claim_result(m, 11), -1)
	assert_eq(_ch.claim_result(m, 12), 1, "the other free slot")
	assert_eq(_ch.claim_result(m, 13), SquadComms.CLAIM_NONE, "none left")


func test_a_required_claim_queued_after_a_preferred_one_still_wins_the_side() -> void:
	var m := _claimable()
	_ch.claim(m, 11, -1)
	_ch.claim(m, 12, -1, true)
	_ch.flush(DT)
	assert_eq(_ch.claim_result(m, 12), -1, "required first")
	assert_eq(_ch.claim_result(m, 11), 1, "the preferred one takes the other side")


func test_a_required_claim_for_a_side_granted_earlier_is_refused_and_takes_no_slot() -> void:
	var m := _claimable()
	_ch.claim(m, 11, -1)
	_ch.flush(DT)
	_ch.claim(m, 12, -1, true)
	_ch.flush(DT)
	assert_eq(_ch.claim_result(m, 12), SquadComms.CLAIM_NONE, "refused")
	_ch.claim(m, 13, 1)
	_ch.flush(DT)
	assert_eq(_ch.claim_result(m, 13), 1, "+1 was left free by the refusal")


func test_one_reader_cannot_request_twice() -> void:
	var m := _claimable()
	_ch.claim(m, 11, -1)
	_ch.claim(m, 11, 1)
	_ch.flush(DT)
	assert_eq(_ch.claim_result(m, 11), -1, "the first request stands")
	_ch.claim(m, 11, 1, true)
	_ch.flush(DT)
	assert_eq(_ch.claim_result(m, 11), -1, "no second chance after a grant either")
	_ch.claim(m, 12, 1)
	_ch.flush(DT)
	assert_eq(_ch.claim_result(m, 12), 1, "the +1 slot was never taken by the duplicate")


func test_a_refused_reader_cannot_ask_again() -> void:
	var m := _claimable()
	_ch.claim(m, 11, -1)
	_ch.claim(m, 12, -1)
	_ch.claim(m, 13, -1)
	_ch.flush(DT)
	assert_eq(_ch.claim_result(m, 13), SquadComms.CLAIM_NONE)
	_ch.claim(m, 13, 1)
	_ch.flush(DT)
	assert_eq(_ch.claim_result(m, 13), SquadComms.CLAIM_NONE)


func test_an_expired_message_ignores_a_claim() -> void:
	var m := _claimable(1.0)
	_ch.flush(2.0)
	assert_eq(_ch.unread(MARK, 0, 0).size(), 0, "expired")
	_ch.claim(m, 11, -1)
	assert_eq(_ch.claim_result(m, 11), SquadComms.CLAIM_NONE, "ignored, not pending")
	_ch.flush(DT)
	assert_eq(_ch.claim_result(m, 11), SquadComms.CLAIM_NONE)


func test_a_claim_made_on_the_tick_a_message_expires_is_still_resolved() -> void:
	# Resolved before the expiry pass: the request was made while the message was live.
	var m := _claimable(1.0)
	_ch.claim(m, 11, -1)
	_ch.flush(5.0)
	assert_eq(_ch.claim_result(m, 11), -1)
	assert_eq(_ch.unread(MARK, 0, 0).size(), 0, "and the message is gone")


func test_a_message_still_in_the_outbox_cannot_be_claimed() -> void:
	var m := _ch.post(MARK, _sender(), &"", Vector2.ZERO, Vector2.ZERO, 0.0, 2)
	_ch.claim(m, 11, -1)
	_ch.flush(DT)
	assert_eq(_ch.claim_result(m, 11), SquadComms.CLAIM_NONE)


func test_a_message_without_claim_slots_ignores_claims() -> void:
	var m := _ch.post(MARK, _sender(), &"", Vector2.ZERO)
	_ch.flush(DT)
	_ch.claim(m, 11, -1)
	_ch.flush(DT)
	assert_eq(_ch.claim_result(m, 11), SquadComms.CLAIM_NONE)


## The three requests of the permutation row: A required -1, B required +1, C preferred -1.
const _REQUESTS := {
	"A": [101, -1, true],
	"B": [102, 1, true],
	"C": [103, -1, false],
}
const _ORDERS: Array[String] = ["ABC", "ACB", "BAC", "BCA", "CAB", "CBA"]


func _grants(m: SquadComms.Message) -> Dictionary:
	var out := {}
	for key: String in _REQUESTS:
		var id: int = _REQUESTS[key][0]
		out[key] = _ch.claim_result(m, id)
	return out


func _assert_no_shared_side(grants: Dictionary, label: String) -> void:
	var sides: Array[int] = []
	for key: String in grants:
		var g: int = grants[key]
		if g == -1 or g == 1:
			assert_false(sides.has(g), "%s: two grants on side %d" % [label, g])
			sides.append(g)


func test_three_requests_in_every_order_in_one_flush_give_required_their_sides() -> void:
	for order: String in _ORDERS:
		_ch = SquadComms.new()
		var m := _claimable()
		for ch: String in order:
			var r: Array = _REQUESTS[ch]
			_ch.claim(m, r[0], r[1], r[2])
		_ch.flush(DT)
		var g := _grants(m)
		assert_eq(g, {"A": -1, "B": 1, "C": SquadComms.CLAIM_NONE}, "one flush, order " + order)


func test_three_requests_in_every_order_over_three_flushes_never_share_a_side() -> void:
	for order: String in _ORDERS:
		_ch = SquadComms.new()
		var m := _claimable()
		for ch: String in order:
			var r: Array = _REQUESTS[ch]
			_ch.claim(m, r[0], r[1], r[2])
			_ch.flush(DT)
		var g := _grants(m)
		_assert_no_shared_side(g, "three flushes, order " + order)
		var granted := 0
		for key: String in g:
			if int(g[key]) != SquadComms.CLAIM_NONE:
				granted += 1
		assert_true(granted <= 2, "at most two slots, order " + order)
		assert_ne(g.A, SquadComms.CLAIM_PENDING, "nothing is left pending after its flush")


func test_a_preferred_claim_made_before_a_required_one_in_an_earlier_flush_keeps_its_side() -> void:
	# C (preferred -1) lands first and holds -1; A (required -1) later is refused without taking +1; B (required +1) still gets it.
	var m := _claimable()
	_ch.claim(m, 103, -1)
	_ch.flush(DT)
	_ch.claim(m, 101, -1, true)
	_ch.flush(DT)
	_ch.claim(m, 102, 1, true)
	_ch.flush(DT)
	assert_eq(_grants(m), {"A": SquadComms.CLAIM_NONE, "B": 1, "C": -1})


# ── refresh, counters, record, clear ─────────────────────────────────────────────────────────────

func test_refresh_resets_the_age_of_the_senders_newest_message_of_that_type() -> void:
	var a := _sender()
	_ch.post(MARK, a, &"", Vector2.ZERO, Vector2.ZERO, 0.0, 0, 1.0)
	_ch.flush(0.9)
	_ch.refresh(a.get_instance_id(), MARK)
	_ch.flush(0.9)
	assert_eq(_ch.unread(MARK, 0, 0).size(), 1, "refreshed 0.9 s ago, ttl 1.0")
	_ch.flush(0.2)
	assert_eq(_ch.unread(MARK, 0, 0).size(), 0, "then gone")


func test_refresh_leaves_another_senders_and_another_types_message_alone() -> void:
	var a := _sender()
	var b := _sender()
	_ch.post(MARK, b, &"", Vector2.ZERO, Vector2.ZERO, 0.0, 0, 1.0)
	_ch.post(BOOST, a, &"", Vector2.ZERO, Vector2.ZERO, 0.0, 0, 1.0)
	_ch.flush(0.9)
	_ch.refresh(a.get_instance_id(), MARK)
	_ch.flush(0.2)
	assert_eq(_ch.unread(MARK, 0, 0).size(), 0, "b's mark was not refreshed by a")
	assert_eq(_ch.unread(BOOST, 0, 0).size(), 0, "a's boost is another type")


func test_reaction_counters_and_the_record_log() -> void:
	_ch.record = true
	var a := _sender()
	_ch.post(MARK, a, &"sniper", Vector2.ZERO)
	_ch.flush(DT)
	_ch.note_reaction(MARK, 7)
	_ch.note_reaction(MARK, 8)
	assert_eq(_ch.reactions(MARK), 2)
	assert_eq(_ch.reactions(BOOST), 0)
	assert_eq(_ch.log.size(), 3)
	assert_eq(_ch.log[0], [0.0, "post", MARK, a.get_instance_id(), &"sniper"])
	assert_eq((_ch.log[1] as Array)[1], "react")


func test_nothing_is_logged_unless_recording() -> void:
	_ch.post(MARK, _sender(), &"", Vector2.ZERO)
	_ch.note_reaction(MARK, 1)
	assert_true(_ch.log.is_empty())


func test_clear_returns_everything_to_empty() -> void:
	var m := _claimable()
	_ch.post(BOOST, _sender(), &"", Vector2.ZERO)
	_ch.note_reaction(MARK, 1)
	_ch.player_boosting = true
	_ch.formation_broken = true
	_ch.boost_started_at = 3.0
	_ch.clear()
	assert_eq(_ch.last_seq, 0)
	assert_eq(_ch.time, 0.0)
	assert_eq(_ch.reactions(MARK), 0)
	assert_false(_ch.player_boosting)
	assert_false(_ch.formation_broken)
	assert_eq(_ch.boost_started_at, -INF)
	assert_eq(_ch.boost_ended_at, -INF)
	_ch.flush(DT)
	assert_eq(_ch.unread(MARK, 0, 0).size(), 0)
	assert_eq(_ch.unread(BOOST, 0, 0).size(), 0, "the outbox was dropped too")
	_ch.claim(m, 11, -1)
	assert_eq(_ch.claim_result(m, 11), SquadComms.CLAIM_NONE, "a cleared message is no longer claimable")


# ── Difficulty's two channel values (Phase 16 t9, plan cmug256v6005tm52wh0nd6wxl §2.11 / §4.9) ──────

func test_the_channel_values_default_to_todays() -> void:
	assert_eq(_ch.react_cooldown, 3.0)
	assert_eq(_ch.react_cooldown, SquadComms.REACT_COOLDOWN)
	assert_eq(_ch.claim_slots, 2)


func test_one_claim_slot_grants_the_first_request_and_refuses_the_second() -> void:
	_ch.claim_slots = 1
	var m := _claimable()
	_ch.claim(m, 11, -1)
	_ch.claim(m, 12, 1)  # the other side is free, and still refused
	_ch.claim(m, 13, -1)  # no fallback either
	_ch.flush(DT)
	assert_eq(_ch.claim_result(m, 11), -1)
	assert_eq(_ch.claim_result(m, 12), SquadComms.CLAIM_NONE)
	assert_eq(_ch.claim_result(m, 13), SquadComms.CLAIM_NONE)
	_ch.claim(m, 14, 1, true)  # a later flush, required
	_ch.flush(DT)
	assert_eq(_ch.claim_result(m, 14), SquadComms.CLAIM_NONE)


func test_one_claim_slot_still_goes_to_a_required_request_first() -> void:
	_ch.claim_slots = 1
	var m := _claimable()
	_ch.claim(m, 11, -1)
	_ch.claim(m, 12, 1, true)
	_ch.flush(DT)
	assert_eq(_ch.claim_result(m, 12), 1)
	assert_eq(_ch.claim_result(m, 11), SquadComms.CLAIM_NONE)


func test_a_longer_react_cooldown_holds_a_receiver_back() -> void:
	_ch.react_cooldown = 4.5
	var brain: EnemyBrain = autofree(EnemyBrain.new())
	brain.comms = _ch
	brain.reacted(MARK)
	_ch.flush(4.0)
	assert_false(brain.react_ready(MARK), "4.0 s: still cooling down")
	_ch.flush(0.5)
	assert_true(brain.react_ready(MARK), "4.5 s")


func test_clear_keeps_the_channel_values() -> void:
	_ch.react_cooldown = 4.5
	_ch.claim_slots = 1
	_ch.clear()
	assert_eq(_ch.react_cooldown, 4.5, "configuration, not state")
	assert_eq(_ch.claim_slots, 1)

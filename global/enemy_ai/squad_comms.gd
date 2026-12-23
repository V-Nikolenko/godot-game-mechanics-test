## The encounter's message channel (Phase 14 t2, docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md §2.2).
##
## One per `Encounter` (`Encounter.comms`); its members hold the only other references, through `EnemyBrain.comms`. Messages are
## **facts, never orders**: "a sniper marked the player here", "the player started boosting that way". A receiver decides for
## itself what, if anything, to do with one.
##
## **Delivery is deferred and double-buffered.** `post()` goes to an outbox; `Encounter.tick()` calls `flush()` last, after every
## member has ticked, which appends the outbox (post order) to the inbox. A receiver therefore reads a message on the tick after
## it was posted, never on the same tick, and the result never depends on the order the members tick in. A sender never reads its
## own message (`unread()` skips `reader_id == sender_id`).
##
## **Claims** are two side slots (-1 and +1) on a message posted with `claims` 2 (`claim_slots` of them may be granted). `claim()` only queues a request;
## `flush()` resolves the queue before it drops expired messages: every *required* request first, then every *preferred* one, each
## in request order. A required request takes slot `side` if it is free and is otherwise refused without taking a slot; a preferred
## one takes `side`, else the other free slot, else is refused. Two grants therefore never share a side, whatever the request
## order. `claim_result()` is `CLAIM_PENDING` until the flush, then the granted side or `CLAIM_NONE`.
##
## Clock: `time` advances only in `flush(delta)`; no `Timer`, `create_timer` or `_process`. This class never moves a ship.
class_name SquadComms
extends RefCounted

## Append-only.
enum Type {
	TARGET_MARKED, BEGIN_ATTACK, PLAYER_BOOSTING, ALLY_DAMAGED, ALLY_DESTROYED, RETREAT, REPOSITION, FORMATION_BROKEN,
}

## Seconds a message of each type stays readable.
const DEFAULT_TTL := {
	Type.TARGET_MARKED: 3.0, Type.BEGIN_ATTACK: 1.5, Type.PLAYER_BOOSTING: 1.5, Type.ALLY_DAMAGED: 1.0,
	Type.ALLY_DESTROYED: 3.0, Type.RETREAT: 3.0, Type.REPOSITION: 3.0, Type.FORMATION_BROKEN: 5.0,
}
## Per receiver and type, in channel seconds (`EnemyBrain.react_ready()`). The Normal value of `react_cooldown`.
const REACT_COOLDOWN := 3.0
## The player's cruise speed when none is known (px/s).
const DEFAULT_CRUISE := 420.0
## `claim_result()`: refused, or never requested.
const CLAIM_NONE := 0
## `claim_result()`: requested, waiting for `flush()`.
const CLAIM_PENDING := 2
## A message is gone when `time - posted_at >= ttl - TTL_EPSILON`.
const TTL_EPSILON := 1e-6
## `comms_kind()` values whose death breaks the formation at once (`Encounter`, FORMATION_BROKEN).
const LINCHPIN_KINDS: Array[StringName] = [&"support"]


## One posted fact. `sender` is a `Variant` on purpose: it may be a freed instance by the time anyone reads it (a typed `Node`
## field would error on the assignment); test it with `is_instance_valid()`.
class Message extends RefCounted:
	var seq: int = 0
	var type: int = 0
	var sender: Variant = null
	var sender_id: int = 0
	var kind: StringName = &""
	var position: Vector2 = Vector2.ZERO
	var direction: Vector2 = Vector2.ZERO
	var value: float = 0.0
	var posted_at: float = 0.0
	var ttl: float = 0.0
	## 2 = two side slots (-1, +1); 0 = not claimable.
	var claims: int = 0
	## True from the flush that delivers it until the flush that drops it (or `clear()`).
	var live: bool = false
	## side (-1 / +1) -> reader id that holds it.
	var slots: Dictionary = {}
	## reader id -> the side it was granted; a reader in `requested` and not here nor in `pending` was refused.
	var grants: Dictionary = {}
	var requested: Dictionary = {}
	var pending: Dictionary = {}


## The highest `seq` assigned so far (outbox included); 0 on a new or cleared channel.
var last_seq: int = 0
## Channel time, seconds; advanced only by `flush()`.
var time: float = 0.0

## The two values difficulty sets (Phase 16; `Encounter._init()`, off Normal only). Configuration, not state: `clear()` keeps them.
## Seconds a receiver waits before reacting to the same message type again.
var react_cooldown: float = REACT_COOLDOWN
## Side slots a claimable message grants, at most 2 (1 = one flank only).
var claim_slots: int = 2

## State written only by `Encounter` (t3 onwards); read by brains.
var player_boosting: bool = false
var boost_direction: Vector2 = Vector2.ZERO
var boost_started_at: float = -INF
var boost_ended_at: float = -INF
var support_alive: bool = false
var formation_broken: bool = false

## When true, `post()` and `note_reaction()` append `[time, "post" | "react", type, id, kind]` to `log` (the acceptance replay).
var record: bool = false
var log: Array = []

var _inbox: Array[Message] = []
var _outbox: Array[Message] = []
## [message, reader id, side, required] in request order.
var _claim_queue: Array = []
var _reactions: Dictionary = {}


## Queues a message for the next `flush()`. [param ttl] < 0 means `DEFAULT_TTL[type]`. [param claims] 2 gives it two side slots.
func post(type: int, sender: Node, kind: StringName, position: Vector2, direction: Vector2 = Vector2.ZERO, value: float = 0.0,
		claims: int = 0, ttl: float = -1.0) -> Message:
	var msg := Message.new()
	last_seq += 1
	msg.seq = last_seq
	msg.type = type
	msg.sender = sender
	msg.sender_id = sender.get_instance_id() if sender != null else 0
	msg.kind = kind
	msg.position = position
	msg.direction = direction
	msg.value = value
	msg.posted_at = time
	msg.ttl = ttl if ttl >= 0.0 else float(DEFAULT_TTL.get(type, 1.0))
	msg.claims = claims
	_outbox.append(msg)
	if record:
		log.append([time, "post", type, msg.sender_id, kind])
	return msg


## End of an encounter tick: resolve the queued claims, advance the clock, drop what expired, deliver the outbox.
func flush(delta: float) -> void:
	_resolve_claims()
	time += delta
	if not _inbox.is_empty():
		var kept: Array[Message] = []
		for m: Message in _inbox:
			if time - m.posted_at >= m.ttl - TTL_EPSILON:
				m.live = false
			else:
				kept.append(m)
		_inbox = kept
	if not _outbox.is_empty():
		for m: Message in _outbox:
			m.live = true
			_inbox.append(m)
		_outbox = []


## The live messages of [param type] with `seq` above [param after_seq] that [param reader_id] did not send, oldest first.
func unread(type: int, reader_id: int, after_seq: int) -> Array:
	var out: Array = []
	for m: Message in _inbox:
		if m.type == type and m.seq > after_seq and m.sender_id != reader_id:
			out.append(m)
	return out


## Asks for slot [param side] (-1 / +1) of [param msg]; resolved at the next `flush()`. Ignored when the message is not live (not
## delivered yet, or expired), is not claimable, or this reader already has a request or a grant on it.
func claim(msg: Message, reader_id: int, side: int, required: bool = false) -> void:
	if msg == null or not msg.live or msg.claims != 2 or msg.requested.has(reader_id) or side == 0:
		return
	var s := 1 if side > 0 else -1
	msg.requested[reader_id] = true
	msg.pending[reader_id] = true
	_claim_queue.append([msg, reader_id, s, required])


## `CLAIM_PENDING` until the flush that resolves the request, then the granted side (-1 / +1) or `CLAIM_NONE`.
func claim_result(msg: Message, reader_id: int) -> int:
	if msg == null:
		return CLAIM_NONE
	if msg.grants.has(reader_id):
		return int(msg.grants[reader_id])
	if msg.pending.has(reader_id):
		return CLAIM_PENDING
	return CLAIM_NONE


## Resets `posted_at` of [param sender_id]'s newest live message of [param type] (a REPOSITION keeps its TARGET_MARKED alive).
func refresh(sender_id: int, type: int) -> void:
	for i: int in range(_inbox.size() - 1, -1, -1):
		var m := _inbox[i]
		if m.sender_id == sender_id and m.type == type:
			m.posted_at = time
			return


func note_reaction(type: int, reader_id: int) -> void:
	_reactions[type] = int(_reactions.get(type, 0)) + 1
	if record:
		log.append([time, "react", type, reader_id, &""])


func reactions(type: int) -> int:
	return int(_reactions.get(type, 0))


## Everything back to empty (an encounter's cleanup). Messages already handed out stop being live.
func clear() -> void:
	for m: Message in _inbox:
		m.live = false
	for m: Message in _outbox:
		m.live = false
	_inbox = []
	_outbox = []
	_claim_queue = []
	_reactions = {}
	log = []
	last_seq = 0
	time = 0.0
	player_boosting = false
	boost_direction = Vector2.ZERO
	boost_started_at = -INF
	boost_ended_at = -INF
	support_alive = false
	formation_broken = false


func _resolve_claims() -> void:
	if _claim_queue.is_empty():
		return
	for pass_required: bool in [true, false]:
		for req: Array in _claim_queue:
			if bool(req[3]) != pass_required:
				continue
			var msg: Message = req[0]
			var reader: int = req[1]
			msg.pending.erase(reader)
			if not msg.live:
				continue
			if msg.slots.size() >= claim_slots:
				continue
			var side: int = req[2]
			if not msg.slots.has(side):
				_grant(msg, reader, side)
			elif not pass_required and not msg.slots.has(-side):
				_grant(msg, reader, -side)
	_claim_queue = []


func _grant(msg: Message, reader: int, side: int) -> void:
	msg.slots[side] = reader
	msg.grants[reader] = side

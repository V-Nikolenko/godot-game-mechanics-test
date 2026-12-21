class_name RouteBurst
extends RefCounted
## The clock of one fixed burst of a route ship (Phase 15 t11, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.12): a lead-in
## (the telegraph or the spin-up), then `count` rounds `gap` seconds apart. Measured on the follower's route clock, so a round is due
## on the first tick whose route time is at or past `start + lead_in + index * gap` (the shared `x <= 1e-6` clock rule). It holds the
## direction the burst fixed at its first round and draws no random numbers. `FighterRouteActions` and `GatlingRouteActions` each own one.

const CLOCK_EPSILON := 1e-6

var active := false
var count := 0
var gap := 0.0
var lead_in := 0.0
## Index of the next round to release.
var next_round := 0
## The direction fixed at the first round (`dir_fixed` false until then).
var dir := Vector2.ZERO
var dir_fixed := false

var _start := 0.0


func begin(route_time: float, rounds: int, round_gap: float, lead: float) -> void:
	active = true
	count = maxi(rounds, 0)
	gap = maxf(round_gap, 0.0)
	lead_in = maxf(lead, 0.0)
	next_round = 0
	dir = Vector2.ZERO
	dir_fixed = false
	_start = route_time


func stop() -> void:
	active = false
	dir_fixed = false


## Seconds from `begin()` to the last round: lead-in + (count - 1) * gap.
func duration() -> float:
	return lead_in + maxf(count - 1, 0) * gap


## True once the first round's time has come (the telegraph is over).
func armed(route_time: float) -> bool:
	return active and _due(route_time, 0)


## Indices of the rounds due at `route_time`, in order (each at most once). Marks them taken; the caller releases or skips each.
func take_due(route_time: float) -> Array[int]:
	var out: Array[int] = []
	while active and next_round < count and _due(route_time, next_round):
		out.append(next_round)
		next_round += 1
	return out


## True when every round has been taken.
func finished() -> bool:
	return next_round >= count


func _due(route_time: float, index: int) -> bool:
	return _start + lead_in + float(index) * gap - route_time <= CLOCK_EPSILON

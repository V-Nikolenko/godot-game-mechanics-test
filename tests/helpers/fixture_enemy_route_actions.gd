## Route actions of the fixture enemy (`fixture_enemy.gd`), found by the `<root script basename>_route_actions.gd` rule (Phase 15 t4).
## Records every start attempt, tick and cancel so `tests/integration/test_route_cues.gd` can assert on them. Actions: `burst`
## (1.0 s, fires), `finale` (ends the route at once), `long` (5 s) and the generic ones of the base class.
##
## No `class_name`: test-only types stay out of the global class list.
extends RouteActions

## [action, params, route_time] of every start attempt, refused or not.
var attempts: Array = []
## The same for the starts that were accepted.
var starts: Array = []
var ticks := 0
var cancels := 0
## Every `cancel()` call, running action or not.
var cancel_calls := 0
var _left := 0.0


func describe() -> Dictionary:
	var d := super.describe()
	d[&"burst"] = entry(1.0, false, true, false, 0.0, {"n": 0})
	d[&"finale"] = entry(0.0, false, false, true)
	d[&"long"] = entry(5.0, true, false, false, INF)
	return d


func start(action: StringName, params: Dictionary) -> bool:
	attempts.append([action, params, follower.route_time()])
	var ok := false
	match action:
		&"burst", &"long":
			_left = 1.0 if action == &"burst" else 5.0
			ok = true
		&"finale":
			ok = true
		_:
			ok = super.start(action, params)
	if ok:
		starts.append([action, params, follower.route_time()])
	if ok and action == &"finale":
		follower.finish_route()
	return ok


func tick(delta: float) -> void:
	super.tick(delta)
	ticks += 1
	if _left > 0.0:
		_left -= delta


func cancel() -> void:
	super.cancel()
	cancel_calls += 1
	if _left > 0.0:
		cancels += 1
	_left = 0.0


func busy() -> bool:
	return _left > 0.0 or super.busy()

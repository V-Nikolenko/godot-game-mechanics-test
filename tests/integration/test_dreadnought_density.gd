## The Dreadnought's measured Assault bullet density in every phase state (docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.12; Phase 12 t12), the Ph11 method
## (`test_fortress_weapons.gd` -> "Assault density, measured"): the frozen fortress bounds, none widened. Assault harness only (Open Space has no density rule).
##
## The boss is the real one, NOT quiet (escort caps 0 so only its own mounts launch), spawned through `tests/helpers/dreadnought_fixture.gd` and hand-ticked
## with the fixture's `hand_tick` (brain + mover, the position written from the velocity) at 1/60 s over the stadium, the player parked 250 px below the lower
## leg. Every state is reached through the real damage paths (`kill_part`, `ladder`), never by writing a brain field. Each launch (a mount's `round_fired`: shell,
## fan rocket, torpedo) is counted and its round returned to its pool at once, so no pool ever empties by test artefact (and a pool that does report empty fails).
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const FIXTURE: GDScript = preload("res://tests/helpers/dreadnought_fixture.gd")
const SHIPPED: DreadnoughtConfig = preload("res://assault/scenes/enemies/dreadnought/dreadnought_config.tres")  # read only

const DT := 1.0 / 60.0
const MEAN_CEILING := 13.3  # frozen (Ph11): 2.0 x the station's legacy turret rate (6.67 /s)
const PEAK_CEILING := 30  # frozen (Ph11): 1.25 x the station's legacy 2 s peak (24)
const SETTLE := 1.0
const COUNT := 10.0
const WEAPONS: Array[StringName] = [
	Dreadnought.TORPEDO_TUBE, Dreadnought.MISSILE_RACK, Dreadnought.BROADSIDE_PORT, Dreadnought.BROADSIDE_STARBOARD,
]
## World y of the player's row: 250 px below the lower leg (§2.7.3).
const BELOW := 400.0 + 250.0
const UNDER := 400.0
## The five player positions: below centre, left, right and under each leg end (world x = spawn x 640 -/+ `assault_sweep_half_width` 380).
const POSITIONS := {
	"centre": Vector2(640.0, BELOW),
	"left": Vector2(140.0, UNDER),
	"right": Vector2(1140.0, UNDER),
	"left_end": Vector2(260.0, BELOW),
	"right_end": Vector2(1020.0, BELOW),
}
## Each state: the real kills that reach it, the phase ids it must read, and whether the committed cap is 3 (`critical` or `crippled`).
const STATES := {
	"hunting": {"steps": [], "engines": &"twin_engines", "hull": &"hunting", "cap": 2},
	"listing_port": {"steps": [&"engine_port"], "engines": &"listing", "hull": &"hunting", "cap": 2},
	"listing_starboard": {"steps": [&"engine_starboard"], "engines": &"listing", "hull": &"hunting", "cap": 2},
	"crippled": {"steps": [&"engine_port", &"engine_starboard"], "engines": &"crippled", "hull": &"hunting", "cap": 3},
	"critical": {"steps": [[&"core", 0.35]], "engines": &"twin_engines", "hull": &"critical", "cap": 3},
	"critical_crippled": {"steps": [&"engine_port", &"engine_starboard", [&"core", 0.35]], "engines": &"crippled", "hull": &"critical", "cap": 3},
}

var _roots: Array[Node] = []


func after_each() -> void:
	_roots.clear()


## A fresh Assault world; an earlier world leaves the tree first (its player and camera would still resolve).
func _world():
	for old in _roots:
		if is_instance_valid(old) and old.is_inside_tree():
			old.get_parent().remove_child(old)
	var h = HARNESS.assault()
	add_child_autofree(h.root)
	_roots.append(h.root)
	h.player.global_position = Vector2(640.0, BELOW)
	return h


func _pools(d: Dreadnought) -> Array[BulletPool]:
	var out: Array[BulletPool] = []
	for child in d.get_children():
		if child is BulletPool:
			out.append(child)
	return out


## One hand tick, then the rounds launched during it counted and returned at once. Returns [launches, committed parts].
func _tick(d: Dreadnought, launched: Array, pools: Array[BulletPool]) -> Array:
	FIXTURE.hand_tick(d, DT)
	var n := launched.size()
	for r in launched:
		if is_instance_valid(r):
			r.expired.emit()
			for pool in pools:
				pool._recycle(r)
	launched.clear()
	return [n, d.brain().committed_parts()]


func _measure(d: Dreadnought, h, at: Vector2, cap: int) -> Dictionary:
	var pools := _pools(d)
	var launched := []
	for id in WEAPONS:
		for mount in d.modular_hull().mounts_of(id):
			mount.round_fired.connect(func(r: Node2D) -> void: launched.append(r))
	h.player.global_position = at
	h.player.velocity = Vector2.ZERO
	var max_committed := 0
	for i in int(round(SETTLE / DT)):
		max_committed = maxi(max_committed, _tick(d, launched, pools)[1])
	var per_tick: Array[int] = []
	for i in int(round(COUNT / DT)):
		var t := _tick(d, launched, pools)
		per_tick.append(t[0])
		max_committed = maxi(max_committed, t[1])
	var total := 0
	var peak := 0
	var window := 0
	var span := int(round(2.0 / DT))
	for i in per_tick.size():
		total += per_tick[i]
		window += per_tick[i]
		if i >= span:
			window -= per_tick[i - span]
		peak = maxi(peak, window)
	var dry := false
	for pool in pools:
		dry = dry or pool._warned_exhausted
	return {"mean": float(total) / COUNT, "peak": peak, "dry": dry, "committed": max_committed, "cap": cap}


func test_assault_density_in_every_phase_state_at_five_positions() -> void:
	for state_id in STATES:
		var state: Dictionary = STATES[state_id]
		var h = _world()
		var d: Dreadnought = FIXTURE.spawn(h, {"quiet": false, "pos": Vector2(640.0, SHIPPED.assault_leg_high_y), "props": {"escort_cap_open_space": 0, "escort_cap_assault": 0}})
		FIXTURE.ladder(d, state["steps"])
		assert_eq(d.engine_driver().current_id(), state["engines"], "sanity: %s engine track" % state_id)
		assert_eq(d.phase_driver().current_id(), state["hull"], "sanity: %s hull track" % state_id)
		var worst := {"mean": 0.0, "peak": 0, "at": ""}
		var overall_peak := 0
		for label in POSITIONS:
			var m := _measure(d, h, POSITIONS[label], state["cap"])
			var where := "%s at %s: mean %.2f launches/s, peak %d in 2 s, committed <= %d" % [state_id, label, m["mean"], m["peak"], m["committed"]]
			assert_lte(m["mean"], MEAN_CEILING, "mean ceiling: " + where)
			assert_lte(m["peak"], PEAK_CEILING, "peak ceiling: " + where)
			assert_lte(m["committed"], state["cap"], "committed WEAPON parts: " + where)
			assert_false(m["dry"], "no pool ever empty: " + where)
			overall_peak = maxi(overall_peak, m["peak"])
			if m["mean"] > worst["mean"]:
				worst = {"mean": m["mean"], "peak": m["peak"], "at": label}
			if OS.is_stdout_verbose():
				print("[density] " + where)
		assert_gt(worst["mean"], 0.0, "%s: non-vacuous, the boss launched something in some position" % state_id)
		assert_eq(d.engine_driver().current_id(), state["engines"], "sanity: still %s after the count" % state_id)
		assert_eq(d.phase_driver().current_id(), state["hull"], "sanity: still %s (hull) after the count" % state_id)
		print("[density] %s worst mean: %s %.2f /s (peak in any position %d per 2 s)" % [state_id, worst["at"], worst["mean"], overall_peak])
		d.queue_free()
		await get_tree().process_frame

## The Carrier's measured Assault bullet density in every rung of its ladder (Phase 18 t7, docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.7, §4.6): the
## `test_dreadnought_density.gd` method against the same frozen bounds, none widened. Assault harness only (Open Space has no density rule).
##
## The real carrier with its hangars live, pinned in view (a crossing is shorter than the count, so this is its upper bound and a route's hold), hand-ticked
## at 1/60. Every rung is reached by wrecking parts (`overload` is left out: in Assault it adds and quickens no weapon); both guns always live. A launch (a mount's round or rocket, a side beam's start) is counted, and a pooled
## one goes back to its pool at once. The drones are launched but carry no gun.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const SCENE: PackedScene = preload("res://assault/scenes/enemies/carrier/carrier.tscn")

const DT := 1.0 / 60.0
const MEAN_CEILING := 13.3  # frozen (Ph11)
const PEAK_CEILING := 30  # frozen (Ph11): in any 2 s
const SETTLE := 1.0
const COUNT := 10.0
## `[hull centre, player]`: each spot lets a different set of weapons bear.
const SPOTS := {
	"below": [Vector2(640.0, 120.0), Vector2(640.0, 620.0)],  # the bow and the bank
	"broadside": [Vector2(640.0, 60.0), Vector2(1100.0, 100.0)],  # the port battery, the beam and the bank
	"quarter": [Vector2(640.0, 60.0), Vector2(900.0, 620.0)],  # the port battery, the bow, the beam and the bank
	"astern": [Vector2(640.0, 560.0), Vector2(640.0, 40.0)],  # the stern gun and the bank
}
## The wrecks that reach each rung. `underway` loses the engines so that both hangars launch.
const STATES := {
	&"screen": [],
	&"underway": [&"engine_port", &"engine_starboard"],
	&"core_exposed": [&"engine_port", &"engine_starboard", &"hangar_starboard"],
}

var _root: Node


## [param at] is `[hull centre, player]`. Returns the count over `COUNT` s after `SETTLE` s.
func _measure(wrecks: Array, state: StringName, at: Array) -> Dictionary:
	if _root != null:
		_root.get_parent().remove_child(_root)  # the earlier world's player and camera would still resolve
	var h = HARNESS.assault()
	add_child_autofree(h.root)
	_root = h.root
	h.player.global_position = at[1]
	var c := SCENE.instantiate() as Carrier
	c.global_position = at[0]
	h.root.add_child(c)
	c.set_physics_process(false)
	for id: StringName in wrecks:
		c.modular_hull().module(id).destroy()
	assert_eq(c.phase_driver().current_id(), state, "sanity: the rung")
	var launched: Array = []  # this tick's
	var seen := {&"stern": 0, &"dorsal": 0, &"beam": 0, &"drones": 0}
	var mounts: Array = c.battery_mounts() + [c.bow_mount(), c.missile_mount(), c.stern_mount()]
	for mount: TurretMount in mounts:
		var key := &"stern" if mount == c.stern_mount() else &"dorsal" if mount == c.missile_mount() else &""
		mount.round_fired.connect(func(r: Node2D) -> void:
			launched.append(r)
			if key != &"":
				seen[key] += 1)
	for id: StringName in [&"gun_port", &"gun_starboard"]:
		c.side_beam(id).phase_changed.connect(func(p: int) -> void:
			if p == EnemyBeam.Phase.TELEGRAPH:
				launched.append(null)
				seen[&"beam"] += 1)
	c.hangars().launched.connect(func(_id: StringName, children: Array) -> void: seen[&"drones"] += children.size())
	var pools: Array = c.get_children().filter(func(n: Node) -> bool: return n is BulletPool)
	var brain := c.get_node("Brain") as CarrierBrain
	var settle := int(round(SETTLE / DT))
	var per_tick: Array[int] = []
	var committed := 0
	for i in settle + int(round(COUNT / DT)):
		c._physics_process(DT)
		c.global_position = at[0]
		c.rotation = 0.0
		if i >= settle:
			per_tick.append(launched.size())
		committed = maxi(committed, brain.committed_attacks())
		for r: Variant in launched:
			if is_instance_valid(r):
				(r as Node).emit_signal(&"expired")
				for pool: BulletPool in pools:
					pool._recycle(r)  # ignores another pool's
		launched.clear()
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
	var dry := pools.any(func(p: BulletPool) -> bool: return p._warned_exhausted)
	return {"total": total, "mean": float(total) / COUNT, "peak": peak, "dry": dry, "committed": committed, "seen": seen,
			"cap": c.config.max_concurrent_attacks}


func test_assault_density_in_every_rung_at_every_spot() -> void:
	_root = null
	for state: StringName in STATES:
		var seen := {&"stern": 0, &"dorsal": 0, &"beam": 0, &"drones": 0}
		var worst := {"mean": 0.0, "peak": 0}
		var total := 0
		for spot: String in SPOTS:
			var m := _measure(STATES[state], state, SPOTS[spot])
			var where := "%s at %s: mean %.2f launches/s, peak %d in 2 s, committed <= %d" % [state, spot, m["mean"], m["peak"], m["committed"]]
			assert_lte(m["mean"], MEAN_CEILING, "mean ceiling: " + where)
			assert_lte(m["peak"], PEAK_CEILING, "peak ceiling: " + where)
			assert_lte(m["committed"], m["cap"], "committed attacks: " + where)
			total += m["total"]
			assert_false(m["dry"], "no pool ever empty: " + where)
			for key: StringName in seen:
				seen[key] += m["seen"][key]
			worst = {"mean": maxf(worst["mean"], m["mean"]), "peak": maxi(worst["peak"], m["peak"])}
			if OS.is_stdout_verbose():
				print("[density] " + where)
		print("[density] carrier %s: worst mean %.2f /s, worst peak %d per 2 s" % [state, worst["mean"], worst["peak"]])
		assert_gt(total, 0, "%s: non-vacuous" % state)
		assert_gt(seen[&"drones"], 0, "%s: the hangars were live" % state)
		if state == &"screen":
			assert_eq([seen[&"stern"], seen[&"dorsal"], seen[&"beam"]], [0, 0, 0], "screen: the later weapons are held")
		else:
			assert_gt(seen[&"beam"], 0, "%s: a beam was in the count" % state)
		if state == &"core_exposed":
			assert_gt(seen[&"stern"], 0, "the stern gun was in the count")
			assert_gt(seen[&"dorsal"], 0, "the bank was in the count")

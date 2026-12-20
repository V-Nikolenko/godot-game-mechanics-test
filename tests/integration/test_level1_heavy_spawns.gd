## Level 1's four Heavy Gunships (Phase 10 t11; epic plan docs/plans/cmug23oo90029m52wae4clve0/3-plan.md §2.12, task plan
## docs/plans/cmwafsrbi00azqs2yuwzayuk3/3-plan.md §3). Intent, not characterization: the three Cloud Descent heavies left their rails in t11 (a rail
## suspends the brain, so before t11 they never fired) and the deep_space one moved to `.at(160, -500)` (the owner's option M, with the hull's body
## `collision_mask` 0), so every row here asserts what t11 is for.
##
## PURE DATA (no physics): the pin `EXPECTED_PH10_GUNSHIPS` (trigger, offset, delay; the effective trigger is the wave's own), no rail, the frozen
## `_LEGACY_PEAK_HEAVIES` recomputed from the pre-t11 rails every run (`_LEGACY_ROWS`, the old `WaveBuilder.straight(42 / 36)` rails as data), the
## heavy count gate (peak alive per section <= 1.0 x the frozen peak; a section without one holds none), the spill-over row (a DURATION
## section's heavy, its last rocket included, is gone before its own section ends and before the next ENEMIES_CLEARED section's last trigger) and
## which heavies meet lasers at all (only the deep_space one: every Cloud Descent column set is dark before the first Cloud Descent heavy).
## A heavy's life is `engage_seconds + attack_window() + measured exit`; the exit is `ph10_exit_keys.gd`'s memoised corridor probe, read in
## `before_all()` before any replay world exists (its `prepare_probe` strips group `player` from the whole tree).
##
## The lit and unlit slice replays this file once held (deep_space lit, kill boundary, carried over, cloud_descent, the carrier's lit run)
## were retired in Phase 15 t1: level 1 is strict, so they replay an AI it no longer flies (DECISIONS, Phase 15 t1).
extends GutTest

const REPLAY: GDScript = preload("res://tests/helpers/level1_slice_replay.gd")
const PH10_EXITS: GDScript = preload("res://tests/helpers/ph10_exit_keys.gd")
const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const DroneConcurrency := preload("res://tests/helpers/level1_drone_concurrency.gd")
const CarrierTimeline := preload("res://tests/helpers/level1_carrier_timeline.gd")
const SWARM_CONFIG: SwarmDroneConfig = preload("res://assault/scenes/enemies/swarm_drone/swarm_drone_config.tres")  # read only
const RAZOR_CONFIG: RazorDroneConfig = preload("res://assault/scenes/enemies/razor_drone/razor_drone_config.tres")  # read only
const DIRECTOR_SCRIPT: GDScript = preload("res://assault/scenes/levels/edelia/1/level_1_director.gd")
const SHIPPED: HeavyGunshipConfig = preload("res://assault/scenes/enemies/heavy_gunship/heavy_gunship_config.tres")  # read only
const HEAVY := WaveBuilder.HEAVY_GUNSHIP
const Phase := HeavyGunshipBrain.Phase

## The rail sampling cap and step (`test_level1_specialist_spawns.gd`'s).
const _CULL_CAP := 20.0
const _CULL_STEP := 0.02

## Every Heavy Gunship line of level 1, in encounter order: section, the wave's own trigger, offset, delay. The deep_space offset is lever 2
## (task plan §5a, option M; the legacy row was (0, -500)).
const EXPECTED_PH10_GUNSHIPS: Array[Dictionary] = [
	{"section": &"deep_space", "trigger": 3.5, "offset": Vector2(160.0, -500.0), "delay": 0.0},
	{"section": &"cloud_descent", "trigger": 50.0, "offset": Vector2(0.0, -400.0), "delay": 0.0},
	{"section": &"cloud_descent", "trigger": 62.0, "offset": Vector2(-100.0, -400.0), "delay": 0.0},
	{"section": &"cloud_descent", "trigger": 62.0, "offset": Vector2(100.0, -400.0), "delay": 0.8},
]

## The most gunships alive at once per section before t11, from a computed run of `_legacy_peaks()` over `_LEGACY_ROWS` (frozen; the
## recompute row keeps it honest). Divided by in the count gate.
const _LEGACY_PEAK_HEAVIES: Dictionary = {
	&"deep_space": 1,
	&"cloud_descent": 3,
}

var _exit: Dictionary = {}
var _window: float = -1.0
var _rocket_life: float = -1.0


func before_all() -> void:
	_exit = PH10_EXITS.heavy_gunship_exit(self)


# ── Data ─────────────────────────────────────────────────────────────────────────────────────────────────────────────

func _build_sections() -> Array[LevelSection]:
	var d: Node = DIRECTOR_SCRIPT.new()
	var sections: Array[LevelSection] = d._build_sections()
	d.free()
	return sections


func _section(sections: Array[LevelSection], section_name: StringName) -> LevelSection:
	for s in sections:
		if s.section_name == section_name:
			return s
	return null


## One `{ "section", "trigger", "effective", "offset", "delay", "entry" }` per heavy line, in encounter order (`trigger` the wave's own,
## `effective` the running max in list order, the trigger `WaveManager` really uses).
func _heavy_lines(sections: Array[LevelSection]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for section in sections:
		var effective := -INF
		for wave: WaveResource in section.waves:
			effective = maxf(effective, wave.trigger_time)
			for entry: SpawnEntryResource in wave.entries:
				if entry.ship_scene == null or entry.ship_scene.resource_path != HEAVY:
					continue
				out.append({"section": section.section_name, "trigger": wave.trigger_time, "effective": effective,
					"offset": entry.base_offset, "delay": entry.spawn_delay, "entry": entry})
	return out


## The pin's shape of `_heavy_lines()`.
func _pin_rows(sections: Array[LevelSection]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for line in _heavy_lines(sections):
		out.append({"section": line["section"], "trigger": line["trigger"], "offset": line["offset"], "delay": line["delay"]})
	return out


## The four gunship rows as they shipped before t11 (the deep_space one AI since t4, at (0, -500); the Cloud Descent three on straight rails),
## as data: the legacy peak is recomputed from them every run.
func _legacy_rows() -> Array[Dictionary]:
	var b := WaveBuilder.new()
	return [
		{"section": &"deep_space", "trigger": 3.5, "offset": Vector2(0.0, -500.0), "delay": 0.0, "movement": null},
		{"section": &"cloud_descent", "trigger": 50.0, "offset": Vector2(0.0, -400.0), "delay": 0.0, "movement": b.straight(42)},
		{"section": &"cloud_descent", "trigger": 62.0, "offset": Vector2(-100.0, -400.0), "delay": 0.0, "movement": b.straight(36)},
		{"section": &"cloud_descent", "trigger": 62.0, "offset": Vector2(100.0, -400.0), "delay": 0.8, "movement": b.straight(36)},
	]


## A rail row lives until it leaves `enemy_cull_rect()` after having been inside it (the `EnemyPathMover` rule), capped at `_CULL_CAP`
## (`test_level1_specialist_spawns.gd::_rail_lifetime()`, copied: those helpers are another test's instance methods). Returns 0.0 for no rail;
## the caller treats a no-rail legacy gunship as never leaving (it held until killed).
func _rail_lifetime(offset: Vector2, movement: MovementResource, cam: ArenaCamera) -> float:
	if movement == null:
		return 0.0
	var rect := cam.enemy_cull_rect()
	var has_been_on_screen := false
	var t := 0.0
	while t <= _CULL_CAP:
		var world: Vector2 = (offset + movement.sample(t)) * ArenaCamera.WORLD_SCALE
		var inside := rect.has_point(world)
		if not has_been_on_screen:
			if inside:
				has_been_on_screen = true
		elif not inside:
			return t
		t += _CULL_STEP
	return _CULL_CAP


## `{ "count", "at" }`: the most intervals alive at once and the first start at which that is reached.
func _peak(intervals: Array[Dictionary]) -> Dictionary:
	var best := {"count": 0, "at": 0.0}
	for a in intervals:
		var t: float = a["start"]
		var alive := 0
		for b in intervals:
			if float(b["start"]) <= t and t < float(b["end"]):
				alive += 1
		if alive > int(best["count"]):
			best = {"count": alive, "at": t}
	return best


func _legacy_peaks() -> Dictionary:
	var cam := ArenaCamera.new()
	add_child_autofree(cam)
	var by_section: Dictionary = {}
	for row in _legacy_rows():
		var start: float = float(row["trigger"]) + float(row["delay"])
		var life := INF if row["movement"] == null else _rail_lifetime(row["offset"], row["movement"], cam)
		if not by_section.has(row["section"]):
			by_section[row["section"]] = [] as Array[Dictionary]
		(by_section[row["section"]] as Array[Dictionary]).append({"start": start, "end": start + life, "life": life})
	var out: Dictionary = {}
	for key in by_section:
		out[key] = {"peak": int(_peak(by_section[key])["count"]), "intervals": by_section[key]}
	return out


## The heavy cannon's window at full strength, from a live heavy's brain (`attack_window()`). Cached.
func _attack_window() -> float:
	if _window >= 0.0:
		return _window
	var h: RefCounted = HARNESS.assault()
	add_child(h.root)
	var g := (load(HEAVY) as PackedScene).instantiate() as HeavyGunship
	h.root.add_child(g)
	_window = (g.get_node(^"Brain") as HeavyGunshipBrain).attack_window()
	remove_child(h.root)
	h.root.free()
	return _window


## The longest a rear-missile rocket lives (s): max `max_time` over the Missiles mount's `pool_specs()` scenes, the mount found through the
## scene's own `Modules/Missiles/MountSlots/Slot0` variant. Cached.
func _rocket_max_life() -> float:
	if _rocket_life >= 0.0:
		return _rocket_life
	var g := (load(HEAVY) as PackedScene).instantiate()
	var variant: int = (g.get_node(^"Modules/Missiles/MountSlots/Slot0") as TurretMountSlot).variant
	g.free()
	var mount := TurretMountScenes.scene_for(variant).instantiate()
	_rocket_life = 0.0
	for spec: Dictionary in mount.pool_specs():
		var rocket := (spec["scene"] as PackedScene).instantiate()
		_rocket_life = maxf(_rocket_life, float(rocket.get(&"max_time")))
		rocket.free()
	mount.free()
	return _rocket_life


## `engage_seconds + attack_window() + measured exit`: a heavy's Assault life from its spawn.
func _heavy_life(engage: float = SHIPPED.engage_seconds) -> float:
	return engage + _attack_window() + float(_exit["seconds"])


func _heavy_intervals(section: LevelSection) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for line in _heavy_lines([section] as Array[LevelSection]):
		var start: float = float(line["effective"]) + float(line["delay"])
		out.append({"start": start, "end": start + _heavy_life()})
	return out


## A one-heavy wave at `trigger` inserted in list order (before the first wave that triggers later), so its effective trigger is its own.
func _insert_heavy_wave(section: LevelSection, trigger: float) -> void:
	var index := section.waves.size()
	for i in section.waves.size():
		if (section.waves[i] as WaveResource).trigger_time > trigger:
			index = i
			break
	var b := WaveBuilder.new()
	var waves: Array[WaveResource] = []
	waves.assign(section.waves)
	waves.insert(index, b.wave(trigger, [b.heavy_gunship().at(0, -400)]))
	section.waves = waves
	var effective := -INF
	for i in index + 1:
		effective = maxf(effective, (section.waves[i] as WaveResource).trigger_time)
	assert_almost_eq(effective, trigger, 0.0001, "sanity: the inserted wave sits in list order")


# ── The pin ──────────────────────────────────────────────────────────────────────────────────────────────────────────

func test_pinned_heavy_gunship_spawns_match_the_director() -> void:
	var sections := _build_sections()
	assert_eq(_pin_rows(sections), EXPECTED_PH10_GUNSHIPS, "a Heavy Gunship line's section, trigger, offset or delay changed")
	for line in _heavy_lines(sections):
		assert_almost_eq(float(line["effective"]), float(line["trigger"]), 0.0001,
			"%s %.1f s: the wave's effective trigger is its own (no later-listed wave holds it back)" % [line["section"], line["trigger"]])
	var placed: Array[Dictionary] = REPLAY.placed(HEAVY)
	assert_eq(placed.size(), EXPECTED_PH10_GUNSHIPS.size(), "the replay helper reads the same four lines")
	for i in mini(placed.size(), EXPECTED_PH10_GUNSHIPS.size()):
		assert_almost_eq(float(placed[i]["trigger"]), float(EXPECTED_PH10_GUNSHIPS[i]["trigger"]), 0.0001)
		assert_eq(placed[i]["offset"], EXPECTED_PH10_GUNSHIPS[i]["offset"])


## The legacy rows and the pin are the same four arrivals: only the deep_space offset moved (lever 2), so they agree on section, trigger, delay.
func test_the_legacy_rows_are_the_pins_arrivals() -> void:
	var legacy := _legacy_rows()
	assert_eq(legacy.size(), EXPECTED_PH10_GUNSHIPS.size())
	for i in mini(legacy.size(), EXPECTED_PH10_GUNSHIPS.size()):
		var a: Dictionary = legacy[i]
		var p: Dictionary = EXPECTED_PH10_GUNSHIPS[i]
		assert_eq(a["section"], p["section"])
		assert_almost_eq(float(a["trigger"]), float(p["trigger"]), 0.0001)
		assert_almost_eq(float(a["delay"]), float(p["delay"]), 0.0001)
		if a["section"] == &"cloud_descent":
			assert_eq(a["offset"], p["offset"], "a Cloud Descent heavy arrives where its gunship did")


## Boundaries: a changed delay or offset fails the pin.
func test_a_heavy_lines_changed_delay_or_offset_fails_the_pin() -> void:
	var sections := _build_sections()
	var lines := _heavy_lines(sections)
	assert_eq(lines.size(), 4, "sanity: four heavy lines")
	if lines.size() != 4:
		return
	(lines[2]["entry"] as SpawnEntryResource).spawn_delay += 0.5
	assert_ne(_pin_rows(sections), EXPECTED_PH10_GUNSHIPS, "a heavy with a changed delay must not match the pin")
	sections = _build_sections()
	(_heavy_lines(sections)[0]["entry"] as SpawnEntryResource).base_offset = Vector2(0.0, -500.0)
	assert_ne(_pin_rows(sections), EXPECTED_PH10_GUNSHIPS, "the legacy deep_space offset must not match the pin")


# ── No rail ──────────────────────────────────────────────────────────────────────────────────────────────────────────

func _rail_violations(sections: Array[LevelSection]) -> Array[String]:
	var out: Array[String] = []
	for line in _heavy_lines(sections):
		var entry: SpawnEntryResource = line["entry"]
		if entry.movement != null:
			out.append("%s %.1f s has a rail" % [line["section"], line["trigger"]])
		if entry.exit_mode != EnemyPathMover.ExitMode.FREE_ON_SCREEN_EXIT or entry.exit_time != 0.0:
			out.append("%s %.1f s has an exit mode" % [line["section"], line["trigger"]])
		if entry.formation != null:
			out.append("%s %.1f s has a formation" % [line["section"], line["trigger"]])
	return out


func test_no_heavy_gunship_rides_a_rail() -> void:
	assert_eq(_rail_violations(_build_sections()), [] as Array[String], "a rail suspends the heavy's brain: it never fires")


## Boundary: the 50.0 s heavy's legacy `.move(b.straight(42))` put back fails it.
func test_a_heavy_given_its_rail_back_fails_the_no_rail_check() -> void:
	var sections := _build_sections()
	var lines := _heavy_lines(sections)
	assert_eq(lines.size(), 4, "sanity: four heavy lines")
	if lines.size() != 4:
		return
	(lines[1]["entry"] as SpawnEntryResource).movement = WaveBuilder.new().straight(42)
	assert_eq(_rail_violations(sections).size(), 1, "the railed 50.0 s heavy is flagged")


# ── The legacy peak, the count gate ──────────────────────────────────────────────────────────────────────────────────

func test_the_legacy_peak_heavies_recompute_to_the_frozen_values() -> void:
	var peaks := _legacy_peaks()
	assert_eq(peaks.size(), _LEGACY_PEAK_HEAVIES.size(), "the frozen constant covers every legacy section")
	for key in _LEGACY_PEAK_HEAVIES:
		assert_true(peaks.has(key), "%s had legacy gunships" % key)
		if not peaks.has(key):
			continue
		var lives: Array = (peaks[key]["intervals"] as Array).map(func(a: Dictionary) -> String: return "%.2f" % float(a["life"]))
		gut.p("%s: legacy peak %d (lives %s)" % [key, peaks[key]["peak"], lives])
		assert_eq(int(peaks[key]["peak"]), int(_LEGACY_PEAK_HEAVIES[key]), "%s: legacy peak gunships changed" % key)
	var rail := _legacy_peaks()[&"cloud_descent"]["intervals"][0] as Dictionary
	assert_between(float(rail["life"]), 12.8, _CULL_CAP - _CULL_STEP,
		"the 50.0 s rail outlived the 62.8 s spawn and left the cull rect before the cap")


func test_the_measured_heavy_exit_is_real() -> void:
	gut.p("heavy life %.2f s = engage %.1f + attack window %.2f + measured exit %.2f (worst from %s over %d runs, %d capped)" % [_heavy_life(),
		SHIPPED.engage_seconds, _attack_window(), _exit["seconds"], _exit["start"], _exit["runs"], _exit["capped"]])
	assert_eq(int(_exit["capped"]), 0, "no probe run hit the cap")
	assert_gt(float(_exit["seconds"]), 0.0)


func test_peak_alive_heavies_stay_within_the_legacy_peak() -> void:
	var checked := 0
	for section in _build_sections():
		var peak := _peak(_heavy_intervals(section))
		var limit := int(_LEGACY_PEAK_HEAVIES.get(section.section_name, 0))
		if int(peak["count"]) > 0 or limit > 0:
			gut.p("%s: peak alive heavies %d at %.2f s (frozen %d)" % [section.section_name, peak["count"], peak["at"], limit])
		assert_lte(int(peak["count"]), limit, "%s: more heavies alive at once than the legacy gunships" % section.section_name)
		checked += 1
	assert_eq(checked, 5, "sanity: every level-1 section was checked")


## Boundary: one extra heavy inserted (in list order) at each section's own peak moment fails the gate.
func test_one_extra_heavy_at_the_peak_fails_the_count_gate() -> void:
	for key in _LEGACY_PEAK_HEAVIES:
		var section := _section(_build_sections(), key)
		var before := _peak(_heavy_intervals(section))
		_insert_heavy_wave(section, float(before["at"]))
		var after := _peak(_heavy_intervals(section))
		gut.p("%s + one heavy at %.2f s: peak %d -> %d (frozen %d)" % [key, before["at"], before["count"], after["count"], _LEGACY_PEAK_HEAVIES[key]])
		assert_eq(int(after["count"]), int(before["count"]) + 1, "%s: the extra heavy is alive at the peak" % key)
		assert_gt(int(after["count"]), int(_LEGACY_PEAK_HEAVIES[key]), "%s: the count gate must reject it" % key)


## Boundary: planet_approach had no gunship, so a heavy there fails the gate.
func test_a_heavy_in_planet_approach_fails_the_count_gate() -> void:
	var section := _section(_build_sections(), &"planet_approach")
	assert_eq(_peak(_heavy_intervals(section))["count"], 0, "control: none today")
	_insert_heavy_wave(section, 40.0)
	assert_gt(int(_peak(_heavy_intervals(section))["count"]), int(_LEGACY_PEAK_HEAVIES.get(&"planet_approach", 0)),
		"a heavy where no gunship flew must be rejected")


# ── Spill-over ───────────────────────────────────────────────────────────────────────────────────────────────────────

## Seconds from the start of `sections[index]` to the last effective trigger of the next ENEMIES_CLEARED section (`INF` if none follows):
## `test_level1_specialist_spawns.gd`'s predicate.
func _next_cleared_deadline(sections: Array[LevelSection], index: int) -> float:
	var t := 0.0
	for i in range(index, sections.size()):
		var s := sections[i]
		if i > index and s.end_condition == LevelSection.EndCondition.ENEMIES_CLEARED:
			var last := -INF
			for w: WaveResource in s.waves:
				last = maxf(last, w.trigger_time)
			return t + maxf(last, 0.0)
		t += s.duration
	return INF


## Every DURATION section's heavy whose end (spawn + engage + max(window + exit, rocket life): the rockets launch inside the budget) is not
## before its own section's end and the next ENEMIES_CLEARED section's last trigger.
func _spills(sections: Array[LevelSection], engage: float) -> Array[String]:
	var out: Array[String] = []
	var tail := engage + maxf(_attack_window() + float(_exit["seconds"]), _rocket_max_life())
	for i in sections.size():
		var section := sections[i]
		if section.end_condition != LevelSection.EndCondition.DURATION:
			continue
		var deadline := minf(section.duration, _next_cleared_deadline(sections, i))
		for line in _heavy_lines([section] as Array[LevelSection]):
			var end: float = float(line["effective"]) + float(line["delay"]) + tail
			gut.p("%s heavy at %.1f s gone by %.2f s (limit %.2f s)" % [section.section_name, line["trigger"], end, deadline])
			if end >= deadline:
				out.append("%s heavy at %.1f s gone %.2f s >= %.2f s" % [section.section_name, line["trigger"], end, deadline])
	return out


func test_no_duration_section_heavy_outlives_its_section_or_the_next_clearing() -> void:
	var sections := _build_sections()
	var checked := 0
	for s in sections:
		if s.end_condition == LevelSection.EndCondition.DURATION:
			checked += _heavy_lines([s] as Array[LevelSection]).size()
	assert_eq(checked, 1, "sanity: one heavy sits in a DURATION section (deep_space)")
	assert_eq(_spills(sections, SHIPPED.engage_seconds), [] as Array[String])


## Boundary: with a 20 s budget the deep_space heavy is still alive when deep_space ends.
func test_a_20_s_budget_makes_the_deep_space_heavy_spill_over() -> void:
	var spills := _spills(_build_sections(), 20.0)
	assert_eq(spills.size(), 1, "the deep_space heavy is flagged")
	if spills.size() == 1:
		assert_true(spills[0].begins_with("deep_space"))


# ── Which heavies meet lasers ────────────────────────────────────────────────────────────────────────────────────────

## Each heavy alive while a laser of its section may be lit: the wall (deep_space, lit from 0.0 s for its rays' warning + charge-up + lethal
## span + dissolve) and every row of `laser_column_schedule()` (`lit_seconds()`).
func _laser_meetings(sections: Array[LevelSection]) -> Array[String]:
	var schedule: Dictionary = DIRECTOR_SCRIPT.laser_column_schedule()
	var timing: Dictionary = REPLAY.ray_timing()
	var wall := (REPLAY.wall_placement()["scene"] as PackedScene).instantiate()
	var wall_ray := wall.get_child(0) as LaserRay
	var wall_end: float = wall_ray.warn_duration + float(timing["increase"]) + wall_ray.active_duration + float(timing["dissolve"])
	wall.free()
	var out: Array[String] = []
	for section in sections:
		var windows: Array = []
		for row: Dictionary in schedule.get(section.section_name, []):
			windows.append([float(row["time"]), float(row["time"]) + REPLAY.lit_seconds()])
		if section == sections[0]:
			windows.append([0.0, wall_end])
		for line in _heavy_lines([section] as Array[LevelSection]):
			var start: float = float(line["effective"]) + float(line["delay"])
			for w: Array in windows:
				if start < float(w[1]) and start + _heavy_life() > float(w[0]):
					out.append("%s %.1f s" % [section.section_name, start])
					break
	return out


func test_only_the_deep_space_heavy_meets_a_lit_laser() -> void:
	assert_almost_eq(REPLAY.lit_seconds(), 8.4, 0.001, "sanity: 3.0 warning + 0.56 charge-up + 4.0 lethal + 0.84 dissolve")
	assert_eq(_laser_meetings(_build_sections()), ["deep_space 3.5 s"] as Array[String],
		"every Cloud Descent column set is dark before its first heavy, so only the deep_space heavy is replayed lit")


## Boundary: a Cloud Descent heavy moved to 34.0 s (its last column set) is flagged.
func test_a_heavy_at_cloud_descents_34_s_set_meets_a_laser() -> void:
	var sections := _build_sections()
	var cloud := _section(sections, &"cloud_descent")
	_insert_heavy_wave(cloud, 34.0)
	assert_true(_laser_meetings(sections).has("cloud_descent 34.0 s"))


# ── The warm-start rule (data) ───────────────────────────────────────────────────────────────────────────────────────

func test_the_warm_start_rule() -> void:
	var t: Dictionary = REPLAY.ray_timing()
	assert_almost_eq(float(t["init"]), 0.2, 0.0001, "sanity: laser_init 1 x 1.0 / 5")
	assert_almost_eq(float(t["increase"]), 0.56, 0.0001, "sanity: laser_increase 7 x 0.4 / 5")
	assert_almost_eq(float(t["dissolve"]), 0.84, 0.0001, "sanity: laser_dissolve 7 x 0.6 / 5")
	# Still warning: exact, only the warning is shorter.
	assert_eq(REPLAY.warm_start(2.5, 3.0, 4.0), {"warn": 0.5, "active": 4.0})
	assert_eq(REPLAY.warm_start(0.0, 3.0, 4.0), {"warn": 3.0, "active": 4.0}, "at the row's own start nothing changes")
	# Equality takes the middle branch: rest = 3.0 + 0.56 + 4.0 - 3.0 - 0.76 = 3.8.
	var at_warn: Dictionary = REPLAY.warm_start(3.0, 3.0, 4.0)
	assert_almost_eq(float(at_warn["warn"]), 0.0, 0.0001)
	assert_almost_eq(float(at_warn["active"]), 3.8, 0.0001)
	# The carried-over row of the real-ray test: 7.56 - 5.0 - 0.76 = 1.8.
	assert_almost_eq(float(REPLAY.warm_start(5.0, 3.0, 4.0)["active"]), 1.8, 0.0001)
	# rest < MIN_ACTIVE: not lit (7.56 - 6.6 - 0.76 = 0.2).
	assert_eq(REPLAY.warm_start(6.6, 3.0, 4.0), {})
	# Inside the dissolve (the 6.0 s row seen from 13.8 s): not lit.
	assert_eq(REPLAY.warm_start(13.8 - 6.0, 3.0, 4.0), {})
	# The wall at 7.0 / 11.0 s: not lit.
	assert_eq(REPLAY.warm_start(7.0, 3.0, 4.0), {})
	assert_eq(REPLAY.warm_start(11.0, 3.0, 4.0), {})
	var bad: Array[String] = []
	var elapsed := 0.0
	while elapsed <= REPLAY.lit_seconds():
		var r: Dictionary = REPLAY.warm_start(elapsed, 3.0, 4.0)
		if not r.is_empty() and (float(r["active"]) < REPLAY.MIN_ACTIVE or float(r["warn"]) < 0.0):
			bad.append("%.2f -> %s" % [elapsed, r])
		elapsed += 0.01
	assert_eq(bad, [] as Array[String], "no relit ray ever has active < MIN_ACTIVE or a negative warning")


# ── The Carrier (Phase 10 t12) ───────────────────────────────────────────────────────────────────────────────────────
# Epic plan §2.13, task plan docs/plans/cmwafsrbl00b3qs2y1xuez7c5/3-plan.md §3. One Carrier crosses planet_approach in its 65.0 s wave at
# `.at(55, -260)` (option A: world x 750). Its numbers come from `level1_carrier_timeline.gd`: a fixed worst life (the highest view, shake
# included, at the constant crossing speed) and a swept x of world x ± (sway leash + module x extent). A laser column kills any part it touches
# (9999 on layer 512), so every lit window it shares a moment with must keep its column a beam's width clear of that sweep.

## The carrier line of level 1: section, effective trigger, offset, delay.
const EXPECTED_PH10_CARRIER: Array[Dictionary] = [
	{"section": &"planet_approach", "trigger": 65.0, "offset": Vector2(55.0, -260.0), "delay": 0.0},
]

## `EXPECTED_PH10_CARRIER`'s shape of `CarrierTimeline.lines()` over `sections` (for mutated sections).
func _carrier_pin_rows(sections: Array[LevelSection]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for section in sections:
		for line in CarrierTimeline.lines(section):
			out.append({"section": section.section_name, "trigger": line["trigger"], "offset": line["offset"], "delay": line["delay"]})
	return out


## Every Carrier entry of `sections` (rail / exit / formation checks and the boundaries' edits).
func _carrier_entries(sections: Array[LevelSection]) -> Array[SpawnEntryResource]:
	var out: Array[SpawnEntryResource] = []
	for section in sections:
		for wave: WaveResource in section.waves:
			for entry: SpawnEntryResource in wave.entries:
				if entry.ship_scene != null and entry.ship_scene.resource_path == CarrierTimeline.CARRIER:
					out.append(entry)
	return out


## Moves `section`'s Carrier entry into its wave triggering at `trigger` (which must exist), optionally with a new offset.
func _move_carrier(section: LevelSection, trigger: float, offset: Variant = null) -> void:
	var moved: SpawnEntryResource = null
	for wave: WaveResource in section.waves:
		var kept: Array[SpawnEntryResource] = []
		for entry: SpawnEntryResource in wave.entries:
			if entry.ship_scene != null and entry.ship_scene.resource_path == CarrierTimeline.CARRIER:
				moved = entry
			else:
				kept.append(entry)
		wave.entries = kept
	assert_not_null(moved, "sanity: the section holds a Carrier")
	if moved == null:
		return
	var copy := moved.duplicate() as SpawnEntryResource
	if offset != null:
		copy.base_offset = offset
	for wave: WaveResource in section.waves:
		if is_equal_approx(wave.trigger_time, trigger):
			var entries: Array[SpawnEntryResource] = []
			entries.assign(wave.entries)
			entries.append(copy)
			wave.entries = entries
			return
	fail_test("sanity: no wave triggers at %.1f s" % trigger)


## `{ "x": [world x of each wall ray], "from", "to" }`: the level-start `LaserWallWave`, lit from 0.0 s for its rays' warning + charge-up +
## lethal span + dissolve (the first section only).
func _wall_window() -> Dictionary:
	var place: Dictionary = REPLAY.wall_placement()
	var wall := (place["scene"] as PackedScene).instantiate()
	var timing: Dictionary = REPLAY.ray_timing()
	var xs: Array = []
	var end := 0.0
	for child in wall.get_children():
		var ray := child as LaserRay
		if ray == null:
			continue
		xs.append((place["position"] as Vector2).x + ray.position.x)
		end = maxf(end, ray.warn_duration + float(timing["increase"]) + ray.active_duration + float(timing["dissolve"]))
	wall.free()
	return {"x": xs, "from": 0.0, "to": end}


## For each Carrier line of `sections`: every lit window of its section (each `laser_column_schedule()` row's `[t, t + lit_seconds()]`, plus the
## wall for the first section) that overlaps its worst life, and every column of such a window closer than the parts' sweep plus a beam's
## width: half the beam reaches toward the sweep, and a second half-beam is the margin (task plan §1). Not `test_level1_specialist_spawns.gd`'s
## `_column_conflicts()`: that one checks a static x against every row starting before a life ends; a carrier sweeps, and a row lit and dark
## before it spawns is no conflict. Returns `{ "checked": lines, "overlapping": ["<section> <row time>"], "conflicts": [...], "rows": [...] }`.
func _carrier_column_conflicts(sections: Array[LevelSection]) -> Dictionary:
	var schedule: Dictionary = DIRECTOR_SCRIPT.laser_column_schedule()
	var reach := CarrierTimeline.swept_half_width() + LaserRay._BEAM_WIDTH
	var out := {"checked": 0, "overlapping": [] as Array[String], "conflicts": [] as Array[String], "rows": [] as Array[String]}
	for i in sections.size():
		var section := sections[i]
		var windows: Array[Dictionary] = []
		for row: Dictionary in schedule.get(section.section_name, []):
			windows.append({"label": "%s %.1f" % [section.section_name, row["time"]], "from": float(row["time"]),
				"to": float(row["time"]) + REPLAY.lit_seconds(), "x": row["columns"]})
		if i == 0:
			var wall := _wall_window()
			wall["label"] = "%s wall" % section.section_name
			windows.append(wall)
		for line in CarrierTimeline.lines(section):
			out["checked"] = int(out["checked"]) + 1
			var start: float = line["spawn"]
			var end := start + CarrierTimeline.worst_life((line["offset"] as Vector2).y)
			var x := CarrierTimeline.world_x((line["offset"] as Vector2).x)
			for w in windows:
				var lit := start < float(w["to"]) and end > float(w["from"])
				(out["rows"] as Array[String]).append("%s lit %.2f-%.2f vs carrier %.2f-%.2f: %s" % [w["label"], w["from"], w["to"], start, end,
					"overlaps" if lit else "apart"])
				if not lit:
					continue
				(out["overlapping"] as Array[String]).append(w["label"])
				for col in w["x"]:
					var gap := absf(x - float(col))
					if gap < reach:
						(out["conflicts"] as Array[String]).append("%s: column x %.0f is %.0f px from the carrier's x %.0f (< %.0f)" % [
							w["label"], float(col), gap, x, reach])
	return out


func test_the_carrier_line_is_pinned() -> void:
	var placed: Array[Dictionary] = REPLAY.placed(CarrierTimeline.CARRIER)
	var rows: Array[Dictionary] = []
	for p in placed:
		rows.append({"section": p["section"], "trigger": p["trigger"], "offset": p["offset"], "delay": p["delay"]})
	assert_eq(rows, EXPECTED_PH10_CARRIER, "the Carrier line's section, trigger, offset or delay changed")
	var sections := _build_sections()
	assert_eq(_carrier_pin_rows(sections), EXPECTED_PH10_CARRIER, "the timeline helper reads the same line")
	for entry in _carrier_entries(sections):
		assert_null(entry.movement, "the carrier rides no rail (a rail suspends its brain)")
		assert_null(entry.formation, "the carrier is a single ship")
		assert_eq(entry.exit_mode, EnemyPathMover.ExitMode.FREE_ON_SCREEN_EXIT)
	assert_almost_eq(CarrierTimeline.world_x(55.0), 750.0, 0.001, "sanity: .at(55, ...) is world x 750")


## Boundary: a moved offset fails the pin.
func test_a_moved_carrier_line_fails_the_pin() -> void:
	var sections := _build_sections()
	var entries := _carrier_entries(sections)
	assert_eq(entries.size(), 1, "sanity: one carrier line")
	if entries.size() != 1:
		return
	entries[0].base_offset = Vector2(-145.0, -260.0)
	assert_ne(_carrier_pin_rows(sections), EXPECTED_PH10_CARRIER, "a carrier at option B's offset must not match the pin")


func test_the_carrier_clears_every_lit_column() -> void:
	var r := _carrier_column_conflicts(_build_sections())
	for line in r["rows"]:
		gut.p(line)
	var placed: Array[Dictionary] = REPLAY.placed(CarrierTimeline.CARRIER)
	assert_eq(placed.size(), 1, "sanity: one carrier placed")
	if placed.size() != 1:
		return
	var life := CarrierTimeline.worst_life((EXPECTED_PH10_CARRIER[0]["offset"] as Vector2).y)
	gut.p("carrier: spawn %.2f s, worst life %.2f s (gone by %.2f s), x %.0f, parts sweep %.0f-%.0f, a column needs %.0f px from x" % [
		placed[0]["rel"], life, float(placed[0]["rel"]) + life, CarrierTimeline.world_x(55.0),
		CarrierTimeline.world_x(55.0) - CarrierTimeline.swept_half_width(), CarrierTimeline.world_x(55.0) + CarrierTimeline.swept_half_width(),
		CarrierTimeline.swept_half_width() + LaserRay._BEAM_WIDTH])
	assert_eq(int(r["checked"]), 1, "the one carrier line was checked")
	assert_eq(r["conflicts"], [] as Array[String], "no lit column comes within the carrier's sweep plus a beam's width")
	assert_eq(r["overlapping"], ["planet_approach 78.0"] as Array[String],
		"only the 78.0 s set is lit while it lives (the 55.0 s set is dark before it spawns, the 98.0 s set lit after it is gone)")


## Boundary: the same line in the 58.0 s wave lives while the 55.0 s set is lit, and that set's x 700 column is inside the sweep.
func test_a_carrier_at_the_58_s_wave_is_flagged() -> void:
	var sections := _build_sections()
	_move_carrier(_section(sections, &"planet_approach"), 58.0)
	var r := _carrier_column_conflicts(sections)
	gut.p("carrier at 58.0 s: %s" % [r["conflicts"]])
	assert_true((r["conflicts"] as Array).any(func(c: String) -> bool: return c.begins_with("planet_approach 55.0: column x 700")),
		"the 55.0 s set's x 700 column is flagged")


## Boundary: option A at `.at(-45, -260)`, world x 550, sits on the 78.0 s set's x 550 column.
func test_a_carrier_at_world_x_550_is_flagged() -> void:
	assert_almost_eq(CarrierTimeline.world_x(-45.0), 550.0, 0.001, "sanity")
	var sections := _build_sections()
	_move_carrier(_section(sections, &"planet_approach"), 65.0, Vector2(-45.0, -260.0))
	var r := _carrier_column_conflicts(sections)
	gut.p("carrier at world x 550: %s" % [r["conflicts"]])
	assert_true((r["conflicts"] as Array).any(func(c: String) -> bool: return c.begins_with("planet_approach 78.0: column x 550")),
		"the 78.0 s set's x 550 column is flagged")


## Every DURATION section's carrier: `{ "carrier": spawn + worst life + its longest rocket (they persist), "children": the last drone interval's
## end }`, each against `min(section end, the next ENEMIES_CLEARED section's last trigger)`. Returns the over-deadline lines.
func _carrier_spills(sections: Array[LevelSection]) -> Array[String]:
	var lifetimes := DroneConcurrency.swarm_lifetimes(CarrierTimeline.world_rect(), SWARM_CONFIG, RAZOR_CONFIG)
	var out: Array[String] = []
	for i in sections.size():
		var section := sections[i]
		if section.end_condition != LevelSection.EndCondition.DURATION:
			continue
		var deadline := minf(section.duration, _next_cleared_deadline(sections, i))
		var children := -INF
		for iv in CarrierTimeline.drone_intervals(section, lifetimes):
			children = maxf(children, float(iv["end"]))
		for line in CarrierTimeline.lines(section):
			var end: float = float(line["spawn"]) + CarrierTimeline.worst_life((line["offset"] as Vector2).y) + CarrierTimeline.rocket_max_life()
			gut.p("%s carrier at %.1f s: hull and rockets gone by %.2f s, its drones by %.2f s (limit %.2f s)" % [section.section_name,
				line["spawn"], end, children, deadline])
			if end >= deadline:
				out.append("%s carrier at %.1f s: rockets until %.2f s >= %.2f s" % [section.section_name, line["spawn"], end, deadline])
			if children >= deadline:
				out.append("%s carrier at %.1f s: drones until %.2f s >= %.2f s" % [section.section_name, line["spawn"], children, deadline])
	return out


func test_the_carrier_and_its_children_are_gone_before_the_section_ends() -> void:
	var sections := _build_sections()
	assert_eq(_carrier_entries(sections).size(), 1, "sanity: one carrier line")
	assert_eq(_carrier_spills(sections), [] as Array[String])


## Boundary: the same carrier in the 95.0 s wave is still crossing when planet_approach ends.
func test_a_carrier_at_95_s_spills_over() -> void:
	var sections := _build_sections()
	_move_carrier(_section(sections, &"planet_approach"), 95.0)
	var spills := _carrier_spills(sections)
	assert_gt(spills.size(), 0, "the 95.0 s carrier is flagged")
	if spills.size() > 0:
		assert_true(spills[0].begins_with("planet_approach carrier at 95.0"))




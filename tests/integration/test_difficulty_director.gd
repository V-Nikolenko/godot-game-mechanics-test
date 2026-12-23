extends GutTest
## Difficulty on the Open Space director and the squad channel (Phase 16 t9; epic plan docs/plans/cmug256v6005tm52wh0nd6wxl/3-plan.md
## §2.11 / §4.9).
##
## NOT characterization: it pins new code. `EncounterDirector` scales its one threat budget and the reinforcement allowance, the dynamic
## interval (after the draw, same draw count) and the first dynamic time, and hands each new encounter's channel its `react_cooldown` /
## `claim_slots`. Expected numbers are written out by hand, never read from `EnemyDifficulty`. The level comes from the director's
## `difficulty_override` (or `set_override()`); the suite runs at Normal and `after_each` restores it. Normal behaviour is the unedited
## `test_encounter_dynamic.gd`, `test_encounter_reinforcement.gd` and `test_emergent_strike_group.gd`.

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const SUPPORT: PackedScene = preload("res://assault/scenes/enemies/support_ship/support_ship.tscn")
const FIGHTER: PackedScene = preload("res://assault/scenes/enemies/fighter/fighter.tscn")
const BOMBER: PackedScene = preload("res://assault/scenes/enemies/bomber/bomber.tscn")

const DT := 1.0 / 60.0
const SEED := 7
const PLAYER_POS := Vector2(3000.0, 0.0)
const PLAYER_VEL := Vector2(300.0, 0.0)
const NONE := -1
const EASY := EnemyDifficulty.Level.EASY
const NORMAL := EnemyDifficulty.Level.NORMAL
const HARD := EnemyDifficulty.Level.HARD
const VERY_HARD := EnemyDifficulty.Level.VERY_HARD
const ALL_LEVELS: Array[int] = [EASY, NORMAL, HARD, VERY_HARD]
const SPAWNED := EncounterDirector.SpawnResult.SPAWNED
const THREAT := EncounterDirector.SpawnResult.THREAT

var _roots: Array[Node] = []
var _defs: Dictionary = {}


## A member with no brain: engaged while within 1500 px of the player, carrying a threat.
class Stub extends Node2D:
	var counts_toward_wave_clear := true
	var config := ShipConfig.new()

	func _init(threat: int = 0) -> void:
		config.threat_cost = threat


func before_all() -> void:
	for d: EncounterDefinition in EncounterCatalog.hub_dynamic():
		_defs[d.id] = d


func after_each() -> void:
	EnemyDifficulty.set_override(NORMAL)
	_free_worlds()


# ── Helpers ──────────────────────────────────────────────────────────────────────────────────────

func _free_worlds() -> void:
	for r: Node in _roots:
		if is_instance_valid(r):
			if r.get_parent() != null:
				r.get_parent().remove_child(r)
			r.free()
	_roots.clear()


## A hand-ticked director at [param level] (NONE = no director override) in an Open Space world.
func _world(level: int, dynamic: bool = false, comms_enabled: bool = true) -> Dictionary:
	var h: RefCounted = HARNESS.open_space()
	add_child(h.root)
	_roots.append(h.root)
	h.player.global_position = PLAYER_POS
	h.player.velocity = PLAYER_VEL
	var container := Node2D.new()
	container.name = "EnemyContainer"
	h.root.add_child(container)
	var director := EncounterDirector.new()
	director.manual_tick = true
	director.dynamic_enabled = dynamic
	director.encounter_seed = SEED
	director.comms_enabled = comms_enabled
	director.difficulty_override = level
	h.root.add_child(director)
	director.setup(container, h.root)
	return {"h": h, "container": container, "director": director}


## An encounter with no entries round [param def]'s anchor, holding one engaged stub of [param threat].
func _engaged_stub(w: Dictionary, def: EncounterDefinition, threat: int) -> Array:
	var enc: Encounter = w.director.spawn_at(def, PLAYER_POS + Vector2(0.0, -1400.0))
	var stub := Stub.new(threat)
	stub.position = PLAYER_POS
	w.h.root.add_child(stub)
	enc.add_member(stub, EncounterTether.new(), false)
	w.director.tick(DT)
	return [enc, stub]


# ── Budgets ──────────────────────────────────────────────────────────────────────────────────────

func test_the_budget_and_the_reinforcement_allowance_scale_with_the_difficulty() -> void:
	for row: Array in [[EASY, 20, 11], [NORMAL, 30, 16], [HARD, 38, 20], [VERY_HARD, 45, 24]]:
		var w := _world(row[0])
		assert_eq(w.director.difficulty(), row[0])
		assert_eq(w.director.effective_budget(), row[1], "budget at %d" % row[0])
		assert_eq(w.director.effective_reinforcement_allowance(), row[2], "allowance at %d" % row[0])
		assert_eq(w.director.difficulty_budget, 30, "the export is the Normal value at every difficulty")
		assert_eq(w.director.reinforcement_allowance, 16)
		_free_worlds()


func test_without_an_override_the_director_reads_the_current_difficulty_at_each_use() -> void:
	var w := _world(NONE)
	assert_eq(w.director.difficulty(), NORMAL, "the suite's level")
	assert_eq(w.director.effective_budget(), 30)
	EnemyDifficulty.set_override(HARD)  # a Settings change after setup()
	assert_eq(w.director.difficulty(), HARD)
	assert_eq(w.director.effective_budget(), 38)
	w.director.difficulty_override = EASY
	assert_eq(w.director.effective_budget(), 20, "the director's own override wins")


func test_a_threat_25_encounter_is_refused_at_easy_and_spawned_at_hard() -> void:
	assert_eq(_defs[&"convoy"].threat(), 25, "precondition")
	var easy := _world(EASY)
	assert_eq(easy.director.try_spawn(_defs[&"convoy"]), THREAT)
	assert_eq(easy.director.encounters().size(), 0)
	assert_eq(easy.container.get_child_count(), 0)
	# The boundary: a threat of exactly the Easy budget is allowed.
	assert_eq(_defs[&"carrier_sniper"].threat(), 20, "precondition")
	assert_eq(easy.director.try_spawn(_defs[&"carrier_sniper"]), SPAWNED, "20 of 20")
	_free_worlds()
	var hard := _world(HARD)
	assert_eq(hard.director.try_spawn(_defs[&"convoy"]), SPAWNED)


func test_a_reinforcement_is_refused_past_the_scaled_budget_plus_allowance() -> void:
	# The Carrier is 16. Easy: 20 + 11 = 31, so 15 already engaged fits and 16 does not. Hard: 38 + 20 = 58, so 42 and 43.
	var def := EncounterDefinition.new()
	def.id = &"reinforced_stub"
	def.kind = EncounterDefinition.Kind.DYNAMIC
	def.leash_radius = 3000.0
	def.reinforcement = EncounterCatalog.carrier_reinforcement()
	assert_eq(def.reinforcement.threat(), 16, "precondition")
	for row: Array in [[EASY, 15], [HARD, 42]]:
		var w := _world(row[0])
		var pair := _engaged_stub(w, def, row[1] + 1)
		assert_eq(w.director.engaged_threat(), row[1] + 1, "precondition: the stub is engaged")
		assert_eq(w.director.request_reinforcement(pair[0]), THREAT, "one over at %d" % row[0])
		(pair[1] as Stub).config.threat_cost = row[1]
		assert_eq(w.director.request_reinforcement(pair[0]), SPAWNED, "equality at %d" % row[0])
		_free_worlds()


# ── Pacing ───────────────────────────────────────────────────────────────────────────────────────

func test_the_first_dynamic_encounter_waits_by_difficulty() -> void:
	for row: Array in [[EASY, 60.0], [NORMAL, 45.0], [HARD, 40.0], [VERY_HARD, 35.0]]:
		var w := _world(row[0], true)
		assert_eq(w.director.seconds_until_dynamic(), row[1], "at %d" % row[0])
		_free_worlds()
		EnemyDifficulty.set_override(row[0])  # the game's setting, no director override
		var saved := _world(NONE, true)
		assert_eq(saved.director.seconds_until_dynamic(), row[1], "from the setting at %d" % row[0])
		_free_worlds()
		EnemyDifficulty.set_override(NORMAL)
	var easy := _world(EASY, true)
	var scouts: Array[EncounterDefinition] = [_defs[&"scout"]]
	easy.director.dynamic_defs = scouts
	easy.director.tick(59.9)
	assert_eq(easy.director.encounters().size(), 0, "not before 60 s on Easy")
	easy.director.tick(0.2)
	assert_eq(easy.director.encounters().size(), 1)


func test_the_dynamic_interval_is_the_normal_draw_scaled_with_the_same_draw_count() -> void:
	var intervals: Dictionary = {}
	var states: Dictionary = {}
	for level: int in ALL_LEVELS:
		var w := _world(level, true)
		var scouts: Array[EncounterDefinition] = [_defs[&"scout"]]
		w.director.dynamic_defs = scouts
		w.director.tick(61.0)  # past every first time, short of the salvage clock
		assert_eq(w.director.encounters().size(), 1, "one spawn at %d" % level)
		intervals[level] = w.director.seconds_until_dynamic()
		states[level] = w.director._rng.state
		_free_worlds()
	assert_between(intervals[NORMAL], 90.0, 150.0, "Normal is the draw itself")
	assert_almost_eq(intervals[EASY], intervals[NORMAL] * 1.3, 0.001)
	assert_almost_eq(intervals[HARD], intervals[NORMAL] * 0.85, 0.001)
	assert_almost_eq(intervals[VERY_HARD], intervals[NORMAL] * 0.75, 0.001)
	for level: int in ALL_LEVELS:
		assert_eq(states[level], states[NORMAL], "no extra draw at %d" % level)


# ── The squad channel ────────────────────────────────────────────────────────────────────────────

func test_a_new_encounters_channel_carries_its_difficulty() -> void:
	for row: Array in [[EASY, 4.5, 1], [NORMAL, 3.0, 2], [HARD, 2.4, 2], [VERY_HARD, 2.4, 2]]:
		var w := _world(row[0])
		var dynamic: Encounter = w.director.spawn_at(_defs[&"scout"], PLAYER_POS + Vector2(1400.0, 0.0))
		var ambient_def := EncounterDefinition.new()
		ambient_def.id = &"ambient_stub"
		ambient_def.kind = EncounterDefinition.Kind.AMBIENT
		ambient_def.anchor = Vector2(-4000.0, 3000.0)
		var defs: Array[EncounterDefinition] = [ambient_def]
		w.director.spawn_ambient(defs, 1)
		var ambient: Encounter = w.director.encounters()[1]
		for enc: Encounter in [dynamic, ambient]:
			assert_almost_eq(enc.comms.react_cooldown, row[1], 0.0001, "cooldown at %d" % row[0])
			assert_eq(enc.comms.claim_slots, row[2], "claim slots at %d" % row[0])
		_free_worlds()


func test_a_difficulty_change_reaches_the_next_encounter_only() -> void:
	var w := _world(NONE)
	var before: Encounter = w.director.spawn_at(_defs[&"scout"], PLAYER_POS + Vector2(1400.0, 0.0))
	EnemyDifficulty.set_override(EASY)
	var after: Encounter = w.director.spawn_at(_defs[&"scout"], PLAYER_POS + Vector2(-1400.0, 0.0))
	assert_eq(before.comms.claim_slots, 2, "a live encounter keeps its channel")
	assert_eq(after.comms.claim_slots, 1)
	assert_almost_eq(after.comms.react_cooldown, 4.5, 0.0001)


func test_no_channel_is_made_at_any_difficulty_when_comms_are_off() -> void:
	var w := _world(EASY, false, false)
	var enc: Encounter = w.director.spawn_at(_defs[&"scout"], PLAYER_POS + Vector2(1400.0, 0.0))
	assert_null(enc.comms)


## The Support Ship reads the channel's `react_cooldown` between damage switches: 4.0 s after the last one, the default 3.0 s lets it
## switch and Easy's 4.5 s does not.
func test_the_support_ships_damage_switch_waits_the_channels_cooldown() -> void:
	for row: Array in [[3.0, true], [4.5, false]]:
		var h: RefCounted = HARNESS.open_space()
		add_child(h.root)
		_roots.append(h.root)
		h.player.global_position = Vector2.ZERO
		var fighter := _still(h, FIGHTER, Vector2(0.0, 300.0))
		var bomber := _still(h, BOMBER, Vector2(800.0, 0.0))
		var ship := SUPPORT.instantiate() as SupportShip
		var brain := ship.get_node("Brain") as SupportShipBrain
		brain.start_engaged = true
		ship.global_position = Vector2(400.0, 150.0)
		h.root.add_child(ship)
		ship.set_physics_process(false)
		brain.rng.seed = SEED
		var channel := SquadComms.new()
		channel.react_cooldown = row[0]
		brain.comms = channel
		for _i in 20:
			ship._physics_process(DT)
			channel.flush(DT)
		assert_eq(brain.ward, bomber, "precondition: the bomber is the first ward")
		brain._damage_switch_at = brain._clock - 4.0
		fighter.health.current_health = roundi(float(fighter.health.max_health) * 0.6)
		channel.post(SquadComms.Type.ALLY_DAMAGED, fighter, &"fighter", fighter.global_position, Vector2.ZERO, 0.6)
		channel.flush(DT)
		ship._physics_process(DT)
		assert_eq(brain.ward == fighter, row[1], "react_cooldown %s" % row[0])
		_free_worlds()


## A real ally that never ticks.
func _still(h: RefCounted, scene: PackedScene, at: Vector2) -> BaseEnemy:
	var e := scene.instantiate() as BaseEnemy
	e.global_position = at
	h.root.add_child(e)
	e.set_physics_process(false)
	e.set_process(false)
	return e

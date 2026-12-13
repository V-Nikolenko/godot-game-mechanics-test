## INTENT tests for `EncounterTether` (`global/enemy_ai/encounter_tether.gd`) and the `EnemyBrain` additions that
## carry it into an `AnchorIdle` (`tether`, `new_anchor_idle()`, `return_home()`) — new code, so these assert the
## contract in docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.3 and §4.2 rows 9–10, not today's behaviour.
## The lifecycle rows themselves live in `test_anchor_idle.gd`.
extends GutTest

const LIFE := AnchorIdle.Lifecycle
const DT := 1.0 / 64.0
const EPS := 0.0001

const ANCHOR := Vector2(1000.0, 0.0)
const PERCEIVE := 450.0
const LOSE := 700.0
const NOTICE_TIME := 1.0
const HOME := 170.0
const SPEED := 150.0
const ACTOR_AT := Vector2(100.0, 200.0)


func _tether() -> EncounterTether:
	var t := EncounterTether.new()
	t.leash_radius = 1800.0
	t.track_grace = 0.0
	t.search_seconds = 5.0
	t.reengage_notice_factor = 0.5
	t.slot_index = 2
	t.slot_count = 4
	t.no_search_center = Vector2(-5000.0, 0.0)
	t.no_search_radius = 1000.0
	return t


## An actor with a real `EnemyMover` and a bare `EnemyBrain`, the brain carrying `tether`. The mover has no limits, so
## one `step()` turns the request into `actor.velocity` unchanged and the request can be read back from it.
func _brain(tether: EncounterTether = null) -> EnemyBrain:
	var actor := CharacterBody2D.new()
	actor.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var mover := EnemyMover.new()
	var brain := EnemyBrain.new()
	brain.tether = tether
	actor.add_child(mover)
	actor.add_child(brain)
	add_child_autofree(actor)
	actor.global_position = ACTOR_AT
	return brain


func _velocity_after_step(brain: EnemyBrain) -> Vector2:
	brain.mover.step(DT)
	return brain.actor.velocity


func _target_at(pos: Vector2) -> TargetInfo:
	var t := TargetInfo.new()
	t.has_target = true
	t.position = pos
	return t


func _fields(idle: AnchorIdle) -> Dictionary:
	var out := {}
	for prop in idle.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			out[prop["name"]] = idle.get(prop["name"])
	return out


# ── EncounterTether ──

func test_a_new_tether_is_all_off() -> void:
	var t := EncounterTether.new()
	assert_eq(t.leash_radius, 0.0)
	assert_eq(t.track_grace, 0.0)
	assert_eq(t.search_seconds, 0.0)
	assert_eq(t.reengage_notice_factor, 1.0)
	assert_false(t.engage_on_spawn)
	assert_eq(t.slot_index, 0)
	assert_eq(t.slot_count, 1)
	assert_eq(t.no_search_center, Vector2.ZERO)
	assert_eq(t.no_search_radius, 0.0)


## An all-default tether is the bespoke scenes' tether (§2.3): applying it changes nothing an untethered idle does.
func test_applying_an_all_default_tether_changes_no_field() -> void:
	var plain := AnchorIdle.new(ANCHOR, PERCEIVE, LOSE, NOTICE_TIME, HOME)
	var tethered := AnchorIdle.new(ANCHOR, PERCEIVE, LOSE, NOTICE_TIME, HOME)
	tethered.apply_tether(EncounterTether.new())
	assert_eq(_fields(tethered), _fields(plain))


func test_apply_tether_copies_the_numbers_and_derives_the_slot_spacing() -> void:
	var idle := AnchorIdle.new(ANCHOR, PERCEIVE, LOSE, NOTICE_TIME, HOME)
	var t := _tether()
	idle.apply_tether(t)
	assert_eq(idle.leash_radius, 1800.0)
	assert_eq(idle.track_grace, 0.0)
	assert_eq(idle.search_seconds, 5.0)
	assert_eq(idle.reengage_notice_factor, 0.5)
	assert_eq(idle.slot_index, 2)
	assert_eq(idle.slot_count, 4)
	assert_eq(idle.no_search_center, Vector2(-5000.0, 0.0))
	assert_eq(idle.no_search_radius, 1000.0)
	assert_almost_eq(idle.slot_spacing, 90.0, EPS, "min(90, 0.6 x 170)")
	var tight := AnchorIdle.new(ANCHOR, PERCEIVE, LOSE, NOTICE_TIME, 100.0)
	tight.apply_tether(t)
	assert_almost_eq(tight.slot_spacing, 60.0, EPS, "min(90, 0.6 x 100)")
	t.leash_radius = 5.0
	assert_eq(idle.leash_radius, 1800.0, "the idle holds copies; the tether is never read again")


func test_a_tethered_idle_does_not_write_back_to_its_tether() -> void:
	var t := _tether()
	var idle := AnchorIdle.new(ANCHOR, PERCEIVE, LOSE, NOTICE_TIME, HOME)
	idle.apply_tether(t)
	idle.hold_home = true
	idle.force_notice()
	idle.force_combat()
	assert_eq(t.leash_radius, 1800.0)
	assert_eq(t.slot_count, 4)


# ── EnemyBrain.new_anchor_idle() ──

func test_new_anchor_idle_without_a_tether_equals_anchor_idle_new_field_for_field() -> void:
	var brain := _brain()
	assert_null(brain.tether)
	var built := brain.new_anchor_idle(ANCHOR, PERCEIVE, LOSE, NOTICE_TIME, HOME)
	var plain := AnchorIdle.new(ANCHOR, PERCEIVE, LOSE, NOTICE_TIME, HOME)
	assert_eq(_fields(built), _fields(plain))
	assert_eq(built.update(DT, ANCHOR, TargetInfo.new()), AnchorIdle.State.IDLE)


func test_new_anchor_idle_with_a_tether_carries_its_numbers() -> void:
	var brain := _brain(_tether())
	var idle := brain.new_anchor_idle(ANCHOR, PERCEIVE, LOSE, NOTICE_TIME, HOME)
	assert_eq(idle.anchor, ANCHOR)
	assert_eq(idle.perceive_radius, PERCEIVE)
	assert_eq(idle.leash_radius, 1800.0)
	assert_eq(idle.search_seconds, 5.0)
	assert_eq(idle.slot_count, 4)
	assert_eq(idle.lifecycle(), LIFE.IDLE, "starts idle: engage_on_spawn is off")
	assert_false(idle.hold_home)


func test_engage_on_spawn_starts_the_idle_inbound() -> void:
	var t := _tether()
	t.engage_on_spawn = true
	var idle := _brain(t).new_anchor_idle(ANCHOR, PERCEIVE, LOSE, NOTICE_TIME, HOME)
	var far := _target_at(ANCHOR + Vector2(1400.0, 0.0))  # beyond lose_radius, so only an inbound member is still fighting
	assert_eq(idle.update(DT, ANCHOR, far), AnchorIdle.State.NOTICING, "IDLE -> NOTICING at once, no perceive_radius needed")
	for _i in int(NOTICE_TIME / DT) + 2:
		idle.update(DT, ANCHOR, far)
	assert_eq(idle.update(DT, ANCHOR, far), AnchorIdle.State.COMBAT, "inbound: not dropped on lose_radius")


# ── EnemyBrain.return_home() ──

func test_return_home_without_a_tether_is_arrive_at_the_fallback() -> void:
	var brain := _brain()
	var fallback := Vector2(-300.0, 50.0)
	var idle := brain.new_anchor_idle(ANCHOR, PERCEIVE, LOSE, NOTICE_TIME, HOME)
	brain.return_home(idle, fallback, SPEED)
	assert_eq(_velocity_after_step(brain), Steering.arrive(ACTOR_AT, Vector2.ZERO, fallback, SPEED, 0.0))


func test_return_home_without_an_idle_is_arrive_at_the_fallback_even_with_a_tether() -> void:
	var brain := _brain(_tether())
	var fallback := Vector2(-300.0, 50.0)
	brain.return_home(null, fallback, SPEED)
	assert_eq(_velocity_after_step(brain), Steering.arrive(ACTOR_AT, Vector2.ZERO, fallback, SPEED, 0.0))


func test_return_home_while_searching_is_arrive_at_the_last_known_position() -> void:
	var brain := _brain(_tether())
	var idle := brain.new_anchor_idle(ANCHOR, PERCEIVE, LOSE, NOTICE_TIME, HOME)
	idle.force_notice()
	idle.update(NOTICE_TIME, ANCHOR, _target_at(ANCHOR))  # COMBAT
	idle.update(DT, ANCHOR, _target_at(ANCHOR + Vector2(0.0, 800.0)))  # beyond lose_radius, grace 0: SEARCHING
	assert_true(idle.is_searching())
	brain.return_home(idle, Vector2(-300.0, 50.0), SPEED)
	assert_eq(_velocity_after_step(brain), Steering.arrive(ACTOR_AT, Vector2.ZERO, ANCHOR + Vector2(0.0, 800.0), SPEED, 0.0))


func test_return_home_with_a_ring_of_four_regroups_to_its_slot() -> void:
	var brain := _brain(_tether())
	var idle := brain.new_anchor_idle(ANCHOR, PERCEIVE, LOSE, NOTICE_TIME, HOME)
	brain.return_home(idle, Vector2(-300.0, 50.0), SPEED)
	var expected := Steering.regroup(ACTOR_AT, Vector2.ZERO, ANCHOR, 2, 4, idle.slot_spacing, SPEED, 0.0)
	assert_eq(_velocity_after_step(brain), expected)
	assert_ne(expected, Steering.arrive(ACTOR_AT, Vector2.ZERO, ANCHOR, SPEED, 0.0), "the slot is not the anchor, so the row can tell them apart")


func test_return_home_with_a_lone_tethered_member_is_arrive_at_the_idle_anchor_not_the_fallback() -> void:
	var t := _tether()
	t.slot_count = 1
	t.slot_index = 0
	var brain := _brain(t)
	var idle := brain.new_anchor_idle(ANCHOR, PERCEIVE, LOSE, NOTICE_TIME, HOME)
	brain.return_home(idle, Vector2(-300.0, 50.0), SPEED)
	assert_eq(_velocity_after_step(brain), Steering.arrive(ACTOR_AT, Vector2.ZERO, ANCHOR, SPEED, 0.0))


func test_return_home_while_regrouping_flies_to_the_regroup_point_slot_not_the_anchor() -> void:
	var brain := _brain(_tether())
	var idle := brain.new_anchor_idle(ANCHOR, PERCEIVE, LOSE, NOTICE_TIME, HOME)
	var point := Vector2(-500.0, 700.0)
	idle.force_notice()
	idle.regroup(point, 2.5)
	assert_true(idle.is_regrouping())
	brain.return_home(idle, Vector2(-300.0, 50.0), SPEED)
	var expected := Steering.regroup(ACTOR_AT, Vector2.ZERO, point, idle.slot_index, idle.slot_count, idle.slot_spacing, SPEED, 0.0)
	assert_eq(_velocity_after_step(brain), expected, "Phase 14 t7: the regroup point, this member's slot about it")
	assert_ne(expected, Steering.regroup(ACTOR_AT, Vector2.ZERO, ANCHOR, idle.slot_index, idle.slot_count, idle.slot_spacing, SPEED, 0.0))

## The base of the two-level difficulty fixture config chain (Phase 16 t3; plan
## docs/plans/cmxzvsae600vppk2xiug053oh/3-plan.md §3). One lever per category plus the floor, ceiling, int and accuracy cases
## `tests/integration/test_difficulty_seam.gd` reads, two absolute values, one untagged field and one distractor constant.
##
## No `class_name`: test-only types stay out of the game's global class list. Under `tests/`, so the production map sweep
## (`test_difficulty_identity.gd`) never reads it; its maps must still be clean (`test_fixture_maps_are_clean`).
extends ShipConfig

const DIFFICULTY_LEVERS := {
	&"notice_seconds": &"decision",
	&"quick_notice": &"decision",
	&"wind_up_seconds": &"telegraph",
	&"short_telegraph": &"telegraph",
	&"tiny_telegraph": &"telegraph",
	&"fire_cooldown": &"cooldown",
	&"floored_cooldown": &"cooldown",
	&"high_floor_cooldown": &"cooldown",
	&"sync_wait": &"coordination",
	&"flank_wait": &"coordination",
	&"lead_time": &"lead",
	&"capped_lead": &"lead",
	&"low_ceiling_lead": &"lead",
	&"aim_accuracy": &"accuracy",
	&"sharp_accuracy": &"accuracy",
	&"aim_error_deg": &"spread",
	&"turn_rate": &"guidance",
	&"volley_count": &"cooldown",
	&"pause_ticks": &"cooldown",
	&"zero_count": &"cooldown",
	&"hold_min": &"decision",
	&"hold_max": &"decision",
}

const DIFFICULTY_VALUES := {
	&"decoy_enabled": [false, false, false, true],
	&"extra_lock": [0.0, 0.0, 0.5, 1.0],
}

## `floored_cooldown` keeps 1.8 (below its shipped 2.0); `high_floor_cooldown`'s 0.8 is above its shipped 0.5, so it only refuses
## to shorten it (effective floor = min(floor, shipped)).
const DIFFICULTY_FLOORS := {
	&"floored_cooldown": 1.8,
	&"high_floor_cooldown": 0.8,
}

## `capped_lead` stops at 1.1; `low_ceiling_lead`'s 1.0 is below its shipped 1.5, so it only refuses to raise it
## (effective ceiling = max(ceiling, shipped)).
const DIFFICULTY_CEILINGS := {
	&"capped_lead": 1.1,
	&"low_ceiling_lead": 1.0,
}

## A distractor: the name is the levers prefix WITHOUT the `_` separator, so `EnemyDifficulty.merged_maps()` must ignore it and
## `untagged_seconds` must never move.
const DIFFICULTY_LEVERSWEEP := {
	&"untagged_seconds": &"cooldown",
}

@export var notice_seconds: float = 1.0
@export var quick_notice: float = 0.12
@export var wind_up_seconds: float = 1.0
@export var short_telegraph: float = 0.3
@export var tiny_telegraph: float = 0.2
@export var fire_cooldown: float = 1.0
@export var floored_cooldown: float = 2.0
@export var high_floor_cooldown: float = 0.5
@export var sync_wait: float = 1.0
@export var flank_wait: float = 1.0
@export var lead_time: float = 0.5
@export var capped_lead: float = 1.0
@export var low_ceiling_lead: float = 1.5
@export var aim_accuracy: float = 0.5
@export var sharp_accuracy: float = 0.95
@export var aim_error_deg: float = 10.0
@export var turn_rate: float = 2.0
@export var volley_count: int = 1
@export var pause_ticks: int = 5
@export var zero_count: int = 0
@export var hold_min: float = 1.0
@export var hold_max: float = 2.0
@export var decoy_enabled: bool = false
@export var extra_lock: float = 0.0
@export var untagged_seconds: float = 1.0

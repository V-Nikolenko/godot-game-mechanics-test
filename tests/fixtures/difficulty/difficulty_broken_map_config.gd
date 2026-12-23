## A config script whose difficulty maps plant exactly one defect per `EnemyDifficulty.map_issues()` check (Phase 16 t3; the
## table in docs/plans/cmxzvsae600vppk2xiug053oh/3-plan.md §3): 17 report lines, and 10 push_errors when applied at a
## non-Normal level (rows 3-10, 13, 14). `clean_period` is the one flawless lever and must still be tuned.
##
## No `class_name` (test-only). Under `tests/`, so the production map sweep never reads it. It compiles and loads cleanly: every
## defect is in data the applier reads, none in GDScript.
extends ShipConfig

const DIFFICULTY_LEVERS := {
	&"clean_period": &"cooldown",
	&"dup_field": &"cooldown",          # 2 (with DIFFICULTY_LEVERS_DUP)
	&"no_such_field": &"cooldown",      # 3 missing field
	&"bool_lever": &"decision",         # 4 not numeric
	&"sneeze_period": &"sneeze",        # 5 unknown category
	&"int_accuracy": &"accuracy",       # 6 accuracy on a non-float
	&"both_field": &"cooldown",         # 11 (with DIFFICULTY_VALUES)
	&"ok_period": &"cooldown",          # 13 (its floor is not a number)
	&"ok_lead": &"lead",                # 14 (its ceiling is not a number)
	&"spread_min": &"cooldown",         # 15 pair categories differ
	&"spread_max": &"decision",
	&"gap_min": &"cooldown",            # 16 pair floors unordered
	&"gap_max": &"cooldown",
	&"lead_min": &"lead",               # 17 pair ceilings unordered
	&"lead_max": &"lead",
}

## 2: `dup_field` tagged a second time in the same script, with the same category (so the merge result does not depend on the
## order of constants inside one script).
const DIFFICULTY_LEVERS_DUP := {
	&"dup_field": &"cooldown",
}

const DIFFICULTY_VALUES := {
	&"no_such_value": [0, 0, 1, 1],          # 7 missing field
	&"short_values": [1, 2, 3],              # 8 not an Array of 4
	&"label": ["a", "b", "c", "d"],          # 9 unsupported type
	&"flag_values": [0, 0, 0, 1],            # 10 entry type
	&"both_field": [1.0, 1.0, 0.5, 0.5],     # 11 in both levers and values
}

const DIFFICULTY_FLOORS := {
	&"untuned": 1.0,       # 12 floor on a non-lever
	&"ok_period": "x",     # 13 bound is not a number
	&"gap_min": 1.5,       # 16 (gap_max has none)
}

const DIFFICULTY_CEILINGS := {
	&"ok_lead": "x",       # 14 bound is not a number
	&"lead_min": 3.0,      # 17 (above lead_max's)
	&"lead_max": 2.0,
}

## 1: a matching constant that is not a Dictionary.
const DIFFICULTY_CEILINGS_BAD := 5

@export var clean_period: float = 1.0
@export var dup_field: float = 1.0
@export var bool_lever: bool = false
@export var sneeze_period: float = 1.0
@export var int_accuracy: int = 1
@export var both_field: float = 1.0
@export var ok_period: float = 1.0
@export var ok_lead: float = 1.0
@export var spread_min: float = 1.0
@export var spread_max: float = 2.0
@export var gap_min: float = 1.0
@export var gap_max: float = 2.0
@export var lead_min: float = 1.0
@export var lead_max: float = 2.0
@export var short_values: int = 1
@export var label: String = "a"
@export var flag_values: bool = false
@export var untuned: float = 1.0

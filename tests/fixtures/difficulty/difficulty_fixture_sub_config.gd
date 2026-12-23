## The leaf of the two-level difficulty fixture config chain (Phase 16 t3). GDScript 4 rejects a subclass constant named like its
## parent's, so this adds the SUFFIXED `DIFFICULTY_LEVERS_SUB`: it re-categorises `flank_wait` (coordination in the base, telegraph
## here; the leaf wins) and tags a field of its own. Both fixture `.tres` files use this script.
##
## No `class_name` (test-only).
extends "res://tests/fixtures/difficulty/difficulty_fixture_config.gd"

const DIFFICULTY_LEVERS_SUB := {
	&"flank_wait": &"telegraph",
	&"sub_hold": &"decision",
}

@export var sub_hold: float = 2.0

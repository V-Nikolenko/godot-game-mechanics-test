## A fixture enemy that counts its constructions (Phase 15 t7): `test_layout_compiler.gd` proves the cue enum of a
## `RouteCueMarker` is built without instantiating the spawn's enemy scene (`inits` unchanged). Its root script extends
## `fixture_enemy.gd`, so `RouteActions.script_for_script()` walks to `fixture_enemy_route_actions.gd`. Scene:
## `fixture_counting_enemy.tscn`. No `class_name`.
extends "res://tests/helpers/fixture_enemy.gd"

static var inits := 0


func _init() -> void:
	inits += 1

## A world marker an encounter may be placed round (`SpawnPlacement.RelativeTo.OBJECTIVE`): the derelict
## site, later a convoy destination. It is in group `encounter_objective` **by the scene file** (never
## here), so the group is readable on an instantiated hub that was never added to a tree. No collision,
## no rng draw, no behaviour.
class_name EncounterObjective
extends Node2D

@export var objective_id: StringName = &""

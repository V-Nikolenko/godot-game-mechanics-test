## BonusDrone — rare, fast, non-shooting medal target.
##
## Awards a large score chunk on kill, with no penalty for missing it
## (counts_toward_wave_clear = false skips the wave-clear tally, counts_as_escape = false skips
## ScoreTracker's escape-combo penalty on its config). Movement is a route flown by a
## `RouteFollower` — no internal physics here.
##
## Visual: `bonus_drone.png`, a gold courier drone drawn at its own size — nothing is tinted or scaled here.
class_name BonusDrone
extends BaseEnemy

@export var config: BonusDroneConfig = load("res://assault/scenes/enemies/bonus_drone/bonus_drone_config.tres")

func _ready() -> void:
	super._ready()
	add_to_group("enemies")

	if config:
		health.max_health = config.max_health
		health.current_health = config.max_health

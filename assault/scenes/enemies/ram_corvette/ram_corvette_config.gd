## RamCorvetteConfig - tuning resource for the Ram Corvette (docs/plans/cmufs7ele0015nm2xvag3vrwc/3-plan.md
## §2.6; tasks t16 (armour) and t17 (the charge)). Extends ShipConfig (max_health, collision_damage, score_value).
##
## Flat by design (test_config_instance_isolation.gd): every field is a plain number, so the shallow
## `ShipConfig.privatise()` copy is complete. The charge fields (LINE_UP / WIND_UP / CHARGE / WIDE_TURN /
## STAGGER) and the exposed ones are read by `RamCorvetteBrain`.
class_name RamCorvetteConfig
extends ShipConfig

## Phase 16 t5 (epic plan cmug256v6005tm52wh0nd6wxl §2.7): what a difficulty tunes. `lead_max` and `windup_track_fraction` stay
## untagged: a longer lead overruns the charge's worst case, a later freeze shrinks the dodge window. The floors keep the post-freeze
## window at 0.25 s and the hard brake inside the line-up (tests/helpers/difficulty_inequalities.gd, `ram_*`).
const DIFFICULTY_LEVERS := {
	&"wind_up_seconds": &"telegraph",
	&"lead_min": &"lead",
	&"windup_track_rate": &"lead",
	&"line_up_cap": &"decision",
	&"stagger_seconds": &"decision",
}
const DIFFICULTY_FLOORS := {
	&"wind_up_seconds": 0.625,
	&"line_up_cap": 0.42,
}

@export_group("Armour")
## HP of each of the three `ArmorPlate`s: one rocket of either kind breaks one, two Sniper Shots (40) do.
@export var plate_health: int = 50
## Contact damage once every plate is gone (`collision_damage`, 50, is the armoured value).
@export var exposed_collision_damage: int = 60
## The ARMOR contact profile's shove (px/s) while armoured; 0 once exposed (the armour is what staggers).
@export var armor_shove_speed: float = 260.0

@export_group("Movement")
## APPROACH / WIDE_TURN cruise speed (px/s) and the mover's caps.
@export var cruise_speed: float = 280.0
@export var acceleration: float = 500.0
@export var max_turn_rate: float = 2.2

@export_group("Engagement")
## Assault: seconds before the Corvette disengages. 4.0 since Ph4 t22 (the second pre-approved lever; was 4.5).
@export var engage_seconds: float = 4.0
## Assault DISENGAGE speed (px/s). 560 since Ph4 t22 (the first pre-approved lever; was 500).
@export var exit_speed: float = 560.0

@export_group("Charge")
## APPROACH hands over to LINE_UP within this of the player (px).
@export var engage_range: float = 420.0
## Assault: APPROACH aims this far beside and above/below the player (px, each axis), so the charge is diagonal.
@export var assault_side_offset: float = 240.0
## LINE_UP lasts at most this long (s); the attack gate also asks for this much budget.
@export var line_up_cap: float = 0.5
## LINE_UP ends early once the nose is within this of the aim (deg) and the speed is down to `crawl_speed`.
@export var line_up_tolerance_deg: float = 8.0
## The aim point's lead, `Steering.clamped_lead_time(d, charge speed, lead_min, lead_max)` (s).
@export var lead_min: float = 0.15
@export var lead_max: float = 0.6
## The mover's braking (px/s²) while it stops to aim (LINE_UP, WIND_UP, STAGGER) - only then.
@export var braking: float = 1600.0
## WIND_UP creeps along the aim at this speed (px/s).
@export var crawl_speed: float = 20.0
@export var wind_up_seconds: float = 0.65
## The aim tracks the player for this share of the wind-up, then freezes.
@export var windup_track_fraction: float = 0.6
## ... turning at most this fast while it tracks (rad/s).
@export var windup_track_rate: float = 0.8
@export var charge_speed: float = 620.0
## The charge runs this far past the aim point (px) ...
@export var overshoot: float = 220.0
## ... but its boost never lasts longer than this (s): it bounds the Assault deferral.
@export var charge_max_time: float = 1.45
## WIDE_TURN's heading turns toward the player at this rate (rad/s) ...
@export var wide_turn_rate: float = 1.4
## ... until it is within this of the player (deg).
@export var wide_turn_exit_angle_deg: float = 30.0
## The plates' glow fades out over this long after a charge (s).
@export var glow_fade_seconds: float = 0.3
## A plate broken in LINE_UP / WIND_UP stops the Corvette for this long (s).
@export var stagger_seconds: float = 0.4

@export_group("Exposed")
## Once every plate is gone (px/s).
@export var exposed_cruise_speed: float = 340.0
@export var exposed_charge_speed: float = 700.0
## Exposed, it strafes out of the player's aim when the player's nose is within this of it (deg) ...
@export var evade_cone_deg: float = 20.0
## ... and it is closer than this (px) ...
@export var evade_range: float = 600.0
## ... at this lateral speed (px/s).
@export var evade_speed: float = 180.0

@export_group("Idle")
## Open Space hub only (epic §2.10; task cmuyk2qqh0099oa2xbltzoust). The Corvette patrols a slow ring round its
## `patrol_anchor` until the player comes within `perceive_radius`, and goes home once the player is further than
## `lose_radius` (px). `lose_radius` sits above the largest actor-player distance its own cycle deliberately opens
## (`engage_range + overshoot + 2 * exposed_cruise_speed / wide_turn_rate + 100`), so the cycle itself never counts
## as losing the player.
@export var perceive_radius: float = 600.0
@export var lose_radius: float = 1300.0
## The beat between perceiving the player and fighting (s).
@export var notice_time: float = 0.35
## The patrol ring's radius round `patrol_anchor` (px) and its angular speed (rad/s).
@export var idle_radius: float = 150.0
@export var idle_speed: float = 0.5
## Idle motion (Phase 14 t12): the `IdleProfile.Kind` flown while patrolling; RING is the brain's own ring line. The shipped .tres sets BURSTS.
@export var idle_profile: int = IdleProfile.Kind.RING
## `IdleProfile.Burst` preset flown when `idle_profile` is BURSTS.
@export var idle_burst_preset: int = IdleProfile.Burst.PERCH

@export_group("Well station")
## Hazard phase 6 (plan cmug23om70001m52wqfwclf3l §2.14): APPROACH claims a gravity well within this of the player (px) ...
@export var well_use_range: float = 600.0
## ... and seeks the station this far behind the player, on the line from the well through the player (px) ...
@export var well_standoff: float = 300.0
## ... entering LINE_UP only within this of the station (px).
@export var well_station_tolerance: float = 90.0
## A station (corridor-clamped in Assault) whose line to the player is off the well's by more than this is refused (deg).
@export var well_cone_deg: float = 30.0
## The ticket is given up after this long in APPROACH without reaching the station (s).
@export var well_setup_max: float = 4.0

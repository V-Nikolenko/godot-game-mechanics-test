## CarrierConfig - tuning for the Carrier (docs/plans/cmug23oo90029m52wae4clve0/3-plan.md §2.6, §2.16; Phase 10 t6, task plan
## docs/plans/cmwafsrb700afqs2yd3qqvvrb/3-plan.md). Extends ShipConfig (max_health = the armoured hull's bar, which only the core's death empties;
## collision_damage = the ARMOR touch; score_value; the explicit hazard profile 0.5 / 120 / 1.0: a capital ship shrugs off pull and slow).
##
## Flat by design (test_config_instance_isolation.gd): every field is a plain number (or, for the hangar payloads, a scene path `String`), so the shallow `ShipConfig.privatise()` copy is complete.
## Starting values [judgement] (§2.16) unless marked. The parts' HP live in the scene (each `EnemyModule.max_health`); weapons (t7: mount and ring
## tuning lives in their scenes, these are the host's own numbers) and hangars (t8: payload paths, door timings, caps, the launch schedule)
## add their own groups.
class_name CarrierConfig
extends ShipConfig

## Phase 16 (epic plan cmug256v6005tm52wh0nd6wxl §2.10). The dorsal bank's cooldown is written onto its mount after the builder tuned
## it, so the config carries the difficulty. Launch counts and live caps are never tuned.
const DIFFICULTY_LEVERS := {
	&"missile_cooldown": &"cooldown",
	&"pulse_cooldown": &"cooldown",
	&"launch_period": &"cooldown",
	&"first_launch_delay": &"cooldown",
	&"door_open_seconds": &"telegraph",
	&"side_beam_period": &"cooldown",
	&"ram_cooldown": &"cooldown",
	&"ram_wind_up_seconds": &"telegraph",
	&"side_beam_telegraph": &"telegraph",
	&"ram_lead_min": &"lead",
	&"ram_lead_max": &"lead",
	# The category's factors run the other way from a warning's, which is right here: a longer recovery on Easy is a bigger opening.
	&"ram_recover_seconds": &"telegraph",
}
## Rules in tests/helpers/difficulty_inequalities.gd: `side_beam_period` must outlast the beam it restarts (`carrier_side_beam_fits_period`), the beam's warning must
## leave time to step off its line (`carrier_side_beam_leave`), the frozen ram lane must leave time to step out of it (`carrier_ram_lane`; `ram_track_fraction` stays
## untagged). Not tuned, on purpose: shields, phase thresholds, the turn cap, the beam's arc and range, the exhaust, live caps.
const DIFFICULTY_FLOORS := {
	&"door_open_seconds": 0.6,
	&"side_beam_period": 4.0,
	&"ram_wind_up_seconds": 1.0,
	&"side_beam_telegraph": 1.0,
}
const DIFFICULTY_VALUES := {
	&"max_concurrent_attacks": [1, 2, 3, 3],
	&"guard_seconds": [3.0, 6.0, 7.0, 8.0],
	&"side_beam_answer": [false, false, false, true],
}

@export_group("Movement")
## Open Space cruise cap (px/s) with both engines.
@export var max_speed: float = 70.0
@export var acceleration: float = 40.0
@export var braking: float = 40.0
## Heading change cap (rad/s) with both engines: a 90 degree turn takes about 4.5 s.
@export var max_turn_rate: float = 0.35

@export_group("Engines")
## Turn-rate factors with one / no engine left (module death changes movement).
@export var one_engine_turn: float = 0.5
@export var no_engine_turn: float = 0.15
## Open Space speed factors with one / no engine left.
@export var one_engine_speed: float = 0.8
@export var no_engine_speed: float = 0.4
## With exactly one engine lost the hull sags toward the dead side at this rate (rad/s) while it holds a heading ...
@export var list_rate: float = 0.06
## ... until it is this far off (degrees), then it turns back (the list's deadband, t6 D3).
@export var list_hold_deg: float = 10.0

@export_group("Screen")
## Open Space: the band it holds the player in (px). It closes only from beyond the band and opens only from inside it.
@export var screen_range_min: float = 600.0
@export var screen_range_max: float = 950.0
## It never strays further than this from `patrol_anchor` (px), in SCREEN and in PANIC alike.
@export var leash_radius: float = 900.0

## In the `screen` phase, with the player inside `screen_range_max`, the Open Space speed is multiplied by this; from beyond the band it closes at full speed.
@export var screen_speed_factor: float = 0.5

@export_group("Phases")
## The phase ladder's thresholds (Phase 18 §2.5), written onto the driver's own copies: `underway` once this many outer parts (engines, guns, hangars) are wrecks ...
@export var underway_count: int = 2
## ... and `core_exposed` (the core becomes vulnerable, PANIC) at this many. Owner choice 1.
@export var core_exposure_count: int = 3
## In `underway` each side battery's own `cooldown_seconds` is multiplied by this (in `core_exposed` by `panic_battery_factor` instead, not on top).
@export var underway_battery_factor: float = 0.85
## `overload` (Phase 18 t10) once the core is at or below this share of its HP.
@export var overload_ratio: float = 0.4

@export_group("Part Shields")
## The bubble on each engine and hangar until `underway` (`ShieldSector` without a generator): points, seconds without a hit before it refills, seconds from empty to
## full, seconds it stays down after a break, and how far it is drawn outside the part (px).
@export var shield_capacity: int = 90
@export var shield_regen_delay: float = 3.0
@export var shield_regen_seconds: float = 2.0
@export var shield_reboot_seconds: float = 5.0
@export var shield_pad: float = 8.0

@export_group("Assault")
## The constant crossing speed, straight down (px/s): engines, panic, hazards and EMP never change it.
@export var assault_cross_speed: float = 90.0
## The mover's cap in Assault (px/s): above the hypotenuse of the crossing and the sway, so it never slows the descent.
@export var assault_max_speed: float = 110.0
## The lateral sway that keeps the player in a live battery's arc (px/s), times 1 / `one_engine_sway` / `no_engine_sway` with 2 / 1 / 0 engines ...
@export var assault_sway_speed: float = 30.0
@export var one_engine_sway: float = 0.5
@export var no_engine_sway: float = 0.1
## ... leashed to this far either side of the spawn x (px): the level-1 column lanes are narrow (§2.13).
@export var assault_sway_leash: float = 30.0

@export_group("Idle")
## Open Space hub only: a slow orbit round `patrol_anchor` until the player comes within `perceive_radius`; home again beyond `lose_radius` (px).
@export var perceive_radius: float = 1100.0
@export var lose_radius: float = 1800.0
## The beat between perceiving the player and screening (s).
@export var notice_time: float = 0.6
## The idle orbit's radius (px) and angular speed (rad/s).
@export var idle_radius: float = 220.0
@export var idle_speed: float = 0.12

@export_group("Weapons")
## The anti-approach pulse (`carrier_pulse_ring.tscn`) starts when the player is strictly closer than this to the hull centre (px) ...
@export var pulse_trigger_range: float = 340.0
## ... and no sooner than this after the previous ring's start (s).
@export var pulse_cooldown: float = 5.0
## The dorsal missile bank is held until the core opens; then it fires only at a player farther than this from the hull centre (px): rockets punish standing off, the pulse punishes hugging.
@export var missile_min_range: float = 450.0
## Written onto the bank's mount when it is built (s; the rocket battery scene's own is 5.5) ...
@export var missile_cooldown: float = 7.0
## ... with this share of PURSUIT rockets (1 = PURSUIT only).
@export var missile_pursuit_chance: float = 1.0

@export_group("Attack gate")
## At most this many attacks warn or land at once (`CarrierBrain.attack_gate_for()`): each battery, the bow, the bank and a side beam count one, the pulse
## ring none (arena control). An attack already started always finishes.
@export var max_concurrent_attacks: int = 2

@export_group("Side beam")
## From `underway` on, the live gun on the player's side burns a long beam out of the flank (`carrier_side_beam.tscn`; docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md
## §2.6): the first this long after getting underway (s) ...
@export var side_beam_first_delay: float = 1.0
## ... then this long from start to start (s). A beam that may not start yet waits, it does not skip its turn.
@export var side_beam_period: float = 9.0
## The warning line before it lights (s), handed to `EnemyBeam.start()` (Phase 20 t7). The Normal value is the scene's own, which a route cue still uses.
@export var side_beam_telegraph: float = 1.2
## Very Hard only (Phase 20 t8): a player who crosses over while a side beam is lit is answered by the other side's beam once the first is out, if they are still
## there (Open Space; `CarrierBrain._watch_crossing()`). The clock above is never touched by the crossing.
@export var side_beam_answer: bool = false
## Open Space: it starts only at a player within this of the side's normal (degrees) and this close to the hull centre (px).
@export var side_beam_arc_deg: float = 20.0
@export var side_beam_range: float = 1000.0
## Assault crossing: it starts only while its gun will still be this far above the view's bottom edge when it goes out (px), so the falling bar never pins the player.
@export var assault_side_beam_floor: float = 240.0
## The hull's turn cap while the beam is lit (rad/s): the tip 964 px out sweeps at most 0.25 x 964 + `max_speed` = 311 px/s, below the slower player's 360.
@export var side_beam_turn_cap: float = 0.25

@export_group("Panic")
## From `core_exposed` on the pulse cooldown is multiplied by this ...
@export var panic_pulse_factor: float = 0.5
## ... and each side battery's own `cooldown_seconds` by this (the bow and the bank keep theirs).
@export var panic_battery_factor: float = 0.7

@export_group("Ram")
## Open Space only, in `overload`, with a live engine (`RamCycle`; docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.10). Seconds from the overload to the first ram, from the end
## of one ram to the next, and after one that was called off or cut short.
@export var ram_first_delay: float = 0.5
@export var ram_cooldown: float = 8.0
@export var ram_retry_delay: float = 2.0
## The turn rate in line-up and wind-up is multiplied by this (1.05 rad/s with both engines). Not aimed within the tolerance (degrees) after the cap (s): called off.
@export var overload_turn_factor: float = 3.0
@export var ram_line_up_cap: float = 5.0
@export var ram_aim_tolerance_deg: float = 8.0
## The aim leads the player by the flight time, held between these (s).
@export var ram_lead_min: float = 0.15
@export var ram_lead_max: float = 0.6
## The lane is drawn for the wind-up (s); the nose tracks for this share of it, then the line is frozen.
@export var ram_wind_up_seconds: float = 1.2
@export var ram_track_fraction: float = 0.4
## The charge: speed (px/s), how far past the player (px) and for how long at most (s). It ends on the leash circle; one shorter than the minimum (px) is not flown.
@export var ram_speed: float = 560.0
@export var ram_overshoot: float = 200.0
@export var ram_max_time: float = 2.0
@export var ram_min_length: float = 240.0
## Contact damage during the charge; `collision_damage` at every other time.
@export var ram_damage: int = 35
## Standing still after a charge (s): the player's moment at the core.
@export var ram_recover_seconds: float = 2.0

@export_group("Exhaust")
## From `overload` on each live engine lays an `EngineWake` puff every this many px it travels ...
@export var exhaust_spacing: float = 48.0
## ... with at most this many alive, at this share of the Dreadnought's puff radius.
@export var exhaust_max_live: int = 24
@export var exhaust_radius_factor: float = 0.8

@export_group("Hangars")
## The payload of each hangar, as scene paths (flat: a String, loaded once at the first launch). Open Space: swarm drones from the port hangar,
## fighters from the starboard one ...
@export var hangar_port_scene: String = "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn"
@export var hangar_starboard_scene: String = "res://assault/scenes/enemies/fighter/fighter.tscn"
## ... and swarm drones from both in Assault (owner choice 6: they are counted in level 1's drone gate).
@export var assault_hangar_scene: String = "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn"
## Children per launch, Open Space (clamped to the caps) / Assault.
@export var launch_count: int = 2
@export var assault_launch_count: int = 2
## The door telegraph (s): OPENING (doors sliding apart, light yellow, the hangar hittable) before the children come out ...
@export var door_open_seconds: float = 0.8
## ... and OPEN after them (still hittable), then CLOSED (sealed again).
@export var door_hold_seconds: float = 2.0
## Open Space: a hangar's next OPENING no sooner than this after its previous one (s) ...
@export var launch_period: float = 9.0
## ... and only while it has fewer live children than this, and the carrier fewer than `carrier_live_cap` (a hangar at its cap keeps its doors shut).
@export var hangar_live_cap: int = 3
@export var carrier_live_cap: int = 6
## The port hangar's first OPENING this long after the hull centre first enters the Assault view, or after it engages in Open Space (s) ...
@export var first_launch_delay: float = 3.0
## ... and the starboard hangar's this long after that (s): 7.0 s. In Assault each hangar launches once per life.
@export var starboard_launch_delay: float = 4.0
## Open Space (Phase 14 t8), while the encounter's support ship lives (`SquadComms.support_alive`): the launch period is multiplied by this ...
@export var supported_launch_scale: float = 0.6
## ... and both live caps rise by this many children.
@export var supported_cap_bonus: int = 1
## Open Space (Phase 19 §2.15): a launched swarm drone first holds the line between the carrier and the player for this long after its launch (s;
## `Carrier.guard_wanted()`). 0 = it attacks at once.
@export var guard_seconds: float = 6.0
## A child leaves the hangar mouth with this committed outward boost (px/s, s).
@export var launch_boost_speed: float = 300.0
@export var launch_boost_seconds: float = 0.4

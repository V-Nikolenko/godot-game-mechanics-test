## DreadnoughtConfig - tuning for the Dreadnought (docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.6, §2.16; Phase 12 t6, task plan
## docs/plans/cmwxe0ee801cpqs2ygkhtpp09/3-plan.md). Extends ShipConfig: `max_health` mirrors `core_health` (the armoured hull's bar, which only the core's
## death empties), `collision_damage` is the ARMOR touch, `score_value` the boss kill.
##
## Flat by design (test_config_instance_isolation.gd): every field is a plain number, so the shallow `ShipConfig.privatise()` copy is complete.
## Values are §2.16's unless marked [fortress] (the Space Fortress's, where §2.16 is silent). The phase rules themselves are `BossPhase` sub-resources on the
## scene's `PhaseDriver` / `EngineDriver`; `critical_core_ratio` WINS over the scene's `critical`
## ratio (`Dreadnought._ready()`, `BossPhaseDriver.own_phase()`); the scene value is the authored default, kept equal (pinned by test_dreadnought.gd).
## Movement (t7), weapons (t8), wake (t9), ram (t10) and bays (t11) append their own groups.
class_name DreadnoughtConfig
extends ShipConfig

## Phase 16 t8 (epic plan cmug256v6005tm52wh0nd6wxl §2.10). `ram_wind_up_seconds` is floored at 1.0 and `ram_track_fraction` stays
## untagged: the frozen lane (wind_up x (1 - track_fraction)) must stay long enough for the Assault fighter to step out (0.576 s).
## Both inequalities these reach are in tests/helpers/difficulty_inequalities.gd.
const DIFFICULTY_LEVERS := {
	&"ram_wind_up_seconds": &"telegraph",
	&"broadside_cooldown_seconds": &"cooldown",
	&"ram_cooldown": &"cooldown",
	&"jets_cooldown": &"cooldown",
	&"ram_lead_min": &"lead",
	&"ram_lead_max": &"lead",
	&"hunt_lead": &"lead",
}
const DIFFICULTY_FLOORS := {
	&"ram_wind_up_seconds": 1.0,
}
const DIFFICULTY_VALUES := {
	&"max_concurrent_attacks": [1, 2, 3, 3],
	&"critical_max_concurrent_attacks": [2, 3, 4, 4],
	# Phase 20 t11: on Easy it does not drive the player towards a danger.
	&"herds": [false, true, true, true],
}

@export_group("Parts")
## HP of each part (§2.16, judged against the fortress). The root `Health` is written to `core_health` (the death plumbing; hits never lower it).
@export var torpedo_tube_health: int = 200
@export var missile_rack_health: int = 220
## Each of the two broadside batteries.
@export var broadside_health: int = 260
@export var shield_generator_health: int = 160
@export var core_health: int = 900
## Each of the two engines.
@export var engine_health: int = 240

@export_group("Shield")
## The generator's bubble on the core and both engines (Ph11 sector shields): points, regen delay and time (s), reboot after a break (s) ...
@export var shield_capacity: int = 120
@export var shield_regen_delay: float = 3.0
@export var shield_regen_seconds: float = 4.0
@export var shield_reboot_seconds: float = 6.0
## ... and its radius over the part hurtbox's half-diagonal (px).
@export var shield_pad: float = 10.0

@export_group("Phases")
## `critical` is entered once the core is at or below this share of its health. Equal to the scene's `BossPhase.health_ratio`.
@export var critical_core_ratio: float = 0.35
## In `critical` the core light alternates VENTING (orange) / OFF every this many seconds [fortress].
@export var core_blink_period: float = 0.25
## In `crippled` the emergency lights toggle every this many seconds (judgement: visibly faster than the core blink).
@export var emergency_strobe_period: float = 0.2

@export_group("Death")
## Seconds the wreck stays in the tree after the core dies [fortress] ...
@export var death_sequence_duration: float = 2.4
## ... with this many chained blasts (`BossDeathSequence`) [fortress].
@export var death_blast_count: int = 10

@export_group("EMP")
## Every EMP window on the Dreadnought is this share of the source's (Ph11 owner choice 6; every source, never while dying).
@export var emp_factor: float = 0.4

@export_group("Attacks")
## How many WEAPON parts may be committed (a mount in TELEGRAPH or FIRE) at once; a broadside side counts once (`DreadnoughtBrain.attack_gate_for`) ...
@export var max_concurrent_attacks: int = 2
## ... and once `critical` or `crippled` has been entered.
@export var critical_max_concurrent_attacks: int = 3

@export_group("Weapons")
## Written on the six broadside mounts after the build, only ever UPWARD from the HEAVY_CANNON scene's own `cooldown_seconds` (a longer period keeps the
## build-time pools sufficient; plan §2.8).
@export var broadside_cooldown_seconds: float = 3.2
## A broadside side's mounts enter TELEGRAPH at least this far apart (s): the bow -> mid -> stern ripple.
@export var broadside_ripple_gap: float = 0.25
## Broadsides hold fire while the brain's commanded turn exceeds this (rad/s): the lane tip at `fire_range` then moves at most 0.30 x 900 = 270 px/s,
## <= 0.8 x the slower player's `cruise_speed()` (the fairness row).
@export var broadside_fire_turn_cap: float = 0.30
## `crippled` multiplies every live mount's cooldown by this once ...
@export var crippled_cooldown_factor: float = 0.6
## ... and `critical` by this once (0.45 together: every slot's `pool_period_factor`).
@export var critical_cooldown_factor: float = 0.75
## Gate rule 2's turn-taking: the rack or the tube refused for the other's ordnance keeps its claim on the next turn this long without asking again (s).
## A claimant asks only while aimed inside its cone (±4 / ±5 degrees), which a jinking player's lead point leaves for a few ticks; bounded, so a claimant
## whose target has left its arc frees the other within it.
@export var ordnance_turn_grace: float = 1.0

@export_group("Escorts")
## Live escort caps (Ph11 fortress caps) and the launch boost [fortress]. Read by `BossReinforcements` (bays arrive in t11).
@export var escort_cap_open_space: int = 6
@export var escort_cap_assault: int = 4
@export var escort_boost_speed: float = 300.0
@export var escort_boost_seconds: float = 0.4

@export_group("Ram")
## The critical ram (plan §2.10, t10), enabled in `critical` with at least one engine. Seconds after `critical` before the first ram may line up ...
@export var ram_first_delay: float = 2.0
## ... after a completed cycle (s), and after an aborted LINE_UP (s; an abort does not charge the cooldown).
@export var ram_cooldown: float = 8.0
@export var ram_retry_delay: float = 2.0
## LINE_UP: the nose turns onto the aim at the side rates x `jets_turn_factor`, at speed x `ram_line_up_speed_factor`, and the wind-up starts on the first tick it is
## within `ram_aim_tolerance_deg` of it. Not aimed after `ram_line_up_cap` s: abort (never a crooked charge). The cap is sized by a config row:
## >= (PI / 2) / (the slowest LINE_UP rate) + 0.25 in each mode.
@export var ram_line_up_speed_factor: float = 0.5
@export var ram_aim_tolerance_deg: float = 8.0
@export var ram_line_up_cap: float = 6.5
## The aim point leads the player by `clamped_lead_time(distance, ram_speed, ram_lead_min, ram_lead_max)` s.
@export var ram_lead_min: float = 0.15
@export var ram_lead_max: float = 0.6
## WIND_UP: speed x `ram_wind_up_speed_factor`, a lane drawn from the bow; the heading keeps turning onto the aim for the first `ram_track_fraction` of it, then
## the line freezes (`charge_dir` = the heading at that tick). Fairness row: wind_up x (1 - track_fraction) >= (104 + the player's hurt radius) / its
## `cruise_speed()` + 0.25.
@export var ram_wind_up_seconds: float = 1.2
@export var ram_track_fraction: float = 0.4
@export var ram_wind_up_speed_factor: float = 0.3
## CHARGE: a `mover.boost` of `ram_speed` px/s for the charge length `min(distance + overshoot, ram_speed x ram_max_time, edge_limit)`; contact damage `ram_damage`
## during it only (the touch is `collision_damage`). Assault: `assault_ram_overshoot`, the charge direction within `assault_ram_max_from_vertical` degrees of
## straight down, the hull kept `assault_ram_edge_margin` px inside `EnemyWorld.projectile_world_rect()`.
@export var ram_speed: float = 560.0
@export var ram_overshoot: float = 300.0
@export var ram_max_time: float = 2.0
@export var ram_damage: int = 35
@export var assault_ram_overshoot: float = 150.0
@export var assault_ram_max_from_vertical: float = 50.0
@export var assault_ram_edge_margin: float = 16.0
## RECOVER: the punish window, speed x `ram_recover_speed_factor`, a wide turn back to the hunt.
@export var ram_recover_seconds: float = 2.0
@export var ram_recover_speed_factor: float = 0.5

@export_group("Movement")
## Open Space hunt (plan §2.7.1, t7). The nose always leads: the brain turns one heading at these rates and flies along it (a ship, not an orbit anchor).
## Speed (px/s) and turn rate (rad/s) with both engines: a full turn is a circle of `cruise_speed / turn_rate` ≈ 343 px, so a 420 px/s player out-circles it.
@export var cruise_speed: float = 120.0
@export var turn_rate: float = 0.35
## The hub idle: a slow orbit of `idle_radius` (px) round `patrol_anchor` at `idle_speed` (judgement: 50 / 300 = 0.17 rad/s, inside `turn_rate`) ...
@export var idle_speed: float = 50.0
@export var idle_radius: float = 300.0
## ... noticing the player within `perceive_radius` of the hull, then hunting after `notice_time` [fortress] s.
@export var perceive_radius: float = 1100.0
@export var notice_time: float = 0.8
## RETURNING to the anchor at `return_speed` once the player has been beyond `lose_radius` of the hull for `lose_seconds`, or the hull is beyond
## `hunt_leash_radius` of the anchor (never with `start_engaged`).
@export var lose_radius: float = 1800.0
@export var lose_seconds: float = 4.0
@export var hunt_leash_radius: float = 1400.0
@export var return_speed: float = 90.0
## The hunt aims at the player's position predicted this far ahead (s).
@export var hunt_lead: float = 1.0
## The loiter orbit (px): beyond `loiter_radius + close_band` it closes on the tangent point of that circle (a curve, never head-on); inside, it flies the
## circle's tangent turned toward the player by `clamp((d - loiter_radius) * radial_gain, ±radial_correction_max)` rad.
@export var loiter_radius: float = 700.0
@export var close_band: float = 300.0
@export var radial_gain: float = 0.002
@export var radial_correction_max: float = 0.6
## The engaged broadside switches side at most once per this many seconds (twin engines / critical; `listing` forces the dead side at once).
@export var side_switch_min: float = 6.0
## Herding (Phase 19 t13): with both broadsides live, or both dead, a danger reaching within `herd_range` px of the player sets the orbit direction, towards
## the point across the player from it; a hull already within `herd_settle_deg` of that point keeps its side. `herds` false (Easy): never.
@export var herds: bool = true
@export var herd_range: float = 900.0
@export var herd_settle_deg: float = 20.0
## Side jets: the player within ± `stern_arc_deg` of the stern and within `loiter_radius + close_band` for `jets_trigger` s fires them for `jets_seconds`, turn
## rates × `jets_turn_factor` (the listing asymmetry and bias kept); `jets_cooldown` s from one firing to the next. Never while crippled; Open Space only.
@export var stern_arc_deg: float = 40.0
@export var jets_trigger: float = 1.5
@export var jets_seconds: float = 1.5
@export var jets_cooldown: float = 8.0
@export var jets_turn_factor: float = 2.5

@export_group("Hazards")
## Open Space: how far ahead, in seconds of flight, the hunt looks for wrecks and wells to turn away from (`EnemyMover.steer_clear`). Long, because a full turn
## is a circle of ≈ 343 px radius. With `ShipConfig.hazard_avoidance` 1.0 (a wreck's danger is at most 0.6, so anything lower reacts too late).
@export var avoid_lookahead: float = 4.0

@export_group("Engine loss")
## One engine (`listing`): speed × `one_engine_speed`; turning toward the dead side × 1.0, toward the live side × `one_engine_live_turn`; the heading yaws
## toward the dead side at `one_engine_yaw_bias` rad/s and the hull crabs toward it at `one_engine_drift` px/s. Full-turn radii sqrt(v² + drift²) / ω:
## ≈ 200 px toward the dead side, ≈ 640 px toward the live side (ratio (turn_rate + bias) / (turn_rate × live − bias) = 3.2).
@export var one_engine_speed: float = 0.65
@export var one_engine_live_turn: float = 0.5
@export var one_engine_yaw_bias: float = 0.05
@export var one_engine_drift: float = 18.0
## Both engines (`crippled`): no translation, the hull slews on thrusters at this rate (rad/s) ...
@export var thruster_turn_rate: float = 0.12
## ... × this once `critical`.
@export var critical_thruster_factor: float = 1.5
## `critical` with at least one engine: speed × this.
@export var critical_speed_factor: float = 1.15

@export_group("Assault")
## ENTER: straight down at `assault_enter_speed` until the hull centre reaches the upper leg ...
@export var assault_enter_speed: float = 140.0
## ... then a stadium loop (plan §2.7.3): legs at world y `assault_leg_high_y` / `assault_leg_low_y` over x = spawn x ± `assault_sweep_half_width`, joined by
## semicircles of radius (low - high) / 2 (derived, never a field), flown counter-clockwise by pure pursuit `assault_track_lookahead` px ahead.
@export var assault_leg_high_y: float = 160.0
@export var assault_leg_low_y: float = 400.0
@export var assault_sweep_half_width: float = 380.0
@export var assault_cruise_speed: float = 90.0
## Must be at least `assault_cruise_speed` / the end radius (0.75 rad/s; a config row).
@export var assault_turn_rate: float = 0.9
@export var assault_track_lookahead: float = 120.0

@export_group("Wake")
## The engine wake (plan §2.9, t9): each LIVE engine's `WakePoint` lays one `EngineWake` puff every this many px it travels while the hull is engaged ...
@export var wake_spacing: float = 48.0
## ... never more than this many of its own puffs alive at once (further ones are skipped and counted) ...
@export var wake_max_live: int = 40
## ... and a `listing` hull's surviving engine overburns: puff radius and life × these.
@export var listing_wake_radius_factor: float = 1.3
@export var listing_wake_life_factor: float = 1.3

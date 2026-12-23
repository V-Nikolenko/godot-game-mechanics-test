## FighterConfig — tuning resource for the Fighter (docs/plans/cmufs7ekv000lnm2x7nbswijy/3-plan.md
## §2.4.2; task t8a-fighter-shell). Extends ShipConfig (max_health, collision_damage, score_value).
##
## Flat by design (test_config_instance_isolation.gd): every field is a plain number or string, so
## the shallow `ShipConfig.privatise()` copy is complete. All values are [judgement] starting
## defaults except the legacy ones (HP, contact, score, and the Rail group), so they can be tuned in
## the `.tres` without code changes.
class_name FighterConfig
extends ShipConfig

## Difficulty (Phase 16 t4, plan §2.6; applied once at the Fighter's first `_enter_tree()` by `EnemyDifficulty.apply()`, read through
## `EnemyDifficulty.merged_maps()`). Normal is the shipped value and is never written. HP, damage, speeds, burst gaps, round counts and
## `commit`-style flashes stay untagged. Fairness: `cover_hold` keeps `fighter_cover_budget` (`cover_min_budget >= cover_pass_reserve +
## cover_hold`) at all four levels with no floor needed (Easy 1.68 + 3.0 = 4.68 <= 5.0); registered in tests/helpers/difficulty_inequalities.gd.
## Nothing here was play-tested.
const DIFFICULTY_LEVERS := {
	&"burst_telegraph": &"telegraph",
	&"min_burst_period": &"cooldown",
	&"aimed_accuracy": &"accuracy",
	&"aimed_spread": &"spread",
	&"forward_spread": &"spread",
	&"flank_wait_max": &"coordination",
	&"lead_wait_max": &"coordination",
	&"flank_stagger": &"coordination",
	&"run_in_max": &"coordination",
	&"cover_hold": &"decision",
	&"reposition_max": &"decision",
	&"notice_time": &"decision",
	&"aim_lead_min": &"lead",
	&"aim_lead_max": &"lead",
	&"reaction_lead": &"lead",
}

@export_group("Movement")
@export var max_speed: float = 300.0
@export var acceleration: float = 700.0
@export var braking: float = 700.0
## Heading change cap, rad/s. Pinned: `turn_rate × max_speed ≤ acceleration`, so the mover's
## acceleration limit can follow the curve. The turn radius is `max_speed / turn_rate`.
@export var turn_rate: float = 1.8

@export_group("Geometry")
## Distance from the player a pass starts at (px).
@export var standoff_radius: float = 480.0
## Lane distance: how far beside the player a pass goes (px).
@export var pass_offset: float = 160.0
## The second flank's extra lane distance, so two flanks never share a line (px).
@export var flank_lane_gap: float = 100.0
## RUN_IN seeks this far ahead along the pass line (px).
@export var lookahead: float = 220.0
## How far off its start point a run may begin (px).
@export var start_tolerance: float = 80.0
## Assault: the shortest flank run the corridor may leave (px).
@export var min_run_length: float = 200.0
## REPOSITION never routes within this of the player (px).
@export var reposition_min_radius: float = 288.0
## REPOSITION hands over to RUN_IN after this long whatever the position (s).
@export var reposition_max: float = 3.0
## Passes per cycle.
@export var passes: int = 2

@export_group("Prediction")
## Phase 16 t4: the prediction window of a pass, promoted from the `FighterBrain` consts `LEAD_MIN` / `LEAD_MAX` (which stay, as the
## Normal defaults these literals equal). The lead is `clamp(distance / max_speed, aim_lead_min, aim_lead_max)` seconds (s).
@export var aim_lead_min: float = 0.3
@export var aim_lead_max: float = 0.8
## The lead a squad reaction flies a pass with, applied without the distance clamp; promoted from `FighterBrain.REACTION_LEAD` (s).
@export var reaction_lead: float = 1.2

@export_group("Attack")
## A burst opportunity opens inside this distance to the player (px).
@export var fire_range: float = 520.0
## Below this distance the burst is FORWARD; at `forward_range + mode_hysteresis` or more it is
## AIMED; in between the last mode holds (px). 325, not the epic's 300 (its K5 lever): the TURN snapshot
## comes nose-on at ≈ 305 px, and it should be the close spray (task plan cmulwkar000btqj2x1e58sfd4 §4).
@export var forward_range: float = 325.0
@export var mode_hysteresis: float = 60.0
## A FORWARD burst needs the nose within this of the player (deg).
@export var nose_cone_deg: float = 12.0
## The yellow light shows this long before a burst (s).
@export var burst_telegraph: float = 0.3
## The fewest seconds between the starts of two bursts (s). Sizes the pools and the level-1
## shots-per-second gate, so the brain enforces it and the tests read it.
@export var min_burst_period: float = 1.2
@export var aimed_min: int = 3
@export var aimed_max: int = 5
@export var aimed_gap: float = 0.10
@export var aimed_speed: float = 300.0
@export var aimed_damage: int = 8
## 0 = direct aim at the player, 1 = lead the intercept (`TargetInfo.aim_direction`).
@export var aimed_accuracy: float = 0.7
## Per-shot jitter, half-angle in radians.
@export var aimed_spread: float = 0.035
@export var forward_min: int = 5
@export var forward_max: int = 7
@export var forward_gap: float = 0.05
@export var forward_speed: float = 420.0
@export var forward_damage: int = 6
@export var forward_spread: float = 0.13

@export_group("Tactics")
## Assault only: seconds in the fight before DISENGAGE.
@export var engage_seconds: float = 6.0
@export var exit_speed: float = 520.0
## Squad REARs hold a ring at this distance (px).
@export var rear_standoff_radius: float = 560.0
## A flank with no window from its leader attacks after this long at its start point (s).
@export var flank_wait_max: float = 2.0
## A squad LEAD at its start point waits at most this long for its flanks to be holding theirs (s).
@export var lead_wait_max: float = 3.5
## A squad member whose run would reach the crossing with a mate's run within this of the mate starts
## that much later; a run the same way on a neighbouring lane trails the mate's by this × `max_speed`.
## In a pincer it is the FLANK on the side the LEAD passes that waits (s).
@export var flank_stagger: float = 0.4
## RUN_IN gives up after this long whatever the geometry (s): a player running away along the run.
@export var run_in_max: float = 4.0
## Open Space: after `passes` passes, the fighter holds its next start point this long (s).
@export var regroup_seconds: float = 1.5

@export_group("Idle")
## Open Space only (epic §2.10). `perceive_radius` is at least `fire_range`, or the fighter would shoot
## before it noticed; `lose_radius` is the hysteresis margin that keeps it from flipping at the edge (px).
@export var perceive_radius: float = 540.0
@export var lose_radius: float = 900.0
## The beat between perceiving the player and fighting (s).
@export var notice_time: float = 0.35
## The patrol ring's radius round `patrol_anchor` (px) and its angular speed (rad/s).
@export var idle_radius: float = 150.0
@export var idle_speed: float = 0.5
## Idle motion (Phase 14 t13): the `IdleProfile.Kind` a squad LEAD or a solo flies while patrolling (the squad's other members fly
## FORMATION on the LEAD); RING is the brain's own ring line. The shipped .tres sets LOOP.
@export var idle_profile: int = IdleProfile.Kind.RING
## A carrier's hangar child circles its carrier at this radius while idle, with dock legs (Phase 14 t13, px).
@export var escort_radius: float = 220.0

@export_group("Cover")
## Phase 6 t14 (task plan docs/plans/cmvg30aba0087qs2xwv86aq35/3-plan.md): a solo fighter or a squad LEAD
## waits behind a wreck on its way in before its pass. A wreck within this of the fighter can be taken (px).
@export var cover_search_radius: float = 500.0
## The cover point sits this far beyond the wreck's edge, on its far side from the player (px).
@export var cover_gap: float = 40.0
## Continuous seconds hidden on the cover point before it leaves for its pass (s).
@export var cover_hold: float = 1.2
## The player this close to the fighter breaks cover at once (px).
@export var cover_break_range: float = 300.0
## COVER never lasts longer (s).
@export var cover_max: float = 5.0
## Assault: no COVER with less engagement budget than this left (s). Below `engage_seconds − 1/60`, so the
## gate opens on the spawn tick (epic review N2).
@export var cover_min_budget: float = 5.0
## Assault: COVER ends once the budget left is this plus the straight trip to the pass's start (s), so the
## pass after it still fits.
@export var cover_pass_reserve: float = 3.0

@export_group("Route")
## A route fighter's round damage (`FighterRouteActions`, Phase 15 t11). Its speeds are `aimed_speed` / `forward_speed`.
@export var bullet_damage: int = 8

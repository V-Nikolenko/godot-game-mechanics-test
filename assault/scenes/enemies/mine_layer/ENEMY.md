# Mine Layer — area-denial minelayer

**Role:** Flies sideways across an encounter laying mines from its stern, so the player has to remember where the unsafe regions are.
**Fantasy / threat:** A slow, easy-to-hit hull whose threat is what it leaves behind. Enemies steer round its mines too (Phase 6 hazard perception).

> **Build state (Phase 7, complete).** Built: the scene, config, per-variant persistent pools, `drop_mine()`, the `WaveBuilder` entry, the pass AI
> (APPROACH / LAY / BREAK_OFF / REPOSITION / DISENGAGE, the live-mine cap and the tail drop), the Open Space hub idle (IDLE / NOTICING / RETURNING) with its
> persistence rules, the hull art, the dispenser hatch and the `MineWake` trail (see **Art, hatch and wake** below), the hub patrol and the level-1 placement
> (see **Placement** below). Plan: `docs/plans/cmug23omu000lm52wu7rak0q5/3-plan.md` §2.11–§2.16; t11's own plan `docs/plans/cmvkb0hdc00uiqs2xhvb2awai/3-plan.md`.
> The mine family itself is documented in `assault/scenes/projectiles/enemy_ordnance/mines/MINES.md`.

---

## Stats

| Property | Value |
|---|---|
| HP | 140 (`mine_layer_config.tres`; the `.tscn` Health node is overwritten in `_ready()`) |
| Damage | 25 contact (`ContactHitBox`, COLLISION); mines deal their own blast |
| Speed | `max_speed` 240, `acceleration` 420, `max_turn_rate` 2.4, `lay_speed` 170, `exit_speed` 300 |
| Body | one `CircleShape2D` r 40 shared by the body, `HurtBox` and `ContactHitBox` |
| Sprite | `mine_layer.png` (96 × 96, PixelLab `create_map_object`, strict top-down, nose-down, no rotation: a wide shield-shaped dark hull, red edge stripe, a full-width rear mine rack) + `mine_layer_hatch.png` over the rack |
| Scene / config | `mine_layer.tscn` / `mine_layer_config.tres` (flat `MineLayerConfig`) |
| Hazards | `hazard_avoidance` 0.8, `hazard_margin` 24, `hazard_resistance` 0.2; leaves a medium wreck 35 % of the time |

---

## Behaviour

- **Brain:** `MineLayerBrain` (`Phase { APPROACH, LAY, BREAK_OFF, REPOSITION, DISENGAGE, IDLE, NOTICING, RETURNING }`, append-only,
  `enter_phase()` seam, `start_engaged` seam). It flies **sideways across** the player's path laying one line of six mines a pass (plan §2.12, built in t11).
- **Player frame.** P = the player, v̄ = its velocity smoothed over `velocity_smoothing` 0.5 s (the Bomber's EMA). Moving when |v̄| ≥ `frame_speed` 60:
  f = v̄/|v̄|, read every tick. Standing: f is **latched** to P → layer at APPROACH start (and on every moving → standing switch) and kept until the plan
  freezes, so the run-in point is a fixed point. The axis u = f.orthogonal() × sign, the sign latched with the frame so the start S is on the layer's side
  (tie: the side its velocity points to; at rest +1).
- **The line.** Centre C; S = C − u·300, E = C + u·300 (`pass_length` 600); mines on axis coordinates −250 … +250 (`mine_step` 100), offset along the normal
  toward P: ZIGZAG ±`zigzag_amplitude` 35 (122.1 px chords) or ARC `4·arc_depth·t(1 − t)` (`arc_depth` 110), drawn per pass by `arc_chance` 0.5. Variants
  per mine from the flat `w_*` weights, at most one HOMING a pass. Path = S → mines → E. Run-in point R = S − u·`run_in` 150.
- **Where C goes (Open Space).** *Lead* (moving player it can get ahead of): the Bomber's earliest-feasible arrival scan (0.1 s steps up to `lead_scan_cap` 6 s,
  5 bisections); C = P + v̄·(T + run_in/lay_speed + min(c, `lead_horizon` 3)) + f·`ahead_distance` 260; `flight_time()` adds the spin-up from the layer's
  current speed. *Fence* (standing player, or no feasible arrival = the fence fallback, frozen at once): C = P + f·`fence_distance` 320, between the player and
  the layer. Spread: a new C keeps `min_pass_separation` 380 from every earlier pass that still has a live mine — fence by rotating C about P (+θ, −θ, +2θ,
  −2θ, turning f and u with it), lead by shifting C 390 px further along the heading; no legal candidate → the first one (`spread_fallbacks` + 1). The plan
  freezes within `commit_distance` 200 of R and is never re-planned (a reversing player does not move it). A lead plan that loses feasibility before the freeze
  is frozen as it stands.
- **Assault ("clamped to the corridor").** No scan: a horizontal axis (S on the layer's side), C = (P.x, P.y − `assault_ahead` 220), clamped into
  `view_rect().grow(−(view_margin 64 + 110))`, so every mine lands inside `view_rect().grow(−64)`.
- **APPROACH** seeks R at `max_speed`; within `path_lookahead` 60 of R it runs in along R → S at `lay_speed` 170; **LAY starts on the tick the centre's projection
  on u crosses S** (< 0 to ≥ 0). Open Space backstops: an APPROACH unfrozen after `approach_max_seconds` 6 s takes the fence fallback; a frozen R the layer cannot
  reach (held off by an older line) is abandoned to REPOSITION (`abandoned_passes`; 6 s near R without a run-in, 12 s never near, 20 s in the run-in).
- **LAY** (committed, `accepts_tow()` false, StateLight ARMED, CHARGING 0.3 s before each drop): pure pursuit 60 px ahead on the path at `lay_speed`, driven
  through an acceleration-limited `mover.boost()` each tick, so an older line's mines do not push it off the line. Mine k drops once the Dispenser has passed its
  point by the eject lead (18 px) and ejects back onto it; what is left drops at the end; stall guard `path_length × 1.2 / lay_speed + 0.5` s. Open Space
  no-stacking: a rest point within `trigger_radius + 40` of another live mine is skipped.
- **BREAK_OFF** (Open Space): `break_contact` away from the player and off the far end of the fresh line at `break_speed` 260 for `break_seconds` 1.2.
  **REPOSITION**: orbits the player at `standoff_range` 600 for 5–7 s (`pass_period_min..max`), then the next APPROACH. So a line ends ≥ 6.2 s before the next
  starts, one line every ≈ 10–14 s.
- **Live cap:** at most `max_live_mines` 18 (Assault `assault_max_live_mines` 8) of this layer's mines are live; the next drop `retire()`s the oldest (a fade,
  no blast). In Open Space its mines never fizzle (backstop 240 s).
- **Tail drop:** in any engaged phase but LAY, a player within `tail_range` 280 of the Dispenser in the rear 60° cone gets a PROXIMITY mine at the Dispenser
  (no eject), at most every `tail_drop_cooldown` 2.5 s; the first one is immediate. Chasing it is punished.
- **DISENGAGE** (Assault: after its one pass, or when `engage_seconds` 9 runs out; an expiry mid-LAY waits for the LAY to finish): `mover.release_constraint()` and
  `mover.max_speed = exit_speed`, as the Bomber does, so the corridor never holds an exiting layer in. After a pass it leaves along the line's axis (off the far
  end); with no pass laid, along its heading on entry. Freed outside the world rect.
- **Hub idle (Open Space, t12).** `AnchorIdle` runs ahead of the phase dispatch (as the Bomber's): `patrol_anchor` (default the spawn), `idle_phase_offset` from `rng`,
  `perceive_radius` 650 · `lose_radius` 1500 · `notice_time` 0.35 · `idle_radius` 160 · `idle_speed` 0.5. **IDLE** is a slow ring round the anchor and never lays or
  tail-drops; **NOTICING** blinks the light, faces the player for `notice_time`, then goes to **REPOSITION** (not straight to APPROACH), whose wait is drawn afresh from
  `pass_period_min..max` — a layer that idled for a minute does not lay the instant it notices; **RETURNING** `arrive`s home (within `idle_radius`) and reaches IDLE. A **LAY is
  never interrupted** (the return is retried every tick, so a line already begun is finished first), nor a DISENGAGE. `start_engaged` and Assault (`EngagementBudget.active`) build no
  `AnchorIdle`; `on_suspended()` drops it. `lose_radius` clears the layer's own cycle (600 + 260 × 1.2 + 300 + 150 = 1362) and the lead form's farthest point against a 220 px/s
  player (1415.8); a faster player is let go on purpose.
- **Persistence (Open Space).** Mines have `mine_life` 0 and a 240 s backstop; RETURNING does not touch them and a layer's death hands them over, so an area the player
  comes back to is still dangerous (Assault: gone after `assault_mine_life` 9 s).
- **Test seams:** `pass_centre` / `pass_start` / `pass_end` / `pass_run_in_point` / `pass_axis` / `pass_normal` / `pass_shape` / `pass_form`
  (`&"lead"`, `&"fence"`, `&"assault"`), `plan_frozen`, `frame_f`, `arrival_time`, `planned_rest_points`, `planned_variants`, `drops_this_pass`,
  `skipped_this_pass`, `passes_started`, `tail_drops`, `run_in_active`, `spread_fallbacks`, `fence_fallbacks`, `abandoned_passes`, `pass_spread_fallback`;
  `plan_pass(p, v_bar, earlier)`, `freeze_plan()`, `flight_time(point)`, `lead_run_in_point(p, v_bar, t)`, `lay_mine(variant, rest)`,
  `live_mine_count()`, `live_pass_centres()`, `smoothed_velocity()`, `path_points()`; `signal mine_dropped(mine: EnemyMine)` for every drop; t12 adds `patrol_anchor`, `anchor_idle`, `idle_phase_offset`.

## Mines

- One root `BulletPool` per variant with a weight above 0: `ProximityPool` (`max_live_mines + 2` = 20), `ChainPool` 6, `PulsePool` 5, `HomingPool` 5; `DriftingPool` and
  `EmpPool` only if `w_drifting` / `w_emp` are raised. Each is `persist_after_owner_death`, so mines laid before the layer dies outlive it. Sizes equal
  `EnemyMineScenes.pool_size_for(variant, config)` (gated).
- `MineLayer.drop_mine(variant, rest_point) -> EnemyMine`: acquires at the `Dispenser` (local (0, −38), the stern) and falls back to PROXIMITY when the pool is absent
  or exhausted. It sets **only** `arm_delay` (0.5), `eject_time` (0.3) and the life: Assault `assault_mine_life` 9.0; Open Space `open_space_mine_life` 0 (never fizzles)
  with a `ProjectileLifetime` backstop of `open_space_mine_backstop` 240 s. Trigger, warning and blast numbers are the variant scene's (a pulse mine keeps its blast of 8).
  The eject is launched at `2d / (eject_time − one tick)` so the mine comes to rest on the point (within 4 px).
- `MineLayer._ready()` joins group `enemies` (`BaseEnemy` does not; placed `ALL` mines look for that group).
- **On a route (Phase 15 t14):** a route layer (`RouteFollower`) is suspended and lays only on a `lay` cue (`mine_layer_route_actions.gd`) through `MineLayer.drop_mine()`: `lay(variant PROXIMITY | CHAIN | PULSE | HOMING, count 0 = mines_per_pass 6, interval 0 = mine_step / lay_speed)`, mine k at cue + k × interval, resting on the dispenser where it was dropped (a HOMING mine then creeps as its scene says), with the Assault life. EMP / DRIFTING are refused. **Pool fallback:** `drop_mine()` takes a PROXIMITY mine when the variant's pool is dry (Pulse / Homing 5, Chain 6), so a default 6-mine `lay(PULSE)` gives 5 PULSE then 1 PROXIMITY, the same every run. The hatch eases open over `hatch_seconds` while it lays and closed after (snapped shut on cancel); light ARMED while it lays. The brain's live-mine cap is not applied. Nothing leaves with the hull outside the shake-free view. `ordnance_tail` 9.45 s (`EnemyMineScenes.tail_of()`, the worst variant: Assault life 9 + warning 0.25 + the longest chain delay 0.2). Gate `tests/integration/test_route_actions_ordnance.gd`.

## Art, hatch and wake

- **Hull:** `assault/assets/sprites/enemies/mine_layer.png`, 96 × 96, PixelLab `create_map_object` (`view: "high top-down"`), nose-down so the `Sprite2D` has no
  rotation (`sprite_forward_angle` stays the default `PI/2`). A wide shield-shaped dark hull with a red edge stripe and a full-width rack across the stern (top of the
  image), where the `Dispenser` sits. No painted glow or flame. Picked from four candidates (a narrow dart, a pointed arrow, a manta shape and this one); the others
  read as a fighter or came back nose-up.
- **Hatch:** `Hatch` (`Sprite2D`, `mine_layer_hatch.png`) at local (0, −34) over the rack, scaled (0.92, 0.55). `MineLayer.set_hatch_open(0..1)` sets its `scale.y` to
  `closed × max(1 − open, 0.001)` (a zero scale is not a valid transform, so tests compare with a tolerance); `hatch_open()` reads the value back. The brain eases it
  toward 1 during LAY and toward 0 otherwise over `hatch_seconds` 0.25 (`_ease_hatch()`, at the end of every `tick()`). A route layer opens it while a `lay` cue runs.
- **Wake:** `MineWake` (`mine_wake.gd`, a code-built `Line2D`, no texture) is added to the layer's parent container when LAY starts (`brain.wake`). It appends the
  Dispenser's global position every 12 px (several points when one tick covers more, so a 24 px stretch always has two), width 3, dark red to transparent, alpha 0.45.
  Leaving LAY calls `finish()`; it then fades `modulate.a` over `wake_fade` 2.5 s on its own clock and frees itself (`RailTrail`'s precedent: no `Timer`, no
  `create_timer`). It outlives a dead layer: a freed Dispenser ends the following by itself.

## Placement

- **Level 1:** two route spawns of `level_1_layout.tscn`: brain suspended, mines laid on `lay` cues. Neither sits in an
  `ENEMIES_CLEARED` section. Gates: `tests/integration/test_layout_lint.gd` and `test_level1_layout_play.gd`.
- **Hub:** one Mine Layer patrols `SectorHub` on a 2600 px ring at bearing −22.5° (anchor ≈ (2402, −995)), seed draw 15 (earlier seeds unchanged), idle 160 / perceive
  650 / lose 1500; its mines land in `EnemyContainer`. A placed RING `Minefield` (9 mines, radius 200, seed 7, hostility ALL) sits beside the battleground at (3300, 560),
  so the player can lure enemies into it. Clearances (printed by `test_sector_hub_patrol.gd`): field to Mine Layer group 585.6 px, to the Gatling group 775.1 px.

## Gates

`tests/integration/test_mine_layer.gd` (shell rows, t10; the "Passes" section, t11: geometry, the lead / fence / fallback / guard / spread planner rows,
the run-in crossing, LAY on its path for aligned, perpendicular and older-line arrivals, two seeded 60 s Open Space scenarios (gradual passes, clear of
older lines), the live cap, Assault's one pass and its budget deferral, the tail drop; t13: the hull's opacity, the hatch closed outside LAY / open in it / eased over 0.25 s, the wake's spacing, path offset, fade and self-free in both modes; t12: the idle radii inequalities, frame-0 IDLE, NOTICING, RETURNING (and not during LAY), the persistence scenario, Assault's expiry); the Mine Layer is in the rosters of
`test_enemy_contact_damage.gd`, `test_contact_hitbox_geometry.gd`, `test_enemy_hurtbox_geometry.gd` and `test_wreck.gd` (`_SHIP_SCENES`);
`test_config_instance_isolation.gd` finds it by its directory sweep; `test_enemy_dual_mode.gd` has the APPROACH case (it closes on its run-in point).

Spawn with `b.mine_layer().at(x, y)`. No Mine Layer (or anything else dropping persistent mines) goes in an `ENEMIES_CLEARED` section.
The hub row is in `test_sector_hub_patrol.gd` (patrol group, seed draw 15, clearance sweep including the field); the level-1
rows are the layout gates above.

## Design checklist (IDEAS §43)

**Combat verb:** Can you remember where it is unsafe?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A wide shield-shaped hull with a full-width rear rack, drawn 63 × 88 (class 80–112, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | Lays ahead of the player (`ahead_distance` 260), orbits at `standoff_range` 600 between lines. |
| 3 | Movement signature? | Flies sideways across the player's path in a zigzag or arc (`lay_speed` 170). |
| 4 | How does it attack? | `mines_per_pass` 6 a line; `collision_damage` 25 on contact; each mine's blast comes from its own scene (`test_enemy_mines.gd`). |
| 5 | Player approaches from behind? | A rear 60° cone within `tail_range` 280 drops a tail mine (`tail_drop_cooldown` 2.5, `test_mine_layer.gd`). |
| 6 | Player boosts away? | In the hub a boost re-plans a lead line (`test_ordnance_reactions.gd`); mines it laid stay. |
| 7 | Fights off-screen? | Open Space: yes, by distance alone, no camera. Assault: one pass, every mine clamped inside `view_rect()` (`view_margin` 64). |
| 8 | Retreat or reposition? | BREAK_OFF after each line (`break_seconds` 1.2), then REPOSITION; DISENGAGE after one pass in Assault (`test_assault_lays_one_pass_then_leaves_sideways` in `test_mine_layer.gd`). |
| 9 | Distinct telegraph? | Yellow before each drop, red while laying; the `Hatch` node opens over `hatch_seconds` 0.25 (`test_the_hatch_eases_over_a_quarter_second` in `test_mine_layer.gd`). |
| 10 | Does killing it change the encounter? | No more mines; the ones laid persist until triggered (Open Space) or 9 s (`assault_mine_life`). |
| 11 | Works in Open Space without camera coordinates? | Yes: a player frame from `TargetInfo` (`test_open_space_cold_start_begins_idle_and_assault_starts_in_combat` in `test_mine_layer.gd`). |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: the brain's corridor line; on a route a `lay` cue (`test_route_actions_ordnance.gd`). |
| 13 | Does its sprite communicate its state? | Yes: the `Hatch` sprite and the `MineWake` trail show laying. It smokes from 35 % health (`LowHealthSmoke`, `test_base_enemy.gd`). |
| 14 | Armour, shields, weak points? | None: `max_health` 140, one circle of r 40 (`test_the_body_hurtbox_and_contact_box_are_one_circle_of_radius_40` in `test_mine_layer.gd`). |
| 15 | Works alone? | Yes: the minefield is the threat and needs no ally (`test_a_standing_player_gets_a_fence_plan_frozen_from_a_latched_frame` in `test_mine_layer.gd`). |
| 16 | Better combined with? | A Sniper that shoots into the space it closes: the `sniper_ambush` encounter (`test_encounter_dynamic.gd`). |
| 17 | Deterministic tests? | `test_mine_layer.gd`, `test_route_actions_ordnance.gd`, `test_enemy_mines.gd`, `test_mode_compatibility.gd`. |

**Known gaps:** its mines outlive it by design (accepted). An open space attack can start outside the view with no warning (accepted: no off-screen marker is in phase 17's scope).

## Encounter lifecycle (Phase 13)

In the Open Space hub this ship is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. When the director gives the brain an `EncounterTether` it gains, on top of the hub idle above: a 2.0 s **track grace** after losing the player (it keeps chasing), a 5.0 s **search** at the last-seen point (cut short by the player re-entering `perceive_radius`: REENGAGE, a notice of `notice_time` x 0.5), a **leash** round the encounter anchor (past it the ship is LEASHED, goes home and ignores re-notice until it arrives; the group is ordered home on the tick a member enters LEASHED, and a hit re-engages members inside 0.75 x leash) and a **regroup slot**: RETURNING goes through `EnemyBrain.return_home()` -> `mover.regroup()`, so a squad spreads on a ring round its post instead of stacking. It is never despawned by the camera; only a dynamic encounter's cleanup frees it. With `tether == null` (Assault, any test that builds the brain alone) it behaves exactly as before. Gates: `tests/integration/test_encounter_lifecycle_brains.gd`, `test_encounter.gd`. Nothing here was play-tested.

## Squad reactions (Phase 14 t6, plan `docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md` §2.6)

Open Space only; with `comms == null` the brain is bit-identical. `_read_comms()` drains the inbox every tick in every phase and acts on a `PLAYER_BOOSTING` only in
**REPOSITION** (`enter_phase(APPROACH)` at once, so the planner gives the now-moving player its LEAD line) and in **APPROACH** with a frozen FENCE plan and no run-in started
(`plan_frozen` cleared, the frame un-latched, the approach clocks reset: the planner re-plans for the moving player). Never in LAY (or BREAK_OFF, DISENGAGE, calm): read there it
is dropped, so a boost posted in LAY never ends the next REPOSITION early. No new pass form is added. Gate: `tests/integration/test_ordnance_reactions.gd`. Nothing here was play-tested.

## Idle profile (Phase 14 t12, plan `docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md` §2.12)

The shipped `mine_layer_config.tres` sets **FIGURE_EIGHT**: a 1 : 2 lissajous of half-width `idle_radius` about `patrol_anchor`, capped at `max_speed`; it never lays while idle. `config.idle_profile` (an `IdleProfile.Kind`, default `RING` = the brain's own `mover.orbit(...)` line) is built lazily by `EnemyBrain.tick_idle_profile()` on the first IDLE tick (after every draw the brain makes at start, from its own `IdleProfile` rng, so the brain `rng` never moves), reset on IDLE entry and ticked only from `_tick_idle()`: NOTICING, combat and RETURNING never touch it. Open Space only (Assault has no IDLE). Reach is the ring's: within `idle_radius` + 30 px. Gate `tests/integration/test_idle_profile_families.gd` (kind from the shipped config, 60 s reach, the handover rows from two profile moments, the snapping negative control). Nothing in it was play-tested.

## Assault: route actions (Phase 15)

In an Assault level this ship flies an authored route with its brain suspended (`RouteFollower`); it acts only through cues. Actions: **lay**. `MineLayerRouteActions`; lays through `MineLayer.drop_mine()`.
Actions draw no RNG, aim when they fire and release rounds only with the hull inside the shake-free `EnemyWorld.view_rect()`. Parameters and durations come from `describe()`; see [assault_routes.md](../../../../docs/architecture/modules/assault_routes.md) -> *Cues and route actions*. Open Space is unchanged (the brain).

## Difficulty (Phase 16 t6)

`MineLayerConfig`'s maps, applied to the private copy (route layers stay Normal). Judgement numbers, not play-tested.

| Field | Easy | Normal | Hard | Very Hard |
|---|---|---|---|---|
| `pass_period_min` – `pass_period_max` (s) | 6.5–9.1 | 5.0–7.0 | 4.0–5.6 | 3.75–5.25 |
| `tail_drop_cooldown` (s) | 3.25 | 2.5 | 2.0 | 1.875 |
| `lead_horizon` (s) | 1.8 | 3.0 | 3.6 | 3.6 |
| `approach_max_seconds` (s) | 8.4 | 6.0 | 4.8 | 4.2 |

Mine timings, variant weights, counts, live caps and so the mine pools are the same at every level. At the shipped pass numbers the
line's own lead time is about 2.26 s, so `lead_horizon` binds on Easy only. Registry rule `mine_layer_lead_cycle` (all four
levels: `lose_radius` clears the lead form's farthest point). Gate `test_difficulty_specialists_b.gd`.

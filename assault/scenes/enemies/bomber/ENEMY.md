# Bomber — area-denial bomb-dropper

**Status:** Implemented

The Bomber is a wide, slow, easy-to-hit ship that flies straight lines over you and leaves gravity bombs, pursuit bombs or a wall of mines behind. Do not let it settle in one lane: shoot down what it leaves, or leave the lane before the drop.

**Concepts:** [bombs](../../projectiles/enemy_ordnance/BOMBS.md) · [mines](../../projectiles/enemy_ordnance/mines/MINES.md) · [encounters](../../../../docs/game/systems/encounters.md) · [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) · [enemy routes](../../../../docs/game/systems/enemy_routes.md) · [squads](../../../../docs/game/systems/squads.md) · [difficulty](../../../../docs/game/systems/difficulty.md) · [attack warnings](../../../../docs/game/systems/attack_warnings.md) · [scoring](../../../../docs/game/systems/scoring.md#base-points)

**On this page:** [Design](#design) · [Design checklist](#design-checklist) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Behaviour

The Bomber works in runs. It picks one kind of ordnance, flies a curved lead-in so that it arrives on a straight line, then flies that line slowly and drops its load along it. After the run it turns away from you and, in the hub, circles at a distance before it tries again.

- **What it picks.** A player who flies at a medium speed gets a wall of mines laid across the track ahead of them. A faster player gets a pursuit bomb. A slower player gets a gravity bomb when the Bomber is close, and a pursuit bomb when it is far. Now and then it takes the next kind in the cycle instead, so one answer cannot be farmed.
- **Where it aims.** It predicts where you will be and aims there. The mines are placed so that the middle one is armed just before you reach it. The gravity and pursuit bombs use a shorter look-ahead. When you are nearly still, it aims at you.
- **The run.** The mines are laid in a short row bowed toward you. The gravity bomb is dropped when the aim point is a little ahead along the line, in the direction the Bomber is flying. The pursuit bomb is launched at the aim point from the middle of a line that passes beside it, so the Bomber never flies over you. Anything not dropped when the line ends goes at the end.
- **Escape.** After the run the Bomber turns away from you and flies off for a short time.
- **Repositioning (Open Space).** It circles at a distance for a moment, then plans the next approach.
- **What it leaves.** Bombs and mines it dropped stay when it dies ([bombs](../../projectiles/enemy_ordnance/BOMBS.md), [mines](../../projectiles/enemy_ordnance/mines/MINES.md)).

### Telegraphs

About half a second before the run begins, the two wing bays open and its light turns yellow. Through the run the bays stay open and the light is red. In every other part of its cycle the bays are closed and the light is off. An EMP outside the run closes the bays and puts the light out; in a run both stay. The light colours are on [attack warnings](../../../../docs/game/systems/attack_warnings.md#colours). The bay warning only shows: the path, the drops and its random draws do not change with it.

Each bomb has its own warning. The gravity bomb blinks after you have set it off; the pursuit bomb does not ([bombs](../../projectiles/enemy_ordnance/BOMBS.md)).

### Counterplay

It is a slow, wide target and every bomb it drops can be shot down. Shoot the Bomber on its run, shoot the bombs, or leave the lane when the bay opens. Boosting away makes it lay a mine wall across the route you flew, so a boost is not free. It has no rear defence: a player behind it is safe.

### Assault and Open Space

- **Open Space:** it patrols a ring round a post until you come close, notices you, fights in runs and repositions between them. If you leave far enough it goes home. It never breaks off a run: a run always finishes and the escape follows it. Where the patrol stands is on the [hub map](../../../../docs/architecture/modules/open_space.md#patrols).
- **Assault:** it makes one run per life, then disengages. The bombing line is cut so that every drop lands inside the corridor. A mission's Bomber flies a drawn route and drops only on cues ([enemy routes](../../../../docs/game/systems/enemy_routes.md)); every drop cue needs a bay cue a moment before it, and nothing leaves while the hull is outside the shake-free view.

### Difficulty

The level changes how often it re-plans, how long it keeps trying one approach, how quickly it comes back, how short its run cycle is and how far ahead of you it aims. The bomb and mine timings and guidance are the same at every level; only the pools grow with the shorter run cycle. A route Bomber plays as Normal. The shared rule is on [difficulty](../../../../docs/game/systems/difficulty.md).

## Design checklist

**Combat verb:** Will you leave this lane before the drop?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A wide hull, drawn 102 × 42 (class 88–120, `test_sprite_readability.gd`), with two bay doors over its hatches (the `BayOpen` node). |
| 2 | Preferred combat distance? | It flies its line over the player: a GRAVITY run is chosen inside `gravity_range` 420, the pursuit bomb launches from 300 px abeam (`pursuit_launch_range`). |
| 3 | Movement signature? | Slow lead-in, a straight bombing run at `run_speed` 170, then an escape turn (`escape_time` 1.6). |
| 4 | How does it attack? | 3–5 mines across the retreat route, a gravity bomb or a pursuit bomb, all persistent and shootable (`test_enemy_ordnance.gd`). |
| 5 | Player approaches from behind? | Weak: no rear defence; it only turns (`max_turn_rate` 1.6) and drops along its run. |
| 6 | Player boosts away? | A speed of 150–440 px/s forces a mine wall ahead of the player (`mine_speed_min` / `max`, `test_bomber.gd`); in the hub a boost re-chooses MINE (`test_ordnance_reactions.gd`). |
| 7 | Fights off-screen? | Open Space: yes, by distance alone, no camera. Assault: runs are clipped into `inner_rect()` shrunk by `drop_margin` 64. |
| 8 | Retreat or reposition? | ESCAPE after every run; REPOSITION in the hub, DISENGAGE after one run in Assault (`engage_seconds` 8). |
| 9 | Distinct telegraph? | Bay doors open and yellow up to `bay_open_seconds` 0.5 before the run, red during it (`test_bomber.gd`). |
| 10 | Does killing it change the encounter? | It stops new drops; what it already dropped stays (`persist_after_owner_death`). |
| 11 | Works in Open Space without camera coordinates? | Yes: prediction from `TargetInfo`, world-space patrol anchor (`test_open_space_cold_start_begins_idle_and_assault_starts_in_combat` in `test_bomber.gd`). |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: the brain's Assault lines are clipped to the corridor; on a route `bay`, `mines`, `gravity_bomb` and `pursuit_bomb` cues (`test_route_actions_ordnance.gd`). |
| 13 | Does its sprite communicate its state? | Yes: the `BayOpen` sprite shows armed, with the light; no other hull state. It smokes from 35 % health (`LowHealthSmoke`, `test_base_enemy.gd`). |
| 14 | Armour, shields, weak points? | None: `max_health` 150; the one rectangle `CollisionShape2D` covers the wings (`test_the_body_is_one_rectangle_shared_by_the_hurtbox_and_the_contact_hitbox` in `test_bomber.gd`). |
| 15 | Works alone? | Yes: the run and the persistent ordnance need no ally (`test_a_hub_bomber_stays_in_combat_through_a_full_cycle` in `test_bomber.gd`). |
| 16 | Better combined with? | Fighters (`bomber_fighters`, `strike_group`): they take the far side of its run (`test_fighter_reactions.gd`). |
| 17 | Deterministic tests? | `test_bomber.gd`, `test_route_actions_ordnance.gd`, `test_enemy_ordnance.gd`, `test_mode_compatibility.gd`. |

**Known gaps:** no rear defence (accepted: it is the slow target); an AI bomber already on its line at its first APPROACH tick, one whose re-chosen line lands under it (`approach_cap`), and a route bay warning cut by an EMP, drop with less than 0.25 s of yellow (accepted: fixing either would delay a drop). Its gravity and pursuit bombs pass through wrecks, so a wreck is no cover from them ([wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md#what-each-kind-of-cover-blocks)); its mines and bombs have no difficulty of their own (their timings are fairness-bound). An open space attack can start outside the view with no warning (accepted: there is no off-screen marker).

## Stats

| Property | Value | Setting |
|---|---|---|
| Health | 150 (the `.tscn` Health node is overwritten in `_ready()`) | `max_health` in `bomber_config.tres` |
| Contact damage | 35 | `collision_damage` in `bomber_config.tres`; `ContactHitBox.damage` in `bomber.tscn` |
| Body | one 96 × 44 rectangle, shared by the body, `HurtBox` and `ContactHitBox` (the wings are shootable) | `bomber.tscn` `RectangleShape2D` |
| Sprite | `bomber.png`, 104 × 56, drawn nose-up in the file (the scene rotates the `Sprite2D` by π so it flies nose-down); dark hull, cool edge light, red spine stripe, visible bomb-bay hatches | `bomber.tscn` |
| Bay overlay | `BayOpen` (`bomber_bay_open.png`, the same 104 × 56 canvas, over the hatches): two open 16 × 10 wing bays with an amber lit rim and ordnance noses; hidden unless something is about to drop | `bomber.tscn` |
| Threat cost | 4 | `threat_cost` in `bomber_config.tres` |
| Hazard avoidance / margin / resistance | 0.6 / 70 / 0.4 | `hazard_avoidance`, `hazard_margin`, `hazard_resistance` in `bomber_config.tres` |
| Wreck chance / size / explosive chance | 0.6 / 2 / 0.5 | `wreck_chance`, `wreck_size`, `explosive_wreck_chance` in `bomber_config.tres` |
| Transit speed, acceleration, turn rate | 240, 260, 1.6 rad/s | `max_speed`, `acceleration`, `max_turn_rate` |
| Bombing run speed | 170 | `run_speed` |
| Escape | turns at 1.4 rad/s, up to 220 px/s, for 1.6 s | `escape_turn_rate`, `escape_speed`, `escape_time` |
| Assault exit speed | 260 | `exit_speed` |
| Velocity average, below which it aims at you | time constant 0.3 s; 40 px/s | `velocity_smoothing`, `min_lead_speed` |
| Mine wall lead | up to 3.0 s; the middle mine armed 0.4 s before you reach its edge | `mine_horizon`, `wall_margin` |
| Choice | mines for a player at 150–440 px/s; gravity bomb inside 420 px; chance 0.2 of taking the next kind | `mine_speed_min`, `mine_speed_max`, `gravity_range`, `choice_jitter` |
| Bombing line | length 360; lead-in angle 35°; kept 64 px inside the corridor (Assault) | `run_length`, `approach_angle`, `drop_margin` |
| Bay warning | opens 0.5 s before the run (not a difficulty lever) | `bay_open_seconds` |
| Gravity bomb release | when the aim point is 120 px ahead along the run | `gravity_release_lead` |
| Pursuit bomb launch | 300 px to the side of the aim point | `pursuit_launch_range` |
| Mines per run, spacing, bow | 3–5, 70 px apart, bowed up to 30 px toward you | `mines_per_run_min`, `max_mines_per_run`, `mine_spacing`, `arc_depth` |
| Engagement | Assault: 8 s before it disengages; Open Space: orbit at 520 px for 1.0–1.8 s | `engage_seconds`, `standoff`, `reposition_min`, `reposition_max` |
| Hub patrol | notices you inside 650 px; loses you beyond 1700 px; notice time 0.35 s | `perceive_radius`, `lose_radius`, `notice_time` |
| Idle | ring of radius 150 at 0.5 rad/s; the shipped config sets LOOP | `idle_radius`, `idle_speed`, `idle_profile` in `bomber_config.tres` |
| Pools | 4 gravity bombs, 10 mines, 4 pursuit bombs | `pool_size` of `GravityBombPool`, `MinePool`, `PursuitBombPool` in `bomber.tscn` |

Set by the Bomber at the drop. These config fields overwrite the ordnance scene's values when `Bomber.drop()` takes a bomb from its pool; the shipped numbers equal the scene's. The bombs' own values are on [BOMBS.md](../../projectiles/enemy_ordnance/BOMBS.md).

| Ordnance | Value | Setting |
|---|---|---|
| Gravity bomb | launch speed 120; arms after 0.3 s; warning 1.0 s; watch radius 80; blast radius 48, damage 40 | `gravity_bomb_speed`, `gravity_bomb_arm_delay`, `gravity_bomb_fuse`, `trigger_radius`, `gravity_blast_radius`, `gravity_blast_damage` |
| Pursuit bomb | launch speed 90; steers 1.5 s at 1.2 rad/s, aiming 0.6 s ahead; final speed 380; watch radius 48; blast radius 40, damage 30 | `pursuit_launch_speed`, `pursuit_steer_window`, `pursuit_turn_rate`, `pursuit_lead`, `pursuit_final_speed`, `pursuit_trigger_radius`, `pursuit_blast_radius`, `pursuit_blast_damage` |
| Mine | ejected at 160 px/s, decaying over 0.3 s; arms after 0.5 s; warning 0.25 s; life 8 s, then it fizzles with no blast (backstop 10 s, `ProjectileLifetime` of `mine.tscn`); watch radius 80; blast radius 48, damage 30 | `mine_eject_speed`, `mine_eject_time`, `mine_arm_delay`, `mine_warning`, `mine_life`, `trigger_radius`, `mine_blast_radius`, `mine_blast_damage` |
| Shortest time between two runs | 4.0 s (sizes the pools) | `min_run_period` |

Difficulty values (`BomberConfig.DIFFICULTY_LEVERS`; judgement numbers, not play-tested):

| Property | Easy | Normal | Hard | Very Hard | Setting |
|---|---|---|---|---|---|
| Re-plan interval (s) | 0.35 | 0.25 | 0.2 | 0.175 | `replan_interval` |
| Approach cap (s) | 8.4 | 6.0 | 4.8 | 4.2 | `approach_cap` |
| Reposition time (s) | 1.4–2.52 | 1.0–1.8 | 0.8–1.44 | 0.7–1.26 | `reposition_min`, `reposition_max` |
| Shortest run period (s) | 5.6 | 4.0 | 3.2 | 2.8 | `min_run_period` |
| Aim lead factor (ceiling 1.0) | 0.36 | 0.6 | 0.72 | 0.72 | `lead_factor` |
| Aim horizon (s) | 0.72 | 1.2 | 1.44 | 1.44 | `horizon` |
| Mine pool | 10 | 10 | 15 | 15 | `Bomber.difficulty_pool_sizes()` |
| Gravity bomb pool | 4 | 4 | 5 | 6 | `Bomber.difficulty_pool_sizes()` |
| Pursuit bomb pool | 4 | 4 | 4 | 4 | `Bomber.difficulty_pool_sizes()` |

## Implementation

### Scene

`bomber.tscn`, root script `Bomber` (`bomber.gd`), config `bomber_config.tres` (a flat `BomberConfig`). Children: the body, `HurtBox` and `ContactHitBox` sharing one rectangle, `EnemyMover`, `Brain`, `StateLight`, `BayOpen` (only `Bomber.set_bay_open()` writes it; closed on `suspend_ai()`) and three pools, `GravityBombPool`, `MinePool` and `PursuitBombPool`, direct children of the root with `persist_after_owner_death = true`.

`Bomber.drop(kind, dir, speed, target_point)` takes ordnance from the pool of its kind, writes the Bomber's config over the ordnance's trigger and blast (see the second table under Stats) and calls `launch()`. It returns null when the pool is exhausted. A bomb or mine already dropped outlives the bomber. What a bomb is, and the pools' contract: [BOMBS.md](../../projectiles/enemy_ordnance/BOMBS.md).

Pool sizes: `Bomber.difficulty_pool_sizes()` returns the three sizes. The mine pool follows `EnemyOrdnanceScenes.pool_size_for()` (`max_mines_per_run × ceil(mine_life / min_run_period)`). Each bomb pool follows `Bomber._bomb_pool_size()`: the larger of 4 and `ceil(max_time / min_run_period)` of its bomb scene. At the shipped numbers that is 4 / 10 / 4, the scene's sizes (gated by `test_bomber.gd`). A shorter run period grows the pools only.

### Brain and phases

`BomberBrain` (`Phase { APPROACH, RUN, ESCAPE, REPOSITION, DISENGAGE }`, `enter_phase()` seam).

- **Prediction:** `v̄`, an EMA of the player's velocity (τ `velocity_smoothing` 0.3 s, seeded from the first sample). The mine wall uses an **undamped** lead on the bomber's own timeline, `P̂ = P + v̄ (t_approach_left + min(c, mine_horizon))`, `c = (run_length / 2) / run_speed + mine_arm_delay + wall_margin + (trigger_radius + arc_depth) / |v̄|`, so the middle mine is armed `wall_margin` before the player reaches its trigger edge. Gravity / pursuit aim with the damped lead `P + v̄ · lead_factor · min(horizon, d / run_speed)`. Below `min_lead_speed` the aim is P.
- **Choice** (start of each APPROACH): `|v̄| > mine_speed_max` → PURSUIT; `≥ mine_speed_min` → MINE; else `d < gravity_range` → GRAVITY; else PURSUIT; `choice_jitter` takes the next in the cycle MINE → GRAVITY → PURSUIT. `approach_cap` (6 s) also moves to the next kind.
- **Bombing line:** MINE — centred on P̂, perpendicular to `v̄`, starting on the bomber's side of the player's track. GRAVITY — the bearing to P̂ turned up to `approach_angle` (35°), over P̂ at run coordinate `L / 2 + gravity_release_lead`. PURSUIT — the same angled line, but P̂ is abeam its end, `pursuit_launch_range` (300) to the side. The angled line takes the side with the shorter lead-in and narrows its angle until the lead-in has no loop (close in, a near-direct pass). Assault: the anchor is clamped into `inner_rect().grow(-drop_margin)`, the line clipped and slid to fit, and every rest point clamped (`wall_clamped()`).
- **APPROACH:** a Dubins lead-in (radius = what the mover can hold at `max_speed`, ≈ 244 px) arriving on the line, re-planned from a fresh prediction every `replan_interval`; the mine wall's arrival time is the earliest one the lead-in can be flown in. The last stretch pursues the line itself. RUN entry: ≤ 32 px off, ≤ 12° off, before the middle.
- **Bay warning:** in APPROACH, once the line's start is at most `bay_open_seconds` (0.5 s; not a difficulty lever) away — `_time_to_start()` in the capture stretch, the lead-in's planned time less the time since that replan before it — the bay opens and the light turns CHARGING (yellow), until the phase changes or the line is re-chosen, or a re-plan moves the start more than `bay_open_seconds` + 0.25 (`BAY_CLOSE_MARGIN`) off; then doors and light go off and may open again. A re-plan with no feasible arrival times the flight to the wall it settled for, so that wall never reads as due. It only shows: path, drops and random draws are unchanged. The measured lead is about 0.35–0.4 s (RUN entry begins up to 32 px before the line's start). A bomber that is already on its line on its first APPROACH tick goes straight to RUN with no yellow. RUN keeps the bay open in red; every other phase is closed and unlit. **EMP** outside RUN (`on_emp_started()`): light OFF, bay closed for the window, the rule asked again on the first APPROACH tick after it. In RUN both stay (the run resumes).
- **RUN** (StateLight ARMED, `run_speed` 170, frozen line): MINE — 3–5 mines 70 px apart around where the line crosses the player's track, bowed toward the player, each released 24 px past its rest point and ejected so it stops on it; GRAVITY — one bomb when P̂ is `gravity_release_lead` (120) ahead, inheriting the heading; PURSUIT — one bomb at the midpoint, launched at P̂. Ends at the line's end (stall guard `L / run_speed + 0.25 s`); anything undropped goes then.
- **ESCAPE:** turns away from the player at `min(escape_turn_rate, acceleration / escape_speed)` for `escape_time`.
- **REPOSITION** (Open Space): orbits at `standoff` for 1.0–1.8 s, then APPROACH again.
- **Assault:** one run per life (ESCAPE → DISENGAGE). Budget expiry mid-RUN finishes the run first, then DISENGAGE.
- **Mover:** `EnemyMover` AUTO (`max_speed` 240, `acceleration` 260, `max_turn_rate` 1.6).
- **Hub idle** (Open Space only: `budget.active == false` and not `start_engaged`; Assault starts in combat and builds no `AnchorIdle`): `Phase` gains `IDLE`, `NOTICING`, `RETURNING` after `DISENGAGE` (values 5-7). `patrol_anchor` (default: the spawn position), `start_engaged` (test seam), `anchor_idle`.
  - **IDLE** orbits `patrol_anchor` on a ring of `idle_radius` (150) at `idle_speed`; it drops nothing. **NOTICING** (`notice_time` 0.35 s): stands, blinks, faces the player, then APPROACH. **RETURNING**: `arrive` at the anchor, then IDLE.
  - Radii: `perceive_radius` 650, `lose_radius` 1700. The inequality is `lose_radius >= max(standoff + escape_speed * escape_time, mine_horizon * mine_speed_max + run_length / 2) + 100` (1600), asserted from the fields.
  - **RETURNING never interrupts a RUN**: it is retried every tick, so a run always finishes and ESCAPE follows it.
  - The shipped `bomber_config.tres` sets **LOOP**: a lopsided patrol ellipse round `patrol_anchor` (aspect 1.4-2.0) at the ring's own speed, capped at `max_speed`. `config.idle_profile` (an `IdleProfile.Kind`, default `RING` = the brain's own `mover.orbit(...)` line) is built lazily by `EnemyBrain.tick_idle_profile()` on the first IDLE tick (after every draw the brain makes at start, from its own `IdleProfile` rng, so the brain `rng` never moves), reset on IDLE entry and ticked only from `_tick_idle()`: NOTICING, combat and RETURNING never touch it. Reach is the ring's: within `idle_radius` + 30 px.
- **Jammer:** a pursuit bomb is a seeker, so inside a lit jammer field it stops steering (heading, speed and steer window kept) and steers again once out ([bombs](../../projectiles/enemy_ordnance/BOMBS.md)).

### Weapons

It drops three kinds: the **gravity bomb** and the **pursuit bomb** ([BOMBS.md](../../projectiles/enemy_ordnance/BOMBS.md)) and **mines** ([MINES.md](../../projectiles/enemy_ordnance/mines/MINES.md)). It never fires the energy torpedo; only the Dreadnought's torpedo tube does. What is already dropped outlives the bomber. Its own values are on [BOMBS.md](../../projectiles/enemy_ordnance/BOMBS.md) and [MINES.md](../../projectiles/enemy_ordnance/mines/MINES.md); the fields the Bomber writes at the drop are under Stats.

### Route actions

A route bomber (`RouteFollower`) is suspended and acts only on cues ([enemy routes](../../../../docs/game/systems/enemy_routes.md)), through `bomber_route_actions.gd`, always through `Bomber.drop()`. The file declares no class. Actions: **bay, mines, gravity_bomb, pursuit_bomb**. **Every drop cue needs a `bay` cue 0.3–0.6 s before it.**

- `bay(seconds 0.5)` is the warning (doors open, light CHARGING, then back to the running action's light or OFF; during `mines` it stays ARMED) — level 1 and `bomber_cross_top.tres` put one on stop 0 (0.4 s, before `mines`) and one 0.5 s before the gravity bomb.
- `mines(count 4, spacing 0.25)` drops mine k at cue + k × spacing at the hull's position at speed 0, so it rests where it was dropped (light ARMED while it runs). It holds the bay open while it runs.
- `gravity_bomb(speed 0 = gravity_bomb_speed)` drops one along the hull's nose, a `speed` below the bomb scene's `max_distance / max_time` (112.5 px/s, `min_gravity_bomb_speed()`) raised to it, its self-detonation distance the player's distance along the nose (at least `gravity_release_lead`).
- `pursuit_bomb()` launches one at `pursuit_launch_speed` toward `aim_point(pursuit_lead)`.
- Each bomb holds the bay open 0.4 s after the drop; `cancel()` (an EMP, the route's end) closes it and switches the light off. Nothing leaves with the hull outside the shake-free view.
- `ordnance_tail`: `mines` 8.45 s (`EnemyMineScenes.tail_of()`: life 8 + the warning 0.25 + the longest chain delay 0.2, since a CHAIN mine may chain a warning mine), the bombs their `ProjectileLifetime` 16 / 10 s. Each action's parameters and durations are in `describe()` ([code](../../../../docs/architecture/modules/assault_routes.md#cues-and-route-actions)).

### Encounter use

In the Open Space hub the Bomber is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. The tether, track grace, search, leash and regroup slot are the shared rules of [encounters](../../../../docs/game/systems/encounters.md); with `tether == null` (Assault, any test that builds the brain alone) the brain behaves as without them. A notice after a search is `notice_time` × 0.5. The patrol `bomber` posts at 1700 px and 45° from the hub centre (sight 650 / 1700, leash 2500, threat 4): [encounters](../../../../docs/game/systems/encounters.md#patrols), and the hub map in [open_space.md](../../../../docs/architecture/modules/open_space.md#patrols). It is draw 11 of the hub's seeds, on `specialist_ring_radius` (1700).

Squad messages ([squads](../../../../docs/game/systems/squads.md)), Open Space only; with `comms == null` (Assault, a scene-placed bomber) the brain is bit-identical. `_read_comms()` drains the inbox every tick in every phase. A `PLAYER_BOOSTING` read in **APPROACH**, outside the capture stretch (`_capturing()` false), sets `_needs_choice` with `_forced_kind = MINE`: the next choice step takes a mine (no jitter draw) and `_replan()` lays the wall across the predicted retreat route; RUN still begins only when `_on_line()` holds. Read in any other phase (RUN, ESCAPE, REPOSITION, calm) it is consumed and dropped, so a boost posted in ESCAPE never re-chooses at APPROACH's entry (`_enter_approach()` also clears the forced kind). One `note_reaction` per 3.0 s.

### Spawning

`WaveBuilder` method `b.bomber()` ([enemy roster](../../../../docs/enemy-roster.md)). Level 1's bombers are route spawns of `level_1_layout.tscn` and drop only on cues. A Bomber is never placed in an `ENEMIES_CLEARED` section: its mines outlive it ([assault_levels.md](../../../../docs/architecture/modules/assault_levels.md)).

### Tests

- `tests/integration/test_bomber.gd`: structure, placement against P̂ and against the live player, line stand-still, choice rule, angled lines, escape, phase loop, light, edge clamp, budget deferral, the real-physics blast outcome and the WaveManager attack-in-budget row (a `WaveBuilder` bomber on a real `WaveManager` reaches RUN inside its Assault budget, one attack per life), the bay overlay, the yellow lead, identical drops with the cue off, EMP, a re-plan closing the bay, the margin, an unreachable wall.
- `tests/integration/test_route_actions_ordnance.gd`: the route actions, including `bay`; `test_level1_layout_play.gd`: the level-1 cue sweep.
- `tests/integration/test_enemy_dual_mode.gd`: the `Bomber` cases.
- `tests/integration/test_enemy_ordnance.gd`: the ordnance itself.
- `tests/integration/test_difficulty_specialists_a.gd`: the difficulty maps and pool growth.
- `tests/integration/test_ordnance_reactions.gd`: the boost reaction. `test_encounter_lifecycle_brains.gd`, `test_encounter.gd`: the encounter lifecycle. `test_idle_profile_families.gd`: the idle kind from the shipped config, 60 s reach, the handover rows from two profile moments, the snapping negative control.

### Files

```text
bomber/
├── ENEMY.md            ← this file
├── bomber.tscn
├── bomber.gd
├── bomber_brain.gd
├── bomber_route_actions.gd
└── bomber_config.gd / .tres
```

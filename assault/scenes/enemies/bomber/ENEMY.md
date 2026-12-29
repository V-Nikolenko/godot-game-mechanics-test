# Bomber — area-denial bomb-dropper

**Role:** Drops persistent ordnance (gravity bombs, proximity mines, a pursuit bomb) that forces the player to reposition.
**Fantasy / threat:** A wide, slow, easy-to-hit target — but ignore it and what it leaves behind catches you. Every piece of ordnance can be shot down.

> **Build state:** the scene, config, pools, Assault exit, the AI bombing runs, the wide top-down sprite, the bay overlay,
> the hub idle and hub patrol are built. Level 1's bombers fly routes and drop on cues.
> Plans: `docs/plans/cmufs7ele0015nm2xvag3vrwc/3-plan.md` §2.4; `docs/plans/cmuyk2qpr0089oa2xlih7xvmg/3-plan.md` (t10, with "As built").
> Known gaps: see the epic report, `docs/epics-done/cmufs7ele0015nm2xvag3vrwc/REPORT.md`.

---

## Stats

| Property | Value |
|---|---|
| HP | 150 (`bomber_config.tres`; the `.tscn` Health node is overwritten in `_ready()`) |
| Damage | 35 contact (`ContactHitBox`); ordnance blasts come from the config |
| Speed | `max_speed` 240 transit, `run_speed` 170 for the bombing run |
| Body | one 96 × 44 `RectangleShape2D`, shared by the body, `HurtBox` and `ContactHitBox` (the wings are shootable) |
| Sprite | `bomber.png`, 104×56, drawn nose-up in the file (the scene rotates the `Sprite2D` by π so it flies nose-down); dark hull, cool edge light, red spine stripe, visible bomb-bay hatches |
| Bay overlay | `BayOpen` (`bomber_bay_open.png`, the same 104×56 canvas, over the hatches): two open 16×10 wing bays with an amber lit rim and ordnance noses; hidden unless something is about to drop. Only `Bomber.set_bay_open()` writes it; closed on `suspend_ai()` |
| Scene / config | `bomber.tscn` / `bomber_config.tres` (flat `BomberConfig`) |

---

## Behaviour

- **Brain:** `BomberBrain` (`Phase { APPROACH, RUN, ESCAPE, REPOSITION, DISENGAGE }`, `enter_phase()` seam).
  - **Prediction:** `v̄`, an EMA of the player's velocity (τ `velocity_smoothing` 0.3 s, seeded from the first sample).
    The mine wall uses an **undamped** lead on the bomber's own timeline, `P̂ = P + v̄ (t_approach_left + min(c, mine_horizon))`,
    `c = (run_length / 2) / run_speed + mine_arm_delay + wall_margin + (trigger_radius + arc_depth) / |v̄|`, so the middle
    mine is armed `wall_margin` before the player reaches its trigger edge. Gravity / pursuit aim with the damped lead
    `P + v̄ · lead_factor · min(horizon, d / run_speed)`. Below `min_lead_speed` the aim is P.
  - **Choice** (start of each APPROACH): `|v̄| > mine_speed_max` → PURSUIT; `≥ mine_speed_min` → MINE; else `d < gravity_range`
    → GRAVITY; else PURSUIT; `choice_jitter` takes the next in the cycle MINE → GRAVITY → PURSUIT. `approach_cap` (6 s) also
    moves to the next kind.
  - **Bombing line:** MINE — centred on P̂, perpendicular to `v̄`, starting on the bomber's side of the player's track.
    GRAVITY — the bearing to P̂ turned up to `approach_angle` (35°), over P̂ at run coordinate `L / 2 + gravity_release_lead`.
    PURSUIT — the same angled line, but P̂ is abeam its end, `pursuit_launch_range` (300) to the side. The angled line takes
    the side with the shorter lead-in and narrows its angle until the lead-in has no loop (close in, a near-direct pass).
    Assault: the anchor is clamped into `inner_rect().grow(-drop_margin)`, the line clipped and slid to fit, and every
    rest point clamped (`wall_clamped()`).
  - **APPROACH:** a Dubins lead-in (radius = what the mover can hold at `max_speed`, ≈ 244 px) arriving on the line,
    re-planned from a fresh prediction every `replan_interval`; the mine wall's arrival time is the earliest one the
    lead-in can be flown in. The last stretch pursues the line itself. RUN entry: ≤ 32 px off, ≤ 12° off, before the middle.
  - **Bay warning** (Phase 17 t5): in APPROACH, once the line's start is at most `bay_open_seconds` (0.5 s; not a difficulty lever)
    away — `_time_to_start()` in the capture stretch, the lead-in's planned time less the time since that replan before it — the
    bay opens and the light turns CHARGING (yellow), until the phase changes or the line is re-chosen, or a re-plan moves the
    start more than `bay_open_seconds` + 0.25 (`BAY_CLOSE_MARGIN`) off; then doors and light go off and may open again. A
    re-plan with no feasible arrival times the flight to the wall it settled for, so that wall never reads as due. It only
    shows: path, drops and random draws are unchanged. The measured lead is about 0.35–0.4 s (RUN entry begins up to 32 px before
    the line's start). A bomber that is already on its line on its first APPROACH tick goes straight to RUN with no yellow.
    RUN keeps the bay open in red; every other phase is closed and unlit. **EMP** outside RUN (`on_emp_started()`): light OFF,
    bay closed for the window, the rule asked again on the first APPROACH tick after it. In RUN both stay (the run resumes).
  - **RUN** (StateLight ARMED, `run_speed` 170, frozen line): MINE — 3–5 mines 70 px apart around where the line crosses
    the player's track, bowed toward the player, each released 24 px past its rest point and ejected so it stops on it;
    GRAVITY — one bomb when P̂ is `gravity_release_lead` (120) ahead, inheriting the heading; PURSUIT — one bomb at the
    midpoint, launched at P̂. Ends at the line's end (stall guard `L / run_speed + 0.25 s`); anything undropped goes then.
  - **ESCAPE:** turns away from the player at `min(escape_turn_rate, acceleration / escape_speed)` for `escape_time`.
  - **REPOSITION** (Open Space): orbits at `standoff` for 1.0–1.8 s, then APPROACH again.
  - **Assault:** one run per life (ESCAPE → DISENGAGE). Budget expiry mid-RUN finishes the run first, then DISENGAGE.
- **Mover:** `EnemyMover` AUTO (`max_speed` 240, `acceleration` 260, `max_turn_rate` 1.6).
- **Jammer (Phase 19):** a pursuit bomb is a seeker, so inside a lit jammer field it stops steering (heading, speed and steer window kept) and steers again once out.
- **Ordnance:** `Bomber.drop(kind, dir, speed, target_point)` takes it from `GravityBombPool` / `MinePool` / `PursuitBombPool`, root children with `persist_after_owner_death = true`, so a bomb or mine already dropped outlives the bomber. Pool sizes (4 / 10 / 4) follow `EnemyOrdnanceScenes.pool_size_for()` (gated by `test_bomber.gd`).
- **What a bomb is:** `EnemyOrdnance` (see [assault.md](../../../../docs/architecture/modules/assault.md) → *Projectiles & bullet pool*), not a ship and not an `EnemyBullet`: never in `enemies`, never scored. One player bullet or rocket defuses any of it (a pop, no blast; see [projectiles](../../../../docs/game/systems/projectiles.md)). A set-off bomb blinks for its `warning_time`, then blasts. **Gravity bomb:** flies straight at its launch speed and ends at 16 s / 1800 px. **Mine:** ejected for 0.3 s, then stationary; fizzles (no blast) at `mine_life`, with a 10 s backstop. **Pursuit bomb:** steers at `turn_rate` for `steer_window`, then freezes its heading and accelerates; ends at 10 s / 2400 px.
- **On a route (Phase 15 t14):** a route bomber (`RouteFollower`) is suspended and drops ordnance only on a cue (`bomber_route_actions.gd`), always through `Bomber.drop()`. **Every drop cue needs a `bay` cue 0.3–0.6 s before it.** `bay(seconds 0.5)` is the warning (doors open, light CHARGING, then back to the running action's light or OFF; during `mines` it stays ARMED) — level 1 and `bomber_cross_top.tres` put one on stop 0 (0.4 s, before `mines`) and one 0.5 s before the gravity bomb; `mines` holds the bay open while it runs and each bomb holds it 0.4 s after the drop; `cancel()` (an EMP, the route's end) closes it and switches the light off; `mines(count 4, spacing 0.25)` drops mine k at cue + k × spacing at the hull's position at speed 0, so it rests where it was dropped (light ARMED while it runs); `gravity_bomb(speed 0 = gravity_bomb_speed)` drops one along the hull's nose, a `speed` below the bomb scene's `max_distance / max_time` (112.5 px/s, `min_gravity_bomb_speed()`) raised to it, its self-detonation distance the player's distance along the nose (at least `gravity_release_lead`); `pursuit_bomb()` launches one at `pursuit_launch_speed` toward `aim_point(pursuit_lead)`. Nothing leaves with the hull outside the shake-free view. `ordnance_tail`: `mines` 8.45 s (`EnemyMineScenes.tail_of()`: life 8 + the warning 0.25 + the longest chain delay 0.2, since a CHAIN mine may chain a warning mine), the bombs their `ProjectileLifetime` 16 / 10 s. Gate `tests/integration/test_route_actions_ordnance.gd`.
- **Death / scoring:** `BaseEnemy` emits `died`, awards `score_value` 80.

---

## Difficulty (Phase 16 t5)

`BomberConfig`'s maps, applied to the private copy (route bombers stay Normal). Judgement numbers, not play-tested.

| Field | Easy | Normal | Hard | Very Hard |
|---|---|---|---|---|
| `replan_interval` / `approach_cap` (s) | 0.35 / 8.4 | 0.25 / 6.0 | 0.2 / 4.8 | 0.175 / 4.2 |
| `reposition_min` – `reposition_max` (s) | 1.4–2.52 | 1.0–1.8 | 0.8–1.44 | 0.7–1.26 |
| `min_run_period` (s) | 5.6 | 4.0 | 3.2 | 2.8 |
| `lead_factor` (ceiling 1.0) / `horizon` (s) | 0.36 / 0.72 | 0.6 / 1.2 | 0.72 / 1.44 | 0.72 / 1.44 |

`lead_factor` / `horizon` move the gravity / pursuit aim point; the mine wall's lead is made of mine timings, which (with every bomb
timing and guidance) are the same at every level. Pools grow with the shorter run period (`Bomber.difficulty_pool_sizes()`): mines
10 → 15 on Hard / Very Hard, gravity bombs 4 → 5 / 6, pursuit bombs stay 4. Gate `test_difficulty_specialists_a.gd`.

---

## Hub idle (t19)

Open Space only (`budget.active == false` and not `start_engaged`); Assault starts in combat and builds no `AnchorIdle`.
- `Phase` gains `IDLE`, `NOTICING`, `RETURNING` after `DISENGAGE` (values 5-7). `patrol_anchor` (default: the spawn
  position), `start_engaged` (test seam), `anchor_idle`.
- **IDLE** orbits `patrol_anchor` on a ring of `idle_radius` (150) at `idle_speed`; it drops nothing. **NOTICING**
  (`notice_time` 0.35 s): stands, blinks, faces the player, then APPROACH. **RETURNING**: `arrive` at the anchor, then IDLE.
- Radii: `perceive_radius` 650, `lose_radius` 1700. The §2.10 inequality is `lose_radius >= max(standoff +
  escape_speed * escape_time, mine_horizon * mine_speed_max + run_length / 2) + 100` (1600), asserted from the fields.
- **RETURNING never interrupts a RUN**: it is retried every tick, so a run always finishes and ESCAPE follows it.

## Spawn notes

- WaveBuilder method: `b.bomber()` — see `docs/enemy-roster.md`. Level 1's bombers are route spawns of `level_1_layout.tscn` and drop only on cues.

## Tests

`tests/integration/test_bomber.gd` (t9 structure; t10 placement against P̂ and against the live player, line stand-still, choice rule, angled lines, escape, phase loop, light, edge clamp, budget deferral, the real-physics blast outcome and the WaveManager attack-in-budget row, where a `WaveBuilder` bomber on a real `WaveManager` reaches RUN inside its Assault budget, one attack per life; Phase 17 t5: the bay overlay, the yellow lead, identical drops with the cue off, EMP; Phase 20 t6: a re-plan closes the bay, the margin, an unreachable wall); the route `bay` rows in `test_route_actions_ordnance.gd` and the level-1 cue sweep in `test_level1_layout_play.gd`; the `Bomber` cases in `test_enemy_dual_mode.gd`; the ordnance itself in `test_enemy_ordnance.gd`.

---

## Files

```
bomber/
├── ENEMY.md            ← this file
├── bomber.tscn
├── bomber.gd
├── bomber_brain.gd
├── bomber_route_actions.gd
└── bomber_config.gd / .tres
```

## Design checklist (IDEAS §43)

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

**Known gaps:** no rear defence (accepted: it is the slow target); an AI bomber already on its line at its first APPROACH tick, one whose re-chosen line lands under it (`approach_cap`), and a route bay warning cut by an EMP, drop with less than 0.25 s of yellow (accepted: fixing either would delay a drop). Its gravity and pursuit bombs pass through wrecks, so a wreck is no cover from them (Phase 19, recorded there); its mines and bombs have no difficulty of their own (declined in Phase 20: their timings are fairness-bound). An open space attack can start outside the view with no warning (accepted: no off-screen marker is in phase 17's scope).

## Encounter lifecycle (Phase 13)

In the Open Space hub this ship is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. When the director gives the brain an `EncounterTether` it gains, on top of the hub idle above: a 2.0 s **track grace** after losing the player (it keeps chasing), a 5.0 s **search** at the last-seen point (cut short by the player re-entering `perceive_radius`: REENGAGE, a notice of `notice_time` x 0.5), a **leash** round the encounter anchor (past it the ship is LEASHED, goes home and ignores re-notice until it arrives; the group is ordered home on the tick a member enters LEASHED, and a hit re-engages members inside 0.75 x leash) and a **regroup slot**: RETURNING goes through `EnemyBrain.return_home()` -> `mover.regroup()`, so a squad spreads on a ring round its post instead of stacking. It is never despawned by the camera; only a dynamic encounter's cleanup frees it. With `tether == null` (Assault, any test that builds the brain alone) it behaves exactly as before. Gates: `tests/integration/test_encounter_lifecycle_brains.gd`, `test_encounter.gd`. Nothing here was play-tested.

## Squad reactions (Phase 14 t6, plan `docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md` §2.6)

Open Space only; with `comms == null` (Assault, a scene-placed bomber) the brain is bit-identical. `_read_comms()` drains the inbox every tick in every phase. A
`PLAYER_BOOSTING` read in **APPROACH**, outside the capture stretch (`_capturing()` false), sets `_needs_choice` with `_forced_kind = MINE`: the next choice step takes a
mine (no jitter draw) and `_replan()` lays the wall across the predicted retreat route; RUN still begins only when `_on_line()` holds. Read in any other phase (RUN,
ESCAPE, REPOSITION, calm) it is consumed and dropped, so a boost posted in ESCAPE never re-chooses at APPROACH's entry (`_enter_approach()` also clears the forced kind).
One `note_reaction` per 3.0 s. Gate: `tests/integration/test_ordnance_reactions.gd`. Nothing here was play-tested.

## Idle profile (Phase 14 t12, plan `docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md` §2.12)

The shipped `bomber_config.tres` sets **LOOP**: a lopsided patrol ellipse round `patrol_anchor` (aspect 1.4-2.0) at the ring's own speed, capped at `max_speed`. `config.idle_profile` (an `IdleProfile.Kind`, default `RING` = the brain's own `mover.orbit(...)` line) is built lazily by `EnemyBrain.tick_idle_profile()` on the first IDLE tick (after every draw the brain makes at start, from its own `IdleProfile` rng, so the brain `rng` never moves), reset on IDLE entry and ticked only from `_tick_idle()`: NOTICING, combat and RETURNING never touch it. Open Space only (Assault has no IDLE). Reach is the ring's: within `idle_radius` + 30 px. Gate `tests/integration/test_idle_profile_families.gd` (kind from the shipped config, 60 s reach, the handover rows from two profile moments, the snapping negative control). Nothing in it was play-tested.

## Assault: route actions (Phase 15)

In an Assault level this ship flies an authored route with its brain suspended (`RouteFollower`); it acts only through cues. Actions: **bay, mines, gravity_bomb, pursuit_bomb**. `BomberRouteActions`; drops only through `Bomber.drop()`; ordnance rests where dropped.
Actions draw no RNG, aim when they fire and release rounds only with the hull inside the shake-free `EnemyWorld.view_rect()`. Parameters and durations come from `describe()`; see [assault_routes.md](../../../../docs/architecture/modules/assault_routes.md) -> *Cues and route actions*. Open Space is unchanged (the brain).

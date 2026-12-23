# Gatling Interceptor — side-on suppression gunship

**Role:** A suppression unit, not a chaser (Tier 2). It holds a side-on range of about 380 px on one flank of the
player. It fires one readable stream there, goes quiet, and swings round to the other flank for the next one.
**Fantasy / threat:** A yellow light means a stream is coming from the side. The stream is aimed at where you are
*going*. Move across it, or away from it, and the pressure stops until it comes round again.

Plan: `docs/plans/cmufs7ekv000lnm2x7nbswijy/3-plan.md` §2.6 and §2.8. Task plan, with the numbers and the one
deviation: `docs/plans/cmulwkar600c1qj2xnqykqsvo/3-plan.md`. Convergence fire for a pair is built (t11, below); hub idle (t12) is built (below).

---

## Stats

| Property | Value |
|---|---|
| HP | 70 |
| Damage | 20 contact (`collision_damage`, applied from config) / 4 per round (`round_damage`) |
| Speed | 260 px/s cruise; 140 px/s strafe while firing; 520 px/s on the Assault exit |
| Rounds | Gatling Stream (`EnemyRounds.GATLING_STREAM`): a thin red streak, 1400 px range. 240 px/s |
| Sprite | `interceptor.png`, 64x64 top-down, drawn nose-down (`sprite_forward_angle` = PI/2, the default); a `Sprite2D`, so no 180° flip. Wide wing pods and a three-barrel rotary cannon at the nose; `StateLight` at (0, 14) on the hull; steel-blue edge light on the outline (`scripts/rim-sprite.sh`, Phase 17) so it reads against space |
| Scene | `gatling_interceptor.tscn` |
| Config | `gatling_interceptor_config.tres` |

---

## Behaviour & Movement

`GatlingInterceptorBrain` decides, and `EnemyMover` (constraint AUTO: the corridor in Assault) moves. `BaseEnemy` ticks
the brain, then the mover. The brain only requests motion (the single-writer gate).

| Phase | What it does | Light |
|---|---|---|
| APPROACH | Routes to the first flank point `F`. Hands over once `F` is within `swing_in_reach` (300 px). | off |
| SWING_IN | Routes to `F` and slows into it. Within 60 px, or after `swing_in_max` (1.5 s), it moves to SPIN_UP. | **yellow** |
| SPIN_UP | `spin_up_seconds` (0.25 s). Brakes into the strafe, nose on the player. No rounds. | **yellow** |
| STREAM | One stream of `rng` 8–12 rounds, 0.09 s apart, each aimed at the player's predicted position (`accuracy` 0.8, ±0.05 rad jitter). It slides along the flank while firing. | **red** |
| COOLDOWN | `cooldown_seconds` (0.4 s), still drifting. No rounds. | off |
| REPOSITION | Flips to the other flank, brakes and swings round (never across the player). It lasts at least 1.0–1.5 s, until the new `F` is in reach, capped at 5 s. | off |
| DISENGAGE | Assault only, on budget expiry: releases the corridor, curves out of the world rect and frees itself. | off |

- **Flank point:** `F = P̂ + right(h) × side × 380`. `P̂` is the player 0.3–0.8 s ahead. `h` is the player's heading
  (`UP` in Assault).
  - In Assault, `F` sits 60 px ahead of the player and is clamped into the corridor.
  - "Side-on" means the bearing from the player stays within 90° ± 35° of `h` while the Gatling streams.
- **Sides:**
  - **First window.** Open Space: the side it is already on. Assault: the half of the corridor opposite the player's x.
  - **Every later window:** the other side.
  - **Assault exception:** if the other side's `F` would be within `min_flank_range` (220 px) horizontally of a player
    hugging a wall, it stays on the open side.
- **Swings:** the route steps round a 380 px ring, 50° at a time.
  - In Assault it goes round **ahead** of the player, through the upper corridor. It goes round behind only when the
    corridor clamp would pull the route within 220 px of a player near the top.
  - In Open Space it takes the short way.
- **Fire direction (settles the old "forward or at the player?" question):** every round is **aimed at the player's
  predicted position**. What keeps it side-on is the *movement*, not the gun. The ship's nose faces the player while it
  spins up and fires.
- **No false telegraphs:** in Assault, a window starts only with at least `swing_in_max` of the engagement budget left,
  so a yellow light is always followed by a stream.
  - A budget that runs out mid-window lets the stream finish all its rounds, and DISENGAGE starts on the tick the stream
    ends.
  - The worst case solo is 0.25 + 11 × 0.09 ≈ 1.24 s. The epic bound with a convergence pair is 2.08 s.
- **Rhythm:** a window comes about every 5.8 s, ≈ 1.7 shots/s on average. The shortest possible period is 2.28 s
  (`min_window_period()`), which sizes the pool.
  - In Assault, at `engage_seconds` 7.0, a Gatling usually gets **one** window before it leaves.
- **Route fire** (Phase 15 t11; the rail fallback stream and its `rail_*` fields are gone): `on_suspended()` starts no fire. A route
  Gatling fires only on a cue, through `GatlingRouteActions` (`gatling_interceptor_route_actions.gd`):
  `stream(rounds 10, gap 0.06, spin_up 0.25, speed = config.round_speed, aimed true)`. CHARGING light for `spin_up`, then ARMED while
  the `StreamPool` rounds leave; the aim direction is fixed at the first round (at the player when `aimed`, else the nose), each
  round alternating a fixed +3° / −3° jitter (no RNG); a round is released only while the hull centre is inside the shake-free view;
  damage `config.round_damage`; one stream at a time. The numbers are *(judgement)*. Gate `tests/integration/test_route_actions_guns.gd`.
- **Convergence fire (a squad of two or more; plan §2.6.1):** two Gatlings charge together, cross their streams at the
  player's likely next position from the *same* side, and leave the other side open. A solo Gatling, or a squad of
  one, never converges.
  - The LEAD opens the window at its SWING_IN entry (`squad.attack_window_open`, `convergence_stage[lead] = 0`) and
    rewrites `squad.convergence_point` every tick until the window closes: the player predicted
    `clamp(d / round_speed, 0.4, 0.8)` s ahead. It opens no second window while one is open (it holds in REPOSITION).
  - A FLANK within `convergence_join_range_factor × preferred_range` (570 px) of the player answers **once**, on its
    next tick, only from APPROACH, COOLDOWN or REPOSITION: it takes the LEAD's *intended* `side` (not the half its
    hull is in — after a REPOSITION flip the LEAD has not crossed yet) and swings to a flank point rotated
    `convergence_bearing_offset_deg` (40°) toward the heading. Both lights go yellow within one tick. A far FLANK, or
    one in its own SWING_IN / SPIN_UP / STREAM, skips the window and keeps its own rhythm. A REAR never joins.
  - **Rendezvous:** each participant marks itself ready (`convergence_stage` 1) when its own spin-up is over and
    streams once every participant is ready, or after `sync_wait_max` (0.75 s) of waiting. Both streams then start
    within one tick.
  - **Aim:** every round is aimed at the shared point, rotated by a ±`convergence_aim_error_deg` (3°) error drawn
    once per window, plus the usual jitter. The pattern's `aim_point` is cleared on COOLDOWN.
  - **Close:** a finished stream marks the member done (stage 2); the LEAD closes the window (point and stages
    cleared) on the first tick every key is done, i.e. the *later* COOLDOWN. A member that leaves the board (dies,
    DISENGAGE, rail) is erased. If the LEAD dies or changes, the whole board is cleared and a FLANK mid-stream
    finishes all its rounds at its own predicted point.
- **Death / scoring:** 75 points on kill.

---

## Config exports (`gatling_interceptor_config.gd`; the `.tres` sets every field)

| Group | Export | Value | Meaning |
|---|---|---|---|
| — | `max_health` / `collision_damage` / `score_value` | 70 / 20 / 75 | Legacy |
| Movement | `max_speed`, `acceleration`, `braking`, `turn_rate` | 260, 600, 900, 2.0 | Pinned: `turn_rate × max_speed ≤ acceleration` |
| Geometry | `preferred_range` | 380 | Side-on distance (px) |
| | `min_flank_range` | 220 | Assault wall exception; also how close a swing may route (px) |
| | `approach_margin` | 250 | APPROACH's close range is `preferred_range` + this (px) |
| | `swing_in_reach` | 300 | APPROACH / REPOSITION hand over once `F` is this close (px) |
| | `reposition_cap` | 5.0 | The longest APPROACH-in-range or REPOSITION (s) |
| Window | `swing_in_max`, `spin_up_seconds` | 1.5, 0.25 | s |
| | `sync_wait_max` | 0.75 | A pair's rendezvous cap (t11). Unused solo (s) |
| | `stream_rounds_min/max`, `stream_interval` | 8 / 12, 0.09 | Rounds, s |
| | `stream_strafe_speed` | 140 | px/s |
| | `cooldown_seconds`, `reposition_min/max` | 0.4, 1.0 / 1.5 | s |
| Rounds | `round_speed`, `round_damage`, `stream_spread`, `accuracy` | 240, 4, 0.05, 0.8 | The AI stream |
| Tactics | `engage_seconds`, `exit_speed` | 7.0, 520 | Assault budget (s), exit speed (px/s) |

---

## Spawn notes

- WaveBuilder method: `b.gatling_interceptor()`. See `docs/enemy-roster.md`.
- With no `.move()` it is an AI Gatling. A route Gatling (Phase 15) fires only through its `stream` cue.
- A `.formation()` or a shared `.squad(&"<id>")` makes one squad. Two Gatlings in one squad converge; a third is not
  given the REAR rule of epic §2.6.1 ("holds at `preferred_range + 200`, never fires") — it fires solo windows
  (not built; nothing places three in one squad).
- Keep it out of ENEMIES_CLEARED sections (epic plan §2.6). Its window deferral is not in the deadline formula, and
  `test_engagement_deadline.gd` *(retired in Phase 15 t20b)* has a boundary row proving a Gatling placed in one would miss the timeout.

## Level 1 (t16, epic §2.9)

deep_space's Gatling pair is `b.gatling_interceptor()` with `.squad(&"w0g")` and no `.move()` / `.free_after()`;
nothing else in level 1 spawns one. It arrives at the same moment and place as the rail pair did, then flanks inside
the corridor and leaves at `engage_seconds` (7.0 s). It sits in a `DURATION` section, so there is no deadline row for
it. The pin is `tests/integration/test_level1_fighter_spawns.gd` *(retired in Phase 15 t20b)*; the measured fire-density gate is
`test_level1_fighter_fire_density.gd` (deep_space peak 9.0 shots/s against a limit of 39.1, from 90 fighter + 20 Gatling
shots in a run). The density is **far** below the rail's: an average window is ≈ 5.8 s (≈ 1.7 shots/s) against the
legacy 11 shots/s hose.

## Design checklist (IDEAS §43)

| Question | Answer |
|---|---|
| Unique silhouette? | 64 × 64, wide wing pods and a visible three-barrel rotary cannon at the nose; wider and heavier than the Fighter, with no red stripe. |
| Preferred combat distance? | Side-on at `preferred_range` 380 px (bearing within 90° ± 35° of the player's heading). |
| Movement signature? | Holds a flank, strafes slowly (140 px/s) while firing, then swings round the player on a 380 px ring to the *other* flank. |
| How does it attack? | One pressure window at a time: spin-up 0.25 s, a stream of 8–12 Gatling Stream rounds 0.09 s apart aimed at the player's predicted point, a 0.4 s pause. |
| Player approaches from behind? | `F` is derived from the player's heading, so the flank point moves with the player; the swing routes round the ring and never across the player. In Assault `h` is always UP. |
| Player boosts away? | The flank point and prediction follow the player (`P̂` 0.3–0.8 s ahead); REPOSITION/APPROACH cap at 5 s, and the Open Space idle breaks off beyond `lose_radius` 900. Not play-tested. |
| Fights off-screen? | Open Space: by distance, no camera. Assault: confined to the corridor by the mover constraint. |
| Retreat / reposition? | REPOSITION is a built-in phase (the swing to the other flank); Assault ends in DISENGAGE. |
| Distinct telegraph? | `StateLight` yellow through SWING_IN and SPIN_UP, red while STREAMing. A yellow light is always followed by its stream. |
| Does killing it change the encounter? | A paired Gatling loses its convergence partner (the point and stages clear, the survivor finishes its stream alone); in-flight rounds vanish with the shooter. |
| Open Space without camera coordinates? | Yes (`TargetInfo`, world-space patrol anchor). |
| Same behaviour in Assault, constrained? | Yes — same brain, corridor `inner_rect()`, first side = the half opposite the player, routing round ahead of the player, an `EngagementBudget` exit that never starts a window it cannot finish. |
| Does its sprite communicate state? | Through the `StateLight` only; the barrels do not animate (a Ph17 polish item, with spin-up particles). |
| Armour, shields, weak points? | None. 70 HP. |
| Works alone? | Yes; the solo window rhythm is the baseline. |
| Better combined? | Yes: a pair crosses its streams from one side. It also layers with fighters (a different axis: sustained side pressure vs head-on bursts). |
| Deterministic tests? | Yes — seeded `rng`, `StateLight` read, `min_window_period()`; `test_gatling_interceptor.gd`, `test_gatling_convergence.gd`, `test_enemy_dual_mode.gd`. |

**Corrects the old docs:** `interceptor/ENEMY.md` and `docs/enemy-roster.md` said the Interceptor "always fires forward
(in direction of travel)". It never did on the AI path: every round is aimed at a predicted player position, and on a
rail the legacy stream was already aimed at the player (`accuracy` 0, spread ±0.08 rad).

**Known gaps:** the readability of the yellow/red light at Assault speed and the feel of one window per life in Assault
are untested by hand. The rail fallback (and its pool-starvation shape) is gone since Phase 15 t11.

---

## Tests

- `tests/integration/test_gatling_interceptor.gd`: scene and pool sizing, the window rhythm and
  cadence in both harnesses, the seed sweep (8 and 12), side-on streams, sides (first window, alternation, the wall
  exception and its boundary), the corridor-top routing and its boundary, the budget rule and the deferred DISENGAGE.
- `tests/integration/test_enemy_dual_mode.gd`: an identical APPROACH mid-corridor, and DISENGAGE in Assault only.

---

## Files

```
gatling_interceptor/
├── ENEMY.md                         ← this file
├── gatling_interceptor.tscn         (root, Sprite2D, shapes, HurtBox, Health, HitFlash, ContactHitBox,
│                                      EnemyMover, Brain, StateLight, StreamPool, Attack)
├── gatling_interceptor.gd           (config → mover / pattern / brain)
├── gatling_interceptor_brain.gd     (GatlingInterceptorBrain)
└── gatling_interceptor_config.gd / .tres
```

## Hub idle (t12, epic §2.10, X2)

Open Space only, the Fighter's shape (see `fighter/ENEMY.md`): `AnchorIdle` on `patrol_anchor`, **IDLE** (ring orbit,
`idle_radius` 150, no shots), **NOTICING** (a blink, nose on the player) within `perceive_radius` 560 (≥
`preferred_range`), then APPROACH; **RETURNING** beyond `lose_radius` 900. Phases `IDLE, NOTICING, RETURNING` are
appended after DISENGAGE. IDLE, NOTICING and RETURNING never interrupt a *window* (SWING_IN, SPIN_UP or STREAM): a
yellow light is always followed by its stream, so the change waits for COOLDOWN. Entering IDLE/RETURNING clears the
latched side, so the next fight picks its first flank afresh. Assault skips idle; `start_engaged` is the test seam.

## Encounter lifecycle (Phase 13)

In the Open Space hub this ship is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. When the director gives the brain an `EncounterTether` it gains, on top of the hub idle above: a 2.0 s **track grace** after losing the player (it keeps chasing), a 5.0 s **search** at the last-seen point (cut short by the player re-entering `perceive_radius`: REENGAGE, a notice of `notice_time` x 0.5), a **leash** round the encounter anchor (past it the ship is LEASHED, goes home and ignores re-notice until it arrives; the group is ordered home on the tick a member enters LEASHED, and a hit re-engages members inside 0.75 x leash) and a **regroup slot**: RETURNING goes through `EnemyBrain.return_home()` -> `mover.regroup()`, so a squad spreads on a ring round its post instead of stacking. It is never despawned by the camera; only a dynamic encounter's cleanup frees it. With `tether == null` (Assault, any test that builds the brain alone) it behaves exactly as before. Gates: `tests/integration/test_encounter_lifecycle_brains.gd`, `test_encounter.gd`. Nothing here was play-tested.

## Idle profile (Phase 14 t13, plan `docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md` §2.12 / §2.13)

The Fighter's (see `fighter/ENEMY.md` -> *Idle profile*): the shipped `.tres` sets `idle_profile` **LOOP**; a pair's LEAD (or a lone Gatling) loops and the other member flies **FORMATION** on it (measured within 20 px of its slot); a Carrier's hangar child flies **ESCORT** round its carrier at `escort_radius` 220 with dock legs. `RING` keeps the shared ring line. Convergence fire is untouched (combat only). Gate `tests/integration/test_idle_escort.gd`. Nothing in it was play-tested.

## Assault: route actions (Phase 15)

In an Assault level this ship flies an authored route with its brain suspended (`RouteFollower`); it acts only through cues. Actions: **stream**. `GatlingRouteActions`; a fixed stream of rounds.
Actions draw no RNG, aim when they fire and release rounds only with the hull inside the shake-free `EnemyWorld.view_rect()`. Parameters and durations come from `describe()`; see [assault.md](../../../../docs/architecture/modules/assault.md) -> *Cues and route actions*. Open Space is unchanged (the brain).

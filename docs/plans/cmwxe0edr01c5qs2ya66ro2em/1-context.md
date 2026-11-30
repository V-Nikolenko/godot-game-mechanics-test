# Context — Ph12 t1: win back ≥ 8 s of GUT time (target 10 s)

Task: `cmwxe0edr01c5qs2ya66ro2em` (epic `cmug256tc003lm52wbdoxucrr`, plan §2.15). Measured 2026-11-30 in this container, warm import cache.

## Baseline (task start, `scripts/gate-time.sh`, tree `b8f77e6`)

| Run | GUT `Time` | wall | tests / asserts | output |
|---|---|---|---|---|
| 1 | 225.198 s | 233.5 s | 3144 / 112596 | 419161 B |
| 2 | 224.444 s | 232.7 s | 3144 / 112596 | 419010 B |
| **mean** | **224.82 s** | | | |

So the floor is a two-run mean ≤ 216.82 s, the target ≤ 214.82 s. Slowest files (summed testcase time): `test_fighter_squad.gd` 45.1 s,
`test_level1_fighter_fire_density.gd` 18.3, `test_level1_heavy_spawns.gd` 6.7, `test_engagement_deadline.gd` 6.4, `test_level1_fighter_exit.gd` 5.5,
`test_level1_specialist_exit.gd` 5.1, `test_bomber.gd` 4.7, `test_wreck_spawning.gd` 4.4, `test_missile_corvette.gd` 4.2 …

## Modules and files involved

| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/enemies/fighter/fighter_brain.gd` | `FighterBrain` (1902 lines): passes, squad hold, give-way | ≈ 90 % of `test_fighter_squad.gd`'s sweep is this tick; also every fighter in `test_level1_fighter_fire_density.gd` (CPU-bound at 16×) |
| `global/enemy_ai/squad_controller.gd` | `SquadController`, the squad role board | every read (`role_of`, `member_count`, `members`, `rear_index`, …) runs `_prune()`: **9.1 calls per fighter tick** in the sweep |
| `global/enemy_ai/enemy_world.gd` | `EnemyWorld`, the one Assault-provider lookup | `projectile_world_rect()` / `view_rect()` / `cull_rect()` / `movement_constraint()` look the arena group up twice per call (`has_*` then again) |
| `global/enemy_ai/target_info.gd` | `TargetInfo.player()`, the one player resolver | builds a `get_nodes_in_group()` array per call (≈ 1 per brain tick, every AI enemy) |
| `tests/helpers/specialist_exit_probe.gd` | memoised hand-ticked DISENGAGE probe | ≈ 31 s of the suite (12 distinct keys, table below); per tick it is `BaseEnemy._physics_process` = brain + mover |
| `tests/integration/test_fighter_squad.gd` | squad intent tests; `test_members_never_come_within_two_hull_radii` = 168 layouts | 45 s; prints the figures that prove bit-identity (worst separation 69.3 / 67.4 px, player 109.3 / 121.9 px, 0 / 7 held) |
| 19 files on an 8× clock (`_SPEEDUP` / `_LIVE_SPEEDUP` / `COVER_SPEEDUP`) | real-physics rows | rule 1 candidates |
| `tests/README.md` → *Gate time* | rules 1–3, every phase's before / after | gains rule 4 and this task's table |
| `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` | phase decisions | gains `### Phase 12, built in t1` |

## Measurements

**Fighter tick** (throw-away profile: 16 of the sweep's layouts, the sweep's own spawn and hand tick, 109 551 fighter ticks; stable to ±0.1 µs run to run):
brain 40.77 µs / tick, mover 4.5 µs. Inside the brain (instrumented, so inflated by ~10 %): give-way 15 µs (`_slow_for_mates` 22 µs / call, `_slide_aside`
15 µs / call, `_mates()` 3.7 µs / call), REPOSITION 13 µs (`_derive_pass` 8 µs / call, `_tick_hold`), weapons 4.5 µs (`_try_open_burst` 2.5–3 µs / call, nearly
all of it `_in_squad()` + `_role()` before the cheap `open` test), `TargetInfo.player()` 2.6 µs, squad hint 2.2 µs. Calls per fighter tick: `_squad()` 9.9,
`SquadController._prune()` 9.1, `is_holding()` 5.6, `_in_squad()` 4.6, `_corridor()` 2.6, `_role()` 1.9, `predicted_track()` 1.2. Micro-benchmarks (100 000 calls):
`_prune()` 0.52 µs, `member_count()` 0.64, `role_of()` 0.78, `_in_squad()` 1.15, `_role()` 1.23, `_squad()` 0.43, `TargetInfo.player()` 2.24,
`EnemyWorld.projectile_world_rect()` 1.03, `EnemyWorld.arena()` 0.29, `predicted_track(_SLIDE_TIMES)` 3.3, empty GDScript call ≈ 0.07.

**Experiments (throw-away edits, same profile):** `_prune()` scan only while an outside-the-tree member is on the board → brain 37.2–38.8 µs; + one provider
lookup in `EnemyWorld` and `get_first_node_in_group` in `TargetInfo.player()` → 36.6 µs; + three give-way hoists → 35.5 µs; + the cheap `open` test first in
`_try_open_burst()` → 33.8–34.3 µs (**−17 %**). A precomputed corridor rect gave nothing (reverted). With the first three, `test_fighter_squad.gd` alone went
**45.77 → 41.10 s**, printing identical figures.

**Probes** (every `worst_disengage()` measured in a full-suite run, with the first three experiments in): heavy gunship 2.99 s, sniper 1.25, ram corridor 2.94, ram
view [700, 10] 0.48, hacker 3.33, twin drone 1.42, tender 1.87, missile corvette 4.31, support 2.75, mine layer 6.36, bomber 2.53, ram view [700, 10, 2] 0.73
= **≈ 31 s**. Per tick: corvette brain ≈ 3.7 µs + mover 2.6 µs, layer brain ≈ 6.5 µs + mover 2.6 µs; instantiate + add + free ≈ 0.37 ms a run (≈ 15 %). The
first three experiments cut the corvette / layer probes ≈ 3–4 %. The probe is near the floor of a GDScript brain + `move_and_slide()` step; rule 2 has only the
ram view overlap (0.48 s, and its runs share one world, so per-run reuse is not obviously independent).

**Rule 1 trial** (each file alone, GUT `Time`, 8× → 16×, 1 and 2 runs): `test_missile_corvette.gd` 5.77 → 4.01 / 4.04; `test_hijack_pulse.gd` 3.72 → 2.38 / 2.38;
`test_fortress_incoming_damage_paths.gd` 1.47 → 0.78 / 0.78; `test_level1_drone_exit.gd` 2.54 → 1.98 / 1.93; `test_minefield.gd` 1.70 → 1.17 / 1.14;
`test_twin_laser_drones.gd` 2.01 → 1.47 / 1.57; `test_seeking_ordnance.gd` 1.75 → 1.28 / 1.27; `test_sniper.gd` (live rows) 4.64 → 4.19 / 4.26;
`test_space_fortress.gd` 4.34 → 3.95 / 3.92; `test_armor_query.gd` 1.05 → 0.70 / 0.70; `test_laser_tender.gd` 5.64 → 5.20 / 5.34; `test_fortress_weapons.gd`
4.54 → 4.23 / 4.24; `test_sector_hub_patrol.gd` 2.46 → 2.22 / 2.13; `test_fighter.gd` (live rows) 3.01 → 2.73 / 2.75; `test_mine_layer.gd` 5.59 → 5.37 / 5.33;
`test_turret_group.gd` 0.79 → 0.66 / 0.66 — all green, **≈ 8.4 s summed**. **Red at 16×:** `test_enemy_beams.gd` `COVER_SPEEDUP` (1 failing, both runs) and
`test_laser_fence.gd` (1 failing in one of two runs). No gain: `test_emp_blast_module.gd` (0.05 s); `test_enemy_emp.gd`, `test_jamming_structure.gd` are
under 0.2 s. `test_level1_fighter_exit.gd` is known red at 16× (README rule 1).

## Existing code to reuse

| Path | What it gives us |
|---|---|
| `tests/README.md` → *Gate time* rule 1 text and the `_scale_clock()` / `_restore_clock()` pair | the 16× conversion is a one-constant change per file |
| Ph8 t1 (`DECISIONS.md` → *Phase 8, built in t1*) | the rule-4 precedent: `FighterBrain.predicted_track()` proven by printed figures + a throw-away differential |
| `FighterBrain.predicted_track(times, scale)` | already `== predicted_position(times[i] * scale)` value for value (Ph8 t1), so a table with a leading `0.0` replaces the separate `predicted_position(0.0)` call |
| `scripts/gate-time.sh`, `scripts/check-test-leaks.sh` | before / after and leak check |

## Conventions that constrain this

- Rules 1–3 of *Gate time*: never lower a tick count, duration, sample count or grid, never widen a bound, never remove an assertion.
- Rule 4 (Ph12 owner choice 8): a production speed-up must be **bit-identical**, proven by unchanged printed figures **and** a throw-away differential run with
  0 mismatches; a cache must never go stale inside a hand-ticked loop (key on identity, never on a frame counter). Not a lever: `low_processor_mode_sleep_usec`.
- Every existing suite is the regression net and stays green unchanged; tests and asserts unchanged in number.
- A row that compares against a fixed tolerance tighter than a 16× idle frame (≈ 0.26 game s) stays lower; a `LevelDirector` wall-clock wait cannot take a
  scaled clock; a row that derives an expectation from `Engine.physics_ticks_per_second` must read the saved value.
- Gate output well under 1 MiB; `scripts/check-test-leaks.sh` clean after anything that awaits.

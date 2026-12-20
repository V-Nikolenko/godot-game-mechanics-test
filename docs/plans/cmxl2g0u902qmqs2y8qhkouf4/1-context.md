# Context — Phase 14 t1: gate room by bit-identical speed-ups (README rule 4)

Task `cmxl2g0u902qmqs2y8qhkouf4` (plan key t1) of epic `cmug256ua004pm52wdvir9jd0`. The epic plan's §2.15 is the design brief: free
≥ 4 s (aim 6 s) of GUT `Time`, two-run means, only by production changes that compute exactly what they computed before, with
README rule 4's two proofs. Under 2 s after every lever → `Result: ESCALATE`.

## Baseline (measured this run, HEAD 69163cd, clean `git archive` copy)

| | run 1 | run 2 | mean |
|---|---|---|---|
| GUT `Time` (`gate-time.sh` shape) | 228.366 s | 228.255 s | **228.31 s** |
| `test_fighter_squad.gd` (junit sum) | 38.9 s | 38.6 s | 38.75 s |
| `test_level1_fighter_fire_density.gd` | 18.3 s | 18.3 s | 18.3 s |

3540 tests, 299 710 asserts, 203 scripts. Logs kept in `/tmp/t1/headrun{1,2}/` (they double as proof (a)'s two HEAD captures).

## Where the time is (measured in `/tmp` copies, never in `/workspaces`)

- **`test_fighter_squad.gd` alone:** 39.53 s (two runs). A wrapped profile of the fighter tick over 56 of its layouts
  (383 427 fighter ticks, after the first four levers): brain ≈ 33–36 µs, mover ≈ 4.5 µs per fighter tick; inside the brain
  `_give_way()` ≈ 10.5 µs (`_slow_for_mates()` 4.0, `_slide_aside()` 4.0), REPOSITION ≈ 11 µs (`_derive_pass()` 5.7 of it at 0.78
  calls per tick, `_tick_hold()` 3.2, `_fly_to_start()` 2.9), `_in_squad()` 3.45 calls per tick, `_squad()` 7.7 calls per tick.
- **The `before_all()` exit probes:** 15 probe keys, ≈ 31 s in all (setup ≈ 6.4 s: `instantiate()` + `add_child()`; ticks ≈ 22 s;
  `free()` ≈ 1.5 s). Per hand tick 3.9 µs (Heavy Gunship) to 10.2 µs (Sniper); `EnemyMover.step()` ≈ 2.7 µs of every one, and
  `move_and_slide()` only ≈ 0.4 µs of that: the rest is GDScript in `step()`.
- `EnemyWorld.projectile_world_rect()` already looks its provider up once (Phase 12 t1); the README's "looks the arena group up
  twice per call" note is stale.

## Modules and files involved

| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/enemies/fighter/fighter_brain.gd` | The Fighter's brain: passes, squad roles, the give-way (`_give_way()`, `_slide_aside()`, `_slow_for_mates()`, `_closest_on_horizon()`, `predicted_track()`), `_mates()`, `_squad()` | The 168-layout sweep's hot path; the plan's lever table names four calls in it |
| `assault/scenes/enemies/fighter/fighter.gd` | The Fighter root; holds `squad` (written by `WaveManager`, `SectorHub` / `EncounterDirector`, `CarrierHangars`, `BossReinforcements`, tests — all through the property, `set(&"squad")` or `.squad =`) and adds itself to `enemies` in `_ready()` | The only writer of what `_squad()` / `_mates()` read, so a cache can be pushed from here |
| `global/enemy_ai/squad_controller.gd` | The squad board; nine read paths call `_prune()`, whose first line returns while `_outside` is empty | Read ≈ 10× per fighter tick (`role_of`, `member_count`, `rear_index`) |
| `global/enemy_ai/enemy_mover.gd` | The single writer of motion; `step()` runs for every AI ship on every tick | ≈ 2.3 µs of GDScript per tick in every probe run and every hand-ticked fight |
| `tests/helpers/specialist_exit_probe.gd` (+ `ph8/ph9/ph10_exit_keys.gd`) | The memoised `before_all()` exit probes | They tick ships through `BaseEnemy._physics_process()` → brain + mover |
| `tests/integration/test_fighter_squad.gd` | The 168-layout sweep and 22 `_run()` traces | The file the differential (proof b) instruments, in a `/tmp` copy |
| `tests/README.md` → *Gate time* | Rules 1–4, the per-phase before / after tables | Where the figures, the levers and both proofs are recorded |
| `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` | Phase decisions | Gets "Phase 14, built in t1": saving, surplus pool, the cache contracts later code keeps |

## Existing code to reuse

| Path | What it gives us |
|---|---|
| `FighterBrain._SLIDE_CHAIN_TIMES` / `_HORIZON_TIMES` | `_HORIZON_TIMES == _SLIDE_CHAIN_TIMES.slice(1, 15)` byte for byte (checked with `var_to_bytes`): one chain track serves both readers |
| `FighterBrain.predicted_track()` (Ph12 t1) | Already the batched, value-for-value form of `predicted_position()`; the memo wraps it, never re-implements it |
| `SquadController._prune()` guard (Ph12 t1) | Its first line is `if _outside.is_empty(): return`; hoisting that test to the nine call sites is the same test, one call fewer |
| `/tmp/t1/tools/diff_instr2.js`, `run_diff2.sh`, `plines.sh` (Ph12 t1) | The differential instrumentation (SHA-256 per sweep layout, per `_run()` trace, per probe key) and the `gut.p` line extractor for proof (a) |
| `scripts/gate-time.sh` | Before / after figures and the slowest-15 list |

## Conventions that constrain this

- README rule 4: identical results for every real caller; proofs (a) printed figures vs two HEAD runs and (b) a pinned-`--fixed-fps`
  differential with A/A, A/B and a negative control the suite's asserts miss; **a cache never keyed on a frame counter**.
- No tick count, duration, sample count, start grid or bound changed; no assertion touched; same tests, same assert count.
- Single writer of motion (`test_enemy_mover_single_writer.gd`): the mover change stays inside `EnemyMover.step()`; the brain change
  writes no `velocity` / `rotation`.
- Throw-away scripts and project copies live in `/tmp` only (no stray `.uid` or test reaches the integrity gates).
- Every gate-time figure is a two-run mean.

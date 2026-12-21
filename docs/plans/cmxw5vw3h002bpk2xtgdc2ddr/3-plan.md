# t5 — Level timing runs on the physics clock

Epic plan §2.6 is the approved design; this file fixes the details it leaves open. Nothing here redesigns it.

## Problem
Today an Assault level's clock is wall / idle time: `WaveManager` triggers waves in `_process`, a delayed spawn is a `SceneTreeTimer`, the
director's waits read `Time.get_ticks_msec()` and ride `process_frame`, `Level1Director` drains its column schedule in `_process` even while the
tree is paused, and a `LaserRay` changes phase on idle-time timers and animation ends. The same level therefore spawns ships, lights columns and
ends sections on different physics ticks at different frame rates, which makes a strict, replayable level (the owner's ask) impossible. Level
lasers also kill enemies, so a route ship (which cannot dodge) dies in a column.

## Design

### WaveManager (`wave_manager.gd`)
- `_process` → `_physics_process(delta): advance(delta)`. Physics processing stays on (the cost of an empty `advance()` is a few compares); the old
  `set_process(false)` after `waves_complete` and in `load_section()` is dropped, because the pending list must keep counting after the last wave.
- `advance(delta)`: **(1)** every pending entry `time_left -= delta`; the due ones (`<= 1e-6`) spawn in list order (equal due ticks keep insertion
  order, as two timers created in order did). **(2)** `_time_elapsed += delta`; waves trigger as today. A triggered spawn with `delay > 0` is appended
  as `{ time_left = delay - (_time_elapsed - trigger), spawn }` — the trigger tick's overshoot is taken off, so the spawn lands on the first tick at
  which section time reaches `trigger + delay` (frame-rate independent), and one whose overshoot already covers the delay spawns at once. Delay 0 spawns
  at once (today's path).
- `load_section()` keeps `_pending` (today a timer outlived the load); it increments `_section_index` (starts −1; a wave registered before any
  section uses 0). `pending_count() -> int`.
- Seeds: `@export var level_seed: int = 0x5EED15`. At trigger time each expanded entry gets `rng_seed = spawn_seed(level_seed, section, wave, entry,
  slot)` (static; `hash([...]) & 0x7FFFFFFF`, 0 → 1; slot = formation slot index, 0 for a loose entry), carried in the dict so a pending spawn keeps
  its own. `_spawn_ship` calls static `stamp_seed(node, seed)` **before** `on_spawned` (explicit props win): a `Brain` child with an `rng_seed`
  property gets it, and so does the node itself if it has one. Static `member_seed(parent_seed, index)` (`hash([parent_seed, index]) & 0x7FFFFFFF`,
  0 → 1) is the forwarding rule, shared by `TurretGroup` now and by t10 / t17 / t18 later.
- `static func spawn_position(tree, design_offset, world_anchored_x := false) -> Vector2`: `cam = AssaultFrame.camera(tree)`; with none,
  `design_offset * WORLD_SCALE`; else `cam.global_position + AssaultFrame.view_offset(cam) + design_offset * WORLD_SCALE`, with the x part of the
  view offset dropped when `world_anchored_x`. `_spawn_ship` keeps "no camera → no spawn" (`AssaultFrame.has_camera(tree)`), then uses it. Reusing
  t3's `AssaultFrame` keeps one camera lookup project-wide. The six entities that remove the camera pan themselves (`TurretGroup`, `LaserFence`,
  `JammingStructure`, `Carrier`, `SpaceFortress`, `Dreadnought`) are **not** rewired: §2.6 says they "keep doing so until their routes replace
  them"; their code already reads the shake-free `EnemyWorld.view_rect()` since t3, so they agree with the helper. Logged in DECISIONS.

### LevelDirector (`level_director.gd`)
- `_process` → `_physics_process`; every `set_process(x)` → `set_physics_process(x)`.
- `_enter_tree()` / `_exit_tree()` connect / disconnect `get_tree().physics_frame` exactly where `process_frame` is today; `_on_physics_frame()` emits
  `_wait_tick` only while `can_process()` (a paused tree stops the waits, as it stops `WaveManager`); `_exit_tree()` still sets `_cancelled` and emits
  once, unconditionally.
- Waits count physics time: after each `await _wait_tick`, `elapsed += get_physics_process_delta_time()`; over at `limit - elapsed <= 1e-6`.
  `_wait_for_child_exit_or_timeout(container, poll_seconds) -> float` returns the physics time it waited (callers that ignore it are unaffected).
- `_wait_enemies_cleared()`: `elapsed` over the section's timeout; loop while the container has children **or** `wave_manager.pending_count() > 0`:
  timeout reached → today's free-all + warning, break; container empty (only pending spawns left) → wait one tick; else
  `elapsed += await _wait_for_child_exit_or_timeout(container, minf(1.0, timeout - elapsed))` — so the timeout is now tick-exact (today it could run up
  to 1 s late). Then the 0.2 s settle (`_wait_seconds`, physics time) and `_advance()`.

### Level1Director (`level_1_director.gd`)
- `_process` → `_physics_process`, `if get_tree().paused: return` first (it stays `PROCESS_MODE_ALWAYS`).
- `_spawn_laser_columns()`: `laser.physics_clock = true`, `laser.hit_mask_override = CollisionLayers.PLAYER_HURTBOX` before `add_child()`.
- `_spawn_bonus_drone()`: position `WaveManager.spawn_position(get_tree(), camera_offset / ArenaCamera.WORLD_SCALE)` (exact: ±680 / 60 halve
  exactly); "no camera → no spawn" kept.

### LaserRay (`laser_ray.gd`)
- `@export var physics_clock := false`. False: everything bit-identical (timers, animation-driven phases, idle re-hit timer).
- True: `_ready()` reads INIT / INCREASE / DISSOLVE lengths from `_template.sprite_frames` (Σ frame durations ÷ speed) and sets the re-hit
  `Timer.process_callback = TIMER_PROCESS_PHYSICS`. `start()` creates no timer, records `Engine.get_physics_frames()` and sets
  `_phase_left = warn if warn > 0 else init`. `_physics_process(delta)` (enabled only when `physics_clock`) skips the frame `start()` ran in (so a
  ray started inside a physics frame, before or after its own callback, always counts from the next tick), then `_phase_left -= delta` and, while
  `_phase_left <= 1e-6`, steps INIT → INCREASE (+increase) → IDLE (+active; `active <= 0` = never) → DISSOLVE (+dissolve) → OFF (+off, loop) / DONE
  (`queue_free`) → INIT (+warn or init, loop). Remainders carry, so each edge lands on the first tick at which the summed delta reaches it.
  `_on_animation_finished` only ends the damage flash when `physics_clock`. The IDLE entry body moves to `_enter_idle()` shared by both clocks.
  `dissolve()` keeps working (sets `_phase_left = dissolve`).
- `static func lethal_window(warn: float, active: float) -> Vector2`: `(w + inc, w + inc + active)`, `w = warn if warn > 0 else init`, lengths read
  once (static cache) from `laser_ray.tscn` through `PackedScene.get_state()` (the `BeamSprite.sprite_frames` property) — no instantiation.
- `laser_wall.tscn`: all 12 rays get `physics_clock = true` and `hit_mask_override = 128`. The race's rays are untouched.

### TurretGroup (`turret_group.gd`)
`@export var rng_seed := 0`; in `spawn_members()`, before each member's `add_child()`, `if rng_seed != 0: WaveManager.stamp_seed(member,
WaveManager.member_seed(rng_seed, i))` with `i` the slot index. 0 writes nothing (Open Space / hub, bit-identical).

### Sanctioned test / helper edits
`_process(0.0)` → `advance(0.0)` in `test_wave_squads.gd`, `test_fighter_squad.gd`, `test_spawn_camera_pan.gd` (that call only),
`test_wave_builder_formations.gd`, `test_fighter_reactions.gd` (grep), plus the comment in `test_enemy_path_mover.gd`. `level1_slice_replay.gd` and
`level1_column_replay_worker.gd` stop triggering with `wm.load_section([])` (keeps pending spawns, the old `set_process(false)` intent) — neither runs in
the gate. The three wall-clock files: comments, physics-frame awaits instead of process-frame ones where the poll must have resumed, and elapsed
measured in physics frames instead of `Time.get_ticks_msec()`; every assertion keeps its meaning.

## Build sequence
1. `tests/integration/test_level_clock.gd` (rows below); watch it fail.
2. WaveManager (advance, pending, seeds, spawn_position); sanctioned caller edits.
3. LevelDirector physics waits + pending wait; wall-clock file edits.
4. LaserRay physics_clock + lethal_window; laser_wall.tscn; Level1Director (physics, paused guard, columns, bonus drone).
5. TurretGroup forwarding.
6. Gate, leak check, gate time (interleaved before/after), docs (`updating-project-docs`), DECISIONS.

## Test plan — `tests/integration/test_level_clock.gd`
Hand-ticked rows use `dt = 1/64` (exact in binary). Real-physics rows use the scaled clock (README rule 1), step 1/60, restored in `after_each`.
1. **Trigger tick** (hand): waves at 0.5 and 0.75 trigger on ticks 32 and 48 exactly (not 31 / 47), via `advance(dt)`.
2. **Delay tick** (hand): a wave at 0.5 with a 0.25 delay: `pending_count()` 1 from tick 32, the ship spawns on tick 48; overshoot boundary: trigger
   0.49 (tick 32 overshoots by 0.01) + delay 0.25 spawns on the first tick ≥ 0.74 (tick 48), not tick 48 + 1.
3. **Pending across `load_section()`** (hand): trigger, `load_section([])` before due → still spawns on its tick, `pending_count()` back to 0.
4. **Idle frames advance nothing**: `wm.is_processing()` false, physics processing off → 5 process frames trigger nothing; `LevelDirector` /
   `Level1Director` script nodes not idle-processing either.
5. **Same spawn ticks at 4× and 16×** (real physics): a 3-wave section with delays; tick lists (physics frames since start) identical, and equal to the
   hand-computed ticks.
6. **ENEMIES_CLEARED waits for a pending spawn** (real, 16×): last wave at 0.0 with a 2.0 s delayed blank ship, container empty: no
   `section_started(1)` before the ship spawned; the test `free()`s it at a fixed tick; the next section starts after (fails without the
   `pending_count()` wait: it would start ~0.2 s in). Timeout variant: ship lives, timeout 2.5 → advances on tick `≈ (2.5 + 0.2) × 60` (±1), never
   before 2.5 s; the leftover is freed.
7. **ENEMIES_CLEARED → DURATION boundary** at 4× and 16× (real): the next section's first spawn on the same physics tick in both runs; during the wait
   the director reports `is_physics_processing() == false` (the waits end with its processing off).
8. **Paused tree** (hand): Level1Director script node + WaveManager, custom one-row schedule; tick both 60 ticks, pause (`get_tree().paused = true`
   only around the hand calls) for 128 director ticks with the WaveManager not ticked (as a paused tree would), resume: the column fires at the same
   WaveManager section time as an unpaused control.
9. **physics_clock ray** (real, 4× and 16×): warn 0.3, active 0.4; first lethal tick and first DISSOLVE tick identical at both speeds and equal to
   the ticks computed from `lethal_window(0.3, 0.4)` with the same `x -= dt, <= 1e-6` rule; a default ray's control stays timer-driven (no
   `_physics_process` running).
10. **`lethal_window()`**: warn > 0 and warn 0 (uses init) against `ray_timing()`-style lengths read from an instance.
11. **Level lasers hit only the player** (real, 16×): a director column (`_spawn_laser_columns([x], 0.0, 0.5)`) and Laser0 of `laser_wall.tscn` each
    over a player hurtbox (layer 128), a fixture enemy hurtbox (layer 512) and a real big asteroid: player damaged, enemy and asteroid not; control: a
    default ray damages the enemy fixture.
12. **Turret-group seeds** (hand, Assault harness): two spawns of `TURRET_GROUP_ASSAULT_PAIR` from WaveManagers with the same `level_seed` → identical
    member mount `_scan_offset` / `_scan_dir`; another `level_seed` → differ; a group with `rng_seed` 0 writes no member seed (brain `rng_seed` stays 0).
13. **Seeds**: stable across two managers, differ per slot of a formation, never 0.
14. **`spawn_position()`**: with `CameraShake` kicked on an `ArenaCamera`, equals the unshaken formula; plain `Camera2D` uses `offset`;
    `world_anchored_x` drops the x pan.
Plus: `test_spawn_camera_pan.gd`, `test_laser_ray_hit_mask.gd` green unchanged in meaning; `scripts/check-test-leaks.sh` clean.

## Risks
- WaveManager-spawned ships now get a fixed seed instead of a random one: a test that passed only on some random draws could flip. Mitigation: the
  gate run; a flip is a real latent flake, reported.
- `test_level_1_sequence.gd` (not sanctioned) counts process frames as budget; physics-driven DURATION 0.1 s sections need ~6 ticks each — well
  inside its 600 / 1200 frame guards.
- The 16× rows need `max_physics_steps_per_frame` scaled; the README's caveat about CPU-bound spirals does not apply to these tiny rigs.

## Out of scope
Rewiring the six pan-subtracting entities (they keep their own math, §2.6); `level1_slice_replay.gd`'s idle-time light emulation (no gate runs it;
t20b deletes it); route ships, layouts and lint (t6–t9).

## Revisions after review round 1 (4-review.md)
These override the text above where they differ.
1. **One clock rule everywhere.** Wave triggers (`trigger - _time_elapsed <= 1e-6`), the DURATION end (`duration - _section_elapsed <= 1e-6`)
   and the Level1Director schedule (`time - _section_elapsed <= 1e-6`) use the same epsilon rule as delayed spawns, waits and the ray, so two
   spawns at the same nominal time land on the same tick however they were written (30 × 1/60 sums to 0.49999999999999994). Row 5 / row 7
   compute their expected ticks with the summed-delta rule.
2. **Row 2's boundary** uses trigger 0.49 + delay 0.26 (tick 48 with the overshoot rule, 49 without), so it can fail.
3. **Regression gate for the level lasers' config:** a `PackedScene.get_state()` sweep of `laser_wall.tscn` (all 12 rays `physics_clock == true`
   and `hit_mask_override == 128`, count asserted 12) and an assertion on the director's spawned column (`physics_clock`, mask 128). Row 11 then
   sets `Laser0.warn_duration = 0` on the instance.
4. **No helper edits.** `level1_slice_replay.gd` / `level1_column_replay_worker.gd` keep `wm.set_process(false)` (now a harmless no-op; no gate runs
   them; t20b deletes them). Logged in DECISIONS.
5. **Gate-time budget (0.9 s allotment, hard 1.35 s).** Real-physics rows, game s ÷ speed-up: row 5 (section ≤ 0.45 s, 4× + 16×) ≈ 0.15 s;
   row 6 (16×, ≈ 2.7 s + ≈ 2.5 s) ≈ 0.33 s; row 7 (free at tick 5, ≈ 0.6 s game, 4× + 16×) ≈ 0.2 s; row 9 (warn 0.05, active 0.1: ≈ 0.7 s,
   4× + 16×) ≈ 0.22 s; row 11 (16×, ≈ 1.3 s) ≈ 0.1 s. Hand rows ≈ 0.05 s. Total ≈ 1.05 s of wall before per-row setup; if the measured
   after/before delta exceeds 0.9 s the 4× halves of rows 5/7/9 move to 8× first (the tick lists are the assertion, not the speed).
6. **Four unsanctioned gates now need a physics tick inside 4 idle frames:** `test_turret_group.gd:548`, `test_laser_fence.gd:631`,
   `test_laser_tender.gd:877`, `test_twin_laser_drones.gd:1035` (≈ 27 ms of idle frames against a 16.7 ms tick). Each is run 10× after the change;
   any red run ⇒ `Result: ESCALATE`, never a test edit.
7. **Row 4** asserts that none of `WaveManager`, `LevelDirector`, `level_1_director.gd` declares `_process` (`get_script_method_list()`), plus the
   live "idle notifications advance nothing" check on real `WaveManager` / `LevelDirector` nodes.
- Minor: on the ENEMIES_CLEARED timeout the pending list is **kept** (the safety net frees what is in the container; a still-pending spawn appears
  on its tick, in the next section), logged in DECISIONS. A spawn with no or a 0 `rng_seed` key writes no seed. `TurretGroup` uses a slot counter.
  Row 6 has a camera. The one-tick Level1Director/WaveManager offset after a DURATION boundary is logged in DECISIONS for t20b.

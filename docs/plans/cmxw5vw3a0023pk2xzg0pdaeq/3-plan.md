# t3 — Ships fly a drawn path exactly, fixed in the world from spawn, and leave cleanly

Epic `cmug256uq0059m52wv34kmb52` (Phase 15), plan task t3. Builds epic plan §2.4 (approved) on t2's route math. This task plan only fixes what
§2.4 leaves open (file layout, the FIXED facing convention, the stub seam t4 fills, the end-rule details, the test geometry). Context:
`1-context.md`.

## Problem

Phase 15 makes every Assault ship fly an authored route. Nothing can fly one yet: t2 gave the math (`RouteTimeline.sample(t)`), but no node
places a ship on it, anchors it to the view it appeared in, frees it when it is done, or keeps the Phase 9 EMP rule (an EMP'd ship stays
shootable). Today a railed ship hit by the player's EMP Blast is process-disabled for 5 s (unshootable, ended on an idle-frame timer), and the
enemy view rect jitters randomly while the screen shakes, so anything reading it (bosses, turret groups, brains, and now the end rule) is
non-deterministic. The player should see: a ship appear exactly where its path starts, fly it at the drawn speed regardless of how the camera
pans afterwards, freeze (still shootable) for the EMP window and resume exactly, and leave without popping out of view.

## Design

### Files
```
assault/scenes/systems/routes/assault_frame.gd     AssaultFrame (static) + enum RouteSpawnAnchor (nested, see below)
assault/scenes/systems/routes/route_follower.gd    RouteFollower extends Node
assault/scenes/systems/routes/route_timeline.gd    (edit) + exit_speed()
assault/scenes/systems/arena_camera.gd             (edit) _applied_shake, follow_offset(), shake-free enemy_view_rect()
assault/scenes/enemies/base_enemy.gd               (edit) route-driven flag, answers_emp, apply_emp guard, step_emp public
assault/scenes/enemies/carrier/carrier.gd          (edit) refresh guard
tests/integration/test_route_follower.gd           new
```
GDScript has no top-level enums, so `RouteSpawnAnchor { VIEW_AT_SPAWN, WORLD_X_VIEW_Y, WORLD }` is nested in `AssaultFrame`
(`AssaultFrame.RouteSpawnAnchor`), the t2 precedent (`EnemyRoute.RouteFace`). Append-only.

### ArenaCamera
`var _applied_shake := Vector2.ZERO`; the `_physics_process` line becomes `_applied_shake = CameraShake.get_offset(); offset = _follow_offset +
_applied_shake` (one `get_offset()` call, as today). `follow_offset() -> Vector2` returns `offset - _applied_shake`. `enemy_view_rect()` uses
`global_position + follow_offset()`. With no shake `_applied_shake` is exactly ZERO, so `offset - ZERO == offset` bit-for-bit and a test that sets
`offset` by hand still pans the rect. The zoom-early-return leaves both `offset` and `_applied_shake` untouched (still consistent).

### AssaultFrame (static)
- `view_size() -> Vector2` = (1280, 720).
- `camera(tree) -> Camera2D`: `EnemyWorld.arena(tree)` if it `is ArenaCamera` (the one group lookup stays in `EnemyWorld`), else
  `tree.root.get_camera_2d()` (a plain current camera, some tests), else null.
- `view_offset(cam) -> Vector2`: `follow_offset()` on an `ArenaCamera`, `offset` on any other `Camera2D`.
- `origin(tree, anchor) -> Vector2`: v = `cam.global_position + view_offset(cam) - view_size() / 2`; VIEW_AT_SPAWN → v; WORLD_X_VIEW_Y → (0, v.y);
  WORLD → (0, 0); no camera → ZERO. `has_camera(tree) -> bool` for the follower's one `push_error`.

### RouteFollower
Exports `route: EnemyRoute`, `anchor: AssaultFrame.RouteSpawnAnchor = VIEW_AT_SPAWN`, `origin_override := Vector2.INF`, `min_exit_speed := 120.0`
*(judgement, plan)*, `face_turn_rate := 3.0` rad/s *(judgement, plan; §2.4 names it `RouteActions.face_turn_rate`, which is t4's file: it lives
on the follower until t4, which may move it)*. Signals `route_finished()`, `cue_fired(index: int)`. Read-only `route_time()`, `origin()`,
`timeline()`, `is_exiting()`.

- **`_ready()`**: `actor = get_parent() as Node2D` (not a Node2D, or a null `route` → `push_error`, inert). `if not actor.is_node_ready(): await actor.ready`, then
  `_setup()`. `_physics_process` returns at once until `_setup()` has run.
- **`_setup()`**: a `CharacterBody2D` actor gets the suspension sequence of `EnemyPathMover` (`set_physics_process(false)`, `AIStateMachine` child
  `PROCESS_MODE_DISABLED`, `suspend_ai()` when present); duck-typed `set_route_driven(true)`; `_timeline = RouteTimeline.new(route)`; `_origin` =
  `origin_override` if finite, else `AssaultFrame.origin(tree, anchor)` (`push_error` once with no camera); resolve cue times once
  (`timeline.cue_time`); place at `origin + sample(0).position`; face per rule (PLAYER snaps toward the player at spawn, the travel heading with
  no player). Actions: `_actions` (RefCounted, null in t3) — t4 builds it via `RouteActions.script_for_script()`; t3 only writes the call sites.
- **`_physics_process(delta)`**, in this order:
  1. **EMP hold**: if the actor answers `is_emp_disrupted()` true: on the first tick of each window (flag `_emp_held`, cleared on the tick the
     window ends) call `_actions.cancel()` (when `_actions` has it), so two separate windows cancel twice and a refresh inside one window
     does not cancel again; `actor.step_emp(delta)`; if still disrupted, re-write the last position / rotation and return. The tick the
     window ends clears the flag and falls through.
  2. `_t += delta`.
  3. Exit mode (route already done): move along `_exit_dir * _exit_speed * delta`; free when the hull rect stops intersecting
     `EnemyWorld.view_rect()` or the centre leaves `EnemyWorld.projectile_world_rect()`. Exit mode returns here: no cue fires, no action
     ticks after the route is done (t4's "a cue after total_time never fires" rests on this); `route_tick()` is still called.
  4. Motion override: if `_actions` answers `motion_override()` true, write `override_position(delta)` / `override_rotation()` (clock already
     advanced, route not sampled).
  5. Otherwise sample: `global_position = _origin + s.position`, rotation per face.
  6. Cues: each resolved cue time ≥ 0 not yet fired with `time - _t <= 1e-6` emits `cue_fired(i)` (ascending time, then index). The action dispatch
     is t4's.
  7. `_actions.tick(delta)` when present; the actor's duck-typed `route_tick(delta)` when present.
  8. **Done** (`total_time() - _t <= 1e-6`, the clock rule; a one-point route has total 0): emit `route_finished` once; if the hull rect does not
     intersect the view, `queue_free()` the actor now; else enter exit mode with `_exit_dir = Vector2.from_angle(sample(total).heading)` and
     `_exit_speed = max(timeline.exit_speed(), min_exit_speed)`. `finish_route()` (public, for t4's `ends_route`) enters the same branch from the
     current position and heading at once; no cue fires after it.
- `face_angle`'s doc comment in `enemy_route.gd` is updated to "0 = nose down, PI/2 = left (the old `look_angle` convention)".
- **Facing**: TRAVEL `heading - sprite_forward_angle_of(actor)`. **FIXED**: `face_angle` is measured from nose-down, the old `look_angle`
  convention (0 = down, PI/2 = left): world heading = `PI/2 + face_angle`, rotation = `PI/2 + face_angle - sprite_forward_angle_of(actor)`, so a
  default nose-down sprite gets `rotation = face_angle` exactly as `EnemyPathMover.look_angle` did, and t2's `mirrored()` negation of
  `face_angle` is a true reflection (π − (π/2 + a) = π/2 − a). This answers t2's follow-up; logged in DECISIONS. PLAYER: target
  `(player - pos).angle() - sprite_forward`, step `clampf(angle_difference(rotation, target), ±face_turn_rate * delta)`.
- **Hull rect**: the actor's first `CollisionShape2D` child (body shape), `r = shape.get_rect()`, `s = abs(cs.global_scale)`:
  `Rect2(cs.global_position + r.position * s, r.size * s)` (rotation ignored, §2.4 "AABB × global scale"; not assumed centred); no shape → a
  zero-size rect at the actor position, tested with `has_point`.
- `RouteTimeline.exit_speed()`: the nominal speed (span / duration) of the **last stored segment that is a leg, not a hold** (zero-length legs are
  never stored, `_MIN_SPAN`, so this is the last non-zero leg; a trailing hold is skipped). 0 for fewer than two points / no leg. Nominal, not
  instantaneous: the eased speed is 0 at the end, so it cannot be read off `sample()`.

### BaseEnemy / Carrier
- `var _route_driven := false`; `set_route_driven(on: bool)`; `is_route_driven() -> bool`.
- `answers_emp()` → `is_ai_driven() or is_route_driven()`.
- `apply_emp()`: the start branch still shows `EmpStatic` and sets the window; `_mover.halt()` and `_brain.on_emp_started()` run only when
  `not _ai_suspended` (an AI-driven ship is never suspended, so its path is unchanged).
- `_step_emp` → `step_emp` (public; one caller, `_physics_process`).
- `Carrier.apply_emp()`: refresh call only `if not is_ai_suspended()`. The other overrides (fortress, dreadnought, jammer) only call `super`.

## Build sequence
1. `test_route_follower.gd` rows (below), red.
2. ArenaCamera + AssaultFrame (shake / anchor / plain-camera rows green).
3. BaseEnemy + Carrier edits (EMP routing rows).
4. RouteFollower + `exit_speed()` (all rows green); `test_emp_blast_module.gd`, `test_enemy_emp.gd`, `test_route_timeline.gd`, camera and
   enemy-world tests green.
5. Gate (`/agent/verify.sh`), `scripts/check-test-leaks.sh` (the follower awaits `ready`), gate-time pair, docs (`updating-project-docs`:
   assault.md *Enemy routes*, CLAUDE.md line, DECISIONS `### Phase 15, built in t3`).

## Test plan — `tests/integration/test_route_follower.gd`
Hand-ticked at `dt = 1/64` unless marked: the follower's own `_physics_process` is switched off (`set_physics_process(false)` after setup) and
the test calls it, so a real frame cannot add a tick. The Assault harness (`ArenaCamera` at (640, 360), its own physics off, offset set by hand)
and the fixture enemy with a body + hurtbox circle (r 16) added before `add_child`. Routes chosen so `total_time` is a multiple of 1/64.
`after_each` resets `CameraShake._trauma = 0.0` (precedent `test_open_space_boost_verb.gd`).
1. **Positions**: 3-point route with a stop; every tick for the whole route the actor is at `origin + sample(t).position` (≤ 0.01 px), and the
   row asserts it ran ≥ n ticks (n = total × 64).
2. **Anchors**: VIEW_AT_SPAWN with offset (50, −100) at spawn, then panned to (−80, 200): positions keep origin (50, −100); WORLD_X_VIEW_Y →
   (0, −100); WORLD → (0, 0).
3. **Shake at spawn**: `offset = follow + (0, 6)`, `_applied_shake = (0, 6)` → origin uses the follow offset.
4. **Shake-free view**: player off-centre, `CameraShake.add(1.0)`, `cam._physics_process(dt)` → precondition `offset != follow_offset()`
   (beyond 1e-3), `enemy_view_rect()` equals `Rect2(global_position + _follow_offset - size/2, size)` within 1e-3 per component (float32
   `(f + s) - s` is not bit-exact). Control: `offset` set by hand, no shake → `enemy_view_rect()` equals today's formula
   `Rect2(global_position + offset - size/2, size)` (`assert_eq`, bit-identical).
5. **Plain Camera2D**: a root with a current plain `Camera2D` (offset (30, 40), position (640, 360)) and no arena → origin (30, 40).
6. *(folded into row 13: brain never ticks over 300+ real ticks, `is_ai_suspended()`, `is_route_driven()`; a hand-ticked row also checks
   `tick_count == 0`.)*
7. **Facing**: TRAVEL on a rightward leg, default sprite (PI/2) → −PI/2 and with `sprite_forward_angle = -PI/2` → PI/2 (`angle_difference`
   ≤ 1e-4); FIXED `face_angle` 0.3 → 0.3 on the default sprite, and **PI + 0.3 on a nose-up fixture** (`sprite_forward_angle = -PI/2`), which
   plain `rotation = face_angle` fails; **mirror**: a FIXED 0.3 route and its `mirrored()` on a nose-right fixture (`sprite_forward_angle` 0):
   world nose `rotation + sprite_forward` of the mirrored ship is the reflection π − h of the unmirrored one. **PLAYER**: after spawn the
   player jumps to a bearing ~150° to one side; the first tick turns exactly `3/64` rad (± 1e-6) toward the shorter side (sign of
   `angle_difference`); after 2 s it points at the player.
8. **End rule**: (a) route ending at y 900 (off view): not freed after tick n−1, `route_finished` + queued after tick n (n = total × 64);
   (b) same route, camera panned +300 y: end in view → exit mode, keeps moving down at the last leg speed, freed on the tick the hull leaves
   the view; a cue at `total + 0.5` never fires while exiting; (c) camera moved with the ship each tick: freed when the centre passes
   `projectile_world_rect().end.y`; (d) hull 2 px outside the view at the end with an injected shake of (0, +6) that would bring it in: still
   freed at total time; (e) boundary: a one-point route off view frees on the first tick.
8x. **`exit_speed()` (pure)**: last leg with `speed_after` 400 → 400 (≠ `route.speed`); `ease_legs` true → the nominal last-leg speed, not 0;
   a stop on point n−2 whose last leg is zero-length → skips the trailing hold and returns the previous leg's speed; a one-point route → 0.
9. **Added before `add_child()`**: fixture with a RAMMING `ContactProfile`, follower added first → after `add_child`: `is_armed()`,
   `is_ai_suspended()`, `suspended_count == 1` (these are the guard: `contact_profile` and `_brain` are null before `BaseEnemy._ready()`), and
   the rotation equals the route's TRAVEL rotation (kept, but not counted as the guard).
10. **Non-CharacterBody actor**: a plain Node2D with `route_tick(delta)` follows the route and gets one `route_tick` per tick. A follower with a
   null route stays inert (the actor does not move).
11. **Cues and override seam**: a cue at 0.5 s emits `cue_fired(0)` on tick 32 exactly; a stub actions object with `motion_override()` true for
    ticks 10–19 puts the actor at its override position while `route_time()` still advances, then the route is sampled at the advanced time.
12. **EMP hand-ticked**: `apply_emp(1.0)` on a route fixture: brain `emp_started_count == 0`, `EmpStatic` visible, stub actions `cancel()` called
    exactly once, position / rotation / `route_time()` unchanged for ticks 1–63, route time advances on tick 64; a refresh `apply_emp` inside
    the window → still 1 cancel; a second separate window later → 2 cancels in total; control: an AI-driven fixture (no follower) answers EMP
    and its brain hears `on_emp_started()` once.
13. **EMP real module** (real physics, **16×** clock, README rule 1's light-file allowance; one tick stays 1/60 of game time):
    `EMPBlastModule.new().try_activate(player)` on a route fixture (group `enemies`, 1000 HP, slow long route): `process_mode == INHERIT`, a
    real `bullet.tscn` fired at it drops its health during the window, its position is unchanged across the window, and the first physics
    tick on which `route_time()` advances is 300 ± 1 ticks after the activation. Also asserts the brain's `tick_count == 0`,
    `is_ai_suspended()` and `is_route_driven()` over the whole run (was row 6).
14. **Carrier**: a route-driven `Carrier` whose `Brain` script is swapped (before `add_child`) for a counting subclass (precedent
    `test_enemy_emp.gd:216`): two `apply_emp` calls (5 s then 6 s) → `on_emp_started` 0 and `on_emp_refreshed` 0, window 6 s.

**Gate-time estimate (whole file):** row 13 ≈ 300 ticks at 960 ticks/s ≈ 0.35 s with spawn; row 14's Carrier instantiation ≈ 0.05–0.1 s;
the ~14 hand-ticked rows ≈ 0.01–0.02 s each ≈ 0.2 s. Total ≈ 0.6–0.7 s, within 0.6 × 1.5 = 0.9 s. Measured in step 5; if over, row 13's route
is shortened first.

## Risks
- A hidden existing row depending on shake inside `enemy_view_rect()` → stop with `Result: ESCALATE` (plan rule). None found by grep.
- Gate time (allotment 0.6 s): rows are hand-ticked except 13 (~300 ticks at 16×, README rule 1 light-file allowance; logged in DECISIONS as a deviation from §2.4's 4×).

## Out of scope
`RouteActions`, cue behaviour, `describe()`, cancellation semantics (t4); WaveManager spawning on routes (t6); deleting rail fallbacks
(per-family tasks); `EnemyPathMover` (t23).

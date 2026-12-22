# t16 — Twin-Laser pair and Laser Tender on routes (epic plan §2.17)

## Problem
In a strict Assault layout every ship flies a drawn path and acts only on cues. Today a Twin-Laser drone or a Laser Tender on a route
gets only the generic actions (`face_player`, `light`, `wait`): the pair never lights its beam and the tender never launches. The
owner wants the pair's beam drawn between two drawn paths (lit and dropped at exact moments), and the tender to launch its two drones
onto two drawn launch paths, so the attack is the same on every run.

## Design

### `TwinLaserDroneRouteActions` (`assault/scenes/enemies/twin_laser_drone/twin_laser_drone_route_actions.gd`)
Found by the naming rule (`twin_laser_drone.gd` → `twin_laser_drone_route_actions.gd`). Two actions, cued on drone **A**:

- `beam_on(partner := "")` — `partner` is B's full compiled spawn name (the `WaveManager.live_spawn()` key, lint L11 / `NAME_PARAMS`).
  - With a partner: resolve it through `live_spawn()`. If this drone has no rig yet, `TwinLaserPair.bind(actor, partner)` (no
    controller). If it already has one, it is reused only when this drone is its `drone_a`, its `drone_b` is that partner and it is
    not broken.
  - Without a partner (a tender-launched A): use the rig the launcher bound (`TwinLaserDrone.pair()`), only as its `drone_a`.
  - **Refused** (no rig change, the follower never retries): unknown / dead partner, partner is self or not a `TwinLaserDrone`,
    partner already in another rig, this drone is drone B of its rig, the rig is broken, the beam is already TELEGRAPH / ACTIVE,
    either drone out of the shake-free view (`EnemyWorld.view_rect()`: the beam's "rounds in view" rule), or either drone
    EMP-disrupted.
  - Started: `beam.start(-1.0, 0.0)` — the scene's telegraph (0.8 s), then ACTIVE **held until `beam_off`** (active 0 = held; the
    twin scene already ships `active_seconds = 0`).
- `beam_off()` — `beam.cancel()` (TELEGRAPH → OFF at once, ACTIVE → FADE over the scene's 0.15 s); refused when the beam is not
  TELEGRAPH / ACTIVE.
- **The clock:** the rig's `tick()` is never called on a route (its `is_intact()` is false for a suspended drone, so it would break
  the pair). A's `tick(delta)` calls `rig.tick_beam(delta, A)` every tick while the beam exists: endpoints = the two live drones'
  positions (the last position of a gone one), then `beam.tick(delta)` (scan, phases, drawing). A's action tick is the beam's only
  clock (plan §2.17 "the rig's only clock").
- **Collapse:** the rig's own hooks do it, unchanged: B dies or leaves the tree → `_break_for_good()` cancels the beam and A's ticks
  fade it; A dies → the beam is freed with A. A broken rig refuses every later `beam_on`.
- **EMP (Phase 9 rule: an EMP breaks the beam):** the follower cancels A's actions at the start of A's own window; a partner that
  `is_emp_disrupted()` while the beam is TELEGRAPH / ACTIVE makes A's next tick cancel it the same way. Neither breaks the rig (a later
  `beam_on` cue may relight). A cancelled `beam_on` is not retried (t4's rule).
- **Only the instance that lit the beam touches it (review R1-1).** Both drones get their own actions instance and both brains hold
  the rig, so the beam is held in a private `_rig` field set **only** by a `beam_on` started on drone A (`_rig.drone_a == actor`).
  B's instance never sets it, so B's EMP / route end / removal never reaches the beam through its own `cancel()`; the rig's death /
  `tree_exiting` hooks handle B leaving (beam cancelled, A's ticks fade it). `tick()`, the lights, the partner-EMP and view checks and
  `cancel()` all act only through `_rig`.
- **`cancel()`** (A's route end, A leaving the tree, A's EMP window): `beam.cancel()` and then **snap the fade** (`beam.tick(fade_seconds)`
  → OFF, hazard unregistered), because the follower stops ticking actions at the route's end and through an EMP window (the support
  ship's precedent, and the CLAUDE.md "an EMP … ends the ring at once" rule). Lights OFF. A partner EMP snaps it off the same way (an
  EMP ends the beam at once, whichever drone it hits).
- **In view while lit (review R1-3):** the view is the beam's "rounds" rule, so while TELEGRAPH / ACTIVE A's tick cancels the beam
  (normal FADE, still ticked by A) on the first tick either drone's centre is outside the shake-free `EnemyWorld.view_rect()`. A
  `beam_on` with no `beam_off` therefore holds the beam until a drone leaves the view, dies, is EMP'd or A's route ends.
- **Lights:** A's tick sets both drones' `StateLight` CHARGING in TELEGRAPH, ARMED in ACTIVE, OFF otherwise, only on change (what the
  suspended brain's `_update_light()` did).
- `describe()` (static): `beam_on` = `entry(telegraph, false, fires = true, false, 0.0, {"partner": &""})` with `telegraph` read from
  `twin_beam.tscn` (`EnemyBeamScenes.export_of(TWIN, &"telegraph_seconds", 0.8)`); `beam_off` = `entry(fade_seconds)`.
- No RNG, no motion writes.

### `LaserTenderRouteActions` (`assault/scenes/enemies/laser_tender/laser_tender_route_actions.gd`)
- `launch_pair(route_a, route_b, beam_on := 1.0, beam_off := 4.0)` *(defaults 1.0 / 4.0 s: judgement, untested starting values)*. `route_a` / `route_b` name two
  `RouteLaunchPath` children of the tender's spawn (already in `LayoutLint.ROUTE_PARAMS`), read with `launch_route()` (points relative to
  the launch point).
  - **Refused** when either name resolves to no route, the tender is not in view, either cradle is empty (`docked_count() < 2`: one
    launch per pair; there is no rearm on a route, so a second `launch_pair` cue is refused), or the tender is EMP-disrupted.
  - Builds A's route as a private copy of `route_a` (`translated(Vector2.ZERO)`, the shared resource never written) with two appended
    cues, `beam_on` at `beam_on` s and `beam_off` at `beam_off` s after launch (a negative value omits that cue). B flies `route_b`
    as given (read only).
  - Calls the new `LaserTender.launch_route_pair([route_a', route_b], wave_manager)`; returns false if it returns null.
- **`LaserTender.launch_route_pair(routes: Array[EnemyRoute], wave_manager: WaveManager = null) -> TwinLaserPair`** (the
  `launch_pair()` seam, synchronous, same calling rule): instantiates both drones at the cradles exactly as `launch_pair()` does
  (shared private helper `_make_drone(i, parent)`: position, collision exceptions), **forwards seeds**
  `WaveManager.member_seed(tender brain rng_seed, 0 / 1)` through `WaveManager.stamp_seed()` (seed 0 = writes nothing, the TurretGroup
  rule; no draw from the tender's rng), gives each drone a `RouteFollower` (route, `origin_override` = that cradle's world position at
  launch, `wave_manager`) **before** `add_child()`, adds A then B to the tender's parent (each follower sets up synchronously on the
  drone's `ready`: the drone is suspended before any bind, so the brain's `on_suspended()` sees no pair), binds
  `TwinLaserPair.bind(a, b, self)` (the tender joins the owner group: the beam never hurts it), and does **not** call `rig.launch()`.
  The bookkeeping tail (`_pair`, `_launches`, `_set_docked(0)`, `_launched`, `launched_by` meta, `enemy_spawned_orphan`) is the same
  private helper `launch_pair()` now ends with. `launch_pair()` keeps its rng draw order and every effect: bit-identical (its Open Space
  / AI rows are not edited).
- **Ordnance tail for L8:** the tail depends on the spawn's launch routes, which a static `describe()` cannot know. New base hook
  `RouteActions.cue_tail(action, params, launch_routes: Dictionary) -> float` (default: `describe()[action].ordnance_tail`, 0 when
  unknown); `LaserTenderRouteActions` overrides it for `launch_pair`: the longer of the two named routes' `RouteTimeline.total_time()`
  (plan §2.17 literal; a null / pointless route counts 0). It leaves out the launched drones' exit overrun past their route end, so a
  launch late in the tender's own route can outlive the lint's figure by that overrun (logged in DECISIONS as known slack). `LayoutLint._copies()` computes the entry's tail through `cue_tail()` on one
  off-tree actions instance with `entry.launch_routes` (bit-identical for every other family, whose hook is the default). t17's carrier
  `launch` uses the same hook. Logged in DECISIONS.
- `describe()`: `launch_pair` = `entry(0.0, false, fires = true, false, 0.0, {"route_a": &"", "route_b": &"", "beam_on": 1.0,
  "beam_off": 4.0})` (`fires` so lint L6 keeps the launch inside the frame).

### Not changed
`TwinLaserPair`, `EnemyBeam`, the drone and tender brains, `twin_laser_pair_spawn.tscn` (Open Space; the converter is t20a), the
follower, `WaveManager`. Open Space / hub twin and tender rows unedited.

## Build sequence
1. `tests/integration/test_route_actions_twin.gd` with the rows below (fails: no actions files).
2. `twin_laser_drone_route_actions.gd`.
3. `LaserTender` helper split + `launch_route_pair()`; `laser_tender_route_actions.gd`.
4. `RouteActions.cue_tail()` + `LayoutLint._copies()` using it.
5. Gate, gate time (interleaved before / after), leak check; docs (ENEMY.md ×2, assault.md *Cues and route actions*, CLAUDE.md line,
   DECISIONS `### Phase 15, built in t16`, tests/README gate-time line).

## Test plan (`tests/integration/test_route_actions_twin.gd`, hand-ticked dt = 1/64, Assault harness, ships through `WaveManager.spawn_now()`)
1. **Resolution / describe:** `script_for_scene()` of both scenes returns the new files; `describe_scene()` keys and params; `beam_on`
   duration equals `twin_beam.tscn`'s `telegraph_seconds`.
2. **Beam lights between the live endpoints and hurts a crossing stub:** A and B (named) on slow parallel routes 320 px apart, A cued
   `beam_on(partner = "B")` at 0.25 s and `beam_off` at 2.5 s. Followers ticked B first, then A (so A reads B's position of the same
   tick). Every lit tick the beam's hit segment is A → B at their current positions (≤ 0.01 px; the drones move). A player stub with a 14 px `HurtBox` crossing the line during TELEGRAPH takes 0 hits; crossing during
   ACTIVE takes ≥ 1; the drones' and nothing else's health changes. Phases: TELEGRAPH at the cue tick, ACTIVE 0.8 s later.
3. **beam_off fades:** FADE on the cue tick, OFF 0.15 s later; no hit after the cue; both lights OFF; ARMED / CHARGING were seen.
4. **Killing a drone collapses it:** kill B mid-ACTIVE → not lethal before any further tick, fades out via A's ticks, a later
   `beam_on` cue is refused; kill A mid-ACTIVE → the beam is freed with A.
5. **Refusals:** missing partner name; partner off view; a `beam_on` on drone B of a bound rig; `beam_off` with no beam. Each leaves
   no lit beam.
6. **EMP:** A's window mid-ACTIVE → OFF on that tick; partner's window mid-ACTIVE → OFF on A's next tick; no hit afterwards.
7. **Tender launch:** tender parked in view with `launch_routes` {Left, Right} (distinct curves) and a `launch_pair` cue. On the cue
   tick: two drones in the tender's parent, each with a follower whose `origin_override` equals its cradle's world position at launch,
   on the following ticks each at cradle + its route's sample (≤ 0.01 px); `docked_count()` 0, `launches()` 1; the rig binds them with
   the tender as controller; their brains' `rng_seed` = `member_seed(tender seed, 0 / 1)`; the beam goes TELEGRAPH `beam_on` s after
   launch and FADE at `beam_off` s; the tender's health unchanged while the stub-less beam is lit across it is not needed (owner group
   asserted). Refusals: an unknown route name (no drone spawned), a second `launch_pair` cue (cradles empty), tender off view.
8. **Ordnance tail:** `cue_tail(&"launch_pair", …)` = the longer route's total; the lint's entry tail (`LayoutLint._copies()`) equals it
   for a tender entry and is unchanged (static `ordnance_tail`) for a non-launcher family.
9a. **Route end while lit (review R1-2):** A's route ends mid-ACTIVE → the beam is OFF on that tick and `hazard_info()` is null.
9b. **Leaving the view while lit (review R1-3):** B's route carries it off the view mid-ACTIVE → FADE on that tick, OFF 0.15 s later.
9c. **B's own cancel never touches the beam (review R1-1):** B's actions `cancel()` mid-ACTIVE leaves the beam ACTIVE.
9d. **Old path seeds:** `LaserTender.launch_pair()` on a fresh tender with brain `rng_seed` S gives drone brains the two seeds a
    `RandomNumberGenerator` seeded S draws with `randi_range(1, 0x7FFFFFFF)` (pins the draw order the helper split must keep), unless
    the brain draws before the launch, in which case the row compares against two identical tenders instead.
9e. **No motion writes:** a source sweep of the two new action files finds no `velocity`, `rotation`, `global_position` / `position`
    assignment or `move_and_slide(` (comments blanked; a synthetic line proves it fires).
9. **Determinism:** the tender scenario twice with the same scripted stub trajectory: identical per-tick drone positions, beam phase
   lists and hit ticks.
10. Boundary: `beam_on` with `beam_on` param < 0 on the launch → no beam cue on A (the pair flies dark).

## Risks
- A follower that did not set up synchronously on `add_child()` would let `bind()` run before `suspend_ai()`, and the brain's
  `on_suspended()` would release the pair. Row 7 asserts the actions exist and the rig is unbroken right after the launch.
- The twin beam also hurts non-owner enemies on its line (Phase 8 rule); unchanged, a layout concern.
- Gate time: ≈ 10 hand-ticked rows, a few hundred ticks each; allotment 0.8 s.

## Out of scope
The converter of `twin_laser_pair_spawn.tscn` (t20a), placing pairs / tenders in level 1 (t20a / t21), rearm on a route, a tender
recall / dock on a route.

## As built (deviations)
- `LaserTender.launch_route_pair(followers: Array[Node], seeds: PackedInt64Array)` instead of `(routes, wave_manager)`: the actions file builds
  the two `RouteFollower`s (route, `origin_override`, `wave_manager`) and computes the forwarded seeds. Naming `WaveManager` / `RouteFollower`
  in `laser_tender.gd` made the actions script leak at exit on load (a GDScript reference cycle, found by bisection). Behaviour as planned.
- Row 9d uses the reviewer's suggestion (replay the tender rng's state just before `launch_pair()`), not the two-tender fallback.

# t17 — The Carrier flies its drawn path, opens its hangars and launches drones onto paths on cue

Epic plan §2.18 (approved). This task plan only fixes the details §2.18 leaves open.

## Problem
A Carrier placed in a strict layout today flies its route but is inert: its brain is suspended, and the brain is the only thing that
ticks its batteries, bow cannon, pulse ring and hangars. The owner must be able to cue, per path: "open the port hangar and send three
drones down this drawn path", "fire the port battery", "fire the bow cannon", "pulse the ring", and see exactly the same thing on every
run. Doors must visibly open 0.8 s before drones come out; a shot-down hangar launches nothing.

## Design

### `assault/scenes/enemies/carrier/carrier_route_actions.gd` (`extends RouteActions`, no class_name, found by the naming rule)
Actions (all `needs_stop` false, `ends_route` false):

| Action | Params (defaults) | Behaviour |
|---|---|---|
| `launch` | `hangar` `&"port"` (`port` / `starboard`), `count` = shipped `assault_launch_count` (2), `route` `&""`, `spacing` 0.5 *(judgement)* | Refused when: `hangar` not port/starboard, `count` ≤ 0, `spacing` < 0, `launch_route(route)` null, the hangar is wrecked or its door cycle is not CLOSED (busy), or the hull is not `in_view()`. Else `CarrierHangars.cue_launch()` (below): doors OPENING for `door_open_seconds`, then `count` drones `spacing` s apart. Each drone: the config's `assault_hangar_scene` (swarm drone), a `RouteFollower` with the launch route (starboard: `route.mirrored(0.0)`), `origin_override` = that hangar's `Mouth` world position at that drone's release tick, `wave_manager` forwarded; brain seed `WaveManager.member_seed(carrier seed, k)` where k counts every drone this carrier's actions released (0, 1, 2 … across launches; carrier seed 0 = none written). A drone whose release tick finds the hull out of view is skipped (rounds and ships only in view), the count still advances. |
| `battery` | `side` `&"port"`, `bursts` 2 | The gun_port / gun_starboard mount fires `bursts` bursts (the gunship pattern: every mount ticked every tick with the player as target; `can_fire` only for the cued part and only while `in_view()`; a burst counts on the mount entering COOLDOWN; window `bursts × (burst + 0.1) + (bursts − 1) × cooldown`). Refused: unknown side, bursts ≤ 0, wrecked part, cue already running on that part. |
| `bow_cannon` | `bursts` 1 | Same on the `HullMounts/Bow` HEAVY_CANNON. |
| `pulse_ring` | `gap_deg` 0.0 | `Carrier.pulse_ring().start(gap_deg)`; refused out of view or while the ring is in TELEGRAPH / EXPANDING. The ring is ticked by this action every follower tick (its only clock on a route). |

- **Seeds**: the carrier seed is its `Brain.rng_seed` (the tender's rule, `tender.brain().rng_seed`); 0 = no drone seed written.
- **Lights**: only the hull `StateLight` is driven (never the parts' `Light`s: `CarrierHangars` owns the hangar lights).
- **Every tick** (`tick()`): `hangars.tick(delta, false)` (inactive: the schedule never opens a hangar on a route, but a running door cycle and a cue launch advance), the ring's `tick(delta)`, every mount ticked (battery, bow, and the dorsal bank with `can_fire` false: there is no route missile action in §2.18), the hull `StateLight` (CHARGING while a mount or the ring telegraphs, ARMED while a cued mount tracks / fires / cools or the ring expands, else OFF).
- **`cancel()`** (route end, tree exit, EMP start): every cue finished, every mount `scan(0.0)`, the ring killed at once (the brain's `_kill_ring`: `cancel()` then finish a FADE on the spot), every cue-opened hangar sealed (`CarrierHangars.seal_cue_bays()`). So the ring "ends on route end".
- **`describe()`** (static: reads `carrier.tscn` slot variants through `get_state()`, mount scene exports through `TurretMountScenes.export_of`, the ring through `EnemyBeamScenes.export_of_scene(carrier_pulse_ring.tscn)` falling back to `ring_export()`, the shipped `carrier_config.tres` through `load()`):
  `launch` duration `door_open_seconds + (count − 1) × spacing` for the defaults, `fires` true, tail 0 statically;
  `battery` / `bow_cannon` the window above, `fires` true; `pulse_ring` `telegraph + max_radius / ring_speed + fade`, `fires` true.
- **`cue_tail(launch, params, launch_routes)`** = `door_open_seconds + (count − 1) × spacing + total_time(route)` (the starboard mirror has the same total). §2.18 writes `(count − 1) × spacing + route total`; adding the 0.8 s door time makes it the true time from the cue to the last drone's route end (conservative for L8). Logged in DECISIONS.
- Draws no random numbers; writes no motion.
- `fired` log `[route time, part id, projectile]` like the gunship's (tests read it); `launched` log `[route time, hangar id, drone]`.

### `CarrierHangars` seam (the schedule path unchanged)
Bay gains `cue: bool` (this door cycle was opened by a cue), `cue_left: int`, `cue_spacing`, `cue_wait`, `cue_make: Callable`,
`cue_fresh: bool`. `carrier_hangars.gd` and `carrier.gd` name neither `RouteFollower` nor `WaveManager` (the t16 script-cycle leak):
the drone is built by the action's Callable.
- `cue_launch(id, count, spacing, make_child: Callable) -> bool`: false for an unknown / dead hangar or a door not CLOSED. Else
  hittable, light CHARGING, OPENING (`due` untouched), `cue = true`, `cue_left = count`, `cue_fresh = true`.
- `tick()`: a bay with `cue_fresh` skips this tick's advance and clears the flag (the cue fires before the actions tick in the same
  follower tick; without the skip the cue tick would count, and the first drone would come one tick early). So the first drone comes
  on the first tick with `door_time >= door_open_seconds` counted from the tick after the cue: exactly `ceil(0.8 / dt)` ticks after
  the cue tick, the schedule path's timing.
  - OPENING end with `cue`: release the first drone when `cue_left > 0` (LAUNCH then OPEN, `launches += 1`), else straight to OPEN.
    **A cue cycle never calls `_launch()`** (no payload, rng draw, boost or `start_engaged`).
  - OPEN with `cue_left > 0`: `cue_wait -= delta`; at `<= 1e-6` release the next drone and restart the hold (`door_time = 0`).
    **The doors never close while `cue_left > 0`** (any `spacing`), so they close `door_hold_seconds` after the last drone.
  - CLOSED clears `cue`.
- `_cue_child(bay)`: `make_child.call(mouth_world_position)` → a node not in the tree (or null = skipped, the count still advances);
  the hangar places it at the mouth, adds the mutual collision exceptions, adds it as the carrier's sibling, owner group,
  `launched_by` meta, `EventBus.enemy_spawned_orphan`, appends to the bay's children, emits `launched(id, [child])`. No boost, squad
  or `start_engaged` (its brain is suspended on its route).
- `seal_cue_bays()` (the action's `cancel()`: route end, EMP start, tree exit): every live bay with `cue` set goes CLOSED at once —
  `cue_left = 0`, not vulnerable, light OFF, `open_amount = 0` — so no drone comes out after a cancel and no hangar stays open,
  hittable and lit through the exit (exit mode never ticks the actions again). A schedule-opened bay is never touched.
- `_on_hangar_destroyed` also zeroes `cue_left` (a wreck mid-cue releases nothing more; mid-OPENING nothing comes out: the existing
  `dead` skip).
- With no cue ever started every branch is today's (bit-identical for Open Space and the AI Assault carrier).

### Limits (documented in the actions header and ENEMY.md, logged in DECISIONS)
- The described `launch` duration excludes the 2.0 s door hold: a second launch on the same hangar inside it is refused (busy).
  Space them by hand.
- **A mirrored carrier copy** (`mirror` on the spawn) gets its launch routes mirrored by `WaveManager` but its cue params unchanged and
  an unflipped hull, so its drones would cross the hull. Author a second carrier spawn instead of `mirror` when it has `launch` cues
  (same limit the gunship's `battery(side)` accepted in t15). A lint rule for it is left to t19 / t20a (Follow-up).

### The `WORLD_X_VIEW_Y` anchor
The follower places the carrier after its `_ready()`, so `world_anchored_x` is overwritten and harmless; no code change. The layout
and template convention (carrier spawns use `WORLD_X_VIEW_Y`) is applied by t19 / t20a; this task adds a test row that a route
carrier spawned with that anchor while the camera is panned in x lands at world x = route x, y = pan y + route y, and documents it in
ENEMY.md.

### Rail fallback
The carrier has none (no `rail_*` field; `on_suspended()` only silences). Nothing to delete; `test_carrier.gd` /
`test_carrier_hangars.gd` / the round sweeps are untouched. Comments saying "a rail silences" are reworded to "a suspension (a route)".
Logged in DECISIONS.

Alternatives rejected: (a) driving the existing Assault schedule (`assault = true`, `tick(delta, true)`) — its times and counts are
config-fixed and it boosts children, not cue-shaped; (b) building drones in the action without the hangar — duplicates the door
cycle and the sibling / owner-group / orphan bookkeeping and loses the wreck rule.

## Build sequence
1. Test file `tests/integration/test_route_actions_carrier.gd` (rows below), red.
2. `CarrierHangars` cue seam.
3. `carrier_route_actions.gd`.
4. Comment touch-ups in `carrier.gd` / `carrier_brain.gd`; ENEMY.md *On a route*; assault.md; CLAUDE.md line; DECISIONS `### Phase 15, built in t17`; tests/README gate time.
5. Gate + leak check + gate-time pair.

## Test plan (`tests/integration/test_route_actions_carrier.gd`, hand-ticked dt = 1/64, Assault harness, spawns through `WaveManager.spawn_now()`, every follower's physics off and ticked by hand, launched drones' followers too)
1. **Resolution / describe**: `carrier.tscn` → `carrier_route_actions.gd`; `launch`, `battery`, `bow_cannon`, `pulse_ring` described (fires true, no stop, not ends_route); durations recomputed from the shipped scenes / config; `cue_tail` of a launch = 0.8 + (n − 1) × spacing + route total.
2. **Port launch**: cue at 0.5 s, count 3, spacing 0.5, a two-point launch route. Doors: OPENING on the cue tick, the first drone exactly `ceil(0.8 × 64)` = 52 ticks after the cue tick (pinned, no tolerance), the others 0.5 s apart; exactly 3 drones (≥ 3 asserted), each placed at the port `Mouth` world position of its release tick, then on `mouth + route.sample(t)` every tick (≤ 0.01 px) for ≥ 20 ticks; siblings of the carrier, in its owner group, `enemy_spawned_orphan` 3 times, route-driven, brain suspended; doors CLOSED `door_hold_seconds` after the last.
3. **Starboard mirrored**: same route on `starboard`: each drone at the starboard mouth, displacement x negated (y equal) each tick.
4. **Wrecked hangar**: (a) port hangar destroyed before the cue → start refused, 0 drones, doors stay CLOSED; (b) destroyed during OPENING → 0 drones; (c) destroyed after the first drone → exactly 1. Refusals: missing route name, unknown hangar, busy hangar (second cue during the cycle).
5. **Seeds**: port launch of 2 then starboard launch of 2 → drone brain seeds `member_seed(carrier seed, 0..3)` in release order, all distinct; a carrier with brain seed 0 writes none (each drone keeps its scene default).
6. **Battery / bow**: player in the port battery's arc: a `battery` port cue fires ≥ 1 round from gun_port and 0 from gun_starboard / bow; a `bow_cannon` cue with the player below fires ≥ 1 from the bow only; out of view → 0.
7. **Pulse ring**: the cue starts the ring (TELEGRAPH on the cue tick) with `gap_center_deg(0)` equal to the cue's `gap_deg` on the start tick (0.0 default, 30.0 in a second case: no rng draw), the action's tick advances it to EXPANDING after the telegraph; a ring cued so it is still EXPANDING at the route's end is OFF on the tick the route finishes (ends on route end); never started out of view.
8. **WORLD_X_VIEW_Y**: camera follow offset (60, −120) at spawn → carrier at (route.x, −120 + route.y).
9. **Determinism**: two runs of one script (launch port + battery + ring) log per tick every drone position, door states, ring phase and fired rounds → identical lists, with ≥ 2 drones and ≥ 1 round.

Boundary rows: 4(b)/(c) mid-cycle wreck; **count 3 at spacing 2.5 (> the 2.0 s hold) releases 3 drones and the doors close `door_hold_seconds` after the last**; a launch with count 1; `cancel()` during OPENING (an EMP) seals the hangar at once (CLOSED, not vulnerable), and 2 s more of ticks release 0 drones with the carrier brain's `rng.state` unchanged; the hangar is CLOSED on the tick the route finishes even mid-hold.

## Risks
- Mount traverse / scan offsets are seeded from the carrier brain's rng at build: deterministic per seed (spawn_now stamps a seed).
- A cued battery may not line up inside its window if the player is off-arc: documented, like the gunship.
- Gate time: hand-ticked rows only, no real physics; budget 0.8 s.

## Out of scope
Missile bank action; placing the carrier in level 1 (t20a/t21); route templates (t19); boss bays (t18).

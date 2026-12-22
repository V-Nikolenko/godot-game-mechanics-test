# t15 — Heavy Gunship batteries, the Hacker's hijack pulse and the Support Ship's ward work on cue

Builds epic plan §2.16 on the t4 cue machinery (§2.5) and t6's `WaveManager.live_spawn()` (§2.7). Context: `1-context.md`.

## Problem
On a strict Assault route these three ships do nothing: their brain is suspended, and unlike the earlier families none of them
even had a rail fallback. The level author needs to place exactly when a Heavy Gunship's port or starboard battery, its nose cannon
or its rear missile pod fires, when a Hacker Frigate charges and fires its Hijack Pulse at the player's homing rockets, and which
named ship a Support Ship shields and for how long, so the player sees the same thing every run.

## Design

Three new `RouteActions` subclasses, `<root basename>_route_actions.gd` beside each root (found by `script_for_script()`), no
`class_name`, the t13 / t14 shape: timing measured on `follower.route_time()` from the cue tick, `CLOCK_EPSILON`, `describe()` static
(shipped `.tres` through `load()`, scene exports through `get_state()`), no random numbers, anything released only while
`in_view()`. Each `_end()` is idempotent.

### Shared: finding a named partner (`RouteActions.live_spawn(name)`)
`RouteFollower` gains `var wave_manager: WaveManager` (null by default); `WaveManager._spawn_ship()` sets it to itself on every follower it
builds (beside `launch_routes`). `RouteActions.live_spawn(name) -> Node` returns `follower.wave_manager.live_spawn(name)` when the
manager is valid, else null (verbose log). t16's twin `partner` (§2.17) will use the same helper. A follower built by hand (tests) can set
the field.

### `heavy_gunship_route_actions.gd`
- **The action ticks the mounts itself** (the brain is suspended): every tick, every mount of every part
  (`HeavyGunship.modular_hull().modules()` → `mounts()`), `mount.tick(delta, TargetInfo.player(tree), can_fire)`, so traverse,
  charge and cooldown keep their clocks and every live mount tracks the player. `can_fire` is true only for a mount with an active
  cue, and only while `in_view()` (no line-of-sight check: a route is deterministic, and enemy rounds stop on wrecks anyway). A
  destroyed part's mount is UNPOWERED (`EnemyModule.destroy()`) and only droops. No player → `mount.scan(delta)`.
- **Gates:** `setup()` clears every mount's `telegraph_gate` (`Callable()`): on a route the cue is the gate. The guns' gate (the
  brain's Assault budget) is open anyway with a suspended brain, but the Missiles gate (`missile_gate_open()`) needs the brain's
  EMERGENCY window and would never open.
- **Actions** (each one-at-a-time per part; a part already running a cue, or a destroyed part, refuses):
  - `battery(side = &"port", bursts = 2)`: `side` is `port` or `starboard` (anything else refused); the part `battery_port` /
    `battery_starboard`.
  - `cannon(bursts = 1)`: the `cannon` part (HEAVY_CANNON).
  - `rear_missiles(kind = &"DUMB")`: the `missiles` part, one salvo; `kind` DUMB or PURSUIT (anything else refused). **The brain's
    rear-arc rule is kept** (review r1 #5): its `can_fire` additionally needs the player inside the rear `missile_rear_arc_deg`
    (off the nose by ≥ 180 − arc / 2, the brain's `_missiles_open()` test, read on the action's tick), so a route gunship never fires
    the pod forward across its own hull. The Rocket
    Battery draws its kind from `rng` per rocket; a route ship draws none, so `RocketBatteryMount` gains `var kind_override: int = -1`
    (not an export; -1 = today's draw, bit-identical): `pick_kind()` returns it without a draw when ≥ 0. The action sets it on start
    and puts -1 back at the end.
  - An active cue ends when its mount has finished `bursts` bursts (counted on the mount's `phase_changed` → COOLDOWN while active)
    or when its window runs out, whichever first; the window = `bursts × (charge + (n − 1) × gap + WINDOW_SLACK) + (bursts − 1) ×
    cooldown` (slack per burst; built: a 4-burst cue lost its last round with one 0.1 s slack) read from the live mount's exports (`charge_seconds`, `burst_count`/`burst_gap` or `salvo_count`/`salvo_gap`,
    `cooldown_seconds`). `WINDOW_SLACK` = 0.1 s, a clock tolerance (the mount spends one tick in TRACK after COOLDOWN before its next
    TELEGRAPH, plus the start tick), not tuning. A mount that never lines up (player beyond `fire_range`, outside its traverse or
    the cone) fires nothing in the window: the mount's own rules still apply.
- **No heat and no VENT on a route:** vents stay closed. **`HullPhase` is not advanced on a route** (review r1, should-fix): nothing
  on a route reads it and no light shows it, and advancing it would let the brain's `_on_gun_phase_changed()` count heat (its phase
  stays APPROACH, a "fighting" phase). Deviation from §2.16's "its `HullPhase` is still read off `Health` so its `StateLight` shows the
  phase": logged in DECISIONS; the `StateLight` shows the weapon cycle (below).
- **Lights (the brain's mapping, `_update_light()`):** the hull `StateLight` CHARGING while any live mount telegraphs, ARMED while an
  active mount tracks / fires / cools, else OFF; each weapon part's `Light` CHARGING while its mount telegraphs, else OFF (a wreck's
  is skipped). The cannon's frontal `EnemyShield` is faced along the nose each tick (the brain's `_face_shield()`), so it turns with
  the route.
- `cancel()`: every active cue ends, every mount `scan(0.0)`s (a burst / telegraph stops, as the brain's `on_emp_started()`), lights
  OFF, `kind_override` back to -1. The follower keeps ticking the action afterwards, so the mounts go on tracking without firing.
- **`describe()`:** each entry `fires` true, `needs_stop` false, `ends_route` false. Durations of the default params from the slot's
  variant (`variant` of `Modules/<Part>/MountSlots/Slot0` read through `heavy_gunship.tscn`'s `get_state()`, default BURST_CANNON)
  and that mount scene's exports (`TurretMountScenes.export_of()`): `battery` 2 × (0.76 + 0.1) + 2.2 = 3.92, `cannon` 1.05 + 0.1 = 1.15,
  `rear_missiles` 0.85 + 0.1 = 0.95. `ordnance_tail`: `battery` / `cannon` 0 (pooled rounds without `persist_after_owner_death` go
  with the ship, the fighter's rule); `rear_missiles` the larger of the DUMB / PURSUIT rocket `max_time` (`EnemyRocketScenes`), the
  rocket pools being persistent.

### `hacker_frigate_route_actions.gd`
- `hijack_pulse()`: one-at-a-time. TELEGRAPH `config.pulse_telegraph` (0.9): dish light (`HackerFrigate.state_light()`) CHARGING,
  `set_dish_open(f)` / `show_charge(f)` with `f` = elapsed / telegraph. **Any health decrease during TELEGRAPH cancels it** (the
  brain's rule: `Health.amount_changed`, connected on start, disconnected at the end; a repair does not). At elapsed ≥ telegraph:
  PULSE `config.pulse_seconds` (1.6): light COMMIT, `show_pulse(t)`, and on every tick of the window — the first one included — a dart
  pass: for each `SeekingOrdnance.eligible(tree, hull, config.hijack_range)` rocket (nearest first) not already darted by a live dart
  of this action, in sight (`LineOfSight.clear`, physics step only, as the brain), while this pulse's claims are under
  `config.max_claims_per_pulse`, one `HackerFrigate.fire_dart(rocket)`. Darts leave only while `in_view()`. At the window's end the
  Disruptor hook (`pulse_lock_seconds > 0`, the player within `pulse_trigger_range` and in sight) as the brain's `_end_pulse()`, then
  tell folded, light OFF. `cancel()`: tell folded, light OFF, darts already flying finish (the brain's EMP rule).
- No `pulse_trigger_range` check to start (the cue decides), no per-life cap (the author's), no cooldown draw (no RNG).
- `describe()`: duration telegraph + pulse (2.5), `fires` true, `ordnance_tail` 0: the `DartPool` has no
  `persist_after_owner_death`, so a dart never outlives the Hacker, and L8 adds the tail after the ship is gone (review r1 #4; the
  battery's rule).

### `support_ship_route_actions.gd`
- `ward(target: StringName, seconds = 0 → config.route_ward_seconds)`: resolves the partner with `live_spawn(target)`. **Refused**
  when: busy, the name resolves to nothing (missing, dead, freed), the partner is this ship or another `SupportShip`, is not a
  `BaseEnemy`, has no `hurt_box`, has no health left, or answers `accepts_ward() == false` (Carrier, bosses). It does **not** go
  through the brain's `is_candidate()` / `_ward_still_valid()`, which refuse any ship that is not `is_ai_driven()` (every route
  ship).
- Every tick while running: the partner gone (invalid, queued, health ≤ 0) or `seconds` elapsed → end. In range (`distance ≤
  config.beam_range`, the brain's support range, the plan's "ward_range"): the dish unfolds over `projector_unfold_seconds`, the
  tether is drawn (`show_tether(partner.global_position, SupportShip.TETHER_COLOR)`), and once the dish is fully open the partner carries a sustained
  `EnemyShield` (created once through the new root seam below; `sustain(player position)` every tick). Out of range: the dish folds,
  the tether hides and the shield is not sustained (it lapses after its 0.3 s heartbeat, and is re-projected when back in range).
  **The action holds its shield as the brain does: connected to `lapsed`, the reference is dropped there** (review r1 #2: a lapsed
  shield stays a valid node through its 0.3 s fade and `sustain()` does not revive it), so a lapse out of range is followed by a new
  projection when back in range. Arc `assault_shield_arc_deg` when a view rect exists (always, on a route), else `shield_arc_deg` (the brain's `_normal_arc()`).
- **Never displaces an absorber:** with the partner's hurtbox slot already held (`HurtBox.has_absorber()`, a `ShieldGenerator`
  bubble, its own shield) no shield is made; the tether and dish still show. Retried each tick only while the slot is free.
- No repair pulse on a route (§2.16 names the shield only); no escort, no bubble.
- End (time, partner gone, `unward`, `cancel()`): stop sustaining (the shield lapses on its heartbeat and frees itself), tether hidden;
  the dish folds over `projector_fold_seconds` on later ticks (`cancel()` snaps it folded, the follower stopping its ticks).
- `unward()`: ends a running ward; refused when none runs.
- **Root seam (bit-identical for the brain):** `SupportShip.project_shield(ward: BaseEnemy, arc_deg: float) -> EnemyShield` holds
  the body of today's `SupportShipBrain._make_shield()` (shield from the ship's config, radius = `SupportShip.hull_radius_of(ward)` +
  `SupportShipBrain.SHIELD_RADIUS_MARGIN`, `attach()` or free and null, `ward.add_child(s, true)`, facing the player); `hull_radius_of()` is
  today's `_hull_radius()` moved as a static. The brain's `_make_shield()` becomes `project_shield(ward, _shield_arc())` + its own
  `lapsed` connection. The root's config and the brain's are the same object (`_apply_config`), so values are identical.
- New config field `SupportShipConfig.route_ward_seconds` = 5.0 *(judgement)*.
- `describe()`: `ward` duration `route_ward_seconds`, `fires` false, tail 0, params `{target: &"", seconds: 0.0}`; `unward` instant.
  Lint L11 already checks `target`.

### Deletions
None exist: no `rail_*` field and no `_process` fire clock in the three roots (checked). The `on_suspended()` doc comments that say
"a rail took the enemy over" are updated to "a rail or a route", nothing else. No sanctioned test edit is needed: the
`test_enemy_bullet_lifetime.gd` / `test_enemy_rounds.gd` shooter-speed rows read mount scene speeds, which the route action fires at
unchanged.

Alternatives rejected: re-enabling the brain's `_tick_weapons()` on a route (it carries heat, VENT, the EMERGENCY gate and LOS
reads); a per-tick health compare for the Hacker's damage cancel (the signal is the brain's exact rule); building the ward shield in
the action (duplicates the brain's shield code; §2.16 asks for a root seam).

### Notes for the author (file docs and ENEMY.md; review r1 nits)
- A battery / cannon cue's described duration excludes the mount's trailing cooldown (2.2 / 3.2 s): a second cue on the same part
  placed right after the first's described end starts in COOLDOWN and loses a burst. Space them by hand (the corvette's note).
- A `ward` cue with no `target` lints clean (L11 checks only a present param) and is refused at runtime.
- Each subclass overrides `busy()` (true while a cue runs), as the corvette's.

## Build sequence
1. `tests/integration/test_route_actions_heavy.gd` (below); watch it fail.
2. Shared: `RouteFollower.wave_manager`, `WaveManager` sets it, `RouteActions.live_spawn()`.
3. `RocketBatteryMount.kind_override`; `heavy_gunship_route_actions.gd`.
4. `hacker_frigate_route_actions.gd`.
5. `SupportShip.project_shield()` / `hull_radius_of()` seam, brain rewired; `route_ward_seconds`; `support_ship_route_actions.gd`.
6. Docs: three `ENEMY.md`, `docs/enemy-roster.md`, `assault.md` (*Cues and route actions*), CLAUDE.md one line, DECISIONS
   `### Phase 15, built in t15`, `tests/README.md` gate-time line.
7. `bash /agent/verify.sh`, `scripts/check-test-leaks.sh`.

## Test plan — `tests/integration/test_route_actions_heavy.gd`
Assault harness (`enemy_ai_harness.gd`, camera physics off, view (0,0)–(1280,720)), real scenes, followers hand-ticked at 1/64.
Partners resolved through a real `WaveManager` (physics off, `enemy_container` = harness root, `spawn_now()` with `route` and
`spawn_name`, so the follower's `wave_manager` is set by production code). **The projected shield is ticked by hand too**: its
`_physics_process` is switched off and called once per follower tick, so heartbeat / lapse are observable in a hand-ticked row (review
r1 #1). Every brain rng is seeded (`rng_seed` before `add_child`, or `WaveManager`'s stamp) so mount scan offsets are fixed. The one
real-physics row (the bullet) runs at 16× (`Engine.time_scale`, tests/README.md rule 1) with a short ward `seconds`.
- **describe:** each scene resolves to its file; entries and flags; durations recomputed from the mount scenes / configs and pinned
  (3.92 / 1.15 / 0.95 / 2.5 / 5.0); `rear_missiles` tail = max DUMB/PURSUIT `max_time`; `hijack_pulse` tail 0.
- **Battery fires only its side (non-vacuous, review r1 #3):** the player placed where the port battery's and the cannon's arcs
  overlap (local bearing ≈ 67° from port toward the nose, inside both ranges): `battery(port)` → rounds only from the port mount
  (`round_fired` per mount), ≥ 2 × 4 rounds, none from the cannon / starboard / missiles; a `cannon()` cue at the same spot fires
  from the cannon only (control that the cannon could fire there). Starboard mirrored.
- **Nothing after the part dies:** the port part destroyed before the cue → the cue is refused, no round; destroyed mid-window → no
  round after the destroy tick (a regression guard over existing `power_down()`, said in its comment).
- **Bursts and window:** `bursts` 2 → exactly 2 bursts, then inactive (no third burst over 6 s); `bursts` 1.
- **Out of view:** the same cue with the hull outside the view fires nothing.
- **Rear missiles:** `rear_missiles(DUMB)` with the player behind → 2 DUMB rockets; `PURSUIT` → 2 PURSUIT; the brain's `rng.state`
  unchanged by either; `kind_override` back to -1 after; the player ahead of the nose → no rocket (the rear-arc rule).
- **No VENT:** a route gunship below `overheat_ratio` firing 4 bursts opens no vent and `heat` stays 0 (regression guard, said so).
- **Cancel:** `cancel()` mid-burst stops the burst (no round after) and lights go OFF.
- **Hijack retargets:** a player `homing_missile` (eligible) within `hijack_range`; light CHARGING through 0.9 s, COMMIT after; a dart
  leaves on the first PULSE tick; dart and rocket ticked by hand until the claim; the rocket ends `is_retargeted()`; no dart with
  the hull out of view.
- **Damage cancels:** damage during TELEGRAPH → no PULSE, no dart, tell folded, light OFF; damage during PULSE does not cancel;
  `cancel()` (the EMP path) during TELEGRAPH → no PULSE.
- **Disruptor on a route:** a Hacker with `pulse_lock_seconds` > 0 (its private config copy) and a player stub that records
  `apply_ability_lock()` → called once at the window's end; with 0 → not called.
- **Ward shields the named route-driven partner:** a route Fighter named `ward_me` (`is_route_driven()`, `is_ai_driven()` false)
  within `beam_range`; `ward(target = "ward_me")` → after `projector_unfold_seconds` a `ProjectedShield` in its absorber slot, still
  there and not lapsed after 2 s of ticks (≫ the 0.3 s heartbeat), tether visible. **Negative control:** the same shield with the
  action cancelled lapses within heartbeat + 1 tick.
- **Real bullet (16×):** a player `Bullet` fired at the warded partner's front is absorbed (`hit_absorbed`, partner health unchanged,
  shield points dropped).
- **Lapse and re-projection:** the partner moved beyond `beam_range` → the shield lapses and the tether hides; back in range → a new
  shield is projected (review r1 #2).
- **Ends:** the partner killed (health to 0) → the action ends, tether hidden, no shield sustained; `seconds` elapsed → the shield
  lapses within the heartbeat; `unward()` ends a running ward; `cancel()` ends it.
- **Refusals:** a missing name, a dead partner, the ship itself, a Carrier (`accepts_ward()` false), a second `ward` while busy,
  `unward` with none running. **Never displaces:** a partner with another absorber in its slot keeps it.
- **Open Space unchanged:** the brain still projects through the seam (existing `test_support_ship.gd` rows, unedited).
- **Determinism:** the battery cue and the hijack pulse each run twice from the same seed, start and player trajectory give identical
  round launch ticks, positions and directions / dart ticks.

## Risks
- `mount.tick()` every tick for four mounts on a route gunship is a little more per-tick work than a suspended brain (none); it is
  the brain's own per-tick cost.
- The battery's first burst depends on the mount being aimed when the cue starts; since every mount tracks the player all the time
  on a route, the only delay is a leftover cooldown from an earlier cue (the author's spacing).
- Gate time: hand-ticked rows plus one short 16× real-physics bullet row; target ≤ 0.8 s.

## Out of scope
Default per-family paths (t18), level 1 placement (t19+), lint changes, repairs / escort on a route, the Twin-Laser `partner` (t16).

## Revisions after review round 1
#1 shield hand-ticked + negative control; #2 `lapsed` drops the reference, re-projection row; #3 battery row at the port / cannon arc
overlap with a cannon control; #4 hijack tail 0; #5 rear-arc rule kept, with a row. Should-fix: `refresh_hull_phase()` dropped (logged
as a deviation); 16× speed-up for the bullet row; Disruptor / `unward` / `cancel` rows added; rng seeded for determinism. Nits 10-16
taken (notes section, typed field, t16, `busy()`, regression-guard comments).

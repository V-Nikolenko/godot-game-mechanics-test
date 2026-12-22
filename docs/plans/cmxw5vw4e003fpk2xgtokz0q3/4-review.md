VERDICT: CHANGES_REQUESTED

## Round 1

The design is sound and follows the t13 / t14 shape. The plan's main claims about the code hold up:

- `HeavyGunshipBrain._tick_weapons()` (`heavy_gunship_brain.gd:642-660`) is the only thing that ticks the mounts.
- The gun gate is open for a suspended brain: `budget` is null until `_start()`, so `attack_gate_open()` returns true (`:301-304`). The missile gate needs EMERGENCY (`:309`), so it must be cleared on a route.
- `EnemyModule.destroy()` powers the mounts down at once (`enemy_module.gd:207-224`).
- None of the three roots has a rail fallback, a `rail_*` field or a `_process` clock (grep over the three folders). No shooter-speed row in `test_enemy_bullet_lifetime.gd` / `test_enemy_rounds.gd` reads one.
- `live_spawn()` exists (`wave_manager.gd:350`, cleared at `:143`). The follower is built before `add_child()` (`:409-416`), so setting a `wave_manager` field there works.
- The support-shield seam is bit-identical. The root and the brain share one config object (`support_ship.gd:46-58`). The only callers of `_make_shield()` / `_hull_radius()` are inside the brain (`support_ship_brain.gd:725, 745, 763`).
- The `pick_kind()` override is safe: its only callers are `_launch_one()` and `test_defense_turret.gd:1141` (codegraph), and -1 keeps today's draw.
- The `describe()` numbers check out against the mount scenes:
  - battery: 2 × (0.4 + 3 × 0.12) + 2.2 + 0.1 = 3.82
  - cannon: 0.7 + 0.35 + 0.1 = 1.15
  - rear missiles: 0.5 + 0.35 + 0.1 = 0.95
- `WINDOW_SLACK` is large enough. I traced a two-burst battery through `turret_mount.gd:107-137` and `BurstClock.advance()`:
  - At 60 Hz the second burst's COOLDOWN starts at tick 225 (3.75 s), against a 3.82 s window.
  - At 1/64 s it starts at tick 242 (3.78 s).
  - At 30 Hz it starts at about 3.77 s.
  - The slack covers the start tick, the one TRACK tick after COOLDOWN (`:133-136`) and the telegraph and burst-gap rounding.

Several points must change before implementation: one test row as planned cannot fail, one isolation assertion is vacuous, one `describe()` number contradicts the plan's own rule, and one behaviour is changed without being recorded.

### Must fix

1. **The ward row cannot see whether the shield is sustained** (plan "Ward shields…", line 146-149; `global/components/enemy_shield.gd:116-117, 132-134, 210-216`).
   - The shield counts its heartbeat (`_since_sustain > heartbeat`, 0.3 s) only in its own `_physics_process`.
   - In the planned hand-ticked rows (followers ticked at 1/64 s with no real frames), that clock never runs. "Sustained while the action runs" therefore passes even if the action never calls `sustain()`.
   - The real-physics bullet row does not save it. The shield is built after the 0.4 s unfold and the bullet arrives within the 0.3 s heartbeat, so an unsustained shield still absorbs it.
   - Fix: the sustain row must outlive the heartbeat several times over while the action runs. Either run it on real frames (see finding 7 for time_scale), or call the shield's `_physics_process(dt)` beside each hand tick. It must assert the shield is still `is_up()` and holds the slot after, say, 1.0 s. Add a negative control: with the same ticks but no action tick, the shield lapses.

2. **The action has to react to `lapsed`, which the plan never says** (plan line 85-87, 92; `enemy_shield.gd:195-201, 205-209`; `support_ship_brain.gd:752-759`).
   - A lapsed shield stays a valid node for `fade_seconds` (0.3 s) and then frees itself. `sustain()` on it resets the timer but never clears `_lapsed`.
   - An action that only checks `is_instance_valid(shield)` would keep "sustaining" a dead shield after an out-of-range spell. It would also delay re-projection by the fade.
   - The brain avoids this by connecting `lapsed` to null its reference (`_on_shield_lapsed`). The action must do the same, through its own `lapsed` connection or by testing `is_up()` / the slot before sustaining.
   - Add an out-of-range row: the ward is out of `beam_range`, the dish folds and the tether hides; the shield lapses within its heartbeat; back in range, after the unfold, a new shield holds the slot.

3. **The "battery fires only its side" isolation is vacuous for two of its three negatives** (plan line 130-132; `heavy_gunship.tscn:131-155, 194-218, 250-254`).
   - The port mount aims at local 0° ±80°, starboard at 180° ±80° and the cannon at 90° ±35°.
   - With the player straight off port, starboard and cannon are outside their traverse arcs (`turret_mount.gd:_target_in_arc`). They could not fire even if the action passed `can_fire` true to every mount. Only the Missiles mount (360°) discriminates.
   - Fix: put the player in the port ∩ cannon overlap (local bearing about 60-75° from +x toward the nose, within 700 px). Assert `battery(port)` fires only port, and `cannon()` from the same spot fires only the cannon. The cannon row (line 137) has the same weakness.

4. **`hijack_pulse` `ordnance_tail` 1.6 contradicts the plan's own rule** (plan line 74-75 against line 59-60; `bullet_pool.gd:18`, `hijack_pulse.gd:90-93`, `layout_lint.gd:364`).
   - L8 adds the tail after the ship is gone (`gone = start + life + tail`).
   - `DartPool` has no `persist_after_owner_death`, so its darts are freed with the Hacker. A dart also ends itself when its source is no longer alive.
   - By the same rule the plan applies to the battery and cannon (pooled, non-persistent, gone with the ship), the tail is 0. Fix the number and the pinned test value.

5. **`rear_missiles` drops the brain's rear-arc rule without saying so** (plan line 37-38, 45-46; `heavy_gunship_brain.gd:663-675`; `heavy_gunship.tscn:250-254`, traverse 360).
   - The brain opens the pod only at a player ≥ 80° off the nose (`missile_rear_arc_deg`); the ship's identity is "rear missiles".
   - On a route with a 360° mount, the cue fires the salvo forward across the hull. The "own rockets never hit it" measurement was taken under the rear-arc condition. Arming from the launcher's centre (`enemy_rocket.gd:372-382`) probably still prevents a self-hit, but nothing tests it.
   - Decide explicitly:
     - Either keep the rule (the cue's `can_fire` also requires the player inside `config.missile_rear_arc_deg`, read from the shipped `.tres`),
     - or drop it and log it under DECISIONS `### Phase 15, built in t15` and in `ENEMY.md`.
   - Add a row either way: a front-quarter player gets no salvo (rule kept), or a forward salvo never damages the hull (rule dropped).

### Should fix

6. **`refresh_hull_phase()` has no consumer, and "no heat" is not quite true** (plan line 47-49, 139-140; `heavy_gunship_brain.gd:100, 163-176, 373-375, 417-435`; codegraph `explain hull_phase_changed`: emitted only, no production listener).
   - Epic §2.16's reason for keeping HullPhase ("so its StateLight shows the phase") is not met: the plan's light mapping, like the brain's `_update_light()`, shows mount phases, not the hull phase. On a route the wrapper is dead code with a test pinning it.
   - Advancing `hull_phase` into OVERHEAT also makes the still-connected `_on_gun_phase_changed` count `brain.heat`, because the suspended brain's `phase` stays at its default APPROACH, which `_fighting()` counts. Heat climbs, but no VENT is ever entered, because `enter_phase(VENT)` lives only in `tick()`.
   - Either drop the wrapper and record that the epic's premise was wrong, or keep it and say plainly that it is bookkeeping and that heat still counts. Do not assert `heat == 0`.

7. **The real-physics rows need a speed-up and short params to fit the allotment** (plan line 148-150, 164; `tests/README.md` t14 line).
   - The real-frame waits add up: 0.4 s unfold, 0.3 s heartbeat, the ward's `seconds` (5.0 by default), dart flight, and the partner-death free.
   - At 1× this exceeds t15's 0.8 s allotment and its 1.2 s ceiling before any heavy scene is built (gunship ×N, Carrier, WaveManager).
   - Follow t14's precedent (`test_route_actions_ordnance.gd:659-672`, saved and restored `Engine.time_scale` at 16×), pass a short `seconds`, and say so in the plan.
   - Consider a cheap fixture answering `accepts_ward() == false` instead of a full Carrier for the refusal row, or build the Carrier once in `before_all()`.

8. **Rows are missing for code the plan adds**:
   - The Disruptor hook on a route: `hacker_disruptor.tscn` resolves to the same actions file, and the ability lock is applied at the end of PULSE with the player in range. That is the only route path to `lock_player_abilities()`.
   - `unward()` ending a running ward: tether hidden, shield lapses.
   - `cancel()` (EMP) on a running ward and on a running hijack TELEGRAPH.
   - The describe row should also resolve `hacker_disruptor.tscn`.

9. **The determinism row must seed the brain** (plan line 156-157; `turret_mount.gd:83-88`, `enemy_brain.gd:77-80`).
   - Each mount's start rotation (`rest + _scan_offset`) is drawn from the brain's rng, and an unseeded brain calls `randomize()`.
   - Two hand-built gunships therefore start with different aims and can telegraph on different ticks.
   - Spawn both runs through `WaveManager` with the same seed, or set `Brain.rng_seed` before `add_child()`.

### Nits

10. A described battery duration of 3.82 s excludes the trailing 2.2 s cooldown.
    - A second `battery(port)` cue placed right after the first's described end starts in COOLDOWN and silently loses a burst. The per-part refusal does not catch this, because the first cue has already ended.
    - Note it in the file doc and `ENEMY.md`, like the corvette's "keep its window clear by hand" note (`missile_corvette_route_actions.gd:15-18`).
11. Plan line 85: the call is `show_tether(partner.global_position, SupportShip.TETHER_COLOR)`; `support_ship.gd:78` takes a `Vector2`. Line 97: "`add_child(ward)`" means `ward.add_child(s, true)`.
12. Plan line 20: the twin `partner` is t16 (§2.17), not t17.
13. Type the follower field as `var wave_manager: WaveManager` (null by default). A typed field documents the contract; the cyclic class reference is fine in Godot 4.
14. Override `busy()` in the three subclasses, as the corvette does (`missile_corvette_route_actions.gd:140-141`), so a running battery, pulse or ward reports busy.
15. The ward cue's `target` defaults to `&""`. L11 only checks a present param, so a `ward` cue that omits `target` lints clean and is refused at runtime. A lint change is out of scope, but note it in `ENEMY.md`.
16. The "No VENT" and "nothing after the part dies" rows pass without any t15 code (the brain is never ticked, and `power_down()` is existing code). They are fine as regression guards; say so in their comments so nobody mistakes them for proof of the action.

## Round 2
VERDICT: APPROVED

I re-checked every round-1 finding against the revised plan and the code. All are resolved. Spot checks:

- **#1 (sustain can't be observed):** fixed. The test now hand-ticks the projected shield, calling `_physics_process(dt)` once per follower tick.
  - `_tick()` (`enemy_shield.gd:203-216`) counts `_since_sustain` from that call, so the 2 s "still up" row now fails if `sustain()` is never called.
  - The negative control holds: at 1/64 s, `_since_sustain > 0.3` is first true on tick 20 (0.3125 s), which is inside "heartbeat + 1 tick".
- **#2 (lapsed handling):** fixed. A `lapsed` connection drops the reference, matching the brain (`support_ship_brain.gd:752-759`). The new lapse and re-projection row covers it.
- **#3 (battery isolation):** fixed. The bearing ≈ 67° from the hull is inside both arcs when measured from each mount's own pivot:
  - Example: at 400 px the player is at hull-local (156, 368).
  - From the port part (40, 10) the bearing is ≈ 72°, inside the port arc of 0° ± 80°.
  - From the cannon part (0, 60) the bearing is ≈ 63°, 27° off its 90° rest and inside its ± 35° arc. Both are in range (700 / 900 px).
  - The `cannon()` control at the same spot makes "none from the cannon" a real assertion.
- **#4 (hijack tail):** fixed. The tail is now 0, consistent with `bullet_pool.gd:18` and the dart's own end when its source dies (`hijack_pulse.gd:92-93`).
- **#5 (rear-arc rule):** fixed. The rule is kept, using the same test as the brain's `_missiles_open()` (`heavy_gunship_brain.gd:665-674`). A player-ahead row covers it.
- **Should-fix items:**
  - `refresh_hull_phase()` is dropped. `hull_phase` stays CONTROLLED, so `_on_gun_phase_changed` (`:433-435`) never counts heat. "`heat` stays 0" is now a true regression guard, and the deviation goes to DECISIONS.
  - The 16× bullet row follows t14's `_scale_clock()` (`test_route_actions_ordnance.gd:656-665`). It scales `physics_ticks_per_second` and `max_physics_steps_per_frame` along with `time_scale`, so the step stays 1/60 s, there is no tunnelling, and the 0.3 s heartbeat is not crossed in a single step.
  - The Disruptor, `unward`, `cancel` and seeding rows were added.

Remaining nits (none blocks; fix them while building):
1. **Let the cannon finish turning before its cue fires.** The heavy cannon turns at 0.9 rad/s with a 6° cone. Its seeded start rotation can be up to ≈ 35° (the clamped scan half) off rest on the far side, so ≈ 60° from the target bearing. That is about 1.2 s of turning, longer than the 1.15 s `cannon` window. A `cannon()` cue placed at t ≈ 0 could fire nothing and fail the control row for a reason that has nothing to do with the action. Tick the gunship (or cue it) ≥ 1.5 s in, as the "battery's first burst" risk already notes for authors.
2. The "Out of scope" line still says "the Twin-Laser `partner` (t17)"; line 20 was corrected to t16.
3. Optional: add `hacker_disruptor.tscn` to the describe row's scene list. It shares `hacker_frigate.gd`, so it resolves to the same actions file. The row is cheap and would catch someone giving the Disruptor its own root script without an actions file.

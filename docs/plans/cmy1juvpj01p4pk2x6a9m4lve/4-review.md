## Round 1

VERDICT: APPROVED

Read against the code, not run. No blocking problem found. The notes at the end are to be folded in while implementing; none needs another review round.

### Checked and sound

- **Same door ticks.** `boss_reinforcements.gd:153-187` advances clock, `due`, OPENING, hold and cue exactly as `carrier_hangars.gd:116-146` does (`cue_fresh`, `>= limit - 1e-6`,
  `due = clock + period` at the opening, a full bay retried every tick). `finish_cycle` covers "a cycle under way runs on" when inactive. A11, `test_encounter_reinforcement.gd:270-290`
  and the cue rows (52 / 32 / 128 ticks) only read `door_changed` / `launched` ticks, which the `_sync()` rule reproduces.
- **Same draws.** One `randi_range(1, 0x7FFFFFFF)` per child in both (`carrier_hangars.gd:432`, `boss_reinforcements.gd:575`), same rng object, port before starboard
  (`carrier.tscn:266`, `:299`). A cue draws none, and `_make_drone` keeps `_released`, so the seed row holds.
- **Caps.** Assault gains caps it did not have, but 2 per hangar and 4 in all stay under 3 / 6 (`carrier_config.tres`).
- **Third part is a gun.** `Carrier._on_module_destroyed` and the launcher's handler both run inside `module_destroyed`; PANIC is checked at the top of the next brain tick
  (`carrier_brain.gd:116`), the hangars tick last (`:132`). So the loss is queued first, `pending() > 0` skips the surge, and that opening moves `due`. In Assault a loss queued on a
  spent hangar is dropped by `_open()` (`:428`).
- **Wreck.** `EnemyModule.destroy()` sets `_destroyed` before the signal, so ignoring a wreck in `_sync()` hides `_kill()`'s CLOSED report; `door() == OPENING` on a mid-OPENING
  wreck (`test_carrier_hangars.gd:431`) stays true.
- **Route.** `cue_launch()` refuses only for doors not CLOSED (`:229`); a queued loss cannot open on an inactive launcher, also not after a cue cycle ends (`_runs_on`, `:404`).
- **Death.** `_dying` before the scuttle satisfies `score_tracker.gd:113`. The launcher does not iterate while it scuttles (the core's `destroyed` is not a launch path), `escorts()`
  is a fresh array, and both bosses already scuttle inside the damage callback. Leaving without dying keeps `tree_exiting -> queue_free`.
- **Adoption.** `_on_escort` has the boss; the meta path must stay for `test_idle_tier.gd:241`, `test_squad_comms_routing.gd:201` / `:352` and the tender, and the plan keeps it.
- **`loss_count` from the launch count** departs from the epic's authored 2 but equals it as shipped, and is needed: `test_carrier.gd:109-111` wrecks guns with counts 0.
- **Other readers.** `Mouth` is read only at `test_carrier_hangars.gd:145`, `test_idle_escort.gd:167` and in `carrier_hangars.gd`. No production code walks the hub container's
  children. `carrier.gd` does not become a "spawner" for the determinism sweep (no `.instantiate()`).

### Notes (non-blocking)

1. **`test_idle_escort.gd` needs more than the dead-carrier row and the path.** Its shared fixture `_carrier_world_on()` (`:158-161`) reads the kids on the tick of `emergency_deploy()`,
   and the mid-dock handover rows (`_build_dock_child`) index `children_of(STARBOARD)[0]`. Tick the hangars (not the carrier) for `door_open_seconds` there, as planned for
   `test_encounter_children.gd`.
2. **The leak fallback contradicts the scope lines.** `laser_tender.gd:136` records this very leak for a ship that has route actions and names `RouteFollower`; the bosses have no route
   actions, so they prove nothing. Run `scripts/check-test-leaks.sh` as soon as step 3 compiles, not at step 4. If it leaks, the epic's runtime `load()` in
   `BossReinforcements._spawn()` is allowed: it is the one permitted edit in `global/boss/` despite "Not touched" / "Out of scope". `ReinforcementBay` also names
   `LayoutCompiler`, which names neither class directly but reaches `RouteActions` through the layout scripts: look there next if the first edit does not clear it.
3. **Add a route row for the death.** The plan says the scuttle works in all three contexts, but its death and score rows are brain-driven. One assertion in
   `test_route_actions_carrier.gd` is enough: core destroyed with cue drones out, the drones die with it.
4. **Stale premise:** `test_bullet_pool_container.gd:163` ("a carrier hangar orphan ... sibling of its launcher") stays green because it is hand-built, but describes a launch that no longer
   exists. Reword it, or point it at the escort container.
5. **Stale comments** to update with the docs: `enemy_brain.gd:171` / `:177` and the `_adopt()` comment on the host's last position, `encounter_director.gd:9` ("carrier hangar payloads"
   under the meta route), `docs/enemy-roster.md:367` / `:374`, `carrier/ENEMY.md:159`.
6. **Cosmetic:** with the `max(...)` formula applied after the launcher tick, closing art starts one tick earlier than today (today `_close()` leaves 1.0 for that tick). No test reads it;
   do not chase it in the recording comparison.

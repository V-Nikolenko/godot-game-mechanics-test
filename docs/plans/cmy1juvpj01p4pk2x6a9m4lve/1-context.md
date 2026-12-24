# Context

Task t2 of epic `cmug2hsil009dm52w5pl4ohvk` (Phase 18). The design is the epic plan's §2.2 and the test rows its §4.2, both approved, on the launcher t1
built (§2.1). This directory only settles what they leave open.

## Modules and files involved

| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/enemies/carrier/carrier_hangars.gd` | The Carrier's own launcher (490 lines) | Becomes a front: config onto the bays, door-state translation, door art, dock queries |
| `assault/scenes/enemies/carrier/carrier.tscn` | `Modules/Hangar*/Mouth` | A `Bay` (`ReinforcementBay`) per hangar, `Mouth` under it |
| `assault/scenes/enemies/carrier/carrier.gd` | `_build_hangars()`, `BaseEnemy` death | Driver argument (null until t4), `is_dying()`, scuttle, linger |
| `assault/scenes/enemies/carrier/carrier_brain.gd` | Ticks the hangars, PANIC -> `emergency_deploy()` | Comments only: the call order already gives "loss queued, then deployment" |
| `assault/scenes/enemies/carrier/carrier_route_actions.gd` | `launch` cue through `cue_launch()` | Comments only; the call and its refusals are unchanged |
| `open_space/systems/encounters/encounter_director.gd` | `_on_escort()` / `_adopt()` | `idle_host` from the signal's boss, not only from the `launched_by` meta |
| `global/boss/*` | The launcher | **Not touched** |
| `assault/scenes/systems/score_tracker/score_tracker.gd` | `_on_escort_died()` asks `boss.is_dying()` | Not touched; why `is_dying()` must be true before the scuttle |

Tests: `test_carrier_hangars.gd`, `test_idle_escort.gd`, `test_encounter_children.gd`, `test_sector_hub_patrol.gd`, `test_route_actions_carrier.gd`,
`test_assault_determinism.gd` change. `test_emergent_strike_group.gd`, `test_encounter_reinforcement.gd`, `test_boss_reinforcements.gd` and the two bosses' files stay unedited.

## Existing code to reuse

| Path | What it gives us |
|---|---|
| `BossReinforcements` | Schedule, queue, room, cue cycle, seeds, spawning, container, signal, `scuttle_all()` |
| `ReinforcementBay.mouth_position()` / `launch_direction()` | The dock queries' geometry (`outward_from_part`) |
| `EscortContainer.linger()` | Explosions of the scuttled drones outlive the hull |
| `ScoreTracker._on_boss_escort_spawned()` | Kill score and combo only; nothing while the boss is dying |

## Conventions that constrain this

- Same door ticks and the same rng draws as today for the schedule and the cue (A11 of the emergent replay, the route seed row).
- Config values come from the ship's private config; `carrier.gd` / `carrier_hangars.gd` name neither `RouteFollower` nor `WaveManager`.
- No `Timer` / `_process`: the brain's (or the route action's) tick is the clock.
- `test_carrier.gd` keeps its hangars quiet with `first_launch_delay` 1e6 and both launch counts 0, and wrecks guns: a loss launch must respect that.

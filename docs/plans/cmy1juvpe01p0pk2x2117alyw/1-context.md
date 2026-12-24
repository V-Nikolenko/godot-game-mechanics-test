# Context

Task t1 of epic `cmug2hsil009dm52w5pl4ohvk` (Phase 18). The design is the epic plan's §2.1 and the test rows its §4.1, both approved; this
directory only settles what they leave open.

## Modules and files involved

| Path | What it does | Why it matters here |
|---|---|---|
| `global/boss/boss_reinforcements.gd` | Runs every `Bay` of a boss: door cycle, queue, caps, spawning | Gains the options and methods |
| `global/boss/reinforcement_bay.gd` | One launch point's data and geometry | Gains five exports |
| `global/boss/escort_container.gd` | The `<boss>Escorts` sibling, freed on the boss's `tree_exiting` | Gains `linger()` |
| `space_fortress.gd` / `fortress_brain.gd`, `dreadnought.gd` / `dreadnought_brain.gd` | The only users: `new(...)`, `tick()`, `surge()`, `scuttle_all()`, `activated_bay_ids()` | Must not change in behaviour |
| `assault/scenes/enemies/carrier/carrier_hangars.gd` | The Carrier's own launcher (Phase 10 t8, 14 t8, 15 t17) | The behaviour the new options must be able to reproduce in t2; not touched here |
| `tests/integration/test_boss_reinforcements.gd`, `tests/helpers/fixture_boss_host.tscn` | The launcher's suite and its fixture | New rows appended; old rows and fixture unedited |

## Existing code to reuse

| Path | What it gives us |
|---|---|
| `CarrierHangars.cue_launch / _cue_first / _cue_next / _cue_release / seal_cue_bays` | The cue cycle's exact tick rules (first child on OPENING's last tick, one per tick at spacing 0, hold restarts per child, the call's own tick does not advance the doors) |
| `CarrierHangars.pull_forward / set_support / _room` | Tie rule (module order), scaled period read at the opening, `min(own cap, total cap)` |
| `CarrierHangars.force_open` | The test hook `hold_open()` replaces: no launch counted, `due` untouched |
| `BossReinforcements._open / _launch / _close / _kill` | The door cycle; the new paths go through the same functions |
| `ReinforcementBay.launch_direction()` | Extended by one centre choice |

## Conventions that constrain this

- The owner's tick is the clock; a limit is reached at `>= limit - 1e-6`. The one exception is `linger()`'s `Timer` node, named by the plan: when it runs, nobody is left to tick.
- Opt-in: defaults must keep both shipped bosses bit for bit (same launches, same number and order of rng draws).
- `boss_reinforcements.gd` names `RouteFollower` already; no new class names go in (script-cycle leaks at exit).
- Escorts: only in `EscortContainer`, announced only on `EventBus.boss_escort_spawned`.

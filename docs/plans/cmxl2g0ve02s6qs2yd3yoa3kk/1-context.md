# Context — t15: the §42 acceptance replay (`tests/integration/test_emergent_strike_group.gd`)

Epic `cmug256ua004pm52wdvir9jd0` (Phase 14), plan task key t15. The design is the epic plan's §2.16 (approved); this task only builds
the test and chooses its form from a measurement. No production code is expected to change; if a step does not happen, a §8 number may be
tuned inside its range (logged), never a window widened.

## Modules and files involved
| Path | What it does | Why it matters here |
|---|---|---|
| `open_space/systems/encounters/encounter_director.gd` | `spawn_at()`, `tick()` (encounters, `_tick_reinforcements()`), `comms_enabled`, `_adopt()` | builds the strike group, the channel or none (control), summons the carrier in the break's tick |
| `open_space/systems/encounters/encounter.gd` | sensors (boost edge, `ALLY_DAMAGED` leading + trailing post, `ALLY_DESTROYED`, `FORMATION_BROKEN`), regroup, `engaged()` | A1, A9, A10 |
| `open_space/systems/encounters/encounter_catalog.gd` | `strike_group` (10 members, `reinforcement = carrier_reinforcement()`) | the replay's one definition |
| `global/enemy_ai/squad_comms.gd` | `record` / `log` (`[time, "post"/"react", type, id, kind]`), `boost_started_at`, `formation_broken`, claims | in-memory event log |
| `global/enemy_ai/anchor_idle.gd` | `Lifecycle` incl. REGROUPING | A10 |
| `assault/scenes/enemies/fighter/fighter_brain.gd` | reaction slot, `_latched`, `pass_kind`, `_lead`, probes `latch_was_breach`, `reactions_flown`, `_reaction_kind`, `_claim_msg` | A3, A7 latches |
| `swarm_drone_brain.gd` (`approach_aim`), `razor_drone_brain.gd` (`phase_changed`, `_hold_at` = stop point), `bomber_brain.gd` (`ordnance_kind`), `missile_corvette_brain.gd` (`phase`, `salvo_kind`), `sniper_brain.gd` (`phase` RELOCATE / LOCK), `support_ship_brain.gd` (`ward`, `repaired`), `carrier_brain.gd` + `CarrierHangars.door_changed` | the per-step evidence | A2, A4, A5, A6, A8, A9, A11 |

## Existing code to reuse
| Path | What it gives us |
|---|---|
| `tests/helpers/enemy_ai_harness.gd` | Open Space world with the bare `CharacterBody2D` player |
| `tests/helpers/fighter_reaction_pair.gd` | the hand-tick shape (physics off, `collision_mask = 0`, position integrated from `velocity`), the latch trace, synchronous pool recycling |
| `tests/integration/test_encounter_reinforcement.gd` | door-log and carrier-distance patterns, `_near_tick` |
| `tests/integration/test_encounter_dynamic.gd` | `_expire_ordnance()`; the director world shape |

## Conventions that constrain this
- Hand-ticked at 1/60 s, worlds freed with `free()`, both runs once in `before_all()` (README rule 2), no awaits inside the runs (a yielded
  frame costs ≈ 7 ms headless; ordnance is recycled synchronously instead).
- Gate output ≤ 1 MiB: one summary line per run, at most one 200-line dump per run, full log only under `OS.is_stdout_verbose()`.
- Throw-away scripts in `/tmp` only. No new `.uid` hand-typed (a new `.gd` gets its `.uid` from `--import`).
- Gate-time figures are two-run means; t15's budget = 237 s − the suite's two-run mean at its start.

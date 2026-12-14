# Enemy rework, phase 14: squad communication, idle profiles and emergent encounters — completion report

Epic `cmug256ua004pm52wdvir9jd0`. Plan: `docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md` (revision 7); reviews `4-review.md`. Per-task notes and every deviation:
`docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` -> *Phase 14 - as built* and the *Phase 14, built in tN* notes.

## What was built

| Task | What shipped | Key files |
|---|---|---|
| t1 gate room | rule-4 speed-ups (fighter mates / squad lookups, mover step, probes): 228.31 -> 222.67 s | `fighter_brain.gd`, `fighter.gd`, `squad_controller.gd`, `enemy_mover.gd` |
| t2 channel | `SquadComms`, eight append-only messages, claim slots, brain API, read floor | `global/enemy_ai/squad_comms.gd`, `enemy_brain.gd`, `encounter.gd` |
| t3 sensors | `PLAYER_BOOSTING`, trailing `ALLY_DAMAGED`, `ALLY_DESTROYED`, `FORMATION_BROKEN`; brain posts | `encounter.gd`, 14 brains |
| t4 fighter | marked flank, boost pincer, bomber side, corvette follow; reaction slot | `fighter_brain.gd` |
| t5 swarm / Razor / sniper | boost lead, rear strike, settle on swarm attack | the three brains |
| t6 ordnance | bomber MINE re-choice, Mine Layer re-plan, corvette Dumb salvo | the three brains |
| t7 collapse | `AnchorIdle.Lifecycle.REGROUPING`, 2.5 s regroup | `anchor_idle.gd`, `encounter.gd` |
| t8 support / carrier | direct ward switch + hold, supported hangar launches | `support_ship_brain.gd`, `carrier_hangars.gd` |
| t9 definitions | seven combinations and the strike group | `encounter_catalog.gd` |
| t10 reinforcement | the carrier arrives once, engaged, and launches | `encounter_director.gd` |
| t11-t13 idle | `IdleProfile` and its use by 13 families, escort and dock legs | `idle_profile.gd`, brains |
| t14 idle tier | far calm IDLE members think every 6 ticks | `enemy_brain.gd`, `base_enemy.gd`, `enemy_mover.gd` |
| t15 acceptance | the §42 chain with a comms-off control | `tests/integration/test_emergent_strike_group.gd` |
| t16 docs | dossier, DECISIONS, tests/README.md, PROJECT.md convention, CLAUDE.md bullet closed (module docs and ENEMY.md files were updated by the tasks that built each part) | docs only |

## How it was verified

- **Gate:** `bash /agent/verify.sh` per task and at the close: GATE PASS, GUT `Time` 233.82 s (3822 tests; ceiling 240 s, the phase's own line 237 s). See `tests/README.md` -> *Gate time*.
- `test_sector_hub_patrol.gd` is green with no edited assertion; no Phase 13 row was widened.

## Deviations and open items

Full list: DECISIONS.md -> *Phase 14 - as built*. Headlines: the encounter sensors go through a `_CommsTap`; the §42 replay runs on seed 9 with the turn-back at 300 px/s, A8's control dropped (owner decision),
and the boost waits for the corvette's HOLD_ARC; hangar children with an `idle_host` are never tiered; hub idle motion is no longer bit-identical to Phase 13 (the think tier).

## Known gaps

**Nothing was play-tested.** Whether a pincer reads as "because the sniper marked me" (a fighter reaction is flown on its next attack run, measured 10-12.5 s after a boost), whether idle profiles look alive,
whether the collapse is visible, and every number the plan marks *judgement* are untested starting values; the proofs are hand-ticked GUT rows with behavioural controls. Deferred: attack tokens and morale (Ph16),
squad cover and Razor debris inspection (Ph19), a ring round a structure and the `Hazards` pre-filter (Ph17), Assault channels (Ph15), barks / HUD tells (Ph17), reactions for the Gatling, Ram,
Hacker / Gunship as receivers, bosses and turrets, real hangar docking, dormancy.

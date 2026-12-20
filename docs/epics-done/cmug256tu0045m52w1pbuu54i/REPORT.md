# Enemy rework, phase 13: Open Space EncounterDirector and encounter-owned enemy lifecycle — completion report

Epic `cmug256tu0045m52w1pbuu54i`. Plan: `docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md` (revision 4); reviews `4-review.md`. Per-task notes and every deviation:
`docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` → *Phase 13 - as built* and the *Phase 13, built in tN* notes.

## What was built

| Task | What shipped | Key files | Commit |
|---|---|---|---|
| t1 regroup | `Steering.regroup()` / `ring_slot()` / `lead_target()`, `EnemyMover` wrappers | `global/enemy_ai/steering.gd`, `enemy_mover.gd` | `245a84e` |
| t2 lifecycle | `AnchorIdle.Lifecycle`, track grace, search, leash, `hold_home`, `EncounterTether` | `anchor_idle.gd`, `encounter_tether.gd` | `96e15a6` |
| t3 brains | 17 brains on `new_anchor_idle()`, 13 on `return_home()` | `*_brain.gd`, `enemy_brain.gd` | `e5a7067` |
| t4 threat | `ShipConfig.threat_cost` on every config | `ship_config.gd`, `*_config.tres` | `a41f17b` |
| t5 director | `EncounterDirector`, `Encounter`, catalog, hub migration (16 encounters, 17 entries, same seeds) | `open_space/systems/encounters/`, `sector_hub.gd` | `c782c62` |
| t6 children | Adoption routes 2-4 (escort signal, `launched_by` meta) | `carrier_hangars.gd`, `laser_tender.gd`, director | `9d3b22d` |
| t7 placement | `SpawnPlacement`, `PlacementContext`, `EncounterObjective`, 1200 px view floor | `spawn_placement.gd` | `624e2a2` |
| t8 dynamic | scout / sniper ambush / heavy patrol / convoy, budgets, pacing, instance leash | `encounter_director.gd`, `encounter_catalog.gd` | `840f54c` |
| t9 cleanup | dwell cleanup, ambient respawn | `encounter.gd`, director | `802770a` |
| t10 salvage | `SalvageDrone`, brain, config, payout | `assault/scenes/enemies/salvage_drone/` | `68fefd1` |
| t11 event | `salvage_event()`, `try_spawn_event()` | director, catalog | `c9c90fe` |
| t12 art | cargo-drone sprite (48 × 48, drawn by script) | `assault/assets/sprites/enemies/salvage_drone/` | `56488dc`, `8a41f92` |
| t13 gate | `test_open_space_no_camera_despawn.gd` | tests | `f9d0c9c`, `f8ba2e2`, `4f0caa8` |
| t14 docs | module docs, roster, 13 ENEMY.md, CLAUDE.md, dossier, DECISIONS | docs only | (this run) |

## How it was verified

- **Gate:** `bash /agent/verify.sh` per task; closing `scripts/gate-time.sh`: 3540 tests / 299710 asserts passing, GUT `Time` 232.131 s (ceiling 240 s, Ph12 close 222.3 s), output 457545 bytes. See `tests/README.md` → *Gate time*.
- `test_sector_hub_patrol.gd` is green with no edited assertion (the hub keeps its seeds, anchors and container).

## Deviations and open items

Full list: DECISIONS.md → *Phase 13 - as built*. Headlines: the view floor of 1200 px overrides the spec's 500 / 1000 px example distances; the dynamic leash has a fight term and the anchor is bounded to 2000 px from the
player; `hold_home` keeps home members idle while a mate is leashed; the Salvage event has its own rng and returns `PACING`; the Salvage sprite was drawn by script, not PixelLab; the Dreadnought counts as engaged
only within 1500 px of the player (it nulls its idle while hunting).

**Nothing was play-tested.** Pacing, leash feel, search duration, the Salvage chase and the new sprite are verified by hand-ticked and measured GUT rows only; every number the plan marks *judgement* is an untested starting value.

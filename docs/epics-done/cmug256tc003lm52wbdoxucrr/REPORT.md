# Enemy rework, phase 12: Dreadnought hunting boss — completion report

Epic `cmug256tc003lm52wbdoxucrr`. Plan: `docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md` (revision 4); reviews `4-review.md`. Per-task notes and every deviation:
`docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` → *Phase 12 - as built* and the *Phase 12, built in tN* notes.

## What was built

| Task | What shipped | Key files | Commit |
|---|---|---|---|
| t1 gate room | −13.7 s of GUT time (rules 1 and 4) | `squad_controller.gd`, `enemy_world.gd`, fighter brain, 13 test files | `368381b` |
| t2 bays | `ReinforcementBay.Trigger.ON_OWN_DESTROYED` | `global/boss/` | `0497734` |
| t3 missile fan | `MISSILE_FAN`, `fan_count` / `fan_spread_deg`, its head | `rocket_battery_mount.gd`, `missile_fan_mount.tscn` | `c7d9331` |
| t4 torpedo | `energy_torpedo.tscn`, `TORPEDO_TUBE` | `enemy_ordnance/`, `torpedo_tube_mount.tscn` | `f6173fe` |
| t5 wake hazard | `EngineWake`, `damage_exempt_group` | `assault/scenes/hazards/engine_wake/` | `18e2d57` |
| t6 shell | armoured 208 × 448 hull, eight parts, two tracks, fixture | `dreadnought/`, `dreadnought_fixture.gd` | `eafb43e` |
| t7 movement | heading model, hunt, jets, leash, engine loss, Assault stadium | `dreadnought_brain.gd` | `223afcd` |
| t8 weapons | broadsides, fan, torpedo, per-part gate, extreme phase | same | `428836f` |
| t9 wake | puffs behind each live engine | same | `e456b9a` |
| t10 ram | LINE_UP / WIND_UP / CHARGE / RECOVER, `RamLane`, `edge_limit` | `ram_lane.gd` | `d45a8ed` |
| t11 interceptors | bays breach from their own wreck | scene bays | `05f07c0` |
| t12 density | measured Assault launches in six states | `test_dreadnought_density.gd` | `6225f8b` |
| t13 art | 23 PNGs, stumps, `DreadnoughtChunk` | `assault/assets/sprites/enemies/dreadnought/` | `a279644` |
| t14 hub | draw 22, 4800 ring at 135° | `sector_hub.gd` | `e9e8c56` |
| t15 docs | module docs, roster, ENEMY.md checklist, CLAUDE.md, dossier, DECISIONS | docs only | (this run) |

## How it was verified

- **Gate:** `bash /agent/verify.sh` (import, boot, GUT) per task; the closing run is recorded in `tests/README.md` → *Gate time* (Phase 12 close line).
- **New gate files:** `test_dreadnought.gd`, `_movement`, `_weapons`, `_wake`, `_ram`, `_reinforcements`, `_density`, `_sprites`, `_incoming_damage_paths`, `test_engine_wake.gd`, plus rows in the turret-mount, boss-reinforcement, hub-patrol, roster and boss-phase-rule gates.

## Deviations and open items

See DECISIONS.md → *Phase 12 - as built*. Headlines: `DreadnoughtBrain.phase` is a field; the ram's line-up cap is 6.5 s; the charge's `edge_limit` tests the bounding circle; the chunk has its own seeded rng; no level placement (Ph15).

**Nothing was play-tested.** Fairness, density and readability are verified by hand-ticked and measured rows only; the tuning numbers marked *judgement* are untested starting values, the art was judged on still composites, and the chunks were never seen in motion.

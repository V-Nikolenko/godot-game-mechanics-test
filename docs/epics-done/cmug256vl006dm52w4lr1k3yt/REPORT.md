# Enemy rework, phase 17: roster readability pass, design checklist audit and cleanup — completion report

Epic `cmug256vl006dm52w4lr1k3yt`. Built 2026-12-23 to 2026-12-24 on `agent/auto-dev`. **Nothing in this phase was play-tested,
and nobody has seen the game run:** every picture was judged as a still, every number is judgement or a measurement of a file.

The whole roster now fits on one page: [`docs/enemy-roster.md`](../../enemy-roster.md) → *Roster at a glance*.

## What was built

| Task | What shipped | Main files | Commit |
|---|---|---|---|
| t1 | Nine orphan art files, unused enemy members, the unused `LevelResource` loader chain and `DefenseProfile.apply_alternate()` deleted | `assault/assets/sprites/enemies/`, `defense_profile.gd`, `wave_manager.gd` | `3cb7457` |
| t2 | No dead or mirror number in an enemy config: three fields deleted; both bosses read their phase thresholds from config through `BossPhaseDriver.own_phase()` | `boss_phase_driver.gd`, `space_fortress.gd`, `dreadnought.gd` | `cb6381c` |
| t3 | White means "aim frozen", on routes too; `critical` boss cores blink orange; a cyan light on the Shield Generator | `route_dash.gd`, `ram_corvette_brain.gd`, `swarm_drone_brain.gd`, `state_light.gd` | `014c767` |
| t4 | Warning lights scaled to the hull | 22 enemy scenes, `test_state_light_sizes.gd` | `91c8594` |
| t5 | The Bomber opens its bay doors and glows yellow before a drop; a `bay` route action, cued in level 1 | `bomber_brain.gd`, `bomber_route_actions.gd`, `bomber_bay_open.png`, `level_1_layout.tscn` | `d96caa7` |
| t6 | The edge measurement, the rim tool and the readability / size gate | `scripts/lib/sprite_edge.gd`, `scripts/rim-sprite.sh`, `test_sprite_readability.gd` | `ce99c98` |
| t7, t8 | Cool edges on the small ships, specialists, structures, heavies and the Dreadnought hull | enemy PNGs | `9d1da45`, `202dbdd` |
| t9 | Red edges on rockets and mines; the Fortress core ring and the Razor shot moved off the legacy orange bolt (`ring_round.tscn`) | projectile PNGs, `enemy_rounds.gd` | `04f816d` |
| t10 | A gold Bonus Drone | `bonus_drone.png` | `b8198cd` |
| t11 | A bigger Razor Drone whose wings can be hit (hurtbox r 18) | `razor_drone.tscn`, `razor_drone.png` | `5d714bc` |
| t12 | A bigger Missile Corvette | `missile_corvette.png` | `926778f` |
| t13 | Every enemy runs one spec in both worlds | `tests/helpers/mode_specs.gd`, `test_mode_compatibility.gd` | `a553afa` |
| t14–t16 | A combat verb, the 17-row checklist and a *Known gaps* line for every enemy | every `ENEMY.md`, `test_enemy_docs.gd` | `ee6b2b4`, `31c66b7`, `f65e4fd`, `db8d93a`, `6b8cc7d`, `ff64ea2` |
| t17 | The roster page and its gate, `game-structure.md` rewritten, stale lines fixed in the roster, module docs, `CLAUDE.md` and `tests/README.md`; the readability `PENDING` list removed; this dossier | `docs/`, `test_enemy_docs.gd`, `test_sprite_readability.gd` | this run's commit |

**First-pass roster (IDEAS §36):** all thirteen (eleven combat types and two bosses) were already built and placed; the table in
`enemy-roster.md` records where.

## How it was verified

- At the close (`scripts/gate-time.sh`, 2026-12-24): 4329 of 4329 tests in 245 scripts passed, GUT `Time` **206.6 s** (Phase 16
  closed at 203.65 s; this phase's line is 215 s, the ceiling 240 s), gate output 487 KB of 1 MiB. `bash /agent/verify.sh` passed.
- New gates: `test_sprite_readability.gd` (+ `tests/unit/test_sprite_edge.gd`), `test_state_light_sizes.gd`,
  `test_mode_compatibility.gd`, `test_enemy_docs.gd`. Each check has a synthetic case proving it can fail.
- Both `PENDING` lists (readability, checklists) are empty and removed.
- **What the gate cannot cover:** whether an edge looks good, whether white is noticed in time, whether the bay doors read at
  speed, and whether a checklist answer is true. `test_mode_compatibility.gd`'s Assault half is the corridor-constrained brain;
  for route ships it only checks that route actions exist. A few families (Carrier, Support Ship) reach their checked state on the
  first tick.

## Decisions and course changes

- **Plan review: two rounds.** Round 1 `CHANGES_REQUESTED` (12 findings; the blocking one was that the size check started from the
  wrong list of undersized ships). Round 2 `APPROVED` with five minor findings. Of those five: the Fortress test position (2) and
  the two boss tests that would have compared settings with themselves (3) were handled, and the Razor's shorter round life (5:
  8 s / 1400 px instead of 18 s / 2400 px, still beyond the screen) is noted in its `ENEMY.md`. **Two were not built:** (1) the
  Bomber's bay warning stays latched until the phase changes or the line is re-chosen, so it can show yellow for seconds and then
  drop nothing; (4) the Dreadnought's ram engine lights turn white when the charge starts, not when the line freezes.
- **The Razor Drone is the one gameplay change:** its hurtbox grew, which breaks Phase 6's "no ship hurtbox is larger than its
  body". One consequence: a Razor flown into a still wreck takes its contact damage once (`test_wreck.gd`).
- **Scope against the epic text:** the edge pass covers every sprite that fails a measured rule, not only art not redone in its
  own phase (that would have been the Bonus Drone alone). Retired enemy scenes and configs were already gone. 27 of 28 enemies
  already had a both-modes test, so §40 became one gate plus the Bonus Drone.
- **The brains' Assault code stays** (Phase 15 left it open): it drives the Fortress's hangar drones and any `OWN`-motion ship.
- **t17:** the roster gate takes a variant's own question where its *Variants* paragraph states one (the Hacker Disruptor), else
  its base's.

## Numbers

| Value | Number | From |
|---|---|---|
| Outline contrast | 3:1 within 2 px | XAG 102; the reach is judgement |
| Readable share floor | 60 % of the outline, on hub space (0.04, 0.04, 0.08) and clouds (0.81, 0.87, 0.94) | judgement |
| Rims | (0.33, 0.45, 0.62) hulls, (0.80, 0.30, 0.30) rockets | judgement, prototyped on stills |
| Light scale by drawn length | ≤ 40 px 1.0, ≤ 120 px 1.5, above 2.0 | judgement |
| Bomber bay warning | `bay_open_seconds` 0.5; at least 0.25 s of yellow | the Phase 16 telegraph floor |
| Razor hurtbox | r 18 (body 12.5) | judgement, fitted to the redrawn wings |
| Size classes | per enemy in `test_sprite_readability.gd::SIZE_CLASSES` | the owner's §21.3 bands |

## Hand-overs declined (plan §6)

Earlier phases pointed some of these here. None was built.

- **Separate ideas, the owner's call:** all audio (the project has no sound; the `EventBus` seams stay); HUD work (the off-screen
  attacker marker, which is **the largest readability gap left**; boss, part and cooldown displays; barks; a Salvage Drone
  indicator); per-part score; placing the Hacker Disruptor (new content, needs a play-test).
- **Phase 18:** Heavy Gunship self-hits, Carrier and Heavy Gunship behaviour, "one more gun" for bosses. Phase 14 also named
  Phase 18 for defense-site encounters, squad beams and re-pairing lone Twin-Laser Drones, so Phase 18 decides those.
- **Phase 19:** damaged looks for plain hulls, wrecks of capital ships, hull line of sight.
- **Phase 20:** beam, mine and hazard difficulty, attack tokens, morale, a re-audit of Phase 18–19 behaviour.
- **The owner's call:** an idle ring around an actual structure (Phase 4), player knockback from anything but armour contact
  (Phase 7).
- **Polish not taken:** muzzle flash, spinning barrels, spin-up particles, muzzle offsets turning with the nose, the drifting
  mine's nozzle, the `Hazards` query pre-filter, squad reactions for the families that have none.
- **Not touched:** unused racer, menu and icon images; Infiltration; a shader outline; the backgrounds.
- **Mine, minefield and EMP starting values** (Phases 7 and 9) need a person: items 8–10 below.

## Known gaps

- **Nothing was play-tested.** Contrast was measured on stills with no code-drawn effects, no stars and no level surface layer.
- **Two review findings not built** (above): the Bomber's warning can show with no drop; the Dreadnought's ram turns white late.
- **Telegraphs still missing** (Phase 20): the Fortress's spread, pulse and artillery batteries and the Dreadnought's broadsides
  warn only by the turning head; the Fortress core ring has no warning; neither boss's root light is driven. Each other open gap
  is on its enemy's *Known gaps* line.
- **`BaseEnemy` does not guard against dying twice** (from reading the code in t13, not reproduced): a second lethal hit in the
  same frame would emit `died` again, replay the explosion and could leave a second wreck. The score is protected.
- **Found while rewriting `game-structure.md`, older than this phase, not fixed, and worth fixing first:**
  `cutscenes/intro/intro_cutscene.tscn`'s `next_scene_path` and the Voeter K05M assault mission's `scene_path` name
  `res://assault/scenes/levels/level_1.tscn`, which does not exist (level 1 is at `assault/scenes/levels/edelia/1/level_1.tscn`),
  so a first launch cannot get from the intro into level 1. The Fortuna race mission's `scene_path` is an absolute Windows path.
  Nothing in the gate checks a scene path held in a string.
- **A route big asteroid never one-shots** (found by reading the code while checking the docs, older than this phase, not
  reproduced in play): `AsteroidBase.current_contact_damage()` needs `velocity`, which a route ship never writes, so flying into
  a fast big asteroid in level 1 costs 40 instead of 9999. Not fixed: it is a damage change. `HAZARD.md` says what happens today.
- The gate-time line is 215 s; see the figure above. Phases 18–20 have the room up to the 240 s ceiling.

## Play-check list for the owner

1. **Hub patrols at cruise zoom.** Fly past each group. Can you tell the ships apart, see their edges against space and read their
   warning lights? Do the edges stay quieter than bullets? Include the redrawn Missile Corvette.
2. **Level 1 rams and swarm drones.** Is the white "aim frozen" flash noticed in time to dodge?
3. **Level 1 bombers.** Do the open bay doors and yellow light read at speed, before the drop?
4. **A Missile Corvette salvo over the clouds.** Can you see and follow each rocket?
5. **Both boss cores at critical** (Fortress in level 1, Dreadnought in the hub). Does the orange blink read as "critical" and not
   as "about to fire"?
6. **The Bonus Drone.** Does it read as a prize to shoot and not as a threat?
7. **The Razor Drone at its new size.** Is it fair to hit, and still a small ship?
8. **Density: the hub minefield and a Mine Layer trail.** Nine mines in a 200 px radius, six per Mine Layer pass; a mine triggers
   at 80 px, warns for 0.25 s and blasts 48 px. Is there a way through, and is the warning enough?
9. **A homing mine.** It notices at 260 px, chases at 60 px/s and turns at 2 rad/s. Is it a threat without being unfair?
10. **EMP.** The EMP mine (190 px, 2 s, in the hub minefield), the hub EMP zone (radius 260; 1 s warning, 4.75 s quiet, 2 s lock)
    and your own EMP Blast (5 s stun, 15 s cooldown). Is each lock noticeable, short enough and worth avoiding?

## Links

- Epic plan directory: `docs/plans/cmug256vl006dm52w4lr1k3yt/` (`1-context.md`, `2-research.md`, `3-plan.md`, `4-review.md`,
  `tasks.json`).
- Phase hand-over: `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` → *Phase 17* and *Phase 17 - as built*.
- Key commits: `014c767` (state language), `ce99c98` (readability gate), `a553afa` (both-modes gate).

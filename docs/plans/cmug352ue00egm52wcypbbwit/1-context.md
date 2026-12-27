# Context — Phase 20: jammer-linked turrets, escort bait, difficulty of the Phase 18–19 behaviour, audit rerun

Read at commit `8be22d07`. Line numbers are from that commit. "Measured" = run in a scratch copy of the project under `/tmp`; nothing in the
repository was changed. The scope check and the recommendations are in [`2-research.md`](2-research.md).

## Requirements from the attached documents

| # | Requirement (IDEAS section, short quote) | State today |
|---|---|---|
| R1 | §6.5 turrets "connected to a jamming or power structure. Destroying the power source can disable the entire turret group" | Power: built in Phase 8. Jamming: **missing** |
| R2 | §6.6 "Enemies can deliberately fight around it because the structure is part of their tactical advantage" | Only through the player's lock; no enemy gains anything |
| R3 | §6.1 "bait it into a carrier escort" | **The damage already works** (measured below). No test names it, and a Corvette almost never meets a Carrier |
| R4 | §29 Easy "slower decisions, larger telegraphs, fewer coordinated attacks"; Hard "better prediction, tighter coordination, shorter attack cooldowns"; Very Hard "additional behavioral branches, not huge HP inflation" | Applied up to Phase 16. For Phases 18–19 only cooldown-type numbers, one telegraph and one cap are tuned; **no Very Hard branch on any heavy ship** |
| R5 | §1.1, §1.2, §43 verb, movement signature, checklist | All 28 files have them; the changed rows need the fixes listed below |
| R6 | §21.1 gameplay lights, §23 visual states | Several warnings are missing or hidden (table below) |
| R7 | §21.2, §21.3 edges, size classes | Gated for hulls, rockets and mines; still green |
| R8 | §40 one test per enemy in both modes with the same specification | Gated by `test_mode_compatibility.gd`; the two bosses have no `phases` entry there |
| R9 | §40 tests for the jammer link, the bait and the new tier branches | Missing |
| R10 | `ENEMIES.md` brought up to date | It still describes the pre-rework roster. The living document is `docs/enemy-roster.md` |

## Modules and files involved

| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/structures/turret_group/turret_group.gd` | Spawns turrets as siblings, one `owner_group`, stagger, `add_power_provider()` | Where the link belongs. `_powered` goes false once and for good |
| `turret_group/presets/hub_defense_site.tscn`, `assault_pair.tscn` | The two groups placed in the game | The hub group stands inside the sector jammer's field and is not linked to it |
| `assault/scenes/enemies/jamming_structure/jamming_structure.gd` (+ `sector_jammer/`, `pulsed_jammer/` scenes) | Tower with a child `HazardField`; `apply_emp()` calls `field().suppress()` | Has no `set_turret_group()`, no owner group, no link |
| `defense_turret/defense_turret.gd`, `defense_turret_brain.gd` | Builds mounts; `set_powered(false)` is permanent; answers EMP | Members the link acts on |
| `defense_turret/mounts/turret_mount.gd` | Cooldown at `:169` and `:348`; `pool_period_factor` `:78`; `lead_blend` `:61` | The seam for a faster linked cadence. Every variant uses the same two cooldown lines |
| `mounts/turret_mount_builder.gd` | Sizes pools, applies difficulty to gun mounts only | A shorter linked cooldown must be known before `pool_specs()` runs |
| `global/hazards/hazard_field.gd` | `phase()`, `is_suppressed()`, `suppress()` | "The jammer is lit" is already a question it answers |
| `projectiles/enemy_rockets/enemy_rocket.gd` | Impact HitBox mask 128 + 512; damage dealt by the target's `HurtBox` | The bait needs no change here |
| `global/enemy_ai/cover_detour.gd` | Rockets go round wrecks and asteroids, never round ships | Must stay blind to ships, or the bait stops working |
| `global/enemy_ai/enemy_difficulty.gd` | Factor table, `DIFFICULTY_LEVERS` / `_VALUES` / `_FLOORS` / `_CEILINGS` | The only way to tune. Bools and ints work through `_VALUES` |
| `carrier/carrier_config.gd`, `carrier_brain.gd`, `carrier_route_actions.gd` | Ladder, side beam, ram, attack gate | Main target of R4 |
| `heavy_gunship/heavy_gunship_config.gd`, `heavy_gunship_brain.gd`, `heavy_gunship.gd:59` | Bands, vent, wall, cover boost, `rocket_difficulty_cap()` | Main target of R4 |
| `space_fortress/fortress_brain.gd`, `dreadnought/dreadnought_brain.gd` and their configs | Danger-zone station choice, herding, ram, battery ticks | R4 (tactics) and R6 (missing warnings) |
| `open_space/systems/encounters/encounter_catalog.gd` | Twelve dynamic encounters | Where a Corvette and a Carrier could meet (R3) |
| `assault/scenes/levels/edelia/1/level_1_layout.tscn` | Carrier cues (8), Gunship cues, a lone jammer at 62.0 s | Route ships are always Normal, so Assault tiers are cue masks |
| `tests/helpers/difficulty_inequalities.gd`, `difficulty_pool_rules.gd`, `mode_specs.gd` | Fairness registry, pool registry, both-modes table | Every new tag or branch owes entries |

## Existing code to reuse

| Path | What it gives us |
|---|---|
| `TurretGroup.owner_group`, `members()`, `tree_exiting` handling | Membership, friendly-fire exemption, clean-up when a member drifts out |
| `BaseEnemy.apply_emp(seconds, source)` on turrets | A ready "stunned" state: every mount stops, the `EmpStatic` overlay shows, fire resumes by itself. Use it for the shock when the jammer dies |
| `PowerSource._refresh_lines()` | The line-to-each-member drawing to copy, in the jammer's amber-white |
| `TurretMountSlot.pool_period_factor` | Sizes a pool for a shorter period in advance |
| `CarrierConfig` / `CarrierBrain._tick_beam_clock()` (`carrier_brain.gd:1034`) | One clock for the side beam; a branch can make it due again |
| `EnemyBeam.start(telegraph_override)` | A tuned warning without touching the beam scene. No owner passes it today |
| `HeavyGunshipBrain._find_cover()` / `_boost_to()` (`:642`, `:659`) | Cover choice already usable from another phase |
| `SniperConfig.decoy_telegraph` `[false, false, false, true]` | The pattern for a Very Hard branch as a config bool |
| `RamCycle.line_frozen()` | The freeze moment; the Carrier already turns white on it |
| `heavy_gunship_brain.gd:893-923` | Per-part light driving to copy for the bosses' batteries |
| `tests/integration/test_turret_group.gd`, `test_enemy_rockets.gd`, `test_carrier_hangars.gd::_screen()` | Harness helpers for all three new test families |

## Conventions that constrain this

- **Difficulty** ([DECISIONS](../../ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md) → *Phase 16*): Normal is identity bit for bit. Never tagged, by glob:
  `*health*`, `*damage*`, `*speed*`, `*radius*`, `*range*`, `shield_*`, `hazard_*`, `wreck_*`, `mine_*`, live caps, `stabilise_seconds`. Ladder
  thresholds and part HP are never tuned. A kept fairness rule over a tagged field goes in the registry. A period that restarts a weapon stays
  above that weapon's busy time. Floors: telegraph 0.25 s, decision 0.1 s.
- **Route ships are always Normal.** Assault difficulty is `difficulty_mask` on spawns, cues and events. A new difficulty-only spawn is the last
  child of its wave.
- **On a route a phase never adds an uncued action** (Phase 18).
- **Jammer rules** (Phase 9): seekers fly straight in a lit field; `avoid_weight` 0; hub jammers sit directly under `EnemyContainer` (sweep C reads
  the direct children); no jammer in an `ENEMIES_CLEARED` section; no sector jammer in Assault (lint L13).
- **State language** (Phase 17): yellow = winding up, white = aim frozen, red = live, orange = venting or critical, cyan = shielding, off = dead.
  Wrecks, parts and overlays are never rimmed.
- **`BulletPool`s, beams and rings** exempt the owner group only, so anything that belongs to a group must join it.
- `carrier_hangars.gd`, `carrier.gd` and `laser_tender.gd` may not name `RouteFollower` / `WaveManager`; weapon scripts may not name `HullReach`.

## Dependencies and blast radius

- `TurretGroup.add_power_provider()` has one production caller (`spawn_members()`) and one test. A separate link method leaves it untouched.
- `TurretMount`'s cooldown lines serve every gun of the turret, Gunship, Carrier, Fortress and Dreadnought. A link factor must default to 1.0 and be
  written by the group only.
- `JammingStructure` is used by `mode_specs.gd`, `test_jamming_structure.gd`, `test_emp_blast_module.gd`, `test_emp_zone.gd`, `test_enemy_dual_mode.gd`,
  `test_ph9_sprites.gd` and the hub sweeps.
- Any new entry in `EncounterCatalog.hub_dynamic()` changes `test_encounter_dynamic.gd` (it pins twelve ids).
- Changing `carrier_side_beam` timing touches `carrier_brain.gd:1078` (the Assault floor reads `beam.telegraph_seconds`),
  `_check_carrier_side_beam_fits_period`, `carrier_route_actions.gd` and `test_carrier_side_beam.gd`.
- Level 1 cue changes near 65 s can fail `test_level1_patterns.gd`.

## Measurements

**Bait (R3).** A real Corvette fired three rockets at a player, with the Carrier (at 800 px) and its two launched drones, which hold the line
to the player, in between; real physics, one run a row. A drone has 30 HP. Pursuit hits for 18, Dumb for 16, a Cluster fragment for 8.

| Mode | Case | Hits on escorts |
|---|---|---|
| Open Space | Player still, Corvette 1500 px out on the same line, Pursuit | 1 |
| Open Space | Corvette 50 / 100 px off the line | 2 / 2 (one or two drones; both on one drone kills it) |
| Open Space | Corvette 150 / 250 / 400 px off the line | 0 / 0 / 0 |
| Open Space | Player moving across at 200 px/s from the start | 0 |
| Open Space | On the line: Dumb / Cluster / Warhead | 1 / 1 / 0 |
| Assault | Six player and Corvette placements, Pursuit and Dumb | hits in 4 of 6, 16 or 18 each |

So the damage path works in both modes and needs no change, but the bait is **positional**: the player must line up within about 100 px and hold
that line. Rockets off the drones' line hit the Carrier's own parts instead. The Carrier's own Pursuit bank (from `core_exposed`) should hit its
escorts too, since `rockets_pass_through()` spares only the ship (read from code, not run).

**Hub friendly fire (new bug).** With the player 480 px west of the hub defence site, the site's own beam hit the hub's sector jammer five times in
30 s (260 → 210 HP). Two other bearings: no hit. The jammer is not in the site's owner group.

**A faster linked cadence.** 40 s at the hub site, player circling at 420 px and 200 px/s, one run per row:

| Cooldown × | Lead + | Burst rounds | Lance shots | Heavy beam shots | Rounds passing within 20 px |
|---|---|---|---|---|---|
| 1.0 | 0 | 104 | 16 | 15 | 7 |
| 0.75 | 0 | 127 | 19 | 18 | 14 |
| 1.0 | 0.25 | 104 | 15 | 16 | 9 |
| 0.75 | 0.25 | 125 | 19 | 18 | 17 |

At the `assault_pair` (260 px circle) the same change gave 10 → 0 near passes. Cadence is a dependable effect (+22 % rounds); better lead is not
visible in one run and may help a circling player.

**Per-difficulty numbers as built** (Easy / Normal / Hard / Very Hard):

| Number | Values | Note |
|---|---|---|
| Broadside wall warning | 0.78 / 0.60 / 0.51 / 0.48 s | leaving the wall takes 0.475 s, so Very Hard has 5 ms to spare and **no registry rule guards it** |
| Broadside wall cooldown | 3.38 / 2.60 / 2.08 / 1.95 s | inherited from the mount maps |
| Carrier battery / bow / stern warning | 0.52 / 0.40 / 0.34 / 0.32 · 0.91 / 0.70 / 0.60 / 0.56 · 0.39 / 0.30 / 0.255 / 0.25 s | inherited |
| Carrier side beam period / warning | 11.7 / 9 / 7.2 / 6.75 s · **1.2 s at every level** | the beam scene is never tuned |
| Gunship vent / emergency period | 2.86 / 2.2 / 1.87 / 1.76 · 6.5 / 5 / 4 / 3.75 s | |

The Phase 18 report says the wall and the stern gun are untuned. That is wrong: they inherit the gun mounts' cooldown, warning and lead.

**Gate baseline.** `scripts/gate-time.sh` on a clean copy: 4637 of 4637 tests, GUT `Time` **220.1 s**, total 240.1 s, output 492085 bytes.
Slowest file `test_fighter_squad.gd` 36.2 s, almost all of it one 168-layout sweep. The next seven files are already at 16× and mostly CPU-bound,
except `test_wreck_spawning.gd` (7.3 s wall, 3.6 s CPU) and `test_enemy_ordnance.gd` (5.9 s, 1.9 s).

## Pre-audit of what Phases 18–19 changed

Read from code and scenes; draw order was reasoned from the scene tree and texture alpha, not rendered.

| # | Finding | Where | Suggested fix |
|---|---|---|---|
| A1 | **The Carrier's hull light is drawn under its core.** The light is at (0, 0) before `Modules`; the core art is fully opaque in its centre 16 × 16 px (measured alpha 1.0 on all three states). Every yellow gun warning and the ram's white line up under it | `carrier.tscn:178`, `:206`, `:426` | Move the light or raise its `z_index` |
| A2 | Fortress spread, pulse and artillery batteries show no warning | `fortress_brain.gd:682` | Drive each battery's `Light` from `mount.phase()`, as the Gunship does |
| A3 | Dreadnought broadsides show no warning | `dreadnought_brain.gd:403` | Same |
| A4 | Those boss `Light` nodes come before `MountSlots`, so the gun heads would cover them; the Gunship's come after | `space_fortress.tscn:290` / `:502`, `dreadnought.tscn:321` / `:489` | Reorder or raise |
| A5 | Fortress core bullet ring fires with no cue; the core light is busy with the orange blink | `fortress_brain.gd:720` | A short cue while `_core_ring_left` is small, with a rule for who owns the light |
| A6 | Dreadnought ram lights turn white at the charge, not at the freeze | `dreadnought_brain.gd:930` | COMMIT once `_ram.line_frozen()`, the Carrier's rule |
| A7 | Both bosses' root `StateLight` is never written | `space_fortress.tscn:218`, `dreadnought.tscn:192` | Drive it or delete it |
| A8 | Gunship and Carrier stay red while cover blocks the gun, and for held weapons | `heavy_gunship_brain.gd:905`, `carrier_brain.gd:938` | Ask `can_fire`, as `defense_turret_brain.gd:144` does |
| A9 | The Bomber's bay warning latches and can show with no drop | `bomber_brain.gd:492` | Re-ask the rule, with a margin against flicker |
| A10 | A second lethal hit in the same frame emits `died` twice: two ordinary wrecks, and the Salvage Drone queues its payout twice | `base_enemy.gd:442`, `salvage_drone.gd:49` | A latch in `BaseEnemy`, and one in the Salvage Drone (it pays before `super`) |
| A11 | Low-health smoke keeps Godot's default gravity, so it falls | `low_health_smoke.gd:24` | `gravity = Vector2.ZERO`; it also changes the player's ship and part sparks |
| A12 | Drones in the Carrier's screen show no light, on purpose (`test_carrier_hangars.gd:1173`) | `swarm_drone_brain.gd:653` | Leave: they are not attacking |
| A13 | `test_state_light_sizes.gd` checks scale only, so A1 passes | | Add a check that a host light is not covered by an opaque sibling |
| A14 | The Fortress and Dreadnought have no `phases` entry; the spec reads one driver and the Dreadnought has two. Their own suites do cover both modes | `mode_specs.gd` | Add the Fortress; let the spec take a driver name for the Dreadnought |
| A15 | Stale text: `CLAUDE.md:118` (energy weapons never target parts), `carrier/ENEMY.md:151`, `space_fortress/ENEMY.md:296` and `dreadnought/ENEMY.md:390` ("one more gun" handed to Phase 18), two config comments on the core blink, `docs/enemy-roster.md:791` (Heavy Shell users), missing *Known gaps* for A1 and A9 | | Edit |

## Risks, edge cases, testing requirements

- **Link and death order.** Jammer dies first, power source first, both in one frame, jammer drifts out of Assault without dying, jammer EMP'd,
  pulsed jammer quiet, group already dark, a turret destroyed while linked. A drift-out must drop the link with no shock.
- **Two bonuses stack.** At Very Hard a 0.75 link on a 0.75 cooldown is × 0.56.
- **Pools.** A linked gun at Very Hard needs its pool sized for both factors, or it fires less. Add a pool-registry row.
- **The shield generator bubbles every group member** except itself and fence posts, so a jammer that becomes a *member* would be shielded.
- **Bait tests** need real physics for the hit (about 0.4 s a row at 16×); the steering part can be hand-ticked.
- **Very Hard branches** must draw from the brain's rng only while on, or Normal seeds move.
- **Test time.** 220.1 s against the harness's 240 s line. This phase must buy room first or accept a higher line.
- Both harnesses are required for: link on, link lost, shock, pulsed rhythm; the bait; each tier branch (with the Assault rule where it is off).

## Open questions for the plan

1. Is a linked jammer a bonus (recommended) or a second power source? See `2-research.md` §1.
2. Does the hub link the existing sector jammer in place (recommended) or make it a group member?
3. Should level 1 get a linked pair, or stay hub-only?
4. May a new encounter bring a Corvette and a Carrier together (recommended), so that the bait can happen in play?
5. Which Very Hard branch for the Carrier and for the Gunship? Candidates in `2-research.md` §3.
6. Is `ENEMIES.md` rewritten, or kept as history with the final roster on top (recommended)?
7. Which test-time line applies: keep 225 s and buy room, or raise it?

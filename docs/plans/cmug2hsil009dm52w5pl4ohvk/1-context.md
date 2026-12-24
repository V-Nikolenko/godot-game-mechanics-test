# Context: Carrier and Heavy Gunship on the shared boss machinery (Phase 18)

What exists on 2026-12-24 (HEAD `41ef12a5`), read from the code. Web findings, options and the scope check are in
[`2-research.md`](2-research.md). Paths are short: `carrier/` = `assault/scenes/enemies/carrier/`, `heavy_gunship/`,
`space_fortress/`, `dreadnought/` likewise, `beams/` = `assault/scenes/projectiles/enemy_beams/`.

## Requirements from the attached documents

Source: `ENEMIES_OPEN_SPACE_REWORK_IDEAS.md`. "Today" is what the code does now.

| # | Requirement (quoted) | Today |
|---|---|---|
| R1 | §10 "Reinforcements should be part of the boss's machine behavior, not generic random waves" | Carrier launches come from its hangars, but through `CarrierHangars`, not `BossReinforcements` |
| R2 | §10 "**Carrier boss:** launches drones from specific destroyed/active hangars" | Active hangars launch; a destroyed one never does. Nothing else reacts to a loss |
| R3 | §10 "destroying a module changes what the player has to fight next" | Only by subtraction (fewer launches, one safe side) |
| R4 | §10 (critique) "reinforcements currently use the normal Assault enemy container and scoring plumbing" | **Still true for the Carrier**: siblings in the enemy container, `EventBus.enemy_spawned_orphan` |
| R5 | §24 "A long carrier fires a long side beam" | Missing |
| R6 | §24 "Large enemies should weaponize their body shape" (Gunship broadside) | One 4-round burst from one muzzle per side; nothing uses the 144 px flank |
| R7 | §25 "Every phase should change at least two of" movement, attack pattern, vulnerable areas, arena control, reinforcement behaviour, visual state | No driver, no snapshot and no gate on either ship; audit below |
| R8 | §25 example, phase 1: "4 weapon pods / slow movement" | 2 gun parts, 2 hangars, 2 engines, core; bow cannon and missile bank are hull systems. `max_speed` 70 |
| R9 | §25 phase 2: "2 weapons destroyed / shield collapses / carrier starts moving" | No shield anywhere on the Carrier; no movement change |
| R10 | §25 phase 3: "core exposed / missiles become active / rear attack added" | Core opens at 3 outer wrecks (PANIC). Missiles are active from the start; nothing covers the stern |
| R11 | §25 phase 4: "critical / engines overload / boss attempts a final ram" | Missing |
| R12 | §7 phases: 100–60 % "controlled and defensive"; 60–30 % "weapons overheat and vent; attack windows become shorter"; <30 % "emergency boost pattern, aggressive retreat, rear missile launches" | Built (Phase 10 t5) as `HeavyGunshipBrain.HullPhase`, outside `BossPhaseDriver` |
| R13 | §23 "hangar doors open before drones launch"; "damaged weapon banks spark and stop rotating"; "destroyed modules visibly remain as wreckage" | Doors and wreckage built; no spark |
| R14 | §21.1 light language; §21–23 "Keep the faction palette intact" | `StateLight`, extended by Phase 17 (white = aim frozen, orange = critical core) |
| R15 | §40 "carrier stops launching from destroyed hangar", "beam activation", "module death disables attack", tests "in both Open Space / Assault" with "the same behavior specification" | First and third exist against today's code; must be re-proved through the shared mechanism |
| R16 | §26 "destroying a hangar reduces reinforcements"; "destroying a turret removes one attack angle" | Built; must survive |

Open in the documents: whether a *destroyed* hangar may launch once ("destroyed/active", R2, against R15 and R16); what the "long
side beam" looks like; what the Carrier's "shield" is, since §6.11's part list has no shield generator.

## Modules and files involved

| Path | What it does | Why it matters here |
|---|---|---|
| `carrier/carrier.gd` (340 lines) | Armoured root, exposes the core at `core_exposure_count` 3, dock API for idle children, owner group | Gets the `PhaseDriver`, `BossReinforcements`, `phase_snapshot()`, `is_dying()` |
| `carrier/carrier_brain.gd` (640) | `Phase { CRUISE, SCREEN, PANIC, CROSS, IDLE, NOTICING, RETURNING }`; ticks mounts, ring, hangars; reads squad comms | Phase consequences, beam clock, ram |
| `carrier/carrier_hangars.gd` (490) | Doors, schedule, caps, emergency deployment, support bonus, route-cue launches, dock queries | What R1 / R4 replace |
| `carrier/carrier_route_actions.gd` (386) | On a level route: `launch`, `battery`, `bow_cannon`, `pulse_ring`; ticks everything itself | **The only way a Carrier fights in a shipped level** |
| `carrier/carrier.tscn` | Seven parts, `HullMounts/Bow` and `/Dorsal`, `AntiApproachRing` | New nodes: `Bay`s, beam emitters, `PhaseDriver`, stern attack |
| `heavy_gunship/heavy_gunship_brain.gd` (803), `heavy_gunship.gd`, `heavy_gunship_route_actions.gd` | HP bands, heat / VENT, EMERGENCY boosts, rear pod; route cues `battery`, `cannon`, `rear_missiles` | Bands onto the driver; broadside geometry; self-hit |
| `global/boss/boss_phase.gd`, `boss_phase_driver.gd` | Data ladder; triggers START, PARTS_DESTROYED, HEALTH_AT_OR_BELOW; `own_phase()`, `validate()` | Reused as is |
| `global/boss/boss_reinforcements.gd`, `reinforcement_bay.gd`, `escort_container.gd` | The module-tied launcher | Must grow (gap table below) or be wrapped |
| `global/boss/shield_sector.gd` | One generator part keeps a bubble on each protected part | Candidate for the Phase 2 shield |
| `global/components/modular_hull.gd`, `enemy_module.gd` | Parts, wrecks, `destroyed_count(roles)`; "the seam Ph18 replaces the consequence driver behind" | Reused as is |
| `beams/enemy_beam.gd`, `beam.tscn`, `BEAMS.md` | Owner-ticked beam family with written fairness rules | Side beam |
| `space_fortress/fortress_brain.gd`, `space_fortress.gd` | Reference use: `on_boss_phase()`, `_countdown()`, `_cancel_geometry()`, `tick_fades()`, six snapshot keys | Pattern to copy |
| `dreadnought/dreadnought_brain.gd` (LINE_UP → WIND_UP → CHARGE → RECOVER), `ram_lane.gd`, `assault/scenes/hazards/engine_wake/` | The shipped capital-ship ram and exhaust hazard | Final ram, overload exhaust |
| `assault/scenes/systems/score_tracker/score_tracker.gd` | Escort score path; checks `boss.is_dying()` | See trap 2 |
| `open_space/systems/encounters/encounter_director.gd` `_on_escort()`, `_adopt()` | Adopts launched children into the encounter | See trap 3 |
| `assault/scenes/levels/edelia/1/level_1_layout.tscn` | One Carrier (`PlanetApproach/W20_65_0s`), four Heavy Gunships | Where Assault players meet both |

## Existing code to reuse

| Path | What it gives us |
|---|---|
| `BossPhaseDriver` + `own_phase()` | The ladder and config-driven thresholds; adding the node to a scene enrols it in `test_boss_phase_rules.gd` automatically |
| `BossReinforcements` + `ReinforcementBay` | PERIODIC / ON_SECTOR_LOSS / ON_PHASE / ON_OWN_DESTROYED, `surge()`, `opens_part` (written as "the Carrier hangar rule"), per-mode count, period and payload, `assault_launch_limit`, `scuttle_all()`, drawn Assault routes |
| `EnemyBeam` BEAM kind; `fortress_spoke_beam.tscn` as the model for an inherited, fully authored scene | Telegraph, sweep-safe hits, cover, hazard registration, owner exemption |
| `FortressBrain._countdown()`, `_update_volley_spin()`, `tick_fades()` | Periods that wait at 0 while the hull may not fire; finishing a fade while the brain is frozen |
| `RamLane`, the `DreadnoughtBrain` ram block, `Steering.clamped_lead_time` | Telegraphed ram with a frozen line and an edge limit. The logic is inside a 1149-line brain, not a component |
| `EngineWake` + `HazardField.damage_exempt_group` | Exhaust hazard that spares its own ship |
| `TurretMount.Variant` (append-only, 11 shipped) + `TurretMountSlot` + `TurretMountBuilder` | Any stern gun or broadside slot without new shooting code. The Dreadnought's sides are three `HEAVY_CANNON` slots each, rippled 0.25 s apart |
| `DreadnoughtBrain.attack_gate_for()` | A per-part concurrency gate. **The Carrier has none**: battery, bow, bank and ring can overlap today |
| `CarrierHangarDoors`, `StateLight`, the `critical_overlay.png` pattern | State art with little new drawing |
| `SquadComms.Type.RETREAT` posts, `CarrierBrain._read_comms()` | Must keep working |

## `CarrierHangars` against `BossReinforcements`

Same door cycle, spacing (28 px), seeding (one `rng.randi_range` per child), squad board and boost. The differences are the migration:

| Behaviour | `CarrierHangars` | `BossReinforcements` |
|---|---|---|
| Parent of a child | Sibling of the hull (enemy container) | `<boss>Escorts` container, freed with the host |
| Announcement | `enemy_spawned_orphan` + meta `launched_by` | `boss_escort_spawned(escort, boss)`, **no meta** |
| Host dies | Children outlive it | Host scuttles them, then the container is freed |
| Cap | 3 per hangar **and** 6 per carrier | One total `live_cap` |
| Periodic launch at the cap | **Waits**, then opens as soon as there is room | **Skipped**; the clock runs on |
| Next due time | Counted from the previous opening | Fixed cadence; keeps queueing |
| Assault | One launch per hangar per life | `assault_launch_limit` 1 |
| Emergency deployment | Launches on the same tick, no telegraph | `surge()`: a queued launch with the door telegraph |
| Clock inactive | A cycle under way finishes | Doors close, launch re-queued |
| Support bonus (Phase 14 t8) | period × 0.6, caps + 1, `pull_forward()` | Nothing |
| Route cue (Phase 15 t17) | `cue_launch(id, count, spacing, make_child)`, `seal_cue_bays()` | `assault_routes` drawn on the bay; no cue entry point |
| Door art | `Doors.open_amount` animated 0 → 1 | `door_changed(bay, bool)`; no progress |
| Queries | `children_of(id)`, dock queries (`nearest_live_hangar`, `is_live`, `mouth_position`, `mouth_outward`), `launched` | `live_count()`, `is_dead()`, `launched` |

## Phase audit (§25) of what is built

"Lasting" means true for the whole phase, which is what the Fortress's `phase_snapshot()` counts (never which parts are alive).

| Ship, step | Movement | Attacks | Vulnerable | Arena | Reinforcements | Visuals | Verdict |
|---|---|---|---|---|---|---|---|
| Carrier SCREEN → PANIC, Open Space | backs to the far side of the leash | battery cooldown × 0.7 | core opens | ring twice as often | one emergency launch | open plating, strobe | Passes, but it is the only step in the fight |
| Carrier CROSS → PANIC, constrained brain in Assault | unchanged by design | as above | core opens | as above | unlaunched hangars | as above | Passes |
| Carrier on a level **route** | authored | cues only | core opens | cues only | cues only | open plating | **Two aspects at most (vulnerable, visuals); PANIC never runs** |
| Gunship CONTROLLED → OVERHEAT | only inside VENT (× 0.6) | heat starts counting | only inside VENT | – | – | only inside VENT | **Weak**: nothing changes on entry; the first sign is a vent, four bursts later |
| Gunship → EMERGENCY | boosts every 5 s, holds 800 px | rear pod; no more heat | vents close for good (harder, not a new opening) | – | – | none lasting | Passes on two; no visual |
| Gunship on a level route | authored | cues only | – | – | – | – | **No phases at all** |

`BossReinforcements`' "≥ 2 changes" rule is checked on declared `BossPhase.changes`; a snapshot comparison is each boss's own row
(`test_space_fortress.gd`, `test_dreadnought.gd`).

## Conventions that constrain this

- **Shipped Assault ships fly routes with the brain suspended** (Phase 15). The constrained brain still matters for boss escorts,
  `OWN` spawns and the both-modes tests. Each new behaviour needs an answer for both.
- **Requests only**: brains never write `velocity` / `rotation`; the mover does (`test_enemy_mover_single_writer.gd`).
- **Configs are flat, private copies**; write thresholds through `own_phase()` before `bind()`; never write a loaded resource.
- **Difficulty (Phase 16)**: HP, damage, speeds, radii and caps are never tuned. A tagged period stays ≥ the busy time + 1/60 s of a
  weapon that refuses `start()`; each inequality over a tagged field is registered in `tests/helpers/difficulty_inequalities.gd`. Beams
  themselves are untuned until Phase 20. Normal is identity.
- **"A dead battery leaves its side safe"** is a shipped rule with a gate (`test_carrier.gd:934`). A side beam belongs to that side's gun.
- **Every part hurtbox lies within x ± 100 px**; Phase 10 art, shapes and part positions are kept. Heavy Gunship parts keep the flush-edge rule.
- **Difficulty, docs and roster duties (Phase 17)**: changed cue, distance, movement or state updates `ENEMY.md`'s checklist and the
  roster row; `test_enemy_docs.gd` rejects named tests that do not exist.
- **White = the aim is frozen**; orange = venting or a critical core; yellow = charging or doors opening; cyan = shielded.
- No RNG in route actions; every spawner of brained members is on the `SEEDED` list of `test_assault_determinism.gd`.
- `carrier.gd`, `carrier_hangars.gd` name neither `RouteFollower` nor `WaveManager` (a script cycle leaks at exit).
  `boss_reinforcements.gd` already names `RouteFollower`; check for a cycle before the Carrier references it from more places.
- Enums are append-only. `EMP`: the brain is not ticked during the window; anything it ticks must be cancelled or finished by the root.
- Gate: GUT closed Phase 17 at **206.6 s**, ceiling 240 s, shared by Phases 18–20 (about 33 s); output stays well under 1 MiB.

## Dependencies and blast radius

- **`CarrierHangars` API** is read by `carrier.gd`, `carrier_brain.gd`, `carrier_route_actions.gd` and by `test_carrier.gd`,
  `test_carrier_hangars.gd` (13 rows), `test_route_actions_carrier.gd` (16), `test_idle_escort.gd`, `test_emergent_strike_group.gd`
  (uses `CarrierHangars.Door` and the port door ticks, A11), `test_encounter_children.gd`, `test_encounter_reinforcement.gd`,
  `test_sector_hub_patrol.gd`.
- **Rows that assert the behaviour being changed**, so they are re-written on purpose, not worked around:
  `test_children_are_announced_siblings_in_the_owner_group_and_outlive_the_carrier`, `test_children_of_a_dead_carrier_circle_its_last_position`,
  `test_a_hub_carrier_…_launches_into_the_enemy_container`, the orphan spies of `test_route_actions_carrier.gd`.
- **`BossReinforcements` changes** reach the Space Fortress and the Dreadnought. New behaviour must be opt-in on the bay with defaults
  bit-identical (`test_boss_reinforcements.gd`, `test_fortress_reinforcements.gd`, `test_dreadnought_reinforcements.gd`, `test_boss_escort_routes.gd`).
- **`HeavyGunshipBrain`**: its `HullPhase` bands are asserted in `test_heavy_gunship.gd`; its `Phase` or API also in
  `difficulty_inequalities.gd`, `test_route_actions_heavy.gd`, `test_squad_comms_sensing.gd`, `test_support_ship.gd`, `mode_specs.gd`.
- **Hub sweeps**: the Carrier's footprint is `idle_radius` 220 + `leash_radius` 900. Movement beyond the leash breaks the clearance promise.
- **Encounters** with a Carrier: ambient `carrier`, `convoy`, `carrier_sniper`, `carrier_escort`, the `strike_group` reinforcement.
  With a Gunship: ambient, `heavy_patrol`, `gunship_swarm`.

## Risks, edge cases, testing requirements

**Traps found in the code**

1. **The escort container is freed on the host's `tree_exiting`.** A route Carrier that simply leaves the level takes live drones with it,
   in view or not. Today's level 1 drones launch 1.5 s into a 13 s hold and are gone first; nothing enforces it.
2. **Scuttled drones would pay score.** `ScoreTracker._on_escort_died()` skips payment only if the boss is gone or answers `is_dying()`.
   `Carrier` has no `is_dying()` and is still valid while it dies, so a scuttle in its death call would pay `score_value` × combo each.
3. **Adoption loses the idle host.** `EncounterDirector._adopt()` sets `idle_host` from the `launched_by` meta, which
   `BossReinforcements` never sets. Without it hangar children stop circling and docking, and get the cheap idle tier.
4. **The phase trigger is `<=`, the Gunship's bands are `<`.** `test_heavy_gunship.gd` pins 420 / 700 as CONTROLLED and 210 / 700 as
   OVERHEAT. The driver at 0.6 / 0.3 would enter one point early. It also emits once per phase, where a jump to EMERGENCY emits once today.
5. **The driver fires inside the damage callback**, not on the brain tick, so unlocks must be deferred (the Fortress does this). The
   Gunship's bands are read on the tick; opening vents from the callback would touch areas during a physics flush.
6. **One `Bay` per part.** The launcher looks up a single child named `Bay`, so one hangar cannot be both PERIODIC and ON_OWN_DESTROYED.
7. **`due` is read once**, in `BossReinforcements._init()`. Config and difficulty values must be on the bays before it is built.
8. **A final ram can leave the leash**, and with it the cleared area round the hub's planets and pickups.
9. **The turn is slow**: 0.35 rad/s, broadside to the player, so lining up the nose takes about 4.5 s (9 s with one engine). A ram needs an
   overload turn rate and an abort cap. With both engines dead there is nothing to ram with.
10. **Both side beams at once in Assault** make a full-width bar moving down at 90–130 px/s that can pin the player at the bottom.
11. **Its own allies**: a beam hurts every enemy outside the owner group, so in `convoy` it can cut its own fighters and Support Ship.
    `registers_hazard` makes brains avoid it; route ships do not.
12. **A cancelled beam stays drawn** unless something ticks its fade (EMP, suspension, death).

**Must be tested, in both harnesses unless marked**

- A destroyed hangar launches nothing more, through `BossReinforcements`: while closed, mid-opening, queued, and as the last live hangar.
- Escorts land in the container, are announced only on `boss_escort_spawned`, are adopted with their idle host, die unpaid with the ship
  (Assault score row).
- The side beam telegraphs, hurts, spares owner and children, dies with its gun at every beam phase, ends on EMP, suspension and death.
- Each phase entry changes the declared aspects in `phase_snapshot()`, from phase state only; a skipped phase still applies; no phase reverses.
- The Gunship's band edges (420 / 419, 210 / 209), a repair, one hit across two bands.
- Ram: lane shown before it moves, frozen line, abort, engine loss mid-charge, leash clip, contact damage back to normal afterwards.
- Route cues still launch, refuse a wrecked hangar and give identical runs for one seed; level 1 lint stays at zero errors.
- Fortress and Dreadnought suites unchanged; Hard and Very Hard run the new inequalities.

## Open questions for the plan

Listed with a recommended default in `2-research.md` → *Questions for the owner* and *Questions the plan must settle*.

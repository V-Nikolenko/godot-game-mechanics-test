# Enemy rework, phase 18: Carrier and Heavy Gunship on the shared boss machinery — completion report

Epic `cmug2hsil009dm52w5pl4ohvk`, 2026-12-24 → 2026-12-25, 16 tasks. **Nothing in it was play-tested.** Every number under *Numbers*
is a first guess.

## What was built

| Task | What shipped | Main files | Commit |
|---|---|---|---|
| t1 | Opt-in bay options (own live cap, wait for room, finish the cycle, launch direction from the part, launch on a lost part) and launcher methods (tempo, pull-forward, cue launch, seal, queries); a lingering escort container | `global/boss/reinforcement_bay.gd`, `boss_reinforcements.gd`, `escort_container.gd` | `65c7c535` |
| t2 | `CarrierHangars` is a front over `BossReinforcements`; drones are escorts in `<carrier>Escorts` and die unpaid with the hull | `carrier/carrier_hangars.gd`, `carrier.tscn`, `encounter_director.gd` | `45d73de0` |
| t3 | Lint L15 `launch_outlives_ship` | `assault/layout/layout_lint.gd`, `route_actions.gd` | `e32fd4ae` |
| t4 | Four textures: Carrier cracks and beam lens, Gunship heat glow and cracks | `assault/assets/sprites/enemies/{carrier,heavy_gunship}/` | `ada28832` |
| t5 | The Carrier's `PhaseDriver` ladder, `phase_snapshot()`, part shields, slow first phase, held missile bank | `carrier.gd`, `carrier_brain.gd`, `shield_sector.gd` | `51bd2857` |
| t6 | A side beam on each gun part, its clock, turn cap, aim and attack gate; `side_beam` cue | `carrier_side_beam.tscn`, `carrier_brain.gd` | `767faaf5` (task plan), `b855d914` |
| t7 | Stern gun; missiles and stern gun wake with the open core; `missiles` / `stern_gun` cues | `carrier.tscn`, `carrier_route_actions.gd` | `5843945b` |
| t8 | `RamCycle` and `RamLane` cut out of the Dreadnought, no behaviour change | `global/boss/ram_cycle.gd`, `ram_lane.gd` | `fc2431c5` |
| t9 | `WakeTrail` cut out of the Dreadnought, no behaviour change | `global/boss/wake_trail.gd` | `00cfd42d` |
| t10 | `overload`: cracks, burning exhaust, and in Open Space a ram inside the leash circle | `carrier.gd`, `carrier_brain.gd`, config | `6e0f6a51` |
| t11 | A ship's own rockets can pass through it (`HitBox.exempt_host`, `rockets_pass_through()`) | `hitbox_component.gd`, `hurtbox_component.gd`, `enemy_rocket.gd` | `2fd77f5a` |
| t12 | The Gunship's three bands on a `PhaseDriver`, with heat and crack overlays | `heavy_gunship.gd`, `.tscn`, brain | `f7578c6b` |
| t13 | The broadside wall (`TurretMount.Variant.BROADSIDE_WALL`), from `overheat` | `mounts/broadside_wall_mount.*`, `heavy_gunship*.gd` | `6e1a93c6` |
| t14 | Sparks on wrecked gun parts | `global/components/wreck_sparks.gd` | `6639fde0` |
| t15 | Level 1's Carrier cues both side beams and the missiles | `level_1_layout.tscn`, `test_level1_patterns.gd` | `a63b4814` |
| t16 | The `phases` spec in both modes, doc corrections, this dossier | `tests/helpers/mode_specs.gd` | this run |

## How it was verified

- **The §25 rule.** `test_boss_phase_rules.gd` validates every scene with a ladder (now four ships). `test_carrier_phases.gd` and
  `test_heavy_gunship_phases.gd` prove the declared aspects in Open Space, the crossing and on a route. `test_mode_compatibility.gd`
  (t16) runs one `phases` spec on both ships with the same parameters in both harnesses: each rung reached by damage changes at least two
  `phase_snapshot()` keys. Freezing the Carrier's `vulnerable` key makes it fail.
- **Launches.** `test_boss_reinforcements.gd`, `test_carrier_hangars.gd` (a destroyed hangar launches nothing in any door state),
  `test_layout_lint.gd` (L15), `test_route_actions_carrier.gd`.
- **Weapons and ram.** `test_carrier_side_beam.gd`, `test_carrier_density.gd`, `test_carrier_ram.gd`, `test_turret_mount_variants.gd`
  (the wall can be left in time), `test_enemy_rockets.gd` and `test_hitbox_hurtbox.gd` (self-hits, on real physics with a control).
- **Extractions.** `test_ram_cycle.gd`, `test_wake_trail.gd`; the Dreadnought's test files unedited.
- **Level 1.** `test_level1_patterns.gd`; lint at zero errors at all four difficulties.
- **Gate at the close:** `bash /agent/verify.sh` GATE PASS, 4500 of 4500 tests in 253 scripts; `scripts/check-test-leaks.sh` passed.
  `scripts/gate-time.sh`: GUT `Time` **216.77 s** against the 219 s ceiling (215.78 s before t16, 206.6 s when the phase began), wall
  228.8 s, total 236.0 s, output 478650 bytes of the harness's 1 MiB.

The gate cannot show how any of this feels or looks. The cracks overlay was judged on a composite image; the sparks, beam lens, wall and
ram lane were never seen in a running game.

## Decisions and course changes

- **Plan review: three rounds.** Round 1: the planned self-hit fix left the damage in place and its test could not fail (a rocket's
  damage is dealt by the target's `HurtBox`), so the exemption moved to the `HitBox`; new mounts shifted the shared random stream, so
  each new mount got its own generator. Round 2: a damaged level 1 Gunship nearly stopped firing (the wall gun's narrow arc), so it took
  the 160° arc; a ram that could never happen could silence the beam and batteries. Round 3 approved.
- **Task plans with their own review:** t1, t2, t5, t6, t8, t10. t6 reached the two-round cap and the owner said to build it.
- **Reversals of earlier phases:** Carrier drones die with it (Phase 10 let them outlive it); the emergency launch is telegraphed; the
  missile bank waits for the open core; a Gunship band starts **at** its ratio, not below; its own rockets pass through it.
- **As built beyond the plan** (full list in `DECISIONS.md`): the hull lays the side beam's line on the player; `core_exposed` also
  changes movement; the pulse ring and missile salvo are held around a ram; the hull stands still in every ram step but the charge; a ram
  the leash would cut short is never due; both live caps now apply in Assault.
- **Gate time.** Rows were bought with speed-ups, each with no assertion changed: `test_no_rails.gd` (memo, then copying in runs),
  `test_wreck.gd` and `test_hijack_pulse.gd` 8× → 16×.

## Numbers

All unplayed. "Rule" names the constraint that bounds a value; otherwise it is judgement or an existing mount's scene value.

### Carrier (`carrier_config.tres` unless marked)

| What | Value | Rule |
|---|---|---|
| Ladder | `underway` at 2 outer parts, `core_exposed` at 3, `overload` at core ≤ 40 % (240 HP) | 3 is the owner's Phase 10 choice |
| `screen` speed | × 0.5 inside 950 px | |
| Battery cooldown | × 0.85 `underway`, × 0.7 from `core_exposed`; pulse cooldown × 0.5 | |
| Part shields | 90 points, refill after 3.0 s in 2.0 s, 5.0 s down after a break, 8 px pad | |
| Attack cap | 2 (Easy 1, Hard and Very Hard 3); the ring not counted | |
| Side beam | first 1.0 s, every 9.0 s (11.7 / 9 / 7.2 / 6.75, floor 4.0 over its 3.7 s) | `carrier_side_beam_fits_period` |
| Side beam shape (scene) | 1.2 s warning, 2.5 s lit, 0.15 s fade, 900 px, last 24 px harmless, 24 px hurting width, 14 damage per 0.55 s | `BEAMS.md` |
| Side beam start | within 20° of the side's normal and 1000 px; in the crossing, gun ≥ 240 px above the view's bottom | |
| Turn while lit | 0.25 rad/s | tip ≤ 311 px/s, under the slower player's 360 |
| Stern gun | at (0, −132), 60° aft; `rapid_pulse_mount.tscn` values | |
| Missiles | from `core_exposed`, beyond 450 px, every 7.0 s | |
| Ram timing | first 0.5 s after overload, 8.0 s after a recovery, 2.0 s after one called off (cooldown 10.4 / 8 / 6.4 / 6) | |
| Ram aim | turn × 3 (1.05 rad/s), 8° tolerance, 5.0 s cap, lead 0.15–0.6 s | |
| Ram warning | 1.2 s (1.56 / 1.2 / 1.02 / 1.0), tracking the first 40 %, so 0.72 s of white at Normal | `carrier_ram_lane` |
| Ram charge | 560 px/s, 200 px past the player, ≤ 2.0 s, ≥ 240 px, 35 damage, then 2.0 s still | leash circle 900 px |
| Exhaust | a puff every 48 px, ≤ 24 alive, radius × 0.8 (32 px) | |
| Drone container linger | 1.0 s | |

### Heavy Gunship

| What | Value | Rule |
|---|---|---|
| Bands | `overheat` at or below 60 % (420), `emergency` at or below 30 % (210) | |
| Broadside wall (scene) | 5 rounds 28 px apart at 300 px/s, 0.6 s warning, 1 wall (2 walls 0.35 s apart in `emergency`), cooldown 2.6 s, range 700, arc 160°, turn 2.0 rad/s | leaving it takes ≈ 0.48 s |

### Both, and level 1

| What | Value |
|---|---|
| Wreck sparks | 6 particles every 0.6–1.4 s, 0.3 s life, 40–110 px/s |
| Level 1 Carrier cues (s into its 13 s hold) | starboard `side_beam` 1.9, port `side_beam` 8.7, `missiles` 11.0, starboard `battery` 4.7 → 5.9 |
| Route cue defaults | `launch` spacing 0.5 s, `bursts` 1 or 2 |

## Known gaps

**Not seen or played.** Everything above. Play-check list in `DECISIONS.md` → *Phase 18 - as built*.

**Known limits**

- At Very Hard the wall warns for 0.48 s, about the time needed to leave it. A player straight under a level 1 Gunship (about 130 px)
  is reached in about 0.35 s (plan review, accepted).
- Level 1's beam windows were measured with the camera still vertically; a fast-moving player can still see a beam cut a level ship.
  Retiming a wave near 65 s can fail `test_level1_patterns.gd`.
- In `emergency` level 1's starboard Gunship cue loses its last wall, because the ship is already leaving.
- The exhaust hits its 24-puff cap partway through a long charge.
- A player circling at the hull's line-up turn rate keeps the ram lining up for the full 5 s.
- No side beam, ram, vent or emergency launch happens by itself on a level route; the Gunship has no heat or boost there.
- Test time is close to the 219 s ceiling: the next phase must buy room before it adds rows.

## What Phases 19 and 20 inherit

**Phase 19 (hazards, line of sight, wrecks).**

- Both hulls block no line of sight, leave no wreck, and nothing changes their look before `overload` (Carrier) or 60 % (Gunship).
- Enemy beams and rings never damage `enemy_parts`.
- The ram needs no line of sight to start, and the Carrier's body mask is 0, so a charge goes through asteroids and wrecks.
- The side beam stops at cover and is a `laser_wall` hazard; the exhaust is an `EngineWake` hazard that spares the owner group.
- The shared code to build on: `global/boss/` (`RamCycle`, `WakeTrail`, `BossReinforcements`), `WreckSparks`.

**Phase 20 (integration, difficulty, audit).**

- Only `side_beam_period`, `ram_cooldown`, `ram_wind_up_seconds` and `max_concurrent_attacks` were newly tagged. Shields, ram speed and
  damage, the wall, the stern gun and the sparks are untuned.
- The wall's 0.48 s warning at Very Hard needs a check before it is cut further.
- The Gunship's `rocket_difficulty_cap()` stays Normal; rockets no longer hit the ship, so raising it is now only a balance question.
- Earlier hand-overs still open: burst-cannon warnings, the guard against dying twice.
- Difficulty of a route Carrier or Gunship stays Normal.

## Links

- Plan directory: `docs/plans/cmug2hsil009dm52w5pl4ohvk/`; task plans `docs/plans/cmy1juvp*/`, `cmy1juvq*/`
- Decisions: `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` → *Phase 18*
- Ship docs: [`carrier/ENEMY.md`](../../../assault/scenes/enemies/carrier/ENEMY.md), [`heavy_gunship/ENEMY.md`](../../../assault/scenes/enemies/heavy_gunship/ENEMY.md)

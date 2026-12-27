# Research: Carrier and Heavy Gunship on the shared boss machinery (Phase 18)

Code facts and requirements (R1–R16) are in [`1-context.md`](1-context.md). *Judgement* marks a number or view with no source.

## Summary

- The scope still stands. The shared boss machinery is built and already used by two bosses; the Carrier and the Heavy Gunship use none of it.
- The launch migration is the riskiest part. `BossReinforcements` lacks six things the Carrier's hangars gained in Phases 10, 14 and 15,
  and moving the drones into the boss container reverses a recorded rule: they would die with their ship instead of outliving it.
- In the shipped level both ships fly routes with their brains off, so a phase built only in the brain would never be seen there.
- Recommended: keep `CarrierHangars` as a thin front over `BossReinforcements`; give each Carrier gun part a side beam built on
  `beam.tscn`; run a four-step ladder on the Carrier and a three-step one on the Gunship; copy the Dreadnought's ram, held inside the leash.
- Six questions need the owner; each has a default below.

## Scope check

| Scope item | Finding | Effect on scope |
|---|---|---|
| §10, hangars through the shared mechanism | Not started. `CarrierHangars` is separate code and still uses the enemy container and `enemy_spawned_orphan` | In |
| "Outside the generic Assault enemy container and scoring path" | Phase 15 changed what this means: a level Carrier launches on **route cues** through `cue_launch()`. The schedule runs only in Open Space and under the constrained brain | **Widened**: the cue path migrates too, or the shipped level keeps the old plumbing |
| §24, long side beam | Not started; `EnemyBeam` and its fairness rules are ready | In, plus a route cue |
| §24, Gunship broadside | Each side is one muzzle; the flank is not used | In |
| §25, Carrier ladder | One step exists (PANIC). No shield, no ram, no stern attack | In |
| §25, Gunship HP phases | Built in Phase 10 with other code. Two of three hold up; OVERHEAT is weak on entry and nothing runs on a route | In: rework OVERHEAT, add visuals, move thresholds to the driver |
| §23 art | Phase 10 art stays; doors, plating and wrecks exist | Only small overlays: critical glow, hot vents, damage sparks |
| §40 tests | Two of the three named cases exist against the old code | In, re-proved through the new path |

**Hand-overs from earlier phases that name Phase 18 but are not in its scope text**

| Item | Recommendation | Reason |
|---|---|---|
| Heavy Gunship hits itself with its own rockets (Normal: 10 of 24 seeds) | **Take** | Same ship, small, and the phase work changes its boosts anyway |
| Dorsal missile bank has no route cue; no gun covers the stern | **Take** | Both are what §25's phase 3 asks for |
| No heat, vent or boost on a Gunship route | **Take in part** | Phases must show on a route; motion stays authored |
| Overlapping boss arcs ("one more gun") | **Decline** | About the Fortress and Dreadnought. A per-part gate for the Carrier is in |
| Enemy beams and rings damaging parts | **Leave to Phase 19** | A weapon-wide rule change; the Carrier's own beam never needs it |
| Ship-mounted EMP (pulse as an EMP); EMP dropping boss shields | **Decline**, owner may ask | Not in the author's text. The ring already does its arena job |
| Defense-site encounters, squad beams, re-pairing lone Twin-Laser Drones | **Decline** | Three unrelated features; they need their own idea |

## How shipped games solve it

| Finding | Tradeoff | Typical values | Source |
|---|---|---|---|
| **Staggered parts, and a gap where a dead part would fire.** In *Battle Garegga*, Nose Laughin's parts attack in turn, and a destroyed one leaves a short break. Killing one cannon also makes a corner safe | Dismantling is rewarded and easy to read, but the fight gets quieter as it goes, so something else must rise | Parts optional, core always the goal | [shmups.wiki](https://shmups.wiki/library/Battle_Garegga/Bosses) |
| **The rest gets harder as parts fall.** Same game: the core's spread is very hard to dodge once all parts are gone; Earth Crisis' last turret fires 6–7 bullets against 2–3 with three alive | Offsets the quieting above. Overdone, it punishes the player for doing the interesting thing | Two to three times the bullets on the last survivor | same page |
| **Last stand with lower toughness.** *X-Morph*'s KM-2 Redwing starts a suicide run at the core when its guns are gone, and its toughness is lowered then so it can be stopped. Its phases keep one order whatever the player destroys | A ram is a fair climax only if it can be interrupted. A fixed order is simpler to author but hides the player's choice | Last phase short | [gamedeveloper.com, KM-2 Redwing](https://www.gamedeveloper.com/design/11-boss-battles-of-x-morph-defense-part-5-km-2-redwing) |
| **Fewer hitboxes, few extra units.** Same postmortem: too many hitboxes and distractions made fights long, so both were cut; dropped units were kept to a modest number | Supports adding weapons to existing parts, not new parts, and keeping the live caps | Carrier caps today: 3 per hangar, 6 total | same page |
| **Adds help while the fight stays winnable.** The author's bad example is the last boss of *Half-Life*, where they were "a lot more frustrating than difficult" | More escorts add drama but cost readability. The article says nothing on caps or on what happens at the boss's death | None given | [gamedeveloper.com, Minions](https://gamedeveloper.com/design/minions-the-unloved-) |
| **Change where the player stands, not only the bullets.** One safe spot reused in each pattern makes phases feel alike; the end should be more intense than the start | Movement changes cost more to build and test than fire-rate changes | A struggling player should not face a fight several times longer than planned | [gamedeveloper.com, Shmup bosses](https://gamedeveloper.com/design/video-game-boss-design-for-shmups) |

[Boss Battle Design and Structure](https://www.gamedeveloper.com/design/boss-battle-design-and-structure) adds the order: teach the basic
attack with little threat, escalate, then a breather before the full arsenal. A search on capital-ship beams and fighter bays in space
sims, and one on fair sweeping lasers, returned nothing usable; the beam numbers below come from this project's own rules (`BEAMS.md`).

## Approaches

### A. Hangar launches (R1–R4)

| Option | For | Against |
|---|---|---|
| **A1. Front over the shared launcher (recommended).** `CarrierHangars` keeps its public API (dock queries, door art, cue launch) and drives `BossReinforcements`, which gains the missing behaviour as opt-in bay fields | One launch path; most Carrier tests keep their shape; `test_emergent_strike_group.gd` keeps its door enum | A layer to keep honest: the front must hold no launch logic |
| A2. Delete `CarrierHangars`; the brain talks to `BossReinforcements` | Least code in the end | Dock, door art and cue code have no home; about eight test files change at once |
| A3. Keep it, change only container and signal | Smallest change | Two launchers with the same rules, which is what the phase exists to remove |

What `BossReinforcements` / `ReinforcementBay` need, each defaulting to today's behaviour bit for bit:

1. A per-bay live cap, and "wait for room" instead of "skip" for PERIODIC.
2. A runtime period scale and cap bonus (support ship alive) and a pull-forward (`FORMATION_BROKEN`).
3. A launch on request with spacing and a caller-built child (the route cue), plus a seal.
4. Door progress for the art, and live children per bay.
5. Finishing a door cycle when the clock stops, or an accepted change for the Carrier (doors close when the player is lost).

Outside it: `EncounterDirector._on_escort()` must set the idle host from the `boss` argument, and the Carrier needs `is_dying()`.
Config and difficulty values are written to the bays before the launcher is built.

**Losses that change the fight (R2, R3).** A destroyed hangar stays silent for good: §40 and the epic text ask for it. What can change is
the *surviving* hangar. `ON_SECTOR_LOSS` already does this: a lost gun battery makes the hangar on that side launch once. The launcher reads
one `Bay` per part, so this needs support for a second bay on a part, or a loss count on the periodic one. The alternative, a wrecked
hangar's last breach launch (`ON_OWN_DESTROYED`, the Dreadnought's rule), contradicts the required test.

### B. The long side beam (R5)

| Option | For | Against |
|---|---|---|
| **B1. One long line from each gun part's flank (recommended).** An inherited `beam.tscn` pointing straight out; the hull's slow turn sweeps it | Existing class and rules; one engine lost halves the sweep; the gun's wreck ends it, so "a dead battery leaves its side safe" holds | "Long" is the reach, not the hull |
| B2. A curtain as wide as the hull is long | The most literal reading | Needs new drawing; fills most of a side, little to dodge but distance |
| B3. A beam along the keel, out of the bow | Strong image | Not a *side* beam, and the brain never points the bow at the player while a battery lives |

Starting values (from project rules unless marked):

| Value | Start | Check |
|---|---|---|
| Length | 900 px from the flank (88 px out) | Reaches ≈ 964 px from the hull centre, past the 950 px end of its screening band |
| Telegraph | 1.2 s | Rule: ≥ 0.25 + (12 + 20.1) / 360 = 0.34 s |
| Lit | 2.5 s *(judgement, the Fortress spoke)* | |
| Tip speed | 0.35 rad/s × 900 = 315 px/s | Rule: ≤ 360, the slower player's cruise. Hull motion adds up to 70: cap the turn at about 0.25 rad/s while lit |
| Damage / re-hit | 14 / 0.55 s | Re-hit must exceed the 0.5 s i-frames |
| Period | 8–9 s *(judgement)* | Difficulty floor ≥ busy time: 1.2 + 2.5 + 1/60 ≈ 3.72 s |

Rules it needs: never fire together with the same side's battery (a per-part gate); in Assault never both sides at once, and never lit so
low that the hull's descent can pin the player; `registers_hazard` on, so its own allies' brains avoid it.

**In level 1** the hull holds with its centre at view y 120, so the beam sits at y ≈ 160 while the player normally flies at 330 or lower. It
would close the space beside the hull, not hit from above. It becomes a falling bar only during the 130 px/s exit. The cue has to be placed with that in mind.

### C. The Carrier's phases (R7–R11)

A free destruction order rules out "guns first" triggers. Counting any outer part works on `PARTS_DESTROYED` with roles, as the core rule does today.

| Phase | Enters at | Changes (≥ 2 of 6) | HP to clear, cheapest parts |
|---|---|---|---|
| 1 `screen` | start | Slow; batteries and bow; engines and hangars under a shield; scheduled launches | 320 |
| 2 `underway` | 2 outer parts | Movement (today's screening speed); vulnerable (shield gone); attacks (side beam) | 180 |
| 3 `core_exposed` | 3 outer parts, as now | Vulnerable (core); attacks (missile bank, stern attack); reinforcements (emergency launch); visuals (plating) | 360 |
| 4 `overload` | core ≤ 40 % | Movement (ram cycle); arena (engine exhaust); visuals (orange blinking core, overlay) | 240 |

Points to settle:

- **Shield.** No part generates one. `ShieldSector` needs a generator; the small extension is a bubble with an explicit collapse. It steers
  the player to the guns without locking anything. Without a shield, phase 2 still passes on movement and attacks.
- **Missiles only from phase 3** follows the document but removes today's punishment for standing off in phases 1 and 2. The side beam covers
  960 px from phase 2; phase 1 would be the gentle opening.
- **Stern attack.** Either a gun slot on the stern (existing mount variants; it fires in every phase it is armed) or exhaust from live engines
  (`EngineWake`; "a multi-engine boss leaves dangerous exhaust trails", §24, and it goes away with the engine). A gun answers a player parked
  behind; exhaust only bites while moving. Recommended: gun in phase 3, exhaust in phase 4.
- **Ram.** Reuse the Dreadnought's cycle: 1.2 s wind-up with the line frozen at 40 %, 560 px/s, 35 damage, 2.0 s recovery. The Carrier turns at
  0.35 rad/s from broadside, so it needs a higher overload turn rate and an abort. **The charge ends at the leash.** No engines: no ram, only guns.
- **Shared ram code.** The logic sits inside `DreadnoughtBrain`. Extracting a `RamCycle` helper avoids a second copy; proving the Dreadnought
  unchanged costs a differential run. A copy is faster and leaves two versions. Recommended: extract, as its own task with no behaviour change.

### D. The Heavy Gunship (R6, R12)

- **Bands onto `BossPhaseDriver`** with `own_phase()`. Keep the tested edges by setting the ratios just under 0.6 and 0.3 (for example 0.5999:
  419.93 of 700), and let the brain act on its next tick instead of inside the hit callback. The heat counter and VENT stay in the brain:
  they are a cycle inside a phase, not a phase.
- **OVERHEAT must change something on entry.** Recommended: the broadside becomes a ripple along the whole flank (attacks), and the hull
  shows heat permanently with a dim orange vent glow (visuals); VENT keeps the vulnerable window.
- **EMERGENCY** already passes; add a lasting visual (sparks or smoke) and, if wanted, exhaust behind each boost (arena).
- **Broadside geometry.** Two or three muzzle slots per battery, rippled bow to stern like the Dreadnought's 0.25 s, or a wall of parallel
  rounds across the 144 px flank. The wall reads best and can be dodged: leaving it takes about 0.25 + (72 + 20) / 360 = 0.51 s against 1.2 s of
  flight at 420 px. Slots are pure scene work, but a battery part is only 40 px long, so the wall needs its muzzles on the hull line.
- **Self-hits.** `EnemyRocket` knows its launcher and could ignore it for life. Simple and certain, and it ends the need for the special
  difficulty cap. The cost: the player can no longer bait a rocket into its own ship. Alternative: the Dreadnought's rule, no boost while an own
  rocket is near the path, which keeps the trick but is harder to prove.

### E. Phases on a level route

The driver listens to damage, so it runs with the brain off. Recommended: on a route a phase changes **vulnerability, visuals and attacks**
(cooldowns, which cues are allowed, an extra launch), never motion, which the author drew. That gives every phase two aspects in the shipped
level. A ram on a route would need the phase to end the route, which breaks the lint's timing guarantees, so it stays out.

## Risks, by weight

1. **Launcher change breaks the two shipped bosses.** Opt-in fields, their suites untouched, one differential run.
2. **Drones vanish or pay score** when the Carrier dies or leaves (traps 1 and 2 in `1-context.md`). One test each.
3. **Too much at once.** Battery, beam, bow, bank, ring and drones have no shared gate today. Add one before adding weapons, and measure density as Phases 11 and 12 did.
4. **Emergent-encounter replay shifts.** `test_emergent_strike_group.gd` replays seed 9. The order of random draws should stay the same: one per child, as now.
5. **Gate time.** 206.6 s used of 240 s, shared with Phases 19 and 20. Suggested ceiling for this phase: +12 s *(judgement)*; hand-ticked rows, no exit probes.
6. **Nothing is play-tested**, as in every phase before. Side beam, ram and shield numbers are first guesses.

## Testing

Reuse the spec shape of the boss suites, run in both harnesses. New or changed: launch rows through `BossReinforcements` (including the
wrecked-hangar row §40 names), an Assault score row, a side-beam file with the `BEAMS.md` rules and a failing synthetic value, a phase-snapshot
row per step for both ships, ram rows, a density measurement, difficulty inequalities for the beam period, route cues for the beam and the bank,
and a level 1 lint and pattern check. The full list of cases is in `1-context.md`.

## Suggested order of work

1. Opt-in launcher fields, with the shipped bosses unchanged. 2. Hangars, scoring, adoption and route cues onto it. 3. Carrier ladder,
snapshot and per-part gate. 4. Side beam. 5. Phase 3 weapons. 6. Ram helper extraction. 7. Overload phase. 8. Gunship ladder and self-hit.
9. Broadside. 10. Art for the new states. 11. Level 1 cues. 12. Density, docs and dossier.

Steps 1, 2, 6 and 7 look large; the rest medium or small.

## Questions for the owner

1. **Do the Carrier's drones die with it?** Today they outlive it. The shared boss rule, and the scoring behind it, is that they die unpaid.
   Default: they die with it.
2. **Does a wrecked hangar get one last launch?** Default: no; losing a *gun* makes the surviving hangar on that side answer instead.
3. **When does the core open: after 3 parts (your earlier choice) or 4?** Four makes the new second phase longer. Default: 3.
4. **Side beam: a long narrow line from each gun, or a curtain as wide as the hull?** Default: the line.
5. **Should the Carrier start with a shield over engines and hangars that collapses in phase 2?** Default: yes.
6. **Are defense-site encounters, squad beams, twin-drone re-pairing and an EMP pulse left out?** Default: yes.

## Questions the plan must settle

- Second bay on a part, or a loss count on the periodic bay (section A).
- Whether doors close when the player is lost, or the open cycle finishes.
- How a Carrier that leaves on a route treats live drones: a lint rule on the launch tail, or a container that waits until it is empty.
- What happens to the enum value PANIC (append-only): likely kept as the movement phase for ladder phases 3 and 4.
- Whether the ram's leash clip also applies to a `start_engaged` reinforcement Carrier, whose anchor is its spawn point.
- Which new timings get difficulty tags; beam scenes themselves stay untuned until Phase 20.

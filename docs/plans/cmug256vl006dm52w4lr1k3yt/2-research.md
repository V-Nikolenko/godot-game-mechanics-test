# Phase 17 — roster readability, checklist audit and cleanup: research

Research stage, epic `cmug256vl006dm52w4lr1k3yt`, task `cmug256vq006hm52wi28r7a6h` (2026-12-23, code at `58ae639`). `1-context.md` beside
this file holds the requirements (R1–R14), measurements, the per-enemy audit and the debt lists. Nothing here is decided: the plan stage
decides and the owner approves. Labels: *(measured)*, *(judgement)*; anything else is cited.

---

## 0. Scope check (against the code, DECISIONS.md and the as-built reports)

| # | Scope as written | What is true now | Adjustment |
|---|---|---|---|
| S1 | Apply the readability rules to enemies and projectiles **not re-arted in their own phase** | Only the Bonus Drone was never redrawn. But most redrawn ships still miss §21.2: their outline is almost as dark as space *(measured)*, worst on the Hacker, Carrier, Emplacement, Support and Sniper | **Widen** to any sprite that fails a measured edge rule. Otherwise the pass would touch one sprite and leave the actual problem |
| S2 | Red / maroon / orange accents, gameplay lights for armed, charging, locked, shield, overheating, destroyed | The lights exist, but "locked" (white) is wrong or missing in five places, two structures have no light, the Bomber has no charge cue | **In scope**, small code fixes |
| S3 | Check the size language | Canvas sizes comply; **drawn** sizes do not for the Razor Drone (28 × 36, target 40–56) and Missile Corvette (64 × 69, target 80–112), slightly for the Twin-Laser Drone (22) | In scope; art only, keep collision shapes |
| S4 | Check every enemy against its verb and the checklist | 15 files have no checklist, 4 are short, 3 variants have no file; no verb is written anywhere | In scope. The audit in `1-context.md` §3 is the draft; no enemy fails the verb test |
| S5 | Confirm the first-pass roster | All 13 present and placed. The Hacker Disruptor (not in §36) is **built but placed nowhere** | Confirmed; the Disruptor is an owner choice (§7 Q3) |
| S6 | Add a roster-wide invariant for one Open Space and one Assault test per enemy | 27 of 28 scenes already have a both-mode row; only the Bonus Drone lacks one, and nothing enforces the rule | **Smaller than written:** one gate plus one row, not a new test family |
| S7 | "…with only the constraint changed" | Phase 15 moved level ships onto authored routes with the brain suspended. The harness's "Assault" world is therefore the constrained brain, which levels use only for boss hangars, structures and bosses | Keep the rule as the owner wrote it. Suggest a second check: a mobile family placed in Assault has route actions (§3.3) |
| S8 | Clear leftover debt "if still present" | `yellow_*.png` and `movement_speed` are still there. Retired **scenes and configs are already gone**. New finds: 4 more orphan PNGs, 3 editor files, 1 dead Bomber field, about a dozen dead members | In scope; the enemy part only. About 80 unreferenced racer / menu / icon images are **not** enemy debt |
| S9 | Bring documentation up to date | `docs/game-structure.md` describes the game before the rework; 12 `ENEMY.md` files still mention rails or an AI-flown level 1 | In scope |
| S10 | not in the text | Ph15 left "delete or keep the brains' Assault code" to this phase | **Recommend keep** (§3.5): R9 depends on it and it still runs in shipped fights |
| S11 | not in the text | Phases 2–14 parked audio, boss / part / module HUD, per-part score, barks, off-screen indicator, attack tokens, the Gunship's self-hits here | **Recommend out**, each listed for the owner (§7). None is in this phase's written scope and the project has no audio at all |

**Boundary with later phases.** Ph18 reworks the Carrier and Heavy Gunship, and Ph20 repeats the checklist audit for Ph18–19 behaviour. So
Ph17 changes only cues and art on those two, and writes the checklists so that Ph20 can diff them.

---

## 1. External findings

Pages marked ✓ were opened; the numbers in that row come from the page itself.

| # | Finding | Tradeoff | Typical values | Source |
|---|---|---|---|---|
| F1 | Microsoft's guideline for games asks for a minimum contrast between important elements and their background, names outlining characters as a way to get it, and wants an outline that works against **all** backgrounds an element appears on. Contrast is to be measured at the lowest-contrast part of a busy background | Written for low vision and mostly illustrated with UI. Applied to every pixel it would flatten the faction's dark look; applied to the outline only, it does not | 3:1 for large elements, 4.5:1 for standard-sized ones that carry gameplay information, 7:1 in a high-contrast mode | [XAG 102](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/102) ✓ |
| F2 | Colour alone should never carry information; pair it with shape, pattern, position or sound | Our state language is colour on one 8 px dot. Adding shape everywhere is a lot of art, so spend it where a mistake costs the player: locked shots and armed ordnance | — | [XAG 103](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/103) ✓ |
| F3 | Valve separated Team Fortress 2 characters from backgrounds with rim highlights and kept shadows off pure black; without a rim, shadowed sides merged into the environment. Medic markings were almost impossible to spot in playtests until the style was pushed | A rim is a style commitment for the whole cast; one ship without it looks wrong. It adds an edge, it does not repair a weak silhouette | — | [How Valve makes art to enhance gameplay](https://gamedeveloper.com/art/in-depth-how-valve-makes-art-to-enhance-gameplay) ✓ (article summary, not the talk) |
| F4 | Judge a screenshot with the colour removed: if values do not separate the actors from the ground, hue will not. One developer's fix was to darken the background and brighten actors | "If everything is drawing attention, nothing will": bright edges, lights and bullets compete, so the ranking has to be set (bullet > state light > edge > hull) | — | [How to reduce visual confusion](https://www.gamedeveloper.com/design/how-to-reduce-visual-confusion-in-your-game) ✓ |
| F5 | In shmups, bullets must stay on top of everything and high-contrast; Cave reserves pink and bright blue for them. Enemies should visibly react when hit, and off-screen enemies should not shoot | Open Space deliberately breaks the last rule (§5.6: the Sniper fires from outside the view), so it owes the player a cue that reaches into view | — | [The anatomy of a shmup](https://gamedeveloper.com/design/the-anatomy-of-a-shmup) ✓ |
| F6 | 20XX chose instant readability over detail and gives every attack a long, obvious tell | Longer tells make an enemy easier; ours are pinned by Ph16's floors, so improve how a tell **looks**, not how long it lasts | — | [Crafting the visuals of 20XX](https://www.gamedeveloper.com/design/crafting-the-visuals-of-i-20xx-i-for-maximum-comprehensibility) ✓ |
| F7 | Static "unused asset" scanners miss paths built at runtime; a Godot tool author marks such matches low-confidence and says the analysis "always has edge cases" | A permanent "no orphan asset" gate would need a keep-list and would fire on work in progress. A one-time sweep with a human-read list is cheaper | — | [Godot forum: project-hygiene docks](https://forum.godotengine.org/t/three-small-project-hygiene-docks-dead-code-stale-todos-unused-assets/146007) ✓ |

**Thin or unreachable.** No developer postmortem on dark enemies over dark space was found, only forum comments (one developer added white
enemy outlines for dark backgrounds; seen in search results, not opened). No source discusses the cost of rim shaders in Godot. Searches for
"every implementation must have a test" meta-tests found only small projects doing the same thing, and one article (dev.to) returned 404; the
design in §3.3 rests on this repository's own five roster gates. The 24–36 … 320–512 px bands are the owner's, not a genre standard.

---

## 2. What the measurements say

1. **The problem is value, not hue.** The edges are already blue; at a contrast of 1.0–1.4 against space they cannot be seen. Repainting
   ships brighter or redder (which §21.2 forbids) is not needed.
2. **It affects a minority badly.** By share of outline reaching 3:1: six enemies are at 17 % or less (Hacker, Disruptor, Carrier,
   Emplacement, Support, Sniper), six more at 35–47 % (Gatling, Bonus Drone, Gunship, two jammers, Fighter), the other sixteen above half.
3. **One rim colour works on both backgrounds:** steel blue (0.33, 0.45, 0.62) gives 4.0 on the hub and 3.6 on the clouds *(measured)*. The
   level's green surface layer is a mid tone and was not judged.
4. **The weakest dangerous objects are the Dumb and Pursuit rockets,** thin and dark magenta. Bullets are fine.
5. Limits: stills only, no code-drawn effects, one hub colour without stars, a judged 3:1 threshold. A display check by a person is still owed.

---

## 3. Candidate approaches

### 3.1 Making silhouettes readable

| | Approach | For | Against |
|---|---|---|---|
| **A (recommended)** | A small headless script recolours only the **outermost pixels that fail** the contrast rule, inside the existing silhouette, on listed PNGs. Modelled on `strip-sprite-bg.sh` (dry run, refusal rules) | Exact footprint, so frozen hurtboxes and size pins hold; repeatable; keeps each ship's art; no runtime cost; the prototype looks right on six ships | Edits art files. A uniform rim is flatter than hand lighting, so it may need a "light from above" weighting. Must be looked at per sprite |
| B | A rim in the shader | Tunable live, covers future art, could become an accessibility option | 15 scenes already use the hit-flash material and one sprite has one material; many enemies share no material at all; neighbour sampling on every sprite; cannot be seen or tested headless |
| C | Regenerate failing ships with PixelLab | Best possible art; can fix size too | New silhouettes; parts and wrecks must match their hull; muzzle and light positions move; view-angle failures. Right only where the **shape** is wrong |
| D | Change the backgrounds | No art edits | Space is already near black (0.04, 0.04, 0.08); lightening it enough costs bullet contrast and mood |

Use A for the failing list. Use C for the Bonus Drone and, if the owner agrees, the Razor Drone and Missile Corvette sizes. Keep B in mind as
a future high-contrast option.

**Which textures:** hull or base sprites only. Parts sit on hulls and need separation from the hull, not from space. Wreck art should stay
dark ("dark = destroyed"). Suggested first list: Hacker, Carrier hull, Emplacement base, Support, Sniper, Gatling, Gunship hull, two
jammers, Fighter; then whatever remains under the gate's floor. The Disruptor shares the Hacker's hull.

**Dreadnought and Carrier:** their long straight sides are the dark part. A rim there also separates hull from engine wake and wrecks.

### 3.2 Making the state language true

| Fix | Option taken | Alternative |
|---|---|---|
| White = locked on routes | `RouteDash._lock()` sets COMMIT, then ARMED once the flight is under way | Keep red on routes and document the exception (level 1 would then never teach "locked") |
| Ram Corvette | COMMIT at `aim_frozen`, inside the wind-up | Move the freeze (changes difficulty: no) |
| Beam cannon | Its aim locks at telegraph start: either show COMMIT for the last part of the telegraph, or accept that beams have their own cue (the line itself) | Setting `commit_seconds` is only a cue for the Lance today; check what else reads `is_committed()` before using it |
| Boss core "critical" | A non-white blink. Orange already means overheating, which fits a critical reactor | Leave it; the overlay already shows the phase |
| Bomber | A CHARGING light on the last part of APPROACH, and real bay doors that open for RUN | Light only (cheaper, but R7 stays unmet) |
| Shield Generator, Power Source | A light: SHIELDED while sustaining; for the source, ARMED or none | Document that bubbles and glow are their cue |
| Light size | Scale by class (for example ×1 / ×1.5 / ×2) | Leave at 8 px; measured about 7 px on screen at cruise zoom |

These touch timing only through the light, never the attack: windows, `describe()` durations and difficulty floors stay as they are.

**Baked cyan** on six ships: recolour to a neutral cool white, or accept it. Recommend changing only the big centre lights of the Hacker
and Support Ship, which look like shield emitters, and leaving small cockpit glints.

### 3.3 The mode-compatibility gate (R9)

| | Approach | For | Against |
|---|---|---|---|
| A | A registry of scene → test file and function name, checked by reading the source | Very cheap; no behaviour run twice | Text matching: a renamed or gutted test can still pass |
| **B (recommended)** | A new sweep that, for every enemy scene, runs a small **shared** spec in both worlds: joins `enemies`, survives N ticks without errors, stays finite, answers damage and dies; plus a **per-family behaviour check** from a table (a callable that returns messages). A scene with no table entry fails | Actually runs each enemy in both modes; the table is one line per family and may call logic the dual-mode file already has; a synthetic entry proves it can fail | Some overlap with the 27 existing rows; costs gate time |
| C | Move every both-mode row into one parameterised file | One place | Rewrites about 1500 lines of green tests for no new coverage |

Notes for B: "same specification" must be literal — one callable, called with each harness, no mode branch except the criterion the
constraint changes (the rule `test_enemy_dual_mode.gd` already states). Families whose spec is legitimately different by mode (Carrier
SCREEN / CROSS, structures drifting) say so in the table. The Laser Emitter runs through its fence, the twin drone through its pair spawn.
The **Bonus Drone gets a real row** (one hit kills it, it never hurts, it scores), not an exemption, because §40 says every enemy.

Optional second check, S7: every mobile family in `wave_builder.gd` has a `RouteActions` script or an exemption with a reason. Lint L4 / L7
only notices this once a designer places the ship.

### 3.4 A readability gate

Per hull texture: share of outline pixels with CR ≥ 3 within 2 px, against the hub colour and the cloud colour. A prototype over all 109
enemy PNGs (912 k pixels) took **0.18 s** *(measured, files read from disk; the gate would read imported textures)*. Recommended floor after
the rim pass: 60 % *(judgement)*, with exemptions that carry a reason, and a synthetic all-dark sprite that must fail. Also check drawn size
against a class table. It cannot judge beauty or motion; it stops the next dark-on-dark ship.

Not recommended as a gate: red-accent share, "has a light", unused assets (F7).

### 3.5 The brains' Assault code (Ph15's open question)

**Keep.** (1) R9 needs the constrained brain in the Assault world. (2) It runs in shipped play: Fortress hangar Swarm drones, and it is what
Dreadnought escorts and any OWN ship would use. (3) Fourteen brains hold an `EngagementBudget`; removing it edits every family for no
player benefit, right before Ph18 reworks two of them. Cost of keeping: reading cost and test time. The plan should record the decision so it
stops being an open item.

### 3.6 Cleanup

Delete in one task: the six PNGs with their `.import` files and the three `.pdn` sources; `movement_speed`; `min_run_length`; the
zero-reference members and the `load_level` / `LevelResource` / `WaveBuilder.level` chain; `apply_alternate()` with its flags and unit tests.
Keep `lead_target`? It is a tested primitive of the §3.2 list with no user, so recommend keeping it.

The four mirror config fields are traps rather than dead. Options: (a) make the scene read them (behaviour-neutral, best); (b) delete them and
let tests read the scene; (c) leave, documented. Recommend (a) for the three boss ratios and (b) for `module_x_extent`.

### 3.7 Checklists and roster documentation

Use one format: the 17 questions of §43 in order, in the two-column table Fighter and Gatling already use, headed by the verb. Add a summary
table to `docs/enemy-roster.md`: verb, size class, preferred distance, movement signature, telegraph, state change, encounter use. A light
gate can check that each enemy directory has an `ENEMY.md` (or names its base's) with a checklist of 17 rows. It cannot check that answers
are true, so say that in the test. Fix the stale lines in `1-context.md` §7 family by family while writing each checklist; rewrite the
affected parts of `docs/game-structure.md`.

---

## 4. Recommendation

In this order, each part shippable alone:

1. **Cleanup first** (§3.6): smallest, and the later sweeps then see a clean tree.
2. **State language** (§3.2): route dash, Ram, boss core, Bomber cue, structure lights, light size.
3. **Rim tool, rim pass and readability gate** (§3.1 A, §3.4), split by ship group so each sprite is looked at. Rockets included.
4. **Redraws**: Bonus Drone; Bomber bay doors; Razor and Corvette size if the owner agrees.
5. **Rounds**: Razor pulse and Fortress core ring move from the legacy orange scene to one in `rounds/`; race stays.
6. **Mode-compatibility gate** (§3.3 B) with the Bonus Drone row.
7. **Checklists, verbs, roster table, stale docs** (§3.7), last, because 2–5 change the answers.

Parts 2–5 touch several of the same scenes, so the plan has to chain tasks that share a scene. Known collisions: Bomber (2, 4), Fortress
(2, 5), Razor (4, 5), Hacker and Support (2, 3).

**Starting values** *(judgement unless marked)*: rim colour (0.33, 0.45, 0.62); applied only below 3:1; one pixel wide; outline band 2 px;
gate floor 60 % of the outline; alpha ≥ 0.5 counts as solid; light scale ×1 up to 40 px drawn, ×1.5 up to 120 px, ×2 above; Bomber charge cue
at least 0.25 s, the Ph16 telegraph floor.

---

## 5. Risks and edge cases

| Risk | Why | Mitigation |
|---|---|---|
| Rim looks cheap or fights the red accents | Uniform one-pixel outlines flatten pixel art | Recolour only failing pixels and never red ones; look at every result at 1×, 2× and in a group on both backgrounds |
| Rim pixels appear between a hull and its parts | Part sockets are holes or edges inside the hull | Treat only the outer contour (flood fill from the border), not inner holes |
| Bright edges outrank bullets | F4, F5 | Rim CR about 4 stays below bullets (about 5) and lights; include rounds in the composites |
| Hit flash and tints | Flash, EMP static, unpowered `modulate` multiply the rim | Nothing to do; tints darken it equally. Check a powered-down turret still reads as "off" |
| Redraw moves muzzles | Razor, Corvette, Bomber have `Marker2D` / tube positions | Sprite tests pin node positions; keep the node type and name |
| Light change breaks tests | Many rows read `StateLight` | Each fix starts from the failing test; do not touch durations |
| New rounds change a derived number | Core ring is the slowest bullet source (210 px/s) and its pool is 72 | Set speed and damage as today; `test_enemy_bullet_lifetime.gd` and `test_fortress_weapons.gd` must pass unedited apart from the scene path |
| Deleting something found by name | Static sweep limits (F7) | Full import, boot, load-integrity and UID gates; read git history of each file; one commit |
| Config field removal ripples | Whole-config pin rows | Edit those rows in the same task |
| A both-mode sweep leaks or is slow | It instantiates 28 scenes twice; the Fortress and Dreadnought are heavy | Hand tick, load each scene once, no real physics; `scripts/check-test-leaks.sh`; the parameter-is-a-label rule (harnesses must not be built in `use_parameters`) |
| Checklists become fiction | Written from docs | Each answer cites a config field or test |
| Judging art without a display | No one has seen the game run | Report it; give the owner a short play-check list |

## 6. Testing requirements

- **Mode gate:** missing-entry failure, synthetic enemy that breaks the shared spec, both harnesses per scene, Bonus Drone row, no writes to
  shared configs.
- **Readability gate:** real hull textures pass; an all-dark synthetic image fails on the hub; an all-white one fails on the clouds; a sprite
  with a dark outline and a bright second ring passes; the exemption list has no stale names.
- **Rim tool:** same opaque pixel count before and after, idempotent on a second run, inner holes untouched, refuses an opaque-corner image.
- **Lights:** for each fixed family, white is shown from the moment the aim is frozen and not earlier, in both modes where it has a brain, and
  on a route; the attack's timing is unchanged. The Bomber shows yellow before its first drop.
- **Cleanup:** existing import, load, UID and roster gates; `grep` for each deleted name returns nothing outside history documents.
- **Docs gate:** every enemy directory resolves to a checklist with 17 answers.
- **Budget:** GUT was 203.65 s at the Ph16 close, ceiling 240 s. This phase should need only a few seconds; measure with
  `scripts/gate-time.sh` and suggest a phase line of 215 s *(judgement)* so Ph18–20 keep room.

---

## 7. Questions for the owner, with the default to take

| # | Question | Default |
|---|---|---|
| Q1 | May the pass touch ships that were already redrawn, giving them a thin cool edge? | **Yes**, otherwise the readability goal is not met |
| Q2 | Redraw the Razor Drone and Missile Corvette bigger so they match their size class? Hit areas stay the same | **Yes for both**; the Razor is the more visible one |
| Q3 | The Hacker Disruptor is finished but never appears. Place it in one Open Space encounter, or leave it? | **Leave it and record it.** A placement is new content, and it locks abilities, so it deserves a play-test |
| Q4 | Sound for enemy warnings: many phases pointed here, but the game has no sound at all | **Not in this phase**; make it its own idea |
| Q5 | An edge-of-screen marker for attackers outside the view (it would also serve the Salvage Drone), plus boss and part health displays | **Not in this phase**; a separate HUD idea. This is the largest readability gap the art pass cannot close |
| Q6 | Heavy Gunships sometimes hit themselves with their own rockets, on Normal too (10 of 24 test runs) | **Not here**; give it to Phase 18, which reworks that ship |
| Q7 | Delete the unused Assault behaviour inside enemy brains? | **Keep it** |
| Q8 | Remove the roughly 80 unused racer, menu and icon images as well? | **No**; some may be planned content |

## 8. Hand-over to the plan

Outside this phase, to be listed under *Out of scope*: audio; HUD work; boss "one more gun", attack tokens, morale (Ph18 / Ph20); hazard and
beam difficulty (Ph20); hull line of sight, capital wrecks and damaged looks for plain hulls (Ph19); Carrier and Gunship behaviour (Ph18);
reactions for the families that ignore squad messages; the `Hazards` pre-filter; muzzle flash and spin-up particles; play-testing.

The measuring scripts were throw-away. The method in §2 and `1-context.md` §4 is complete enough to rebuild them.

# Enemy rework, phase 17: roster readability pass, design checklist audit and cleanup — PRD

Epic `cmug256vl006dm52w4lr1k3yt`, phase 17 of 20 of the enemy rework.

## The ask

The epic:

> This closing phase checks the whole reworked roster against the idea's cross-cutting rules and fixes what falls short. It applies the readability rules to any enemy or projectile not re-arted in its own phase, within the faction palette: a silhouette readable at distance, red, maroon or orange faction accents, high-contrast gameplay lights for armed, charging, locked, shield, overheating and destroyed states, and cool edge highlights on dark hulls. It checks the size language (24–36 px swarm up to 320–512 px boss) against the 64×64 player reference. Every enemy is checked against its combat verb and against the compact design checklist, and gaps are fixed or recorded. The phase confirms the recommended first-pass roster is fully present. It adds a roster-wide invariant test enforcing that every enemy has at least one automated test in each of the Open Space and Assault harnesses, run against the same behaviour spec with only the constraint changed. It clears the leftover debt the current-state audit recorded, if still present: orphaned art (yellow_shielded.png, yellow_unshielded.png), dead config fields such as the Bonus Drone's unused movement_speed, and retired enemy scenes or configs left behind. Finally it brings the per-entity ENEMY.md files, docs/enemy-roster.md and the architecture docs up to date for the finished roster.

Scope of this phase, as given: `ENEMIES_OPEN_SPACE_REWORK_IDEAS.md` §1.1 (combat verbs), §1.2 (movement as weapon), §21.1–21.3
(readability and size language), §22 (sprites), §23 (visual states), §36 (first-pass roster), §40 (both modes), §43 (design
checklist); `ENEMIES.md` cross-cutting findings (orphaned art, dead config fields, retired files, roster docs).

The original idea, in the owner's words:

> Analyze the files with ideas, add improvements to it if you have any great ideas, research and create a plan to implement ALL those ideas. Be sure, to add in the review all changes you proposed at the top of the document, if you have any.  ENEMIES_OPEN_SPACE_REWORK_IDEAS.md - file with all ideas proposed.   ENEMIES.md - current implementation.

The owner's notes on this phase's plan review were not handed to the task that wrote this file; the plan's review history is
`docs/plans/cmug256vl006dm52w4lr1k3yt/4-review.md` (round 1 `CHANGES_REQUESTED` with 12 findings, round 2 `APPROVED` with five
minor ones).

### The tasks

**t1 — The project no longer carries unused enemy pictures or enemy code nothing calls.** Delete the nine orphan files in assault/assets/sprites/enemies/ (with .import), the unreferenced members, the unused LevelResource loader chain and DefenseProfile.apply_alternate() with its flags and unit rows, plus the doc lines that name them. Confirm each name with the code graph and a string grep first; report anything that turns out to be used and leave it.
*Accepted when:* Every listed file and member is gone, or is reported as used. A grep per deleted name finds nothing outside history documents. drone.png, hazards/*_base.png, lead_target and all racer/menu/icon images are untouched. No behaviour change. Gate green, GUT time recorded.

**t2 — Every number in an enemy settings file does something when you change it.** Delete BonusDroneConfig.movement_speed, BomberConfig.min_run_length and CarrierConfig.module_x_extent. Add BossPhaseDriver.own_phase() and let SpaceFortress and Dreadnought apply critical_core_ratio (and shields_exposed_battery_losses) from their config before bind().
*Accepted when:* A boss whose private config says 0.6 enters critical at 60 % core health; two instances never share a written phase; shipped behaviour is identical; config pin rows updated; scene-equals-config rows still green.

**t3 — A white enemy light always means "locked on, move now", in level 1 too; damaged boss cores blink orange.** RouteDash shows COMMIT from the lock (Ram for its whole charge, Swarm and Razor for 0.15 s, then ARMED); the Ram brain shows COMMIT when its aim freezes; the Swarm lunge starts white; Fortress and Dreadnought cores blink VENTING in critical; the Shield Generator gets a cyan StateLight. Only lights change.
*Accepted when:* The light rows of plan 2.3 pass in both modes and on routes. Position, rotation and timing traces are unedited and green; describe() durations unchanged; lint at 0 errors. The state-language rule is written in state_light.gd and global.md with its two exceptions (wreck fuse, Hijack Pulse), whose code is unchanged.

**t4 — Enemy warning lights are as big as the ship they belong to.** Set the host StateLight scale per scene by drawn hull length (1.0 / 1.5 / 2.0) and add tests/integration/test_state_light_sizes.gd.
*Accepted when:* Every host light has its class scale; the Salvage Drone is at 1.5; only the Power Source, Bonus Drone and Support Ship are listed as having no light, each with a reason; a synthetic wrong scale fails. Existing light-position rows are green unedited.

**t5 — The Bomber opens its bay doors and glows yellow before it drops anything.** New overlay sprite bomber_bay_open.png and BayOpen node, Bomber.set_bay_open(), bay_open_seconds, the brain's CHARGING cue at the end of APPROACH and its on_emp_started(), a `bay` route action, and `bay` cues for level 1's two bombers and any bomber template that drops. Art through the pixel-art-generation skill.
*Accepted when:* At least 0.25 s of yellow and open doors before the first drop in both modes; for a fixed seed the drops are identical to before; the `bay` action opens, lights, closes and is cancelled by an EMP; an EMP on an AI Bomber outside its run turns the light off and closes the doors for the whole window; every level 1 Bomber drop has a bay cue 0.3-0.6 s before it; lint at 0 errors; the sprite was opened and judged at 1x on both backgrounds.

**t6 — A tool can give a dark sprite a readable edge, and a check fails when an enemy is unreadable or the wrong size.** scripts/lib/sprite_edge.gd (measuring and rim rules), scripts/rim-sprite.sh + scripts/lib/rim_sprite.gd (modelled on strip-sprite-bg), tests/unit/test_sprite_edge.gd and tests/integration/test_sprite_readability.gd with its shrinking PENDING list. No game sprite is changed in this task.
*Accepted when:* Measured shares match plan 2.6 within 2 points; the tool never changes alpha or an interior pixel, is idempotent and refuses an opaque-corner image; the size rule has no tolerance and reads the scene file; the gate is green with exactly the listed PENDING entries (sizes: Razor 36, Corvette 69, Bonus Drone 18), and its synthetic failing cases fail; at most 2 s of GUT time.

**t7 — Fighters, snipers, hackers, rams and the other small ships stand out against dark space.** Run the rim tool on the eleven small-ship and specialist sprites of plan 2.7, keep the Twin-Laser Drone's dark lens, dim the Hacker dish's cyan lens. Look at every result.
*Accepted when:* The listed sprites pass the readability gate and are off PENDING; test_ph8_sprites.gd and test_ph9_sprites.gd are green; opaque pixel counts are unchanged; every image was viewed before and after on both backgrounds, alone and in a group.

**t8 — Jammers, emplacements, the Carrier, the Heavy Gunship and the Dreadnought stand out against dark space.** Run the rim tool on the seven structure and hull sprites of plan 2.8 and check each heavy composited with its parts and its wrecks.
*Accepted when:* The listed sprites pass the readability gate and are off PENDING; test_ph10_sprites.gd and test_dreadnought_sprites.gd are green unedited; composites with parts and wrecks were viewed; destroyed and unpowered states still read as dark.

**t9 — Enemy rockets and mines are easy to see, and no enemy fires the old orange bullet.** Warm-red edge on the rocket sprites, steel edge on four mine sprites; the Razor Drone fires the Pulse Round; a new RING round for the Fortress core. Racers keep the old bullet.
*Accepted when:* Rockets and mines pass the gate and are off PENDING; nothing under assault/scenes/enemies/ uses enemy_bullet.tscn (script comments ignored); the core ring pool stays 72; the round-lifetime sweep covers the Razor's Pulse Round and the new RING round and passes; docs/BULLET_POOL.md lists RING; speeds and damage unchanged; racer weapon untouched.

**t10 — The Bonus Drone looks like a golden prize, not like a small red enemy.** New 32 x 32 bonus_drone.png through the pixel-art-generation skill, runtime tint and scale removed, drone.png deleted.
*Accepted when:* Drawn 26-32 px, gold, no red accent, passes readability and size gates with the scene's sprite scale at 1, and both its PENDING entries (share and size) are gone; still 1 HP, harmless, same body and hurtbox; drone.png has no reference left; candidates were compared at 1x.

**t11 — The Razor Drone is as big as its class, and its wings can be hit.** Redraw razor_drone.png on the same 48 x 48 canvas at 44-48 px, give the hurtbox its own radius-18 circle, keep body and contact shapes.
*Accepted when:* Drawn 44-48 px long and at least 34 px wide; readable; off PENDING and off DRAWN_OVERRIDE; hurtbox radius 18, body and contact 12.5; geometry gates green; a player bullet 18 px off-centre hits and one 22 px off-centre misses; moved numbers in other rows are reported, not retuned.

**t12 — The Missile Corvette is as big as its class and fills the area that hurts you.** Redraw missile_corvette.png on the same 96 x 96 canvas at 80-88 x 74-84 px, drawn to the existing tube and light markers.
*Accepted when:* Size and readability gates pass and it is off PENDING; tube markers and light lie on opaque hull; no opaque pixel beyond 44 px from the centre; no collision shape, marker or launch row changed.

**t13 — Every enemy is proven to live, fight and die in both Open Space and Assault, and a new enemy without that proof fails the gate.** tests/integration/test_mode_compatibility.gd and tests/helpers/mode_specs.gd: a sweep over every enemy scene, one shared spec and one family spec run with the same parameters in both harnesses, including the first both-modes test of the Bonus Drone, and a check that routed families have route actions.
*Accepted when:* All enemy scenes (at least 28) have an entry and pass in both worlds; no spec branches on the mode; the Ram dies after its three plates are broken; the Hacker and Disruptor are spawned between 420 and 870 px; missing, stale, unreachable, self-freeing and twice-dying cases fail; at most 4 s of GUT time; no leaks; test_enemy_dual_mode.gd unchanged.

**t14 — Each fighter, small ship and specialist states the question it asks the player and answers the 17-point design checklist.** tests/integration/test_enemy_docs.gd plus the verb, checklist, variants paragraph and stale-line fixes in the eleven ENEMY.md files of plan 2.15. Confirm each answer in config, scene or test. The gate also rejects bare names of deleted tests; its output is the full list of stale references.
*Accepted when:* The gate is green with only the t15 / t16 directories PENDING; eleven files (and the Disruptor variant) pass; every answer names a field, node or test; no file names a deleted test; no sentence describes rails or an AI-flown level 1; weak answers are listed as known gaps with an owner.

**t15 — Each turret, jammer, generator, laser drone and target drone states its question and answers the design checklist.** The verb, checklist, variants paragraph and stale-line fixes in the ten ENEMY.md files of plan 2.16. The gate's output is the full list of stale references, deleted test names included.
*Accepted when:* Ten files (and the two jammer variants) pass test_enemy_docs.gd and are off PENDING; every answer names a field, node or test; known gaps listed with an owner.

**t16 — The Heavy Gunship, Carrier, Space Fortress and Dreadnought state their question and answer the design checklist.** The verb, checklist and stale-line fixes in the four ENEMY.md files of plan 2.17 (the gate's output is the full list of stale references, deleted test names included); the docs gate's PENDING list is then removed. These are the baseline Phase 20 audits against.
*Accepted when:* Four files pass; PENDING is gone from test_enemy_docs.gd; numbers match the shipped configs; each open gap names its owner phase.

**t17 — The whole enemy roster fits on one page and the game documentation describes the game as it is now.** Roster at a glance and first-pass table in docs/enemy-roster.md (gated), docs/game-structure.md rewritten, module docs, tests/README.md and CLAUDE.md updated, both PENDING lists confirmed empty, the epic dossier with an owner play-check list and the as-built section of DECISIONS.md.
*Accepted when:* Every enemy directory is in the table with the same verb as its ENEMY.md (test); game-structure.md names no deleted file or class; readability PENDING is empty and removed; GUT at most 215 s; dossier and as-built section written; the hand-overs declined in plan section 6 are named there, and mine / EMP values are on the owner's play-check list.

## Player-facing goal

Every enemy can be seen against space and clouds, is the size its role suggests, says what it is about to do in one colour
language, and asks the player one question of its own. The project carries no leftovers from the old roster, and the documents
describe the game that exists.

## Scope

**In:** looks, light cues, tests, docs, deletion. **Out:** any change to an enemy's movement, attack timing, damage, HP, speed,
range, score or random draws (the one named exception: the Razor Drone's larger hurtbox). Carrier and Heavy Gunship behaviour
went to Phase 18, damaged hull looks and hull line of sight to Phase 19, hazard difficulty and the re-audit of Phases 18–19 to
Phase 20. Audio and HUD work are separate ideas. The full list of declined hand-overs is in `REPORT.md`.

## Constraints

- Strict top-down art, the faction palette (navy / charcoal hull, red or maroon accents), no repainting ships brighter or redder.
- Frozen geometry: canvas sizes, node names, collision shapes and markers unchanged unless a task named the change.
- `StateLight.State` is append-only; white means the aim is frozen.
- GUT at most 215 s (hard ceiling 240 s).

## Open questions at the time

The research put eight questions to the owner with a default each (`2-research.md` §7); the plan took the defaults:

| Question | Resolved as |
|---|---|
| May already-redrawn ships get a thin cool edge? | Yes, only pixels that fail the contrast rule |
| Redraw the Razor Drone and Missile Corvette bigger? | Yes, both |
| Place the unused Hacker Disruptor? | No, record it |
| Sound for enemy warnings? | Not this phase |
| Off-screen attacker marker and health displays? | Not this phase, a separate HUD idea |
| Heavy Gunship self-hits? | Phase 18 |
| Delete the unused Assault code in enemy brains? | Keep |
| Remove the unused racer, menu and icon images? | No |

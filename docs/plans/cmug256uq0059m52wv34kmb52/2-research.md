# Research — Enemy rework, phase 15: Assault migration to spawn layouts and corridor-constrained AI

Research stage, task `cmug256uv005dm52w1d4ix4xo`, epic `cmug256uq0059m52wv34kmb52`, 2026-12-14, code at `b0b7f03` (the Phase 14 close).
`1-context.md` (same directory) is the inventory: files, reusable code, conventions, blast radius and the requirement list R1–R16 this file
refers to. Two subagents worked in parallel: a code inventory (spot-checked; one claim corrected) and a web search (§2). Anything not from a
source or a measurement is marked *(judgement)*.

## 1. Scope check (re-validated against the code, DECISIONS.md and the Ph1–Ph14 as-built reports)

The phase's scope was written before Phases 2–14 ran. They did much of it, by design: each roster phase took its own families off rails in
level 1 under frozen pins. **The plan must not re-do any of the following, and should say so to the owner.**

### 1.1 Already done by earlier phases

| Scope item | Done by | Evidence |
|---|---|---|
| Every level-1 **enemy** spawn off rails (Swarm, Razor, Fighter, Gatling, Sniper, Ram, Bomber, Corvette, Support, Mine Layer, turret group, twin pair, tender, Hacker, jammer, Heavy Gunship ×4, Carrier, Fortress) | Ph2–Ph11 | `grep "\.move("` in `level_1_director.gd`: only `b.ally()` and asteroid lines; pins in `test_level1_*_spawns.gd` assert "no `.move()`, `.free_after()`, `aim_mode`" per family |
| The space station's rail reinforcements (Ph3/Ph4/Ph5 deferred them to Ph15) | Ph11 retired the station; the Fortress's escorts are brain-driven through `BossReinforcements` | DECISIONS Phase 11 as built |
| `EnemyPathMover`'s `"AIStateMachine"` lookup "has no subject" | Ph3 deleted the light assault ship's state machine | only `tests/helpers/ai_state_machine_*` builds one |
| Sniper `FLY_IN_TIME` (the §31 example) | Ph4 | no hit project-wide |
| Gunship screen-top parking (E §7) | Ph10 (Heavy Gunship) | — |
| `EnemyBullet`'s literal arena box → `ProjectileLifetime` (§12) | Ph1; every later projectile was born with one | no literal −164 / 1444 / −444 / 1164 left; table below |
| `BaseEnemy` death `print` (E §7) | verbose-gated | `base_enemy.gd:348` |
| Corridor constraint on brain-driven ships (§34) | Ph1 built it; Ph2+ turned it on (`constraint_mode` AUTO) | NONE only on Carrier and Fortress (bespoke Assault movement) |
| Camera-edge despawn for brain-driven ships | Ph2 `EngagementBudget` → DISENGAGE → free outside the fixed `projectile_world_rect()` | 11 brains; structures via `AssaultDrift` |
| Ram prediction in Assault (§20) | Ph4 (lead 0.15–0.6 s, 240 px side offset → diagonal charge) | `ram_corvette/ENEMY.md`; only the *pin* is missing (R7) |

**Projectile lifetimes today (R11).** Every enemy round (Pulse 8 s / 1400 px, Scatter 2 / 450, Gatling Stream 8 / 1400, Heavy Shell 12 / 1800, Rail
4 / 2400, base `enemy_bullet` 18 / 2400), rocket (Dumb 4 / 1800, Cluster 4 / 1200, submunition 1.2 / 600, Pursuit 6 / 2400, Delayed Warhead 7 / 1300),
ordnance (energy torpedo 10 / 2400, gravity bomb 16 / 1800, pursuit bomb 10 / 2400, `mine.tscn` 10 s), mine (40 s; drifting 60 s; a *placed* mine turns
time and rect off), hijack dart (1.6 / 1400) and debris fragment carries a `ProjectileLifetime` with the world rect. Beams, rings and the mines' pulse /
EMP rings run on their owner-ticked phase clocks (bounded by the owner); `LaserRay` (a level hazard) on a `Timer`. **What is missing is not a
controller but a gate**: no sweep asserts that a *new* enemy projectile scene carries one (§3.7).

### 1.2 What is actually left (counts at `b0b7f03`)

| Item | Count / site |
|---|---|
| Rails in shipped level 1 | 9 `b.ally()` lines, 40 asteroid lines (25 big, 15 small) in `asteroid_belt`, the Bonus Drone (4 spawns per run, built in `level_1_director.gd:186–229`) |
| Rails elsewhere | `level_2_waves.gd`: 8 live `.move()` lines; the level is unreferenced and has no `ArenaCamera` |
| `EnemyPathMover` itself | 124 lines + 8 movement resource classes + `WaveBuilder.move()` / `.free_after()` / helpers + `SpawnEntryResource.movement` / `exit_mode` + a scene node in `big_asteroid.tscn` |
| Rail fallbacks | 16 `on_suspended()` overrides (6 with a weapon: fighter, Gatling, sniper, bomber, corvette, mine layer), 3 root rail clocks, `SniperTelegraph.start_rail_cycle()`, 27 `rail_*` config fields, pool sizes pinned to cover the rail cadence (the rail Gatling's starving 36) |
| `WORLD_SCALE` at runtime | `wave_manager.gd:194` (spawn) and `enemy_path_mover.gd:83/89` (movement) — nothing else (brains, `EnemyMover` and `Steering` never touch it) |
| Camera-keyed despawn | `EnemyPathMover` FREE_ON_SCREEN_EXIT (resting screen ± 80), `small_asteroid.gd:23–34`, `ally_fighter.gd:65–71`; `ArenaCamera.enemy_cull_rect()` / `EnemyWorld.cull_rect()` have **no production caller** |
| Camera knowledge in entities | `world_anchored_x` pan subtraction in 6 `_ready()`s; fire / clamp gates on `view_rect()` in 9 brains (legitimate: "what the player can see") |
| `BulletPool` container | `get_parent().get_parent()` (`bullet_pool.gd:66`), no override |
| Squads / roles | Only Fighter, Swarm, Gatling join a `SquadController`; formations of any other family are independent ships |
| Assault comms | `comms` null in Assault (Ph14 gate) |
| §20 patterns | Sniper: no deliberate off-view leg, no fire-in-view gate. Carrier: CROSS (the anti-pattern §20 names). Ram: pin only |
| §31 literals | `EXIT_OVERSHOOT` × 11 copies; fortress `assault_hold_y` 180, dreadnought legs y 160 / 400, tender `assault_hold_depth` 140 (fixed world-y / view-top anchors); bonus drone 560 / 4 s; columns at y −380; `RAIL_SPAWN_OFFSET` |

### 1.3 Items earlier phases deferred *to Ph15* (from the DECISIONS deferral tables)

| Deferred item | From | Recommendation (§ below) |
|---|---|---|
| Retire `EnemyPathMover` as the default; its `"AIStateMachine"` lookup | Ph1 | **In** (§3.1) |
| Move `BaseEnemy` to `global/` | Ph1 | **Owner choice**, default: move `base_enemy.gd` only (§3.12) |
| `SineMovement` and friends | Ph2 | **In**, with the mover (§3.1) |
| Who ticks fire on a rail | Ph1 t10, Ph3 X1 | Moot once no enemy can ride a rail; fallbacks deleted (§3.2, owner choice on timing) |
| `level_2_waves.gd` off rails | Ph4, Ph5, Ph10 | **Owner choice**, default: delete level 2 (§3.11) |
| Placed wells / anomalies / minefields / jammers / EMP zones / structures in Assault layouts | Ph6, Ph7, Ph8, Ph9 | **Capability in, content out** by default (§3.13) |
| Dreadnought level placement (a third persistent-ordnance `ENEMIES_CLEARED` exception) | Ph12 owner choice 4 | **Owner choice**, default: not placed (§3.13) |
| The Dreadnought's Assault stadium following the player's x / the camera's vertical pan (fortress hold y 180 shares it) | Ph12 | **In** with the carrier's view-tracking rule (§3.5.2) |
| Assault channels and wave-group messages; the idle tier for a wave owner | Ph14 | **In** as a per-wave-group channel (§3.4.3); idle tier stays off (Assault has no IDLE) |
| Level-1 laser columns still killing AI swarm drones / the corvette | Ph8 t17 | **Optional**, measured row + lever (§3.14) |
| `BulletPool` container injection | Ph1 → Ph2 → Ph5 (never done) | **In** (§3.10) |
| Corvette / Support in `ENEMIES_CLEARED` sections | Ph5 | **Out**: still a deadline risk; no level change asks for it |

### 1.4 Scope adjustments proposed

1. **The migration is mostly a retirement, not a rewrite.** Ph15's rail removal touches no brain-driven enemy line in level 1; it moves the
   Bonus Drone, allies and asteroids off `EnemyPathMover`, deletes the mover and its spawn surface, and deletes (or parks) the rail fallbacks.
   Estimated as one *medium* task per consumer group plus one deletion task, not a per-family migration.
2. **§12 becomes a gate**, not new lifetime rules: a roster sweep over projectile scenes. `max_distance_from_player` stays not built (Ph13's
   reason holds: it would pop rounds in view); `max_distance_from_owner` likewise (no consumer).
3. **§20 is the phase's real behaviour work**: the sniper's off-view relocation (with a fire-in-view gate), fighters taking the lower corridor
   when a sniper marks, the carrier holding partly in the corridor, and a ram prediction pin. Two of these **change recorded decisions**
   (Ph4's sniper corridor rule and Ph10's carrier CROSS); the plan must say so in `DECISIONS.md`.
4. **§35 / §17 for the remaining families** is real work too, but must stop short of Ph16's attack tokens (Ph14 deferred H1 to Ph16): roles,
   side claims and regrouping per family, no turn-taking token (§3.4).
5. **Gate room first**: GUT is at 233.82 s of 240 s; the phase needs a rule-1..4 gate-room task before any row lands (§5.2).
6. **Out of scope, reported as follow-ups:** the intro cutscene's and the Voeter mission's `next_scene_path` / `scene_path` point to
   `res://assault/scenes/levels/level_1.tscn`, which does not exist (the level is `edelia/1/level_1.tscn`); the Fortuna race mission holds an
   absolute Windows path. Neither is enemy work.

## 2. Findings from shipped games and developer writeups

A web-research subagent read each source below (the system11 forum thread and the GameSpot F.E.A.R. diary through
`scripts/fetch-page.sh` after a 403). One topic was thin: **no shipped-shmup postmortem** (Ikaruga, DoDonPachi, Raiden,
Sky Force, Danmaku Unlimited, Jets'n'Guns) turned up with concrete off-screen margins in pixels; the margin evidence is an
engine's documentation and developer forum posts. Numbers marked *(judgement)* elsewhere in this file are not from a source.

| # | Finding | Tradeoff | Typical values | Source |
|---|---|---|---|---|
| F1 | **Shmup spawns are a list sorted by scroll position, with authored paths kept on purpose.** Score Rush's engine stores each enemy as an x/y offset from "the screen position they should appear on" (one check per frame) and moves it on constant-speed Catmull-Rom splines; another engine wakes dormant enemies with triggers along the scroll, some conditional ("if a certain group of enemies has been killed"). Designers keep paths because "SHMUPs are all about detecting patterns" and placing each enemy "requires lots of fine-tuning". | Authored paths give learnable, exactly-dense waves; autonomous AI loses memorisation and the designer loses "where is it at time t". **Keeping the *when and where it arrives* contract (trigger, offset, delay) and handing only the *motion* to the AI** keeps most of the authoring value — which is exactly what Ph2–Ph10 did for level 1 and what the frozen pins enforce. | O(1) spawn check per frame; spawn margins must include anything drawn outside the hull (a shadow) | https://shmups.system11.org/viewtopic.php?p=1229287 ; https://www.gamedeveloper.com/design/designing-smart-meaningful-shmups |
| F2 | **Edge fairness: "allow time for the player to ready himself … wait a second before firing"; "off-screen enemies should not be able to shoot."** | A rail enemy was always in view, so this held for free. An AI enemy that relocates off the view (the §20 sniper) or waits outside it needs an explicit "fire only from inside the view" gate and an entry grace — the Ph8 turret rule (`EnemyWorld.view_rect()`) is the project's existing form of it, but not every Assault shooter applies it. | ≈ 1 s before first fire after appearing | https://www.gamedeveloper.com/design/the-anatomy-of-a-shmup |
| F3 | **Despawn margins come in two kinds**: an "extra border" past the edge once seen, and an "unseen grace distance" ("if an object has never been visible on screen, it won't be destroyed until it exceeds this grace distance") so things can spawn just off-camera. Shmup engines auto-destroy off-screen enemies "unless told not to"; stage scripts mix "wait time" with "wait for enemies to be dead". | A seen-then-left cull is cheap but is exactly the camera coupling §38 scraps; a never-seen enemy or one that never leaves **stalls a wait-for-dead section**. The project's answer (budget → DISENGAGE → free outside the fixed *world* rect, never the camera) is the bounded-exit variant; it must hold for every family the phase touches, and the deadline gate is what proves it. | GDevelop example grace distance 500 px (no default) | https://wiki.gdevelop.io/gdevelop5/behaviors/destroyoutside/ ; the system11 thread above |
| F4 | **Containment is predictive, and priority beats blending at a boundary** (Reynolds): "first predict our character's future position, if it is inside the allowed region no corrective steering is necessary"; weighted sums can "cancel each other out at inopportune times"; higher-priority behaviours decide what force is left for lower ones. | Clamping is exact but sticks and snaps at the wall; soft steering is smooth but needs a hard backstop. `AssaultCorridorConstraint` is a *velocity* filter with a soft band (120 px) and a hard band (450 px) — a priority stage after the brain's request, not a blended term — so the right shape already exists; what a §20 off-view excursion needs is a **predictive** use of the bands by the brain (plan a leg that turns back before the hard band) rather than a new constraint. | No number from the source; the project's 120 / 450 / 200 px/s are Ph1 values | https://www.red3d.com/cwr/steer/gdc99/ |
| F5 | **Formation → individual AI: fill slots inside-out, lock arrived units; or recluster by proximity and let simple behaviours read as tactics.** Pottinger (Age of Empires): form inside-out, a distance / collision / travel heuristic, three priority tiers (forming, moving to slot, placed), states broken / forming / formed. F.E.A.R.: a coordinator "reclusters AI into squads based on proximity", then "find participants → send orders → monitor"; "the simple behaviors give the impression of being complex", and callouts made the coordination visible. | A slot solver gives tidy shapes but must re-solve on a death; proximity squads with per-agent roles are robust to losses and cheap but give less shape control. The project already chose the second (Ph2 `SquadController`: a role board, event-driven, no clock) and Ph14 added facts-not-orders messages; §35 for the remaining families is **roles per family on the same board**, not a slot solver. | Three priority tiers (no numbers) | https://www.gamedeveloper.com/programming/implementing-coordinated-movement ; https://www.slideshare.net/lp4390a/fear-47151147 (slides 14–17, a secondhand copy) ; https://www.gamespot.com/articles/fear-designer-diary-2-a-study-of-smart-ai-part-ii/1100-6134022/ |
| F6 | **Pool coupling decides who owns a projectile.** Coupled pools guarantee every object is tracked; uncoupled ones need "in use" tracked outside the objects; on overflow: size so it never overflows, skip, reclaim the least noticeable, or grow. A Godot guide parents pooled bullets under a pool manager, returns them deferred because "tree operations during physics are unstable", and warns that "missed resets breed bizarre bugs". | A pool parented under the shooter ties bullets to it (they die with the ship) — the project's `BulletPool._exit_tree()` cancel; a container resolved by scene depth (`get_parent().get_parent()`) is a hidden scene-shape contract. **Explicit injection** of the container decouples both, at the cost of every spawner having to supply one. | Size against the peak of the most intense scene | https://gameprogrammingpatterns.com/object-pool.html ; https://uhiyama-lab.com/en/notes/godot/godot-object-pooling-basics/ |
| F7 | **Safe migration = golden master with seeded sampling, one seam at a time.** Snapshot "the last-known acceptable output"; a diff "doesn't make the code wrong… I need to check the result"; one master covers a fraction, so sample seeded inputs. Strangler fig: replace piece by piece, paying for "transitional code… that will go away". | Pinned spawn rows and section timings (the Ph2–Ph10 frozen constants) let each family migrate in its own task; characterization pins bugs too, and a larger sample costs gate time (GUT is at 233.8 s of 240 s). Old and new movers coexist until the last consumer is gone, then the old one is deleted in one task. | Seeded rng, fixed timestep | https://blog.thecodewhisperer.com/permalink/surviving-legacy-code-with-golden-master-and-sampling ; https://martinfowler.com/bliki/StranglerFigApplication.html |

**Tried and not used:** Orkin's GDC 2006 F.E.A.R. PDF (binary, the fetch script returned 0 bytes; the SlideShare copy was used);
the SCRAM role-assignment slides (over the size limit); Hungarian-vs-greedy slot assignment (search snippets from robotics
papers only, nothing read — not relied on); Reynolds's separate *Containment* / *Wall following* pages (the GDC99 paper covers them).

## 3. Candidate approaches per subsystem

### 3.1 What replaces `EnemyPathMover` for the last rail users (R1, R2)

The consumers are four, and none is a brain-driven enemy: the **Bonus Drone** (a `BaseEnemy` with no AI), **allies** (`AllyFighter`, not an
enemy), **asteroids** (`AsteroidBase` hazards, 40 lines in a DURATION section) and **level 2**.

| Option | What it means | For | Against |
|---|---|---|---|
| **A. Retire it** (recommended) | Bonus Drone gets a tiny `BonusDroneBrain` + `EnemyMover` (`constraint_mode` NONE: it crosses and leaves; a straight request at the legacy 1120 px/s, freed by a world-rect exit after it has crossed, `answers_emp()` overridden false to keep Ph11 owner choice 7). Allies and asteroids get a **constant world velocity** set at spawn (asteroid: `drift_velocity`, which the small asteroid already has and the big one gains; ally: its standalone `speed` + a heading), and a world-rect free instead of the camera cull. `WaveBuilder.move(b.straight(v, a))` becomes a spawn-layout field (e.g. `.drift(v, a)`, design u/s, scaled once in the spawn step). Then delete the mover, the 8 movement classes, `.free_after()`, `exit_mode`, the `big_asteroid.tscn` node | IDEAS §3.1 / §38 literally; removes the last movement use of `WORLD_SCALE` (E §7); one movement model project-wide; the strangler fig's last step (F7) | Every rail test row is deleted or rewritten (≈ 20 files, `1-context.md` *Blast radius*); asteroid positions must be proven unchanged (differential row, below) |
| B. Keep it as a documented exception for non-enemies | Asteroids and allies keep rails; a gate forbids `EnemyPathMover` under any `BaseEnemy`; the Bonus Drone moves to a brain | Smallest change; asteroid belt untouched | Keeps `WORLD_SCALE` in movement and a camera cull (§31, §38, E §7 all name it); two movement models forever; the asteroid's "rail writes position so velocity is unknown" hack (`big_asteroid.gd:20–34`) stays |
| C. Keep it as a test fixture only | As A, but the class survives for tests | — | Dead production code with tests pinning it; no value |

**Bit-identity of A for asteroids** *(measured shape, not yet measured numbers)*: a `StraightMovement(speed, angle)` rail puts the asteroid at
`start + (sin a, cos a)·speed·WORLD_SCALE·t` by position write. A drift of the same vector integrated per physics tick is identical in position
**unless the body is pushed** (`move_and_slide` collides; a position write does not). The plan needs a differential row (rule-4 style: old rail
and new drift side by side over the asteroid belt's 40 spawns, positions equal to a tolerance at every tick) written **before** the rails go,
then kept as a pin of the drift numbers. The asteroids' free moment changes (world rect instead of resting screen ± 80), which no section end
depends on (`asteroid_belt` is DURATION) — a characterization difference the plan should record, not hide.

### 3.2 The rail fallbacks once nothing rides a rail (R2)

| Option | For | Against |
|---|---|---|
| **A. Delete them in Ph15** (recommended, owner choice) after the last `.move()` is gone: the 6 rail weapons, 3 root rail clocks, `start_rail_cycle()`, 27 `rail_*` fields, `aim_mode` / `shoot_forward()` / `shoot_at_player()`, the rail-cadence terms of the pool-size pins. Keep `suspend_ai()` / `on_suspended()` (the fortress death and tests use them) | The epic retires the rail model; dead code with live tests costs gate time and confuses later phases; the round-lifetime sweep's speed sources shrink to real shooters | Wide but mechanical; every family's test file loses rows; pool sizes re-derive (the rail Gatling's 36 goes) |
| B. Leave them dormant, delete in Ph17 (the "cleanup" phase) | Smaller Ph15 | Ph17 then edits 16 brains it otherwise would not touch; fallbacks are untestable once no rail can attach (their rows would build a fixture rail) |
| C. Keep a minimal fixture rail for the fallbacks | — | Keeps the abstraction alive for tests only |

A guard either way: a **source sweep** that fails on any `.move(` / `EnemyPathMover` / `MovementResource` reference outside the docs (the
same shape as the Ph8 exit-key sweep), so a rail cannot come back silently.

### 3.3 The corridor layer for the whole roster (R9)

§34 asks for "corridor bounds, maximum vertical travel, maximum lateral travel, optional edge pressure". `AssaultCorridorConstraint` has one
hard band (450 px) for both axes and one edge pressure. It already runs (AUTO) on every small ship; Carrier and Fortress are NONE because their
Assault movement is bespoke and fully inside the arena; the Bonus Drone and allies have no mover.

- **Option A (recommended):** keep one constraint; expose its geometry to brains as a query (e.g. `outer_rect()` = `inner_rect()` grown by the
  hard band) so a brain can **plan** an off-view or off-arena leg that turns back before the hard band (Reynolds's predictive containment, F4),
  and add per-axis band exports only if a family needs them (none does today). Document Carrier / Fortress / Dreadnought / Bonus Drone as the
  explicit exceptions with their own bounded Assault motion.
- Option B: per-family constraint subclasses (sniper band, carrier band). Rejected: the identity / corridor split per mode is the Ph1 rule, and
  a per-family filter hides behaviour in the constraint that belongs in the brain.

### 3.4 Role formations and dynamic groups for every remaining family (R3, R4)

Today a formation or `.squad()` key builds one `SquadController` per key, but only Fighter, Swarm Drone and Gatling join it. Level 1 spawns
**sniper pairs in 8 waves** (and a 4-sniper wave at cloud_descent 32 s), **ram pairs / triples in 7 waves** (one with a support ship),
a **Heavy Gunship pair** and a **Razor pair** as independent ships.

#### 3.4.1 Where membership lives

| Option | For | Against |
|---|---|---|
| **A. `squad` on `BaseEnemy`** (recommended): every enemy can join a board; `WaveManager` / `EncounterDirector` set it unchanged (`"squad" in entity` is then always true) | One place; Open Space encounters get the same groups for free (§17 "project-wide"); `_reassign()` on a death already works | Every family's brain must tolerate a squad (a no-op policy for structures and bosses) |
| B. Per-family `squad` properties as today | Minimal | Ten more copies of the same three lines; nothing generic can read it |

#### 3.4.2 What a role means for each family (no attack tokens)

Ph14 deferred **attack tokens / turn-taking** (H1) to Ph16. So a role here is a *preference* each brain reads, never a permission to attack.
Pottinger's and F.E.A.R.'s lesson (F5): simple per-agent behaviours on a shared board read as tactics; contracting a formation on a loss
is `_reassign()` plus "close the gap" spacing, not a slot solver.

| Family | LEAD | FLANK_L / FLANK_R | REAR / SUPPORT | On a death *(judgement)* |
|---|---|---|---|---|
| Sniper | picks a firing point as today | prefers bearings on its side of the LEAD's (firing-point filter: a ≥ 45° separation from a mate's claimed point, the Ph4 "different position" measure) | — | survivor becomes LEAD; filter relaxes |
| Ram Corvette | charges as today | APPROACH side offset forced to its side (the Assault 240 px offset already has a side choice: the role fixes it) | — | flanks contract to LEAD / FLANK |
| Bomber | runs as today | lays on the far side of the player's predicted path from the LEAD's line | — | — |
| Missile Corvette | as today | holds its arc on its side (orbit direction from the role) | — | — |
| Heavy Gunship | as today | broadsides from its side | — | — |
| Razor | as today | orbit direction from the role (pairs attack from both sides) | — | — |
| Support Ship | — | — | SUPPORT: wards the LEAD first (its existing candidate score gains a LEAD bonus) | re-picks |
| Mine Layer, Hacker, Tender, Twin pair, Carrier, Fortress, Dreadnought, turrets | joins, no role policy (documented) | — | — | — |

Every row is a bounded bias of an existing choice, so each family's existing rows stay valid with `squad == null` (a differential row per
family: no squad = today's machine, the Ph13 / Ph14 pattern).

#### 3.4.3 Cross-family groups in Assault (§20 "sniper + fighters"): an Assault comms channel

| Option | For | Against |
|---|---|---|
| **A. A `SquadComms` per wave group**, owned and flushed by `WaveManager` (key: the wave index, or a `.group(&"id")` spanning waves), handed to each member's brain before `add_child()` (recommended) | Reuses Ph14 whole: the sniper already posts `TARGET_MARKED` at LOCK (`sniper_brain.gd:770`) and the fighter already claims a flank on it (`fighter_brain.gd:936–1021`); no level script (§42); "same machine" (R8) | Turns ten families' reactions on in Assault at once; every density / deadline / attack-in-budget gate is exposed — so **opt-in per wave** (`.group()`), with only the §20 wave(s) opted in this phase |
| B. A spawn-time hint (`.role(&"hold_low")`) | Trivial | A level script in disguise; contradicts §42 and R8 |
| C. A section-wide channel | Simple | Couples unrelated waves; same exposure as A without the opt-in |

What changes in Assault for the fighter's reaction is the lane: Open Space "flank on the claimed side" becomes "a flank lane in the **lower**
half of the corridor on the claimed side" (§20: "fighters occupy the lower-left/lower-right corridor"). Sensors: none needed for §20 (the mark is
a brain post); `PLAYER_BOOSTING` etc. stay Open Space-only *(judgement)*.

### 3.5 The §20 Assault encounter patterns (R5–R8)

#### 3.5.1 Sniper + Fighters

The Assault sniper today: ENTER → SETTLE → AIM 1.3 s → LOCK 0.5 s → FIRE → BREAK_CONTACT (≥ 1.0 s, ≤ `break_cap` 2.0 s, stopping before the
**corridor's** edge) → RELOCATE (260 px/s) → …, firing points at 680 ± 80 px inside `inner_rect().grow(−96)`, `engage_seconds` 9.0. Because
`inner_rect()` is the 1480 square and the view is 1280 × 720 inside it, a sniper can *already* be off-camera (380 px above the view at rest) and
**can fire from there** — the unfairness F2 warns about.

Recommended shape (changes the Ph4 rule; the plan must log it):
- **Fire only from inside the view**: firing points inside `EnemyWorld.view_rect()` shrunk by `fire_margin` (not `inner_rect()`), and LOCK
  refused if the hull left the view (F2). An entry grace (≈ 1.0 s visible before AIM starts, F2) *(judgement on the number; the article's)*.
- **Off-view leg**: BREAK_CONTACT in Assault heads for the nearer **upper corner outside the view** (into the band between the view and the
  corridor's hard band, planned predictively, §3.3) and RELOCATE re-enters from the upper-left or upper-right — the corner opposite the last
  firing bearing (the Ph4 bearing tiers already prefer ≥ 50° changes).
- **Only when the budget allows**: the leg + re-entry + grace + AIM + LOCK must fit in `budget.remaining()` (the ram's attack-gate pattern),
  else the sniper disengages as today. This keeps cloud_descent's deadline rows (snipers live there) green without raising `engage_seconds`.
- **Fighters**: the §3.4.3 channel on the §20 wave (deep_space 29.0 s already spawns "sniper pair from the top corners + a fighter" — the
  natural first consumer), the fighter's mark reaction taking a lower-half flank lane.

Rejected: a fixed "hide for N s above the screen" timer (a level script); letting the sniper fire from the off-view band (F2).

#### 3.5.2 Carrier (and the other capital ships' Assault frames)

Today CROSS 90 px/s for life, freed below the rect, ≈ 20.6 s worst life (hull 176 × 280, parts sweeping x 620–880), in planet_approach (DURATION),
never in `ENEMIES_CLEARED`.

| Option | For | Against |
|---|---|---|
| **A. ENTER → HOLD → LEAVE** (recommended): enter vertically, then hold the hull so it stays **partly inside the view** (e.g. its centre in the upper third of the *current* view, tracking the camera's vertical pan at a capped speed through `EnemyWorld.view_rect()`), sway laterally as today, under an `EngagementBudget`; then leave downward (or upward) through the world rect. | §20 literally ("remains partially inside the corridor rather than simply crossing"); the player can circle it laterally; the same view-tracking rule fixes the Ph12 deferral (Dreadnought stadium / fortress hold y 180 leaving the view when the camera pans down) | A longer, variable life: the Ph10 timeline helper, the lit-column conflict rows and the planet_approach → cloud_descent spill-over (an alive carrier at cloud_descent's start would hold an ENEMIES_CLEARED section) must be re-measured; the budget must end it before the section boundary |
| B. Slow crossing with a mid-view pause | Small change | Still "crossing the screen" with a pause |
| C. World-anchored hold (fixed world y) | No camera reading | Leaves the view whenever the camera pans (the exact Ph12 complaint): the view pans 760 px, more than a 720 px view |

**View tracking is not camera-edge despawn.** §38 scraps despawning and spawn coordinates keyed to the camera; reading "what the player can
see" through the provider is how the fire gates already work (`1-context.md`). Tracking speed is capped so a camera pan never drags the hull
faster than its `assault_max_speed` 110 px/s.

#### 3.5.3 Ram Corvette

Built (lead `clamped_lead_time(d, charge, 0.15, 0.6)`, 240 px side offset, diagonal charge). Missing: **pins**. Dual-mode rows where the player
moves horizontally (±x at e.g. 300 px/s) and diagonally: the frozen `charge_point` lies ahead of the player along its velocity by
`lead × |v|` (± tolerance), the charge heading is diagonal, and a stationary-player control has no lead. No production change unless a row
fails *(judgement)*.

### 3.6 Camera-edge despawn, Assault side (R10)

Remaining camera culls go with their owners: the path mover (deleted), `small_asteroid._check_off_screen()` and `ally_fighter`'s top cull →
**free once outside `projectile_world_rect()` after having been inside it, or after a never-seen grace** (F3's two margins; a spawn below the
view, as allies are, is "never seen" until it enters). `ArenaCamera.enemy_cull_rect()` and `EnemyWorld.cull_rect()` / `has_cull_rect()` have no
production caller → delete with their `test_enemy_world.gd` rows (or keep `has_cull_rect` false-forever: no). The 11 copies of the DISENGAGE free
(`EXIT_OVERSHOOT` + "outside the rect") become **one shared helper** (e.g. on `EngagementBudget` or `EnemyWorld`), bit-identical, proven by the
existing exit rows — §31's "retreat behaviour" coupling.

The epic's "replaced by the corridor constraint's off-screen bands" is read as: in Assault an enemy is never freed for leaving the *camera*;
it is either inside the corridor (constraint) or leaving through the fixed world rect on a budget (DISENGAGE). The free boundary stays
`projectile_world_rect()` (inner + 64), not the hard band (inner + 450): moving it would lengthen every measured exit by ≈ 386 px and break
every deadline row for no player-visible gain *(judgement)*.

### 3.7 World-aware lifetime for every remaining enemy projectile (R11)

The controller exists and is on every enemy projectile (§1.1). Deliverable: a **roster sweep** gate — every `PackedScene` under
`assault/scenes/projectiles/` and every enemy directory whose root is an `Area2D` projectile (`EnemyBullet`, `EnemyRocket`, `EnemyOrdnance`,
`EnemyMine`, `HijackPulse`, `DebrisFragment`, …) carries a `ProjectileLifetime` with `max_time > 0` (or `placed` mines: documented
exception), and every owner-ticked emitter (`EnemyBeam`, `EnergyRing`, pulse / EMP rings) is listed as clock-bounded. A synthetic scene without
one proves the sweep can fail. `max_distance_from_owner` / `_from_player` stay unbuilt (Ph13's recorded reason).

### 3.8 Magic-number coupling (R12)

| Literal | Proposal |
|---|---|
| `EXIT_OVERSHOOT` × 11 | one shared exit helper (§3.6) |
| Fortress `assault_hold_y` 180, Dreadnought legs y 160 / 400, Tender `assault_hold_depth` 140 from the view top | express as fractions of the current view (`view_rect()`), the §3.5.2 rule; fortress / dreadnought numbers re-measured by their density rows |
| Bonus drone 560 du/s, 4 s, `(±680, 60)` | `BonusDroneConfig` fields (it already has an unused `movement_speed`, ENEMIES.md "dead config field") |
| Laser columns' world y −380 | the corridor's top from the provider, not a literal |
| `RAIL_SPAWN_OFFSET` (fighter :96) | deleted with the rail fallbacks |
| Spawn rows at y −400 / −420 design units | authored data, kept (they *are* the spawn layout) |

### 3.9 Spawn placement and `WORLD_SCALE` (R13)

| Option | For | Against |
|---|---|---|
| **A. Keep camera-relative `.at()` semantics; resolve through the provider** (recommended): `WaveManager` asks `EnemyWorld.view_rect()` (centre = `cam.global_position + cam.offset`, identical today) instead of reading the camera; `WORLD_SCALE` stays only in the **spawn-layout conversion** (design units → px), its legitimate home under CLAUDE.md's convention; `world_anchored_x` moves from six entity `_ready()`s into the spawn step (a per-entry or per-scene flag) | Bit-identical positions (a differential row over every level-1 spawn proves it); entities stop knowing about the camera; tests stop copying the formula (they ask one helper) | Entities' own pan subtraction must keep working for non-wave spawns in tests (or those tests spawn through the helper) |
| B. World-anchor every spawn (`640 + 2·x`, `360 + 2·y`) | No camera term at all | Changes where every enemy arrives when the player has panned (up to ±200 / ±760 px), invalidating every frozen offset pin and replay — "level timing mostly intact" fails in spirit; spawns could land in view |
| C. Ph13's `SpawnPlacement.RelativeTo` for Assault | Semantic | Open Space's view floor does not apply (Ph13); `.at()` offsets are already a precise layout; a second placement language for no gain |

### 3.10 `BulletPool`'s grandparent container (R13)

| Option | For | Against |
|---|---|---|
| **A. Explicit container with a group lookup** (recommended): an export / `set_container()`; else the nearest ancestor in a group (e.g. `&"projectile_container"`), joined by `WaveManager.enemy_container`, Open Space's `EnemyContainer`, the race and ally containers; else today's grandparent with a one-time warning | Bit-identical today (the grandparent *is* that container everywhere — a differential row proves it per spawner kind); removes the hidden scene-shape contract (F6); frees Open Space from "ships must stay flat" | Every scene that hosts ships must declare its container (or rely on the fallback) |
| B. A global projectile container (`Hazards.container(tree)` precedent) | One lookup | **Changes the LevelDirector's clear poll**: in-flight rounds would no longer hold an `ENEMIES_CLEARED` section open (today they do, and `RailTrail` relies on it) — a behaviour change to decide, not a refactor |
| C. Keep the grandparent, gate it with a sweep | No change | Leaves E §7's item open |

### 3.11 Level 2 (Ph4 / Ph5 / Ph10 deferral)

Unreferenced, plain `Camera2D` (not an Assault arena at all), 8 rails, a `.move()` on a Heavy Gunship against the builder's own rule.

| Option | For | Against |
|---|---|---|
| **A. Delete `level_2.tscn` + `level_2_waves.gd`** (recommended, owner choice) | Not in the game flow; migrating it means new frozen baselines and replays for content nobody plays | Loses an authoring sample |
| B. Migrate: `ArenaCamera`, drop every `.move()`, new pins | Keeps it | A full level-1-style gate set for an unreachable level |

### 3.12 `BaseEnemy` to `global/` (Ph1 deferral)

Moving the roster directories (97 test files reference `assault/scenes/enemies/`, every invariant gate sweeps that directory) is pure churn.
Moving only `base_enemy.gd` (8 path references) to `global/entities/` matches "shared logic lives in `global/`" at low cost. **Owner choice**;
default: move `base_enemy.gd` only, or defer to Ph17's cleanup if gate time is short.

### 3.13 Deferred Assault placements (Ph6–Ph9, Ph12)

"Placed wells / anomalies / minefields / jammers / EMP zones / structures in Assault layouts" and "placing the Dreadnought" are **content**.
The epic keeps level timing "mostly intact", and every placement moves the density gates. Recommended: deliver the **capability** — every
placeable family spawns through `WaveBuilder` with the world-anchored spawn rule (§3.9) and has an Assault spawn row in its own test — and place
**nothing new** in level 1 unless the owner asks (owner choice). The Dreadnought stays unplaced (owner choice; its persistent racks would be a
third allowlisted `ENEMIES_CLEARED` exception).

### 3.14 Laser columns still killing AI (Ph8 t17 note)

Swarm drones (low `hazard_avoidance`) and the missile corvette still die in lit columns (deep_space 22–23 kills, planet_approach 5). Optional: a
measured row and one lever (Assault `laser_wall` avoidance weight for the swarm), only if gate room allows; otherwise record as accepted.

## 4. Starting numbers (all *(judgement)* unless sourced)

| Value | Start | Where from |
|---|---|---|
| Sniper re-entry grace before AIM | 1.0 s visible | F2 ("wait a second before firing") |
| Sniper off-view depth | ≥ hull radius + 32 px past the view edge, ≤ the corridor hard band (450 px past the 1480 square) | §34 / Ph1 band |
| Sniper off-view time | 1.0–2.0 s (`break_cap` 2.0 s is the existing bound) | existing config |
| Fighter "lower corridor" lane | lower 40 % of the view on the claimed side | judgement |
| Carrier hold | hull centre at 25–35 % of the view height from its top, lateral sway as today (≤ 30 px/s, ±30 px leash re-centred on the view), budget sized so it leaves before planet_approach ends with the measured exit | judgement; re-measured by the Ph10 timeline rows |
| Carrier view-tracking speed cap | `assault_max_speed` 110 px/s | existing config |
| Ram prediction pin | player at 300 px/s horizontal and 212/212 diagonal; lead 0.15–0.6 s | existing config |
| Never-seen grace for allies / asteroids | until first inside the world rect, else a 4 s backstop (the bonus drone's legacy duration) | F3 / legacy |
| Bonus drone speed / life | 1120 px/s (560 du/s × 2), 4 s | legacy, bit-identical |
| Squad roles | LEAD + FLANK_L / FLANK_R + REAR (existing enum); SUPPORT reuses REAR or is appended | Ph2 enum (append-only) |

## 5. Testing strategy and gate time

### 5.1 Rows the scope requires

- **Before deleting rails** (F7, Ph3 rule): a differential row per consumer — asteroid belt (40 spawns: rail vs drift, positions per tick),
  allies (9), bonus drone (4) — then the drift numbers are pinned; the rails' own rows are deleted with the mover.
- **No rail can return**: a source sweep over levels / builders / scenes for `.move(` / `EnemyPathMover` / `MovementResource`.
- **Spawn placement**: a differential row over every level-1 spawn (old camera formula vs the provider-resolved helper, with the camera panned
  to several offsets), then the 9 copied formulas in tests point at the helper.
- **Pool container**: a differential row per spawner kind (wave enemy, turret-mount host, ally, racer, Open Space encounter member): the resolved
  container equals the old grandparent; the clear poll still counts in-flight rounds.
- **Lifetime sweep** (§3.7) with a synthetic failing scene.
- **§20**: sniper rows (Assault: fires only inside the view; leaves the view between shots when the budget allows and re-enters from an upper
  corner on the other side; a short-budget control disengages instead), fighter rows (a mark in the same wave group → lower-half flank lane;
  a different group / no group → today's lane, the differential control), carrier rows (stays partly in view as the camera pans; lateral
  sway; leaves on its budget; never alive at cloud_descent's start — the spill-over row), ram prediction rows (horizontal, diagonal, stationary
  control). Every behaviour row in both harnesses where the behaviour exists in both.
- **Roles**: per family, "no squad = today's machine" (differential), the role's bias (sniper pair bearings ≥ 45° apart, ram pair on opposite
  sides, …), and `_reassign()` on a death (the survivor takes LEAD).
- **Level gates**: every frozen pin, density and deadline gate stays green unedited; any change in a measured exit is re-measured through the
  memoised probes, never hand-typed.

### 5.2 Gate room

GUT closed Phase 14 at **233.82 s** (ceiling 240 s, escalation line 237 s two-run mean). The phase must open with a gate-room task
(Ph10 t1 / Ph12 t1 precedent: rules 1–4, no assertion touched) targeting ≥ 10 s back *(judgement)*. Deleting the rail rows returns some time
(`test_enemy_path_mover.gd`, the rail-fallback rows in every family file, the rail-lifetime models in the level-1 spawn files); the §20 rows,
the carrier re-measure and the differential rows cost it. Each task gets an allotment (Ph14 shape) and records its before / after pair in
`tests/README.md` → *Gate time*.

## 6. Risks

1. **Density and deadline gates move** when lives lengthen (carrier hold, sniper off-view leg, role waits). Mitigation: budget-gated behaviour
   (the leg only when it fits), measured exits through the memoised probes, the carrier's spill-over row.
2. **Assault comms exposure**: a channel turns ten families' reactions on at once. Mitigation: opt-in per wave group; only §20's wave(s) this
   phase.
3. **Asteroid bit-identity** fails if a drifting asteroid is pushed by `move_and_slide` where a rail was not. Mitigation: the differential row
   decides; if it fails, drift by direct position write (an asteroid is not a mover-driven enemy; the single-writer gate does not sweep it).
4. **Bonus Drone EMP**: brain-driven flips `answers_emp()`; Ph11 owner choice 7 must be kept by an override and a row.
5. **Container change** could silently stop in-flight rounds holding a section (option B) — the recommended option A is bit-identical.
6. **Two recorded decisions change** (Ph4 sniper corridor-only firing points / break; Ph10 carrier CROSS "no budget, no DISENGAGE"). They must
   be logged in `DECISIONS.md` with the reason (§20), not changed silently.
7. **Gate time** (§5.2).
8. **Nothing in this phase will be play-tested** unless the owner does it: whether a sniper returning from the upper corner reads, whether a
   held carrier feels like a moving arena, and whether the fighters' low lanes are visible are judgement calls headless tests cannot settle.

## 7. Questions the plan must close (owner choices marked ◆)

1. ◆ **`EnemyPathMover`: retire (default) or keep as a documented exception** for asteroids / allies? (§3.1)
2. ◆ **Rail fallbacks: delete in Ph15 (default) or leave for Ph17?** (§3.2)
3. ◆ **Level 2: delete (default) or migrate?** (§3.11)
4. ◆ **Carrier in Assault: ENTER → HOLD (partly in view, tracking the camera's pan) → LEAVE on a budget (default)**, or a paused crossing? Does the
   same view-tracking rule fix the Dreadnought stadium / fortress hold (default yes)? (§3.5.2)
5. ◆ **Sniper: change the Ph4 rule** — fire only from inside the view, deliberate off-view leg when the budget allows (default yes)? (§3.5.1)
6. ◆ **Assault comms**: a per-wave-group channel, opt-in, only the §20 wave(s) this phase (default)? (§3.4.3)
7. **Roles for the remaining families**: `squad` on `BaseEnemy` (default) and the per-family role table (§3.4.2); no attack tokens (Ph16).
8. **Spawn placement**: camera-relative `.at()` resolved through the provider, `world_anchored_x` moved into the spawn step (default). (§3.9)
9. **Pool container**: explicit + group lookup + grandparent fallback (default). (§3.10)
10. ◆ **Assault placements** (hazards, minefields, structures, jammers): capability only, no new level-1 content (default)? **Dreadnought**: not
    placed (default)? (§3.13)
11. ◆ **`BaseEnemy` to `global/`**: move the one file (default) or defer to Ph17? (§3.12)
12. **Laser columns vs AI**: measured row + one lever if gate room allows, else recorded as accepted (default). (§3.14)
13. **Gate room**: a t1 recovering ≥ 10 s before any other task (default). (§5.2)

## 8. Sources

Web (read by the research subagent; see §2 for what each contributed):
- https://shmups.system11.org/viewtopic.php?p=1229287 (read through `scripts/fetch-page.sh` after a 403)
- https://www.gamedeveloper.com/design/designing-smart-meaningful-shmups
- https://www.gamedeveloper.com/design/the-anatomy-of-a-shmup
- https://wiki.gdevelop.io/gdevelop5/behaviors/destroyoutside/
- https://www.red3d.com/cwr/steer/gdc99/
- https://www.gamedeveloper.com/programming/implementing-coordinated-movement
- https://www.slideshare.net/lp4390a/fear-47151147 (slides 14–17, a secondhand copy of Orkin's GDC 2006 talk)
- https://www.gamespot.com/articles/fear-designer-diary-2-a-study-of-smart-ai-part-ii/1100-6134022/ (through the reader proxy)
- https://gameprogrammingpatterns.com/object-pool.html
- https://uhiyama-lab.com/en/notes/godot/godot-object-pooling-basics/
- https://blog.thecodewhisperer.com/permalink/surviving-legacy-code-with-golden-master-and-sampling
- https://martinfowler.com/bliki/StranglerFigApplication.html

Unreachable / not used: Orkin's GDC 2006 F.E.A.R. PDF (binary, 0 bytes through the script); SCRAM role-assignment slides (over the size
limit); Hungarian-vs-greedy slot-assignment papers (snippets only); no shipped-shmup postmortem with despawn margins in pixels was found.

Project: `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` (Ph1–Ph14), `docs/ideas/cmufkkgmx0001o02y6bnf52bq/ENEMIES_OPEN_SPACE_REWORK_IDEAS.md`
§3.1, §12, §17, §20, §31, §34, §35, §38, §41; `docs/ideas/cmufkkgmx0001o02y6bnf52bq/ENEMIES.md` Part 1 §7; the per-entity `ENEMY.md` files of the
sniper, ram corvette and carrier; `tests/README.md` → *Gate time*; the code cited in `1-context.md`.

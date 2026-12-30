# r2b answers (Q13-Q24)

Start-up reading before any question (index pages, not counted against a question): CLAUDE.md, docs/game-reference.md, docs/README.md.

---

## Q13 - skill challenge popup
- **Planned:** `docs/game/systems/skill_challenges.md`, heading "What it pays" (or the result label). Reason: the game reference row "Skill challenges" points there.
- **Opened (in order):** 1. `docs/game/systems/skill_challenges.md`
- **Found at:** `skill_challenges.md` > Design > Rules of play > "What it pays". The same label table is in `scoring.md#what-the-screen-tells-you`, which I did not open.
- **Answer:** A clean window (no hull damage until it ends) shows a **cyan "PERFECT!"** floating label. A window you got through but were hit in shows an **orange "SURVIVED"**. The labels read `PERFECT! +N` and `SURVIVED +N`, per the scoring page. Clean pays the full bonus and grows the combo by 3 steps (+0.3). Hit pays the smaller bonus and leaves the combo alone. Edelia's Orbit values: ASTEROID CORRIDOR 500 / 150, BULLET WEAVE 700 / 200.
- **Verdict:** found

## Q14 - default `difficulty_mask`
- **Planned:** `docs/game/systems/difficulty.md`, heading about layouts and masks. The second guess was `waves_and_layouts.md`.
- **Opened (in order):** 1. `difficulty.md` (no mask there, only a pointer in "Implementation") 2. `waves_and_layouts.md` (only says "an event can exist at some difficulties only") 3. `docs/architecture/modules/assault_levels.md`, read in parts (top for the contents list, then the "Difficulty variants" section).
- **Found at:** `assault_levels.md` > "Difficulty variants", first bullet.
- **Answer:** `difficulty_mask` is `@export_flags("Easy", "Normal", "Hard", "Very Hard")` with a **default of 15, which is all four bits set**. A bit is `1 << EnemyDifficulty.Level`, so by flag order Easy=1, Normal=2, Hard=4, Very Hard=8. The doc gives the formula and the flag order but does not list 1/2/4/8 itself. A set bit means the node exists at that difficulty. `LayoutCompiler` leaves out a spawn, cue or event whose mask lacks the mission's level (`in_mask()`). It lives on `LayoutSpawn`, `RouteCueMarker` and `LayoutEvent`. Sections, waves and stops are never masked. A new difficulty-only spawn goes last in its wave so no seed moves.
- **Verdict:** found (needed all three pages)

## Q15 - Easy hub budget and the Carrier encounter
- **Planned:** `docs/game/systems/encounters.md`, "The threat budget" and its Stats > "By difficulty". The second guess was `difficulty.md`.
- **Opened (in order):** 1. `encounters.md`
- **Found at:** `encounters.md` > Stats > "By difficulty" (budget) and "Table of random groups" (the "On Easy" column).
- **Answer:** **Easy threat budget = 20.** For comparison, Normal is 30, Hard 38 and Very Hard 45 (factor 0.67 on Normal). Among the random groups that bring a Carrier, the table marks `convoy`, `carrier_escort` and `carrier_missiles` "no" on Easy. `strike_group` is "no" too, so its reinforcement Carrier never comes either. The one that can still happen is **`carrier_sniper` (Carrier plus a Sniper behind you, weight 0.5, threat 20, "ahead 1600", On Easy: yes)**. Its threat equals the whole Easy budget, so it only fits when nothing else is fighting you. That last point is my inference from "stays within the budget".
- **Verdict:** found

## Q16 - breaking a race wall
- **Planned:** `assault/scenes/race/track/RACE_HAZARDS.md`, heading "RaceWall - breakable partial wall". The game reference row "Race wall" links to it. The second guess was `game/systems/race.md`.
- **Opened (in order):** 1. `RACE_HAZARDS.md`
- **Found at:** `RACE_HAZARDS.md` > "RaceWall - breakable partial wall".
- **Answer:** **No, not with the normal gun.** The wall's HurtBox accepts only `ROCKET` damage type (1). Player missiles (warhead or homing) break it. Bullets (`damage_type 0`) do not. **HP is 60** (`health_amount` 60, "rocket damage to break, about 1-2 warheads"). At 0 HP it explodes, leaves group `race_hazards` and frees after 0.7 s. Until then touching it is an instant, shield-bypassing kill. It is 256 x 65 px, narrower than the lane, so there is always a gap.
- **Verdict:** found

## Q17 - BulletPool under an AttackController in a bare harness
- **Planned:** `docs/BULLET_POOL.md`, heading "The container". CLAUDE.md and the doc index list it as "How are bullets pooled?".
- **Opened (in order):** 1. `docs/BULLET_POOL.md`
- **Found at:** `BULLET_POOL.md` > "The container" (the paragraph after the numbered list).
- **Answer:** `resolved_container()` tries the `container` export, then the nearest ancestor in group `projectile_container`, then the **grandparent** (pool -> ship -> container). With a group ancestor the container is found at any depth, so the problem shows only when no such group exists, as in a bare test harness. A pool under an `AttackController` then has the **ship itself as its grandparent**. Live rounds are reparented under the ship, not under a level or enemy container. The doc explains that rounds normally travel in a container "so they do not move with" the ship, so this breaks that. The rule is "a pool is a direct child of the ship's root, never of an AttackController". The gate is `tests/integration/test_bullet_pool_container.gd`. The doc says only "the grandparent ... would be the ship itself". The effect on the rounds is my reading of the doc's reason for having a container.
- **Verdict:** found

## Q18 - Missile Corvette pool sizes and formula
- **Planned:** `assault/scenes/enemies/missile_corvette/ENEMY.md`, "Pools". If the formula was not there, the rocket page.
- **Opened (in order):** 1. `missile_corvette/ENEMY.md` 2. `assault/scenes/projectiles/enemy_rockets/ROCKETS.md`
- **Found at:** `ENEMY.md` > Behaviour > "Pools" (sizes), and again under "Difficulty". The formula is in `ROCKETS.md` > Implementation > Owner scripts > `enemy_rocket_scenes.gd`.
- **Answer:** **DumbPool 3, PursuitPool 6, ClusterPool 3, WarheadPool 4** at Easy and Normal. At Hard and Very Hard all four grow to 6 / 6 / 6 / 6, because the salvo period shrinks. The formula is `EnemyRocketScenes.pool_size_for(kind, cfg)` = **`count x ceil(max_time / cfg.salvo_period_min)`**. `count` is `salvo_count` 3, or `warhead_salvo_count` 2 for the Warhead. Check at Normal: Dumb 3 x ceil(4/4) = 3, Pursuit 3 x ceil(6/4) = 6, Cluster 3 x ceil(4/4) = 3, Warhead 2 x ceil(7/4) = 4. The pools are direct children of the enemy root with `persist_after_owner_death`. ENEMY.md names the function but not the expression, which needed the second page.
- **Verdict:** found

## Q19 - Sniper rail round
- **Planned:** `assault/scenes/enemies/sniper/ENEMY.md`, Stats or "Rail round".
- **Opened (in order):** 1. `sniper/ENEMY.md`
- **Found at:** `ENEMY.md` > Stats (damage row) and Behaviour & Movement > "Rail round". Also in the design checklist, row 4.
- **Answer:** **28 damage** (`rail_damage`) at **2200 px/s** (`rail_speed`). The round is `rail_round.tscn` with a 4 s / 2400 px lifetime. It is fired along a line frozen for the 0.5 s lock. The Sniper's contact damage is 20, and its pool (`RailPool`) holds 2.
- **Verdict:** found

## Q20 - what a launcher must answer so its own rockets spare it
- **Planned:** `ROCKETS.md`, "The contract with a launcher". Reason: the game reference row "Enemy rockets" points there.
- **Opened (in order):** 1. `ROCKETS.md`
- **Found at:** `ROCKETS.md` > Implementation > "The contract with a launcher". The two enemies are named in Design > Rules of play > "Arming".
- **Answer:** The launcher answers **`rockets_pass_through()` with true**. It also answers `launch_velocity()` and `rocket_clear_radius()` as the normal contract. A launcher that answers true is exempted through `HitBox.exempt_host`: neither it nor anything under it is hurt by, or sets off, its own rockets. The two enemies are the **Heavy Gunship and the Carrier**, "spared by their own rockets for good". Other launchers rely on the arming clearance instead.
- **Verdict:** found

## Q21 - Cluster rocket split
- **Planned:** `ROCKETS.md`, "Warhead and Cluster in detail" and Stats. Reason: the kind table lists Cluster there.
- **Opened (in order):** 1. `ROCKETS.md`
- **Found at:** `ROCKETS.md` > Stats > "Settings of one kind only" (numbers) and Implementation > "Pools" (ownership).
- **Answer:** It splits within `split_distance` 260 px of you or at `split_time` 2.0 s, into **`cluster_count` 4 submunitions on a `cluster_fan_deg` 36 degree fan** about the predicted point of the player. The Cluster itself has no blast. Submunitions are launched with no launcher, so nothing is spared. **Nobody pools them.** They are unpooled and own themselves, one per fan slot, instanced into the Cluster's own container. Each frees itself. (`BULLET_POOL.md` says the same: "connects each `expired -> queue_free`", which I did not open.) A submunition flies at 520 px/s, with impact 8, blast 22 / 8 and a 1.2 s / 600 px life.
- **Verdict:** found

## Q22 - adding a TurretGroup or laser fence to the hub
- **Planned:** `assault/scenes/structures/turret_group/STRUCTURE.md`, hub preset section. If it lacked the test step, `open_space.md`, the hub's "adding something" recipe.
- **Opened (in order):** 1. `turret_group/STRUCTURE.md` (it only describes the existing `hub_defense_site`) 2. `docs/architecture/modules/open_space.md`, read in parts (top for the contents list, then lines 330-420).
- **Found at:** `open_space.md` > 3.3 "Enemies in the hub" > "Adding something to the hub" (table row `TurretGroup`, `LaserFence`).
- **Answer:** It goes **as a child of `EnemyContainer`** in the hub scene. `tests/integration/test_sector_hub_patrol.gd` is the clearance gate. It reads the real `sector_hub.tscn`, so you need not list the new object. **Sweeps A and B find it automatically.** What you must do is **move the row that counts one `TurretGroup`**, because the count changes. Trap: the test measures its **fire reach**, not its position. The margins and sweeps are in `tests/README.md#the-hub-clearance-check` (not opened). The doc does not name the row.
- **Verdict:** found (the exact row is not named)

## Q23 - wave of five, kill four, the fifth escapes
- **Planned:** `docs/game/systems/scoring.md`, "Wave clear bonuses". Reason: `waves_and_layouts.md` said clearing a wave is "scoring's" rule.
- **Opened (in order):** 1. `scoring.md`
- **Found at:** `scoring.md` > Rules of play > "Wave clear bonuses", plus "The combo multiplier" item 3 and the Settings table.
- **Answer:** **No wave clear bonus.** "One ship of the wave escaping cancels the bonus. The kills still count." The four kills pay base points x the current combo. Also the escape **cuts the combo**: the multiplier is multiplied by 0.75 (`escape_combo_multiplier`, "multiplier kept after an escape x0.75"), and a handful of escapes can wipe a streak. For the same reason the wave is spoiled in the wave tally. Bonus Drones and fixed installations are exempt from this.
- **Verdict:** found

## Q24 - why a destroyed big asteroid announces shards deferred
- **Planned:** `assault/scenes/hazards/big_asteroid/HAZARD.md`, "Shards". The Scoring section of `assault.md` was my second guess.
- **Opened (in order):** 1. `big_asteroid/HAZARD.md` 2. `docs/architecture/modules/assault.md`, read in parts (top; "Scoring" at lines 303-390) 3. `small_asteroid/HAZARD.md`
- **Found at:** only the "what", in `big_asteroid/HAZARD.md` > Implementation > How it works > "Shards". Nothing says why, and nothing gives a symptom.
- **What the docs say:** "Shards are added to the rock's parent with `call_deferred("add_child")` and announced on `EventBus.enemy_spawned_orphan`, so `ScoreTracker` awards points for them." The `assault.md` Scoring section says `enemy_spawned_orphan` goes to `_on_orphan_spawned()` with wave index -1. No reason and no old symptom appear in any of the three pages.
- **Best guess (labelled as a guess):** the rock dies inside a physics callback, where adding physics bodies is forbidden ("can't change this state while flushing queries"), so `add_child` is deferred. The announcement is meant to run after the shard is in the tree, so `ScoreTracker` can connect `died` and `tree_exited` to a fully set-up node. The old symptom was probably an engine error, or shards that did not score. I cannot confirm either from the docs.
- **Verdict:** NOT FOUND

---

## Navigation problems hit
1. **Q14 (`difficulty_mask`):** nothing on the obvious pages. `difficulty.md` says "A layout can include or leave out a spawn or a cue per level" and defers to `assault_levels.md#difficulty-variants` only in its Implementation section, under "layout masks and seeds". `waves_and_layouts.md` says "An event can exist at some difficulties only: difficulty" and links back to `difficulty.md`, a circular hop. Neither says what the mask is, its default or its bits. The game reference has no row for it. `assault_levels.md` is 50-60 KB with a contents list but no line numbers, so I had to read in chunks.
2. **Q22 (hub recipe):** the game reference has no entry for "adding something to the hub". `STRUCTURE.md` says the hub site is swept in `test_sector_hub_patrol.gd` but gives no recipe. The recipe is in `open_space.md` (80 KB), and I only found the route through the `encounters.md` Implementation section, which links to `open_space.md#adding-something-to-the-hub`. The recipe also does not name which row of the test counts `TurretGroup`s.
3. **Q18:** `missile_corvette/ENEMY.md` says the pools are "sized by `EnemyRocketScenes.pool_size_for(kind, config)`" but does not give the expression. It is in `ROCKETS.md` (and `BULLET_POOL.md` "Sizing" has the general rule). Fine with two pages, but the sizes and the formula are on different pages.
4. **Q24:** no document explains why the shards are added and announced deferred, or what failed before. Both asteroid `HAZARD.md` files and the `assault.md` Scoring section state the mechanism only. The reason may be in a discrepancy row, the tests README or an epic record, which the rules kept me out of.
5. **Q17:** the answer was easy to find in `BULLET_POOL.md`, but the consequence ("the ship itself") is stated only in a clause, with no description of what then goes wrong in play.
6. **Minor:** several `ENEMY.md` pages open with a "Build state" block that points at `docs/plans/...` and `docs/epics-done/...`, which the rules ban. The block is noise for a reader and made me double-check I wasn't being sent there.
7. **No dead links** were met in the pages I opened. The game reference rows for Sniper, Missile Corvette, Enemy rockets, Race wall, Big Asteroid and the two Skill challenges / Difficulty / Encounters systems pages all led where expected.

# r1b answers (Q23-Q44)

Orientation pages read first (not counted per question): CLAUDE.md, docs/game-reference.md, docs/README.md.

## Q23
- Planned: docs/game/systems/waves_and_layouts.md, heading "How a stretch ends" (game reference row: "the three ways a stretch ends").
- Opened: waves_and_layouts.md (1 page). Also confirmed on assault_levels.md (opened for Q24).
- Found at: waves_and_layouts.md > "How a stretch ends" (bullet "A ship still due to arrive counts too"); assault_levels.md > "The level director" > "How the wait polls".
- Answer: No. A ship held back by a delay keeps an ENEMIES_CLEARED ("when all is gone") stretch open until it has appeared and gone. The director's wait loops while the container has children OR `WaveManager.pending_count() > 0`. Then a 0.2 s settle before the next stretch. The wait is bounded by `LevelSection.enemies_cleared_timeout` (default 10 s; 240 s in Level 1's Space Fortress stretch), counted from when the last wave started.
- Verdict: found

## Q24
- Planned: waves_and_layouts.md "Rules for the author of a level" (lint rule), then assault_levels.md "Layout lint"/"The level director"; third choice Bomber ENEMY.md.
- Opened: waves_and_layouts.md, assault_levels.md (2 pages).
- Found at: assault_levels.md > "The level director" (bold paragraph "A ship that leaves ordnance behind is never placed in an ENEMIES_CLEARED section"); also waves_and_layouts.md > "Rules for the author of a level".
- Answer: A Bomber's mines and a Missile Corvette's rockets persist in the enemy container and would hold the section open until the timeout, then get force-freed, each counting as an escape (combo x0.75 penalty per leftover that counts as an escape, wave bonus spoiled). Caught by layout lint rule L8 `clears_in_time` (gate: `tests/integration/test_layout_lint.gd`, fails on ERROR). Lint sums each cue's `ordnance_tail`.
- Verdict: found

## Q25
- Planned: docs/game/systems/enemy_routes.md, heading "The path" / "Stats".
- Opened: enemy_routes.md (1 page).
- Found at: enemy_routes.md > Stats (default path speed row; last line "Paths and layouts are drawn in view pixels (1280 x 720) and are never scaled"). Confirmed in assault_routes.md > "Route data" (read for Q26).
- Answer: View pixels (the 1280 x 720 frame, (0,0) = top-left, +y down, no WORLD_SCALE). Default route speed 240 px/s (`EnemyRoute.speed`). (Formation slot offsets, by contrast, are design units 640 x 360 and are scaled.)
- Verdict: found

## Q26
- Planned: enemy_routes.md (cues/stops), then assault_routes.md "Cues and route actions".
- Opened: enemy_routes.md, assault_routes.md (the rule is not stated there; only "every Bomber drop needs a bay cue 0.3-0.6 s before it"), then assault_levels.md (already read for Q24) = 3 pages.
- Found at: assault_levels.md > "How to draw a level" step 4 and Traps ("A moving action hangs on a stop with no hold, never on a time cue, so placing the template at another point (which changes only the first leg) keeps it at the same spot").
- Answer: On a stop with no hold (hold-0 `RouteStopMarker`), not on a time cue. A time cue is measured from the route start, so moving the template (which changes only the first leg) would shift the spot. A Bomber drop also needs its `bay` cue first (0.3-0.6 s before).
- Verdict: found (but not on the pages I planned: enemy_routes.md does not state it, assault_routes.md only half)

## Q27
- Planned: docs/game/systems/skill_challenges.md, "Stats" (two challenges of Edelia's Orbit).
- Opened: skill_challenges.md (1 page).
- Found at: skill_challenges.md > Stats > "The two challenges of Edelia's Orbit".
- Answer: ASTEROID CORRIDOR (10 s into deep space, 4 s window): 500 clean / 150 if hit. BULLET WEAVE (70 s into planet approach, 5 s window): 700 clean / 200 if hit. Names never shown to the player.
- Verdict: found

## Q28
- Planned: same page, "What it pays" / "Settings of a challenge".
- Opened: skill_challenges.md (same page, re-read counts as 1).
- Found at: skill_challenges.md > "What it pays" and Stats > "Settings of a challenge".
- Answer: A clean (no hull damage) window raises the combo by three steps, +0.3 total (`combo_step` x 3, fixed in `score_tracker.gd`), and refills its timer bar. A hit window does not touch the combo. The bonus points themselves are never multiplied by the combo.
- Verdict: found

## Q29
- Planned: docs/game/systems/difficulty.md, "What it changes" / "What it never changes".
- Opened: difficulty.md (1 page).
- Found at: difficulty.md > "What it changes" and "What it never changes", opening paragraph.
- Answer: No. Health, damage, speed, size, shields/armour, points and star thresholds never change. Difficulty changes behaviour: warning length (telegraph x1.3 Easy / x0.85 Hard / x0.8 Very Hard, floor 0.25 s), pauses between attacks (cooldown), decision/notice times, aim (lead, accuracy, spread), squad waits, rocket turn rate (capped 1.76 rad/s), some tactics by level, what a mission layout spawns, and the hub's random-encounter budget/timing. Ships on a route always play as Normal.
- Verdict: found

## Q30
- Planned: difficulty.md (Implementation points to assault_levels.md "Difficulty variants"), then assault_levels.md.
- Opened: difficulty.md, assault_levels.md (already read) = 2 pages.
- Found at: assault_levels.md > "Difficulty variants" bullet "Seeds stay put"; also "How to draw a level" step 6.
- Answer: `compile()` writes each spawn's `seed_index` = its position in the wave as if nothing were masked. Inserting a masked (difficulty-only) spawn in the middle takes a place in that count, so it moves the Normal seeds of the spawns after it. A new difficulty-only spawn goes LAST in its wave. (Dropping a spawn at one difficulty moves no other seed.)
- Verdict: found

## Q31
- Planned: docs/game/systems/encounters.md, "Removal and respawn" and Stats.
- Opened: encounters.md (1 page).
- Found at: encounters.md > "Removal and respawn"; Stats > "Limits and times".
- Answer: After 150 s (`EncounterCatalog.AMBIENT_RESPAWN_SECONDS`), at the same post with the same ships, but only while you are farther from the post than its reach (largest idle range + sight range) plus 1200 (`view_floor`), and only if the owned-members cap (48) has room. The three heavy patrols (Carrier, Space Fortress, Dreadnought) never come back until the hub is reloaded. Nothing is saved across hub loads.
- Verdict: found

## Q32
- Planned: encounters.md, Stats > Patrols (leash formula) and "Limits and times".
- Opened: encounters.md (same page).
- Found at: encounters.md > Stats > Patrols (note under the table) and "Limits and times".
- Answer: A patrol's leash = largest let-go (`lose`) range of its ships (not counting own-rules ones) + 800, but at least 1800 and at most 3000; measured from the post. (Random groups: larger of usual leash, farthest spawn + 800, anchor-to-player + largest let-go + 300, max 4500.) A plain member: chase grace 2 s after passing the let-go range (`TRACK_GRACE`), search 5 s at the last known place (`SEARCH_SECONDS`); no chase/search within 1000 of hub centre; re-engage notice factor 0.5.
- Verdict: found

## Q33
- Planned: encounters.md "Removal and respawn", then open_space.md hub/encounters section, then global_enemy_ai.md (idle tier).
- Opened: encounters.md, open_space.md (read in 4 parts), global_enemy_ai.md (3 pages). Did not find the "idle tier" heading text in the parts I read.
- Found at: encounters.md > "Removal and respawn" ("Nothing is removed because it left the screen, or because it is far from you"); open_space.md > "Cleanup and respawn" ("EncounterDirector._tick_cleanup() is the only non-death removal path ... Never remove an enemy by camera, screen or distance.") and the "Not built" bullet under "The encounter director" (dormancy for far groups not built; only the idle cost tier). Test: `test_open_space_no_camera_despawn.gd`.
- Answer: The rule is firm: an enemy leaves the hub only by dying, the Salvage Drone's warp-out, or `_tick_cleanup()` of a random group the player has left (30 s dwell). Patrols are tracked by the director (leash, respawn after 150 s only when you are far, budget, owned cap 48), and mines/wrecks/rounds stay, so a camera/screen/distance despawn would bypass that bookkeeping. The pages give the rule, not an explicit performance rationale. For performance the repo uses the idle cost tier (idle ticks are a squared-distance check only; `idle_tier`), not removal.
- Verdict: partly (rule found, explicit "why" is thin)

## Q43
- Planned: open_space.md "Adding something to the hub" and "Draw order" (hub patrols).
- Opened: open_space.md (read already during Q33; counted as 1 page).
- Found at: open_space.md > 3.3 "Patrols" > "Draw order", and "Adding something to the hub" table, row "Ambient patrol".
- Answer: Append the new entry in `EncounterCatalog.hub_ambient()` with the NEXT `order` (after the Dreadnought, the last ambient draw: 22 draws, 23 ships), so no earlier seed moves. Ring and bearing as exports on `sector_hub.gd`; set `patrol_anchor` and `rng_seed` before `add_child()`. Test needs: an entry in `_patrol_groups()` in `test_sector_hub_patrol.gd` (anchor, worst idle offset, `perceive_radius`; a leash counts), its own clearance rows, and the composition, seed and count rows moved. Do not change `squad_size` (it shifts every draw after the Swarm's).
- Verdict: found

## Q44
- Planned: open_space.md "Adding something to the hub" table (and "Traps" under "Placed sites").
- Opened: open_space.md (same page).
- Found at: open_space.md > "Placed sites" > Traps, and "Adding something to the hub" (table and paragraph after it).
- Answer: A `JammingStructure` goes under `EnemyContainer`, never under `TacticalSpace` (sweep C finds it; the test reads a BaseEnemy under TacticalSpace as radius 0). A hazard / wreck / minefield / EMP zone goes under `TacticalSpace` (or `HeavyGround` for the Heavy Gunship's ground); an unknown kind counts as radius 0, so add a branch to `_element_radius()` in the test. Clearances: an element keeps clear of every patrol's idle ring + `perceive_radius` + 100 px, and of the spawn, triggers and pickups by its radius + 300 px (one exception, in HeavyGround for the Heavy Gunship).
- Verdict: found

## Q34
- Planned: docs/game/systems/race.md, heading "The brake".
- Opened: race.md (1 page).
- Found at: race.md > "The brake"; Stats row "Brake".
- Answer: Hold Shift (`race_brake`). Your forward speed drops to 0.3 of the current speed (`brake_throttle` 0.3, i.e. to 30 %) while held. It does not touch the top speed (so pads' gains are not lost), does not weaken a pad's leap, and you fall behind in the standings while braking. Use: wait in front of a horizontal laser and cross in the dark gap.
- Verdict: found

## Q35
- Planned: race.md "Lasers" + Stats, then RACE_HAZARDS.md "RaceLaser" for the beam.
- Opened: race.md, assault/scenes/race/track/RACE_HAZARDS.md (2 pages).
- Found at: race.md > Stats ("Laser stages" row); RACE_HAZARDS.md > "RaceLaser" > Key exports and the Orientation bullet.
- Answer: Defaults on `race_laser.tscn`: `warn_duration` 1.1 s (warning line), then a charge, `active_duration` 1.2 s (lethal beam), a dissolve, `off_duration` 1.8 s (dark, the only safe crossing window); then it loops. Beam length: `segment_count` 8 x 128 px tiles = 1024 px (about the lane width, ~1024). Horizontal (rotation about +-90 deg) = full-width timing gate; vertical (0 deg) = lateral band. Charge and dissolve durations are not given on either page.
- Verdict: found (charge/dissolve times not documented)

## Q36
- Planned: RACE_HAZARDS.md "DashPanel" / "Authoring a trap", then race.md "Trapped pads".
- Opened: race.md only (1 page); the answer was in "Trapped pads" and Stats. Authoring detail was also visible in RACE_HAZARDS.md (opened for Q35).
- Found at: race.md > "Trapped pads"; Stats row "A pad is a trap if the obstacle is"; RACE_HAZARDS.md > "Authoring a trap".
- Answer: That pad is a trap: the pad's leap (650 units, at 2,600 units/s) carries you straight into the wall, and a wall is lethal on contact (shield does not help). Break the wall with a rocket first, or skip the pad. AI racers refuse a trapped pad and fly past it (`sensors.panel_is_trapped()` / `nearest_panel_ahead()` skips it). A trap = a wall or rock up to 650 units ahead of the pad, within 150 px of its lane (X). Lasers never make a pad a trap, because they pulse. `race_level_1.tscn` has one: TrapPanel with TrapWall.
- Verdict: found

## Q37
- Planned: docs/BULLET_POOL.md (listed in docs/README.md as "How are bullets pooled?"), section "Cancelling and outliving the owner".
- Opened: BULLET_POOL.md (1 page).
- Found at: BULLET_POOL.md > "Cancelling and outliving the owner", Traps, bullet "cancel_active() shrinks the pool for good" and the one on the lingering boss.
- Answer: It shrinks the pool for good: `cancel_active()` frees every live round and empties the active list. Only the recycle puts a round back in the idle list, so the capacity is not recovered and `acquire()` works only while the idle list is non-empty. Right for a dying ship, wrong as a general "clear the screen". The Space Fortress lingers `death_duration` (2.4 s) after its core dies, so `_exit_tree()` does not run at death; `FortressBrain.silence()` calls `cancel_active()` on the core-ring pool when the death starts, otherwise the wreck keeps a ring of live bullets that kills the player after the boss is dead and holds ENEMIES_CLEARED open.
- Verdict: found

## Q38
- Planned: BULLET_POOL.md, "When a pool runs dry".
- Opened: BULLET_POOL.md (same page).
- Found at: BULLET_POOL.md > "When a pool runs dry".
- Answer: `acquire()` returns `null` (the shot is silently dropped; callers must check for null). It warns "Pool exhausted" only the first time that pool runs dry (and every time under `--verbose`), because a refused shooter asks again every tick and the repeats once overflowed the gate's output. Fix: the pool is too small (size by `EnemyRounds.pool_size_for`, not by feel).
- Verdict: found

## Q39
- Planned: assault/scenes/projectiles/enemy_rockets/ROCKETS.md, "Rules of play" (Impact and blast).
- Opened: ROCKETS.md (1 page).
- Found at: ROCKETS.md > Design > Rules of play > "Impact and blast"; Stats (impact_damage vs blast_damage).
- Answer: The impact (touch) hurts enemies, bombs and mines, plates and asteroids, and never you or your allies, so a rocket hitting an enemy ship damages that ship (`impact_damage` 8-18). The blast it leaves is the only thing that can hurt you (`blast_damage` 8-30, radius 22-110 px; Cluster itself has no blast, its submunitions do). One rocket = one hit against you: the blast gets through your invulnerability window once. The rocket arms only when clear of its launcher; Heavy Gunship and Carrier are spared by their own rockets; an armoured hull lets a rocket through.
- Verdict: found

## Q40
- Planned: ROCKETS.md "The contract with a launcher" / "Lifetime"; second choice BULLET_POOL.md.
- Opened: ROCKETS.md (same page; BULLET_POOL.md had also been read for Q37/38 and says the same).
- Found at: ROCKETS.md > Implementation > "The contract with a launcher" > "Lifetime"; BULLET_POOL.md > "How a pool works" last bullet.
- Answer: Allow two physics ticks. After a detonation or shoot-down `expired` is emitted two physics ticks later (`_end_after_overlaps()`). The rocket is hidden and its shapes are off in between, because an immediate pool recycle made the recycled Area2D re-enter the tree and re-emit `area_entered` for what it overlaps (the physics server had not yet delivered the exit), so it hit the enemy again.
- Verdict: found

## Q41
- Planned: assault_levels.md, "Layout lint" table (route start / no pop-in).
- Opened: assault_levels.md (read in parts; 1 page).
- Found at: assault_levels.md > "Layout lint" table, rule L2.
- Answer: L2 `no_pop_in` (ERROR): point 0's hull must lie outside `spawn_views()` (the union of every view over the +-100 / +-380 camera pan box for that anchor: (0,0,1280,720) for VIEW_AT_SPAWN, (-100,0,1480,720) WORLD_X_VIEW_Y, (-100,-380,1480,1480) WORLD) by at least `edge_margin` = 16 px (`LayoutBudget.edge_margin`). A rectangle hull uses its half-size (the Carrier needs 140 + 16 px). The gate `test_layout_lint.gd` fails on it. (L3 `no_pop_out` is the same for the last point, plus a final-leg speed of at least 120 px/s.)
- Verdict: found

## Q42
- Planned: assault_levels.md, "The timeline dock" > "Previewing a difficulty".
- Opened: assault_levels.md (same page).
- Found at: assault_levels.md > "The timeline dock" > "Previewing a difficulty".
- Answer: No and no. The dropdown sets `LayoutTimelineModel.preview_difficulty`; `AssaultLayout.preview_difficulty` is not exported, so it is never saved with the scene. Changing it adds no undo action and does not mark the scene modified. (Normal when the dock opens; masked spawns/cues/events are only drawn dimmed by `AssaultLayout.MASKED_ALPHA`; the lint list becomes that difficulty's. Masks themselves are set in the inspector. Every other dock edit is one undo action in the scene's history.)
- Verdict: found

---

## Navigation problems

1. open_space.md (80 KB) has no "On this page" list and its headings are numbered sections plus unnumbered "####" ones (Patrols, Placed sites, Adding something to the hub, Cleanup and respawn). CLAUDE.md says "find the heading first", but without a TOC I had to read the file in 4 chunks (about 400 lines) to find them. A short TOC line at the top would fix it. By contrast, the systems pages and assault_levels.md have an "On this page" line, which worked well.
2. The hub-authoring recipe for Q43/Q44 ("Adding something to the hub") is not named in the game reference, in encounters.md, or in the docs map; I only reached it because I was already in open_space.md for Q33. encounters.md's "Implementation" links go to "Where groups appear", "The encounter director" and "Cleanup and respawn", but not to "Placed sites" / "Adding something to the hub".
3. Q26 (stop vs time cue): the game-reference row "Enemy routes" leads to enemy_routes.md, which does not state the "moving action hangs on a hold-0 stop" rule, and assault_routes.md "Cues and route actions" gives only the Bomber `bay`-cue rule. The rule is in assault_levels.md ("How to draw a level", Traps; also the template paragraph under "The timeline dock"). enemy_routes.md could link to it.
4. Q33 ("why not despawn far enemies"): the rule is stated firmly in encounters.md and open_space.md, but no page gives a reason or a performance rationale. open_space.md says dormancy for far groups is "Not built (only the idle cost tier above)", and its "idle cost tier above" points to global_enemy_ai.md > "Enemy AI". I read lines 100-315 of that page and did not find an "idle tier" paragraph by that name (I found only "idle ticks are a squared-distance check only ... so idling is cheap" in the AnchorIdle part). The pointer is not precise.
5. Q24: enemy_roster/ENEMY.md pages were not needed; the answer is in assault_levels.md "The level director" and in BULLET_POOL.md Traps ("A Bomber or a Missile Corvette must never spawn in such a section"). waves_and_layouts.md "Rules for the author" says the rule only generally (no mention of Bomber/Missile Corvette or the id L8). Fine, but the two names are only on the module page.
6. Q35: "how long is its beam" is ambiguous between time (1.2 s active) and length (8 x 128 px). race.md gives only times; the length is only in RACE_HAZARDS.md. Charge and dissolve durations are not given anywhere I looked.
7. BULLET_POOL.md is reachable from docs/README.md ("How are bullets pooled?") but not from CLAUDE.md's table or from the game reference's Gameplay systems rows (only via ROCKETS.md/assault_levels.md links). It was easy to guess from the docs map.
8. No dead links hit. All anchors I followed or relied on resolved to the expected sections (I did not open every link target).

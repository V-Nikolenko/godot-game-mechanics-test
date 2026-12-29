# r2a answers

Start pages read first: /workspaces/CLAUDE.md, docs/game-reference.md, docs/README.md (not counted against any question).
Paths below are relative to /workspaces. Where I paged through a long file in chunks, the chunks count as one opening.

## Q1 Arc enemy shield: delay before refill after the last absorbed hit
- Planned: docs/game/systems/health_and_armour.md, "Enemy shields" (and its Stats table). Fallback: docs/architecture/modules/global_combat.md, "Enemy shields".
- Opened (in order): docs/game/systems/health_and_armour.md; docs/architecture/modules/global_combat.md (lines 1-270, to find the heading)
- Found at: global_combat.md, "Enemy shields" (the `EnemyShield` exports). health_and_armour.md "Enemy shields" and Stats give the rule and per-shield values.
- Answer: **3.0 s.** `EnemyShield.regen_delay` defaults to 3.0, and every absorbed hit restarts it. The other defaults: arc 110 degrees, capacity 40, refill 1.5 s empty to full, reboot 4.0 s after a break. The health_and_armour.md table has no "default" row. It gives 3.0 s for the Support Ship ward, which matches the code default. Heavy Gunship cannon is 2.0 s; Generator, Carrier and Fortress are 3.0 s; Dreadnought is 3.0 s.
- Verdict: found, on the second page. The first page gives only per-shield numbers, not "the default".

## Q2 Pool with no container set: where do in-flight bullets live
- Planned: docs/BULLET_POOL.md, heading "The container". Fallback: assault.md "Projectiles / bullet pool".
- Opened: docs/BULLET_POOL.md
- Found at: "The container" (`resolved_container()`, first match wins).
- Answer, in order:
  1. The `container` export, if set.
  2. The nearest ancestor in group `projectile_container` (`BulletPool.CONTAINER_GROUP`). That is the level's enemy_container, the hub's EnemyContainer, or a boss's escort container; the nearest wins.
  3. The grandparent (pool -> ship -> container), logged under --verbose.
  
  With no container set, the order is therefore group ancestor, then grandparent. A pool must be a direct child of the ship root, because the grandparent rule breaks for a deeper pool. The race has no group ancestor, so it uses the grandparent.
- Verdict: found

## Q3 White light with no frozen aim, besides an explosive wreck's fuse
- Planned: docs/game/systems/attack_warnings.md, "Colours" (white row). Fallback: Hacker Frigate ENEMY.md.
- Opened: docs/game/systems/attack_warnings.md
- Found at: "Colours", paragraph "Two exceptions show white although nothing is being aimed", and Stats.
- Answer: the **Hacker Frigate** (and its Disruptor variant). It shows white for the whole of its pulse, **1.6 s** (`pulse_seconds` in `HackerFrigateConfig`). The wreck fuse blinks white and yellow every 0.1 s.
- Verdict: found

## Q4 Laser-columns event with no overrides: warning and lethal durations
- Planned: docs/game/systems/waves_and_layouts.md, Stats / Events. Fallback: assault_levels.md.
- Opened: docs/game/systems/waves_and_layouts.md
- Found at: Stats table, row "Laser column warning, then lethal span" (`LayoutEvent.warn`, `active`).
- Answer: **warning 3 s, then lethal (active) 4 s.** assault_levels.md (the layout diagram, `warn 3.0 / active 4.0`) agrees; I saw that while reading it for Q11 and Q12. The Events section says the thin warning line appears, then the column charges, burns and dissolves.
- Verdict: found

## Q5 Hub patch of ground for the Heavy Gunship's hazard and cover behaviour
- Planned: assault/scenes/enemies/heavy_gunship/ENEMY.md (hub placement notes). Fallback: docs/architecture/modules/open_space.md.
- Opened: assault/scenes/enemies/heavy_gunship/ENEMY.md
- Found at: "Files" section, the "Hub (t10)" paragraph below the file tree.
- Answer: the node **`HeavyGround`** in `sector_hub.tscn` (Phase 19 t16). It holds a **Gravity Well** and a **permanent derelict** (a wreck for cover), placed near the Heavy Gunship's hub anchor, so the hub fight has a well and cover. The ship sits on draw 19, the 2600 ring at 157.5 degrees, anchor about (-2402, 995).
- Verdict: found

## Q6 Leaving a lit jammer field: do abilities return instantly
- Planned: docs/game/systems/jamming_and_emp.md, "Jammers". Fallback: Jamming Structure ENEMY.md.
- Opened: docs/game/systems/jamming_and_emp.md
- Found at: "Jammers", and the comparison table in "Three ways to lose your tools".
- Answer: **No.** After you leave, the lock stays for a **stabilising delay**: 0.75 s for the local jammer, 1.25 s for the sector jammer. The HUD shows a JAMMED chip with a bar of the delay. With overlapping fields the longer delay counts, and leaving only the inner one starts no delay. For a pulsed jammer the warning and quiet phases count as outside. A timed lock (EMP, Hacker Disruptor) ends at once, with no delay. Killing the tower frees you after the delay.
- Verdict: found

## Q7 Shooting off a part of a big enemy: does the wreck vanish, does it block
- Planned: docs/game/systems/destructible_parts.md, "Destroyed parts". Fallback: wrecks_and_cover.md.
- Opened: docs/game/systems/destructible_parts.md
- Found at: "Destroyed parts".
- Answer: the wreck does **not** vanish. It stays on the hull as wreckage with a broken look; its guns stop for good, its light goes out and it blows up once. It **blocks nothing**: ships and shots pass through it, it is no cover, and guided rockets no longer aim at it. It leaves no cover of its own, and the wreckage goes with the hull. The cover a dead ship leaves is separate (wrecks_and_cover.md). A shot that kills a part is used up; a later shot passes through.
- Verdict: found

## Q8 Boss phase-ladder validator: error for a non-START phase that changes only one aspect
- Planned: docs/game/systems/boss_phases.md, "The ladder", then global_combat.md "Boss phase ladder". The error list is code, so I expected it in global_combat.md.
- Opened: docs/game/systems/boss_phases.md; docs/architecture/modules/global_combat.md (lines 1-270)
- Found at: global_combat.md, "Boss phase ladder", the `BossPhaseDriver` bullet (`validate(hull := null)`). boss_phases.md "The ladder" gives the rule: every phase after the first changes at least two things out of six.
- Answer: `validate()` returns it as an authoring error: "a non-START phase changing fewer than two aspects". The six aspects are the `BossPhase.Change` flags MOVEMENT, ATTACKS, VULNERABLE, ARENA, REINFORCEMENTS, VISUALS. The same list holds: no phases, index 0 not START, a later START, a duplicate id, `count` < 1 or above the parts it can count, an id the hull lacks, a ratio outside (0, 1). The literal message text is not quoted; the page only describes the error. `test_boss_phase_rules.gd` runs it over every ladder.
- Verdict: found (error described, not the literal string)

## Q9 W formation of five fighters as one squad: how many shoot
- Planned: docs/game/systems/squads.md, "Roles". Fallback: Fighter ENEMY.md.
- Opened: docs/game/systems/squads.md
- Found at: "Roles" and Stats.
- Answer: **three at most**: the lead and the two flanks. The other two are at the back and fly dry passes on a lane of their own, firing nothing. A Fighter that falls back to the rear mid-run stops firing at once. The formation (V/W/wedge...) only decides where and when ships appear. Caveat: ships that fly a drawn route in a level are on no board and fight alone, so in a drawn Assault level all five act on their own cues.
- Verdict: found

## Q10 Idle-to-combat machine built with perceive radius >= lose radius
- Planned: docs/architecture/modules/global_enemy_ai.md, the idle-to-combat handover. I guessed "AnchorIdle" from the page's contents list. Fallback: enemy_behaviour.md.
- Opened: docs/architecture/modules/global_enemy_ai.md (first 80 lines)
- Found at: "AnchorIdle" ("Two radii give hysteresis on purpose").
- Answer: construction **rejects** it with `push_error`, then sets `lose_radius = perceive_radius * 1.25`. So the machine still works, with a corrected radius, after logging an error. Normal behaviour: IDLE -> NOTICING -> COMBAT at `perceive_radius`; COMBAT drops to RETURNING only beyond the larger `lose_radius`.
- Verdict: found

## Q11 Layout timeline dock: "UndoRedo history mismatch"
- Planned: docs/architecture/modules/assault_levels.md, "The timeline dock". Fallback: tests/README.md.
- Opened: docs/architecture/modules/assault_levels.md (read in two chunks: lines 1-80 for the contents list, then 280-480)
- Found at: "The timeline dock".
- Answer: the edit was registered without the scene's undo context. Every dock edit must be one undo action in the scene's history: `create_action(name, UndoRedo.MERGE_DISABLE, layout)`, with the layout as context. Using the plugin as the first object without that context lands in the global history and prints "UndoRedo history mismatch".
- Verdict: found

## Q12 Longest total travel time of an authored route before lint errors; other paths covered
- Planned: docs/game/systems/enemy_routes.md, Stats; then assault_levels.md "Layout lint" for the other paths.
- Opened: docs/game/systems/enemy_routes.md; docs/architecture/modules/assault_levels.md (re-opened for lines 80-330)
- Found at: enemy_routes.md Stats ("Longest path an author may draw (checked, not enforced)", 60 s, `LayoutBudget.max_route_seconds`). The rest is in assault_levels.md, "Layout lint", rule L1 `route_shape`.
- Answer: **60 s** (`LayoutBudget.max_route_seconds`). Rule L1 `route_shape` is an ERROR and says total <= 60 s, "also every `RouteLaunchPath`", i.e. the paths of ships launched from a Carrier or Laser Tender. L1 also wants >= 2 points, speed > 0, and stops only on points 1..n-2. enemy_routes.md alone does not mention the launch paths.
- Verdict: found (the second page was needed for the launch paths)

## Navigation problems
- Q1: no page names "the default" arc shield wait. health_and_armour.md has a per-ship table, and the default exists only as code exports in global_combat.md "Enemy shields". Nothing says "defaults" on the player-facing page.
- Q5: the hub test patch (`HeavyGround`) is mentioned only inside the Heavy Gunship ENEMY.md "Files" section, as a trailing paragraph below the file tree. It has no heading and is not in a page index. The game reference has no row for hub test content. I did not check open_space.md, so I cannot say whether it is described there too.
- Q8: boss_phases.md gives the rule but not the validator or the error. That is only in global_combat.md "Boss phase ladder", and the error is paraphrased, not quoted.
- Q10: the idle-to-combat machine is findable only if you guess the class name `AnchorIdle` from the contents list. Neither CLAUDE.md nor enemy_behaviour.md's row names it. The game-reference row "Enemy behaviour" points to enemy_behaviour.md, which I did not open.
- Q11, Q12 and Q1/Q8: assault_levels.md and global_combat.md contents lists give anchors but no line numbers, so locating a section in these 50-60 KB files took blind chunked reads (several 80-200 line reads).
- Q12: enemy_routes.md's "Longest path" row says nothing about launch paths and points only generally to "Layout lint". The `RouteLaunchPath` part of the limit is in L1 only.
- Heavy_gunship/ENEMY.md opens with raw docs/plans/... paths. I did not open them. Navigating to them would break the rules, and a newcomer might try.
- No dead links were hit.

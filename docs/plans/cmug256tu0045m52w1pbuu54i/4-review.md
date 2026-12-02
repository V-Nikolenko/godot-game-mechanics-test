VERDICT: CHANGES_REQUESTED

# Review: Enemy rework, phase 13 (EncounterDirector and encounter-owned lifecycle)

Reviewed `1-context.md`, `2-research.md`, `3-plan.md` (revision 1) and `tasks.json` against the code at `85ebb77`, `CLAUDE.md`, `DECISIONS.md` (Ph2 hand-over,
Ph12 as built, the Ph13 section the planner already appended) and the attached IDEAS §2, §3.2, §3.3, §19, §32, §33, §38, §40, §41 and ENEMIES Part 1 §6.

## Overall

The plan solves the phase. The approach is right: it keeps the 17 ambient groups bit-identical (same `_next_seed` order, exports and `EnemyContainer`), adds the
lifecycle as an opt-in `AnchorIdle` extension instead of a second state machine, keeps membership a registry because of the `BulletPool` grandparent rule
(`bullet_pool.gd:66`), adopts runtime children through the existing `EventBus` signals, and records `max_distance_from_player`, per-encounter hazard containers and
dormancy as not built. Its claims about the code checked out:
- 22 draws and the spawn shape: `sector_hub.gd:111-141`.
- 17 `AnchorIdle.new` sites, and the 13 plain `mover.arrive(patrol_anchor, …)` RETURNING lines at the cited line numbers.
- Only swarm, fighter and gatling are launcher payloads, from the carrier hangars and the fortress / Dreadnought bays.
- Both child sources emit synchronously right after `add_child()` (`carrier_hangars.gd:256-263`, `boss_reinforcements.gd:357-363`, `laser_tender.gd:126-136`,
  `twin_laser_pair_spawn.gd:54-58`), and brains build `AnchorIdle` lazily in `_start()` on the first tick.
- `formation_slot` already exists (`steering.gd:114`, `enemy_mover.gd:210`).
- No new class name collides with an existing one.
- The only camera-keyed code in the swept directories is `enemy_path_mover.gd`.
- The hub test's `_spawn_hub()` and seed rows keep working with a director child of the hub.

The research cites its sources and gives tradeoffs. The requirements table covers R1–R21.

Five problems need a fix before unattended runs: a composition that leashes on its first tick, two dependency gaps, and missing plan sections for two tasks. The
rest are minor.

## Blocking

**B1. `sniper_ambush` leashes its own sniper on its first tick (t8; plan §2.11, §2.3 rule 1, §4.8 row 1).**
- **Evidence.** The anchor is PLAYER_AHEAD 1300, and `find()` jitters the distance up to ×1.25. The sniper is PLAYER_BEHIND 1400 (also up to ×1.25). So the sniper
  starts about 2700–3375 px from the anchor. The definition's leash is `leash_for` = max(`lose_radius`) + 800 = 1500 (mine layer,
  `mine_layer_config.gd:56`) + 800 = **2300**. Rule 1 checks the leash first, in NOTICING too. `engage_inbound()` puts the sniper in NOTICING, so on its first
  update it becomes LEASHED. It then ignores perceive and `force_notice()` and flies to the anchor ahead of the player, straight past them. The member that defines
  the ambush (IDEAS §19: "Sniper attacks from outside view") never ambushes.
- **Effect on the task.** §4.8 row 1 ("reaches COMBAT … and stays COMBAT though 1300 px away") fails for this member. The t8 agent cannot fix it without changing
  a number the plan fixes.
- **Fix.** For DYNAMIC definitions, set the leash to `max(leash_for(scenes), max over entries of (placed distance from anchor) + 800)`, with the clamp raised for
  this case. Alternatively, place PLAYER_* entries relative to the anchor. Add a §4.8 boundary row: no member of any dynamic definition is LEASHED on its first
  tick, at the far end of the jitter range.

**B2. t6 and t8 both rewrite `encounter_director.gd` with no dependency between them (tasks.json t6 `dependsOn: [t5]`, t8 `dependsOn: [t5, t7]`).**
- **Evidence.**
  - t6 adds the signal connections and attribution. Its capture rule explicitly covers `try_spawn`, which t8 builds (§2.9 rule 1: "`spawn_ambient`, `try_spawn`,
    a respawn").
  - t8 adds `try_spawn`, the budgets and the pacing to the same file, and touches `Encounter` as well.
  - §3 says some tasks may run in parallel, so these two could too.
- **Fix.** Make t8 depend on t6 (t6 → t8 → t9). The chain stays linear, and capture inside `try_spawn` is built by the task that writes `try_spawn`.

**B3. t10 asserts `threat_cost` but does not depend on t4 (t10 `dependsOn: []`; §4.10 row 1 "`threat_cost` 0"; §2.13 table).**
- **Evidence.** `ShipConfig.threat_cost` does not exist until t4 (`global/resources/ship_config.gd:11-20` has only `score_value`, `counts_toward_wave_clear` and
  `counts_as_escape` in Scoring). t10 is marked independent and "can run in parallel". If it runs first, its config and its row 1 reference a field that does not
  exist.
- **Fix.** Add t4 to t10's `dependsOn`.

**B4. t5's `planSections` (2.2, 2.3, 2.7, 2.8, 4.5) omit two sections it has to build from.**
- **§2.9 is missing.** §2.8 says the twin pair's drones are "captured … §2.9". §4.5 row 2 asserts the capture. The capture rule, and the `patrol_anchor` / tether
  (`slot_count` 1) given to a captured child, are written only in §2.9 rule 1.
- **§2.6 is missing.** t5's description says to build `EncounterCatalog.threat_of()`. Its whole spec (instantiate off-tree, read `config.threat_cost`, cache by
  `resource_path`, `TwinLaserPairSpawn` = 2 × the drone's cost) is only in §2.6.
- **Fix.** Add "2.6" and "2.9" to t5. In t5's description, say that t5 builds capture (route 1) and t6 adds routes 2–4. Today both tasks claim capture.

## Minor

**M1. §4.7 row 7 cannot be built by t7 as written (t7 sections 2.10 / 4.7; no dependency on t8).**
- The row needs "the reach of the largest dynamic member". The dynamic roster only exists in §2.11 / t8.
- Fix: state the number in §4.7. The Carrier is the largest: `idle_radius` 220 + `perceive_radius` 1100 = 1320 (`carrier_config.gd:61-66`). Or move row 7 into t8.

**M2. `EncounterObjective` joins its group in `_ready()`, but §4.7 row 6 reads it on an instantiated, never-added hub.**
- `_ready()` never runs off-tree, so "is in group `encounter_objective`" fails.
- Fix: author the group in `sector_hub.tscn` (the `HazardContainer` precedent), or have row 6 assert the class and position and check the group on an added hub.

**M3. The plan says the bosses keep their own rules, but `notify_damaged` changes them, and its signal source is the wrong one.**
- **What changes.** §2.7 `add_member` wires `hurt_box.received_damage` → `notify_damaged` for every member. With `leash_radius` 0 that means "RETURNING →
  REENGAGE" (§2.3, §4.2 row 5). A returning Carrier, Fortress or twin leader would now re-engage on any hit. This contradicts "The Carrier, Space Fortress,
  Dreadnought and Twin-Laser Drones keep their own return / leash rules", and §4.3 row 6 ("changes nothing") never applies damage.
- **Hits that would be missed.** For modular ships, part hits reach `Health` through `ModularHull._on_module_damaged` (`modular_hull.gd:106`), not the root
  `received_damage`.
- **Missing null check.** `anchor_idle` is null at `add_member` time (it is built on the first tick) and is set to null again by the Dreadnought in HUNT
  (`dreadnought_brain.gd:739`) and by the Carrier in PANIC. The connection must look it up at signal time and check for null.
- **Fix.** Wire `notify_damaged` only for tethers with `leash_radius > 0` or `search_seconds > 0`, resolve `anchor_idle` lazily, and listen to
  `Health.amount_changed` (going down) instead of the root hurtbox. Otherwise, state the boss behaviour change and add a damage row to §4.3 row 6.

**M4. Risk 7 is wrong about the Dreadnought.**
- It says the Dreadnought's RETURNING "keeps a stale COMBAT `AnchorIdle`". In fact `dreadnought_brain.gd:738-739` sets `anchor_idle = null` on COMBAT, so
  `engaged()` falls back to the 1500 px proximity rule.
- Fix: correct the text. Also say that a Dreadnought hunting more than 1500 px from the player counts as *not* engaged, which lets dynamic spawns through
  despite the 30-threat claim in DECISIONS ("an engaged boss's 30 threat blocks dynamic spawns").

**M5. Bosses inside a DYNAMIC definition get contradictory tethers.**
- "Every DYNAMIC definition: … `leash_radius` = `leash_for(scenes)`, search 5.0" gives the convoy's Carrier the leash 2600 and a search. "For every task" says the
  Carrier keeps its own rules, with leash and search 0.
- Fix: give each entry (or scene) its own tether, so a carrier / fortress / Dreadnought / twin member always gets 0 / 0 / 0 whatever its encounter.

**M6. The `convoy` anchor (OBJECTIVE 1300) has no bound on its distance from the player.**
- **Evidence.** The only objective is at (2520, 1040). A player anywhere in the 2000–6000 annulus passes `SAFE_ZONE`, so a player in the west gets a convoy about
  6000–8000 px away. It goes inbound (engage_on_spawn), meets its 2600 leash, and turns home unseen. Meanwhile it holds a concurrency slot and 25 threat until
  the 30 s dwell.
- **Fix.** Accept an OBJECTIVE anchor only within e.g. 2500 px of the player, else fall back to PLAYER_AHEAD. Add a `try_spawn` row for it.

**M7. Gate-time total is inconsistent.**
- "For every task" says "the phase total is 8 s", but the per-task allotments sum to **9.5 s** (0.1 + 0.3 + 1.5 + 0.2 + 1.5 + 1.0 + 0.8 + 1.5 + 1.0 + 1.0 + 0.3
  + 0 + 0.3).
- 222.3 + 9.5 = 231.8 s, still under the 237 s line, and under research's ≈ 10 s threshold for a gate-room task, but only just.
- Fix: correct the figure, state the projection, and say explicitly that no gate-room task is needed (tests/README.md → *Gate time* expects the projection
  line).

**M8. Nothing stops a later ambient group from skipping the hub clearance sweep (R18).**
- DECISIONS says a later ambient group "must still be listed in `test_sector_hub_patrol.gd::_patrol_groups()`". Nothing enforces it: `_patrol_groups()` stays a
  hand list.
- Fix: add a row to `test_encounter_director.gd` (t5) asserting every `EncounterCatalog.hub_ambient(hub)` anchor equals an anchor in the hub sweep's group list.
  This is the roster-completeness pattern of `test_enemy_contact_damage.gd`.

**M9. The camera-despawn guard (§2.16, t13) misses some tokens and a directory.**
- `get_camera_2d` is not in the token list. Today it appears only in the allowlisted `enemy_path_mover.gd:43`, so adding it is free.
- `open_space/scenes/levels/` (the hub script) is not swept.
- Fix: add both.

**M10. The plan overrides two owner-spec numbers without recording it.**
- IDEAS §32's own examples use distances below the 1200 px view floor: `PLAYER_FLANK, distance=500` and `PLAYER_REAR, distance=1000`.
- The plan silently enforces the floor in every mode. That is defensible, but it is a deviation from the owner's spec.
- Fix: record it in the DECISIONS Ph13 section and the owner summary.

**M11. Small clarifications.**
- §2.10 does not say whether `PlacementContext.other_anchors` includes the 17 ambient anchors; it should. As written, a heavy patrol can land on the Hacker's or
  the Mine Layer's anchor.
- §4.2 row 4's flap row ("exactly one LEASHED → IDLE cycle") needs the actor moved home at the end. An actor only oscillating across the leash never reaches
  IDLE.
- §2.3 does not say whether `force_notice()` acts from SEARCHING (a squad mate engaged while this member searches).
- t9 row 3 and t13 row 2 are the same 20 000 px / 600-tick persistence row; keep one.
- t6 rows hand-tick boosted children (`mover.boost` at launch). Name the idle-delta trap (`tests/README.md` l.449, `_fresh_idle_delta()` or the
  position-reset `_tick`) in §4.6.

## Task decomposition check

- Every `planSections` entry exists as a numbered heading in `3-plan.md` (2.1–2.18, 4.1–4.13, 5–8). The gaps are B4 and M1.
- Complexities are reasonable. t5 is a real system and correctly `large` (escalated track). t3 is wide but mechanical, with an approved plan, so `medium` is
  fine.
- The only file collision is B2. t5 (`sector_hub.gd`) and t7 (`sector_hub.tscn`) touch different files. t10, t12 and t11 do not overlap.
- After B2 / B3 the order is: t1 → t2 → t3 → t5 (with t4) → t6 → t8 (with t7) → t9 → t11 / t13; t10 (after t4) → t12; t14 last.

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

---

# Round 2 review

VERDICT: CHANGES_REQUESTED

Reviewed `3-plan.md` revision 2 and `tasks.json` against the code at `65b0550` (`anchor_idle.gd`, `enemy_brain.gd`, `sector_hub.gd` / `.tscn`,
`test_sector_hub_patrol.gd`, the swarm / fighter / gatling / carrier / Dreadnought brains, `carrier_hangars.gd`, `laser_tender.gd`,
`twin_laser_pair_spawn.gd`, `modular_hull.gd`, `health_component.gd`, `target_info.gd`, `hazards.gd`, `enemy_world.gd`, `pickup_base.gd`, the 27 enemy
configs, `test_base_enemy.gd`) and the planned Ph13 section of `DECISIONS.md`.

The revision answers round 1 well: 14 of 15 findings are resolved and one is partly resolved. One new problem blocks. The B1 fix keeps every member's
**spawn point** inside the leash. It does not cover the place where an `engage_on_spawn` encounter actually fights, which is round the player, 1300–4000 px
from the anchor. Everything else new is minor.

## Round-1 findings

| # | Status | Evidence |
|---|---|---|
| B1 | **resolved** (as stated) | Recomputed from the catalog. The anchor is PLAYER_AHEAD 1300 with spread 40° and the sniper PLAYER_BEHIND 1400 with spread 30°, both × ≤ 1.25. The worst case is collinear: 1625 + 1750 = 3375; + 800 = **4175** < 4500. The OUTSIDE_VIEW fallbacks place at the unjittered distance, worst 1300 + 1750 = 3050, so they do not exceed it. `leash_for` = mine layer `lose_radius` 1500 (`mine_layer_config.gd:56`) + 800 = 2300, so the instance leash is what governs. Placement happens before tethers (§2.11 l.475-481), and §4.8 row 6 is a real boundary (32 seeds, jittered). See N6 for a wrong secondary number. |
| B2 | resolved | t8 `dependsOn` [t5, t6, t7]; t9 → t8; t11 → t9, t10. Every edit to `encounter_director.gd` is now serial: t5 → t6 → t8 → t9 → t11. |
| B3 | resolved | t10 `dependsOn` [t4]. |
| B4 | resolved | t5 `planSections` include 2.6 and 2.9. Its description splits capture route 1 (t5) from routes 2–4 (t6). §2.8 l.377-382 specifies `_capturing` / `_with_capture()` / `_on_orphan()`. |
| M1 | resolved | 1320 px is stated in §2.10 l.444-445 and §4.7 row 7. §4.8 row 9 pins it. |
| M2 | resolved | The group is authored in the scene (§2.10 l.447-450), matching `sector_hub.tscn:102` `groups=["hazard_container"]`. A group authored that way is present on an instantiated node that was never added to the tree. |
| M3 | resolved | §2.7 l.320: wired only when leash > 0 or search > 0; listens to `Health.amount_changed` decreases (`health_component.gd:10`); `anchor_idle` is resolved lazily and null-checked. `ModularHull._on_module_damaged` (`modular_hull.gd:106`) calls `_host_health.decrease()` when `hull_share > 0`, so part hits do arrive. §4.3 row 6 and §4.5 row 11 cover it (but see N7). |
| M4 | resolved | Risk 7 now matches `dreadnought_brain.gd:739` and `carrier_brain.gd:141` (PANIC) / `:159` (suspend). DECISIONS no longer makes the 30-threat claim. |
| M5 | resolved | Every tether comes from `EncounterCatalog.tether_for()`, and `BESPOKE_SCENES` always get `EncounterTether.new()` (§2.7 l.306-311; §4.5 row 12; §4.8 row 7). |
| M6 | **partly** | OBJECTIVE is now used only when the objective is within 2500 px of the player. But the anchor goes 1300 (× ≤ 1.25) **beyond** the objective, so it can still be ≈ 3700–4100 px from the player, against a convoy leash of 2100. Folded into N1. |
| M7 | resolved | The allotments sum to 9.5 s (checked); 222.3 + 9.5 = 231.8 s; the plan says no gate-room task is needed. |
| M8 | resolved | §4.5 row 10 ties `hub_ambient()` entries to `_patrol_groups()` keys (17 = 17) and has a fallback helper move. |
| M9 | resolved | `get_camera_2d` and `open_space/scenes/levels/` are added. Today the only hits are `enemy_path_mover.gd:43` / `:110`, which is allowlisted. |
| M10 | resolved | Recorded in the owner summary, *For every task* and the DECISIONS Ph13 section. |
| M11 | resolved | All five sub-points are answered: `other_anchors` includes the ambient anchors; the flap row ends at home; `force_notice()` from SEARCHING → REENGAGE; the persistence row now exists only in §4.9; the idle-delta trap is named, and both helpers exist at the cited lines. |

## New findings

**N1 (blocking): a dynamic encounter's leash does not cover the fight its members fly to (t8; plan §2.7 l.319, §2.11 l.460-481, §2.10 l.431-432,
§4.8 rows 1 / 6 / 8).**
- **Why the members end up far from the anchor.** Every DYNAMIC member is `engage_on_spawn`, so it flies inbound to the **player** and fights there.
  The anchor is placed 1300–2000 px from the player.
- **What the leash covers.** `leash_for_placement()` only adds 800 px to the farthest member **spawn point**. For the three definitions whose members
  spawn within 160 px of the anchor, the definition leash wins. Configs read:

  | Definition | Leash | Anchor distance from the player | Margin left for the fight |
  |---|---|---|---|
  | `scout` | 620 / 700 + 800 → clamp **1800** | 1400–1750 | 50–400 px. A swarm dive's overshoot or a razor's dash past a stationary or retreating player crosses it. |
  | `heavy_patrol` | 1500 + 800 = **2300** | 1600–2000 | A fighter run past the player crosses it. |
  | `convoy` | 1300 + 800 = **2100** | OBJECTIVE: up to ≈ 2500 + 1625 ≈ 4100 | The escorts reach the leash before they ever reach the player (this is M6's case, still present). |

- **Why one crossing ends the encounter.** §2.7 l.325's unit leash then sends the whole encounter home. So a dynamic encounter gives up within seconds of
  contact, often before it is seen, and the owner summary's promise ("chases a moment longer … dragged too far from home it gives up") is not what gets
  built.
- **Why no test catches it.** §4.8 rows 1 and 6 look only at the first ticks and at the inbound flag. No row runs a fight.
- **Fix.**
  - In `leash_for_placement()`, also cover the player's position at spawn with a margin of the definition's max non-bespoke `lose_radius`:
    leash ≥ anchor→player + max lose.
    - scout: 1750 + 700 = 2450
    - heavy patrol: 2000 + 1500 = 3500
    - sniper ambush: 1625 + 1500 = 3125, so 4175 still governs
  - Bound the OBJECTIVE **anchor's** distance from the player, not only the objective's, so the convoy stays under the 4500 cap. For example, accept
    OBJECTIVE only when the resulting anchor is ≤ 2000 px from the player: 2000 + 1300 = 3300.
  - Add a §4.8 analytic row: over the 32 seeds, `leash_radius ≥ anchor.distance_to(player_at_spawn) + max lose_radius` for every definition.
  - Add one hand-ticked row: a stationary player engaged by `scout` and by `heavy_patrol` for 15 s of ticks has no LEASHED member.

**N2 (minor): §4.7 row 2 contradicts §2.10 (t7).** Row 2 (l.735) says "OBJECTIVE with no objective falls back to ANCHOR". §2.10 l.431-432 and row 8 say it
resolves as PLAYER_AHEAD and that `find()` reports that rule. Change row 2 to PLAYER_AHEAD.

**N3 (minor): 16 ambient encounters, not 17 (t5; §4.5 row 2 l.688, t5 acceptance criteria, *For every task* "17 ambient groups").**
- §2.8's table has 17 **entries** but 16 encounter ids, because orders 6 and 8 are one `ram_support` encounter.
- An implementer who writes `assert_eq(director.encounters().size(), 17)` gets a failing row.
- Say "16 encounters / 17 entries". Row 10's "17 entries = 17 keys" is already right.

**N4 (minor): the unit leash makes a member that is already home flicker (t2 / t5; §2.3 l.189 `order_return()`, §2.7 l.325 tick order).**
- **What happens.** While member A is still LEASHED and flying home, member B reaches home → IDLE.
- A player within B's `perceive_radius` puts B in NOTICING, and the next director tick's unit leash `order_return()`s it → LEASHED. LEASHED ends at once
  because B is inside `home_radius` → IDLE → NOTICING again.
- This repeats every few ticks until A is home: a phase / light flicker and wasted notice telegraphs.
- **Fix.** While any member is LEASHED, members at home stay IDLE: `order_return()` from IDLE stays a no-op, and IDLE ignores perceive for as long as the
  encounter's unit leash is latched. Alternatively, make `order_return()` a no-op inside `home_radius`. Add a §4.5 row 4 case with one member home and one
  still flying.

**N5 (minor): the Salvage Drone misses one roster and has no reach fields (t10, t11; §4.10 row 1 l.792, §2.10 l.444).**
- **The roster.** A scene-authored ContactProfile `NONE` has to be added to `test_base_enemy.gd::_AUTHORED_CONTACT_MODES` (l.297-318). The sweep at
  l.321 otherwise expects COLLISION. Add it to row 1's roster list.
- **The reach.** `SalvageDroneConfig` has `notice_radius` but no `idle_radius` / `perceive_radius`, which are what §2.10's member reach rule reads. State
  the event's reach, e.g. `notice_radius` 700.
- **t11's sections.** t11's `planSections` lack §2.13 (`reward_parent`). The code exists by then, so a pointer in t11's description is enough.

**N6 (minor): the flank-fighter worst case is understated (t8; §2.11 l.480, §4.8 row 6).**
- "√(1625² + 1625²) + 800 ≈ 3098" ignores the spreads. With ±20° on the anchor and ±15° on the entry, the angle reaches 125°, giving
  ≈ 2883 + 800 ≈ **3683**.
- This does not change any leash (the sniper's 4175 governs).
- §4.8 row 6's analytic geometry, "opposite sides", should say "maximum over both spread cones" so the row computes the true bound.

**N7 (minor): §4.3 row 6's damage half cannot fail in t3 (l.672-675).** Nothing wires `notify_damaged` until t5's `Encounter`, so "3 hits while
RETURNING change nothing" passes on any t3 build. The meaningful check is §4.5 row 11 (`is_connected` false for a bespoke member). Either drop the damage
clause from row 6 or mark it as a placeholder for §4.5 row 11.

## Task decomposition check

- **Headings.** Every `planSections` entry matches a heading in `3-plan.md`: 2.1–2.18, 4.1–4.13 and 5–9.
- **Dependencies.**
  - The chain is t1 → t2 → t3 → t5 (+ t4) → t6 → t8 (+ t7) → t9 → t11 / t13 → t14, with t4 → t10 → t12.
  - t7 (`sector_hub.tscn`, `spawn_placement.gd`, `encounter_objective.gd`) and t5 (`sector_hub.gd`, the other encounter files) do not share a file.
  - t10's roster edits overlap no other task.
- **Complexities.** Reasonable. t8 is at the top of medium.
- **`test_sector_hub_patrol.gd` stays green.** Its `engage_new` rows only tick the mine layer, corvette and support (not the three `force_combat`
  families), and its `_live_children` counts are unaffected because the director is a hub child.
- **Name clashes.** None: `EnemyBrain.tether` vs `SupportShip.tether` (the ship root, not the brain), and `new_anchor_idle()` vs the Dreadnought's private
  `_new_anchor_idle()`.

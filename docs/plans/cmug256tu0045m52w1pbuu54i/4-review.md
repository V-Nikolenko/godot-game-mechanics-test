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

---

# Round 3

VERDICT: CHANGES_REQUESTED

Reviewed `3-plan.md` revision 3 (commit `e352174`, read as a diff and in full), `tasks.json`, the Ph13 section of `DECISIONS.md`, and the code:
`anchor_idle.gd`, `enemy_brain.gd`, `steering.gd` / `enemy_mover.gd` (`formation_slot` l.114 / l.210, `clamped_lead_time` l.159), `target_info.gd`,
`hazards.gd` (`around` l.31), `enemy_world.gd` (`arena` l.20), `event_bus.gd` (l.77 / l.82), `health_component.gd` (l.10), the swarm / fighter / gatling
`_start()` and `_tick_anchor_idle()`, all 18 enemy configs' perceive / lose / idle radii, the heavy gunship and missile corvette range fields,
`sector_hub.gd` (ring / bearing exports l.45-104) and `sector_hub.tscn` (every node position), `test_base_enemy.gd::_AUTHORED_CONTACT_MODES`
(l.295-316), `test_heavy_gunship.gd::_fresh_idle_delta` (l.1133-1146), the hand-tick `_tick` helpers of `test_fighter.gd` / `test_carrier.gd`, and
`tests/README.md` → *Gate time* (Ph12 close 222.2-222.5 s).

## Overall

Revision 3 resolves all seven round-2 findings, and no round-1 finding regressed. N1 is fixed in the mechanism and also in the tests:
- **The fight term is right.** I recomputed every worst case from the configs and they match the table: scout 2750, sniper ambush 4175, heavy patrol 3800,
  convoy 3600, all under the 4500 cap. The 2000 px anchor bound also closes the convoy case (M6).
- **The 15 s sustained-fight row can fail on the revision-2 design.**
  - Scout anchored 1750 px from a stationary stub, with the old leash of 1800: a swarm dive or razor dash only has to pass 50 px beyond the stub.
  - Heavy patrol anchored at 2000 px, old leash 2300: the gunship holds 560 ± 190 px on a broadside arc and the corvette 620 ± 200 px on a 0.22 rad/s
    orbit. Both reach the far side of the stub inside 15 s.
  - The new leash leaves 1000 / 1800 px. The row's "farthest member exceeds the old leash" boundary is therefore what makes it discriminating.
- **`spawn_at()` makes the row deterministic.** It fixes the anchor, and every remaining draw (member jitter, seeds) comes from the `encounter_seed` rng.

The new placement bound does not starve spawning. I simulated `find()` (40 000 seeded players in the 2000–6000 annulus, the real ambient anchors,
interactables and approximate hazards) for the four anchors under `max_from_player` 2000:
- `ok == false` in 0.6–1.8 % of attempts (16 % in the 2000–2500 band next to the safe zone). That is a `NO_PLACEMENT` retry 5 s later, never a lock-out.
- The OBJECTIVE spread of 160° lands in the 1200–2000 band on about 50 % of jittered candidates at 2400 px and about 37 % at 1500 px, matching §2.11.

Gate time adds up: the allotments sum to exactly 10.0 s, and 222.3 + 10.0 = 232.3 s, under the 237 s line.

One new problem blocks, and it is small to fix: the encounter's unit leash, as written, cancels the damage re-engage for every multi-member encounter.
The rest are minor.

## Round-2 findings

| # | Status | Evidence |
|---|---|---|
| N1 | **resolved** | The fight term appears in *For every task* l.61-63 and in §2.7 l.325 (`leash_for_placement(def_leash, anchor, points, player_pos, max_lose)`, margins 800 / 300, cap 4500). The anchor bound is in §2.10 l.431 / l.445-450. Recomputed: scout 1750+700+300 = 2750; heavy 2000+1500+300 = 3800; convoy 2000+1300+300 = 3600; sniper ambush 1625+1500+300 = 3425 < spawn term 3375+800 = 4175. §4.8 rows 10–11 and t8's acceptance criteria carry both rows; t5 has the unit rows. One sub-row of row 10 cannot pass as written (m2). |
| N2 | resolved | §4.7 row 2 (l.770-771) now says PLAYER_AHEAD, matching §2.10 l.441. |
| N3 | resolved | "16 encounters holding 17 entries" in *For every task* l.44, §4.5 row 2 and t5. |
| N4 | resolved | `hold_home` in §2.3 l.195-198, §2.7 l.331, §4.2 row 10, §4.5 row 4, t2 / t5. The flicker is gone. The unit-leash rule it sits in has a separate defect (B-R3). |
| N5 | resolved | `"salvage_drone": ContactProfile.Mode.NONE` is planned for `_AUTHORED_CONTACT_MODES` (the sweep at `test_base_enemy.gd:321` defaults unlisted names to COLLISION, so the row really fails until the drone is listed). The config has `idle_radius` 80 and `perceive_radius` 700, so `reach_of` gives 780. t11 now lists §2.13. |
| N6 | resolved | 1625·√(2−2·cos 125°) = 2883, + 800 = 3683; "maximised over both spread cones" is in §4.8 row 6. |
| N7 | resolved | The damage clause is gone from §4.3 row 6 and from t3's acceptance criteria. §4.5 row 11 keeps the real check. |

**Round 1:** no regression. t8 still depends on [t5, t6, t7] and t10 on [t4], and t5 lists §2.6 / §2.9. The M3 damage wiring, the M5 `tether_for`, the
M8 roster row and the M9 sweep scope are unchanged.

## New findings

**B-R3 (blocking): the unit leash re-leashes a member the tick after damage re-engages it, so `notify_damaged` never works in a group (t5, t2; plan
§2.7 l.331 `tick` step (1), §2.3 l.190-192 / l.203-204, §5 risk 3 l.886-887, §4.5 rows 4 / 11).**
- **What the plan intends.** §2.3 makes damage "the only early exit" from LEASHED: a hit within 0.75 × leash → REENGAGE. Risk 3 cites this as the
  mitigation for leash exploits.
- **What step (1) does to it.** §2.7 step (1) runs on **every** director tick: "while any live member `is_leashed()`, call `order_return()` on every
  other member". `order_return()` sends any non-IDLE state to LEASHED.
- **The failure, for a leashed pair A + B flying home:**
  1. The player hits A inside 0.75 × leash, and A enters REENGAGE.
  2. On the next director tick B is still LEASHED, so step (1) calls `A.order_return()` and A is LEASHED again.
  3. Step (2) cannot rescue it: `force_notice()` is a no-op on LEASHED.
- **What it leaves.**
  - Damage re-engage works only in single-member encounters, or when every leashed member is hit in the same tick.
  - Once a member is home, `hold_home` keeps it IDLE and IDLE ignores damage (l.198). So the whole group takes fire unanswered for the full return
    trip. From a 2750–4175 px dynamic leash that is 10–20 s.
  - This affects 4 of the 16 ambient encounters (swarm, fighters, gatlings, ram_support) and all four dynamic ones.
- **Why no test catches it.** §4.5 row 11 tests re-engage only on a RETURNING fighter, with no leashed mate. §4.2 row 5 tests a lone `AnchorIdle`.
- **Fix.**
  - Make step (1) edge-triggered: call `order_return()` on the others only on the tick a member *enters* LEASHED. Keep setting `hold_home` while any
    member is LEASHED. A damage-re-engaged member is then not re-leashed until it crosses the leash again; the 0.75 × leash hysteresis still prevents
    flapping.
  - Optionally have the damage handler also try `notify_damaged` on every live member at that member's own position, so the group answers together.
  - Add a §4.5 row: in a leashed fighter pair, hit one at 0.7 × leash. It must be REENGAGE / COMBAT 1 and 60 director ticks later while its mate is
    still LEASHED. Boundary: a hit at 0.8 × leash changes nothing.
  - Update t5's acceptance criteria to match.

**m1 (minor): dynamic cleanup is now gated on the inflated instance leash, so leftover dynamic encounters hold the two concurrency slots for long
stretches (t9; §2.12 l.530-533, §4.9 row 1 l.830-832).**
- **The distances.** The dwell needs the player beyond `encounter.leash_radius + 1200`: 3950 px (scout), 4800 (convoy), 5000 (heavy patrol) and 5375
  (sniper ambush) from an anchor that sits 2000–6000 px from the hub centre.
- **The effect.** A partly fought encounter left at home is not cleaned while the player stays round the hub or works the same half of the sector.
  With `max_dynamic_encounters` 2, two such leftovers stop dynamic spawning until the player crosses to the far side.
- **Why the leash term is not needed.** The rule already requires `not engaged()` and every member ≥ `view_floor` from the player, and that is what
  protects a live fight.
- **Fix.** Measure the dwell distance against the encounter's largest member reach + `view_floor` (the ambient-respawn rule, §2.12 l.537-538), or
  against the definition leash, not the fight-term instance leash. Adjust §4.9 row 1's sniper-ambush clause to match. Otherwise, record the stall as
  intended in risk 10.

**m2 (minor): §4.8 row 10's "sniper ambush 4175 within 1 px" cannot come from `spawn_at()` alone (t8; l.818-819, t8 acceptance criteria "gives 2750 /
4175 / 3800 / 3600").**
- 4175 needs the sniper's jittered point to be both × 1.25 and collinear behind the player. `spawn_at()` fixes only the anchor.
- With the exact sniper point the leash is 1625 + 1400 + 800 = 3825; with other seeds it lands anywhere in 3825–4175.
- **Fix.** For sniper ambush, assert `leash == max(3425, farthest placed non-bespoke point + 800)`. The 4175 worst case stays in row 6's analytic
  `leash_for_placement` call. The other three definitions are fight-term-governed, so 2750 / 3800 / 3600 hold.

**m3 (minor): children launched by the ambient Carrier, Space Fortress and Dreadnought get an all-zero tether, but the prose says they "search, leash
and go home" (t5, t6; §2.8 table l.376-378 and l.381-382, §2.7 `tether_for` l.314-317, §2.9 l.403-405 / l.418, §2.1 l.116 / l.123-124, §4.6 rows 1 / 7).**
- **Why they get zeros.** Those three encounters are all-bespoke, so their leash is `leash_for()` = 0, and their definition grace / search are the
  "0 / 0 / 0" of the table. `tether_for()` gives a swarm / fighter / gatling child the *encounter's* numbers, so the child gets leash 0, grace 0,
  search 0.
- **What they actually do.** They lose the player at `lose_radius` and go straight home, which is still the R19 fix: they no longer fight forever. They
  never search or leash, and the damage wiring never connects them.
- **That is probably right.** A leash on the Dreadnought's anchor would recall its escorts while it hunts far from home.
- **Fix.** Say so in §2.9, §2.1 and the DECISIONS line: "children of an all-bespoke encounter get leash / grace / search 0 and return on
  `lose_radius`". Make §4.6 rows 1 / 7 concrete ("returns within 1 s"; "leash 0 for an ambient Carrier's child"). Also state explicitly whether the
  §2.8 "0 / 0 / 0" is the definition's own `track_grace` / `search_seconds`.

**m4 (minor): §4.10 row 2's perceive boundary is inverted (t10; l.848-849 vs §2.13 l.561).**
- The row says "the player at 699 px → still IDLE, at 701 px → FLEE". §2.13 says the drone idles "until the player is within 700".
- **Fix.** 699 px → FLEE, 701 px → IDLE. This has been present since revision 1.

**m5 (minor): t8's sustained-fight row points at §4.6 for the idle-delta trap, but t8's `planSections` omit §4.6 (t8; §4.8 row 11 l.821-822).**
- §4.6 is also the only place that names the alternative: a position-reset tick, `pos = before + velocity * DT`, which is what `test_fighter.gd:57` /
  `test_carrier.gd:118` use.
- That alternative matters. `_fresh_idle_delta()` alone makes a hand-ticked `move_and_slide()` move by ≈ 0, so nothing would move in the 15 s fight
  and the boundary would fail confusingly.
- **Fix.** Add "4.6" to t8's `planSections`, or inline in row 11: "tick each member with the position-reset `_tick` (`before + velocity * DT`)".

**m6 (minor): the OUTSIDE_VIEW fallback loses the semantic direction about 38 % of the time (t7; §2.10 l.452-453).**
- **Why it fires.** In my simulation the exact AHEAD point is rejected mostly by the 1200 px separation from the 16 ambient anchors (≈ 60 % of
  fallbacks) and by the sector edge (≈ 36 %). The fallback then tries 8 bearings in rng order.
- **The effect.** An "ahead" scout or heavy patrol often anchors beside or behind a cruising player. The fight term does not cover that case: the
  player flies away from it, which is risk 11's "exception", but it is not rare.
- **Fix.** Try the 8 fallback bearings in order of angular distance from the requested direction. Ties are broken by the rng, so this stays
  deterministic.
- Optionally add a `test_spawn_placement_hub.gd` row reporting the fallback share over the grid. This is a quality issue, not correctness.

**m7 (minor): the unit leash's `hold_home` is set on bespoke members too (t5; §2.7 l.331 "every member's `anchor_idle`").**
- The convoy's Carrier, IDLE at home, would ignore the player while an escort is LEASHED. That contradicts "bespoke scenes keep their own rules".
- **Fix.** Set `hold_home` only on members whose tether has `leash_radius > 0`. This fits naturally into the B-R3 rewrite.

## Task-decomposition check

- **Headings.** Every `planSections` entry matches a heading (`grep -n '^#' 3-plan.md`: 2.1–2.18, 4.1–4.13, 5–9). The only gap is m5 (t8 lacks
  §4.6).
- **Dependencies.**
  - The order is t1 → t2 → t3 → t5 (+ t4) → t6 → t8 (+ t7) → t9 → t11 (+ t10) / t13 → t14, with t4 → t10 → t12.
  - Every edit to `encounter_director.gd` is serial: t5 → t6 → t8 → t9 → t11.
  - t5 (`sector_hub.gd`) and t7 (`sector_hub.tscn`) share no file.
  - The B-R3 fix lands entirely in t5 (`Encounter.tick`), plus a sentence in t2's §2.3.
- **Complexity.** t8 grew in revision 3 (`spawn_at`, the fight term, two analytic rows and the 15 s fight). It is now at the very top of
  medium / xhigh, but it is still one file pair plus one test file with a clear seam, so it does not need splitting. Other complexities are unchanged
  and reasonable.
- **Gate time.** 10.0 s summed, 232.3 s projected. That is under the 237 s line but at the research's ≈ 10 s gate-room threshold. The per-task
  escalation rule covers an overrun.

---

# Round 4

VERDICT: APPROVED

Reviewed `3-plan.md` revision 4 (commit `60af391`, read as a diff and in full), `tasks.json`, the Ph13 section of `DECISIONS.md` (diff and text),
and the code the revision leans on:
- `global/enemy_ai/anchor_idle.gd` (NOTICING always reaches COMBAT after `notice_time`, which the REENGAGE timing of the new rows relies on).
- `swarm_drone_brain.gd::_tick_anchor_idle` (l.553-581: squad `force_notice()` only from IDLE / RETURNING, `hold_combat` from the squad, RETURNING
  never cuts a BURST).
- `carrier_hangars.gd` (l.248-262: `start_engaged` set, then the orphan emit after `add_child`).
- `health_component.gd:10` (`amount_changed(current_health: int)`).
- `test_fighter.gd:57` (the position-reset `_tick`) and `test_heavy_gunship.gd:1141` (`_fresh_idle_delta`).
- The perceive / lose / idle radii of every dynamic member's config, to recompute the m1 dwell distances.

No production code has changed since round 3; the commits in between touch only the plan files.

## Overall

Revision 4 answers all eight round-3 findings. The B-R3 fix is the right shape.
- **Edge trigger.** `_leashed_last` makes the unit leash an edge. `_leashed_last` is written after the orders, so a member that was ordered home is not
  itself an edge on the next tick.
- **Group answer.** A hit on one member calls `notify_damaged()` on every wired member at that member's own position.
- **`hold_home`.** It is limited to members with `leash_radius > 0`.

I walked the interactions and found no new contradiction:
- **The order of steps inside `Encounter.tick` makes the hand-over work.** Step (1) clears `hold_home` on the first tick no member is LEASHED, before
  step (2)'s unit re-engage. So when a mate inside 0.75 × leash is re-engaged by damage (LEASHED → REENGAGE), a member already home is released and
  `force_notice()`d in the same tick.
- **Several members entering LEASHED on one tick is harmless.** `order_return()` on a member already LEASHED keeps it LEASHED.
- **Damage-driven flapping is unchanged from revision 3.** A player who shoots from just beyond the leash can make a member oscillate between 0.75 ×
  leash and the leash. That loop needs sustained hits and the member fights back throughout. It existed for a single member in revision 3 and is not a
  regression.

The m1 change has one consequence worth knowing, and it is safe:
- **The dwell distances are now** scout 610 + 1200 = **1810**, sniper ambush 850 + 1200 = 2050, heavy patrol 1080 + 1200 = 2280, convoy 1320 + 1200 =
  2520, Salvage 780 + 1200 = 1980 px.
- **For the scout this is below the 2000 px anchor bound,** so the player can already be "beyond reach + view floor" at spawn.
- **That is harmless.** Inbound members are NOTICING / COMBAT, so `engaged()` holds the dwell at 0. A member whose `anchor_idle` is not built yet only
  breaks continuity for one tick. The 30 s dwell needs an unbroken run.

Every listed `planSections` heading exists. The dependency chain and gate-time budget are unchanged (10.0 s, about 232.3 s projected).

The remaining issues are all minor. The implementing agents should note them.

## Round-3 findings

| # | Status | Evidence |
|---|---|---|
| B-R3 | **resolved** | *For every task* l.65-71; §2.3 `order_return()` l.192-194, `notify_damaged()` l.195-197 (a hit on any wired mate); §2.7 `add_member` l.335 (every wired live member, own position) and `tick` step (1) l.340 (`_leashed_last`, orders only on entry, `_leashed_last` written after the orders); §4.2 row 5 l.699-700 (unit: no re-leash inside the leash over 60 ticks); §4.5 row 13 l.771-776 (pair at 0.7 / 0.9 × L, group answer at 0.6, 0.8 boundary, edge); risk 3 l.934-936; DECISIONS leash paragraph; t2 description and AC 4; t5 description and AC 3. |
| m1 | resolved | §2.7 `reach` l.333; §2.12 l.548-554 (dwell against `reach` + 1200, explicitly not the leash); §4.9 row 1 l.876-880 (sniper ambush at reach + 1300 = 2150, inside its ≥ 3425 leash); §8 l.1009; DECISIONS; t9 description and AC 1. |
| m2 | resolved | §4.8 row 10 l.859-863 (`max(3425, farthest placed non-bespoke point + 800)`, 3825–4175; 4175 left to row 6's analytic call); t8 AC 3. Rechecked: with the sniper exactly behind, 1625 + 1400 + 800 = 3825, and 4175 with the × 1.25 jitter collinear. |
| m3 | resolved | *For every task* l.59-61; §2.1 table l.117 and l.124-127; §2.8 l.390-393 (the "0 / 0 / 0" is the definition's own numbers); §2.9 l.429-435; §4.6 row 1 ("RETURNING within 1 s", never SEARCHING / LEASHED) and row 7 (zero tether and not wired for the ambient Carrier's child and a fortress escort; a synthetic AMBIENT carrier with 3600 / 2.0 / 5.0 standing in for the convoy); DECISIONS; t5, t6. One summary line still overclaims (R4-1). |
| m4 | resolved | §4.10 row 2 l.896-897 (699 → FLEE, 701 → IDLE); t10 AC 1. |
| m5 | resolved | §4.8 row 11 l.866-868 inlines `before + velocity * DT` and forbids `_fresh_idle_delta()`; §4.6 l.799-800 says the same; t8 `planSections` now include 4.6, and t8 AC 4 restates it. Verified against `test_fighter.gd:57` and `test_heavy_gunship.gd:1141`. |
| m6 | resolved | §2.10 l.468-471 (0°, ±45°, ±90°, ±135°, 180°; one rng draw per ± pair); §4.7 row 11 l.827-830 plus a reported fallback share; t7 description and AC 1; DECISIONS. A geometry check confirms the row can be built: one other anchor 2000 px ahead blocks the whole ±20° / × 1.25 cone (≤ 836 px away) and leaves ±45° at 1400 px clear (1414 px). |
| m7 | resolved | §2.3 l.200-203; §2.7 `tick` step (1); §4.5 row 4 l.751-752 (a fighter + Carrier stub leaves the Carrier's `hold_home` false); t5 description and AC 2. |

Earlier rounds: no regression. t8 still depends on [t5, t6, t7], t10 on [t4] and t11 on [t9, t10]. Round 1's M3 / M5 / M8 / M9 and round 2's N1–N7 rows are
unchanged.

## New findings

**R4-1 (minor): the owner summary and t6's title say carrier launches and boss escorts "are cleaned up with their encounter", but no hub encounter is
ever cleaned (owner summary l.13; tasks.json t6 title; against §2.12 l.557 and §2.9 l.434-435).**
- The hub's Carrier, Space Fortress and Dreadnought encounters are AMBIENT, and AMBIENT encounters are never cleaned up. Only a dynamic convoy's
  children are ever freed by cleanup.
- A fortress escort dies with the boss's escort container, not with the encounter.
- The owner has twice sent the plan back without notes, so a summary that promises more than the design delivers is worth fixing.
- **Fix.** Reword both to: "they go home when they lose you; a dynamic convoy's launches are cleaned up with it". t14 must not copy the old wording
  into the docs.
- **Tasks:** t6 (title), t14.

**R4-2 (minor): §4.5 row 13 is under-specified in three places (l.771-776; t5 AC 3).**
- **State names are mixed.** "REENGAGE or COMBAT" combines a `Lifecycle` value with a `State` value. `lifecycle()` reports VISIBLE / FAR, never
  COMBAT. Assert either `lifecycle()` ∈ {REENGAGE, VISIBLE, FAR} or `update()` ∈ {NOTICING, COMBAT}.
- **The player's position is not given.** If the player is outside A's `lose_radius`, or inside the 1000 px no-search disc (where there is no grace),
  A can drop to RETURNING within the 60 ticks for reasons unrelated to B-R3. Fix: park the player inside A's `lose_radius` and outside the disc.
- **The `order_return()` spy is awkward to build.** `anchor_idle` is built inside the brain's `_start()` on its first tick, so a spy has to replace a
  live helper. The same property can be asserted from observable state:
  - Re-engage B by a hit while A is still LEASHED.
  - Tick 60 times.
  - B must never be LEASHED again unless it crosses L itself.
  - Keep the spy only if an `AnchorIdle` subclass can be injected cleanly.
- **Tasks:** t5.

**R4-3 (minor): a member held home (`hold_home`) and under fire still does not answer until a leashed mate is within 0.75 × leash (§2.3 l.203; §2.7
l.340).**
- **Why it stays IDLE.** IDLE ignores `notify_damaged()`, and `hold_home` blocks perceive and `force_notice()`. The group answer reaches a LEASHED mate
  only inside its own 0.75 × leash.
- **How long the gap lasts.** From the moment the mate crosses the leash until it is back inside 0.75 × leash. That is 450–750 px for an ambient leash
  (1800–3000) and about 690–1045 px for a dynamic one: roughly 1.5–3.5 s at return speed. It then closes in a single tick through step (1) → step (2).
- **This is the bounded remnant of B-R3,** not a defect.
- **Fix.** Record it in risk 3 and DECISIONS. Optionally pin it with a §4.5 row: the home member is shot while its mate is at 0.9 × L and stays IDLE;
  the first hit after the mate passes 0.75 × L lifts both in the same tick.
- **Tasks:** t5, t14.

**R4-4 (minor): t9's `planSections` (`2.7`, `2.9`, `2.12`, `4.9`) omit §2.11 (tasks.json t9).**
- §4.9 row 1 spawns a `sniper_ambush` through `spawn_at()` and uses its ≥ 3425 leash. §2.12 / row 2 "release the budget" of §2.11's caps.
- All of that code exists once t8 lands, so this is the same situation as round 2's t11 / §2.13 note.
- **Fix.** Add "2.11" to t9's `planSections`, or add a one-line pointer in its description.
- **Tasks:** t9.

**R4-5 (minor, wording): the Salvage Drone's warp-out is a non-death removal that §2.12 and DECISIONS do not except (§2.12 l.546; DECISIONS
"Encounter ownership" paragraph; §2.13 l.586 and l.590-591).**
- §2.12 says the dwell cleanup is "the **only** non-death removal path for an Open Space enemy". DECISIONS adds "nothing is ever freed by camera,
  screen or distance".
- But the Salvage Drone frees itself on GONE: after its escape telegraph, or after `idle_life` once it is beyond 1200 px of the player.
- That behaviour is the spec's own mechanic (IDEAS §2: a reward object that "escapes") and is correct. The t13 sweep does not trip on it (it looks for
  camera tokens, not distance).
- The problem is the sentence. A later phase reading "the only removal path" literally will be misled.
- **Fix.** In the as-built docs, add: "except the Salvage Drone's own warp-out (a reward object, never in view when idle)".
- **Tasks:** t14 (and t11 if it touches the §2.12 wording).

## Task decomposition check

- **Headings.** Every `planSections` entry matches a heading (`grep -n '^#' 3-plan.md`: Summary, For every task, 1, 2.1–2.18, 3, 4.1–4.13, 5–9). t8
  now has 4.6 (m5). The only gap is R4-4 (t9 lacks 2.11), which a pointer covers.
- **Dependencies.**
  - The order is t1 → t2 → t3 → t5 (+ t4) → t6 → t8 (+ t7) → t9 → t11 (+ t10) / t13 → t14, with t4 → t10 → t12.
  - `encounter_director.gd` is edited serially: t5 → t6 → t8 → t9 → t11. `test_encounter_dynamic.gd` is t8's and then t11's.
  - t10 runs in parallel with t5–t9 and shares no file with them. It touches the roster gates and `test_base_enemy.gd`; t4 created
    `test_threat_cost.gd`'s salvage allowlist ahead of it.
  - The B-R3 fix lands in t5 (`Encounter.tick`, the damage handler) with t2's `AnchorIdle` contract. It needs no new edge.
- **Complexity and effort.**
  - t5 is large, with no effort set, and absorbs row 13 within its 1.5 s allotment. That is reasonable: the edge trigger is about 10 lines plus one
    row.
  - t8 is medium / xhigh and still at the top of medium, unchanged since round 3.
  - The other complexities are unchanged and reasonable. The tasks carry no `model` field, consistent with earlier epics' `tasks.json`.
- **Gate time.** The allotments are unchanged at 10.0 s, about 232.3 s projected, under the 237 s line. The per-task escalation rule covers an
  overrun.
- **Owner-facing consistency.**
  - Apart from R4-1, the summary matches the design. The "Left out" list matches §2.17 / §6.
  - The scope has not grown: the group answer is still `notify_damaged()`. §2.17 keeps `ALLY_DAMAGED` and other squad messages for Ph14, and DECISIONS
    records the group answer so Ph14 builds on it rather than duplicating it.

VERDICT: CHANGES_REQUESTED

Review of `3-plan.md` (t5) against the approved epic plan `docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md` ("For every task", §2.3, §2.6–§2.9, §4.5) and the
code as it stands. The design follows the epic closely, all three judgement calls hold up against the code, and the unedited hub patrol test is safe. Four
small, concrete gaps remain. One of them (finding 2) is a row that cannot fail, which is an explicit reject-or-change trigger. None needs a new design. Fix
them in the plan text and this can go straight to implementation.

## Required changes

1. **Radius reads should take the config first, not the brain export.**
   (`3-plan.md` line 25–26; `assault/scenes/enemies/swarm_drone/swarm_drone.gd:80-83`; `assault/scenes/enemies/razor_drone/razor_drone.gd:82-87`;
   `swarm_drone_config.tres:37-40`; `razor_drone_config.tres:40-45`.)
   The plan says a radius "is read from the brain's export when the brain has the property … else from `config`". At runtime the swarm and razor roots copy
   `cfg.perceive_radius` / `lose_radius` / `idle_radius` into the brain in `_ready()`, so the **config wins**. `EncounterCatalog` reads off-tree and never runs
   `_ready()`. A brain-first read therefore returns the script defaults (`swarm_drone_brain.gd:131-134`, `razor_drone_brain.gd:137-142`). Today these happen
   to equal the `.tres` values. A retuned `.tres` would silently feed a stale value into `leash_for()`, `reach_of()` and `max_lose_of()`. Both configs carry
   all three fields, so read `config` first and fall back to the brain export only when the config lacks the field. That matches the CLAUDE.md
   "config-driven enemies, the `.tres` wins" rule, and the epic's "or the brain's export where the family keeps it there" reads fine as the fallback. Add
   one unit row: `leash_for([swarm])` equals `clamp(SWARM_CONFIG.lose_radius + 800, 1800, 3000)`, read from the `.tres`.

2. **Row 8 (Assault inertness) cannot fail as written.**
   (`3-plan.md` line 98; epic §4.5 row 8; `twin_laser_drone_brain.gd:147`, and the same `budget.active` guard in every brain.)
   Under `HARNESS.assault()` every brain's `EngagementBudget` is active, so no brain ever builds an `AnchorIdle`. Every `Encounter.tick()` step is then a
   null-skipped no-op, and live members keep the status ACTIVE. "Ticks 100 times and touches nothing" therefore passes on a build with no
   `EnemyWorld.arena()` early return. Give the row a state that `Encounter.tick()` *would* change, plus an Open Space control. For example: an encounter whose
   combat members are all freed goes CLEARED after one Open Space director tick but stays ACTIVE after 100 Assault ticks. Spy idles injected by hand work too
   (the B-R3 spy, with `order_return()` count 0 in Assault and >0 in the Open Space control).

3. **Row 11's "gunship part" must name the vent, and needs a control.**
   (`assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn:262-270` and `:288-296`; `global/components/enemy_module.gd:70`;
   `global/components/modular_hull.gd:106-111`.)
   Only `Modules/VentPort` and `Modules/VentStarboard` have `hull_share = 1.0`. Every other gunship part keeps the 0.0 default, so its hits never reach the
   root `Health`. Both vents are `starts_vulnerable = false`, and a locked part ignores every damage. The row must therefore open a vent
   (`set_vulnerable(true)`) and hit it through its `HurtBox.received_damage`. Otherwise an implementer who hits a battery sees a red row and may "fix" it by
   wiring part signals, which breaks the epic's "root `Health` only" rule. Add the control: a hit on a battery (`hull_share` 0) does **not** re-engage. That
   proves the wiring listens to the root `Health` and nothing else.

4. **Specify tick order and the initial `last_lifecycle`. Row 4 must assert frame 0 itself.**
   (`3-plan.md` lines 58–59, 74–76, 95; epic §4.5 row 4 "false on frame 0".)
   (a) Unit re-engage ("same director tick") and judgement 2 both assume that members tick before the director. On real physics this holds: the director is
   appended to the hub after `EnemyContainer` in `_ready()`, and nothing in `assault/`, `global/` or `open_space/` sets `process_physics_priority`. State that
   dependency in the plan, and have every hand-ticked row tick members first, then `director.tick()`. Otherwise a manual first director tick would see
   null-idle swarm / razor members 1300 px from a player at the origin (`sector_hub.tscn:147`, `PlayerShip` at (0, 0)) and report `engaged()` true.
   (b) Define what `last_lifecycle` holds for a member whose `anchor_idle` is still null. Either it is recorded as IDLE, so a member that notices on its first
   tick pulls its mates in, or as "none", so it does not. Pick one, log it and pin it.
   (c) The test plan says "engaged false after the first tick". The epic row also requires `false` on frame 0, before any tick. Assert both.

## Judgement calls (evaluated against the code)

5. **"Unit re-engage skips bespoke members": the stated reason is true, so accept it, but log its wider effect.**
   (`assault/scenes/enemies/twin_laser_drone/twin_laser_drone_brain.gd:74-78`, `:142-150`; `global/enemy_ai/anchor_idle.gd` `force_notice()` / `lifecycle()`.)
   - Both drones of an uncontrolled hub pair build an `AnchorIdle` in `_setup()` (lines 147–150: not `budget.active`, not `start_engaged`, `pair.controller == null`).
   - Only `pair.leader()` calls `_tick_anchor_idle()` (lines 74–78), so the follower's idle is never updated.
   - `force_notice()` on that idle moves IDLE → NOTICING (`_enter_noticing(false)`), and nothing ever advances it. `lifecycle()` then returns NOTICING
     forever and `engaged()` sticks at true.
   - It *would* happen: the leader's own IDLE → NOTICING is exactly the trigger that would force-notice the follower, the only other member of `twin_pair`.

   The skip is broader than the defect, though. It also exempts the Carrier, Space Fortress and Dreadnought, whose idles their brains *do* tick, from being
   pulled in by a non-bespoke mate. In t5 that has no effect: the ambient boss encounters hold only adopted, `start_engaged` children. It does change t8's
   convoy: an escort that notices the player no longer wakes the convoy's Carrier, which now notices only on its own 1100 px perceive. That is defensible
   ("bespoke members are untouched by the encounter", consistent with the leash, hold and wiring guards), but the DECISIONS line must state the convoy
   consequence so t8 does not assume the epic's literal rule. The alternative is to narrow the skip to the twin follower (`pair.leader() != actor`, duck-typed).
   Either is acceptable once logged.

6. **"`engaged()` before any tick": necessary and sound.** With the epic's literal rule (null idle within 1500 px counts as engaged), frame 0 in the hub
   reports `true`: the swarm (0, 1300) and razor (0, −1300) anchors lie within 1500 px of `PlayerShip` at the origin, and every idle is still null. That
   contradicts the epic's own §4.5 row 4. Using the player as last seen by `tick()` resolves the contradiction cleanly. See finding 4(a) for the ordering it
   relies on.

7. **`Encounter.no_search_center` carrying the origin: fine.** The §2.7 `tether_for()` signature has no origin, and the encounter is the natural carrier.

## Checked and fine (no change needed)

8. **Hub patrol test unedited** (`tests/integration/test_sector_hub_patrol.gd`):
   - Draw order and container order are preserved. The swarm → … → dreadnought sequence is `add_child`ed in the same order. The twin spawner is seeded,
     added, then `spawn_pair()` adds A and B after it (`twin_laser_pair_spawn.gd:38-58`). `_brain_seeds()` (`:588-594`) and `_expected_seeds()` (`:635-650`)
     therefore read the same 23 values.
   - The director is a hub child, so `_live_children(container) == 23` (`:1089`, `:1966`) is unaffected.
   - The `child_entered_tree` `start_engaged` hook in `_spawn_hub` (`:378-383`) still fires before the first tick.
   - The real-physics rows (the mine layer at `:788-819`, the corvette at `:824-849`) use `engage_new`. Those brains build no idle, so the ticking director
     null-skips everything.
   - The hand-ticked Carrier row (`:1946-1962`) gets the all-default tether. `return_home()` with `slot_count` 1 arrives at `idle.anchor`, which equals
     `patrol_anchor` (DECISIONS t2). Its launched escorts emit `enemy_spawned_orphan` outside a capture and are ignored.
   - The frame-0 row (`:653-713`) hand-ticks once with no frame awaited. Tethers do not change IDLE's perceive rule while `hold_home` is false.
9. **Roster row:** `_patrol_groups()` (`:883-915`) has exactly 17 keys. Loading the GutTest script and calling a helper has a working precedent
   (`test_emp_zone.gd:108-114`, `script.new()` … `free()`).
10. **Single writer:** the plan writes only `global_position` before `add_child()`, brain fields (`rng_seed`, `patrol_anchor`, `tether`) before the first
    tick, `hold_home`, and `AnchorIdle` methods. That is consistent with the epic and `test_enemy_mover_single_writer.gd`.
11. **Damage wiring:** `Health.amount_changed(current_health: int)` fires on every `set_health()`, no-ops included (`health_component.gd:4-10, 51-53`), so
    the plan's last-value / decrease-only handler is the right shape. `ModularHull._on_module_damaged` forwards to the root `Health` (`modular_hull.gd:106-111`).
    `notify_damaged()` acts only from `State.RETURNING` (which covers SEARCHING and LEASHED) inside 0.75 × leash (`anchor_idle.gd`), which matches the B-R3
    rows.
12. **B-R3 (row 13):**
    - The edge trigger, the "after the orders" refresh of `_leashed_last` and the spy count match epic §2.7 and §4.5 row 13.
    - REENGAGE at 0.7 L keeps COMBAT for 60 ticks inside the 2.0 s track grace.
    - B at 0.9 L is refused by `notify_damaged()` and is not calm, so `force_notice()` leaves it alone.
    - Implementation note: the spy is an inner `class SpyIdle extends AnchorIdle` installed into `brain.anchor_idle` after the first tick, with
      `apply_tether()` re-applied.
13. **`leash_for_placement()` unit rows:** each term wins, def 0 returns 0, empty points returns def, and the 4500 cap binds. That covers the acceptance
    criterion.

## Minor (fix while implementing; not blocking)

14. Say where `_had_combat` is set, presumably in `add_member()` for a member with `counts_toward_wave_clear` true, and that `Encounter.reach` is computed in
    `_init()` through `reach_of()` (the field is listed but never assigned in the plan).
15. The new files must not contain the retired hub drone's class or file name, which `test_sector_hub_patrol.gd:320` sweeps for. Keep the scene preloads
    in `EncounterCatalog`, not in `EncounterDirector`. t6 makes `carrier_hangars.gd` / `laser_tender.gd` name `EncounterDirector.LAUNCHED_BY_META`, and a
    director that preloads `carrier.tscn` would close a load cycle.

# Round 2

VERDICT: APPROVED

I re-checked the revised `3-plan.md` against the round-1 findings, the epic plan (`docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md`: "For every task",
§2.3, §2.6–§2.9, §4.5) and the code. All four required findings are fixed in the plan text. The finding-5 judgement call is resolved by the narrower
option. No new blocking issue turned up. The notes at the end are non-blocking and can be handled during implementation.

## Round-1 required findings: addressed

1. **Radii are read config-first.** (`3-plan.md:25-28`.) The plan now reads `config` first and the brain export only as a fallback, with a missing field
   reading 0.
   - Every plain-shape family's config class carries all three fields: `mine_layer_config.gd:55-60`, `bomber_config.gd:131-136`, `sniper_config.gd:109-114`,
     `ram_corvette_config.gd:82-87`, and the `.tres` values for the rest.
   - The swarm root copies `cfg.*` into the brain in `_ready()` (`swarm_drone.gd:80-84`), so a config-first read matches runtime.
   - See note A on whether the promised unit row can fail.
2. **Row 8 can now fail.** (`3-plan.md:105-107`.) The row now has a state change plus a control: an encounter whose only combat member is freed goes CLEARED
   after one Open Space tick but stays ACTIVE after 100 Assault ticks.
   - A build without the `EnemyWorld.arena()` early return (`enemy_world.gd:20`) turns that row red.
   - The hand-leashed stub that gets no `hold_home` adds a second witness.
3. **Row 11 names the vent and has a control.** (`3-plan.md:107-109`.)
   - `VentPort` / `VentStarboard` are the only parts with `hull_share = 1.0` and `starts_vulnerable = false` (`heavy_gunship.tscn:268-269`, `:294-295`).
     The row opens one with `set_vulnerable(true)`.
   - `ModularHull._on_module_damaged` forwards only when `hull_share > 0` (`modular_hull.gd:106-111`), so the battery control (hull share 0, no re-engage)
     proves the wiring listens to the root `Health` alone.
4. **Tick order, the initial lifecycle and frame 0 are specified.** (`3-plan.md:69-74`, `:103`.)
   - (a) Members tick first: on real physics because the director is the hub's last child (no `process_physics_priority` anywhere in `assault/`, `global/`,
     `open_space/`), and by explicit order in hand-ticked rows.
   - (b) A null idle records `last_lifecycle = -1`. It is never a trigger, never calm, and its first observed lifecycle only seeds the record.
   - (c) Row 4 asserts `engaged()` false on frame 0 itself and again after the first member + director tick.

## Judgement calls

5. **Unit re-engage exempts only the twin drones** (`3-plan.md:77-81`, `UNIT_NOTICE_EXEMPT_SCENES`). This is the narrower of the two options round 1 offered,
   and it is correct against the code:
   - Only the pair leader calls `_tick_anchor_idle()` (`twin_laser_drone_brain.gd:72-78`).
   - The follower still builds an idle (`:147-150`), so `force_notice()` would strand it in NOTICING (`anchor_idle.gd:117-124`, `:176-188`).
   - Carrier, Fortress and Dreadnought tick their own idles, so they stay eligible. The plan records the t8 convoy consequence (an escort that notices wakes the
     Carrier).
6. **Judgement 2** (`engaged()` before any tick) and **judgement 3** (`no_search_center` on the encounter) are unchanged and still sound.

## Re-verified

- **The hub test stays green unedited.**
  - The t3 rule "`start_engaged` and a tether build an idle and `force_combat()`" applies only to swarm, fighter and gatling
    (`fighter_brain.gd:454-457`, and the same line in `swarm_drone_brain.gd:258` and `gatling_interceptor_brain.gd:273`).
  - The hub rows that set `engage_new` (`test_sector_hub_patrol.gd:788`, `:824`, `:856`) tick only a mine layer, a corvette or a support ship. All three
    still skip the idle under `start_engaged` (`mine_layer_brain.gd:396`, `missile_corvette_brain.gd:228`, `support_ship_brain.gd:233`).
  - Every other container child has physics switched off (`:394-395`), so a director that ticks on real physics sees null idles and skips them.
- **Seeds and container order** follow the §2.8 table and `sector_hub.gd:113-145`. The twin spawner is seeded and added, then `spawn_pair()` emits
  `enemy_spawned_orphan` after both drones are added (`twin_laser_pair_spawn.gd:52-56`). Capture route 1 therefore sees both drones inside
  `_with_capture()`.
- **Damage wiring:** `amount_changed` fires on every `set_health()` (`health_component.gd:4-10`, `:51-53`), so the last-value / decrease-only handler is the
  right shape. `BaseEnemy.health` is `@onready` (`base_enemy.gd:9`) and `add_member` runs after `add_child`, so it resolves. `counts_toward_wave_clear` is
  set from config in `_ready()` (`base_enemy.gd:108`), which is before `add_member` reads it for `_had_combat`.
- **B-R3 (row 13)** still holds against the code:
  - `notify_damaged()` acts from LEASHED, whose internal state is RETURNING (`anchor_idle.gd:157-164`), only inside 0.75 × leash.
  - `force_notice()` is a no-op while LEASHED (`:118`), so B is untouched at 0.9 L.
  - `order_return()` fires only on a new LEASHED entry, which is what the spy counts.
- **All 17 brains name the helper `anchor_idle`** (grep of `var anchor_idle` over `*_brain.gd`: 17 hits).

## Non-blocking notes (fix while implementing)

A. **The config-read unit row cannot fail as written.** (`3-plan.md:28`; `swarm_drone_brain.gd:131-134` vs `swarm_drone_config.tres`.) The swarm brain's
   script defaults (380 / 620 / 140) equal its `.tres` today, so `leash_for([swarm]) == clamp(SWARM_CONFIG.lose_radius + 800, 1800, 3000)` passes on a
   brain-first read too. Keep the row as documentation, or make it discriminate. One way: pack a fixture scene at runtime whose `config` is a duplicate with a
   different `lose_radius`. If you do that, the `resource_path` cache must not key on an empty path: skip caching when `resource_path` is empty.
B. **Name the Row 8 seam.** Say how a director under `HARNESS.assault()` gets an encounter. For example, `setup()` then `spawn_ambient([a one-entry
   definition], seed)` with a real fighter that is then freed. Do not append to the array `encounters()` returns.
C. **Assert `encounter_of()` explicitly.** It is in the acceptance criteria and t6 routes 2–3 depend on it, but no row names it. Add it to row 2/3:
   - each twin drone maps to `twin_pair`;
   - a fighter maps to `fighters`;
   - a `HubDefenseSite` member and a freed node map to `null`.
D. **Write `last_lifecycle = -1` on every refresh where the idle is null, not only "still null".** (`3-plan.md:71-73`.) The Carrier nulls its idle in
   PANIC and the Dreadnought in HUNT (epic "For every task", damage wiring). A rebuilt idle should re-seed, not be compared with a stale value.
E. **Fix the stale line in `1-context.md`.** Line 35 still says the swarm / razor radii live on the brain export. The plan supersedes it; update it so a
   later reader is not misled.
F. **Round-1 note 15 still applies.** The retired hub drone's name must not appear in the new files (`test_sector_hub_patrol.gd:346` sweeps for it). Keep
   the scene preloads in `EncounterCatalog` (as `3-plan.md:22` now says) and out of `EncounterDirector`. Run `scripts/check-test-leaks.sh` once, because
   the catalog adds a `static var` cache. Store only numbers in it, never nodes.

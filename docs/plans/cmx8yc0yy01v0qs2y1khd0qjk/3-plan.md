# t5 — the hub's patrols are owned by encounters run by an encounter director

The epic plan (`docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md` §2.6–§2.9, §4.5) is approved and is the design. This file
is the task-level build plan: concrete shapes, the order of work, and the few judgement calls the epic plan leaves open.

## Problem
The hub's 17 ambient groups are placed straight from `SectorHub` with no owner: a fighter pair that chases the player across
the sector never gives up as a group, a searching mate is not pulled back in when its partner engages, and nothing can
budget, clear or clean them. After this task the same ships sit on the same anchors with the same seeds, but each group is an
`Encounter`: members leash home together, wait for each other at home, answer a hit on any of them together, and re-engage
together.

## Design

### Files (all new under `open_space/systems/encounters/` except the hub)
- `encounter_entry.gd` — `class_name EncounterEntry extends RefCounted`: `scene`, `count = 1`, `squad = &""`,
  `relative_to = SpawnPlacement.RelativeTo.ANCHOR`, `distance = 0.0`, `spread_deg = 30.0`, `order = -1`; `_init(p_scene, p_count, p_squad, p_order)`.
- `encounter_definition.gd` — `class_name EncounterDefinition extends RefCounted`: `enum Kind { AMBIENT, DYNAMIC, EVENT }`, the §2.7
  fields (`id, kind, entries, anchor, anchor_rule, anchor_distance, anchor_spread_deg = 40, leash_radius, track_grace,
  search_seconds, respawn_seconds, weight, engage_on_spawn`), `threat()`, `member_count()` (sum of counts; a
  `TwinLaserPairSpawn` entry counts 2), `scenes() -> Array[PackedScene]`.
- `encounter_catalog.gd` — `class_name EncounterCatalog extends RefCounted`, static only: scene preloads (moved from the hub),
  `BESPOKE_SCENES`, `TYPE_CAPS`, `is_bespoke(path)`, `threat_of(scene)`, `reach_of(scene)`, `lose_of(scene)`, `max_lose_of(scenes)`,
  `leash_for(scenes)`, `tether_for(path, enc, slot_index, slot_count)`, `hub_ambient(hub)`. Off-tree reads instantiate once,
  read, `free()`, and cache by `resource_path` in a `static var` Dictionary. A radius is read from `config` first (the off-tree
  instance never runs `_ready()`, so the swarm / razor brain exports would still hold script defaults rather than the `.tres`
  values) and from the brain's export only when the config lacks the field; a missing field reads 0 (review round 1, finding 1;
  a unit row pins a config read). A `TwinLaserPairSpawn` reads its `drone_scene` (threat × 2).
- `encounter.gd` — `class_name Encounter extends RefCounted`: `enum Status { ACTIVE, CLEARED, CLEANED, ENDED }`, constants
  `LEASH_SPAWN_MARGIN 800`, `LEASH_FIGHT_MARGIN 300`, `DYNAMIC_LEASH_MAX 4500`, `ENGAGED_NO_IDLE_RANGE 1500`; `definition`, `anchor`,
  `status`, `leash_radius`, `reach`, `no_search_center`; `_init(def, p_anchor)` (AMBIENT: `leash_radius = def.leash_radius`);
  static `leash_for_placement()`; `add_member()`, `has_member()`, `tether_of()`, `live_members()`, `combat_alive()`, `engaged()`,
  `threat()`, `tick(delta, player)`, `cleanup()`. Per member it keeps a record `{node, tether, bespoke, adopted, wired, last_health,
  last_lifecycle}` keyed by instance id, plus `_leashed_last: Dictionary` (ids) and `_had_combat`.
- `encounter_director.gd` — `class_name EncounterDirector extends Node`: exports `manual_tick`, `dynamic_enabled`, `encounter_seed`;
  `setup(container, reward_parent, origin)`, `spawn_ambient(defs, patrol_seed)`, `tick(delta)`, `encounters()`, `encounter_of(node)`,
  private `_capturing`, `_with_capture(enc, spawn: Callable)`, `_on_orphan(enemy)`, `_adopt(enemy, enc)`; disconnects in `_exit_tree()`.
  `try_spawn` / `spawn_at` are t8's and are not added here.
- `open_space/scenes/levels/sector_hub.gd` — keeps every export; adds `encounter_seed`, `dynamic_encounters`; `_ready()` builds the
  director (child of the hub, name `EncounterDirector`), `setup($EnemyContainer, self)`, then `_spawn_patrol()` =
  `director.spawn_ambient(EncounterCatalog.hub_ambient(self), patrol_seed)`. The per-group `_spawn_*` methods and preloads go; the
  ring/anchor helpers stay only if still used (the anchor math moves to the catalog, reading the hub's exports through `get()`). The
  header keeps the placement history.

### `spawn_ambient()` (reproduces the hub exactly)
Build one `Encounter` per definition first (in list order, so `encounters()` lists them in §2.8 order: swarm, razor, fighters,
gatlings, sniper, bomber, ram_support, missile_corvette, mine_layer, laser_tender, twin_pair, hacker, heavy_gunship, carrier,
space_fortress, dreadnought = 16). Then visit every `(def, entry)` pair sorted by `entry.order`; per entry one `SquadController`
per squad key per encounter; per ship: instantiate → `global_position = anchor` → if it has a `Brain`: `rng_seed = _next_seed(rng)`,
`patrol_anchor`, `tether = tether_for(path, enc, slot, def.member_count())` → `squad` → `container.add_child` → `add_member`. A
`TwinLaserPairSpawn` takes `rng_seed` on the spawner, `add_child`, then `_with_capture(enc, spawner.spawn_pair)`; the drones arrive
through `_on_orphan` → `_adopt` (`patrol_anchor` = anchor, `tether_for(path, enc, 0, 1)` with `engage_on_spawn` false, adopted).
The spawner itself is never a member.

### `Encounter.tick(delta, player)` — exactly §2.7's three steps
1. Unit leash (edge-triggered): `entered` = live members `is_leashed()` whose id is not in `_leashed_last`; if any, `order_return()`
   on every other live member with `tether.leash_radius > 0` and a non-null idle. `any_leashed` → `hold_home = true` on every member
   with `tether.leash_radius > 0`, else `false` on them. `_leashed_last` = the ids leashed after the orders.
2. Unit re-engage: a member whose `last_lifecycle` was IDLE / RETURNING / SEARCHING / LEASHED and whose lifecycle is now NOTICING /
   REENGAGE → `force_notice()` on every other calm (IDLE / RETURNING / SEARCHING) member. Then refresh every `last_lifecycle`.
3. Status: ACTIVE with `_had_combat` and `combat_alive() == 0` → CLEARED; EVENT with no live member → ENDED.

### Damage wiring
`add_member` connects `Health.amount_changed` (bound with the member's id) only when `tether.leash_radius > 0 or
tether.search_seconds > 0`. The handler compares with the record's `last_health` (seeded from `current_health` at connection),
stores the new value, and on a decrease calls `notify_damaged(own position)` on every wired live member's current
`brain.get("anchor_idle")` (null skipped).

### Tick order and starting state
Members tick before the director: on real physics the director is the hub's last child (added in `_ready()` after
`EnemyContainer`) and nothing sets a physics priority; hand-ticked rows tick every member, then `director.tick()`. A member
whose `anchor_idle` is still null has `last_lifecycle = -1` (unknown): it is never a re-engage trigger and never calm, and its
first observed lifecycle just seeds the record. `_had_combat` is set in `add_member()` when the member's
`counts_toward_wave_clear` is true; `reach` is computed in `_init()` from the definition's scenes.

### Judgement calls (logged in DECISIONS.md under Phase 13)
1. **Unit re-engage skips Twin-Laser Drones** (`EncounterCatalog.UNIT_NOTICE_EXEMPT_SCENES`). §2.7 says "every other calm
   member". Both twin drones build an `AnchorIdle` but only the pair's leader ever updates its own; a `force_notice()` on the
   follower would leave it in NOTICING for good, so `engaged()` would stick true (and the leader noticing is exactly the trigger).
   The skip is narrowed to the twin drone scene (review round 1): a bespoke Carrier, Fortress or Dreadnought updates its own idle
   and is still pulled in by a noticing mate (t8's convoy: an escort that notices wakes the Carrier).
2. **`engaged()` before any tick:** a member with no `anchor_idle` counts as engaged within 1500 px of the player *as last seen by
   `tick()`*; before the first tick there is no player and it does not count (so the frame-0 row is about the state, not about
   spawning 1300 px from the origin).
3. **`Encounter.no_search_center`** carries the director's origin into `tether_for()` (the signature in §2.7 has no origin).

## Build sequence
1. `EncounterEntry`, `EncounterDefinition`, `EncounterCatalog` (static reads, `tether_for`, `hub_ambient`) + `tests/unit/test_encounter.gd`
   rows: `leash_for_placement` (each term wins, 0 def leash → 0, empty points → def, 4500 cap), `leash_for` (bespoke-only → 0, clamp
   1800 / 3000), `tether_for` bespoke default vs plain, `threat_of` twin spawn = 2 × drone.
2. `Encounter` (registry, tick, wiring, cleanup) + its unit rows on stub members where no brain is needed.
3. `EncounterDirector` (`setup`, `spawn_ambient`, capture route 1, `tick`, Assault no-op).
4. Migrate `SectorHub`; run `test_sector_hub_patrol.gd` unedited.
5. `tests/integration/test_encounter_director.gd`: §4.5 rows 2–8, 10–13.
6. Gate time before/after for the hub file and the two new files; `bash /agent/verify.sh`; DECISIONS line; docs skill (structural change).

## Test plan
`tests/unit/test_encounter.gd` — `leash_for_placement` four cases + cap boundary; `leash_for` values; `tether_for`; `threat_of`.
`tests/integration/test_encounter_director.gd` — §4.5:
- row 2/3/12: one hub → 16 encounters, ids, member counts (swarm 4, razor 1, fighters 2, gatlings 2, ram_support 2, twin_pair 2 adopted, …), anchors
  equal the hub's ring/bearing anchors, one shared `SquadController` per squad, tethers non-null, `patrol_anchor` = anchor, distinct slots,
  bespoke tethers field-equal to `EncounterTether.new()`.
- row 4: `engaged()` false on frame 0 itself (no tick yet) and after the first member + director tick; Ram → Support same director tick; unit leash with no flap over 400 ticks; home hold trace;
  fighter + Carrier stub keeps the Carrier's `hold_home` false.
- row 5 cleanup; row 6 CLEARED with a `counts_toward_wave_clear = false` stub; row 7 two hubs same seed / encounter_seed no effect; row 8 Assault
  inert: an encounter whose only combat member is freed goes CLEARED after one Open Space `tick()` (control) but stays ACTIVE after 100
  Assault ticks, and a stub member with a hand-set LEASHED idle gets no `hold_home`; row 10 roster completeness + synthetic 18th boundary; row 11 damage wiring (decrease, heal, no-op, a Heavy Gunship vent part opened with
  `set_vulnerable(true)` and hit (vents forward `hull_share` to the root `Health`) re-engages, a hit on a battery part with no hull
  share is a control that does not, null idle, bespoke unconnected); row 13 B-R3 with an `AnchorIdle` subclass spy counting `order_return()`.
Boundaries: the 4500 cap, the 0.8 × L hit, the synthetic 18th anchor, the heal.

## Risks
- The director ticks on real physics inside `test_sector_hub_patrol.gd`'s bare hub; unit re-engage / leash could change a real-physics row.
  Mitigation: run that file unedited after step 4; any failure is a stop-and-think, never an assertion edit.
- Off-tree instantiation of the Carrier / Fortress / Dreadnought for `reach_of` / `threat_of` costs time: cached once per scene per run.
- `hold_home` must never be written on a bespoke member (m7) — guarded by `tether.leash_radius > 0`, the row proves it.

## Out of scope
Routes 2–4 of child capture (t6), `try_spawn` / `spawn_at` / budgets / dynamic encounters (t8), cleanup dwell and respawn (t9), Salvage (t10–t12),
`hub_dynamic()`, `salvage_event()`.

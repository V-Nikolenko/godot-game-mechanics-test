# Turret Group — turrets placed together, with one power source

**Role:** A coordinator that places a small group of turrets (2–4) and a power source with overlapping fire lanes, staggers their warnings so the
crossfire stays readable, and shuts every turret down the moment the power source dies. A jamming tower linked to the group makes its guns fire
faster; destroying that tower stuns them.
**Fantasy / threat:** A defended position: guns whose lanes cross, wired to a reactor. Fight through the crossfire, or find the lane to the reactor
and switch the whole position off.

> **Build state (Phase 8, t9 + t9s + t18 + t19; Phase 20 t3: the hub's jammer link and the `jammed_pair` preset).** `TurretGroup`, `TurretGroupSlot`, the `assault_pair` preset and `WaveBuilder.turret_group()`; the shield generator
> (t9s, [ENEMY.md](../../enemies/shield_generator/ENEMY.md)) is a member that wraps the others in bubbles; the hub's defended derelict site, `hub_defense_site.tscn`
> (t18, placed under `sector_hub.tscn`'s `EnemyContainer`). Level 1 (t19) places the `assault_pair` group `.at(64, -220)` in Deep Space's 3.0 s wave. Plan: `docs/plans/cmug23ona0015m52w4t1m73bc/3-plan.md` §2.10; task plan
> `docs/plans/cmvqw0vnl0183qs2xbphzonu7/3-plan.md`.

---

## What it is

- **`TurretGroup extends Node2D`** (`turret_group.gd`) — **a coordinator, not a parent.** It is never in `enemies`, has no `died` signal and is never
  scored (`counts_toward_wave_clear` / `counts_as_escape` false, `score_value` 0); `is_laser_blocking()` false. It does not drift; its members do.
- **`TurretGroupSlot extends Marker2D`** (`turret_group_slot.gd`): `member_scene`, `variant` (−1 keeps the member's own; ≥ 0 sets a turret's first-mount
  weapon), `rest_bearing_deg` (NAN keeps the member's own; else a turret's `rest_bearing_override`).

## Behaviour

- **Spawn.** `_ready()` queues a deferred `spawn_members()` (a wave may spawn the group inside a physics flush). For each slot it instantiates the
  member at the slot's world position, copies `variant` / `rest_bearing_deg`, turns off a member's own `world_anchored_x`, calls
  `set_turret_group(self)` — all before `add_child` — then adds it to the group's **own parent** (the enemy container), registers a
  `provides_power()` member as a provider and announces it with `EventBus.enemy_spawned_orphan` (so `ScoreTracker` scores it). Members join
  `owner_group` (`&"turret_group_<id>"`), which every beam and ring of the group exempts. `spawn_members()` is public and idempotent (hand-ticked tests
  call it).
- **Members leave** on `tree_exiting` (`member_left(member)`); the group frees itself the frame its last member leaves. `members()` lists the live ones.
- **World-anchored x (Assault).** With `world_anchored_x` (default true) and an arena, `_ready()` subtracts the camera's horizontal pan
  (`EnemyWorld.view_rect()` centre − `EnemyWorld.projectile_world_rect()` centre) from x before spawning, so `.at(x, y)` lands at world `640 + 2·x`
  whatever the player did. y stays camera-relative. Open Space: untouched.
- **Power.** `add_power_provider(node)` takes any node with `provides_power()` and `died`. Powered while any provider lives, or
  always with none. On the last provider's `died`, in that same call: `set_powered(false)` on every live member, then `power_changed(false)` once.
  Never reversed in this phase; a provider that leaves without dying is only forgotten.
- **Stagger.** `request_telegraph(member)` is each member turret mount's `telegraph_gate`: at most one TELEGRAPH start per `stagger_seconds` 0.3 on the
  group's clock (`tick(delta)` from `_physics_process`); a refused mount retries next tick.
- **Coverage (R8.11).** `coverage_points()` (every 10° at `coverage_radius`, local), `mount_reaches()` (`{position, reach}` per turret mount, read
  off-tree from the slots; reach = `TurretMountScenes.reach_of()`: a gun's `fire_range`, a pulse ring's `trigger_range`), `coverage_holes()` (points
  fewer than `coverage_min` 2 mounts reach). Every preset must have none.

## Jammer link (Phase 20 t2)

A [Jamming Structure](../../enemies/jamming_structure/ENEMY.md) linked to a group helps its guns. It is **not** a power provider: the reactor's
rule above is unchanged.

- **Linking.** `link_jammer(node)` takes any node answering `provides_jammer_link()`; null, a dark group and a tower already linked are ignored.
  The tower joins `owner_group`, so the group's beams and rings spare it. Two ways in: a **slot** whose `member_scene` is a jammer (linked as it
  spawns), or a tower placed **beside** the group and named by the `jammer_path` export (resolved at the start of `spawn_members()`; a path that
  finds nothing is a `push_warning`). `is_jammer_linked()` is true while a linked tower stands, lit or not.
- **Bonus.** While a linked tower is lit (`is_link_lit()`: alive, field ACTIVE, not suppressed) every member with `set_cooldown_factor()` gets its
  `link_cooldown_factor` (0.75; 0.9 / 0.7 / 0.65 on Easy / Hard / Very Hard; the smallest of two lit towers, never their product); 1.0 with none, or once the group is dark. Telegraphs, damage,
  range and aim never change. An EMP on the tower cuts the link for the window; a pulsed tower helps only in its ACTIVE part.
  `jammer_link_changed(active)` fires when the bonus goes on or off.
- **Destruction.** A linked tower's `died` ends its bonus and, while the group has power, calls `apply_emp(link_shock_seconds 2.0)` on every member
  that `answers_emp()`, towers excepted (turrets, emplacements, shield generators: their bubbles drop). Fire resumes by itself. The laser fence
  stays lit. A tower that leaves without dying (drifted out of Assault) is only forgotten: no stun.
- **Pools.** `expects_jammer_link()` (`jammer_path` set, a tower linked, or a jammer slot) tells each member turret, before its `add_child()`
  finishes, to size its pools for `LINK_POOL_FACTOR` 0.65, the smallest factor at any difficulty.
- **Not solved:** a shield generator bubbles every member of its group, so a jammer authored as a **slot** beside a generator gets a bubble. A
  path-linked tower never does. No preset has both as slots; do not author one.

**Linked today (Phase 20 t3):** the hub's `HubDefenseSite` names the `SectorJammer` beside it (`jammer_path = ../SectorJammer`, set in
`sector_hub.tscn`, not in the preset), so its four turrets cool down faster and its beams and rings no longer hurt the tower (before the link the
sweep turret's beam burnt it); and the `jammed_pair` preset, in level 1 on Hard and Very Hard. Gate: `tests/integration/test_jammer_link.gd`.

## Exports

| Export | Default | Meaning |
|---|---|---|
| `coverage_radius` | 180 | Radius of the coverage check, px |
| `coverage_min` | 2 | Mounts that must reach every coverage point |
| `stagger_seconds` | 0.3 | Minimum gap between member TELEGRAPH starts |
| `world_anchored_x` | true | Assault: remove the camera's horizontal pan from x in `_ready()` |
| `jammer_path` | empty | A jamming tower beside the group to link as it spawns |

## Presets (`presets/`)

| Preset | Members | coverage_radius |
|---|---|---|
| `assault_pair.tscn` | BURST_CANNON turret at (−50, 60), PULSE_RING turret at (50, −60), power source at (0, 0) | 180 |
| `jammed_pair.tscn` | the `assault_pair` turrets with a local jammer (`jamming_structure.tscn`) at (0, 0) in the power source's place: linked as it spawns, no reactor | 180 |
| `hub_defense_site.tscn` | heavy emplacement at (180, 20), SWEEP_BEAM turret at (−240, 160), ROCKET_BATTERY turret at (240, 160), LANCE turret at (0, −260), shield generator at (−120, −120), power source at (200, −120), `laser_fence/hub_barrier.tscn` (a CYCLE fence) at (44, 98) | 450 |

`assault_pair` is a diagonal stagger so its three members (x spread 100 px) fit in one gap between level 1's laser columns. **Level 1** places it as the
`AssaultPair` `OWN`-motion spawn of `level_1_layout.tscn`'s Deep Space 3.0 s wave (the old design point (64, -220)), which, world-anchored, puts them
at world x 718 / 768 / 818: 78 px from the 640 and 896 columns for the turrets (need 28 + 28), 128 px for the power source (need 28 + 34), and
clear of the level-start `LaserWallWave` (x 0–672, lethal while the group spawns). The plan's `.at(-64, -220)` (462 / 512 / 562) cleared every scheduled column
but sat inside that wall, where both turrets died. Level lasers hit only the player since Phase 15 t5. The members drift out by 29.7–31.7 s (no rocket battery, so no ordnance tail).

`jammed_pair` (Phase 20 t3) is the Assault jammer preset: with no reactor, killing the tower stuns the pair and ends the bonus but does not switch
it off. The tower drifts with the turrets at 60 px/s; drifting out is not a kill, so it stuns nobody. **Level 1** places it (Phase 20 t13) as
`planet_approach/W19_62_0s/JammedPair` (`difficulty_mask` 12) at world x 480, where the lone tower (mask 3) stands on Easy and Normal.
For about ten seconds after it appears (~62-72 s of Planet Approach) its pulse ring can reach the Carrier arriving at 65 s and cost the parts it
crosses 12 HP (not play-tested).

`hub_defense_site` guards the Open Space hub's TacticalSpace derelicts from (2520, 1040) (plan §2.17; task plan `docs/plans/cmvqw0voe0197qs2xrgvobaky/3-plan.md`). Four
shooters and every structure rule once: the generator bubbles the five `BaseEnemy` members other than itself, never the barrier's posts, and the source
sits behind the wreck line, so the player flanks or slips a gap to switch the site off. The heavy emplacement and the power source sit off the plan's
(0, 0) and (120, −120), which overlap the cargo platform and the satellite. Its fire reach (the lance: 260 + 1100 = 1360 px) and its footprint
(416 px) are swept against the hub's safe places and patrols in `test_sector_hub_patrol.gd`. Only `TurretGroup` scenes may live in `presets/`: the
coverage row loads every file there as one, which is why the barrier lives in `laser_fence/`.

## Spawn notes

- `b.turret_group(WaveBuilder.TURRET_GROUP_ASSAULT_PAIR).at(x, y)` (or `TURRET_GROUP_JAMMED_PAIR`).
- **Never in an `ENEMIES_CLEARED` section** (persistent fire; guard row in `test_engagement_deadline.gd` *(retired in Phase 15 t20b)*).
- **Deep Space placement.** A static thing placed in `deep_space` must clear the level-start `LaserWallWave` as well as `Level1Director.laser_column_schedule()` (the `assault_pair` arithmetic is under *Presets*).

## Tests

`tests/integration/test_turret_group.gd` (both harnesses: spawn, world anchor, same-call shutdown, stagger, coverage, friendly fire, power lines, a real
`WaveManager` spawn, drift-out scoring, slot overrides); the power source's case in `test_enemy_dual_mode.gd`.

## Files

```
turret_group/
├── STRUCTURE.md             ← this file
├── turret_group.gd
├── turret_group_slot.gd
└── presets/
    ├── assault_pair.tscn
    ├── jammed_pair.tscn
    └── hub_defense_site.tscn
```

## Difficulty

A wave-spawned group gets the mission's `difficulty_override` from the `WaveManager` and forwards it to each member before its
`add_child()` (Phase 16 t10a). -1 (hub, hand-placed) writes nothing: each member reads the game's difficulty.

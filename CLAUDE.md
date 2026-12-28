# CLAUDE.md

A space action game in **Godot 4.6 (Forward+)**. The player cycles between three gameplay
modes — **Assault** (autoscroller shmup), **Open Space** (free-flight hub + mission
select), and **Infiltration** (isometric ground combat) — connected by a boot/cutscene
shell. Mode-specific code is isolated per module; shared logic lives in `global/`.

**Full knowledge base:** [`docs/architecture/PROJECT.md`](docs/architecture/PROJECT.md)

**What the game contains:** [`docs/game-reference.md`](docs/game-reference.md), the index of every element, its status and its best document.

## Modules

| Module | Path | Role | Doc |
|---|---|---|---|
| Assault Mission | `assault/` | Autoscroller shmup; hosts the race sub-mode | [assault.md](docs/architecture/modules/assault.md) |
| Open Space | `open_space/` | Persistent hub world + mission select | [open_space.md](docs/architecture/modules/open_space.md) |
| Infiltration | `infiltration/` | Isometric ground combat | [infiltration.md](docs/architecture/modules/infiltration.md) |
| Global (shared) | `global/` | Components, entities, ship modules, state machine, pickups, interactables, resources, UI, autoloads | [global.md](docs/architecture/modules/global.md) |
| Shell | `boot/`, `cutscenes/`, `dialog/` | Boot entry, cutscenes, dialog data | [shell.md](docs/architecture/modules/shell.md) |
| Tests | `tests/` (+ `addons/gut/`) | GUT suite over the autoloads and `global/` | [tests/README.md](tests/README.md) |

## Code graph — ask it before you grep or read

`tools/codegraph/q` answers structural questions from a graph of every class, method, signal and
scene: who calls / emits / connects / instances what, cross-file `EventBus` wiring included. One call
costs a few hundred tokens and gives `file:line` for everything. Use it **before** grepping or opening
files to find where something lives, and **before** changing a shared class or signal:

```bash
tools/codegraph/q explain player_health_changed   # a class/signal/file and all its edges
tools/codegraph/q callers BaseEnemy.apply_emp      # who calls it (also: callees, def)
tools/codegraph/q affected ShipConfig --depth 1    # what a change there can break (depth 2 for leaf classes)
tools/codegraph/q outline global/systems/event_bus.gd
tools/codegraph/q query "how does damage reach the score" --budget 1500
```

It rebuilds itself when code changed — nothing to update by hand. `INFERRED` edges were matched by a
unique method name, so check the line before relying on one. The graph knows *structure*; the docs
below know *why* — read the doc section the graph points you to, not the whole 100 KB file. Never run
`graphify update/extract/watch` (no GDScript support — it would wipe the graph). Details:
[tools/codegraph/README.md](tools/codegraph/README.md).

## Key conventions

- **Engine:** Godot 4.6, Forward+. Viewport 1280×720.
- **Bosses are built from `global/boss/` and `EnemyModule` parts** — the Space Fortress (`assault/scenes/enemies/space_fortress/`, [ENEMY.md](assault/scenes/enemies/space_fortress/ENEMY.md)) is the shipped boss: an armoured hull whose death is its core part's, a `BossPhaseDriver` ladder where every phase must change at least two of six aspects (gated by `phase_snapshot()`), and escorts launched only by `BossReinforcements` into a `<boss>Escorts` container announced on `EventBus.boss_escort_spawned` (never `enemy_spawned_orphan`). The Phase 12 **Dreadnought** (`assault/scenes/enemies/dreadnought/`, [ENEMY.md](assault/scenes/enemies/dreadnought/ENEMY.md); shell built in t6, spawn and test through `tests/helpers/dreadnought_fixture.gd`; movement in t7, where the brain owns the heading: read `brain.heading()`, never the hull rotation; weapons in t8, every WEAPON mount bound by `brain.wire_mounts()` to the per-part `attack_gate_for`, whose rule 2 keeps its own fan rockets and torpedoes apart in time by turn-taking; a movement row spawns `opts.bare`); its wake in t9 (since Phase 18 t9 the shared `WakeTrail`, `global/boss/wake_trail.gd`, ticked by `DreadnoughtBrain._tick_wake()`: an `EngineWake` every 48 px behind each live engine while engaged, `listing` ×1.3, `crippled` none, `arena_snapshot()`); its critical ram in t10 (since Phase 18 t8 the shared `RamCycle`, `global/boss/ram_cycle.gd`, with `ram_lane.gd` beside it; `DreadnoughtBrain` LINE_UP at the jets turn rate, a `RamLane` from the bow, a line frozen at the heading, a 560 px/s boost along the nose with contact damage 35 during CHARGE only, an Assault `edge_limit` on the hull's bounding circle; never in `crippled`); its bays in t11 (each WEAPON part's `Bay`, `ReinforcementBay.Trigger.ON_OWN_DESTROYED`, breaches its own wreck once: two Gatling Interceptors at a `Mouth` outside the hull after 0.8 s, caps 6 / 4, no retry, `tests/integration/test_dreadnought_reinforcements.gd`); its Assault bullet density in t12 (`test_dreadnought_density.gd`, six phase states, the frozen fortress bounds), its hand-drawn art in t13 (`assault/assets/sprites/enemies/dreadnought/`, wreck stumps smaller than the intact art, a visual-only `DreadnoughtChunk` thrown per destroyed part; `test_dreadnought_sprites.gd`) and its hub draw 22 in t14 (4800 ring at 135°, `test_sector_hub_patrol.gd`) close it. It is not placed in a level (Ph15) and nothing in it was play-tested. It is the second: all eight parts vulnerable from the start and **two** drivers on one host (`PhaseDriver` hull track, `EngineDriver` engine track) because its destruction order is free. Never call a boss a "station": Open Space has "Fortuna Space Station". See [global.md](docs/architecture/modules/global.md) → *Boss phase ladder* / *Boss reinforcements*.
- **Composition over inheritance** — entities are built from `global/components/`
  (Health, Hurtbox/Hitbox, Shield, Overheat, DamageReaction, effects).
- **Config-driven enemies** — assault enemies load stats from a `*_config.tres` applied in
  `_ready()` (the `.tres` value wins over the scene's Health node where they differ). Each entity
  holds a **private copy**: `ShipConfig.privatise()` duplicates it from `BaseEnemy._init()` *and*
  `_enter_tree()` (and `AllyFighter`'s), because `ResourceLoader` caches by path and every entity of
  a type would otherwise share one object with each other and with every `preload()` in the suite.
  **The object `load()`/`preload()` returns is still shared — never write to it.** Gated by
  `tests/integration/test_config_instance_isolation.gd`. **Difficulty (Phase 16 t3)** tunes that private copy once, at the first
  `_enter_tree()`, from the shipped `.tres` (`BaseEnemy.privatise_config()` captures it; `EnemyDifficulty.apply()` reads the config
  script's `DIFFICULTY_LEVERS` / `_VALUES` / `_FLOORS` / `_CEILINGS` consts, suffixed in a subclass, never on `ShipConfig`); Normal
  writes nothing, a `finish_route` child keeps a ship Normal, HP / damage / speeds never move (`test_difficulty_seam.gd`,
  `test_difficulty_identity.gd`; [global.md](docs/architecture/modules/global.md) → *Enemy difficulty*). **A new enemy owes the roster
  gate** (`test_difficulty_roster.gd`): a difficulty map or an `EXEMPT` reason, its scene pools in
  `tests/helpers/difficulty_pool_rules.gd` or `POOL_EXEMPT`. Before tagging a field,
  grep `tests/` for an inequality that reads it: floor / ceiling it and register it in `tests/helpers/difficulty_inequalities.gd`.
  **Weapon scenes (t7)** are tuned by their launcher / builder with `apply_to_object(obj, EnemyDifficulty.host_level(host))`, once,
  on fresh values: enemy rockets (between `acquire()` and `launch()`) and gun `TurretMount`s (in `TurretMountBuilder.build()`, before
  the pools are sized); never beam / ring mounts. A config value written over a tuned mount field must be tagged itself
  (`CarrierConfig.missile_cooldown`). Gate `test_difficulty_weapons.gd`.
  **Heavies and bosses (t8):** boss `max_concurrent_attacks` [1, 2, 3, 3] / critical [2, 3, 4, 4] (weapon arcs let only two ever
  commit on one player, so only Easy's 1 bites); a period that restarts a weapon refusing `start()` stays ≥ its busy time
  (`FortressBrain._countdown()` re-arms anyway: `critical_ring_period` floor 3.2). Gate `test_difficulty_heavies.gd`.
- **The mouse is read in exactly one line project-wide** — `player_ship.gd::_handle_rotation`'s
  `get_global_mouse_position()`. Open-space steering lives in `ShipTurnController`
  (`open_space/scenes/entities/player/ship_turn_controller.gd`), a child of `player_ship.tscn` and
  **the only writer of that ship's `rotation`**; it takes the cursor as an injected `Vector2` and
  reads no `Input`, because `Input.warp_mouse()` cannot place a cursor in a headless GUT run and
  anything that reads the mouse itself is untestable by the gate. Gated by
  `tests/integration/test_player_ship_turn_wiring.gd` (the anti-inert test — every unit test for
  the turn model is green on a build where the controller was never added to the scene) and
  `tests/unit/test_ship_turn_controller.gd`. Details in
  [open_space.md](docs/architecture/modules/open_space.md) → §3.2.1.
- **State machines** — `global/statemachine/`; one `State` node per file in a `states/`
  folder for complex entities; simpler enemies use in-script `enum` phases.
- **Signal arity & logging** — a signal is declared with exactly what it emits
  (`amount_changed(current_health: int)`, not a bare `signal amount_changed`), and anything
  that can print per-frame or per-hit sits behind `if OS.is_stdout_verbose()`. Both are
  spelled out in `docs/architecture/PROJECT.md` → Conventions.
- **Design-unit coordinates** — waves/spawns authored in 640×360 space, scaled by
  `ArenaCamera.WORLD_SCALE` (2.0) at runtime; never pre-multiply.
- **Every projectile has exactly one owner** — either a `BulletPool` recycles it, or it frees
  itself when it leaves the world. Player bullets are unpooled: spawn them through
  `WeaponBehavior._launch()`, which calls `Bullet.free_when_offscreen()` and connects
  `Bullet.expired -> Bullet.queue_free`. **A default bullet stops on the first hit that actually
  deals damage — a *deflected* hit does not count.** `bullet.gd::_hit_is_deflected()` asks
  `ArmorQuery.deflects(area, hit_box)` (`global/components/armor_query.gd`), which duck-types the target's
  `deflects_hit(hit_box: HitBox) -> bool` first (hit-aware) and falls back to `is_armored() == true` (hit-blind; no shared
  interface) and, if either refuses, returns without emitting `expired` or spending a pierce charge. The homing and
  warhead rockets ask the same query. **A shielded enemy consumes the bullet:** an `EnemyShield` (`global/components/enemy_shield.gd`) that absorbs a hit (`HurtBox.set_absorber()` hook, `hit_absorbed` instead of `received_damage`) counts as the hit that stops a default bullet, unlike a deflection; it never absorbs while its host answers `is_armored()`. This is load-bearing: the
  Space Fortress's armoured hull spans the whole boss, so a shot aimed at a battery has to
  survive crossing it, and the hull's `is_armored()` query is what tells the bullet the crossing
  was a deflection, not a kill — consuming the shot there makes the parts, and the boss,
  unkillable. `PierceModule` raises the number of *damaging* hits a bullet survives (via
  `Bullet.MAX_PIERCE`) before it stops. Any future entity that needs to deflect a bullet without
  consuming it must expose `is_armored()` or `deflects_hit()`. **Breakable armour is parts, not a mask** (Phase 4):
  the Ram Corvette's three `ArmorPlate`s (`global/components/armor_plate.gd`, under a `Plates` node, never direct
  children of the root) break on a rocket, or on a projectile that answers the duck-typed **`is_high_impact()`** opt-in
  (`Bullet.is_high_impact()` is `unlimited_pierce`, the player's Sniper Shot; a later heavy weapon opts in the same way),
  and glance off everything else. The hull stays a full-size `HurtBox` that deflects while any plate lives; a plate
  resolves each hit once (`_resolve`), because Godot orders the plate's `area_entered` and the rocket's query
  undefined. The armour's **shove** on touch is `ContactProfile` mode `ARMOR` with `shove_speed`, which calls the touched
  ship's duck-typed `apply_knockback(impulse)` (the Open Space ship adds it to `velocity`; never call
  `apply_knockback_motion()` there, it clamps to the Assault bounds). Persistent enemy ordnance (mines, bombs; the Mine Layer's `EnemyMine`s too) outlives
  its ship through `BulletPool.persist_after_owner_death`, which hands each projectile to its own `expired -> queue_free`
  — still exactly one owner at every instant. Spelled out in
  `docs/architecture/PROJECT.md` → Conventions; gated by
  `tests/integration/test_player_bullet_lifetime.gd`, `test_armor_query.gd` and `test_enemy_ordnance.gd`.
  **A large enemy is built from destructible parts (Phase 10 t2):** each part is an `EnemyModule` (`global/components/enemy_module.gd`, group
  `enemy_parts`) under the host's `Modules` node, with a `ModularHull` (`modular_hull.gd`) beside it forwarding `hull_share` and re-emitting part signals. A part takes
  damage only through its own `HurtBox.received_damage` (so a local `EnemyShield` covers it); a locked part ignores every damage (the only guard against the beam, the nova
  and a `LaserRay`); a part killed this physics frame still consumes its killing shot; a destroyed part stays on the hull as wreckage (out of `enemy_parts`, hurtbox
  closed, wreck sprite; the wreck tint goes on its `Sprite` child because the beam tints the part node). The player's beam and nova target `enemy_parts`; enemy energy
  weapons (`EnergyHitScan`) never search that group, but on an armoured ship their beams and rings damage an open part through `beam_hurt_boxes()` (never the firing ship's own; below). Gate `tests/integration/test_enemy_module.gd` ([global.md](docs/architecture/modules/global.md) → *Destructible parts*).
  **A part carries guns (Phase 10 t3):** `ModularHull.build_mounts()` builds each part's `MountSlots` through `TurretMountBuilder.build()` (the one place a `TurretMount` and its root-child pools are built; `DefenseTurret` uses it too), attaches each mount to its part so it is UNPOWERED from the part's destroy call, and a mount's `traverse_deg` (360 = unlimited, bit-identical; `TurretMountSlot.traverse_deg_override`) limits the arc it aims, scans and fires in, turning along the arc and never through the blocked sector. `TurretMount.Variant.HEAVY_CANNON` (Heavy Shell) is the first shooter of that round. Gate `tests/integration/test_turret_mount_traverse.gd`.
  **Each gun checks its own line (Phase 19 t2):** `TurretMount.line_clear(target)` casts a cached `LineOfSight` ray from the muzzle (none with no hazard
  and no asteroid; true outside a physics frame and for `fires_past_cover()`); the Carrier, Heavy Gunship, Space Fortress, Dreadnought and Defense
  Turret brains pass it in `can_fire`, **never `tick()`**, so route cues keep firing. Gate `tests/integration/test_gun_line_of_sight.gd` (in a row
  with a wreck, `set_physics_process(false)` goes after `add_child()`, or an Assault wreck drifts).
  **The Heavy Gunship (Phase 10 t4) is the gunship rewritten in place** (`assault/scenes/enemies/heavy_gunship/`: `HeavyGunship`, `HeavyGunshipBrain`, flat `HeavyGunshipConfig`; `WaveBuilder.heavy_gunship()` / `HEAVY_GUNSHIP`, the old `gunship()` / `GUNSHIP` are gone): one 112 × 144 `RectangleShape2D` for body, root hurtbox and contact box, a 700 HP hull bar and six parts whose hurtboxes obey the **flush-edge rule** (each part's outer side lies exactly on the hull rectangle, so a shot through that edge hits part and hull in the same step; `HomingPoint` = the edge midpoint). APPROACH / BROADSIDE (a live battery side-on, the other side after it dies, the nose with none) / BREAK_AWAY; Assault: corridor, ±70° arc above the player, `EngagementBudget` 9.0 s, attack gate, curved DISENGAGE (no camera hold, no off-the-top retreat). **Build its exit-probe calls only through `tests/helpers/ph10_exit_keys.gd`** (`heavy_gunship_exit()`, static `prepare_probe`). The Bonus Drone is now the legacy (no-brain) test subject. Gate `tests/integration/test_heavy_gunship.gd`.
  **Its phases (t5; a `PhaseDriver` ladder since Phase 18 t12):** `HullPhase` CONTROLLED > OVERHEAT at or below 60 % > EMERGENCY at or below 30 %, one way (a repair never steps back). The brain `evaluate()`s and reads the driver on its tick; the root's `_on_phase_entered()` shows `HeatOverlay` / `CriticalOverlay` and arms the broadside weapon in every context, a route included; `phase_snapshot()` (route: ATTACKS and VISUALS). Gate `test_heavy_gunship_phases.gd`. **The broadside wall (t13):** each battery has two mounts, `Slot0` (burst) and `Slot1` (`TurretMount.Variant.BROADSIDE_WALL`, own `TurretMountSlot.rng`); **every walk of a battery's mounts must ask `HeavyGunship.armed_mount(part)`** (wall from overheat, two a burst in emergency); the unarmed one gets `can_fire` only while in FIRE, and a route `battery` cue keeps the mount armed at its start. OVERHEAT: a gun mount entering COOLDOWN is 1 heat, the 4th (`heat_limit`; Easy the 3rd) VENTs for 2.2 s (vents `set_vulnerable(true)`, `hull_share` 1.0 so an open vent doubles a hit, `max_speed` × 0.6, `StateLight.State.VENTING` orange, appended; gun `can_fire` = normal ∧ `phase() == FIRE`, **not** `is_committed()`, so a started burst finishes and none starts); leaving VENT for any phase closes them. EMERGENCY: a `mover.boost` away every 5 s, the rear Missiles mount (own `telegraph_gate` `missile_gate_open()`) open 0.9–2.9 s after each boost at a player ≥ 80° off the nose, never despawning on health. **Its emergency boost goes behind a wreck when one is usable** (not on Easy, `boost_takes_cover`; Phase 19 t14: a claimed LOS blocker, r ≥ 36, cover point 160 px behind it, a boost short enough to brake, held until the missile window closes; `cover_claim`; nothing usable = the old boost bit for bit; never on a route). **On Very Hard a VENT takes the same cover on its first tick** (Phase 20 t10, `vent_takes_cover`; it then lasts `vent_cover_extra` 1.0 s longer, decided once; losing the cover does not end the vent, leaving VENT releases the claim). **In Assault the pod fires only while the budget runs** (DISENGAGE `scan(0.0)`s it): the bounded exception to "persistent ordnance stays out of `ENEMIES_CLEARED`", so t11's deadline rows carry `engage_seconds` + the rocket `max_time`. The cannon's local `EnemyShield` (`Modules/Cannon/Shield`, 120°, config Defense group) covers the cannon's HP only. Its own rockets pass through it and its parts, as the Carrier's pass through the Carrier (Phase 18: `rockets_pass_through()` → `HitBox.exempt_host`, read by `HurtBox` **and** the rocket, since the target deals the damage; gate `test_enemy_rockets.gd`), and follow the difficulty like any rocket (Phase 20 t9 removed the Phase 16 cap at Normal). The wall's warning is floored at 0.5 s (rule `broadside_wall_leave`). **A hand-ticked row with a boost starts with `await _fresh_idle_delta()`** (a hand-ticked `move_and_slide()` moves by the idle delta, which swings the hull off its facing; the helper scales `Engine.time_scale` by 1e-6 until `after_each`, so the delta is ≈ 0 on any machine; waiting for a short frame instead failed on a slow one).
  **The Carrier (Phase 10 t6) has an armoured hull** (`assault/scenes/enemies/carrier/`: `Carrier`, `CarrierBrain`, flat `CarrierConfig`; `WaveBuilder.carrier()` / `CARRIER`): the root answers `deflects_hit()` / `is_armored()` true and refuses all damage (`armor_deflected`), so shots cross it to seven parts (engines, guns, locked hangars, locked core) all within x ±100 px (pinned by `test_carrier.gd`); the core opens after `core_exposure_count` 3 outer wrecks (deferred) and **its death is the carrier's**. Engine loss cuts turn rate / speed and lists; Open Space SCREEN 600–950 px leashed 900 px to its anchor, PANIC inside the leash; Assault CROSS at a constant 90 px/s an EMP does not stop (`BaseEnemy.emp_seconds_left()`, `on_emp_refreshed()`), sway ±30 px of the world-anchored spawn x, freed below the projectile rect by the root. `accepts_ward()` false (Support Ship skips it). Never in `ENEMIES_CLEARED`. **Its weapons (t7):** `GunPort` / `GunStarboard` BURST_CANNONs with a 150° traverse on their own side (a dead battery leaves its side safe), `HullMounts/Bow` HEAVY_CANNON (70°) and `HullMounts/Dorsal` PURSUIT bank (beyond `missile_min_range` 450; cooldown and pursuit written by the root), built by `TurretMountBuilder` after `build_mounts()` with the running index; `AntiApproachRing` (`carrier_pulse_ring.tscn`, r 420) owned and ticked by `CarrierBrain` inside 340 px every 5 s, exempting the owner group (so never its own parts); nothing fires outside the Assault view; PANIC: battery cooldown × 0.7, pulse × 0.5, emergency deployment; an EMP, a rail or death ends the ring at once. **Its hangars (t8; on the shared launcher since Phase 18 t2):** `CarrierHangars` (`carrier_hangars.gd`, ticked by the brain) is a front over `BossReinforcements` with no launch logic; it opens a hangar's doors (hittable, yellow light) 0.8 s before each launch; children come out at the hangar's `Bay/Mouth` as escorts in `<carrier>Escorts` (`EventBus.boss_escort_spawned`, never an orphan), in the owner group, seeded, `start_engaged`, one squad per payload, and die unpaid with the carrier (`Carrier.is_dying()`) or leave with it; a lost gun makes the hangar on its side launch once (on a route it never opens and never blocks a cue); Open Space every 9 s under caps 3 / 6 (live = valid and not queued), Assault swarm drones once per hangar at 3.0 / 7.0 s after view entry; a wrecked hangar never launches; PANIC deploys every live hangar that may still launch, after its door warning, never twice. **The screen (Phase 19 t15):** in Open Space a launched swarm drone first holds the line between the carrier and the player (`SwarmDroneBrain.Phase.GUARD`, appended; `guard()` from `CarrierHangars`, `guard_seconds` 6.0 at Normal (3 / 6 / 7 / 8 by difficulty), only while `Carrier.guard_wanted()`: SCREEN and the bank not armed). **Its phase ladder (Phase 18 t5):** `PhaseDriver` (four rungs) `screen` (a `ShieldSector` with `standalone` true, no generator: bubbles on engines and hangars, `part_shield()`; half speed inside the band; missile bank held) -> `underway` (2 outer parts: `collapse()`, batteries × 0.85) -> `core_exposed` (3: core, × 0.7 of the original, bank armed, PANIC); the root applies a rung in `_on_phase_entered()`, `CarrierBrain.on_boss_phase()` writes numbers only (it runs suspended and EMP'd), and on a route a rung never moves the ship or adds an uncued action. Gate `test_carrier_phases.gd`. **Its side beam and attack gate (Phase 18 t6):** `Modules/Gun*/BeamSlot/SideBeam` (`carrier_side_beam.tscn`), owner-ticked by `CarrierBrain` from `underway` on one clock (never both sides, due beams wait), the turn rate capped at `side_beam_turn_cap` 0.25 while lit and the hull laying the beam's LINE on the player (over the list); `attack_gate_for(part_id)` is every mount's `telegraph_gate` (mounts + beams ≤ `max_concurrent_attacks` 2 at Normal, 1 / 2 / 3 / 3, the ring not counted): **a new Carrier mount must be bound to it**, and every way the brain stops ticking calls `cancel_side_beams()`. The route cue `side_beam(side)` ignores the phase; `setup()` clears the gates. A row at a side angle from `underway` on that needs no beam writes `side_beam_first_delay = 1e6`. Gate `test_carrier_side_beam.gd`. **The AI's warning is `CarrierConfig.side_beam_telegraph`** (Phase 20 t7, by difficulty; the scene's 1.2 s is the route cue's). **The answer** (Phase 20 t8, `side_beam_answer`, Very Hard, Open Space): a player on the other side when a lit beam goes out gets that side's beam while they stay there (`CarrierBrain._watch_crossing()`, one per ordinary beam; **it never touches `_beam_left`**). **Open-core weapons (Phase 18 t7):** the missile bank and `HullMounts/Stern` (RAPID_PULSE, 60° aft; **its own generator**, `rng_seed ^ Carrier.STERN_SEED_SALT`: a mount draws twice at setup, and the brain's would move every drone seed) are held until `core_exposed` (`CarrierBrain.weapon_armed(id)`); route cues `missiles` / `stern_gun` are refused until then. Density gate `test_carrier_density.gd`. **Its overload and ram (Phase 18 t10):** `overload` at core <= 40 % (`overload_ratio`): `CriticalOverlay`, the core light orange, a `WakeTrail` ticked by the **root** (`_physics_process()` and, on a route, `route_tick()`); in Open Space with a live engine `CarrierBrain` flies the shared `RamCycle` (`Phase.RAM_*` appended; ask `_panicking()`, never `phase == Phase.PANIC`). `mover.halt()` on every step but the charge (at `braking` 40 a 560 px/s charge coasts 3.9 km); the hull never leaves the leash circle; a ram is due only when it could be flown now, and a due one holds back new beams, rings and bank salvos. A row that lowers the core to 240 HP in Open Space meets a ram: write `ram_first_delay = 1e6`. Gate `test_carrier_ram.gd`. `test_carrier.gd`'s `_spawn` keeps hangars quiet (`first_launch_delay` 1e6, launch counts 0). Gates `tests/integration/test_carrier.gd`, `test_carrier_hangars.gd`. **Art of both heavies (t9):** hand-drawn top-down sprites in `assault/assets/sprites/enemies/heavy_gunship/` and `carrier/`, drawn exactly to the frozen hurtbox sizes (scale 1, hulls with empty sockets, each part an intact and a wreck texture, ≤ 90 % opaque); a hangar has three door textures (`intact_texture` closed, `CarrierHangarDoors.open_texture`, `wreck_texture`; the starboard side mirrors with `flip_h` and `Doors.scale.x` −1) and the core three plating states (`core_open_texture` on exposure); gates `test_ph10_sprites.gd` and the transparency sweep, widened to every `Texture2D`-valued node property.
  **Hub placement (Phase 10 t10):** the sector hub patrols one Heavy Gunship (draw 19, 2600 ring at 157.5 degrees, about (-2402, 995)) and one Carrier (draw 20, 3400 ring at -112.5 degrees, about (-1301, -3141)), appended after the Hacker so every earlier seed is unchanged; `patrol_anchor` and `rng_seed` are set before `add_child()`, both idle on `AnchorIdle` (not `start_engaged`), and the Carrier's escorts land in its escort container inside `EnemyContainer`. `test_sector_hub_patrol.gd::_patrol_groups()` lists both (the Carrier's footprint is `idle_radius` + `leash_radius` 900), so every sweep covers them; pre-approved levers (none needed): gunship to -67.5 degrees (22.5 is unusable), carrier ring 3200-3800.
  **Level 1's Heavy Gunships (Phase 10 t11):** the four lines (Deep Space 3.5 s, Cloud Descent 50.0 s and the 62.0 s pair) are route spawns of `level_1_layout.tscn` since Phase 15 t20a / t20b; their pins, density and deadline rows and the lit slice replay were retired in Phase 15 t1 / t20b (lint L8 / L10 replace them). **The Heavy Gunship's body `collision_mask` is 0** (the Carrier's and the station's rule; owner choice): a GROUNDED body that slid off another ship took its velocity as a platform's and was thrown into the level-start wall; it still steers round hazards and its layer, hurtbox and contact box are unchanged.
  **Level 1's Carrier (Phase 10 t12):** one Carrier in Planet Approach's 65.0 s wave, a `WORLD_X_VIEW_Y` route spawn of `level_1_layout.tscn` since Phase 15 t20a / t20b; its pin, its column-lane checks and `tests/helpers/level1_carrier_timeline.gd` were retired in t20b (level lasers hit only the player, owner choice 10, so a crossing is lint L9's warning).
  **Since Phase 18 t15** it also cues both side beams (starboard 1.9 s into the hold, port 8.7 s; the starboard `battery` moved to 5.9 s) and `missiles` at 11.0 s; the beam times are clean windows between
  other ships' routes, so retiming a wave near 65 s can fail `test_level1_patterns.gd`. Easy drops the port side beam, Very Hard adds a port
  battery burst (Phase 20). **Also Phase 20:** the hull `StateLight` stands at (0, -64), is red only while a gun may fire (`can_fire`), and
  the Carrier is in the dynamic encounter `carrier_missiles` too.
  **The Space Fortress's geometry weapons (Phase 11 t16)** are owner-ticked by `FortressBrain` like every `EnemyBeam` / `EnergyRing`: hull spokes (`HullBeams/Spoke0..3`, `fortress_spoke_beam.tscn`) whose volleys spin the hull (edge-triggered `begin_spin()` / `end_spin()`), the ring pulse (`fortress_pulse_ring.tscn`) and the core bullet ring (`CoreRingPool`, built in code in `_ready()` and sized by `EnemyRounds.pool_size_for` over the round's life: 72). Each inherited scene authors every gated value; the gates read instances. While the brain is not ticked (EMP, dying) `SpaceFortress._physics_process` finishes a cancelled one's FADE. A hand-ticked movement row of `test_space_fortress.gd` spawns through `_mover_spawn`, which silences them (`QUIET_GEOMETRY`); the measured Assault density row counts launches and returns each round at once. Gate `tests/integration/test_fortress_weapons.gd` (rows B7–B12).
  **Boss warnings (Phase 20 t4):** a Fortress battery's / Dreadnought broadside's part `Light` is yellow exactly while a mount of it telegraphs; **a core bullet ring
  never comes without its whole cue** (`FortressBrain._tick_core_ring()`: steady yellow for `core_ring_cue_seconds` 0.5; blocked, not engaged or EMP'd -> owed again); the
  Dreadnought's engines turn white on the tick its ram line freezes. Neither hull has a root `StateLight`.
  **Its art (t9)** lives in `assault/assets/sprites/enemies/space_fortress/`, every texture at scale 1 and the size of its frozen hurtbox (hull 384 × 384, batteries 44, hangar 36 × 56, generators 52, core 88); each part has intact and wreck art, and the three door states are `intact_texture` / an export / `wreck_texture` (`shutter_open_texture`, `core_open_texture`, and `hangar_open_texture`, which follows `BossReinforcements.door_changed` for the hangar's own bay and never draws over a wreck); the south generator is `flip_v`; `Thrusters/Thruster0..3` and `CriticalOverlay/Overlay` are child sprites of the phase-toggled parents. No station PNG is left in the scene. Gate `tests/integration/test_fortress_sprites.gd`.
  **A wreck is cover for both sides (Phase 6): an enemy round stops on a wreck.** `EnemyBullet`'s HitBox mask includes 1024 and a
  hit there expires the round only when the area's owner answers duck-typed `stops_enemy_rounds() == true` (only `Wreck` does;
  asteroids do not, so round behaviour against them is unchanged); the player's Sniper Shot ends on a parent answering
  `stops_piercing()` and spends its full damage. A runtime hazard (wreck, debris fragment, Gravity Field, reactor field) is
  spawned deferred through `spawn_into()` into `Hazards.container(tree)` — still exactly one owner, it frees itself.
  **Capital wreck pieces (Phase 19 t10, t11):** `ShipConfig.capital_wreck` makes `BaseEnemy._maybe_leave_wreck()` leave a broken hull instead of
  one wreck (chance: Heavy Gunship 0.5, Carrier 0.75, the two bosses 1.0, which call it at the end of their death sequence); `WreckScenes.spawn_capital()` lays nine `wreck/capital/` scenes
  as one ship's hull (shared `Wreck.piece_group`, one entry of the alive cap). Each is `solid_once_clear`: a **ghost** (not solid,
  not shootable, never cover) until no ship is within 8 px (`is_solid()`); gate `test_wreck.gd`, `test_wreck_spawning.gd`.
  **The four heavy hulls crush wrecks (Phase 19 t12):** a `HullCrusher` (`global/components/hull_crusher.gd`) under each calls `Wreck.crush()`
  on every ship-left wreck touching the hull, and on a placed structure only while the root answers `is_ramming()` (Gunship boost, Carrier /
  Dreadnought charge). Nothing on a route or while dying. A row that wants a wreck to stay inside one of these hulls across physics frames
  must free or disable the crusher. Gate: the crushing rows of `tests/integration/test_heavy_hazards.gd`.
  **A big hull is reached at its hull (Phase 19 t6):** `Hazards.pulse_damage()` asks the Heavy Gunship, Carrier, Space Fortress and
  Dreadnought `hazard_hurt_box(at, radius)` and `EmpPulse` asks `hull_gap(at)` (`HullReach`); a blast touching armour is paid by the
  nearest open part, once per pulse (the Gunship: its hull). Gate `tests/integration/test_heavy_hazards.gd` (ship-against-hazard rows).
  **Enemy beams and rings hurt parts too (Phase 19 t17):** the three armoured ships answer `beam_hurt_boxes()` (open parts, none while
  dying); `EnergyHitScan.deliver()` puts the hit on the crossed part nearest the emitter / ring centre, else `flash_armour()`, which spends
  no hit. One hit per ship per `rehit_interval` or ring; the owner check is on the ship. Rows in `test_enemy_beams.gd`, `test_energy_ring.gd`.
  **The Carrier and the Fortress have mass (Phase 19 t7):** resistance 0.8 / 0.95 and avoidance 1.0 (each needs `EnemyMover.hazard_fine_drift`, or
  `HazardDrift`'s 0.5 px/s snap eats the pull); their brains write the mover's hazard fields every tick (no avoidance within 250 px of a fixed
  destination or in Assault; the Carrier `_push_out()`s of a well, and feels nothing in its crossing or while its ram is armed with a live engine).
  Gate: the mass rows of `tests/integration/test_heavy_hazards.gd`.
  **The Dreadnought steers by its heading (Phase 19 t8):** `EnemyMover.avoid_by_heading` turns the mover's velocity-bending stage off, and `DreadnoughtBrain`
  bends the heading it wants through `mover.steer_clear(desired, config.avoid_lookahead)` in Open Space only (not the ram or the crippled HOLD), replacing it only
  when avoidance changed it (its own exhaust keeps `Hazards.count()` above 0). Gate: section 8 of `test_dreadnought_movement.gd`.
  **Danger zones (Phase 19 t13):** `Hazards.dangers_around()` (a pull, swirl or damage; never a wreck, jammer or engine wake) feeds `FortressBrain.pick_station_point()`
  (out of them, one between it and the player) and `DreadnoughtBrain._herd_side()` (Open Space HUNT: orbit to the far side of one). Gate: the danger rows of
  `tests/integration/test_heavy_hazards.gd`.
  **Hazard tactics by difficulty (Phase 20 t11):** `danger_side_bonus` 0 / 250 / 350 / 450 (Fortress), `herds` off on Easy
  (Dreadnought), and on Easy `EnemyRocket.goes_round_cover` (in `_RESET_PROPS`) and `swaps_blocked_dumb` (`RocketBatteryMount`,
  `MissileCorvetteConfig`) are off, so cover always works; the random draws are the same either way. Distances are never tuned.
  **The rest of Phase 19:** a Support Ship feeds its shield only while it can see its ward (`shield_sight_grace` 0.5 s; a `ward` cue is
  unchanged); the nine capital piece textures (`assault/assets/sprites/wrecks/capital/`, the picture is the collision) are gated by
  `test_capital_wreck_sprites.gd`; a plain ship with 40+ max HP smokes at 35 % (`BaseEnemy`, `LowHealthSmoke`; never structures or
  ships with a `ModularHull`). Phase 19 is closed; its dossier is `docs/epics-done/cmug2tp2h00abm52wh93kw10d/`. **Nothing in it was
  play-tested.**
  **Hazards are sampled by the body, the mover owns enemy drift, runtime hazards spawn deferred into the `HazardContainer`** —
  [PROJECT.md](docs/architecture/PROJECT.md) → Conventions. **A laser wall is a segment hazard (Phase 8):** `HazardInfo.segment_half` (ZERO = circle,
  every earlier hazard, bit-identical) and `exempt_group` (its own pair ignores it); gated by the segment rows of `test_hazards.gd`,
  `test_context_avoidance.gd` and `test_enemy_mover.gd`. Phase 6 gates: `tests/unit/test_hazards.gd`, `test_hazard_field.gd`,
  `tests/unit/test_context_avoidance.gd` (pass-through bit-identical with no hazard, avoidance per profile),
  `test_player_hazards.gd` (pull and slow on both players), `test_wreck.gd` (body, yield, LOS, "no hurtbox larger than its
  body" but the Razor Drone's), `test_wreck_spawning.gd` (death rolls, caps, no container -> no rng, real-physics deferred spawn),
  `test_hazard_projectiles.gd` (rockets / bombs / missiles bend, bullets fly true), `test_hazard_art.gd`, the Sniper / Fighter /
  Ram cover and well rows (the old level-1 exit guard is replaced by lint L8 `clears_in_time`).
  **Mines are one family, `EnemyMine extends EnemyOrdnance` (Phase 7)** — `enemy_ordnance/mines/enemy_mine.gd`, `Variant { PROXIMITY, DRIFTING, HOMING, CHAIN, PULSE, EMP }`
  (append-only; PROXIMITY is the Bomber's `mine.tscn`, same path). A mine **registers as a `&"mine"` hazard on `launch()`, not in `_enter_tree()`** (a pooled mine idles in its
  pool) with the measured footprint `trigger_radius + hazard_pad` 60 at `avoid_weight` 1.0; its `Hostility` is `PLAYER` for every mine an enemy lays (layer-128 hurtboxes,
  `ContactBlast`) or `ALL` for a *placed* mine (also set off by a layer-512 area whose parent is in group `enemies`, blasting through `Hazards.pulse_damage`); `placed = true`
  makes it self-owned (`mine_life = placed_life`, 0 = never fizzles) through a **deferred** `_start_if_placed()`. A pulse mine's `PlayerBase.apply_boost_disruption()` scales only the
  **excess** over `cruise_speed()` and is checked before a tank is spent; an EMP mine goes through the one `EmpPulse.emit()` hook, whose Ph7 player effect is a stand-in Ph9 replaces
  without changing a signature. **The Mine Layer's mines persist, so neither it nor anything dropping persistent mines goes in an `ENEMIES_CLEARED` section.** Never name
  `EnemyMine` inside `enemy_mine.gd` (a self-reference leaks at exit and fails the gate with every test green). [PROJECT.md](docs/architecture/PROJECT.md) → Conventions →
  *Mines, minefields and the Mine Layer*. Phase 7 gates: `tests/integration/test_enemy_mines.gd` (each variant's trigger, scene numbers, the warning rule read from scene exports,
  chain ripple, pulse / EMP application, sprites; both harnesses), `test_minefield.gd` (patterns, seeds, the ready-order boundary, 60 s no-fizzle, Assault drift, avoidance at
  8x), `test_mine_layer.gd` (passes and trail placement, the planner's lead / fence forms, hub idle, persistence, hatch, `MineWake`),
  `test_player_boost_disruption.gd` (both ships: efficiency, the excess rule, refused boosts spend nothing, EMP), `tests/unit/test_emp_pulse.gd`, and the Mine Layer rows of
  `test_sector_hub_patrol.gd` (its level-1 pin and deadline rows were retired in Phase 15 t20b)
  (pre-approved levers on `mine.tscn`, in order: `hazard_pad = 0`, then `registers_hazard = false`; neither was needed).
  **Enemy lasers are one owner-ticked family, `EnemyBeam` (Phase 8)** — `assault/scenes/projectiles/enemy_beams/`, `Kind { BEAM, SWEEP, LANCE, TWIN }`,
  `Phase { OFF, TELEGRAPH, ACTIVE, FADE }` (append-only). The owner calls `setup(host, owner_group)`, `start()`, `tick(delta)` on its physics tick and `cancel()`;
  **`tick()` is the beam's only clock** (no `Timer`, `create_timer` or `_process`). An emitter beam points along its node's **local +X** (the owner rotates the parent).
  Tuning lives in `beam.tscn` / `sweep_beam.tscn` / `lance.tscn` / `twin_beam.tscn`, read through `EnemyBeamScenes.export_of()`. A beam hurts every `player` / `allies` / `enemies` /
  `asteroids` node whose hurtbox **shape** meets it (`EnergyHitScan`, `Shape2D.collide`, swept between ticks) **except its owner set**, never ordnance, by a direct
  emit (bypasses `EnemyShield` and plates). `rehit_interval` 0.55 > the player's 0.5 s i-frames; telegraph line ≥ 3 px; static / sweep / lance fairness inequalities —
  [BEAMS.md](assault/scenes/projectiles/enemy_beams/BEAMS.md). Gate: `tests/integration/test_enemy_beams.gd` (its real-player cadence rows run at **4×**, not 8×: at 8×
  one headless idle frame outlasts the 0.05 s i-frame margin and refuses re-hits).
  **Endpoint half (t5):** `twin_beam.tscn` takes `set_endpoints(a, b)` every tick; cover clips a beam through `LineOfSight.first_blocker()` **only on the physics step** (a hand-ticked beam never casts; cover rows run on real physics at 8×) and an endpoint beam leaves a safe shadow behind a blocker; `set_strained(true)` = non-lethal flicker; a `registers_hazard` beam is a `&"laser_wall"` segment `HazardInfo` from TELEGRAPH start to FADE start (full `a..b`, `exempt_group` = its owner group).
  **The Pulse Ring is `EnergyRing`** (`enemy_beams/energy_ring.tscn`, `EnemyBeamScenes.ring_scene()` / `ring_export()`; `class_name PulseRing` stays Ph7's visual): owner-ticked
  TELEGRAPH -> EXPANDING -> FADE, a 24 px band at 360 px/s whose outer edge stops at `max_radius` 280, two 45 degree gaps turning at 30 degrees/s, each target hit once per ring over
  the swept interval. Gate: `tests/integration/test_energy_ring.gd`.
  **Level 1's laser columns (Phase 8 t17):** `Level1Director.laser_column_schedule()` is the column schedule as data (`_build_schedules()` binds `_spawn_laser_columns` to it); they killed AI enemies, so `LaserRay` gained the opt-in `registers_hazard` (default false; the race unaffected), set by the director's columns and all 12 rays of `laser_wall.tscn`. Gate `tests/integration/test_level1_laser_columns.gd` (since Phase 15 t20b the schedule is the layout's `LASER_COLUMNS` events; the column replay helper and its measuring script were retired then).
  **Turret groups (Phase 8 t9) are coordinators, not parents:** `TurretGroup` (`assault/scenes/structures/turret_group/`, never in `enemies`, never scored) spawns its members deferred as siblings in the enemy container (announced with `EventBus.enemy_spawned_orphan`); a `PowerSource`'s `died` darkens every member through `set_powered(false)` in the same call, for good; a wave-spawned group's Assault x is world-anchored (`world_anchored_x`, via `EnemyWorld` only). Gate `tests/integration/test_turret_group.gd`. **A `ShieldGenerator` (t9s) is a member that sustains a 360 degree `EnemyShield` bubble on the others** (never itself, never a fence post, never displacing a ward already in the absorber slot); no `sustain()` after its death or the group going dark, so bubbles lapse; beams bypass them. **A `LaserFence` (t10) is two `LaserEmitter` posts and one twin-beam `EnemyBeam`** (`assault/scenes/structures/laser_fence/`, `assault/scenes/enemies/laser_emitter/`; the fence is not an enemy, the posts are, and answer `is_fence_post()`): `Mode { STATIC, CYCLE }`, ticked by its own `step(delta)`, registers a `&"laser_wall"` hazard while warning or lit, collapses for good on a post's `died` and lingers `linger_seconds` 1.0 so the posts' explosion particles (spawned under the fence) finish; a wave-spawned fence is world-anchored like a group. Gate `tests/integration/test_laser_fence.gd`.
  **Twin-Laser Drones (t12) are two drones, one rig, one clock:** `TwinLaserPair` (`assault/scenes/enemies/twin_laser_drone/`, a `RefCounted` both brains hold) owns the `twin_beam.tscn` as a child of drone A and advances its phase only in the leader's tick (A while it lives); a separation error past `length_tolerance` for `strain_seconds` collapses the beam, a drone's death breaks the pair in the same call; Assault frames are planned inside `inner_rect()` and allow one attack per life. Spawn with `WaveBuilder.twin_laser_pair()`, never in an `ENEMIES_CLEARED` section. A hand-ticked drone test clears the body `collision_mask` (the broadphase is stale between hand ticks). Gate `tests/integration/test_twin_laser_drones.gd`.
  **A Laser Tender (t13) launches its pair in a V into a moving wall (Attack B):** `LaserTender.launch_pair(points)` (`assault/scenes/enemies/laser_tender/`, the Ph10 / Ph11 seam) adds the two drones **synchronously** (physics step or idle code only, never a physics callback), binds them with the tender in the owner group and puts the rig in `TwinLaserPair.Phase.LAUNCHED` (appended): a straight boost to each point, a stop tick, then FORM on a fixed frame. One live pair, rearm, docking; Assault: one launch per life from the upper band. Spawn with `WaveBuilder.laser_tender()`, never in an `ENEMIES_CLEARED` section. Gate `tests/integration/test_laser_tender.gd`.
  **Hub idle and measured exits (t14):** a hub pair and the tender idle through `AnchorIdle` (the pair's ticked by its leader only, rig `TwinLaserPair.Phase.IDLE` appended; `start_engaged` skips it; a stand-down never cuts a busy rig phase; the tender's duck-typed `recalls_drones()` docks a launched pair). Their Assault exits are measured once per GUT run: **build those probe calls only through `tests/helpers/ph8_exit_keys.gd`** (`drone_exit()` / `tender_exit()`, static `prepare_probe`, never a lambda: the memo keys on the Callable); a source sweep in `test_laser_tender.gd` fails a hand-built one.
  **Level 1 (t19)** places an `assault_pair` turret group (`.at(64, -220)`, deep_space 3.0 s: world x 718 / 768 / 818, clear of every scheduled column *and* the
  level-start laser wall, x 0–672, which the plan's −64 sat in), a twin pair (deep_space 29.0 s) and a tender (planet_approach 2.0 s), all carried into
  `level_1_layout.tscn` (Phase 15 t20a); their pins, the density gate and the attack replays were retired in Phase 15 t1 / t20b.
  **The ability lock (Phase 9 t1) locks H abilities and K rockets only, and is read in exactly three seams** — both ships' `_input` H loops and
  `RocketState._on_action` (`special_weapon`, after the cooldown check) — each through `PlayerBase.allow_ability_press()`; a refused press spends nothing.
  Movement, Shift boost, dash, warp, primary fire (`WeaponState` never reads it), `switch_weapon` and module `tick()` are never locked. Sources: a lit jammer
  `HazardField` (`disables_abilities`, true only while ACTIVE; `Hazards.jammer_at()`, then `stabilise_seconds` after the exit tick) or a timed
  `apply_ability_lock(seconds, source)` (longest wins). Every lock clock is `x -= delta`, over at `x <= 1e-6`. Gate `tests/integration/test_player_ability_lock.gd`
  **Its tells (t2):** `PlayerBase._report_lock()` also shows `AbilityLockStatic` (code-built overlay) and emits `EventBus.player_ability_lock_changed(locked)`; `MissionHud` builds `JammedChip` and `LockGlyph` for both HUD scenes. Gate `tests/integration/test_player_ability_lock_tells.gd`.
  **Seeking ordnance (t4):** a player seeker joins `SeekingOrdnance.GROUP` and answers the duck-typed `can_be_retargeted()` / `retarget(target, seconds, source)` / `is_retargeted()` / `jam_guidance()`; only `homing_missile` does (never a warhead). A hijacked rocket turns at 1.6 rad/s, hurts the player **only by an 18-damage `ContactBlast`** once armed (0.25 s and 60 px), keeps 100 on enemies, is shot down by one bullet (`HurtBox` 512 / 64, open only while hijacked), and every end goes through `_finish()` (lifetime expiry too). **A player rocket never hits another player rocket** (homing and warhead HitBoxes ignore a `homing_missile` parent). Seekers fly straight in a lit jammer. Gate `tests/integration/test_seeking_ordnance.gd`.
  **EMP (t5):** `EmpPulse.emit(..., targets := TARGET_PLAYER)` (`TARGET_ENEMIES` 2, `TARGET_SEEKERS` 4, `TARGET_ALL` 7; the default is the Ph7 call). The player effect is a full boost disruption **plus** `apply_ability_lock(seconds)`. **`BaseEnemy.answers_emp()` (default `is_ai_driven()`, or `is_route_driven()` since Phase 15 t3) is the one routing question every EMP source asks**; an answering enemy halts, its brain gets `on_emp_started()` once and is not ticked for the window (its mover still steps), an `EmpStatic` overlay shows, and it **stays tangible**; the window is counted ahead of the no-brain return and `suspend_ai()` clears it. A beam brain of a mover-driven ship must override `on_emp_started()` (sweep row). Steering `EnemyRocket`s are in `SeekingOrdnance.ENEMY_GROUP` for one life and answer `jam_guidance()`. The EMP mine reaches enemies only when placed. Gate `tests/integration/test_enemy_emp.gd`, `tests/unit/test_emp_pulse.gd`.
  **A turret group may be linked to a jammer (Phase 20 t2):** `TurretGroup.link_jammer()` / `jammer_path` (a slot or a tower beside it; not a power
  provider): while lit every turret's `TurretMount.cooldown_factor` is `link_cooldown_factor` (0.75; 0.9 / 0.7 / 0.65 by difficulty) and killing the tower
  stuns the group 2 s; a linked turret's pools are sized for `LINK_POOL_FACTOR` 0.65. Linked (t3): the hub's `HubDefenseSite` to its `SectorJammer` (`jammer_path` in `sector_hub.tscn`;
  the tower stays a direct child of `EnemyContainer`) and the `jammed_pair.tscn` preset (`WaveBuilder.TURRET_GROUP_JAMMED_PAIR`; level 1's 62 s jammer on Hard and Very Hard, the lone tower on Easy and Normal). Gate `tests/integration/test_jammer_link.gd`.
  **Jamming Structure (t7):** three static towers (`jamming_structure/` local, `sector_jammer/` Open Space only, `pulsed_jammer/` 0.8 / 3.0 / 2.5 s; one `JammingStructure` script, a scene + `.tres` each) whose child `HazardField` (kind `&"jammer"`, `avoid_weight` 0, config written in `_ready()` then `restart_cycle()`) is the lock's field. Its EMP answer is `HazardField.suppress(seconds)` (field quiet, tower still shootable, cycle running); an `EnemyRocket` skips `_steer()` in a lit field; `MissileCorvetteBrain._roll_kind()` turns PURSUIT / CLUSTER into DUMB at a player in one, as `RocketBatteryMount.pick_kind()` does after its draw (never a `kind_override`), and a pursuit bomb holds its heading inside one (Phase 19); Sniper / Fighter spot selectors skip `&"jammer"` infos. `WaveBuilder.jammer(variant)`, never in `ENEMIES_CLEARED`. Gate `tests/integration/test_jamming_structure.gd`.
  **Hacker Frigate (t8, t9):** `assault/scenes/enemies/hacker_frigate/` (`HackerFrigate`, `HackerFrigateBrain`, flat `HackerFrigateConfig`). HOLD_ARC is the corvette's target-angle orbit, lopsided (`orbit_dir` +1 = clockwise 0.18 rad/s, -1 = 0.30), forced toward the nearer edge of the player's nose / route cone at 0.30 rad/s (cone sizes read every tick); BREAK_OFF inside 420 px is committed `mover.boost` bursts in Open Space and a view-clamped request in Assault (`_clamp_into_view()` pads `view_margin` by 8 px so the hull stays inside `grow(-60)`). **Build its probe calls only through `tests/helpers/ph9_exit_keys.gd`** (`hacker_exit()`, static `prepare_probe`; a source sweep in `test_hacker_frigate.gd` fails a hand-built one). Never in `ENEMIES_CLEARED`. Gate `tests/integration/test_hacker_frigate.gd`.
  **Its Hijack Pulse (t9):** TELEGRAPH 0.9 s (any damage, an EMP or the Assault expiry cancels it) then PULSE 1.6 s, in which `HijackPulse` darts (`assault/scenes/projectiles/hijack_pulse/`: **no collision areas**, claim by distance, pooled in `DartPool` with no `persist_after_owner_death`, so killing the Hacker cancels them) fly from the hull centre at up to 3 `SeekingOrdnance.eligible` rockets within `hijack_range` 650 in sight; the player must be within `pulse_trigger_range` 870 in sight; LOS is cast on the physics step only (a hand-ticked row counts it clear). One pulse per Assault life. **The Disruptor hook** is `pulse_lock_seconds` (0 on the base Hacker) applied at PULSE end through `HackerFrigate.lock_player_abilities()`. **A long Hacker movement row must write `first_pulse_delay = 1000`** or expect the pulse. Gate `tests/integration/test_hijack_pulse.gd`.
  **Level 1 (t14)** places one Hacker (planet_approach 42.0 s, alive 42.00–58.30 s) and, after it has gone, one local jammer (62.0 s, `.at(-80, -220)`: world x 480,
  alive 62.00–89.23 s, clear of every lit column), both carried into `level_1_layout.tscn` (Phase 15 t20a); the pins and replays were retired in Phase 15 t1 / t20b, and lint L13
  `no_emp_in_assault` (over every layout) replaced `test_engagement_deadline.gd`'s EMP-zone / EMP-mine / sector-jammer scan.
  **Phase 9 gates not named above:** `tests/integration/test_homing_missile_lifetime.gd` (the player homing missile's `ProjectileLifetime` replaces the Assault-only box, so it
  flies anywhere in Open Space and still expires in Assault), `test_emp_blast_module.gd` (the player's EMP Blast routes by `answers_emp()`: brain-driven ships and jammers stay
  tangible, legacy enemies keep the process-disable stun), `test_emp_zone.gd` (`EmpZone` arm / pulse cycle, `TARGET_ALL`, composed child `HazardField`), `test_ph9_sprites.gd`
  (the Hacker, Disruptor fin, dish, three jammer towers and EMP beacon art load and are not opaque cards), plus `test_jamming_structure.gd`, `test_hacker_frigate.gd`,
  `test_hijack_pulse.gd`, `test_seeking_ordnance.gd`, `test_enemy_emp.gd` and the lock gates above. **Scenes:** `jamming_structure/` (+ `JammerFieldArt`), `sector_jammer/`,
  `pulsed_jammer/`, `hacker_frigate/`, `hacker_disruptor/` (not placed), `hijack_pulse/`, `hazards/emp_zone/`; builders `WaveBuilder.jammer()` / `hacker_frigate()`.
  ([PROJECT.md](docs/architecture/PROJECT.md) → Conventions → *Electronic warfare*).
- **Assault levels are layouts (Phase 15, current state; full text in [assault.md](docs/architecture/modules/assault.md) → *Levels are layouts*).** A level is an `AssaultLayout` scene drawn in the editor (`assault/layout/`, compiled by `LayoutCompiler`, checked by `LayoutLint` rules L1-L15 against a `LayoutBudget`, edited with the *Assault Timeline* dock). Every non-boss ship flies an authored `EnemyRoute` through a `RouteFollower` with its brain suspended, acts only through `RouteCue` → `RouteActions`, and draws no RNG; level time runs on physics ticks; the old path mover, rail fallbacks and level 2 are deleted. Level 1 plays from `level_1_layout.tscn`; its old AI replay gates are retired (rules replace them, `test_assault_determinism.gd` pins the clock). The bullets below are the per-task details. **The dock and the drawings were never seen and the default routes never played.**
- **Layout difficulty (Phase 16 t10a).** `difficulty_mask` (default 15) on `LayoutSpawn`, `RouteCueMarker` and `LayoutEvent`; the
  compiler's difficulty arguments default to NORMAL. A mission reads the difficulty once (`Level1Director`), and
  `WaveManager.difficulty` stamps `difficulty_override` on every spawn (`TurretGroup` forwards it). Seeds use
  `SpawnEntryResource.seed_index` (the unmasked position), so **a new difficulty-only spawn goes last in its wave** or Normal seeds
  move. [assault.md](docs/architecture/modules/assault.md) → *Difficulty variants of a layout*. Level 1 has variants at all
  three non-Normal difficulties (t12 and Phase 20 t13, table there); `test_difficulty_layouts.gd` pins its wave counts and seed positions.
- **A `BulletPool` resolves its bullet container (Phase 15 t24)** from the `container` export, else its nearest ancestor in `BulletPool.CONTAINER_GROUP` (`WaveManager.enemy_container`, the hub's `EnemyContainer`, every `EscortContainer` are in it), else `get_parent().get_parent()`. Gate `tests/integration/test_bullet_pool_container.gd`.
- **Assault route ships (Phase 15 t3):** a `RouteFollower` (`assault/scenes/systems/routes/route_follower.gd`, child of the ship) is the only writer of a route ship's position and rotation: it awaits the actor's `ready`, suspends it (`suspend_ai()`, `set_route_driven(true)`), anchors the route once through `AssaultFrame.origin()` (camera follow offset, **shake excluded**), and at the route's end frees the ship off the shake-free `EnemyWorld.view_rect()` or flies it out along its last heading. `ArenaCamera.enemy_view_rect()` excludes camera shake (`follow_offset()`; bit-identical with none). An EMP'd route ship stays tangible: the follower holds the route and counts the window (`BaseEnemy.step_emp()`), a suspended brain is never told (`Carrier.apply_emp()` too). **Cues (t4):** a route ship acts only through `RouteCue`s, which the follower turns into `RouteActions.start()` calls (`assault/scenes/systems/routes/route_actions.gd`, a `RefCounted` base with generic `face_player` / `light` / `wait`; one subclass per family in `<root script basename>_route_actions.gd` beside the root script, found by `RouteActions.script_for_script()` / `script_for_scene()` / `describe_scene()` **without ever instantiating an enemy scene**: an enemy root is not `@tool`, so in the editor it is a placeholder). Gates `tests/integration/test_route_follower.gd`, `test_route_cues.gd`; [assault.md](docs/architecture/modules/assault.md) → *Flying a route*, *Cues and route actions*.
- **Assault level time runs on physics ticks (Phase 15 t5).** `WaveManager.advance()` from `_physics_process` (no `_process`); a `.delay()` / formation stagger is a pending list counted down per tick and **kept across `load_section()`** (`pending_count()`); `LevelDirector` durations and every wait count physics delta, `_wait_tick` rides `get_tree().physics_frame` (the `_cancelled` / `_exit_tree()` seam unchanged), and the ENEMIES_CLEARED wait also waits for `pending_count() == 0`; `Level1Director`'s schedule runs on physics and skips a paused tree; one clock rule everywhere (`x <= 1e-6`, wave triggers included). Level lasers set `LaserRay.physics_clock` (every phase on physics; static `LaserRay.lethal_window()`) and **hit only the player** (`hit_mask_override` 128: the director's columns and all 12 rays of `laser_wall.tscn`; owner choice 10). Every wave spawn is stamped before `add_child()` with `WaveManager.spawn_seed(level_seed, section, wave, entry, slot)` (Brain child and/or root `rng_seed`); a spawner of brained members forwards `WaveManager.member_seed()` (`TurretGroup.rng_seed`; 0 = writes nothing). `WaveManager.spawn_position()` reads the camera pan without shake. A test awaiting a director wait resumes inside the director's own `_wait_tick` emission: let that tick finish (`await get_tree().physics_frame`) before the director is freed. Gate `tests/integration/test_level_clock.gd`; [assault.md](docs/architecture/modules/assault.md) → *The level clock*.
- **The old path mover is deleted (Phase 15 t23):** `EnemyPathMover`, `MovementResource` and subclasses, the cull rects, level 2 and the `.move()` family of `WaveBuilder` are gone; gate `tests/integration/test_no_rails.gd` (names, builder calls, `WORLD_SCALE` allowlist).
- **Waves spawn route ships (Phase 15 t6).** `SpawnEntryResource` gained `route` / `anchor` / `motion` (`SpawnEntryResource.LayoutMotion { ROUTE, OWN }`) / `spawn_name` / `mirror` / `train_count` / `train_spacing` / `rng_seed` / `launch_routes`; `WaveManager` gives a route entry a `RouteFollower` (added before the ship enters the tree, never an `EnemyPathMover`) at `AssaultFrame.origin(anchor)` + point 0, expands a formation by translating each slot's route by `offset x 2`, fans out train members and mirrored copies (`<name>`, `<name>_t<k>`, `<name>_m`; every copy its own seed slot; delayed ones on t5's pending list), and offers `spawn_now(dict, wave_index)` and `live_spawn(name)`. `WaveBuilder` gained `.route()`, `.cue()`, `.cue_at_stop()`, `.named()`, `.mirrored()`, `.train()`. A non-route entry spawns exactly as before. Gate `tests/integration/test_route_spawning.gd`; [assault.md](docs/architecture/modules/assault.md) -> *Route spawning*.
- **Asteroids, allies and the Bonus Drone fly routes (Phase 15 t10).** `WaveBuilder.straight_route(speed_units, angle, at_x, at_y)` is the old `.at().move(straight())` as a two-point route (level 1's ally / asteroid lines use `.route(...)`); `AllyFighter` and `BigAsteroid` answer the follower's duck-typed `set_route_driven()` / `route_tick(delta)` (the ally's gun is `driven_by_brain`, ticked on the physics tick); `BigAsteroid.rng_seed` seeds its own splits (0 = global calls); a `SmallAsteroid` fragment and a standalone ally are freed by `EnemyWorld.projectile_world_rect()`, not a camera margin; the Bonus Drone spawns through `spawn_now()` on a route of exactly 4.0 s with `RouteFollower.overrun` false. Gate `tests/integration/test_rail_baselines.gd` (frozen rail constants; it never names the old mover); [assault.md](docs/architecture/modules/assault.md) -> *Asteroids, allies and the Bonus Drone on routes*.
- **Levels are scenes (Phase 15 t7).** `assault/layout/` (all `@tool`): `AssaultLayout` → `LayoutSection` (its own place on the canvas; its space is the 1280 × 720 view frame) → `LayoutWave` → `LayoutSpawn` (a `Path2D` whose curve is the route) with `RouteStopMarker` / `RouteCueMarker` (`action` dropdown from `RouteActions.describe_scene()`) / `RouteLaunchPath` children, plus `LayoutEvent` (`LayoutEvent.LayoutEventKind`, LASER_WALL appended). `LayoutCompiler.compile(layout, issues)` → `Array[LevelSection]`, `events()` (the `laser_column_schedule()` shape), `route_from_path()`; pure, off-tree safe, **never instantiates an enemy scene** (sprites and scripts via `PackedScene.get_state()`). Editor-only drawing (frame, pan range, 0.5 s ticks, stops, cues, alive window, ghost at `preview_time`). `@tool` was added to the formation scripts and the route data scripts (the editor calls their methods). Gate `tests/integration/test_layout_compiler.gd`; [assault.md](docs/architecture/modules/assault.md) → *Level layouts*.
- **Layouts are checked by rules (Phase 15 t8).** `LayoutLint.check(layout, difficulty := NORMAL)` → `Array[LintIssue]` (`assault/layout/`; L1-L15, L9 `laser_crossing` and L12 WARNING only; L14 is a well-formed `difficulty_mask`; L15 `launch_outlives_ship`: a Carrier `launch` ends inside its route; the gate fails on an ERROR at **any of the four difficulties**, all against one `LayoutBudget`), against a `LayoutBudget` (`level_1_budget.tres`: the frozen legacy peaks × the approved multipliers). It reads enemy scenes only through `get_state()`; L2 is exact over the union of the views of the camera pan box; L8 / L10 use each copy's worst exit overrun; a `partner` / `target` cue param holds the other copy's **full** compiled name (the `live_spawn()` key). Gate `tests/integration/test_layout_lint.gd` (its sweep covers every `*_layout.tscn` under `assault/`); [assault.md](docs/architecture/modules/assault.md) → *Layout lint*.
- **The editor timeline dock (Phase 15 t9).** `addons/assault_layout/` (enabled in `project.godot`; no `class_name`, no logic) adds an *Assault Timeline* bottom panel for an `AssaultLayout` scene; all its logic is `LayoutTimelineModel` (`assault/layout/layout_timeline_model.gd`: `alive_at()`, `add_wave()` / `set_trigger()` keeping waves in child order = firing order, `add_spawn()` + §2.20 `place()`, `mirror()`, `add_stop()`, `add_cue()`). Every dock edit is one undo action with the layout as the custom context (`create_action(name, UndoRedo.MERGE_DISABLE, layout)`), else it lands in the global history. Copies come from `LayoutCompiler.copies()` (shared with the lint and the drawing). A dropdown previews any difficulty (Phase 16 t11: `preview_difficulty`, honoured by `alive_at()`, the lint list and the drawing's dimming; view state, `AssaultLayout.preview_difficulty` is never exported). Gate `tests/integration/test_layout_timeline_model.gd`; manual editor smoke `scripts/check-editor-plugin.sh`. Nobody has seen the dock.
- **Level 1's §20 patterns (Phase 15 t21).** Authored in `level_1_layout.tscn`: the 11.0 s sniper pair on `sniper_corner_shot` (leaves past an upper corner after its first shot, re-enters at the other), the 13.5 s fighter (left) and the 14.0 s diagonal five (right, mirrored `fighter_low_sweep`; its `DiagonalFormation` steps are `step_x` 30 / `step_y` 10) holding the lower corridor (fire at view y 560-580) while the sniper is away, the 65.0 s carrier on `carrier_hold` (hold centre at view y 120, hull bottom 260, ≥ 48 px above a player at y 330; a `Drones` `RouteLaunchPath`, a `launch` cue from each hangar, the pulse ring; gone by ~85 s, before the 98.0 s columns) and the 7.5 s / 15.5 s rams on `ram_line_charge_top` (the charge's own lead rule). Gate `tests/integration/test_level1_patterns.gd`; [assault.md](docs/architecture/modules/assault.md) → *Levels & director*.
- **Route templates (Phase 15 t19).** `assault/layout/templates/<family>_<shape>_<edge>.tres` (23 `EnemyRoute`s, one per family and level-1 edge), each with `entry_edge` ≠ NONE, a `slide_range` around 0, point 0 on its edge's canonical line (TOP y -440, LEFT x -360, BOTTOM y 1160; ±0.5 px) and speeds / holds from the family config. The placement rule is the static `LayoutTimelineModel.place(template, p)` (t9) that the dock and the converter share. A moving action hangs on a hold-0 stop, never a time cue (placing at another p only changes the first leg). Judgement shapes, not play-tested. Gate `tests/integration/test_route_templates.gd`; [assault.md](docs/architecture/modules/assault.md) → *Route templates*.
- **Level 1 as a layout (Phase 15 t20a).** `assault/scenes/levels/edelia/1/level_1_layout.tscn` is level 1 drawn as an `AssaultLayout`; since t20b it **is** the level (`Level1Director` compiles it, see *Level 1 plays from its drawn layout* under Tests): the old sections, wave triggers in list order, delays, entry points and formations, every non-boss ship on its family template placed by `LayoutTimelineModel.place()` (rails keep their exact `straight_route()`, the fortress / turret group / jammer are OWN, the Carrier `WORLD_X_VIEW_Y`, the twin pair two named drone spawns), the schedules and the opening wall as `LayoutEvent`s (`LASER_WALL` at deep_space 0.0 s, (0, -380)); t20b removed the wall node from `level_1.tscn`. 0 lint errors (379 L9, 39 L12 warnings), one L2 push (the tender), 9 hand-fixed spawns listed in DECISIONS t20a. The Carrier's two hangar `launch` cues onto its `Drones` path came in t21. `LayoutLint` gained two bit-identical speed-ups (gate-time rule 4): an L9 pre-reject (`route_reach()`) and position-only sampling for L6 / L9 through `RouteTimeline.position_at(t)` (pinned to `sample(t).position` bit for bit by `tests/unit/test_route_timeline_position_at.gd`). The one-time equivalence gate `test_level1_layout_conversion.gd` was deleted in t21; the lint sweep gates the layout; [assault.md](docs/architecture/modules/assault.md) → *Levels & director*.
- **Open Space enemies belong to encounters (Phase 13).** `EncounterDirector` (`open_space/systems/encounters/`, a child of `SectorHub`, never of `EnemyContainer`: ships stay flat there, membership is a registry, because `BulletPool` resolves its container as the ship's grandparent) spawns the hub's 16 ambient encounters (17 entries, same seeds, anchors and 22 `patrol_seed` draws as the old hub spawn; `test_sector_hub_patrol.gd` unedited), paced DYNAMIC encounters (thirteen: `scout`, `sniper_ambush`, `heavy_patrol`, `convoy`, the eight of Phase 14 and Phase 20's `carrier_missiles`; difficulty budget 30 over `ShipConfig.threat_cost`, 2 live / 12 dynamic / 48 owned members, first at 45 s then 90-150 s, a separate `encounter_seed` rng) and one EVENT, the Salvage Drone (`salvage_drone/`, 120-200 s, 1250 px ahead, contact NONE, never counted as combat, `Encounter.engaged()` false for it). `SpawnPlacement` places by `RelativeTo` + distance, never camera coordinates, with a **1200 px view floor that overrides the spec's 500 / 1000 px example distances** (the half-diagonal while boosting + lead + body). The lifecycle lives in `AnchorIdle` (`Lifecycle` IDLE … LEASHED, append-only), **opt-in through an `EncounterTether`** from `EncounterCatalog.tether_for()` (per member; the Carrier, Space Fortress, Dreadnought and Twin-Laser Drone are bespoke and always get the all-default tether); no tether is bit-identical. The leash is per `Encounter` instance, a dynamic one `min(max(def, farthest member + 800, anchor to player + max lose + 300), 4500)` with every anchor 1200-2000 px from the player; unit leash is edge-triggered (`order_return()` once on a member entering LEASHED), `hold_home` keeps home members IDLE meanwhile, a hit re-engages every wired member inside 0.75 x leash. **`EncounterDirector._tick_cleanup()` is the only non-death removal of an Open Space enemy** (a CLEARED dynamic encounter the player is beyond reach + 1200 from for 30 s, an EVENT after 90 s + 10 s; ambient ones are never cleaned, they respawn after 150 s out of sight); never a camera, screen or distance cull, and the director does nothing in Assault. The director and encounters never write `velocity` / `rotation`. `Steering.regroup()` / `ring_slot()` / `lead_target()` complete the §3.2 primitives. Not built, recorded: `ProjectileLifetime.max_distance_from_player`, a per-encounter `HazardContainer`, far-group dormancy, a no-damage leash timer. Gates `tests/integration/test_encounter_director.gd`, `test_encounter_dynamic.gd`, `test_encounter_cleanup.gd`, `test_encounter_children.gd`, `test_encounter_lifecycle_brains.gd`, `test_spawn_placement.gd` / `_hub.gd`, `test_salvage_drone.gd`, `test_threat_cost.gd`, `test_open_space_no_camera_despawn.gd`, `tests/unit/test_encounter.gd`, `test_encounter_tether.gd`, `test_anchor_idle.gd`. **Nothing in it was play-tested.**
  **Difficulty (Phase 16 t9):** `EncounterDirector.difficulty()` scales the one budget (20 / 30 / 38 / 45) and the reinforcement
  allowance, the dynamic interval (after the draw) and first dynamic time, and each new encounter's `SquadComms.react_cooldown` /
  `claim_slots` (Easy 4.5 s / 1); the exports stay the Normal values, caps and lifecycle numbers never move
  (`test_difficulty_director.gd`; [open_space.md](docs/architecture/modules/open_space.md) → *Difficulty*).
- **Open Space encounters share a message channel (Phase 14 t2).** `SquadComms` (`global/enemy_ai/squad_comms.gd`, [global.md](docs/architecture/modules/global.md) → *SquadComms*) is owned by each `Encounter` (`Encounter.comms`, flushed last in `Encounter.tick()`, cleared by `cleanup()`) and handed to every member's `EnemyBrain.comms` by `EncounterDirector` (spawn and adoption; null in Assault, for a scene-placed enemy and with the test-only `comms_enabled` false). Eight append-only message types, **facts never orders**, delivered one tick late, a sender never reads its own, claim slots resolved at `flush()`; **a brain handed a channel reads no history** (the `comms` setter floors its cursor at `last_seq`). Encounter-side sensors (t3: `PLAYER_BOOSTING` edge with end hysteresis from the player node's duck-typed `cruise_speed()` read once per director tick, `ALLY_DAMAGED` leading + trailing post per 0.5 s window, `ALLY_DESTROYED` on `died`, `FORMATION_BROKEN` once, `support_alive`) and brain-side posts at the plan §2.3 phase entries post facts; **the Fighter reacts since t4** (one reaction slot in `fighter_brain.gd`, `_read_comms()`: a mark claimed flank, a boost lead of `REACTION_LEAD` 1.2 s and a pincer, a bomber's far side, a corvette salvo hold; spent at the RUN_IN latch it shaped, safety bound `REACTION_HOLD` 24.0 s; gate `tests/integration/test_fighter_reactions.gd`, [fighter ENEMY.md](assault/scenes/enemies/fighter/ENEMY.md) -> *Squad reactions*); the Swarm Drone (leads a boosting player for 3.0 s), Razor Drone (rear-sector strike on a player who turned back) and Sniper (settles on a swarm `BEGIN_ATTACK` read in RELOCATE) react since t5, and the Bomber (a MINE re-choice in APPROACH), Mine Layer (re-plans at once from REPOSITION / a frozen FENCE plan) and Missile Corvette (a Dumb salvo after `boost_salvo_cooldown` 1.0 s from HOLD_ARC) since t6 (their ENEMY.md → *Squad reactions*; gate `tests/integration/test_ordnance_reactions.gd`); **The collapse (t7):** `AnchorIdle.Lifecycle.REGROUPING` (appended; `regroup(point, seconds)`, `is_regrouping()`, `regroup_point`) is what `Encounter` orders on every leashed live member for 2.5 s when `FORMATION_BROKEN` posts (a Support Ship kill, or half the combat members): no perceive, `lifecycle()` reports it as its own value (the fighter's reaction slot rests on that), engaged in `Encounter`, `EnemyBrain.return_home()` flies it to the centroid slot, REENGAGE at the end; gate `test_anchor_idle.gd`, `test_encounter_lifecycle_brains.gd`. The Support Ship (t8: a damaged or retreating ally becomes its ward directly and is held for `damaged_ward_hold` 5.0 s or one repair) and the Carrier (t8: `support_alive` scales the hangars' period by 0.6 and lifts the caps by 1, `FORMATION_BROKEN` pulls a hangar forward once) react since t8; no other brain reacts (Gatling, Twin-Laser, Tender, Hacker, Ram, Heavy Gunship as receivers, bosses and turrets are deferred; §2.18 of the Phase 14 plan). **The reinforcement (t10):** `strike_group.reinforcement` (`EncounterCatalog.carrier_reinforcement()`, OUTSIDE_VIEW 1300 px, `start_engaged`, threat 16) is summoned once by `EncounterDirector._tick_reinforcements()` / `request_reinforcement(enc)` in the director tick a `FORMATION_BROKEN` is flushed (refusals retried every 5 s, abandoned after 30 s, own rng `encounter_seed ^ 0x2E1F0C3`), joins the parent encounter already in SCREEN and, handed the channel after the break, reads no history (gate `tests/integration/test_encounter_reinforcement.gd`). Gates `tests/unit/test_squad_comms.gd`, `tests/integration/test_squad_comms_routing.gd`, `tests/integration/test_squad_comms_sensing.gd`. **Idle motion (t11):** `IdleProfile` (`global/enemy_ai/idle_profile.gd`, `RefCounted`; LOOP / FIGURE_EIGHT / BURSTS / FORMATION / ESCORT, mover requests only, its own rng) is built and gated by `tests/unit/test_idle_profile.gd`; **since t12 the Bomber, Missile Corvette, Heavy Gunship (LOOP), Mine Layer (FIGURE_EIGHT), Sniper (BURSTS PERCH) and Ram Corvette (BURSTS ENGINE_TEST) fly it while IDLE** (`config.idle_profile`, `EnemyBrain.tick_idle_profile()`, ticked only from `_tick_idle()`, RING = the old line; gate `tests/integration/test_idle_profile_families.gd`); **since t13** Fighter / Gatling pairs fly it too (`EnemyBrain.tick_idle_squad()`: the LEAD or a solo LOOP, the wingman FORMATION on the LEAD), the Support Ship circles `best_candidate()` (ESCORT, no claim, re-chosen every 5 s; its ring with none), and a Carrier's hangar children (`EnemyBrain.idle_host`, set by `EncounterDirector._adopt()` when the launcher answers `dock_point(member)`; `follow_idle_host()` re-anchors swarm / fighter / Gatling on the carrier) circle it at `escort_radius` 220 with a dock leg every 3-5 laps into a live hangar `Mouth`, one at a time (`Carrier.dock_claim()` / `dock_release()`), nothing freed and no count changed (gate `tests/integration/test_idle_escort.gd`). **Idle cost (t14):** `EncounterTether.idle_tier` (true from `tether_for()` for every non-bespoke scene; `_adopt()` turns it off for a hangar child with an `idle_host`) lets `EnemyBrain.idle_tier_skip(delta)`, asked by `BaseEnemy._physics_process` before each tick of a tethered brain (one null check otherwise), skip the think of an IDLE, not-held member whose last-think player distance minus 1000 px/s × elapsed is beyond max(1.5 × perceive, 1400), at most 5 ticks in a row (`IDLE_THINK_TICKS` 6); the mover then `repeat_last_request()`s and still steps (drift, avoidance, constraint), and the next think gets the accumulated delta (`think_delta`); never in Assault (no tether, no `AnchorIdle`); hub idle motion is no longer bit-identical to Phase 13's (gate `tests/integration/test_idle_tier.gd`). **The §42 acceptance replay (t15):** `tests/integration/test_emergent_strike_group.gd` plays one director-spawned `strike_group` against a scripted player only (P1-P6: boost away once the corvette holds at range, turn back at 300 px/s, hold, wound a fighter, kill the support), twice in `before_all()` on seed 9 (comms on, and `comms_enabled` false as the control), and asserts A1-A11 (pincer, swarm lead, MINE, DUMB salvo, mark flanks, rear strike, repair, regroup, carrier launch) and that the control differs on each (A8's control dropped by owner decision; DECISIONS Phase 14 t15); one summary line per run, at most one 200-line dump per run. **Phase 14 is closed; its dossier is `docs/epics-done/cmug256ua004pm52wdvir9jd0/`. Nothing in it was play-tested.**
- **A new enemy scene owes a both-modes entry (Phase 17).** `tests/integration/test_mode_compatibility.gd` runs every `BaseEnemy` scene
  under `assault/scenes/enemies/` through a shared spec and its family spec (`tests/helpers/mode_specs.gd::SPECS`) in the Open Space
  and Assault harnesses, with the same params; a missing or stale entry fails, and so does a mover-driven `WaveBuilder` enemy with no
  route actions; the Carrier, the Heavy Gunship, the Space Fortress and the Dreadnought (hull and engines) also run `phases`
  (every ladder rung reached by damage, Phases 18 and 20; `phases` may be an array of runs, each naming its `driver` method)
  ([tests/README.md](tests/README.md) → *Both modes*).
- **A new enemy also owes a design checklist (Phase 17).** `tests/integration/test_enemy_docs.gd` requires, per `BaseEnemy` directory,
  an `ENEMY.md` with a combat verb, the 17-row `## Design checklist (IDEAS §43)` and a *Known gaps* line (a variant: a `## Variants`
  paragraph in its base's file), fails an `ENEMY.md` that names a deleted thing or a missing test, and a directory with no row (same
  verb) in [`docs/enemy-roster.md`](docs/enemy-roster.md) → *Roster at a glance*. It cannot tell whether an answer is true. It also
  owes a readable outline and a size class (`test_sprite_readability.gd`), a `StateLight` scale or a stated reason for none
  and no light under opaque art drawn after it, a part's `Light` after its `MountSlots` (`test_state_light_sizes.gd`), and the both-modes and difficulty entries above. Light colours follow the state language written in
  `global/components/state_light.gd` (white = the aim is frozen).
- **Tests are GUT, in `tests/`** — run them headless with
  `godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`
  (this is step 3 of `/agent/verify.sh`). The suite is almost entirely **characterization**: it
  pins today's behaviour, bugs included. The exceptions are
  `tests/integration/test_resource_uid_integrity.gd`, an invariant check over `[ext_resource]`
  UIDs and the UID-only references in `project.godot` / `export_presets.cfg` (read from disk, so
  it is immune to the stale aliases a warm `.godot/uid_cache.bin` keeps alive) that also asserts
  every UID we write is one the editor could have minted and detects collisions by decoding
  rather than by string match — `uid://` is base-34 text for a 64-bit int, so a hand-typed UID is
  usually an alias for one owned elsewhere, which no text comparison can see,
  `tests/integration/test_suite_integrity.gd`, which asserts every `tests/**/test_*.gd`
  compiles and extends `GutTest` (GUT otherwise drops an unloadable test script with only a
  warning and still exits 0, so the gate stays green while a test file silently vanishes),
  `tests/integration/test_gut_local_patches.gd`, which asserts the three hand-applied patches
  `addons/gut/LOCAL_PATCHES.md` documents are still in place (re-vendoring GUT drops them, and
  the resulting breakage is silent — parse errors on stderr, suite still exit 0, doubler gone;
  the third patch guards a leaked `SceneTreeTimer` on every headless run instead),
  `tests/integration/test_project_load_integrity.gd`, which loads every `.tscn`/`.tres`/`.gd`
  outside `addons/` and asserts each one loads, instantiates and compiles with no engine error or
  warning logged (the gate's `--import` step never loads a scene and its `--quit` step boots only
  `res://boot/…`, so most of the project was previously unloaded by every gate step),
  and the boss family — `tests/integration/test_station_assault_section.gd`, `test_laser_ray_hit_mask.gd`,
  `test_radial_attack_pattern.gd`, `test_boss_death_sequence.gd` and `test_fortress_incoming_damage_paths.gd`,
  plus the boss-machinery and fortress gates: `tests/unit/test_boss_phase_driver.gd` (ladder one-way, snapshot diff),
  `test_boss_phase_rules.gd` (the §25 intent gate: every ladder under `assault/` / `open_space/` declares at least two of six aspects per phase; each boss's own suite proves it off `phase_snapshot()`, and `test_mode_compatibility.gd`'s `phases` spec does for every ladder in both modes),
  `test_boss_reinforcements.gd` (escort container, `boss_escort_spawned` scoring path, scuttle), `test_shield_sector.gd` (a generator's bubbles lapse with it),
  `test_turret_mount_variants.gd` (spread cannon / rapid pulse), `test_space_fortress.gd` (shell, parts, phases, movement in both harnesses),
  `test_fortress_weapons.gd`, `test_fortress_reinforcements.gd`, `test_fortress_sprites.gd` and `test_level1_fortress_section.gd` (the replayed section)
  and the Dreadnought family (Phase 12): `tests/integration/test_dreadnought.gd` (shell, armour, free order, both phase tracks, §25), `test_dreadnought_movement.gd`, `test_dreadnought_weapons.gd`, `test_dreadnought_wake.gd`, `test_dreadnought_ram.gd`, `test_dreadnought_reinforcements.gd`, `test_dreadnought_density.gd`, `test_dreadnought_sprites.gd` and `test_dreadnought_incoming_damage_paths.gd` (all spawn through `tests/helpers/dreadnought_fixture.gd`, behaviour rows in both harnesses), plus the shared pieces `test_engine_wake.gd` and the `ON_OWN_DESTROYED`, `MISSILE_FAN` and `TORPEDO_TUBE` rows of `test_boss_reinforcements.gd` / `test_turret_mount_variants.gd`
  (the space station's own files were retired with it in Phase 11 t11; their intent lives in the fortress suites) —
  which cover new code and so
  assert intent. The last of those closes the boss's collision-layer coverage gap: real missiles,
  a real asteroid and a real `BeamBehavior` prove the `HurtBox` mask bits 32 and 1024 and the
  layer-0 root (plus `is_laser_blocking()` false) that keeps the hull from blocking the player's mining laser. `tests/integration/test_module_unlock_sources.gd` is a second invariant check
  (every module in `ShipModuleState.SLOT_MODULES` has an unlocker pickup in the sector hub, so
  the unlock gate cannot strand content), and `tests/integration/test_module_list_lock.gd`
  asserts intent for the ship menu's locked rows.
  `tests/integration/test_weapon_unlock_sources.gd` is the same check over the *other* unlock
  store, and is the one that closed the hole: `UpgradeState` seeds `STARTING_IDS` (`&"default"`)
  and `unlock()` had exactly one caller project-wide — `unlock_all()`, which nothing invokes — so
  `sniper_shot`, `spread`, `gatling` and `mining_laser` were tuned, implemented, iconed and
  **unreachable**, and the player flew the Standard gun for the whole game. Every non-starting id
  now needs a `WeaponModeUnlockerPickup` in the sector hub. Two of its cases go past placement:
  one collects a real pickup against the live autoload (every placement test passes on a pickup
  whose `_collect()` is empty), and one proves `PlayerMenu` rebuilds its weapon column on
  `UpgradeState.unlocked_changed` — without that the menu is stale for the rest of the scene the
  pickups live in. It also asserts every mode `.tres` sets `WeaponModeResource.icon`, now the
  single id→icon map for both the ship menu and the HUD chip.
  `tests/integration/test_enemy_contact_damage.gd` is a third invariant check, over the balance
  data rather than the files: every assault enemy's contact `HitBox` must deal the damage its
  `*_config.tres` declares. Every `BaseEnemy` scene that rams authors a `ContactHitBox` node
  (structures and the Salvage and Bonus drones have none)
  defaulting to `damage = 20`, which knows nothing about the subclass's own `.tres`, so an enemy
  that forgets to re-apply `collision_damage` in `_ready()` leaves the field dead with no visible
  symptom — which is exactly how the gunship rammed for 20 while its config said 30.
  `tests/integration/test_contact_hitbox_geometry.gd` is a fourth invariant check, over the same
  hitboxes' *geometry*: a `ContactHitBox` node's `CollisionShape2D` must reference the same
  `SubResource` shape id as the body `CollisionShape2D` and copy its `scale`, not just its bare
  shape. A `Shape2D` holds the radius but not the node scale that multiplies it, so a mismatched
  scale once built the gunship's ram box at 18 px against a 41.5 px hull — now every contact
  hitbox is scene-authored next to the body it has to match, the same pattern the asteroid family
  established (`assault/scenes/hazards/big_asteroid/big_asteroid.tscn`), and there is no runtime
  construction left to get wrong.
  `tests/integration/test_enemy_hurtbox_geometry.gd` is a fifth, over the *other* side of that
  collision pair: every assault entity's `HurtBox` must **cover** the body `CollisionShape2D`,
  within 1 px per edge. Armour is a damage rule on a full-size hurtbox — deflect, flash, report 0 —
  never an absent hurtbox, because a shrunken one leaves visible hull that swallows shots and
  reports nothing. It carries a permanent boundary test that applies the rejected "narrow the
  boss hurtbox to its core" proposal (first made as "narrow the station core to 88 x 240") to a live Space Fortress — its hull hurtbox shrunk to the core's circle — and asserts it fails, so that decision is a
  gate rather than prose someone re-litigates.
  `tests/integration/test_player_bullet_lifetime.gd` is a sixth, over projectile *ownership*. It
  states the two rules that used to be implied by the space-station fight: a player bullet is not
  consumed by a hurtbox it overlaps (the premise the boss's armoured core rests on), and an
  unpooled player bullet frees itself off-screen — which nothing did, so every shot ever fired
  stayed in the level for the whole mission. Its invariant enumerates `WeaponBehavior` subclasses
  from the project class list rather than a hand-written list, so a *sixth* behaviour is covered
  the day it lands, and its boundary case asserts the same free must **not** reach a pooled bullet
  (checked on `BulletPool.acquire()`, never on `_idle.size()`, which reads healthy even on the
  broken build).
  `tests/integration/test_level_director_polling.gd` is a seventh, over the ENEMIES_CLEARED poll: it
  asserts the poll ends on `child_exiting_tree`, honours its fallback window, and leaves nothing
  alive behind an early return. That last one is the reason it exists — the poll used to abandon a
  `SceneTreeTimer` on every early return, and a leak is reported only at *process exit*, after GUT
  has set the exit code and in words the gate's `FATAL` regex does not match, so **the gate prints
  `GATE PASS` on a leaking suite**. `scripts/check-test-leaks.sh` runs gate step 3 and additionally
  greps for the leak lines; run it after touching anything that awaits. It is a separate script
  because `/agent` is mounted read-only, so the gate itself cannot be changed from in here.
  `tests/integration/test_entity_sprite_transparency.gd` is an eighth, and the only one over the
  **art**: no texture an entity under `assault/scenes/{enemies,player,projectiles,hazards,allies}`
  draws over the game world may be 90%+ fully opaque, because a painted-in background renders as a
  card that cuts a hard rectangle out of the starfield. The retired space station's `station_core.png` shipped at
  65536/65536 px opaque and survived two cycles, because **no gate step renders a scene** —
  `--import` loads no `.tscn` and `--quit` boots only `res://boot/…`. It reads scenes through
  `PackedScene.get_state()` instead of instantiating them, and resolves `Sprite2D.texture`,
  `AnimatedSprite2D.sprite_frames` and `AtlasTexture.atlas` — a `Sprite2D`-only walk finds 9
  textures and four of its five roots contribute nothing. Fix a sprite that trips it with
  `./scripts/strip-sprite-bg.sh <png>` (border flood fill, then `--import`) rather than a
  regeneration, which gives a different sprite and so breaks a set drawn to match it.
  `tests/integration/test_sprite_readability.gd` (Phase 17) is its companion over **readability and size**: every `BaseEnemy`
  scene's hull sprite (the first `Sprite2D` / `AnimatedSprite2D` child of the root), three extra silhouette sprites, every enemy
  rocket and every mine needs ≥ 60 % of its outline readable (contrast ≥ 3 within 2 px; rockets also pixel by pixel) on the hub's
  background and on the clouds, and every hull's drawn size lies in its class (`SIZE_CLASSES`, no tolerance; a new enemy directory
  owes an entry). Fix a dark sprite with
  `./scripts/rim-sprite.sh <png> [--ordnance] [--keep x,y,w,h]` (then `--import`): it recolours only dark outline pixels and never
  touches alpha. Rim hulls, bases and ordnance, never wrecks, parts or overlays. Numbers and rules: `scripts/lib/sprite_edge.gd`
  (`tests/unit/test_sprite_edge.gd`).
  `tests/integration/test_config_instance_isolation.gd` is a ninth, over resource **ownership**:
  no two entity instances may share a `*_config.tres` object, the private copy must be
  value-identical to the shipped `.tres`, and every config class must stay flat enough for the
  shallow `duplicate()` to be a complete copy. Its roster is a directory sweep rather than a hand
  list, so a new enemy is covered the day it lands, and its boundary cases pin the two things the
  fix rests on: the copy survives a re-parent (idempotence), and it exists before any **child's**
  `_ready()` — checked by identity from inside a probe child, because comparing values is green
  even on the `_ready()`-time design the test exists to reject.
  `tests/integration/test_signal_emit_arity.gd` is a tenth, over signal **declarations**: Godot
  never checks a `signal` line's declared parameters against how it is actually emitted — the
  only place the declared arity is visible at all is `Object.get_signal_list()`, which is exactly
  why `Health.amount_changed` and `State.state_transition` drifted silently until the 2026-09-03
  fix. This generalizes that fix's two hand-written assertions into a project-wide sweep over
  every **self-emit** (`name.emit(...)` where `name` is a signal declared in the same file — a
  member-access emit like `hb.received_damage.emit(...)` needs cross-file type resolution and is
  out of scope). Its first real run caught a live instance of the exact drift it exists to
  prevent — `MovementController.action_single_press`/`action_double_press` declared bare while
  every emit and every connected handler already agreed on one `String` argument — fixed
  alongside the test, same shape as the original fix.
  `tests/integration/test_ship_rotation_single_writer.gd` is an eleventh, over the open-space
  ship's **single writer of `rotation`**: after the mouse-aiming epic, `ShipTurnController` is the
  only thing allowed to write `OpenSpacePlayerShip.rotation` (and `AssaultPlayer`'s own one-liner
  is the only writer of the fighter's), and a ship module that assigns `actor.rotation` directly
  fights whichever one owns it — exactly what `ai_targeting_module.gd:38` did until it was
  rewritten to call the duck-typed `face_instant()` every player class now exposes (same precedent
  as `Bullet.is_armored()`, above). It sweeps every `global/ship_modules/*.gd` for a direct
  `.rotation =`/`+=`/`-=` with an empty, permanent allowlist; reverting the duck-typed call back to
  a raw rotation write makes it fail, which is the proof it can.
  `tests/integration/test_enemy_mover_single_writer.gd` is a twelfth, over the enemy AI stack's
  **single writer of motion**: an enemy with an `EnemyMover` (`global/enemy_ai/`) must leave its
  `velocity`, `rotation` and `move_and_slide()` to that mover — its `EnemyBrain` only requests,
  on the one tick `BaseEnemy._physics_process` owns. It sweeps every `*_brain.gd` and
  `global/enemy_ai/*.gd` (receiver writes) and every mover-driven scene's root script plus its
  ancestors (bare writes), with an empty, permanent allowlist and boundary cases that prove it
  fires. A `RouteFollower` is the only override: it suspends the brain through `suspend_ai()`.
  `tests/integration/test_collision_layer_names.gd` is a thirteenth, over collision-layer
  **naming**: `project.godot [layer_names]` is the one place a physics layer bit gets a human
  name, and Godot never checks that a bit actually used in a scene or resource has one there. It
  sweeps every `.tscn`/`.tres` outside `addons/` for a `collision_layer`/`collision_mask` value,
  decomposes each into its set bits, and asserts every bit found is named — plus that
  `global/physics/collision_layers.gd`'s `CollisionLayers` declares one matching constant
  (`1 << (layer_number - 1)`) per named layer, so code can refer to a layer by name instead of a
  magic number. A synthetic-bit boundary case (bit 4, unnamed today) proves the check can reject.
  `tests/integration/test_enemy_contact_damage.gd::test_every_baseenemy_scene_is_in_the_roster`
  and `tests/integration/test_contact_hitbox_geometry.gd::test_every_baseenemy_scene_is_in_the_roster`
  are a fourteenth and fifteenth, **roster completeness guards**: each sweeps
  `assault/scenes/enemies/` for every `<dir>/<dir>.tscn` with a `BaseEnemy` root and fails if it is
  missing from that file's hand-maintained `ROSTER`, following the same sweep shape
  `tests/integration/test_enemy_hurtbox_geometry.gd::test_every_enemy_scene_is_in_the_roster`
  already used — so a new enemy scene added under that directory and never wired into a gate's
  roster fails loudly instead of silently shipping unchecked contact damage or geometry.
  **Level 1 plays from its drawn layout (Phase 15 t20b), and its old AI gates are retired rule by rule.** `Level1Director` compiles `level_1_layout.tscn` (`LayoutCompiler.compile()` / `events()`; the opening laser wall is the layout's `LASER_WALL` event, spawned by the director on deep_space's first physics tick, no longer a `level_1.tscn` node). No gate pins level 1's waves, offsets or paths (owner choice 5). What replaced the retired gates: lint L8 `clears_in_time` (an ENEMIES_CLEARED section's route copies are gone by its last trigger + timeout over the camera pan box, ordnance tails included; an OWN spawn there only for `cleared_own_allowlist`, the fortress), L10 `density` (`level_1_budget.tres`: the frozen legacy peaks x the approved multipliers), L13 `no_emp_in_assault` and L7 `strict_only`, all through the `test_layout_lint.gd` sweep (zero errors; it must find `level_1_layout.tscn`); `tests/integration/test_layout_boss_tails.gd` (an allowlisted boss's death sequence + its longest persisting round, read off the built ship, < its section's timeout; a synthetic section 1 s short fails); `tests/integration/test_level1_layout_play.gd` (two section builds share no formation; the real `level_1.tscn` for 3 s of deep_space at 16x, every `BaseEnemy` route-driven and AI-suspended; cloud_descent's tail replayed with the camera parked at pan y -380 and +380, empty before the timeout, every ship freed by its own follower's end rule, never a camera cull); `test_level1_laser_columns.gd` (the schedule from the layout; the wall's rays start on the tick of deep_space's 0.0 s wave). Retired in t20b: `test_engagement_deadline.gd` (47 rows, mapped row by row in epic plan §2.21.2 and DECISIONS Phase 15 t20b), `test_level1_fighter_spawns.gd`, `test_level1_drone_spawns.gd`, `test_level1_specialist_spawns.gd`, `test_level1_heavy_spawns.gd` and the helpers `level1_carrier_timeline.gd`, `level1_drone_concurrency.gd`, `level1_column_replay*.gd`, `scripts/measure-level1-columns.sh`; `level1_slice_replay.gd` keeps only `section()` / `placed()`. The "no DURATION-section ship outlives the next ENEMIES_CLEARED section's last trigger" rows have **no error-level replacement** (L12 only warns). The fortress escort-fire test below is still numbered the twenty-first of the original list.
  `tests/integration/test_sector_hub_patrol.gd` is a seventeenth, the **hub clearance check**: for
  the Open Space hub's ambient Swarm squad and Razor Drone, it sweeps every `MissionTrigger` and
  `PickupBase` child of the real `sector_hub.tscn` plus the player's spawn point and asserts each
  one clears that group's own idle ring plus its `perceive_radius` — a planet or a pickup placed
  later within reach of a patrol's anchor fails it instead of ambushing the player mid-dwell. The
  same file also sweeps the whole project to confirm no `PatrolDrone` reference survives. The
  Phase 3 shooters joined it: the hub also patrols a fighter pair and a Gatling pair, and the same
  sweep now also asserts each of those groups clears its own ring (the Gatling's margin is only
  +88.7 px, so a pickup added closer than that fails it).
  Phase 7 added the Mine Layer to `_patrol_groups()` and the hub `Minefield` to `_element_radius()` (`radius` + the drift leash + the PROXIMITY trigger = 400 px), so a later placed
  field or patrol is covered by the same sweep (Mine Layer +585.6 px from the field, Gatling +775.1 px).
  Phase 8 (t18) added the Laser Tender (draw 16) and a twin pair (draw 17, a `TwinLaserPairSpawn` that stays a *queued* `EnemyContainer` child for the
  frame: count live children) to `_patrol_groups()`, and the defended derelict site `EnemyContainer/HubDefenseSite` (`hub_defense_site.tscn`) with two
  sweeps over every `TurretGroup` / `LaserFence` child of `EnemyContainer`: **A**, its fire reach (1360 px) clears the spawn, triggers and pickups by
  more than 300 px; **B**, every patrol's idle ring clears its footprint (416 px). A later placed site or patrol is covered by both.
  Phase 9 (t13) added the Hacker Frigate (draw 18, 2600 ring at 67.5 degrees) to `_patrol_groups()` and **sweep C**: every `JammingStructure` child of `EnemyContainer` (the hub's
  `SectorJammer` beside the site and its `PulsedJammer`; a jammer belongs there, never in `TacticalSpace`, where `_element_radius()` would read it as 0) keeps its `Field.radius` + 300 px
  clear of the spawn, triggers and pickups. The hub `EmpZone` in `TacticalSpace` is read as radius 260 and covered by the Ph6 sweep.
  Phase 19 (t16) added `HeavyGround` beside `TacticalSpace` (a second `GravityWell` and one permanent derelict near the Heavy Gunship's anchor) with its own sweep: the `TacticalSpace` rules,
  except that the Heavy Gunship alone is cleared by its idle ring + 100 px (its ground, inside its `perceive_radius`). Keep the `TacticalSpace` one-well rows as they are.
  `tests/integration/test_enemy_bullet_lifetime.gd` is an eighteenth, the **round lifetime sweep**,
  and `tests/integration/test_enemy_rounds.gd` its companion over the bullet family (Pulse, Scatter,
  Gatling Stream, Heavy Shell, Ring under `assault/scenes/projectiles/enemy_bullet/rounds/`): for every
  round, `max_distance / the slowest speed any shooter fires it at` must fit its `max_time`, with
  those speeds read from `FighterConfig` / `GatlingInterceptorConfig` fields (`aimed_speed`,
  `forward_speed`, `round_speed`; a route burst fires at the same config speeds) — never a regex or a typed number, so a
  retuned shooter cannot quietly outrun its round's life. A synthetic 100 px/s round with the shared
  18 s / 2400 px caps proves the sweep can reject. `test_enemy_rounds.gd` pins what a round *is*
  (an `EnemyBullet` with a `ProjectileLifetime`, `reset()` restoring the scene's own speed and
  damage, the Scatter round expiring at 450 px) and `EnemyRounds.pool_size_for()`; the Heavy Shell
  (fired by the `HEAVY_CANNON` mounts) is exercised there by a fixture shooter.
  `tests/integration/test_fortress_reinforcements.gd::test_assault_escorts_fire_soon_after_launch` is a twenty-first,
  the **escort-fire test** (it replaced the retired space station's rail-fire test): a fighter pair and a Gatling pair the
  Space Fortress launches in Assault must each put a round into the escort container soon after launch. It exists because the
  fighter and the Gatling are brain-driven: a squad that looks dangerous but never fires would pass every other gate. A route
  ship **suspends** the brain and fires only on a cue (`FighterRouteActions` / `GatlingRouteActions`, Phase 15 t11; the rail-fallback
  weapon and the `rail_*` fields are deleted, gate `tests/integration/test_route_actions_guns.gd`).
  **Dashes and charges on a route (Phase 15 t12):** `RouteDash` (`assault/scenes/systems/routes/route_dash.gd`) is the shared `ends_route` action behind the Swarm / Razor `dash` and the Ram's `charge` (telegraph, a direction **locked** at its end on `aim_point(lead)`, a straight flight, then `RouteFollower.finish_route(dir, speed)` and the end rule; the Ram's lead is `Steering.clamped_lead_time`); gate `tests/integration/test_route_actions_dash.gd`.
  **Ordnance on cue (Phase 15 t14):** `BomberRouteActions` (`mines` / `gravity_bomb` / `pursuit_bomb`, and since Phase 17 t5 the `bay` warning: every Bomber drop needs one 0.3–0.6 s before it, `test_level1_layout_play.gd`; only `Bomber.set_bay_open()` writes the doors), `MineLayerRouteActions.lay` and `MissileCorvetteRouteActions.salvo` drop and launch only through `Bomber.drop()` / `MineLayer.drop_mine()` / `MissileCorvette.fire()`; mines rest where dropped, a salvo flies at the point locked at its telegraph's end; a mine's `ordnance_tail` is `EnemyMineScenes.tail_of()` (life + max(fizzle, warning + the longest chain delay), capped by its backstop), a bomb's / rocket's its `ProjectileLifetime.max_time`; the three rail fallbacks and their `rail_*` fields are deleted. Gate `tests/integration/test_route_actions_ordnance.gd`.
  **Heavy hulls on cue (Phase 15 t15):** `HeavyGunshipRouteActions` ticks every mount itself (`battery(side, bursts)` / `cannon()` / `rear_missiles(kind)`, `can_fire` only for the cued part, in view; gates cleared; no heat / VENT on a route; the pod keeps its rear arc and draws no rng via `RocketBatteryMount.kind_override`), `HackerFrigateRouteActions.hijack_pulse()` (TELEGRAPH damage-cancelled, PULSE darts in view), `SupportShipRouteActions.ward(target, seconds)` / `unward()` (the partner by full spawn name through `RouteActions.live_spawn()` → `RouteFollower.wave_manager`, set by `WaveManager`; a sustained shield through the root seam `SupportShip.project_shield()`, shared with the brain; never the brain's `is_ai_driven()` ward filter). Gate `tests/integration/test_route_actions_heavy.gd`.
  **Twin pairs and the tender on cue (Phase 15 t16):** `TwinLaserDroneRouteActions.beam_on(partner)` / `beam_off()` on drone A bind `TwinLaserPair.bind(A, B)` (B by full spawn name) and drive the beam from A's action tick only (`tick_beam()`; the rig's `tick()` never runs on a route; a death collapses it, leaving the view fades it, an EMP or A's route end turns it OFF at once); `LaserTenderRouteActions.launch_pair(route_a, route_b, beam_on, beam_off)` launches onto two `RouteLaunchPath`s through `LaserTender.launch_route_pair(followers, seeds)` (followers with `origin_override` = the cradles, seeds `member_seed(tender seed, 0 / 1)`). **`laser_tender.gd` names neither `WaveManager` nor `RouteFollower`** (either closes a script cycle with the actions that leaks at exit). Lint L8 sums `RouteActions.cue_tail(action, params, launch_routes)` (default the static `ordnance_tail`; the tender's is the longer launch route). Gate `tests/integration/test_route_actions_twin.gd`.
  **The Carrier on cue (Phase 15 t17):** `carrier_route_actions.gd` ticks hangars (schedule off), ring and mounts itself; `launch(hangar, count, route, spacing)` opens the doors on the cue tick and 0.8 s later releases drones at the hangar `Mouth` onto the named `RouteLaunchPath` (starboard `mirrored(0.0)`, seeds `member_seed(carrier seed, k)`) through `CarrierHangars.cue_launch(id, count, spacing, make_child)` (a cue cycle never calls `_launch()`; a wrecked or busy hangar refuses; `seal_cue_bays()` on cancel); `battery` / `bow_cannon` the gunship's rule; `pulse_ring(gap_deg)` ends with the route. **`carrier_hangars.gd` / `carrier.gd` name neither `RouteFollower` nor `WaveManager`.** Carrier spawns use `WORLD_X_VIEW_Y`; a mirrored carrier copy's drones cross its hull (author a second spawn). Gate `tests/integration/test_route_actions_carrier.gd`.
  **Boss escorts on routes (Phase 15 t18):** `ReinforcementBay.assault_routes` (compiled in `_ready()` from `RouteLaunchPath` children `AssaultRoute<N>` of the bay, points relative to the `Mouth`, `route_for(i)` = `i mod n`, mirrored for a bay left of the host) gives each Assault escort of the Space Fortress's fighter / Gatling bays a `RouteFollower` from the mouth instead of `start_engaged`, seeded by forwarding the boss's brain seed (bay, launch, escort index); empty = today's launch bit for bit, the Dreadnought's bays are empty. Gate `tests/integration/test_boss_escort_routes.gd`.
  **Determinism gate (Phase 15 t22):** `tests/integration/test_assault_determinism.gd` hashes every live enemy (scene file name, position to 0.01 px, rotation to 1e-4 rad, turret-mount rotations), asteroid and enemy round per physics tick: deep_space 0-12 s equal at 16x and 8x, `tests/fixtures/layout/determinism_boundary_layout.tscn` (an ENEMIES_CLEARED section into a DURATION one with a seeded asteroid split) equal at 4x and 16x, a shaken 6 s equal to the unshaken run, and a changed player track (inside the camera deadzone) differing; plus two source sweeps with synthetic failing lines (no RNG in `*_route_actions.gd` / `routes/` / `assault/layout/`; every enemy-container spawner is on the `SEEDED` list or `EXEMPT` with a reason). A new spawner of brained members must seed them and be listed.
  **Every Phase 4 specialist also had an attack-in-budget row** (the Sniper and Ram rows, which read the director, retired in Phase 15 t1; `test_sniper.gd`, `test_ram_corvette.gd`,
  `test_bomber.gd`); what remains of them is `test_bomber.gd`'s row, where a `WaveBuilder` bomber on a real `WaveManager`
  reaches RUN inside its Assault budget, one attack per life. Level 1's specialists fly routes and attack on cues. Behaviour
  specs for the three (`test_sniper.gd`, `test_ram_corvette.gd`, `test_bomber.gd`, `test_enemy_ordnance.gd`, plus their
  cases in `test_enemy_dual_mode.gd` and `test_sector_hub_patrol.gd`) are intent tests in both harnesses; the
  primitives under them have `test_armor_query.gd`, `test_line_of_sight.gd`, and the `ContactProfile` ARMOR /
  `BulletPool.persist_after_owner_death` rows in `tests/unit/`.
  **Guided rockets go round cover (Phase 19 t5):** `EnemyRocket._steer()` turns towards `CoverDetour.steer_point()` (`global/enemy_ai/cover_detour.gd`; `aim_point()` is unchanged) on the physics step only, so hand-ticked rows never cast; a player within 90 px of the blocker is still covered, and a DUMB rocket or submunition still dies on it. `RocketBatteryMount.pick_kind()` (only with `pursuit_chance > 0`) and `MissileCorvetteBrain._roll_kind()` swap a blocked DUMB draw for PURSUIT after the rng draws; the jammer rule and an ordered kind win. A test that counts draws must run the corvette's start-up draws first. Gates `tests/unit/test_cover_detour.gd`, the cover rows of `test_enemy_rockets.gd` (launch a ring at once: a lone launch costs 0.12 s). A wreck placed outside the Assault world rect retires itself at once.
  The Phase 5 enemy rockets (`EnemyRocket`, `assault/scenes/projectiles/enemy_rockets/`) have an intent spec,
  `tests/integration/test_enemy_rockets.gd`: guidance and dodging hand-ticked in both harnesses, and real-physics rows
  for shoot-down, friendly fire (impact hurts enemies, plates and asteroids; the real player scenes take the blast only)
  and the pool hand-over. t6 adds the Cluster split (exactly at `split_distance`, at `split_time`, a 36° fan of 4 unpooled
  self-freeing submunitions, no blast, nothing if shot first, survives a freed launcher) and the Delayed Warhead
  (poll-armed trigger, stops dead, blinks, fairness (trigger + blast) / warning >= 420 and the 420 / 700 px/s crossers);
  their lifetime rows are in `test_enemy_bullet_lifetime.gd`.
  `tests/integration/test_missile_corvette.gd` (t7) covers the Missile Corvette shell: pool sizes 3 / 6 / 3 / 4 pinned and equal to `pool_size_for`, `fire()` alternating tubes without touching a rocket field (its rail fallback rows and the railed self-hit row went in Phase 15 t14; the self-hit row lives on a route in `test_route_actions_ordnance.gd`), `launch_velocity()` observed per physics tick, and the Assault budget exit; the rocket inequality rows in `test_enemy_rockets.gd` now read `missile_corvette_config.tres`. t8 adds the fight, hand-ticked in both harnesses: range held on a broad arc from 1200 px, a 200 px/s rush kept at bay and a 350 px/s one sidestepped by the min-range break-off, orbit reversals, no salvo at a player behind the nose (with an in-front control), salvo shape per kind (3 / 3 / 3 / 2 at `salvo_gap` after `salvo_telegraph`, CHARGING -> ARMED -> OFF, tow refused), Dumb aim points along the predicted path, kind choice and the 1-in-4 swap, the Warhead pair 180 px across the path, the Assault gate at 1.2 / 1.17 / 1.0 s and the deferral bound, the Open Space-only cancel, the tube glow and the turn inequality.
  `tests/integration/test_support_ship.gd` (t10) covers the Support Ship shell (`assault/scenes/enemies/support_ship/`): one r 34 circle shared by body, hurtbox and contact box, a folded `Projector` and a hidden world-space `Tether`, every plan §2.11 config field, a `ContactProfile` in mode NONE that deals 0 on touch in both harnesses (with a control that an opened box does hurt), `can_be_repaired()` false, holding `follow_distance` from the nearest live ally (never another support), the Assault budget's DISENGAGE, and `suspend_ai()` folding the projector and dropping the ward. t11 adds the ward rows, dual-mode and hand-ticked: the §2.12 filter (bomber over fighter, a hurt fighter by the player wins, never a support, a railed enemy, a claimed ward, a lone swarm drone, a non-combatant, or a real Bonus Drone beside a fighter (Ph10 t4: a real Heavy Gunship beside them is the ward); the 890 / 910 px search edge), 1.2x never / 1.4x after `min_ward_seconds`, a new ward the tick after the old one is freed, killed or railed, the Assault grace (from entering the view), the soft anchor, the jink (control: none), evasion of a 200 px/s stub over four seeds (control: `evade_speed` 0 is caught) and the Assault view clamp with `is_supporting()` read the same frame the camera `offset` pans.
  The Phase 5 shield, tow and view gates: `tests/unit/test_enemy_shield.gd` (the component: arc, capacity, break, reboot,
  regeneration, sustain/lapse, the local-module fixture row) and `tests/integration/test_enemy_shield_hits.gd` (real bullets,
  missiles, rockets and an armoured host against a shielded hurtbox; direct emitters bypass it); `tests/integration/test_base_enemy.gd`
  §6 (`repair()` never flashes, `accept_tow()` refused unless `is_ai_driven()` and `EnemyBrain.accepts_tow()`) and
  `tests/unit/test_enemy_world.gd` (`EnemyWorld.view_rect()` / `ArenaCamera.enemy_view_rect()`).
  Their level-1 pins and deadline rows were retired in Phase 15 t20b. `scripts/gate-time.sh` times the three gate steps and the slowest test files; every Phase 5 task
  reported before / after (see `tests/README.md` → *Gate time*), and GUT time must stay <= 240 s. **Gate-time rule 4 (Phase 12 t1):** a bit-identical production speed-up, proven by a differential run, is a legal way to buy gate room (`tests/README.md` → *Gate time*). **The whole gate output must stay well under 1 MiB** (the harness reads it through Node `exec`, whose default `maxBuffer` kills a longer gate with every test green; the script's `output` line; Phase 10 t5).
  The Phase 3 behaviour specs for the Fighter and the Gatling (`test_fighter.gd`, `test_fighter_squad.gd`,
  `test_gatling_interceptor.gd`, `test_gatling_convergence.gd`, plus their cases in
  `test_enemy_dual_mode.gd`) are intent tests that run in both the Assault and Open Space harnesses.
  A few characterization files also carry individually-marked intent tests
  (`test_health_component.gd`, `test_state_machine.gd`, `test_ship_module_state.gd`); each says
  so in a comment.
  **Read [`tests/README.md`](tests/README.md) before writing a
  test** — it covers the `user://` save-file sandbox, the signal-arity trap, and the
  `LevelDirector` coroutine-leak trap, all of which cause failures (or silent leaks) unrelated to
  the code under test.
- **Resource UIDs — never run the Godot MCP `update_project_uids` tool.** As the MCP calls it it
  is a silent no-op (it searches `res:///work/repo/` and reports success); pointed at `res://` by
  hand it resaves every scene and strips all UIDs and all comments. Use
  `tests/integration/test_resource_uid_integrity.gd`, which reports instead of rewriting; the
  reasoning is in [tests/README.md](tests/README.md).
- **Never hand-type a `uid://` and never copy one from a sibling file.** A copy is a duplicate
  declaration; a typed one is usually an *alias* decoding to a UID another resource owns, and both
  fail silently. Leave the reference UID-less (legal — Godot falls back to the path) or mint one
  with the headless `ResourceUID.create_id()` snippet in [tests/README.md](tests/README.md).
- **`agent/auto-dev` is the working branch for all Claude work**, whether that is an AI-Kanban
  run on the NAS or an interactive session. You do not need to ask to commit there.
  - Check you are on it first (`git branch --show-current`). If you are not, switch — do not
    start committing wherever you happen to be.
  - **Get a green gate before you commit**: `bash /agent/verify.sh` in the container, or
    `godot --headless --path . --import` plus the GUT suite locally. Never commit work you have not
    verified.
  - **In an AI-Kanban run, do not push.** The worker has no GitHub credentials; the harness runs
    the same gate after you and commits whatever you left, only if it passes. The owner pushes.
    In an interactive session, commit and push as usual — don't leave finished work sitting
    uncommitted for the user to stage by hand.
  - Write a real commit subject that names what changed.
  - No other branches and no worktrees unless asked.
  - **`main` stays off-limits.** Never commit to it, never push to it, never merge into it,
    never force-push or rewrite history on any branch. **The user merges `agent/auto-dev` to
    `main` by hand — that is the only human-only git operation here.**

## Where things live

- **Who calls / emits / listens to / instances X, and what changing X breaks** → `tools/codegraph/q`
  (see *Code graph* above), not grep.
- Shared components / autoloads / ship modules → `global/` (map: [global.md](docs/architecture/modules/global.md)).
- **How to wire a component (Health/Hurtbox/Shield/state machine/ship module) into an
  entity** → the integration recipes in [global.md](docs/architecture/modules/global.md).
- Per-entity behaviour → `RACER.md` / `ENEMY.md` / `HAZARD.md` **beside each entity**
  (`assault/scenes/race/racers/*/`, `assault/scenes/enemies/*/`, `assault/scenes/hazards/*/`).
- Spawning enemies via `WaveBuilder` → [`docs/enemy-roster.md`](docs/enemy-roster.md).
- Game loop / mode transitions → [`docs/game-structure.md`](docs/game-structure.md).
- Writing a game document → the rules and templates, [`docs/standards/documentation.md`](docs/standards/documentation.md).
- Where documents and the game disagree → [`docs/discrepancies.md`](docs/discrepancies.md).
- A broken link in a living document, or a missing index row, fails `tests/integration/test_docs_integrity.gd`.
- **What a shared component actually does, edge cases included** → its test in `tests/unit/`
  (one file per component and per autoload). Faster and more precise than re-reading the source.

## MANDATORY — generating game art

Before generating **any** sprite, tile, or other asset with PixelLab, invoke the
**`pixel-art-generation`** skill. `assault/` and `open_space/` are **strict top-down
orthographic and NEVER isometric** — the skill enforces this with explicit PixelLab
parameters (`view: "high top-down"`, `isometric: false`), not just prompt wording. It also
covers tool choice per asset type, safe binary saving via `scripts/pixellab.sh` (the Write
tool corrupts PNGs), and the mandatory visual check on every generated image.

`infiltration/` is the one genuinely isometric mode and is out of scope for that skill.
A wrong-angle sprite cannot be fixed in code; it has to be regenerated. Do not skip the check.

**Use PixelLab freely.** The plan gives about 1,500 generations a month and the project uses a
handful a week. Generate candidates for important art, regenerate what is wrong, and refine what
is only acceptable until it is good; do not settle for the first result to save generations. The
skill's §5 and §7 say how far to go and when to stop.

## MANDATORY — match the process to the work

Invoke the **`feature-workflow`** skill at the start of every work item. It is a router, not one
fixed pipeline: it reads the item's `kind`, `type` and `complexity` and picks how much process the
work actually warrants.

- **Preparation** (an epic's research / plan / plan-review tasks) — the full pipeline: read the
  code, research how shipped games solve the same problem, write a plan to `docs/plans/<epicId>/`,
  have an **independent subagent review it**, then hand the epic to the user for approval.
- **Direct** (small and medium implementation) — the epic's plan is already written, reviewed and
  approved, so: failing test → implement → verify. No new plan, no second review.
- **Escalated** (large or architectural implementation) — its own plan directory and its own
  independent review before any code.

Implementation of a large item starts only on `VERDICT: APPROVED`. A rejected plan is a legitimate
outcome: it means wrong work was avoided cheaply.

**Running the heavyweight pipeline on a one-line fix is as much a failure as skipping it on a
system change.** If a small item turns out to need architectural work, stop and end the run with
`Result: ESCALATE` and why (see the `feature-workflow` skill) rather than quietly switching
tracks — the owner re-sizes the task on the board, so it shows what is actually happening.

## MANDATORY — keep the docs current

After **any structural change** to scenes or scripts — adding, renaming, moving, or
deleting an **entity, component, module, or mechanic** — you **MUST** invoke the
**`game-documentation`** skill before finishing the task. It walks you through updating
the affected module doc, `docs/architecture/PROJECT.md`, the relevant per-entity doc,
[the game reference](docs/game-reference.md) (the index of all game content) and this file.
Use it for any other work on game documents too. Do not skip it; the knowledge base only
stays useful if it is updated alongside the code.

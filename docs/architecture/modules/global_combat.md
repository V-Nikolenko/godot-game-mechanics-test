# Shared code: health, armour, parts and boss machinery

The code behind a hit (health, hurtboxes and hitboxes, armour, shields, destructible parts, collision layers, contact damage and
projectile lifetime) and the shared machinery of bosses. It was split off [the `global/` module](global.md).
The rules of play for a hit (the order of defences, armour, shields, contact) are on
[Health, armour and shields](../../game/systems/health_and_armour.md); this page is the code. The same holds for the boss machinery (phase ladder, reinforcements, ram, exhaust trail), whose rules of play are on
[Boss phases and reinforcements](../../game/systems/boss_phases.md).

**On this page:** [Health](#health) · [Hurtbox and hitbox](#hurtbox-and-hitbox) · [Armour](#armour) ·
[Enemy shields](#enemy-shields) · [Destructible parts](#destructible-parts) · [Boss phase ladder](#boss-phase-ladder) ·
[Shield sector](#shield-sector) · [Boss reinforcements](#boss-reinforcements) · [Boss death sequence](#boss-death-sequence) · [Capital-ship ram](#capital-ship-ram) ·
[Capital-ship exhaust trail](#capital-ship-exhaust-trail) · [CollisionLayers](#collisionlayers) ·
[DefenseProfile](#defenseprofile) · [ContactProfile and ContactBlast](#contactprofile-and-contactblast) ·
[ProjectileLifetime](#projectilelifetime) · [Shield](#shield) · [DamageReaction](#damagereaction)

## Health

Source: `health_component.gd` (+ `temp_health_component.gd`).

Add a `Health` node (`class_name Health extends Node`) as a child named `HealthComponent`. Exports: `max_health: int = 100`, `current_health: int = 100`, `invincibility_frames_enabled: bool = false`, `invincibility_time_in_sec: float = 0.5`. API: `increase(amount)`, `decrease(amount)`, `set_health(v)`; signal `amount_changed(current_health: int)`, emitted by `set_health()` on **every** call including no-op ones, so handlers must tolerate repeats and must take one argument. `decrease()` is ignored while its internal invincibility timer is running (only when `invincibility_frames_enabled`); it also traces the hit to stdout, but only under `--verbose` (see the logging rule in [gdscript.md](../../standards/gdscript.md#10-performance)), and it does not require the component to have a parent.

`TempHealth` (`class_name TempHealth extends Node`, child named `TempHealthComponent`) is an optional buffer placed in front of `Health`. `add_stack(base_health)` adds one stack (capped at `MAX_STACKS`); `take_damage(amount)` drains and returns the overflow that should hit `Health`. Signal `amount_changed(current, maximum)`.

Read-only properties `max_temp` (the cap, `MAX_STACKS * stack_hp`) and `stack_hp` (what one stack is worth, locked in by the first `add_stack`/`restore` and `0` before that). **Anything persisting the pool must save `stack_hp` and feed it back through `restore(current, saved_stack_hp)` — never recover it as `max_temp / MAX_STACKS`.** That division inverts an invariant the component is free to change, and truncates toward zero if it stops holding, silently handing the player back a smaller pool than they earned. `SessionState` does this correctly by binding the component into its `amount_changed` handler.

```gdscript
# Manual damage routing (TempHealth in front of Health):
var overflow := temp_health.take_damage(damage)   # returns leftover
if overflow > 0:
    health.decrease(overflow)
```

## Hurtbox and hitbox

Source: `hurtbox_component.gd`, `hitbox_component.gd`.

`HitBox` (`extends Area2D`) is the *attacker* side: exports `damage: int = 1` and `damage_type: DamageType` (`enum DamageType { LASER, ROCKET, CONTACT }`). Put it on bullets, rockets, and ramming bodies.

**Sparing a host.** `HitBox.exempt_host: Node` (not exported; null spares nobody) and `spares(node) -> bool`: true while
`exempt_host` is alive and `node` is it or lies under it. **The exemption lives on the hit box because the damage is dealt by the
target**: a projectile that only ignores the contact in its own handler flies through *and still hurts*. So both handlers read it:
`HurtBox._on_area_entered()` first, and the projectile's own. One user: `EnemyRocket.launch()` sets it to the launcher when that
answers the duck-typed `rockets_pass_through() -> bool` with true, and `reset()` clears it
(rockets are pooled). Gates
`tests/unit/test_hitbox_hurtbox.gd`, the "own rockets" rows of `tests/integration/test_enemy_rockets.gd` and the 60 s chases of
`test_heavy_gunship.gd`.

**Contact hitboxes are scene-authored, not code-built.** An entity that damages the player on
ramming contact — every assault enemy, `ally_fighter`, the asteroid family — authors a
`ContactHitBox` node directly in its `.tscn`: an `Area2D` running `hitbox_component.gd`
(`uid://deqgbl6m44nrj`), with a `CollisionShape2D` child whose `shape` references the **exact same
`SubResource` id** as the entity's body `CollisionShape2D` (Godot resolves a `SubResource` id to
one shared object per scene file, so this reproduces object-identity sharing, not a copy) and
whose `scale` is copied verbatim from the body node. `layer`/`mask`/`damage`/`damage_type` are
authored directly on the node; a script only overwrites `.damage` in `_ready()` when a
`*_config.tres` needs to override the scene's default (see `BaseEnemy.contact_hit_box` below).
Copying only the `Shape2D` and skipping the node's `scale` gives a box smaller than the visible hull, which is why
the geometry is authored in the scene and not built in code. See
`assault/scenes/hazards/big_asteroid/big_asteroid.tscn` for the pattern this was modelled on, and
`assault/scenes/enemies/bomber/bomber.tscn` for a `BaseEnemy` subclass's version.
`tests/integration/test_contact_hitbox_geometry.gd` sweeps every entity that has one and fails the
gate if a hitbox stops matching its body; the same file also asserts `damage_type` is authored as
`CONTACT` rather than the `HitBox` class default of `LASER`.

`BaseEnemy` exposes the node as `@onready var contact_hit_box: HitBox =
get_node_or_null("ContactHitBox") as HitBox` (nullable: `bonus_drone` authors none). `AllyFighter` (not a
`BaseEnemy`) does the same under its own `_contact_hit_box`. No player scene has a contact `HitBox`.

`HurtBox` (`extends Area2D`) is the *target* side. In `_ready()` it connects `area_entered`; when an overlapping area is a `HitBox` that passes the optional `accepted_damage_types` filter, it re-emits `received_damage(damage)` — unless its absorber took the hit (see *Enemy shields* below). Before either, a hit box that `spares()` this hurtbox's parent is ignored altogether (no filter, no absorber, no signal). Filtering by type is via the exported `accepted_damage_types: Array[HitBox.DamageType]` (empty = accept all).

Collision wiring: set the `HitBox`'s `collision_layer` to a "damage" layer and leave its mask empty; set the `HurtBox`'s `collision_mask` to scan that same layer. Only `Area2D`↔`Area2D` overlap is detected — `HurtBox` ignores non-`HitBox` areas. The damage path is **HitBox overlaps HurtBox → `HurtBox.received_damage` → your handler (or `DamageReaction`) → Shield/Health**.

Geometry: a `HurtBox` should **cover** the body `CollisionShape2D` the entity collides with. Armour and invulnerability are damage *rules* applied in the `received_damage` handler — deflect, flash, report 0 — never a shrunken or absent hurtbox, which leaves visible hull that swallows shots and reports nothing (it reads to the player as a broken gun, not as armour, and it silently disables the two systems that drive `received_damage` with no physics at all). `tests/integration/test_enemy_hurtbox_geometry.gd` sweeps every assault entity and fails the gate on a hurtbox that stops covering its body.

```gdscript
# On the target entity:
@onready var hurtbox: HurtBox = $HurtBox
func _ready() -> void:
    hurtbox.received_damage.connect(_on_hit)
func _on_hit(damage: int) -> void:
    health.decrease(damage)   # or route through DamageReaction (below)
```

## Armour

Source: `armor_query.gd`, `armor_plate.gd`.

`ArmorQuery.deflects(area, hit_box)` is the one place a player projectile (`bullet.gd`, `homing_missile.gd`,
`warhead_missile.gd`, each through its kept `_hit_is_deflected` wrapper) asks whether the hurtbox it overlapped
refused the hit. **A new target that must deflect a shot without consuming it answers `is_armored()` or
`deflects_hit()`.** An armoured hull that covers its own parts depends on this: if crossing the hull used up the shot, the
parts, and so the boss, could not be killed.
The hurtbox's parent may answer `deflects_hit(hit_box: HitBox) -> bool` (hit-aware, tried first) or
the hit-blind `is_armored() -> bool` (the Ram Corvette, Carrier, Space Fortress, Dreadnought and `EnemyModule` answer both).
Projectiles never duck-type either method directly.

`ArmorPlate` (a `Node2D`, `HurtBox` layer `ENEMY_HURTBOX` / mask `PLAYER_ROCKETS | PLAYER_HITBOX` with **empty**
`accepted_damage_types`, plus `Health` and a `Sprite2D` named `Sprite`; built in `_ready()` if the scene omits them) is
the reusable breakable part. It never connects `received_damage` (that carries no type): it classifies each
`HitBox` itself. `breaks_on(hb)` is true for `DamageType.ROCKET` or a projectile answering `is_high_impact()`
(`Bullet.is_high_impact()` returns `unlimited_pierce`); a break applies `hb.damage` to the
plate's Health, anything else emits `deflected(hit_box)`. `deflects_hit(hb)` = "not alive, or not breakable". The
projectile's query and the plate's own `area_entered` have no defined order, so both go through one idempotent
`_resolve(hb)`: the first caller decides and applies damage, later callers read the recorded answer. A rocket is
therefore consumed by the plate it breaks whichever callback runs first, and a plate already broken consumes nothing.
Break = hurtbox closed deferred, sprite hidden, an
`ExplosionEffect`, `broken(plate)`, `queue_free()`. Keep plates under a `Plates` node, never as direct children of the
entity root (the hurtbox-geometry gate); never ask an `ArmorPlate` whether it deflects out of curiosity, because the
question applies the damage. A target made of parts may also answer `homing_point(from: Vector2) ->
Vector2`; `homing_missile._fly_to_target` steers at it instead of `global_position`. Gated by
`tests/integration/test_armor_query.gd` (fixture: `tests/helpers/armored_fixture.gd`).

User: the **Ram Corvette** (`assault/scenes/enemies/ram_corvette/`, see its `ENEMY.md`); gated by
`tests/integration/test_ram_corvette.gd`.

## Enemy shields

Source: the `HurtBox` absorb hook and `enemy_shield.gd`.

`HurtBox.received_damage(damage)` carries no hit and Godot orders `area_entered` callbacks undefined, so a
directional shield is decided **inside the hurtbox that owns the hit**, once per hit. `HurtBox` has one absorber slot:
`set_absorber(obj) -> bool` (false while another live absorber holds it, or for an object without `absorbs_hit`; a
freed holder's slot is free), `clear_absorber(obj)` (no-op unless `obj` holds it), `has_absorber()`. After the
`accepted_damage_types` filter, a live absorber answering duck-typed `absorbs_hit(hit_box: HitBox) -> bool` true makes
the hurtbox emit `hit_absorbed(hit_box)` **instead of** `received_damage`. With no absorber nothing changes (the
player's hurtbox, every plate, every existing enemy). Direct emitters (beam, nova, dash, shield overload, engine boost, enemy beams,
laser ray) call `received_damage.emit()` themselves and **bypass** shields, as they bypass plates.

The projectile is not told: the shielded target answers neither `deflects_hit` nor `is_armored` for the shield, so
`ArmorQuery` reports no deflection and the shot is consumed.

`EnemyShield` (`Node2D`, a child of what it protects) is the absorber: `attach(hurt_box) -> bool`; the **host** is the
hurtbox's parent, so a shield on a part's own hurtbox (a local module) protects that part only. Exports (defaults =
Open Space projected values): `arc_deg` 110 (≥ 360 = bubble; read live, so it can widen while attached), `capacity` 40,
`regen_delay` 3.0 (restarted by every absorbed hit), `regen_seconds` 1.5 (empty → full, linear), `reboot_seconds` 4.0
(after a break; then refills from 0 at once), `turn_rate` 1.6 rad/s, `radius` 40, `sustain_mode` / `heartbeat` 0.3 /
`fade_seconds` 0.3. Methods: `face(world_dir)` (snap; initial facing `Vector2.DOWN`), `set_threat_point(world)` (the
arc turns toward that bearing at `turn_rate`), `sustain(threat_point)`, `absorbs_hit(hb)`, `points()`, `is_up()`,
`facing()`. Signals: `absorbed(hit_box, remaining)`, `broken()`, `restored()` (every refill to full), `lapsed()`.
A hit inside the arc costs its `damage`; the breaking hit is absorbed whole. **It never absorbs while its host
answers the hit-blind `is_armored() == true`** and never asks `deflects_hit` (an `ArmorPlate`'s damages the plate). A sustained shield that misses its heartbeat releases the slot at
once, fades, then frees. It draws a cyan arc in world angles and never writes `rotation`. **Limitation:** it does not
cover an `ArmorPlate`, which damages itself in its own `area_entered`. `BaseEnemy` does **not** adopt `DamageReaction`;
it stays a racer component. Gated by
`tests/unit/test_hitbox_hurtbox.gd`, `tests/unit/test_enemy_shield.gd` (the component: arc, capacity, break, reboot,
regeneration, sustain / lapse, nothing absorbed while the host is armoured) and
`tests/integration/test_enemy_shield_hits.gd` (real bullets and player rockets against a shielded hurtbox, the
local-module fixture row, a beam bypassing it).
A shield **can** cover an `EnemyModule` (next section): a part takes damage through its own `received_damage`, after the absorber.

## Destructible parts

Source: `enemy_module.gd`, `modular_hull.gd`. The rules of play are on [destructible parts](../../game/systems/destructible_parts.md);
this section is the code.

A large enemy is a host plus parts. Each part is an `EnemyModule` (`Node2D`, group `&"enemy_parts"`) under a `Modules` `Node2D` of
the host — **never a direct child of the enemy root** (the hurtbox-geometry gate) — and the host carries one `ModularHull` (`Node`,
named `ModularHull`) beside it:

```
MyHeavy (BaseEnemy)
├── HurtBox, Health, …           the hull (its own rule: vulnerable, or armoured = deflects_hit / is_armored true)
├── Modules (Node2D)
│   └── BatteryPort (EnemyModule)  module_id &"battery_port", role WEAPON, max_health, hull_share, intact / wreck texture
│       ├── Sprite (Sprite2D)      the wreck texture (or WRECK_TINT) goes here, never on the part node (the beam tints that)
│       ├── HurtBox (HurtBox)      one shape; the part writes layer 512 and, without a DefenseProfile, mask 1120
│       ├── Health                 written from max_health (created if absent; never read when max_health is 0)
│       ├── DefenseProfile         optional: applied to THIS hurtbox by the part (BaseEnemy applies only the root's)
│       ├── MountSlots             optional TurretMountSlots (built by ModularHull.build_mounts())
│       ├── HomingPoint (Marker2D) optional: homing_point()
│       ├── Light                  optional StateLight: OFF on destruction (the host's brain drives it while the part lives)
│       └── Shield                 optional EnemyShield the HOST attach()es to this part's HurtBox: it covers this part only
│                                  (the Heavy Gunship's cannon; the host frees it on module_destroyed)
└── ModularHull (Node)
```

- **Exports:** `module_id`, `role` (`enum Role { WEAPON, ENGINE, HANGAR, CORE, WEAK_POINT }`, append-only), `max_health` (default 100;
  **0 = indestructible**: damage is still reported and forwarded, never destroyed), `starts_vulnerable` (true), `hull_share` (0),
  `intact_texture`, `wreck_texture` (null → intact + `WRECK_TINT` `Color(0.35, 0.35, 0.4)` on `Sprite`), `damaged_ratio` (0.5).
- **API:** `is_destroyed()`, `is_vulnerable()`, `set_vulnerable(on)` (no-op on a wreck; **defer it from inside a physics callback**),
  `deflects_hit(hit_box)`, `is_armored()` (locked or wrecked), `destroy()`, `mounts()`, `attach_mount(mount)`,
  `visual_state()` (`enum VisualState { INTACT, DAMAGED, WRECK }`), `homing_point()`; vars `sprite`, `hurt_box`, `health`,
  `defense_profile`. Signals `damaged(module, amount)`, `destroyed(module)`, `deflected(module)`, `vulnerability_changed(module, vulnerable)`.
- **The hit decision.** A projectile asks `deflects_hit` through `ArmorQuery`; one cached decision per HitBox (the `ArmorPlate` shape):
  deflect for a wreck from an earlier physics frame, a locked part or a refused damage type, else consume — so the **killing shot
  is consumed** under either callback order. Damage comes **only** through the part's `HurtBox.received_damage` (after its type
  filter and absorber, so a local `EnemyShield` works). A locked part ignores every damage and emits `deflected` (white ping): the
  only guard against the direct emitters (beam, nova, level `LaserRay`), which skip both hurtbox filters — a LASER-only part is
  still hurt by the nova. `deflected` fires once per refused hit (the vulnerability check, or the type filter via the part's own
  `area_entered`). `is_armored()` is read only by `EnemyShield`, so a shield on a locked part absorbs nothing.
- **Destruction order** (once only): out of `enemy_parts`; hurtbox `monitoring` / `monitorable` / shapes off (deferred); mounts
  `power_down()`; wreck sprite; light off; `Sparks` stop; an `ExplosionEffect` into the **host's parent** (so it neither turns with the
  hull nor dies with it); `destroyed`. The node stays until its host is freed. The cover a dead capital ship leaves is separate: the
  capital wreck pieces ([wrecks and cover](../../game/systems/wrecks_and_cover.md)).
- **DAMAGED** reuses `LowHealthSmoke` (a child `Sparks` at `threshold = damaged_ratio`), so the look and `visual_state()` share one rule.
- **`ModularHull`** collects the direct `EnemyModule` children of `Modules` (tree order), forwards `roundi(amount × hull_share)` to
  the host's `Health` child in the same call as the hit, re-emits `module_damaged(module, amount)` / `module_destroyed(module)`,
  and answers `modules()`, `module(id)`, `live(role)`, `destroyed_count(roles)` (empty = any role), `mounts_of(id)`. `build_mounts(host, rng, owner_group,
  telegraph_gate := Callable(), first_index := 0) -> int` builds every part's `MountSlots` through `TurretMountBuilder` with one running pool index (pools are
  host root children named `<spec>_<index>`), `attach_mount()`s each so it powers down with its part, and returns the next free index. It holds no
  gameplay rule of any heavy: what a lost part means is the host's.
- **How a hit finds a part.** Player bullets and rockets arrive through the host's geometry rule. The player's mining beam and Plasma
  Nova target group `enemy_parts` themselves (the nova map-wide), and a level `LaserRay` (layer 512, 9999) hits the hurtbox directly.
  **Enemy beams and rings** reach parts through the ship: `EnergyHitScan.VICTIM_GROUPS` has no `enemy_parts`, so an armoured capital
  ship answers `beam_hurt_boxes()` (`HullReach.open_hurt_boxes()`) and one crossed part takes the hit. Blasts ask `hazard_hurt_box(at, radius)`
  (`HullReach.nearest_open_part()`). The Ram's plates are not parts.

Gated by `tests/integration/test_enemy_module.gd` (fixture `tests/helpers/fixture_modular_host.tscn`: an armoured root and parts
`Open` / `Locked` / `Laser`). A test of a variant scene makes its private copy with `privatise_config()`, never writing to what `load()` returned.

## Boss phase ladder

Source: `boss/boss_phase.gd`, `boss/boss_phase_driver.gd`. The rules of play (one way, in order, two changes a step, the four ships' ladders)
are on [Boss phases and reinforcements](../../game/systems/boss_phases.md); this section is the code.

A boss is built from `global/boss/` and `EnemyModule` parts, and launches escorts only through `BossReinforcements` (below). A boss's phases are
data, and the driver that walks them applies nothing.

- **`BossPhase`** (flat `Resource`, authored as sub-resources of the driver, never written at runtime): `phase_id`, `Trigger { START,
  PARTS_DESTROYED, HEALTH_AT_OR_BELOW }`, `module_ids` (else `roles`, else any part) + `count`, `health_module` (empty = the host root) +
  `health_ratio`, and `changes`, bit flags `Change { MOVEMENT, ATTACKS, VULNERABLE, ARENA, REINFORCEMENTS, VISUALS }` (append-only).
- **`BossPhaseDriver.own_phase(id)`** returns a private, writable copy of one phase (the scene's sub-resource is shared by every instance and never written), so a host applies its config **before** `bind()` (null for an unknown id or after `bind()`): the Space Fortress (`shields_exposed_battery_losses`, `critical_core_ratio`), the Dreadnought (`critical_core_ratio`), the Carrier (`underway_count`, `core_exposure_count`, `overload_ratio`) and the Heavy Gunship (`overheat_ratio`, `emergency_ratio`).
- **`BossPhaseDriver`** (Node `PhaseDriver`, a host root child): `bind(hull, host_health)` enters phase 0 and listens to the hull's
  `module_destroyed` / `module_damaged` and to `Health.amount_changed` of the host and of every part a HEALTH rule names. `evaluate()` enters
  each **next** phase whose condition holds, in order, one `phase_entered(index, phase_id)` each (one hit satisfying two rules enters both
  inside the same call). A HEALTH rule holds at `current <= ratio × max` (+ 1e-6 slack, so 0.29 × 100 enters at 29). A part already destroyed when `bind()` runs counts.
  `current_index()`, `current_id()`, `has_reached(id)`, `phase(i)`.
  `validate(hull := null)` returns the authoring errors: no phases, index 0 not START, a later START, a duplicate id, a non-START phase
  changing fewer than two aspects, `count` < 1 or above the parts it can count, an id the hull lacks, a ratio outside (0, 1).
- **The host listens to `phase_entered` and changes itself**; its `phase_snapshot()` (every host above has one, with the same six keys) must show every declared change in the hub; where a phase cannot change something (the Carrier's crossing, a route) at least two aspects still must.
- **The Heavy Gunship** is no boss: its three rungs sit on the driver so that one ladder serves Open Space, Assault and a route (where its brain, suspended, cannot read the bar). Its brain calls `evaluate()` on its tick as well, for a health write that emits nothing.
- **Two ladders on one ship need two drivers.** The Dreadnought carries two ordinary `BossPhaseDriver` nodes (no driver change): `PhaseDriver` (hull) and `EngineDriver` (engines). The host connects each `phase_entered` with its track bound and forwards `(track, phase_id)` to its brain; `test_boss_phase_rules.gd` sweeps every driver in a scene and `BossReinforcements` binds exactly one (the hull track).
- **The per-part mount gate.** After `ModularHull.build_mounts()` the host rebinds `mount.telegraph_gate = brain.attack_gate_for.bind(part_id)` on each WEAPON part's mounts, so the gate knows which part asks and a side counts once. The mount variants `MISSILE_FAN` (9, `RocketBatteryMount.fan_count` / `fan_spread_deg`) and `TORPEDO_TUBE` (10, `TorpedoTubeMount`, an `EnemyOrdnance` energy torpedo) are in [assault.md](assault.md); `HazardField.damage_exempt_group` / `Hazards.pulse_damage(..., exempt_group)` let a hazard burn everything but its owner set (the Dreadnought's `EngineWake`, `assault/scenes/hazards/engine_wake/`).

Gated by `tests/unit/test_boss_phase_driver.gd` and the intent gate `tests/integration/test_boss_phase_rules.gd`, which validates every scene
under `assault/` / `open_space/` holding a `BossPhaseDriver`: the Space Fortress, the Carrier and the Heavy Gunship (one driver each) and the Dreadnought (two). All five ladders' rungs are also reached by damage in both modes (the `phases` spec of `test_mode_compatibility.gd`, `tests/helpers/mode_specs.gd`).

## Shield sector

- **`ShieldSector`** (RefCounted, `shield_sector.gd`): `ShieldSector.new(generator, protected, params)` builds one 360° `EnemyShield` (child of the part, attached to its
  `HurtBox`, `sustain_mode` false, radius = hurtbox circle radius or rectangle half-diagonal + `radius_pad`) per live protected `EnemyModule`; a part whose
  absorber slot is taken is skipped, never displaced. The generator's `destroyed` detaches and frees every bubble in the same call (`is_exposed()` true for
  good); a protected part's death frees its own only. The generator's `Light` shows `StateLight.State.SHIELDED` (cyan, appended) while it lives.
  **Without a generator:** `ShieldSector.new(null, parts, params, true)` (`standalone`) builds the same bubbles and touches no light; the host ends them with `collapse()`, which is what a generator's death
  calls. The Carrier's engines and hangars use it (`Carrier.part_shield()`).
  `shield_of(id)`, `shields()`, `generator()`, `protected_ids()`. A locked part's bubble absorbs nothing (`EnemyShield` reads `is_armored()`). Gate
  `tests/integration/test_shield_sector.gd`.

## Boss reinforcements

Source: `boss/reinforcement_bay.gd`, `boss/boss_reinforcements.gd`, `boss/escort_container.gd`. The rules of play (warning doors, a wrecked bay, the cap, escorts that die with
their ship) are on [Boss phases and reinforcements](../../game/systems/boss_phases.md#reinforcements); the bays of each ship are in its `ENEMY.md`.

- **`ReinforcementBay`** (Node2D `Bay`, a child of the launching `EnemyModule`; optional `Marker2D` `Mouth`): data only. `bay_id`,
  `Trigger { PERIODIC, ON_SECTOR_LOSS, ON_PHASE, ON_OWN_DESTROYED }` (append-only; ON_OWN_DESTROYED: an activated bay whose own part is destroyed runs one door cycle on the wreck, launches `count` once from its `Mouth`, then dies; one chance, no retry), `payload_scene` / `assault_payload_scene` (null = the first), `count` 2,
  `assault_count` / `assault_period` (−1 = `count` / `period`; `count_for(assault)`, `period_for(assault)`), `period` 12.0 / `first_delay` 3.0 (PERIODIC), `active_from_phase` (empty = from the start), `watch_ids` (ON_SECTOR_LOSS), `on_phase`,
  `door_seconds` 0.8, `open_hold_seconds` 0.0, `opens_part` (the part hittable only while its doors are open), `assault_launch_limit` −1, `config_overrides` (`{}`: config fields written on each escort's private config copy before it enters the tree, the WaveManager spawn-override idiom; never the shared `.tres`).
  `part()`, `mouth_position()`, `launch_direction()` (host centre → mouth).
  **Assault routes:** `assault_routes: Array[EnemyRoute]` (relative to the `Mouth`), compiled in `_ready()` from `RouteLaunchPath` children named `AssaultRoute<N>`
  (`LayoutCompiler.route_from_path()`, no `.tres`; stops and cues as the layout's marker children); `route_for(i)` = route `i mod n`, `mirrored(0.0)` when the mouth lies left of the host's
  centre. In Assault a bay with routes gives each escort a `RouteFollower` (origin = the mouth, brain suspended, no `start_engaged`, no outward boost) seeded
  `hash([hash([hash([boss Brain.rng_seed, bay index]), launch index]), escort index])` (never 0, no `_rng` draw; `boss_reinforcements.gd` writes the forwarding rule out and names neither `WaveManager`
  nor a wave class). Empty (default; every Open Space launch, the fortress hangar, every Dreadnought bay) = the `start_engaged` launch. Gate `tests/integration/test_boss_escort_routes.gd`.
- **`BossReinforcements`** (RefCounted, built by the host, ticked by its brain): `new(host, hull, driver, rng, owner_group, live_cap,
  boost_speed, boost_seconds)`; `tick(delta, active)` is the only clock (`active` false freezes PERIODIC clocks, puts a launch mid-OPENING back
  in its queue and closes open doors). Door cycle CLOSED → OPENING (`door_seconds`, part `Light` CHARGING, `opens_part` → vulnerable) →
  LAUNCH → OPEN (`open_hold_seconds`) → CLOSED (light back to the state it had at OPENING). A bay whose part is destroyed is dead (queue
  dropped, a launch mid-OPENING never comes out). Cap: `min(count, live_cap − live_count())`; no room → skipped and counted. Assault →
  `assault_payload_scene` and `assault_launch_limit`. `surge(bay_id, count) -> int` (the count queued, 0 for a dead or unknown bay or a breaching one), `activated_bay_ids()` (sorted; a dead bay stays), `escorts()` (the escort container's live `BaseEnemy`s, the one
  source of truth), `scuttle_all()` (`health.set_health(0)` on each), `live_count()`, `bay_ids()`, `launches()`, `skipped()`, `pending()`,
  `door_open()`, `door()`, `is_breaching()` (true from an ON_OWN_DESTROYED part's loss until its one launch ran or was refused), `is_dead()` (false while breaching); signals `launched(bay_id, escorts)`, `door_changed(bay_id, open)`. Each escort: seeded
  (`Brain.rng_seed`, non-zero), `start_engaged`, one `SquadController` per payload scene for the object's life, spread at the mouth, collision
  exceptions both ways, added to the escort container, owner group, `mover.boost` outward, `EventBus.boss_escort_spawned(escort, boss)`.
  **Never writes `counts_toward_wave_clear` / `counts_as_escape`** and never emits `enemy_spawned_orphan`.
- **Hangar options**, all opt-in; only the Carrier's hangars use them (`CarrierHangars`, [ENEMY.md](../../../assault/scenes/enemies/carrier/ENEMY.md) → *Reinforcement bays*). On the bay: `live_cap` −1 (its own cap beside
  the total one), `wait_for_room` (PERIODIC: the clock never queues; the bay opens once `due` is reached **and** there is room, so a full bay keeps
  its doors shut; every launch opening sets `due = clock + period`), `finish_cycle` (going inactive lets a door cycle under way run out),
  `outward_from_part` (`launch_direction()` = part centre → mouth), `loss_count` (each lost part among `watch_ids` queues one launch of that many, on
  a bay of any trigger; one `Bay` per part stays the rule). On the launcher: `set_tempo(period_scale, cap_bonus)`, `pull_forward() -> StringName`,
  `cue_launch(bay_id, count, spacing, make_child) -> bool` / `seal_cue_bays()` / `is_cue_cycle()` (a level route's launch: runs while inactive, ignores
  caps, `due`, the Assault limit, the payload and the rng; refused only for an unknown or dead bay, a count ≤ 0 or doors that are not CLOSED, never for a
  queued launch; a child gets the container, exceptions, owner group and signals, not seed, squad, boost, `start_engaged` or `config_overrides`),
  `hold_open()` (test hook), `children_of()`, `door_progress()`, `clock()`, `due()`. **A queued launch (surge, loss) without room is skipped on a waiting
  bay too**, and `due` does not move.
- **`EscortContainer`** (static): `ensure(host)` creates (lazily) a `Node2D` `<host name>Escorts` sibling of the host (group `&"boss_escorts"`,
  meta `boss`), freed on the host's `tree_exiting`; `of(host)`; `linger(host, seconds)` (opt-in) frees it that long after the host instead
  (a `Timer` node in the container), for a boss that frees itself on the tick it dies. Escort pools resolve their container as the nearest
  `BulletPool.CONTAINER_GROUP` ancestor (`ensure()` joins the group), so escort bullets live and die there too. That the container is a child of the enemy container is
  what holds an `ENEMIES_CLEARED` section open: see [assault_levels.md](assault_levels.md) → *The level director*.
- **Scoring:** `ScoreTracker._on_boss_escort_spawned` pays an escort kill and the combo step, nothing else, and nothing once the boss is freed or `is_dying()` (duck-typed); the rule is on [scoring](../../game/systems/scoring.md#ships-launched-by-a-carrier-or-a-boss).

Gated by `tests/integration/test_boss_reinforcements.gd` (fixture `tests/helpers/fixture_boss_host.tscn`: a `Hangar` PERIODIC bay with
`opens_part`, a `Sector` ON_SECTOR_LOSS bay watching `WatchA` / `WatchB`, and `Other`).

## Boss death sequence

Source: `boss/boss_death_sequence.gd`.

`BossDeathSequence` is a boss's death spectacle: chained blasts across the hull, a camera rattle, a decaying spin and a burnt tint,
driven off the host's `death_started`. It is the one allowed second writer of the host's `rotation` / `modulate` (after the host has
called `suspend_ai()`), which is why it lives in `global/boss/`, outside the single-writer sweeps. Two rules are load-bearing:

- **The boss owns `queue_free()`, not the sequence node.** The host holds the death timer and frees itself, so deleting or renaming
  the sequence costs only the explosions. If the sequence owned the free, a renamed node would hang an `ENEMIES_CLEARED` section for
  its full timeout with no error.
- **The `ExplosionEffect` is parented to the host, never to the sequence node.** One hop too deep puts every blast inside the
  spinning hull.

Pinned by `tests/integration/test_boss_death_sequence.gd`, `test_fortress_incoming_damage_paths.gd` and `test_space_fortress.gd`.

## Capital-ship ram

Source: `boss/ram_cycle.gd`, `boss/ram_lane.gd`. The rules of play (the lane, the freeze, the rest, what calls it off) are on
[Boss phases and reinforcements](../../game/systems/boss_phases.md#the-ram). One cycle serves the Dreadnought (`critical`) and the Carrier (`overload`, Open Space only).

- **`RamCycle`** (RefCounted, built by the brain): `Step { IDLE, LINE_UP, WIND_UP, CHARGE, RECOVER }` (append-only), `step_changed(step)`.
  `new(params, mover, lane, contact_box, hull_size)`; `begin(pos, heading)`; `tick(delta, pos, heading, target, turn, length_limit, clamp_dir)` once per owner tick
  (its only clock) returns the heading to fly; `cancel()` when the brain stops being ticked (EMP, death, a lost engine).
  LINE_UP turns the nose onto the led aim (not aimed at `line_up_cap`: an abort). WIND_UP shows the lane, tracks for `track_fraction`, then **freezes** the line for good.
  CHARGE is one `mover.boost` of a whole number of ticks to a fixed end point, contact damage `damage` meanwhile. RECOVER is only a clock.
- **The cycle owns** the aim, the clocks, the freeze, the lane, the boost and the contact damage. **The brain owns** when to begin and the cooldowns, its turning (`turn`), its speed in
  every step but CHARGE, its lights, and its own movement `Phase`, set from `step_changed`.
- **`RamCycle.Params` has no defaults except `min_length` (0, never called off)**: fill every other field from the ship's config before `new()` (it is read once). `min_length` above 0 calls off a shorter charge at the freeze.
- `length_limit(pos, dir)` is the ship's boundary, measured from where the line froze: a crawl afterwards never lengthens the charge. `clamp_dir(v)` returns a unit direction (the
  Dreadnought's Assault dive cone). An invalid `Callable()` means no boundary / any direction.
- `line_frozen()`, `aim_point()`, `charge_dir()` / `charge_point()` / `charge_length()` / `charge_limit()` keep their last values after the cycle ends; ask `step()` too.
- **`RamLane`** (Node2D, a child of the hull): the drawn warning, the hull's beam wide from the bow, as long as the charge. No collision; the hull's contact box hurts.

- **The mover decides how a charge ends.** `RamCycle` only lets the boost run out. The Dreadnought's mover has no limits, so it stops at once; one with a `braking` limit coasts on
  (560 px/s at the Carrier's 40 px/s²: about 3,900 px). **A ship with a braking limit must call `mover.halt()` or it coasts for thousands of pixels.** `CarrierBrain._on_ram_step()` calls `mover.halt()` on every step but CHARGE, which also keeps the frozen lane still.

Gated by `tests/unit/test_ram_cycle.gd` (a bare rig), `tests/integration/test_dreadnought_ram.gd` and `tests/integration/test_carrier_ram.gd`.

## Capital-ship exhaust trail

Source: `boss/wake_trail.gd`. The rules of play are on [Boss phases and reinforcements](../../game/systems/boss_phases.md#the-exhaust-wake).
The Dreadnought lays it, and the overloaded Carrier, whose **root** ticks it, also from `route_tick()`, because a route never ticks a brain.

- **`WakeTrail`** (RefCounted, built by the ship): `new(tree_host, points, spacing, max_live, owner_group)`; `tick()` once per owner tick while the engines burn
  (its only clock), `reset()` on every tick they do not (the next `tick()` starts a fresh spacing). `reset()` runs while the engines are off, or the next
  burn continues from a stale spacing. `set_factors(radius_factor, life_factor)` applies to later puffs.
- `points` is id -> `Callable` returning that engine's live exhaust `Node2D`, or null once it is a wreck (a dead engine stops at once and is forgotten). **Make them from
  methods, not lambdas**: a lambda holds whatever it captured.
- Every `spacing` px a point travels, one `engine_wake.tscn` puff ([HAZARD.md](../../../assault/scenes/hazards/engine_wake/HAZARD.md)) goes deferred into
  `Hazards.container()`; with no container, or `max_live` of this trail's own puffs alive, the slot is skipped. `spawned()` / `skipped()` / `live()`. Puffs never hurt or
  steer `owner_group`.
- **The owner** decides when the engines burn, the factors, and which parts are engines.

Gated by `tests/unit/test_wake_trail.gd` (a bare rig) and `tests/integration/test_dreadnought_wake.gd`; the Carrier's in `test_carrier_phases.gd`.

## CollisionLayers

Source: `global/physics/collision_layers.gd`.

`CollisionLayers` (`class_name CollisionLayers extends RefCounted`, constants only) names every
physics layer bit the project uses, mirroring `project.godot [layer_names]` exactly: one constant
per named `2d_physics/layer_N`, equal to `1 << (N - 1)`. Layer numbers and every scene's authored
`collision_layer`/`collision_mask` values are unchanged — this only gives code a name to write
instead of a magic number.

| Constant | Value | `project.godot` name |
|---|---|---|
| `ENVIRONMENT` | 1 | `environment` |
| `ENVIRONMENT_INTERACTABLE` | 2 | `environment_interactable` |
| `ENVIRONMENT_PLAYER` | 4 | `environment_player` (typo `environemnt_player` fixed) |
| `PICKUPS` | 16 | `pickups` |
| `PLAYER_ROCKETS` | 32 | `player_rockets` |
| `PLAYER_HITBOX` | 64 | `player_hitbox` |
| `PLAYER_HURTBOX` | 128 | `player_hurtbox` |
| `ENEMY_HITBOX` | 256 | `enemy_hitbox` |
| `ENEMY_HURTBOX` | 512 | `enemy_hurtbox` |
| `HAZARD_CONTACT` | 1024 | `hazard_contact` |

Bit 4 (value 8) is deliberately unnamed and unused; no layer is allocated until something uses it
(e.g. `area_control`, 2048, planned for the gravity-well phase). `tests/integration/
test_collision_layer_names.gd` sweeps every `.tscn`/`.tres` outside `addons/` for a
`collision_layer`/`collision_mask` value and fails the gate if any set bit has no name in
`project.godot`, and separately asserts every named layer has a matching `CollisionLayers`
constant of the right value.

## DefenseProfile

Source: `defense_profile.gd`.

`DefenseProfile` (`class_name DefenseProfile extends Node`) is per-instance data for what a
`HurtBox` accepts, replacing a hardcoded mask assignment. A `Node`, not a `Resource`, because
armour state is runtime state that must be per-instance — a shared `Resource` would leak one
instance's changed flags to every instance using it, the same trap `ShipConfig.privatise()`
exists to avoid.

Exports `accepts_player_bullets` / `accepts_player_rockets` / `accepts_environment` /
`accepts_hazard_contact` (all default `true`) and `accepted_damage_types: Array[HitBox.DamageType]`
(default empty = accept all). `mask()` folds the four flags into a `CollisionLayers` bitmask (all
four true = 1121: `PLAYER_HITBOX | PLAYER_ROCKETS | ENVIRONMENT | HAZARD_CONTACT`). `apply_to(hurt_box)`
writes `mask()` and `accepted_damage_types` onto a `HurtBox`.

`BaseEnemy._ready()` resolves a `DefenseProfile` child by type if the scene authored one (no shipped
scene does today), otherwise creates a default one on the fly (mask 1121, so no scene needs editing)
and exposes it as `defense_profile`. **Armour is never a narrowed mask**: an armoured enemy keeps the
default 1121 and refuses damage in `_on_received_damage` (`RamCorvette`, `Carrier`, `SpaceFortress`, `Dreadnought`; see
`ArmorPlate` / `ArmorQuery`). An `EnemyModule` part (not a `BaseEnemy`) resolves an optional `DefenseProfile` child of its own
and applies it to its own `HurtBox` (`BaseEnemy` applies only the root's); without one it writes the layer and the mask
(1120, `EnemyModule.DEFAULT_MASK`) from the `CollisionLayers` constants.

## ContactProfile and ContactBlast

Source: `contact_profile.gd`, `contact_blast.gd`.

`ContactProfile` (`class_name ContactProfile extends Node`) is the offensive twin of `DefenseProfile`:
per-instance data for what **touching** an enemy does. `BaseEnemy._ready()` resolves a scene-authored one by
type, otherwise creates a default, exposes it as `contact_profile`, and calls
`setup(self, contact_hit_box, health)` (the hitbox may be null — the Bonus Drone has none).

| `mode` | `ContactHitBox` | On a registered touch |
|---|---|---|
| `NONE` | disabled | nothing |
| `COLLISION` (default) | **never touched** — every legacy enemy keeps its hitbox exactly as authored | `contact_made(area)` |
| `RAMMING` | on only while armed | `contact_made(area)` |
| `EXPLOSIVE` | on only while armed | `contact_made(area)`, then `detonate()` |
| `ARMOR` | on from `setup()`, armable | `contact_made(area)`; never detonates, never harms its owner; with `shove_speed > 0` also duck-typed `apply_knockback(dir * shove_speed)` on the touched hurtbox's parent (`OpenSpacePlayerShip` adds to `velocity`; `PlayerFighter` uses the base shove) |

- **The `ARMOR` shove** goes into the Open Space ship's `velocity`. Never send it through `apply_knockback_motion()`
  there: that clamps the ship to the Assault bounds.
- **Damage is always the hitbox's own `damage`** (`config.collision_damage`); "ramming only hurts while
  committed" is full damage while armed and none at rest. The rules of play per mode are on
  [Health, armour and shields](../../game/systems/health_and_armour.md#contact-modes).
- `set_armed(bool)` (RAMMING / EXPLOSIVE / ARMOR only; a no-op otherwise) toggles `monitorable` + `monitoring` with
  `set_deferred`, so it is legal from a physics callback. Arming while already overlapping the player registers
  exactly one hit (pinned engine behaviour). `BaseEnemy.suspend_ai()` arms the profile, so a route-driven enemy hurts
  on contact.
- EXPLOSIVE also detonates when the owner's `Health` (the one passed to `setup()`) reaches 0 **while armed**; dying
  unarmed never detonates. `detonate()` is idempotent and emits `detonated(position)` once.
- The blast is a `ContactBlast` (`extends HitBox`, layer 256, mask 0, CONTACT damage, circle of `blast_radius`) built
  by `ContactBlast.spawn(container, at, radius, damage, frames)` into the **owner's parent**, at the owner's global
  position, so it outlives the owner (same reason as `ExplosionEffect`). It parents itself through a deferred call
  on the blast (safe inside `area_entered`; frees itself if the container is gone first), stays live for
  `blast_frames` physics frames (default 3, clamped to ≥ 2 with an error) on its own counter — never
  `create_timer` — and then frees itself. The player's `HurtBox` (mask 1281) takes it like an enemy bullet.

```gdscript
# Scene-authored: add a ContactProfile child to the enemy's .tscn, then from the brain:
contact_profile.set_armed(true)     # entering the committed attack state
contact_profile.set_armed(false)    # leaving it
contact_profile.contact_made.connect(func(_a: Area2D) -> void: health.set_health(0))  # a drone that dies on impact
```

## ProjectileLifetime

Source: `projectile_lifetime.gd`.

`ProjectileLifetime` (`class_name ProjectileLifetime extends Node`) is a projectile's world-space
lifetime: add it as a child of the projectile (the "host"). Three independent rules, each disabled
at its zero default: `max_time` (seconds since arming), `max_distance` (px from the origin — the
point where it armed, not the owner, which may move or die), and `use_world_rect` (expire on
leaving the mode's rect, via `EnemyWorld.projectile_world_rect()` — a no-op in Open Space or on any
Assault camera that is not a provider). It never frees anything itself: the first rule that trips
emits the host's `expired` signal exactly once (duck-typed via `has_signal("expired")`, so it has
no dependency on `EnemyBullet`) and latches until the next `reset()`. A pooled bullet recycles
through its pool's `expired` connection; an unpooled one frees itself through its own `expired ->
queue_free` wiring. `expire_now()` is an immediate, explicit trip through the same latch.

**It arms lazily** — on `reset()`, or on its own first physics tick, whichever comes first, never
in `_ready()` — because an unpooled projectile positioned at its muzzle only *after* `add_child()`
(the player's sniper shot) is never `reset()`; arming in `_ready()` would record the
wrong origin and never resolve the rect. `EnemyBullet` carries one with derived defaults
(`max_time = 18 s`, `max_distance = 2400 px`) that reproduce its old hardcoded arena-bounds check
exactly against every shipped enemy-bullet speed; a new, slower bullet source must be added to
`tests/integration/test_enemy_bullet_lifetime.gd`'s source list and the defaults re-derived.
The pool side of a projectile's end (container, `persist_after_owner_death`, an empty pool) is in [BULLET_POOL.md](../../BULLET_POOL.md).

## Shield

Source: `shield_component.gd`, `bubble_shield.tscn`; the order of a hit is in `damage_reaction.gd`.

`Shield` (`class_name Shield extends Node`, child named `ShieldComponent`) is a *discrete-charge* shield: each charge absorbs one whole hit regardless of damage. Exports: `max_temporary: int = 5`, `bind_progression: bool = false`, `permanent_charges: int = 1` (range 0..10). When `bind_progression` is true the permanent count comes from `ShipProgressionState` and tracks it; otherwise it uses `permanent_charges` (use this for racers/generic ships to avoid the autoload dependency). Key API: `consume_one() -> bool` (temp stack first, then permanent; returns true if a hit was absorbed), `add_temporary()`, `restore_all_permanent()`, `set_all_zero()`, `set_hacked(bool)`. Permanent charges regenerate one per `REGEN_INTERVAL_SEC`; `consume_one()` and `set_all_zero()` restart that clock, a hull hit does not (the file's header says "of no damage"). `set_hacked(bool)` has no caller. Emits `shield_state_changed(snapshot)` (keys `perm_active`, `perm_max`, `temp_count`, `hacked`) and `shield_pickup_collected`.

The visual `bubble_shield.tscn` (`BubbleShield extends AnimatedSprite2D`, animations `shield_idle` / `shield_pick_up` / `shield_break`) is wired automatically by `PlayerBase._setup_bubble_shield()` — it instantiates the scene under `SpriteAnchor` and calls `setup(shield_component)`. Do not add it manually.

Ordering: in `DamageReaction._on_received_damage` the sequence is **on_hit hook → flash → `shield.consume_one()` (return if absorbed) → `health.decrease()`**. `PlayerBase._apply_damage` has its own order; it is told on [Health, armour and shields](../../game/systems/health_and_armour.md#when-you-are-hit).

```gdscript
shield.consume_one()        # returns true and pops one charge if any available
shield.add_temporary()      # pickup adds a temp charge (false if at cap)
```

## DamageReaction

Source: `damage_reaction.gd`.

`DamageReaction` (`class_name DamageReaction extends Node`) is the drop-in "ship takes a hit" router for *generic* destructible ships. Add it as a child, then call:

```gdscript
# setup(health, shield, hurt_box, sprite)
@onready var reaction: DamageReaction = $DamageReaction
func _ready() -> void:
    reaction.setup($HealthComponent, $ShieldComponent, $HurtBox, $Sprite2D)
    reaction.on_hit = func(dmg): top_speed *= 0.9   # optional per-hit hook
    reaction.died.connect(_on_died)
```

`setup(health, shield, hurt_box, sprite)` connects `hurt_box.received_damage → _on_received_damage` and `health.amount_changed → _on_health_changed`, and creates an internal `ExplosionEffect`. On a hit it runs the optional `on_hit: Callable`, flashes `sprite` to `flash_color` (export, default `(1,0.4,0.4,1)`) over `flash_time` (`0.18`), consumes a shield charge if present, else decreases health. When health hits 0 it emits `died`, explodes, and frees the parent. Pass `null` for `shield` if the ship has none.

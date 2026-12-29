# Stationary Defense Turret — fixed gun emplacement

**Role:** A static point that scans, notices the player, swings its head round at a readable turn rate and fires led bursts. It is the first
consumer of the Phase 8 weapon mounts.
**Fantasy / threat:** A fixed gun covering a lane. The danger is where its fire lanes cross, not the gun chasing you: you can see it turning
and you can out-strafe its partial lead.

> **Build state (Phase 8, t8).** Shell, `TurretMount` cycle, all six mounts (BURST_CANNON, SWEEP_BEAM, ROCKET_BATTERY, PULSE_RING, LANCE, BEAM_CANNON; six more came later for the
> large ships, below) and `AssaultDrift` are
> built, and so are turret groups and the power source (t9, `assault/scenes/structures/turret_group/`). The shield generator (t9s) and the heavy emplacement (t11, [`heavy_emplacement/`](../heavy_emplacement/ENEMY.md)) are built too. The art is built too (t15). Placed (t18, t19): level 1's `assault_pair` group in Deep Space's 3.0 s wave and the hub's `HubDefenseSite`. The same mounts arm the large ships
> (`ModularHull.build_mounts()`). Plan: `docs/plans/cmug23ona0015m52w4t1m73bc/3-plan.md` §2.7; the task plan is `docs/plans/cmvqw0vnb017rqs2xsyursu5d/3-plan.md`.

---

## Stats

| Property | Value |
|---|---|
| HP | 90 (`defense_turret_config.tres`; the `.tscn` Health node is overwritten in `_ready()`) |
| Damage | 0 contact: `ContactProfile` NONE and **no `ContactHitBox`** (the Bonus Drone precedent). Each burst-cannon round deals 8, the Pulse round's own damage |
| Speed | none: it has no `EnemyMover`. In Assault an `AssaultDrift` child scrolls it down at `assault_drift_speed` 60 px/s |
| Body | one `CircleShape2D` r 28 shared by the body (layer 1) and the `HurtBox` (layer 512, mask 65) |
| Sprite | `defense_turret_base.png` (64 px, a `Base` Sprite2D on the root) and one head per mount variant, `turret_head_<variant>.png` (a `Head` Sprite2D on the mount scene, rotated -90° so nose-down art points along the mount's +X, behind-parent so the rocket muzzle lamp draws over it). Unpowered = the mount's `modulate` darkens (the head only) and it droops to rest; the base is never tinted. The hit flash animates `Base:self_modulate` |
| Scene / config | `defense_turret.tscn` / `defense_turret_config.tres` (flat `DefenseTurretConfig`) |
| Score | 60; **`counts_as_escape` false**, so a turret that drifts off the bottom never breaks the combo |

---

## Mounts

One `TurretMount` scene per variant (`mounts/`), all built by `TurretMountBuilder.build()`. Every value is in the mount scene's exports; the turn rate is 2.0 rad/s unless a row says otherwise, and a mount's fire cone (`fire_cone_deg`, the full width: it fires within half of it either side of the aim) is 8° unless a row says otherwise. A gun mount's cooldown and charge move with the host's difficulty (*Difficulty: the gun mounts* below). "Past cover" means the mount fires without a clear line (`fires_past_cover()`); every other mount holds fire while a wreck or asteroid stands between its muzzle and the player.

| Variant | Scene | What it fires | Wind-up | Range | Cooldown | Notes |
|---|---|---|---|---|---|---|
| `BURST_CANNON` | `burst_cannon_mount` | 4 Pulse rounds 0.12 s apart at 300 px/s | 0.4 s charge | 700 | 2.2 s | the default mount; 8 damage a round |
| `HEAVY_CANNON` | `heavy_cannon_mount` | 2 Heavy Shells 0.35 s apart at 220 px/s | 0.7 s charge | 900 | 3.2 s | turn rate 0.9, cone 6°, `traverse_deg` 70; for ship hulls, no placed turret uses it |
| `BROADSIDE_WALL` | `broadside_wall_mount` | 2 walls 0.35 s apart, each 5 Pulse rounds at once 28 px apart across the aim, at 300 px/s | 0.6 s charge | 700 | 2.6 s | the Heavy Gunship's batteries; no head sprite |
| `SPREAD_CANNON` | `spread_cannon_mount` | 2 volleys 0.45 s apart of 5 Scatter rounds fanned over 40° at 260 px/s | 0.5 s charge | 420 | 2.8 s | a Space Fortress battery |
| `RAPID_PULSE` | `rapid_pulse_mount` | 10 Pulse rounds 0.07 s apart at 340 px/s | 0.3 s charge | 760 | 2.6 s | turn rate 2.6 |
| `BEAM_CANNON` | `beam_cannon_mount` | one beam, 1.2 s lit | 0.9 s warning line | 700 | 3.0 s | bearing frozen when the warning starts; the heavy emplacement's weapon |
| `LANCE` | `lance_mount` | one 24-damage hit | 1.0 s warning line, white for the last 0.5 s | 1100 | 4.0 s | tracks for the first 0.5 s, frozen for the last 0.5 s |
| `SWEEP_BEAM` | `sweep_beam_mount` | a beam turning 100° in 2.0 s (0.8727 rad/s) | 0.9 s warning line | 400 | 3.5 s | aimed at the start bearing, no turn-rate cap while lit |
| `ROCKET_BATTERY` | `rocket_battery_mount` | a salvo of 2 rockets 0.35 s apart | 0.5 s tube glow | 900 | 5.5 s | past cover; the rockets outlive the turret |
| `MISSILE_FAN` | `missile_fan_mount` | 5 Dumb rockets at once over 40° | 0.5 s glow | 900 | 6.0 s | past cover; the Dreadnought's rack; own head sprite (muzzle at x 21, the rack is shallow) |
| `TORPEDO_TUBE` | `torpedo_tube_mount` | one energy torpedo at 160 px/s | 1.0 s lock glow (white muzzle lamp) | 1100 | 7.0 s | past cover; turn rate 1.2, cone 10°; the Dreadnought's bow-chaser; head sprite 40 × 40, muzzle at x 32 |
| `PULSE_RING` | `pulse_ring_mount` | one expanding ring (gaps 2 × 45°, reach 280) | 0.8 s warning circle | trigger 300 | 3.5 s after the ring ends | does not aim; no cone |

Art: every mount scene carries a `Head` `Sprite2D`, `assault/assets/sprites/enemies/turret_head_<variant>.png`, rotated -90° so nose-down art points along the mount's +X and drawn behind its parent (so the rocket muzzle lamp draws over it). The torpedo tube's and the missile rack's heads are their own sprites; the broadside wall has none. Gate `test_ph8_sprites.gd`.

**The energy torpedo** (`projectiles/enemy_ordnance/energy_torpedo.tscn`, a pursuit-bomb `EnemyOrdnance`, not in `EnemyOrdnanceScenes.scene_for()`) is what the torpedo tube launches. It has `Health` 120 in damage units (shot down by 3 Standard, 3 Sniper, 5 Spread or 9 Gatling hits, with no blast), steers for 3 s at 0.6 rad/s, then flies straight, speeding up from 160 to 320 px/s. It detonates inside a trigger radius of 70 with a blast of 72 px and 25 damage. Its life is 10 s or 2400 px (3.0 s steering plus (2400 - 480) / 320 = 3.0 + 6.0 = 9.0 s of flight, so the distance ends it first). The tube keeps one persistent pool of `ceil(max_time / (period × pool_period_factor)) + 1` torpedoes (4 at a factor of 0.45) and counts `torpedoes_refused` when the pool is dry. Gates: `test_turret_mount_variants.gd`, `test_enemy_ordnance.gd`, `test_enemy_bullet_lifetime.gd`.

---

## Behaviour

- **Root (`DefenseTurret`).** It never rotates (`rotation` stays 0) and never moves itself.
  - `is_ai_driven()` is false and `accept_tow()` is false.
  - `is_laser_blocking()` is false, so the player's mining beam passes over the root and burns it.
  - It joins group `enemies` in `_ready()`.
  - `variant` (≥ 0) overrides the first slot's mount variant. A wave sets it with `.prop("variant", TurretMount.Variant.X)`.
- **Mounts.** `MountSlots` holds one `TurretMountSlot` marker per mount. It has `variant`, `rest_bearing_deg`, and `turn_rate_override`
  (−1 keeps the mount scene's `turn_rate`; ≥ 0 is copied onto the mount before `setup()`) and `traverse_deg_override` (same rule, for the mount's `traverse_deg`, Ph10 t3).
  `TurretMountBuilder.build()` (`mounts/turret_mount_builder.gd`, static) is the one place a mount and its pools are built; a slot's own `TurretMountSlot.rng`, when set, replaces the host's generator for that mount; `DefenseTurret._build_mounts()` and `ModularHull.build_mounts()` both call it.
  **`traverse_deg`** (default 360 = unlimited, bit-identical to Ph8): below 360 a mount works in offsets from rest, aims, scans and fires only inside `rest ± traverse/2`, turns linearly *along* the arc (never through the blocked sector) and holds fire (as if `can_fire` were false) while the target's bearing is outside it. In `_ready()` the turret does the following for
  each slot:
  - instantiates `TurretMountScenes.scene_for(variant)` under the slot (an unbuilt variant gives a warning and an empty slot);
  - builds every pool in `pool_specs()` as a **root child** named `<name>_<slot index>`, so the rounds land in the turret's own container;
  - calls `mount.setup(self, pools, owner_group)`.
- **Owner group.** It is `set_turret_group(group)`'s `owner_group`, read duck-typed and called before `add_child`, or `&"turret_<instance id>"`
  when there is no group. Phase 8's beams and rings exempt this set.
- **Power.** `set_powered(false)` powers every mount down and turns the light OFF:
  - a telegraph never lands;
  - a burst stops with no further `acquire()`;
  - rounds already in flight live on in their pool;
  - the head eases to `rest_bearing_deg` and stays there ("droop").
  - Re-powering is ignored; switching a dark group back on is not planned (it would undo the reward for killing the reactor).
- **Groups (t9).** A `TurretGroup` spawns turrets from `TurretGroupSlot`s: the slot's `variant` and `rest_bearing_deg` (-> `rest_bearing_override`, the first
  slot's scan centre) are set before `add_child`, the turret joins the group's owner group, and its mounts' `telegraph_gate` becomes the group's
  `request_telegraph()` (TELEGRAPH starts at least 0.3 s apart across the group). The group's power source dying calls `set_powered(false)`.
- **Jammer link (Phase 20).** A group linked to a jamming tower calls `set_cooldown_factor()` (`TurretMount.cooldown_factor`: the cooldown counts
  down by `delta / factor`; 1.0 is today's pace) while the tower is lit, on every mount, and stuns the turret for 2 s when that tower is killed
  (a group that is already dark is not stunned). The factor is 0.9 / 0.75 / 0.7 / 0.65 by difficulty (the tower's `link_cooldown_factor`). A turret whose group
  `expects_jammer_link()` sizes its pools for `TurretGroup.LINK_POOL_FACTOR` 0.65. Gate `test_jammer_link.gd`.
- **EMP.** `answers_emp()` is true although the turret has no mover: every mount `scan(0.0)`s (a telegraph never lands), the light goes OFF and the
  brain is not ticked for the window. The turret stays tangible.
- **Brain (`DefenseTurretBrain`, `Phase { SCAN, NOTICING, ENGAGED, UNPOWERED }`).** It runs one tick per physics frame through
  `BaseEnemy._physics_process`.
  - Perception in Open Space: the player within `perceive_radius` 900 px, kept until beyond `lose_radius` 1100.
  - Perception in Assault: the turret's centre inside `EnemyWorld.view_rect()`. It never fires from off-screen.
  - SCAN → NOTICING (one `StateLight.blink_once()`) → ENGAGED after `notice_time` 0.3 s. Losing the player drops it back to SCAN.
  - In ENGAGED each mount gets `tick(delta, target, can_fire)`, with `can_fire = mount.line_clear(target)`. A wreck or an asteroid between
    **that mount's muzzle** and the player holds its fire (the rocket battery fires past cover). The ray runs only on the physics step.
  - Light: CHARGING while a mount is in TELEGRAPH, COMMIT while one `is_committed()`, ARMED in TRACK / FIRE / COOLDOWN with `can_fire`, OFF
    otherwise.
- **`TurretMount` cycle** (`mounts/turret_mount.gd`, `Phase { SCAN, TRACK, TELEGRAPH, FIRE, COOLDOWN, UNPOWERED }`). The mount writes **only its
  own `rotation`**, turn-rate limited.
  - **Line of sight is per gun** (`line_clear(target)`, asked by the host brain for `can_fire`, never by `tick()`, so a route cue always fires; **a new turret brain passes it into `can_fire` and nowhere else**: asked inside `tick()` it would stop route cues firing): true
    at once for a mount that `fires_past_cover()`, with no target, outside a physics frame, or while no hazard is registered and no asteroid
    exists (no ray). Otherwise a cached ray from the muzzle, cast again on a tick where it matters (TELEGRAPH, FIRE, TRACK about to
    telegraph) or once older than `LINE_REFRESH_TICKS` 12; `setup()`, `scan()` and `power_down()` put it out of date. One tick of warning light
    can show before a blocked gun withdraws it.
  - SCAN is a triangle sweep of `scan_arc_deg` 90° about `rest_bearing_deg` at `scan_speed` 0.4 rad/s. Its start offset comes from the brain's
    rng.
  - TRACK aims at `P.lerp(intercept, lead_blend 0.6)`, a partial lead.
  - TRACK → TELEGRAPH needs all of these: the cooldown over, the target inside `fire_range` 700, `aim_error() ≤ fire_cone_deg / 2` (4°), and
    the optional `telegraph_gate` (a group's stagger, t8).
  - The cooldown is its own clock. Any exit from FIRE except a power-down sets it, so a flickering perception never fires faster than the
    exports.
- **Burst-cannon mounts** (`BurstCannonMount`, `mounts/burst_cannon_mount.tscn`, and the variants on it in the table above). In order: the charge (light CHARGING, no line), the
  burst (`burst_count` rounds `burst_gap` apart from a `BurstClock`), the cooldown.
  - A due round outside the cone is held (`shots_held`), never fired wide.
  - The burst cannon's pool `PulsePool_0` is `EnemyRounds.pool_size_for(4, 8 s, 2.96 s)` = 12 rounds. A variant sizes its pool for what one period fires: `burst_count × wall_count` (broadside wall), `burst_count × pellets` (spread cannon).
  - `BurstCannonMount.pellets` (default 1) / `pellet_spread_deg` (default 0) are what make a volley: the outer pellets leave ±`pellet_spread_deg / 2` from the aim, with one cone check per volley. At `pellets` 1 every older mount is bit-identical (`test_turret_mount_variants.gd` re-checks the traverse gate's `TRACE_360`).
  - The spread cannon's `fire_range` 420 is inside the Scatter round's 450 px reach plus the 28 px muzzle; the reach row of the same test holds every bullet-firing variant to `fire_range <= its round's max_distance`.
  - The broadside wall has no `Head` sprite: its host part draws the gun (`test_ph8_sprites.gd`'s `HEADLESS`). Its slot carries its own `rng`.
- **Beam mounts** (`mounts/beam_turret_mount.gd`, `sweep_beam_mount.gd`; scenes `sweep_beam_mount`, `lance_mount`, `beam_cannon_mount`). Each fires one `EnemyBeam`
  that is a **mount child at the muzzle**, set up with the turret as host and its owner group (a turret group never burns its own members; killing the turret
  frees the beam). The mount ticks the beam from `_pre_tick`, **before** the phase step, so the mount and the host's light change on the beam's own tick.
  **The shown line is the line that fires:** the mount stops turning (and its aim point freezes) when TELEGRAPH starts, or - the lance - at the last
  `commit_seconds`. Aim is `P + v * telegraph_seconds * lead_blend`; no fire without line of sight.
  The Beam and Sweep cannons freeze at TELEGRAPH start and their light stays yellow on purpose: the warning line is drawn on the exact path, so
  the line is the lock cue. Raising `commit_seconds` to get a white light would let them re-aim (`beam_turret_mount.gd` uses it as the lock time).
  - **BEAM_CANNON** - `beam.tscn`, range 700, cooldown 3.0: bearing frozen at TELEGRAPH start; 0.9 s warning, 1.2 s lit.
  - **LANCE** - `lance.tscn`, range 1100, cooldown 4.0: tracks for the first 0.5 s of its 1.0 s TELEGRAPH, frozen for the last 0.5 s (light COMMIT, white line), then one 24-damage hit.
  - **SWEEP_BEAM** - `sweep_beam.tscn`, range 400, cooldown 3.5: the mount aims at the **start bearing** `aim - s * 50`° (`s` = sign of the player's angular velocity about the
    turret; a still player draws `s` from the brain's rng once per shot), shows the line there, then ACTIVE turns the mount `s * sweep_rate` (0.8727 rad/s, 100° in 2.0 s)
    toward and through the player. **No turn-rate cap during ACTIVE** - the sweep rate is the weapon's, read from the beam scene.
  - `power_down()` cancels a telegraph (never lethal) or fades a lit beam within the tick; it never restarts. The light: CHARGING in TELEGRAPH, COMMIT beats CHARGING in a lance's commit, ARMED while lit and the line to the
    player is clear (a lit beam runs on if cover comes between, but the light goes OFF).
- **ROCKET_BATTERY** (`mounts/rocket_battery_mount.gd`, `rocket_battery_mount.tscn`). TRACK -> 0.5 s tube glow (light CHARGING, a lamp swells at the muzzle) -> a salvo of 2 Phase 5
  `EnemyRocket`s 0.35 s apart (`BurstClock`) -> 5.5 s cooldown; range 900. Each rocket is PURSUIT with probability 1/3 (`pick_kind()`, one draw from the brain's rng), else DUMB (Phase 19, for every host of this mount: after the draw, Dumb at a player in a lit jammer field, else (not on Easy) PURSUIT when `pursuit_chance > 0` and a wreck or asteroid stands between the muzzle and the player, so the rocket can go round it (`CoverDetour`); a route cue's ordered kind stays), launched along
  the barrel with the mount's predicted aim point. **Fires without line of sight** (`fires_past_cover()`, the Missile Corvette rule); never from off-screen in Assault. Two pools,
  `DumbPool_0` / `PursuitPool_0`, root children of the turret with `persist_after_owner_death` (a rocket outlives its turret and frees itself on `expired`), each
  `EnemyRocketScenes.pool_size_for()` over a stand-in (`salvo_count`, period = glow + salvo + cooldown) = 2. The turret answers the launcher contract: `launch_velocity()` ZERO and
  `rocket_clear_radius()` = body radius 28 + 4, so a rocket opens its impact box only once clear and never hits its own turret.
- **PULSE_RING** (`mounts/pulse_ring_mount.gd`, `pulse_ring_mount.tscn`). Idle until the player is within `trigger_range` 300 of the mount, then one `EnergyRing` (a mount child centred on the
  mount, owner-ticked from `_pre_tick`, gaps from the rng): 0.8 s TELEGRAPH, expansion to 280, FADE, then 3.5 s cooldown counted from the end of the expansion. The mount does not aim
  (`_tracks()` false, `fire_cone` ignored) and, like every mount but the rocket batteries and the torpedo tube, holds fire without line of sight. The ring never hurts the turret or its group. `power_down()` cancels a
  telegraph and fades an expanding band.
- **Assault.** `AssaultDrift` moves it down 60 px/s and frees it below `EnemyWorld.projectile_world_rect()`. It does nothing in Open Space.
- **Death / scoring:** standard `BaseEnemy` death, score 60, `wreck_chance` 0 (Phase 19 declined wreckage of structures: they already explode).

---

## Difficulty: the gun mounts (Phase 16 t7)

`TurretMountBuilder.build()` tunes a gun mount to its host's difficulty before the pools are sized (route ships and non-enemy hosts
build at Normal). Judgement numbers, not play-tested.

| Mount field | Easy | Normal | Hard | Very Hard |
|---|---|---|---|---|
| `cooldown_seconds` | × 1.3 | scene | × 0.8 | × 0.75 |
| `charge_seconds` (floor 0.25 s; `BroadsideWallMount` 0.5 s, Phase 20) | × 1.3 | scene | × 0.85 | × 0.8 |
| `lead_blend` | 0.3 | 0.6 | 0.75 | 0.75 |
| `swaps_blocked_dumb` (rocket battery; Phase 20 t11) | off | on | on | on |

The maps are `TurretMount.DIFFICULTY_LEVERS` plus a suffixed `charge_seconds` map on the burst, rocket battery and torpedo scripts.
Gaps inside a burst or salvo, turn rate, range and projectile numbers never move; **BEAM_CANNON, SWEEP_BEAM, LANCE and PULSE_RING
are never tuned** (their fairness rules read the scene values). A rocket battery's rockets also take the host's level. Gate
`test_difficulty_weapons.gd`.

The turret's own lever (Phase 16 t8) is `notice_time`: 0.42 / 0.3 / 0.24 / 0.21 s (`test_difficulty_heavies.gd`).

## Config exports (`DefenseTurretConfig`)

| Export | Default | Meaning |
|---|---|---|
| `max_health` / `collision_damage` / `score_value` | 90 / 0 / 60 | Defence and scoring |
| `counts_as_escape` | false | Drifting out of Assault never breaks the combo |
| `perceive_radius` / `lose_radius` / `notice_time` | 900 / 1100 / 0.3 | Open Space perception |
| `assault_drift_speed` | 60 | Copied onto the `AssaultDrift` child |
| `hazard_avoidance` / `hazard_margin` / `wreck_chance` | 0 / 0 / 0 | No mover; no wreck |

Weapon tuning is **not** in the config. It lives in the mount scenes' exports (`turn_rate`, `fire_range`, `lead_blend`, `fire_cone_deg`,
`scan_arc_deg`, `scan_speed`, `cooldown_seconds`, plus the burst's `charge_seconds`, `burst_count`, `burst_gap`, `round_speed`,
`round_scene`; the rocket battery's `charge_seconds`, `salvo_count`, `salvo_gap`, `pursuit_chance`; the pulse ring's `trigger_range`, `ring_scene`), so a mount behaves the same on any host (Phase 10). Gates read them through `TurretMountScenes.export_of()`.

---

## Spawn notes

- WaveBuilder method: `b.defense_turret()` (const `DEFENSE_TURRET`); `.prop("variant", TurretMount.Variant.BURST_CANNON)` picks the weapon.
- **Never in an `ENEMIES_CLEARED` section** (persistent fire; the phase rule). Placed (t18, t19): level 1's `assault_pair` group (Deep Space 3.0 s wave, `.at(64, -220)`) and the hub `HubDefenseSite` (sweep, rocket and lance turrets).
- **Jamming towers (Phase 20):** the hub site is linked to the `SectorJammer` (`jammer_path`), and level 1 places the `jammed_pair` preset (a burst
  turret, a pulse-ring turret and a local jammer) at 62.0 s on Hard and Very Hard.

---

## Files

```
defense_turret/
├── ENEMY.md
├── defense_turret.tscn / .gd             DefenseTurret (mount building, set_powered, set_turret_group)
├── defense_turret_brain.gd               DefenseTurretBrain (SCAN, NOTICING, ENGAGED, UNPOWERED)
├── defense_turret_config.gd / .tres      DefenseTurretConfig
├── turret_mount_slot.gd                  TurretMountSlot (Marker2D)
└── mounts/
    ├── turret_mount.gd                   TurretMount (Variant, Phase, the cycle and its hooks)
    ├── turret_mount_scenes.gd            TurretMountScenes (scene_for, export_of)
    ├── turret_mount_builder.gd           TurretMountBuilder (the one mount + pool builder)
    ├── heavy_cannon_mount.tscn           HEAVY_CANNON (BurstCannonMount + Heavy Shell)
    ├── spread_cannon_mount.tscn          SPREAD_CANNON (BurstCannonMount, 5 Scatter pellets over 40 deg)
    ├── rapid_pulse_mount.tscn            RAPID_PULSE (BurstCannonMount, 10 Pulse rounds 0.07 s apart)
    ├── broadside_wall_mount.gd / .tscn   BROADSIDE_WALL (BroadsideWallMount, walls of 5 Pulse rounds)
    ├── beam_turret_mount.gd              BeamTurretMount (lance + beam cannon; the beam child, freeze rule)
    ├── sweep_beam_mount.gd               SweepBeamMount (start-bearing aim, sweep rotation)
    ├── rocket_battery_mount.gd / .tscn   RocketBatteryMount (salvo of 2, root pools, fires past cover)
    ├── pulse_ring_mount.gd / .tscn       PulseRingMount (EnergyRing child, trigger_range)
    ├── sweep_beam_mount.tscn / lance_mount.tscn / beam_cannon_mount.tscn
    ├── missile_fan_mount.tscn            MISSILE_FAN (RocketBatteryMount, 5 rockets in a fan)
    ├── torpedo_tube_mount.gd / .tscn     TORPEDO_TUBE (TorpedoTubeMount, one energy torpedo)
    └── burst_cannon_mount.gd / .tscn     BurstCannonMount
```

Shared: `global/components/assault_drift.gd` (`AssaultDrift`).
Tests: `tests/integration/test_defense_turret.gd` (both harnesses), the turret case in `test_enemy_dual_mode.gd`, the tow row in
`test_base_enemy.gd`, the jammer link in `test_jammer_link.gd`, the burst speed in `test_enemy_bullet_lifetime.gd`, and the roster rows in `test_enemy_contact_damage.gd`,
`test_contact_hitbox_geometry.gd`, `test_enemy_hurtbox_geometry.gd` and `test_wreck.gd`. Fixture: `tests/helpers/fixture_turret_mount.gd`.

---

## Design checklist (IDEAS §43)

**Combat verb:** Can you break the structure before it makes this space unsafe?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A 60 × 60 round base (`defense_turret_base.png`, class 48–96 px, `test_sprite_readability.gd`) with one head shape per mount variant. |
| 2 | Preferred combat distance? | The player picks it: it never moves. The burst cannon fires inside `fire_range` 700; the sweep 400, rocket battery 900, lance 1100. |
| 3 | Movement signature? | None. Only the head turns (`turn_rate` 2.0 rad/s) and sweeps `scan_arc_deg` 90° when idle (`test_the_root_stays_still_and_only_the_mount_turns_at_its_turn_rate`). |
| 4 | How does it attack? | Its mount: by default a 4-round burst (`burst_count` 4) with `lead_blend` 0.6; `variant` swaps in beam, sweep, lance, rocket or pulse-ring mounts (`test_defense_turret.gd`). |
| 5 | Player approaches from behind? | No rear: the head turns all round. A half turn takes about 1.6 s at 2.0 rad/s, so circling it is the counterplay (`turn_rate`). |
| 6 | Player boosts away? | Open Space: it drops the player beyond `lose_radius` 1100. Assault: it stops once it is outside the view. |
| 7 | Fights off-screen? | No. Assault gates on `EnemyWorld.view_rect()` (`test_assault_no_round_while_the_turret_is_above_the_view`), Open Space on `perceive_radius` 900; no line of sight holds every mount but the rocket batteries and the torpedo tube. |
| 8 | Retreat or reposition? | None: it is fixed. In Assault `AssaultDrift` scrolls it off at `assault_drift_speed` 60. |
| 9 | Distinct telegraph? | A NOTICING blink, then the head turns onto you and the `StateLight` goes yellow (`charge_seconds` 0.4 on the burst). The lance turns white for its frozen last 0.5 s; the beam and sweep stay yellow, their drawn line being the lock cue. |
| 10 | Does killing it change the encounter? | Yes: its fire lane opens. In a group the choice is turret or `PowerSource` first (`test_killing_the_power_source_shuts_every_member_down_in_the_same_call`); with a linked jamming tower, killing the tower ends the faster fire and stuns the group (`test_jammer_link.gd`). |
| 11 | Works in Open Space without camera coordinates? | Yes: perception is by distance (`test_open_space_perception_notices_at_899_px_ignores_901_and_keeps_to_1100`). |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: the same brain, drifting with the corridor. It has no mover, so it has no route actions (`test_mode_compatibility.gd`). |
| 13 | Does its sprite communicate its state? | The `StateLight` and the head's aim; unpowered heads darken and droop to `rest_bearing_deg` (`test_power_down_stops_the_burst_and_droops_the_mount`). The base never changes. |
| 14 | Armour, shields, weak points? | None of its own: `max_health` 90. A `ShieldGenerator` in its group gives it a bubble. |
| 15 | Works alone? | Yes: a lone turret is a lane to avoid (`MountSlots` holds its own gun). |
| 16 | Better combined with? | A turret group: overlapping lanes, a `PowerSource` and a `ShieldGenerator` (`test_turret_group.gd`); a linked jamming tower (`test_jammer_link.gd`). |
| 17 | Deterministic tests? | `test_defense_turret.gd`, `test_turret_mount_variants.gd`, `test_turret_mount_traverse.gd`, `test_jammer_link.gd`, `test_mode_compatibility.gd`. |

**Known gaps:** it has no rear answer and no retreat (accepted: a fixed structure); the base shows no damage or destroyed state (accepted: a structure does not smoke); beam and sweep turrets never turn white (accepted: the line is the cue); a dark group is never switched back on (not planned: it would undo the reward for killing the reactor); beam, sweep, lance and pulse-ring turrets do not change with the difficulty (not planned: their fairness rules read the scene values and each would need its own).

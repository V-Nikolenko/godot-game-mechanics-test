# Dreadnought — the hunting boss you dismantle in any order you like

**Role:** Phase 12's boss, the Space Fortress's opposite: a large warship that hunts the player on long arcs instead of holding a point. **Never call it a
"station"** in code, nodes or docs: Open Space already has "Fortuna Space Station" (a `MissionTrigger`). Not placed in a level or the hub yet (t14 adds the hub;
level placement is Phase 15).
**Fantasy / threat:** an armoured 208 × 448 hull carrying eight breakable modules. The player chooses what to break first (weapons, engines, the shield
generator or the core) with no menu and no weak-point prompt: every part is vulnerable from the start, and the core and engines are only bubbled while the
generator lives.

Plan: `docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md` §2.1 (phase tracks) and §2.6 (this shell); §2.7 movement (t7), §2.8 weapons (t8), §2.9 wake (t9), §2.10
ram (t10), §2.11 bays (t11), §2.12 density (t12), §2.13 art (t13), §2.14 hub (t14). Task plan of the shell: `docs/plans/cmwxe0ee801cpqs2ygkhtpp09/3-plan.md`.

**Built so far:** t6 the shell (hull, parts, the generator's bubble, both phase tracks with their visual consequences, death, EMP, homing, the test fixture, every
roster gate).
**Not yet:** movement (t7: it does not move or turn yet, the brain's movement `Phase` stays IDLE), weapons and mounts (t8), wake (t9), ram (t10), bays and
interceptors (t11), its own art (t13: the sprites are Carrier / fortress placeholders), hub placement (t14).

---

## Stats

| Property | Value |
|---|---|
| Hull | rectangle 208 × 448 (`RectangleShape2D`, one sub-resource shared by the body, the root `HurtBox` and the `ContactHitBox`); root body layer 0 / mask 0 (blocks nothing, the mining laser included) |
| Local axes | nose local **+y**, port local **+x**, starboard local −x (the Carrier's convention); `heading()` = `Vector2.DOWN.rotated(rotation)` |
| Hull HP | `core_health` 900 (root `Health`, the death plumbing): no hit ever lowers it; it drops to 0 only when the core dies |
| Contact | 25, `ContactProfile` ARMOR with `shove_speed` 260 |
| Score | 1500, `counts_toward_wave_clear` / `counts_as_escape` true, `wreck_chance` 0 (no capital wreck: Ph19) |
| Hazards | `hazard_avoidance` 0.3, `hazard_resistance` 0.85 (IDEAS §18.6 "a heavy dreadnought partially resists"), copied onto the mover by `BaseEnemy` |
| Mover | `EnemyMover`: `turn_lerp` 0, `acceleration` / `braking` 0, `max_turn_rate` 2.5 (the brain's heading turn is the only thing that bends its path, t7) |
| Death | `death_sequence_duration` 2.4 s, `death_blast_count` 10, `DeathSequence` (`BossDeathSequence`) `blast_spread_radius` 150 |
| EMP | every source's window × `emp_factor` 0.4; a no-op while dying (it still answers, so an EMP Blast never process-disables the wreck) |
| Scene / config | `dreadnought.tscn`, `dreadnought_config.tres` (`DreadnoughtConfig`, flat) |

## Parts (`Modules/*`, `EnemyModule`s; `ModularHull` beside them)

Every part starts vulnerable (no locks), has `Sprite`, `HurtBox` (a rectangle), `HomingPoint` (its centre) and `Light` (`StateLight`), `hull_share` 0, and lies
inside the hull rectangle. HP comes from the config (written by the root over the scene's values, part `Health` included).

| Part | id | Role | Centre | Hurtbox | HP | Bubble |
|---|---|---|---|---|---|---|
| `TorpedoTube` | `torpedo_tube` | WEAPON | (0, +196) | 40 × 48 | 200 | — |
| `MissileRack` | `missile_rack` | WEAPON | (0, +110) | 56 × 48 | 220 | — |
| `BroadsidePort` | `broadside_port` | WEAPON | (+84, +20) | 40 × 176 | 260 | — |
| `BroadsideStarboard` | `broadside_starboard` | WEAPON | (−84, +20) | 40 × 176 | 260 | — |
| `ShieldGenerator` | `shield_generator` | WEAK_POINT | (0, +30) | 48 × 48 | 160 | (it makes the bubble) |
| `Core` | `core` | CORE | (0, −70) | 72 × 72 | 900 | yes |
| `EnginePort` | `engine_port` | ENGINE | (+56, −192) | 64 × 64 | 240 | yes |
| `EngineStarboard` | `engine_starboard` | ENGINE | (−56, −192) | 64 × 64 | 240 | yes |

Each engine has a `WakePoint` (`Marker2D`) at hull-local (±56, −264), outside the hull, for t9's puffs.

**The bubble** is one `ShieldSector` (`global/boss/shield_sector.gd`): generator `shield_generator`, protected core and both engines, from the config
(`shield_capacity` 120, `shield_regen_delay` 3.0 s, `shield_regen_seconds` 4.0 s, `shield_reboot_seconds` 6.0 s, `shield_pad` 10 px over the part's half-diagonal).
The generator's death bares all three for good, in the same call.

| Target | Gain | Cost |
|---|---|---|
| a weapon | that attack goes silent for good (t8) | interceptors burst out of its wreck (t11) |
| an engine | one: lopsided, can only circle tightly toward the dead side (t7); two: no movement, no wake, no ram | crossing the wake (t9); two dead → `crippled` frenzy |
| the shield generator | the bubble drops on core and both engines | it sits amidships between both broadsides |
| the core | the kill; ≤ 35 % → `critical` | bubbled while the generator lives; `critical` starts the ram (t10) |

## Armour, homing and the duck-typed answers

The hull is armour (the fortress / Carrier rule): `deflects_hit()` / `is_armored()` true, so a player bullet, rocket or asteroid that reaches the hull is
refused (`armor_deflected(damage)`, a white flash, no HP lost) and a projectile flies on to the part behind it. `homing_point(from)` = the nearest live part's
centre (the hull centre once none is left). `is_laser_blocking()`, `can_be_repaired()`, `accepts_ward()` false; tow refused in every brain phase;
`launch_velocity()` = its velocity; `rocket_clear_radius()` = half the hull diagonal + 8 ≈ 254.97 px. Group `enemies` and its owner group
`dreadnought_<instance id>` (its own ordnance, puffs and escorts never hurt the owner set).

## Two phase tracks (plan §2.1)

The destruction order is free, so one ordered ladder cannot express it: two ordinary `BossPhaseDriver` nodes on the root.

| Node | Track | Phases | Declared `changes` |
|---|---|---|---|
| `PhaseDriver` | `&"hull"` | `hunting` START → `critical` (core ≤ `critical_core_ratio` 0.35) | `critical`: MOVEMENT, ATTACKS, VISUALS |
| `EngineDriver` | `&"engines"` | `twin_engines` START → `listing` (1 engine destroyed) → `crippled` (both) | `listing`: MOVEMENT, ARENA, VISUALS; `crippled`: MOVEMENT, ATTACKS, ARENA, VISUALS |

The root connects each driver's `phase_entered` with its track bound and forwards every entry to `DreadnoughtBrain.on_boss_phase(track, phase_id)`, then applies
its visuals; **nothing is applied once dying** (a part killed during the death sequence still steps a track). `BossReinforcements` binds `PhaseDriver`.

Visuals (the shell's part):
- `listing`: `dead_engine_side()` is written (+1 port, −1 starboard) and that side's `ListSmoke/Port` or `ListSmoke/Starboard` sprite shows.
- `crippled`: `dead_engine_side()` back to 0 (both dead); `EmergencyLights` strobes (`visible` toggled every `emergency_strobe_period` 0.2 s from `_process`).
- `critical`: the core `Light` blinks COMMIT / OFF every `core_blink_period` 0.25 s (never over a wreck) and `CriticalOverlay` shows.

The brain's attack cap (`attack_cap()`): `max_concurrent_attacks` 2, `critical_max_concurrent_attacks` 3 once `critical` **or** `crippled` has been entered (a later
entry on the other track never lowers it).

**`phase_snapshot()`** (IDEAS §25 as a gate; phase-driven fields only): `movement` / `attacks` / `arena` are the brain's (`[]` until t7 / t8 / t9);
`vulnerable` is always `[]` (no locks); `reinforcements` is `[activated bay ids, 0]` (constant); `visuals` is `[list smoke side, emergency lights mode,
core light mode, critical overlay]` — the fields the handler set, never a live light.

## Death

Core `destroyed` → root `Health` 0 → latched once: `died`, a harmless corpse (hurtbox monitoring and contact layer off, deferred), `suspend_ai()`, every
mount `power_down()`, `brain.silence()`, `reinforcements.scuttle_all()`, `death_started` (the `BossDeathSequence`), then a `Timer` node frees the escort
container and the hull `death_duration` later (0: in the same call).

## Brain (`DreadnoughtBrain`, the t6 shell)

`enum Phase { IDLE, NOTICING, RETURNING, ENTER, HUNT, LINE_UP, WIND_UP, CHARGE, RECOVER, HOLD }` (append-only; engaged = HUNT … HOLD). `phase` is a **field**
(the epic plan's `phase()` method cannot coexist with it in GDScript, and the every-phase tow sweep writes it). Shell API: `bind(host, hull, reinforcements)`,
`on_boss_phase(track, id)`, `boss_phase(track)`, `attack_cap()`, `attack_gate_for(part_id)` (bound per WEAPON mount by the root after `build_mounts()`: true when
the part is already committed or fewer than `attack_cap()` parts are), `committed_parts()`, `silence()`, `on_emp_started()`, `is_engaged()`, `jets_active()`
(false), `heading()`, the three snapshot getters, `accepts_tow()` false. `tick()` only ticks the bays. It never writes velocity or rotation.

## Placeholder art (t13 replaces it)

Hull `carrier/hull.png` scaled to 208 × 448; tube and broadsides `carrier/gun(_wreck).png`; rack `space_fortress/battery_missiles(_wreck).png`; generator
`space_fortress/generator_closed` / `generator_wreck`; core `carrier/core_plated` / `core_wreck`; engines `carrier/engine(_wreck).png`; list smoke and emergency
lights `space_fortress/thruster.png`; overlay `space_fortress/critical_overlay.png`.

## Tests

- `tests/helpers/dreadnought_fixture.gd`: `spawn(h, opts)` (seeded, `start_engaged`, physics off unless `physics: true`; `quiet` by default — attack caps 0,
  escort caps 0, `ram_first_delay` 1e6 unless `ram: true`; an unknown `props` key is refused before anything is instantiated), `hand_tick(d, dt)` (the fortress
  position-overwrite tick), `damage_part` / `kill_part` (the real absorb path, a live bubble broken first), `ladder(d, steps)`, `core_ratio_hp(d, ratio)`.
- `tests/integration/test_dreadnought.gd`: scene and config, armour (real bullets, 16×), free order and the bubble, core death, the two tracks (36 % / 35 %
  boundary, the cap), §25 on three pinned paths with a no-change boundary, the blink and strobe, EMP, homing and refusals, builder and fixture.
- `tests/integration/test_dreadnought_incoming_damage_paths.gd`: homing rocket, warhead, asteroid (refused and on a bare part), mining laser (not blocked, burns a
  part, a layer-1 Dreadnought still passes it) and the layer-1 boundary body — the fortress file's mirror.
- Roster / invariant gates: contact damage, contact-hitbox geometry, hurtbox geometry, base enemy, config isolation, boss phase rules (two drivers), explosion
  placement, plus every automatic sweep.

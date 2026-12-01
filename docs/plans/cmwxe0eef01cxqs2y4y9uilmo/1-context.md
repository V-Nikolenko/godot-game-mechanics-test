# Context — Phase 12 t8: the Dreadnought's weapons

Epic plan: `docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md` §2.8 (weapons, per-part gate, extreme weapons), §2.1 (phase consequences), §2.6 (shell), §2.7 (movement:
the heading the broadsides sweep with), §2.15 (gate time). Prerequisites delivered: t1 (gate room), t3 (`MISSILE_FAN` = 9), t4 (`TORPEDO_TUBE` = 10, energy
torpedo), t6 (shell), t7 (movement).

## Modules and files involved

| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/enemies/dreadnought/dreadnought.tscn` | The shell: eight parts under `Modules`, no `MountSlots` yet | t8 authors the `MountSlots` of the four WEAPON parts |
| `assault/scenes/enemies/dreadnought/dreadnought.gd` | Root; `_ready()` already calls `_hull.build_mounts(self, rng, owner_group, Callable(), 0)` and binds `telegraph_gate = brain.attack_gate_for.bind(id)` on every WEAPON part's mounts (t6 wrote the seam; no slots exist, so it builds nothing today) | t8 moves the per-mount wiring into one brain call so the gate, the ripple record and the own-ordnance record are wired together |
| `assault/scenes/enemies/dreadnought/dreadnought_brain.gd` | `tick()` = movement + bays; `attack_gate_for()` has rules 4–5 only (committed → true, else cap); `attacks_snapshot()` returns `[]`; `on_emp_started()` / `silence()` scan every mount | t8 adds the weapons tick, gate rules 1–3, the cooldown cuts, the snapshot |
| `assault/scenes/enemies/dreadnought/dreadnought_config.gd/.tres` | Flat config; `Attacks` group has the two caps | t8 adds the weapon fields |
| `tests/helpers/dreadnought_fixture.gd` | `spawn` / `hand_tick` / `kill_part` / `ladder`; `quiet` zeroes both caps | `opts.bare` (pre-approved lever) only if the gate-time delta needs it |
| `tests/integration/test_dreadnought.gd` | §25 row with `BUILT_KEYS` = visuals, movement | `attacks` joins |
| `assault/scenes/enemies/defense_turret/mounts/turret_mount.gd` | The cycle; `telegraph_gate` asked last on TRACK → TELEGRAPH; `phase_changed(phase)`, `round_fired(projectile)`; arc test from the mount's own pivot | The gate and the records hang off these |
| `.../mounts/burst_cannon_mount.gd` + `heavy_cannon_mount.tscn` | HEAVY_CANNON: charge 0.7, burst 2 × 0.35, 220 px/s Heavy Shell, cooldown 3.2, range 900, cone 6°, turn 0.9 | broadsides; `shots_refused` |
| `.../mounts/rocket_battery_mount.gd` + `missile_fan_mount.tscn` | MISSILE_FAN: 5 DUMB over 40°, salvo 1, charge 0.5, cooldown 6.0, range 900; `rockets_refused` | rack |
| `.../mounts/torpedo_tube_mount.gd/.tscn` | TORPEDO_TUBE: charge 1.0, cooldown 7.0, range 1100, launch 160; `torpedoes_refused`; persistent pool | tube |
| `global/components/modular_hull.gd` | `build_mounts()` (module order, then slot order), `mounts_of(id)` | tick order bow → mid → stern = slot order |
| `assault/scenes/enemies/defense_turret/turret_mount_slot.gd` | `variant`, `rest_bearing_deg`, `traverse_deg_override`, `pool_period_factor` | slot authoring |
| `assault/scenes/enemies/space_fortress/fortress_brain.gd` | `_tick_weapons()` (engaged, EMP, Assault in view, LOS on physics frames or `fires_past_cover()`), `_set_attacks()` (cut live cooldowns once) | the precedent copied |
| `tests/integration/test_fortress_weapons.gd` | brain-ticked weapon rows; `_watch` / `_expire` (rounds returned at `max_time`) / `_player_speed` | row patterns reused |
| `assault/scenes/projectiles/enemy_rockets/dumb_rocket.tscn`, `enemy_ordnance/energy_torpedo.tscn`, `enemy_bullet/rounds/heavy_shell.tscn` | layers: rocket HitBox 32 / mask 640, HurtBox 512 / 96; torpedo HurtBox 512 / 96, Proximity mask 128, `ContactBlast` layer 256; shell HitBox 256 / mask 1152 (base) | own-fire static row; parts' hurtboxes are 512 / mask 1120 |

## Existing code to reuse

| Path | What it gives us |
|---|---|
| `ModularHull.build_mounts()` / `TurretMountBuilder` | mounts + root-child pools; a part's death UNPOWERS its mounts (R12 is the framework's) |
| `TurretMount.phase_changed` / `round_fired` | the ripple record and the own-ordnance live sets, no mount change |
| `EnemyRocket.expired` / `EnemyOrdnance.expired` | a projectile's end (emitted once per life; the pool recycles on it) |
| `FortressBrain._tick_weapons` / `_set_attacks` | weapons tick and the once-guarded cooldown cut |
| `test_fortress_weapons.gd` `_expire`, `_player_speed` | returning hand-ticked rounds at `max_time`; `cruise_speed()` from an instantiated player |
| `DreadnoughtBrain.turn_request` (`STRAIGHT`) | holds the heading in brain-ticked rows (the mover is not stepped, so the hull never turns) |
| `tests/helpers/dreadnought_fixture.gd` | spawn, kill, ladder |

## Conventions that constrain this

- Single writer: the brain only requests motion; mounts write only their own rotation.
- Config flat; mount tuning in the mount scenes; slot overrides on `TurretMountSlot`; never write a loaded resource (the instanced mount's `cooldown_seconds` is written, never the scene).
- Clocks `x -= delta`, over at `<= 1e-6`; no `Timer`s.
- Assault: nothing the Dreadnought owns fires outside `EnemyWorld.view_rect()`.
- Signals declare what they emit; per-tick prints behind `OS.is_stdout_verbose()`.
- Intent tests, both harnesses for rows 1 and 11; real physics at 16× for row 12.
- Gate time: 2.8 s allotment, measured as the whole-suite delta (two-run mean); lever `opts.bare` for the t7 movement rows only.

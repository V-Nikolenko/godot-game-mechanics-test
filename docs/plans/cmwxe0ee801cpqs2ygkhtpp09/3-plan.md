# Ph12 t6 — The Dreadnought shell (task plan)

The approved design is the epic plan `docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md` §2.6 (with §2.1, §2.15, §2.16 and *For every task*). This file does not
redesign it: it fixes the build order, the points the epic plan leaves to the implementer, and the concrete test rows. Context: [`1-context.md`](1-context.md).

## Problem
Phase 12's boss, the Dreadnought, does not exist yet. This task builds its **body**: an armoured 208 × 448 hull, eight breakable parts the player may attack in any order, a
shield bubble from the generator over the core and both engines, two phase tracks (hull `hunting` → `critical`; engines `twin_engines` → `listing` → `crippled`) with their
visual consequences, core death = boss death through `BossDeathSequence`, EMP × 0.4, and every roster / invariant gate. It does not move, shoot, leave a wake, ram or launch
yet (t7–t11), and nothing places it (t14), so the player sees no change from this task alone.

## Design (only what the epic plan leaves open)

**Files.** `assault/scenes/enemies/dreadnought/`: `dreadnought.tscn`, `dreadnought.gd` (`Dreadnought extends BaseEnemy`), `dreadnought_brain.gd` (`DreadnoughtBrain extends
EnemyBrain`), `dreadnought_config.gd` / `.tres` (flat `DreadnoughtConfig extends ShipConfig`), `ENEMY.md`; `WaveBuilder.DREADNOUGHT` / `dreadnought()`. Test helper
`tests/helpers/dreadnought_fixture.gd`; suites `tests/integration/test_dreadnought.gd` and `tests/integration/test_dreadnought_incoming_damage_paths.gd`.

**Node names** follow the project, not the epic plan's shorthand: hull sprite `Sprite2D` (the `HitFlashAnimationPlayer` track path `Sprite2D:material:...`), mover
`EnemyMover` (found by type), coordinator `ModularHull` as a **sibling** of `Modules` (the fortress / Carrier layout; "`Modules` (`ModularHull`)" in §2.6.1 means "the parts
under `Modules`, coordinated by `ModularHull`"). Parts: `TorpedoTube`, `MissileRack`, `BroadsidePort`, `BroadsideStarboard`, `ShieldGenerator`, `Core`, `EnginePort`,
`EngineStarboard`, each with `Sprite`, `HurtBox` (+ `CollisionShape2D`, a `RectangleShape2D` of the §2.6.2 size), `HomingPoint` (`Marker2D` at the part origin), `Light`
(`StateLight`); `starts_vulnerable` true, `damaged_ratio` 0.5, `role` per §2.6.2. Engines carry `WakePoint` (`Marker2D` at local (±56, −264) in hull space = (0, −72) in the
part) now, since §2.6.2 places it; plumes (t13), mounts (t8), bays and Mouths (t11) are not added. Root: `CharacterBody2D` layer 0 / mask 0, `CollisionShape2D` / `HurtBox`
(512 / 1121) / `ContactHitBox` (256 / 128, `damage_type` 2) sharing one `RectangleShape2D_hull` 208 × 448; `ContactProfile` mode 4 (ARMOR) `shove_speed` 260 (the fortress);
`Health` 900; `EnemyMover` (`constraint_mode` 1 NONE as the fortress, `turn_lerp` 0, `acceleration` 0, `braking` 0, `max_turn_rate` 2.5; the hazard values come from the config,
which `BaseEnemy._ready()` writes onto the mover); `Brain`; `StateLight`; `ModularHull`; `PhaseDriver`; `EngineDriver`; `DeathSequence` (`BossDeathSequence`,
`blast_spread_radius` 150); overlays `ListSmoke` (visible `Node2D` with hidden `Port` at (+56, −250) and `Starboard` at (−56, −250) sprites), `EmergencyLights` (hidden
`Node2D`, two sprites), `CriticalOverlay` (hidden `Node2D` + `Overlay` sprite).

**Placeholder art** (t13 replaces): hull `carrier/hull.png` scaled (208/192, 448/288); tube and broadsides `carrier/gun.png` / `gun_wreck.png` scaled to their hurtboxes;
rack `space_fortress/battery_missiles(_wreck).png`; generator `space_fortress/generator_closed` / `generator_wreck`; core `carrier/core_plated` / `core_wreck`; engines
`carrier/engine` / `engine_wreck`; ListSmoke / EmergencyLights `space_fortress/thruster.png`; overlay `space_fortress/critical_overlay.png` scaled to the hull. All already pass the
transparency sweep.

**Config** (`dreadnought_config.tres`, flat; values §2.16 / the fortress where §2.16 is silent, marked *fortress*): `max_health` 900 (mirrors `core_health`), `collision_damage` 25,
`score_value` 1500 *fortress*, `counts_toward_wave_clear` / `counts_as_escape` true, `hazard_avoidance` 0.3, `hazard_margin` 60 *fortress*, `hazard_resistance` 0.85,
`wreck_chance` 0; Parts: `torpedo_tube_health` 200, `missile_rack_health` 220, `broadside_health` 260, `shield_generator_health` 160, `core_health` 900, `engine_health` 240;
Shield: `shield_capacity` 120, `shield_regen_delay` 3.0, `shield_regen_seconds` 4.0, `shield_reboot_seconds` 6.0, `shield_pad` 10.0; Phases: `critical_core_ratio` 0.35,
`core_blink_period` 0.25 *fortress*, `emergency_strobe_period` 0.2 (*judgement*: the strobe is visibly faster than the core blink); Death: `death_sequence_duration` 2.4,
`death_blast_count` 10 *fortress*; EMP: `emp_factor` 0.4; Attacks: `max_concurrent_attacks` 2, `critical_max_concurrent_attacks` 3; Escorts: `escort_cap_open_space` 6,
`escort_cap_assault` 4, `escort_boost_speed` 300, `escort_boost_seconds` 0.4 *fortress*; Ram: `ram_first_delay` 2.0. Later tasks append their own groups.

**Root `_ready()` order** (the fortress's): `super._ready()` → group `enemies` → owner group `dreadnought_<id>` → `_apply_config` (part `max_health` export **and** part
`Health.max_health` / `current_health` by id; root `Health` = `core_health`; `contact_hit_box.damage`; `death_duration`) → mode → world anchoring (fortress code) → death `Timer`
→ `ShieldSector.new(generator, [core, engine_port, engine_starboard], params)` → `BossReinforcements.new(self, hull, PhaseDriver, brain.rng, owner_group, cap by mode, boost
speed, boost seconds)` → `brain.config = cfg; brain.bind(self, hull, reinforcements)` → `hull.build_mounts(self, rng, owner_group, Callable(), 0)` and then, for every mount of
every WEAPON part, `mount.telegraph_gate = brain.attack_gate_for.bind(part_id)` (no slots until t8: a no-op now, written once so t8 only adds slots) → core `destroyed` →
`_on_core_destroyed` → each driver's `phase_entered` connected with its track bound (`_on_phase_entered.bind(TRACK_HULL)` / `TRACK_ENGINES`) → `PhaseDriver.bind(hull, health)`,
`EngineDriver.bind(hull, health)` (enter `hunting` / `twin_engines` synchronously) → `set_process(false)`.

**Phase handler** `_on_phase_entered(index, phase_id, track)` (bound arg last, Godot's `bind` order): return if dying; `brain.on_boss_phase(track, phase_id)`; then visuals:
- `listing`: `_dead_engine_side` = +1 if `engine_port` is a wreck and `engine_starboard` is not, −1 the other way, 0 otherwise; `_list_smoke_side = _dead_engine_side`;
  `ListSmoke/Port` or `/Starboard` visible.
- `crippled`: `_dead_engine_side = 0` (both dead: "0 none / both"); `_emergency_lights = &"strobe"`, `_process` on (toggles `EmergencyLights.visible` every
  `emergency_strobe_period`). `_list_smoke_side` stays (the first dead engine still smokes; the second's own wreck art is t13's).
- `critical`: `_core_light_mode = &"blink"` (the fortress blink: core `Light` COMMIT ↔ OFF every `core_blink_period`, not over a wreck), `_critical_overlay = true`,
  `CriticalOverlay.visible = true`, `_process` on.
`_process` runs the strobe and the blink independently and turns itself off when neither runs (or when dying).

**`phase_snapshot()`**: `movement` / `attacks` / `arena` = the brain's (`[]` stubs), `vulnerable` = `[]`, `reinforcements` = `[reinforcements.activated_bay_ids(), 0]`,
`visuals` = `[_list_smoke_side, _emergency_lights, _core_light_mode, _critical_overlay]` — the fields the handler set, never a live sprite or light.

**Death, EMP, duck-typed answers:** the fortress's code with the fortress names changed: latch once → `was_killed`, `died`, corpse harmless, `suspend_ai()`, every mount
`power_down()`, `brain.silence()`, `reinforcements.scuttle_all()`, `set_process(false)`, `death_started`, `Timer` (`death_duration`; ≤ 0 finishes at once) →
`_finish_death()` (explode, `EscortContainer.of(self)` freed, `queue_free()`). `answers_emp()` = dying or super; `apply_emp` no-op while dying, else × `emp_factor`.
`homing_point(from)` = the nearest **live** part's `homing_point()` (every part is vulnerable, so no vulnerability filter is needed; with none left, the hull centre);
`deflects_hit` / `is_armored` true; `is_laser_blocking` / `can_be_repaired` / `accepts_ward` false; `launch_velocity()` = `velocity`; `rocket_clear_radius()` = half the hull
diagonal + 8 (= `Vector2(208, 448).length() / 2 + 8` = 254.9656…). Accessors per *For every task*: `modular_hull()`, `part(id)`, `phase_driver()`, `engine_driver()`,
`shield_sector()`, `reinforcements()`, `owner_group()`, `is_assault()`, `is_dying()`, `engines_alive()` (live ENGINE parts), `dead_engine_side()`, `hull_size()` (the
rectangle, for later tasks' fairness rows).

**Brain stub** (`DreadnoughtBrain`): `enum Phase { IDLE, NOTICING, RETURNING, ENTER, HUNT, LINE_UP, WIND_UP, CHARGE, RECOVER, HOLD }`; vars `config`, `phase` (IDLE),
`start_engaged`, `patrol_anchor` (INF), `assault`; `bind(host, hull, reinforcements)`; `tick(delta)` = `reinforcements.tick(delta, is_engaged())` only (t7 adds movement);
`is_engaged()` = `phase >= HUNT`; `on_boss_phase(track, id)` records the track's phase (`boss_phase(track) -> StringName`, the row-4 probe) and sets the attack cap
(`critical_max_concurrent_attacks` once `critical` or `crippled` has been entered, else `max_concurrent_attacks`); `attack_gate_for(part_id)` = the part is already committed
(any of its mounts in TELEGRAPH / FIRE: a broadside side counts once) **or** `committed_parts() < cap`; `committed_parts()` counts WEAPON parts with a mount in TELEGRAPH /
FIRE (0 until t8); t8 adds the own-ordnance separation; `silence()` / `on_emp_started()` = every attached mount `scan(0.0)` and one `reinforcements.tick(0.0, false)`;
`jets_active()` false; `heading()` = `Vector2.DOWN.rotated(actor.rotation)` (nose local +y); `movement_snapshot()` / `attacks_snapshot()` / `arena_snapshot()` `[]`;
`accepts_tow()` false. Never writes velocity / rotation.

**Fixture** `tests/helpers/dreadnought_fixture.gd` (a `RefCounted` script of static funcs, loaded by `preload`):
- `spawn(h, opts := {})`: instantiate; on the private config, `opts.props` (Dictionary) then, unless `opts.quiet == false`, the five quiet writes (`max_concurrent_attacks` 0,
  `critical_max_concurrent_attacks` 0, `escort_cap_open_space` 0, `escort_cap_assault` 0, `ram_first_delay` 1e6 unless `opts.ram`); **each `set` target is asserted to exist**
  (checked against a fresh `DreadnoughtConfig.new()` before instantiating: an unknown key → `push_error`, return null; Revision 2 S1); brain `rng_seed` = `opts.seed` (default 1201), `start_engaged` = `opts.get("engaged", true)`,
  `patrol_anchor` = `opts.anchor` if given; position `opts.pos` (default (640, 360)); `h.root.add_child()`; then `set_physics_process(false)` unless `opts.physics` is true (t6's
  rows are hand-driven or meet authored geometry; t8+ rows that need the boss's own tick pass `physics: true`).
- `hand_tick(d, dt)`: `set_physics_process(false)` (idempotent), then `before := d.global_position; d._physics_process(dt); d.global_position = before + d.velocity * dt`.
- `damage_part(d, id, amount)`: through the real absorb path: if the part's bubble is up (`is_up()`, `points()` > 0), one `HitBox` of `points()` breaks it (absorbed whole);
  then one `HitBox` of `amount` delivered by `hurt_box.area_entered.emit(hb)` (the fortress `_hit`), the HitBox freed after.
- `kill_part(d, id)`: `damage_part(d, id, part HP)`.
- `ladder(d, steps: Array)`: each step is a `StringName` (kill that part) or `[id, ratio]` (damage that part down to `floori(ratio * max_health)`).
- `core_ratio_hp(d, ratio)`: `floori(ratio * core max)` — 315 at 0.35 (the HEALTH rule is `current <= ratio * max + 1e-6`, so 315 enters `critical` and 324 = 36 % does not).

**Roster gates (§2.6.6):** `dreadnought` entries in the hand `ROSTER`s of `test_enemy_contact_damage.gd` (with config), `test_contact_hitbox_geometry.gd`,
`test_enemy_hurtbox_geometry.gd`; `test_base_enemy.gd`: `_MIN_ROSTER_SIZE` 25 → 26, `_EXCLUDED_FROM_GENERIC_DAMAGE_FLOW` + `dreadnought`, `_AUTHORED_CONTACT_MODES`
`dreadnought: ARMOR`, every-phase tow refusers list + `dreadnought`, plus a `test_the_dreadnought_refuses_repair` mirror; `test_config_instance_isolation.gd`: a Dreadnought
children-see-the-private-copy row (two instances, `ConfigProbe` identity, `DeathSequence._blast_count` from the private copy); `test_boss_phase_rules.gd`: assert the sweep
contains `dreadnought.tscn` with exactly two drivers named `PhaseDriver` / `EngineDriver`, both `validate(hull)` empty; `test_explosion_effect_placement.gd`: one row mirroring
the fortress's (a destroyed Dreadnought part's blast lands in the boss's parent container, outside the hull, on a turned hull). Automatic sweeps (transparency, signal arity,
single writer, layer names, project load, UID integrity, suite integrity) need no edit and are run.

## Build sequence
1. Config script + `.tres`; `WaveBuilder` entry; brain stub; root script; scene (hand-written `.tscn`, no UIDs typed; `.gd.uid` files minted by Godot's `--import`).
2. Fixture; `test_dreadnought.gd` rows 1–7 and `test_dreadnought_incoming_damage_paths.gd` rows a–g (written before the scene is finished, run red once).
3. Roster / invariant gate entries.
4. Green both new files in both harnesses; run the roster gates; `scripts/check-test-leaks.sh`; `scripts/gate-time.sh` × 2; `bash /agent/verify.sh`.
5. `ENEMY.md`; `tests/README.md` → *Gate time* row; module-doc line in `docs/architecture/modules/assault.md` and `PROJECT.md` (`updating-project-docs`); DECISIONS line(s)
   under `### Phase 12, built in t6` for the node-name clarification and anything else later tasks depend on.

## Test plan

### `tests/integration/test_dreadnought.gd` (rows = §2.6.7; both harnesses unless noted; hand-driven except row 2)
1. **Scene** (both): body / hurtbox / contact share one `RectangleShape2D` 208 × 448, unscaled; root layer 0 / mask 0; eight parts in tree order with node name, id, role,
   local centre (0.01 px), rect size, `max_health` = config, `is_vulnerable()` true, `HomingPoint`, `StateLight`; every part rect's four corners inside the hull rectangle
   (|x| ≤ 104, |y| ≤ 224); `WakePoint`s outside it; contact damage 25, ARMOR / 260; **config wins:** `props` `broadside_health` 999, `core_health` 1234, `death_blast_count`
   7 → part `Health` / export 999, core and root bar 1234, `DeathSequence._blast_count` 7 (script default 3), the shipped `.tres` untouched; the `.tres` values listed
   field by field. **Boundary:** a scene whose `BroadsidePort` is moved to x +90 pokes out (90 + 20 > 104) and the inside check reports it.
2. **Armour** (real physics 16× — the file's 2 real rows are tick-paced, Ph12 t1 rule 1 — both): a bullet up the x +84 lane from below the hull crosses the hull edge (y +224)
   and is consumed by `broadside_port` (its HP −50), `armor_deflected(50)` ≥ 1, root HP unchanged; a bullet along y +150 from the port side crosses the whole hull clear of
   every part and flies on (range-ended), refused by the hull.
3. **Free order** (both): at spawn, a 30-point `HitBox` on each of the five unshielded parts lowers its HP by 30; on each protected part (core, both engines) it is absorbed
   (`hit_absorbed`, HP unchanged); after `kill_part(shield_generator)` the same hit lowers each protected part by 30 directly (no absorber left). Shield params from the config:
   `props` 77 / 1.5 / 0.75 / 9.0 / 4.0 → each bubble's capacity / regen delay / regen seconds / reboot / radius (= rect half-diagonal + pad) match; the generator, tube, rack and
   broadsides carry no bubble.
4. **Core death** (both): `death_duration` 0.2 after spawn; an `EscortContainer.ensure()`d swarm drone; `kill_part(core)` → `died` once, `death_started` once, `was_killed`,
   `is_dying()`, AI suspended, escort queued for deletion; a second `set_health(0)` re-emits nothing; one frame later contact layer 0 and hurtbox not monitoring; then
   `kill_part(engine_port)` → the engine driver steps to `listing` but `brain.boss_phase(&"engines")` stays `twin_engines`, the snapshot is unchanged and `ListSmoke/Port`
   stays hidden; freed (with the container) after `wait_seconds(0.25)`; a second boss with `death_duration` 0 is queued for deletion in the same call.
5. **Two drivers** (both): `PhaseDriver` ids `[hunting, critical]`, `EngineDriver` ids `[twin_engines, listing, crippled]`; scene values (`critical`: HEALTH, `core`, 0.35 ==
   `critical_core_ratio`; `listing` / `crippled`: PARTS_DESTROYED, ids `[engine_port, engine_starboard]`, count 1 / 2; `changes` masks as §2.1); both `validate(hull)` empty;
   at spawn `hunting` / `twin_engines`; `kill_part(engine_starboard)` → `listing`, `dead_engine_side()` −1, `engines_alive()` 1; `kill_part(engine_port)` → `crippled`,
   `dead_engine_side()` 0, `engines_alive()` 0; core to 324 (36 %) → still `hunting`, to 315 (35 %) → `critical`; the brain heard every entry with its track
   (`boss_phase()`); the attack cap is 2 at spawn, 3 after `crippled` (a fixture with `quiet: false`).
6. **§25** (both): `BUILT_KEYS` = `{VISUALS: visuals}` (t7 adds MOVEMENT, t8 ATTACKS, t9 ARENA; t10 its ram fields); six keys present; three pinned paths
   (P1 engine_port → engine_starboard → core 35 %; P2 engine_starboard → core 35 % → engine_port; P3 core 35 % → engine_port → engine_starboard), each step through the
   fixture's `ladder()`; for each phase entry, before / after snapshots differ in **every** declared built key and in ≥ min(2, declared built keys) keys (the fortress's
   `_assert_declared_changes`); on P1's critical step (crippled-then-critical) the same, with a note that t7 raises it to ≥ 2 (its thruster-rate movement field). Visual
   detail: P1 listing → `ListSmoke/Port` visible, `/Starboard` hidden, `visuals[0]` +1; P2 listing → −1, `/Starboard` visible. **Boundary:** a 30-point hit on `broadside_port`
   and one that breaks an engine's bubble (both engines alive) change no snapshot key. Blink and strobe: in `critical`, hand `_process` steps toggle the core light COMMIT /
   OFF on `core_blink_period`; in `crippled`, `EmergencyLights.visible` toggles on `emergency_strobe_period`; neither toggle changes the snapshot.
7. **EMP, homing, refusals** (both): `EmpPulse.emit(…, 5.0, …, TARGET_ENEMIES)` → `emp_seconds_left()` 2.0 (5 × 0.4), velocity 40 → 0, a part still takes a hit;
   `apply_emp(10)` → 4.0; dying (`death_duration` 0.2): a real `EMPBlastModule` leaves `process_mode` INHERIT, no window, freed on time. Homing: from a point near the tube →
   the tube's homing point; after the tube dies → the next nearest live part (the rack from the same point); every part dead but the core (destroyed through `destroy()` on
   the rest, core alive) → the core. Refusals: `accept_tow` false (the brain's `accepts_tow()` false in every `Phase`), `accepts_ward()` false, `can_be_repaired()` false,
   `rocket_clear_radius()` = 254.9656… (computed in the test), `is_laser_blocking()` false, `launch_velocity()` = `velocity`, groups `enemies` and `dreadnought_<id>`.
8. **Builder and brain shell** (no harness): `WaveBuilder.DREADNOUGHT` path, `dreadnought()` builds; the scene loads a `Dreadnought`, `world_anchored_x` true;
   `DreadnoughtBrain.Phase.keys()` in order; `is_engaged()` false in IDLE … ENTER and true HUNT … HOLD (set by field); `heading()` = `Vector2.DOWN` at rotation 0 and turns
   with the hull; `attack_gate_for(&"broadside_port")` true on the shipped config and false on a quiet one; the fixture rejects an unknown `props` key.

### `tests/integration/test_dreadnought_incoming_damage_paths.gd` (rows = §2.6.8; real physics 16× like its mirror, both harnesses, the boss's physics off)
Lanes are measured from `d.global_position` (the Assault anchor may shift x). Local frame: nose +y (down on screen), port +x.
- (a) **Homing rocket** launched at local (300, 260) with `locked_target` = the boss: `homing_point()` there is `torpedo_tube`'s (precondition, 306.7 against
  broadside_port 322.9); its straight path enters the hull at x 104 (y ≈ 218) and meets the tube at x 20 — 84 px of hull first; `armor_deflected(100)` ≥ 1, tube HP −100, root
  HP unchanged, rocket freed.
- (b) **Warhead** straight up the x +84 lane from local (84, 400): hull edge y 224, `broadside_port` bottom y 108 (116 px apart): `armor_deflected(50)` ≥ 1, broadside −50,
  warhead freed.
- (c) **Asteroid refused**: local (60, 160), r 28: inside the hull, ≥ 41 px clear of every part rect (tube 41.8, rack 41.2, broadside 52.2): `armor_deflected(40)` ≥ 1, every
  part's HP unchanged, root unchanged.
- (d) **Asteroid on a bare weapon part**: over `broadside_port` (84, 20): its HP −40 (bit 1024 of the part mask); root unchanged.
- (e) **Mining laser not blocked**: beam up x 0 from local (0, 300) for 60 frames: endpoint at the full `RAY_LENGTH` and `torpedo_tube` HP lowered (a part on the line
  burnt, not skipped).
- (f) **Mining laser burns a part inside the hull**: beam up x +84: `broadside_port` HP lowered, root unchanged.
- (b2) **Layer-1 Dreadnought** still lets the beam through (`is_laser_blocking()` false): full-length endpoint, tube burnt.
- (g) **Boundary**: a plain layer-1 `StaticBody2D` with a 208 × 448 `RectangleShape2D` at the spawn blocks the beam at its near edge (y +224, ±2 px).
No row targets core or an engine, so no generator is destroyed (weapon parts are unshielded; row 3 of the shell file covers the bubble path).

## Risks
- Gate time (allotment 4.5 s): the shell file has 2 real-physics windows of ≤ 120 frames at 16× and two 0.25 s death waits; the incoming file mirrors one measured at
  1.5–2.0 s. Measured with `scripts/gate-time.sh` × 2; escalation rule past 1.5× (6.75 s).
- A rocket whose straight path grazes a part rect corner: the lanes above are clear by ≥ 16 px of every other part (checked in the plan arithmetic; a precondition asserts the
  homing target).
- The engine driver and the hull driver both watch the core / parts in the same call; the `_dying` guard covers phase entries after the death latch.
- Hand-written `.tscn`: `test_project_load_integrity.gd` and the UID gate catch a malformed file.

## Out of scope
≥ 2 observed snapshot changes on the crippled-then-critical path (epic §2.6.7 row 6): t6 builds only `visuals`, so the row asserts ≥ min(2, built declared keys) = 1 there; t7 adds the thruster-rate `movement` field and raises it to 2. Movement, jets, listing physics (t7); weapons, mounts, the separation rule (t8); wake (t9); ram (t10); bays / escorts (t11); density (t12); art (t13); hub (t14); the phase doc
pass (t15).

## Revision 2 (answers review round 1, `4-review.md`)
- **R1:** the brain exposes `attack_cap() -> int`; the cap is computed from the two recorded track phases (`critical` entered **or** `crippled` entered → 3, else 2), never
  reset by a later phase on the other track. Row 5 asserts `attack_cap()` 2 at spawn, 3 after `crippled`, and on a second boss 3 after `critical` **then** `listing` (the
  fortress's reset-per-phase pattern would drop it back to 2 there: the row's boundary).
- **R2:** the epic's brain API lists `phase()`; GDScript cannot declare both `var phase` and `func phase()`, and `test_base_enemy.gd`'s every-phase tow sweep writes
  `brain.phase = …`, so the brain keeps the **field** `phase` (the fortress's form) and has no `phase()` method. Logged in `DECISIONS.md` under `### Phase 12, built in t6`.
- **R3:** `rocket_clear_radius()` = `Vector2(208, 448).length() / 2 + 8` = 254.9656…; row 7 asserts it against that expression computed in the test (tolerance 0.001), not a
  typed 254.98.
- **R4:** *Out of scope* gains: "≥ 2 observed snapshot changes on the crippled-then-critical path (epic §2.6.7 row 6): t6 builds only `visuals`, so the row asserts
  ≥ min(2, built declared keys) = 1 there; t7 adds the thruster-rate `movement` field and raises it to 2."
- **S1:** the fixture checks every `props` / quiet key against a fresh `DreadnoughtConfig.new()` **before** instantiating; an unknown key → `push_error` and `return null`
  (nothing instantiated, nothing leaks). Row 8 asserts `null` and uses `assert_push_error`.
- **S2:** the rocket rows wait 60 physics frames (homing contact ≈ frame 34, warhead ≈ 27), and assert the rocket is freed.
- **S3:** `damage_part` breaks a bubble only while it is up (`EnemyShield.is_up()` and points > 0): one `HitBox` of `points()`; a rebooting bubble (attached but absorbing
  nothing) gets no pointless hit.

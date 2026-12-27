# Carrier and Heavy Gunship on the shared boss machinery (Phase 18)

## Summary for the owner

- **The Carrier becomes a fight in four steps.** It starts slow, with shields over its engines and hangars. After two lost parts the shields collapse and it fires a long beam from its side. After three the core opens, missiles and a rear gun wake up and the hangars empty. With the core nearly dead the engines overload and it rams you, in Open Space.
- **Its drones belong to it.** They come out of a named hangar through the same system the two bosses use. A wrecked hangar stays silent for good; losing a gun makes the hangar on that side answer once.
- **The Heavy Gunship fires a wall of shots along its whole side** once it runs hot, two walls when nearly dead, and it visibly glows. When you are well ahead of or behind that side, the wall turns to face you. It can no longer kill itself with its own rockets.
- **Level 1 shows it too:** the Carrier there gets the side beam, and missiles once its core is open. Ships in levels still fly the paths you drew, so they never ram.
- **Left out:** new encounters around defence sites, squad beams, re-pairing lone twin-laser drones, an EMP pulse, sound, a boss health bar.
- **Main risks:** two finished bosses share the launch and ram code being changed, so both are checked for identical behaviour. Every new number is a first guess that nobody has played.

Choices for you (what I took if you say nothing):

1. Do the Carrier's drones die with it? **Yes**, and unpaid, like the bosses' escorts. Today they outlive it.
2. Does a wrecked hangar get one last launch? **No.**
3. When does the core open? **After three lost parts**, as you chose before.
4. Is the side beam a long thin line or a curtain as wide as the hull? **A line.**
5. Do missiles stay off until the core is open? **Yes**, as your document says. Standing far away is safer early on.
6. May you still trick the Gunship into hitting itself with its rockets? **No**, its rockets pass through it.

## For every task

**Scope.** Phase 18 of 20. Two ships only: `assault/scenes/enemies/carrier/` and `assault/scenes/enemies/heavy_gunship/`, on the machinery
in `global/boss/`. Phase 10 art, hurtbox shapes and part positions do not change. Hazards, line of sight and wrecks are Phase 19;
difficulty tiers beyond the tags named here are Phase 20.

**Names shared by the tasks**

- Carrier parts (`EnemyModule.module_id`): `engine_port`, `engine_starboard`, `gun_port`, `gun_starboard`, `hangar_port`,
  `hangar_starboard`, `core`. Port is the hull's local +x, the nose local +y, the stern local -y.
- Carrier ladder (`PhaseDriver`, a `BossPhaseDriver` child of the root): `screen` -> `underway` (2 outer parts lost) -> `core_exposed`
  (3) -> `overload` (core at or below 40 % HP). Outer = roles WEAPON, ENGINE, HANGAR.
- Heavy Gunship ladder (`PhaseDriver`): `controlled` -> `overheat` (hull at or below 60 %) -> `emergency` (at or below 30 %).
- `phase_snapshot() -> Dictionary` on each root, keys `movement`, `attacks`, `vulnerable`, `arena`, `reinforcements`, `visuals`. It is built
  only from what the phase set, never from which parts are alive, and never from a cycle inside a phase (doors, VENT).
- The brain keeps its own movement `Phase` enum (append-only) beside the ladder. Never mix the two.

**Rules that hold everywhere**

- **The §25 rule:** every phase after the first changes at least two of the six aspects. `BossPhase.changes` declares them,
  `test_boss_phase_rules.gd` validates every scene that has a driver, and each ship has a snapshot row that proves the declaration.
- **Thresholds come from the config** through `BossPhaseDriver.own_phase(id)` before `bind()`. Never write a loaded resource or a scene sub-resource.
- **The driver fires inside the damage callback.** In a `phase_entered` handler only set flags, queue launches or write plain numbers;
  opening or closing an area is `call_deferred`, or waits for the brain's next tick.
- **Three contexts, one behaviour:** Open Space, the Assault constrained brain, and an Assault **route** (brain suspended; the root and
  `*_route_actions.gd` are all that runs). The driver hears damage in all three. **On a route a phase changes what a cue does,
  what is vulnerable and what is drawn; it never adds an action the author did not cue and never moves the ship.** Route actions draw no
  random numbers.
- Brains request motion and never write `velocity` / `rotation` (`test_enemy_mover_single_writer.gd`). No `Timer`, `create_timer` or
  `_process` for a weapon: the owner's tick is its clock. Clock rule: over at `x <= 1e-6`.
- **EMP** stops the brain's tick: everything the brain ticks is cancelled in `on_emp_started()`, and a fade is finished on the spot
  (`cancel()`, then `tick(fade_seconds)`), as `CarrierBrain._kill_ring()` does. The same for a suspension and for death.
- **A dead gun battery leaves its side safe** (`test_carrier.gd`). Any weapon that covers one side belongs to that side's gun part.
- White light = the aim is frozen; yellow = charging or doors opening; red = armed; orange = venting or a critical core; cyan = shielded.
- **A gun mount added in this phase never draws from the ship's shared generator** (`TurretMount.setup()` draws twice from what it is given, which would shift every later
  draw). It gets its own `RandomNumberGenerator`, seeded `brain.rng_seed ^ <salt constant>`, or randomised when `rng_seed` is 0 (`Dreadnought._chunk_rng` is the model).
- Configs stay flat. HP, damage, speeds, radii and live caps are never difficulty-tuned. A tagged period stays above the busy time + 1/60 s of
  the weapon it restarts, and its inequality is registered in `tests/helpers/difficulty_inequalities.gd`. Normal is identity.
- `carrier.gd` and `carrier_hangars.gd` name neither `RouteFollower` nor `WaveManager` (a script cycle leaks at exit).
- The Space Fortress and the Dreadnought must not change. Their test files stay **unedited** unless a task says otherwise.

**Tests and time.** Tests first. Behaviour rows run in both harnesses (`tests/helpers/enemy_ai_harness.gd`, `MODES`), hand-ticked, with no
exit probes. GUT closed Phase 17 at 206.6 s; the epic's ceiling is **219 s**. Measure with `scripts/gate-time.sh` before and after, and
report both. Run `scripts/check-test-leaks.sh` after touching scripts that name each other or anything that awaits.

**Docs.** A task that changes a cue, distance, movement, weapon or state updates that ship's `ENEMY.md` (checklist rows included) and its row in
`docs/enemy-roster.md` → *Roster at a glance*; `test_enemy_docs.gd` rejects a test name that does not exist. Structural changes also run the
`updating-project-docs` skill. A departure from this plan gets a line in
`docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` under the Phase 18 section.

**All numbers are first guesses, not play-tested**, unless a rule is quoted beside them.

## 1. Problem

The Carrier has one change in its whole fight (the core opens), launches drones through private code that treats them as ordinary level
enemies, and has nothing that uses its length. The Heavy Gunship's middle phase shows nothing when it starts. In the shipped level both ships
fly routes with their brains off, so neither has any phase at all there.

After this phase each lost part changes what the player does next, each phase is visible when it starts, and the level ships show it too.

**Scope checked against the code.** The scope stands, with two adjustments from the research:

- **Wider:** a level Carrier launches on route cues, so the cue path moves to the shared launcher too.
- **Hand-overs taken:** the Gunship hitting itself; a route cue for the Carrier's missile bank; a stern weapon.
- **Hand-overs declined:** see section 6.

## 2. Design

### 2.1 Shared launcher: what `BossReinforcements` and `ReinforcementBay` gain

Files: `global/boss/reinforcement_bay.gd`, `global/boss/boss_reinforcements.gd`, `global/boss/escort_container.gd`. Everything is opt-in; with the
defaults both shipped bosses behave bit for bit as today (same launches, same number and order of random draws).

New `ReinforcementBay` exports:

| Export | Default | Meaning |
|---|---|---|
| `live_cap: int` | -1 | Most live escorts of this bay; -1 = only the launcher's total cap |
| `wait_for_room: bool` | false | PERIODIC only. The clock never queues. The bay opens when `clock >= due`, its doors are closed, its queue is empty, its Assault limit is not reached and there is room. Every opening that is not a cue sets `due = clock + period`. A bay at its cap keeps its doors shut until an escort is gone |
| `finish_cycle: bool` | false | `tick(delta, false)` lets a door cycle under way run to its end, launch included, instead of closing and re-queuing. The clock stands still and nothing new opens |
| `outward_from_part: bool` | false | `launch_direction()` runs from the **part's** centre to the mouth, not from the host's centre |
| `loss_count: int` | 0 | Above 0, each destroyed part among `watch_ids` also queues one launch of this many, whatever the trigger. This avoids a second `Bay` on one part, which the launcher cannot read |

New `BossReinforcements` methods:

- `set_tempo(period_scale: float, cap_bonus: int)`: scales the period of `wait_for_room` bays, read when a bay opens; raises the total cap and
  every `live_cap`. Default 1.0 / 0.
- `pull_forward() -> StringName`: the earliest-due live, closed `wait_for_room` bay with room gets `due = min(due, clock)`. Returns its id or `&""`.
- `cue_launch(bay_id, count, spacing, make_child: Callable) -> bool`: opens the doors now; `door_seconds` later releases `count` children `spacing` s
  apart, each `make_child.call(mouth) -> Node2D` (null = skip that one, the count still advances); holds open `open_hold_seconds` after the last.
  Refused for an unknown, dead or busy bay or `count <= 0`. **Busy means the doors are not CLOSED, and nothing else**: a queued launch does not count (it stays queued behind the
  cue). It ignores the caps, `due`, the Assault limit, the payload and the rng. The tick it is called on does not advance the doors.
- `seal_cue_bays()`: closes cue cycles at once, nothing more comes out. `is_cue_cycle(bay_id) -> bool`.
- `hold_open(bay_id)`: opens a live bay for `open_hold_seconds` with no launch (test hook).
- `children_of(bay_id) -> Array[Node2D]` (live ones that bay launched), `door_progress(bay_id) -> float` (0..1 through OPENING, 1 while OPEN, 0
  closed), `clock(bay_id) -> float`, `due(bay_id) -> float`.

**A queued launch that finds no room is skipped, as today** (`_open()`: `skipped()` counts it, the doors stay shut), on a `wait_for_room` bay too: only that bay's clock waits for room; a
`surge()` or a loss launch does not. While `tick()` is inactive (a level route) a queued launch never opens.

A cue child gets everything a normal escort gets except seed, squad, boost and `start_engaged`, which are the caller's: container, collision
exceptions both ways, owner group, `EventBus.boss_escort_spawned`, the `launched` signal.

`EscortContainer.linger(host, seconds)`: replaces "freed on the host's `tree_exiting`" by "freed `seconds` later", with a `Timer` **node** inside the
container. Without it a host that frees itself on the tick it dies takes its escorts' explosions with it. Not calling it keeps today's rule.

`boss_reinforcements.gd` names `RouteFollower`. If the leak check fails once `carrier_hangars.gd` uses the launcher, build the follower in
`_spawn()` through a runtime `load(path).new()` so the static link is gone.

### 2.2 The Carrier's hangars on the shared launcher

`CarrierHangars` stays as a **front with no launch logic of its own**: it writes the config onto the bays, builds the launcher, translates door states
and draws the doors. All timing, room, seeding and spawning is `BossReinforcements`. Rejected: deleting the class (docking, door art and cues lose
their home and eight test files change at once); changing only the container and signal (two launchers with the same rules).

**Scene.** Each hangar part gets a `Bay` (`ReinforcementBay`) with the existing `Mouth` moved under it as `Bay/Mouth`, same global position.
`bay_id` = the part's `module_id`, PERIODIC, `opens_part`, `wait_for_room`, `finish_cycle`, `outward_from_part` true, `assault_launch_limit` 1,
`watch_ids` the gun on the same side, `loss_count` 2. `tests/integration/test_idle_escort.gd` reads `Mouth`: update the path.

**Constructor** `CarrierHangars.new(host, hull, driver, config, rng, owner_group)`. The driver is null until the ladder task adds it. It writes to the
bays **before** building the launcher (`due` is read once): `door_open_seconds`, `door_hold_seconds`, `launch_period`, `first_launch_delay` (starboard
+ `starboard_launch_delay`), `hangar_live_cap`, the counts and the payload scenes loaded from the config's paths. Total cap `carrier_live_cap` 6, boost
`launch_boost_speed` / `launch_boost_seconds`.

**API kept:** `Door { CLOSED, OPENING, LAUNCH, OPEN }`, `door_changed`, `launched`, `tick`, `set_support` (→ `set_tempo(0.6, 1)`), `pull_forward`,
`cue_launch`, `seal_cue_bays`, `is_cue_cycle`, `force_open` (→ `hold_open`), `door`, `launches`, `children_of`, `live_count`, `clock`, the dock
queries. `launcher() -> BossReinforcements` is new.

**`emergency_deploy()` changes:** each live hangar whose doors are closed or in their hold gets one `surge(launch_count)`, so the drones come out
after the 0.8 s door warning instead of on the same tick. A hangar already OPENING is left to finish. **A hangar that already has a launch queued
(`pending(bay_id) > 0`) is skipped**: when the third lost part is a gun, the loss launch of the hangar beside it is that hangar's emergency launch, so
it launches once. The order is safe: the loss is queued inside the part's `destroyed`, the deployment comes on the brain's next tick. In Assault
only a hangar that has not launched yet. A no-op while the brain is suspended.

**On a route** a lost gun still queues its launch, which never opens there. That queue must not block the level's own `launch` cue for the same hangar: `cue_launch()` refuses only
while the doors are not closed.

**What changes in play**

- Drones live in `<carrier>Escorts` and are announced only on `EventBus.boss_escort_spawned`, never `enemy_spawned_orphan`, with no `launched_by`
  meta. They pay kill score and combo only: no wave tally, no escape penalty.
- **They die with the Carrier, unpaid.** `Carrier._on_health_changed(0)`, once: `_dying = true`, `launcher().scuttle_all()`, `EscortContainer.linger(self,
  1.0)`, then `super`. `is_dying() -> bool` is new and must be true before the scuttle, because `ScoreTracker` asks it.
- A Carrier that is freed without dying (leaves the level, cleaned up far out of sight) takes its drones with it.

**Adoption.** `EncounterDirector._on_escort(escort, boss)` passes `boss` to `_adopt()` as the launcher; `_adopt()` sets `idle_host` (and turns
`idle_tier` off) from that argument, or from the meta for the Laser Tender's drones. Only a launcher that answers `dock_point()` counts, so the
fortress and the Dreadnought are unchanged.

**Tests rewritten on purpose** (they assert the old rule): `test_carrier_hangars.gd` (children are siblings and outlive the carrier; panic empties at
once), `test_idle_escort.gd` (children circle a dead carrier's last position), `test_sector_hub_patrol.gd` (a hub carrier launches into the
enemy container), `test_encounter_children.gd` where it reads kids on the tick of `emergency_deploy()`, the orphan spies of
`test_route_actions_carrier.gd`. `carrier_hangars.gd` leaves the `SEEDED` list of `test_assault_determinism.gd`, since it spawns nothing any more.
`test_emergent_strike_group.gd` A11 must stay green unedited: same door ticks, same draws (one `randi_range` per child).

### 2.3 Level check: drones gone before the Carrier leaves

Since the drones now go with their ship, a level Carrier that leaves too soon would make drones vanish in view. New lint rule **L15
`launch_outlives_ship`**, ERROR, in `assault/layout/layout_lint.gd`: for every cue whose action says its children die with the ship, for each
copy: `cue time + RouteActions.cue_tail(action, params, launch_routes) <= the ship's route total time`.

- `RouteActions.children_die_with_ship(action: StringName) -> bool`, false by default; true for the Carrier's `launch`. The Laser Tender keeps
  false: its drones outlive it.
- `cue_tail()` for `launch` already counts the doors, the spacing and the launch route's full time.
- Level 1 passes as drawn: its second launch ends about 15.1 s into a 20.1 s route.

### 2.4 Art for the new states

Follow the `pixel-art-generation` skill (strict top-down, `scripts/pixellab.sh` for saving, look at every image). No existing texture changes.
New files, natural size, scale 1:

| File (under `assault/assets/sprites/enemies/`) | Size | Shows |
|---|---|---|
| `carrier/critical_overlay.png` | 192 × 288 | glowing orange cracks over the hull and round both engine sockets, for `overload` |
| `carrier/beam_emitter.png` | 24 × 40 | a long lens housing on the hull's flank beside a gun; drawn for port, the starboard copy uses `flip_h` |
| `heavy_gunship/heat_overlay.png` | 112 × 144 | dull orange heat along the flanks and round both vents, for `overheat` |
| `heavy_gunship/critical_overlay.png` | 112 × 144 | brighter cracks and burnt plating, for `emergency` |

Overlays are transparent outside the marks, line up with the hull texture they lie on, and stay under the 90 % opaque limit. They are never
rimmed. Make them by editing the shipped `hull.png` and keeping only the added pixels, so they fit. `space_fortress/critical_overlay.png` is
the model. The task adds the PNGs, their imports and a size / opacity row in `test_ph10_sprites.gd`; the scenes use them in later tasks.

### 2.5 The Carrier's phase ladder

**The ladder** (`PhaseDriver` in `carrier.tscn`, bound at the end of `Carrier._ready()`), with the config fields that own the thresholds:

| Phase | Enters at | Changes |
|---|---|---|
| `screen` | start | - |
| `underway` | `underway_count` 2 of roles WEAPON / ENGINE / HANGAR | MOVEMENT, VULNERABLE, ATTACKS |
| `core_exposed` | `core_exposure_count` 3, same roles | VULNERABLE, ATTACKS, ARENA, REINFORCEMENTS, VISUALS |

(`overload` is added by the task that builds its ram; a phase that declares changes it does not make must not ship.)

**`Carrier._on_phase_entered(index, id)`**, ignored once dying, replaces the counting in `_on_module_destroyed()`. `is_core_exposed()` and the
`core_exposed` signal stay. It tells the brain through `CarrierBrain.on_boss_phase(id)`, which is safe while suspended (it sets settings only).

- **`screen`**
  - Movement: Open Space, while the player is within `screen_range_max` 950 px, `max_speed` × `screen_speed_factor` 0.5. Beyond the band it closes at
    full speed, so an arriving Carrier is not late.
  - The two engines and two hangars each carry a shield bubble (below). The guns and the hull do not.
  - The missile bank is held: `can_fire` false. Batteries, bow cannon, pulse ring and scheduled launches run as today.
- **`underway`**: full screening speed; the bubbles collapse for good; battery `cooldown_seconds` × `underway_battery_factor` 0.85.
- **`core_exposed`**: what PANIC does today. The core opens (deferred), its plating opens, the brain enters `Phase.PANIC` on its next tick, batteries go
  to × `panic_battery_factor` 0.7 of the **original** cooldown (not on top of 0.85), pulse cooldown × 0.5, `emergency_deploy()`. New: the missile bank
  is armed.
- In the Assault crossing the speed never changes (90 px/s, a tested rule), so `underway` there is VULNERABLE and ATTACKS.

**The shield.** `ShieldSector` gains a mode without a generator: `ShieldSector.new(null, parts, params, true)` (new last argument `standalone`,
default false = today) and `collapse()`, which does what a generator's death does: every bubble detached, then freed, for good. Config:
`shield_capacity` 90, `shield_regen_delay` 3.0, `shield_regen_seconds` 2.0, `shield_reboot_seconds` 5.0, `shield_pad` 8.0. It locks nothing: a bubble breaks and
the part can be killed first. `Carrier.part_shield() -> ShieldSector` returns it (tests). A closed hangar is armoured, so its bubble only matters while the doors are open. The player's beam and nova bypass
bubbles, the shipped rule.

`Carrier._build_hangars()` passes the driver to `CarrierHangars.new(host, hull, driver, config, rng, owner_group)`, where it was null, and binds it after every consumer is
built. `emergency_deploy()` queues one launch per live hangar behind the 0.8 s door warning, skips a hangar that already has one queued (a lost gun queues one for the hangar
beside it), and does nothing while the brain is suspended.

**On a route:** the bubbles, the core, the plating, the battery factor and the "armed" flags all apply. No emergency launch and no movement change.
Each phase still changes at least two aspects.

**Snapshot contents:** `movement` = [speed factor, brain mode for the phase]; `attacks` = [battery factor, bank armed]; `vulnerable` = [shield up,
core open]; `arena` = [pulse factor]; `reinforcements` = [emergency deployed]; `visuals` = [plating path, core light mode]. Later tasks append
entries. On a route `movement` and `reinforcements` are constant.

### 2.6 The Carrier's side beam and its attack gate

**The weapon.** `assault/scenes/enemies/carrier/carrier_side_beam.tscn`, inherited from `assault/scenes/projectiles/enemy_beams/beam.tscn`, every gated
value authored: `kind` BEAM, `telegraph_seconds` 1.2, `active_seconds` 2.5, `fade_seconds` 0.15, `ignite_grace` 0.1, `length` 900, `hit_half_width` 12,
`draw_half_width` 16, `tip_grace_px` 24, `telegraph_width` 4, `damage` 14, `rehit_interval` 0.55, `blocked_by_cover` and `registers_hazard` true.
`fortress_spoke_beam.tscn` is the model.

**Where.** `Modules/GunPort/BeamSlot` (`Node2D` at local (24, 0)) with the beam under it, and `Modules/GunStarboard/BeamSlot` at (-24, 0) with `rotation` PI. A
beam points along its own +X; the owner turns the parent, never the beam. `beam_emitter.png` is drawn at the slot. The root calls
`setup(self, owner_group)`, so the hull and its drones are never hit; other enemies are, which is the shipped rule for every enemy beam.

**The clock** (`CarrierBrain`, from `underway`, in the fighting phases): `side_beam_first_delay` 1.0, then every `side_beam_period` 9.0 from each start,
waiting at 0 while it may not fire (`FortressBrain._countdown()` is the model). It starts the beam of the live gun whose side is nearer the
player when all hold:

- Open Space: the player within `side_beam_arc_deg` 20° of that side's normal and `side_beam_range` 1000 px of the hull centre.
- Assault crossing: the hull centre in view, and the gun will be no lower than `assault_side_beam_floor` 240 px above the view's bottom edge when the
  beam goes out (`gun y + 90 × (telegraph + active)`), so the falling bar never pins the player. **This window is short:** the hull centre must be between view
  y 0 and 107 when the beam starts, about 1.2 s at 90 px/s, so at most one beam per crossing. `side_beam_first_delay` runs from entering `underway`, also
  above the view; it eats most of the window if the second part dies inside it. Accepted: no shipped Carrier uses the crossing (level 1's flies a route).
- **Never both sides at once**, in any mode.

**While lit** the mover's turn rate is capped at `side_beam_turn_cap` 0.25 rad/s. Fairness: 0.25 × 964 px (tip to hull centre) + 70 px/s of hull motion =
311 px/s, below the 360 px/s of the slower player. At the normal 0.35 it would be 407.

**It ends** with its gun (at once, in `destroyed`), on an EMP, on a suspension and with the ship. A cancelled beam's fade is finished on the spot.

**The attack gate.** Nothing stops the Carrier's weapons overlapping today. `CarrierBrain.attack_gate_for(part_id)` becomes every mount's
`telegraph_gate`, bound per part like `DreadnoughtBrain.wire_mounts()`. Ids: `gun_port`, `gun_starboard`, `bow`, `dorsal`, `stern`.

1. A battery may not charge while its own side's beam warns or is lit, nor **while that beam would start on this tick if the battery were idle** (else the battery would starve it).
   The brain steps the beam clock before the mounts. A beam held back by anything else (out of its arc, below the crossing's floor line, the other side's beam, a ram that is due)
   never holds its battery back: a blocked beam must not silence a gun.
2. The beam waits while its own battery charges or fires.
3. A part already committed may go on; otherwise fewer than `max_concurrent_attacks` 2 committed (a lit or warning beam counts as one; the
   pulse ring does not count: it is arena control).

**Route cue** `side_beam(side = &"port")` in `carrier_route_actions.gd`: starts that side's beam in **any** phase (the author placed it), ticks it, duration 3.85 s
from the scene. Refused for a wreck, an unknown side, out of view, a beam already running, or that side's `battery` cue running; `battery` is
refused while its side's beam runs. The route clears the mounts' gates on `setup()`: the cue is the gate, the Gunship's rule. `cancel()` ends it.

**Difficulty tags** (the bosses' own set): `side_beam_period` cooldown, floor 4.0, inequality `carrier_side_beam_fits_period` (>= 3.7 + 1/60);
`max_concurrent_attacks` values [1, 2, 3, 3]. Snapshot: `attacks` gains [beam armed]; on a route that entry is constant.

### 2.7 Weapons that wake with the open core

- **Stern gun.** `HullMounts/Stern`, a `TurretMountSlot` at (0, -132) after `Bow` and `Dorsal` (so pool names keep their numbers), variant `RAPID_PULSE`, rest
  bearing 270°, traverse 60°. It answers a player parked behind the ship. Held until `core_exposed` (`can_fire` false; the head may scan).
  The 60° keeps a player beside a dead battery safe. `Carrier._build_weapons()` hands this one slot its own generator (`TurretMountBuilder.build()` takes one),
  seeded `rng_seed ^ STERN_SEED_SALT`; Bow and Dorsal keep the brain's. With the shared one every hangar drone's seed moves and
  `test_idle_escort.gd` fails ("no dock leg went near the wrecked port hangar").
- **Route cues** in `carrier_route_actions.gd`: `missiles(bursts = 1)`, the dorsal bank with `kind_override` PURSUIT (no draw), and `stern_gun(bursts = 1)`.
  The brain's minimum range stays on a route: the bank's `can_fire` is false while the player is within `missile_min_range` 450 px of the hull centre, so a cue then launches nothing.
  **Both are refused until the core is open** (`CarrierBrain.weapon_armed(id)`, set by the phase even while the brain is suspended): the author
  places the cue, the player's damage decides whether it happens. Their `describe()` rows carry the window from the mount exports, and for
  `missiles` the rockets' `max_time` as the ordnance tail (`HeavyGunshipRouteActions.rocket_tail()` is the model).
- **Density.** With the Carrier's guns, beam, stern and drones together, count rounds in the Assault harness per phase the way
  `test_dreadnought_density.gd` does, against the same frozen bounds: mean at most 13.3 rounds/s, 2 s peak at most 30. If it fails, lengthen the stern gun's
  cooldown first, then the bank's; never raise the bounds.
- Snapshot: `attacks` gains [stern armed].

### 2.8 One ram for both capital ships

A refactor with **no behaviour change**. The Dreadnought's ram lives inside its 1149-line brain. It moves to `global/boss/ram_cycle.gd`
(`class_name RamCycle extends RefCounted`), and `ram_lane.gd` moves from `dreadnought/` to `global/boss/` with its `.uid` file. Rejected: a second copy in the
Carrier's brain, which leaves two versions to keep fair.

```
enum Step { IDLE, LINE_UP, WIND_UP, CHARGE, RECOVER }          # append-only
signal step_changed(step: int)
class Params: line_up_cap, aim_tolerance_deg, lead_min, lead_max, wind_up_seconds, track_fraction,
              speed, overshoot, max_time, damage, rest_damage, recover_seconds, min_length = 0.0
func _init(params, mover, lane, contact_box, hull_size)
func begin(pos, heading)                                       # -> LINE_UP
func tick(delta, pos, heading, target, turn: Callable, length_limit: Callable, clamp_dir: Callable) -> Vector2   # the new heading
func cancel() -> bool                                          # ends boost, lane, contact damage
func step() / is_active() / line_frozen() / aborts() / charges() / charge_dir() / charge_point() / charge_length() / aim_point()
```

- The cycle owns the aim, the step clocks, the freeze, the lane, the whole-tick boost length and the contact damage. The brain keeps its movement
  `Phase`, its speed while turning, its lights, the start conditions and the cooldowns.
- `turn(heading, to, delta)` is the ship's own turning; `length_limit(pos, dir)` its boundary (the Dreadnought's `projectile_world_rect()` limit);
  `clamp_dir(dir)` the Assault dive cone, or the identity.
- `min_length` above 0 aborts at the freeze when the charge would be shorter. The Dreadnought leaves it at 0.
- `DreadnoughtBrain` keeps every public query (`ram_aborts()`, `ram_charges()`, `charge_dir()`, `edge_limit()`, `ram_lane()` …) as a thin
  forward. The signatures above may be adjusted by the task's own plan; the behaviour may not.

**Proof:** `test_dreadnought_ram.gd` and every other Dreadnought file stay green **unedited**, and a one-off run logs position, rotation, phase and contact
damage per tick for one seed per harness over 60 s of `critical`, before and after, with zero differences. Put the result in the final message; do not commit the script.

### 2.9 One exhaust trail for both capital ships

A refactor with **no behaviour change**: `DreadnoughtBrain._tick_wake()`, `_lay_wake()` and `_live_wakes()` move to `global/boss/wake_trail.gd` (`class_name WakeTrail extends
RefCounted`):

```
func _init(tree_host: Node2D, points: Dictionary, spacing: float, max_live: int, owner_group: StringName)   # id -> Callable returning the
                                                               # live exhaust Node2D, or null once that engine is a wreck
func set_factors(radius_factor, life_factor)
func tick()            # lays one engine_wake.tscn puff every `spacing` px each point has travelled, through spawn_into()
func reset()           # drops the tracking: the next tick starts a fresh spacing
func spawned() / skipped() / live()
```

`test_dreadnought_wake.gd` and `test_engine_wake.gd` stay green unedited. Behaviour to keep: a puff with no `HazardContainer` or over `max_live` is skipped and
counted; a dead engine stops at once; puffs never hurt or steer their own ship (`set_owner_group()`).

### 2.10 The Carrier's overload and final ram

**The rung.** `overload`: HEALTH_AT_OR_BELOW on `core`, ratio from `overload_ratio` 0.4 (240 of 600 HP). Changes MOVEMENT, ARENA, VISUALS.

**Ram (Open Space only).** Needs a live engine. Uses `RamCycle` with a `RamLane` child; the movement enum gains `RAM_LINE_UP`, `RAM_WIND_UP`, `RAM_CHARGE`, `RAM_RECOVER`
(appended). Between rams the brain is in PANIC as before, on the far side of its anchor from the player, so the charge comes through the middle of the zone.

| Config field | Value | Reason |
|---|---|---|
| `ram_first_delay` / `ram_cooldown` / `ram_retry_delay` | 0.5 / 8.0 / 2.0 s | the phase can be over in about 5 s of focused fire, so the first ram comes at once |
| `overload_turn_factor` | 3.0 | 0.35 → 1.05 rad/s in line-up and wind-up: 90° in 1.5 s; one engine lost, 3 s |
| `ram_line_up_cap` / `ram_aim_tolerance_deg` | 5.0 s / 8 | |
| `ram_wind_up_seconds` / `ram_track_fraction` | 1.2 s / 0.4 | the line is frozen for 0.72 s; stepping out of a 176 px lane needs 0.25 + 108 / 360 = 0.55 s |
| `ram_speed` / `ram_max_time` / `ram_overshoot` / `ram_min_length` | 560 / 2.0 / 200 / 240 | |
| `ram_damage` | 35 | on the contact box during the charge only, 15 otherwise |
| `ram_recover_seconds` | 2.0 | nearly still: the moment to finish the core |

- **The charge ends on the leash circle** (`patrol_anchor`, `leash_radius` 900): `length_limit` is the distance along the line to the circle, 0 when it points
  outward from outside. Shorter than 240 px: no ram, retry later. This keeps the promise that the hub's planets and pickups are clear of it. The
  same rule holds for a summoned Carrier.
- Weapons: no mount may start charging in wind-up and charge, the bank not in line-up either; no beam starts from line-up on.
- **No line-up starts while a side beam warns or is lit.** The ram's clock waits at 0 until the beam is in its fade or off, at most 3.7 s. Otherwise line-up's 1.05 rad/s would sweep the
  beam's tip at about 1010 px/s against the 360 px/s limit, or the beam's 0.25 rad/s cap would hold the line-up until its 5 s limit. An overload that begins
  under a lit beam lets that beam finish. While a ram is due no new beam starts, so a ram waits for one beam at most.
- **A ram is due only when it can happen:** in Open Space, with a live engine, and with its clock at 0. With both engines dead, in the Assault crossing and on a route a ram is never due,
  so the side beams (and the batteries behind them) keep firing in `overload`.
- White hull light from the frozen line to the charge's end. An EMP, a suspension, death or losing the last engine cancels the cycle; losing
  one engine only slows the turn. With no engine it stays put and shoots: batteries, side beams, bow, stern and missiles.

**Exhaust.** A `WakePoint` marker on each engine's stern edge and a `WakeTrail`: `exhaust_spacing` 48, `exhaust_max_live` 24, radius factor 0.8. Laid in every context, so a
level Carrier leaves it when it flies out.

**Visuals.** `CriticalOverlay` (`critical_overlay.png`) visible; the core light blinks orange (VENTING) instead of flashing red.

**In Assault** there is no ram, on a route or in the crossing: the crossing's constant speed and a level's timing are both checked promises. The phase
is ARENA + VISUALS there, so declare MOVEMENT too but let the Assault and route rows ask only for two real changes.

**Tags:** `ram_cooldown` cooldown, `ram_wind_up_seconds` telegraph with floor 1.0 (the Dreadnought's). Register the lane inequality.

### 2.11 The Heavy Gunship no longer hits itself

**Two handlers see a rocket meet a hull, and both must know the exemption.** The rocket's own `_on_hit_box_area_entered()` only decides whether it detonates. The
damage is dealt by the target: `HurtBox._on_area_entered()` (`global/components/hurtbox_component.gd`) emits `received_damage` for any `HitBox` that enters it.
Changing the rocket alone makes it fly through **and still hurt**: the Gunship's hull went 700 → 684, and one Carrier rocket took 16 from both guns.

- **`HitBox`** (`global/components/hitbox_component.gd`) gains `var exempt_host: Node = null` (not exported) and
  `spares(node: Node) -> bool`: true when `exempt_host` is valid and `node` is it or lies under it. Null, the default, spares nobody, so nothing else in the game changes.
- **`HurtBox._on_area_entered()`** returns right after the cast when `hb.spares(get_parent())`: before the type filter, the absorber and any signal. So no damage, no hit
  flash, no armour ping, and the cannon's local shield loses nothing.
- **`EnemyRocket.launch()`** sets `_hit_box.exempt_host` to the launcher when it answers the new duck-typed `rockets_pass_through() -> bool` with true, else to null.
  **`reset()`** clears it: rockets are pooled, and the next launcher may not opt in. `_on_hit_box_area_entered()` returns when `_hit_box.spares(area.get_parent())`, before
  the armour query. It holds for the rocket's whole life; a launcher that is gone spares nobody.
- `HeavyGunship.rockets_pass_through()` and `Carrier.rockets_pass_through()` return true (the Carrier's hull deflects its rockets already, its
  parts do not). A launcher without the method keeps today's behaviour. Neither ship launches Cluster rockets, whose children have no launcher.
- The rocket still hits every other enemy, and its blast still hurts the player.
- `HeavyGunship.rocket_difficulty_cap()` **stays**: raising rocket guidance on Hard is a balance change for Phase 20.

Tried in a scratch copy of the project on real physics: a Gunship rocket flown through its hull and two of its parts, and a Carrier rocket through both guns, cost nothing and did
not detonate; the same rocket launched by nobody cost 16. `test_hitbox_hurtbox.gd`, `test_enemy_rockets.gd`, `test_heavy_gunship.gd`, `test_missile_corvette.gd` and `test_carrier.gd` stayed green.

**The two 60 s chase rows of `test_heavy_gunship.gd` cannot see damage today**: they are hand-ticked, so no `area_entered` ever fires, and only their overlap count can fail. Overlapping is now
allowed, so that assertion goes, and in its place the row **delivers the contact itself**: on the first tick of each overlap of an armed rocket with the hull or a live part it calls that
`HurtBox._on_area_entered(rocket hit box)` and the rocket's `_on_hit_box_area_entered(that hurt box)`. Then "hull and parts took nothing" and "no detonation" can fail.

### 2.12 The Heavy Gunship's phases on the driver

A `PhaseDriver` in `heavy_gunship.tscn`, thresholds from `overheat_ratio` 0.6 and `emergency_ratio` 0.3 through `own_phase()`, bound in the root's `_ready()`.

- **One-point change:** the driver's rule is "at or below", today's is "below". 420 of 700 HP now counts as OVERHEAT and 210 as EMERGENCY. Update the edge
  rows in `test_heavy_gunship.gd`. Rejected: shifting the ratio by an epsilon to keep an edge nobody can see.
- `HeavyGunshipBrain._update_hull_phase()` calls `driver.evaluate()` and reads `driver.current_index()` on its tick instead of the health bar
  (the explicit `evaluate()` because many tests write `health.current_health` directly, which emits nothing). `HullPhase`, `hull_phase_changed` (once per
  tick, a jump emits once) and the heat / VENT cycle do not change. VENT is a cycle inside `overheat`, not a phase.
- The root's `_on_phase_entered()` does what must also work on a route: the overlays, and which broadside weapon is armed.

| Phase | Changes |
|---|---|
| `overheat` | ATTACKS (each burst builds heat, the fourth vents; the wall broadside joins in the next task), VISUALS (`HeatOverlay`) |
| `emergency` | MOVEMENT (boosts every 5 s, holds 800 px), ATTACKS (rear missiles, no heat), VISUALS (`CriticalOverlay`) |

`HeatOverlay` / `CriticalOverlay` are `Sprite2D`s over the hull with `heat_overlay.png` / `critical_overlay.png`; the first stays on in `emergency`. An open vent keeps
its own bright orange light, so "hot" and "vulnerable now" look different.

**Snapshot:** `movement` [held range, boosts]; `attacks` [heat counts, rear pod armed]; `vulnerable`, `arena`, `reinforcements` constant;
`visuals` [heat shown, critical shown]. The broadside-wall task (2.13) appends `weapon` and `walls per burst` to `attacks`; do not report them before the wall exists.
On a route `movement` and both `attacks` entries above are constant, so **until the wall lands a route phase changes VISUALS only**. "At least two aspects on a route" is the
wall task's row, not this one's.

### 2.13 The Heavy Gunship's broadside wall

From `overheat` a side battery stops firing its aimed four-round burst and fires **a wall**: five parallel rounds leaving at once along the 144 px flank.

- **New mount variant** `TurretMount.Variant.BROADSIDE_WALL` (appended), `mounts/broadside_wall_mount.gd` (`class_name BroadsideWallMount extends BurstCannonMount`), scene
  `broadside_wall_mount.tscn`, registered in `TurretMountScenes`. It overrides `_shoot()` only: `wall_count` 5 rounds, `wall_spacing` 28 px apart on the line across
  the aim, all flying the same way. `pool_specs()` multiplies by `wall_count`. Numbers: `charge_seconds` 0.6, `burst_count` 2, `burst_gap` 0.35, `round_speed` 300 (the
  Pulse round), `cooldown_seconds` 2.6, `fire_range` 700, `turn_rate` 2.0, `fire_cone_deg` 8. No `Head` sprite: the battery part's own art is the visible gun, and a second head would be drawn over the first.
  `test_ph8_sprites.gd` demands one head per variant, so give it a named `HEADLESS` list (variant → reason) that the count and the head rows read; it holds this variant only.
- **Slots:** `MountSlots/Slot1` on both battery parts, rest 0° / 180°, **traverse 160°, the same as `Slot0`**. They belong to the part, so a dead battery stops both weapons. The rounds
  stand across the **aim**: side-on the wall lies along the flank; at a steep angle it faces the player instead.
  Why not a narrow arc: the brain turns the hull side-on, a route does not. All four level 1 Gunships hang nose-down at view y 200 with the player below, and `battery` is their only weapon. With 60° a hull at or
  below 60 % fired at 1 of 20 player spots at view y 560 and at none at 650. With 160° (built and run on the four compiled spawns, 5 player positions across, view y 330 to 650) it fires from the
  same spots as the full-health hull, with the same number of bursts. A cue that turns the hull is not an option: a phase never moves a level ship.
- **Its own random generator.** `ModularHull.build_mounts()` hands one generator to every slot, so `TurretMountSlot` gains `var rng: RandomNumberGenerator = null` (not
  exported) and `TurretMountBuilder.build()` uses `slot.rng` when it is set, else its argument (null everywhere else: bit-identical). `HeavyGunship._ready()` sets it on both `Slot1`s before
  `build_mounts()`, seeded `rng_seed ^ <a salt per side>`. With the shared generator the 60 s chase changed; with its own it does not.
- **Which fires:** `controlled` = `Slot0`; from `overheat` on = `Slot1` only. The scene authors `burst_count` 2 so the pool is big enough; the root sets it to 1 after
  building and back to 2 in `emergency`: one wall, then two.
- **The switch follows the VENT rule:** the slot that is not armed gets `can_fire` only while its phase is FIRE. So a `Slot0` burst already firing when `overheat` starts finishes its rounds, a charge
  still warning is cancelled, and none starts.
- Every place that walks a battery's mounts must ask which slot is armed: `HeavyGunshipBrain._tick_weapons()` and `attack_window()` (the armed mounts only), and
  `heavy_gunship_route_actions.gd`. Both slots count heat.
- **On a route** a `battery` cue fires the slot that is armed when it starts, with its window from that mount, and **keeps that slot to its end** even if the phase changes under it; the
  next cue uses the wall. No new cue. The cue remembers its mount in `_active`; read it into a local before the loop over the part's mounts, because a cue can finish (and be erased) inside a
  mount's `tick()`. The described duration becomes the wall's, the longer one: 2 × (0.6 + 0.35 + 0.1) + 2.6 = 4.70 s instead of 3.92 s. Level 1 stays lint-clean with it.
- Snapshot: `attacks` gains [weapon, walls per burst], so on a route each phase now changes ATTACKS and VISUALS.
- **Fair:** the wall is 112 px + rounds wide with 28 px gaps, so you go round it, not through. Leaving it takes about 0.25 + (56 + 6 + 20.1) / 360 = 0.48 s; it warns
  for 0.6 s and flies 1.4 s at the closest held range (420 px). Two walls 0.35 s apart are left by the same step.
  The width is measured across the aim, so these numbers hold at every angle of the arc.
- Damage per round stays the Pulse round's. The player's invulnerability window makes one wall one hit.
- New pools: a rule or a stated exemption in `tests/helpers/difficulty_pool_rules.gd`.

### 2.14 Wrecked gun banks spark

IDEAS §23: "damaged weapon banks spark and stop rotating". Stopping is built. `global/components/wreck_sparks.gd` (`class_name WreckSparks extends CPUParticles2D`, configured in
code like `HitEffect`): short bursts of 6 orange-white sparks every 0.6-1.4 s from its own generator, no collision, off by default, `start()` / `stop()`.

Added by `Carrier` and `HeavyGunship` under every WEAPON part; started in that part's `destroyed`. Presentation only: no gameplay random stream is touched, and it
runs in all three contexts. Nothing else gets it in this phase.

### 2.15 Level 1's Carrier uses its new weapons

`assault/scenes/levels/edelia/1/level_1_layout.tscn`, spawn `PlanetApproach/W20_65_0s/Carrier`: enters at 90 px/s, holds 13 s with its centre at view (750, 120), leaves at 130 px/s.
Cues today, seconds into the hold: battery port 0.5, launch port 1.5, battery starboard 4.7, launch starboard 6.5, bow 9.0, ring 10.5.

- Add `side_beam` cues, one per side if a clean window exists, **and move the starboard `battery` cue if that is what it takes**; no other existing cue moves. The beams lie at view y 160, from x 838 to the right edge and from x 662 to the left edge: they close the
  space **beside** the hull. The player flies at y 330 or lower, so they are a warning not to climb past it.
- Clean start times measured at all four difficulties (seconds into the hold; a cue runs 3.85 s and must end by 13): **port from 7.0; starboard 1.73-2.16 or from 8.5**. Two beams never
  overlap, so both after 8.5 does not fit, and an early starboard beam runs to about 5.8, into the starboard battery cue at 4.7 (refused while its side's beam runs). Start from: starboard beam
  1.9, starboard battery moved to 5.9 (it takes 3.92 s), port beam 8.7. If that fails lint, keep the port beam only.
- **No other level ship may be cut by a beam.** Example to avoid: the 68.0 s wave's swarm drones cross y 160 at x 200 and 420 about 2.6 s into the hold. Recompute the
  windows from the compiled routes at all four difficulties with the final beam scene; if one side has none, leave that side out and say so.
- Add one `missiles` cue late in the hold. It does nothing until the player has opened the core. The bank turns all the way round and the hull centre is at view y 120, so a player at view y 570 or lower
  is always beyond its 450 px minimum range; one who has climbed close to the hull is spared.
- **No `stern_gun` cue:** the hull hangs nose-down, so its stern points off the top of the view, where no player flies.
- The four Gunship spawns need no edit: their `battery` cues follow the phase. In `emergency` the starboard cue (4.3 s into the 8.6 s hold) loses its last wall of four, because the
  ship is already leaving; accepted.
- Lint stays at zero errors at all four difficulties, the budget file unchanged; the Carrier is still gone before the 98.0 s laser columns.

## 3. Build sequence

| Step | Task | Depends on |
|---|---|---|
| 1 | t1 shared launcher options | - |
| 2 | t2 hangars onto it, scoring, adoption, cues | t1 |
| 3 | t3 lint L15 | t2 |
| 4 | t4 art | - |
| 5 | t5 Carrier ladder and shield | t2 |
| 6 | t6 side beam and attack gate | t4, t5 |
| 7 | t7 missiles, stern gun, density | t6 |
| 8 | t8 ram extraction | - |
| 9 | t9 exhaust extraction | t8 (same file) |
| 10 | t10 overload and ram | t4, t7, t9 |
| 11 | t11 Gunship self-hits | - |
| 12 | t12 Gunship ladder | t4, t11 |
| 13 | t13 broadside wall | t12 |
| 14 | t14 wreck sparks | t5, t12 |
| 15 | t15 level 1 | t3, t7, t13 |
| 16 | t16 both-modes phase check, docs, dossier | all |

## 4. Test plan

### 4.1 Launcher rows

`tests/integration/test_boss_reinforcements.gd`, on `tests/helpers/fixture_boss_host.tscn`; every existing row stays unedited and green.

- `wait_for_room`: at the cap the doors stay shut and `skipped()` does not move; one escort freed, the doors open on the next tick. Control: the default bay skips and keeps
  its cadence.
- Next `due` = opening + period, also after a surge and a loss launch; `set_tempo` changes only later openings.
- `live_cap` per bay under a larger total cap, and the total cap under two bays.
- `finish_cycle`: inactive mid-OPENING still launches and closes; control closes and re-queues.
- `loss_count`: one launch per watched loss; none after the bay's own part died; 0 = none.
- **A destroyed part launches nothing more**: while closed, mid-OPENING, queued, mid-cue.
- A `surge()` and a loss launch on a full `wait_for_room` bay are skipped: `skipped()` + 1, the doors stay shut, and `due` does not move.
- `cue_launch` with a launch still queued (and the launcher inactive) is accepted; with the doors OPENING or OPEN it is refused.
- `cue_launch`: release ticks for spacing 0, 0.5 and 3.0 (longer than the hold), a null child, a refused second cue, `seal_cue_bays()` mid-OPENING, no rng draw.
- `outward_from_part`: direction for a part off the hull's axis, both settings.
- `linger`: the container outlives the host by the given time, then goes; without it, freed with the host.
- One-off, reported and not committed: the escorts of both shipped bosses (tick, position, seed) are identical before and after for one seed each.

### 4.2 Hangar rows

`test_carrier_hangars.gd` and the other files 2.2 lists:

- A destroyed hangar never launches again, in both harnesses, through `launcher()`: closed, mid-opening, queued, and as the last live hangar.
- Drones are children of the escort container, in the owner group, announced once on `boss_escort_spawned` and never on `enemy_spawned_orphan`.
- A lost gun makes that side's hangar launch once; with that hangar wrecked, nothing.
- PANIC: each live hangar's drones come out `door_open_seconds` after entry, once. **With a gun as the third lost part, in Open Space:** the hangar beside it makes one launch (the loss launch), the other
  one its emergency launch; neither opens a second time before its next period.
- Score (Assault, a real `ScoreTracker`): a drone shot down pays `score_value` × combo; the Carrier's death with three drones alive adds the Carrier's score and nothing for
  them; a drone that leaves costs nothing.
- Adoption (Open Space, real director): the drone joins the encounter, `idle_host` is the Carrier, `idle_tier` false, and it docks. Control: a fortress escort gets no `idle_host`.
- Route: same drones, doors and seeds for the same script as before (the seed row unedited).
- **Route, port gun lost before the port `launch` cue:** the cue is accepted and its drones come out; nothing comes out on its own.
- `scripts/check-test-leaks.sh` clean.

### 4.3 Lint L15 rows

`test_layout_lint.gd`: a synthetic Carrier that leaves 0.5 s too early fails with rule `launch_outlives_ship`; leaving in time passes; the Laser Tender's launch is not checked; the shipped
layouts stay at zero errors at all four difficulties.

### 4.4 Carrier ladder rows

New `tests/integration/test_carrier_phases.gd`, plus `test_carrier.gd` where a rule moved:

- Snapshot per rung in Open Space (every declared aspect changes), in the Assault crossing and on a route (at least two change). Synthetic: a snapshot with one change is rejected.
- Any two outer parts, in any mix, enter `underway`; the third opens the core exactly as before; two parts killed in one tick enter both rungs in order.
- Bubbles on engines and hangars only; a bullet on a shielded engine costs the bubble, not the engine; they are gone in the call that enters `underway` and never return; an
  engine can still be killed first.
- Speed: 35 px/s inside the band in `screen`, 70 beyond it and from `underway`; the crossing's 90 px/s unchanged in every phase.
- The bank is silent until `core_exposed`; the battery cooldown is 2.2 → 1.87 → 1.54 s.
- `test_shield_sector.gd`: standalone bubbles, `collapse()`, a repeated `collapse()`, and the generator mode unedited.
- **Existing rows that change on purpose:** the missile-bank row of `test_carrier.gd` (the bank is held until the core opens); in `test_carrier_hangars.gd`,
  `test_a_hangar_takes_a_bullet_only_while_its_doors_are_open` (the bubble takes the shots: `part_shield().collapse()` first, plus one shot that the bubble takes) and
  `test_a_destroyed_hangar_never_launches_again_in_open_space` (it uses the bank's rockets as proof that the ship is fighting: use the bow cannon or a battery).

### 4.5 Side beam rows

New `tests/integration/test_carrier_side_beam.gd`, both harnesses:

- It warns 1.2 s without hurting, then hurts a player on the line and not one 1 px outside the band; the hull, its parts and its drones are spared; another enemy is hit.
- Killing its gun ends it while due, warning, lit and fading; an EMP, a suspension and death leave no lit or drawn beam.
- Only from `underway`; only one side at a time; never with its own battery committed; the battery does not starve it over 60 s.
- Turn rate at most 0.25 rad/s while lit. Fairness: `turn cap × (88 + 900 - 24) + 70 <= 360`; a synthetic cap of 0.35 fails.
- Assault crossing: wreck two outer parts **at spawn, above the view**, so the first delay is over before the 1.2 s window opens (hull centre at view y 0-107); one beam starts, and the gun is above
  the floor line on the last lit tick. Wrecked with the hull centre below y 107: no beam at all.
- Gate: never more than `max_concurrent_attacks` committed over 60 s in each phase.
- **A blocked beam does not silence its battery:** with the beam's clock at 0 and the start refused (crossing, hull centre below y 107), the battery still charges and fires.
- Route: the cue fires in `screen`, each refusal, same result twice; the inequality at all four difficulties.

### 4.6 Core weapon rows

- Both weapons silent before `core_exposed` and firing after it, both harnesses; the stern gun fires only inside ±30° of the stern; `test_a_dead_port_battery_leaves_the_port_side_safe` green
  unedited, in `core_exposed` too.
- Route: both cues refused before the core opens, accepted after; the bank's rockets are PURSUIT without a draw. Parked at view (750, 120) with the core open: the `missiles` cue launches its two rockets at a
  player at view y 600 and none at one at view y 330, x 750 (210 px away).
- `test_idle_escort.gd` and `test_emergent_strike_group.gd` green unedited: the stern mount drew nothing from the brain's generator.
- New `tests/integration/test_carrier_density.gd`: mean and 2 s peak per phase within 13.3 and 30.

### 4.7 Ram and exhaust extraction rows

- Dreadnought files unedited and green; the differential logs show zero differences.
- `tests/unit/test_ram_cycle.gd` on a bare fixture: step order, freeze at the fraction, whole-tick charge length never past the limit, `min_length` abort, cancel in every step
  restores contact damage and hides the lane.
- `tests/unit/test_wake_trail.gd`: one puff per spacing, none for a dead point, the live cap, `reset()`.

### 4.8 Overload rows

`test_carrier_phases.gd` and a new `tests/integration/test_carrier_ram.gd`:

- Core at 241 HP is not `overload`, 240 is; a repair does not leave it; a killing blow from above 40 % does not start a ram.
- Open Space: the lane shows before the hull moves, the line does not move after the freeze, contact is 35 only during the charge and 15 after it, after a cancel and after an EMP.
- The hull centre never leaves the leash circle, from the centre, the edge and outside; a charge under 240 px is refused.
- One engine: the ram still comes; the last engine lost in each step cancels it; none: no ram for 60 s.
- Lane inequality for both players at all four difficulties, with a failing synthetic.
- Assault crossing and route: no ram, speed unchanged, exhaust and overlay present.
- No own rocket or beam starts in wind-up or charge.
- A side beam lit when the ram falls due: no line-up until it has stopped burning, the turn stays at or below 0.25 rad/s meanwhile, and the line-up starts after it.
- **Both engines dead in `overload`, Open Space:** over 30 s with the player at a side's beam angle a side beam still starts, and that side's battery still fires. The same in the crossing with the engines alive: the
  battery is not held back.
- **Existing row that changes:** the brain's `Phase.keys()` list in `test_carrier.gd` gains the four `RAM_*` names at its end.

### 4.9 Self-hit rows

- `tests/unit/test_hitbox_hurtbox.gd`: a hit box whose `exempt_host` is the hurt box's parent, or an ancestor of it, reports nothing and asks no absorber; a sibling host, a null host and a freed host
  report as before.
- **`test_enemy_rockets.gd`, real physics** (the file's 8× clock), an armed rocket flown through:
  - a Heavy Gunship that launched it, once through the hull alone and once through a battery: hull, part and cannon-shield values unchanged, no `received_damage`, no detonation, the rocket flies out the other side;
  - a Carrier that launched it, through a gun part: the same;
  - the same ships, hit by a rocket whose launcher has **no** `rockets_pass_through()`: they lose `impact_damage` and it detonates (the control that proves the row can fail);
  - another enemy, also after the launcher is freed: damaged once;
  - **a pooled rocket used again**: launched by the Gunship, recycled, then launched at that same Gunship by a launcher that does not opt in: it hurts it.
- The two 60 s chases in `test_heavy_gunship.gd`, with the contacts delivered by the row as section 2.11 describes. The overlap count is printed, not asserted.
- One-off, reported and not committed: 24 seeds of the emergency chase at Normal and at Hard. **A self-hit is any HP lost by the hull or a part, or a rocket detonating on them** (the scripted player never
  fires); zero wanted. Also report the number of overlaps: it must be above zero over the 48 runs, or the run proved nothing (Phase 16 measured 10 and 3 seeds with overlaps).

### 4.10 Gunship ladder rows

New `tests/integration/test_heavy_gunship_phases.gd`, plus the edge rows in `test_heavy_gunship.gd`:

- Edges 421 / 420 and 211 / 210; one hit across both edges emits `hull_phase_changed` once; a repair changes nothing.
- Snapshot per rung in both harnesses, brain running: every declared aspect changes.
- **On a route: the overlays change on the hit that enters the phase, and the vents never open.** (Two changed aspects on a route is asked in 4.11, once the wall exists.)
- Off a route the vents still open only in VENT.

### 4.11 Broadside wall rows

- `test_turret_mount_variants.gd`: five rounds in one tick, parallel, 28 px apart, centred on the aim; two walls 0.35 s apart; the pool never refuses over 60 s.
- Both harnesses: `controlled` fires only `Slot0`, `overheat` one wall, `emergency` two; a dead battery fires neither; heat still counts one per burst.
- Fairness from the scene exports: leaving time <= charge + flight at 420 px; synthetic spacing 80 fails.
- Route: a `battery` cue at full health fires the burst, at or below 60 % the wall; exactly its burst count; identical twice. A hull shot into `overheat` in the middle of a cue: that cue ends with
  `Slot0`, the next one fires the wall.
- **Route, where players fly:** a hull parked nose-down at view (560, 200), as in level 1, with the player at view y 560 and at 650, x 160, 360, 760 and 960, the `battery` cue on the player's side. Wherever the
  full-health hull fires its two bursts, a hull at 60 % fires two walls (10 rounds) and one at 30 % four (20 rounds). All 8 spots fire today, so the row cannot pass empty (8 / 10 / 20 rounds measured at each).
- **Snapshot on a route: `overheat` and `emergency` each change at least two aspects** (ATTACKS and VISUALS). Add the rows to `test_heavy_gunship_phases.gd`.
- A `Slot0` burst firing when `overheat` starts fires all four rounds; one still charging fires none.
- The brain's generator: its state after `_ready()` is the same with and without `Slot1`.
- **Existing rows that change on purpose** (found by building a prototype):
  - `test_heavy_gunship.gd`: `test_the_hull_is_six_parts_four_mounts_and_a_700_hp_phase_bar` (two mounts per battery, six in all);
    `test_the_port_battery_fires_at_a_player_off_its_beam_and_the_rear_missiles_stay_closed` (its counter keeps only a part's last mount);
    `test_a_gun_parts_light_is_yellow_exactly_while_its_mount_charges` and the `_snapshot()` / `test_venting_starts_no_burst_and_fires_again_after` indices (one phase per part's **armed or firing** mount).
  - `test_route_actions_heavy.gd`: the battery duration pin (3.92 → 4.70) and `test_no_heat_and_no_vent_on_a_route` (an OVERHEAT hull now fires walls: 4 × 5 rounds, read from `Slot1`;
    four walls take 10.2 s, so the row must run to about 10.8 s after the cue: at today's 10.1 s only three have left).
  - Everything else in both files stays green unedited, `test_emergency_closes_an_open_vent_for_good` and the two chases included.
  - `test_ph8_sprites.gd`: `test_no_two_heads_share_a_texture` reads the `HEADLESS` list. Add the variant to `GUNS` in `test_difficulty_weapons.gd`.

### 4.12 Spark rows

`tests/unit/test_wreck_sparks.gd` (off, on, off) and one row per ship: a wrecked gun part sparks, an intact one and a wrecked engine do not.

### 4.13 Level 1 rows

`test_level1_patterns.gd`: the beam cues fire during the hold, none refused, and both batteries still fire their full cue; at all four difficulties no compiled route of another ship meets a lit beam (with its hull half-width); every drone is gone
before the Carrier; the Carrier has left before 98.0 s. **The four Heavy Gunship spawns, compiled, with the player at view y 600** and x 100, 370, 640, 910 and 1180: from every spot where the full-health
hull fires a burst, a hull at 60 % fires at least one wall, and each spawn has at least two such spots. `test_layout_lint.gd` and `test_difficulty_layouts.gd` unedited and green.

### 4.14 Closing rows

- `tests/helpers/mode_specs.gd`: a shared spec `phases` run by `test_mode_compatibility.gd` on both ships with the same parameters in both harnesses: every ladder step reached by damage changes at least
  two snapshot keys. This is IDEAS §40's "same behaviour specification".
- Full gate, leak check, `scripts/gate-time.sh` at or under 219 s.

## 5. Risks

1. **Changing the shared launcher breaks the fortress or the Dreadnought.** Opt-in fields, their files unedited, one differential run.
2. **Drones vanish in view or pay score.** L15, `linger`, `is_dying()` set before the scuttle, one row each.
3. **The strike-group replay shifts** (`test_emergent_strike_group.gd`, seed 9). The door ticks and draws stay equal and the Carrier closes at full speed from afar; if another row still moves, find
   out why before touching it.
4. **Too much fire at once.** The attack gate comes with the beam, the density row with the last weapon.
5. **The last phase is short** (about 5 s of focused fire). The first ram starts after 0.5 s; `overload_ratio` is the number to raise.
6. **The self-hit fix touches a component every entity uses** (`HurtBox`). One early return behind a field that is null by default; the unit tests pin the null case.
7. **Gate time** is shared with Phases 19 and 20. Ceiling 219 s.
8. **Nothing is play-tested.** Beam, shield, ram and wall numbers go on the owner's play-check list in the dossier.

## 6. Out of scope

| Item | Where it goes |
|---|---|
| Hazards, hull line of sight, capital-ship wrecks, damaged looks for plain hulls, enemy beams and rings hurting enemy parts | Phase 19 |
| Difficulty beyond the tags named here, rocket guidance of the Gunship on Hard, missing burst-cannon warnings, the guard against dying twice | Phase 20 |
| Overlapping arcs of the Fortress and Dreadnought ("one more gun") | Not planned: about other ships, and their fight was accepted |
| Defence-site encounters, squad beams, re-pairing lone Twin-Laser Drones | Declined again: three separate features that need their own idea |
| The anti-approach pulse as an EMP; EMP dropping boss shields | Declined: not in the author's text; the owner may ask |
| A ram, extra launches or movement changes on a level route | Declined: a level's timing is drawn and checked |
| Audio, boss bar, part HUD, per-part score | The owner's own ideas (Phase 17) |

## 7. Requirements coverage

| Requirement (`ENEMIES_OPEN_SPACE_REWORK_IDEAS.md`) | Tasks |
|---|---|
| §10 reinforcements are part of the machine; launched from specific hangars | t1, t2 |
| §10 "destroyed/active hangars" | t2: active hangars launch; a destroyed one never does (§40 asks for that); a lost gun makes the hangar beside it answer |
| §10 out of the normal enemy container and scoring | t2, t3 |
| §24 "a long carrier fires a long side beam" | t6, t15 |
| §24 large enemies weaponise their shape (Gunship broadside) | t13 |
| §24 "a multi-engine boss leaves dangerous exhaust trails" | t9, t10 |
| §25 every phase changes at least two aspects | t5, t10, t12, t16 |
| §25 example 1, weapon pods and slow movement | t5 (2 guns and 2 hangars as built; no new parts, Phase 10 art stays) |
| §25 example 2, shield collapses, starts moving | t5, t6 |
| §25 example 3, core exposed, missiles, rear attack | t5, t7 |
| §25 example 4, engines overload, final ram | t8, t9, t10 (Open Space; ARENA and VISUALS in Assault) |
| §7 phases 100-60 / 60-30 / < 30 % | t12, t13 (behaviour built in Phase 10; entry now visible and felt) |
| §7 "mobile gun platform", self-hits | t11 |
| §13.2 shields as a temporary resource | t5 |
| §21-23 art for the new states only; hangar doors, sparks, wreckage | t4, t10, t12, t14; doors and wreckage are built and kept |
| §26 destroying a part changes the fight | t2, t5, t6 |
| §40 stops launching from a destroyed hangar; beam activation; each phase changes two axes; both harnesses, same specification | t1, t2, t6, t16 |

## 8. Answers to the plan review

Two review rounds asked for changes; the owner sent the plan back after the second without adding a note of their own. Nothing about the owner's choices moved.

**Round 1**

| # | Point | Answer | Where |
|---|---|---|---|
| 1 | The self-hit fix left the damage in place | The exemption sits on `HitBox` and is read by the target's `HurtBox` and by the rocket; real-physics rows with a control; built and tried in a scratch copy; t11 is medium | 2.11, 4.9 |
| 2 | t12 was asked for two changes on a route | t12 proves the overlays and shut vents; "at least two" moved to t13 | 2.12, 2.13, 4.10, 4.11 |
| 3 | New mounts shift the shared random stream | Own generator for the stern gun and both wall slots; a rule for every task | For every task, 2.7, 2.13 |
| 4 | Wall gun without a head, tests not named, running burst | Named `HEADLESS` list; the seven rows a prototype broke are listed; a firing burst finishes | 2.13, 4.11 |
| 5 | Carrier tests that change | Named | 4.4, 4.8 |
| 6 | Paragraph printed three times | One copy | 2.5 |
| 7 | t7 and t10 lacked the ladder's section | 2.5 added to both, 4.4 to t10 | `tasks.json` |
| 8 | A lit beam while a ram lines up | The ram waits for the beam | 2.10, 4.8 |
| 9 | A hangar launching twice | `emergency_deploy()` skips a hangar with a launch queued | 2.2, 2.5, 4.2 |
| 10 | The short beam window in the crossing | Stated; the row wrecks two parts above the view | 2.6, 4.5 |
| 11 | Two beams in level 1 need a battery cue moved | Allowed, with measured windows and starting times | 2.15, 4.13 |

**Round 2**

| # | Point | Answer | Where |
|---|---|---|---|
| 1 | In level 1 a damaged Gunship nearly stops firing, because its wall gun cannot aim at a player below | The wall gun gets the 160° arc of the gun it replaces; two rows put the player where players fly; rebuilt in a scratch copy: a damaged ship fires from the same spots as a healthy one | 2.13, 2.15, 4.11, 4.13 |
| 2 | A ram that can never happen could keep the side beam and the batteries silent | A ram is due only in Open Space with a live engine; a battery waits only for a beam that would start on that tick | 2.6, 2.10, 4.5, 4.8 |
| 3 | "Busy" and a queued launch without room were undefined | Busy = doors not closed; a queued launch without room is skipped, as today; a route row with a lost gun | 2.1, 2.2, 4.1, 4.2 |

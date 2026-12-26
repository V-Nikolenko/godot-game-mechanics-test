# Phase 20: late-system integration — jammer-linked turrets, difficulty tiers and the checklist audit for Phases 18–19

## Summary for the owner

**What changes for you as the player.** A jamming tower standing by a turret nest now helps it: glowing lines run from the tower to the guns, and they fire about a fifth more often. Destroy the tower and the guns freeze for two seconds, then fight on at their normal pace. The reactor still switches the whole nest off, so you choose: tower for a safer fight, reactor to end it. You can also meet a Carrier together with a Missile Corvette, and lead the Corvette's missiles into the Carrier's drones.

**Difficulty reaches the big ships.** Easy gives longer warnings and openings, and a wreck always stops guided missiles. Hard aims and recovers better. Very Hard adds one new trick per ship: a Carrier fires its other side beam if you cross over while the first burns, and a Heavy Gunship vents its heat behind a wreck, so you have to fly round to reach it. Nobody gets more health.

**Fixes.** Several warnings on the Carrier and both bosses were missing or hidden under the art; you will now see them. A ship can no longer die (and pay out) twice.

**Left out.** Difficulty for mines, bombs, laser walls and hazards; switching a dark nest back on; "attack tokens" and enemy morale. No new art.

**Main risks.** None of the recent phases has been play-tested, so every number is a guess on top of guesses. Nobody can see the lights here, so please look at them.

**Choices for you, with the default I took:**
1. Should level 1 get a linked tower and turrets? *Default: on Hard and Very Hard only, because a Carrier arrives three seconds later. The Open Space nest has it at every difficulty.*
2. Are the two Very Hard tricks the ones you want? *Default: yes.*
3. May a new random encounter bring a Carrier and a Missile Corvette together? *Default: yes, rarely, and never on Easy.*
4. Smoke from damaged ships falls instead of drifting. The fix also changes your own Assault fighter. *Default: fix it.*
5. The intro and the Voeter K05M mission point at a level file that no longer exists, and the Fortuna race at a path on a Windows PC. *Default: not part of this phase; make it a separate bug.*

## For every task

**Words.** "The four" = Heavy Gunship, Carrier, Space Fortress, Dreadnought (`assault/scenes/enemies/{heavy_gunship,carrier,space_fortress,dreadnought}/`). "Group" = a `TurretGroup`. "Lit" = a jammer that is alive, its field `ACTIVE` and not suppressed.

**Difficulty rules (Phase 16; they stay)**
- Normal is identity, bit for bit. Every new tuned field has a row proving that Normal equals the shipped value.
- Tune only through `DIFFICULTY_LEVERS` / `_VALUES` / `_FLOORS` / `_CEILINGS` constants on the config or weapon script. A subclass adds a **suffixed** constant (`DIFFICULTY_FLOORS_BROADSIDE_WALL`). `_VALUES` arrays are absolute, in the order Easy / Normal / Hard / Very Hard; their Normal entry must equal the shipped `.tres` value. Bools and ints work through `_VALUES`.
- Factors: `telegraph` 1.3 / 1 / 0.85 / 0.8, `cooldown` 1.3 / 1 / 0.8 / 0.75, `lead` 0.6 / 1 / 1.2 / 1.2.
- **Never tuned** (a sweep in `test_difficulty_identity.gd` fails it): HP, damage, `*speed*`, `*radius*`, `*range*`, `shield_*`, `hazard_*`, `wreck_*`, `mine_*`, live caps, `stabilise_seconds`. Ladder thresholds and part HP neither.
- A fairness rule over a tuned field is a named rule in `tests/helpers/difficulty_inequalities.gd`, for all four levels. A pool that a shorter period can outrun is sized for it.
- **A Very Hard branch** is a config bool `[false, false, false, true]`, keeps its full warning, and draws random numbers only while it is on.
- **Route ships are always Normal.** Assault difficulty is `difficulty_mask` on a spawn or cue in the level layout (bits: Easy 1, Normal 2, Hard 4, Very Hard 8). A difficulty-only spawn is the last child of its wave.
- **Order rule:** a warning must be visible before anything shortens it.

**New names**
- `TurretMount.cooldown_factor` (default 1.0); `DefenseTurret.set_cooldown_factor(f)`.
- `TurretGroup.link_jammer(node)`, `jammer_path` (export), `is_jammer_linked()`, signal `jammer_link_changed(active: bool)`, const `LINK_POOL_FACTOR` 0.65.
- `JammingStructure.set_turret_group(group)`, `provides_jammer_link()`, `is_link_lit()`; config `link_cooldown_factor`, `link_shock_seconds`.
- Preset `turret_group/presets/jammed_pair.tscn`, `WaveBuilder.TURRET_GROUP_JAMMED_PAIR`.
- Carrier config: `side_beam_telegraph`, `side_beam_answer`. Heavy Gunship config: `boost_takes_cover`, `vent_takes_cover`, `vent_cover_extra`. Dreadnought config: `herds`. `EnemyRocket.goes_round_cover`; `swaps_blocked_dumb` on `RocketBatteryMount` and `MissileCorvetteConfig`. Fortress config: `core_ring_cue_seconds`.
- Dynamic encounter id `carrier_missiles`.

**State language.** Yellow = winding up, white = the aim is frozen, red = live, orange = venting or a critical core, cyan = shielding, off = dead or harmless. A `StateLight` never tints a hull. No new colour is added.

**Conventions that bite**
- `EnemyMover` is the only writer of a ship's velocity and rotation. A brain requests.
- On a route a phase never adds an uncued action, and a cue fires whatever stands in the way.
- None of this is a boss phase: `phase_snapshot()` gets no new entry.
- Clock rule: over at `<= 1e-6`; clocks add `delta`, never a `Timer`. Line of sight is cast on the physics step only, so a hand-ticked row counts it clear.
- Never write to a `load()`ed config. Never hand-type a `uid://`; new scenes reference by path.
- Do not edit a seeded hub row or `test_assault_determinism.gd` to get green.

**Tests**
- Write the failing test first. A behaviour row runs in both harnesses (`tests/helpers/enemy_ai_harness.gd`) with the same parameters; a rule that is off in Assault gets an Assault row saying so. Every row has a control that can fail.
- Per-difficulty rows use `EnemyDifficulty.set_override(level)` **before** the ship enters the tree and restore `NORMAL` in `after_each`.
- Hand-ticked rows with a boost start with `await _fresh_idle_delta()` (copy it from `test_heavy_gunship_phases.gd`). Real-physics rows use the 16x clock.
- **GUT time:** 220.1 s before this phase, ceiling 225 s. If the first task's report says it could not save 5 s, the ceiling is 232 s. Your allotment is in your section; run `scripts/gate-time.sh` before and after and report both. Over it: share a replay or hand-tick, never drop an assertion.
- An existing row changes only when your section names it. If another one breaks, look for the bug in your change first.

**Before finishing:** `bash /agent/verify.sh`; the `updating-project-docs` skill if structure changed; the ship's `ENEMY.md` rows and *Known gaps*, and its row in `docs/enemy-roster.md`; departures from this plan go into `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` under Phase 20.

## 1. Problem and scope

### 1.1 What the player meets today

At the hub's defence site a sector jammer stands beside a turret nest, and the two ignore each other: the nest's own sweeping beam even burns the tower down (260 to 210 HP in 30 s, measured). The Carrier and the Heavy Gunship fight almost the same at Easy and at Very Hard, and none of the big ships has anything new at Very Hard. Several warnings cannot be seen: the Carrier's hull light is drawn under its opaque core, and three of the Fortress's batteries, its core bullet ring and the Dreadnought's broadsides show nothing but a turning gun.

### 1.2 Scope changes against the epic text

| Epic text | Finding | What this plan does |
|---|---|---|
| Link a turret group to a jammer | Nothing built | Built (sections 2.2, 2.3) |
| "Makes a steering enemy rocket strike the Carrier's escorts" | It already does, in both modes (measured) | Tests, plus an encounter where it can happen (2.12) |
| Tiers for the Phase 18 behaviour | Partly done: beam period, ram cooldown and warning, attack cap and every gun mount are tuned | The holes, and one Very Hard branch per ship (2.7 to 2.10) |
| Tiers for the Phase 19 behaviour | Nothing tuned; most of its numbers are geometry and may not be | Whether and how eagerly a tactic is used, not its geometry (2.9, 2.11) |
| "No HP inflation" | Already gated by `test_difficulty_identity.gd` | Nothing to build |
| Rerun the audit | 15 findings (A1 to A15 in `1-context.md`) | Fixed in 2.4 to 2.6, re-audited in 2.15 |
| Both-modes invariant | Green for all 28; the two bosses have no `phases` entry | 2.14 |
| `ENEMIES.md` brought up to date | It is the pre-rework snapshot; the living page is `docs/enemy-roster.md` | Final roster on top, old text kept as history (2.16) |

**Handed to this phase by earlier ones and taken:** boss warnings and the Fortress core cue (17, 18), the Dreadnought's late white light and the Bomber's stuck bay warning (17), dying twice (17, 18), falling smoke (19), the wall's 0.48 s warning and the Gunship's rocket guidance (18). **Handed over and declined, with reasons:** section 6.

### 1.3 Requirements coverage

| Requirement (`ENEMIES_OPEN_SPACE_REWORK_IDEAS.md`) | Delivered by |
|---|---|
| §6.5 turrets connected to a jamming structure, and what its destruction does | t2, t3, t13 |
| §6.6 enemies fight around the jammer as part of their tactical advantage | t2, t3 |
| §6.1 bait a rocket into a carrier escort | t12 |
| §29 Easy: slower, larger telegraphs, fewer coordinated attacks | t2, t7, t9, t11, t13 |
| §29 Hard: better prediction, shorter cooldowns | t2, t7, t9, t11 |
| §29 Very Hard: extra branches, no HP inflation | t8 (Carrier), t10 (Heavy Gunship), t13 (level 1 cues) |
| §1.1, §1.2, §43 verb, movement signature, checklist | t15 |
| §21.1 gameplay lights | t4, t5 |
| §21.2 edges, §21.3 sizes | Already gated (`test_sprite_readability.gd`); rerun in t15 |
| §23 visual states ("damaged weapon banks", "projector unfolds", ...) | t4, t5, t6; rerun in t15 |
| §40 the same specification in both modes | t14, and every behaviour row |
| §40 tests for the link, the bait and the tiers | t2, t7 to t12 |
| `ENEMIES.md` | t16 |

## 2. Design

### 2.1 Make room in the test run (t1)

GUT takes 220.1 s; the phase's ceiling is 225 s and the project's hard line is 240 s. The other tasks may spend about 9 s, so this task saves **at least 5 s**.

1. **Convert waiting into work.** `test_wreck_spawning.gd` takes 4.9 s of GUT time and `test_enemy_ordnance.gd` 4.3 s (run alone, with the engine's start: 7.3 s of wall time for 3.6 s of CPU, and 5.9 s for 1.9 s). Both already run at 16x; what is left is `await`ed frames. The two hold 9.2 s together, so 5 s from them alone means more than halving both: expect to need step 2 as well. Compute shared replays once (`tests/README.md` → *Gate time*, rule 2), and hand-tick rows that assert nothing about the physics server.
2. **If that is not enough:** other files where wall time is far above `user + sys` (`time godot ... -gselect=<file>`).
3. **Last:** a bit-identical production speed-up of the fighter tick (rule 4, with both of its proofs). `test_fighter_squad.gd` costs 36.2 s, nearly all of it one 168-layout sweep.

Never lower a tick count, a sample count or an assertion, never widen a bound. Record before and after per file in `tests/README.md`. **If 5 s cannot be reached, report the number and continue:** the ceiling for the phase then becomes 232 s (the other tasks know this rule and read your report for it).

### 2.2 The jammer link (t2)

**Rule.** While a linked jammer is lit, every member turret's cooldown is shorter. When that jammer is **killed**, the bonus ends for good and the group is stunned for 2 s. Telegraphs, damage, range and aim never change, so no fairness rule moves.

**Rejected:** a jammer as another power provider (`add_power_provider()`): the hub's group would then need two kills to go dark, which weakens the reactor. Better aim only: invisible when measured, and it can miss a circling player more. A longer notice range: the turrets already see farther than the field.

**`TurretMount`** (`assault/scenes/enemies/defense_turret/mounts/turret_mount.gd`)
- `var cooldown_factor: float = 1.0`. `_count_clocks()` becomes `_cooldown_left -= delta / cooldown_factor`. At 1.0 this is exactly today's float, and a change takes effect in the middle of a cooldown. Nothing else reads it: `cooldown_seconds` stays each host's own.

**`DefenseTurret`**: `set_cooldown_factor(f)` writes it on every mount. In `_build_mounts()`, when the group answers `expects_jammer_link()`, multiply each slot's `pool_period_factor` by `TurretGroup.LINK_POOL_FACTOR` (0.65, the smallest factor at any difficulty) **before** `TurretMountBuilder.build()`. A turret without such a group keeps today's pools.

**`JammingStructure`**
- `set_turret_group(group)`, allowed before **and after** `_ready()` (the hub links a tower that is already in the tree). It joins `group.owner_group`, so the group's beams and rings stop hurting it.
- `provides_jammer_link() -> bool` true. `is_link_lit() -> bool`: health above 0, not queued for deletion, `field().phase() == HazardField.Phase.ACTIVE`, `not field().is_suppressed()`.
- Lines while the link is on: copy `PowerSource._refresh_lines()`. One `Line2D` per live member **turret** (it has `set_cooldown_factor`), width 2, colour `Color(1.0, 0.92, 0.7, 0.6)` (amber-white, paler than the reactor's amber). They vanish when the link is off.
- Config (`jamming_structure_config.gd`): `link_cooldown_factor: float = 0.75`, tuned by `DIFFICULTY_VALUES` `[0.9, 0.75, 0.7, 0.65]`; `link_shock_seconds: float = 2.0`, not tuned. Write both into the three `.tres` files (`jamming_structure/`, `sector_jammer/`, `pulsed_jammer/`). The config leaves the `EXEMPT` list in `test_difficulty_roster.gd`.

**`TurretGroup`** (`assault/scenes/structures/turret_group/turret_group.gd`)
- `@export var jammer_path: NodePath` for a tower placed beside the group. Resolved at the start of `spawn_members()`; a path that finds nothing is a `push_warning`.
- A slot whose member answers `provides_jammer_link()` is linked in `spawn_members()`, beside the existing `provides_power()` check.
- `link_jammer(node)`: ignored when null, dark or already linked. Calls `node.set_turret_group(self)`, connects `died` and `tree_exiting` once each.
- `expects_jammer_link() -> bool`: `jammer_path` is set, a jammer is already linked, or a slot's `member_scene` is a jammer. It must answer before the first member's `add_child()`, because that is when pools are sized.
- `tick(delta)`: the active factor is the smallest `link_cooldown_factor` of the lit linked jammers, or 1.0 with none or in the dark. On a change it writes `set_cooldown_factor()` on every member that has it; `jammer_link_changed(active)` fires when on/off changes. Two jammers never multiply.
- A linked jammer's `died`: if the group still has power, call `apply_emp(link_shock_seconds, self)` on every live member whose `answers_emp()` is true, except jammers (so: turrets, emplacements, shield generators). `members()` still holds the dying tower at that moment, and `answers_emp()` is true for a tower too. This reuses the stun overlay, stops every gun, drops generator bubbles, and fire resumes by itself. Then forget the jammer and refresh the factor in the same call. `tree_exiting` without `died` (it drifted out of Assault) only forgets it: no stun.
- The laser fence has no `answers_emp()`: it stays lit. The reactor's death darkens the group as today; the tower then keeps jamming the player and its lines go.

An EMP on the tower already suppresses its field, so it also cuts the link for that time. A pulsed jammer gives the bonus only in its ACTIVE part, so the guns speed up and slow down with the ring you can see.

**Not solved here:** a shield generator bubbles every member of its group, so a jammer authored as a *slot* beside a generator would get a bubble. No preset does that; write it in `STRUCTURE.md`.

**Test rows** (allotment 1.2 s; new `tests/integration/test_jammer_link.gd`, hand-ticked, both harnesses, spawn helpers from `test_turret_group.gd`)
- Lit: starts of the burst turret over 30 s, linked against unlinked: more, and the gap between two bursts is shorter by `0.25 × cooldown_seconds` within one tick. Telegraph length, round speed and damage are equal. Control: factor 1.0 gives an identical list of shot ticks.
- Suppressed by an EMP, and the quiet part of a pulsed jammer: factor 1.0 at once, back at 0.75 when lit again.
- Killed: every turret is `is_emp_disrupted()` in the same call, silent for 2.0 s, then fires at the unlinked pace. The fence keeps its phase.
- Left the tree without dying: factor 1.0, no stun.
- Orders: reactor first, then jammer (dark, no stun); jammer first, then reactor (dark, still dark after the stun); both in one frame; a turret destroyed while linked; two linked jammers use the smaller factor.
- The group's beam crossing the tower costs it nothing. Control: a tower that is not linked is hurt.
- Pools: at Very Hard, linked, 60 s of the burst turret: `shots_refused` is 0; of the rocket turret, `rockets_refused` (its own counter on `RocketBatteryMount`) is 0. Beam and ring mounts: every cycle starts a shot, none is refused. An unlinked turret's pools have today's sizes.
- Per difficulty: 0.9 / 0.75 / 0.7 / 0.65 on the built tower.
- No existing row of `test_turret_group.gd`, `test_defense_turret.gd` or `test_jamming_structure.gd` is edited.

### 2.3 The link at the hub, and an Assault preset (t3)

- **Hub** (`open_space/scenes/levels/sector_hub.tscn`): `EnemyContainer/HubDefenseSite` gets `jammer_path = NodePath("../SectorJammer")`. The tower stays where it is, 260 px west of the site, and stays a **direct child of `EnemyContainer`**: the clearance sweep in `test_sector_hub_patrol.gd` reads jammers there. As a path link it gets no generator bubble.
- **Preset** `turret_group/presets/jammed_pair.tscn`: the geometry of `assault_pair.tscn` with the reactor's place taken by a local jammer (`jamming_structure.tscn`): burst cannon at (-50, 60), pulse ring at (50, -60), jammer at (0, 0), `coverage_radius` 180. It has no reactor, so killing the tower stuns the pair but does not switch it off. Constant `WaveBuilder.TURRET_GROUP_JAMMED_PAIR`. Never in an `ENEMIES_CLEARED` section (the turret groups' rule).
- It is placed in level 1 by section 2.13, not here.
- `test_turret_group.gd::test_every_preset_meets_the_coverage_rule` sweeps the folder and covers it.

**Test rows** (allotment 0.4 s)
- In the real hub scene: after the group has spawned, the sector jammer is linked, in the site's owner group, and still a direct child of `EnemyContainer`; four turret members have factor 0.75.
- The bug found in research as a row: player 480 px west of the site, the site's beam swept over the tower, no HP lost.
- The preset through a real `WaveManager` in the Assault harness: three members announced and scored, linked, all three drift out together at 60 px/s, no stun on the way out.
- `test_sector_hub_patrol.gd` stays green unedited.

### 2.4 Missing boss warnings (t4)

| Warning | Today | Change |
|---|---|---|
| Fortress spread, pulse and artillery batteries | only the turning gun | Each battery part's `Light` is yellow while its mount is in `TELEGRAPH`, off otherwise |
| Dreadnought broadsides | only the turning gun | Same; each broadside has three mounts, any one lights it |
| Both: battery `Light` nodes come before `MountSlots`, so the gun head would cover them | hidden | In `space_fortress.tscn` and `dreadnought.tscn` put each weapon part's `Light` **after** its `MountSlots`, as in `heavy_gunship.tscn` |
| Fortress core bullet ring (`critical` only, every 2.0 s) | none | The core light is steady yellow for `core_ring_cue_seconds` 0.5 before each ring, over the orange blink; the blink resumes after it |
| Dreadnought ram | white when the charge starts | White from the tick the line freezes (`_ram.line_frozen()`), through the charge |
| Both bosses' root `StateLight` | never written, and under the core art | Deleted; add both to `NO_LIGHT` in `test_state_light_sizes.gd` with the reason "its parts' lights are the cue" |

- **Part lights.** Copy the loop at the end of `HeavyGunshipBrain._update_light()`: cache `[part, light, mounts]` once, skip wrecks (their light is already off), write only on a change. Fortress: all five batteries. Dreadnought: the two broadsides; the torpedo tube and the missile rack keep their own lamps. An EMP, a suspension and death turn them off.
- **Core cue.** The rule: **a ring never comes without its whole cue.** In `fortress_brain.gd` the core ring leaves the shared `_countdown()` line of `_tick_geometry()` and gets its own step:
  - more than `core_ring_cue_seconds` (0.5) left: count down, not cued;
  - within it, and the brain may fire (`target.has_target` and `_hull_in_view()`, now asked on every tick of the cue): count down, cued; at 0 the ring fires and the next period is added, as today;
  - within it, and it may not fire: the countdown goes back to 0.5, not cued. So it waits at 0.5 instead of 0.
  - **The same lift to at least 0.5 also happens in `on_emp_started()` and on every tick the brain is not `is_engaged()`.** The brain is not ticked during an EMP, so without this an EMP at 0.1 s left gives a ring with 4 ticks of yellow.
  - `is_core_ring_cued()` returns the flag that this step sets. `SpaceFortress._process()` asks it before the blink: cued = `StateLight.State.CHARGING`, else the blink as today. The spokes and the ring pulse keep `_countdown()`. `core_ring_cue_seconds` is not difficulty-tuned; the shortest period is 1.5 s.
  - Built in a scratch copy: 29 or 30 yellow ticks before every ring in both modes, with an EMP started at six different moments of the countdown; `test_fortress_weapons.gd`, `test_space_fortress.gd` and `test_boss_phase_rules.gd` stay green unedited.
- **Ram.** In `dreadnought_brain.gd`, during `WIND_UP`, engine lights are yellow until `line_frozen()` and white after. The Carrier already does this.

**Test rows** (allotment 0.8 s, both harnesses, in `test_fortress_weapons.gd`, `test_dreadnought_weapons.gd`, `test_dreadnought_ram.gd`)
- For each battery and each broadside: the light is yellow on exactly the ticks one of its mounts telegraphs. A destroyed part's stays off. An EMP turns it off in the same call.
- Core (a hand-ticked row calls `_process(DT)` after each brain tick): yellow for the 30 ticks before a ring (one tick of tolerance), orange or off elsewhere in `critical`, never yellow in an earlier phase. A fortress entering the view in `critical` shows the full cue before its first ring.
- Core and EMP: an EMP with 0.1 s left, and one with 0.4 s left: no yellow during the window, then the full cue before the next ring. Control: the row counts ticks of yellow and fails on fewer than 29. The same with the player gone for a second in the middle of the cue.
- Ram: white on the freeze tick and yellow on the one before.
- Dreadnought rows spawn through `tests/helpers/dreadnought_fixture.gd`.

### 2.5 The Carrier's hidden light, honest red lights, and a gate for both (t5)

- **Carrier.** `StateLight` stands at (0, 0) before `Modules`, so the 56 px core art covers every yellow warning and the ram's white. Move it to **(0, -64)**, bare hull between the core and the stern gun, and put the node after `Modules`. Check that the hull art is opaque there (the pattern of `test_fighter.gd:1316`) and that no part or mount stands over it; if one does, take the nearest free point on the centre line. The core keeps its own light.
- **Red only when a gun can fire.** `HeavyGunshipBrain._update_light()` and `CarrierBrain._update_lights()` show ARMED for any mount in `TRACK`, `FIRE` or `COOLDOWN`, also when a wreck blocks it or the weapon is held (the Carrier's missile bank and stern gun before the core opens). Remember each mount's last `can_fire` as `DefenseTurretBrain._can_fire` does, and count a mount as armed only with it. A FIRE already running stays red.
- **Gate.** Extend `test_state_light_sizes.gd`: over every enemy scene, no `StateLight` (host or part) may lie under a sprite drawn after it whose texture is opaque (alpha 0.9 or more) at the light's centre, and a part's `Light` comes after its `MountSlots`. Read it from the instantiated scene's tree order, `z_index` and `show_behind_parent`, without adding it to the tree.
- Depends on 2.4: the gate would fail on the bosses before their lights move.

**Test rows** (allotment 0.4 s)
- The sweep, plus two synthetic failures: a light under an opaque later sibling, and a light before its `MountSlots`.
- Carrier and Gunship, both harnesses: with a wreck in every gun's line on real physics the hull light is not red; with the line clear it is. The Carrier's bank held in `screen` does not light it.
- **One existing row changes on purpose:** `test_heavy_gunship.gd::test_a_gun_parts_light_is_yellow_exactly_while_its_mount_charges` expects ARMED for any mount in `TRACK`, `FIRE` or `COOLDOWN`. Its snapshot must also record what `can_fire` each of the first three mounts was last given, and its hull expectation becomes: FIRE, or `TRACK` / `COOLDOWN` with `can_fire` true. The part-light half stays as it is.
- Tried in a scratch copy with the rule on both ships: `test_carrier.gd`, `test_carrier_side_beam.gd`, `test_carrier_ram.gd`, `test_carrier_phases.gd` and `test_heavy_gunship_phases.gd` stay green unedited. If one of them breaks, the change is wrong.

### 2.6 Three small bugs (t6)

1. **Dying twice.** `Health` re-emits on a second hit in the same frame, so `BaseEnemy._on_health_changed()` runs its death branch again: `died` twice, two wreck rolls, and the Salvage Drone queues its reward twice (it pays before calling `super`). Add a private latch in `BaseEnemy`: once the death branch has run, a later call at 0 HP returns at once. In `salvage_drone.gd` ask the same latch before `_queue_payout()`. Overrides that hold a corpse (Fortress, Dreadnought, Carrier) must behave as today. Keep the "a capital ship rolls once" guard.
2. **Bomber bay.** `BomberBrain._tick_bay_cue()` latches `_bay_cued`, so the open doors and yellow light can stay on when the line is re-planned farther away. Each APPROACH tick, clear the cue once the time to the line's start is more than `bay_open_seconds + 0.25` (the margin stops flicker). The cue may open again.
3. **Smoke falls.** `CPUParticles2D` pulls down by default. In `low_health_smoke.gd` set `gravity = Vector2.ZERO`. The component is used by `BaseEnemy`, `EnemyModule` and `player_fighter.gd`, so this also changes the player's Assault fighter and the smoke of damaged parts, on purpose. (Owner question 4: skip this item if the owner says no.)

**Test rows** (allotment 0.3 s)
- Two lethal hits in one frame on a fighter, a Salvage Drone, a Carrier and a Dreadnought: `died` once, at most one wreck roll, the salvage payout queued once. Control: with the latch forced off the fighter's count is 2.
- Bomber, both harnesses: a re-plan that moves the start away closes the bay and turns the light off; one that jitters inside the margin never toggles it; a drop still has at least 0.25 s of yellow.
- The smoke's particles have zero gravity.

### 2.7 The Carrier's difficulty (t7)

All in `carrier_config.gd` and its `.tres`. Values are Easy / Normal / Hard / Very Hard.

| Field | Category | Values |
|---|---|---|
| `side_beam_telegraph` (new, 1.2 s) | `telegraph`, floor 1.0 | 1.56 / 1.2 / 1.02 / 1.0 |
| `ram_lead_min` 0.15, `ram_lead_max` 0.6 | `lead` | × 0.6 / 1 / 1.2 / 1.2 (as the Dreadnought) |
| `ram_recover_seconds` 2.0 | `telegraph` (longer is a bigger opening) | 2.6 / 2.0 / 1.7 / 1.6 |
| `guard_seconds` 6.0 (how long launched drones shield the ship) | `_VALUES` | 3 / 6 / 7 / 8 |

- The beam scene (`carrier_side_beam.tscn`, 1.2 s) is not tuned. `CarrierBrain._tick_beam_clock()` calls `start(config.side_beam_telegraph)`; `EnemyBeam.start()` already takes that argument. The Assault height rule in `_beam_bears()` must read the config value too. The route cue in `carrier_route_actions.gd` keeps plain `start()`: a route ship is always Normal, and a row pins that the config's Normal value equals the scene's.
- **Already tuned, leave:** `side_beam_period`, `ram_cooldown`, `ram_wind_up_seconds`, `max_concurrent_attacks`, hangar timings, pulse, missiles. **Not tuned, on purpose:** shields, phase thresholds, the turn cap, the beam's arc and range, exhaust, live caps.
- **Registry** (`difficulty_inequalities.gd`): `carrier_side_beam_fits_period` reads the config's warning instead of the scene's; new rule `carrier_side_beam_leave`: warning ≥ 0.25 s + (beam half width 12 + the larger player radius) / the slower player's cruise speed, about 0.34 s.
- Grep `tests/` for `ram_lead`, `ram_recover_seconds` and `guard_seconds` before tagging; register any inequality found.

**Test rows** (allotment 0.6 s): the built Carrier's values at all four levels (`test_difficulty_heavies.gd`); the measured warning equals 1.02 s, 1.0 s and 1.2 s at Hard, Very Hard and Normal within one tick; the beam ticks at Normal identical to today's; the Assault height rule at Easy refuses a start that Normal takes; the drone screen ends after 3 s at Easy; both registry rules hold at all four levels and can fail.

### 2.8 Very Hard Carrier: the answering beam (t8)

**What the player sees.** At Normal, crossing to the Carrier's other side while a side beam burns is safe until the next one. At Very Hard the other side's beam then warns as soon as the first goes out.

Config `side_beam_answer: bool`, `_VALUES` `[false, false, false, true]`. All of it lives in `CarrierBrain` (`carrier_brain.gd`), Open Space only. **The ordinary clock `_beam_left` is never touched when the crossing is seen;** the brain remembers a side instead. (Setting the clock to 0 is wrong: `_beam_side()` chooses the gun again at the start, so a player who dodges across and back gets the same side after 3.85 s, and an EMP is followed by a beam at once.)

- State: `_answer_side: StringName` (`&""` = none) and `_answer_earned: bool` (the last beam was an ordinary one).
- **Seeing it.** Each tick of `_tick_beam_clock()`, after `_beam_left` has counted down: with the flag on, not in Assault and `_answer_earned`, take the side the player is on (`actor.to_local(target.position).x >= 0` is port).
  - While a beam is `ACTIVE`: `_answer_side` = the player's side if it is not the burning one, else `&""`. It is read afresh every tick, so what counts is where the player is when the beam goes out.
  - While none is `ACTIVE`: `_answer_side` goes back to `&""` as soon as the player is on the other side.
  - A side whose gun is dead is never remembered, and is dropped when the gun dies.
- **Starting it.** The existing path (`_beam_bears()`, the attack cap, the side's own battery, `_beam_waiting`) runs with the gun `_answer_side` when the ordinary clock is not due. So both beams must be `OFF`, the player within 20° of that side's normal and 1000 px, and the full `side_beam_telegraph` (1.0 s) is shown. If the player is not in the arc yet it waits.
- **If the ordinary beam comes due first,** the ordinary beam starts as today and the answer is dropped.
- Every start, ordinary or answer, sets `_beam_left` to one full `side_beam_period`, clears `_answer_side` and sets `_answer_earned` to "this was an ordinary one". So an answer never earns another answer.
- Also clear `_answer_side` in `cancel_side_beams()` (an EMP, a suspension, death), while `_ram_holds()`, and on a tick without a fight.
- A route Carrier's brain is suspended, so it never answers.

**Run in a scratch copy** (hull pinned, player 600 px away, period 9 s; tick each beam's warning starts; the first, from port, starts at 59 and is out at 290):

| Player | Next warning |
|---|---|
| Never crosses | port 599 |
| Crosses and stays | **starboard 290**, then starboard 830 (a full period later) |
| Crosses and comes back, before or after the first beam goes out | port 599 |
| Crosses while the beam only fades | starboard 599 |
| Crosses, but reaches the arc at tick 400 | starboard 400, then 940 |
| Crosses, reaches the arc after the ordinary beam is due | starboard when it bears, an ordinary one |
| Crosses, then a 1 s EMP during or after the first beam | starboard 658 (599 and the EMP's 60 ticks) |
| Crosses, the far gun is dead or dies while the answer waits | none |
| Crosses, and back again during the answer | port 830: no answer to an answer |

`test_carrier_side_beam.gd` and `test_carrier_ram.gd` stayed green with it.

**How often it happens** (an earlier prototype, 60 s, both guns alive, answers per minute): boosting across at 600 px 6; cruising past at 350 px 5 to 6; cruising at 600 px 0 (the player cannot get across in time); standing still 0. So it punishes exactly the crossing.

**Rejected:** a second ram straight after the first. The Carrier's last phase lasts about 5 s of focused fire, so few players would see it.

**Test rows** (allotment 0.7 s; in `test_carrier_side_beam.gd`, hand-ticked)
- Player carried across during ACTIVE at 700 px/s round a 600 px circle: the other beam warns once the first is OFF, for 60 ticks, and never both at once.
- **Crosses and returns before the first beam is out: no answer, and the next beam of any side comes one full period after the first beam's start.**
- Exactly one answer per ordinary beam; the next ordinary start comes one full period after the answer. Crossing back during the answer earns nothing.
- The ordinary beam due first: one beam starts, and it is not followed by an answer that was still pending.
- Controls: the same flight at Hard and at Normal, a player who stays, a dead gun on the far side: no answer. An EMP during the first beam, and one while the answer waits: the next start is the ordinary one, one period plus the EMP window after the first. A ram that comes due while the answer waits: no beam before RECOVER ends.
- Assault crossing at Very Hard: no answer. A route Carrier: none.
- Normal and Hard draw the same random numbers as before (compare `rng.state` after 20 s).

### 2.9 The Heavy Gunship's difficulty (t9)

Values are Easy / Normal / Hard / Very Hard.

| What | Where | Values |
|---|---|---|
| Broadside wall warning | `DIFFICULTY_FLOORS_BROADSIDE_WALL := {charge_seconds: 0.5}` on `broadside_wall_mount.gd` | 0.78 / 0.60 / 0.51 / **0.50** (was 0.48; leaving the wall takes 0.475 s) |
| Bursts before it must vent | `heat_limit`, `_VALUES` | 3 / 4 / 4 / 4 |
| Emergency boost behind a wreck (Phase 19) | new `boost_takes_cover`, `_VALUES` | off / on / on / on |
| Rear rocket guidance | remove `HeavyGunship.rocket_difficulty_cap()` and the branch in `RocketBatteryMount._rocket_level()` that asks for it | turn 1.2 / 1.6 / 1.76 / 1.76 rad/s, lead 0.48 / 0.8 / 0.96 / 0.96 s |

- The cap existed because sharper rockets hit their own ship. Since Phase 18 its rockets pass through it (`rockets_pass_through()`), so the reason is gone. Nothing else answers that method.
- With `boost_takes_cover` false, `_try_emergency_boost()` skips `_find_cover()` and boosts straight away, exactly as with no wreck near.
- `cover_*` distances are geometry: not tuned.
- **Registry:** new rule `broadside_wall_leave`, all four levels: the built wall mount's `charge_seconds` ≥ the time to leave the wall, computed as `_leave_seconds()` does in `test_turret_mount_variants.gd` (0.25 s reaction, half the wall, round and ship radius, the slower player).

**Test rows** (allotment 0.6 s): the built values at all four levels; the Easy gunship vents after three bursts; at Easy with a usable wreck the boost is today's no-wreck boost and nothing is claimed (control: Normal claims it); the registry rule holds and can fail. Change on purpose: `test_heavy_gunship.gd::test_at_very_hard_its_own_rockets_still_never_hit_it` now expects 1.76 and 0.96 with every self-hit assertion kept, and `test_difficulty_heavies.gd::test_the_heavy_gunships_rockets_never_steer_harder_than_normal` becomes the per-level table. Run the self-hit chase over several seeds once and report it.

### 2.10 Very Hard Heavy Gunship: venting behind cover (t10)

**What the player sees.** An overheated Gunship opens its glowing vents and is weak for a moment. At Very Hard, if a wreck is near, it boosts behind it first, so the opening is on the far side: fly round to use it.

Config: `vent_takes_cover: bool`, `_VALUES` `[false, false, false, true]`; `vent_cover_extra: float = 1.0`, not tuned. In `HeavyGunshipBrain`:
- On the first tick of `Phase.VENT` with the flag on, look for cover with the Phase 19 code (`_find_cover()` with the `Steering.break_contact` direction the emergency boost uses), claim it into `cover_claim` and `_boost_to()` it. In Assault only with a whole boost left in the budget (the emergency boost's rule).
- While the claim holds, fly to `_cover_point()` as `_tick_emergency()` does, at the vent's slowed speed, still turning a side to the player. No usable wreck: today's vent, bit for bit.
- A vent that claimed cover lasts `vent_seconds + vent_cover_extra` (1.76 + 1.0 s at Very Hard). **The extra second is decided once, when the cover is claimed on the first tick, and stays** whatever happens to the claim: giving up the cover never shortens the player's opening. The vents open at once and stay open throughout, the boost included.
- `_cover_over()`'s clock condition (the missile window) applies only in `Phase.EMERGENCY`. Its other conditions stay: the wreck gone, the player lost or inside 260 px, DISENGAGE pending. Giving up the cover does not end the vent, so a player who closes in gets the ship in the open with its vents glowing.
- Leaving `VENT` releases the claim. If EMERGENCY begins during it, the vents close and the emergency boost chooses afresh.

**Measured on a prototype** (wreck r 50, 200 and 300 px away): a player circling at 360 px/s sees the ship for the whole vent; one who stands still sees it 0.4 to 0.6 s. The boost itself is short (0.1 to 0.3 s) and the ship coasts the rest, which is why the extra time is a fixed second and not "from arrival".

**Rejected:** a wall fired straight out of a break-away boost. It would take back the safety that rushing the ship earns.

**Test rows** (allotment 0.7 s; in `test_heavy_gunship_phases.gd` beside the cover rows, hand-ticked, both harnesses)
- With a usable wreck: claimed on the first vent tick, hidden from a still player for the second half of the vent, vents vulnerable on every tick, total 2.76 s.
- A circling player has a line to the hull for at least 1.7 s.
- The player inside 260 px: claim released, still venting, the vent still ends at 2.76 s. The wreck freed: arc resumes, still venting, also 2.76 s.
- Controls: Hard with the same wreck, Very Hard with none, or with one already claimed: same positions as today, 1.76 s (1.87 s at Hard).
- EMERGENCY entered in the middle: vents closed, claim released, one emergency boost. A route Gunship never does it.

### 2.11 Easy and Hard for the hazard tactics (t11)

Phase 19 gave the big ships tactics around wrecks and wells. Difficulty decides whether and how eagerly they use them; the distances stay. Easy / Normal / Hard / Very Hard.

| Ship | Field | Values | Effect |
|---|---|---|---|
| Space Fortress | `danger_side_bonus` (px), `_VALUES` | 0 / 250 / 350 / 450 | Easy only avoids danger zones; harder ones prefer keeping one between you and it |
| Dreadnought | new `herds: bool`, `_VALUES` | off / on / on / on | Easy does not drive you towards a well (`_herd_side()` returns `_side`) |
| Guided rockets | new export `EnemyRocket.goes_round_cover: bool = true`, `_VALUES` | off / on / on / on | On Easy they fly at you and die on a wreck, so hiding always works |
| Launchers | new `swaps_blocked_dumb: bool = true` on `RocketBatteryMount` (suffixed constant) and on `MissileCorvetteConfig`, `_VALUES` | off / on / on / on | On Easy a blocked launcher no longer swaps a plain rocket for a guided one |

- `EnemyRocket._steer()`: with the flag off use `_aim` directly instead of `_detour.steer_point()`. Add the property to `_RESET_PROPS`, or a pooled rocket keeps an old ship's value. Launchers already tune each rocket between `acquire()` and `launch()`.
- `RocketBatteryMount.pick_kind()` and `MissileCorvetteBrain._roll_kind()`: ask the flag before the blocked-line check. The random draws come first today and stay first. The jammer rule and an ordered kind still win.
- Not tuned: `danger_clearance`, `herd_range`, `herd_settle_deg`, resistances, avoidance, wreck chances, the sight cache, `shield_sight_grace`, `CoverDetour`'s numbers.

**Test rows** (allotment 0.8 s; `test_heavy_hazards.gd`, `test_enemy_rockets.gd`, `test_missile_corvette.gd`, `test_defense_turret.gd`; both harnesses unless noted)
- Fortress: with a danger behind one of two near-equal station points, Easy picks the farther one and Normal the screened one. Easy still refuses a point inside a danger. (Open Space; Assault holds no station.)
- Dreadnought: the existing herding layout at Easy keeps its side; Normal is the control. (Open Space.)
- Rocket: the existing curving layout at Easy ends on the wreck, at Normal passes it. A pooled rocket fired by an Easy ship and then by a Normal one curves again.
- Both launchers, line blocked: Easy keeps DUMB, Normal swaps; the count of random draws is the same.
- Values at all four levels on built objects.

### 2.12 Baiting missiles into the Carrier's escorts (t12)

**The damage already works.** An enemy rocket's impact hurts any enemy hull it meets, and a guided rocket never steers round a ship. Measured with a real Corvette, a Carrier 800 px from the player and its two launched drones holding the line to the player: fired from up to 100 px beside that line, 1 or 2 of 3 guided rockets hit a drone (18 damage; a drone has 30 HP); from 150 px or more, none. In Assault 4 of 6 placements hit. So the player has to line up. No rocket code changes, and `impact_damage` stays (it is shared by every friendly hit).

**Encounter.** Append a thirteenth definition to `EncounterCatalog.hub_dynamic()`, in the shape of `carrier_sniper`: id `carrier_missiles`, weight 0.5, `PLAYER_AHEAD` 1600 px, spread 40°; one Carrier at the anchor and one Missile Corvette 160 px from it. Threat 16 + 5 = 21: inside every budget but Easy's 20, so Easy never rolls it. (Of the other Carrier encounters Easy still accepts `carrier_sniper`, which costs exactly 20.) Appending keeps the first twelve in place, but a given roll may now pick a different one.

**Test rows** (allotment 1.6 s; new `tests/integration/test_escort_bait.gd`, real physics at 16x, the drone-screen setup of `test_carrier_hangars.gd::_screen()`)
- Open Space: a Corvette 50 px beside the line fires three guided rockets at a still player behind the drones: at least one drone takes 18 from a rocket. Two hits on one drone kill it, `was_killed` true. The Carrier's hull and parts are not what stopped them.
- The same specification in the Assault harness (escorts there do not screen; place them on the line).
- Control: no drones on the line, so no escort is hit and the rockets reach the player. Control: 250 px off the line, no escort hit.
- In `tests/unit/test_cover_detour.gd`: with an enemy ship on the line `steer_point()` returns the aim unchanged, and with a wreck there it does not. This row is what stops a later change from ending the counterplay silently.
- `test_encounter_dynamic.gd`: thirteen ids, the first twelve unchanged and in order, threat 21, two members, refused at Easy's budget, accepted at Normal's; both ships at least 1200 px from the player.
- **Existing rows of that file that change on purpose** (the review found no other encounter row that breaks):
  - `test_the_catalog_holds_the_phase_13_four_first_of_its_twelve_dynamic_definitions`: 13 ids;
  - `test_the_catalog_rolls_twelve_definitions_the_phase_13_four_first`: 13 ids, total weight 13.25 (was 12.75). Rename both rows to say thirteen;
  - `test_ten_thousand_rolls_match_the_weights_per_id`: 13 ids, weights over 13.25;
  - `test_the_frequency_check_rejects_an_id_six_sigma_off`: 13.25, and `0.5 / 9.0` in place of `0.5 / 8.0` (nine ids outside the Phase 13 four);
  - `PH14_TABLE` gains `carrier_missiles`, with a `test_carrier_missiles_spawns_as_tabled` row beside its siblings (`_check_combination()`);
  - the id joins `test_the_carrier_combinations_are_refused_while_a_carrier_lives`.
- If a seeded roll elsewhere now picks another encounter, choose a new seed that meets the row's own condition; never loosen the row.
- `docs/enemy-roster.md` and the Corvette's and Carrier's `ENEMY.md` name the counterplay.

### 2.13 Level 1 (t13)

All in `assault/scenes/levels/edelia/1/level_1_layout.tscn`. Normal must compile to exactly today's entries, cues and seeds.

- **Linked pair, Hard and Very Hard.** In `PlanetApproach/W19_62_0s` add, as the wave's **last child**, a `LayoutSpawn` named `JammedPair` with `turret_group/presets/jammed_pair.tscn`, `motion` OWN, the same curve point as the lone `JammingStructure` (world x 480) and `difficulty_mask` 12. Give the lone `JammingStructure` mask 3. So there is one tower at every difficulty, and it has two guns on Hard and Very Hard. (Owner question 1.)
- **Carrier** (`PlanetApproach/W20_65_0s/Carrier`): Easy loses the port `side_beam` cue at 8.7 s (mask 14). Very Hard gains one cue, last child of the Carrier, mask 8: `battery`, `side` port, `bursts` 1, at stop 0 + **6.7 s**. The starboard battery is firing then (cue at 5.9 s), so for a moment neither side is free. It cannot collide with the port battery's own cue at 0.5 s (over, cooldown included, by 6.6 s) or with the port beam at 8.7 s.
  - *Not a third side beam:* measured at every 0.1 s of the hold, no usable window exists. The two bands are empty of other ships only when the ship's own cued beam is already running (a second beam is refused): starboard at 1.9 to 2.0 s and from 8.7 s, port at 2.2 to 2.3 s and from 7.9 s. A beam after the port one would light when the hull is already leaving.
- **Heavy Gunship** (`CloudDescent/W19_62_0s/HeavyGunship`): Very Hard gains one cue, mask 8: `cannon` at stop 0 + **2.6 s**, between its two `battery` cues at 0.2 s and 4.3 s.
- Measured by flying both compiled routes with the player at view y 600: at Very Hard the Carrier's port gun adds four rounds at 7.1 to 7.5 s to a player at x 1180; the Gunship's cannon adds two shells at 3.3 and 3.7 s to a player at x 100 to 370, where at Normal x 370 is never shot at. All other shots are the same.
- A route ship is always Normal, so the Carrier's answering beam and the Gunship's vent trick never appear here; these cues are level 1's share.

**Known side effect, not a bug.** For about ten seconds after the pair appears its pulse ring (radius 280 px, only while the player is within 300 px of the turret) can reach the Carrier's hull and cost the parts it crosses 12 points. It goes on the play-check list.

**Existing rows that change on purpose, and their new rule.** These layout edits were made in a scratch copy: exactly these three assertions fail, and `test_layout_lint.gd` (71 rows), `test_level1_layout_play.gd`, `test_layout_compiler.gd` and `test_turret_group.gd` pass.
1. `test_difficulty_layouts.gd::test_level_1_is_lighter_on_easy_and_busier_on_hard_and_very_hard`, the assertion "Hard keeps everything Normal has": add one **named substitution**, a constant `LEVEL_1_SWAPPED := {"planet_approach/W19_62_0s/JammingStructure": "planet_approach/W19_62_0s/JammedPair"}` with its reason. Where the left copy is missing the right one must be there. Nothing else may be missing; it is not a general exemption. "Easy adds nothing" and "Very Hard keeps everything Hard has" stay as they are.
2. `test_level1_patterns.gd::test_no_other_ship_meets_a_lit_carrier_beam_at_any_difficulty`, the count of checked beam cues (2 everywhere today): a table, **Easy 1, Normal 2, Hard 2, Very Hard 2**.
3. The same file's `_ships_in_band()`, which accepts only a `JammingStructure` as a spawn without a route: accept a `TurretGroup` too, with a half size read from its slots, `max(|slot position|)` per axis plus the turret's hurtbox radius (60 + 28 = 88 px; `LayoutLint.hull_rect()` knows nothing of a group's members). Same drift, 60 px/s. With 88 px the pair is clear of every lit beam at all four difficulties. Any other root still fails the row.

**Test rows** (allotment 0.5 s): zero lint errors at all four difficulties against the unchanged `level_1_budget.tres`; one row that Normal's compiled entries, cues and seed positions are unchanged; `JammedPair` stands at the lone tower's point and is the last child of its wave (it has no route template, so it does not go into `LEVEL_1_ADDED`; give it its own check); one tower alive after 62 s at every difficulty and two turrets only at Hard and Very Hard; the two added cues are accepted, fire at least one round each with the player at x 1180 (Carrier) and x 370 (Gunship), view y 600, and end inside their ship's hold.

### 2.14 The two bosses in the both-modes table (t14)

`tests/helpers/mode_specs.gd` runs the `phases` specification (every rung of a ladder reached by damage, at least two aspects changing) for the Carrier and the Heavy Gunship only. The Space Fortress and the Dreadnought prove it in their own files.

- `phases` in a `SPECS` entry may be one dictionary (today) or an **array** of them; each may name its `driver`, the root method that returns the `BossPhaseDriver` (default `phase_driver`).
- Fortress: one entry. Its rungs are two batteries destroyed, both generators destroyed, then the core at the critical ratio; read the exact thresholds from `space_fortress.tscn` and its config.
- Dreadnought: two entries, `phase_driver` (hull) and `engine_driver` (engines), each from a fresh ship. Its destruction order is free, so damage only what the track listens to.
- Same parameters in Open Space and Assault; the specification must not read which harness it is in. Update `test_mode_compatibility.gd`'s header and `tests/README.md` → *Both modes*.

**Test rows** (allotment 0.4 s): the three new runs in both worlds, and one synthetic failure: a driver name that the root does not have is reported, not skipped.

### 2.15 Rerun the audit (t15)

**Rerun** the Phase 17 audit over what Phases 18 to 20 changed: for the Heavy Gunship, Carrier, Space Fortress, Dreadnought, Defense Turret, Jamming Structures, Swarm Drone, Missile Corvette, Support Ship and Bomber read the code against their `ENEMY.md`: combat verb, movement signature, the 17 checklist rows (IDEAS §43), light colours, size class, visible states, both-modes entry, difficulty paragraph. Correct what is wrong. A code defect found here goes to **Follow-ups**, not into this task. Run `test_enemy_docs.gd`, `test_sprite_readability.gd`, `test_state_light_sizes.gd`, `test_mode_compatibility.gd`, `test_difficulty_roster.gd` and report.

**Only the `ENEMY.md` files, two config comments and one test string.** `ENEMIES.md`, `CLAUDE.md`, the roster page and the architecture documents belong to the next task; list in your report what they must say.

**Stale text to fix here**
- *Known gaps* in `space_fortress/ENEMY.md` and `dreadnought/ENEMY.md`: warnings and root lights now done; "one more gun" at Hard: say it needs wider gun arcs and is not planned, instead of naming a phase. The same phrase in `carrier/ENEMY.md` near its line 151, together with its "enemies outside the group only" text on ring victims.
- Two config comments that call the critical core blink COMMIT (it is orange, VENTING).
- `test_difficulty_roster.gd`, the `EXEMPT` reason of `laser_emitter_config.gd`: "beam difficulty is Phase 20". This phase declines it; say "a fence post with no fields of its own; laser walls have no difficulty".

### 2.16 Bring the documents up to date (t16)

Start from the audit task's report. No code changes.

**Stale text to fix**
- `CLAUDE.md`: "enemy energy weapons (`EnergyHitScan`) never do" (they damage parts since Phase 19).
- `docs/enemy-roster.md`: the users of the Heavy Shell (also the Fortress and the Dreadnought), the thirteenth random encounter `carrier_missiles` (threat 21, never on Easy; `carrier_sniper`, threat 20, is still met there), the "Appears" column, the difficulty paragraph.
- The Phase 18 report says the Gunship's wall and the Carrier's stern gun are untuned. They inherit the gun mounts' tuning. Do not edit a closed dossier; `DECISIONS.md` already says it.

**`ENEMIES.md`** (`docs/ideas/cmufkkgmx0001o02y6bnf52bq/ENEMIES.md`): insert at the top `# Enemies — final roster (Phase 20)`: one table row per enemy scene directory (28) with its role, its folder link, where it appears and what it replaced, then the structures and hazards, then a link to `docs/enemy-roster.md` as the living page. Below it keep the whole old document under a heading that says it describes the game before the rework. No other text of it changes.

**Also** `turret_group/STRUCTURE.md`, `jamming_structure/ENEMY.md`, `docs/architecture/modules/global.md` (*Enemy difficulty*), `open_space.md`, `assault.md` and `CLAUDE.md`'s own Phase 20 lines, through the `updating-project-docs` skill. Keep additions to `CLAUDE.md` short.

### 2.17 Close the phase (t17)

Write `docs/epics-done/cmug352ue00egm52wcypbbwit/` (PRD.md, SOURCES.md, REPORT.md) as the `feature-workflow` skill describes, and append `## Phase 20 - as built (<date>)` to `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md`. This is the last phase, so REPORT.md also carries one **play-check list for the whole rework**: this phase's points (link lines readable? 2 s stun enough? are the Carrier's light, the boss battery lights and the core ring cue visible? is the answering beam fair? is a covered vent reachable? do two linked guns at Very Hard, which wait less than half as long between bursts as at Normal, leave room to breathe? does the level 1 pair's ring hurting the Carrier look odd? does Easy feel easy?) after the open lists of Phases 17 to 19. Final `scripts/gate-time.sh` and `scripts/check-test-leaks.sh` figures go into the report. No code changes.

## 3. Build sequence

1. **t1** test time.
2. **t2** the link, then **t3** hub and preset.
3. **t4** boss warnings, then **t5** the Carrier's light and the gate. Before any warning gets shorter.
4. **t6** three small bugs.
5. **t7** Carrier difficulty, then **t8** its Very Hard beam.
6. **t9** Heavy Gunship difficulty, then **t10** its Very Hard vent.
7. **t11** hazard tactics; **t12** the bait; **t14** both-modes entries.
8. **t13** level 1 (needs the preset from t3).
9. **t15** the audit, **t16** the documents, **t17** the close.

## 4. Test plan

Each design section holds its own rows and its share of the time (9.0 s together). Beyond them:
- **New files:** `test_jammer_link.gd` (t2), `test_escort_bait.gd` (t12). Everything else extends existing files.
- **Registry rules added:** `carrier_side_beam_leave`, `broadside_wall_leave`. Changed: `carrier_side_beam_fits_period`.
- **Must stay green and unedited:** `test_assault_determinism.gd`, `test_difficulty_identity.gd`, `test_turret_group.gd`, `test_sector_hub_patrol.gd`. `test_defense_turret.gd`: no existing row edited (2.11 adds rows to it).
- **Existing rows that change on purpose** are named in 2.5 (one), 2.9 (two), 2.12 (four and a table) and 2.13 (three).
- **Cannot be tested here:** whether lines, lights and the vent trick read on a screen.

## 5. Risks

| Risk | Answer |
|---|---|
| Tuning on top of unplayed numbers | Only opt-in fields; Normal is identical; the play-check list says what to look at |
| Linked turrets, Hard cooldowns and a locked ability bar at once (at Very Hard cooldown × 0.65 × 0.75 = 0.49, less than half of Normal's wait; Hard 0.7 × 0.8 = 0.56; beams and rings get only the link's share) | Easy's link is 0.9; the tower dies to basic fire; its death is a 2 s opening |
| A linked gun runs out of rounds | Pools sized for 0.65; a refused-shot row at Very Hard |
| The vent trick removes the best moment against the Gunship | Only with a wreck near; 1 s longer; coming close or flying round restores it |
| The answering beam feels like a cheat | Full 1.0 s warning, one per beam, never both sides at once |
| Level 1 gets crowded at 62 to 75 s (pair, Carrier, drones) | Hard and Very Hard only; the lint's density rule does not count structures, so it is on the play-check list |
| Easy flags remove behaviour and could leak into Normal | A Normal row beside every Easy row |
| Test time | t1 first; fallback ceiling 232 s |

## 6. Out of scope

| Item | Who handed it over | Why not |
|---|---|---|
| Difficulty of mines, bombs, laser walls, fences, hazards and beams other than the Carrier's | Phase 16 | Older than Phase 18; their timing fields are on the forbidden list and each needs its own fairness rules |
| Attack tokens, morale | 14, 16, 17 | New systems; nothing in this phase's scope asks for them |
| Switching a dark group back on | 8 | It would undo the reward for killing the reactor |
| A third weapon at once on Fortress and Dreadnought | 16, 18 | Needs wider gun arcs; the documents stop pointing at a phase |
| Fence posts and twin drones reading the setting instead of the mission's difficulty | 16 | No visible effect in level 1 |
| Dreadnought U-turns beside a well; farming a boss with a well | 19 | Balance questions for the first play-test |
| Drones that screen their Carrier show no light | this audit (A12) | On purpose: they are not attacking |
| Torpedoes and bombs flying through wrecks | 19 | Recorded there as a gap; not integration work |
| Broken scene paths in the intro, Voeter K05M and Fortuna | 17 | Not enemy work; owner question 5 |

## 7. What changed after the first review

The design, the scope and the five owner questions are the same. Every fix that touches code was tried in a scratch copy.

| # | Finding | Answer |
|---|---|---|
| 1 | Level 1 edits break three rows | 2.13 names the three and gives each its new rule. The extra Very Hard side beam is dropped: measured, no free window exists. The fallback `battery` cue has an exact time now, and so has the Gunship's `cannon` cue |
| 2 | "Clock to 0" gives the wrong beam | 2.8 rewritten: a remembered side, the ordinary clock untouched, a table of measured cases, rows for "crosses and returns" and for the EMP |
| 3 | Core ring without its cue after an EMP | 2.4: lifted to 0.5 s on an EMP and while not engaged; EMP rows added |
| 4 | Wrong light rows named | 2.5 names the one that breaks and lists the five files that must not |
| 5 | Two encounter rows missing | 2.12 names all four with 13.25 and `0.5 / 9.0`, and `PH14_TABLE` |
| 6 | "Every other Carrier encounter is refused on Easy" | Corrected in 2.12 and 2.16: `carrier_sniper` is accepted |
| 7 | Rocket refusal counter exists | 2.2 uses `rockets_refused` |
| 8 | 0.56 is Hard's figure | Section 5 and the play-check list in 2.17: 0.49 |
| 9 | 232 s fallback reached only one task | Moved to *For every task*; 2.1 now shows the tighter GUT figures |
| 10 | Audit task too large | Split: 2.15 audit (t15), 2.16 documents (t16), 2.17 close (t17); the stale reason in `test_difficulty_roster.gd` added |
| 11 | The pair's ring can hurt the Carrier | Named in 2.13 and on the play-check list |
| 12 | Extra vent second after giving up cover | 2.10: decided once at the claim, stays; asserted |
| 13 | `test_defense_turret.gd` "unedited" | "No existing row edited" in 2.2 and section 4 |

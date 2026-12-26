VERDICT: CHANGES_REQUESTED

The scope, structure and nearly every claim about the code hold up. Seven blocking findings remain. Each is a local change to one section and none needs a redesign. **Measured** marks a probe run in a `/tmp` copy, using the project's own `Steering`, `EnemyRocket`, `Wreck` and `Carrier` code.

## Findings

### 1. blocking - t7, t8 - The avoidance numbers do not keep the hulls clear of a wreck
Checked: `global/enemy_ai/steering.gd` `context_avoid()`; `enemy_mover.gd` `_avoid()`; plan sections 2.7 and 2.8.

A wreck's danger is `0.6 x skirt`, and at avoidance 0.7 everything under 0.3 is ignored. The ship therefore reacts only in the inner half of margin + lookahead. The "margin" is never kept, although the plan sizes it to the hull.

**Measured**, flying at a wreck of r 40 or 65, 0 to 30 px off the line. Clearance is from the hull centre to the wreck's edge:

| Ship | Plan's values | Worst clearance | Needed |
|---|---|---|---|
| Carrier | 0.7 / 140 | **-14 px** (3.6 px at r 40, head on) | at least 88 (half width) |
| Fortress | 0.7 / 190 | **-16 px** (-2 px at r 40, head on) | at least 176 (radius) |
| Dreadnought | 0.7 / 120, 4 s lookahead | **22 px** (36 px at r 40, head on), 8 px at the hub well | at least 80, the plan's own row |

So "Carrier and Fortress steer round a wreck and keep the margin" (2.7) and "at least radius + 80 px" (2.8) both fail with the shipped values. An implementer must then weaken the row or invent numbers.

**Fix:** change the values and state the clearance each row asserts. These passed the probe over r 25 / 40 / 45 / 65 at offsets 0 / 5 / 30 / 80:

| Ship | Values | Worst clearance |
|---|---|---|
| Carrier | 1.0 / 140 | 118 px |
| Carrier (alternative) | 0.9 / 190 | 91 px, or 76 px at the `screen` rung's half speed |
| Fortress | 1.0 / 190 | 204 px |
| Dreadnought | 0.8 / 140, 4 s | 88 px at a wreck, 114 px at the well |

Replace "keep the margin" with a number. Correct the "Why 0.7" paragraph and the avoidance line in `DECISIONS.md` Phase 19.

### 2. blocking - t8 - `avoid_by_heading` as described erases the memory that picks a side
Checked: `enemy_mover.gd` `step()`, `else: _avoid_prev = Vector2.ZERO`.

`steer_clear()` reuses `_avoid()`, which needs `_avoid_prev` from the last tick. When `step()` "skips its avoidance stage" it takes the branch that clears `_avoid_prev`, every tick.

**Measured** with the previous heading lost: the Dreadnought flips its wanted side 54 times and flies straight through the wreck (clearance -40 px, the same as no avoidance). Raising avoidance to 0.9 does not help (still -40 px).

**Fix:** say that with `avoid_by_heading` true, `step()` leaves `_avoid_prev` alone and only `steer_clear()` writes it. Also have `steer_clear()` clear it when hazards are gone. Add a head-on row that asserts the wanted side never flips.

The "bit-identical without a hazard" row has a related trap. The ship's own exhaust makes `Hazards.count() > 0` wherever a `HazardContainer` exists. Replace `desired` only when `_avoid()` actually changed it, not with a re-normalised copy.

### 3. blocking - t5 - The curving rule as written hits small wrecks
Checked: plan 2.5 steps 2, 3 and 5; `line_of_sight.gd` `first_blocker()` (a zero-width ray); `enemy_rocket.gd` `_steer()`.

Step 3 returns to the target the moment the centre line is clear. A tangent line has no room for the rocket's own 6-7 px body, so the rocket turns back into the edge.

**Measured** in real physics, with steps 1-5 as written, ten launches per case, player 350 px behind the wreck:

| Kind, launch distance to the wreck | r 25 | r 40 | r 80 |
|---|---|---|---|
| Pursuit, 350 / 500 px | 2 / **0** past | 8 / 4 | 10 / 10 |
| Cluster, 350 / 500 px | 4 / 2 | 10 / 6 | 10 / 10 |
| Warhead, 350 / 500 px | 2 / **0** | 8 / 4 | 10 / 10 |

The acceptance is 9 of 10 per kind at all three radii.

With one change I measured 10 of 10 at r 40 and r 80 and 8 of 10 at r 25: keep the current blocker until the segment `from -> goal` passes its centre by at least radius + `body_radius` + 12. I attribute the last two at r 25 to launches 30 px off the line, which the thin ray never sees but the body clips.

**Fix:** put both parts in 2.5:
- release a blocker only at that clearance;
- detect with the body's width (two parallel rays at +/-(`body_radius` + a few px), or a shape cast), not one centre ray.

Add a grazing launch to the rows.

### 4. blocking - t5 - A blocked line turns the Dreadnought's fan into five homing rockets
Checked: `missile_fan_mount.tscn` (the `RocketBatteryMount` script, `pursuit_chance = 0.0`, `fan_count = 5`); `dreadnought.gd` (no `rockets_pass_through()`; only the Carrier and Heavy Gunship have one); the Dreadnought's `ENEMY.md` lines 193-217.

"Launchers pick a kind that can arrive" applies to `pick_kind()` in general, and the fan shares it. A fan that is Dumb by design becomes five Pursuit rockets whenever a wreck is in the way. The Dreadnought's recorded own-fire rule relies on Dumb rockets that arm beyond the hull and never turn, and its turn-taking was reasoned from their 4 s life (Pursuit is 6 s). Phase 18 added the pass-through for the ships whose steering rockets hit them.

**Fix:** swap Dumb to Pursuit only when `pursuit_chance > 0`. The fan stays Dumb. Add a row that a blocked fan is still five Dumb rockets.

### 5. blocking - t13 - The Dreadnought would treat its own exhaust as the danger to herd you towards
Checked: `engine_wake.tscn` (`stress_damage` 5 every 0.5 s); `hazard_field.gd` line 215 (so `damage_per_second` is 10); `wake_trail.gd` (a puff every 48 px); `dreadnought_config.tres` `wake_max_live` 40.

`Hazards.dangers_around()` keeps every info with `damage_per_second > 0`. The ship's own puffs qualify for most of their life and are often the nearest danger within 900 px of the player. `_update_side()` would then follow its own wake in every hub fight. Another Carrier's or Dreadnought's exhaust would count too, for this ship and for the Fortress's station points.

**Fix:** exclude `kind == &"engine_wake"` in `dangers_around()`, and drop any info whose `exempt_group` the asking ship is in, as `_avoid()` does. Add a control row: a flying Dreadnought with a `HazardContainer` and no other hazard makes exactly today's choices.

### 6. blocking - t15 - The drone screen leaves the line to the Carrier open
Checked: `carrier_config.gd` `launch_count` 2 and `assault_launch_count` 2; `swarm_drone.tscn` hurtbox r 13; `bullet.tscn` (half width about 2.4 px); `carrier.tscn` `Dorsal`; `enemy_rocket.gd` and `hitbox_component.gd` `spares()`.

- **The gap.** Two drones "80 px apart across the line" stand at +/-40 px and cover 27 to 53 px on each side. A bullet along the line passes between them, so the row "a bullet fired along the line hits a drone" cannot pass.
- **The Carrier's own missiles.** Once a drone is on the line, it is in their way. From `core_exposed` the bank fires along that line, arms about 186 px out, and an enemy rocket hits enemy ships (18 damage against 30 HP). `exempt_host` spares only nodes under the hull, and escorts live in a sibling container. The emergency deployment launches drones at the same moment the bank is armed.
- **The 1.5 s bound** holds only when the launching hangar faces the player. From the far side the drone starts about 230 px out and has about 460 px to fly at 220 px/s.

**Fix:**
- Fill the line first (offsets 0, then +h, -h), with h small enough that neighbours leave no bullet-wide hole near the line, about 28 px.
- Give the guard order only while the bank is not armed (`CarrierBrain.weapon_armed(&"dorsal")` false), and say so.
- State which side the timing row launches from, or give a second bound for the far side.

### 7. blocking - t7 - A Carrier with both engines is trapped by a well when the player is close
Checked: `carrier_brain.gd` `_tick_screen()` and `_set_cruise_speed()`.

The brace covers SCREEN only "inside its range band". With the player nearer than 600 px, the normal way to attack it, the brain takes the `arrive()` branch. In the opening `screen` rung that is capped at 35 px/s against a 53 px/s drift.

**Measured** on the real Carrier with the plan's values, player at 450 px, both engines alive: started 100 or 120 px from the centre it ends within 0.2 px of the well's centre and stays there. Engines, guns and an open hangar then lose 10 HP per second. This contradicts "whole engines climb out" (2.7) and "its engines beat the pull unless crippled" (section 5).

**Fix:** in every Open Space phase outside the ram, when the pull is not zero, lift the half-speed cap. While the hull is inside the field, let the push against the pull replace the range correction. Add a row with the player at 450 px in the `screen` rung.

### 8. minor - t10 - Two loose ends of the ghost
- `wreck.gd` `_refresh_info()` writes `line_of_sight_blocker = blocks_los`. It must follow `blocks_line_of_sight()`, or the Sniper, the Fighter and t14 will claim a ghost as cover.
- `test_every_wreck_scene_is_cover_and_never_an_enemy` (`test_wreck.gd:606`) reads layer, sight, 200 / 800 HP and 40 s life at birth. Capital pieces are ghosts at birth with 500 HP and 45 s, so the row needs a branch: tick once clear, then check.

### 9. minor - t2 - Say that the first `line_clear()` call casts
"The cache starts true" plus "refreshes after 12 ticks" allows a wrong answer at the start of a fight. Start it stale. Note too that the wanted-telegraph test uses last tick's aim, so one tick of telegraph may show before it is withdrawn. The rows should assert "no round", not "no telegraph".

### 10. minor - t4, t5 - `pick_kind()` has no player position
It takes no argument, `_aim_point` is a lead point, and tests call it directly. Name the source: `TargetInfo.player(get_tree())`, as `MissileCorvetteBrain._roll_kind()` does. The rows also need the "outside a physics frame counts as clear" rule stated for the launcher check.

### 11. minor - t5 - The rows cost more than 2.5 s if run one after another
**Measured:** about 0.12 s per launch at 16x. Three kinds x three radii x ten launches x two modes is about 21 s. Say that launches run together, on different bearings round one player.

### 12. minor - t14 - The boost row can contradict the reach rule
A cover point up to 438 px away is allowed, but the boost covers 378 px, so "ends the boost within 40 px" fails near the limit. Test it with a point inside 378 px, or measure after the missile window.

### 13. minor - `planSections`
- t12 should also list **2.10**: it relies on ghost, solid, `spawned` and retiring, which are defined there.
- t8 should also list **2.7**: the reason for its avoidance value is only there.

## What I checked and found correct
- **Drift arithmetic.** `pull x (1 - resistance) / 1.98` with the well at 520 / core 90 / radius 420 gives 105, 53, 39 and 13 px/s. Whole engines (70) and one engine (56) beat 53; none (28) does not from 150 px.
- **Reach on big hulls.** `Hazards.pulse_damage()` and `EmpPulse.emit()` test the centre, and the three armoured hulls refuse the hit. A placed mine triggers on the hurtbox shape. `exempt_group` is checked before distance, so that promise can hold.
- **Guns.** All four brains and the Defense Turret cast one ray from the centre. Route actions tick the same mounts, so keeping the check out of `tick()` is right. The host RID exclusion is needed and present in the design.
- **Boss deaths.** The Fortress and Dreadnought override `_on_health_changed()` and end in `_finish_death()`, also with a duration of 0. The Gunship and Carrier reach `_maybe_leave_wreck()`. Level 1 and the hub both have a `HazardContainer`.
- **Wreck geometry.** Gaps of 70, 70 and 95 px. Nine pieces. The alive cap can count groups without changing single wrecks.
- **Ghost against the armoured three.** Their bodies are on layer 0, so a ghost does not see them. The crusher covers that case.
- **Support Ship.** The line is already computed once per supporting tick, and an unfed shield lapses and clears itself.
- **`LowHealthSmoke`.** `setup()` only connects, so the manual first update is needed, as the plan says.
- **Hub placement.** The well clears the Dreadnought by 120 px and the twin pair by 266. The derelict clears the fighters by 154 and the Sniper by 270 (the plan says 150 for the Sniper; harmless). The Gunship's ring clears them by 180 and 139. Triggers and pickups are more than 1,400 px away.
- **Pinned tests.** The lines named in 2.7, 2.8 and 2.11 exist and hold today's values. The time allotments sum to 18.1 s.
- **Scope.** Every item of the epic text is delivered or declined with a reason. I did not re-open the web sources; the research states which pages it could not read.

## Per task

| Task | Sections | Complexity | Dependencies |
|---|---|---|---|
| t1 | ok | ok; has a stated way out if 207 s is not reached | ok |
| t2 | ok (finding 9) | ok | ok |
| t3 | ok | ok | ok |
| t4 | ok (finding 10) | ok | ok |
| t5 | ok once 3 and 4 are fixed | ok | ok |
| t6 | ok | ok | ok; creates `test_heavy_hazards.gd` before t7 and t12 |
| t7 | ok once 1 and 7 are fixed | ok | ok |
| t8 | add 2.7; fix 1 and 2 | ok | ok |
| t9 | ok | ok | ok |
| t10 | ok (finding 8) | upper end of medium | ok |
| t11 | ok | ok | ok |
| t12 | add 2.10 | ok | ok |
| t13 | ok once 5 is fixed | ok | ok |
| t14 | ok (finding 12) | ok | ok |
| t15 | ok once 6 is fixed | ok | ok |
| t16 | ok | ok | ok |
| t17 | ok | ok | ok |
| t18 | ok | ok | ok |
| t19 | ok | ok | ok |

## Round 2
VERDICT: APPROVED

All thirteen findings of round 1 are resolved in the text an implementer gets. I found six new points. None is blocking. Implementers do not see this file, so please copy at least N1 and N2 into sections 2.15 and 2.13 before those tasks start.

**How I checked.** I built sections 2.2, 2.5 (the detour), 2.7, 2.8, 2.14 and 2.15 as written, plus the Dreadnought part of 2.13, in a `/tmp` copy of the game and flew the real ships and rockets. I ran the whole test suite on that copy twice: 4495 of 4500 tests pass. All five failures are pins of the old hazard values, which the plan changes on purpose. **Measured** marks a result from this copy. **Read** marks a check of the text or code only.

### Round 1 findings

| # | Status | Evidence |
|---|---|---|
| 1 | resolved | Measured. Worst clearance: Carrier 119 px (row: 100), Dreadnought 120 px at wrecks and 133 px at the well over 10 offsets (row: 105). I did not re-measure the Fortress's 204 px; round 1 found the same number. Tests assert numbers. DECISIONS agrees. |
| 2 | resolved | Measured. The wanted side never flips in 30 runs, head on included, and the velocity stays on the nose (0.00 degrees). `_avoid()` returns the request itself when only exempt puffs are near, so "replace only when changed" keeps the path identical (read). |
| 3 | resolved | Measured in real physics. All Pursuit, Cluster and Warhead rockets pass at r 25 / 40 / 80, from 350 and 500 px, at offsets from -60 to +60 px. Hugging the wreck still works: 0 of 15 pass. |
| 4 | resolved | Read. The swap needs `pursuit_chance > 0`, and there is a row for the fan. The Carrier's bank does have a Dumb pool, so the jammer rule works there too. |
| 5 | resolved | Read. Exhaust and exempt fields are left out, with a control row. |
| 6 | resolved | Measured. The first drone is on the line; arrival 1.2 s near side, 3.3 s far side. The bank rule and the Assault rule are stated. See N1 for a new gap. |
| 7 | resolved | Measured. With the player at 450, 700 and 1200 px on three sides: out in 8.9 s with two engines and 12.8 s with one. With none it stays in the centre. |
| 8 | resolved | Read. The info follows `blocks_line_of_sight()`, and the sweep row gets a branch. |
| 9 | resolved | Read, and the suite is green with per-gun rays in all five brains. |
| 10 | resolved | Read. The source of the player position and the "clear outside a physics frame" rule are both named. |
| 11 | resolved | Measured. Rings are cheap: 21 rings, 7.5 s in total. |
| 12 | resolved | Measured. From 100 to 300 px the Gunship is within 10 px of its point 1.6 s after the boost starts, in both modes. The old "distance / speed" boost misses by 230 to 299 px. |
| 13 | resolved | `tasks.json` lists 2.10 for t12 and 2.7 for t8. All headings exist. |

### New findings

**N1. minor, but fix it first - t15 - section 2.15 - The guard ends after 2 ticks at the hub's own Carrier**
Checked: `swarm_drone_brain.gd` `_tick_anchor_idle()`; `anchor_idle.gd` `update()`; `encounter_catalog.gd` `_ambient()` and `tether_for()`. Measured in the real `sector_hub.tscn`.
- The hub Carrier's group has `track_grace` 0. Its normal distance to the player is 600 to 950 px, and a drone's lose radius is 620.
- On the first tick `AnchorIdle` answers RETURNING, before the brain has set `hold_combat`. One tick later the drone is inside its home radius, because its home is the Carrier, so the answer is IDLE. The text only says to ignore RETURNING, so the drone leaves GUARD.
- **Measured** with the player at 775 px: GUARD lasts 2 ticks, then IDLE. With a grace of 2 s (dynamic groups) it lasts the full 6 s.
- Why it is not blocking: the plan's own tether row fails with a default `EncounterTether`, so the implementer will see it. But a tether with a grace hides it, and the obvious repair (ignore IDLE too) leaves the state latched: in the isolated run the drones then went home instead of attacking.

**Fix**, measured in the hub (6 s of guard, then an attack):
- Set `hold_combat = true` **before** `_tick_anchor_idle()` as well as after it, whenever the phase is GUARD.
- Add "the Carrier is in SCREEN" to `guard_wanted()`. Without it, once the guard really holds, `test_a_dead_hangars_mouth_is_never_used` in `test_idle_escort.gd` fails: an idle Carrier's drones guard against a player far away. With it, that file, `test_carrier_hangars.gd` and `test_emergent_strike_group.gd` pass unedited.
- Say that the tether row uses `track_grace` 0 with the Carrier as `idle_host`, and add: after the guard, with the player at 775 px, the drone attacks.

**N2. minor - t13 - section 2.13 - Herding makes the Dreadnought turn round about every 10 s and halves its broadsides**
Checked: `dreadnought_brain.gd` `_update_side()`, `_circle_desired()`, `_tick_weapons()`. Measured, 3 runs of 90 s with a well 600 px from the player.
- The ship cannot stop at the point opposite the danger. When it is 20 degrees past it, the shorter way is back, so it makes a U-turn of about 9 s at 0.35 rad/s. Its broadsides do not fire above 0.3 rad/s.
- The herding itself works: 76 to 92 % of the time on the far side, against 23 to 29 % today.

| Player | Broadside rounds today | With the 20 degree rule | With 90 degrees |
|---|---|---|---|
| still | 126 | 121 | 213 |
| moving slowly side to side | 126 | 61 | 121 |
| wandering | 113 | 54 | 77 |

**Fix:** change "within 20 degrees" to "within 90 degrees". It still spends 41 to 48 % of its time on the far side and keeps most of its fire. Or keep 20 and name the cost in 2.13 and on the play-check list.

**N3. minor - t7 - section 2.7 - The list of tests edited on purpose is not exact**
Checked (measured by the suite run, and read).
- `test_space_fortress.gd:727` pins `wreck_chance`, not the hazard values. It belongs to t11. No row there pins the Fortress's hazard values.
- `test_enemy_dual_mode.gd:1498` pins the Carrier's 0.5 avoidance and is not named.

**Fix:** move the first to 2.11 and add the second to 2.7.

**N4. minor - t7, t12 - sections 2.7 and 2.12 - The later crusher can empty an earlier control row**
Read. The Fortress row puts a wreck's edge 100 px from the station point, which is inside the hull (radius 176). Once t12 exists, a wreck made with `spawn_into()` is crushed there, and the control "avoidance left on does not settle" loses its wreck.
**Fix:** say that this row uses a placed structure (`Wreck.spawned` false), which the Fortress never crushes.

**N5. minor - t15 - section 2.15 - With the player closer than about 510 px there is almost no screen**
Measured in the hub with the player at 500 px: the launch boost carries the drones to about 310 px from the Carrier, so they come within 200 px of the player and stop guarding after 0.7 s. That is inside the Carrier's band minimum, so it is acceptable.
**Fix:** one sentence in 2.15, so that nobody writes a row there.

**N6. minor - t8 - section 2.8 - The 55 px row for the listing ship holds only for a wreck exactly on its curve**
Measured: 63 to 69 px on the curve, but 18 to 35 px with the wreck 60 px to one side. The plan's row places it on the curve, so it passes.
**Fix:** add "no offsets" to that row.

### What I checked and found correct
- **Who writes the mover's hazard fields.** Only `BaseEnemy._ready()` and `CarrierBrain._apply_limits()` do. A route ship never steps its mover. The single-writer plan for the Carrier covers all its phases.
- **The 250 px rule.** The Fortress settles within 2 px with a wreck 20, 100 or 240 px away on four bearings. The Carrier's SCREEN has no such rule and needs none: it came to rest in all six wreck layouts at the leash circle.
- **Phase 18 promises.** `test_carrier_ram.gd`, `test_carrier_phases.gd`, `test_carrier_density.gd` and the Assault crossing rows pass with the new values. Not run: an armed ram inside a well. With resistance 1.0 the pull is zero, so I expect the plan's row to pass.
- **Unedited rows.** The dodge rows, small-ship hazard rows, `test_defense_turret.gd`, the determinism gate and the §42 replay stay green on the prototype.
- **Hub placement.** With the well and the derelict added at the given points, all hub, encounter and spawn-placement tests pass. The derelict has r 45, large enough for the Gunship's cover rule.
- **Consistency.** Plan, `tasks.json` and DECISIONS Phase 19 agree on every number I compared. The time allotments sum to 18.1 s. My full run took 216.4 s, the same as the plan's 216.5 s.
- **Scope.** Every scope item of the epic is delivered, or declined with a reason. Nothing builds into Phase 20.

### Not verified
- Sections 2.3, 2.4, 2.6, 2.9 to 2.12, 2.17 and 2.18, the launcher's Dumb to Pursuit swap and the Fortress's choice of station (2.13) were read, not built.
- Whether t1 reaches 207 s. The task has a stated way out.
- How any of it feels, and how the art looks.

### Per task

| Task | Sections | Complexity | Dependencies |
|---|---|---|---|
| t1 | ok | ok | ok |
| t2 | ok | ok | ok |
| t3 | ok | ok | ok |
| t4 | ok | ok | ok |
| t5 | ok | ok | ok |
| t6 | ok | ok | ok |
| t7 | ok (N3, N4) | ok | ok |
| t8 | ok (N6) | ok | ok |
| t9 | ok | ok | ok |
| t10 | ok | upper end of medium | ok |
| t11 | ok (N3) | ok | ok |
| t12 | ok (N4) | ok | ok |
| t13 | ok (N2) | ok | ok |
| t14 | ok | ok | ok |
| t15 | ok (N1, N5) | ok | ok |
| t16 | ok | ok | ok |
| t17 | ok | ok | ok |
| t18 | ok | ok | ok |
| t19 | ok | ok | ok |

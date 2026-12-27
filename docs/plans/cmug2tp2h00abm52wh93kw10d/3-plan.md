# Phase 19: hazards, line of sight and wrecks for the heavy ships and bosses

## Summary for the owner

**What changes for you as the player.** The Heavy Gunship, Carrier, Space Fortress and Dreadnought stop ignoring the battlefield and steer round wrecks and wells. A gravity well drags them, less the heavier they are. Mines, wells and exploding wrecks damage them, one part at a time, and an EMP works when it reaches the hull's edge. Each gun holds fire when a wreck is in its own way. Guided missiles bend around wrecks, but not if you hug the wreck or they are launched right in front of it. A dead capital ship can break into large pieces that you can hide behind.

**What gets built.** One hazard trick per ship: the Gunship boosts behind a wreck, the Carrier's drones shield it from you until its core opens, the Fortress keeps danger zones between itself and you, and the Dreadnought drives you towards one. A Support Ship needs a clear line to shield an ally. The hub gets a gravity well and a wreck near the Heavy Gunship. New art is only nine wreck pieces.

**Left out.** Enemy hulls blocking sight, wreckage of turrets and jammers, ships on fixed level routes reacting to hazards, and difficulty settings for any of this (next phase). In level 1 the Gunships and Carrier fly fixed routes, so there you will only see the damage, EMP, wreck and missile changes.

**Main risks.** Wrecks appearing on top of you after a kill: they stay ghostly until you are clear. Bosses being farmed with a well: one part per pulse, and they steer away. Nothing has been play-tested, so every number is a first guess.

**Choices for you, with the default I took:**
1. No turret in the game shoots at a Carrier. Should its drones screen it from you instead? *Default: yes.*
2. How often should capital ships leave a wreck? *Default: bosses always, Carrier 75 %, Heavy Gunship 50 %.*
3. Should guided missiles bend around wrecks? *Default: yes, except when you are close behind the wreck. Plain rockets still hit it.*
4. Should wells, mines and blasts damage a Carrier's or boss's parts? *Default: yes, one part per pulse.*
5. May the hub get a well and a wreck near the Heavy Gunship? *Default: yes.*
6. Should enemy lasers also damage the parts of big ships? *Default: yes; it is the first thing to cut.*
7. Should ordinary ships smoke when nearly dead? Earlier phases left this here, and it needs no new art. *Default: yes; the second thing to cut.*

## For every task

"The four" = Heavy Gunship, Carrier, Space Fortress, Dreadnought (`assault/scenes/enemies/{heavy_gunship,carrier,space_fortress,dreadnought}/`). "The three armoured" = the last three.

**Decisions shared by the phase**
- **Opt-in only.** Every shared change (`Hazards`, `EmpPulse`, `EnemyMover`, `EnemyRocket`, `Wreck`, `EnergyHitScan`) asks a duck-typed question or reads an export whose default is today's behaviour. A world with no hazard, wreck or asteroid stays bit-identical. Never edit a small-ship hazard row, a rocket dodge row, a hub seed row or `test_assault_determinism.gd` to get green.
- **A hazard never writes a ship's motion.** `EnemyMover` is the only writer of velocity and rotation. "Is it stopped" reads `mover.own_velocity()`.
- **A route ship feels no pull, sight or avoidance rule.** Its `RouteFollower` is the only motion writer and its cues always fire. Damage, EMP, wrecks and projectile rules do reach it. Route actions draw no random numbers.
- **New names:** `TurretMount.line_clear(target)`; `CoverDetour` (`global/enemy_ai/cover_detour.gd`); `HullReach` (`global/hazards/hull_reach.gd`); duck types `hazard_hurt_box(at, radius) -> HurtBox` and `hull_gap(at) -> float` on the four; `EnemyMover.steer_clear(desired, lookahead)` / `avoid_by_heading`; `Hazards.dangers_around(pos, reach, asker)`; `ShipConfig.capital_wreck`; `Wreck.solid_once_clear`, `Wreck.piece_group`, `Wreck.crush()`; `WreckScenes.spawn_capital()`; `HullCrusher` (`global/components/hull_crusher.gd`); `SwarmDroneBrain.Phase.GUARD`; `Carrier.guard_wanted()` / `guard_index(child)`.
- **Hazard behaviour is not a boss phase.** Nothing here adds a key or entry to `phase_snapshot()`.
- **Direct emits bypass bubbles.** `Hazards.pulse_damage` and enemy beams emit `received_damage` themselves, so an `EnemyShield` does not absorb them. This is the existing rule and stays.
- **Random numbers:** no new draw on a brain's `rng` except the existing wreck roll. A wreck roll still draws nothing without a `HazardContainer`.
- **Enums and state colours are append-only.** No new state colour is added.
- **Difficulty:** tag nothing. Phase 20 owns the difficulty of every new number.
- **Config:** tunables go in the ship's flat `*_config.gd` / `.tres`; never write to a `load()`ed resource. A changed value also changes the test row that pins it, on purpose, in the same task.

**Conventions that bite**
- Line of sight is cast on the physics step only (`Engine.is_in_physics_frame()`); a hand-ticked row counts the line as clear.
- Clock rule: a countdown is over at `<= 1e-6`. Clocks accumulate `delta`; never a `Timer`.
- `Hazards.count() > 0` is asked before any hazard query. A boss's own exhaust puffs count too, so "no hazard" rows must also hold with only the ship's own exhaust around.
- The player's position comes from `TargetInfo.player(get_tree())`.
- A hand-ticked ship that may touch another body gets `collision_mask = 0` (the broadphase is stale between hand ticks).
- Runtime hazards spawn deferred through `spawn_into()` into group `hazard_container`.
- No hand-typed `uid://`. New scenes reference by path.
- Hand-ticked rows with a boost start with `await _fresh_idle_delta()` (copy the helper from `tests/integration/test_heavy_gunship.gd`).

**Tests**
- Behaviour rows run in both harnesses (`tests/helpers/enemy_ai_harness.gd`) with the same parameters; only the movement constraint differs. A rule that is deliberately off in Assault gets an Assault row saying so.
- Shared file for ship-against-hazard rows: `tests/integration/test_heavy_hazards.gd`, table-driven over the four. The first task that needs it creates it; later ones add rows. Spawn the Dreadnought through `tests/helpers/dreadnought_fixture.gd`.
- Every row has a control that can fail (no hazard, no blocker, or the old rule).
- Physics rows run on the 16x clock (`_scale_clock()` / `_restore_clock()`), hand-ticked rows otherwise.
- **GUT time:** 216.5 s before this phase; ceiling 225 s. Run `scripts/gate-time.sh` before and after and report both. Your allotment is in your section. Over it: share a replay or hand-tick; never drop an assertion. Whole gate output stays under 1 MiB.

**Before finishing:** `bash /agent/verify.sh`; the `updating-project-docs` skill if structure changed; the ship's `ENEMY.md` checklist rows and *Known gaps*, and its row in `docs/enemy-roster.md` when a cue, distance, movement or state changed; departures from this plan appended to `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` under Phase 19.

## 1. Problem and scope

### 1.1 What the player meets today

Big ships ignore the battlefield. Three of the four take nothing from a well, a mine or an exploding wreck, because their hull refuses damage and distance is measured to their centre. A mine beside the Dreadnought's bow is 224 px from that centre. The Carrier and Fortress do not move in a well at all. Every gun asks whether the hull's *centre* sees the player, so shots leave guns that are blocked and are held back from guns that are not. Rockets that are supposed to fly past cover hit it. A destroyed capital ship vanishes.

### 1.2 Scope changes against the epic text

| Epic text | Finding | What this plan does |
|---|---|---|
| Heavy ships get hazard profiles | The fields exist; Gunship and Dreadnought already drift | New values for two ships, avoidance that knows the hull's size |
| Mines, gravity, jammers, EMP by the same rules | Pull and slow work; damage and EMP mostly miss | A shared rule change |
| Boss turrets hold fire when blocked | Built, from the hull centre | Move the check to each gun |
| Corvette fires because missiles curve | It fires; they do not curve | Make guided missiles curve |
| Support Ship needs sight | Repair does; the shield does not | Shield only |
| Sniper holds fire | Done in Phases 4 and 6 | Nothing |
| Carrier puts escorts between itself and hostile turrets | No turret is hostile to a Carrier | Re-read as: between itself and the player |
| Capital wrecks | Nothing built | Built |

Hand-overs taken from earlier phases: enemy beams and rings against parts (Phases 10, 18) and a damaged look for plain hulls (Phases 17, 18). Declined, with reasons, in section 6.

### 1.3 Requirements coverage

| Requirement (`ENEMIES_OPEN_SPACE_REWORK_IDEAS.md`) | Delivered by |
|---|---|
| §3.2.5 hazards affect enemies by their physical rules unless the profile resists | t6, t7, t8 |
| §6.7 heavy enemies partially resist; "actually dragged inward"; staying close causes damage | t7 (pull), t6 (damage) |
| §18.6 avoidance is intentional; a dreadnought partially resists | t7, t8 |
| §18.6 hazards as tactical tools | t13 (Fortress, Dreadnought), t14 (Gunship) |
| §18.6 carriers position escorts between themselves and turrets | t15, re-read as the player (owner question 1) |
| §6.6 enemies respect the jammer | t4 |
| §6.9 mines | t6 (blast and EMP), t7 / t8 (steering round them) |
| §11.4 EMP Pulse, Gravity Field | t6 (EMP reach), t7 (slow and pull) |
| §6.8 temporary obstacle around a destroyed capital ship | t9, t10, t11 |
| §28 boss turrets hold fire when blocked | t2 |
| §28 missile ship fires because its missiles curve | t5 |
| §28 support ship needs line of sight | t3 |
| §28 sniper | Done in Phase 4 |
| §21–23 art for the capital wrecks only | t9 |
| §40 deterministic tests in both harnesses | every task; shared file `test_heavy_hazards.gd` |
| §18.6 wrecks and hazards, seen in play | t16 |
| §6.10 a beam damages anything on its line, enemies included | t17 (parts; hulls were done in Phase 8) |

`ENEMIES.md` describes the game before Phase 1 and adds no requirement here.

## 2. Design

### 2.1 Test time first (t1)

GUT is at 216.5 s (measured for this plan, 4500 tests), the project limit is 240 s and this phase's ceiling is 225 s. The other tasks may spend about 18 s, so this task brings GUT to **207 s or less** first.

Where the time is: `test_fighter_squad.gd` 36.1 s (one hand-ticked sweep of 168 layouts, CPU-bound), then nothing above 6.7 s. Files still on the 8x clock: `test_wreck_spawning.gd` (4.4 s), `test_emp_blast_module.gd`, `test_enemy_emp.gd`, `test_jamming_structure.gd`, `test_laser_fence.gd`, `test_seeking_ordnance.gd`.

Means, all from `tests/README.md` → *Gate time*:
1. 8x → 16x for the files above where they are paced by ticks. Keep 8x on a row with a tolerance tighter than one 16x idle frame.
2. Rule 2 (compute a shared replay once) for the slowest Carrier and Gunship files.
3. Rule 4 (a bit-identical production speed-up with both proofs) on the fighter tick, only if 1 and 2 fall short.

Never lower a tick count, a sample count or an assertion. Record before and after per file in `tests/README.md`. If 207 s cannot be reached, report the number; the owner then cuts t17 and t18.

### 2.2 Each gun checks its own line (t2)

**Today** the four brains and `DefenseTurretBrain` cast one ray from the hull centre (`EnemyBrain.can_see_player()`) and hand the answer to every mount. By geometry, 32–67 % of blocked battery shots still pass behind a small wreck, and about as many clear shots are held.

**New, on `TurretMount`:** `line_clear(target: TargetInfo) -> bool`.
- True at once when `fires_past_cover()`, when there is no target, or outside a physics frame.
- Otherwise it returns a cached answer, refreshed by `LineOfSight.clear(space, muzzle_position(), target.position, [host RID])` when the answer matters this tick: phase TELEGRAPH or FIRE, or TRACK with the cooldown over and `_wants_telegraph(target, true)` true. It also refreshes when the cache is older than `LINE_REFRESH_TICKS` 12, so lights stay honest. **The cache starts out of date**, and is out of date again after the mount is set up, powered up or its host leaves an EMP, so the first answer that matters is always a real ray, never a default "clear".
- No ray when nothing can block: `Hazards.count() == 0` and no node in group `asteroids`. That keeps empty worlds free and identical.

**Callers.** In `_tick_weapons()` of `carrier_brain.gd`, `heavy_gunship_brain.gd`, `fortress_brain.gd` and `dreadnought_brain.gd`, and in `DefenseTurretBrain.tick()`, replace `(sees or mount.fires_past_cover())` by `mount.line_clear(target)` and remove the centre ray. View, arc, EMP, vent and jet conditions stay as they are. `EnemyBrain.can_see_player()` stays for the Fighter, Hacker, Laser Tender and Sniper.

**The check never moves into `TurretMount.tick()`:** route actions tick the same mounts, and an authored cue must fire.

Unchanged: pulse rings, the core bullet ring, beams (`blocked_by_cover` already clips them), rockets and torpedoes (they fire past cover by rule).

**Rejected:** keeping the centre ray (wrong as measured); a few shared hull points (another table to keep in step with the art).

**Test rows** (allotment 2.0 s). New `tests/integration/test_gun_line_of_sight.gd`, real physics at 16x, both harnesses:
- For one battery of each of the four: a medium wreck in front of the muzzle but off the hull-centre line → no round in the window, from the first tick of the fight. Assert "no round", not "no telegraph": the wanted-telegraph test uses last tick's aim, so one tick of warning light may show before it is withdrawn. Control: the old centre ray (`can_see_player()`) reads clear in the same layout.
- The mirror case: the wreck on the centre line, the muzzle clear → it fires.
- A burst already in FIRE stops when a wreck moves into the line.
- A rocket mount fires in the blocked layout.
- Unit rows on a fixture mount: no ray without blockers, the first call with a blocker present casts, the cache's refresh rule, a hand-ticked tick counts clear.
- Existing `test_defense_turret.gd` row 15 stays green unedited.

### 2.3 The Support Ship needs a clear line to shield (t3)

`support_ship_brain.gd::_tick_support()` already computes `line_clear` once per supporting tick and gates the repair with it. `_tick_shield()` ignores it.

**New:** `_tick_shield(delta, line_clear)`. A clock `_line_blocked_for` adds `delta` while blocked and resets to 0 when clear. While it is above `config.shield_sight_grace` (0.5 s) the brain neither creates nor `sustain()`s the shield; the shield then lapses on its own heartbeat (`EnemyShield.sustain_mode`) and `_on_shield_lapsed()` clears the reference. When the line clears, the normal path projects a new one, since the dish stays open. The escort bubble follows the same rule. The tether already dims. A new ward resets the clock.

The route cue `ward` (`support_ship_route_actions.gd`) is authored and stays as it is.

**Test rows** (0.5 s) in `test_support_ship.gd`, both harnesses, real physics for the ray:
- A wreck between ship and ward: the shield is gone after grace + heartbeat, not before the grace is over.
- A 0.3 s blockage never drops it.
- The line clears: a shield is back.
- Control: no wreck, the shield holds for the same time.

### 2.4 Heavy ships respect a jammer (t4)

Inside a lit jammer field seekers fly straight, so an enemy that launches guided rockets at a player standing in one wastes them. `MissileCorvetteBrain._roll_kind()` already turns them into Dumb rockets. The mounts on the four and on turrets do not ask.

- **`RocketBatteryMount.pick_kind()`:** make today's draw first, so no seed moves. If the result is PURSUIT, `Hazards.count() > 0`, and `TargetInfo.player(get_tree())` has a target whose `position` lies in a lit jammer (`Hazards.jammer_at(position) != null`), return DUMB. That is the source `MissileCorvetteBrain._roll_kind()` uses; the mount's own `_aim_point` is a predicted point and is not used. `kind_override >= 0` (a route cue) still wins and is not touched: the level author's order stands. The Carrier's bank is `missile_pursuit_chance` 1.0, a chance and not an order, so it does follow the rule.
- **`EnemyOrdnance`, kind PURSUIT_BOMB** (the Dreadnought's energy torpedo and the Bomber's pursuit bomb): in `_move()`, skip the steering while `Hazards.count() > 0 and Hazards.jammer_at(global_position) != null`. It keeps its heading, speed and steer window, and steers again once out, like `EnemyRocket`. This is the one change to a small ship's weapon in this phase; it makes the rule the same for every seeker.
- No movement change: a jammer's `avoid_weight` is 0 on purpose, because the field belongs to the enemies.

**Test rows** (0.5 s):
- `test_defense_turret.gd`: 200 picks with the player in a lit field are all DUMB; the draw count is unchanged (the next `randf()` equals the control's); with `kind_override` PURSUIT they stay PURSUIT; field 600 px away: unchanged distribution.
- `test_carrier.gd`: the bank launches Dumb at a jammed player.
- `test_enemy_ordnance.gd`: a torpedo crossing a lit field holds its heading inside and turns again outside; a suppressed field changes nothing.

### 2.5 Guided missiles curve around cover (t5)

Today every guided rocket dies on a wreck that stands between it and the player. The rule below was prototyped on the real `EnemyRocket`, with real physics at the shipped turn rates: Pursuit, Cluster and Warhead rockets launched 350 and 500 px in front of wrecks of r 13, 25, 40, 65 and 80, up to 60 px off the line, with the player 350 px behind the wreck. **All of them got past.**

**`CoverDetour`** (`global/enemy_ai/cover_detour.gd`, `RefCounted`), one per projectile life, `reset()` with it:
`steer_point(from, goal, player_pos, body_radius, tree, space) -> Vector2`
1. Return `goal` when nothing can block (`Hazards.count() == 0` and group `asteroids` empty) or outside a physics frame. So worlds without blockers stay bit-identical and hand-ticked dodge rows never cast.
2. **Find.** While no blocker is held, every `RECHECK_TICKS` 3 calls, cast **two parallel rays** `from → goal`, each shifted sideways by ±(`body_radius` + 4 px), through `LineOfSight.first_blocker()`. The nearer hit is the blocker. One centre ray is not enough: it misses a wreck that the missile's body clips.
3. **Hold.** Keep the blocker by instance id and re-read its position each call. No ray is cast while one is held. Let it go only when it is freed or no longer blocks, when it lies behind the missile (`(centre - from).dot(goal - from) <= 0`), or when the segment `from → goal` passes its centre by at least **blocker radius + `body_radius` + 12 px**. Letting go as soon as the thin line is clear turns the missile back into the edge.
4. No blocker held → `goal`.
5. **Cover still works up close:** if the player's distance to the blocker's edge is `<= HUG_RANGE` 90 px, return `goal`, so the missile hits the cover.
6. Otherwise return the point beside the blocker: its centre plus the perpendicular of the flight line times (blocker radius + `CLEARANCE` 24 + `body_radius`). The side nearest the current line is picked when a blocker is first found and remembered with its id, also after it was let go, so the missile never changes sides on one wreck.

**What stays true for the player.** A rocket launched straight at a big wreck from close by still hits it, because it cannot turn that fast: from 120 px in front of a wreck of r 65, 6 of 9 Pursuit rockets get past, and at r 80 about half. From 140 px all pass at r 65. Cluster and Warhead rockets need about 200 px at r 40.

`LineOfSight.blocker_radius(collider) -> float` (new static): the collider's `hazard_info().radius` when it answers, else its `CollisionShape2D` circle times scale, else 40.

**Users**
- `EnemyRocket._steer()`: `_aim` is computed as today and stays what `aim_point()` reports; only the turn uses `steer_point`. The guidance window, turn rate, jammer and EMP rules are untouched, so a rocket whose guidance ends halfway flies straight on. Dumb rockets and submunitions have no steering and still hit the wreck.
- Not the Dreadnought's energy torpedo or the Bomber's pursuit bomb: `EnemyOrdnance` collides with no wreck, so nothing stops them today and going round would change nothing. That they pass through a wreck is a known gap; write it into the Dreadnought's `ENEMY.md`.
- The player's homing missile is not part of this.

**Launchers pick a kind that can arrive.** After the random draw, and only when the kind is DUMB and no jammer rule applies:
- `RocketBatteryMount.pick_kind()`: **only when `pursuit_chance > 0`**, and `LineOfSight.clear()` from `muzzle_position()` to `TargetInfo.player(get_tree()).position`, host excluded, is false → PURSUIT. Outside a physics frame, or without a target, the line counts as clear. `kind_override` still wins. The Dreadnought's five-rocket fan has `pursuit_chance` 0 and is plain by design (its "own fire never hits me" rule needs rockets that never turn), so it stays five plain rockets.
- `MissileCorvetteBrain._roll_kind()`: same check from the hull centre, with the target it already reads. A forced kind still wins.
- The jammer rule beats this one: in a jammer the kind is DUMB even when blocked.

**Rejected:** launching the salvo off to the side (pointless when nothing blocks); two behaviours taking turns (wiggles); one centre ray with release on a clear line (measured: loses up to all rockets at r 25); leaving it and correcting the documents (fails the author's sentence).

**Test rows** (2.5 s). A ring of ten launches costs about 0.3 s when they fly together and 0.12 s *each* when they do not, so **every row launches its rockets together, on evenly spaced bearings round one player**, each with its own wreck, and stops when the last one has passed or died. In `test_enemy_rockets.gd`, real physics at 16x:
- Open Space, one ring per kind (PURSUIT, CLUSTER, WARHEAD): nine rockets, three each at r 25, 40 and 80, the player 350 px behind the wrecks, launch 350 px in front of them and spread from -60 to +60 px off the line (the grazing launches). At least 8 of 9 get past. For CLUSTER set `split_distance` 1 and `split_time` 9 so the row measures the flight, not the split.
- Assault, one row: one rocket of each kind side by side down the corridor, wrecks of r 40, launch about 350 px above them: all three get past.
- Control: a ring of nine DUMB rockets on the line: all hit the wreck.
- The player 60 px behind the wreck's edge: every PURSUIT rocket dies on it.
- An asteroid as blocker works too.
- EMP'd, jammed or out of guidance halfway: flies straight.
- Unit rows on `CoverDetour`: the side stays the same for one blocker, also when it is let go and found again; a blocker 5 px outside the centre ray but inside the body's width is found; no ray while one is held.
- The existing dodge rows stay unedited.
In `test_missile_corvette.gd` and `test_defense_turret.gd`: blocked DUMB → PURSUIT, blocked and jammed → DUMB, equal draw counts. In `test_dreadnought_weapons.gd`: a blocked fan is still five DUMB rockets.

### 2.6 Hazards, mines and EMP reach a big hull (t6)

Two causes must both go: the armoured hull refuses the hit, and distance is measured to the hull's centre.

**`HullReach`** (`global/hazards/hull_reach.gd`, static):
- `gap(box: HurtBox, at: Vector2) -> float`: distance from `at` to the nearest enabled shape of the hurtbox, 0 inside. Exact for `CircleShape2D` and `RectangleShape2D` under the shape's global transform (all four use only these); any other shape falls back to its centre.
- `nearest_open_part(hull: ModularHull, at: Vector2) -> EnemyModule`: the live, vulnerable part with the smallest `gap`; tree order on a tie; null when none.

**Duck types on the four roots**
- `hull_gap(at) -> float`: `HullReach.gap(hurt_box, at)`.
- `hazard_hurt_box(at, radius) -> HurtBox`: null when dying or when `hull_gap(at) > radius`. Otherwise the three armoured answer `nearest_open_part()`'s hurtbox (null when none is open), and the Heavy Gunship answers its own hull hurtbox, because its hull bar is its life and its parts lie inside that rectangle.

So **the blast must touch the hull, and the nearest open part pays, once per pulse**. A part does not have to lie inside the blast: a mine at the Carrier's bow is 96 px from the nearest part, and "you baited it onto the mine and nothing happened" is what this task removes. One part per pulse keeps a well at 10 damage per second per ship.

**Shared code**
- `Hazards.pulse_damage()`: a ship with `hazard_hurt_box` is asked it instead of the centre test; null skips the ship and does not count. Everything else is as today. The `exempt_group` test on the *ship* stays first, so a ship's own wake never burns its own parts.
- `EmpPulse.emit()`, `TARGET_ENEMIES`: distance is `hull_gap(at)` when answered, else the centre. The bosses' `emp_factor` 0.4 stays.

**Rejected:** hull damage for armoured ships (their hull bar is not what kills them); adding `enemy_parts` to the victim groups (own blasts would hit own parts, and one pulse would hit seven).

**Test rows** (1.5 s), in `test_heavy_hazards.gd`, both harnesses:
- Per ship, from a table: a 25-damage pulse and a real placed proximity mine 20 px off the bow take exactly one hit off exactly one open part (Gunship: the hull).
- Exactly at the radius hits, 1 px beyond does not.
- A locked core is never picked. All parts locked: nobody is hit and the count is 0. A pulse during a boss's death sequence does nothing.
- A ship's own `EngineWake` never hurts it; another ship's does.
- EMP mine 60 px off the bow reaches all four; both bosses for 0.4 of the time.
- `HullReach` unit rows: rotated and scaled shapes, inside = 0.
- Controls: `test_hazards.gd` and `test_emp_pulse.gd` stay unedited and green.

### 2.7 Mass: pull, slow and steering for the Carrier, Fortress and Gunship (t7)

Terminal drift in a well is `pull x (1 - resistance) / 1.98`. The hub well pulls 520 px/s² at its core.

| Ship | Resistance | Avoidance | Margin px | Drift at 90 px from the centre | Clearance kept (hull centre to the wreck's or well's edge), measured |
|---|---|---|---|---|---|
| Heavy Gunship | 0.6 (keep) | 1.0 (keep) | 90 (keep) | 105 px/s | not changed |
| Carrier | 1.0 → **0.8** | 0.5 → **1.0** | 120 → **140** | 53 px/s | 117 px or more (half width 88) |
| Space Fortress | 1.0 → **0.95** | 0.0 → **1.0** | 60 → **190** | 13 px/s | 204 px or more (radius 176) |

**Why avoidance 1.0.** `Steering.context_avoid()` ignores danger below `1 - avoidance`, and a wreck's danger is at most 0.6 (its `avoid_weight`), falling to 0 at margin + lookahead distance. At 0.7 a ship reacts only in the inner half of that distance and still clips the wreck (measured: 14 px of overlap for the Carrier, 16 for the Fortress). At 1.0 it reacts to any danger. *How much a heavy ship resists the pull is `hazard_resistance`*, a separate number; that is where "a heavy ship partially resists" lives.

**Keeping station beside a wreck.** With avoidance on, a ship whose destination lies near a wreck never settles: measured, the Fortress slid past its station and went on circling the wreck. So **within `STATION_KEEP` 250 px of a fixed destination the brain writes avoidance 0**, and the config value again beyond it: in `FortressBrain` for its station point and its anchor (IDLE, HOLD, REPOSITION, RETURNING), in `CarrierBrain` for the PANIC retreat point and RETURNING. Measured with wreck edges 20 to 240 px beyond the station: it settles within 6 px and stays. A ship wreck it touches there is crushed by a later task.

**Assault.** The Carrier's crossing is a promise of 90 ± 1 px/s, so `CarrierBrain._apply_limits()` also writes resistance 1.0 there, beside the avoidance 0 it writes today. The Fortress writes avoidance 0 in Assault (its bob is vertical and its hull fills the corridor) and keeps 0.95; its `assault_x_correct_speed` 20 beats the 13 px/s.

**The Carrier pushes out of a well.** Its own requests would trap it: it holds still inside its range band, and with the player closer than 600 px it corrects its range at the `screen` rung's half speed, 35 px/s, against a 53 px/s drift. Measured with the player at 450 px and both engines alive: it ends in the well's centre and stays.
New `_push_out()`, called after the phase's own movement in **every Open Space phase except the four RAM_* ones**. When `Hazards.count() > 0`, `mover.hazard_resistance < 1.0` and `Hazards.accel_at(pos)` is not zero: `_set_cruise_speed(false)` (the engines' whole speed, not the half speed) and `mover.request_velocity(-pull.normalized() * mover.max_speed)`. This replaces the range correction or the hold while the hull is in the field; facing is unchanged. Measured for the player on either side, abeam and far away: from 100 px off the centre it leaves the field (420 px) in 8.9 s with two engines (70 px/s) and 12.8 s with one (56 px/s); with none (28 px/s) it is dragged to the centre from 150 px and stays. Trapping a crippled Carrier in a well is the reward.

**The leash promise.** Phase 18: an overloaded Carrier never leaves its leash circle. `_apply_hazard_profile()` (new, the one writer of the mover's three hazard fields; called from `_apply_limits()`, the overload rung, `_recount_engines()` and the 250 px rule above) writes **resistance 1.0 and avoidance 0 while the ram is armed and an engine lives**: its overloaded engines drag it through everything, and no detour can carry it over the circle. `_push_out()` is then off by its own condition. Before the overload a well may carry it past the circle; the existing `outside_leash` branch brings it back once it is out of the field.

**Fortress.** Its hold tolerance and `hold_speed` 40 beat 13 px/s without change. Its travel is a plain `mover.arrive()`, so the mover's own avoidance stage works for it.

**Test rows** (1.0 s), in `test_heavy_hazards.gd`:
- Drift by ship at 90 and 150 px against the formula, ± 5 %, both harnesses; the Carrier 0 in Assault.
- The Carrier in the `screen` rung with the **player at 450 px**, starting 100 px from a well's centre: out of the field within 12 s with two engines and 16 s with one; with none, from 150 px, dragged to within the well's core radius (90 px). Control: without `_push_out()` the two-engine Carrier ends inside the core.
- Fortress on station in the field stays within its tolerance + 5 px for 20 s, in both modes.
- Fortress with a wreck's edge 100 px beyond its station: settled within its tolerance after the travel. Control: avoidance left on inside 250 px does not settle.
- Armed ram inside a well, and with a wreck on the way to the retreat point near the rim: the hull never leaves the leash circle.
- Open Space, flying at a wreck of r 25 and of r 65, 0 / 30 / 80 px off the line: hull centre to wreck edge is at least **100 px for the Carrier and 185 px for the Fortress** at every tick. Control: avoidance 0.7 fails. No wreck: bit-identical path.
- Edited on purpose: `HAZARD_PROFILES` in `test_enemy_dual_mode.gd` (new Carrier values, plus the Fortress), `test_carrier.gd:468` and `:758-760`, `test_space_fortress.gd:727`. Rows that hold a Carrier still beside a hazard may need it placed clear.

### 2.8 The Dreadnought steers round danger like a ship (t8)

It flies along its own heading, 448 px long, 208 px wide and slow to turn (circle of 343 px radius). The mover's avoidance bends only the velocity, which would slide it sideways, and at its present 0.3 it never reacts to a wreck.

**Values:** avoidance 0.3 → **1.0**, margin 60 (keep), new `avoid_lookahead` **4.0 s**, resistance 0.85 (keep; 39 px/s of drift at 90 px from the hub well's centre).
Measured on the real ship for wrecks of r 25 and 65 and for the hub well, at 13 offsets from -120 to +120 px: worst clearance from hull centre to edge 118 px (half its width is 104), and the wanted side never flips. Avoidance 0.8 with a 140 px margin fails at a 30 px offset: 38 px and a change of side.

**`EnemyMover`:**
- `var avoid_by_heading := false`. When true, `step()` skips its avoidance stage **and leaves `_avoid_prev` alone**, except that a boost clears it. `_avoid_prev` is the memory of the side chosen last tick; today's `else` branch would wipe it every tick, and the ship would then change its mind every tick and fly straight through.
- `steer_clear(desired: Vector2, lookahead: float) -> Vector2`: with `Hazards.count() == 0` it clears `_avoid_prev` and returns `desired`; else the existing `_avoid()` with that lookahead. With `avoid_by_heading` on it is the only writer of `_avoid_prev` besides `halt()` and a boost. `_avoid()` takes the lookahead as a parameter with today's `Steering.CONTEXT_LOOKAHEAD` as its default; the ordinary path is bit-identical.

**`DreadnoughtBrain`:** sets `avoid_by_heading` in `_start()`. In `_tick_movement()`, after `desired` is chosen and before `turn_asym()`, in Open Space, for IDLE, NOTICING, RETURNING, HUNT and RECOVER, with no `turn_request`, `desired` and `speed` not zero and `Hazards.count() > 0`:
```
var want := desired.normalized() * speed
var out := mover.steer_clear(want, config.avoid_lookahead)
if out != want:
	desired = out
```
- **`desired` is replaced only when avoidance changed it.** The ship's own exhaust keeps `Hazards.count()` above 0 wherever a `HazardContainer` exists, and a re-normalised copy would break "identical without hazards". Its puffs carry its own `exempt_group`, so `_avoid()` drops them. Measured: with 40 of its own puffs alive the path is bit-identical.
- Only the direction is used; the speed stays the phase's.
- A danger that appears inside its turning circle cannot be avoided. That is right for this ship.
- The ram (LINE_UP, WIND_UP, CHARGE) ignores hazards: a committed run, and the way to bait it into a well. The crippled HOLD cannot steer and is dragged.
- Assault: off. The loop is fixed to the corridor and the hull fills it.

**Test rows** (1.0 s), in `test_dreadnought_movement.gd`, hand-ticked. To fly straight at something, put the player very far away (for example 60,000 px) in HUNT with `start_engaged`, and the hazard 1,100 px ahead:
- Wrecks of r 25 and 65 and a well, at offsets 0 (head on), 30 and 80 px: hull centre to edge at least **105 px**; the side of the wanted heading never flips before the ship is past; velocity stays along the nose within 1° (drift excluded), the "no sideways slide" check.
- Control: the same head-on run with `_avoid_prev` cleared every tick goes through the wreck. Control: the mover's own avoidance stage with the same values fails the angle check.
- No other hazard, but a `HazardContainer` and its own exhaust: heading and position bit-identical to avoidance 0 over 20 s.
- Listing (one engine), wreck placed on the curve it flies: at least 55 px (measured 68), against a pass over the wreck's centre without avoidance. Its velocity has an extra sideways crab by design, so no angle check here.
- Crippled: dragged towards a well's centre. A charge flies straight through.
- Assault: identical path with and without a wreck.
- Edited on purpose: `test_dreadnought.gd:196`, `:242`; the Dreadnought joins `HAZARD_PROFILES`.

### 2.9 Art: nine capital wreck pieces (t9)

Invoke `pixel-art-generation` first. Strict top-down, `isometric: false`, saved only through `scripts/pixellab.sh`, each one opened and looked at.

Files in `assault/assets/sprites/wrecks/capital/`, canvas = diameter of the piece's circle:

| File | Canvas | Reads as |
|---|---|---|
| `heavy_gunship.png` | 100 x 100 | the broken hull with both battery stumps |
| `carrier_bow.png`, `carrier_stern.png` | 130 x 130 | front half with the bow gun; back half with dead engines and a hangar mouth |
| `dreadnought_bow.png`, `dreadnought_mid.png`, `dreadnought_stern.png` | 120 x 120 | torpedo tube end; a broadside section; the engine block |
| `fortress_a.png`, `fortress_b.png`, `fortress_c.png` | 130 x 130 | three ring segments: a battery socket, a generator socket, a hangar mouth |

Rules:
- They must look like the ship that died: match the palette and plating of its `hull.png` / `dreadnought_hull.png` and its `*_wreck.png` parts in `assault/assets/sprites/enemies/<ship>/`. Cutting pieces from those textures and repairing the broken edges is the first thing to try; generate when that looks wrong.
- Dark, burnt, no lights, no glow, **no rim** (wrecks are never rimmed).
- The drawn mass fills its circle: at least 80 % of the outline directions reach within 8 px of the circle's edge, nothing outside it. The picture is the collision.
- Real transparency outside, under 90 % opaque.

**Test rows** (0.3 s), new `tests/integration/test_capital_wreck_sprites.gd`: canvas sizes, the outline rule, opacity. Report how each piece was made.

### 2.10 Capital wreck pieces: a wreck that waits until you are clear (t10)

Today's `Wreck` (`assault/scenes/hazards/wreck/wreck.gd`) is one circle, largest r 40, solid the moment it appears. A dead capital ship leaves one to three pieces, **each an ordinary `Wreck`**, so cover, avoidance, sight and drift rules all hold.

**Pieces** (offsets in the ship's local frame, nose = +y; drift is along the offset, px/s):

| `capital_wreck` | Pieces | Radius | Offsets | Gap |
|---|---|---|---|---|
| `&"heavy_gunship"` | 1 | 50 | (0, 0) | – |
| `&"carrier"` | 2 | 65 | (0, ±100) | 70 px |
| `&"dreadnought"` | 3 | 60 | (0, 0), (0, ±190) | 70 px |
| `&"space_fortress"` | 3 | 65 | 130 px out at 90°, 210°, 330° | 95 px |

Gaps are wider than the 64 px player and grow by the 8 px/s outward drift in Open Space. In Assault only the sideways drift applies and every piece falls at 60 px/s. Nine scenes `assault/scenes/hazards/wreck/capital/*.tscn` built like `wreck_large.tscn`: 500 HP, contact damage 10, `lifetime` 45 s, not explosive, `solid_once_clear` true, textures from `assault/assets/sprites/wrecks/capital/`.

**`WreckScenes`:** `capital_pieces(kind) -> Array[Dictionary]` (`scene`, `offset`, `drift`) and `spawn_capital(kind, container, at, rot, velocity) -> Array[Wreck]`, which gives all pieces of one ship the same new `piece_group` and calls `spawn_into()` on each. `scene_for()` and `Size` are unchanged.

**`Wreck.solid_once_clear`** (export, default false = today). While true and a ship is on it the wreck is a **ghost**: body layer 0, hurtbox and contact box off, `blocks_line_of_sight()` false, `stops_enemy_rounds()` and `stops_piercing()` false, drawn at alpha 0.55. Each physics tick from the first, `_ships_overlapping()` runs with the body circle grown by 8 px; when it is empty the wreck turns solid for good: layer on, hurtbox shapes switched on (toggle the *shape*, as `_arm_contact()` explains), alpha 1, and `contact_arm_delay` counts from now. A ghost still registers as a hazard so ships steer round it, but **not as cover**: `_refresh_info()` writes `line_of_sight_blocker` from `blocks_line_of_sight()` instead of the exported `blocks_los`, so the Sniper, the Fighter and the Heavy Gunship never claim a ghost. For every other wreck the two are equal. It fades at its lifetime like any other. `is_solid() -> bool`.

**The alive cap** (`_enforce_cap()`, 8 in Open Space, 4 in Assault) counts one `piece_group` as one entry, aged by its oldest piece, and retires a whole group together. `piece_group` 0 = a wreck of its own, so today's results are the same.

**Test rows** (2.0 s), in `test_wreck.gd` and `test_wreck_spawning.gd`, both harnesses:
- Player on the spot: the piece stays a ghost, never moves or hurts the player, bullets pass; 8 px clear: solid within 2 ticks, and it hurts only after the arm delay.
- Same for an enemy on the spot; nobody there: solid on tick 1–2.
- Control: the same scene with `solid_once_clear` false is solid under the player.
- `spawn_capital()` for each kind: count, positions for a rotated hull, every pairwise gap ≥ 64 px at birth.
- Cap: seven old wrecks + a three-piece ship in Open Space retire none; one more small wreck retires the oldest entry; a group never loses only one piece.
- `hazard_info().line_of_sight_blocker` is false while a ghost and true once solid; a Sniper's spot search ignores a ghost.
- `test_every_wreck_scene_is_cover_and_never_an_enemy` (`test_wreck.gd`) reads a solid wreck at birth with 200 / 800 HP and 40 s of life. Edited on purpose: the nine capital scenes join `_ALL_WRECKS` with a branch that first checks the ghost answers, then ticks once with nobody near and checks the same solid answers, with 500 HP and 45 s. Body circle = `HazardInfo.radius`.
- A freed container leaks nothing.

### 2.11 The four leave their wrecks (t11)

**Config.** `ShipConfig` gains `@export var capital_wreck: StringName = &""` in the *Hazards* group. The four set it and `wreck_chance`: Heavy Gunship `&"heavy_gunship"` 0.5, Carrier `&"carrier"` 0.75, Space Fortress `&"space_fortress"` 1.0, Dreadnought `&"dreadnought"` 1.0. `explosive_wreck_chance` stays 0: bosses already end in a long explosion.

**`BaseEnemy._maybe_leave_wreck()`:** same checks, same single roll on the brain's rng. After a successful roll, `capital_wreck != &""` → `WreckScenes.spawn_capital(kind, container, global_position, rotation, velocity * WRECK_INHERIT)` and return, before the explosive roll. Everyone else is unchanged.

**When.** Gunship and Carrier: at death, through `BaseEnemy._on_health_changed()`, which they already reach. The Fortress and Dreadnought override that method, so their `_finish_death()` calls `_maybe_leave_wreck()` at the end of the 2.4 s sequence, before `queue_free()`; earlier, solid pieces would stand under the explosions. A boss freed without dying leaves nothing. Destroyed parts on a living hull stay as they are and block nothing.

**Level 1.** Its Gunships and Carrier fly routes but have a brain and a config, so they leave wrecks too, as route Fighters already do. The Fortress's pieces drift down through the start of the next section. They are never in `enemies` or the enemy container, so they never hold an ENEMIES_CLEARED section open.

**Test rows** (1.5 s), both harnesses, in `test_wreck_spawning.gd` with a seeded brain:
- Each ship, chance forced to 1: its pieces, once, in the hazard container, none in the enemy container.
- Bosses: nothing at the moment of death, pieces after the sequence; also with `death_duration` 0.
- Chance 0 and no container: none, and no rng draw. With a container: exactly one draw.
- Player at the hull's centre at death: not moved, not hurt, free to leave.
- Shipped values in `_CONFIGS`; edited on purpose: the `wreck_chance` 0 rows in the four ships' config tests.
- Section row: a dead Fortress with its pieces alive clears an ENEMIES_CLEARED section on time (`test_layout_boss_tails.gd` stays unedited).

### 2.12 A capital hull crushes small wrecks (t12)

All four fly through wrecks as if they were not there, because their bodies collide with nothing. They now steer round when cruising; when they still meet one, mass wins.

**`HullCrusher`** (`global/components/hull_crusher.gd`, a `Node` child of each of the four scenes). Each physics tick, when `Hazards.count() > 0`, for every node in group `wrecks`: if the wreck is solid, not retiring, and its body circle overlaps the host's hull hurtbox shape (`Shape2D.collide` with global transforms, so it needs no physics state and can be hand-ticked):
- a wreck left by a ship (`Wreck.spawned`) is always crushed;
- a placed structure is crushed only when the host answers `is_ramming()` true.

`is_ramming()` on the roots: Carrier and Dreadnought while their `RamCycle` is in CHARGE; Heavy Gunship while `mover.is_boosting()`; Fortress never. The crusher does nothing while the host is dying or route-driven (a route is authored motion; ships there pass through as today).

**`Wreck.crush()`:** its normal death (explosion, `destroyed`, freed), whatever its HP; an explosive one detonates. A ghost piece, a retiring or a dead wreck ignores it. The ship takes no damage from crushing a plain wreck.

This also stops wrecks of a Carrier's own dead escorts from sitting in its hull and blinding its guns. **Rejected:** solid hulls (they would shove the player and each other); hull damage from crushing (a small wreck would be a weapon nobody aimed).

**Test rows** (1.0 s), in `test_heavy_hazards.gd`, both harnesses, hand-ticked:
- Each ship: a spawned wreck inside the hull rectangle dies; one touching by 1 px dies; one 1 px clear lives.
- A placed structure survives a cruising hull and dies to a charge (Carrier, Dreadnought) and a boost (Gunship).
- A crushed explosive wreck detonates once. A ghost piece survives until solid.
- Route-driven Gunship: nothing crushed. A Bomber (not one of the four) crushes nothing.

### 2.13 The Fortress and Dreadnought use danger zones (t13)

Shared: `Hazards.dangers_around(pos, reach, asker: Node) -> Array`: infos from `around()` with `pull_force > 0` or `damage_per_second > 0` (wells, reactor fields, active anomalies; not wrecks, not jammers), **without** any info of kind `&"engine_wake"` and without any whose `exempt_group` the asker is in, the test `EnemyMover._avoid()` makes. Exhaust deals 10 damage per second and leaves a puff every 48 px, so without this the Dreadnought would follow its own trail in every fight.

**Space Fortress** (Open Space, the two phases that reposition). `pick_station_point()` keeps its loop over candidate points and its score, the distance to the player's predicted position. With `Hazards.count() > 0`:
- a candidate is skipped when a danger's edge is closer than the hull radius 176 px;
- a candidate gains `danger_side_bonus` 250 px of score when a danger lies on the segment from it to the player's predicted position (distance from the danger's centre to the segment ≤ its radius).
All skipped → stay where it is. Wrecks give no bonus: they would block its own guns.

**Dreadnought** (Open Space HUNT). `_update_side()` chooses the loiter direction. Listing still forces the dead engine's side, and a single live broadside still decides. Only when both broadsides live, or both are dead: with a danger within `herd_range` 900 px of the player, prefer the direction whose orbit brings the ship sooner to the point opposite that danger, with the player in between, so evading it means moving towards the danger. Nearest danger only; no change when already within 20° of that point; the existing `side_switch_min` 6 s still limits switches.

Both are one more term in a choice that exists. No claim is needed, because neither occupies the hazard. In Assault neither choice exists, so nothing changes.

**Test rows** (0.5 s), hand-ticked:
- Fortress: a well that covers the point it would have picked → another one; a well between a candidate and the player tips a near tie, not a 400 px difference; all covered → stays; no hazard → the same picks as today for 12 recorded inputs.
- Dreadnought: a well left and right of the player gives opposite sides; its angle to the "opposite" point shrinks over 10 s; one dead broadside wins over the well; no more than one switch per 6 s; no hazard → today's side.
- A flying Dreadnought with a `HazardContainer` and only its own exhaust around makes exactly today's choices over 20 s; so does a Fortress beside another boss's exhaust.
- Unit row: `dangers_around()` keeps a well and a reactor field and drops a wreck, a jammer, an engine wake and a field that exempts the asker.
- `phase_snapshot()` unchanged for both with a hazard present.

### 2.14 The Heavy Gunship boosts behind a wreck (t14)

In `emergency` the brain boosts away every 5 s (`_try_emergency_boost()`, 420 px/s for 0.9 s = 378 px) and opens its rear missiles for 2 s afterwards. Those fire past cover, and guided ones curve.

**New:** before the boost it looks for cover.
- Candidates: `Hazards.around(pos, cover_search_range 650)` with `line_of_sight_blocker`, `radius >= cover_min_radius` 36 (a smaller wreck hides nothing of a 112 x 144 hull), not claimed by another ship.
- Cover point: on the line player → wreck, behind the wreck by its radius + `cover_standoff` **160 px**. The hull's half-diagonal is 91 px, and a Pursuit rocket needs this room to come round: measured straight at a wreck of r 65, all pass from 160 px and only 6 of 9 from 120 px.
- Usable when the point is within `cover_reach` 450 px, its direction is within 75° of the normal break-away direction, the straight path to it keeps 100 px from that wreck's edge, and, with a corridor, the point lies in the constraint's `inner_rect()`.
- Best = the smallest turn from the normal direction. It claims the wreck (`try_claim()`).

**The boost must leave room to brake.** After a boost the ship slows at only `braking` 360 px/s², so "distance / speed" overshoots by about 290 px (measured). With `d` the distance to the point and `b` the braking: speed `v = min(emergency_boost_speed, sqrt(2 * b * d))`, duration `clamp((d - v * v / (2 * b)) / v, one tick, emergency_boost_seconds)`. From the end of the boost until the missile window closes it calls `mover.arrive(cover point, max_speed)` instead of flying its arc, still turning its side to the player. Measured for 100 to 450 px: it settles within 1.5 s and overshoots 10 px at most. The missile window keeps its own clock (0.9 to 2.9 s after the boost starts).
- It releases the claim when the window closes, the wreck goes, the player is within `min_range` 260, a DISENGAGE is pending, or it dies or is suspended. Then the arc re-syncs as after any boost.
- Nothing usable → today's boost, bit for bit. `emergency_boosts` and `emergency_boost_dir` keep reporting.

A wreck it has claimed is dropped from its own avoidance (existing mover rule). Its guns fall silent while hidden, by the per-gun sight rule: the player gets a break and the missiles come round the wreck. In a level it flies a route, so this is not seen there.

Config: `cover_search_range` 650, `cover_min_radius` 36, `cover_standoff` 160, `cover_reach` 450.

**Test rows** (1.0 s), in `test_heavy_gunship_phases.gd`, both harnesses:
- A wreck of r 40 whose cover point is 200 px away, and one 400 px away (Open Space only): 1.6 s after the boost starts it is within 40 px of the cover point, a ray from the hull centre to the player is blocked, and it stays within 40 px until the window closes. Control: a boost of `d / speed` seconds fails.
- Real physics, once: at least one rocket of its window's salvo gets past the wreck.
- Two gunships, one wreck: only one claims it.
- Out of reach, wrong side, a wreck of r 25, or outside the corridor: the direction equals today's exactly.
- Wreck destroyed mid-window: claim gone, the arc resumes.
- No hazards: bit-identical over two boosts.

### 2.15 The Carrier's drones shield it (t15)

The author's "carriers position escorts between themselves and turrets", re-read: nothing but the player shoots at a Carrier, so its drones place themselves between it and the player.

**Swarm Drones only.** `SwarmDroneBrain` gains `Phase.GUARD` (appended) and `guard(host: Node2D, seconds: float)`.
- **When.** `CarrierHangars._on_launched()` calls it on every launched child whose brain has that method, with `config.guard_seconds` 6.0, **only when the host answers `guard_wanted()` true**. In Open Space that is the port hangar (drones), not the starboard one (Fighters).
- **`Carrier.guard_wanted() -> bool`:** Open Space, not dying, not route-driven, and the dorsal missile bank not armed (`not brain.weapon_armed(&"dorsal")`). From `core_exposed` on the bank fires along the same line, and its rockets spare the Carrier but not its drones; so the screen belongs to the first two rungs, `screen` and `underway`, and the emergency deployment attacks at once.
- **Assault: off.** Measured: the crossing Carrier closes at 90 px/s, so its drones are beside the player before a screen can form. They attack as today.
- **Where.** On the segment Carrier → player, 230 px from the Carrier's centre (outside a hull half-length of 140), offset across the line by `guard_index`: 0, +28, -28, +56, ... px. The drone's hurtbox has a radius of 13 px, so the first one covers the centre line itself, and neighbours 28 px apart leave a gap of 2 px, less than a bullet is wide. `Carrier.guard_index(child)` is the child's place among the live children that are guarding now, in launch order, so when the first drone dies the next one closes the centre. `mover.arrive()` at `max_speed`, facing the player, no flocking nudge, no attack, no squad window. The drone's brain asks the host both questions duck-typed and names no Carrier class.
- **Until.** It ends, for that drone only, after `seconds` (counted from the launch, so a drone from the far hangar screens for a shorter time), when it loses health, when the player is within 200 px of it, or when the host is gone, dying or no longer wants a guard. Then APPROACH, and the ordinary attack.
- The launch boost runs first. In GUARD the brain sets `anchor_idle.hold_combat` true (after `_tick_anchor_idle()` wrote it from the squad) and ignores a RETURNING answer: a drone at the Carrier is often farther from the player than its own lose radius (620 px) and would otherwise go home at once. Leaving GUARD hands both back; after that a drone that loses the player goes home as today.

This is a property the launcher sets on its own child, not an order in `SquadComms` (messages are facts, never orders). The drones stop real bullets with their own bodies, so the screen protects parts. The Carrier's own bow and battery rounds only hit players, and its beams and ring spare its owner group, so they pass. **Rejected:** the Carrier nudging its children's movers (two writers); Fighters and Gatlings (their attack runs are their identity).

**Test rows** (1.0 s), in `test_carrier_hangars.gd`, hand-ticked unless said otherwise; the drones get `collision_mask = 0`:
- Player still at 800 px, on the side the port hangar faces: both drones within 30 px of their points at most 1.6 s after the launch (measured 1.2) and within 5 px of them 1 s later. On the far side of the hull: at most 3.8 s (measured 3.3).
- The player circling at 400 px/s: from arrival on within 40 px of their points.
- Real physics: a real player bullet fired along the line at the hull hits a drone. Control: with `guard_seconds` 0 it reaches the Carrier.
- The first drone dies: the second moves onto the centre line.
- Each ending condition; the other drone keeps guarding.
- The core opens while they guard: both leave GUARD on their next tick; a launch after that gives no guard.
- A drone adopted with an `EncounterTether`, 700 px from the player, stays in GUARD.
- Assault: a launched drone behaves exactly as today.
- A drone nobody told to guard behaves as before (`test_swarm_drone*.gd` unedited).

### 2.16 See it in the hub (t16)

The only hub well is over 2,000 px from every heavy ship's anchor. Without a hazard near one of them, most of this phase never appears.

Add `HeavyGround` (a `Node2D` beside `TacticalSpace` in `open_space/scenes/levels/sector_hub.tscn`) with:
- a `GravityWell` at about **(-2900, 395)**: 780 px from the Heavy Gunship's anchor (-2402, 995), about 3040 px from the Dreadnought's (which needs 3020) and 1480 px from the twin pair's;
- one derelict (`structure_station_module.tscn`, permanent) at about **(-2130, 690)**, 420 px from the Gunship's anchor, on the hub side.

Worked out by hand against today's anchors, both clear every other patrol by more than 100 px (tightest: the well and the Dreadnought, 120; the derelict and the Sniper, about 150) and every trigger and pickup by more than 1,300. The final positions are what the sweep accepts. `EncounterDirector`, seeds and draws do not change.

**Clearance.** A new sweep in `test_sector_hub_patrol.gd` applies the `TacticalSpace` rules to `HeavyGround` (every other patrol's idle ring + perceive radius + 100 px; every trigger, pickup and the spawn + 300 px) with one named exception: the Heavy Gunship clears it by its idle ring + 100 px only, because this is its ground. The `TacticalSpace` tests, which expect exactly one well, stay unedited.

**Test rows** (0.5 s): the sweep; the sweep rejects a well moved onto the twin pair; the idle Gunship circles for 60 s without entering the field; seeds and composition unchanged. Update `docs/architecture/modules/open_space.md`.

### 2.17 Enemy beams and rings hurt parts of big ships (t17)

The author's §6.10: a beam "damages anything intersecting the line, including other enemies". Today a beam on an armoured hull only makes it flash, because `EnergyHitScan` emits on the root hurtbox.

**New duck type** on the three armoured: `beam_hurt_boxes() -> Array[HurtBox]`: the hurtboxes of the live, vulnerable parts; empty while dying. `EnergyHitScan.deliver(target, damage, bands, xforms, origin)`, with the new parameters optional: when the target answers it, the hit goes to the overlapped part nearest `origin`, or to the root (the flash) when no open part is touched. The Heavy Gunship does not answer: its hull already takes the hit.

- One hit per ship per `rehit_interval` or per ring, as today: the bookkeeping stays per ship.
- The owner check stays on the ship, so a boss's own beams and rings never touch its parts, nor its escorts'.
- `EnemyBeam` passes the shapes it already built and its emitter point. `EnergyRing` passes none and uses distance: the part nearest the ring's centre whose `HullReach.gap()` interval meets the band.

First candidate to cut. It changes no level script, but in the hub a Twin-Laser wall flown over a Carrier now costs it an engine or a gun.

**Test rows** (1.0 s), in `test_enemy_beams.gd` and `test_energy_ring.gd`: a beam across a Carrier's port gun takes one hit off that gun and nothing else; across a locked core: only a flash; own beam: nothing; two parts on the line: the nearer one; re-hit after the interval; an ordinary ship and the player: every existing row unedited.

### 2.18 Plain ships smoke when nearly dead (t18)

Phases 17 and 18 left "a damaged look for plain hulls" to this phase; no later phase owns it. `LowHealthSmoke` (`global/components/low_health_smoke.gd`) already does this for the player.

`BaseEnemy._on_health_changed()`: the first time health falls to 35 % or less, create the smoke as a child and start it. Lazily, so an undamaged ship costs nothing. Emission radius = a third of the body circle. A repair above 35 % stops it through the component's own rule; death stops it before the explosion. Skipped for: ships with a `ModularHull` (their parts spark), ships without a mover (structures), and ships with `max_health` under 40 (they die in one or two hits). `LowHealthSmoke` connects to the health signal in `setup()`, after the change that created it, so call its update once by hand.

Second candidate to cut.

**Test rows** (0.3 s), in `test_base_enemy.gd`: none at 36 %, one at 35 %, still one after more hits, off after a repair and on again, none on a swarm drone, a turret or a Carrier.

### 2.19 Closing the phase (t19)

- Read the whole of section 1.3 against what was built, and run the full gate.
- `CLAUDE.md`, `docs/architecture/PROJECT.md` → Conventions (hazards and the four; per-gun sight; capital wrecks; curving missiles), `global.md`, `assault.md`, `open_space.md`, `assault/scenes/hazards/wreck/HAZARD.md`, the four `ENEMY.md` files (checklist rows and *Known gaps*), `docs/enemy-roster.md`, `tests/README.md`.
- The dossier `docs/epics-done/cmug2tp2h00abm52wh93kw10d/` (PRD, SOURCES, REPORT) and `## Phase 19 - as built` in the idea's `DECISIONS.md`: names, deviations, final GUT time, what Phase 20 must tune (every number in sections 2.5–2.15), and a play-check list for the owner: does the ghost piece read, is hugging cover understood, can a boss be farmed with a well, do the drones read as a shield, are the pieces in the way in level 1.

## 3. Build sequence

1. t1 buys test time.
2. Sight: t2 (guns), t3 (Support Ship), t4 (jammers), t5 (curving missiles).
3. Physics: t6 (damage and EMP reach), t7 (mass), t8 (Dreadnought steering).
4. Wrecks: t9 (art), t10 (the pieces), t11 (the ships leave them), t12 (crushing).
5. Tools: t13, t14, t15.
6. t16 (hub), t17 and t18 (cuttable), t19 (close).

Groups 2, 3 and 4 do not depend on each other after t1. t14 needs per-gun sight, curving missiles and crushing.

## 4. Test plan

Each design section above ends with its own rows and its time allotment (18.1 s in total, from 207 s to the 225 s ceiling; an over-run comes out of t17 and t18).

Boundary cases the phase must cover, and where: player inside the hull at death (2.10, 2.11); a full wreck cap (2.10); no hazard container (2.11); a pulse during a death sequence, a locked core, exactly at the radius (2.6); a player hugging the cover, guidance ending halfway (2.5); a pull on an armed ram, a player close to a Carrier in a well (2.7); a head-on wreck, own exhaust as the only hazard (2.8, 2.13); a ghost piece as cover (2.10).

What the gate cannot tell: whether pieces are fun to fight around, whether a curving missile feels fair, whether the pull on a boss is noticed. These go on the play-check list.

## 5. Risks

| Risk | Answer |
|---|---|
| A wreck appears on the player | Ghost until clear, no contact damage until later (2.10) |
| Shared code reaches many ships | Opt-in questions with today's default; small-ship rows stay unedited |
| Farming a boss with a well | One part per pulse, avoidance, and its engines beat the pull unless crippled (the Carrier pushes out in every phase but the ram, 2.7) |
| A ship circles a wreck near its destination | Avoidance is off within 250 px of a fixed destination (2.7) |
| Cover becomes worthless against missiles | Hugging it works; Dumb rockets and ended guidance still hit it |
| Per-gun rays cost time | Cast only when a shot could start or go on, and never without blockers |
| Test time | t1 first; two tasks marked as cuttable |
| Phase 10 and 18 promises (crossing speed, leash circle) | Resistance 1.0 in exactly those two states (2.7) |
| Work nobody sees | A well and a derelict on the Gunship's ground (2.16); level 1's heavies fly routes and show only part of it |

## 6. Out of scope

- **Phase 20:** difficulty of every number here, attack tokens, burst-cannon warnings, the dying-twice guard.
- **Torpedoes, pursuit bombs and gravity bombs stopping on a wreck:** they pass through cover today, as they always have. Making wrecks stop them changes two ships' weapons nobody asked about; the owner may want it later.
- **Enemy hulls blocking sight:** a Carrier surrounded by its escorts would silence them; the author names it only against the Hacker Frigate.
- **Squad-shared cover:** a squad feature.
- **Razor Drone inspecting debris while idle (§18.5):** Phase 14 passed it here. It would move every seeded hub Razor for a cosmetic leg, so that sentence stays unbuilt unless the owner asks.
- **Wreckage of turrets, jammers and other structures:** not in this phase's text; they already explode.
- **Route ships feeling hazards:** a route is authored motion with one writer.
- **Torque from a well on a long hull, sampling several hull points:** hazards never write rotation.
- **A ram stopped by an asteroid:** asteroids already damage parts on contact; stopping a charge needs solid hulls.
- **Escorts screening against turrets:** no turret in the game is hostile to a Carrier.

## 7. Answers to the plan review

All thirteen findings are accepted. "Measured" values come from prototypes on the game's own classes in a throw-away copy.

| # | Answer | Where |
|---|---|---|
| 1 | Carrier 1.0 / 140 and Fortress 1.0 / 190, as suggested. **Dreadnought 1.0 / 60 instead of the suggested 0.8 / 140**: on the real ship that one still changed sides at a 30 px offset and came within 38 px. Tests assert numbers. | 2.7, 2.8 |
| 2 | Only `steer_clear()` writes the side memory; a head-on row; own exhaust leaves the path identical | 2.8 |
| 3 | Release with room for the body, and detection by two rays at the body's width. Both together: every rocket passed at r 13 to 80 | 2.5 |
| 4 | The swap needs `pursuit_chance > 0`; a row for the fan | 2.5 |
| 5 | Exhaust and exempt hazards are left out | 2.13 |
| 6 | Centre first, 28 px apart, only while the bank is not armed, a time bound per side | 2.15 |
| 7 | The Carrier pushes out in every Open Space phase but the ram, at whole speed; a row with the player at 450 px | 2.7 |
| 8 | A ghost is not reported as cover; the sweep gets a branch | 2.10 |
| 9 | The first check is a real ray; rows assert "no round" | 2.2 |
| 10 | `TargetInfo.player(get_tree())`; clear outside a physics frame | 2.4, 2.5 |
| 11 | Launches fly together in rings | 2.5 |
| 12 | The boost leaves braking room and the row measures after it has settled | 2.14 |
| 13 | t12 lists 2.10, t8 lists 2.7 | `tasks.json` |

Found while measuring, not in the review: the Fortress never settled on a station near a wreck (2.7); the Gunship's boost overshot its cover by about 290 px, and 120 px behind it was too close for its own missiles (2.14); the energy torpedo passes through wrecks, so teaching it to go round them was dropped (2.5, 6); the drones' guard ended before the far-side drones arrived, at once in Assault, and by their own lose radius (2.15).

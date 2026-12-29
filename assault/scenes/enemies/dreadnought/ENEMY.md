# Dreadnought — the hunting boss you dismantle in any order you like

**Status:** Implemented

The Dreadnought is a large armoured warship, the Space Fortress's opposite: it hunts you on long arcs instead of holding a point, and it is built from eight breakable parts that you may destroy in any order. Choose what to break first (a weapon, an engine, the shield generator or the core), keep out of its broadsides and its charge, and shoot the core down to end it.

**Concepts:** [destructible parts](../../../../docs/game/systems/destructible_parts.md) · [boss phases](../../../../docs/game/systems/boss_phases.md) · [health and armour](../../../../docs/game/systems/health_and_armour.md) · [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md) · [squads](../../../../docs/game/systems/squads.md) · [encounters](../../../../docs/game/systems/encounters.md) · [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) · [hazards](../../../../docs/game/systems/hazards.md) · [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md) · [attack warnings](../../../../docs/game/systems/attack_warnings.md) · [projectiles](../../../../docs/game/systems/projectiles.md) · [difficulty](../../../../docs/game/systems/difficulty.md) · [scoring](../../../../docs/game/systems/scoring.md#base-points) · [bombs and the torpedo](../../projectiles/enemy_ordnance/BOMBS.md)

**On this page:** [Design](#design) · [Design checklist](#design-checklist) · [Stats](#stats) · [Implementation](#implementation)

Never call it a "station" in code, nodes or documents: Open Space already has "Fortuna Space Station" (a `MissionTrigger`).

## Design

### Behaviour

**Open Space.** In the hub it idles in a slow orbit round its post. When you come near it blinks, then hunts: it aims ahead of you and closes on a curve, never head-on, until it circles you at a middle distance with one broadside turned to you. It turns slowly, so a player at cruise speed out-circles it: that is the counterplay. It prefers the side whose broadside still lives and changes sides only now and then; with one engine lost it is forced to the dead engine's side at once, even when that broadside is a wreck, and its silent side then faces you. When you fly behind it for a moment, it fires its jets: a short burst of fast turning that swings the stern round (never while crippled, never in Assault). When you stay far away for a few seconds, or it is led far from its post, it goes home cold (weapons off, no wake) and does not notice you on the way. The let-go rule is on [encounters](../../../../docs/game/systems/encounters.md). Until then a chase is bounded only by that rule, so it can follow you into a neighbour's fight: an emergent mixed fight, intended.

**Engines lost.** With one engine lost it is slower, turns tightly toward the dead side and widely toward the live side, and its heading yaws and its hull crabs toward the dead side. With both gone it stops where it is and holds: only thrusters turn it, slowly, and they bring the broadside that still lives abeam to you (the bow once both broadsides are wrecks). Once the core is in critical state it moves faster (thrusters too).

**Steering round danger** (Open Space only). While it idles, notices, hunts, returns or recovers, it bends the heading it wants round wrecks, wells and other hazards and turns to it at its own rates, so it never slides sideways. Only the direction changes, never the speed, and its own exhaust changes nothing. Danger that appears inside its turning circle cannot be avoided. The ram ignores hazards, so it can be baited into a well; the crippled hold cannot steer and is dragged; Assault does not steer at all. The rule is on [hazards](../../../../docs/game/systems/hazards.md).

**Herding** (Open Space hunt only, not on Easy). With both broadsides live, or both dead, and a danger near you, it orbits the way that brings it sooner to the far side of that danger, with you in between, so getting away from the ship means moving towards the danger. A hull already close to that point keeps its side; a dead engine and a single live broadside still decide the side. A danger is a well, a reactor field or a lit anomaly; not a wreck, a jammer or any engine wake. Assault has no orbit to choose.

**Assault.** It enters straight down to the upper leg of a stadium in the top half of the resting view, then flies a counter-clockwise loop by pure pursuit: the upper leg leftwards (port facing down), the lower leg rightwards (starboard facing down). Both legs engage you below, sides alternating. It has no budget and no exit. With one engine lost the loop keeps its direction and shifts toward the dead side: the starboard engine lost puts it outside the stadium, the port engine lost inside. It is placed in no level.

**Armour and answers.** The hull is armour that refuses all damage (see [health and armour](../../../../docs/game/systems/health_and_armour.md)): a player bullet, rocket or asteroid that reaches the hull flashes white and flies on to the part behind it. Homing weapons aim at the nearest live part (the hull centre once none is left). It is never towed, repaired, warded or used as a laser blocker. It answers an EMP weakly, and not at all while it is dying ([jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md)). Its own beams, rings, puffs and escorts never hurt it; its own rockets hurt its parts once armed.

### Parts

It carries eight parts, each a separate target with its own health, in the hull's own space (the nose is local +y). Every part is vulnerable from the start: there are no locks and no weak-point prompt. How parts take damage is on [destructible parts](../../../../docs/game/systems/destructible_parts.md).

- **Torpedo tube** (bow): one energy torpedo. Destroying it silences the torpedo and releases two interceptors out of its wreck.
- **Missile rack** (forward of amidships): a fan of rockets. Destroying it silences the fan and releases two interceptors.
- **Two broadsides** (port and starboard, abeam): each fires rippling volleys on its own side. Destroying one makes that side safe and releases two interceptors; the silent side then faces you if you forced it.
- **Shield generator** (amidships, between the broadsides): makes a bubble that covers the core and both engines. Destroying it bares all three for good.
- **Core**: ends the fight when it dies; the hull's health bar is the core's. At low health it starts the critical state and the ram.
- **Two engines** (stern): one lost lists the ship; both lost cripple it. A live engine lays a burning wake and powers the ram.

| Target | What you gain | What it costs |
|---|---|---|
| a weapon | that attack goes silent for good | interceptors burst out of its wreck |
| an engine | one: lopsided, can only circle tightly toward the dead side; two: no movement, no wake, no ram | crossing the wake; two dead start the crippled frenzy |
| the shield generator | the bubble drops on core and both engines | it sits amidships between both broadsides |
| the core | the kill; at low health the critical state | bubbled while the generator lives; the critical state starts the ram |

The generator's light shows a shielded state (cyan) while it lives. The core and the engines are bubbled only while it lives; see the bubble rule on [health and armour](../../../../docs/game/systems/health_and_armour.md).

### Phase ladder

The order of destruction is free, so one ladder cannot express it: the ship runs two tracks at once ([boss phases](../../../../docs/game/systems/boss_phases.md)).

- **Hull track.** *Hunting* from the start. *Critical* when the core is low: the ram starts (with a live engine), a third attack may run at once, its weapons fire faster, it moves faster, the core light blinks orange (an overloading reactor) and cracks show on the hull.
- **Engine track.** *Twin engines* from the start. *Listing* when one engine is destroyed: slower and lopsided, list smoke on the dead side, the surviving engine overburns its wake. *Crippled* when both are gone: it holds where it stopped, the emergency lights strobe, the wake stops, no ram, and its weapons fire faster with a third attack allowed.

Nothing changes once it is dying: a part killed during the death sequence still steps a track but is not applied.

### Attacks

**Broadsides.** A side ripples: its three guns telegraph one after another, so a side volley is six shells. The narrow arcs fire roughly abeam while the hull's own turn walks the lanes across you. They hold fire while the jets burn or while the hull turns too fast, so the orbit is their window; the lane tip never moves faster than a player can dodge.

**Missile fan.** The rack fires a fan of five plain rockets in a spread. They are plain by design and die on cover.

**Torpedo.** The tube is a bow-chaser: it fires only when you are ahead of the bow, so in a steady orbit (you abeam) it is silent. It fires on the approach curve, whenever you cross ahead of the bow, during the ram's line-up, in the crippled hold once no broadside lives, and in Assault through the left-end turn. It fills the broadsides' silences, never a steady stream. What the torpedo is, how it steers and how it is shot down: [bombs and the torpedo](../../projectiles/enemy_ordnance/BOMBS.md).

**Turn-taking and caps.** The rack and the tube never fire in the same moment: one waits while the other's round is in flight, and a claim system makes them alternate. At most two parts commit to an attack at once (three in the critical or crippled state).

**Engine wake.** Each live engine lays burning puffs behind it while the ship is engaged; they burn you and other enemies but never the Dreadnought's own ships. See [hazards](../../../../docs/game/systems/hazards.md) and the [engine wake](../../hazards/engine_wake/HAZARD.md).

**The critical ram.** In the critical state with at least one engine it runs the Ram Corvette's cycle: it lines its nose up on you (slowly, a long turn), winds up while a lane is drawn on screen, freezes the line it will charge along, charges along it to just past you, and then recovers: the moment to punish it. The ram ignores hazards and, during the charge, also breaks placed structures. Never in the crippled state. The rules of the ram are on [boss phases](../../../../docs/game/systems/boss_phases.md#the-ram).

### Escorts

Each weapon part has a hidden breach bay. When the part is destroyed, its wreck light warns, then two Gatling Interceptors come out of an opening outside the hull on that part's side, and the bay is dead for good: one chance per weapon, no retry. The generator, the engines and the core have no bay. Only a limited number of escorts live at once, so four weapons killed in one second leave at most that number. They join the Dreadnought's own group, so the wake never burns them; the core's death scuttles them. How escorts act as a group is on [squads](../../../../docs/game/systems/squads.md).

### Death

When the core is destroyed the hull becomes a harmless corpse, every weapon powers down, escorts are scuttled, and a short death sequence of explosions plays; then the hull and its escort container are freed. It always leaves its broken hull as cover: three pieces, none solid under a ship ([wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md)). Each destroyed part (except the core) throws a chunk of debris that fades and frees itself.

### Telegraphs

- A broadside part's light is yellow while any of its guns telegraphs; off otherwise. An EMP, a suspension and the death turn it off.
- The tube shows a lock glow before it fires; the rack glows before the fan. Their part lights stay off. Colours: [attack warnings](../../../../docs/game/systems/attack_warnings.md).
- The ram: a lane is drawn from the bow; the engines' lights are yellow while the lane tracks and white from the moment the line freezes.
- The core light blinks orange in the critical state; list smoke marks the dead side; an emergency strobe shows the crippled state.
- A destroyed weapon's wreck light shows its bay's breach warning.

### Counterplay

- Out-circle it: it turns slower than you fly, and the torpedo is silent while you are abeam.
- Break weapons first to quiet attacks (at the price of interceptors), engines to slow it, or the generator to open the core.
- Cripple it and it only holds in place and turns slowly on its thrusters, so it can be circled without effort; its weapons still fire, faster than before.
- Deny the ram with a long turn: the line-up takes long, and a player abeam on the live side of a listing hull makes it crawl; step out of the lane once it freezes.
- In Open Space it herds you toward dangers (not on Easy), so check what lies between you and open space before you run; the ram can in turn be baited into a well.
- Behind it: a stern approach triggers its jets, and its wake burns there.

### Assault and Open Space

Open Space has the idle, the hunt, the leash and return, the jets, steering and herding. Assault has the entry and the stadium loop, no jets and no steering, and its guns fire only while their own pivot is inside the view. In both, every rung of both tracks is reached by damage.

### Difficulty

Higher levels shorten its cooldowns, the ram's wind-up and the jets' cooldown, let it lead you further, and allow more attacks at once; Easy turns herding off. The raised caps have no effect against one player (see the known gaps); only Easy's lower cap changes what you meet before the critical or crippled state. Values are in the second Stats table; the rule is on [difficulty](../../../../docs/game/systems/difficulty.md).

## Design checklist

**Combat verb:** What do you dismantle while it hunts you?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A 208 × 448 tapered slab with a bow tube, a rack, two long broadsides and a stern engine pair; wreck stumps shrink the outline. Drawn 208 × 448 (class 320–480, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | A `loiter_radius` 700 circle (closing from beyond 700 + `close_band` 300), one broadside abeam; broadsides and fan reach 900, the torpedo 1100. |
| 3 | Movement signature? | Long arcs: it closes on a curve and orbits at `cruise_speed` 120 and `turn_rate` 0.35; one engine lists it, none stops it. |
| 4 | How does it attack? | Six-shell rippling broadsides, a 5-rocket fan, a slow torpedo, a burning engine wake, and a ram in `critical` (`ram_speed` 560, `ram_damage` 35). |
| 5 | Player approaches from behind? | `jets_turn_factor` 2.5 for `jets_seconds` 1.5 swings the stern round after `jets_trigger` 1.5 s behind it; the engines lay a wake there. |
| 6 | Player boosts away? | It cannot catch a boost: beyond `lose_radius` 1800 for `lose_seconds` 4, or past `hunt_leash_radius` 1400, it goes home cold. |
| 7 | Fights off-screen? | Open Space: yes, no camera. Assault: each mount is silent while its own pivot is outside the view. |
| 8 | Retreat or reposition? | The leash return, the jets and a side switch at most once per `side_switch_min` 6 s; near a well it orbits to the far side of it (herding, not on Easy); no retreat in Assault. |
| 9 | Distinct telegraph? | A yellow light on a broadside while its guns telegraph, the torpedo's 1.0 s lock lamp, the rack's glow, the ram's `RamLane` with engine lights yellow while the lane tracks and white from the freeze of its line, and the core blinking orange in `critical`. |
| 10 | Does killing it change the encounter? | Per part: a weapon silences its attack and releases two Gatling Interceptors, an engine changes its path, the generator drops the bubble, the core ends it (`test_dreadnought.gd`, `test_dreadnought_reinforcements.gd`) and leaves its broken hull as cover (`test_wreck_spawning.gd`). |
| 11 | Works in Open Space without camera coordinates? | Yes: world space only, the hub's draw 22 (`test_dreadnought_movement.gd`, `test_mode_compatibility.gd`). Turns away from wrecks and wells along its nose (steering round danger). |
| 12 | Same behaviour in Assault, constrained and on a route? | Constrained by its own brain (`OWN` motion, no route): a stadium loop in the resting view and a ram stopped by an edge limit (`test_dreadnought_movement.gd`, `test_dreadnought_ram.gd`); every rung of both tracks is reached by damage in both worlds (`test_mode_compatibility.gd`). |
| 13 | Does its sprite communicate its state? | Yes: wreck stumps and chunks, sparks on a damaged part, list smoke on the dead side, an emergency strobe, critical cracks and the orange core light (`test_dreadnought_sprites.gd`). |
| 14 | Armour, shields, weak points? | An armoured hull refuses all damage; a generator bubble of `shield_capacity` 120 covers the core and engines; no locks and no weak-point prompt. |
| 15 | Works alone? | Yes: a boss. |
| 16 | Better combined with? | The interceptors its wrecked weapons release; no encounter adds allies to it. |
| 17 | Deterministic tests? | Yes: `test_dreadnought.gd`, `test_dreadnought_weapons.gd`, `test_dreadnought_ram.gd`, `test_dreadnought_wake.gd`, `test_dreadnought_density.gd`, `test_dreadnought_movement.gd`, `test_heavy_hazards.gd`, `test_gun_line_of_sight.gd`. Nothing was play-tested. |

**Known gaps:** the raised Hard caps do nothing against one player (a third weapon at once needs wider gun arcs and is not planned); it cannot steer round a danger that appears inside its turning circle, and its ram ignores hazards (both by design); the torpedo flies through cover ([BOMBS.md](../../projectiles/enemy_ordnance/BOMBS.md)); the fan is plain by design and dies on cover even at a player well behind it; beside a well or reactor field its herding cannot stop at the far point, so it turns back and forth about every 10 s and its broadsides stay quiet while it does (the plan reviewer's prototype: about half the broadside rounds at a moving player; not re-measured on the built ship); with one engine it clears a wreck only when the wreck is on its path (the prototype: 18-35 px from the hull centre with the wreck 60 px to one side); in Assault its stern piece can fall onto a fighter that stays at the hull's centre; in no level, and in Assault the camera pan can put the upper leg out of view (accepted: placement is level design); an Open Space attack can start outside the view with no warning (accepted: there is no off-screen marker).

## Stats

| Property | Value | Setting |
|---|---|---|
| Hull | rectangle 208 × 448, one sub-resource shared by the body, the root `HurtBox` and the `ContactHitBox`; root body layer 0 / mask 0 (blocks nothing, the mining laser included) | `RectangleShape2D` in `dreadnought.tscn` |
| Local axes | nose local **+y**, port local **+x**, starboard local −x (the Carrier's convention); `heading()` = `Vector2.DOWN.rotated(rotation)` | `Dreadnought.heading()` |
| Hull health | 900: no hit ever lowers it; it drops to 0 only when the core dies | `core_health` (the root `Health.max_health` and `max_health` equal it) |
| Contact damage | 25 while it is not charging (35 during the ram's CHARGE); armour profile, shove 260 | `collision_damage`, `ram_damage`; `ContactProfile.shove_speed` in `dreadnought.tscn` |
| Counts as escape | true; counts toward wave clear | `counts_as_escape`, `counts_toward_wave_clear` |
| Threat cost | 30 | `threat_cost` |
| Death wreck | always: three pieces of hull as cover | `wreck_chance` 1.0, `capital_wreck` = `dreadnought` |
| Hazards | avoidance 1.0, margin 60, look-ahead 4.0 s, resistance 0.85 (39 px/s of drift 90 px from the hub well's centre), copied onto the mover by `BaseEnemy`; `EnemyMover.hazard_fine_drift` on, or the 0.5 px/s drift snap would cancel a weak pull | `hazard_avoidance`, `hazard_margin`, `avoid_lookahead`, `hazard_resistance`; `EnemyMover.hazard_fine_drift` in `dreadnought.tscn` |
| Mover | `turn_lerp` 0, acceleration and braking 0, `max_turn_rate` 2.5 (above every brain rate, so the brain's heading turn is the only thing that bends its path), constraint mode AUTO (the Assault corridor filter; a no-op once inside, the stadium lies within it) | `EnemyMover` in `dreadnought.tscn` |
| Death sequence | 2.4 s, 10 blasts, blast spread radius 150 | `death_sequence_duration`, `death_blast_count`; `DeathSequence.blast_spread_radius` in `dreadnought.tscn` |
| EMP | every source's window × 0.4; a no-op while dying (it still answers, so an EMP Blast never process-disables the wreck) | `emp_factor` |
| Rocket clear radius | half the hull diagonal + 8 ≈ 254.97 px: a plain rocket of its own arms only beyond it | `Dreadnought.ROCKET_CLEARANCE` 8.0 |
| Hurtbox layer / mask | 512 / 1121 | `HurtBox` in `dreadnought.tscn` |
| Bubble | capacity 120; refill after 3.0 s in 4.0 s; 6.0 s down after a break; drawn 10 px over the part's half-diagonal | `shield_capacity`, `shield_regen_delay`, `shield_regen_seconds`, `shield_reboot_seconds`, `shield_pad` |
| Blasts, mines, EMP reach | measured from the hull, not the centre; the nearest open part pays, once per pulse; nothing with every open part gone or while dying; its own wake never burns it | `HullReach` ([hazards](../../../../docs/game/systems/hazards.md)) |

Points are on [scoring](../../../../docs/game/systems/scoring.md#base-points).

### Parts

Every part has a `Sprite`, a `HurtBox` (a rectangle), a `HomingPoint` at its centre and a `Light`, `hull_share` 0, and lies inside the hull rectangle. All start open (no locks).

| Part (id) | Role | Health | Centre | Hurtbox | Bubble | Setting |
|---|---|---|---|---|---|---|
| `TorpedoTube` (`torpedo_tube`) | weapon | 200 | (0, +196) | 40 × 48 | — | `torpedo_tube_health` |
| `MissileRack` (`missile_rack`) | weapon | 220 | (0, +110) | 56 × 48 | — | `missile_rack_health` |
| `BroadsidePort` (`broadside_port`) | weapon | 260 | (+84, +20) | 40 × 176 | — | `broadside_health` |
| `BroadsideStarboard` (`broadside_starboard`) | weapon | 260 | (−84, +20) | 40 × 176 | — | `broadside_health` |
| `ShieldGenerator` (`shield_generator`) | weak point | 160 | (0, +30) | 48 × 48 | makes it | `shield_generator_health` |
| `Core` (`core`) | core | 900 | (0, −70) | 72 × 72 | yes | `core_health` |
| `EnginePort` (`engine_port`) | engine | 240 | (+56, −192) | 64 × 64 | yes | `engine_health` |
| `EngineStarboard` (`engine_starboard`) | engine | 240 | (−56, −192) | 64 × 64 | yes | `engine_health` |

Health comes from the config, written by the root over the scene's values, the part `Health` included. Each engine has a `WakePoint` (`Marker2D`) at hull-local (±56, −264), outside the hull.

### Phase thresholds and timings

| Property | Value | Setting |
|---|---|---|
| Critical | core at or below 0.35 of its health (315 of 900); the config wins over the scene's phase value | `critical_core_ratio` |
| Listing | one engine destroyed | `EngineDriver` phase `listing` |
| Crippled | both engines destroyed | `EngineDriver` phase `crippled` |
| Attacks at once | 2; 3 once `critical` or `crippled` has been entered (a later entry on the other track never lowers it) | `max_concurrent_attacks`, `critical_max_concurrent_attacks` |
| Core light blink (critical) | 0.25 s, VENTING (orange) / OFF | `core_blink_period` |
| Emergency strobe (crippled) | 0.2 s | `emergency_strobe_period` |

### Movement

| Property | Value | Setting |
|---|---|---|
| Hunt speed and turn rate | 120 px/s at 0.35 rad/s: a full turn is ≈ 343 px | `cruise_speed`, `turn_rate` |
| Idle ring | radius 300 at 50 px/s | `idle_radius`, `idle_speed` |
| Notice | sees you within 1100 px of the hull; hunts after 0.8 s | `perceive_radius`, `notice_time` |
| Hunt lead | aims 1.0 s ahead of you | `hunt_lead` |
| Loiter circle and band | circle 700 px; closes from beyond 700 + 300 | `loiter_radius`, `close_band` |
| Radial correction | `clamp((d − 700) × 0.002, ±0.6)` rad | `radial_gain`, `radial_correction_max` |
| Side switch | at most once per 6 s; seeded 50 / 50 at spawn | `side_switch_min` |
| Jets | you within ±40° of the stern and 1000 px for 1.5 s, cooldown 8 s ready (counted from each firing) → turn rates × 2.5 for 1.5 s | `stern_arc_deg` 40, `jets_trigger`, `jets_seconds`, `jets_turn_factor`, `jets_cooldown` |
| Let-go | you beyond 1800 px of the hull for 4 s, or the hull beyond 1400 px of its anchor; home at 90 px/s; IDLE again within the idle radius | `lose_radius`, `lose_seconds`, `hunt_leash_radius`, `return_speed` |
| Avoidance look-ahead | 4.0 s | `avoid_lookahead` |
| Herding | within 900 px of you; a hull within 20° of the far point keeps its side | `herd_range`, `herd_settle_deg`, `herds` |
| Critical | speed × 1.15 (twin or one engine); thrusters × 1.5 (crippled) | `critical_speed_factor`, `critical_thruster_factor` |

**Engine loss**

| | twin engines | one engine (`listing`) | none (`crippled`) |
|---|---|---|---|
| speed | × 1 | × 0.65 (`one_engine_speed`) | 0: holds where it stopped |
| turning | 0.35 rad/s both ways | toward the dead side × 1.0, toward the live side × 0.5 (`one_engine_live_turn`) | thrusters only, 0.12 rad/s (`thruster_turn_rate`) |
| yaw / crab | — | the heading yaws toward the dead side at 0.05 rad/s (`one_engine_yaw_bias`); the hull crabs toward it at 18 px/s (`one_engine_drift`) | — |

With one engine a full turn toward the dead side is ≈ 200 px across, toward the live side ≈ 640 px (radius `sqrt(v² + drift²) / ω`, ratio `(turn_rate + bias) / (turn_rate × live − bias)` = 3.2).

**Assault stadium**

| Property | Value | Setting |
|---|---|---|
| Entry | straight down at 140 px/s to the upper leg | `assault_enter_speed` |
| Legs | world y 160 (leftwards) and 400 (rightwards), x = spawn x ± 380; ends of radius (400 − 160) / 2 = 120 (derived) | `assault_leg_high_y`, `assault_leg_low_y`, `assault_sweep_half_width` |
| Loop | 90 px/s at up to 0.9 rad/s, pure pursuit 120 px ahead; the hull stays within y 152–408 | `assault_cruise_speed`, `assault_turn_rate`, `assault_track_lookahead` |
| Crab effect | one engine lost shifts the loop ≈ 40 px toward the dead side: starboard lost ≈ 40 px outside (upper leg ≈ y 122), port lost ≈ 40 px inside (legs ≈ y 199 / 361); with the crab zeroed the slow live-side end turns would overshoot the legs by ≈ 50 px | derived from `one_engine_drift` |

### Weapons

Every slot authors `pool_period_factor` 0.45 (= the two cuts below).

| Part | Slots (tick order) | Mount | Arc (slot overrides; bearings local: 0 = port abeam, 90 = bow) | Setting |
|---|---|---|---|---|
| `broadside_port` | `Bow` (part-local y +60), `Mid`, `Stern` (−60) | HEAVY_CANNON: Heavy Shell 220 px/s, 2 shells 0.35 s apart, 0.7 s charge, range 900 | 40° about port abeam (rest 0) | `broadside_cooldown_seconds` 3.2, written after the build, only upward from the scene's; mount scene `heavy_cannon_mount.tscn` (cooldown 3.2) |
| `broadside_starboard` | same | HEAVY_CANNON | 40° about starboard abeam (rest 180) | same |
| `missile_rack` | `Slot0` | MISSILE_FAN: 5 DUMB rockets over 40°, 0.5 s charge, cooldown 6.0, range 900 | 360 | `missile_fan_mount.tscn` |
| `torpedo_tube` | `Slot0` | TORPEDO_TUBE: one energy torpedo, `launch_speed` 160, `charge_seconds` 1.0 (the lock glow), cooldown 7.0, range 1100 | 110 (±55°) about the bow (rest 90) | `torpedo_tube_mount.tscn`, variant 10; slot `traverse_deg_override` 110 |

| Property | Value | Setting |
|---|---|---|
| Side volley | 6 shells; telegraph entries at 0, 0.25, 0.5 s and first shells at 0.70, 0.95, 1.20 s | `broadside_ripple_gap` 0.25 |
| Broadside fire hold | holds while the jets burn or while the commanded turn exceeds 0.30 rad/s (the hunting orbit commands ≈ 0.17, the listing orbit ≈ 0.14, measured; jets 0.875 and the Assault U-turns 0.75 do hold) | `broadside_fire_turn_cap` |
| Fairness | the lane tip at range moves at most 0.30 × 900 = 270 px/s ≤ 0.8 × the slower player's `cruise_speed()` (fighter 360 → 288; Open Space ship 420 → 336) | derived |
| Ordnance turn grace | the claim of the turn lapses after 1.0 s without asking | `ordnance_turn_grace` |
| Cooldown cuts | `crippled` × 0.6 once, `critical` × 0.75 once (0.45 together, either order; a wrecked part's mount is never cut; the mount scenes are never written) | `crippled_cooldown_factor`, `critical_cooldown_factor` |
| Torpedo window (Open Space approach) | d ≈ 1257 → ≈ 1000 from the hull, ≈ 2.6 s at ≈ 97 px/s closing speed; the tube's pivot is 196 px ahead of the centre | derived from `loiter_radius`, `close_band` |

### Engine wake and ram

| Property | Value | Setting |
|---|---|---|
| Puff spacing | one `EngineWake` puff every 48 px each live engine travels | `wake_spacing` (risk lever: 48 → 64) |
| Live cap | 40 of its own puffs | `wake_max_live` |
| `listing` overburn | radius, damage radius and life × 1.3 | `listing_wake_radius_factor`, `listing_wake_life_factor` |
| Ram start | 2.0 s after `critical` entry, 8.0 s after a completed cycle, 2.0 s after an abort | `ram_first_delay`, `ram_cooldown`, `ram_retry_delay` |
| LINE_UP | speed × 0.5, turns at the side rates × 2.5; ends within 8° of the aim; cap 6.5 s (the player abeam on a listing hull's live side needs 5.68 s measured) | `ram_line_up_speed_factor`, `jets_turn_factor`, `ram_aim_tolerance_deg`, `ram_line_up_cap` |
| Ram aim | player at the clamped lead 0.15–0.6 s; Assault clamped within 50° of straight down | `ram_lead_min`, `ram_lead_max`, `assault_ram_max_from_vertical` |
| WIND_UP | 1.2 s, speed × 0.3; the line keeps turning for the first 0.4 of it, then freezes | `ram_wind_up_seconds`, `ram_wind_up_speed_factor`, `ram_track_fraction` |
| CHARGE | 560 px/s to a fixed end point at min(distance + 300 (Assault 150), 560 × 2.0 = 1120, the edge limit); contact damage 35 | `ram_speed`, `ram_overshoot`, `assault_ram_overshoot`, `ram_max_time`, `ram_damage` |
| Assault edge limit | the hull stays 16 px inside the projectile rect, tested on its bounding circle (half-diagonal 247 px) | `assault_ram_edge_margin` |
| RECOVER | 2.0 s, speed × 0.5 | `ram_recover_seconds`, `ram_recover_speed_factor` |
| Frozen lane | wind-up × (1 − track fraction) = 0.72 s outlasts (104 + the player's hurt radius) / its `cruise_speed()` + 0.25 s for both player scenes | derived |

### Escorts

| Property | Value | Setting |
|---|---|---|
| Per bay | 2 Gatling Interceptors, Open Space and Assault alike; door light 0.8 s, then they come out; doors stay open 0.6 s | `count`, `assault_count`, `door_seconds`, `open_hold_seconds` on each `Bay` in `dreadnought.tscn` |
| Live caps | 6 in Open Space, 4 in Assault | `escort_cap_open_space`, `escort_cap_assault` |
| Launch boost | 300 px/s for 0.4 s | `escort_boost_speed`, `escort_boost_seconds` |
| Mouths (hull-local) | tube (0, +250), rack (+130, +110), broadsides (±132, +20): all outside the hull rectangle | `Mouth` positions in `dreadnought.tscn` |

### Debris

| Property | Value | Setting |
|---|---|---|
| Chunk speed and spin | 60–90 px/s outward from the hull centre, spin up to 3.0, deceleration 40 px/s² | `CHUNK_SPEED_MIN`, `CHUNK_SPEED_MAX`, `CHUNK_SPIN_MAX`, `deceleration` |
| Chunk life | 2.5 s, fading over its last 1.0 s | `lifetime`, `fade_seconds` in `dreadnought_chunk.gd` |

### Difficulty

Easy / Normal / Hard / Very Hard. The rule is on [difficulty](../../../../docs/game/systems/difficulty.md).

| Property | Easy | Normal | Hard | Very Hard | Setting |
|---|---|---|---|---|---|
| Broadside cooldown (s) | 4.16 | 3.2 | 2.56 | 2.4 | `broadside_cooldown_seconds` (the same factor as the mounts it is written onto) |
| Ram wind-up (s) | 1.56 | 1.2 | 1.02 | 1.0 | `ram_wind_up_seconds` (floor 1.0: the frozen lane `wind_up × (1 − ram_track_fraction)` must stay ≥ 0.576 s for the Assault fighter; `ram_track_fraction` is never tuned) |
| Ram cooldown (s) | 10.4 | 8 | 6.4 | 6 | `ram_cooldown` |
| Jets cooldown (s) | 10.4 | 8 | 6.4 | 6 | `jets_cooldown` |
| Ram lead (s) | 0.09–0.36 | 0.15–0.6 | 0.18–0.72 | 0.18–0.72 | `ram_lead_min`, `ram_lead_max` |
| Hunt lead (s) | 0.6 | 1.0 | 1.2 | 1.2 | `hunt_lead` |
| Herding | off | on | on | on | `herds` |
| Attacks at once | 1 | 2 | 3 | 3 | `max_concurrent_attacks` |
| Attacks at once, critical | 2 | 3 | 4 | 4 | `critical_max_concurrent_attacks` |

The eight mounts and their rockets also follow the [mount table](../defense_turret/ENEMY.md). **The raised caps have no effect against one player:** the two broadsides face opposite ways and the rack and tube take turns, so at most two parts (one side + rack or tube) can commit on one target; only Easy's 1 before `critical` / `crippled` changes what the player meets. Gate `test_difficulty_heavies.gd`.

## Implementation

### Scene

`dreadnought.tscn`, root `Dreadnought` (`dreadnought.gd`, a `CharacterBody2D` that extends `BaseEnemy`), config `dreadnought_config.tres` (`DreadnoughtConfig`, flat). Children: the body, `Sprite2D`, `HurtBox`, `Health`, `HitFlashAnimationPlayer`, `ContactHitBox`, `ContactProfile`, `EnemyMover`, `Brain` (`DreadnoughtBrain`), `HullCrusher`, `ModularHull`, `PhaseDriver` and `EngineDriver`, `DeathSequence` (`BossDeathSequence`), `ListSmoke`, `EmergencyLights`, `CriticalOverlay`, `Modules` (the eight parts, each with a `Sprite`, `HurtBox`, `HomingPoint` and `Light`; the weapon parts also a `MountSlots` and a `Bay`). A weapon part's `Light` is drawn after its `MountSlots`, over the gun heads. The hull itself has no `StateLight`: its parts' lights are the cue. Group `enemies` and its owner group `dreadnought_<instance id>` (its own beams, rings, puffs and escorts never hurt the owner set; its own rockets hurt its parts once armed, see [friendly fire](../../../../docs/game/systems/projectiles.md#friendly-fire)).

Duck-typed answers: the hull is armour (the fortress / Carrier rule): `deflects_hit()` / `is_armored()` true, so a player bullet, rocket or asteroid that reaches the hull is refused (`armor_deflected(damage)`, a white flash, no HP lost) and a projectile flies on to the part behind it. `homing_point(from)` = the nearest live part's centre (the hull centre once none is left). `is_laser_blocking()`, `can_be_repaired()`, `accepts_ward()` false; tow refused in every brain phase; `launch_velocity()` = its velocity; `rocket_clear_radius()` = half the hull diagonal + 8 ≈ 254.97 px.

**Art.** `assault/assets/sprites/enemies/dreadnought/`, every texture at scale 1 and exactly the size of its frozen hurtbox, strictly top-down, nose down (local +y is image down, port is image right), one palette (ink / dark navy / maroon accents / cool blue edge light; wrecks are charred greys with ember pixels), each under 90 % opaque. **Hand-drawn through the PixelLab workbench** (`pixelart_workbench draw`), not generated: a drawn sprite is exactly as large as its hurtbox and the hull's sockets are exact.
- `dreadnought_hull.png` 208 × 448: tapered bow, broad stern, an **empty (fully transparent) socket under every part**, so a wreck stump that covers less than its intact art lets the silhouette shrink. About 56 % opaque.
- Per part an intact and a `_wreck` stump (`torpedo_tube`, `missile_rack`, `broadside` ×2 mirrored with `flip_h` on the starboard side, `shield_generator`, `core`, `engine` ×2 likewise); every stump covers under 75 % of its intact art. Mount heads are not drawn here (each mount variant owns its head).
- `engine_plume.png` 24 × 40 on a `Plume` `Sprite2D` **child of each engine part** (`show_behind_parent`, at (0, −50)); a wrecked engine frees its plume (`Dreadnought._on_part_destroyed`). `list_smoke.png` 32 × 48 on `ListSmoke/Port` and `/Starboard` (drawn trailing away from the bow, no rotation), `critical_overlay.png` 208 × 448 (`CriticalOverlay/Overlay`, scale 1, translucent cracks and scorch). The `EmergencyLights` use the fortress `thruster.png`.
- **`DreadnoughtChunk`** (`dreadnought_chunk.gd` / `.tscn`, a `Sprite2D` with `top_level`): when a part is destroyed (never while dying, so never for the core) the root adds ONE as its own **child**, deferred (`_throw_chunk.call_deferred(...)`, built in the deferred call so a boss freed first leaves nothing), at the part's global position, flung outward from the hull centre with a spin, decelerating, fading over its last second and freeing itself from its own `_process` clock. No collision object, no hazard registration, no group, no damage. Its speed and spin come from a separate `RandomNumberGenerator` seeded `rng_seed ^ CHUNK_SEED_SALT`, so losing a part never shifts the brain's own draw sequence. Three chunk textures: `chunk_weapon.png`, `chunk_generator.png`, `chunk_engine.png`.

### Brain and phases

`DreadnoughtBrain`: `enum Phase { IDLE, NOTICING, RETURNING, ENTER, HUNT, LINE_UP, WIND_UP, CHARGE, RECOVER, HOLD }` (append-only; engaged = HUNT … HOLD). `phase` is a **field** (a `phase()` method cannot coexist with it in GDScript, and the every-phase tow sweep writes it). API: `bind(host, hull, reinforcements)`, `on_boss_phase(track, id)`, `boss_phase(track)`, `attack_cap()`, `attack_gate_for(part_id)` (bound per WEAPON mount by `wire_mounts()`; the five rules under *Weapons*), `committed_parts()`, `silence()`, `on_emp_started()`, `is_engaged()`, `jets_active()` (true while the jets burn, and through LINE_UP), `heading()` (the brain's heading once ticked, the rotation before), the three snapshot getters, `accepts_tow()` false, `engaged_side()`, `stadium_centre_x()`, the static `turn_asym()` / `port_of()`, the `anchor_idle` field and the `turn_request` test seam (`TurnRequest { NONE, PORT, STARBOARD, STRAIGHT }`: a fixed full turn, or the heading held), `wire_mounts()` (called once by the root after `build_mounts()`), `live_own_rockets()`, `live_own_torpedoes()`, `commanded_turn_rate()`, `cooldown_factor()`, `wakes_spawned()` / `wakes_skipped()` and the ram API (see *The critical ram*). `tick()` runs the movement, then the weapons, then the wake, then the bays. It only requests (`request_velocity`, `face_toward`); it never writes velocity or rotation (a mount writes only its own rotation).

The brain keeps one unit heading (authoritative once it has ticked) and each tick turns it toward a wanted direction at **per-side** rates, adds the yaw bias, then requests `heading × speed + drift` and faces along the heading. The velocity always runs along the nose (plus the listing crab): a ship, never an orbit anchor sliding the hull sideways. Every number is in the config groups `Movement`, `Engine loss` and `Assault`. Read `brain.heading()` for where it points, never the hull rotation.

**Open Space hunt.** `patrol_anchor` (default: the spawn) is the hunting zone's centre.
- IDLE / NOTICING: a slow orbit round the anchor; `AnchorIdle` notices the player within `perceive_radius` of the hull and hunts after `notice_time`.
- HUNT: aim at the player's position `hunt_lead` ahead. Beyond `loiter_radius + close_band` it steers for the tangent point of the 700 px circle on its **engaged side** (it closes on a curve, never head-on); inside, it flies that circle's tangent turned toward the player by `clamp((d − 700) × radial_gain, ±0.6)` rad. Clockwise engages starboard, counter-clockwise port.
- The engaged side prefers the side whose broadside lives (both or neither: keep, or herding below), at most one switch per `side_switch_min`; seeded 50 / 50 at spawn (`engaged_side()`, +1 port / −1 starboard). In `listing` it is forced to the dead engine's side at once, even when that broadside is a wreck.
- Jets: counted from each firing; `jets_active()`. Never while crippled, never in Assault.
- RETURNING (not engaged: weapons cold, no wake): the player beyond `lose_radius` of the hull for `lose_seconds`, or the hull beyond `hunt_leash_radius` of the anchor → home at `return_speed`; IDLE again within `idle_radius`. After the hand-over to HUNT the brain drops its `AnchorIdle` and counts the lose time itself; it does not re-notice on the way (a hull that re-noticed at the leash edge would flap there). `start_engaged` (the test fixture's default) skips the idle and is never leashed. No player: HUNT flies the idle orbit. Its encounter keeps its own return and leash rules ([encounters](../../../../docs/game/systems/encounters.md)).

**Engine loss changes the path** (`listing` / `crippled`, written in `on_boss_phase()` only; `movement_snapshot()` = `[speed_factor, turn_factor_port, turn_factor_starboard, yaw_bias, translation_enabled, thruster_turn_rate, ram_enabled]`). In HOLD the thrusters bring the engaged broadside abeam to the player (the bow once both broadsides are wrecks); no player: it holds its heading. Crippled during the Assault ENTER finishes the entry first.

**Steering round danger, Open Space only.** In IDLE, NOTICING, HUNT, RETURNING and RECOVER the brain bends the heading it **wants** round wrecks, wells and other hazards (`EnemyMover.steer_clear()`, looking `avoid_lookahead` ahead) and turns to it at its own rates, so it never slides sideways; the mover's own avoidance stage is off (`avoid_by_heading`), and the mover remembers which side was chosen, so a jinking player does not make it dither into the wreck. The heading is replaced only when something is in the way. From dead ahead it keeps hull centre to edge at least 105 px (half its width is 104) past a wreck of r 25 or 65 or a well; listing, at least 55 px. The ram (LINE_UP, WIND_UP, CHARGE) ignores hazards, the crippled HOLD cannot steer and is dragged, and Assault does not steer at all.

**Herding, Open Space HUNT only** (`_herd_side()`; RECOVER included; not on Easy, `herds` false). `side_switch_min` still limits switches; `listing` and a single live broadside still decide. A danger is what `Hazards.dangers_around()` returns.

**Assault: a stadium loop in the top half of the resting view.** `ENTER` then HUNT: see the Assault table under Stats. The loop is world-anchored, centred on the spawn x.

**Known Assault limits (it is in no level; whoever places it must deal with these):**
- **The camera's vertical pan.** "Inside the view" holds only while the camera rests. `ArenaCamera` follows the player (±30 px dead zone, up to 380 px), so a low-flying player drags the view down: with the player at y 650 the view top is ≈ y 260, at level 1's player start (y 542) ≈ y 152. The upper leg's hull is at y 56–264 (≈ 18–226 when listing outward), so for much of the loop it is partly or wholly above the view and, by the in-view rule, its mounts are silent: roughly half the loop is then a quiet climb. The fortress (hold y 180) shares this. The stadium is world-anchored; fitting it to the moving view (or to the player's x) is not built. The hand-ticked rows never move the camera (the worst case for density).
- **The spawn x.** The stadium is centred on the spawn x; the hull stays inside `EnemyWorld.projectile_world_rect()` at the leg ends only for a centre x of ≈ 440–840 (`.at(x, y)` x ≈ −100…100). Not clamped.

### Part nodes

Every part is an `EnemyModule` under `Modules/` with `starts_vulnerable` true; `ModularHull` sits beside it and routes hits. The hull is armour, so a hit that reaches it is refused and the projectile flies on to the part behind it. HP comes from the config (written by the root over the scene's values, part `Health` included). Blasts are measured from the hull, not the centre, and the nearest open part pays; another ship's beam or ring crossing the hull is paid by the open part it crosses (nearest the emitter), one hit per `rehit_interval` or ring; with none crossed the armour only flashes. Its own never touch it (`beam_hurt_boxes()`). `HullCrusher`: the hull breaks any wreck a ship left that touches it, at no cost to itself (an explosive one still blows up); **during the ram's charge** it breaks placed structures too. Not while dying; a ghost piece is left until solid. A part's `hull_share` is 0, so no hit lowers the hull's `Health`.

**The bubble** is one `ShieldSector` (`global/boss/shield_sector.gd`): generator `shield_generator`, protected core and both engines, from the config (`shield_capacity`, `shield_regen_delay`, `shield_regen_seconds`, `shield_reboot_seconds`, `shield_pad`). The generator's light shows `SHIELDED` (cyan) while it lives. The generator's death bares all three for good, in the same call.

### Phase driver

Two ordinary `BossPhaseDriver` nodes on the root.

| Node | Track | Phases | Declared `changes` |
|---|---|---|---|
| `PhaseDriver` | `&"hull"` | `hunting` START → `critical` (core ≤ `critical_core_ratio` 0.35) | `critical`: MOVEMENT, ATTACKS, VISUALS |
| `EngineDriver` | `&"engines"` | `twin_engines` START → `listing` (1 engine destroyed) → `crippled` (both) | `listing`: MOVEMENT, ARENA, VISUALS; `crippled`: MOVEMENT, ATTACKS, ARENA, VISUALS |

The root connects each driver's `phase_entered` with its track bound and forwards every entry to `DreadnoughtBrain.on_boss_phase(track, phase_id)`, then applies its visuals; **nothing is applied once dying** (a part killed during the death sequence still steps a track). `BossReinforcements` binds `PhaseDriver`.

Visuals:
- `listing`: `dead_engine_side()` is written (+1 port, −1 starboard) and that side's `ListSmoke/Port` or `ListSmoke/Starboard` sprite shows.
- `crippled`: `dead_engine_side()` back to 0 (both dead); `EmergencyLights` strobes (`visible` toggled every `emergency_strobe_period` from `_process`).
- `critical`: the core `Light` blinks VENTING (orange, an overloading reactor; white is the engines' real ram) / OFF every `core_blink_period` (never over a wreck) and `CriticalOverlay` shows.

The brain's attack cap (`attack_cap()`): `max_concurrent_attacks`, `critical_max_concurrent_attacks` once `critical` **or** `crippled` has been entered (a later entry on the other track never lowers it).

**`phase_snapshot()`** (phase-driven fields only): `movement` (see *Brain and phases*), `attacks` (see *Weapons*), `arena` (see *Engine wake*); `vulnerable` is always `[]` (no locks); `reinforcements` is `[activated bay ids, 0]` (constant); `visuals` is `[list smoke side, emergency lights mode, core light mode, critical overlay]` — the fields the handler set, never a live light.

### Reinforcement bays

Each WEAPON part carries a `Bay` (`ReinforcementBay`, trigger `ON_OWN_DESTROYED`, `bay_id` = the part id) with a `Mouth` outside the 208 × 448 hull rectangle on that part's side: torpedo tube (0, +250) ahead of the bow, missile rack (+130, +110) off the port side, broadsides (±132, +20) abeam. When the part is destroyed the bay breaches once: the wreck's `Light` goes CHARGING for `door_seconds` 0.8, then 2 Gatling Interceptors (`gatling_interceptor.tscn`, Open Space and Assault alike) come out of the `Mouth`, the doors stay open 0.6 s, the light returns to OFF and the bay is dead for good (one chance, no retry). The shield generator, engines and core have no bay. Caps: 6 live escorts in Open Space, 4 in Assault (`escort_cap_open_space` / `escort_cap_assault`), so four weapons killed in one second leave at most the cap alive and the refused breaches counted in `skipped()`. The brain ticks `BossReinforcements` while engaged; `on_emp_started()` holds it (a breach caught mid-OPENING resumes after the window, from the start of the door time); the core's death scuttles the live escorts and, because the suspended brain no longer ticks, a breach still queued launches nothing. Escorts sit in `<name>Escorts`, in the owner group (the wake never burns them), and are announced on `EventBus.boss_escort_spawned` (scored by the boss path, never `enemy_spawned_orphan`). The measured first round of a launched Assault pair needs no `config_overrides` (inside the 3 s rule). Gate: `tests/integration/test_dreadnought_reinforcements.gd`.

### Weapons

`MountSlots` under the four WEAPON parts, built by `ModularHull.build_mounts()` in the root's `_ready()` (pools are root children, so rounds land in the Dreadnought's parent container), then wired by `DreadnoughtBrain.wire_mounts()`. A part's death UNPOWERS its mounts in the same call: **killing a weapon silences exactly that attack** (a dead broadside leaves its side safe). The mount table is under Stats.

**Broadsides.** With all three mounts ready the brain's tick order (bow → mid → stern) and the ripple rule give the telegraph entries and shell times in Stats; **a side volley is 6 shells**, and a side counts once against the cap. They **hold fire while the jets burn or while the brain's commanded turn exceeds `broadside_fire_turn_cap`** (a telegraph drops back to TRACK, a burst stops).

**Warning light.** A broadside part's `Light` is yellow (CHARGING) while any of its three mounts is in TELEGRAPH, off otherwise (`_update_broadside_lights()`, written on a change; a wreck is skipped, its light then belongs to its bay's breach warning). An EMP, a suspension and the death turn it off. The torpedo tube and the missile rack keep their own lamps; their part lights stay off.

**The torpedo tube is a bow-chaser.** Its 110° arc is centred on the nose, and **every angle and range is measured from the tube's own pivot**, the `torpedo_tube` part at local (0, +196), 196 px ahead of the hull centre — not from the hull centre (`TurretMount` tests the arc and `fire_range` from the mount's global position). In a steady orbit the player is abeam (≈ 90° off the nose) and the tube is silent. It fires:
- **Open Space, on the approach curve:** the brain steers for the tangent point of the 700 px loiter circle, so the player sits 700 px off the heading line, `f = sqrt(d² − 700²)` ahead of the hull centre at hull distance `d`: from the tube `atan(700 / (f − 196))` off the nose and `sqrt(700² + (f − 196)²)` away. In range (≤ 1100 from the tube) from d ≈ 1257 (39.5° off); inside ±55° down to d ≈ 980, but tangent steering ends at `loiter_radius + close_band` = 1000, so the window is **d ≈ 1257 → ≈ 1000, ≈ 2.6 s** at the approach's ≈ 97 px/s closing speed: room for its 1.0 s lock.
- whenever the player crosses ahead of the bow; during the ram's LINE_UP; in `crippled` HOLD once no broadside lives (the thrusters then turn the bow on); and in **Assault** through the left-end U-turn (heading left → down → right): the bow is within ±55° of a player below the leg end for ≈ 110° of the 180° turn, ≈ 2.6 s of the ≈ 4.2 s U-turn.

It fills the broadsides' silences, never a steady stream (7.0 s cooldown: ≤ 0.125 launches/s). What the torpedo is, how it steers and how it is shot down: [BOMBS.md](../../projectiles/enemy_ordnance/BOMBS.md).

**The per-part gate** (`attack_gate_for(part_id)`, bound per mount as `attack_gate_for.bind(id)`; asked only on a mount's TRACK → TELEGRAPH step), in order:
1. **Ram:** nothing in WIND_UP or CHARGE, no fan in LINE_UP (see *The critical ram*).
2. **Own ordnance apart in time:** the rack waits while the tube is committed or an own torpedo flies; the tube while the rack is committed or an own fan rocket flies (`live_own_rockets()` / `live_own_torpedoes()`, counted from each mount's `round_fired` to the projectile's `expired`). Why: a fan rocket's HitBox (32, mask 128 | 512) sees its own torpedo's HurtBox (512) and detonates on it for its 16 impact damage, and a rocket-side owner skip would not help (the torpedo's HurtBox applies the hit on its own). **Turn-taking:** the one refused here *claims the turn* while it keeps asking (every tick it is ready); the other is refused meanwhile, and the claim ends when the claimant telegraphs or has not asked for `ordnance_turn_grace` (a claimant asks only while aimed inside its ±4° / ±5° cone, which a jinking player's lead point leaves for a few ticks). So the two alternate, parked or moving. Without it, at the cut cooldowns the rack's 3.2 s period is shorter than its rocket's 4 s life and the tube's 4.15 s shorter than the torpedo's 10 s, and whichever fired first would keep the other silent for good.
3. **Ripple:** a broadside mount waits `broadside_ripple_gap` after its side's last TELEGRAPH entry.
4. **Already committed:** a part with a mount in TELEGRAPH or FIRE may go on (a side counts once).
5. **Cap:** `committed_parts() < attack_cap()`. The rack and the tube spend no tick in FIRE, so they are committed only through their charges (0.5 s / 1.0 s).

**When it fires** (`_tick_weapons`, after the movement each tick): only while engaged (HUNT … HOLD) with a player (else every mount scans: IDLE, NOTICING, RETURNING, ENTER); never under EMP; only with that gun's own `TurretMount.line_clear()` (a ray from its muzzle, so one broadside gun can be covered while the other two fire; physics frame only; the rack and the tube fire past cover); in **Assault only while the mount's own pivot is inside `EnemyWorld.view_rect()`** (stricter than the fortress's hull-centre test, which a 448 px hull needs: its centre can be in view with the bow tube outside).

**Extreme weapons:** `crippled` multiplies every live mount's `cooldown_seconds` by `crippled_cooldown_factor` once, `critical` by `critical_cooldown_factor` once, and the cap rises. `attacks_snapshot()` = `[cooldown factor, attack cap, broadside_ripple_gap]`.

**Own fire never hits the Dreadnought** (static half; the moving half is the ram's): the Heavy Shell's HitBox masks no 512; a DUMB rocket arms only beyond the root's `rocket_clear_radius()` (255 px, past every part's farthest corner); the torpedo hits nothing of the Dreadnought (its watch circle and its HurtBox see only the player's side, and its blast is in no part's or the hull's hurtbox mask: [BOMBS.md](../../projectiles/enemy_ordnance/BOMBS.md)). The one own-on-own collision, a fan rocket on its own torpedo, is what gate rule 2 prevents.

**Engine wake.** Each live engine's `WakePoint` lays one `EngineWake` puff (`assault/scenes/hazards/engine_wake/`, [HAZARD.md](../../hazards/engine_wake/HAZARD.md)) every `wake_spacing` it travels, in the engaged phases HUNT / LINE_UP / WIND_UP / CHARGE / RECOVER only (never IDLE, NOTICING, RETURNING, ENTER or HOLD; leaving them drops the spacing, so the next hunt starts afresh). A destroyed engine stops its own wake at once; `crippled` turns it off; `listing` overburns the survivor. A puff takes the Dreadnought's owner group (`set_owner_group`: it burns the player and other enemies, never its own ships) and goes deferred into `Hazards.container()`; with no container, or `wake_max_live` of its own puffs alive, the slot is skipped and counted (`wakes_skipped()`; `wakes_spawned()` counts the laid ones). The puffs live in world space (Assault: they stay put while the camera pans) and spawn behind the stern, outside the hull rectangle. `arena_snapshot()` = `[wake_enabled, wake_radius_factor, wake_life_factor]`, written in `on_boss_phase()` only (`listing` and `crippled` declare ARENA). The spacing, the puffs, the cap and the counters are the shared `WakeTrail` (`global/boss/wake_trail.gd`, [global_combat.md](../../../../docs/architecture/modules/global_combat.md) → *Capital-ship exhaust trail*; unit gate `tests/unit/test_wake_trail.gd`). `DreadnoughtBrain._tick_wake()` keeps the phases it burns in and the `listing` factors.

**The critical ram.** In `critical` with at least one engine (`ram_enabled`, `movement_snapshot()[6]`, written on `critical` entry and cleared on `crippled`) the brain runs the Ram Corvette's cycle: HUNT → LINE_UP → WIND_UP → CHARGE → RECOVER → HUNT. Never in `crippled` (both engines gone: HOLD, the cycle is cancelled at once). The steps, the aim, the freeze, the lane, the boost and the contact damage are the shared `RamCycle` (`global/boss/ram_cycle.gd`, [global_combat.md](../../../../docs/architecture/modules/global_combat.md) → *Capital-ship ram*; unit gate `tests/unit/test_ram_cycle.gd`). `DreadnoughtBrain` keeps the start conditions, the timers, the turning, the speed of each step, the Assault dive cone and edge limit, the engine lights, and `phase` (`_on_ram_step()`). It hands the config's ram numbers over once, in `bind()`.
- **Start:** `ram_first_delay` after `critical` entry, `ram_cooldown` after a completed cycle, `ram_retry_delay` after an abort, **and** no own fan rocket live and the rack not mid-charge (a rocket must never fly into the charging hull's path; gate rule 1 refuses the rack from LINE_UP to the end of CHARGE).
- **LINE_UP:** the heading turns toward the aim (the player at `Steering.clamped_lead_time`, Assault clamped within `assault_ram_max_from_vertical` of down) at the **side rates × `jets_turn_factor`** (`listing`: ω_dead = rate + bias, ω_live = rate × `one_engine_live_turn` − bias, folded in, no separate bias turn), at speed × `ram_line_up_speed_factor`. `jets_active()` reads true through it (the broadsides hold), without touching the HUNT jets' cooldown. It ends on the first tick the nose is within `ram_aim_tolerance_deg` of the aim. **`ram_line_up_cap`:** still not aimed → back to HUNT, `ram_aborts()` +1, no lane, no boost, damage unchanged, retry after `ram_retry_delay` (the cooldown is not charged). The hull crawls at half speed while it turns, so the player abeam on a listing hull's *live* side needs 5.68 s measured; that long turn is the way to deny the ram.
- **WIND_UP:** a `RamLane` (`global/boss/ram_lane.gd`, a child of the hull: a code-drawn rectangle the hull's 208 px beam wide, from the bow along the nose, `charge_length` long) and the engines' lights CHARGING. For the first `ram_track_fraction` the heading keeps turning onto the aim; then the line **freezes** and the engines' lights turn **white** (COMMIT) on that tick: `charge_dir` = the heading at that tick (Assault: clamped into the dive cone, the heading snaps onto it, ≤ 8°), `charge_point` = the aim's projection onto the line. Moving the player afterwards changes nothing. The charge always runs along the nose; it never follows an aim the nose is not on.
- **CHARGE:** `mover.boost(charge_dir, ram_speed, …)` to a fixed end point `freeze position + charge_dir × charge_length`, `charge_length` = min(distance + `ram_overshoot` (Assault `assault_ram_overshoot`), `ram_speed × ram_max_time`, Assault `edge_limit`); the boost is a whole number of ticks, so the bow never passes the limit by a tick of travel. The brain holds the heading (`face_toward` along `charge_dir`): on every CHARGE tick the nose is within 1° of `charge_dir`. Engines' lights COMMIT; **`contact_hit_box.damage` is `ram_damage` during CHARGE only**, restored to `collision_damage` on exit, EMP, death and HOLD. The per-part gate opens nothing in WIND_UP / CHARGE.
- **Assault edge limit:** `edge_limit()` stops the charge so the hull stays `assault_ram_edge_margin` inside `EnemyWorld.projectile_world_rect()`. It tests the hull's **bounding circle** (half-diagonal 247 px), not the corners of the oriented rectangle: RECOVER turns the hull in place and the corners swing out to 247 px (a straight-down hull is 224), which the plain 16 px corner margin let out of the rect by 3.5 px. In Assault RECOVER also turns before it moves (speed × the cosine of the angle to the pursuit direction, never negative), so the swing happens where the charge stopped.
- **RECOVER** `ram_recover_seconds`, speed × `ram_recover_speed_factor`, the ordinary hunt guidance: the punish window. An EMP or the death cancels the cycle (`on_emp_started()`, `silence()`); losing one engine mid-cycle keeps it.
- API: `ram_aborts()`, `ram_charges()`, `charge_dir()`, `charge_point()`, `charge_length()`, `edge_limit()`, `ram_aim_point()`, `ram_line_frozen()`, `ram_lane()`. The ram's own torpedo is overtaken by the charge and hurts nothing (real-physics row).

**Death.** Core `destroyed` → root `Health` 0 → latched once: `died`, a harmless corpse (hurtbox monitoring and contact layer off, deferred), `suspend_ai()`, every mount `power_down()`, `brain.silence()`, `reinforcements.scuttle_all()`, `death_started` (the `BossDeathSequence`), then a `Timer` node frees the escort container and the hull `death_duration` later (0: in the same call). As the hull goes it leaves its three wreck pieces (`_maybe_leave_wreck()`); none is solid under a ship (`test_wreck_spawning.gd`).

### Route actions

None: it is placed by its own brain (`OWN` motion), never on a route. The route rule is on [enemy routes](../../../../docs/game/systems/enemy_routes.md).

### Encounter use

In the hub it is a member of an `Encounter` of its own that keeps its own return and leash rules (see [encounters](../../../../docs/game/systems/encounters.md) → *Ships that keep their own rules*): its let-go values are under Stats (`lose_radius`, `lose_seconds`, `hunt_leash_radius`), its `threat_cost` is 30. **A chase can still drag it into a neighbour's fight** (once engaged it follows the player up to `lose_radius` / its leash): an emergent mixed fight, intended. It posts no squad message and answers none; its escorts join its encounter ([squads](../../../../docs/game/systems/squads.md)).

### Placement

`open_space/scenes/levels/sector_hub.gd` appends **draw 22** after the fortress (every earlier seed unchanged): `dreadnought_ring_radius` 4800, `dreadnought_anchor_bearing_deg` 135, anchor about (-3394, 3394), the far south-west ([hub map](../../../../docs/architecture/modules/open_space.md#patrols)). `patrol_anchor` and `rng_seed` are set before `add_child()`; it idles on `AnchorIdle` (not `start_engaged`) in `EnemyContainer`, and its escorts land in its own `<name>Escorts` container, created on the first launch (frame 0 adds no child). Its reach is `hunt_leash_radius` 1400 + `perceive_radius` 1100 = 2500 px, the footprint `test_sector_hub_patrol.gd::_patrol_groups()` uses (nearest interactable clears it by 1483 px); the Heavy Gunship and Laser Tender anchors are about 2596 px away, and a new row asserts every other patrol anchor lies outside that reach, so a player fighting at a neighbour's anchor cannot be noticed by it. Pre-approved levers, none needed: ring 4800-5200, `hunt_leash_radius` 1400 → 1100, then a bearing of 135 ± 10 degrees only with a ring of at least 5200.

Spawn it in code with `b.dreadnought()` (`WaveBuilder.DREADNOUGHT`). No level places it. Nothing in it was play-tested: its gates are headless tests.

**Measured Assault density** (`test_dreadnought_density.gd`, see *Tests*): all margins are ≥ 3× on the peak, ≥ 4× on the mean.

### Tests

**A row that keeps a wreck inside the hull across physics frames frees or disables its `HullCrusher`**, or the wreck is crushed ([global_hazards.md](../../../../docs/architecture/modules/global_hazards.md) → *Hull crushing*).

**Spawn and test a Dreadnought through `tests/helpers/dreadnought_fixture.gd`.** Behaviour rows run in both harnesses. A movement row spawns with `opts.bare`: every `MountSlots` is freed before the hull enters the tree, so no gun is built. A bare hull also draws a different random sequence, so a row about weapons never uses it.

- `tests/helpers/dreadnought_fixture.gd`: `spawn(h, opts)` (seeded, `start_engaged`, physics off unless `physics: true`; `quiet` by default — attack caps 0, escort caps 0, `ram_first_delay` 1e6 unless `ram: true`; an unknown `props` key is refused before anything is instantiated), `hand_tick(d, dt)` (the fortress position-overwrite tick), `damage_part` / `kill_part` (the real absorb path, a live bubble broken first), `ladder(d, steps)`, `core_ratio_hp(d, ratio)`.
- `tests/integration/test_dreadnought.gd`: scene and config, armour (real bullets, 16×), free order and the bubble, core death, the two tracks (36 % / 35 % boundary, the cap), the phase snapshot on three pinned paths with a no-change boundary, the blink and strobe, EMP, homing and refusals, builder and fixture.
- `tests/integration/test_dreadnought_movement.gd`: turn radii fitted from positions (twin engines equal; one engine: the config ratio, the radii and the crab, both dead sides), crippled HOLD and thrusters (× critical), the Open Space approach on a curve, the 700 ± 150 orbit with the broadside abeam, the side switch, the forced listing side, jets, lose / leash / `start_engaged`, the Assault ENTER and two stadium laps (bands, alternating sides, hull corners in the projectile rect), the listing loop shift and the isolated end-turn overshoot (with a control), config invariants; steering round wrecks and a well from dead ahead (clearance, one side, no sideways slide; controls: the side forgotten, the mover's own stage), a bit-identical path among its own exhaust, listing, crippled drag, the ram and Assault ignoring a wreck; herding: the danger rows of `tests/integration/test_heavy_hazards.gd`.
- `tests/integration/test_dreadnought_ram.gd`: the cycle in order, the freeze, the nose within 1° on every CHARGE tick and the overshoot, contact damage 25 / 35, no ram without an engine or before `critical`, the engine lights yellow until the freeze and white from it, the LINE_UP rates per side against the config formula, the six Assault dive positions inside the projectile rect, the fairness inequality, own fire (rocket-free cycle, the charge overtaking its torpedo), the `ram_enabled` snapshot row, the cap and the abort.
- `tests/integration/test_dreadnought_sprites.gd`: every file's size / corners / opacity, the hull's empty sockets, hull and parts wired at scale 1 at hurtbox size, each part's smaller stump, plumes (children of the engines, freed with a wrecked engine), the smoke and overlay by phase, one deferred chunk per destroyed part (none for the core or while dying, harmless, self-freeing), no Carrier / fortress art left.
- `tests/integration/test_dreadnought_density.gd`: the real, loud boss (escort caps 0) hand-ticked at 1/60 s over the stadium from the upper leg (Assault harness only), the player 250 px below the lower leg at five positions (below centre, left, right, under each leg end), 1 s settle + 10 s counted, in six states reached through `kill_part` / `ladder` (`hunting`, `listing` port-dead and starboard-dead, `crippled`, `critical`, `critical` + `crippled`). Every mount's `round_fired` is a launch; each round is returned to its pool at once, so a pool that reports empty is a real failure. Frozen bounds, none widened: mean ≤ 13.3 /s, peak ≤ 30 per half-open 2 s window, committed WEAPON parts ≤ 2 (3 in `critical` / `crippled`) on every tick. Measured worst figures (mean over a 10 s window, peak per 2 s): hunting 1.10 /s (6), listing 1.10 (9), crippled 2.80 (11), critical 1.10 (6), critical + crippled 3.30 /s (11). In the loop the 40° broadside arcs are open only in the leg windows and the hull's turns hold them, so a 10 s window sees one volley and one fan (a 60 s diagnostic run of the hunting loop gives 1.37 /s over all four weapons: rack every 6.5 s, one broadside volley per ≈ 23 s, the tube three times). No lever was needed (`broadside_cooldown_seconds`, `fan_count`, `crippled_cooldown_factor` are as shipped).
- `tests/integration/test_dreadnought_incoming_damage_paths.gd`: homing rocket, warhead, asteroid (refused and on a bare part), mining laser (not blocked, burns a part, a layer-1 Dreadnought still passes it) and the layer-1 boundary body — the fortress file's mirror.
- Roster / invariant gates: contact damage, contact-hitbox geometry, hurtbox geometry, base enemy, config isolation, boss phase rules (two drivers), explosion placement, plus every automatic sweep.
- `tests/integration/test_heavy_hazards.gd` (blasts, EMP, crushing, herding) and `tests/integration/test_gun_line_of_sight.gd` (per-gun sight).
- `tests/integration/test_mode_compatibility.gd`: every rung of the hull and engine tracks reached by damage in both modes.
- The shared pieces built for this ship have their own rows: `tests/integration/test_engine_wake.gd`, the `ON_OWN_DESTROYED` rows of `test_boss_reinforcements.gd` and the `MISSILE_FAN` and `TORPEDO_TUBE` rows of `test_turret_mount_variants.gd`.
- `tests/integration/test_dreadnought_reinforcements.gd` (both harnesses, brain-ticked through `hand_tick`): the four bays as authored (trigger, payload, counts, door times, Mouths outside the hull; none on the generator / engines / core), each weapon's death launching 2 Gatling Interceptors at its own Mouth after 0.8 s, the light CHARGING through the breach and OFF after, the cap (4 weapons in 1 s), nothing launched during the death sequence, the core killed mid-breach (scuttle, no launch), an EMP holding a breach, `boss_escort_spawned` and the score path, the owner group, and (Assault, 16×) a launched pair's first round inside 3 s.
- `tests/integration/test_dreadnought_wake.gd` (both harnesses, hand-ticked, bare): puffs every 48 px behind each live engine on its own trail, none inside the hull rectangle, none in IDLE / RETURNING / ENTER / HOLD, `listing` one engine's worth at radius, damage radius and life × 1.3, `crippled` none, no container -> none and no error (skips counted), the owner group exempt and the player burned for 5, the hull losing no HP, the `wake_max_live` cap, the `arena` snapshot.
- `tests/integration/test_dreadnought_weapons.gd`: the eight mounts as built and bound per part; each weapon part fires while alive (control) and never after it dies (both harnesses); the ripple (6 shells bow → mid → stern, mounts aimed with the cap shut first); the whole volley with the rack in TELEGRAPH and the cap boundary; the fan; the cap over 60 s (2, then 3); the cooldown cuts (either order, once, a dead part untouched), the slots' factor and the broadside cooldown; 30 s of worst-case fire with no pool dry; the jets and turn holds (0.31 / 0.29 boundary) and a telegraph dropping back; fairness; own fire static; the `attacks` key per phase; rack / tube separation both orders, the shoot-down release, 60 s of alternation (parked, strafing, jinking; both harnesses) and the claim lapsing within its grace; gate rule 1; the rocket that does detonate on its own torpedo (real physics, 16×); the per-mount Assault view rule, ENTER and Open Space IDLE silence; the measured orbit firing; each broadside's warning light on exactly its telegraph ticks.

### Files

```text
dreadnought/
├── ENEMY.md                    ← this file
├── dreadnought.tscn / .gd      (Dreadnought extends BaseEnemy; the scene holds the parts, mount slots and bays)
├── dreadnought_brain.gd        (DreadnoughtBrain)
├── dreadnought_chunk.tscn / .gd (DreadnoughtChunk: the debris a destroyed part throws)
└── dreadnought_config.gd / .tres (DreadnoughtConfig)
```

The mounts' scenes are in `assault/scenes/enemies/defense_turret/mounts/` (`heavy_cannon_mount.tscn`, `missile_fan_mount.tscn`, `torpedo_tube_mount.tscn`); the textures in `assault/assets/sprites/enemies/dreadnought/`.

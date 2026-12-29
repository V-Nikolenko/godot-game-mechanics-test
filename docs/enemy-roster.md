# Enemy Roster & Wave Builder Reference

> Part of the project knowledge base — see [`architecture/PROJECT.md`](architecture/PROJECT.md). Per-enemy behaviour docs live beside each enemy as `ENEMY.md`.

Reference for every enemy in the game (Open Space and Assault share the scenes) and how to spawn one.

**Level 1 is not written with `WaveBuilder`.** It is drawn in the editor as an `AssaultLayout` (`level_1_layout.tscn`), where every
non-boss ship flies a route with its brain suspended and acts only on cues (see *Assault route actions* below, and
[assault_levels.md](architecture/modules/assault_levels.md) → *How to draw a level*). `WaveBuilder` builds the same spawn entries from code (tests,
code-built sections). The Open Space hub spawns through the encounter director
([open_space.md](architecture/modules/open_space.md)). In the per-enemy sections, **Movement** and **Assault exit** describe the
brain; on a route the brain does nothing.

**Coordinate system:** All `.at(x, y)` offsets are camera-relative in design units (640×360 space). `WaveManager` scales them by `ArenaCamera.WORLD_SCALE` (2.0) automatically — never pre-multiply.

---

## Roster at a glance

Every enemy, one row. The full answers (with their evidence) are in each enemy's `ENEMY.md`; the verb here must equal the one there
(`tests/integration/test_enemy_docs.gd`, which also fails a directory with no row). Class and drawn size are px against the 64 × 64
player (`test_sprite_readability.gd`; class is the allowed range of the longest side). Distances are px, the Assault value in
brackets where it differs. **Appears:** *hub* = the ambient group of that id, *enc.* = dynamic encounters that can bring it, *L1* =
level 1, *launched by* = a child of that ship. Telegraphs and states are light colours of the state language (yellow winding up, white aim
frozen, red live, orange venting or critical, cyan shielding).

| Enemy | Combat verb | Class · drawn | Preferred distance | Movement signature | Telegraph | Visible state change | Appears |
|---|---|---|---|---|---|---|---|
| `swarm_drone` Swarm Drone | Can you dodge the lunge twice? | 24–36 · 26 × 26 | 200 ring before the lunge | corkscrew in, stop, lunge, one curve back; screens its Carrier first | yellow 0.4 s, white, red | light only | hub `swarm`; enc. scout, convoy, swarm_sniper, gunship_swarm, carrier_escort, strike_group; L1; launched by Carrier, Space Fortress |
| `razor_drone` Razor Drone | Is this dash a bluff or real? | 40–56 · 40 × 46 | 130 orbit | orbits, reverses, feints past, dashes | yellow; white 0.12 s only on a real dash | light only | hub `razor`; enc. scout, strike_group; L1 |
| `bonus_drone` Bonus Drone | Can you hit it before it is gone? | 24–36 · 32 × 26 | none: never engages | one straight 4 s pass | none (gold art) | none | L1 (director schedule) |
| `fighter` Fighter | Can you evade its attack run? | 56–72 · 42 × 56 | passes 160 beside you | curved lead-in, straight pass, wide turn, second pass | yellow 0.3 s, never white | light only; smoke when nearly dead | hub `fighters`; enc. sniper_ambush, heavy_patrol, convoy, bomber_fighters, corvette_fighters, strike_group; L1; launched by Carrier, Space Fortress |
| `gatling_interceptor` Gatling Interceptor | Can you leave its lane before the stream? | 56–72 · 49 × 59 | 380 side-on | holds a flank, strafes, swings to the other flank | yellow spin-up, red stream | light only; smoke when nearly dead | hub `gatlings`; L1; launched by Space Fortress, Dreadnought |
| `bomber` Bomber | Will you leave this lane before the drop? | 88–120 · 102 × 42 | flies its line over you (gravity bomb inside 420) | slow straight bombing run, then an escape turn | bay doors open, yellow, red on the run | bay doors; smoke when nearly dead | hub `bomber`; enc. bomber_fighters, strike_group; L1 |
| `sniper` Sniper | Can you break the line before it locks? | 48–64 · 34 × 56 | 900 (680) | relocates, stops dead, shoots, breaks contact | dim line and yellow 1.3 s, bright line and white lock | barrel unfolds; smoke when nearly dead | hub `sniper`; enc. sniper_ambush, swarm_sniper, carrier_sniper, strike_group; L1 |
| `ram_corvette` Ram Corvette | Can you open the armour, then sidestep? | 72–96 · 74 × 79 | charges from inside 420 | brakes, aims, straight charge, wide turn | plates glow, yellow 0.65 s, white once the aim freezes | plates glow and break off; smoke when nearly dead | hub `ram_support`; enc. support_ram; L1 |
| `missile_corvette` Missile Corvette | Can you survive the salvo and get behind it? | 80–112 · 82 × 81 | 620 (460) | slow broad arcs with reversals, breaks off inside 380 | yellow tube lamps 0.7 s | tube lamps; smoke when nearly dead | hub `missile_corvette`; enc. heavy_patrol, corvette_fighters, strike_group, carrier_missiles; L1 |
| `support_ship` Support Ship | Can you kill it before the formation becomes overwhelming? | 72–104 · 48 × 75 | 150 behind its ward | shadows the ward, jinks, interposes | projector unfolds, cyan tether | projector and tether; smoke when nearly dead | hub `ram_support`; enc. support_ram, convoy, carrier_escort, strike_group; L1 |
| `mine_layer` Mine Layer | Can you remember where it is unsafe? | 80–112 · 63 × 88 | orbits at 600, lays 260 ahead of you | crosses your path sideways in a zigzag or arc | yellow before each drop, hatch opens | hatch and wake; smoke when nearly dead | hub `mine_layer`; enc. sniper_ambush; L1 |
| `laser_tender` Laser Tender | Can you stop the launch, or slip through the wall? | 80–120 · 76 × 92 | 650 (upper band of the view) | slow broad arc, never closes | yellow cradle light 0.6 s, V launch, 0.8 s wall line | docked drones shown or gone; smoke when nearly dead | hub `laser_tender`; L1 |
| `twin_laser_drone` Twin-Laser Drones | Which end of the beam can you reach? | 22–36 · 22 × 22 each | line forms 260 from you | mirrored pair, slide to their slots, advance together | 0.8 s warning line, lenses yellow | lenses | hub `twin_pair`; L1; launched by Laser Tender |
| `hacker_frigate` Hacker Frigate | Can you stop it from turning your weapons against you? | 80–120 · 36 × 90 | 720 (520) | lopsided arc that slides out of your nose | dish unfolds, yellow 0.9 s (any hit cancels) | dish; smoke when nearly dead | hub `hacker`; L1 |
| `hacker_disruptor` Hacker Disruptor | Can you interrupt it before your abilities lock? | 80–120 · 36 × 90 | 720 (520) | as the Hacker Frigate | as the Hacker; a finished pulse also locks abilities | dish (fin marks the variant); smoke when nearly dead | built, placed nowhere |
| `heavy_gunship` Heavy Gunship | Which side do you strip first? | 112–160 · 112 × 144 | 560 (420) | slow side-on arcs, reversals, one break-away boost | hull and part lights yellow; broadside walls once overheated | sparking gun wrecks, orange open vents, heat glow then hull cracks | hub `heavy_gunship`; enc. heavy_patrol, gunship_swarm; L1 |
| `carrier` Carrier | Which part do you take apart first? | 192–320 · 185 × 288 | 600–950 | slow gun platform, faster once two parts are lost, that lists; climbs out of gravity wells; near death it charges (Open Space); crosses in Assault | yellow light, side beam's warning line 1.2 s (Very Hard: the other side's answers a player who crosses over), ring telegraph, hangar doors 0.8 s; stern gun and rockets once the core is open; ram: drawn lane 1.2 s, white light 0.72 s | cyan bubbles, doors, core plating, plumes, wrecks (guns spark), orange cracks and burning exhaust near death | hub `carrier`; enc. convoy, carrier_sniper, carrier_escort, carrier_missiles, strike_group reinforcement; L1 |
| `space_fortress` Space Fortress | Which sector do you open? | 320–512 · 360 × 357 | holds a 600 zone; batteries reach 400–900 | turns its stronger sector to you; spins when critical | yellow battery lights, yellow core before its bullet ring, beam and ring warning lines, tube glow, hangar doors | wrecks, doors, shutters, cracks, orange core | hub `space_fortress`; L1 boss |
| `dreadnought` Dreadnought | What do you dismantle while it hunts you? | 320–480 · 208 × 448 | 700 circle, one broadside abeam | long hunting arcs, lists, rams when critical | yellow broadside lights, torpedo lamp, rack glow, ram lane, engines white when its line freezes | wreck stumps, smoke, strobe, cracks | hub `dreadnought`; in no level |
| `defense_turret` Defense Turret | Can you break the structure before it makes this space unsafe? | 48–96 · 60 × 60 | fixed; burst inside 700, lance 1100 | none, only the head turns | notice blink, head turns, yellow (lance: white lock; beams: their line) | light and head, droops unpowered | hub defence site; L1 turret groups |
| `heavy_emplacement` Heavy Emplacement | Can you break two firing angles at once? | 128–192 · 128 × 128 | fixed; fires inside 700 | none, two heads turn separately | beam line 0.9 s, yellow before the burst | light and heads, droop unpowered | hub defence site |
| `power_source` Power Source | Can you find a lane to the reactor? | 32–96 · 70 × 70 | never engages | none | none; amber lines show what it feeds | glow | hub defence site; L1 turret group |
| `shield_generator` Shield Generator | Do you kill the shield before you fight the guns? | 32–96 · 68 × 68 | never engages | none | cyan tethers and light | light off, dark cap unpowered | hub defence site |
| `laser_emitter` Laser Emitter | Do you shoot the post, or fly round the beam? | 32–96 · 36 × 36 | never engages (fence post) | none | 0.9 s warning line, yellow then red | light | hub defence-site barrier |
| `jamming_structure` Jamming Structure | Do you fight on without abilities, or stop to kill the tower? | 32–96 · 54 × 48 | matters inside its 240 field | none | dashed field ring, always visible | light red / off | L1 |
| `sector_jammer` Sector Jammer | Do you fight on without abilities, or stop to kill the tower? | 32–96 · 71 × 74 | 640 field | none | dashed field ring | light red / off | hub |
| `pulsed_jammer` Pulsed Jammer | Do you fight on without abilities, or stop to kill the tower? | 32–96 · 56 × 56 | 300 field | none | ring flickers, yellow 0.8 s before it lights | light red / yellow / off | hub |
| `salvage_drone` Salvage Drone | Can you catch it before it warps out? | 32–96 · 44 × 39 | wants to be beyond 700 | slow ring, then flees | yellow 2 s before the warp (a hit cancels) | light; smoke when nearly dead | hub `salvage` event |

**Bait a salvo into an escort.** A Missile Corvette's rockets hurt any enemy they meet and never steer round a ship (only round wrecks
and asteroids), so keep a Carrier's drone between the Corvette and yourself and the drone takes the salvo: two Pursuit or Dumb hits
kill it. It is a matter of position (50 px beside the line still hits, 250 px does not), and the drones must be nearer to you than the
Corvette is. The `carrier_missiles` encounter brings the two together. Both modes, `test_escort_bait.gd`.

**Random encounters.** The Open Space hub rolls thirteen (`EncounterCatalog.hub_dynamic()`); the thirteenth is `carrier_missiles`, a
Carrier with a Missile Corvette beside it (threat 21). Five encounters can bring a Carrier: `convoy` (25), `carrier_sniper` (20),
`carrier_escort` (22), `carrier_missiles` (21) and, as its reinforcement, `strike_group` (25). Easy's budget is 20, so **on Easy only
`carrier_sniper` can happen**; the other four never do (and so the reinforcement never comes). The hub's own patrolling Carrier is there
at every difficulty.

**Difficulty** (Easy / Normal / Hard / Very Hard) changes behaviour, never HP, damage or speed: warnings are longer on Easy and shorter
above Normal, attack periods and target prediction shift the same way, the two bosses and the Carrier commit fewer or more attacks at once,
and the Open Space budget for random encounters is 20 / 30 / 38 / 45. Some tactics are switched by tier: on Easy no rocket steers round
cover, the Missile Corvette and the rocket mounts do not swap to guided rockets behind it, the Heavy Gunship does not take cover, and
neither boss puts you between itself and a danger; on Very Hard the Carrier answers a crossing with its other side beam and an
overheated Heavy Gunship hides behind a wreck. Route ships in a level are always Normal; a level changes with difficulty through what
its layout spawns and cues. Per-enemy numbers are in each `ENEMY.md`.

## First-pass roster (IDEAS §36)

The idea's recommended first pass, eleven combat types and two bosses. All thirteen are built and placed.

| §36 entry | Scene (`assault/scenes/enemies/`) |
|---|---|
| Swarm Drone | `swarm_drone` |
| Fighter | `fighter` |
| Razor Drone | `razor_drone` |
| Gatling Interceptor | `gatling_interceptor` |
| Bomber | `bomber` |
| Sniper | `sniper` |
| Ram Corvette | `ram_corvette` |
| Missile Corvette | `missile_corvette` |
| Support Ship | `support_ship` |
| Heavy Gunship | `heavy_gunship` |
| Carrier | `carrier` |
| Space Fortress (boss) | `space_fortress` |
| Dreadnought (boss) | `dreadnought` |

---

## How to Spawn Enemies

### 1. Create a WaveBuilder instance

```gdscript
var b := WaveBuilder.new()
```

### 2. Build wave entries using the fluent API

```gdscript
b.fighter().route(b.straight_route(75)).delay(0.5)
```

| Method | What it does |
|--------|-------------|
| `.at(x, y)` | Spawn offset from camera centre (design units). Positive Y = below camera. Ignored by a `.route(...)` entry: put the start into `straight_route()`'s `at_x`, `at_y`. |
| `.delay(seconds)` | Seconds after the wave trigger before this enemy spawns. |
| `.formation(f)` | Expand one entry into multiple ships using a formation resource. |
| `.prop(key, value)` | Set any exported property on the enemy node before `_ready()`. |

### 3. Wrap entries in a wave

```gdscript
b.wave(trigger_time_seconds, [ ...entries... ])
```

### 4. Assign waves to a section

```gdscript
var raw_waves: Array = [ b.wave(0.0, [...]), b.wave(2.0, [...]) ]
s.waves.assign(raw_waves)
```

---

## Enemy Types

### `fighter` — Fighter

**Builder:** `b.fighter()`  
**Scene:** `fighter.tscn`  
**Movement:** AI (`FighterBrain` + `EnemyMover`): attack runs — a lead-in to a start point, a pass at a set lane beside the player, a wide turn, a reposition and a second pass. In a level, a fighter flies an authored route (`.route(...)`) that suspends the brain and acts only on cues.  
**Squads:** a `.formation()` is automatically one squad. Loose `b.fighter()` lines in one `b.wave()` form a squad only if they share `.squad(&"<id>")`. A loose line with no id is a squad of one. Roles: the closest leads head-on (FRONTAL pass), the next two close as a pincer (FLANK_LEFT / FLANK_RIGHT lanes), a 4th and later wait as REARs (dry passes, never fire). At most three fighters shoot at once. Details: `assault/scenes/enemies/fighter/ENEMY.md` → *Squad*.  
**Shoots:** Yes — a burst per pass leg, chosen by **distance** (never by a spawn property): an AIMED burst of 3–5 Pulse Rounds at the player's predicted point from 385 px and beyond, a FORWARD burst of 5–7 Scatter Rounds out of the nose below 325 px (in between: the last mode). A yellow light shows 0.3 s before every burst.  
**Assault exit:** leaves by the nearest edge after `engage_seconds` (6.0 s) or two passes, curving out of the corridor.  
**HP:** Low (60)  
**Score:** Low (25)

**Config fields** (`FighterConfig`): the full table is in `fighter/ENEMY.md`. The ones a level author meets:

| Field | Default | Notes |
|-------|---------|-------|
| `engage_seconds` | 6.0 s | Assault budget before DISENGAGE. |
| `passes` | 2 | Passes per cycle. |
| `pass_offset`, `flank_lane_gap` | 160, 100 px | How far beside the player a pass goes. |
| `forward_range`, `mode_hysteresis` | 325, 60 px | The distance rule that picks the weapon. |
| `min_burst_period` | 1.2 s | The fewest seconds between two burst starts; sizes the pools. |

**Examples:**
```gdscript
# A lone fighter — spawn and let it fly its own attack runs (no route)
b.fighter().at(-160, -400).delay(0.5)

# A V of 3 is one squad: lead head-on, two flanks as a pincer
b.fighter().formation(b.v_formation(3, 80)).at(0, -420)

# A W of 5 adds two REARs (dry passes, never fire); the first spawns are staggered centre-out
b.fighter().formation(b.w_formation(5)).at(0, -420)

# Two loose fighters in one wave as one squad
b.fighter().at(-120, -400).squad(&"w9f")
b.fighter().at(120, -400).squad(&"w9f")

# On a route: the brain is suspended and the fighter stays quiet until a `.cue(...)` tells it to fire
b.fighter().route(b.straight_route(90, 0.0, -60, -360))
```

---
### `drone` — Swarm Drone

**Builder:** `b.drone()`  
**Scene:** `swarm_drone.tscn`  
**Movement:** Self-managed squad AI; it has no route in Open Space. On an Assault route the brain is suspended, the ship flies the
path and dashes only on a `dash` cue (level 1 flies every swarm drone this way).  
**Squads:** a `.formation()` is automatically one squad. Loose `b.drone()` lines in one `b.wave()` form a squad only
if they share `.squad(&"<id>")`. A loose line with no
id is a squad of one.  
**Shoots:** No — corkscrews in, winds up (yellow), rams the predicted player position (red), explodes on contact.  
**Assault exit:** leaves by the nearest edge after `engage_seconds` (5.5 s; REAR members after
`rear_engage_seconds`).  
**HP:** Very low  
**Score:** Very low

**Config fields** (`SwarmDroneConfig`): the full table is in `swarm_drone/ENEMY.md`.

**Examples:**
```gdscript
# A pair arriving from the top as one squad
b.drone().at(-260, -400).squad(&"w2"),
b.drone().at( 260, -400).delay(0.2).squad(&"w2"),

# A formation is one squad on its own
b.drone().formation(b.cluster_formation(3, 30)).at(0, -400).delay(0.4)

# Arriving from below
b.drone().at(-150, 400)
```

---

### `ram` — Ram Corvette

**Builder:** `b.ram()`  
**Scene:** `ram_corvette.tscn`  
**Movement:** AI (`RamCorvetteBrain`): approaches at `cruise_speed` (in Assault toward a point beside and above/below the player, so its charge is diagonal), lines up on where the player will be, winds up with its plates glowing (0.65 s, a crawl - the player's window), rams in a straight line 220 px past that point and swings round in a wide 1.4 rad/s turn to go again. A plate broken during its line-up or wind-up staggers it (0.4 s, charge cancelled). Exposed: cruise 340, charge 700, strafes out of the player's aim. In Assault it gets one charge per life and leaves after `engage_seconds` (4.0 s), straight along its charge if the time runs out mid-charge. On a route the brain is suspended, its ARMOR contact stays armed and it charges only on a `charge` cue.  
**Shoots:** No — contact damage 50 armoured (with a shove), 60 once exposed.  
**HP:** three armour plates (50 each) over a 120 HP hull. Bullets glance off plates and hull (not consumed); each rocket breaks the plate it hits; a Sniper Shot chips a plate (40) and flies on; only with every plate gone does the hull take damage. One homing volley strips all three plates.  
**Score:** Medium (35)

**Config fields** (`RamCorvetteConfig`, flat):

| Field | Default | Notes |
|-------|---------|-------|
| `max_health` | 120 | The hull, once exposed. |
| `plate_health` | 50 | Each of the three plates. |
| `collision_damage` / `exposed_collision_damage` | 50 / 60 | Contact, armoured / exposed. |
| `armor_shove_speed` | 260.0 | ARMOR contact shove while armoured; 0 once exposed. |
| `cruise_speed` / `acceleration` / `max_turn_rate` | 280 / 500 / 2.2 | Mover caps. |
| `engage_seconds` / `exit_speed` | 4.0 / 560 | Assault budget and exit. |
| `engage_range` / `assault_side_offset` | 420 / 240 | LINE_UP range; Assault approach offset (each axis). |
| `line_up_cap` / `braking` | 0.5 / 1600 | Max line-up; the hard brake used only while it stops to aim. |
| `wind_up_seconds` / `crawl_speed` | 0.65 / 20 | The telegraph. |
| `charge_speed` / `exposed_charge_speed` | 620 / 700 | The ram. |
| `overshoot` / `charge_max_time` | 220 / 1.45 | Past the aim point; hard cap on the boost. |
| `wide_turn_rate` | 1.4 | rad/s after a charge. |
| `exposed_cruise_speed` | 340 | Once every plate is gone. |
| `evade_cone_deg` / `evade_range` / `evade_speed` | 20 / 600 / 180 | Exposed strafe out of the player's aim. |
| `stagger_seconds` | 0.4 | Charge cancelled by a broken plate. |

**Examples:**
```gdscript
# Spawn it and let it fly its own charges (no route)
b.ram().at(0, -400)

# A pair from the sides, staggered
b.ram().at(-255, -400)
b.ram().at( 255, -400).delay(0.5)

# Surprise from below
b.ram().at(0, 400)

# On a route: the brain is suspended, the ARMOR contact stays armed, nothing else happens without a cue
b.ram().route(b.straight_route(140, 0.0, 0, -400))
```

---

### `sniper` — Sniper

**Builder:** `b.sniper()`  
**Scene:** `sniper.tscn`  
**Movement:** AI (`SniperBrain`): a relocation cycle — flies to its nearest legal firing point, settles, aims (1.3 s, dim line) and locks (0.5 s, bright line) standing still, fires one rail round (with a fading `RailTrail`), breaks contact, then relocates to a new firing angle at least 45° round the player, never across it; it holds fire when a rock blocks its line of sight. In Assault the firing points stay a margin inside the corridor and a budget expiry in AIM/LOCK waits for the shot. In Open Space it has no route. On an Assault route a `RouteFollower` suspends the brain and the sniper fires only on a `rail_shot` cue, from a pause on screen.  
**Shoots:** Yes — one rail round per telegraphed shot (`rail_round.tscn`).  
**Assault exit:** leaves after `engage_seconds` (9.0 s).  
**HP:** 60 · **Score:** 50  

See `assault/scenes/enemies/sniper/ENEMY.md`.

---

### `gatling_interceptor` — Gatling Interceptor

**Builder:** `b.gatling_interceptor()`  
**Scene:** `gatling_interceptor.tscn`  
**Movement:** AI (`GatlingInterceptorBrain`): holds side-on range on the player's flank, swings to the other flank between windows. In Open Space it has no route; on an Assault route its brain is suspended and it acts only on cues (`GatlingRouteActions`). See `assault/scenes/enemies/gatling_interceptor/ENEMY.md`.  
**Shoots:** Yes — pressure windows: yellow spin-up, one 8–12-round Gatling Stream **aimed at the player's predicted position**, a pause, a swing. On an Assault route it fires only on a cue, aimed at the player when it fires.  
**Assault exit:** leaves after `engage_seconds` (7.0 s), never starting a window it cannot finish.  
**Squads:** two Gatlings in one squad (a `.formation()` or a shared `.squad(&"<id>")`) charge together and cross their streams at the player's likely next position from the same side, leaving the other side open; a solo Gatling never does. See `ENEMY.md` → *Convergence fire*.  
**HP:** Low–Medium  
**Score:** Medium

**Config fields** (`GatlingInterceptorConfig`):

| Field | Default | Notes |
|-------|---------|-------|
| `preferred_range` | 380 px | Side-on distance a window is fired from. |
| `stream_rounds_min/max`, `stream_interval` | 8 / 12, 0.09 s | One stream per window. |
| `round_speed`, `round_damage` | 240, 4 | The AI stream's Gatling Stream rounds. |
| `engage_seconds` | 7.0 s | Assault budget before it leaves. |
| `convergence_bearing_offset_deg`, `convergence_aim_error_deg`, `convergence_join_range_factor` | 40°, 3°, 1.5 | Convergence fire for a squad of two or more: the FLANK's bearing offset from the LEAD, each shooter's per-window aim error, and the FLANK's join range (× `preferred_range`). |

Full table in `ENEMY.md`.

**Examples:**
```gdscript
# A Gatling pair in one squad: they charge together and cross their streams
b.gatling_interceptor().at(-200, -420).squad(&"w0g")
b.gatling_interceptor().at(200, -420).squad(&"w0g")

# A lone Gatling
b.gatling_interceptor().at(0, -420)

# On a route: the brain is suspended and it fires only on a cue
b.gatling_interceptor().route(b.straight_route(100, PI / 2, -500, 0))
```

---

### `razor_drone` — Razor Drone (orbiting duellist)

**Builder:** `b.razor_drone()`  
**Scene:** `razor_drone.tscn`  
**Movement:** ⚠️ **Self-managed AI; it has no route in Open Space.** On an Assault route the brain is suspended and it acts only on cues (`dash`).  
**Shoots:** One pulse shot (10 dmg, 250 px/s), only after a *missed* dash.  
**Contact:** RAMMING — hurts (30) only while it is dashing (red light).  
**HP:** Very low (25)  
**Score:** Low (40)

**Behaviour** (full detail in `razor_drone/ENEMY.md`):
1. `ENTER` — flies toward the player.
2. `ORBIT` — circles the player. Every 1–2 s it rolls to reverse its orbit, to fake a dash, or to make a real one.
3. **Fake:** a long yellow wind-up, a lunge that passes 70 px beside the player, a brake on the far side, then
   straight into a real wind-up.
4. **Real:** yellow 0.5 s, white 0.12 s (only a real dash is ever white), then a dash through the predicted player
   position. It survives, curves back round and returns to orbit.
5. Assault only: it attacks from a 30°–75° side lane, stays inside the corridor, and leaves by the nearest edge after
   9 s.

**Config fields** (`RazorDroneConfig`): the full table is in `razor_drone/ENEMY.md`. The key ones:

| Field | Default | Notes |
|-------|---------|-------|
| `orbit_radius` / `orbit_speed` | 130 / 1.8 rad/s | The orbit ring |
| `reverse_chance` / `fake_chance` | 0.35 / 0.35 | Roll odds |
| `windup_seconds` / `commit_flash_seconds` | 0.5 / 0.12 s | Telegraph |
| `dash_speed` | 480 | px/s |
| `engage_seconds` | 9.0 s | Assault time in the fight |

**Examples:**
```gdscript
# Self-managed — just .at()
b.razor_drone().at(-160, -420)
b.razor_drone().at( 160, -420).delay(0.35)
```

---

### `heavy_gunship` — Heavy Gunship

**Builder:** `b.heavy_gunship()` (const `WaveBuilder.HEAVY_GUNSHIP`)  
**Scene:** `heavy_gunship/heavy_gunship.tscn` — see [`ENEMY.md`](../assault/scenes/enemies/heavy_gunship/ENEMY.md)  
**Movement:** Brain-driven (`HeavyGunshipBrain` + `EnemyMover`). It has no route in Open Space. On an Assault route a `RouteFollower` suspends the brain (the hull rides the route and fires nothing without a cue); its batteries, cannon and rear pod fire only on `battery` / `cannon` / `rear_missiles` cues (Phase 15 t15).  
**Shoots:** Yes — a burst battery on each flank (Pulse rounds, 160° arcs; from 60 % hull a broadside wall of five rounds instead), a nose heavy cannon (Heavy Shells, 70° arc) and a rear missile pod (open only briefly after an EMERGENCY boost, at a player 80° or more off the nose).  
**HP:** 700 hull (the phase bar) + six parts: two batteries 160, cannon 200, missiles 140, two indestructible vents  
**Score:** 300

**Behaviour:** APPROACH to its held range (560 px Open Space, 420 px Assault), then BROADSIDE: it orbits the player turning a live battery side-on,
reversing every 5–8 s; when that battery dies it swings the other side round, with no battery left it points the cannon at you. A player inside
260 px gets one BREAK_AWAY boost (360 px/s, 0.7 s; rearm 3 s). It never parks at the top of the screen and never leaves because it is hurt.

**Phases:** at or below 60 % hull it overheats (each battery fires a wall of five rounds 28 px apart instead of its burst; bursts build heat,
the fourth opens the vents; a heat glow on the hull), at or below 30 % it runs (two walls a burst, a boost every 5 s, rear missiles; cracks on
the hull). The walls and the overlays happen on a route too; a `battery` cue fires whichever is armed when it starts.
Off a route, an emergency boost goes **behind a wreck** when one is in reach (Phase 19): it claims it, holds 160 px behind it for the missile
window, side-on, and its guided rockets come round it. On Very Hard an overheated vent hides behind a wreck the same way and lasts a second
longer, so you have to fly round it to hit the open vents (Phase 20).

**Difficulty:** on Easy it vents after three bursts instead of four and never takes cover behind a wreck; its rear rockets steer harder on
Hard and Very Hard; the wall never warns for less than 0.5 s. Route ships are always Normal.

**Assault:** inside the corridor, its arc held within ±70° of straight above the player; an `EngagementBudget` of 9.0 s, then a curved DISENGAGE
exit (300 px/s) measured by `tests/helpers/ph10_exit_keys.gd`. A telegraph that would outlive the budget is refused, and it never opens fire from
outside the view. Layout lint L8 `clears_in_time` checks it in an `ENEMIES_CLEARED` section.

**Example:**
```gdscript
# Brain-driven — just .at(); on an Assault level it is placed on a route
b.heavy_gunship().at(0, -500)
```

---

### `carrier` — Carrier

**Builder:** `b.carrier()` (const `WaveBuilder.CARRIER`, Phase 10 t6)  
**Scene:** `carrier/carrier.tscn` — see [`ENEMY.md`](../assault/scenes/enemies/carrier/ENEMY.md)  
**Movement:** Brain-driven (`CarrierBrain` + `EnemyMover`). It has no route in Open Space. Open Space: holds the player 600–950 px away with a gun side
turned to them, never more than 900 px from its anchor; loses turn rate and speed (and lists) as its engines die. Assault: crosses the corridor top to
bottom at a constant 90 px/s that engines, PANIC, slow fields and an EMP never change, swaying at most ±30 px round its spawn x.  
**Shoots:** two side BURST_CANNON batteries, each covering only its own side (150°: a dead battery leaves that side safe); a bow HEAVY_CANNON
(Heavy Shells, 70° forward); a dorsal PURSUIT-only missile bank, only once the core is open, at a player beyond 450 px (cooldown 7 s; its rockets persist); and an anti-approach
pulse ring (r 420, two 50° gaps, 14 damage) when the player comes within 340 px, every 5 s. From two outer parts lost the gun on the player's side also burns a 900 px side beam (1.2 s warning, 2.5 s lit, 14 damage, every 9 s); with the core open a stern gun (RAPID_PULSE, 60° aft) wakes with the bank. In Assault nothing fires from outside the view.  
**Phases (Phase 18):** `screen` (bubbles of 90 on engines and hangars, half speed inside its band, the missile bank held) → `underway` at 2 outer parts lost (bubbles gone, full speed,
battery cooldown × 0.85) → `core_exposed` at 3 (core open, bank and stern gun armed, battery cooldown × 0.7, pulse every 2.5 s, PANIC) → `overload` with the core at 40 % (cracks, a burning exhaust behind each live engine and, only in Open Space with a live engine, a ram: a lane drawn for 1.2 s, 560 px/s, 35 damage,
never past its 900 px leash circle, then 2 s standing still). On a route a phase changes the cues' cooldowns, what is
vulnerable and what is drawn, never the flight.  
**Launches:** two hangars whose doors open (yellow light, the hangar hittable) 0.8 s before each launch. Open Space: port swarm drones and
starboard fighters, 2 per launch, first at 3.0 / 7.0 s after engaging and then every 9 s, never more than 3 live per hangar or 6 per carrier.
Assault: 2 swarm drones from each hangar, once, 3.0 / 7.0 s after the carrier enters the view (4 in all). A destroyed hangar never launches again;
losing a gun makes the hangar beside it launch once more, and PANIC makes every live hangar launch once more, doors first. The drones are its escorts
(`boss_escort_spawned`, in `<carrier>Escorts`): they pay kill score, die unpaid with the Carrier and vanish when it leaves.
In Open Space, until the core opens, the swarm drones first hold the line between the Carrier and the player for up to 6 s, taking the player's
fire, then attack.  
**Difficulty:** Easy gives a 1.56 s side-beam warning (Hard 1.02, Very Hard 1.0), a 2.6 s standstill after a ram and a 3 s drone screen; Hard and
Very Hard aim the ram further ahead. On Easy its rockets do not steer round wrecks; on Very Hard, in Open Space, crossing to the other side while a
side beam burns gets that side's beam too (tables in `ENEMY.md`).  
**HP:** an armoured hull nothing hurts + seven parts: two engines 180, two gun batteries 160, two hangars 220 (hittable only while open), core 600 (locked until three
outer parts are wrecks). **The core's death is the carrier's.**  
**Score:** 600

**Assault:** no budget and no DISENGAGE: its life is the crossing (≈ 20.6 s from design y −260), then it frees itself below the projectile rect.
A wave spawn is **world-anchored in x**: `.at(x, y)` lands at world x `640 + 2·x` whatever the camera's pan. **Never in an `ENEMIES_CLEARED`
section** (its rockets outlive it). A Support Ship never wards it (`accepts_ward()` false). Level 1 flies it on the
`carrier_hold` route at Planet Approach 65.0 s.

**Example:**
```gdscript
# Brain-driven — just .at(); on an Assault level it is placed on a route
b.carrier().at(0, -260)
```

---

### `space_fortress` — Space Fortress (Phase 11 boss)

**Builder:** `b.space_fortress()` (const `WaveBuilder.SPACE_FORTRESS`, Phase 11 t5)  
**Scene:** `space_fortress/space_fortress.tscn` — see [`ENEMY.md`](../assault/scenes/enemies/space_fortress/ENEMY.md)  
**Movement:** Brain-driven (`FortressBrain` + `EnemyMover`); **no route, no `.delay()`** (a boss is placed alone, at its wave's trigger). Turns its stronger sector to the player slower than a circling player; Assault: descends at 90 px/s to world y 180 and holds, then from `core_exposed` bobs ± 100 px vertically with x fixed (no engagement budget, no exit; the section timeout or its death ends it). In Open Space its new station points keep out of wells and, except on Easy, put them between it and the player.  
**Shoots / launches:** five batteries (t7): spread cannon 45°, rapid pulse 135°, heavy artillery 225°, rocket battery 315° (corner diagonals, 100° arcs) and a sweep beam 0° (140°), at most two attacking at once (three in `critical`, when every cooldown is x 0.6); a dead battery silences its lane. Its rockets persist after its death (the second bounded persistent-ordnance exception). Geometry weapons (t16): hull spokes from `shields_exposed` (two every 8 s, four every 6 s in `critical`; the hull spins while they are lit), a gapped ring pulse from `core_exposed` (every 6 / 3.5 s, max radius 640) and the core bullet ring in `critical` (12 rounds every 2 s, precessing 0.24 rad). Each battery's light is yellow while its gun winds up, and the core turns steady yellow for 0.5 s before every bullet ring. Measured Assault density stays inside 13.3 rounds/s mean and 30 per 2 s in every phase (worst: critical, 8.2 / 23).
**Escorts:** its reinforcement bays launch swarm drones from the hangar, and fighter and Gatling pairs when its batteries and generators fall.  
**HP:** an armoured ring hull nothing hurts + nine parts: five batteries 260, hangar 300 (locked: doors), two shield generators 360 (locked until two batteries
are wrecks; each bubbles the batteries / hangar of its half), core 1500 (locked until both generators are wrecks). **The core's death is the fortress's.**  
**Score:** 1500  
**Naming:** never "station" — Open Space has "Fortuna Space Station".  
**Placed:** level 1's `station_assault` section (`ENEMIES_CLEARED`) and one in the hub.

---

### `dreadnought` — Dreadnought (Phase 12 hunting boss)

**Builder:** `b.dreadnought()` (const `WaveBuilder.DREADNOUGHT`, Phase 12 t6); not placed in a level; one in the hub, far south-west  
**Scene:** `dreadnought/dreadnought.tscn` — see [`ENEMY.md`](../assault/scenes/enemies/dreadnought/ENEMY.md)  
**Movement:** Brain-driven (`DreadnoughtBrain` + `EnemyMover`, t7): Open Space hunts on long arcs (closes on a curve, orbits 700 px with one broadside in, side jets, leash 1400 / lose 1800 for 4 s); one engine lost lists it (slow, lopsided turns, crabs toward the dead side), both stop it (thrusters only); Assault flies a stadium loop (legs y 160 / 400) after a straight-down entry — no budget, no exit. In Open Space it turns away from wrecks and wells well ahead, along its nose (never a sideways slide); its ram, a crippled hull and Assault ignore them. With both broadsides live (or both dead) it orbits, except on Easy, to put the player between itself and a nearby well or reactor field.  
**Shoots / launches:** two broadsides (three Heavy Shell mounts a side, a 6-shell ripple that sweeps as the hull turns, silent while the jets burn), a 5-rocket missile fan, a slow energy torpedo (120 HP: three Standard shots defuse it) from a bow-chaser tube; each weapon part's death silences its attack and bursts 2 Gatling Interceptors from the wreck (caps 6 / 4); a burning `EngineWake` trail behind each live engine; in `critical` a telegraphed ram (35 contact damage, charge only; engine lights yellow, white from the tick its line freezes). A broadside's light is yellow while its guns wind up. Both engines gone: it stops, no wake, no ram, cooldowns x 0.6, cap 3.
**HP:** an armoured 208 × 448 hull nothing hurts + eight parts, all vulnerable from the start: torpedo tube 200, missile rack 220, two broadsides 260, shield
generator 160 (its bubble, 120 points, covers the core and both engines), core 900, two engines 240. **The core's death is the Dreadnought's.**  
**Score:** 1500  
**Naming:** never "station".

---

### `bomber` — Bomber

**Builder:** `b.bomber()`  
**Scene:** `bomber.tscn`  
**Movement:** AI-driven (`BomberBrain` + `EnemyMover`); On an Assault route it is suspended and drops ordnance only on a cue (`mines`, `gravity_bomb`, `pursuit_bomb`; Phase 15 t14), announced by a `bay` cue. Its bay doors open and glow yellow before anything drops. Otherwise it flies bombing runs (Phase 4 t10): a mine wall across where a moving player is heading, a gravity bomb on a slow close player, a pursuit bomb on a far or boosting one, then an escape arc — see `bomber/ENEMY.md`.  
**Shoots:** Yes — gravity bombs, mines, pursuit bombs (`EnemyOrdnance`), shootable.  
**HP:** 150 (a wide 96 × 44 body: the wings are shootable); every bomb, mine and pursuit bomb it leaves can be shot down  
**Score:** 80 (ordnance scores nothing)

**Config fields** (`BomberConfig`):

| Field | Default | Notes |
|-------|---------|-------|
| `max_speed` | 240.0 | Transit speed. |
| `run_speed` | 170.0 | Bombing-run speed. |

(Plus the ordnance and prediction fields: read `bomber_config.gd`.)

**Examples:**
```gdscript
# Spawn it and let it fly its own bombing run (no route)
b.bomber().at(0, -400)

# With escort drones (the drones are AI too)
b.bomber().at(0, -400)
b.drone().at(-72, -400).delay(0.4)
b.drone().at( 72, -400).delay(0.4)
```

---

### `missile_corvette` — Missile Corvette

**Builder:** `b.missile_corvette()`  
**Scene:** `missile_corvette.tscn`  
**Movement:** AI-driven (`MissileCorvetteBrain` + `EnemyMover`); closes to its held range (620 Open Space / 460 Assault), then circles the player on a broad, drifting, reversing arc with its nose on them, breaking off sideways inside `min_range` 380. Fires a telegraphed (0.7 s, tubes glow) salvo of 3 rockets (2 Warheads) only at a player inside its 45° nose cone, every 4–5 s, aimed at where the player is heading (kind by distance and motion: Warhead < 420 px, Pursuit at a fleeing player, Cluster at a far crossing one, else Dumb; except on Easy, a Dumb one down a line blocked by a wreck or asteroid is Pursuit and guided rockets go round cover unless you hug it; against a player inside a lit jammer field, Pursuit and Cluster become Dumb). Leaves when its Assault budget (`engage_seconds` 7.0) ends, after any salvo it has started. On an Assault route it fires only on a `salvo` cue (Phase 15 t14). See `missile_corvette/ENEMY.md`.  
**Shoots:** Rockets (`EnemyRocket`: Dumb, Pursuit, Cluster, Delayed Warhead) from four persistent pools; every rocket can be shot down.  
**HP:** 160 (a 40 px circle); contact damage 30  
**Score:** 70 (rockets score nothing)

**Config fields** (`MissileCorvetteConfig`): `max_speed` 210, `acceleration` 240, `salvo_count` 3, `warhead_salvo_count` 2, `salvo_period_min` 4.0 — the rest in `missile_corvette_config.gd`.

**Level 1:** deep_space 12.0 s, planet_approach 40.0 s and 85.0 s, on routes with `salvo` cues. **Keep it out of `ENEMIES_CLEARED` sections** — its persistent rockets would hold the section open.

**Examples:**
```gdscript
b.missile_corvette().at(0, -400)
```

---

### `support_ship` — Support Ship

**Builder:** `b.support_ship()`  
**Scene:** `support_ship.tscn`  
**Movement:** AI-driven (`SupportShipBrain` + `EnemyMover`); shadows the highest-threat AI-driven ally worth >= 20 (never a Swarm Drone, Bonus Drone, a Carrier, the Space Fortress, the Dreadnought or another support; the Heavy Gunship may be warded) from behind, jinks and evades the player, re-picks a ward the tick its ward dies, and in Assault stays inside the camera view; with no ward it holds near the nearest ally (Assault: leaves after 1.5 s in view without one). Leaves when its Assault budget (`engage_seconds` 9.0) ends. Unarmed. On an Assault route it shields only the partner a `ward(target, seconds)` cue names (Phase 15 t15). It repairs its ward in pulses (`BaseEnemy.repair()`), projects a cyan `EnemyShield` arc onto it (a 360° bubble during the emergency escort) and tows a badly hurt ward away through `accept_tow()`. An asteroid or a wreck between them stops the repair at once and drops the shield after 0.5 s (plus its heartbeat); see `support_ship/ENEMY.md`.  
**Shoots:** Nothing.  
**HP:** 55 (a 34 px circle); contact damage 0 (`ContactProfile` NONE; it cannot be repaired by another support)  
**Score:** 60

**Level 1:** with deep_space's 26.0 s ram pair and planet_approach's 28.0 s ram triple, on routes with `ward` cues. Kept out of `ENEMIES_CLEARED` sections.

**Examples:**
```gdscript
b.support_ship().at(0, -400)
```

---

### `mine_layer` — Mine Layer

**Builder:** `b.mine_layer()`  
**Scene:** `mine_layer.tscn`  
**Movement:** AI-driven (`MineLayerBrain` + `EnemyMover`). Open Space: idles at its patrol point, then, once it notices the player, orbits at 600 px and flies **passes** — it closes on a run-in point, then crosses the player's path sideways at `lay_speed` 170, laying one line of 6 mines (ZIGZAG or ARC, 600 px) from its stern, breaks off and repositions; one line every ~10-14 s. Assault: the same logic clamped to the corridor, **one pass per life** along the horizontal axis, then it leaves. On an Assault route it lays only on a `lay` cue (Phase 15 t14).  
**Shoots:** No guns. Mines (`EnemyMine`: proximity 50 %, chain 20 %, pulse 15 %, homing 15 % by default; drifting and EMP weight 0) from four persistent pools; a player bullet defuses a mine (a chain mine detonates).  
**HP:** 140 (an r 40 circle, ~96 px hull); contact damage 25 (COLLISION)  
**Score:** 60 (mines score nothing)

**Config fields** (`MineLayerConfig`): `max_speed` 240, `lay_speed` 170, `exit_speed` 300, `mines_per_pass` 6, `pass_length` 600, `mine_step` 100, `max_live_mines` 18 / `assault_max_live_mines` 8, `assault_mine_life` 9.0 s, `open_space_mine_life` 0 (never fizzles) with a 240 s backstop, `engage_seconds` 9.0, `pass_period_min`/`max` 5-7 s, `perceive_radius` 650 / `lose_radius` 1500, mine weights `w_*` — the rest in `mine_layer_config.gd`. `.tres` wins over the scene.

**Level 1:** deep_space 16.0 s (from the left) and planet_approach 47.0 s (from the right), on routes with `lay` cues. **Keep it out of `ENEMIES_CLEARED` sections** — its persistent mines would hold the section open. **Hub:** one patrols a 2600 px ring at bearing −22.5°.

**Examples:**
```gdscript
# Spawn it and let it fly its own pass (no route)
b.mine_layer().at(-400, -160)
```

---

### `defense_turret` — Stationary Defense Turret

**Builder:** `b.defense_turret()`  
**Scene:** `defense_turret.tscn`  
**Movement:** None: no `EnemyMover`, and the root never rotates. Its weapon mount turns its head (2.0 rad/s), scans a 90° arc when idle, notices the player (Open Space: within 900 px, lost beyond 1100; Assault: once its centre is inside the view) and tracks them. In Assault an `AssaultDrift` child scrolls it down at 60 px/s like wreckage and frees it below the world; it never counts as an escape.  
**Shoots:** The weapon is its mount (`TurretMount`), picked with `.prop("variant", TurretMount.Variant.X)`: BURST_CANNON (variant 0), a 0.4 s charge then 4 Pulse rounds (8 dmg, 300 px/s) 0.12 s apart with a 0.6 partial lead, then 2.2 s cooldown. It holds fire without line of sight (a wreck or asteroid between) and never fires from off-screen. SWEEP_BEAM (a 0.9 s line at the start bearing on the side the player is moving from, then a 2.0 s sweep of 100 degrees; range 400), LANCE (1.0 s warning, aim locked for the last 0.5 s, one 24-damage hit; range 1100) and BEAM_CANNON (0.9 s warning on a bearing frozen when it appears, 1.2 s lit; range 700) fire `EnemyBeam`s that hurt everything on their line except the turret and its group. ROCKET_BATTERY (variant 2: a 0.5 s tube glow, then a salvo of 2 rockets 0.35 s apart, each Pursuit one time in three and otherwise Dumb; range 900; **fires without line of sight**; 5.5 s cooldown; the rockets outlive the turret) and PULSE_RING (variant 3: idle until the player is within 300 px, then a 0.8 s warning and an expanding energy ring with two gaps out to 280 px, 3.5 s cooldown; it hurts everything it crosses except the turret and its group) are the other turret weapons; HEAVY_CANNON, SPREAD_CANNON, RAPID_PULSE, MISSILE_FAN, TORPEDO_TUBE and BROADSIDE_WALL are the large ships' and bosses' mounts.  
**HP:** 90 (an r 28 circle); contact damage 0 (`ContactProfile` NONE, no `ContactHitBox`)  
**Score:** 60 (`counts_as_escape` false)

**Config fields** (`DefenseTurretConfig`): `perceive_radius` 900, `lose_radius` 1100, `notice_time` 0.3, `assault_drift_speed` 60. Weapon tuning lives in the mount scene (`defense_turret/mounts/burst_cannon_mount.tscn`), never in the config.

**Placed:** in level 1 as a member of Deep Space's `assault_pair` group (3.0 s wave) and, on Hard and Very Hard, of Planet Approach's `jammed_pair` (62.0 s wave), whose jamming tower speeds its guns (see `turret_group` below); in the hub as the sweep, rocket and lance turrets of the hub's `HubDefenseSite` (`presets/hub_defense_site.tscn`, a child of `EnemyContainer`), which the `SectorJammer` beside it is linked to. **Keep it out of `ENEMIES_CLEARED` sections** (persistent fire).

**Examples:**
```gdscript
b.defense_turret().at(-200, -100)
b.defense_turret().at(200, -100).prop("variant", TurretMount.Variant.BURST_CANNON)
```

---

### `heavy_emplacement` — Heavy Emplacement (Phase 8)

**Builder:** `b.heavy_emplacement()`  
**Scene:** `heavy_emplacement.tscn` (the `DefenseTurret` root and brain, its own `heavy_emplacement_config.tres`)  
**Movement:** None, like the turret; an `AssaultDrift` scrolls it down at 60 px/s in Assault.  
**Shoots:** two mounts that aim independently, each slot retuned to 1.2 rad/s: a BEAM_CANNON at (0, -30) (0.9 s telegraph on a frozen bearing, 1.2 s lit) and a BURST_CANNON at (0, 34) (4 Pulse rounds, partial lead). Its beam never hurts its own hull or owner group.  
**HP:** 260 (an r 64 circle); contact damage 0  
**Score:** 150 (`counts_as_escape` false)

**Placed:** in the hub, the centrepiece of the hub's `HubDefenseSite` (`presets/hub_defense_site.tscn`, a child of `EnemyContainer`); not in level 1. **Never place it in an `ENEMIES_CLEARED` section.** See [ENEMY.md](../assault/scenes/enemies/heavy_emplacement/ENEMY.md).

```gdscript
b.heavy_emplacement().at(0, -120)
```

---

### `turret_group` — Turret group (with its power source)

**Builder:** `b.turret_group(WaveBuilder.TURRET_GROUP_ASSAULT_PAIR)` (any preset path under `assault/scenes/structures/turret_group/presets/`)  
**Scene:** a preset, e.g. `assault_pair.tscn`: a BURST_CANNON turret at (−50, 60), a PULSE_RING turret at (50, −60) and a power source at (0, 0) (design px ×2 = world)  
**What it is:** a coordinator, not an enemy (never scored, never in `enemies`). It spawns its members next to it in the container (each an ordinary, scored enemy) and frees itself after the last. In Assault its **x is world-anchored**: `.at(x, y)` lands at world x `640 + 2·x` however the player has panned the view (so `.at(64, -220)` puts the members at 718 / 768 / 818, between level 1's laser columns and clear of the level-start `LaserWallWave`, x 0–672, which kills a group at `.at(-64, -220)`; a static placement in deep_space must clear both); y is camera-relative as usual.  
**Power source** (`power_source.tscn`, member only): HP 150, score 80, `counts_as_escape` false, no weapon; amber lines run from it to each turret. **Killing it shuts every turret of the group down at once, for good**; the dark turrets can still be destroyed for score.  
**Shield generator** (`shield_generator.tscn`, member only; the hub's `hub_defense_site.tscn` carries one): HP 120, score 80, `counts_as_escape` false; while powered it keeps a 360° bubble (50 points, absorbs bullets and rockets, never beams) on every other member including the power source, never on a fence post, never displacing a Support Ship ward; cyan tethers show who is covered. Killing it, or the power source, drops every bubble within about 0.6 s.  
**Stagger:** the group's turrets start their warnings at least 0.3 s apart.  
**Jammer link:** a jamming tower linked to the group (a slot, or `jammer_path` to one beside it) shortens every turret's cooldown to 75 % while lit (90 / 70 / 65 % on Easy / Hard / Very Hard) and draws pale lines to them; killing it stuns the group for 2 s and ends the bonus. Linked: the hub's `HubDefenseSite` to the `SectorJammer` beside it, and the `jammed_pair` preset.
**`jammed_pair`** (`b.turret_group(WaveBuilder.TURRET_GROUP_JAMMED_PAIR)`): the same two turrets as `assault_pair` with a local jammer in the reactor's place; killing the tower stuns the pair but does not switch it off. In level 1 on Hard and Very Hard (Planet Approach's 62.0 s wave); keep it out of `ENEMIES_CLEARED` sections.

**Keep it out of `ENEMIES_CLEARED` sections** (persistent fire). Placed: level 1's Deep Space 3.0 s wave (`assault_pair`), its Planet Approach 62.0 s wave on Hard and Very Hard (`jammed_pair`) and the hub's defense site.

```gdscript
b.turret_group(WaveBuilder.TURRET_GROUP_ASSAULT_PAIR).at(64, -220)
```

---

### Laser fence (Phase 8)
**Builder:** `b.laser_fence()` (`.prop("mode", LaserFence.Mode.CYCLE)` for a temporary barrier; `phase_offset`, `off_seconds`, `on_seconds` the same way)  
**Scene:** `assault/scenes/structures/laser_fence/laser_fence.tscn`: two `LaserEmitter` posts (HP 140, score 40, `counts_as_escape` false) 300 px apart and a laser wall between them (12 damage, 0.9 s warning line first). In Assault its **x is world-anchored** like a turret group's.  
**Counterplay:** shoot a post and the whole fence drops for good (it lingers one second so the explosions finish); AI enemies with hazard avoidance steer round the ends, ones without fly into it. A shield generator never shields a post. **Keep it out of `ENEMIES_CLEARED` sections.** Placed in the hub only (`hub_barrier.tscn`, a CYCLE fence in the defense site); not in level 1.

### `twin_laser_pair` — Twin-Laser Drones (Phase 8)
**Builder:** `b.twin_laser_pair()`; `.at(x, y)` is the pair's midpoint, camera-relative like every ship spawn  
**Scene:** `assault/scenes/enemies/twin_laser_drone/twin_laser_pair_spawn.tscn` (`TwinLaserPairSpawn`, not an enemy, never scored): it spawns two `twin_laser_drone.tscn` drones 420 px apart along its x, binds them into a `TwinLaserPair` rig and frees itself  
**Drone:** HP 30 (r 13), contact 8 (COLLISION), score 30 each, `max_speed` 300; the beam between them is `twin_beam.tscn` (12 per hit, re-hit 0.55 s, 0.8 s warning line)  
**Attack A:** the drones fly to opposite sides of the player 260 px off, show the line for 0.8 s (lenses yellow), then fly the whole line through where the player was and 200 px past at 240 px/s, keeping its length. Open Space: again every 4–6 s. Assault: one attack inside the corridor (a horizontal line from above, or a vertical one from the side when the player is near the top), then they leave.  
**Counterplay:** reach an end (the wall is slower than the player); kill either drone and the line drops at once; a gravity well or a wreck that pulls or stops one drone strains the line and collapses it; the line hurts other enemies too.  
**Keep it out of `ENEMIES_CLEARED` sections.** Placed: level 1's Deep Space 29.0 s wave flies one as two named drone spawns of the layout, the first with `beam_on` / `beam_off` cues; the hub patrols one (draw 17). A Laser Tender (`b.laser_tender()`, below) launches its own pair. See [ENEMY.md](../assault/scenes/enemies/twin_laser_drone/ENEMY.md).

```gdscript
b.twin_laser_pair().at(0, -120)
```

**On a route (Phase 15 t16):** two `twin_laser_drone.tscn` route spawns; drone A's `beam_on(partner)` / `beam_off()` cues light and drop the beam between them (`.route(...).cue(t, &"beam_on", {"partner": &"<B's full spawn name>"})`).

### `laser_tender` — Laser Tender (Phase 8)
**Builder:** `b.laser_tender()`; `.at(x, y)` camera-relative like every ship spawn (spawn it above the view: it flies down into the upper band)  
**Scene:** `assault/scenes/enemies/laser_tender/laser_tender.tscn` (`LaserTender`): HP 160 (r 40), contact 15 (COLLISION), score 120, `max_speed` 200, no gun, two Twin-Laser Drones docked in visible cradles  
**Attack B:** its cradles glow yellow for 0.6 s, then it launches both drones in a V toward two points either side of where the player is going; they land as a 420 px wall across that route, warn for 0.8 s and advance through it. Open Space: one live pair at a time, a 7 s rearm after both drones are gone, a lone survivor flies home and docks. Assault: it holds in the upper band of the screen and launches **once** (a vertical wall 180 px ahead of a strafing player, a horizontal one 260 px above a still one), then leaves; a pair is launched no later than spawn + 10.0 + 0.6 s.  
**Counterplay:** change direction when the cradles glow; go round an end; kill a drone to drop the wall; kill the tender to stop the walls.  
**Keep it out of `ENEMIES_CLEARED` sections.** Placed: level 1's Planet Approach 2.0 s wave (a route spawn of the layout with a `launch_pair` cue); the hub patrols one (draw 16). See [ENEMY.md](../assault/scenes/enemies/laser_tender/ENEMY.md).

```gdscript
b.laser_tender().at(0, -230)  # 100 px above the view
```

**On a route (Phase 15 t16):** a `launch_pair(route_a, route_b, beam_on, beam_off)` cue launches the pair onto two `RouteLaunchPath`s drawn under the tender's spawn (`launch_routes`), each drone flying from its cradle.

### `jammer` — Jamming Structure (Phase 9)
**Builder:** `b.jammer()` (local), `b.jammer(&"pulsed")`, `b.jammer(&"sector")` (Open Space only: never in an Assault wave); `.at(x, y)` is **world-anchored** in Assault (`640 + 2·x`, like a turret group)  
**Scenes:** `jamming_structure/jamming_structure.tscn` (HP 140, field r 240, always on, 0.75 s), `pulsed_jammer/pulsed_jammer.tscn` (HP 160, r 300, 0.8 / 3.0 / 2.5 s cycle, 0.75 s), `sector_jammer/sector_jammer.tscn` (HP 260, r 640, always on, 1.25 s); score 60 / 80 / 120  
**Movement:** none (static structure); drifts down at 60 px/s in Assault and frees below the world rect. **Shoots:** no; contact damage 0.  
**Effect:** inside a lit field the player's H abilities and K rockets are refused (movement, boost, dash and the main gun never are), lifting `stabilise_seconds` after the player leaves or the field goes dark. Enemy ships ignore the field; seeking rockets fly straight in it; a Missile Corvette, and every rocket battery (turrets and the large ships), fires Dumb at a player inside one. An EMP (the player's EMP Blast, from outside the field) switches the field off for its window; the tower stays shootable.  
**Turret link:** a turret group may link a tower: its guns cool down faster while the tower is lit and are stunned for 2 s when it is killed (see `turret_group` above).  
**Level 1:** one local jammer in Planet Approach's 62.0 s wave at world x 480, after the Hacker has gone; on Hard and Very Hard it is a `jammed_pair`, the same tower with two turrets.  
**Keep it out of `ENEMIES_CLEARED` sections.** See [ENEMY.md](../assault/scenes/enemies/jamming_structure/ENEMY.md).

```gdscript
b.jammer(&"pulsed").at(-120, -200)  # world x 400 whatever the camera pan
```

### `hacker_frigate` — Hacker Frigate (Phase 9)
**Builder:** `b.hacker_frigate()`; `.at(x, y)` camera-relative like every ship spawn  
**Scene:** `hacker_frigate/hacker_frigate.tscn` (HP 120, contact 15, score 90)  
**Movement:** AI (`HackerFrigateBrain` + `EnemyMover`, no route): orbits the player at 720 px (Assault 520) on a lopsided 0.18 / 0.30 rad/s arc, slides out of the player's nose and flight-line cones, breaks off when the player comes inside 420 px. Assault: stays on screen for 9 s, then leaves (measured exit ≤ 5.67 s). **Shoots:** no gun. Its **Hijack Pulse** (a 0.9 s charge any hit cancels, then a 1.6 s window every 6–8 s) sends up to 3 control darts at the player's homing rockets within 650 px and turns them back on the player; one pulse per Assault life. On an Assault route it pulses only on a `hijack_pulse` cue (Phase 15 t15).  
**Hub:** one Hacker patrols the sector hub (draw 18, 2600 ring at 67.5 degrees); a sector jammer guards the derelict site, a pulsed jammer sits near the hazards and an EMP zone in the tactical space (see `open_space.md`).  
**Level 1:** one Hacker in Planet Approach's 42.0 s wave, entering from the left.  
**Keep it (and the Disruptor) out of `ENEMIES_CLEARED` sections.** See [ENEMY.md](../assault/scenes/enemies/hacker_frigate/ENEMY.md).

```gdscript
b.hacker_frigate().at(-200, -230)  # 100 px above the view
```

### `bonus_drone` — Bonus Drone

**Builder:** `b.bonus_drone()`  
**Scene:** `bonus_drone.tscn`  
**Movement:** A two-point route (`.route(b.straight_route(...))`).  
**Shoots:** No.  
**Score:** Very high (medal enemy — does not count toward wave-clear bonuses).

**Notes:**
- Level 1's four are `BONUS_DRONE` events of `level_1_layout.tscn`, not wave entries; `level_1_director.gd` spawns each through `_spawn_bonus_drone()`.
- Fast horizontal pass — a two-point route (`b.straight_route(speed, PI / 2)` or `-PI / 2`) that ends after 4.0 s.
- Standard spawn offsets (design units): `Vector2(-680, 60)` for left-to-right, `Vector2(680, 60)` for right-to-left.

**Example (as a wave entry built in code):**
```gdscript
b.bonus_drone().route(b.straight_route(560, PI / 2, -680, 60))
```

---

### `salvage_drone` — Salvage / Emergency Cache Drone

**Builder:** none (Open Space world event; the encounter director places it, Phase 13)  
**Scene:** `salvage_drone.tscn`  
**Movement:** `SalvageDroneBrain` + `EnemyMover` (idle ring, flee, warp-out).  
**Shoots:** No; contact profile NONE.  
**Score:** 0; not counted for wave clear, escape or difficulty budget. Pays 1-2 pickups on a kill. See its `ENEMY.md`.

**Threat costs (Phase 13, `ShipConfig.threat_cost`, Scoring group; read by `EncounterCatalog.threat_of()` for the encounter director's difficulty budget, 30 at Normal and 20 / 38 / 45 on Easy / Hard / Very Hard; 0 = never budgeted):** swarm drone 1; razor drone, fighter, laser emitter, shield generator 2; gatling interceptor, support ship, twin-laser drone, defense turret, pulsed jammer, jamming structure 3; bomber, sniper, ram corvette, laser tender 4; missile corvette, mine layer, sector jammer 5; hacker frigate, heavy emplacement 6; hacker disruptor 7; heavy gunship 10; carrier 16; Space Fortress and Dreadnought 30; power source 1; bonus drone and salvage drone 0.

---

## Non-Enemy Spawns

### `ally` — Ally Fighter

**Builder:** `b.ally()`  
**Movement:** A two-point route (`.route(b.straight_route(...))`).  
**Behaviour:** Friendly — kills enemies, ignored by player weapons.

```gdscript
b.ally().route(b.straight_route(165, PI - 0.2, -180, 400))
```

### `big_asteroid` / `small_asteroid` — Hazards

**Builders:** `b.big_asteroid()`, `b.small_asteroid()`  
**Movement:** Always give them `.route(b.straight_route(...))` — they have no AI.

```gdscript
b.big_asteroid().route(b.straight_route(210, 0.0, -195, -400))
b.small_asteroid().route(b.straight_route(330, 0.0, -65, -400)).delay(0.3)
```

---

### Hazard profile and wrecks (Phase 6)

Every mover-driven enemy carries three flat `ShipConfig` hazard fields and three wreck fields (`@export_group("Hazards")`).
Avoidance 0..1 is how readily the mover's context-steering stage steers round a hazard, margin is the skim distance in px,
resistance 0..1 scales the pull and slow the ship feels. A `boost()` (every committed attack) ignores avoidance. The wreck
columns are rolled once on death from the brain's seeded `rng`; with no `HazardContainer` nothing spawns. Wreck size:
0 small, 1 medium, 2 large, or *hull pieces* for the four capital ships (`capital_wreck`, Phase 19). A route ship ignores avoidance (it flies its path). The Carrier and the Space Fortress also avoid nothing within 250 px of a
fixed destination or in Assault; the Carrier drives out of a gravity well while an engine lives, and feels no pull in its Assault crossing or while its ram
is armed.

| Enemy | avoidance | margin | resistance | wreck chance | wreck size | explosive chance |
|---|---|---|---|---|---|---|
| Swarm Drone | 1.0 | 12 | 0.0 | 0 | small | - |
| Razor Drone | 1.0 | 16 | 0.0 | 0 | small | - |
| Fighter | 0.8 | 60 | 0.1 | 0.2 | small | - |
| Gatling Interceptor | 0.8 | 60 | 0.15 | 0.2 | small | - |
| Bomber | 0.6 | 70 | 0.4 | 0.6 | large | 0.5 |
| Sniper | 1.0 | 90 | 0.1 | 0.3 | small | - |
| Ram Corvette | 0.5 | 60 | 0.5 | 0.5 | medium | - |
| Missile Corvette | 0.7 | 80 | 0.4 | 0.5 | medium | 0.5 |
| Support Ship | 1.0 | 80 | 0.1 | 0.3 | small | - |
| Heavy Gunship | 1.0 | 90 | 0.6 | 0.5 | 1 hull piece | - |
| Carrier | 1.0 | 140 | 0.8 | 0.75 | 2 hull pieces | - |
| Space Fortress | 1.0 | 190 | 0.95 | 1.0 | 3 hull pieces | - |
| Dreadnought | 1.0 | 60 (4 s lookahead) | 0.85 | 1.0 | 3 hull pieces | - |

Hazards as tools: the Sniper fires from the far side of a wreck, a solo Fighter or squad LEAD waits behind one (COVER) before a
pass, and a Ram near a gravity well lines up its charge to shove the player in. Breaking a Ram plate throws a 12-damage
`DebrisFragment`. See each `ENEMY.md` and `assault/scenes/hazards/*/HAZARD.md`.

**The four heavy ships on the battlefield (Phase 19).** Heavy Gunship, Carrier, Space Fortress and Dreadnought:

- A mine, well, exploding wreck or EMP counts from the **hull's edge**. On the three armoured ships the nearest open part pays, one
  part per blast; another ship's laser beam or ring pays the part it crosses.
- Each gun holds fire when a wreck or asteroid is in **its own** way (rocket and torpedo launchers fire past cover). Guided
  missiles bend round cover unless you hug it (on Easy they never do, so cover always works).
- Each breaks any wreck a ship left that it runs into; a charging Carrier or Dreadnought, or a boosting Gunship, also breaks a
  placed derelict.
- A dead one can leave large hull pieces as cover (Gunship 50 %, Carrier 75 %, the bosses always): ghostly until you are clear of
  them, then solid, gone after 45 s.
- One trick each, in Open Space: the Gunship boosts behind a wreck when nearly dead, the Carrier's drones shield it from you until
  its core opens, the Fortress keeps danger zones between itself and you (on Easy it only avoids them; harder levels try
  harder), the Dreadnought drives you towards one (not on Easy).
- A level's route ships (the Gunships and Carrier of level 1) feel no pull and keep their scripted flight and fire.

---

## Movement Types

Assault ships fly drawn `EnemyRoute`s (`b.straight_route(speed_units, angle, at_x, at_y)` for a straight line, in design units).

**Angle quick-reference:**

| Value | Direction |
|-------|-----------|
| `0` | Down |
| `PI` | Up |
| `PI / 2` | Right |
| `-PI / 2` | Left |
| `PI / 4` | Down-right diagonal |
| `-PI / 4` | Down-left diagonal |

---

## Formation Types

Formations expand **one** `SpawnConfig` entry into N ships. Offsets and delays are relative to the base entry's `.at()` and `.delay()`.

| Builder | Shape | Key params |
|---------|-------|-----------|
| `b.v_formation(count, spread, row_gap, stagger)` | V shape, lead at front | `count`, `spread` (px, default 40), `row_gap` (px, default 12), `stagger` (s delay, default 0.1) |
| `b.wedge_formation(count, spread, row_gap, stagger)` | ^ shape, wings fan forward | Same as v_formation |
| `b.line_formation(count, spacing, axis)` | Horizontal or vertical line | `count`, `spacing` (px, default 30), `axis` (HORIZONTAL/VERTICAL) |
| `b.diagonal_formation(count, step_x, step_y, stagger)` | Diagonal stagger | `count`, `step_x` (px), `step_y` (px), `stagger` (s, default 0.15) |
| `b.cluster_formation(count, radius, seed_override)` | Random cluster | `count`, `radius` (px, default 30), `seed_override` (int) |
| `b.w_formation(count, spread, depth, stagger)` | W shape: centre and outer slots forward, the odd slots trail | `count` (5), `spread` (px, 60), `depth` (px the odd slots trail, 40), `stagger` (s per step out from the centre, 0.1). Spawns centre first (`WFormation`, Ph3) |

**A formation is a spawn layout, not a behaviour.** The slots only decide where and when the ships appear. An AI enemy
(`fighter`, `gatling_interceptor`, `drone`) then takes its role from the squad's `SquadController` — closest = LEAD, the
next two = flanks, the rest = REARs, recomputed whenever someone joins or leaves — and the layout is forgotten. A
formation of route ships keeps its shape for as long as the routes run. (Ph3: `test_wave_builder_formations.gd`
for the layout, `test_fighter_squad.gd` for the handoff.) A W5 of fighters is LEAD + two flanks + two dry REARs; only three
ever shoot.

```gdscript
# V of 5 fighters: one squad (lead + two flanks + two dry REARs), flying its own attack runs
b.fighter().formation(b.v_formation(5)).at(0, -400)

# Diagonal formation of route ships from the right (a route keeps the shape; they act only on cues)
b.ram().formation(b.diagonal_formation(5, 30, 35)).route(b.straight_route(220, -PI / 3.6, 370, -400))

# Random cluster of drones
b.drone().formation(b.cluster_formation(3, 30)).at(0, -400)
```

---

## Enemy Rounds (the bullet family, Ph3)

`assault/scenes/projectiles/enemy_bullet/rounds/` holds six **pooled** enemy rounds, each an inherited scene of
`enemy_bullet.tscn` (so each is an `EnemyBullet` with a `ProjectileLifetime`). `EnemyRounds` (`enemy_rounds.gd`) holds
the six `PackedScene` constants and `pool_size_for()`. A shooter picks one by giving its `BulletPool.bullet_scene`
that scene — there is no per-bullet script and no per-round retuning.

| Round | Constant | Scene speed | Damage | Lifetime (`max_time` / `max_distance`) | Look | Used by |
|---|---|---|---|---|---|---|
| Pulse | `EnemyRounds.PULSE` | 300 | 8 | 8 s / 1400 px | red-pink bolt, 3 px wide | Fighter (AIMED burst), Razor Drone (fired at 250, damage 10), turret mounts |
| Scatter | `EnemyRounds.SCATTER` | 420 | 6 | 2 s / 450 px | short pink pellet, 4 px wide, 2 px hitbox | Fighter (FORWARD burst) |
| Gatling Stream | `EnemyRounds.GATLING_STREAM` | 240 | 4 | 8 s / 1400 px | thin red streak, 2 px wide | Gatling Interceptor |
| Rail | `EnemyRounds.RAIL` | 2200 | 28 | 4 s / 2400 px | white-hot 3 px core with a glow, and a fading `RailTrail` behind it | Sniper (AI shot and its route cue) |
| Heavy Shell | `EnemyRounds.HEAVY_SHELL` | 160 | 20 | 12 s / 1800 px | big pale-pink slug with a dark rim | `HEAVY_CANNON` mounts: the Heavy Gunship's nose cannon and the Carrier's bow cannon (Ph10), the Space Fortress's heavy artillery and the Dreadnought's two broadsides |
| Ring | `EnemyRounds.RING` | 250 | 10 | 18 s / 2400 px | stubby red-pink bead, 4 px wide | Space Fortress core ring (fired at 210, Ph17) |

- **One pool per round per shooter**, a direct child of the enemy root. Size it with
  `EnemyRounds.pool_size_for(max_burst, round_lifetime, min_burst_period)`; a single self-timed shot is a burst of 1
  at its own interval. The shooter's pattern may still override `speed` / `damage` on the acquired bullet;
  `EnemyBullet.reset()` restores the scene's own authored values on reuse.
- `enemy_bullet.tscn` itself stays the legacy orange bolt. Since Ph17 no enemy fires it, only the race mode's
  `RacerWeapon` (gate: `test_enemy_rounds.gd`). The Bomber and the Ram fire no rounds.
- Each round's `max_distance / slowest speed any shooter fires it at` must fit its `max_time`
  (`test_enemy_bullet_lifetime.gd`, the **round lifetime sweep**). The speeds are read from the shooters' config fields
  (`FighterConfig` / `GatlingInterceptorConfig`: `aimed_speed`, `forward_speed`, `round_speed`; a route burst fires at the
  same config speeds), never from a regex or a typed number, so a retuned shooter cannot outrun its round's life. A
  synthetic 100 px/s round with the shared 18 s / 2400 px caps proves the sweep can reject.
- Tests: `tests/integration/test_enemy_rounds.gd` pins what a round is (an `EnemyBullet` with a `ProjectileLifetime`,
  `reset()` restoring the scene's own speed and damage, the Scatter round expiring at 450 px) and
  `EnemyRounds.pool_size_for()`. A fixture shooter exercises the Heavy Shell there.

### Enemy ordnance (Ph4)

Not rounds: `assault/scenes/projectiles/enemy_ordnance/` holds the Bomber's gravity bomb, proximity mine and pursuit
bomb (`EnemyOrdnance`, an `Area2D`; not an `EnemyBullet`, not in `enemies`, never scored). Any player hit defuses one.
Its pools set `persist_after_owner_death`, so what a Bomber dropped outlives it. See `docs/BULLET_POOL.md` and
`bomber/ENEMY.md`.

The proximity mine is the first of the Ph7 **mine family** (`EnemyMine`, `mines/`): PROXIMITY (this one), DRIFTING, HOMING, CHAIN, PULSE (boost
disruption) and EMP, laid by the Mine Layer (`mine_layer/ENEMY.md`) or placed in a `Minefield` (`hazards/minefield/HAZARD.md`). Every mine registers as a
`&"mine"` hazard, so enemies steer round it. Detail: [assault.md](architecture/modules/assault.md) → *Mines and the Mine Layer*.


### Enemy rockets (Ph5)

`assault/scenes/projectiles/enemy_rockets/` holds the Missile Corvette's ordnance: `EnemyRocket` (`enemy_rocket.gd`, an
`Area2D`; one script, `kind` plus exports, no per-kind subclass), `EnemyRocketScenes` (`scene_for(kind)`,
`pool_size_for(kind, cfg)`, `export_of(kind, property, fallback)`) and five scenes. Not rounds and not in `enemies`; never
scored. **Tuning lives in each scene's exports.** Art and `rotation` are nose-up.

| Kind | Scene | Speed (launch → cruise) | Steering | Impact / blast | Life |
|---|---|---|---|---|---|
| Dumb | `dumb_rocket.tscn` | 140 → 520, accel 900 | none (straight at the aim point) | 16 / 36 px, 16 | 4 s / 1800 px |
| Pursuit | `pursuit_rocket.tscn` | 120 → 440, accel 600 | `turn_rate` 1.6 rad/s for `guidance_seconds` 3.0 toward the player's predicted path (`lead_max` 0.8 s) | 18 / 40 px, 18 | 6 s / 2400 px |
| Cluster | `cluster_rocket.tscn` | 120, accel 600 | `turn_rate` 0.7 for 4.0 s; splits within `split_distance` 260 px of the player or at `split_time` 2.0 s into 4 submunitions on a 36° fan, no blast | 16 / 36 px, 16 | 4 s / 1200 px |
| Delayed Warhead | `delayed_warhead.tscn` | 100, accel 300 | `turn_rate` 0.6 for 4.0 s; a player (or any layer-128 hurtbox) inside `trigger_radius` 70 px after `prox_arm_seconds` 0.6 stops it dead; it blinks and detonates after `warning_time` 0.4 s | 12 / 110 px, 30 | 7 s / 1300 px |
| Submunition | `submunition.tscn` | 520, no accel | none; unpooled, frees itself | 8 / 22 px, 8 | 1.2 s / 600 px |

- **Collision (no layer renamed):** the impact `HitBox` is on layer 32 only (`CollisionLayers.PLAYER_ROCKETS`; the name predates
  enemy rockets), mask 128 | 512, closed until the rocket is clear of its launcher (`rocket_clear_radius()`). The shoot-down
  `HurtBox` is on 512, mask 96. So the **impact** hurts enemies, enemy ordnance, Ram plates and asteroids; the **blast**
  (`ContactBlast`, layer 256) is the only thing that hurts the player or allies. A player bullet or missile and a rocket destroy
  each other with no blast; rockets ignore each other; an armoured hull lets a rocket through (`ArmorQuery`).
- **Cover:** a steering rocket goes round a wreck or asteroid (`CoverDetour`); from an Easy ship (`goes_round_cover` false) it
  flies straight at its aim and dies on it. A Dumb rocket or a submunition never steers, so it dies on the cover too.
- **Launcher contract:** `launch(dir, aim_point, launcher)`; the launcher answers `launch_velocity()` (inherited along `dir`) and
  `rocket_clear_radius()`. A launcher that counts `expired` must allow the two-tick lag after a detonation or shoot-down.
- **Pools** are direct root children with `persist_after_owner_death`; submunitions are unpooled and own themselves. See
  `docs/BULLET_POOL.md` ("Enemy rockets").
- Tests: `tests/integration/test_enemy_rockets.gd` is an intent spec, with `tests/helpers/rocket_launcher_fixture.gd`.
  - Guidance and dodging are hand-ticked in both harnesses. Shoot-down, friendly fire (impact hurts enemies, plates and
    asteroids; the real player scenes take the blast only) and the pool hand-over run on real physics.
  - The Cluster rows: it splits at `split_distance` or `split_time` into a 36° fan of 4 unpooled, self-freeing submunitions;
    no blast, nothing if it is shot first, and the split survives a freed launcher.
  - The Delayed Warhead rows: a polled trigger, a dead stop, the blink, the fairness rule
    (trigger + blast) / warning ≥ 420, and the 420 / 700 px/s crossers.
  - The launcher inequality rows read `missile_corvette_config.tres`. Lifetime rows are in `test_enemy_bullet_lifetime.gd`.
  - In the cover rows, launch a ring of rockets at once: a lone launch costs about 0.12 s.

---

## Quick Rules

| Rule | Detail |
|------|--------|
| **Route-flying enemies** | Every non-boss level ship flies a route (`.route(...)` in code, a `LayoutSpawn` curve in a layout). |
| **Routes suspend self-AI enemies** | `drone`, `razor_drone`, `heavy_gunship`, `carrier`, `fighter`, `gatling_interceptor`, `ram`, `sniper`, `bomber` — a `RouteFollower` suspends their AI (`suspend_ai()`); they act only on cues. The ram keeps its ARMOR contact armed. |
| **Routes end by their own rule** | A route frees its ship at its end (off the view or flying out along its last heading). |
| **`sniper` on a route** | The brain is suspended; it shoots only on a cue from a stop. Spawned without a route it runs its AI relocation loop. |
| **Heavy Gunship spawns above the screen** | Use `y` between `-400` and `-600` in design units so it enters from off-screen top (level 1's are layout routes that start above the view). A Carrier uses `y` about `-260` (world-anchored x) and never goes in an `ENEMIES_CLEARED` section. |
| **Offsets are design-unit (640×360 space)** | Do NOT multiply by 2. `WaveManager` handles the `WORLD_SCALE` conversion. |
| **Rockets hurt enemies by impact only** | An `EnemyRocket`'s impact hits enemies, ordnance, Ram plates and asteroids; its blast hurts only the player and allies. A launcher whose rockets can come back over its own hull answers `rockets_pass_through()` true (the Heavy Gunship and the Carrier): they then neither hurt it or its parts nor detonate on them. Without it, never put a launcher where they can overlap (`rocket_clear_radius()` only covers the launch). |
| **Supports never repair supports** | A `SupportShip` is never a ward and `can_be_repaired()` is false; it deals 0 contact damage. |
| **`missile_corvette` and `support_ship` are DURATION-only** | Keep either out of an `ENEMIES_CLEARED` section: rockets persist and hold the section open, and a support has no wave-clear role. Layout lint L8 `clears_in_time` is the gate. |
| **`mine_layer` (and anything that drops persistent mines) is DURATION-only** | Never place it in an `ENEMIES_CLEARED` section: mines outlive the layer (`assault_mine_life` 9 s) and the layer itself defers its budget to the end of a pass. A mine is never in `enemies` and never scored. |

---

## Assault route actions (Phase 15)

In Assault levels every non-boss ship flies a drawn route with its brain suspended and acts only on cues. Actions per family (`<family>_route_actions.gd`; detail in each ENEMY.md -> *Assault: route actions*):

| Family | Actions |
|---|---|
| Swarm / Razor Drone | `dash` (Razor also `pulse`) |
| Ram Corvette | `charge` |
| Fighter | `aimed_burst`, `forward_burst` |
| Gatling Interceptor | `stream` |
| Sniper | `rail_shot` |
| Bomber | `bay`, `mines`, `gravity_bomb`, `pursuit_bomb` |
| Mine Layer | `lay` |
| Missile Corvette | `salvo` |
| Heavy Gunship | `battery`, `cannon`, `rear_missiles` |
| Hacker Frigate | `hijack_pulse` |
| Support Ship | `ward`, `unward` |
| Twin-Laser Drone / Laser Tender | `beam_on`, `beam_off` / `launch_pair` |
| Carrier | `launch`, `battery`, `bow_cannon`, `pulse_ring`, `side_beam`, `missiles`, `stern_gun` (the last two are refused until the core is open) |

Generic to all: `face_player`, `light`, `wait`. Default routes: `assault/layout/templates/`. Bosses and structures keep their own Assault logic (`LayoutMotion.OWN`).


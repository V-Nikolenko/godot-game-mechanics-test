# Phase 17 — roster readability, checklist audit and cleanup: context

Research stage, epic `cmug256vl006dm52w4lr1k3yt`, task `cmug256vq006hm52wi28r7a6h` (2026-12-23, code at `58ae639`). This file records
what exists. `2-research.md` holds the scope check, the external findings, the candidate approaches and the recommendation.

How facts were checked: "measured" = a throw-away headless Godot script in `/tmp` that composited each real enemy scene
(instantiated, `Sprite2D` / `AnimatedSprite2D` drawn through their real transforms); "code" = read in the file named; "docs" = read in
an `ENEMY.md` only. Code-built visuals (`_draw()`, particles, shaders, `StateLight` glow) are **not** in the composites. Nobody has seen
any of this on a running display.

## 1. Requirements from the attached documents

"IDEAS" = `docs/ideas/cmufkkgmx0001o02y6bnf52bq/ENEMIES_OPEN_SPACE_REWORK_IDEAS.md`; "ENEMIES" = `ENEMIES.md` beside it.

| # | Requirement | Source | State today |
|---|---|---|---|
| R1 | Every enemy answers one readable combat verb; none exists only for different numbers | IDEAS §1.1 | Behaviours exist; **the verb is written down nowhere** (`grep "combat verb"` over `ENEMY.md` and `docs/architecture`: 0 hits) |
| R2 | Movement is part of the weapon | §1.2 | Built per family; not audited as a set (§3 below) |
| R3 | Three visual layers: silhouette visible at small distance, red / maroon / orange accents, small high-contrast gameplay lights. Red = armed, yellow = charging, white = locked shot, cyan = shield, orange = overheating, dark = destroyed. Never recolour the whole enemy by state | §21.1 | Lights exist (`StateLight`), the colour language is broken in five places (§4.3); two enemies have no light |
| R4 | Subtle cool edge highlights so dark silhouettes separate from dark backgrounds, not brighter red ships | §21.2 | **Mostly not met, measured** (§4.1) |
| R5 | Size language 24–36 / 40–72 / 80–120 / 112–160 / 192–320 / 320–512 px against the 64 × 64 player | §21.3, roster table §2 | Mostly met; drawn size falls short for five enemies (§4.2) |
| R6 | Sprite recommendations: exaggerated small drones, narrow sniper, wide bomber, carriers and bosses built from modules | §22 | Met, except the Bonus Drone's old art |
| R7 | Every specialist has at least one readable visual **state change** | §23 | Met by most; missing on the Bomber (§4.4) |
| R8 | The first-pass roster (11 types + 2 bosses) is present | §36 | **Met** (§2) |
| R9 | Every enemy has at least one automated test in both Open Space and Assault, the same specification with only the constraint changed | §40 | Rows exist for 27 of 28 scenes; **nothing enforces it** (§5) |
| R10 | The 17-question checklist is answered for every enemy | §43 | 10 of 25 `ENEMY.md` files have a checklist section, four of them short (§3) |
| R11 | Orphan art `yellow_shielded.png`, `yellow_unshielded.png` | ENEMIES *Cross-cutting findings* | Still there, plus five more orphans (§6.1) |
| R12 | Dead config fields: Kamikaze `collision_damage`, Bonus Drone `movement_speed` | ENEMIES *Cross-cutting findings* | First is gone with its enemy; **second still dead**, plus one new one (§6.2) |
| R13 | Retired enemy scenes / configs left behind | ENEMIES, phase scope | **None left** in `assault/scenes/enemies/`. Leftovers are art, dead members and prose (§6) |
| R14 | Roster documentation current | phase scope | Stale in the places listed in §7 |

## 2. The roster and first-pass coverage (R8)

28 scenes under `assault/scenes/enemies/` with a `BaseEnemy` root. §36's list maps one to one: Swarm Drone, Fighter, Razor Drone,
Gatling Interceptor, Bomber, Sniper, Ram Corvette, Missile Corvette, Support Ship, Heavy Gunship, Carrier; bosses Space Fortress and
Dreadnought. All thirteen are in the hub (`sector_hub.gd` draws 1–22). All but the Dreadnought are in level 1's layout.

**Hacker Disruptor is built and tested but appears nowhere in the game:** no hit in `wave_builder.gd`, `encounter_catalog.gd`,
`sector_hub.gd` or `sector_hub.tscn`. Its placement was handed to Ph13 / Ph16 and neither did it. It is outside §36's list, so R8 holds.

Dynamic encounters (`open_space/systems/encounters/encounter_catalog.gd`) use Swarm, Razor, Sniper, Fighter, Mine Layer, Heavy Gunship,
Missile Corvette, Carrier, Support Ship, Bomber and Ram. The Gatling, Laser Tender, Twin-Laser pair and Hacker are ambient-only.
Jammers, fences and turret sites belong to no encounter.

## 3. Checklist audit (R1, R2, R10)

### 3.1 Which files answer §43 today

- **Full (17+ entries):** `defense_turret`, `dreadnought`, `fighter`, `gatling_interceptor`, `laser_tender`, `twin_laser_drone`.
- **Partial (13–15 rows, some questions merged or missing):** `missile_corvette`, `salvage_drone`, `support_ship`.
- **Prose, 5 bullets:** `hacker_frigate`.
- **None (15):** `bomber`, `bonus_drone`, `carrier`, `heavy_emplacement`, `heavy_gunship`, `jamming_structure`, `laser_emitter`,
  `mine_layer`, `power_source`, `ram_corvette`, `razor_drone`, `shield_generator`, `sniper`, `space_fortress`, `swarm_drone`.
- **No `ENEMY.md` at all:** `hacker_disruptor`, `pulsed_jammer`, `sector_jammer` (variants of a documented base).

### 3.2 Audit of the 15 without a checklist, plus the Disruptor

Made by a read-only subagent from the docs and code. I re-checked the claims marked † in the code. Ranges and phase behaviour mostly come
from the docs; the task that writes a checklist must confirm its own answers.

| Enemy | Verb: the question it asks | Behind / boosts away | State change on the sprite (§23) | Used with others | Weakest answers |
|---|---|---|---|---|---|
| Swarm Drone | Can you dodge the lunge twice? | Evades inside 90 px / leads a boosting player | Light only | six dynamic encounters | locks on the last yellow tick, no white |
| Razor Drone | Bluff or real? | Keeps orbiting / slower, strikes the rear on a turn-back | Light only | `scout`, `strike_group` | on a route the white never shows† |
| Sniper | Can you break the line before the lock? | Leaves only after a shot or a refusal / full intercept | Barrel unfolds | four encounters | no reaction to a player closing in before AIM |
| Bomber | Will you leave this lane? | No rear defence / a boost forces a mine wall | **None:** bay hatches are painted on | `bomber_fighters`, `strike_group` | no wind-up: light goes straight to red as it starts dropping† |
| Ram Corvette | Can you open the armour, then sidestep? | Only turns / leads up to 0.6 s | Plates glow and vanish | `support_ram` | aim frozen while the light is still yellow; white only once moving† |
| Mine Layer | Can you remember where it is unsafe? | Tail mine / re-plans on a boost | Hatch and wake | `sniper_ambush` | none serious |
| Heavy Gunship | Which side do you strip? | Turns or breaks away, rear pod only in EMERGENCY / no boost reaction | Vents, wrecks, sparks | `heavy_patrol`, `gunship_swarm` | rear open until EMERGENCY; self-hits (§8) |
| Carrier | Which part do you take first? | Pulse ring, missiles / pursuit missiles past 450 px | Doors, wrecks, core plating | three encounters + reinforcement | hangar yellow also means "open" |
| Space Fortress | Which sector do you open? | Turns slowly, circling is the counterplay / stays in its zone | Doors, shutters, wrecks, overlay | its own escorts | white core blink means "critical", not "locked"† |
| Heavy Emplacement | Can you break two firing angles? | Heads turn 1.2 rad/s / both weapons lead | Heads aim, dim, droop | hub defence site only | beam aim locks at telegraph start but stays yellow (`beam.tscn:9` `commit_seconds` 0†) |
| Jammers (3) | Fight without abilities, or kill the tower? | N/A | Ring and light; hull never changes | no encounter | local and sector have no "about to" cue (always on) |
| Shield Generator | Kill the support first? | N/A | Tethers and bubbles; dish on power loss | hub site only | **no `StateLight`**†, unlike the fortress generators' cyan |
| Power Source | Can you find a lane to the reactor? | N/A | Glow turns off with its group | `assault_pair`, hub site | no light; dies before its dark state is seen |
| Laser Emitter | Shoot the post or fly round? | N/A | Light and beam | hub barrier | none serious |
| Bonus Drone | Can you hit it in time? | N/A | None (static gold tint) | none, by design | old art; no test of its own |
| Hacker Disruptor | Can you interrupt it before your abilities lock? | Breaks off inside 420 px / follows | Dish opens; a fin marks the variant | **placed nowhere**† | the placement |

### 3.3 Verbs of the ten that have a checklist (proposed wording)

Fighter "Can I evade its attack run?"; Gatling "Can I leave its lane before the stream?"; Missile Corvette "Can I survive the salvo and
get behind it?"; Support Ship "Can I kill it before the formation becomes overwhelming?"; Hacker "Can I stop it turning my weapons against
me?"; Defense Turret "Can I break the structure before it makes this space unsafe?"; Laser Tender "Can I stop the launch, or slip the
wall?"; Twin-Laser Drones "Which endpoint can I reach?"; Dreadnought "What do I take apart first while it hunts me?"; Salvage Drone "Can I
catch it before it warps out?" No two enemies share a verb, so **no enemy fails §1.1**.

### 3.4 Gaps that recur across enemies

1. **Off-screen attackers have no warning.** An Open Space enemy outside the 1280 × 720 view may start an attack while its light is out of
   sight. The Sniper's long aim line is the only cue that reaches into the view. (Salvage's missing off-screen indicator is the same
   absent widget.)
2. **White is not reliably "locked"** (§4.3).
3. **Plain hulls never look damaged.** Only `EnemyModule` parts spark and leave wrecks.
4. **Fighter and Gatling show state only through the light** (their own checklists say so; the Gatling's barrels do not spin).

## 4. Readability, measured (R3–R7)

### 4.1 Silhouette edge against the background

Contrast ratio (CR) is WCAG relative luminance, against the hub's `Background` colour (0.04, 0.04, 0.08) (`sector_hub.tscn:48`). For each
outline pixel: the **best** CR within 2 px, so a sprite with a dark outline and a bright second ring is not punished. The figure is the
share of the outline reaching 3:1.

| Outline at ≥ 3:1 | Enemies |
|---|---|
| 0–20 % | Hacker 0, Disruptor 0, Carrier 8, Heavy Emplacement 16, Support Ship 17, Sniper 17 |
| 21–50 % | Gatling 35, Bonus Drone 35, Heavy Gunship 40, Pulsed Jammer 44, Sector Jammer 45, Fighter 47 |
| 51–70 % | Dreadnought 51, Twin-Laser 53, Shield Generator 54, Laser Tender 57, Missile Corvette 58, Mine Layer 61, Ram 66, Razor 68, Laser Emitter 68 |
| > 70 % | Power Source 73, Defense Turret 74, Local Jammer 75, Space Fortress 78, Swarm 85, Bomber 85, Salvage 93 |

- The outermost pixels alone are far darker: mean CR 1.0–1.4 on 19 of 28 (Fighter 1.16, Corvette 1.08, Support 1.11, Tender 1.19). The edge
  *hue* is already cool on most sprites; it is only too **dark** to see. At 1× in the composite, the Hacker, the Sniper and the Support Ship
  read as their cyan light plus a smudge.
- Over cloud_descent the opposite holds: measured mean cloud colour (0.81, 0.87, 0.94), and dark hulls stand out well there (nearly 100 %
  of every outline ≥ 3:1). A fix must not break that.
- Mine sprites have the same dark outline (outermost CR 1.07–1.09, all six) but bright bodies. Dumb and Pursuit rockets are thin
  dark-magenta 8 × 24 px sprites (outermost CR 1.72 / 1.47, mean 2.25 / 1.82): **the least visible things that hurt the player.** The
  Bomber's gravity and pursuit bombs are code-drawn, dark grey body with an armed ring (not measured).

Prototype (in `/tmp`, not in the repository): recolouring only the outline pixels below 3:1 to steel blue (0.33, 0.45, 0.62) gives CR 4.0
on the hub and 3.6 on the clouds. A dimmer (0.25, 0.34, 0.48) gives 2.7 on the hub. The steel version read clearly on six test ships at 1×
and 2× and kept their palette.

### 4.2 Size: drawn pixels, not canvas

| Enemy | Target (§2) | Drawn (w × h) | Body shape | Note |
|---|---|---|---|---|
| Razor Drone | 40–56 | 28 × 36 | 25 | **below its class**; canvas is 48 × 48 |
| Twin-Laser Drone | small (24+) | 22 × 22 | 26 | just below 24 |
| Missile Corvette | 80–112 | 64 × 69 | 80 | **below its class** |
| Hacker / Disruptor | 80–120 | 36 × 90 | 80 circle | length fits; circle is 22 px wider than the hull on each side |
| Mine Layer | 80–112 | 63 × 88 | 80 | length fits |
| Support Ship | 72–104 | 48 × 75 | 68 | length fits |
| Fighter | 56–72 | 42 × 56 | 57 | length fits |
| Bonus Drone | — | 18 × 16 source, scaled | 24 | old 32 px art |

The rest are inside their class (Swarm 26, Gatling 49 × 59, Sniper 34 × 56, Bomber 102 × 42, Ram 88 × 83, Tender 76 × 92, Turret 60,
Emplacement 128, Gunship hull 112 × 144, Carrier 186 × 289, Fortress 360, Dreadnought hull 208 × 448).

Each contact box copies its body shape (`test_contact_hitbox_geometry.gd`), so touching empty space beside a Hacker (contact 15), Corvette
(30) or Mine Layer (25) hurts the player. The same margin makes them easier to shoot.

### 4.3 State lights against the colour language

`StateLight` (`global/components/state_light.gd`): `OFF, ARMED, CHARGING, COMMIT, VENTING, SHIELDED`, an **8 px** radial glow, alpha ≤ 0.85,
the same size on a 26 px drone and a 90 px frigate (only Carrier hangars ×2 and core ×3 scale it). At the Open Space cruise zoom of 0.85
it covers about 7 px.

| Break | Where |
|---|---|
| Ram aim is frozen while the light is still yellow; white appears as it moves | `ram_corvette_brain.gd:539-541, 565` |
| Charges and dashes on a route go yellow → red; white never shows, so level 1 never shows "locked" for Ram, Swarm or Razor | `assault/scenes/systems/routes/route_dash.gd:83, 141` |
| The Beam cannon and Sweep freeze at telegraph start but stay yellow | `beam.tscn:9`, `sweep_beam.tscn:9` (`commit_seconds` 0); the Lance (0.5) is right |
| Fortress core blinks white for "critical" | `space_fortress.gd:344-352` (Dreadnought core: same pattern) |
| Bomber has no yellow at all: OFF → red on RUN | `bomber_brain.gd:206-210` |
| Missing: Shield Generator, Power Source; Support Ship by design (projector and tether) | scenes |

Baked **cyan** lights (Hacker, Support, Sniper, Swarm, Ram, Razor) dilute "cyan = shield". The Twin-Laser Drone is all magenta with no red
accent (0 % by the measure used).

### 4.4 State changes (§23)

Present: Sniper barrel, Ram plates, Support projector, Hacker dish, Mine Layer hatch, Carrier doors and plating, Gunship vents and wrecks,
Fortress doors / shutters / overlay, Dreadnought wrecks / plumes / chunks, turret heads, Corvette tube lights. **Missing on a specialist: the
Bomber.** Fighter, Gatling, Swarm, Razor and Twin-Laser use only the light; §23 asks this of specialists, so they pass.

### 4.5 Projectiles

`Line2D` rounds set both `modulate` and `default_color` to the same colour, so the drawn colour is the product: authored (1, 0.4, 0.1)
draws as (1, 0.16, 0.01). All rounds are saturated red at CR ≈ 5 (Rail core 14, Heavy Shell core 6). They read, but Pulse, Scatter,
Gatling and legacy rounds are told apart by shape only. Player shots are cyan-white (CR 16–17), so ownership is clear.

The legacy orange `enemy_bullet.tscn` is still fired directly by the **Razor Drone** (`razor_drone.tscn`), the **Fortress core ring**
(`space_fortress.gd:71`) and the **race** weapon (`assault/scenes/race/core/racer_weapon.gd:5`). Racers are out of the rework, so the base
scene must not be recoloured; the two enemies can move to a scene in `enemy_bullet/rounds/`.

### 4.6 Art never redone

`enemies/drone.png` (Bonus Drone) is the only enemy sprite from before the rework (May 2026). All others were redrawn in Ph2–Ph13.

## 5. Mode-compatibility coverage (R9)

`tests/helpers/enemy_ai_harness.gd` builds the two worlds; they differ only in the `ArenaCamera`, so an AUTO mover finds a constraint or none.

| Where the both-mode row lives | Scenes |
|---|---|
| `test_enemy_dual_mode.gd` (1523 lines) | Razor, Fighter, Gatling, Bomber, Corvette, Support, Sniper, Ram, Mine Layer, Turret, Power Source, Shield Generator, Laser Emitter (through the fence), Emplacement, Twin-Laser, Tender, three jammers, Hacker, Disruptor, Heavy Gunship, Carrier (23) |
| Own file | Swarm (`test_swarm_drone.gd`), Fortress (`test_space_fortress.gd`), Dreadnought (`test_dreadnought*.gd`), Salvage (`test_salvage_drone.gd`) |
| **None** | **Bonus Drone** |

Nothing fails if a new enemy lands without such a row. Rosters that *do* fail for a new scene: `test_contact_hitbox_geometry.gd`,
`test_enemy_contact_damage.gd`, `test_enemy_hurtbox_geometry.gd`, `test_config_instance_isolation.gd`, `test_difficulty_roster.gd`.

**What "Assault" means changed in Phase 15.** A level ship flies an authored route with its brain suspended. The constrained brain is still
live for the Fortress's hangar Swarm drones (a bay with no `AssaultRoute`: `space_fortress.tscn` `Modules/Hangar/Bay`), the Dreadnought's
Gatlings, and structures and bosses with `LayoutMotion.OWN`; elsewhere it runs only in tests.

## 6. Debt sweep

Method: every asset / scene / script checked for its `res://` path, its `uid://` and its `class_name` in all production text; every config
field and function for a reader outside its declaration. A static sweep misses names built at runtime: it falsely lists
`*_route_actions.gd` (found by naming rule) and route templates (picked in the editor). Those are **not** orphans.

### 6.1 Orphan enemy art (0 production references)

In `assault/assets/sprites/enemies/`: `yellow_shielded.png`, `yellow_unshielded.png`, `light_assault_ship.png`, `assault.png`, `drones.png`,
`laser_wall.png` (`laser_wall.tscn` draws rays, not this), and three editor sources: `drones.pdn`, `laser_wall.pdn`, `Безіменний.pdn` (75 KB).
Tests mention `assault.png` and `drones.png` only in a comment that quotes their opacity (`test_entity_sprite_transparency.gd:30, 37`).

**Keep:** `hazards/*_base.png` (documented generator sources, `hazards/README.md`). **Not enemy debt, not this phase:** about 80 unreferenced
racer, mission-select, map and icon images; `overheat.gd`, `scroll_controller.gd`, `weapon_selector.tscn`, race `obstacle.tscn`.

### 6.2 Config fields with no production reader

| Field | Verdict |
|---|---|
| `BonusDroneConfig.movement_speed` (280) | dead; the real speed is the director's |
| `BomberConfig.min_run_length` (160) | dead; only the Fighter's own field of that name is read |
| `CarrierConfig.module_x_extent`, `DreadnoughtConfig.critical_core_ratio`, `SpaceFortressConfig.critical_core_ratio` and `.shields_exposed_battery_losses` | **not dead: mirrors** of scene values, pinned by tests. Editing the `.tres` changes nothing in the game, which is a trap |

Removing a config field also touches the roster rows that pin whole configs (`test_carrier.gd`, `test_space_fortress.gd`, `test_dreadnought.gd`).

### 6.3 Dead members

- **No reference in code or tests:** `EnemyBullet.become_friendly`, `CarrierBrain.is_panicking` / `list_sign`, `CarrierHangars.hangar_ids`,
  `DreadnoughtBrain.ram_ready_in`, `HackerFrigateBrain.orbit_angle`, `MineLayerBrain.live_mines`, `Wreck.is_detonated`, `EnemyMine.is_chained`,
  `AssaultFrame.view_size`, `WaveBuilder.sniper_enemy`, and the level loader chain `WaveManager.load_level` → `LevelResource` ←
  `WaveBuilder.level`. Several are named in docs.
- **Tests only:** `DefenseProfile.apply_alternate()` and its `alternate_accepts_*` flags (Ph4 handed its deletion here),
  `Steering.lead_target` / `EnemyMover.lead_target` (built for completeness in Ph13).
- **Do not delete:** the many other tests-only accessors and signals; they are deliberate test seams.

## 7. Stale documentation

- **`docs/game-structure.md`** (linked from CLAUDE.md and PROJECT.md): "3 patrol drones orbit the sector", "8 types — Light Assault, Sniper,
  Gunship…", "Waves: `level_1_waves.gd` / `level_2_waves.gd`", `WaveBuilder` in `global/utils/`.
- **`ENEMY.md`, rails that no longer exist** (`.move()`, `.free_after()`, `EnemyPathMover`, rail fallback): `bomber:6,91`, `bonus_drone:14,41,50`,
  `heavy_gunship:99,173`, `razor_drone:33,168`, `swarm_drone:119,158`, `space_fortress:289`, `sniper:6`, `mine_layer:6`, `carrier:209`,
  `fighter:237,241` (`shoot_forward()` / `shoot_at_player()` do not exist either).
- **`ENEMY.md`, level 1 still described as AI-flown:** `bomber:8`, `carrier:211`, `heavy_gunship:175`, `mine_layer:108-109`,
  `ram_corvette:8,153`, `sniper:9,135`, `swarm_drone:153,159`.
- **Pointers to deleted things:** `space_fortress:288` (`_build_station_assault()`), `swarm_drone:157` (`test_level1_drone_exit.gd`),
  `jamming_structure:12` (`test_level1_ph9_attacks.gd`), `mine_layer:100` (hatch on a route).
- `docs/enemy-roster.md` is broadly current. It has no verb, size, distance or state-cue summary and no entry for the Disruptor.
- `assault/DEVELOPMENT_PLAN.md` and `docs/enemy-rework/current-enemies.md` are "before" snapshots by decision (Ph3); leave them.

## 8. Items earlier phases handed to Phase 17

| Item | From | In the phase's written scope? |
|---|---|---|
| Recolour legacy bullets; delete `light_assault_ship.png`; delete `apply_alternate()` | Ph3, Ph4 | yes |
| Readability of mines, the drifting mine's missing nozzle | Ph7 | yes (projectiles) |
| §43 audit of Salvage Drone and Dreadnought | Ph12, Ph13 | yes (both have sections; re-check) |
| Delete or keep the brains' Assault code | Ph15 | yes, as a decision |
| Enemy audio (rockets, mines, beams, lock, hijack, EMP, hazards) | Ph2–Ph14 | **no** |
| Boss / part HUD, per-part score, module / cooldown HUD, encounter HUD, barks, Salvage off-screen indicator | Ph9–Ph14 | **no** |
| Muzzle flash, spin-up particles, `spawn_offset` turning with the nose | Ph3 | borderline polish |
| `Hazards` pre-filter (hub CPU), ring round a structure | Ph14 | **no** |
| Heavy Gunship self-hits (Easy 0, Normal 10, Hard 3, Very Hard 8 of 24 seeds) | Ph16 | **no**: a behaviour fix, owner decision |
| "One more gun" for bosses, attack tokens, morale | Ph16 | **no**: shared with Ph18 / Ph20 |

There is **no audio in the project at all**: no sound file and no `AudioStreamPlayer`. Audio would be a new system.

## 9. Modules and files involved

| Path | What it does | Why it matters here |
|---|---|---|
| `global/components/state_light.gd` | The state light | size and colour rules; ~20 enemy families, wrecks, fences use it |
| `assault/assets/sprites/enemies/**`, `.../projectiles/**` | 109 enemy PNGs + ordnance | rim, size, deletion |
| `assault/scenes/systems/routes/route_dash.gd` | Dash / charge on a route | the missing white |
| `assault/scenes/enemies/{bomber,ram_corvette,shield_generator,power_source,space_fortress,dreadnought}/` | Families with cue gaps | fixes |
| `tests/integration/test_enemy_dual_mode.gd`, `tests/helpers/enemy_ai_harness.gd` | Both-mode rows | the §40 gate builds on these |
| `docs/enemy-roster.md`, `assault/scenes/enemies/*/ENEMY.md`, `docs/game-structure.md`, module docs | Roster docs | R10, R14 |

## 10. Existing code to reuse

| Path | What it gives us |
|---|---|
| `scripts/strip-sprite-bg.sh` + `scripts/lib/strip_sprite_bg.gd` | A deterministic headless PNG edit with dry-run and refusal rules: the shape a rim tool should copy |
| `tests/integration/test_entity_sprite_transparency.gd` | Finds every texture an entity draws through `PackedScene.get_state()`, including module textures, without instantiating; its image-aliasing trap |
| `tests/integration/test_difficulty_roster.gd` | The newest roster gate: sweep, `EXEMPT` with a reason, every check a function that returns messages plus a synthetic failing case |
| `test_*_sprites.gd` (`ph8`, `ph9`, `ph10`, `fortress`, `dreadnought`) | Size and art pins that will fail if a sprite's geometry changes |
| `tests/helpers/enemy_ai_harness.gd`, `dreadnought_fixture.gd` | Both worlds, ready-made |
| `EnemyModule`, `ShieldSector` | How cyan "sustaining" is already driven on a generator |

## 11. Conventions that constrain this

- PixelLab art only through the `pixel-art-generation` skill; strict top-down; every image opened and judged; saved with
  `scripts/pixellab.sh`; `.png` and `.import` together. Hand-made edits by script are an accepted precedent (Ph10 t9, Ph13 t12).
- Frozen hurtbox geometry: Ph10–Ph12 hull and part art is drawn exactly to its hurtbox. A rim must recolour inside the silhouette and never
  add pixels.
- Art tasks keep a sprite's node type and name (animation tracks, flip tests).
- `StateLight.State` and every shared enum are append-only. A bullet stays the most vivid thing on screen (light alpha below the bullet's).
- Never hand-type a `uid://`. Deleting an asset means its `.import` too; `test_resource_uid_integrity.gd` and
  `test_project_load_integrity.gd` catch a missed reference.
- Assault route actions draw no random numbers; changing a light there is safe, changing a duration moves `describe()` and the lint.
- Normal difficulty stays bit-identical; HP, damage and speeds never move with difficulty.
- GUT ≤ 240 s (203.65 s at the Ph16 close), whole gate output under 1 MiB (477 KB).

## 12. Dependencies and blast radius

- **Sprite recolour:** scenes and sprite tests only; no behaviour. `test_entity_sprite_transparency.gd` is unaffected (opacity unchanged).
- **Sprite resize** (Razor, Corvette): muzzle, tube-light and `StateLight` positions, `*_sprites.gd` pins. Body and hurtbox can stay.
- **Body or contact shape change:** hurtbox, contact and dual-mode gates, exit probes, `LayoutLint` hull boxes (L2 / L3) and level 1. Large.
- **Light timing:** family tests that read `StateLight` states (Ram, Razor, Swarm, route dash, Fortress, Dreadnought).
- **`DefenseProfile`:** `BaseEnemy` and `EnemyModule` use the class; only `tests/unit/test_defense_profile.gd` uses the alternate half.
- **Razor / Fortress round scene:** `test_enemy_bullet_lifetime.gd` (its slowest-source sum names the core ring), `CoreRingPool` size (72), `test_fortress_weapons.gd`.

## 13. Risks, edge cases, testing requirements

See `2-research.md` §5–§6.

## 14. Open questions for the plan

See `2-research.md` §7.

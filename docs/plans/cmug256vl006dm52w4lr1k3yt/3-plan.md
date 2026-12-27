# Phase 17 — roster readability pass, design checklist audit and cleanup: plan

## Summary for the owner

- **What the player sees:** dark enemy ships get a thin steel-blue edge, so they no longer melt into space (today a Hacker, Carrier or
  Sniper is a coloured light plus a smudge). Enemy rockets get a warm red edge. The colours stay dark hull plus red.
- **Warning lights become truthful:** white always means "it has picked its line, move now"; on level 1 that never showed. Bosses stop
  using white for "badly damaged" (now orange). Lights grow with the ship. The Bomber finally warns you: its bay doors open first.
- **Three ships are redrawn:** the Bonus Drone (old art), and the Razor Drone and Missile Corvette, both drawn too small for their class.
- **Built around it:** automatic checks that fail when a new enemy is unreadable, the wrong size, has no design answers, or is not tested in
  both modes. Every enemy gets its one-line "question to the player" and all 17 checklist answers. Unused art, settings and code go.
- **Confirmed:** all 11 enemy types and 2 bosses of your first-pass list are in the game. **Left out:** sound, HUD work, new behaviour.
- **Risk:** nobody has seen the game run; edges and art are judged on still pictures. Please look at a hub fight and level 1 afterwards.
- **Your choices (default in brackets):**
  1. May ships that were already redrawn get the thin edge? [yes; without it the readability goal is not met]
  2. Redraw the Razor Drone and Missile Corvette bigger? [yes; the Razor also becomes slightly easier to hit, to match its picture]
  3. The Hacker Disruptor is finished but appears nowhere. Place it? [no, only recorded; it needs a play-test first]
  4. Sound for enemy warnings now? [no; its own idea]
  5. Edge-of-screen marker and boss/part health displays now? [no; a HUD idea. The largest readability gap this phase leaves]
  6. Heavy Gunships sometimes hit themselves with their own rockets. Fix now? [no; Phase 18 reworks that ship]
  7. Delete the enemies' unused Assault behaviour? [no; it still runs in the Fortress fight and the both-modes rule needs it]
  8. Delete about 80 unused racer, menu and icon pictures too? [no; some may be planned content]

## For every task

- **Scope.** Looks, light cues, tests, docs, deletion. **No enemy's movement, attack timing, damage, HP, speed, range, score or random draw
  changes.** A light may change when it shows a colour, never when an attack happens. The one named exception is the
  Razor Drone's larger hurtbox (t11).
- **State language** (`StateLight.State`, `global/components/state_light.gd`, append-only): ARMED red = live; CHARGING yellow = winding up;
  **COMMIT white = the aim is frozen**, from the tick the attack direction can no longer change; VENTING orange = overheating or a critical
  reactor; SHIELDED cyan = sustaining a shield; OFF = destroyed, unpowered or harmless. Never tint a hull by state. Recorded exceptions:
  a beam's own drawn line is its lock cue (its light stays yellow); Fighter, Gatling and Missile Corvette re-aim or fan while firing, so
  they go yellow → red and never white; baked cyan pixels are cockpit glass (a shield is always a ring, arc or bubble). Two existing whites
  have no aim to freeze and stay as they are: an explosive wreck's fuse (`wreck.gd`, white / yellow blink = "about to explode") and the
  Hacker's 1.6 s Hijack Pulse (white = "the pulse is out"; brain and route).
- **Visual ranking:** bullet > state light > edge > hull.
- **Edge numbers** (one home: `scripts/lib/sprite_edge.gd`, built in t6): `HUB_SPACE` (0.04, 0.04, 0.08), `CLOUD` (0.81, 0.87, 0.94),
  `MIN_CONTRAST` 3.0 (WCAG ratio), `REACH` 2 px, `SOLID_ALPHA` 0.5, `RIM_HULL` (0.33, 0.45, 0.62), `RIM_ORDNANCE` (0.80, 0.30, 0.30).
  Gate floor: 60 % of the outline readable on each background. *(judgement; the rims were prototyped and looked at)*
- **Rim tool** (t6): `scripts/rim-sprite.sh <png> [--ordnance] [--keep x,y,w,h] [--dry-run]`. It recolours only outermost pixels that fail
  the contrast rule. It never adds, removes or changes the alpha of a pixel.
- **Rim only** hulls, base sprites and ordnance. Never wreck art, module parts, overlays, glows or plumes: parts sit on a hull, and "dark =
  destroyed".
- **The readability gate** is `tests/integration/test_sprite_readability.gd` (t6). Its `PENDING` list names sprites an open task must fix;
  the task that fixes one deletes its line. An entry that already passes fails the gate, so the list can only shrink.
- **Frozen geometry.** Keep every canvas size, sprite node name / type, collision shape and marker position unless your section names the
  change. Contact boxes copy their body shape (`test_contact_hitbox_geometry.gd`); a hurtbox must cover the body
  (`test_enemy_hurtbox_geometry.gd`).
- **Art.** Any PixelLab call: invoke the `pixel-art-generation` skill first; strict top-down, transparent background, saved with
  `scripts/pixellab.sh`, `.png` + `.import` committed together. **Open every changed PNG with the Read tool** at 1× and enlarged, on
  the hub colour and on the cloud colour. The faction is navy / charcoal hull, red or maroon accents. Then
  `godot --headless --path . --import`. The only image library here is Godot's `Image` (no PIL, no ImageMagick).
- **Never hand-type or copy a `uid://`**; leave a new reference without a UID or mint one (`tests/README.md`). Deleting an asset deletes its
  `.import` too. Never run `update_project_uids`.
- **Find callers with** `tools/codegraph/q explain|callers|affected <Name>` before deleting or re-signing anything.
- **Tests first** (GUT, `tests/`; read `tests/README.md`). An existing assertion is edited only where your section names the edit or where it
  pins the exact thing your section changes; say so in the final message. A sweep test is written as a function returning messages plus a
  synthetic case that proves it can fail (the `tests/integration/test_difficulty_roster.gd` shape). Build harnesses inside the test
  body, never inside `use_parameters(...)`.
- **Budget.** GUT was 203.65 s at the Phase 16 close, hard ceiling 240 s, this phase's line **215 s**. Measure with `scripts/gate-time.sh`.
  Gate output stays under 1 MiB. `bash /agent/verify.sh` green before finishing; `scripts/check-test-leaks.sh` after anything that awaits.
- **Docs.** A task that changes a cue, sprite or field updates that enemy's `ENEMY.md` lines and any module-doc line that states the old
  fact (`updating-project-docs` skill). The 17-row checklists are written by t14–t16, not by feature tasks.
- **Decision log.** A deviation a later phase depends on goes under Phase 17 in `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md`.
- **Phase borders.** Carrier and Heavy Gunship behaviour is Phase 18; hazards, line of sight and hull damage looks are Phase 19; beam, mine
  and hazard difficulty and the audit of Phase 18–19 behaviour are Phase 20. Do not build ahead.

## 1. Problem and scope

### 1.1 What the player experiences today

Measured on 28 enemies (`1-context.md` §4): on nineteen of them the outermost outline is almost as dark as space (contrast 1.0–1.4), and on
six almost no part of the outline can be told from the background. The edges are already blue, only too dark to see. The Dumb and Pursuit
rockets are 8 × 24 px dark-magenta slivers. The warning light's "white = locked" never shows on level 1 for a Ram, Swarm or Razor, because
the shared route dash skips it, while a boss core blinks white to say something else. The Bomber gives no warning at all. An 8 px light
marks a 90 px frigate as it does a 26 px drone. No document says what question each enemy asks the player.

### 1.2 Scope changes against the epic text

- **Widened:** the edge pass covers every hull or ordnance sprite that fails a measured rule, not only art "not redone in its own phase" (that
  would be one sprite, the Bonus Drone).
- **Smaller:** 27 of 28 enemies already have a both-modes test, so the invariant is one gate plus the Bonus Drone's row.
- **Already done:** retired enemy scenes and configs are gone. The Kamikaze's dead `collision_damage` went with it.
- **Decided: the brains' Assault code stays** (Phase 15 left this open). It drives the Fortress's hangar drones and any `OWN`-motion ship,
  the both-modes rule needs a constrained brain, and deleting it would edit fourteen families just before Phase 18 reworks two of them.
- **Not taken,** though earlier phases pointed here: audio, HUD (boss / part health, off-screen marker, cooldowns, barks), per-part score,
  attack tokens, Gunship self-hits, muzzle flash and spin-up particles, the `Hazards` pre-filter, an idle ring around a real structure, defense-site
  encounters, squad beams, re-pairing lone Twin-Laser Drones, more player knockback, play-testing of tuning values. None is in this phase's scope;
  section 6 gives the reason for each.

### 1.3 Requirements coverage

| Requirement (IDEAS = `ENEMIES_OPEN_SPACE_REWORK_IDEAS.md`, ENEMIES = `ENEMIES.md`) | Where |
|---|---|
| IDEAS §1.1 one readable verb per enemy, none that differs only in numbers | t14, t15, t16 (verb line, uniqueness gate), t17 (table) |
| §1.2 movement is part of the weapon | t14–t16 (checklist row 3), t17 (table column) |
| §21.1 three layers; accents; gameplay lights; never recolour by state | t3, t4, t5 (lights), t7–t12 (silhouette) |
| §21.2 cool edge highlights, not brighter ships | t6 (tool, gate), t7, t8, t9 |
| §21.3 size language against the 64 × 64 player | t6 (size gate), t10, t11, t12 |
| §22 sprite recommendations | t10–t12 for the gaps; t14–t16 confirm the rest in checklist row 1 |
| §23 every specialist has a visible state change | t5 (the only specialist without one), t14–t16 row 13 |
| §36 first-pass roster present | Confirmed by the research; t17 records it. All 13 are placed in the hub |
| §40 every enemy tested in both modes, same spec | t13 |
| §43 checklist for every enemy | t14, t15, t16 |
| ENEMIES: orphan art | t1 |
| ENEMIES: dead config fields | t2 (Bonus Drone `movement_speed`, Bomber `min_run_length`, four mirror fields) |
| ENEMIES: retired files, roster docs current | t1 (dead members), t14–t17 |
| ENEMIES: naming collision "space station" | done in Phase 11 (Space Fortress) |
| §5–§20, §24–§35, §37, §42 | earlier phases; later phases 18–20 for heavies, hazards and late integration |

## 2. Design

### 2.1 Deleting orphans and dead members (t1)

**Art**, all in `assault/assets/sprites/enemies/`, each with its `.import` where one exists: `yellow_shielded.png`, `yellow_unshielded.png`,
`light_assault_ship.png`, `assault.png`, `drones.png`, `laser_wall.png`, `drones.pdn`, `laser_wall.pdn`, `Безіменний.pdn`. Re-check each for a
`res://` path and its `uid://` in `.gd`, `.tscn`, `.tres`, `.cfg`, `.godot` before deleting. `tests/integration/test_entity_sprite_transparency.gd`
names `assault.png` and `drones.png` in comments as the highest legitimate values: re-measure and reword. **Keep** `drone.png` (the Bonus
Drone until t10), `hazards/*_base.png` (generator sources) and every racer, menu and icon image.

**Members with no reference in code or tests**, deleted with the doc lines that name them: `EnemyBullet.become_friendly`,
`CarrierBrain.is_panicking` and `list_sign`, `CarrierHangars.hangar_ids`, `DreadnoughtBrain.ram_ready_in`, `HackerFrigateBrain.orbit_angle`,
`MineLayerBrain.live_mines`, `Wreck.is_detonated`, `EnemyMine.is_chained`, `AssaultFrame.view_size`, `WaveBuilder.sniper_enemy()` with the
`SNIPER_ENEMY` constant, and the unused loader chain `WaveManager.load_level()`, `WaveBuilder.level()`, `global/resources/waves/level_resource.gd`
(+ `.uid`). Confirm each with `tools/codegraph/q callers` and a grep for the name as a string (`call(&"…")`, `has_method`); one that turns out
to be used stays and is reported.

**`DefenseProfile.apply_alternate()`** and its four `alternate_accepts_*` flags (`global/components/defense_profile.gd`): delete with their rows
in `tests/unit/test_defense_profile.gd`, the comment in `base_enemy.gd` and the paragraph in `docs/architecture/modules/global.md` (Phases 3
and 4 handed this here).

**Keep:** `Steering.lead_target` / `EnemyMover.lead_target` (a tested primitive of the idea's §3.2 list) and every tests-only accessor or
signal not named above: they are deliberate test seams.

**Proof.** No new permanent "no orphans" gate: static scans miss paths built at runtime (`*_route_actions.gd` is found by naming rule). The
proof is the existing import, load-integrity, UID and suite gates plus a grep per deleted name that returns nothing outside history documents
(`docs/plans`, `docs/ideas`, `docs/epics-done`, `docs/superpowers`, `docs/enemy-rework`, `assault/DEVELOPMENT_PLAN.md`).

### 2.2 Config fields that do nothing (t2)

A field that changes nothing when edited is a trap for whoever tunes the game.

- **Delete** `BonusDroneConfig.movement_speed` (`.gd` and `.tres`; the speed is the route's) and `BomberConfig.min_run_length` (160; only the
  Fighter's own field of that name is read, that one stays). A `BonusDroneConfig` with no field of its own stays as a class: its `.tres` and the
  roster gates need it.
- **Delete** `CarrierConfig.module_x_extent` (100.0). `tests/integration/test_carrier.gd` (its extent rows and the whole-config pin row) takes a local
  `const MODULE_X_EXTENT := 100.0` instead. Update the comment in `carrier.gd` and the line in `carrier/ENEMY.md`.
- **Make the config win** for `SpaceFortressConfig.critical_core_ratio` (0.4) and `.shields_exposed_battery_losses` (2) and
  `DreadnoughtConfig.critical_core_ratio` (0.35). Today the scene's `BossPhase` sub-resources carry the real values and tests only pin the two
  equal; about 25 test lines read the config field, so keep it. Add to `BossPhaseDriver` (`global/boss/boss_phase_driver.gd`):

  ```gdscript
  ## A private, writable copy of the phase, so a host can apply its config before `bind()`. The scene's sub-resource is shared by every
  ## instance and is never written. Null for an unknown id. After `bind()` it warns and returns null.
  func own_phase(phase_id: StringName) -> BossPhase
  ```

  It replaces `phases` with a shallow duplicate of the array and that entry with `duplicate()`, once per phase. `SpaceFortress._ready()` and
  `Dreadnought._ready()` write `own_phase(&"critical").health_ratio = config.critical_core_ratio` (and `own_phase(&"shields_exposed").count =
  config.shields_exposed_battery_losses`) just before the hull driver's `bind()`. The scene values stay as authored defaults. Shipped behaviour
  is identical.

**Tests.** `tests/unit/test_boss_phase_driver.gd`: `own_phase` writes reach this driver only (a second instance of the same scene keeps the
authored value); unknown id gives null; called after `bind()` gives null. `test_space_fortress.gd` and `test_dreadnought.gd`: a boss whose private
config says 0.6 enters `critical` at 60 % core health, not at the scene's ratio; the fortress with `shields_exposed_battery_losses` 1 advances
after one battery. The existing "scene equals config" rows stay green. The whole-config pin rows lose the deleted fields.

### 2.3 The state lights tell the truth (t3)

Rule: COMMIT (white) shows from the tick the attack direction is frozen. Attack timing is untouched.

**Routes** (`assault/scenes/systems/routes/route_dash.gd`, shared by Swarm `dash`, Razor `dash`, Ram `charge`). Today `_lock()` freezes `dir` and sets
ARMED. New: `const COMMIT_LIGHT_SECONDS := 0.15`; `func _commit_light_seconds() -> float` (virtual, returns that constant); `_lock()` sets COMMIT;
`tick()` sets ARMED once, when the flight has lasted that long (`x <= CLOCK_EPSILON` clock style). `ram_corvette_route_actions.gd` overrides it to
return `INF`, so a ram stays white for its whole charge, as its brain's CHARGE does. `cancel()`, `_finish()` and the family `_on_end()` lights stay as they are
(Razor ARMED, Ram OFF). `describe()` durations do not change, so lint and layouts are unaffected.

**Ram Corvette brain** (`ram_corvette_brain.gd`, `_tick_wind_up()`): when `aim_frozen` becomes true (60 % of the 0.65 s wind-up) set COMMIT.

**Swarm Drone brain** (`swarm_drone_brain.gd`): the lunge direction freezes in `_enter_burst()`. Set COMMIT there and ARMED from `BURST_COMMIT_LIGHT := 0.12` s
on, off the burst's own elapsed time.

**Boss cores.** `SpaceFortress._process()` and `Dreadnought._step_blink()` blink COMMIT / OFF in `critical`; blink **VENTING** / OFF instead (orange = an
overloading reactor; the Dreadnought's engines use COMMIT for its real ram). The `CORE_LIGHT_BLINK` mode, the period and `phase_snapshot()` do not change.

**Shield Generator** (`assault/scenes/enemies/shield_generator/`): add a `StateLight` child at (0, 0) on the dish lens, after `Sprite2D` in the tree.
`ShieldGeneratorBrain` drives it: SHIELDED in `PROJECTING`, OFF in `IDLE` and `UNPOWERED`; OFF from
`on_emp_started()` through the EMP window (the brain is not ticked then), restored by the first tick after it even though the phase did not change.

**Left as they are, on purpose** (write the reason into the family's `ENEMY.md`): the Beam and Sweep cannons freeze at telegraph start and stay
yellow, because the warning line is drawn on the exact path; raising `commit_seconds` would let them re-aim (`beam_turret_mount.gd` uses it as the lock
time). The Power Source's amber glow and power lines are its cue: it never attacks.

**Tests.** `test_route_actions_dash.gd`: the Swarm row becomes ARMED, CHARGING, COMMIT, ARMED; the first COMMIT tick is the tick `locked` turns true; a Ram
charge is COMMIT from the lock to the end; the existing position and rotation traces are unedited. `test_ram_corvette.gd` wind-up row: CHARGING exactly while
`aim_frozen` is false, COMMIT after, both modes. `test_swarm_drone.gd` burst row: COMMIT, then ARMED from 0.12 s, both modes. `test_space_fortress.gd` and
`test_dreadnought.gd` blink rows: VENTING. New Shield Generator rows, both modes: OFF with no group, SHIELDED while it holds a bubble, OFF on power-down
and in an EMP. Also state the rule in `state_light.gd`'s header and in `docs/architecture/modules/global.md` → *StateLight*, in both places with its two exceptions, or the text is false: an explosive
wreck's burning fuse blinks white / yellow (`assault/scenes/hazards/wreck/wreck.gd`, "about to explode"), and the Hacker shows white for its whole 1.6 s Hijack Pulse (`hacker_frigate_brain.gd`,
`hacker_frigate_route_actions.gd`, "the pulse is out"). Neither has an aim to freeze; their code and `test_hijack_pulse.gd` do not change.

### 2.4 Lights sized to the ship (t4)

The light texture is 8 px for every ship; at the hub's 0.85 zoom that is about 7 px on a 90 px frigate. Set the `StateLight` node's `scale` in each
scene by the hull's longest **drawn** side (used rect × sprite scale): up to 40 px → 1.0; above 40 up to 120 px → 1.5; above 120 px → 2.0.

- 1.0: Swarm, Twin-Laser Drone, Laser Emitter.
- 1.5: Razor (36 px now, about 46 after its redraw), Fighter, Gatling, Bomber, Sniper, Ram, Missile Corvette, Support Ship, Mine Layer, Hacker and Disruptor
  (`Dish/StateLight`), Laser Tender, Defense Turret, Shield Generator, three jammers, Salvage Drone (44 px).
- 2.0: Heavy Emplacement, Heavy Gunship, Carrier, Space Fortress, Dreadnought root lights, where the scene has one.

Part lights (`Modules/*/Light`) keep their authored scale. `StateLight` code, colours, alpha cap and positions do not change. If a scaled light
visibly spills past a narrow hull (Sniper), keep 1.5 and say so rather than moving the light: some tests pin its position on the hull.

**Test.** `tests/integration/test_state_light_sizes.gd`: sweep every `BaseEnemy` scene under `assault/scenes/enemies/` for a host light (a `StateLight` not
under `Modules`), assert its effective scale is the class's, with a synthetic 90 px hull at scale 1.0 that must fail. The Razor is measured against
its target length 46 through a `DRAWN_OVERRIDE` entry that t11 deletes. A scene with no host light must be on `NO_LIGHT` with a reason. After t3 these are
exactly three: Power Source (its glow is the cue), Bonus Drone (it never attacks), Support Ship (its projector and tether are the cue). An entry whose scene has a light fails.
The hull is the **first** `Sprite2D` / `AnimatedSprite2D` child of the root in tree order (later ones are overlays), read from an instance that never enters the tree.

### 2.5 The Bomber warns before it drops (t5)

Today the light goes OFF → red at the moment the bombing run starts, and the bay hatches are paint.

**Sprite.** `assault/assets/sprites/enemies/bomber_bay_open.png`, same 104 × 56 canvas and orientation as `bomber.png`, transparent except for the two open wing
bays: dark interior, a warm amber lit rim and the ordnance noses visible, each bay about 16 × 10 px over the painted hatches (centres near x 29 and 75, y 27
in texture pixels; check on the image). A `Sprite2D` child `BayOpen` after the hull sprite, `rotation` π like the hull, hidden by default.
It must read at 1×, so exaggerate.

**Root** (`bomber.gd`): `func set_bay_open(open: bool)`, `func is_bay_open() -> bool`; the only writer of `BayOpen.visible`. Closed on `suspend_ai()`.

**Config** (`bomber_config.gd` / `.tres`): `bay_open_seconds := 0.5`, how long before the run the doors open. Not a difficulty lever: it changes a picture, not a
decision. Add it to the whole-config rows if any pin the Bomber's fields.

**Brain** (`bomber_brain.gd`): in APPROACH, when the predicted time to the line start is at most `bay_open_seconds` (while `_capturing()` use
`_time_to_start()`, before that `_t_approach_left` less the time since the last replan), set CHARGING and open the bay. Latched for this APPROACH until the phase changes
or a new `_choose()`, so it cannot flicker. RUN: ARMED, bay open. ESCAPE and every other phase: OFF, closed. The run starts, drops and draws random numbers exactly as before.

**Brain and EMP.** The brain is not ticked during an EMP window, so an open bay and a yellow light would hang through it. Add `on_emp_started()` (`BaseEnemy.apply_emp()` calls it once; the
Bomber's brain has none today): outside RUN, light OFF, bay closed, latch cleared. The first APPROACH tick after the window evaluates the rule above again and may open the bay a second time. In RUN
nothing changes: it stays ARMED and open, because the paused run resumes and drops. The handler touches no clock, path, prediction or random draw.

**Routes** (`bomber_route_actions.gd`): a new action `bay(seconds = 0.5)`: opens the doors and shows CHARGING for `seconds`, then back to the running action's light or OFF.
`mines` opens the bay while it runs; `gravity_bomb` / `pursuit_bomb` open it for 0.4 s after the drop. Existing light behaviour of `mines` (ARMED while running,
OFF after) does not change; a `bay` during `mines` stays ARMED. `describe()` entry: duration 0.5, `fires` false, `needs_stop` false. `cancel()` (an EMP, the route's end) closes the bay and
switches the light OFF.

**Level 1** (`assault/scenes/levels/edelia/1/level_1_layout.tscn`): two bombers (planet_approach 58.0 s and 98.0 s), each with `mines` at stop 0 + 0.4 s and `gravity_bomb`
at stop 1. Add to each a `bay` cue at stop 0 + 0.0 with `seconds` 0.4, and one at stop 1 − 0.5 (a cue fires at stop arrival + `offset`; a negative offset resolves).
Also add `bay` ahead of the drops in any Bomber route template under `assault/layout/templates/` that carries a drop cue. No drop, route or timing moves.

**Tests.** `test_bomber.gd`, both modes: CHARGING and the bay open at least 0.25 s before the first drop for a stationary and a 200 px/s crossing player; never CHARGING
twice in one approach (without an EMP); an EMP on an AI Bomber showing the cue turns the light OFF and closes the bay on that tick, both stay so through the window, and the cue returns after it if the
line start is still ahead; an EMP in RUN leaves both as they were; bay closed in ESCAPE; the recorded drops (time, position, kind) for a fixed seed equal those of a Bomber with `bay_open_seconds` 0.
`test_route_actions_ordnance.gd`: `bay` opens, lights and closes on time; an EMP closes it and turns the light off; the existing mines light row is unedited. `test_level1_layout_play.gd` or a
small layout row: every Bomber drop cue in level 1 has a `bay` cue 0.3–0.6 s before it. Lint stays at 0 errors.

### 2.6 The edge library, the rim tool and the readability gate (t6)

**`scripts/lib/sprite_edge.gd`** (`extends RefCounted`, static only, no `class_name`; loaded with `preload` by the tool and the gate, so both measure alike). It holds the
constants listed under *For every task* and:

| Function | Meaning |
|---|---|
| `contrast(a: Color, b: Color) -> float` | WCAG ratio, `(L1 + 0.05) / (L2 + 0.05)` on relative luminance of linearised sRGB |
| `outline(img: Image) -> Array[Vector2i]` | solid pixels (alpha ≥ 0.5) 4-adjacent to the **outside**: the region reached by a 4-connected flood through non-solid pixels from a one-pixel margin around the image. Enclosed holes (part sockets) are not outside |
| `readable_share(img, background) -> float` | share (0..1) of outline pixels with a solid pixel of contrast ≥ 3 within 2 px (Chebyshev) |
| `rimmed(img, rim: Color, keep_accents: bool, keep := []) -> Image` | a copy in which each outline pixel whose **own** contrast against `HUB_SPACE` is below 3 takes the rim colour and keeps its alpha. With `keep_accents` a red pixel (`r ≥ 0.35` and `r > 1.4 × b`) is left alone. Pixels in a `keep` `Rect2i` are left alone |
| `drawn_size(img) -> Vector2i` | `get_used_rect().size` |

Convert to RGBA8 on a copy first: `Texture2D.get_image()` returns one shared `Image`. Use packed arrays, not a `Dictionary` per pixel (the Dreadnought hull is 208 × 448).

**`scripts/rim-sprite.sh` + `scripts/lib/rim_sprite.gd`**, modelled on `scripts/strip-sprite-bg.sh` + `strip_sprite_bg.gd`: in place, `--dry-run` prints numbers only,
`--ordnance` uses `RIM_ORDNANCE` with `keep_accents` false (default `RIM_HULL`, true), `--keep x,y,w,h` repeatable. It prints the readable share before and after on both
backgrounds and the number of recoloured pixels, verifies the PNG and reminds you to re-import. It refuses an image with an opaque corner (a painted background or a full card).

Prototype results on the real files: every sprite listed below reaches 100 % on both backgrounds, except the Hacker at 93 % (red pixels kept); a second run changes nothing.

**The gate** `tests/integration/test_sprite_readability.gd`:

1. **Hulls.** For every scene under `assault/scenes/enemies/` with a `BaseEnemy` root (sweep, not a list), the **hull sprite** has `readable_share` ≥ 0.60 on `HUB_SPACE` and on `CLOUD`. The hull
   sprite is the **first** `Sprite2D` / `AnimatedSprite2D` child of the root in tree order; later ones are overlays and are not measured (Mine Layer `Hatch`, Power Source `Glow`, Sniper `Barrel`, Support Ship
   `Projector`, Disruptor `Accent`). This picks the hull in all 28 scenes, whatever the node is called. Plus an `EXTRA` list: `sniper_barrel.png`, `hacker_disruptor_fin.png`, `laser_tender_cradle_drone.png` (they
   extend the silhouette or stand in for a hull).
2. **Ordnance.** The same for each sprite of `assault/scenes/projectiles/enemy_rockets/*.tscn` and each mine scene's body sprite; rockets also need ≥ 60 % of the outline pixels to pass
   **on their own** (`REACH` 0), because an 8 px rocket passes the 2 px rule through its core.
3. **Size.** `SIZE_CLASSES`: scene directory → [min, max] px, inclusive, **no tolerance**, for the hull sprite's longest used side × the sprite's scale **as the scene file has it**: read it from an instance that never
   enters the tree, so nothing `_ready()` writes counts (the Bonus Drone is 18 px here; its 1.5× is written at runtime). Swarm 24–36, twin-laser drone **22–36**, bonus drone 24–36, razor 40–56, fighter and gatling 56–72,
   sniper 48–64, bomber 88–120, ram 72–96, missile corvette 80–112, support 72–104, mine layer 80–112, hacker and disruptor 80–120, tender 80–120, gunship 112–160, carrier 192–320, dreadnought 320–480, fortress
   320–512, turret 48–96, emplacement 128–192; structures and the Salvage Drone, for which the idea names no size, 32–96. The twin-laser drone has its own range because it is drawn 22 px on purpose: the weapon
   is the beam between two of them (write that reason beside the entry). Measured today, every ship lies in its range except the three `PENDING` ones. A scene without an entry fails.
4. **`PENDING`**: one entry per rule (share or size) and texture or directory → the task that fixes it. A pending entry that passes fails the gate. Start with (share on the hub today): Hacker 0, fin 41, Carrier hull 7, Sniper 14, barrel
   44, Emplacement 16, Support 17, Gunship hull 17, Bonus 24, Ram hull 32, Gatling 35, Pulsed Jammer 44, Sector Jammer 45, Fighter 48, Dreadnought hull 51, Twin-Laser and cradle drone 53, Shield
   Generator 54, Tender 57, Corvette 58, warhead 45, mines chain 40 / EMP 44 / homing 48 / pulse 41, the rockets under rule 2. Sizes, exactly three: Razor 36 (t11), Corvette 69 (t12), Bonus Drone 18 (t10).

**Tests of the library** (`tests/unit/test_sprite_edge.gd`): black/white contrast is 21; an all-dark disc scores 0 on the hub; an all-white disc scores 0 on the clouds; a dark outline with a bright second ring
passes; an enclosed hole is not outline; `rimmed` keeps every alpha, changes no interior pixel, keeps red accents and `keep` rects, and is idempotent. In the gate: a synthetic dark hull fails, a 39 px hull in a 40–56 class fails,
a stale `PENDING` name fails.
Allotment 2 s of GUT time; load each texture once.

### 2.7 Edges for the small ships and specialists (t7)

Run `scripts/rim-sprite.sh` on, in `assault/assets/sprites/enemies/`: `fighter.png`, `interceptor.png` (Gatling), `sniper.png`, `sniper_barrel.png`, `support_ship.png`, `hacker_frigate.png` (shared with the
Disruptor), `hacker_disruptor_fin.png`, `ram_corvette.png` (the bare hull is only 32 % readable once its plates are gone), `laser_tender.png`, `twin_laser_drone.png` and `laser_tender_cradle_drone.png`. For the last two pass
`--keep` around the four lens pixels (15, 25)–(16, 26) of the 32 px drone and their match in the 28 px cradle art: `test_ph8_sprites.gd` pins the lens as dark.

**Hacker dish.** `hacker_dish.png` has a bright cyan lens under the `StateLight`: it reads as a shield and washes the light out. Recolour the cyan pixels to unlit slate shades around (0.45, 0.50, 0.58), keeping their relative
brightness. No other cyan is touched.

Look at each sprite before and after, at 1× and 3×, alone and all together, on both backgrounds. The rim should read as a thin edge light, not a sticker outline. If one looks wrong, prefer a `--keep` rectangle or a
hand correction over a second rim colour, and record it. Remove these entries from `PENDING`. Update the sprite sentence of each `ENEMY.md`.

### 2.8 Edges for structures, heavies and bosses (t8)

Run the tool on `sector_jammer.png`, `pulsed_jammer.png`, `heavy_emplacement_base.png`, `shield_generator.png`, `carrier/hull.png`, `heavy_gunship/hull.png`, `dreadnought/dreadnought_hull.png` in
`assault/assets/sprites/enemies/`. The Space Fortress (78 %), Defense Turret, local Jammer, Laser Emitter and Power Source already pass: leave them.

The three hulls are drawn exactly to their hurtboxes with empty sockets; the tool keeps every pixel's alpha, so `test_ph10_sprites.gd` and `test_dreadnought_sprites.gd` stay green unedited. Composite each heavy **with its parts and
with its wrecks** in place (instantiate the scene headless and blend the `Sprite2D`s into an `Image`, or place them by hand) and check that hull edges do not cut across a part and that a dark wreck still reads as destroyed. Check that a
Shield Generator, Emplacement and turret group still read as "off" when unpowered. The Dreadnought's sockets open to the outside, so its rim also runs along them: parts cover it; confirm on the wreck composite. Remove these entries from `PENDING`.

### 2.9 Rockets, mines and the last orange bullets (t9)

**Ordnance edges**, in `assault/assets/sprites/projectiles/`: `--ordnance` on `enemy_rocket.png` (Dumb and Pursuit), `enemy_cluster_rocket.png`, `enemy_submunition.png`, `enemy_warhead.png`; the default steel rim on `mines/mine_chain.png`,
`mine_emp.png`, `mine_homing.png`, `mine_pulse.png` (their eye stays the brightest thing). `mine_proximity.png`, `mine_drifting.png` and `energy_torpedo.png` pass already. In the prototype the rockets became clearly visible warm-red darts.
The Bomber's code-drawn bombs have a mid-grey ring that passes: leave them. Remove these entries from `PENDING`.

**Rounds.** Two enemies still fire the pre-rework orange `enemy_bullet.tscn`. Racers use it too and stay unchanged, so the base scene is not recoloured.

- **Razor Drone:** `razor_drone.tscn` `BulletPool.bullet_scene` → the existing `rounds/pulse_round.tscn` (Pulse Round, magenta-red). Speed 250 and damage 10 are still written by the shooter. Its caps (8 s, 1400 px) replace 18 s / 2400 px:
  5.6 s of flight, still far beyond the view, and pool size 4 is unaffected.
- **Fortress core ring:** new `assault/scenes/projectiles/enemy_bullet/rounds/ring_round.tscn`, inherited from `enemy_bullet.tscn`, changing **only** `Visual`: colour (1, 0.3, 0.5), points (0, −5)–(0, 5), width 4, a stubby bead unlike the long Pulse
  Round. Add `EnemyRounds.RING`; `SpaceFortress.CORE_RING_ROUND` uses it. Same lifetime caps, so `CoreRingPool` stays 72 and the 210 px/s source row stays true.

**Tests.** `test_enemy_rounds.gd`: `RING` joins the per-round rows (is an `EnemyBullet`, has a lifetime, `reset()` restores its values). `test_fortress_weapons.gd` passes unedited apart from a scene path. `test_enemy_bullet_lifetime.gd`,
`test_every_round_clears_its_own_lifetime_at_its_slowest_fired_speed()`: add the Razor's `pulse_speed` (250) to the `PULSE` entry's speeds and a `RING` entry (floor `_ROUNDS_RANGE_FLOOR_PX`, speed the Fortress's `core_ring_speed`, 210), both read
from the shipped `.tres` / config, never typed; both pass (1400 / 250 = 5.6 s ≤ 8 s; 2400 / 210 = 11.4 s ≤ 18 s). Add the Razor to `_named_speed_sources()` too; the slowest source stays the core ring at 210.

A new row: nothing under `assault/scenes/enemies/` uses `enemy_bullet.tscn` itself. In scenes and resources it reads the `ext_resource` lines (path **or** the scene's uid); in scripts it strips comments first (`defense_turret/mounts/burst_cannon_mount.gd`
names the file in a doc comment, which is fine). Synthetic lines prove both: a `preload` fails, a comment passes.

**Docs.** `docs/BULLET_POOL.md` → *Picking a round* lists the round constants ("one of the five rounds"): add `RING`. Update the Phase 17 notes in `docs/enemy-roster.md` and `docs/architecture/modules/assault.md` that say these keep the legacy round.

### 2.10 A new Bonus Drone (t10)

The Bonus Drone is a fast, fragile, harmless score target that shows for 4 s in level 1. It still uses the 2026-05 `drone.png` (18 × 16 px drawn, dark red), blown up 1.5× and tinted gold in `bonus_drone.gd`.

New `assault/assets/sprites/enemies/bonus_drone.png`, 32 × 32 canvas, 26–32 px longest drawn side, strict top-down, nose in the same direction as `drone.png` in the scene. It must **not** read as a threat: a courier drone in bright gold / amber with a dark faction frame
and a small cargo capsule, no red accent, no gun, a silhouette unlike the X-shaped Swarm Drone and the teal Salvage Drone. Generate several candidates and choose at 1×.

Delete the runtime tint and scale from `bonus_drone.gd` (sprite `modulate` white, `scale` 1), keep the `Sprite2D` node name, the r 12 body and hurtbox, 1 HP and no `ContactHitBox`. Delete `drone.png` + `.import` once nothing references it (the
Salvage Drone's comment mentions it). Remove **both** its entries from the readability gate's `PENDING`: the share (24 % today) and the size (18 px today;
the gate reads the scene's own scale and expects 24–36 px, so the size must come from the art, not from a scale). A row in `test_rail_baselines.gd` or the mode gate already covers its flight: do not duplicate it.

### 2.11 A Razor Drone the size of its class (t11)

Class 40–56 px; drawn today 28 × 36 on a 48 × 48 canvas. Redraw `assault/assets/sprites/enemies/razor_drone.png` on the **same canvas** so its longest side is 44–48 px and its width at least 34 px: same design (two crescent blades with a pale-cyan edge around a slim dark body with
two red dots), bolder and with a readable outline. Regenerate with the current sprite as the style reference; do not scale it by a fraction. Nose direction and node names stay. `StateLight` (0, −10) must still lie on opaque hull.

**Hit area.** Body and `ContactHitBox` keep their circle (r 10 × 1.25 = 12.5 px): the drone does not become harder to dodge, and movement and corridor behaviour are unchanged. The **hurtbox** gets its own `CircleShape2D` of radius 18 (scale 1), so shots at the bigger wings
count instead of flying through them. This makes it slightly easier to hit: a deliberate, owner-visible change. `test_enemy_hurtbox_geometry.gd` (hurtbox covers the body) and `test_contact_hitbox_geometry.gd` stay green. Record both radii in `razor_drone/ENEMY.md`.

**Tests.** A row in `test_razor_drone.gd`: hurtbox radius 18, body and contact 12.5 px, the drawn longest side 44–48, a real player bullet (half-width 2.36 px) passing 18 px off-centre hits, and one passing 22 px off-centre misses (the new
reach is 20.36 px; the old one was 14.86 px, so the 18 px row fails on the old hurtbox). Remove the Razor's size entry from `PENDING` and the Razor from `DRAWN_OVERRIDE` in `test_state_light_sizes.gd`; its light keeps scale 1.5. If a kill-time or
density row moves, report it rather than retune it.

### 2.12 A Missile Corvette the size of its class (t12)

Class 80–112 px; drawn today 64 × 69 on a 96 × 96 canvas, inside an r 40 body, hurtbox and contact circle, so the player is hurt by empty space 8 px beside it. Redraw `assault/assets/sprites/enemies/missile_corvette.png` on the **same canvas** at 80–88 px long and 74–84 px wide: same
design (navy T-shaped hull, wide shoulder with a pale edge, maroon hatches, two forward launch tubes), with a readable outline.

Every collision shape and marker stays: `Tubes/TubeL` and `TubeR` at (∓18, 30) with their light sprites must sit on the drawn tube mouths, and `StateLight` (0, 14) on opaque hull. Draw the art to the markers, not the reverse: rocket launch points are behaviour. At most 4 px of
hull may lie outside the r 40 circle. Remove it from `PENDING` (share and size).

**Tests.** `test_missile_corvette.gd`: drawn size 80–88 × 74–84; both tube markers and the light lie on opaque pixels; every opaque pixel is within 44 px of the centre. Existing texture-path and launch rows pass unedited. Update the sprite line of `missile_corvette/ENEMY.md`.

### 2.13 Every enemy is proven in both modes (t13)

`tests/helpers/enemy_ai_harness.gd` builds the two worlds (`open_space()`, `assault()`); they differ only in an `ArenaCamera`, so an `AUTO` mover finds a corridor or none. Nothing fails today when a new enemy has no both-modes row, and the Bonus Drone has none.

**Gate** `tests/integration/test_mode_compatibility.gd`, table in `tests/helpers/mode_specs.gd` (no `class_name`):

1. **Sweep** every scene under `assault/scenes/enemies/` with a `BaseEnemy` root (at least 28). One without an entry in `SPECS` fails; a stale entry fails.
2. **Shared spec**, one function called with each harness and no branch on the mode: spawn it at (640, 200) with the player at (640, 560); hand-tick 60 physics ticks; it is in group `enemies`, its position, rotation and velocity stay finite, it is not freed by itself; then a lethal hit kills
   it once (`died` emitted exactly once).
3. **Family spec**, `SPECS[scene] = {spec, params, kill}`: a static function `(harness, scene, params) -> PackedStringArray` of messages, run with **the same params in both worlds**. Kinds:

| Kind | Meaning | Families |
|---|---|---|
| `engages` | with `start_engaged`, enters one of `phases` within `seconds` of hand ticks | Fighter RUN_IN; Gatling STREAM; Bomber RUN; Sniper AIM; Ram WIND_UP; Swarm WINDUP; Razor WINDUP or FEINT_WINDUP; Missile Corvette TELEGRAPH; Mine Layer LAY; Hacker and Disruptor TELEGRAPH; Laser Tender LAUNCH; Heavy Gunship BROADSIDE; Carrier SCREEN **or** CROSS (its crossing is what the corridor changes) |
| `pair` | a `TwinLaserPairSpawn` pair reaches rig phase TELEGRAPH | Twin-Laser Drone |
| `wards` | with a Fighter beside it, takes it as ward | Support Ship |
| `aims` | a mount reaches TELEGRAPH or FIRE at the player | Defense Turret, Heavy Emplacement, Space Fortress, Dreadnought |
| `structure` | does its job on a group or field: powers, shields, holds a fence beam, locks abilities | Power Source, Shield Generator, Laser Emitter (through its fence), three jammers |
| `target` | never hurts (no contact box, or damage 0), dies to its config HP, carries its `score_value` | Bonus Drone, Salvage Drone |

`kill` defaults to a `received_damage` on the root hurtbox of at least `max_health`. Exceptions: the Carrier, Fortress and Dreadnought die through their `core` part's `destroy()` (set the death duration to 0 or tick it out). The **Ram Corvette** refuses every hull
hit while a plate lives and exposes itself deferred: break its three plates with a ROCKET-typed `HitBox` (as `test_ram_corvette.gd::_break_plate()` does), await one frame so `_expose()` runs, then hit the root hurtbox.

`params` carry the family's own geometry, identical in both worlds. The shared 360 px distance does not suit the **Hacker and Disruptor**: inside `min_range` 420 px they break off first, and beyond `pulse_trigger_range` 870 px they never start. Spawn them 520 px from the
player ((640, 100) against (640, 620)); the first TELEGRAPH comes after `first_pulse_delay` 2.0 s. Where a family already has a both-modes row in
`test_enemy_dual_mode.gd`, copy its spawn and timing; that file is not rewritten. Set phases and seconds so that each holds with a margin **inside the Assault engagement budget**.

4. **Mobile families in levels have route actions.** Every scene constant of `WaveBuilder` whose root has an `EnemyMover` resolves, through `RouteActions.script_for_scene()`, to a family script and not to the base one; exemptions carry a reason (the bosses and structures are `OWN`-motion; the Bonus Drone
only flies). A level ship flies a route with its brain suspended, so the "Assault" world above is the *constrained brain*, used by boss escorts and `OWN` spawns; this row covers the routed half.

**The gate can fail:** a fixture scene with no entry; an `engages` with an unreachable phase; a synthetic enemy that frees itself; one that emits `died` twice. **Cost:** hand ticks only, no real physics frames beyond what a deferred spawn needs; each scene loaded once; nothing written to a
shared `.tres`; at most 4 s of GUT time; `scripts/check-test-leaks.sh` clean. Hand-ticked rows that need exact motion zero the body `collision_mask` or integrate `velocity` themselves, as `test_enemy_dual_mode.gd::_tick()` does.

### 2.14 Verbs, checklists and their gate (format)

Every directory under `assault/scenes/enemies/` with a `BaseEnemy` scene has an `ENEMY.md` with the level-2 heading `## Design checklist (IDEAS §43)` followed by exactly:

```markdown
**Combat verb:** <the one question it asks the player, ending in "?">

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | … |
```

and seventeen rows, in this order: 1 unique silhouette (with drawn size and class); 2 preferred combat distance; 3 movement signature; 4 how it attacks; 5 player approaches from behind; 6 player boosts away; 7 fights off-screen; 8 retreat or reposition; 9 distinct telegraph; 10 killing it changes the
encounter; 11 works in Open Space without camera coordinates; 12 same behaviour in Assault, constrained (brain) and on a route (cues); 13 sprite communicates its state; 14 armour, shields, weak points; 15 works alone; 16 better combined with; 17 deterministic tests. After the table, a **Known gaps** line: each "no" or
weak answer, with the phase that owns it or "accepted" and why.

**Every answer names its evidence:** a config field with its value, a scene node, or a test file. Take the numbers from the shipped `.tres`, not from older prose. An answer may be "no" or "N/A: it never moves". Never write that something looks or feels right: nothing was play-tested. Existing checklists are
converted (their answers are good; re-check numbers and cues), not rewritten.

A variant without its own file (`hacker_disruptor` in `hacker_frigate/ENEMY.md`; `sector_jammer` and `pulsed_jammer` in `jamming_structure/ENEMY.md`) is covered by a *Variants* paragraph in its base's file that names the directory and what changes.

**Gate** `tests/integration/test_enemy_docs.gd`: sweeps the directories; the file or the named variant base exists; the heading, a verb ending in "?", 17 numbered rows, no empty answer; no two enemies share a verb. No `ENEMY.md` names a deleted thing: `EnemyPathMover`, `MovementResource`, `.move(`, `.free_after(`,
`shoot_forward`, `shoot_at_player`, `rail fallback`, a `res://` / `tests/….gd` path that does not exist, or a **bare test file name** (`test_[a-z0-9_]+\.gd`) that is no file under `tests/`: most dead pointers
are bare names, and a dead one must not pass as evidence. `PENDING` lists directories still to do (it only shrinks; a pending file that passes fails). Synthetic cases: a 16-row table, an empty answer, a duplicate verb, a missing test path, a bare name of a missing test. The header says plainly
that the gate cannot tell whether an answer is true. No `res://` path check for prose that is explicitly history (keep history out of `ENEMY.md` instead).

**Dead test names today:** 15 of the 25 files hold ten names, `test_engagement_deadline.gd` in fourteen of them, the rest `test_level1_*` (`drone_exit`, `drone_spawns`, `fighter_exit`, `fighter_fire_density`, `fighter_spawns`,
`heavy_spawns`, `specialist_spawns`, `ph8_attacks`, `ph9_attacks`). Replace each by the test that covers the claim now (usually `test_layout_lint.gd`, `test_level1_layout_play.gd`, `test_level1_patterns.gd` or the family's own test), or delete the claim.
**How to work a batch:** take your directories off `PENDING` first; the gate's failure output is then the complete list of dead references and banned words in them (the lists in this plan and in `1-context.md` are not complete). It cannot see a sentence that
merely says level 1 is flown by AI, so also read each file through.

### 2.15 Checklists for fighters, small ships and specialists (t14)

Builds the gate of §2.14 with everything else on `PENDING`, then writes eleven files. Starting material is `1-context.md` §3.2–3.3 of this epic (an audit made from docs: confirm each answer in code).

| Directory | Verb | Points to settle |
|---|---|---|
| `swarm_drone` | Can you dodge the lunge twice? | stale lines on `.move()` and an AI-flown level 1; a pointer to a deleted exit test |
| `razor_drone` | Is this dash a bluff or real? | white from the lock of a real dash only, never in a feint; new size, hurtbox r 18, Pulse Round |
| `fighter` | Can you evade its attack run? | stale rows on `shoot_forward()`; yellow → red, no white, and why |
| `gatling_interceptor` | Can you leave its lane before the stream? | barrels do not spin: accepted |
| `sniper` | Can you break the line before it locks? | no reaction to a player closing in before AIM: accepted, that is the counterplay window |
| `bomber` | Will you leave this lane before the drop? | new bay doors and yellow; no rear defence: accepted |
| `ram_corvette` | Can you open the armour, then sidestep? | white from the frozen aim |
| `mine_layer` | Can you remember where it is unsafe? | its mines outlive it; hatch on a route |
| `missile_corvette` | Can you survive the salvo and get behind it? | new size; never white, and why |
| `support_ship` | Can you kill it before the formation becomes overwhelming? | projector and tether are its state cue |
| `hacker_frigate` (+ Disruptor) | Can you stop it from turning your weapons against you? (Disruptor: Can you interrupt it before your abilities lock?) | white for the whole pulse: a recorded exception to "white = frozen aim", say so; the Disruptor is built, tested and placed nowhere (owner's decision) |

In the same files fix every sentence that still describes rails, `EnemyPathMover`, `.move()`, a rail fallback, or level 1 as flown by AI: level 1 ships fly drawn routes with the brain suspended and act on cues. `1-context.md` §7 lists the lines the research found; the gate's own output is the full list of dead references. Dead test names sit in nine of
these files: Fighter, Gatling, Hacker, Mine Layer, Missile Corvette, Ram, Razor, Support Ship, Swarm.

### 2.16 Checklists for structures, drones and targets (t15)

Same format and gate. Ten files; remove each from `PENDING`:

| Directory | Verb | Points to settle |
|---|---|---|
| `defense_turret` | Can you break the structure before it makes this space unsafe? | beam and sweep stay yellow while frozen: the line is the cue |
| `heavy_emplacement` | Can you break two firing angles at once? | hub defence site only |
| `jamming_structure` (+ sector, pulsed) | Fight without abilities, or kill the tower? | always-on fields have no "about to" cue; pulsed has; a pointer to a deleted test |
| `shield_generator` | Do you kill the shield before the guns? | new SHIELDED light |
| `power_source` | Can you find a lane to the reactor? | the glow is its state; it dies before its dark state is seen |
| `laser_emitter` | Do you shoot the post or fly round the beam? | |
| `twin_laser_drone` | Which end of the beam can you reach? | all magenta, no red accent: accepted, it matches its beam |
| `laser_tender` | Can you stop the launch, or slip through the wall? | |
| `bonus_drone` | Can you hit it before it is gone? | new art; stale `.move()` speed text |
| `salvage_drone` | Can you catch it before it warps out? | no off-screen indicator: a HUD idea |

Correct the stale lines of these files (level ships fly drawn routes; no rails): `1-context.md` §7 lists some, the gate's own output is the full list of dead references. Dead test names sit in three of them: Jamming Structure, Laser Tender, Twin-Laser Drone.

### 2.17 Checklists for heavies and bosses (t16)

Same format and gate. Four files; `PENDING` is then empty: delete the constant and its code path.

| Directory | Verb | Points to settle |
|---|---|---|
| `heavy_gunship` | Which side do you strip first? | rear open until its last phase; rockets can hit its own hull (0 / 10 / 3 / 8 of 24 seeds by difficulty): Phase 18 |
| `carrier` | Which part do you take apart first? | hangar yellow means "doors opening / open"; no reaction asked of Phase 17 |
| `space_fortress` | Which sector do you open? | critical core now orange; stale `_build_station_assault()` pointer |
| `dreadnought` | What do you dismantle while it hunts you? | critical core now orange; engine lights white in the ram; placed in the hub, in no level |

Dead test names sit in three of these files (Carrier, Heavy Gunship, Space Fortress); the gate's own output is the full list of stale references.

These four checklists are the baseline Phase 20 compares against after Phases 18–19, so keep numbers in them exact and list each open gap with its owner phase. Also check that at least two of the six phase aspects per boss phase and the module consequences are described as built.

### 2.18 The roster on one page, current docs, closing the phase (t17)

- **`docs/enemy-roster.md`:** near the top, *Roster at a glance*: one row per enemy with verb, size class and drawn size, preferred distance, movement signature, telegraph, visible state change, where it appears (hub, encounter ids, level 1, boss escort). Bosses and structures included; the Hacker Disruptor as "built, placed nowhere". A
  second small table maps the idea's §36 first-pass list to scenes: all 13 present. Extend `test_enemy_docs.gd`: every enemy directory appears in the table and its verb equals the one in its `ENEMY.md`.
- **`docs/game-structure.md`** describes the game before the rework ("3 patrol drones", "8 types", `level_1_waves.gd`, `global/utils/wave_builder.gd`). Rewrite *Open Space Hub* and *Assault Mission*, the global-systems table and the annotated directory tree from the current code; link to `PROJECT.md` and the module docs instead of repeating them; delete the
  "Preferred Structure" advice that has been done or overtaken. Other modes: correct only what is false.
- **Module docs and `CLAUDE.md`:** `updating-project-docs` skill. New facts: the state-language rule, `sprite_edge.gd` / `rim-sprite.sh`, the four new gates (`test_sprite_readability.gd`, `test_state_light_sizes.gd`, `test_mode_compatibility.gd`, `test_enemy_docs.gd`), "a new enemy owes" list, the two event-bus comments that call audio "Phase 17". Keep `CLAUDE.md` additions to one
  short bullet. `docs/enemy-rework/current-enemies.md` and `assault/DEVELOPMENT_PLAN.md` are "before" snapshots: leave them. `tests/README.md`: the new gates and the phase's gate-time figures.
- **Check the phase is closed:** `PENDING` empty in both gates; GUT ≤ 215 s.
- **Dossier** `docs/epics-done/cmug256vl006dm52w4lr1k3yt/` (`PRD.md`, `SOURCES.md`, `REPORT.md`) and `## Phase 17 - as built (<date>)` in `DECISIONS.md`: what changed, deviations, gaps per later phase. `REPORT.md` ends with a **play-check list for the owner** of at most ten items (hub patrols at cruise zoom, level 1 rams / swarms / bombers, a rocket
  salvo over clouds, both boss cores at critical, the Bonus Drone, the Razor's new size, the hub minefield and Mine Layer trail: density, homing, EMP).

## 3. Build sequence

1. t1 deletion, then t2 config fields: later sweeps see a clean tree.
2. t3 light meaning, t4 light size, t5 Bomber warning.
3. t6 library, tool and gate (green from the start through `PENDING`), then t7, t8, t9 edges and rounds, then t10, t11, t12 redraws.
4. t13 both-modes gate (independent; any time).
5. t14, t15, t16 checklists after the changes they describe; t17 closes.

Tasks that touch the same files are ordered by `dependsOn`: boss scripts and their tests (t2 → t3 → t9), Bomber scene and config (t2 → t4 → t5), Razor (t4 → t9 → t11), Corvette (t4 → t12), Shield Generator (t3 → t4), Bonus Drone document (t2 → t10). t7–t12 each
delete their own lines from the readability gate's `PENDING`.

## 4. Test plan

### 4.1 New files

| File | Proves | Can it fail? |
|---|---|---|
| `tests/unit/test_sprite_edge.gd` (t6) | contrast, outline, share, rim rules | synthetic dark, white, ringed, holed and red images |
| `tests/integration/test_sprite_readability.gd` (t6) | every hull and rocket readable on both backgrounds; every ship in its size class | dark synthetic hull; 39 px hull in a 40–56 class; stale or already-passing `PENDING` entry; scene without a size class |
| `tests/integration/test_state_light_sizes.gd` (t4) | light scale matches the hull | 90 px hull at scale 1.0 |
| `tests/integration/test_mode_compatibility.gd` (t13) | every enemy lives, does its job and dies in both worlds under one spec; level families have route actions | missing entry, unreachable phase, self-freeing and twice-dying fixtures |
| `tests/integration/test_enemy_docs.gd` (t14) | every enemy has a verb and 17 answers, no deleted names | short table, empty cell, duplicate verb, dead test path, dead bare test name |

### 4.2 What no test can say

Whether an edge looks good, whether white is noticed in time, whether the bay doors read at speed. Stills are checked by the agent; the owner's play-check list in `REPORT.md` covers the rest.

## 5. Risks

| Risk | Answer |
|---|---|
| Edges look like stickers or fight the red accents | One pixel, only failing pixels, red kept; prototype looked at on eleven hulls and six pieces of ordnance; every sprite reviewed |
| Edges outrank bullets | Rim contrast about 4 against bullets at about 5; bullets are also fully saturated |
| A light change moves an attack | Tests compare positions, drops and traces before and after |
| A redraw moves a launch point | Markers are frozen; art is drawn to them; rows check opacity under each marker |
| Razor easier to hit | Deliberate, small, listed for the owner; body and contact unchanged |
| Rim recolours the pinned dark lens of the Twin-Laser Drone | `--keep` rectangles |
| A name found dead is used as a string | Grep for the bare name, codegraph, full gate |
| Checklists become fiction | Evidence rule, dead-path check; the gate says it cannot judge truth |
| Gate time | 203.65 s now, line 215 s, ceiling 240 s; t13 capped at 4 s, t6 at 2 s |

## 6. Out of scope

- **Audio** (no sound exists in the project), **HUD** (off-screen attacker marker, boss / part / cooldown displays, barks, salvage indicator), per-part score: separate ideas. The missing off-screen marker is the largest readability gap left.
- **Placing the Hacker Disruptor**: new content, needs a play-test (owner choice 3).
- **Phase 18:** Heavy Gunship self-hits, Carrier and Gunship behaviour, "one more gun" for bosses. **Phase 19:** damaged looks for plain hulls, wrecks of capital ships, hull line of sight. **Phase 20:** beam / mine / hazard difficulty, attack tokens, morale, re-audit of Phase 18–19 behaviour.
- **Polish not taken:** muzzle flash, spinning barrels, spin-up particles, muzzle offsets turning with the nose, the drifting mine's nozzle, the `Hazards` query pre-filter, squad reactions for the families that have none.
- **Handed here by Phases 4, 7 and 14, declined:** an idle ring around an actual structure, defense-site encounters, squad beams, re-pairing lone Twin-Laser Drones and player knockback from anything but armour contact are new behaviour or
  new encounters, and this phase changes neither. Phase 14 named Phase 18 as the other candidate for the defense-site, squad-beam and re-pairing items, so Phase 18 decides on those; the ring and the knockback are the owner's call. Play-testing the mine, minefield and EMP starting values needs a person: it goes on the owner's play-check list.
- **Infiltration, racers, menus** and their unused images. A shader outline (kept in mind as a future high-contrast option: no per-sprite material exists for many enemies and it cannot be judged headless). Changing the backgrounds.

## 7. Answers to the plan review (round 1)

All twelve findings were checked against the code and accepted. The design and the owner's eight choices are unchanged.

| # | Change | Where |
|---|---|---|
| 1 | No size tolerance; Twin-Laser Drone 22–36 with its reason; size read from the scene; `PENDING` sizes are Razor, Corvette, Bonus Drone. All 28 hulls re-measured: only these three are out of range | 2.6, 2.10, t6, t10 |
| 2 | "The first root-level sprite in tree order" | 2.4, 2.6 |
| 3 | Salvage Drone light 1.5; three scenes on `NO_LIGHT` | 2.4 |
| 4 | Wreck fuse and Hijack Pulse recorded as white exceptions | For every task, 2.3, 2.15 |
| 5 | Ram kill through its plates; Hacker spawned at 520 px | 2.13 |
| 6 | Razor and Fortress ring in the round-lifetime sweep | 2.9 |
| 7 | Old-bullet row ignores script comments; `docs/BULLET_POOL.md` | 2.9 |
| 8 | Docs gate checks bare test names; its output is the full list | 2.14–2.17 |
| 9 | Remaining hand-overs declined with reasons | 1.2, 6, `DECISIONS.md` |
| 10 | t3 after t2, t9 after t4, t10 after t2 | `tasks.json`, 3 |
| 11 | Razor hit row at 18 px, miss at 22 px | 2.11 |
| 12 | `on_emp_started()` for the Bomber's cue | 2.5 |

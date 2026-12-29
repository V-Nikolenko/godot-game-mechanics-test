# Migration record: the Carrier and the Heavy Gunship (t4)

Source: `CLAUDE.md` at commit `1142efbe`. `CLAUDE.md` itself is not edited by this task.

## Heavy Gunship

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 127 | **The Heavy Gunship (Phase 10 t4) is the gunship rewritten | merged | heavy_gunship/ENEMY.md → Spawn notes; heavy_gunship/ENEMY.md → Files |
| 127 | the old `gunship()` / `GUNSHIP` are gone | history | docs/epics-done/cmug23oo90029m52wae4clve0/REPORT.md (t4) |
| 127 | one 112 × 144 `RectangleShape2D` | already there | heavy_gunship/ENEMY.md → Stats; heavy_gunship/ENEMY.md → The flush-edge rule |
| 127 | APPROACH / BROADSIDE (a live battery | already there | heavy_gunship/ENEMY.md → Behaviour; heavy_gunship/ENEMY.md → Assault life |
| 127 | **Build its exit-probe calls only through | moved | heavy_gunship/ENEMY.md → Tests |
| 127 | The Bonus Drone is now the legacy | moved | heavy_gunship/ENEMY.md → Tests |
| 128 | **Its phases (t5; a `PhaseDriver` ladder | already there | heavy_gunship/ENEMY.md → Hull phases |
| 128 | **The broadside wall (t13):** | merged | heavy_gunship/ENEMY.md → The broadside wall |
| 128 | OVERHEAT: a gun mount entering COOLDOWN | merged | heavy_gunship/ENEMY.md → OVERHEAT and VENT |
| 128 | EMERGENCY: a `mover.boost` away every 5 s | merged | heavy_gunship/ENEMY.md → EMERGENCY |
| 128 | **Its emergency boost goes behind a wreck | merged | heavy_gunship/ENEMY.md → The boost behind a wreck |
| 128 | **On Very Hard a VENT takes the same cover | already there | heavy_gunship/ENEMY.md → The covered vent |
| 128 | **In Assault the pod fires only while | already there | heavy_gunship/ENEMY.md → Assault life |
| 128 | The cannon's local `EnemyShield` | already there | heavy_gunship/ENEMY.md → The cannon shield |
| 128 | Its own rockets pass through it | already there | heavy_gunship/ENEMY.md → Never towed; global_combat.md → Sparing a host; heavy_gunship/ENEMY.md → Difficulty (Phase 16 t7) |
| 128 | The wall's warning is floored at 0.5 s | already there | heavy_gunship/ENEMY.md → The broadside wall |
| 128 | **A hand-ticked row with a boost starts | moved | heavy_gunship/ENEMY.md → Tests |
| 131 | **Level 1's Heavy Gunships (Phase 10 t11):** | already there | heavy_gunship/ENEMY.md → Spawn notes |
| 131 | their pins, density and deadline rows | history | docs/epics-done/cmug256uq0059m52wv34kmb52/REPORT.md (t1, t20b) |
| 131 | **The Heavy Gunship's body `collision_mask` is 0** | already there | heavy_gunship/ENEMY.md → Why the body mask is 0; heavy_gunship/ENEMY.md → Stats |

## Carrier

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 129 | **The Carrier (Phase 10 t6) has an armoured hull** | merged | carrier/ENEMY.md → The armoured hull; carrier/ENEMY.md → Spawn notes; carrier/ENEMY.md → The core |
| 129 | Engine loss cuts turn rate / speed | already there | carrier/ENEMY.md → Behaviour |
| 129 | `accepts_ward()` false | merged | carrier/ENEMY.md → Behaviour; carrier/ENEMY.md → Spawn notes |
| 129 | **Its weapons (t7):** | already there | carrier/ENEMY.md → Weapons |
| 129 | **Its hangars (t8; on the shared launcher | already there | carrier/ENEMY.md → Hangars |
| 129 | a lost gun makes the hangar on its side | already there | carrier/ENEMY.md → A lost gun; carrier/ENEMY.md → Emergency deployment |
| 129 | **The screen (Phase 19 t15):** | already there | carrier/ENEMY.md → The screen; swarm_drone/ENEMY.md → Screening its Carrier |
| 129 | **Its phase ladder (Phase 18 t5):** | merged | carrier/ENEMY.md → Phase ladder |
| 129 | **Its side beam and attack gate | merged | carrier/ENEMY.md → Side beam; carrier/ENEMY.md → The attack gate |
| 129 | **a new Carrier mount must be bound to it** | merged | carrier/ENEMY.md → The attack gate; carrier/ENEMY.md → Death; carrier/ENEMY.md → Side beam |
| 129 | The route cue `side_beam(side)` ignores | already there | carrier/ENEMY.md → On an Assault route |
| 129 | A row at a side angle from `underway` | moved | carrier/ENEMY.md → Tests |
| 129 | **The AI's warning is `CarrierConfig.side_beam_telegraph`** | already there | carrier/ENEMY.md → Side beam; carrier/ENEMY.md → longer warnings and openings |
| 129 | **The answer** (Phase 20 t8 | merged | carrier/ENEMY.md → The answer |
| 129 | **Open-core weapons (Phase 18 t7):** | merged | carrier/ENEMY.md → Weapons |
| 129 | **Its overload and ram (Phase 18 t10):** | already there | carrier/ENEMY.md → Overload and the final ram |
| 129 | (`Phase.RAM_*` appended; ask `_panicking()` | merged | carrier/ENEMY.md → The ram steps are panic too; carrier/ENEMY.md → It stands still |
| 129 | the hull never leaves the leash circle | already there | carrier/ENEMY.md → It never leaves its leash circle; carrier/ENEMY.md → Due means it could happen now |
| 129 | A row that lowers the core to 240 HP | moved | carrier/ENEMY.md → Tests |
| 129 | Gate `test_carrier_ram.gd`. `test_carrier.gd`'s | moved | carrier/ENEMY.md → Tests |
| 129 | **Art of both heavies (t9):** | merged | carrier/ENEMY.md → Art; heavy_gunship/ENEMY.md → Art |

## Level 1

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 132 | **Level 1's Carrier (Phase 10 t12):** | already there | assault_levels.md → How the layout is drawn; carrier/ENEMY.md → Spawn notes |
| 132 | its pin, its column-lane checks | history | docs/epics-done/cmug256uq0059m52wv34kmb52/REPORT.md (t1, t20b) |
| 132 | (level lasers hit only the player | already there | assault.md → Hazards; assault_levels.md → Layout lint |
| 133-134 | **Since Phase 18 t15** | already there | assault_levels.md → Level 1's patterns; carrier/ENEMY.md → Spawn notes |
| 134-135 | Easy drops the port side beam | already there | assault_levels.md → Level 1's variants; carrier/ENEMY.md → Spawn notes |
| 135-136 | **Also Phase 20:** the hull `StateLight` | already there | carrier/ENEMY.md → Lights; carrier/ENEMY.md → Its escorts can be baited |

The four Heavy Gunship lines of level 1 and their cues are also in `assault_levels.md` → *Level 1* (the climax).
`assault.md` already held all of lines 131-136 that belong to it, so it is unchanged.

## Names the `names` command still prints

| Name | Why |
|---|---|
| `Bay/Mouth` | line 129: `carrier/ENEMY.md` → *Hangars* writes `Bay` and its `Mouth` |
| `CarrierConfig.side_beam_telegraph` | line 129: written as `side_beam_telegraph`; the config class is `CarrierConfig` |
| `CarrierHangarDoors.open_texture` | line 129: written as `Doors.open_texture` in *Art*; `Doors` is the `CarrierHangarDoors` node |
| `Doors.scale.x` | line 129: written as `Doors` has `scale.x` −1 |
| `Modules/Gun*/BeamSlot/SideBeam` | line 129: written as `Modules/GunPort` / `GunStarboard` `BeamSlot/SideBeam` |
| `Phase.RAM_*` | line 129: written as `RAM_*` |
| `TurretMount.Variant.BROADSIDE_WALL` | line 128: written as `BROADSIDE_WALL` |
| `WaveBuilder.carrier()`, `WaveBuilder.heavy_gunship()` | lines 127 and 129: written as `b.carrier()` / `b.heavy_gunship()` with `WaveBuilder.CARRIER` / `HEAVY_GUNSHIP` |
| `tests/helpers/level1_carrier_timeline.gd` | line 132: history; the helper is deleted, and an `ENEMY.md` may not name a missing test file |

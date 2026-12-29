# Heavy Gunship — mobile gun platform built from parts

**Role:** A heavy that keeps its distance, turns a battery side-on to the player, strafes wide arcs and boosts away when rushed. It never parks at
the top of the screen and never leaves the fight because it is hurt.
**Fantasy / threat:** A slow, armed hull you take apart. Each gun is a separate part, so killing a battery removes that attack for good and the
ship turns its other side to you. The parts sit on the hull's edges, so you aim at them by looking. Hurt it and it overheats: it has to slow
down and vent through two glowing weak points. Hurt it more and it panics, boosting away and firing rear missiles at whoever chases it.

Plan: `docs/plans/cmug23oo90029m52wae4clve0/3-plan.md` §2.4 (Phase 10 t4) and §2.5 / §2.9 (t5); task plans `docs/plans/cmwafsrb100a7qs2yvre9y1o2/3-plan.md`
(t4) and `docs/plans/cmwafsrb400abqs2yt38khcyu/3-plan.md` (t5); the phase ladder and overlays `docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md` §2.12
(Phase 18) and the broadside wall §2.13; level 1's placement `docs/plans/cmwafsrbi00azqs2yuwzayuk3/3-plan.md` (t11). The multi-part art is in (t9, below).

---

## Stats

| Property | Value |
|---|---|
| Hull HP | 700 (the phase bar; `config.max_health`) |
| Contact | 30 (`ContactProfile` COLLISION) |
| Score | 300 |
| Death wreck | `wreck_chance` 0.5: one piece of hull as cover (`capital_wreck` `heavy_gunship`) |
| Body | one 112 × 144 `RectangleShape2D` shared by the body, the root `HurtBox` and the `ContactHitBox`; the body has `collision_mask` 0 (t11: it meets no body, as the Carrier; layer 1 as shipped) |
| Speed | `max_speed` 140 (84 while venting), `acceleration` 120, `max_turn_rate` 0.9 rad/s; break-away boost 360 px/s for 0.7 s; emergency boost 420 px/s for 0.9 s |
| Hazards | avoidance 1.0, margin 90, resistance 0.6 |
| Mines, blasts, EMP reach | measured from the hull rectangle, not the centre (`HullReach`, Phase 19); a hazard, mine or wreck blast touching it comes off the **hull** bar, never a part |
| Wrecks in its path | `HullCrusher` (Phase 19 t12): the hull breaks any wreck a ship left that touches it; the crushing costs it nothing, but an explosive one detonates and its blast comes off the hull bar; **while boosting** it breaks placed structures too. Not on a route; a ghost piece is left until solid |
| Scene / config | `heavy_gunship.tscn`, `heavy_gunship_config.tres` (`HeavyGunshipConfig`, flat) |

## Parts (`Modules/*`, `EnemyModule`s; `ModularHull` beside them)

Nose-down art: the nose is local +y, so **port (the hull's left) is local +x**.

| Part | id | HP | Rect (centre, size) | Exposed edge | Mount |
|---|---|---|---|---|---|
| `BatteryPort` | `battery_port` | 160 | (40, 10), 32 × 40 | port flank x = 56 | Two: burst cannon (`Slot0`, Pulse rounds) and broadside wall (`Slot1`), rest 0°, traverse 160° |
| `BatteryStarboard` | `battery_starboard` | 160 | (−40, 10), 32 × 40 | starboard flank x = −56 | The same two, rest 180°, traverse 160° |
| `Cannon` | `cannon` | 200 | (0, 60), 32 × 24 | nose y = 72 | Heavy cannon (Heavy Shell, 220 px/s), rest 90°, traverse 70°; frontal shield |
| `Missiles` | `missiles` | 140 | (0, −60), 40 × 24 | aft y = −72 | Rocket battery, rest 270°, 360° (EMERGENCY only) |
| `VentPort` / `VentStarboard` | `vent_port` / `vent_starboard` | indestructible | (±48, −34), 16 × 24 | flanks | — (WEAK_POINT, open only in VENT, `hull_share` 1.0) |

Every part carries a `Light` (`StateLight`, at its centre).

**The flush-edge rule.** Every part's hurtbox has its outer side exactly on the hull rectangle's side, along the part's whole width (its exposed
edge). A shot that enters through that edge overlaps the part and the hull in the same physics step, and both take it, so a part hit is also a
hull hit. A shot that enters anywhere else hits only the hull. Each part's `HomingPoint` is the midpoint of its exposed edge.
`homing_point(from)` returns the nearest live vulnerable part's marker, so a player homing rocket flies into an edge. The beam and the nova reach
parts directly (`enemy_parts` group) and do not wear the hull through them. **Art (t9) may not move or resize a shape.**

**The vents.** Closed, a vent deflects (a white ping): a shot through its edge hurts the hull once. Open (VENT only), it is vulnerable and forwards
every hit to the hull (`hull_share` 1.0), so a shot through its edge hurts the hull **twice**. The beam and the nova never hurt a closed vent.

**The cannon shield.** `Modules/Cannon/Shield` is a Phase 5 `EnemyShield` on the cannon's own hurtbox: a 120° arc along the nose (the brain keeps it
there), 60 points, regeneration after 2 s over 4 s, a 5 s reboot after a break (the config's `Defense` group, `shield_*`); it goes with the cannon.
It protects **only the cannon's HP**: the hull still takes a frontal hit through the nose edge. It decides by the bearing from the cannon's centre to where the shot is reported, one step
past the edge, so a frontal shot near the edge's corners can slip past the arc (accepted). A plain round cannot reach the cannon from the side (it
is spent on the bare flank first); the Sniper Shot can, and the shield does not cover it.

---

## Behaviour (`HeavyGunshipBrain`, `enum Phase`, append-only)

```
APPROACH ──in range──▶ BROADSIDE ⇄ BREAK_AWAY (player inside min_range, once per 3 s)
                          │  ▲
            OVERHEAT: 4 bursts ▼  │ 2.2 s   (Easy: 3 bursts)
                         VENT
hull ≤ 30 % ──▶ EMERGENCY (from any fight phase; never back)
       Assault budget ────▶ DISENGAGE (curved exit, freed outside the projectile rect)
Open Space hub: IDLE ──perceive──▶ NOTICING ──▶ APPROACH …   beyond lose_radius ──▶ RETURNING ──▶ IDLE
```

**Hull phases** are a boss ladder (Phase 18): the `PhaseDriver` (`BossPhaseDriver`) reads the root `Health` and never steps back (a Support Ship's
repair cannot undo a phase). Each starts **at** its ratio (`overheat_ratio` / `emergency_ratio`, written onto the driver's private copies):

| Phase | Hull | What changes (`BossPhase.changes`) | Drawn |
|---|---|---|---|
| `controlled` | above 420 of 700 | — | the plain hull |
| `overheat` | ≤ 420 (60 %) | ATTACKS (the broadside becomes a wall; bursts build heat, the fourth vents, on Easy the third), VISUALS | `HeatOverlay`: orange glow round the vents and flanks |
| `emergency` | ≤ 210 (30 %) | MOVEMENT (boosts every 5 s, holds further out), ATTACKS (two walls a burst, rear missiles, no heat), VISUALS | `CriticalOverlay`: cracks and scorch marks; the heat glow stays |

The overlays are `Sprite2D`s over the hull and under the parts, switched by the root in the damage callback, so they change on the hit itself, in every
context, a route included. An open vent keeps its own bright orange `Light`, so "hot" and "vulnerable now" look different. VENT is a cycle inside
`overheat`, not a phase. The brain mirrors the ladder into `enum HullPhase` (append-only, the ladder's order) on its tick (`evaluate()`, then
`current_index()`; `hull_phase_changed`, once even for a jump across both edges). `phase_snapshot()` is what the rung set (IDEAS §25), gated by
`test_heavy_gunship_phases.gd` and `test_boss_phase_rules.gd`.

- **APPROACH:** arrives at `held_range()` (Open Space 560, Assault 420) on the line to the player, with the nose (the cannon) on the player.
- **BROADSIDE:** orbits the player at the held range ± 90 px (a 7–10 s drift), at 0.16 rad/s (Assault 0.26), and reverses every 5–8 s. In Assault
  the arc stays within ±70° of straight above the player and reverses at its ends. The hull turns its chosen battery side to the player. That
  side is the one the player was on when first needed, and it is kept while its battery lives. **When the battery dies the hull swings its other
  side round.** With no battery left the nose faces the player; with only the missiles left it faces away.
- **BREAK_AWAY:** the player inside `min_range` 260 triggers one committed `mover.boost` along `Steering.break_contact` (the arc's own sense),
  then BROADSIDE; rearm 3 s.
- **OVERHEAT and VENT:** in OVERHEAT every battery or cannon burst adds 1 heat when it ends. The 4th (`heat_limit`; on Easy the 3rd) vents on that tick: for 2.2 s the vents are
  open (`set_vulnerable(true)`) and glow orange (`StateLight.State.VENTING`), the hull slows to 84 px/s (`vent_speed_factor` 0.6) and keeps its arc
  and broadside, a burst already firing finishes and no new one starts (a charge in progress is cancelled: a gun's `can_fire` is then the usual test
  and the mount's `phase() == FIRE`, not `is_committed()`). Then BROADSIDE again, heat 0. Leaving VENT for any phase closes the vents.
- **The covered vent** (Phase 20 t10; Very Hard only, `vent_takes_cover`). On the first tick of a VENT it searches for cover exactly as the
  emergency boost does (below; in Assault only with a whole boost, 0.9 s, left in the budget), claims the wreck, boosts behind it and holds the
  cover point at 84 px/s, still side-on, so the open vents are on the far side: fly round to use them. A vent that found cover lasts
  `vent_cover_extra` 1.0 s longer (1.76 + 1.0 s), decided once on that tick. The vents open at once and stay open, the boost included. The claim
  is given up when the wreck goes, the player comes inside `min_range` 260, DISENGAGE is pending, or VENT is left; the first two do not end or
  shorten the vent, so a player who closes in gets the ship in the open with its vents glowing. A player who stands still sees it for 0.3–0.6 s
  of the vent, one circling at 360 px/s for more than 2 s. With nothing usable it is the ordinary vent.
- **EMERGENCY:** a committed boost away from the player (420 px/s for 0.9 s along `break_contact`) on entry and every 5 s after; between boosts the
  arc at 800 px (Assault 540) with the broadside facing, so the batteries keep firing. At a player in a lit jammer field the pod's Pursuit draws are Dumb
  rockets (`RocketBatteryMount.pick_kind()`, Phase 19; a route cue's `kind` stays as ordered), and otherwise a Dumb draw down a line blocked by a wreck
  or asteroid is Pursuit, which goes round it (`CoverDetour`; on Easy it stays Dumb and no rocket goes round cover). From each boost's end the **rear Missiles** pod may fire for
  2 s at a player behind the hull (inside the rear 200°: a pursuer), and only a salvo that fits in the window starts (the pod's own
  `telegraph_gate` is `missile_gate_open()`). At Normal the pod's own 5.5 s
  cooldown means it fires after every other boost (with Very Hard's shorter cooldown the next window can just fit one too). No break-away, no venting. **It never despawns because it is hurt**: in Open Space it fights until killed.
- **The boost behind a wreck** (Phase 19 §2.14; not on Easy, `boost_takes_cover` false, where it always boosts straight away). Before an emergency boost it looks for cover within `cover_search_range` 650: a sight-blocking
  hazard of radius `cover_min_radius` 36 or more (a smaller one hides nothing of this hull) that no other ship has claimed. The **cover point**
  is behind it as the player sees it, `cover_standoff` 160 px beyond its radius (half the hull's diagonal is 91 px, and a guided rocket needs
  the room to come round). It is usable within `cover_reach` 450 px, within 75° of the normal break-away direction, on a straight path that stays
  100 px off that wreck's edge and, in Assault, inside the corridor. The smallest turn wins. The hull **claims** the wreck (`cover_claim`, so its
  own avoidance drops it) and boosts with room to brake: speed `min(420, sqrt(2 × braking × distance))`, only as long as needed (at most 0.9 s). Then, until the
  missile window closes (2.9 s after the boost started), it `arrive`s at the cover point, side-on, instead of flying its arc; the point follows
  the player and a drifting wreck. Its guns fall silent behind the wreck (their own sight rule) and the guided rockets come round it. The claim is
  given up when the window closes, the wreck goes, the player comes inside `min_range` 260, DISENGAGE is pending, or the hull dies or is
  suspended; then the arc resumes. It does not look with the player already inside 260 px. With nothing usable the boost is exactly the old one.
  Gate: the cover rows of `test_heavy_gunship_phases.gd`.
- **Weapons:** the mounts are built by `ModularHull.build_mounts()`. Every gun mount is ticked with `can_fire` from its own
  `TurretMount.line_clear()` (a ray from that gun's muzzle: a wreck in one gun's way does not silence the others, and the missile pod fires past
  cover); in Assault nothing fires while the hull is outside the view. A destroyed part's mounts are unpowered for good and its light
  goes dark: **a destroyed battery, cannon or missile pod never fires again.**
- **Reach in EMERGENCY:** the Open Space hold (800 ± 90 px) is beyond the batteries' ≈ 770 px broadside reach and a boost carries the hull past the
  pod's 900 px, so the guns and the pod reach a player who chases it. In Assault a boost usually carries the hull out of the fixed view, where no
  mount fires, so the pod rarely completes a salvo there (accepted by the owner).
- **Assault life:** `EngagementBudget` 9.0 s. The attack gate refuses a telegraph that would not finish inside the budget, and no break-away or
  emergency boost starts with less than its length left. **The rear pod is open only while the budget runs** (its gate and `can_fire` both ask, and
  DISENGAGE `scan(0.0)`s it), so every rocket leaves inside the budget and lives at most its scene's `max_time` (PURSUIT 6.0 s) after it: the
  bounded exception to "persistent ordnance stays out of `ENEMIES_CLEARED` sections". DISENGAGE releases the corridor and writes `exit_speed`
  300 / `exit_acceleration` 240 onto the mover. The hull then curves toward the nearest projectile-rect edge and is freed. The worst exit is
  measured once per GUT run through `tests/helpers/ph10_exit_keys.gd`.
- **EMP:** every mount `scan(0.0)`s (a charge never lands), the hull and weapon-part lights go OFF and the brain is frozen for the window, so a VENT
  in progress stays open (and orange) through it and resumes its clock after. **A route** suspends the brain (see *On an Assault route*): the
  mounts fire only on cues, and a VENT that is open closes at once. The phase ladder still hears damage there.
- **Never towed** (`accepts_tow()` false). It answers EMP (AI-driven). **Its own rockets pass through it** (Phase 18,
  `HeavyGunship.rockets_pass_through()` → `HitBox.exempt_host`): the hull still flies into a rocket that has stopped steering, and
  neither the hull nor a part takes damage, the cannon's shield loses nothing and the rocket does not detonate. It still hurts every
  other enemy, and its blast still hurts the player (`test_enemy_rockets.gd`, and the 60 s chases of `test_heavy_gunship.gd`).

**Difficulty (Phase 16 t7).** All six mounts and the rear pod's rockets follow the difficulty
([defense turret](../defense_turret/ENEMY.md) → *Difficulty: the gun mounts*; [missile corvette](../missile_corvette/ENEMY.md) →
*The rockets*). The brain reads the tuned mounts' timings for its gates. **The pod's rockets** (Phase 20) are tuned like any other:
1.2 / 1.6 / 1.76 / 1.76 rad/s of turn and 0.48 / 0.8 / 0.96 / 0.96 s of lead. Phase 16 had held them at Normal's because the hull flew
into them; since Phase 18 they pass through it. `test_heavy_gunship.gd::test_at_very_hard_its_own_rockets_still_never_hit_it` checks
it on one seed (a one-off Phase 20 run of 24 seeds each at Normal, Hard and Very Hard: 212 crossings, no detonation, no HP lost).

**Difficulty (Phase 16 t8)**, the hull's own timings (Easy / Normal / Hard / Very Hard): `emergency_period` 6.5 / 5 / 4 / 3.75 s,
`break_rearm` 3.9 / 3 / 2.4 / 2.25 s, `vent_seconds` 2.86 / 2.2 / 1.87 / 1.76 s (a longer vent on Easy is a longer opening; a Very Hard vent
behind a wreck lasts 2.76 s).
`emergency_boost_seconds` and `break_seconds` never move and stay inside their bounds (registry rules). **Phase 20:** `heat_limit`
3 / 4 / 4 / 4 (Easy vents after three bursts) and `boost_takes_cover` off / on / on / on (on Easy an emergency boost never goes behind
a wreck), `vent_takes_cover` off / off / off / on (*The covered vent*; `vent_cover_extra` 1.0 s is not tuned). The broadside wall's warning is under *The broadside wall*. Gate `test_difficulty_heavies.gd`.

## The broadside wall (Phase 18 t13)

From `overheat` a battery stops firing its aimed four-round burst and fires **a wall**: five Pulse rounds leaving at once, 28 px apart on the
line across the aim, all flying the same way at 300 px/s. Side-on the wall lies along the 144 px flank; at a steep angle it faces the player.
You go round it, not through it.

| | Aimed burst (`Slot0`, `controlled`) | Wall (`Slot1`, `overheat` / `emergency`) |
|---|---|---|
| Mount | `BURST_CANNON` | `BROADSIDE_WALL` (`BroadsideWallMount`, `broadside_wall_mount.tscn`) |
| Charge | 0.4 s | 0.6 s |
| Shot | 4 rounds 0.12 s apart | 1 wall in `overheat`, 2 walls 0.35 s apart in `emergency` |
| Cooldown / range / turn | 2.2 s / 700 / 2.0 rad/s | 2.6 s / 700 / 2.0 rad/s |
| Arc | 160° | 160° |

- **Which fires** is the root's `armed_mount(part)`, set in the damage callback. **Every walk over a battery's mounts must ask
  `HeavyGunship.armed_mount(part)`**, as the brain and the route cue do. The other mount gets
  `can_fire` only while it is already in FIRE, so **a burst already firing when `overheat` starts finishes its four rounds**, a charge still
  warning is cancelled, and none starts. Both mounts count heat. Both belong to the battery part, so a dead battery fires neither.
- The root writes `burst_count` 1 after the mounts are built and 2 in `emergency`; the scene authors 2 so the pool is sized for it.
- **Fair:** leaving the wall takes about 0.25 s of reaction plus (56 + the round + 20.1) / 360 ≈ 0.48 s; it warns for 0.6 s (gate
  `test_turret_mount_variants.gd`, read off the scenes). By difficulty it warns for 0.78 / 0.6 / 0.51 / 0.5 s: the 0.5 s floor
  (`BroadsideWallMount.DIFFICULTY_FLOORS_BROADSIDE_WALL`; unfloored Very Hard was 0.48) keeps it above the time to leave at every level
  (registry rule `broadside_wall_leave`).
- **Why 160°, not a narrow arc:** a route does not turn the hull side-on, and level 1's Gunships hang nose down with the player below.
- Each wall mount draws from its own generator (`brain.rng_seed` ^ a salt per side, `TurretMountSlot.rng`), so adding them moved no other draw.

## Art (t9, §2.10)

All sprites are drawn top-down (nose down, no side faces) in the faction palette: dark navy hull, maroon / red trim, a cool blue edge light. Source:
`assault/assets/sprites/enemies/heavy_gunship/`, authored at natural size (every `Sprite` has scale 1; nothing is multiplied). The hull has **empty sockets**
where the parts sit, so a wreck reads as damage to a part, never a hole in the art.

| Texture | Size | Used by |
|---|---|---|
| `hull.png` | 112 × 144 | root `Sprite2D` (rotation 0: the art is drawn nose-down), chamfered nose and aft corners, flank notches |
| `battery.png` / `battery_wreck.png` | 32 × 40 | `BatteryPort` (outer side = right edge); `BatteryStarboard` uses the same pair with `Sprite.flip_h` |
| `cannon.png` / `cannon_wreck.png` | 32 × 24 | `Cannon` (muzzle on the bottom = nose edge) |
| `missiles.png` / `missiles_wreck.png` | 40 × 24 | `Missiles` (four tube mouths on the top = aft edge) |
| `vent.png` | 16 × 24 | `VentPort` / `VentStarboard` (flip_h); a grille, the orange glow is the code-drawn `Light`; never destroyed, so no wreck |
| `heat_overlay.png` / `critical_overlay.png` | 112 × 144 | `HeatOverlay` / `CriticalOverlay`, between the hull and the parts (Phase 18) |

Every part texture is exactly its hurtbox's size and its outer side is the exposed edge (flush-edge rule); the art never changed a shape, a part position or a
`HomingPoint`. The mount head, the cannon shield and every glow stay code-drawn. Each texture is ≤ 90 % fully opaque (a silhouette, not a card):
`tests/integration/test_ph10_sprites.gd` and `test_entity_sprite_transparency.gd`. The pre-Phase-10 `heave_gunship.png` / `heavy_gunship_non_shielded.png` / `.pdn` are deleted.

## Lights

| Light | Shows |
|---|---|
| Hull `StateLight` | yellow while a gun (in EMERGENCY also the pod) charges, red while one fires, or tracks or cools with a shot it may take (not blocked by a wreck, held or unarmed), else off |
| A weapon part's `Light` | yellow while its mount charges |
| A vent's `Light` | orange while it is open (VENT) |
| `HeatOverlay` / `CriticalOverlay` | the hull at or below 60 % / 30 % (`heat_overlay.png`, `critical_overlay.png`, 112 × 144) |
| A wreck's `Light` | off for good |
| A wrecked gun part (batteries, cannon, pod) | `WreckSparks`: short orange-white bursts every 0.6–1.4 s; vents never spark |
| Cannon shield | cyan arc (the shield's own drawing) |

## On an Assault route (Phase 15 t15)

A route suspends the brain for the ship's life, and the brain is what ticks the mounts, so `heavy_gunship_route_actions.gd` **ticks every
mount itself** on the follower's tick: every mount, every tick, with the player as target (every live mount tracks), `can_fire` only for a
part with a running cue and only while the hull is inside the shake-free view. The mounts' `telegraph_gate`s are cleared on a route (the cue
is the gate). Actions, one cue per part at a time (a part already running one, or a wreck, refuses):

| Action | Part | Default | Described duration |
|---|---|---|---|
| `battery(side, bursts)` | `battery_port` / `battery_starboard` (`side` `port` or `starboard`) | `port`, 2 bursts | 2 × (0.95 + 0.1) + 2.6 = 4.70 s (the wall's, the longer) |
| `cannon(bursts)` | `cannon` (Heavy Shell) | 1 burst | 1.05 + 0.1 = 1.15 s |
| `rear_missiles(kind)` | `missiles` (one salvo of 2) | `DUMB` (or `PURSUIT`) | 0.85 + 0.1 = 0.95 s, tail = the longer rocket `max_time` |

- **A `battery` cue fires the weapon armed when it starts** (the aimed burst, from `overheat` the wall) and keeps that mount to its end, whatever
  the band does under it; the next cue takes the new one. The other mount of the part tracks and stays silent.
- A cue ends after its bursts (counted on the mount entering COOLDOWN) or its window `bursts × (burst + 0.1) + (bursts − 1) × cooldown`,
  whichever first; the 0.1 s per burst is tick tolerance. The mount's own `fire_range`, traverse and cone still apply. **The described
  duration excludes the trailing cooldown** (2.2 s, the wall's 2.6 s / 3.2 s / 5.5 s): a second cue on the same part right after the first's end starts in
  COOLDOWN and loses a burst; space them by hand.
- The pod keeps the brain's **rear-arc rule** (only with the player inside the rear `missile_rear_arc_deg`) and draws **no rng**: the
  action sets `RocketBatteryMount.kind_override` for its cue (-1 after, the mount's own draw).
- **No heat, no VENT, no EMERGENCY boost on a route** (the brain's defensive fight); the brain's `HullPhase` is not advanced there. The
  phase ladder is: the hit that enters `overheat` / `emergency` switches the hull overlay on and arms the wall (one, then two a burst), so each
  route phase changes the attacks and the look, and never where the ship flies. Lights:
  the hull `StateLight` CHARGING while a mount telegraphs, ARMED while a cued mount tracks / fires / cools (unlike the brain's light, it does not ask
  `can_fire`); a weapon part's `Light` CHARGING while its mount telegraphs. The cannon shield is faced along the nose each tick.
- A destroyed part's mount is UNPOWERED and stays silent; `cancel()` (route end, EMP) `scan(0.0)`s every mount.
- Gate `tests/integration/test_route_actions_heavy.gd`.

## Spawn notes

- `b.heavy_gunship().at(x, y)` (`WaveBuilder.HEAVY_GUNSHIP`) in code; in a level it is a route spawn of an `AssaultLayout`, where it fires only on cues (above).
- **Level 1** (`assault/scenes/levels/edelia/1/level_1_layout.tscn`): Deep Space 3.5 s, Cloud Descent 50.0 s and a pair at 62.0 s (the second
  0.8 s later). Each flies a drawn route at 140 px/s, holds 8.6 s with a `battery` cue for the port side and then the starboard side, and leaves at
  200 px/s. No level 1 cue uses the rear missiles, and only Very Hard uses the cannon: the first ship of the pair fires it at 2.6 s into its
  hold (Phase 20 t13). Below Normal the second ship of the pair has no port cue (`difficulty_mask` 14). The `battery` cues follow the hull's phase, so a damaged ship fires walls with no layout change: at 60 % hull each of
  the four fires a wall from every player spot (view y 600) where the healthy ship fires (`test_level1_patterns.gd`). In `emergency` the
  starboard cue loses its last wall, because the ship is already leaving. Gates `tests/integration/test_layout_lint.gd`,
  `tests/integration/test_level1_patterns.gd`.
- **Why the body mask is 0:** a `CharacterBody2D` in GROUNDED mode takes a ship it lands on as a platform and, sliding off, adds that ship's
  velocity, which threw the heavy sideways. It still steers round hazards (`EnemyMover`), and its hurtbox and contact box are areas, unchanged.

## Design checklist (IDEAS §43)

**Combat verb:** Which side do you strip first?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A chamfered 112 × 144 slab with a battery block on each flank, a nose cannon and an aft pod; drawn 112 × 144 (class 112–160, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | Mid to long: `preferred_range` 560 (`assault_preferred_range` 420), drifting ± `range_drift` 90; `min_range` 260 triggers a break-away. |
| 3 | Movement signature? | Slow side-on arcs (`orbit_angular_speed` 0.16, Assault 0.26) with a reversal every 5–8 s (`reversal_min` / `reversal_max`); `max_speed` 140. |
| 4 | How does it attack? | Pulse bursts from the battery it shows (five-round walls from `overheat_ratio` 0.6, `test_heavy_gunship_phases.gd`), Heavy Shells from the nose cannon, and rockets from the aft pod in EMERGENCY only (`Modules/*/MountSlots`). |
| 5 | Player approaches from behind? | Below `emergency_ratio` 0.3 the rear pod fires at a player inside `missile_rear_arc_deg` 200 for `missile_window` 2.0 s after a boost. Before that the rear is open, unless a battery is turned that way. |
| 6 | Player boosts away? | In EMERGENCY it boosts and the pod reaches a chaser; otherwise it cannot catch a boost and goes home beyond `lose_radius` 1500 (`test_heavy_gunship.gd`). |
| 7 | Fights off-screen? | Open Space: yes, by distance and sight, no camera. Assault: no mount fires while the hull is outside the view. |
| 8 | Retreat or reposition? | BREAK_AWAY (`break_speed` 360 for 0.7 s, once per `break_rearm` 3 s); EMERGENCY boosts every `emergency_period` 5 s, behind a wreck when one is usable, except on Easy; on Very Hard an overheated vent hides behind one too (`test_heavy_gunship_phases.gd`); DISENGAGE after `engage_seconds` 9 in Assault. It never leaves because it is hurt. |
| 9 | Distinct telegraph? | The hull `StateLight` and the firing part's `Light` turn yellow for the mount's charge (0.6 s for a wall); orange vents mean it is venting. It never shows white. |
| 10 | Does killing it change the encounter? | Per part: a destroyed battery, cannon or pod is silent for good and the ship turns its other side round (`test_heavy_gunship.gd`). Its death leaves a piece of hull as cover half the time (`test_wreck_spawning.gd`). |
| 11 | Works in Open Space without camera coordinates? | Yes: world space and the player's position only; the hub patrol idles on `AnchorIdle` (`test_heavy_gunship.gd`, `test_mode_compatibility.gd`). |
| 12 | Same behaviour in Assault, constrained and on a route? | The brain keeps its arc above the player inside the corridor (`assault_arc_half_deg` 70); on a route the `battery`, `cannon` and `rear_missiles` cues fire the same mounts (`test_route_actions_heavy.gd`). Every ladder step reached by damage changes at least two things the same way in both worlds (the `phases` spec of `test_mode_compatibility.gd`). |
| 13 | Does its sprite communicate its state? | Yes: wreck textures, sparking gun wrecks (`test_wreck_sparks.gd`), dark part lights, orange open vents (`test_ph10_sprites.gd`), and a heat glow then cracks on the hull at 60 % and 30 % (`test_heavy_gunship_phases.gd`). |
| 14 | Armour, shields, weak points? | No armour; a 700 HP hull, six parts on its edges, two vents that double a hit while open, and a 60-point frontal shield on the cannon (`shield_capacity`, `shield_arc_deg` 120). |
| 15 | Works alone? | Yes: hull phases, vents and parts need no ally. |
| 16 | Better combined with? | The Missile Corvette and Fighters (`heavy_patrol`) or a swarm (`gunship_swarm`) in `open_space/systems/encounters/encounter_catalog.gd`. |
| 17 | Deterministic tests? | Yes: `test_heavy_gunship.gd`, `test_heavy_gunship_phases.gd`, `test_route_actions_heavy.gd`, `test_difficulty_heavies.gd`, `test_mode_compatibility.gd`; on the battlefield `test_gun_line_of_sight.gd`, `test_heavy_hazards.gd`. Nothing was play-tested. |

**Known gaps:** the rear is open until the last phase (accepted: it is the way in); the hull shows nothing above 60 %; no heat, VENT or boost on a route, so a route phase changes the broadside weapon and the overlays only, and a level never shows the boost or the vent behind a wreck; that boost checks only its chosen wreck (not another hazard on the way or at the cover point), it is not tried with the player inside 260 px, and the hold wobbles by up to 10 px; on a route it feels no well, avoids nothing, fires its cues whether or not the line is clear, and crushes no wreck, so a level shows only the blast, EMP, wreck and rocket changes; an Open Space attack can start outside the view with no warning (accepted: no off-screen marker is in Phase 17's scope).

## Tests

The gate files are listed under [Files](#files). Rules for a new test:

- **Build an exit-probe call only through `tests/helpers/ph10_exit_keys.gd`** (`heavy_gunship_exit()`, with the static `prepare_probe`): the probe
  is memoised on its arguments, so a hand-built call can measure a second time. `test_heavy_gunship.gd` sweeps the tests for one and fails.
- **A hand-ticked row with a boost starts with `await _fresh_idle_delta()`** (a helper in `test_heavy_gunship.gd`). A hand-ticked
  `move_and_slide()` moves by the last idle frame's delta, so the mover turns the hull from a moved position and a boost swings it off its facing.
  The helper scales `Engine.time_scale` by 1e-6 until `after_each`, so the delta is about 0 on any machine; waiting for a short frame instead failed
  on a slow one. The row awaits no physics frame afterwards, because none would come.
- A row that keeps a wreck inside the hull across physics frames frees or disables its `HullCrusher`, or the wreck is crushed
  ([global_hazards.md](../../../../docs/architecture/modules/global_hazards.md) → *Hull crushing*).
- A test that needs a ship with no brain uses the [Bonus Drone](../bonus_drone/ENEMY.md), not this one.

## Files

```
heavy_gunship/
├── ENEMY.md                    ← this file
├── heavy_gunship.tscn / .gd    (HeavyGunship extends BaseEnemy)
├── heavy_gunship_brain.gd      (HeavyGunshipBrain)
├── heavy_gunship_route_actions.gd  (its route actions: battery, cannon, rear_missiles)
└── heavy_gunship_config.gd / .tres (HeavyGunshipConfig)
```

Hub (t10): the sector hub places one on draw 19, the 2600 ring at 157.5 degrees (anchor about (-2402, 995); -67.5 is the pre-approved fallback, 22.5 is about 120 px from the site and the sector jammer), idling on `AnchorIdle`. `HeavyGround` in `sector_hub.tscn` (Phase 19 t16) puts a Gravity
Well and a permanent derelict near that anchor, so the hub fight has a well and cover.

Gates: `tests/integration/test_heavy_gunship.gd`, `tests/integration/test_heavy_gunship_phases.gd`, `tests/integration/test_route_actions_heavy.gd`, `tests/integration/test_mode_compatibility.gd` (both modes, the ladder included), `tests/integration/test_gun_line_of_sight.gd` and `tests/integration/test_heavy_hazards.gd` (Phase 19).

## Encounter lifecycle (Phase 13)

In the Open Space hub this ship is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. When the director gives the brain an `EncounterTether` it gains, on top of the hub idle above: a 2.0 s **track grace** after losing the player (it keeps chasing), a 5.0 s **search** at the last-seen point (cut short by the player re-entering `perceive_radius`: REENGAGE, a notice of `notice_time` x 0.5), a **leash** round the encounter anchor (past it the ship is LEASHED, goes home and ignores re-notice until it arrives; the group is ordered home on the tick a member enters LEASHED, and a hit re-engages members inside 0.75 x leash) and a **regroup slot**: RETURNING goes through `EnemyBrain.return_home()` -> `mover.regroup()`, so a squad spreads on a ring round its post instead of stacking. It is never despawned by the camera; only a dynamic encounter's cleanup frees it. With `tether == null` (Assault, any test that builds the brain alone) it behaves exactly as before. Gates: `tests/integration/test_encounter_lifecycle_brains.gd`, `test_encounter.gd`. Nothing here was play-tested.

## Idle profile (Phase 14 t12, plan `docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md` §2.12)

The shipped `heavy_gunship_config.tres` sets **LOOP** at the config's slow `idle_speed` (0.4 rad/s); the mounts keep `_scan_mounts()` every IDLE tick. `test_heavy_gunship.gd`'s hub-idle row, which pins the exact 180 px ring, sets `idle_profile` to RING on its private config copy. `config.idle_profile` (an `IdleProfile.Kind`, default `RING` = the brain's own `mover.orbit(...)` line) is built lazily by `EnemyBrain.tick_idle_profile()` on the first IDLE tick (after every draw the brain makes at start, from its own `IdleProfile` rng, so the brain `rng` never moves), reset on IDLE entry and ticked only from `_tick_idle()`: NOTICING, combat and RETURNING never touch it. Open Space only (Assault has no IDLE). Reach is the ring's: within `idle_radius` + 30 px. Gate `tests/integration/test_idle_profile_families.gd` (kind from the shipped config, 60 s reach, the handover rows from two profile moments, the snapping negative control). Nothing in it was play-tested.

## Assault: route actions (Phase 15)

In an Assault level this ship flies an authored route with its brain suspended (`RouteFollower`); it acts only through cues. Actions: **battery, cannon, rear_missiles**. `HeavyGunshipRouteActions`; every mount is ticked each tick and only the cued one may fire; no heat or VENT on a route.
Actions draw no RNG, aim when they fire and release rounds only with the hull inside the shake-free `EnemyWorld.view_rect()`. Parameters and durations come from `describe()`; see [assault_routes.md](../../../../docs/architecture/modules/assault_routes.md) -> *Cues and route actions*. Open Space is unchanged (the brain).

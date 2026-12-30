# Heavy Gunship — mobile gun platform built from parts

**Status:** Implemented

The Heavy Gunship is a slow, armed hull that keeps its distance and turns one battery side-on to you, with every gun a separate part you can shoot off. Strip the battery it shows first, then the nose cannon, and burn the hull while its vents are open; hurt it enough and it panics, boosting away and firing rear missiles at whoever chases it.

**Concepts:** [destructible parts](../../../../docs/game/systems/destructible_parts.md) · [boss phases](../../../../docs/game/systems/boss_phases.md) · [health and armour](../../../../docs/game/systems/health_and_armour.md) · [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md) · [hazards](../../../../docs/game/systems/hazards.md) · [enemy routes](../../../../docs/game/systems/enemy_routes.md) · [encounters](../../../../docs/game/systems/encounters.md) · [squads](../../../../docs/game/systems/squads.md) · [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) · [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md) · [attack warnings](../../../../docs/game/systems/attack_warnings.md) · [projectiles](../../../../docs/game/systems/projectiles.md) · [difficulty](../../../../docs/game/systems/difficulty.md) · [scoring](../../../../docs/game/systems/scoring.md#base-points)

**On this page:** [Design](#design) · [Design checklist](#design-checklist) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Behaviour

**Role.** A heavy that keeps its distance, turns a battery side-on to the player, strafes wide arcs and boosts away when rushed. It never parks at the top of the screen and never leaves the fight because it is hurt.

**Fantasy and threat.** A slow, armed hull you take apart. Each gun is a separate part, so killing a battery removes that attack for good and the ship turns its other side to you. The parts sit on the hull's edges, so you aim at them by looking. Hurt it and it overheats: it has to slow down and vent through two glowing weak points. Hurt it more and it panics, boosting away and firing rear missiles at whoever chases it.

- **Approach.** It arrives at its held range on the line to you, with the nose (the cannon) toward you.
- **Broadside.** It orbits you at the held range, drifting a little nearer and farther, and reverses the arc now and then. In Assault the arc stays above you inside a limited angle and reverses at its ends. The hull turns its chosen battery side to you. That side is the one you were on when it first needed one, and it is kept while its battery lives. **When the battery dies the hull swings its other side round.** With no battery left the nose faces you; with only the missiles left it faces away.
- **Break away.** If you come inside its minimum range it makes one committed boost along the arc, then returns to the broadside; it cannot do this again at once.
- **Overheat and vent.** In the overheat phase every battery or cannon burst adds one heat when it ends. At the limit it vents: for a short time both vents are open and glow orange, the hull slows and keeps its arc and broadside, a burst already firing finishes and no new one starts (a charge in progress is cancelled). Then it is back to the broadside with no heat. Leaving the vent for any phase closes the vents.
- **Emergency.** It boosts away from you on entry and then at regular intervals, and between boosts holds a longer arc with the broadside facing, so the batteries keep firing. From each boost's end the rear missile pod may fire for a short window at a player behind the hull, and only a salvo that fits in the window starts. It fires no break-away and vents no more. **It never despawns because it is hurt**: in Open Space it fights until killed.
- **A squad post.** On entering emergency it posts a retreat to its squad; the [Support Ship](../support_ship/ENEMY.md) answers it ([squads](../../../../docs/game/systems/squads.md)).
- **Never towed.** It answers EMP. Its own rockets pass through it: the hull still flies into a rocket that has stopped steering, and neither the hull nor a part takes damage, the cannon's shield loses nothing and the rocket does not detonate. It still hurts every other enemy, and its blast still hurts the player.

**The boost behind a wreck.** Before an emergency boost it looks for cover: a sight-blocking hazard big enough to hide the hull that no other ship has claimed. The cover point is behind it as you see it, far enough out that a guided rocket can come round. If one is within reach and roughly in the direction it would boost anyway, the hull claims the wreck, boosts with room to brake and then holds the cover point, side-on, instead of flying its arc. The point follows you and a drifting wreck. Its guns fall silent behind the wreck (their own sight rule) and the guided rockets come round it. The claim is given up when the window closes, the wreck goes, you come inside the minimum range, the disengage is pending, or the hull dies or is suspended; then the arc resumes. It does not look with you already inside the minimum range. With nothing usable it boosts straight away, as it does on Easy.

**The covered vent.** On Very Hard only, a vent looks for the same cover on its first tick (in Assault only with a whole boost left in the budget), claims the wreck, boosts behind it and holds the cover point, still side-on, so the open vents are on the far side: fly round to use them. A vent that found cover lasts a little longer. The vents open at once and stay open, the boost included. The claim is given up when the wreck goes, you come inside the minimum range, the disengage is pending, or the vent ends; the first two do not end or shorten the vent, so a player who closes in gets the ship in the open with its vents glowing. A player who stands still sees it for a fraction of the vent, one who circles fast for more than two seconds. With nothing usable it is the ordinary vent.

### Parts

It has six parts on the hull's edges; the rule of how parts take damage is on [destructible parts](../../../../docs/game/systems/destructible_parts.md).

| Target | What you gain | What it costs |
|---|---|---|
| **Port battery** and **starboard battery** | each ends its side's aimed bursts and its broadside wall for good | each is a flank; the ship turns the other side to you |
| **Cannon** (nose) | the heavy shell stops | a shield covers its front |
| **Missile pod** (aft) | the rear missiles stop | it fires only in emergency, at a player behind the hull |
| **Two vents** (flanks) | none to destroy: a shot through an open vent hurts the hull twice | indestructible, closed except while the ship vents |

- **A hit on a part is also a hit on the hull.** Every part's hurtbox has its outer side exactly on the hull's side, so a shot that enters through that edge hurts the part and the hull in the same step; a shot that enters anywhere else hurts only the hull. A homing player rocket flies into the nearest live part's edge. The beam and the nova reach parts directly and do not wear the hull through them.
- **The vents.** Closed, a vent deflects (a white ping): a shot through its edge hurts the hull once. Open, it is vulnerable and passes every hit to the hull, so a shot through its edge hurts the hull **twice**. The beam and the nova never hurt a closed vent.
- **The cannon's shield.** A frontal arc of shield on the cannon's own hurtbox, kept along the nose, protects **only the cannon's health**: the hull still takes a frontal hit through the nose edge. A frontal shot near the edge's corners can slip past the arc (accepted). A plain round cannot reach the cannon from the side, because it is spent on the bare flank first; the Sniper Shot can, and the shield does not cover it. The shield goes with the cannon.
- **A destroyed part is dead for good.** A destroyed battery, cannon or missile pod never fires again, and its light goes dark; a wrecked gun part sparks.

The hull's own health bar is the phase bar. A blast, hazard or mine that touches the hull is paid by the **hull** bar, never by a part, and it is measured from the hull rectangle's edge, not its centre ([hazards](../../../../docs/game/systems/hazards.md#big-ships)). A repair never undoes a phase.

### Phase ladder

The hull's ladder goes one way ([boss phases](../../../../docs/game/systems/boss_phases.md)). Each rung starts at its threshold.

1. **Controlled.** The plain hull. Each battery fires an aimed four-round burst.
2. **Overheat.** Hull at or below the first threshold. The broadside becomes a wall; bursts build heat and the limit vents; the hull glows orange round the vents and flanks.
3. **Emergency.** Hull at or below the second threshold. The ship boosts away and holds farther out, every battery fires two walls a burst, the rear missiles open, heat stops, and cracks and scorch marks cover the hull while the heat glow stays.

The overlays change on the hit itself, in every context, a route included. An open vent keeps its own bright orange light, so "hot" and "vulnerable now" look different. The vent is a cycle inside overheat, not a phase.

### The broadside wall

From overheat a battery stops firing its aimed four-round burst and fires **a wall**: five rounds leaving at once, side by side on the line across the aim, all flying the same way. Side-on the wall lies along the flank; at a steep angle it faces you. You go round it, not through it. A burst already firing when overheat starts finishes its four rounds; a charge still warning is cancelled. Both mounts count heat, and both belong to the battery part, so a dead battery fires neither.

It is fair: leaving the wall takes a short reaction plus the time to cross the wall's reach, and the warning is longer than that at every difficulty, because the warning has a floor (the rule is on [difficulty](../../../../docs/game/systems/difficulty.md)). The wall's arc is wide, not narrow: a route does not turn the hull side-on, and Level 1's gunships hang nose down with you below.

### Death

The hull's bar at zero runs the ship's ordinary death. Half the time it leaves one piece of hull as cover ([wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md)). Parts you destroyed earlier stay dead, dark and sparking where they sat; the hull is the only bar that ends the fight, because the ship never leaves because it is hurt (in Assault its engagement budget can still send it away). Its hull breaks any wreck that touches it at no cost to itself, and an explosive wreck still blows up ([hazards](../../../../docs/game/systems/hazards.md#big-ships)).

### Telegraphs

- The hull's light turns yellow while a gun (in emergency also the pod) charges, and red while one fires, or tracks or cools with a shot it may take (not blocked by a wreck, held or unarmed); otherwise it is off. The colours are on [attack warnings](../../../../docs/game/systems/attack_warnings.md).
- A weapon part's own light turns yellow while its mount charges, and goes dark for good when the part dies.
- A vent's light is orange while it is open; a closed vent never shows white, only a ping when hit.
- The hull's heat glow shows from the overheat rung, cracks and scorch marks from the emergency rung. The hull shows nothing above the first threshold.
- The cannon's shield is drawn as a cyan arc.

### Counterplay

- Strip the battery it shows first: the ship swings its other side round, so the side you attack changes.
- Fly round a vent that hides behind a wreck: the open vents are on the far side.
- Go round a wall, not through it, and use the warning time.
- In emergency, chase it and it fires at you from the pod: stay out of the rear arc of its boost, or close in and burn it before the next window.
- The rear stays open until emergency, unless a battery is turned that way.

### Assault and Open Space

- **Open Space.** The hub patrol idles on its anchor in a slow loop. It fights by distance and sight, with no camera, and goes home once you are far past its let-go range ([encounters](../../../../docs/game/systems/encounters.md)).
- **Assault.** Its arc stays above you inside the corridor and nothing fires while the hull is outside the view. It has an engagement budget: the attack gate refuses a telegraph that would not finish inside it, and no break-away or emergency boost starts with less than its length left. When the budget ends it disengages in a curved exit and is freed outside the projectile rect.
- **On a route.** A route suspends the brain, so a level's gunship fires only the cues the layout gives; it has no heat, no vent and no emergency boost there. The phase ladder still hears damage: the hit that enters overheat or emergency switches the overlay on and arms the wall, so each rung changes the attacks and the look, and never where the ship flies.

### Difficulty

All six mounts and the pod's rockets follow the difficulty ([defense turret](../defense_turret/ENEMY.md), [missile corvette](../missile_corvette/ENEMY.md)). The hull's own timings, the heat limit and the cover decisions follow it too, from the second Stats table: on Easy it vents after fewer bursts, never takes cover behind a wreck and has longer vents; on Very Hard it also vents behind a wreck. The factors are on [difficulty](../../../../docs/game/systems/difficulty.md).

## Design checklist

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

**Known gaps:** the rear is open until the last phase (accepted: it is the way in); the hull shows nothing above 60 %; no heat, VENT or boost on a route, so a route phase changes the broadside weapon and the overlays only, and a level never shows the boost or the vent behind a wreck; that boost checks only its chosen wreck (not another hazard on the way or at the cover point), it is not tried with the player inside 260 px, and the hold wobbles by up to 10 px; on a route it feels no well, avoids nothing, fires its cues whether or not the line is clear, and crushes no wreck, so a level shows only the blast, EMP, wreck and rocket changes; an Open Space attack can start outside the view with no warning (accepted: no off-screen marker is built).

In Assault the emergency hold is beyond the fixed view: a boost usually carries the hull out of view, where no mount fires, so the pod rarely completes a salvo there (accepted by the owner).

## Stats

| Property | Value | Setting |
|---|---|---|
| Hull health (the phase bar) | 700 | `heavy_gunship_config.tres` → `max_health`; the root `Health` in `heavy_gunship.tscn` authors the same |
| Contact damage | 30 | `collision_damage`; `ContactHitBox` in the scene authors `damage` 30 and the root writes the config value again |
| Contact profile | COLLISION | `ContactProfile` on the root |
| Death wreck | one piece of hull as cover, half the time | `wreck_chance` 0.5, `capital_wreck` `heavy_gunship` |
| Threat cost | 10 | `threat_cost` |
| Body | one 112 × 144 rectangle shared by the body, the root `HurtBox` and the `ContactHitBox`; the body has `collision_mask` 0 | `heavy_gunship.tscn` root |
| Hazards | avoidance 1.0, margin 90, resistance 0.6 | `hazard_avoidance`, `hazard_margin`, `hazard_resistance` |
| Cruise speed | 140 px/s (84 while venting) | `max_speed`; `vent_speed_factor` 0.6 |
| Acceleration / braking | 120 / 360 px/s² | `acceleration`, `braking` |
| Turn rate | 0.9 rad/s | `max_turn_rate` |
| Held range | 560 Open Space, 420 Assault, drifting ± 90, slack 100 | `preferred_range`, `assault_preferred_range`, `range_drift`, `range_tolerance` |
| Minimum range (triggers a break-away) | 260 | `min_range` |
| Arc speed | 0.16 rad/s Open Space, 0.26 Assault; Assault arc ± 70° of straight above | `orbit_angular_speed`, `assault_orbit_angular_speed`, `assault_arc_half_deg` |
| Arc reversal | every 5–8 s | `reversal_min`, `reversal_max` |
| Break-away boost | 360 px/s for 0.7 s, rearm 3 s | `break_speed`, `break_seconds`, `break_rearm` |
| Overheat starts | at 60 % hull (420 of 700) | `overheat_ratio` |
| Emergency starts | at 30 % hull (210 of 700) | `emergency_ratio` |
| Vent | opens after 4 bursts, lasts 2.2 s | `heat_limit`, `vent_seconds` |
| Emergency boost | 420 px/s for 0.9 s, every 5.0 s | `emergency_boost_speed`, `emergency_boost_seconds`, `emergency_period` |
| Rear missile window | 2.0 s after each boost, at a player inside a rear arc of 200° | `missile_window`, `missile_rear_arc_deg` |
| Emergency held range | 800 Open Space; Assault 420 + 120 = 540 | `emergency_range`, `emergency_assault_extra` |
| Cover search | within 650, wreck radius at least 36, standoff 160 beyond its radius, reachable within 450 | `cover_search_range`, `cover_min_radius`, `cover_standoff`, `cover_reach` |
| Vent behind cover | 1.0 s longer | `vent_cover_extra` |
| Cannon shield | arc 120°, 60 points, regeneration after 2 s over 4 s, reboot 5 s after a break | `shield_arc_deg`, `shield_capacity`, `shield_regen_delay`, `shield_regen_seconds`, `shield_reboot_seconds` |
| Assault engagement | 9 s | `engage_seconds` |
| Assault exit | 300 px/s, acceleration 240 | `exit_speed`, `exit_acceleration` |
| Perceive / let-go range | 900 / 1500 | `perceive_radius`, `lose_radius`; the rule is on [encounters](../../../../docs/game/systems/encounters.md) |
| Notice time | 0.6 s | `notice_time` |
| Idle | `LOOP` profile at 0.4 rad/s, ring radius 180 | `idle_profile`, `idle_speed`, `idle_radius` |

No points here: they are on [scoring](../../../../docs/game/systems/scoring.md#base-points). The hull reach of a blast, its crushing of wrecks and its contact damage follow the rules on [hazards](../../../../docs/game/systems/hazards.md#big-ships) and [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md).

### Parts

The art is nose down: the nose is local +y, so **port (the hull's left) is local +x**.

| Part | Id | Health | Rect (centre, size) | Exposed edge | Mount | Starts | Setting |
|---|---|---|---|---|---|---|---|
| Port battery | `battery_port` | 160 | (40, 10), 32 × 40 | port flank x = 56 | Two: burst cannon (`Slot0`, Pulse rounds) and broadside wall (`Slot1`), rest 0°, traverse 160° | open | `Modules/BatteryPort` → `max_health` |
| Starboard battery | `battery_starboard` | 160 | (−40, 10), 32 × 40 | starboard flank x = −56 | The same two, rest 180°, traverse 160° | open | `Modules/BatteryStarboard` → `max_health` |
| Cannon | `cannon` | 200 | (0, 60), 32 × 24 | nose y = 72 | Heavy cannon (Heavy Shell, 220 px/s), rest 90°, traverse 70°; frontal shield | open | `Modules/Cannon` → `max_health` |
| Missile pod | `missiles` | 140 | (0, −60), 40 × 24 | aft y = −72 | Rocket battery, rest 270°, 360° (EMERGENCY only) | open | `Modules/Missiles` → `max_health` |
| Vents | `vent_port` / `vent_starboard` | indestructible | (±48, −34), 16 × 24 | flanks | — | locked | `max_health` 0, `hull_share` 1.0 (every hit goes to the hull, open only while venting) |

### Weapons

Each mount is built from a mount scene in `defense_turret/mounts/`; the Setting column names the scene and the field.

| Mount | Charge (s) | Shot | Cooldown (s) | Range | Turn (rad/s) | Setting |
|---|---|---|---|---|---|---|
| Aimed burst (`Slot0` of a battery, controlled) | 0.4 | 4 Pulse rounds 0.12 s apart at 300 px/s | 2.2 | 700 | 2.0 | `burst_cannon_mount.tscn` → `charge_seconds`, `burst_count`, `burst_gap`, `round_speed`, `cooldown_seconds`, `fire_range`, `turn_rate` |
| Broadside wall (`Slot1` of a battery, overheat and emergency) | 0.6 | a wall of 5 rounds 28 apart, flying at 300 px/s; 1 wall in overheat, 2 walls 0.35 s apart in emergency | 2.6 | 700 | 2.0 | `broadside_wall_mount.tscn` → `wall_count`, `wall_spacing`, `charge_seconds`, `burst_count`, `burst_gap`, `round_speed`, `cooldown_seconds`, `fire_range`, `turn_rate` |
| Heavy cannon (nose) | 0.7 | 2 Heavy Shells 0.35 s apart at 220 px/s | 3.2 | 900 | 0.9 | `heavy_cannon_mount.tscn` → `charge_seconds`, `burst_count`, `burst_gap`, `round_speed`, `cooldown_seconds`, `fire_range`, `turn_rate` |
| Rocket battery (pod, emergency) | 0.5 | a salvo of 2 rockets 0.35 s apart, one rocket in three a pursuit rocket | 5.5 | 900 | 2.0 | `rocket_battery_mount.tscn` → `charge_seconds`, `salvo_count`, `salvo_gap`, `pursuit_chance`, `cooldown_seconds`, `fire_range`, `turn_rate` |

The mounts that fire in bursts all aim within a cone (8° for the burst, wall and rocket mounts, 6° for the cannon), lead the target by 0.6 of the intercept and scan over 90° at 0.4 rad/s when they have no target. The traverse each mount may turn is set on its slot in `heavy_gunship.tscn` (`traverse_deg_override`: 160° for a battery's two slots, 70° for the cannon, 360° for the pod). The wall's scene authors `burst_count` 2; the root writes 1 for overheat and 2 for emergency.

The pursuit rocket: turn 1.6 rad/s at Normal, lead 0.8 s, life 6.0 s (`pursuit_rocket.tscn` → `turn_rate`, `lead_max`, `max_time`); its launch speed is 120 px/s and its cruise speed 440 px/s (`launch_speed`, `cruise_speed`). A Heavy Shell lives 12 s or 1800 px (`heavy_shell.tscn` → `ProjectileLifetime`). The warning of the wall by difficulty is 0.78 / 0.6 / 0.51 / 0.5 s (see the second table).

### Difficulty

| Property | Easy | Normal | Hard | Very Hard | Setting |
|---|---|---|---|---|---|
| Emergency boost period (s) | 6.5 | 5 | 4 | 3.75 | `emergency_period` (lever `cooldown`) |
| Break-away rearm (s) | 3.9 | 3 | 2.4 | 2.25 | `break_rearm` (lever `cooldown`) |
| Vent length (s) | 2.86 | 2.2 | 1.87 | 1.76 | `vent_seconds` (lever `telegraph`); behind a wreck on Very Hard 2.76 |
| Heat limit (bursts) | 3 | 4 | 4 | 4 | `DIFFICULTY_VALUES` → `heat_limit` |
| Emergency boost takes cover | no | yes | yes | yes | `DIFFICULTY_VALUES` → `boost_takes_cover` |
| Vent takes cover | no | no | no | yes | `DIFFICULTY_VALUES` → `vent_takes_cover` |
| Pod rocket turn (rad/s) | 1.2 | 1.6 | 1.76 | 1.76 | `RocketBatteryMount` difficulty values |
| Pod rocket lead (s) | 0.48 | 0.8 | 0.96 | 0.96 | `RocketBatteryMount` difficulty values |
| Wall warning (s) | 0.78 | 0.6 | 0.51 | 0.5 | `BroadsideWallMount.DIFFICULTY_FLOORS_BROADSIDE_WALL` (0.5 floor) |

`emergency_boost_seconds` and `break_seconds` never move and stay inside their bounds. The rule is on [difficulty](../../../../docs/game/systems/difficulty.md). Gate `test_difficulty_heavies.gd`.

## Implementation

### Scene

`heavy_gunship.tscn` (root `HeavyGunship`, `HeavyGunship` extends `BaseEnemy`), `heavy_gunship_config.tres` (`HeavyGunshipConfig`, flat). The scene holds the hull `Sprite2D`, `HeatOverlay` and `CriticalOverlay` (`Sprite2D`s over the hull and under the parts, switched by the root in the damage callback), a `HurtBox`, `Health`, `ContactHitBox`, `EnemyMover`, `Brain`, a `StateLight`, the `Modules/*` parts, a `HullCrusher`, a `ModularHull` and a `PhaseDriver`. The root re-applies `collision_damage` to `contact_hit_box` in `_ready()`.

**Why the body mask is 0:** a `CharacterBody2D` in GROUNDED mode takes a ship it lands on as a platform and, sliding off, adds that ship's velocity, which threw the heavy sideways. It still steers round hazards (`EnemyMover`), and its hurtbox and contact box are areas, unchanged.

**Art.** All sprites are drawn top-down (nose down, no side faces) in the faction palette: dark navy hull, maroon / red trim, a cool blue edge light. Source: `assault/assets/sprites/enemies/heavy_gunship/`, authored at natural size (every `Sprite` has scale 1; nothing is multiplied). The hull has **empty sockets** where the parts sit, so a wreck reads as damage to a part, never a hole in the art.

| Texture | Size | Used by |
|---|---|---|
| `hull.png` | 112 × 144 | root `Sprite2D` (rotation 0: the art is drawn nose-down), chamfered nose and aft corners, flank notches |
| `battery.png` / `battery_wreck.png` | 32 × 40 | `BatteryPort` (outer side = right edge); `BatteryStarboard` uses the same pair with `Sprite.flip_h` |
| `cannon.png` / `cannon_wreck.png` | 32 × 24 | `Cannon` (muzzle on the bottom = nose edge) |
| `missiles.png` / `missiles_wreck.png` | 40 × 24 | `Missiles` (four tube mouths on the top = aft edge) |
| `vent.png` | 16 × 24 | `VentPort` / `VentStarboard` (flip_h); a grille, the orange glow is the code-drawn `Light`; never destroyed, so no wreck |
| `heat_overlay.png` / `critical_overlay.png` | 112 × 144 | `HeatOverlay` / `CriticalOverlay`, between the hull and the parts |

Every part texture is exactly its hurtbox's size and its outer side is the exposed edge; the art never changed a shape, a part position or a `HomingPoint`. The mount head, the cannon shield and every glow stay code-drawn. Each texture is ≤ 90 % fully opaque (a silhouette, not a card): `tests/integration/test_ph10_sprites.gd` and `test_entity_sprite_transparency.gd`.

**Lights.** The hull `StateLight`: yellow while a gun (in EMERGENCY also the pod) charges, red while one fires, or tracks or cools with a shot it may take (not blocked by a wreck, held or unarmed), else off. A weapon part's `Light`: yellow while its mount charges. A vent's `Light`: orange while it is open (VENT). A wreck's `Light`: off for good. A wrecked gun part (batteries, cannon, pod): `WreckSparks`, short orange-white bursts every 0.6–1.4 s; vents never spark. The cannon shield: a cyan arc (the shield's own drawing).

### Brain and phases

`HeavyGunshipBrain`, `enum Phase`, append-only:

```
APPROACH ──in range──▶ BROADSIDE ⇄ BREAK_AWAY (player inside min_range, once per 3 s)
                          │  ▲
            OVERHEAT: 4 bursts ▼  │ 2.2 s   (Easy: 3 bursts)
                         VENT
hull ≤ 30 % ──▶ EMERGENCY (from any fight phase; never back)
       Assault budget ────▶ DISENGAGE (curved exit, freed outside the projectile rect)
Open Space hub: IDLE ──perceive──▶ NOTICING ──▶ APPROACH …   beyond lose_radius ──▶ RETURNING ──▶ IDLE
```

- **APPROACH:** arrives at `held_range()` (Open Space 560, Assault 420) on the line to the player, with the nose (the cannon) on the player.
- **BROADSIDE:** orbits the player at the held range ± 90 px (a 7–10 s drift), at 0.16 rad/s (Assault 0.26), and reverses every 5–8 s. In Assault the arc stays within ±70° of straight above the player and reverses at its ends.
- **BREAK_AWAY:** the player inside `min_range` 260 triggers one committed `mover.boost` along `Steering.break_contact` (the arc's own sense), then BROADSIDE; rearm 3 s.
- **OVERHEAT and VENT:** in OVERHEAT every battery or cannon burst adds 1 heat when it ends. The 4th (`heat_limit`; on Easy the 3rd) vents on that tick: for 2.2 s the vents are open (`set_vulnerable(true)`) and glow orange (`StateLight.State.VENTING`), the hull slows to 84 px/s (`vent_speed_factor` 0.6) and keeps its arc and broadside, a burst already firing finishes and no new one starts (a charge in progress is cancelled: a gun's `can_fire` is then the usual test and the mount's `phase() == FIRE`, not `is_committed()`). Then BROADSIDE again, heat 0. Leaving VENT for any phase closes the vents.
- **The covered vent** (`vent_takes_cover`, Very Hard only): on the first tick of a VENT it searches for cover exactly as the emergency boost does (in Assault only with a whole boost, 0.9 s, left in the budget), claims the wreck, boosts behind it and holds the cover point at 84 px/s, still side-on. A vent that found cover lasts `vent_cover_extra` 1.0 s longer (1.76 + 1.0 s), decided once on that tick. A player who stands still sees it for 0.3–0.6 s of the vent, one circling at 360 px/s for more than 2 s.
- **EMERGENCY:** a committed boost away from the player (420 px/s for 0.9 s along `break_contact`) on entry and every 5 s after; between boosts the arc at 800 px (Assault 540) with the broadside facing. On entry the brain posts `SquadComms.Type.RETREAT`. At a player in a lit jammer field the pod's Pursuit draws are Dumb rockets (`RocketBatteryMount.pick_kind()`; a route cue's `kind` stays as ordered), and otherwise a Dumb draw down a line blocked by a wreck or asteroid is Pursuit, which goes round it (`CoverDetour`; on Easy it stays Dumb and no rocket goes round cover). From each boost's end the **rear Missiles** pod may fire for 2 s at a player behind the hull (inside the rear 200°: a pursuer), and only a salvo that fits in the window starts (the pod's own `telegraph_gate` is `missile_gate_open()`). At Normal the pod's own 5.5 s cooldown means it fires after every other boost (with Very Hard's shorter cooldown the next window can just fit one too). No break-away, no venting.
- **The boost behind a wreck** (`boost_takes_cover`, not on Easy, where it always boosts straight away): before an emergency boost it looks for cover within `cover_search_range` 650, a sight-blocking hazard of radius `cover_min_radius` 36 or more that no other ship has claimed. The **cover point** is behind it as the player sees it, `cover_standoff` 160 px beyond its radius (half the hull's diagonal is 91 px, and a guided rocket needs the room to come round). It is usable within `cover_reach` 450 px, within 75° of the normal break-away direction, on a straight path that stays 100 px off that wreck's edge and, in Assault, inside the corridor. The smallest turn wins. The hull **claims** the wreck (`cover_claim`, so its own avoidance drops it) and boosts with room to brake: speed `min(420, sqrt(2 × braking × distance))`, only as long as needed (at most 0.9 s). Then, until the missile window closes (2.9 s after the boost started), it `arrive`s at the cover point instead of flying its arc. Gate: the cover rows of `test_heavy_gunship_phases.gd`.
- **Reach in EMERGENCY:** the Open Space hold (800 ± 90 px) is beyond the batteries' ≈ 770 px broadside reach and a boost carries the hull past the pod's 900 px, so the guns and the pod reach a player who chases it.
- **Assault life:** `EngagementBudget` 9.0 s. **The rear pod is open only while the budget runs** (its gate and `can_fire` both ask, and DISENGAGE `scan(0.0)`s it), so every rocket leaves inside the budget and lives at most its scene's `max_time` (PURSUIT 6.0 s) after it: the bounded exception to "persistent ordnance stays out of `ENEMIES_CLEARED` sections". DISENGAGE releases the corridor and writes `exit_speed` 300 / `exit_acceleration` 240 onto the mover. The hull then curves toward the nearest projectile-rect edge and is freed. The worst exit is measured once per GUT run through `tests/helpers/ph10_exit_keys.gd`.
- **EMP:** every mount `scan(0.0)`s (a charge never lands), the hull and weapon-part lights go OFF and the brain is frozen for the window, so a VENT in progress stays open (and orange) through it and resumes its clock after. **A route** suspends the brain: the mounts fire only on cues, and a VENT that is open closes at once. The phase ladder still hears damage there. The rule is on [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md). It is never towed (`accepts_tow()` false) and answers EMP (AI-driven).
- **Its own rockets pass through it:** `HeavyGunship.rockets_pass_through()` → `HitBox.exempt_host`. Gates `test_enemy_rockets.gd` and the 60 s chases of `test_heavy_gunship.gd`; `test_heavy_gunship.gd::test_at_very_hard_its_own_rockets_still_never_hit_it` checks it at Very Hard on one seed.

The brain mirrors the ladder into `enum HullPhase` (append-only, the ladder's order) on its tick (`evaluate()`, then `current_index()`; `hull_phase_changed`, once even for a jump across both edges).

### Part nodes

`Modules/*` are `EnemyModule`s with `ModularHull` beside them.

- Every part's hurtbox has its outer side exactly on the hull rectangle's side, along the part's whole width (its exposed edge). A shot that enters through that edge overlaps the part and the hull in the same physics step, and both take it. Each part's `HomingPoint` is the midpoint of its exposed edge. `homing_point(from)` returns the nearest live vulnerable part's marker. The beam and the nova reach parts directly (`enemy_parts` group). **The art may not move or resize a shape.**
- The vents are `WEAK_POINT` parts with `max_health` 0 and `hull_share` 1.0, open only in VENT.
- `Modules/Cannon/Shield` is an `EnemyShield` on the cannon's own hurtbox, configured by the config's `Defense` group (`shield_*`) and kept along the nose by the brain. It decides by the bearing from the cannon's centre to where the shot is reported, one step past the edge.
- Every part carries a `Light` (`StateLight`, at its centre).
- Mines, blasts and EMP reach are measured from the hull rectangle, not the centre (`HullReach`); a hazard, mine or wreck blast touching it comes off the **hull** bar, never a part. The `HullCrusher` breaks any wreck a ship left that touches the hull; the crushing costs it nothing, but an explosive one detonates and its blast comes off the hull bar; **while boosting** it breaks placed structures too. Not on a route; a ghost piece is left until solid.

### Phase driver

`PhaseDriver` (`BossPhaseDriver`) reads the root `Health` and never steps back. Each rung starts **at** its ratio (`overheat_ratio` / `emergency_ratio`, written onto the driver's private copies):

| Phase | Hull | What changes (`BossPhase.changes`) | Drawn |
|---|---|---|---|
| `controlled` | above 420 of 700 | — | the plain hull |
| `overheat` | ≤ 420 (60 %) | ATTACKS (the broadside becomes a wall; bursts build heat, the fourth vents, on Easy the third), VISUALS | `HeatOverlay`: orange glow round the vents and flanks |
| `emergency` | ≤ 210 (30 %) | MOVEMENT (boosts every 5 s, holds further out), ATTACKS (two walls a burst, rear missiles, no heat), VISUALS | `CriticalOverlay`: cracks and scorch marks; the heat glow stays |

`phase_snapshot()` is what the rung set, gated by `test_heavy_gunship_phases.gd` and `test_boss_phase_rules.gd`. The overlays are switched by the root in the damage callback, so they change on the hit itself, in every context, a route included.

### Weapons

The mounts are built by `ModularHull.build_mounts()`. Every gun mount is ticked with `can_fire` from its own `TurretMount.line_clear()` (a ray from that gun's muzzle: a wreck in one gun's way does not silence the others, and the missile pod fires past cover); in Assault nothing fires while the hull is outside the view. A destroyed part's mounts are unpowered for good: **a destroyed battery, cannon or missile pod never fires again.**

| | Aimed burst (`Slot0`, `controlled`) | Wall (`Slot1`, `overheat` / `emergency`) |
|---|---|---|
| Mount | `BURST_CANNON` | `BROADSIDE_WALL` (`BroadsideWallMount`, `broadside_wall_mount.tscn`) |

- **Which fires** is the root's `armed_mount(part)`, set in the damage callback. **Every walk over a battery's mounts must ask `HeavyGunship.armed_mount(part)`**, as the brain and the route cue do. The other mount gets `can_fire` only while it is already in FIRE, so **a burst already firing when `overheat` starts finishes its four rounds**, a charge still warning is cancelled, and none starts. Both mounts count heat. Both belong to the battery part, so a dead battery fires neither.
- The root writes `burst_count` 1 after the mounts are built and 2 in `emergency`; the scene authors 2 so the pool is sized for it.
- **Fair:** leaving the wall takes about 0.25 s of reaction plus (56 + the round + 20.1) / 360 ≈ 0.48 s; it warns for 0.6 s (gate `test_turret_mount_variants.gd`, read off the scenes). By difficulty it warns for 0.78 / 0.6 / 0.51 / 0.5 s: the 0.5 s floor (`BroadsideWallMount.DIFFICULTY_FLOORS_BROADSIDE_WALL`; unfloored Very Hard was 0.48) keeps it above the time to leave at every level (registry rule `broadside_wall_leave`).
- **Why 160°, not a narrow arc:** a route does not turn the hull side-on, and Level 1's Gunships hang nose down with the player below.
- Each wall mount draws from its own generator (`brain.rng_seed` ^ a salt per side, `TurretMountSlot.rng`), so adding them moved no other draw.
- The rest of the mount rules are on [defense turret](../defense_turret/ENEMY.md); the pod's rockets are on [missile corvette](../missile_corvette/ENEMY.md); who can hit whom is on [projectiles](../../../../docs/game/systems/projectiles.md).

### Route actions

In a mission this ship flies a drawn route and acts only on cues ([enemy routes](../../../../docs/game/systems/enemy_routes.md)); in the Open Space hub the brain runs. A route suspends the brain for the ship's life, and the brain is what ticks the mounts, so `heavy_gunship_route_actions.gd` (it declares no class) **ticks every mount itself** on the follower's tick: every mount, every tick, with the player as target (every live mount tracks), `can_fire` only for a part with a running cue and only while the hull is inside the shake-free view. The mounts' `telegraph_gate`s are cleared on a route (the cue is the gate). Actions, one cue per part at a time (a part already running one, or a wreck, refuses):

| Action | Part | Default | Window |
|---|---|---|---|
| `battery(side, bursts)` | `battery_port` / `battery_starboard` (`side` `port` or `starboard`) | `port`, 2 bursts | 2 × (0.95 + 0.1) + 2.6 = 4.70 s (the wall's, the longer; the aimed burst's is 3.92 s) |
| `cannon(bursts)` | `cannon` (Heavy Shell) | 1 burst | 1.05 + 0.1 = 1.15 s |
| `rear_missiles(kind)` | `missiles` (one salvo of 2) | `DUMB` (or `PURSUIT`) | 0.85 + 0.1 = 0.95 s, tail = the longer rocket `max_time` |

- **A `battery` cue fires the weapon armed when it starts** (the aimed burst, from `overheat` the wall) and keeps that mount to its end, whatever the band does under it; the next cue takes the new one. The other mount of the part tracks and stays silent.
- A cue ends after its bursts (counted on the mount entering COOLDOWN) or its window `bursts × (burst + 0.1) + (bursts − 1) × cooldown`, whichever first; the 0.1 s per burst is tick tolerance. The mount's own `fire_range`, traverse and cone still apply. **The window excludes the trailing cooldown** (2.2 s, the wall's 2.6 s / 3.2 s / 5.5 s): a second cue on the same part right after the first's end starts in COOLDOWN and loses a burst; space them by hand.
- The pod keeps the brain's **rear-arc rule** (only with the player inside the rear `missile_rear_arc_deg`) and draws **no rng**: the action sets `RocketBatteryMount.kind_override` for its cue (-1 after, the mount's own draw).
- **No heat, no VENT, no EMERGENCY boost on a route** (the brain's defensive fight); the brain's `HullPhase` is not advanced there. Lights: the hull `StateLight` CHARGING while a mount telegraphs, ARMED while a cued mount tracks / fires / cools (unlike the brain's light, it does not ask `can_fire`); a weapon part's `Light` CHARGING while its mount telegraphs. The cannon shield is faced along the nose each tick.
- A destroyed part's mount is UNPOWERED and stays silent; `cancel()` (route end, EMP) `scan(0.0)`s every mount.
- Each action's parameters and durations are also in `describe()` ([code](../../../../docs/architecture/modules/assault_routes.md#cues-and-route-actions)). Gate `tests/integration/test_route_actions_heavy.gd`.

### Encounter use

In the Open Space hub this ship is a member of an `Encounter` (`open_space/systems/encounters/`); the shared rule (track grace, search, leash, regroup, return home) is on [encounters](../../../../docs/game/systems/encounters.md), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. With `tether == null` (Assault, any test that builds the brain alone) the lifecycle is off. It is never despawned by the camera; only a dynamic encounter's cleanup frees it. Gates: `tests/integration/test_encounter_lifecycle_brains.gd`, `tests/unit/test_encounter.gd`.

It posts a RETREAT to its squad on entering EMERGENCY; the [Support Ship](../support_ship/ENEMY.md) answers it ([squads](../../../../docs/game/systems/squads.md)). At most one live Heavy Gunship stands in random groups (`TYPE_CAPS` in `encounter_catalog.gd`).

**Idle profile.** The shipped `heavy_gunship_config.tres` sets **LOOP** at the config's slow `idle_speed` (0.4 rad/s); the mounts keep `_scan_mounts()` every IDLE tick. `test_heavy_gunship.gd`'s hub-idle row, which pins the exact 180 px ring, sets `idle_profile` to RING on its private config copy. `config.idle_profile` (an `IdleProfile.Kind`, default `RING` = the brain's own `mover.orbit(...)` line) is built lazily by `EnemyBrain.tick_idle_profile()` on the first IDLE tick (after every draw the brain makes at start, from its own `IdleProfile` rng, so the brain `rng` never moves), reset on IDLE entry and ticked only from `_tick_idle()`: NOTICING, combat and RETURNING never touch it. Open Space only (Assault has no IDLE). Reach is the ring's: within `idle_radius` + 30 px. Gate `tests/integration/test_idle_profile_families.gd`.

### Placement

- `b.heavy_gunship().at(x, y)` (`WaveBuilder.HEAVY_GUNSHIP`) in code; in a level it is a route spawn of an `AssaultLayout`, where it fires only on cues (above). Spawn it at design-unit y −400…−600 so it enters from above. Lint L8 `clears_in_time` checks it in an `ENEMIES_CLEARED` section.
- **Level 1** (`assault/scenes/levels/edelia/1/level_1_layout.tscn`): Deep Space 3.5 s, Cloud Descent 50.0 s and a pair at 62.0 s (the second 0.8 s later). Each flies a drawn route at 140 px/s, holds 8.6 s with a `battery` cue for the port side and then the starboard side, and leaves at 200 px/s. No Level 1 cue uses the rear missiles, and only Very Hard uses the cannon: the first ship of the pair fires it at 2.6 s into its hold (`CueVeryHard`, `difficulty_mask` 8). Below Normal the second ship of the pair has no port cue (`difficulty_mask` 14). The `battery` cues follow the hull's phase, so a damaged ship fires walls with no layout change: at 60 % hull each of the four fires a wall from every player spot (view y 600) where the healthy ship fires (`test_level1_patterns.gd`). In `emergency` the starboard cue loses its last wall, because the ship is already leaving. The full placement is in [assault_levels.md](../../../../docs/architecture/modules/assault_levels.md). Gates `tests/integration/test_layout_lint.gd`, `tests/integration/test_level1_patterns.gd`.
- **Hub.** The sector hub places one on draw 19, the 2600 ring at 157.5 degrees (anchor about (-2402, 995); -67.5 is the pre-approved fallback, 22.5 is about 120 px from the site and the sector jammer), idling on `AnchorIdle`. `HeavyGround` in `sector_hub.tscn` puts a Gravity Well and a permanent derelict near that anchor, so the hub fight has a well and cover. The positions are in [open_space.md](../../../../docs/architecture/modules/open_space.md).

### Tests

The gate files are listed under [Files](#files). Rules for a new test:

- **Build an exit-probe call only through `tests/helpers/ph10_exit_keys.gd`** (`heavy_gunship_exit()`, with the static `prepare_probe`): the probe is memoised on its arguments, so a hand-built call can measure a second time. `test_heavy_gunship.gd` sweeps the tests for one and fails.
- **A hand-ticked row with a boost starts with `await _fresh_idle_delta()`** (a helper in `test_heavy_gunship.gd`). A hand-ticked `move_and_slide()` moves by the last idle frame's delta, so the mover turns the hull from a moved position and a boost swings it off its facing. The helper scales `Engine.time_scale` by 1e-6 until `after_each`, so the delta is about 0 on any machine; waiting for a short frame instead failed on a slow one. The row awaits no physics frame afterwards, because none would come.
- A row that keeps a wreck inside the hull across physics frames frees or disables its `HullCrusher`, or the wreck is crushed ([global_hazards.md](../../../../docs/architecture/modules/global_hazards.md) → *Hull crushing*).
- A test that needs a ship with no brain uses the [Bonus Drone](../bonus_drone/ENEMY.md), not this one.

### Files

```text
heavy_gunship/
├── ENEMY.md                    ← this file
├── heavy_gunship.tscn / .gd    (HeavyGunship extends BaseEnemy)
├── heavy_gunship_brain.gd      (HeavyGunshipBrain)
├── heavy_gunship_route_actions.gd  (its route actions: battery, cannon, rear_missiles)
└── heavy_gunship_config.gd / .tres (HeavyGunshipConfig)
```

Gates: `tests/integration/test_heavy_gunship.gd`, `tests/integration/test_heavy_gunship_phases.gd`, `tests/integration/test_route_actions_heavy.gd`, `tests/integration/test_mode_compatibility.gd` (both modes, the ladder included), `tests/integration/test_gun_line_of_sight.gd` and `tests/integration/test_heavy_hazards.gd`.

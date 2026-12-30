# Support Ship — unarmed healer and shield projector

**Status:** Implemented

The Support Ship is a fragile, evasive, unarmed hull with a dish projector that shadows the most dangerous enemy near it, repairs it, shields its player-facing side and drags it away when it is badly hurt. It deals no damage itself but makes the enemies around it harder to kill, so you have to decide whether to chase it.

**Concepts:** [health and armour](../../../../docs/game/systems/health_and_armour.md) · [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md) · [squads](../../../../docs/game/systems/squads.md) · [encounters](../../../../docs/game/systems/encounters.md) · [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) · [enemy routes](../../../../docs/game/systems/enemy_routes.md) · [attack warnings](../../../../docs/game/systems/attack_warnings.md) · [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md) · [difficulty](../../../../docs/game/systems/difficulty.md) · [hazards](../../../../docs/game/systems/hazards.md) · [scoring](../../../../docs/game/systems/scoring.md#base-points)

**On this page:** [Design](#design) · [Design checklist](#design-checklist) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Behaviour

The Support Ship picks a ward, an enemy worth protecting, and keeps a short distance behind it on the side away from you. While the ward is in reach it repairs it, projects a shield onto its player-facing side and, when the ward is badly hurt, pulls it out of the fight.

- **Choosing a ward.** A ward is an enemy that thinks and moves for itself, is alive, counts toward clearing its wave, is worth enough points (never a Swarm Drone), is near enough and, in Assault, is in view. It is never a Bonus Drone, a structure, another Support Ship, a ship that another Support Ship has claimed, or a Carrier, a Space Fortress or a Dreadnought; a Heavy Gunship is a legal ward. It rates candidates by their value, their closeness to you and how hurt they are. It keeps a ward for a minimum time and swaps only for a candidate that rates clearly higher. The shared squad rule is on [squads](../../../../docs/game/systems/squads.md).
- **Losing a ward.** It drops the ward when it dies, is freed, is taken onto a route, is too far away or (in Assault) leaves the view. A new one is picked on the next tick. With no candidate it seeks the nearest ally and holds station beside it, or stands still in Open Space with no ally.
- **Following.** It anchors to a point behind the ward, away from you, with a lateral offset to a random side, springs toward it, jinks sideways and reverses the jink at random. Inside its evade radius the anchor gives way and it breaks contact away from you, never toward you. It always faces the ward. It never pursues.
- **Repairing.** While it is supporting, ward in reach and (in Assault) both ships in view, it repairs the ward in small steps, up to a total per life. A step stops while the line to the ward is blocked by an asteroid or a wreck, or while the ward cannot be repaired. A repair never flashes the ward, never goes above its maximum and never mends plates.
- **Projecting.** Supporting unfolds the dish; once it is open, the ward gets a shield arc on the side facing you, which turns toward you as you move. The shield belongs to the ward: when the Support Ship dies, is stopped by an EMP, loses range or sight, or switches ward, the shield lapses after a short beat and the dish folds. A line blocked for longer than a short grace also stops it creating or holding a shield, the escort bubble included; a shorter blockage drops nothing. A route `ward` cue ignores the line.
- **With a Ram.** A Ram Corvette is an ordinary ward. While it has plates the shield absorbs nothing, so the plate fight is unchanged; once exposed, the arc absorbs your frontal fire and the repair pulses refill the hull.
- **Escort.** When its ward is badly hurt, it escorts it: it offers the ward a nudge away from you (refused while the ward boosts or is showing a warning, so a Sniper's lock or a Ram's wind-up land where they showed, and always refused by a Heavy Gunship, which it then only shields), sits between the ward and you, stops jinking and evading, and widens the shield to a full bubble. The escort ends when the ward has recovered enough, is lost, is too far from you, or after a short time, and the shield arc returns. An escort never defers the end of its engagement.
- **Leaving (Assault).** When its engagement budget runs out it releases the corridor and curves out to the nearest edge, as the Bomber does. It has no attack, so nothing delays that. With no ward it also leaves after a grace spent in view. Open Space never expires.
- **Hub.** It circles the best ward candidate at a distance, or its post when there is none, without taking the ward (so the dish stays folded and no other Support Ship is refused), and nothing is claimed. When you come within sight it stops and faces you for a beat, then seeks a ward. Beyond the distance at which it loses you it goes home. Going home interrupts anything, an escort included: the bubble is undone and the ward dropped. The shared idle and return rules are on [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) and [encounters](../../../../docs/game/systems/encounters.md).
- **In a squad.** When a ship of its squad is hurt past a limit, or retreats, the Support Ship makes it the ward at once, ahead of its usual rules, and holds it until a repair lands or a time passes. It reads these messages only while seeking or following ([squads](../../../../docs/game/systems/squads.md#what-each-message-does)).
- **After death.** Its shields lapse and its repairs stop; a death also breaks the formation it belongs to, which regroups ([squads](../../../../docs/game/systems/squads.md)).

### Telegraphs

It has no light and no attack to warn of: its state is the dish and the tether. A folded dish means it is not supporting; the dish unfolds over a moment when it starts. The tether to the ward is cyan while a shield is projected, dim when the line is blocked and flashes pale green on a repair; in an escort it is drawn thick ([attack warnings](../../../../docs/game/systems/attack_warnings.md)).

### Counterplay

Kill it first: it has little health and no armour, and its shield and repairs stop at once. Block its line with a wreck or an asteroid to stop the repair and (after a short grace) the shield. Hit the ward from the side the shield does not cover. It evades when you come close, so a ward with no Support Ship in reach is the easier target.

### Assault and Open Space

- **Open Space:** the brain runs, with the hub idle and no camera: everything is worked out from ally and player positions.
- **Assault:** the brain is clamped into the view, and it only supports ships inside the view; it cannot help from above the camera. A mission's Support Ships fly a drawn route with the brain suspended and ward only the partner a cue names: no repair and no escort there ([enemy routes](../../../../docs/game/systems/enemy_routes.md)).

### Difficulty

The level changes how long it keeps a ward before swapping, how long it holds a station with no ward in view before leaving, and how long it waits between escorts. Repair, shield and sight values are the same at every level, and a route Support Ship plays as Normal. The shared rule is on [difficulty](../../../../docs/game/systems/difficulty.md).

## Design checklist

**Combat verb:** Can you kill it before the formation becomes overwhelming?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A slim hull with a ring-emitter mount and a dish, drawn 48 × 75 (class 72–104, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | 150 px behind its ward (`follow_distance`). |
| 3 | Movement signature? | Shadows its ward, jinks (`jink_strength` 60), interposes (`interpose_distance` 90, `test_support_ship.gd`). |
| 4 | How does it attack? | It does not: it repairs 6 % (`repair_fraction`), projects a shield (`shield_capacity` 40) and tows a badly hurt ally. The repair and the shield need a clear line to the ward (the shield after `shield_sight_grace` 0.5 s), so a wreck or asteroid between them stops both (`test_support_ship.gd`). |
| 5 | Player approaches from behind? | It evades inside `evade_radius` 300 at `evade_speed` 240 (`test_support_ship.gd`). |
| 6 | Player boosts away? | It stays with its ward, not the player; a ward beyond `ward_keep_radius` 1100 is dropped. |
| 7 | Fights off-screen? | Open Space: yes, by distance alone, no camera. Assault: clamped into the view (`view_margin` 48), with no effect outside it. |
| 8 | Retreat or reposition? | Evades; escorts a ward under 35 % HP (`escort_hp_ratio`); DISENGAGE with no ward after `no_ward_grace` 1.5 s. |
| 9 | Distinct telegraph? | The `Projector` node unfolding (`projector_unfold_seconds` 0.4) and the cyan `Tether` line (`test_the_projector_starts_folded_and_the_tether_is_a_hidden_world_space_line` in `test_support_ship.gd`). |
| 10 | Does killing it change the encounter? | Yes: its shields lapse and repair stops; a kill also breaks the formation, which regroups (`Encounter`, `test_encounter_lifecycle_brains.gd`). |
| 11 | Works in Open Space without camera coordinates? | Yes: it works from ally and player positions (`test_open_space_cold_start_begins_idle_and_assault_starts_in_combat` in `test_support_ship.gd`). |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: the brain clamped to the view; on a route a `ward` cue (`test_route_actions_heavy.gd`), with no repair and no escort there. |
| 13 | Does its sprite communicate its state? | Yes: the folded or open `Projector` and the `Tether` are its state; it has no `StateLight`. It smokes from 35 % health (`LowHealthSmoke`, `test_base_enemy.gd`). |
| 14 | Armour, shields, weak points? | No armour of its own: `max_health` 55; it projects an `EnemyShield` onto its ward (`shield_capacity` 40). |
| 15 | Works alone? | Weak: alone it only drifts and evades (`test_with_no_ally_it_drifts_in_place` in `test_support_ship.gd`). |
| 16 | Better combined with? | A Ram Corvette or a Bomber it can ward, or a Carrier (never its ward; a living Support Ship speeds its hangars): the `support_ram`, `carrier_escort`, `strike_group` and `convoy` encounters (`test_encounter_dynamic.gd`). |
| 17 | Deterministic tests? | `test_support_ship.gd`, `test_route_actions_heavy.gd`, `test_mode_compatibility.gd`. |

**Known gaps:** inert alone (accepted); no repair or escort on a route (accepted: a cue only wards). Its Design wording and difficulty values were written from the code and judgement, not from play.

## Stats

Every value is read from `support_ship_config.tres` (field named in Setting) unless another file is named; a field it does not set keeps the default in `support_ship_config.gd`. Distances in px, times in s, speeds in px/s, turn rates in rad/s.

| Property | Value | Setting |
|---|---|---|
| Health | 55 (the `.tscn` Health node is overwritten in `_ready()`) | `max_health` |
| Contact damage | none: `ContactProfile` mode NONE, `ContactHitBox` closed | `collision_damage` 0 |
| Speed / acceleration / turn rate | 270 / 700 / 4.0 | `max_speed` / `acceleration` / `max_turn_rate` |
| Body | one circle, r 34, shared by the body, `HurtBox` and `ContactHitBox` | `support_ship.tscn` → `CircleShape2D` |
| Sprite | `support_ship.png`, 88 × 88, nose-down slim hull with a ring emitter mount; `Projector` uses `support_projector.png` (48 × 40 dish, `offset` (0, 20) so its origin is the base, `scale.y` 0 to 1 opens it forward from (0, 6)); steel-blue edge light on the outline so it reads against space | `support_ship.tscn`; `sprite_forward_angle` PI / 2 |
| Follow distance / lateral offset | 150 / 40 | `follow_distance`, `follow_lateral` |
| Jink | 60 px/s, reversing by rng every 0.8 | `jink_strength`, `jink_period` |
| Evade | inside 300, breaks contact at 240 (fully at 0.8 of the radius, lateral weight 0.3) | `evade_radius`, `evade_speed`; `EVADE_FULL_FRACTION`, `EVADE_LATERAL_WEIGHT` in `support_ship_brain.gd` |
| Spring | `arrive` capped at 2.0 × the anchor distance | `FOLLOW_GAIN` in `support_ship_brain.gd` |
| Ward: minimum worth | 20 points (so never a Swarm Drone) | `ward_min_score` |
| Ward: search / keep radius | 900 / 1100; in Assault the ward must be inside the view grown by 120 | `ward_search_radius`, `ward_keep_radius`, `ward_view_band` |
| Ward: held at least / swap margin | 2.0 / a candidate must rate at least 1.3 × the ward's rating | `min_ward_seconds`, `ward_switch_margin` |
| Ward rating | value × 1 / (1 + distance to you / 600) × (1 + (1 − health fraction)) | `THREAT_DISTANCE_SCALE` 600 in `support_ship_brain.gd` |
| No ward: grace before leaving (Assault) | 1.5 spent inside the view | `no_ward_grace` |
| Hold point inside the view | grown by −48 | `view_margin` |
| Supporting | ward within 380; in Assault the support inside the view grown by 24 and the ward by 120 | `beam_range`, `view_band`, `ward_view_band` |
| Repair | 6 % of the ward's maximum every 1.5 s of supporting time (6 on a 100 HP ward), 150 in total per life | `repair_fraction`, `repair_period`, `repair_budget` |
| Repair flash on the tether | 0.15 | `REPAIR_FLASH_SECONDS` in `support_ship_brain.gd` |
| Shield | arc 110° (Assault 90°), capacity 40, radius = hull + 6; turns toward you at 1.6; held through a blocked line for 0.5 | `shield_arc_deg`, `assault_shield_arc_deg`, `shield_capacity`, `SHIELD_RADIUS_MARGIN`, `shield_turn_rate`, `shield_sight_grace` |
| Shield wait / refill / reboot | 3.0 / 1.5 / 4.0 (compared with the other enemy shields on [health and armour](../../../../docs/game/systems/health_and_armour.md#enemy-shields)) | `shield_regen_delay`, `shield_regen_seconds`, `shield_reboot_seconds` |
| Dish | unfolds over 0.4, folds over 0.25 | `projector_unfold_seconds`, `projector_fold_seconds` |
| Escort: starts / ends | ward at or below 0.35 of its health (and past its cooldown 6.0 per ward) / at 0.5 of its health, a lost ward, 700 from you or 4.0 | `escort_hp_ratio`, `escort_cooldown` / `escort_release_ratio`, `escort_safe_distance`, `escort_max_seconds` |
| Escort: tow / interpose | nudge of 1.25 × the ward's top speed / 90 from the ward toward you; the bubble is a full 360° | `escort_tow_ratio` / `interpose_distance`; `BUBBLE_ARC_DEG` in `support_ship_brain.gd` |
| Squad reaction | a hurt sender at or below 0.75 of its health, or any retreat, makes the sender the ward at once, bypassing `min_ward_seconds` and the 1.3 margin; one switch per the channel's reaction cooldown (3.0); the new ward is held until one repair lands or 5.0 passes (0 = no hold) | `DAMAGED_WARD_FRACTION` in `support_ship_brain.gd`; `react_cooldown` of the squad channel; `damaged_ward_hold` |
| Assault budget / exit speed | 9.0 / 300 | `engage_seconds`, `exit_speed` |
| Route `ward` length | 5.0 when the cue gives 0 | `route_ward_seconds` |
| Hub sight / lose radius | 600 / 1300 (above 940 = `escort_safe_distance` + `follow_distance` + `interpose_distance`) | `perceive_radius`, `lose_radius` |
| Hub notice beat / patrol ring | 0.35 / radius 150, speed 0.5 | `notice_time`, `idle_radius`, `idle_speed` |
| Hub idle profile | ESCORT: circles the best candidate at 220, chosen on IDLE entry and every 5.0 s; the ring line with no candidate | `idle_profile` 5, `idle_escort_radius`, `idle_host_period` |
| Hazard profile | avoidance 1.0, margin 80, resistance 0.1 | `hazard_avoidance`, `hazard_margin`, `hazard_resistance` |
| Wreck | chance 0.3, small, explosive chance 0 | `wreck_chance`, `wreck_size` 0, `explosive_wreck_chance` (default) |
| Encounter cost | 3 | `threat_cost` |

### Per level

Applied to the private copy of the config; a route Support Ship plays as Normal. Repair, shield and sight values are the same at every level.

| Property | Easy | Normal | Hard | Very Hard | Setting |
|---|---|---|---|---|---|
| Ward held at least (s) | 2.8 | 2.0 | 1.6 | 1.4 | `min_ward_seconds` |
| No-ward grace (s) | 2.1 | 1.5 | 1.2 | 1.05 | `no_ward_grace` |
| Escort cooldown (s) | 7.8 | 6.0 | 4.8 | 4.5 | `escort_cooldown` |

Gate `test_difficulty_specialists_b.gd`.

## Implementation

### Scene

`support_ship.tscn` with `support_ship.gd` (`SupportShip`) at the root, configured by the flat `SupportShipConfig` in `support_ship_config.tres`. Nodes: `Projector` (`Sprite2D`, `scale.y` 0 = folded; Godot clamps a zero scale to an epsilon), `Tether` (`Line2D`, `top_level`, drawn in world space, hidden), the `HurtBox`, the `ContactHitBox`, an `EnemyMover` and the `Brain`. No pool, weapon or `StateLight`. Group `enemies`.

- **Contact:** `ContactProfile` mode NONE, `ContactHitBox` closed, `damage` 0.
- **`can_be_repaired()`** is false: a Support Ship is never repairable by another.
- **Shield:** the projected shield is the shared `EnemyShield` (`global/components/enemy_shield.gd`, see [global_combat.md](../../../../docs/architecture/modules/global_combat.md)). It repairs through `BaseEnemy.repair()` and drags through `BaseEnemy.accept_tow()`.
- **Death:** a normal `BaseEnemy` death; points are on [scoring](../../../../docs/game/systems/scoring.md#base-points).

### Brain and phases

`SupportShipBrain`, `Phase { SEEK_WARD, FOLLOW, ESCORT, DISENGAGE, IDLE, NOTICING, RETURNING }`, append-only, with the `enter_phase()` seam. It plays SEEK_WARD, FOLLOW, ESCORT and DISENGAGE, plus the hub idle (Open Space only): IDLE runs the shipped ESCORT profile, which circles `best_candidate()` at `idle_escort_radius` (chosen on IDLE entry and every `idle_host_period`; **no ward or claim is taken**, so the dish stays folded and nothing is refused another support) and flies its ring line (a slow `idle_radius` ring orbit round `patrol_anchor`, default the spawn point) while there is no candidate, or the chosen one is gone, until the next choice; NOTICING = stop and face the player for `notice_time`, then SEEK_WARD; RETURNING = `arrive` at the anchor, then IDLE. `RING` is always the ring line. NOTICING, combat and RETURNING never touch the profile. `AnchorIdle` runs ahead of the phase dispatch on the support-player distance (`perceive_radius` 600, `lose_radius` 1300 > `escort_safe_distance + follow_distance + interpose_distance` = 940). It has no protected phase, so RETURNING interrupts anything, an ESCORT included (the bubble is undone, the ward dropped). `start_engaged` skips the idle (tests; Assault ignores it).

- **Ward choice:** a candidate is a `BaseEnemy` in group `enemies`, not a `SupportShip`, `is_ai_driven()` (brain + mover, not on a route, so never the Bonus Drone or a structure), not answering `accepts_ward()` false (the Carrier, the Space Fortress, the Dreadnought; a Heavy Gunship is a legal ward), alive and not queued, `counts_toward_wave_clear`, `score_value` >= `ward_min_score`, within `ward_search_radius`, in Assault inside `view_rect().grow(ward_view_band)`, and not claimed by another live support (meta `support_claim` = the claimer's instance id). Threat = `score_value × 1 / (1 + d_player / 600) × (1 + (1 − hp_fraction))`. The ward is kept `min_ward_seconds`, then replaced only by a candidate scoring >= `ward_switch_margin` × its own. `_set_ward()` is the only writer of `ward`, the claim and the `tree_exiting` link, and emits `ward_changed(new_ward: Node)` (null when lost).
- **Retarget:** the ward is dropped when it leaves the tree, is killed (queued), is taken onto a route, is beyond `ward_keep_radius` or (Assault) leaves `view.grow(ward_view_band)`; a new one is picked on the next tick. No candidate → SEEK_WARD.
- **SEEK_WARD:** `arrive()` at `follow_distance` from `nearest_ally()` (any live non-support `BaseEnemy`), stopping inside 12 px (`HOLD_TOLERANCE`); with no ally Open Space stands still. In Assault the hold point (or, with no ally, its own position) is clamped into `view.grow(−view_margin)`, and after `no_ward_grace` **spent inside the view** with no ward it DISENGAGEs.
- **FOLLOW:** anchor = `ward + away × follow_distance + away.orthogonal() × follow_lateral × side` (`away` = player→ward, `side` ±1 by rng), clamped into the view in Assault. One request: a spring seek (`arrive` capped at `d_anchor × 2.0`), a sideways jink of `jink_strength` reversing by rng every `jink_period`, and inside `evade_radius` the anchor gives way (fully at 0.8 × `evade_radius`) to `break_contact` at `evade_speed`, with any toward-player component removed. It faces the ward.
- **`is_supporting()`:** a valid ward within `beam_range`; in Assault also the support inside `view.grow(view_band)` and the ward inside `view.grow(ward_view_band)`, so it cannot help from above the camera. Repair and shield are gated on it.
- **DISENGAGE:** Assault only. When the `EngagementBudget` (`engage_seconds`) expires it releases the corridor, raises the mover cap to `exit_speed`, curves to the nearest edge of the projectile world rect and frees itself outside it (the Bomber's exit). It has no telegraphed attack, so nothing defers the exit. Open Space never expires.
- **Repair pulse:** while `is_supporting()`, every `repair_period` of supporting time it calls `ward.repair(round(max_health × repair_fraction))` (never flashes, never above max), clamped to the `repair_budget` left. No pulse when the budget is spent, `LineOfSight` is blocked by an asteroid or a wreck (tether drawn dim) or the ward `can_be_repaired()` is false. Emits `repaired(ward, amount)`; the tether flashes pale green for `REPAIR_FLASH_SECONDS`. Plates are never repaired (`repair()` heals the hull `Health` only).
- **Projection:** supporting unfolds the `Projector` over `projector_unfold_seconds` (`scale.y` 0→1, eased out); once open the brain adds an `EnemyShield` named `ProjectedShield` to the ward (`sustain_mode`, arc `shield_arc_deg` or `assault_shield_arc_deg` in Assault, capacity `shield_capacity`, radius = hull + `SHIELD_RADIUS_MARGIN`), attached to the ward's `HurtBox`; skipped if the slot is taken. It `sustain()`s the shield with the player's position every tick, so the arc turns toward the player at `shield_turn_rate`. The ward owns the shield: when the support dies, is EMP-disabled, goes out of range or view, or switches ward, it lapses after `heartbeat` 0.3 s and frees the slot. The dish folds over `projector_fold_seconds` when it stops supporting; the tether is cyan while projecting.
- **The shield needs a clear line:** a line blocked for more than `shield_sight_grace` (the same ray as the repair pulse) stops the brain creating or sustaining the shield, the escort bubble included; the shield then lapses on its heartbeat (about 0.8 s after the line was lost). A shorter blockage drops nothing. The dish stays open and the tether dim, so a clear line projects a new shield at once. A new ward starts the grace again. A route `ward` cue ignores the line: it is authored.
- **Escort:** in FOLLOW, a ward at or below `escort_hp_ratio` of its HP (and past its per-ward `escort_cooldown`) starts ESCORT. Each tick the support offers `ward.accept_tow(away × escort_tow_ratio × the ward's max speed)`, a nudge on the ward's own mover, refused while the ward boosts or its brain is in a telegraphed phase, and always by a Heavy Gunship; the support then only interposes. It sits on the interpose point `interpose_distance` from the ward toward the player (view-clamped in Assault), without jink or evasion, and the ward's `ProjectedShield` becomes a 360° bubble; the tether is drawn 2.5× thick. Ends at `escort_release_ratio` of the ward's HP, a lost ward, `escort_safe_distance` from the player or `escort_max_seconds`, back to FOLLOW with the shield arc restored; the budget is never deferred by an escort.
- **Suspended:** `on_suspended()` drops the ward, folds the projector and hides the tether. There is no weapon.

### Weapons

None. The projector is its only equipment.

### Route actions

On an Assault route the brain is suspended and its ward filters refuse every route ship (`is_ai_driven()` false), so `support_ship_route_actions.gd` (it declares no class; [enemy routes](../../../../docs/game/systems/enemy_routes.md), [code](../../../../docs/architecture/modules/assault_routes.md#cues-and-route-actions)) wards a **named** partner directly. It accepts two actions:

- `ward(target, seconds)`: `target` is the partner's full spawn name, the `WaveManager.live_spawn()` key, found through `RouteActions.live_spawn()`; `seconds` 0 = `route_ward_seconds`. Refused for a missing or dead name, itself, another support, a hull with no hurtbox or `accepts_ward()` false, or while a ward runs; a cue with no `target` lints clean (L11 checks only a present param) and is refused at runtime. Within `beam_range`: the dish unfolds, the tether shows and, once open, the partner carries a sustained `ProjectedShield` built by `SupportShip.project_shield(ward, arc)` (the root seam the brain's `_make_shield()` also calls; `SupportShip.hull_radius_of()`), never over another absorber. Out of range it lapses on its heartbeat and is re-projected once back. No repair pulse, no escort on a route. It ends after `seconds`, on the partner's death, on `unward()` or `cancel()`.
- `unward()`: ends the ward.

Gate `tests/integration/test_route_actions_heavy.gd`.

### Encounter use

In the Open Space hub the Support Ship is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. The tether, track grace, search, leash and regroup slot are the shared rules of [encounters](../../../../docs/game/systems/encounters.md); with `tether == null` (Assault, any test that builds the brain alone) it behaves as without them. Gates: `tests/integration/test_encounter_lifecycle_brains.gd`, `test_encounter.gd`.

It has no hub export of its own: it takes the Ram Corvette's anchor, in the patrol `ram_support` (see the [Ram Corvette](../ram_corvette/ENEMY.md) and the hub map in [open space](../../../../docs/architecture/modules/open_space.md)). It also joins the dynamic encounters `carrier_escort`, `strike_group` and `convoy`.

| Message | Posts / reads | What the support does |
|---|---|---|
| `ALLY_DAMAGED` (health fraction at most `DAMAGED_WARD_FRACTION`) and `RETREAT` | reads | the direct switch: a sender that passes `is_candidate()` and is not already the ward becomes the ward at once (`_set_ward()`), bypassing `min_ward_seconds` and the `ward_switch_margin`: in the strike group the margin keeps a 60 % fighter (score 35 × closeness) off a bomber (80) for good. One switch per `react_cooldown` of the brain's own clock, whichever type; a claimed or out-of-range sender is no candidate |

Open Space only; with `comms == null` (Assault, a scene-placed support) the brain is bit-identical. `_read_comms()` drains `ALLY_DAMAGED` and `RETREAT` once per tick, in every phase, and **acts only on what it reads in SEEK_WARD or FOLLOW** (combat, outside ESCORT): a message read in ESCORT, DISENGAGE, IDLE, NOTICING or RETURNING is consumed and dropped, so one posted earlier never fires at a later phase's entry.

**The hold.** A damage-switched ward is held: `_update_selection()` is skipped until one repair pulse lands on it (`_tick_repair`) or `damaged_ward_hold` (0 = no hold) has passed, and the hold ends at once when the ward dies, is freed or stops being a candidate. After it the normal rules apply (`min_ward_seconds` is spent, so the margin test decides and the bomber may win back). Why: `_set_ward()` resets `ward_held_for` and `_repair_clock`; a repair needs one `repair_period` of supporting time within `beam_range`, which from 600 px lands at about 2.5–2.8 s, while the margin test returns to a bomber from 2.0 s. Gate `tests/integration/test_support_ship.gd` (the rows on squad reactions).

The idle profile is built lazily by `EnemyBrain.tick_idle_profile()`, reset on IDLE entry and ticked only from `_tick_idle()`. Gate `tests/integration/test_idle_escort.gd` (within `idle_escort_radius` ± 40 of a looping bomber over 30 s, the ring with no candidate, the handover rows).

### Spawning

WaveBuilder method `b.support_ship()`, see [enemy roster](../../../../docs/enemy-roster.md). Level 1's two Support Ships are route spawns of `level_1_layout.tscn`: brain suspended, each warding the first ram of a wave (deep_space's 26.0 s ram pair and planet_approach's 28.0 s ram triple) through a `ward` cue ([assault levels](../../../../docs/architecture/modules/assault_levels.md)). Gates: `test_layout_lint.gd`, `test_level1_layout_play.gd`.

### Tests

`tests/integration/test_support_ship.gd` (structure, config, contact 0 in both harnesses, SEEK_WARD, DISENGAGE, suspend; pulse, budget, range, unrepairable ward, blocked line, projection, lapse (freed, EMP, switch), a real bullet, Ram pairing; ward choice and its filters, switch hysteresis, retarget on free, kill, suspension, range and view, the grace, follow, jink, evasion, facing and the Assault view clamp, dual-mode; the shield behind a wreck, real rays) plus the roster rows in `test_enemy_contact_damage.gd`, `test_contact_hitbox_geometry.gd`, `test_enemy_hurtbox_geometry.gd`, `test_base_enemy.gd` and a case in `test_enemy_dual_mode.gd`.

What the `test_support_ship.gd` rows hold, controls included:

- **Shell:** one r 34 circle shared by body, hurtbox and contact box; a folded `Projector` and a hidden world-space `Tether`; every config field; a `ContactProfile` in mode NONE that deals 0 on touch (control: an opened box does hurt); `can_be_repaired()` false; `follow_distance` held from the nearest live ally, never another support.
- **Ward choice:** a Bomber over a Fighter, a hurt Fighter near the player wins; never a support, a route ship, a claimed ward, a lone swarm drone, a non-combatant or a Bonus Drone; the 890 / 910 px search edge.
- **Switching:** never at 1.2×, at 1.4× only after `min_ward_seconds`; a new ward on the tick after the old one is freed, killed or route-driven; the Assault grace counts from entering the view.
- **Movement:** the soft anchor; the jink (control: none); evasion of a 200 px/s stub over four seeds (control: `evade_speed` 0 is caught); the Assault view clamp, with `is_supporting()` read on the frame the camera `offset` pans.

Also `test_route_actions_heavy.gd`, `test_idle_escort.gd`, `test_difficulty_specialists_b.gd`, `test_mode_compatibility.gd`.

### Files

```text
support_ship/
├── ENEMY.md
├── support_ship.tscn
├── support_ship.gd               SupportShip: config, can_be_repaired() false, projector / tether drivers
├── support_ship_brain.gd         SupportShipBrain
├── support_ship_route_actions.gd the `ward` and `unward` cues (declares no class)
└── support_ship_config.gd / .tres
```

# Mine Layer — area-denial minelayer

**Status:** Implemented

The Mine Layer is a slow, easy-to-hit ship that flies sideways across your path and lays a line of mines from its stern; its threat is what it leaves behind. Remember where the unsafe regions are and keep out of them, and do not chase it: it drops a mine on whoever follows it too closely.

**Concepts:** [mines](../../projectiles/enemy_ordnance/mines/MINES.md) · [bombs](../../projectiles/enemy_ordnance/BOMBS.md) · [minefield](../../hazards/minefield/HAZARD.md) · [encounters](../../../../docs/game/systems/encounters.md) · [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) · [enemy routes](../../../../docs/game/systems/enemy_routes.md) · [squads](../../../../docs/game/systems/squads.md) · [difficulty](../../../../docs/game/systems/difficulty.md) · [attack warnings](../../../../docs/game/systems/attack_warnings.md) · [hazards](../../../../docs/game/systems/hazards.md) · [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md) · [scoring](../../../../docs/game/systems/scoring.md#base-points)

**On this page:** [Design](#design) · [Design checklist](#design-checklist) · [Variants](#variants) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Behaviour

The Mine Layer works in passes. It picks a line across the player's path, flies a run-in to its start, lays one line of mines along it and then breaks away. In the hub it circles at a distance and tries again; in a mission it makes one pass and leaves.

- **The player frame.** It reads which way you are flying from your smoothed velocity. While you move, the line is drawn across your heading. While you stand still, it fixes your position at the start of the approach and keeps that frame until the plan is frozen, so the run-in point does not move under it.
- **The line.** One line is a row of mines evenly spaced along a straight axis, each pushed sideways toward you, either in a zigzag or in one smooth bow; each pass draws one of the two at random. The kinds of mine are drawn from fixed weights, with at most one homing mine a pass. The path goes from the line's start through the mines to its end, and the run-in point lies beyond the start.
- **Where the line goes (Open Space).** If you are moving and the Mine Layer can get ahead of you, it leads: the line is placed ahead of where you will be when it arrives. If you are standing, or it cannot get ahead, it fences: the line is placed in front of you, between you and the ship. A new line keeps clear of every earlier line that still has a live mine; the plan freezes close to the run-in point and is never changed after that, even if you reverse.
- **Where the line goes (Assault).** There is no scan: the line is horizontal, a little above you, and is pushed into the corridor, so every mine lands inside the view.
- **Approach.** It flies to the run-in point at full speed, then runs in along the line at its laying speed. Laying begins on the tick the ship crosses the line's start. In Open Space an approach that stays unfrozen too long takes the fence form, and a run-in point it cannot reach is given up for a new approach after a wait.
- **Laying.** It cannot be towed and its light is red; the light shows yellow just before each drop. It flies the line by pure pursuit, so an older line's mines do not push it off it. Each mine is ejected from the stern hatch so that it comes to rest on its planned point. What is not laid by the end is dropped there. In Open Space a point too close to another live mine is skipped.
- **Break off and reposition (Open Space).** After laying it flies away from you and off the far end of the fresh line for a moment, then circles you at a distance for a few seconds before the next approach. A line therefore ends well before the next one starts.
- **At most so many mines.** Only a fixed number of its mines are live at a time; the next drop retires the oldest, which fades with no blast. In Open Space its mines never fizzle by themselves, so an area you come back to is still dangerous. In Assault they are gone after a few seconds.
- **The tail drop.** In any phase but laying, a player close behind the stern, in a narrow rear cone, gets a proximity mine dropped at the hatch, at most every few seconds; the first one is immediate. Chasing it is punished.
- **Disengage (Assault).** After its one pass, or when its time runs out (a pass in progress is finished first), it releases the corridor and leaves along the line's axis at a higher speed; with no pass laid, along its heading on entry.
- **Hub idle (Open Space).** Before it notices you, it flies a slow figure-eight round its post and never lays or tail-drops. On noticing you it blinks its light, faces you and goes to the reposition wait, not straight to a pass, so a layer that idled for a long time does not lay the instant it sees you. When you leave far enough it goes home. A pass in progress is never interrupted: the return is retried until the line is finished. The shared rules are on [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md#open-space).

### Telegraphs

The light turns yellow a moment before each mine is dropped and is red while it lays. The hatch over the stern rack opens while it lays and closes otherwise, and a faint dark red wake trails the stern during laying, fading afterwards. The colours are on [attack warnings](../../../../docs/game/systems/attack_warnings.md#colours). Each mine then has its own warning: see [mines](../../projectiles/enemy_ordnance/mines/MINES.md). An open space attack can start outside the view with no warning.

### Counterplay

Leave the lines it draws: the mines are visible and enemies steer round them too. Do not fly behind it. A boost away in the hub makes it re-plan a lead line toward your new course, so a boost is not free. Shoot the mines you must cross: a shot defuses all but a chain mine, which blows. Its hull has no armour and is easy to hit, and killing it stops new lines, but what it laid stays.

### Assault and Open Space

- **Open Space:** it patrols the hub, notices you, lays lines and repositions between them, and goes home when you are far enough away. Where its post stands is on the [hub map](../../../../docs/architecture/modules/open_space.md#patrols); its encounter rules are on [encounters](../../../../docs/game/systems/encounters.md#patrols).
- **Assault:** it makes one pass, every mine clamped inside the view, and then leaves. A mission's Mine Layer flies a drawn route and lays only on cues ([enemy routes](../../../../docs/game/systems/enemy_routes.md)).

### Squad messages

A group posts and reads messages through [squads](../../../../docs/game/systems/squads.md). When you boost away, a Mine Layer that is waiting for its next pass, or approaching on a fence line that has not started its run-in, re-plans a lead line for the now-moving player. A boost that arrives while it lays is dropped, so it never ends the next wait early. When it breaks off it posts a reposition message.

### Difficulty

The level changes how long it waits between passes, how often it tail-drops, how far ahead of a moving player it aims and how long it tries one approach before it falls back to the fence. The mine timings, kinds, counts and live caps, and so the mine pools, are the same at every level. A route Mine Layer plays as Normal. The shared rule is on [difficulty](../../../../docs/game/systems/difficulty.md).

> Hull and wreck: it has no armour and no weak point; it leaves a medium wreck now and then ([wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md)); enemies avoid hazards as set under Stats ([hazards](../../../../docs/game/systems/hazards.md#how-enemies-avoid-hazards)).

## Design checklist

**Combat verb:** Can you remember where it is unsafe?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A wide shield-shaped hull with a full-width rear rack, drawn 63 × 88 (class 80–112, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | Lays ahead of the player (`ahead_distance` 260), orbits at `standoff_range` 600 between lines. |
| 3 | Movement signature? | Flies sideways across the player's path in a zigzag or arc (`lay_speed` 170). |
| 4 | How does it attack? | `mines_per_pass` 6 a line; `collision_damage` 25 on contact; each mine's blast comes from its own scene (`test_enemy_mines.gd`). |
| 5 | Player approaches from behind? | A rear 60° cone within `tail_range` 280 drops a tail mine (`tail_drop_cooldown` 2.5, `test_mine_layer.gd`). |
| 6 | Player boosts away? | In the hub a boost re-plans a lead line (`test_ordnance_reactions.gd`); mines it laid stay. |
| 7 | Fights off-screen? | Open Space: yes, by distance alone, no camera. Assault: one pass, every mine clamped inside `view_rect()` (`view_margin` 64). |
| 8 | Retreat or reposition? | BREAK_OFF after each line (`break_seconds` 1.2), then REPOSITION; DISENGAGE after one pass in Assault (`test_assault_lays_one_pass_then_leaves_sideways` in `test_mine_layer.gd`). |
| 9 | Distinct telegraph? | Yellow before each drop, red while laying; the `Hatch` node opens over `hatch_seconds` 0.25 (`test_the_hatch_eases_over_a_quarter_second` in `test_mine_layer.gd`). |
| 10 | Does killing it change the encounter? | No more mines; the ones laid persist until triggered (Open Space) or 9 s (`assault_mine_life`). |
| 11 | Works in Open Space without camera coordinates? | Yes: a player frame from `TargetInfo` (`test_open_space_cold_start_begins_idle_and_assault_starts_in_combat` in `test_mine_layer.gd`). |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: the brain's corridor line; on a route a `lay` cue (`test_route_actions_ordnance.gd`). |
| 13 | Does its sprite communicate its state? | Yes: the `Hatch` sprite and the `MineWake` trail show laying. It smokes from 35 % health (`LowHealthSmoke`, `test_base_enemy.gd`). |
| 14 | Armour, shields, weak points? | None: `max_health` 140, one circle of r 40 (`test_the_body_hurtbox_and_contact_box_are_one_circle_of_radius_40` in `test_mine_layer.gd`). |
| 15 | Works alone? | Yes: the minefield is the threat and needs no ally (`test_a_standing_player_gets_a_fence_plan_frozen_from_a_latched_frame` in `test_mine_layer.gd`). |
| 16 | Better combined with? | A Sniper that shoots into the space it closes: the `sniper_ambush` encounter (`test_encounter_dynamic.gd`). |
| 17 | Deterministic tests? | `test_mine_layer.gd`, `test_route_actions_ordnance.gd`, `test_enemy_mines.gd`, `test_mode_compatibility.gd`. |

**Known gaps:** its mines outlive it by design (accepted). An attack can start outside the view with no warning (accepted: no off-screen marker exists).

## Variants

None. The mines it lays are variants of the mine family: [mines](../../projectiles/enemy_ordnance/mines/MINES.md).

## Stats

| Property | Value | Setting |
|---|---|---|
| Health | 140 (the `.tscn` Health node is overwritten in `_ready()`) | `max_health` in `mine_layer_config.tres` |
| Contact damage | 25 | `collision_damage` in `mine_layer_config.tres`; `ContactHitBox.damage` in `mine_layer.tscn`; mines deal their own blast |
| Body | one circle, radius 40, shared by the body, `HurtBox` and `ContactHitBox` | `mine_layer.tscn` `CircleShape2D` |
| Sprite | `mine_layer.png`, 96 × 96, strict top-down, nose-down, no rotation: a wide shield-shaped dark hull, red edge stripe, a full-width rear mine rack; `mine_layer_hatch.png` over the rack | `mine_layer.tscn` (`Sprite2D`, `Hatch`); `sprite_forward_angle` is the default `PI/2` |
| Threat cost | 5 | `threat_cost` in `mine_layer_config.tres` |
| Hazard avoidance / margin / resistance | 0.8 / 24 / 0.2 | `hazard_avoidance`, `hazard_margin`, `hazard_resistance` in `mine_layer_config.tres` |
| Wreck chance / size / explosive chance | 0.35 / 1 (medium) / 0 | `wreck_chance`, `wreck_size`, `explosive_wreck_chance` in `mine_layer_config.tres` |
| Speed, acceleration, turn rate | 240, 420, 2.4 rad/s | `max_speed`, `acceleration`, `max_turn_rate` |
| Laying speed, exit speed | 170, 300 | `lay_speed`, `exit_speed` |
| Player velocity average, frame speed | time constant 0.5 s; moving from 60 px/s | `velocity_smoothing`, `frame_speed` |
| Line | length 600; 6 mines, 100 px apart (mines on −250 … +250 of the axis); run-in 150 px beyond the start | `pass_length`, `mines_per_pass`, `mine_step`, `run_in` |
| Line shape | zigzag ±35 px (chords 122.1 px) or a bow 110 px deep; the bow is drawn with chance 0.5 | `zigzag_amplitude`, `arc_depth`, `arc_chance` |
| Mine mix | proximity 0.5, chain 0.2, pulse 0.15, homing 0.15, drifting 0, EMP 0 (at most one homing a pass) | `w_proximity`, `w_chain`, `w_pulse`, `w_homing`, `w_drifting`, `w_emp` |
| Line placement (Open Space) | lead: ahead 260, horizon 3 s, scan up to 6 s; fence: 320 in front of the player | `ahead_distance`, `lead_horizon`, `lead_scan_cap`, `fence_distance` |
| Line placement (Assault) | 220 above the player, kept inside the view rect shrunk by 64 + 110 | `assault_ahead`, `view_margin` |
| Freeze, spread | plan frozen within 200 px of the run-in point; a new line keeps 380 px from every earlier live line | `commit_distance`, `min_pass_separation` |
| Approach | run-in begins within 60 px of the run-in point; Open Space fence fallback after 6 s | `path_lookahead`, `approach_max_seconds` |
| Break off | 260 px/s for 1.2 s | `break_speed`, `break_seconds` |
| Reposition | orbit at 600 px for 5–7 s | `standoff_range`, `pass_period_min`, `pass_period_max` |
| Live mines | 18 (Assault 8) | `max_live_mines`, `assault_max_live_mines` |
| Mine drop | arms after 0.5 s; ejected over 0.3 s | `mine_arm_delay`, `mine_eject_time` |
| Mine life | Assault 9.0 s; Open Space 0 (never fizzles) with a backstop of 240 s | `assault_mine_life`, `open_space_mine_life`, `open_space_mine_backstop` |
| Tail drop | within 280 px of the hatch, rear cone 60°, at most every 2.5 s | `tail_range`, `tail_cone_deg`, `tail_drop_cooldown` |
| Engagement (Assault) | 9 s before it disengages | `engage_seconds` |
| Hub patrol | notices you inside 650 px; loses you beyond 1500 px; notice time 0.35 s | `perceive_radius`, `lose_radius`, `notice_time` |
| Idle | figure-eight of half-width 160 at 0.5 rad/s, capped at `max_speed` | `idle_radius`, `idle_speed`, `idle_profile` in `mine_layer_config.tres` (2 = FIGURE_EIGHT; the script default is RING) |
| Hatch | at local (0, −34) over the rack, scaled (0.92, 0.55); eases open and shut over 0.25 s | `Hatch` in `mine_layer.tscn`; `hatch_seconds` |
| Wake | fades over 2.5 s | `wake_fade` |
| Pools | proximity 20, chain 6, pulse 5, homing 5 | `pool_size` of `ProximityPool`, `ChainPool`, `PulsePool`, `HomingPool` in `mine_layer.tscn` |
| Eject lead | 18 px past a mine's rest point before it drops | `mine_eject_speed` (120) × `mine_eject_time` × 0.5 |

Difficulty values (`MineLayerConfig.DIFFICULTY_LEVERS`; judgement numbers, not play-tested):

| Property | Easy | Normal | Hard | Very Hard | Setting |
|---|---|---|---|---|---|
| Wait between lines (s) | 6.5–9.1 | 5.0–7.0 | 4.0–5.6 | 3.75–5.25 | `pass_period_min`, `pass_period_max` |
| Tail drop cooldown (s) | 3.25 | 2.5 | 2.0 | 1.875 | `tail_drop_cooldown` |
| Lead horizon (s) | 1.8 | 3.0 | 3.6 | 3.6 | `lead_horizon` |
| Unfrozen approach limit (s) | 8.4 | 6.0 | 4.8 | 4.2 | `approach_max_seconds` |

At the shipped pass numbers the line's own lead time is about 2.26 s, so `lead_horizon` binds on Easy only. The registry rule `mine_layer_lead_cycle` holds at all four levels: `lose_radius` clears the lead form's farthest point.

## Implementation

### Scene

`mine_layer.tscn`, root script `MineLayer` (`mine_layer.gd`, extends `BaseEnemy`), config `mine_layer_config.tres` (a flat `MineLayerConfig`). Children: `Sprite2D`, `Hatch`, the body, `HurtBox` and `ContactHitBox` sharing one circle, `Health`, `EnemyMover`, `Brain`, `StateLight`, `Dispenser` (local (0, −38), the stern) and four pools. `MineLayer._ready()` joins group `enemies` (`BaseEnemy` does not; placed `ALL` mines look for that group). The script defines no `_physics_process`: `BaseEnemy`'s shared brain and mover tick drives it.

`MineLayer.set_hatch_open(0..1)` sets the `Hatch` `scale.y` to `closed × max(1 − open, 0.001)` (a zero scale is not a valid transform, so tests compare with a tolerance); `hatch_open()` reads the value back. The brain eases it toward 1 during LAY and toward 0 otherwise over `hatch_seconds` (`_ease_hatch()`, at the end of every `tick()`). A route layer opens it while a `lay` cue runs.

`MineWake` (`mine_wake.gd`, a code-built `Line2D`, no texture) is added to the layer's parent container when LAY starts (`brain.wake`). It appends the Dispenser's global position every 12 px (several points when one tick covers more, so a 24 px stretch always has two), width 3, dark red to transparent, alpha 0.45. Leaving LAY calls `finish()`; it then fades `modulate.a` over `wake_fade` on its own clock and frees itself (`RailTrail`'s precedent: no `Timer`, no `create_timer`). It outlives a dead layer: a freed Dispenser ends the following by itself.

### Brain and phases

`MineLayerBrain` (`Phase { APPROACH, LAY, BREAK_OFF, REPOSITION, DISENGAGE, IDLE, NOTICING, RETURNING }`, append-only, `enter_phase()` seam, `start_engaged` seam). It flies **sideways across** the player's path laying one line of `mines_per_pass` mines a pass.

- **Player frame.** P = the player, v̄ = its velocity smoothed over `velocity_smoothing` (the Bomber's EMA). Moving when |v̄| ≥ `frame_speed`: f = v̄/|v̄|, read every tick. Standing: f is **latched** to P → layer at APPROACH start (and on every moving → standing switch) and kept until the plan freezes, so the run-in point is a fixed point. The axis u = f.orthogonal() × sign, the sign latched with the frame so the start S is on the layer's side (tie: the side its velocity points to; at rest +1).
- **The line.** Centre C; S = C − u·300, E = C + u·300 (`pass_length` 600); mines on axis coordinates −250 … +250 (`mine_step` 100), offset along the normal toward P: ZIGZAG ±`zigzag_amplitude` or ARC `4·arc_depth·t(1 − t)`, drawn per pass by `arc_chance`. Variants per mine from the flat `w_*` weights, at most one HOMING a pass. Path = S → mines → E. Run-in point R = S − u·`run_in`.
- **Where C goes (Open Space).** *Lead* (moving player it can get ahead of): the Bomber's earliest-feasible arrival scan (0.1 s steps up to `lead_scan_cap`, 5 bisections); C = P + v̄·(T + run_in/lay_speed + min(c, `lead_horizon`)) + f·`ahead_distance`; `flight_time()` adds the spin-up from the layer's current speed. *Fence* (standing player, or no feasible arrival = the fence fallback, frozen at once): C = P + f·`fence_distance`, between the player and the layer. Spread: a new C keeps `min_pass_separation` from every earlier pass that still has a live mine — fence by rotating C about P (+θ, −θ, +2θ, −2θ, turning f and u with it), lead by shifting C 390 px further along the heading; no legal candidate → the first one (`spread_fallbacks` + 1). The plan freezes within `commit_distance` of R and is never re-planned (a reversing player does not move it). A lead plan that loses feasibility before the freeze is frozen as it stands.
- **Assault ("clamped to the corridor").** No scan: a horizontal axis (S on the layer's side), C = (P.x, P.y − `assault_ahead`), clamped into `view_rect().grow(−(view_margin + 110))`, so every mine lands inside `view_rect().grow(−64)`.
- **APPROACH** seeks R at `max_speed`; within `path_lookahead` of R it runs in along R → S at `lay_speed`; **LAY starts on the tick the centre's projection on u crosses S** (< 0 to ≥ 0). Open Space backstops: an APPROACH unfrozen after `approach_max_seconds` takes the fence fallback; a frozen R the layer cannot reach (held off by an older line) is abandoned to REPOSITION (`abandoned_passes`; 6 s near R without a run-in, 12 s never near, 20 s in the run-in).
- **LAY** (committed, `accepts_tow()` false, StateLight ARMED, CHARGING 0.3 s before each drop): pure pursuit 60 px ahead on the path at `lay_speed`, driven through an acceleration-limited `mover.boost()` each tick, so an older line's mines do not push it off the line. Mine k drops once the Dispenser has passed its point by the eject lead (`mine_eject_speed` × `mine_eject_time` × 0.5, 18 px) and ejects back onto it; what is left drops at the end; stall guard `path_length × 1.2 / lay_speed + 0.5` s. Open Space no-stacking: a rest point within `trigger_radius + 40` of another live mine is skipped.
- **BREAK_OFF** (Open Space): `break_contact` away from the player and off the far end of the fresh line at `break_speed` for `break_seconds`; it posts a REPOSITION message. **REPOSITION**: orbits the player at `standoff_range` for `pass_period_min..max`, then the next APPROACH. So a line ends ≥ 6.2 s before the next starts, one line every ≈ 10–14 s.
- **Live cap:** at most `max_live_mines` (Assault `assault_max_live_mines`) of this layer's mines are live; the next drop `retire()`s the oldest (a fade, no blast). In Open Space its mines never fizzle (backstop `open_space_mine_backstop`).
- **Tail drop:** in any engaged phase but LAY, a player within `tail_range` of the Dispenser in the rear `tail_cone_deg` cone gets a PROXIMITY mine at the Dispenser (no eject), at most every `tail_drop_cooldown`; the first one is immediate.
- **DISENGAGE** (Assault: after its one pass, or when `engage_seconds` runs out; an expiry mid-LAY waits for the LAY to finish): `mover.release_constraint()` and `mover.max_speed = exit_speed`, as the Bomber does, so the corridor never holds an exiting layer in. After a pass it leaves along the line's axis (off the far end); with no pass laid, along its heading on entry. Freed outside the world rect.
- **Hub idle (Open Space only).** `AnchorIdle` runs ahead of the phase dispatch (as the Bomber's): `patrol_anchor` (default the spawn), `idle_phase_offset` from `rng`, `perceive_radius` · `lose_radius` · `notice_time` · `idle_radius` · `idle_speed`. **IDLE** is a slow figure-eight round the anchor and never lays or tail-drops; **NOTICING** blinks the light, faces the player for `notice_time`, then goes to **REPOSITION** (not straight to APPROACH), whose wait is drawn afresh from `pass_period_min..max`; **RETURNING** `arrive`s home (within `idle_radius`) and reaches IDLE. A **LAY is never interrupted** (the return is retried every tick, so a line already begun is finished first), nor a DISENGAGE. `start_engaged` and Assault (`EngagementBudget.active`) build no `AnchorIdle`; `on_suspended()` drops it. `lose_radius` clears the layer's own cycle (600 + 260 × 1.2 + 300 + 150 = 1362) and the lead form's farthest point against a 220 px/s player (1415.8); a faster player is let go on purpose.
- **Idle profile.** The shipped `mine_layer_config.tres` sets **FIGURE_EIGHT**: a 1 : 2 lissajous of half-width `idle_radius` about `patrol_anchor`, capped at `max_speed`; it never lays while idle. The profile mechanism is the shared one of `EnemyBrain.tick_idle_profile()` ([global_enemy_ai.md](../../../../docs/architecture/modules/global_enemy_ai.md)); the profile is built on the first IDLE tick and ticked only from `_tick_idle()`. Reach is the ring's: within `idle_radius` + 30 px.
- **Test seams:** `pass_centre` / `pass_start` / `pass_end` / `pass_run_in_point` / `pass_axis` / `pass_normal` / `pass_shape` / `pass_form` (`&"lead"`, `&"fence"`, `&"assault"`), `plan_frozen`, `frame_f`, `arrival_time`, `planned_rest_points`, `planned_variants`, `drops_this_pass`, `skipped_this_pass`, `passes_started`, `tail_drops`, `run_in_active`, `spread_fallbacks`, `fence_fallbacks`, `abandoned_passes`, `pass_spread_fallback`; `plan_pass(p, v_bar, earlier)`, `freeze_plan()`, `flight_time(point)`, `lead_run_in_point(p, v_bar, t)`, `lay_mine(variant, rest)`, `live_mine_count()`, `live_pass_centres()`, `smoothed_velocity()`, `path_points()`; `signal mine_dropped(mine: EnemyMine)` for every drop; `patrol_anchor`, `anchor_idle`, `idle_phase_offset`.

### Weapons

One root `BulletPool` per variant with a weight above 0: `ProximityPool` (`max_live_mines + 2` = 20), `ChainPool` 6, `PulsePool` 5, `HomingPool` 5; `DriftingPool` and `EmpPool` only if `w_drifting` / `w_emp` are raised. Each is `persist_after_owner_death`, so mines laid before the layer dies outlive it. Sizes equal `EnemyMineScenes.pool_size_for(variant, config)` (gated).

`MineLayer.drop_mine(variant, rest_point) -> EnemyMine`: acquires at the `Dispenser` and falls back to PROXIMITY when the pool is absent or exhausted. It sets **only** `arm_delay` (`mine_arm_delay`), `eject_time` (`mine_eject_time`) and the life: Assault `assault_mine_life`; Open Space `open_space_mine_life` (never fizzles) with a `ProjectileLifetime` backstop of `open_space_mine_backstop`. Trigger, warning and blast numbers are the variant scene's (a pulse mine keeps its blast of 8). The launch speed does not come from `mine_eject_speed`: `drop_mine()` works it out from the distance as `2d / (eject_time − one tick)`, so the mine comes to rest on the point (within 4 px). What a mine is, its contract and its numbers: [mines](../../projectiles/enemy_ordnance/mines/MINES.md), which share the [bomb](../../projectiles/enemy_ordnance/BOMBS.md) base.

### Route actions

A route layer (`RouteFollower`) is suspended and lays only on a cue ([enemy routes](../../../../docs/game/systems/enemy_routes.md)), through `mine_layer_route_actions.gd` (declares no class) and `MineLayer.drop_mine()`. Actions: **lay**.

- `lay(variant PROXIMITY | CHAIN | PULSE | HOMING, count 0 = mines_per_pass 6, interval 0 = mine_step / lay_speed)`: mine k at cue + k × interval, resting on the dispenser where it was dropped (a HOMING mine then creeps as its scene says), with the Assault life. EMP and DRIFTING are refused.
- **Pool fallback:** `drop_mine()` takes a PROXIMITY mine when the variant's pool is dry (Pulse / Homing 5, Chain 6), so a default 6-mine `lay(PULSE)` gives 5 PULSE then 1 PROXIMITY, the same every run.
- The hatch eases open over `hatch_seconds` while it lays and closed after (snapped shut on cancel); light ARMED while it lays. The brain's live-mine cap is not applied. Nothing leaves with the hull outside the shake-free view.
- `ordnance_tail` 9.45 s (`EnemyMineScenes.tail_of()`, the worst variant: Assault life 9 + the mine warning + the longest chain delay; the inputs are on [mines](../../projectiles/enemy_ordnance/mines/MINES.md)). Each action's parameters and durations are in `describe()` ([code](../../../../docs/architecture/modules/assault_routes.md#cues-and-route-actions)).
- Authoring: a moving action (a bomber, a mine layer) hangs on a hold-0 stop ([assault_levels.md](../../../../docs/architecture/modules/assault_levels.md)). Gate `tests/integration/test_route_actions_ordnance.gd`.

### Encounter use

In the Open Space hub the Mine Layer is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. The tether, track grace, search, leash and regroup slot are the shared rules of [encounters](../../../../docs/game/systems/encounters.md); with `tether == null` (Assault, any test that builds the brain alone) the brain behaves as without them. The patrol `mine_layer` posts at 2600 px and −22.5° from the hub centre (sight 650 / 1500, leash 2300, threat 5): [encounters](../../../../docs/game/systems/encounters.md#patrols) and the hub map in [open_space.md](../../../../docs/architecture/modules/open_space.md#patrols). It is draw 15 of the hub's seeds (earlier seeds unchanged); its mines land in `EnemyContainer`. A placed RING [minefield](../../hazards/minefield/HAZARD.md) at (3300, 560) sits beside the battleground so the player can lure enemies into it.

Squad messages ([squads](../../../../docs/game/systems/squads.md)), Open Space only; with `comms == null` the brain is bit-identical. `_read_comms()` drains the inbox every tick in every phase and acts on a `PLAYER_BOOSTING` only in **REPOSITION** (`enter_phase(APPROACH)` at once, so the planner gives the now-moving player its LEAD line) and in **APPROACH** with a frozen FENCE plan and no run-in started (`plan_frozen` cleared, the frame un-latched, the approach clocks reset: the planner re-plans for the moving player). Never in LAY (or BREAK_OFF, DISENGAGE, calm): read there it is dropped, so a boost posted in LAY never ends the next REPOSITION early. No new pass form is added. It posts REPOSITION at BREAK_OFF. Gate: `tests/integration/test_ordnance_reactions.gd`.

### Spawning

Spawn with `b.mine_layer().at(x, y)` ([enemy roster](../../../../docs/enemy-roster.md)). No Mine Layer (or anything else dropping persistent mines) goes in an `ENEMIES_CLEARED` section: its mines outlive it ([assault_levels.md](../../../../docs/architecture/modules/assault_levels.md)).

- **Level 1:** two route spawns of `level_1_layout.tscn` (DeepSpace's 16.0 s wave and PlanetApproach's 47.0 s wave): brain suspended, mines laid on `lay` cues. Neither sits in an `ENEMIES_CLEARED` section. Gates: `tests/integration/test_layout_lint.gd` and `test_level1_layout_play.gd`.
- **Hub:** one Mine Layer patrols `SectorHub` (anchor ≈ (2402, −995)); the clearances to the minefield (field to Mine Layer group 585.6 px, to the Gatling group 775.1 px) are printed by `test_sector_hub_patrol.gd`.

### Tests

- `tests/integration/test_mine_layer.gd`: the shell rows; the passes (geometry, the lead / fence / fallback / guard / spread planner rows, the run-in crossing, LAY on its path for aligned, perpendicular and older-line arrivals, two seeded 60 s Open Space scenarios (gradual passes, clear of older lines), the live cap, Assault's one pass and its budget deferral, the tail drop); the hull's opacity, the hatch closed outside LAY / open in it / eased over 0.25 s, the wake's spacing, path offset, fade and self-free in both modes; the idle radii inequalities, frame-0 IDLE, NOTICING, RETURNING (and not during LAY), the persistence scenario, Assault's expiry.
- The Mine Layer is in the rosters of `test_enemy_contact_damage.gd`, `test_contact_hitbox_geometry.gd`, `test_enemy_hurtbox_geometry.gd` and `test_wreck.gd` (`_SHIP_SCENES`); `test_config_instance_isolation.gd` finds it by its directory sweep; `test_enemy_dual_mode.gd` has the APPROACH case (it closes on its run-in point).
- `tests/integration/test_enemy_mines.gd`, `test_route_actions_ordnance.gd`, `test_ordnance_reactions.gd`, `test_encounter_lifecycle_brains.gd`, `test_encounter.gd`: the mines, the `lay` cue, the boost reaction and the encounter lifecycle.
- `tests/integration/test_idle_profile_families.gd`: the kind from the shipped config, 60 s reach, the handover rows from two profile moments, the snapping negative control.
- `tests/integration/test_difficulty_specialists_b.gd`: the difficulty maps.
- `tests/integration/test_sector_hub_patrol.gd`: the patrol group, seed draw 15, the clearance sweep including the field.

### Files

```text
mine_layer/
├── ENEMY.md                     ← this file
├── mine_layer.tscn
├── mine_layer.gd                MineLayer: drop_mine(), the hatch
├── mine_layer_brain.gd          MineLayerBrain: passes, phases, idle
├── mine_layer_route_actions.gd  the `lay` cue (declares no class)
├── mine_wake.gd                 MineWake: the trail behind the stern
└── mine_layer_config.gd / .tres
```

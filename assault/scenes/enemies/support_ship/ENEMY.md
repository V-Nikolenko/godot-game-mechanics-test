# Support Ship — unarmed healer / shield projector

**Role:** Shadows the most dangerous ally, repairs it, shields its player-facing side, and drags it away when it is badly hurt.
**Fantasy / threat:** A fragile, evasive hull with a dish projector. It deals no damage itself; it makes the enemies around it harder to kill, so the player has to decide whether to chase it.

> **Build state (Phase 5, complete).** Shell (t10), ward and Assault clamp (t11), repair pulse and projected shield (t12),
> emergency escort (t13), art (t14), hub idle (t15), hub placement (t16) and level 1 placement (t17) are all built.
> Plan: `docs/plans/cmufs7elw001pnm2xr3b6fteb/3-plan.md` §2.11–§2.15. As built: `docs/epics-done/cmufs7elw001pnm2xr3b6fteb/REPORT.md`
> and the "Phase 5 - as built" section of `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md`. The shield it projects is the shared
> `EnemyShield` (`global/components/enemy_shield.gd`, see `docs/architecture/modules/global_combat.md`); it repairs through
> `BaseEnemy.repair()` and drags through `BaseEnemy.accept_tow()`.

---

## Stats

| Property | Value |
|---|---|
| HP | 55 (`support_ship_config.tres`; the `.tscn` Health node is overwritten in `_ready()`) |
| Damage | none: `ContactProfile` mode NONE, `ContactHitBox` closed and `damage` 0 |
| Speed | `max_speed` 270, `acceleration` 700, `max_turn_rate` 4.0 |
| Body | one `CircleShape2D` r 34 shared by the body, `HurtBox` and `ContactHitBox` |
| Sprite | `support_ship.png` (88 x 88, nose-down slim hull with a ring emitter mount); `Projector` uses `support_projector.png` (48 x 40 dish, `offset` (0, 20) so its origin is the base and `scale.y` 0 to 1 opens it forward from (0, 6)); `sprite_forward_angle = PI / 2`; steel-blue edge light on the outline (`scripts/rim-sprite.sh`, Phase 17) so it reads against space |
| Scene / config | `support_ship.tscn` / `support_ship_config.tres` (flat `SupportShipConfig`) |
| Score | 60 |

---

## Behaviour

- **Brain:** `SupportShipBrain` (`Phase { SEEK_WARD, FOLLOW, ESCORT, DISENGAGE, IDLE, NOTICING, RETURNING }`, append-only; `enter_phase()` seam).
  It plays SEEK_WARD, FOLLOW, ESCORT and DISENGAGE, plus the hub idle (t15, Open Space only): IDLE = a slow `idle_radius` ring orbit round `patrol_anchor` (default: the spawn point) with no ward and the dish folded; NOTICING = stop and face the player for `notice_time`, then SEEK_WARD; RETURNING = `arrive` at the anchor, then IDLE. `AnchorIdle` runs ahead of the phase dispatch on the support-player distance (`perceive_radius` 600, `lose_radius` 1300 > `escort_safe_distance + follow_distance + interpose_distance` = 940). It has no protected phase, so RETURNING interrupts anything, an ESCORT included (the bubble is undone, the ward dropped). `start_engaged` skips the idle (tests; Assault ignores it).
- **Ward choice (t11):** a candidate is a `BaseEnemy` in group `enemies`, not a `SupportShip`, `is_ai_driven()` (brain + mover,
  not on a route — so never the Bonus Drone or a structure), not answering `accepts_ward()` false (the Carrier, the Space Fortress, the
  Dreadnought; a Heavy Gunship is a legal ward), alive and not queued, `counts_toward_wave_clear`, `score_value`
  >= `ward_min_score` 20 (so never a Swarm Drone), within `ward_search_radius` 900, in Assault inside
  `view_rect().grow(ward_view_band 120)`, and not claimed by another live support (meta `support_claim` = the claimer's instance
  id). Threat = `score_value × 1 / (1 + d_player / 600) × (1 + (1 − hp_fraction))`. The ward is kept `min_ward_seconds` 2.0, then
  replaced only by a candidate scoring >= 1.3 × its own. `_set_ward()` is the only writer of `ward`, the claim and the
  `tree_exiting` link, and emits `ward_changed(new_ward: Node)` (null when lost).
- **Retarget (t11):** the ward is dropped when it leaves the tree, is killed (queued), is taken onto a route, is beyond `ward_keep_radius`
  1100 or (Assault) leaves `view.grow(120)`; a new one is picked on the next tick. No candidate → SEEK_WARD.
- **SEEK_WARD:** `arrive()` at `follow_distance` from `nearest_ally()` (any live non-support `BaseEnemy`), stopping inside 12 px;
  with no ally Open Space stands still. In Assault the hold point (or, with no ally, its own position) is clamped into
  `view.grow(−view_margin 48)`, and after `no_ward_grace` 1.5 s **spent inside the view** with no ward it DISENGAGEs.
- **FOLLOW (t11):** anchor = `ward + away × follow_distance + away.orthogonal() × follow_lateral × side` (`away` = player→ward,
  `side` ±1 by rng), clamped into the view in Assault. One request: a spring seek (`arrive` capped at `d_anchor × 2.0`), a
  sideways jink of `jink_strength` 60 px/s reversing by rng every `jink_period` 0.8 s, and inside `evade_radius` 300 the anchor
  gives way (fully at 0.8 × 300) to `break_contact` at `evade_speed` 240 (lateral weight 0.3), with any toward-player component
  removed — it never pursues. It faces the ward.
- **`is_supporting()`:** a valid ward within `beam_range` 380; in Assault also the support inside `view.grow(view_band 24)` and the
  ward inside `view.grow(120)` — so it cannot help from above the camera. t12 gates repair and shield on it.
- **DISENGAGE:** Assault only. When the `EngagementBudget` (`engage_seconds` 9.0) expires it releases the corridor, raises the
  mover cap to `exit_speed` 300, curves to the nearest edge of the projectile world rect and frees itself outside it (the Bomber's
  exit). It has no telegraphed attack, so nothing defers the exit. Open Space never expires.
- **Scene nodes:** `Projector` (`Sprite2D`, `scale.y` 0 = folded; Godot clamps a zero scale to an epsilon), `Tether` (`Line2D`,
  `top_level`, drawn in world space, hidden). No pool, weapon or `StateLight`: its state is the projector and the tether.
- **Repair pulse (t12):** while `is_supporting()` (ward within `beam_range` 380, and in Assault both ships in view), every `repair_period` 1.5 s
  of supporting time it calls `ward.repair(round(max_health × 0.06))` (6 on a 100 HP ward; never flashes, never above max), clamped to the
  `repair_budget` left (150 HP per life). No pulse when the budget is spent, `LineOfSight` is blocked by an asteroid or a wreck (tether drawn dim) or
  the ward `can_be_repaired()` is false. Emits `repaired(ward, amount)`; the tether flashes pale green for 0.15 s. Plates are never
  repaired (`repair()` heals the hull `Health` only). A support is itself never repairable.
- **Projection (t12):** supporting unfolds the `Projector` over 0.4 s (`scale.y` 0→1, eased out); once open the brain adds an `EnemyShield`
  named `ProjectedShield` to the ward (`sustain_mode`, arc 110° or 90° in Assault, capacity 40, radius = hull + 6), attached to the ward's
  `HurtBox`; skipped if the slot is taken. It `sustain()`s the shield with the player's position every tick, so the arc turns toward the
  player at `shield_turn_rate`. The ward owns the shield: when the support dies, is EMP-disabled, goes out of range or view, or switches
  ward, it lapses after `heartbeat` 0.3 s and frees the slot. The dish folds (0.25 s) when it stops supporting; the tether is cyan while
  projecting.
- **The shield needs a clear line (Phase 19 t3):** a line blocked for more than `shield_sight_grace` 0.5 s (the same ray as the
  repair pulse) stops the brain creating or sustaining the shield, the escort bubble included; the shield then lapses on its heartbeat
  (about 0.8 s after the line was lost). A shorter blockage drops nothing. The dish stays open and the tether dim, so a clear line
  projects a new shield at once. A new ward starts the grace again. A route `ward` cue ignores the line: it is authored.
- **Support + Ram (t12):** a Ram Corvette is an ordinary ward. While it has plates the shield absorbs nothing (`is_armored()`), so the
  plate fight is unchanged; once exposed, the arc absorbs the player's frontal fire and pulses refill the hull.
- **Escort (t13):** in FOLLOW, a ward at or below `escort_hp_ratio` 0.35 of its HP (and past its per-ward `escort_cooldown` 6 s) starts ESCORT.
  Each tick the support offers `ward.accept_tow(away × 1.25 × the ward's max speed)` — a nudge on the ward's own mover, refused while the
  ward boosts or its brain is in a telegraphed phase (so a Sniper's LOCK or a Ram's WIND_UP land where they showed), and always by a Heavy
  Gunship; the support then only interposes. It sits on the interpose point 90 px from the ward toward the player (view-clamped in Assault), without jink or evasion,
  and the ward's `ProjectedShield` becomes a 360° bubble; the tether is drawn 2.5× thick. Ends at 50 % HP, a lost ward, 700 px from the
  player or 4 s, back to FOLLOW with the shield arc restored; the budget is never deferred by an escort.
- **Suspended:** `on_suspended()` drops the ward, folds the projector and hides the tether. There is no weapon.
- **On an Assault route (Phase 15 t15):** the brain is suspended and its ward filters refuse every route ship (`is_ai_driven()` false), so
  `support_ship_route_actions.gd` wards a **named** partner directly: `ward(target, seconds)` (`target` = the partner's full spawn name, the
  `WaveManager.live_spawn()` key, found through `RouteActions.live_spawn()`; `seconds` 0 = `route_ward_seconds` 5.0, judgement). Refused for
  a missing / dead name, itself, another support, a hull with no hurtbox or `accepts_ward()` false, or while a ward runs; a cue with no
  `target` lints clean (L11 checks only a present param) and is refused at runtime. Within `beam_range` 380: the dish unfolds, the tether
  shows and, once open, the partner carries a sustained `ProjectedShield` built by **`SupportShip.project_shield(ward, arc)`** (the root
  seam the brain's `_make_shield()` now calls too; `SupportShip.hull_radius_of()`), never over another absorber. Out of range it lapses on
  its heartbeat and is re-projected once back. No repair pulse, no escort on a route. It ends after `seconds`, on the partner's death, on
  `unward()` or `cancel()`. Gate `tests/integration/test_route_actions_heavy.gd`.
- **Death / scoring:** a normal `BaseEnemy` death; score 60.

---

## Config exports

`SupportShipConfig` carries the whole plan §2.11 table in groups: Base (`max_health` 55, `collision_damage` 0, `score_value` 60),
Movement, Follow, Ward (`ward_min_score` 20, `ward_search_radius` 900, `ward_keep_radius` 1100, `min_ward_seconds` 2.0,
`ward_switch_margin` 1.3, `no_ward_grace` 1.5, `damaged_ward_hold` 5.0), Repair, Shield, Escort and Assault. t10 reads Movement, `follow_distance` and the
Assault group; t11 reads Follow, Ward and the view fields; Repair, Shield and Escort are read by t12-t13. The Idle group (`perceive_radius` 600, `lose_radius` 1300, `notice_time` 0.35, `idle_radius` 150, `idle_speed` 0.5) is read by t15. See `support_ship_config.gd` for the meaning of each.

---

## Spawn notes

- WaveBuilder method: `b.support_ship()` — see `docs/enemy-roster.md`.
- **Level 1:** route spawns of `level_1_layout.tscn`: brain suspended, each warding a named Ram through a `ward` cue
  (*On an Assault route* above). Gates: `test_layout_lint.gd`, `test_level1_layout_play.gd`.

---

## Files

```
support_ship/
├── ENEMY.md
├── support_ship.tscn
├── support_ship.gd              ← SupportShip: config, can_be_repaired() false, projector / tether drivers
├── support_ship_brain.gd        ← SupportShipBrain
├── support_ship_route_actions.gd ← the `ward` / `unward` cues
└── support_ship_config.gd / .tres
```

---

## Tests

`tests/integration/test_support_ship.gd` (structure, config, contact 0 in both harnesses, SEEK_WARD, DISENGAGE, suspend;
t12: pulse, budget, range, unrepairable ward, blocked line, projection, lapse (freed, EMP, switch), a real bullet, Ram pairing;
t11: ward choice and its filters, switch hysteresis, retarget on free / kill / suspension / range / view, the grace, follow, jink, evasion,
facing and the Assault view clamp, dual-mode; Phase 19: the shield behind a wreck, real rays) plus the roster rows in `test_enemy_contact_damage.gd`, `test_contact_hitbox_geometry.gd`, `test_enemy_hurtbox_geometry.gd`,
`test_base_enemy.gd` and a case in `test_enemy_dual_mode.gd`.

What the `test_support_ship.gd` rows hold, controls included:

- **Shell:** one r 34 circle shared by body, hurtbox and contact box; a folded `Projector` and a hidden world-space `Tether`;
  every config field; a `ContactProfile` in mode NONE that deals 0 on touch (control: an opened box does hurt);
  `can_be_repaired()` false; `follow_distance` held from the nearest live ally, never another support.
- **Ward choice:** a Bomber over a Fighter, a hurt Fighter near the player wins; never a support, a route ship, a claimed
  ward, a lone swarm drone, a non-combatant or a Bonus Drone; the 890 / 910 px search edge.
- **Switching:** never at 1.2×, at 1.4× only after `min_ward_seconds`; a new ward on the tick after the old one is freed,
  killed or route-driven; the Assault grace counts from entering the view.
- **Movement:** the soft anchor; the jink (control: none); evasion of a 200 px/s stub over four seeds (control:
  `evade_speed` 0 is caught); the Assault view clamp, with `is_supporting()` read on the frame the camera `offset` pans.

---

## Design checklist (IDEAS §43)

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

**Known gaps:** inert alone (accepted); no repair or escort on a route (accepted: a cue only wards).

## Encounter lifecycle (Phase 13)

In the Open Space hub this ship is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. When the director gives the brain an `EncounterTether` it gains, on top of the hub idle above: a 2.0 s **track grace** after losing the player (it keeps chasing), a 5.0 s **search** at the last-seen point (cut short by the player re-entering `perceive_radius`: REENGAGE, a notice of `notice_time` x 0.5), a **leash** round the encounter anchor (past it the ship is LEASHED, goes home and ignores re-notice until it arrives; the group is ordered home on the tick a member enters LEASHED, and a hit re-engages members inside 0.75 x leash) and a **regroup slot**: RETURNING goes through `EnemyBrain.return_home()` -> `mover.regroup()`, so a squad spreads on a ring round its post instead of stacking. It is never despawned by the camera; only a dynamic encounter's cleanup frees it. With `tether == null` (Assault, any test that builds the brain alone) it behaves exactly as before. Gates: `tests/integration/test_encounter_lifecycle_brains.gd`, `test_encounter.gd`. Nothing here was play-tested.

## Squad reactions (Phase 14 t8, plan `docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md` §2.8)

Open Space only; with `comms == null` (Assault, a scene-placed support) the brain is bit-identical. `_read_comms()` drains `ALLY_DAMAGED` and `RETREAT` once per tick, in
every phase, and **acts only on what it reads in SEEK_WARD or FOLLOW** (combat, outside ESCORT): a message read in ESCORT, DISENGAGE, IDLE, NOTICING or RETURNING is consumed
and dropped, so one posted earlier never fires at a later phase's entry.

- **The direct switch.** An `ALLY_DAMAGED` with `value` (health fraction) <= `DAMAGED_WARD_FRACTION` 0.75, or any `RETREAT`, from a sender that passes `is_candidate()` and is not
  already the ward makes the sender the ward at once (`_set_ward()`), **bypassing `min_ward_seconds` and the 1.3x `ward_switch_margin`**: in the strike group the margin
  keeps a 60 % fighter (score 35 x closeness) off a bomber (80) for good. One switch per `REACT_COOLDOWN` 3.0 s of the brain's own clock, whichever type; a claimed or out-of-range
  sender is no candidate.
- **The hold.** A damage-switched ward is held: `_update_selection()` is skipped until one repair pulse lands on it (`_tick_repair`) or `damaged_ward_hold` (config, 5.0 s,
  0 = no hold) has passed, and the hold ends at once when the ward dies, is freed or stops being a candidate. After it the normal rules apply (`min_ward_seconds` is
  spent, so the margin test decides and the bomber may win back). Why: `_set_ward()` resets `ward_held_for` and `_repair_clock`; a repair needs 1.5 s of supporting time within `beam_range` 380, which from 600 px lands at about 2.5-2.8 s, while the margin test returns to a bomber from 2.0 s.
- Gate: `tests/integration/test_support_ship.gd` (rows after "Phase 14 t8"). Nothing here was play-tested.

## Idle profile (Phase 14 t13, plan `docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md` §2.12 / §2.13)

The shipped `support_ship_config.tres` sets `idle_profile` **ESCORT**: in IDLE the support circles `best_candidate()` (chosen on IDLE entry and every `idle_host_period` 5.0 s; **no ward or claim is taken**, so the dish stays folded and nothing is refused another support) at `idle_escort_radius` 220 px, and flies its ring line while there is no candidate (or the chosen one is gone, until the next choice). `RING` is always the ring line. NOTICING, combat and RETURNING never touch the profile. Gate `tests/integration/test_idle_escort.gd` (within `idle_escort_radius` +- 40 of a looping bomber over 30 s, the ring with no candidate, the handover rows). Nothing in it was play-tested.

## Assault: route actions (Phase 15)

In an Assault level this ship flies an authored route with its brain suspended (`RouteFollower`); it acts only through cues. Actions: **ward, unward**. `SupportShipRouteActions`; the partner is named by its full spawn name.
Actions draw no RNG, aim when they fire and release rounds only with the hull inside the shake-free `EnemyWorld.view_rect()`. Parameters and durations come from `describe()`; see [assault_routes.md](../../../../docs/architecture/modules/assault_routes.md) -> *Cues and route actions*. Open Space is unchanged (the brain).

## Difficulty (Phase 16 t6)

`SupportShipConfig`'s maps, applied to the private copy (route support ships stay Normal). Judgement numbers, not play-tested.

| Field | Easy | Normal | Hard | Very Hard |
|---|---|---|---|---|
| `min_ward_seconds` (s) | 2.8 | 2.0 | 1.6 | 1.4 |
| `no_ward_grace` (s) | 2.1 | 1.5 | 1.2 | 1.05 |
| `escort_cooldown` (s) | 7.8 | 6.0 | 4.8 | 4.5 |

`repair_period`, `repair_fraction`, `repair_budget` and the shield numbers are HP-like and the same at every level, as is
`shield_sight_grace`. Gate
`test_difficulty_specialists_b.gd`.

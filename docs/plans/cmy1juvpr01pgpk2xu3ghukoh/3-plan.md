# The Carrier's phase ladder (Phase 18 t5)

Builds §2.5 and §4.4 of the approved epic plan. This file only fixes what that plan leaves open.

## Problem
Today the Carrier fights the same from the first shot until its third part dies. Afterwards it should visibly go through three states: a slow ship under shields, a ship under way with its shields
gone and its guns faster, and an open core with its missiles awake.

## Design

**`ShieldSector`** (shared): fourth argument `standalone := false`. Standalone needs no generator: bubbles are built, no light is touched, `is_exposed()` is false. `collapse()` releases every bubble
for good (detached first, then freed) and is what `_on_generator_destroyed()` now calls; a second call does nothing. The generator path is otherwise untouched.

**Scene.** `PhaseDriver` in `carrier.tscn` with three `BossPhase` sub-resources: `screen` (START), `underway` (roles 0, 1, 2; count 2; changes MOVEMENT, ATTACKS, VULNERABLE = 7),
`core_exposed` (same roles, count 3; changes 63). The epic's table leaves MOVEMENT out of `core_exposed`, but its own snapshot puts the brain mode under `movement`, and the ship does start to
run away there. Declared, so that declared = changed can be asserted as an equality in Open Space.

**Config** (flat, untagged): `screen_speed_factor` 0.5, `underway_count` 2, `underway_battery_factor` 0.85, `shield_capacity` 90, `shield_regen_delay` 3.0, `shield_regen_seconds` 2.0,
`shield_reboot_seconds` 5.0, `shield_pad` 8.0.

**`Carrier`**
- `_ready()` end: build the shield, build the hangars with the driver, connect `phase_entered`, `own_phase()` for both counts, `bind(_hull, health)`. `_on_module_destroyed()` goes.
- `_on_phase_entered(_index, id)`, ignored once `_dying`: tell the brain; `underway` collapses the shield; `core_exposed` does what the third loss does today (`_core_exposed`, deferred
  `set_vulnerable` and plating, `core_exposed` signal).
- New public: `phase_driver()`, `part_shield()`, `phase_snapshot()`.

**`CarrierBrain.on_boss_phase(id)`** writes numbers only, so it works while suspended or inside an EMP:
- `screen`: `_screen_slow` true. `underway`: false, batteries × 0.85. `core_exposed`: batteries × 0.7, `_pulse_factor` 0.5, `_bank_armed` true, `_deploy_ordered` true. The battery factor always multiplies the
  cooldown each mount had when `bind_weapons()` ran (after difficulty tuning), so 2.2 → 1.87 → 1.54.
- PANIC still starts on the next tick (`_core_exposed()` poll). `_on_panic_entered()` keeps only the pulse clamp and the deployment. `enter_phase(PANIC)` stays a movement seam.
- Speed: each Open Space tick writes the full cap first; `_tick_screen()` writes × 0.5 when `_screen_slow` and the player is within `screen_range_max`. So NOTICING, RETURNING, PANIC and the approach
  from beyond the band fly at full speed, and the engine factor still multiplies.
- The bank's `can_fire` gains `_bank_armed`.

**Where the slow phase shows.** Inside the band and the leash the ship stands still (`test_enemy_dual_mode.gd` pins it), so 35 px/s is seen while it backs off from a player closer than 600 px, or comes back
inside its leash with the player within 950 px. `ENEMY.md` says so.

**Snapshot** (from phase state only). The context is fixed before the first tick: the root reads `EnemyWorld.arena(tree) != null` in `_ready()` (the `Dreadnought._assault` way; the brain's own `assault` is false until its
first tick and stays false on a route) and `is_ai_suspended()` means a route:
| Key | Open Space | Crossing | Route |
|---|---|---|---|
| movement | [speed factor, `SCREEN` / `PANIC`] | [1.0, `CROSS`] constant | constant |
| attacks | [battery factor, bank armed] | same | same |
| vulnerable | [shield up, core open] | same | same |
| arena | [pulse factor] | same | [1.0] constant |
| reinforcements | [deployment ordered] | same | [false] constant |
| visuals | [plating path, core light `off` / `strobe`] | same | plating changes, light stays `off` |

On a route the pulse is a cue with no cooldown and nothing drives the core light, so claiming those changes would be false: a small departure from §2.5 (it lists only movement and reinforcements as constant). Real
changes on a route: `underway` ATTACKS + VULNERABLE, `core_exposed` ATTACKS + VULNERABLE + VISUALS.

**Rejected.** Writing the battery factor at PANIC entry (never happens on a route). Keeping the count in the root beside the driver (two truths). A new bubble class (ShieldSector has everything but the
generator-free start).

## Build sequence
1. `ShieldSector` standalone + rows. 2. Config + scene ladder. 3. Root and brain. 4. `test_carrier_phases.gd` and the three changed rows. 5. Mutation check, whole gate, leak check, gate time. 6. Docs: `ENEMY.md`, roster row, module docs, `CLAUDE.md`, the headers of `carrier.gd` / `carrier_brain.gd` / `carrier_hangars.gd` / `shield_sector.gd`, and `DECISIONS.md` (MOVEMENT declared on `core_exposed`; arena constant on a route).

## Test plan
`test_shield_sector.gd` (appended, existing rows unedited): standalone builds a bubble per part with the params and touches no light; `collapse()` frees every slot in the call and the next hit damages; a second `collapse()` and a
part destroyed afterwards are no-ops; a part's own death frees only its bubble; control: null generator **without** the flag stays exposed.

New `test_carrier_phases.gd` (hand-ticked, both harnesses; one real-physics row at 16x):
1. Ladder as authored, thresholds from the config (private `underway_count` 1 / `core_exposure_count` 4), the scene's shared phases never written.
2. Snapshots per rung, the first one equal before and after the first tick in every context. Open Space: changed keys == declared. Crossing: exact sets. One lost part changes nothing. A synthetic one-key change is rejected by the row's own checker.
3. Every one of the 15 pairs of outer parts enters `underway`; a third opens the core; two parts in one tick after one loss enter both rungs in order; a phase entered while dying does nothing.
4. Bubbles on engines and hangars only (not guns, core, hull); gone in the call that enters `underway` (read from inside the second part's `destroyed`), never back after 10 s; an engine can be killed first.
   Real physics: a bullet on a shielded engine is consumed, costs the bubble 50 and the engine 0; after `underway` it costs the engine 50.
5. Speed. Player held 400 px off (closer than the band): settled speed 35 in `screen`, 70 in `underway` with two hangars lost, 56 with an engine among them, 70 in PANIC. Player held beyond 950: 70 in `screen`.
   At 775 px the hull stands still in both. The edge: hull off its leash, player at exactly 950 px: 35; at 951: 70. Crossing: 90 px/s down in every rung.
6. Bank silent beyond its range in `screen` and `underway`, firing in `core_exposed`; battery cooldown 2.2 / 1.87 / 1.54 (Normal) and × the tuned base on Very Hard.
7. A route Carrier through a real `WaveManager`: snapshot sets, core opens, bubbles gone, bank flag, battery cooldown, no door moves, position equal tick by tick to an undamaged twin.
8. EMP: the third part lost inside a window. Core open and numbers at once, PANIC and one deployment after the window.

Changed on purpose: W3 in `test_carrier.gd` (bank fires with the core open, held before); H2 and H4 in `test_carrier_hangars.gd` (H2: one shot the bubble takes, then `collapse()`, with a private `door_open_seconds` 2.0 so both land inside OPENING; H4: batteries as
proof of fighting, that row's hulls moved to 740 px so the guns reach; `RING_RADIUS` stays). `test_boss_phase_rules.gd`: a row that the sweep finds `carrier.tscn`.

Boundary cases: distance exactly at the band edge, second `collapse()`, count thresholds, death in the same call.

## Risks
- `test_emergent_strike_group.gd` replay may shift (rockets no longer fired early). It must stay unedited; investigate before touching. First suspect: a silent bank no longer draws its rocket kind from the brain's shared generator, which moves later
  draws (child seeds). The epic holds the bank on purpose, so that shift is accepted where no row breaks.
- Per-tick writes of `max_speed` on every Open Space tick: one multiplication.
- GUT time: target +2 s at most, ceiling 219 s.

## Out of scope
Side beam, attack gate, stern gun, missile cue, `overload`, ram, exhaust (t6, t7, t10). No new art.

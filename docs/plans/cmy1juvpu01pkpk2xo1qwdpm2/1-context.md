# Context

Task t6 of Phase 18: the Carrier's side beam and its attack gate. Epic plan `docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md` §2.5, §2.6, §4.5 (approved). No web research: the epic's covers it.

## Modules and files involved
| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/enemies/carrier/carrier.gd` | root: builds weapons, shields, hangars, ladder; `phase_snapshot()` | gets the two beams, hides the lens of a dead gun, ends beams on `died` |
| `.../carrier_brain.gd` | ticks mounts, ring, hangars; `_apply_limits()` is the only turn-rate write | beam clock, turn cap, attack gate, lights |
| `.../carrier_config.gd/.tres` | flat tuning, difficulty maps | new fields and tags |
| `.../carrier_route_actions.gd` | ticks everything itself on a route (brain suspended) | the `side_beam` cue, clears the mounts' gates |
| `.../carrier.tscn` | `Modules/GunPort` (64, 40), `Modules/GunStarboard` (-64, 40), 48 px parts | `BeamSlot` on each |
| `tests/helpers/difficulty_inequalities.gd`, `tests/integration/test_difficulty_heavies.gd` | registered inequalities, per-level table | one new rule, two new table rows |

## Existing code to reuse
| Path | What it gives us |
|---|---|
| `enemy_beams/enemy_beam.gd` | the whole weapon: owner-ticked timeline, hits, drawing, cover, laser-wall hazard. A beam in FADE goes OFF by `tick(fade_seconds)` |
| `space_fortress/fortress_spoke_beam.tscn` | the scene model (same numbers) |
| `FortressBrain._countdown()` | "wait at 0 while it may not fire" |
| `DreadnoughtBrain.attack_gate_for()` / `wire_mounts()` | per-part gate bound to `TurretMount.telegraph_gate` |
| `CarrierBrain._kill_ring()` | cancel, then finish the fade on the spot |
| `ModularHull.module_destroyed` | re-emitted synchronously in `destroyed`; the brain already listens, suspended or not |
| `EnemyBeamScenes.export_of_scene()` | static scene reads for `describe()` |
| `test_carrier.gd` / `test_carrier_phases.gd` / `test_route_actions_carrier.gd` | the hand-ticked drivers and the real `WaveManager` route fixture |

## Conventions that constrain this
- `TurretMount` asks `telegraph_gate` only on TRACK -> TELEGRAPH, last, and only when everything else passed; a refusal keeps it in TRACK.
- `CarrierBrain.tick()`: movement first, then weapons; the mover steps after the brain. So a turn cap written while the weapons tick already binds this tick's turn.
- Hand-ticked beams never cast for cover. `EnergyHitScan` never lists `enemy_parts`, and exempts the host and its owner group.
- Assault view is 1280 x 720; the crossing is 90 px/s down at rotation 0, port = world +x.
- Nose is local +y, so a beam at gun-local y 0 lies 40 px nose-ward of the hull centre, while `desired_nose()` points the side's normal **from the hull centre** at the player.

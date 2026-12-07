# Enemy rework, phase 13: Open Space EncounterDirector and encounter-owned enemy lifecycle — PRD

## The ask

> Enemy rework, phase 13 of 20. Open Space has no real spawner: the hub places ambient enemies directly. Add an `EncounterDirector` with encounter definitions, a spawn budget, a difficulty budget, a world
> anchor, an active-enemy list and cleanup; semantic spawn positions relative to the player, anchor or objective (ahead, behind, left / right flank, above, below, near the anchor, outside the camera view,
> near an objective); encounter-owned enemies (visible, far, searching, re-engaging) that retreat and re-enter tactically, disengage past a leash from the encounter anchor and despawn only on encounter
> cleanup, never through camera culling; SectorHub's per-phase ambient spawn replaced by the director; the §3.2 movement primitives earlier phases did not build (regroup, formation_slot, lead_target);
> the Bonus Drone reused in Open Space as a Salvage / Emergency Cache world event that is not combat and has its own visual if needed. Deterministic tests pin budgets, placement, the leash and the lifecycle.

**Scope:** `ENEMIES_OPEN_SPACE_REWORK_IDEAS.md` §32, §3.3, §33, §38 (Open Space side), §2 / §38 (Salvage Drone), §3.2 (remaining primitives), §41 Phase 6, §40 (leash tests); `ENEMIES.md` Part 1 §6.

**The epic's tasks (t1-t14):** regroup ring slots and `lead_target` (t1); the `AnchorIdle` lifecycle and `EncounterTether` (t2); the 17 brains migrated (t3); `threat_cost` (t4); the director and the hub migration (t5);
launched children and escorts adopted (t6); semantic spawn placement (t7); dynamic encounters (t8); cleanup and respawn (t9); the Salvage Drone entity (t10), its world event (t11) and its sprite (t12);
the no-camera-despawn gate (t13); docs and phase close (t14).

## Player-facing goal

The sector now has a population that behaves like one. The hub's patrols still sit where they always did, but a squad that loses you keeps chasing for a moment, searches where it last saw you, then gives up at
a leash and goes home to regroup on a ring round its post, waking together when you come back. Away from the planets new encounters arrive ahead of you on a pacing clock (scouts, a sniper ambush, a heavy
patrol, a carrier convoy), capped by a difficulty budget, never in view. Left far behind they are cleaned up; destroyed hub patrols return after a while when you are out of sight. Now and then a Salvage
Drone drifts into the sector: chase it, it flees and warps out unless you keep hitting it, and it pays pickups. It never fights back and never counts as combat.

## Scope

- **In:** `EncounterDirector`, `Encounter`, definitions / entries / catalog, `SpawnPlacement`, `EncounterObjective`; `AnchorIdle.Lifecycle` and `EncounterTether`; `EnemyBrain.new_anchor_idle()` / `return_home()`;
  `Steering.regroup()` / `ring_slot()` / `lead_target()`; `ShipConfig.threat_cost`; `SalvageDrone` (+ brain, config, sprite); the hub migration; gates in both harnesses; docs.
- **Out (later phases):** squad messages, idle profiles, dormancy (Ph14); Assault layouts (Ph15); difficulty tiers (Ph16); Salvage indicator, encounter HUD, audio, §43 audit (Ph17); Carrier / Heavy Gunship on
  boss machinery (Ph18 / Ph19); jammer-linked encounters (Ph20). Recorded not built: `max_distance_from_player`, a per-encounter `HazardContainer`, far-group dormancy, a no-damage leash timer.

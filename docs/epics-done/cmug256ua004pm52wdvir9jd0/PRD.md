# Enemy rework, phase 14: squad communication, idle profiles and emergent encounters — PRD

## The ask

> Enemy rework, phase 14 of 20. On top of phase 13's director, make encounters emerge from enemy roles instead of level scripts. Add lightweight encounter-level squad communication with the messages
> TARGET_MARKED, BEGIN_ATTACK, PLAYER_BOOSTING, ALLY_DAMAGED, ALLY_DESTROYED, RETREAT, REPOSITION and FORMATION_BROKEN (a sniper marking the player sends two fighters on a flank while it relocates; no complex planner).
> Give every enemy family a cheap idle movement profile tied to an anchor (slow orbits, asymmetric loops, figure-eights, braking bursts, formation drift, escort circling a carrier, docking / undocking, turret scan arcs),
> run idle AI cheaper than combat AI, and hand over naturally when the player is perceived. Author the §19 encounters (scout, convoy, sniper ambush, heavy patrol) and the §37 combinations as director definitions.
> Acceptance: the §42 chain, "player boosts away" to "carrier arrives and launches another squad", running without a bespoke level script. Tests cover message routing, the idle-to-combat handover,
> idle-cost gating and at least one scripted-free reproduction of the target scenario.

**Scope:** `ENEMIES_OPEN_SPACE_REWORK_IDEAS.md` §18, §18.5, §19, §37, §42, §41 Phase 6, §40.

**The epic's tasks (t1-t16):** gate room (t1); `SquadComms` (t2); sensors and brain-side posts (t3); reactions of the fighter (t4), swarm / Razor / sniper (t5), bomber / Mine Layer / corvette (t6), the regroup (t7),
support ship and carrier (t8); definitions (t9) and the carrier reinforcement (t10); `IdleProfile` (t11) and its families (t12, t13); the idle cost tier (t14); the §42 acceptance replay (t15); docs and close (t16).

## Player-facing goal

Open Space enemies now talk to each other. A sniper's mark sends fighters to flank, a boosting player is led by drones and punished with mines and rockets, a Razor strikes from behind a player who turned back,
a support ship repairs the wounded, and when a strike group's formation breaks the survivors pull together before re-engaging while a carrier arrives and launches a fresh squad. Idle ships fly their own
patrols (lopsided loops, figure-eights, perches, drifting pairs, drones circling a carrier) instead of one copied ring, and far idle ships think less often without noticing the player later.

## Scope

- **In:** `SquadComms` and the eight messages; encounter sensors; reactions in 13 brain families; `AnchorIdle.Lifecycle.REGROUPING`; eight new dynamic definitions and the carrier reinforcement; `IdleProfile`;
  the `EncounterTether.idle_tier`; the acceptance replay with a no-message control; a rule-4 gate-room task.
- **Out (later phases):** Assault channels (Ph15); attack tokens, morale, difficulty tiers (Ph16); barks, HUD tells, roster audit, ring round a structure (Ph17); heavy-ship boss machinery (Ph18);
  squad cover, Razor "inspect debris" (Ph19); jammer-linked groups (Ph20).

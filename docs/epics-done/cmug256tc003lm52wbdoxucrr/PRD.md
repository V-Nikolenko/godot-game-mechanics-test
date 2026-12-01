# Enemy rework, phase 12: Dreadnought hunting boss — PRD

## The ask

> Enemy rework, phase 12 of 20. Add the Dreadnought (320–480 px), the opposite of the fortress: a large boss that hunts the player, built on phase 10's module framework and phase 11's boss-reinforcement
> mechanism and phase rules. A central hull with detachable turret, missile, shield and engine modules; it moves on long arcs around the player instead of tracking directly (two huge bodies manoeuvring for
> position). Attacks: a broadside cannon sweep, a missile fan, an energy torpedo, an engine-wake hazard left behind it, and a heavy ram when critically damaged. The player chooses what to disable first (weapons,
> engines, shields or core) with no menu or weak-point prompt. One engine lost: visibly lopsided movement. Both lost: stationary and an extreme weapons phase. Destroying a weapon module launches interceptors
> from that module. Own art, with a silhouette that changes as modules detach and wreckage states. An Assault adaptation inside the corridor constraint and an Open Space placement for testing and hub use. Tests
> in both harnesses: engine loss changing movement, module death disabling its attack, the critical ram.

**Scope:** `ENEMIES_OPEN_SPACE_REWORK_IDEAS.md` §9, §10 (interceptors from a destroyed weapon), §24, §25, §26, §22–23 and §21–23 art, §40 boss tests, §41 Phase 5 item 2.

**The epic's tasks:** gate room (t1); `ON_OWN_DESTROYED` bays (t2); missile fan (t3); torpedo and tube (t4); `EngineWake` (t5); shell (t6); movement (t7); weapons (t8); wake (t9); ram (t10);
interceptors (t11); measured density (t12); art (t13); hub draw 22 (t14); docs and phase close (t15).

## Player-facing goal

A warship that comes for you. It closes on a curve, circles you at 700 px with a broadside in, and ripples six-shell volleys that walk across your lane as it turns. You decide what to break:
a weapon silences one attack and spills interceptors from its wreck, an engine makes it lurch toward the dead side (leaving a hotter wake), both stop it dead and push its guns to their limit, the
generator drops the bubble over the core and engines, and a core at 35 % sends it ramming down a lit lane, after which it sits open.

## Scope

- **In:** `ReinforcementBay.Trigger.ON_OWN_DESTROYED`; `MISSILE_FAN` and `TORPEDO_TUBE` mount variants; the energy torpedo; `EngineWake` and `HazardField.damage_exempt_group`; `Dreadnought` (+ brain, flat config, eight parts,
  two phase tracks, ram lane, 23 PNGs, chunks); `WaveBuilder.dreadnought()`; hub draw 22; Open Space and Assault harness tests; docs.
- **Out (later phases):** a level placement (Ph15); beams / rings vs parts, wreck LOS, capital wrecks (Ph18 / Ph19); Carrier / Heavy Gunship on the boss machinery (Ph18); encounters (Ph13 / Ph14); difficulty
  tiers (Ph16); boss HUD, per-part score, audio (Ph17); EMP on boss shields (Ph18).

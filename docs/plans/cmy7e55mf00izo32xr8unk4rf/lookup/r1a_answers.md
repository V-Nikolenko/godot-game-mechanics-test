# r1a answers (docs navigation test)

Entry reading before the questions (not counted per question): CLAUDE.md, docs/game-reference.md, docs/README.md, and a directory listing of docs/game/systems and docs/architecture/modules.
Short names below: "system pages" are in /workspaces/docs/game/systems/; "module pages" are in /workspaces/docs/architecture/modules/.

---
## Q1
- Planned: health_and_armour.md, "Deflection and breakable plates" / "Damage types" (the game reference row "Health, armour and shields" says it covers enemy armour).
- Opened: health_and_armour.md.
- Found under: "Damage types" and "Deflection and breakable plates".
- Answer: A plate breaks only on rockets of either side (the player's and enemy rockets) and on the Sniper Shot (a "high impact", unlimited-pierce bullet). Plates are three of 50 health each (`plate_health`).
  - Every other hit is refused. The hull also refuses everything while one plate lives. A refused shot is NOT used up: it flies on at full damage with all its piercing, so it can reach whatever lies behind.
  - A rocket is used up by the plate it breaks. A plate that is already broken takes nothing, so the next rocket of a volley flies on to the next plate.
  - When the last plate breaks, the hull takes every hit.
  - Note: the page says the hull refuses "direct hits such as a beam or a Plasma Nova" while a plate lives. The later section "What goes past a shield" says direct damage "ignores both shields and plates". The two statements pull against each other.
- Verdict: found.

## Q2
- Planned: health_and_armour.md "Temporary health" first (the game reference points temporary hull to global.md#pickups). Then the code page global_combat.md, "Health" heading.
- Opened, in order: health_and_armour.md (only says a stack is half the base hull, with a cap of 5 stacks, and `add_stack(base_health)`). Then global_combat.md (top of file, "Health").
- Found under: global_combat.md "Health" (the `TempHealth` paragraph).
- Answer: Never recover the stack size as `max_temp / MAX_STACKS`. `max_temp` is the cap (`MAX_STACKS * stack_hp`). The division inverts an invariant the component is free to change. If the invariant stops holding it truncates toward zero, and the player silently gets back a smaller pool than they earned.
  - Save `stack_hp` (what one stack is worth, locked in by the first `add_stack`/`restore`, 0 before that) and feed it back with `restore(current, saved_stack_hp)`. `SessionState` does it right by binding the component into its `amount_changed` handler.
- Verdict: found (needed the 2nd page, a guess at the code module page).

## Q3
- Planned: projectiles.md, the "Piercing" and "Who can hit whom" sections, then health_and_armour.md for what the target does with the hit.
- Opened, in order: projectiles.md, health_and_armour.md (re-read).
- Found under: health_and_armour.md "Enemy shields" and "Deflection and breakable plates", and projectiles.md "Piercing".
- Answer:
  - (a) Directional enemy shield: the shield swallows the bullet. The shot is used up (a piercing bullet spends a pierce charge), the breaking hit is absorbed whole, and every absorbed hit restarts the shield's refill wait. The shield only absorbs hits from its arc side.
  - (b) Armoured hull with a destructible part behind it: the hull refuses the hit. The bullet is not used up. It flies on at full damage with its piercing intact and hits the first open part it meets. A locked or already wrecked part refuses too, and the shot flies on through it. A shot that kills a part is used up there.
  - Caveat: a shield absorbs nothing while its host is armoured or its part is locked.
- Verdict: found.

## Q4
- Planned: BULLET_POOL.md (its README line: "How are bullets pooled?"), then projectiles.md "Traps".
- Opened, in order: BULLET_POOL.md, projectiles.md (re-read).
- Found under: BULLET_POOL.md opening paragraphs; projectiles.md "Traps" and "Stats" and "Where a shot ends".
- Answer: No. The player's own bullets are not pooled (an ally fighter's are). The player bullet connects its `expired` signal to its own `queue_free`. It ends at the edge of the screen: a `VisibleOnScreenNotifier2D` in `bullet.tscn` calls `Bullet.free_when_offscreen()`.
  - The free is not built into the bullet script because `free_when_offscreen()` is opt-in: allies pool the very same bullet scene, and a bullet that freed itself would be freed inside the pool.
  - Design rule on BULLET_POOL.md: "the pool is smart, bullets are dumb". A projectile only has an `expired` signal and an optional `reset()`, so the same scene works unpooled, in a test and in a pool.
- Verdict: found.

## Q5
- Planned: BULLET_POOL.md "Cancelling and outliving the owner", then projectiles.md "What stays when its owner dies".
- Opened, in order: BULLET_POOL.md, projectiles.md (re-read).
- Found under: BULLET_POOL.md "Cancelling and outliving the owner" (Traps); projectiles.md "What stays when its owner dies".
- Answer:
  - What goes wrong: a persisting projectile keeps ticking in the container, measured from its origin. With no lifetime or distance cap of its own, nothing ever ends it except a hit, so it leaks and stays forever. It also holds an `ENEMIES_CLEARED` section open. With `persist_after_owner_death`, the only things that end a round are its own `ProjectileLifetime` and its own blast. Every bomb, mine and rocket must carry a cap by time, distance or both.
  - The family that does NOT outlive its shooter: every ordinary enemy round (bullet), because by default the pool frees all live rounds when it leaves the tree. Beams, rings, turret rounds and Hacker Frigate darts also go with the ship, and so do a boss's escorts.
  - Families that do persist: the Bomber's bombs and mines, the Mine Layer's mines, the Missile Corvette's rockets, turret rocket batteries, the Dreadnought's missile fan and torpedoes.
- Verdict: found.

## Q6
- Planned: attack_warnings.md "The light" and "Colours" (the game reference row describes "lights, lines and blinks that announce an enemy attack").
- Opened: attack_warnings.md.
- Found under: "Colours".
- Answer: A small light on the hull shows the ship's intent.
  - White: the aim is frozen. Where it points now is where it will go, so move now (a dash or lunge at the moment it locks, the Ram Corvette's frozen wind-up and whole charge, the Sniper's lock, a committed turret lance, the capital-ship ram).
  - Yellow: winding up. The attack is coming and may still follow you. Also a 0.15 s blink when an idle enemy notices you ("seen you").
  - Red: the threat is live. It is firing or can fire now, and on a jamming tower it means the field is on.
  - Also: dark means harmless, unpowered or dead. Orange means overheated or a reactor near failure. Cyan means it is feeding a shield.
- Verdict: found.

## Q7
- Planned: attack_warnings.md "Colours" and "The light".
- Opened: attack_warnings.md.
- Found under: "Colours" (paragraph after the table) and "The light".
- Answer: No. "A fake attack, such as a Razor Drone's feint, only ever goes yellow." White appears only from the moment the attack's direction can no longer change. Guns that keep aiming while firing (Fighter, Gatling Interceptor, Missile Corvette) go yellow then red, never white. The two documented exceptions that show white without aiming are an explosive wreck's fuse and the Hacker Frigate's pulse.
  - The hull is never tinted: "the light is the only thing that changes colour with the ship's intent: the hull itself is never tinted".
- Verdict: found.

## Q8
- Planned: hazards.md "The kinds of hazard" / "How enemies avoid hazards", then global_hazards.md (a heading on the hazard registry or contract).
- Opened, in order: hazards.md (only says enemies avoid what is "registered as a danger"), then global_hazards.md (top of file).
- Found under: global_hazards.md "The hazard contract".
- Answer: A hazard is any node that (1) answers the duck-typed `hazard_info() -> HazardInfo`, (2) calls `Hazards.register(self)` in `_enter_tree()` and (3) calls `Hazards.unregister(self)` in `_exit_tree()`.
  - A pooled hazard (a mine) registers on `launch()` instead, so it doesn't plant a phantom hazard while idle in its pool.
  - Hazards are sampled by the body they act on. A hazard never writes a ship's velocity, position or rotation, and no physics layer is used. Runtime hazards are spawned into the `HazardContainer` (group `hazard_container`) via `spawn_into()`.
- Verdict: found (2nd page needed).

## Q9
- Planned: hazards.md "How enemies avoid hazards".
- Opened: hazards.md, then global_hazards.md ("How enemies feel and avoid hazards", already read for Q8).
- Found under: hazards.md "How enemies avoid hazards"; global_hazards.md "How enemies feel and avoid hazards".
- Answer: No, in both cases.
  - A committed attack ignores hazards: every burst, dash or charge flies straight in. A ship that starts one while a well lies in its way is still pulled by it and cannot turn aside. In the code, every `boost()` (Swarm burst, Razor dash, Ram charge) skips the avoidance stage.
  - A ship on a level route "avoids nothing" and feels no pull. It flies its drawn path.
  - This is what makes using a well as bait work.
- Verdict: found.

## Q10
- Planned: wrecks_and_cover.md "What leaves a wreck" and "Stats".
- Opened: wrecks_and_cover.md.
- Found under: "Stats" (numbers) and "What leaves a wreck" (the prose says only "a few ... lower in Assault").
- Answer: 4 wrecks at once in Assault and 8 in Open Space (`CAP_ASSAULT`, `CAP_OPEN_SPACE` in `wreck.gd`). When one more arrives, the oldest wreck fades. The hull pieces of one ship count together as one wreck.
- Verdict: found.

## Q11
- Planned: wrecks_and_cover.md "What leaves a wreck", and the Traps section.
- Opened: wrecks_and_cover.md, then global_hazards.md ("The hazard contract" paragraph on the `HazardContainer", already read).
- Found under: wrecks_and_cover.md "What leaves a wreck" and "Traps"; global_hazards.md "The hazard contract".
- Answer: Three things are needed.
  - The level or hub must have a place for hazards: a node in group `hazard_container` (a `HazardContainer`). Level 1 and the hub have one. With none, no wreck spawns and no random number is drawn.
  - The dying ship must have a brain and a non-zero wreck chance. Each ship kind has its own `wreck_chance` and `wreck_size`, listed in the enemy roster's "Hazard profile and wrecks" table. Drones with a chance of 0 and ships with no brain leave none.
  - The roll is made once at death, using the dying enemy's seeded rng, so it is deterministic.
  - The four heavy ships instead leave pieces of hull. Bomber and Missile Corvette make an explosive wreck in half their wrecks.
- Verdict: found.

## Q12
- Planned: jamming_and_emp.md "Three ways to lose your tools" and "Jammers".
- Opened: jamming_and_emp.md.
- Found under: "Three ways to lose your tools" (Ability lock column) and "Jammers" / "Guided rockets in a jamming field".
- Answer:
  - Refused while you stand in a lit field (and for a stabilising delay after you leave: 0.75 s, sector jammer 1.25 s): the ship-module abilities on H, and the sub-weapon rockets on K. A refused press is consumed and spends nothing (no energy, no cooldown). EMP Blast also cannot be pressed while locked. The Boost Drive follows its key: it is on H in Assault, so it is locked there, but on Shift in Open Space, so it is not.
  - Still works: main weapon, movement, boost (Shift), dash, warp, weapon switch, and passive modules. Cooldowns keep counting. Bullets are unaffected, but every guided rocket (yours and theirs) flies straight inside the field.
- Verdict: found.

## Q13
- Planned: jamming_and_emp.md "Hijacked rockets".
- Opened: jamming_and_emp.md.
- Found under: "Hijacked rockets" and "Stats".
- Answer: The hijacked rocket explodes beside you for only 18 damage, radius 40 px, "never the full rocket hit". Against an enemy it still does its full 100, so you can lure it into another ship.
  - It flies at 380 px/s, turns at 1.6 rad/s, lasts 2.5 s, arms after 0.25 s and once it is 60 px from you. At most three rockets are claimed per pulse.
  - It ends when: you shoot it down with a bullet (one bullet; a rocket does not work), you turn out of its way until it gives up (timeout), you lure it into an enemy, it runs out of time, or you kill the Hacker (every rocket it claimed fizzles at once). Rockets inside a jamming field cannot be claimed. The straight Missiles Barrage cannot be hijacked.
- Verdict: found.

## Q14
- Planned: destructible_parts.md, the heading "Parts that cannot be destroyed" and the Stats table.
- Opened: destructible_parts.md.
- Found under: "Parts that cannot be destroyed" and "Stats" (the `max_health` = 0 row).
- Answer: A part with `max_health` 0 is indestructible: it has no health to lose.
  - It never becomes a wreck. It takes any hit that reaches it, and nothing is ever taken from it.
  - It is open only when the ship opens it. Closed, it refuses like any locked part. Open, it passes its `hull_share` of every hit to the hull. The Heavy Gunship's two vents are the only such parts (`hull_share` 1.0), so a shot through an open vent's edge hurts the hull twice.
- Verdict: found.

## Q15
- Planned: destructible_parts.md "Locked parts", and then the code page global_combat.md "Destructible parts" for the direct damage emitters.
- Opened, in order: destructible_parts.md, global_combat.md ("Destructible parts" section, read in parts).
- Found under: destructible_parts.md "Locked parts" ("Whatever hits it, from a bullet to the Plasma Nova") and global_combat.md "Destructible parts" ("The hit decision").
- Answer: Yes, against all three. "A locked part ignores every damage and emits `deflected` (white ping): the only guard against the direct emitters (beam, nova, level `LaserRay`), which skip both hurtbox filters."
  - It loses no health and flashes white. The shot is not used up (a bullet flies on). The player's Mining Laser and the Plasma Nova both refuse it, and enemy beams skip it.
  - Caveat: a LASER-only part (one that filters by damage type, not a locked one) is still hurt by the nova.
  - The level `LaserRay` is not named on the system page. It only appears in the code page, and hazards.md says level lasers hurt only the player's side anyway.
- Verdict: found (2 pages).

## Q16
- Planned: boss_phases.md "The ladder" and its Stats table, then global_combat.md "Boss phase ladder" for float handling.
- Opened, in order: boss_phases.md, global_combat.md ("Boss phase ladder").
- Found under: boss_phases.md "The ladder" ("exactly at its value, not one point above it"; healing does not undo a step); global_combat.md "Boss phase ladder".
- Answer: It enters at 29. A HEALTH rule holds at `current <= ratio * max` plus 1e-6 slack, "so 0.29 x 100 enters at 29".
  - It cannot step back after a repair. The ladder is one-way: "healing a hull or a part does not undo a step". A later phase never skips the one before it, and one hit can pass two steps in order.
- Verdict: found.

## Q17
- Planned: boss_phases.md "The exhaust wake", then global_combat.md "Capital-ship exhaust trail".
- Opened, in order: boss_phases.md, global_combat.md.
- Found under: boss_phases.md "The exhaust wake" ("It never hurts its own side") and global_combat.md "Capital-ship exhaust trail" ("Puffs never hurt or steer `owner_group`").
- Answer: No to both. The ship, its escorts and everything in its group fly through the puffs unharmed. Their avoidance ignores the puffs too, so they are not steered. (Other, non-group ships do steer around it.) The engine wake is also left out of `Hazards.dangers_around()` by design.
  - Caveat: boss_phases.md ("the AI of the others steers around it") is ambiguous. The code page makes it clear: `owner_group` is neither hurt nor steered.
- Verdict: found (2 pages).

## Q18
- Planned: boss_phases.md "The ram", then global_combat.md "Capital-ship ram" (boss_phases does not say who decides the stop).
- Opened, in order: boss_phases.md, global_combat.md.
- Found under: global_combat.md "Capital-ship ram", the bullet starting "The mover decides how a charge ends".
- Answer: The mover decides. `RamCycle` only lets the boost run out. The Dreadnought's mover has no limits, so it stops at once. A mover with a `braking` limit coasts on: at 560 px/s and the Carrier's 40 px/s^2 it would coast "3.9 km" (as the page writes it; 560^2/(2*40) = 3920 px, so the unit in the doc looks off).
  - A ship with a braking limit must call `mover.halt()` or it coasts for kilometres. `CarrierBrain._on_ram_step()` calls `mover.halt()` on every step but CHARGE, so the Carrier does not coast in practice.
- Verdict: found (2 pages).

## Q19
- Planned: squads.md "Roles".
- Opened: squads.md.
- Found under: "Roles" (and "The attack window").
- Answer: Roles are worked out again every time a ship joins, leaves or dies. The nearest ship leads, the next two nearest are the flanks, and the rest are at the back. After any death a survivor can find it has a new role and a new place to go to. If the lead is replaced, the attack window closes at once and the point the pair was aiming at is dropped, so the new lead starts clean.
  - The recompute is a full re-sort by distance each time (the lead is not kept), as the code page explains.
- Verdict: found.

## Q20
- Planned: squads.md (Implementation), then global_enemy_ai.md "SquadController" (the squads page links to it).
- Opened, in order: squads.md (it only says "the role board of one group"), global_enemy_ai.md (top and SquadController).
- Found under: global_enemy_ai.md "SquadController", the bullet "Membership is weak and members hold the only strong reference to the board".
- Answer: The spawner must store only a `WeakRef` to the `SquadController`. It is a `RefCounted`. Members hold the only strong reference. `join()` connects `member.tree_exiting -> leave(member)`, but that connection does not keep a `RefCounted` alive in this Godot version, so the board dies once every member drops its own reference. `WaveManager` is the example (see assault_levels.md "Spawning").
  - A strong reference in the spawner would break the design's lifetime: the board would outlive its members instead of dying when the last one goes. This reason is implied rather than stated outright; I inferred it.
- Verdict: found (the reason is partly inferred).

## Q21
- Planned: enemy_behaviour.md "Assault" and "Stats" (the game reference row: "how long they fight and when they leave").
- Opened: enemy_behaviour.md.
- Found under: "Assault" and "Stats" (the families table).
- Answer: Time limit counted from appearance: Ram Corvette 4.0 s, Sniper 9.0 s, Bomber 8.0 s (the Sniper's and Bomber's values come from the config script defaults). When time is up, the ship stops fighting, flies away from the arena at its exit speed (Ram 560, Sniper 320, Bomber 260 px/s) and is freed once it crosses the edge.
  - It counts as an escape, not a kill ("see scoring"; I did not open scoring.md, so how many points an escape pays, if any, is not stated here).
  - A started attack is finished first: the Ram its charge, the Sniper its aim. Most ships don't begin an attack they couldn't end before their time is up.
- Verdict: found (the exact score of an escape is only pointed to).

## Q22
- Planned: enemy_behaviour.md "Assault" and "States".
- Opened: enemy_behaviour.md.
- Found under: "Assault" ("No idling") and "States" table.
- Answer: No. Idle, Noticing and Returning are "Open Space only". In Assault a ship that thinks for itself fights from the first moment: no idling, no notice range, no blink, no let-go range. It has a time limit (`EngagementBudget`) and a Leaving state instead. `anchor_idle.gd` "decides when a hub ship idles, notices, fights and returns", although "every brain builds its idle through `EnemyBrain.new_anchor_idle()`". The tests also state that a budget is never active in Open Space.
- Verdict: found.

---
## Navigation problems hit
1. Q2 (the temporary-health trap): the game reference sends "Temporary hull" to global.md#pickups, and the health_and_armour page has a "Temporary health" section that says nothing of persistence. The answer sits only in global_combat.md "Health", which health_and_armour links only as code. I reached it by guessing the module page. A one-line pointer in health_and_armour "Temporary health" or Stats (the `stack_hp` row) would help.
2. Q8: hazards.md says "what is registered as a danger" and names no contract. Its Implementation section lists the scripts and the module page but not the heading `#the-hazard-contract`.
3. Q15: destructible_parts.md "Locked parts" says "whatever hits it" but never mentions the level LaserRay. Only the global_combat code section names it.
4. Q18: boss_phases.md says nothing about who decides between stopping and coasting. Only global_combat "Capital-ship ram" does. Its "3.9 km" looks like a unit slip (px).
5. Q1: health_and_armour is internally uneven. The Ram hull "refuses everything ... including a beam or a Plasma Nova", while "What goes past a shield" says direct damage "ignores both shields and plates".
6. Q20: nothing says outright why a strong reference fails. The reader has to infer it from "members hold the only strong reference".
7. Q10: the prose says only "a few wrecks" and the numbers live in the Stats table on the same page. This is fine, but the numbers are easy to miss.
8. The game reference has no row for the bullet pool. BULLET_POOL.md was found only through the docs/README map. The "Projectiles" row goes to projectiles.md, which is not the page with the pool rule for player bullets.
9. global_combat.md is large and has a table of contents but no line numbers. To reach "Capital-ship ram" I had to read in blocks from line 70 onward.
10. Q21: the "Stats" table and a second table say some Assault time limits come from "config script defaults" rather than the resource. It is easy to misread which values are authoritative.

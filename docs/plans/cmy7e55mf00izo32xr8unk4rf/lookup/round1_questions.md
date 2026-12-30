# Round 1 questions (written from the OLD text at commit 01e09660)

Source keys: assault.md = docs/architecture/modules/assault.md, global.md = docs/architecture/modules/global.md,
open_space.md = docs/architecture/modules/open_space.md, BULLET_POOL.md = docs/BULLET_POOL.md,
internals = docs/assault-spawning-scoring-internals.md, roster = docs/enemy-roster.md,
RACE_HAZARDS.md = assault/scenes/race/track/RACE_HAZARDS.md. Line numbers are of the old file at 01e09660.

Q1 [health_and_armour, player]: A Ram Corvette's armour plates shrug off your normal gun. Which kinds of hit actually break a plate, and what happens to every other hit?
A: A plate breaks on damage type ROCKET, or on a projectile that answers is_high_impact() (the Sniper Shot, i.e. unlimited pierce). Anything else is deflected (the plate emits deflected). (global.md:243-246)

Q2 [health_and_armour, trap]: You persist the player's temporary-health buffer and, on load, recover the size of one stack as max_temp / MAX_STACKS. What goes wrong, and what should be saved instead?
A: That division inverts an invariant the component may change and truncates toward zero, silently handing back a smaller pool than earned. Save stack_hp and feed it back through restore(current, saved_stack_hp). (global.md:169-171)

Q3 [projectiles, player]: You fire an ordinary bullet at (a) an enemy covered by a directional enemy shield and (b) an armoured hull with a destructible part behind it. What happens to the bullet in each case?
A: (a) The shield absorbs and consumes the bullet ("the shield eats bullets"; a pierce charge is spent). (b) The hull deflects it: the bullet flies on at full damage with no pierce charge spent, so it can reach the part behind. (global.md:270-276, 232-236; assault.md:820-826)

Q4 [projectiles, dev]: Are the player's bullets pooled, and what frees them? Why is the free not simply built into the bullet script?
A: Not pooled. WeaponBehavior._launch() spawns them and calls Bullet.free_when_offscreen(), so each owns its lifetime and frees itself at the viewport edge. The free is opt-in because AllyFighter pools the same bullet scene. (assault.md:814-818)

Q5 [projectiles, trap]: A dev sets persist_after_owner_death on a pool whose projectile has no lifetime limit of its own. What goes wrong, and which enemy round family does NOT outlive its shooter?
A: The handed-over projectiles keep ticking in the container forever (a leak): each projectile in a persisting pool must carry its own lifetime cap (bombs 16 s/1800 px, mine 10 s backstop...). The normal enemy round family (incl. the Sniper's rail round) still vanishes with its shooter (cancel_active). (BULLET_POOL.md:205-213, 218-219)

Q6 [attack_warnings, player]: A small light on an enemy turns white. What is it telling you, and what do yellow and red mean?
A: White (COMMIT) = the aim is frozen ("locked on, move now"). Yellow (CHARGING) = winding up. Red (ARMED) = the threat is live. (Also orange = overheating / critical reactor, cyan = sustaining a shield.) (global.md:710-718)

Q7 [attack_warnings, trap]: Can a feint (a fake attack) ever show the white light? And is the hull itself ever tinted to show the attack state?
A: No: a feint may only ever show CHARGING (yellow). A hull is never tinted by state; the state lives only in the small light. (global.md:720)

Q8 [hazards, dev]: What must a node do to count as a hazard that ships steer around and feel?
A: Answer duck-typed hazard_info() -> HazardInfo, call Hazards.register(self) in _enter_tree() and Hazards.unregister(self) in _exit_tree(). A pooled hazard (a mine) registers on launch() instead. Hazards are sampled by the body; a hazard never writes a ship's velocity. (global.md:1002-1010)

Q9 [hazards, trap]: An enemy is mid committed attack (a boost) or flies on a drawn route when a gravity well lies in its way. Does its hazard avoidance steer it round?
A: No. A boost() (every committed attack) ignores avoidance, and a route ship ignores avoidance (it flies its path). (roster.md:715-717; global.md avoidance stage "skipped while boosting" 1021)

Q10 [wrecks_and_cover, player]: How many enemy wrecks can be alive at once in Assault and in Open Space, and what happens to the oldest when the cap is hit?
A: 4 in Assault, 8 in Open Space; the oldest (by sequence number) is retire()d (fades out). Pieces of one capital-wreck piece_group count as one entry. (assault.md:1205-1206)

Q11 [wrecks_and_cover, dev]: What does the game need so that a destroyed enemy leaves a wreck behind?
A: The enemy must have a brain (legacy enemies leave none), the level must contain a HazardContainer (group hazard_container), and wreck_chance must be above 0; the roll uses the brain's seeded rng. With no container or chance 0 nothing is drawn. (assault.md:1200-1204)

Q12 [jamming_and_emp, player]: You are inside a lit jammer field. Which of your actions are refused, and which still work?
A: Refused: the H ability press (Boost Drive in Assault) and the special-weapon rocket launch. Still work: Open Space Shift boost, switch_weapon, primary fire, movement, dash, warp, passive modules. (global.md:1054-1058)

Q13 [jamming_and_emp, player]: A hacker hijacks your homing rocket and turns it on you. How much damage can the hijacked rocket deal to you, and what ends it?
A: Its blast hurts you for 18 (never 100). It can be shot down or lured into an enemy, and fizzles after 2.5 s. (assault.md:863)

Q14 [destructible_parts, dev]: What does setting max_health to 0 on a large enemy's part mean?
A: The part is indestructible: damage is still reported and forwarded (to the host via hull_share), but the part is never destroyed. (global.md:323-324)

Q15 [destructible_parts, trap]: A boss part is locked (invulnerable). Does it protect itself against a laser beam, a Plasma Nova or a level LaserRay?
A: Only by its own check: those direct emitters skip both hurtbox filters, so the part itself ignores every damage while locked and emits deflected (white ping); that is the only guard. A LASER-only part is still hurt by the nova. (global.md:331-335)

Q16 [boss_phases, dev]: A boss phase fires "when the host's health is at or below 0.29 of 100". At which health value does it enter, and can it step back after a repair?
A: It enters at 29 (the rule is current <= ratio x max with a 1e-6 slack). It never steps back: a repair never steps back, a later phase never jumps its predecessor. (global.md:376-380)

Q17 [boss_phases, player]: Does the burning exhaust trail of a capital ship (Dreadnought, overloaded Carrier) hurt its own escorts or steer them?
A: No: the engine_wake puffs never hurt or steer the owner_group (the ship's own set). (global.md:466-470)

Q18 [boss_phases, trap]: A capital ship's ram charge ends. Who decides whether it stops at once or coasts, and how far can a Carrier coast?
A: The mover decides: RamCycle only lets the boost run out. The Dreadnought's mover has no limits and stops at once; a mover with a braking limit coasts (560 px/s at the Carrier's 40 px/s^2: 3.9 km), so CarrierBrain calls mover.halt() on every step but CHARGE. (global.md:452-455)

Q19 [squads, player]: One member of a fighter squad dies. What happens to the roles of the survivors?
A: Roles are fully recomputed on every join/leave: members are re-sorted by distance to the target and LEAD / FLANK_LEFT / FLANK_RIGHT / REAR reassigned from scratch, so the closest steals LEAD; a brain must expect its role (and station) to change after any death. (global.md:573-580, 609-611)

Q20 [squads, trap]: A spawner wants to keep one squad board (SquadController) alive across spawns. What must it hold, and why does a normal strong reference fail the design?
A: Only a WeakRef: members hold the only strong reference to the board; membership connects tree_exiting but that does not keep the RefCounted alive. (WaveManager stores a key -> WeakRef map.) (global.md:596-601; assault.md:162-170)

Q21 [enemy_behaviour, player]: In Assault, how long does a brain-driven Ram Corvette, Sniper or Bomber stay in the fight before leaving, and how is its leaving scored?
A: One attack per life, limited by engage_seconds: sniper 9.0 s, ram 4.0 s, bomber 8.0 s (Razor Drone budget 9 s). It leaves with was_killed false and counts as an escape. (assault.md:757, 708; global.md:960-973)

Q22 [enemy_behaviour, trap]: A dev expects the idle -> notice -> combat -> returning machine (AnchorIdle) to run on an Assault enemy. Does it?
A: No. In a world with an arena provider (EnemyWorld.arena(tree) != null) the brain starts straight in combat; Assault never builds an AnchorIdle (the EngagementBudget is active instead). (global.md:678-679, 664-665; assault.md:716-720)

Q23 [waves_and_layouts, player]: In an ENEMIES_CLEARED section the arena is momentarily empty but a delayed spawn is still pending. Does the section end?
A: No. The ENEMIES_CLEARED wait also waits for pending_count() == 0. On the timeout the container is freed and the pending list is kept (a pending spawn appears in the next section). (assault.md:235-239)

Q24 [waves_and_layouts, trap]: A dev puts a Bomber (or a Missile Corvette) in an ENEMIES_CLEARED section. What goes wrong, and which check catches it?
A: Their persistent ordnance / rockets sit in the enemy container and would hold the section open. Layout lint L8 clears_in_time fails it. (assault.md:759-760, 767-768)

Q25 [enemy_routes, dev]: In which coordinate space is a route's curve authored, and what is the default route speed?
A: In view pixels: (0, 0) = top-left of the 1280 x 720 frame, +y down, no WORLD_SCALE. Default speed is 240 px/s. (assault.md:254-257)

Q26 [enemy_routes, trap]: A level author wants a Bomber to drop mines at a place that stays put when a route template is placed elsewhere. Where must the moving action hang: on a time cue or on a stop?
A: On a hold-0 stop, never on a time cue (placing the template at another point only changes the first leg, so the action stays at the same spot). (assault.md:436, 649-651)

Q27 [skill_challenges, player]: What are the two skill challenges of level 1, and what do they pay?
A: ASTEROID CORRIDOR (10 s into deep_space, 4 s long, clean +500 / partial +150) and BULLET WEAVE (70 s into planet_approach, 5 s, clean +700 / partial +200). Both have hazard_pattern null, so the window overlaps wave enemies. (internals:350-358)

Q28 [skill_challenges, dev]: Which skill-challenge result gives a combo boost, and how big?
A: Only a clean result (no damage taken): combo += combo_step * 3.0 (capped at combo_cap) and the decay timer resets. A partial result adds score but does not touch the multiplier. (internals:333-346)

Q29 [difficulty, player]: Does playing on Hard give enemies more health, damage or speed? What does difficulty change?
A: No. It changes behaviour numbers on the enemy's private config copy (warning/telegraph lengths, attack periods, target prediction, how many attacks a boss runs at once), never HP, damage, speed, size or reach. Route ships in a level always fly Normal; a level changes through what its layout spawns/cues. (global.md:1401-1403; assault.md:487; roster.md:68-73)

Q30 [difficulty, trap]: A level designer adds a difficulty-only extra spawn in the middle of an existing wave. What goes wrong with the seeds, and where should it go?
A: Adding a masked spawn takes a place in the seed_index count, so it moves the Normal seeds of the spawns after it. A new difficulty-only spawn goes last in an existing wave. (assault.md:494-497)

Q31 [encounters, player]: After I clear a patrol group in the hub, when does it come back?
A: An ambient encounter respawns 150 s after being CLEARED (respawn_seconds), but only while the player is beyond its reach + 1200 px; same definition and anchor. The boss encounters have respawn_seconds 0. (open_space.md:355)

Q32 [encounters, dev]: How is a hub group's leash radius computed, and what grace/search times does a plain member get?
A: leash = clamp(largest non-bespoke lose_radius + 800, 1800, 3000); grace 2.0 s, search 5.0 s, re-engage notice x 0.5, a 1000 px no-search disc round the hub origin. Bespoke members (Carrier, Space Fortress, Dreadnought, Twin-Laser Drone) get an all-default tether (leash 0). (open_space.md:324)

Q33 [encounters, trap]: A dev wants to despawn far-away hub enemies to save performance, by camera, screen or distance. Why not?
A: Never remove an Open Space enemy by camera, screen or distance. The director's _tick_cleanup() is the only non-death removal path (plus the Salvage Drone's own warp-out): a DYNAMIC encounter is dropped on CLEARED and cleaned after cleanup_seconds 30 of dwell with the player far and nobody engaged. (open_space.md:355, 354)

Q34 [race, player]: How do you slow down in a race to time a laser beam, and by how much?
A: Hold the race_brake action (Left Shift): the player's cruise_factor drops to brake_throttle 0.3; release = full speed. Horizontal lasers cannot be dodged laterally, you time them. (assault.md:1323-1326; RACE_HAZARDS.md:134-137)

Q35 [race, dev]: What are the default timings of a race laser and how long is its beam?
A: warn_duration 1.1 s (telegraph), active_duration 1.2 s (lethal), off_duration 1.8 s (dark, the only crossing window); beam length = segment_count 8 x 128 px. (RACE_HAZARDS.md:119-124)

Q36 [race, trap]: A wall is authored just ahead of a dash panel in the same lane. What happens if you take the panel, and how do AI racers treat that panel?
A: The panel lunges you (panel_lunge 650) into the wall: rocket-or-die. Every AI panel-seeker refuses such "trapped" panels (sensors.panel_is_trapped(), filtered in nearest_panel_ahead()); lasers are excluded because they pulse. (assault.md:1327-1329; RACE_HAZARDS.md:128-133)

Q37 [bullet_pool, dev]: What does cancel_active() do to a pool's capacity, and why does a dying Space Fortress call it?
A: It frees every in-flight bullet instead of recycling, so the pool permanently shrinks (capacity is not recovered). The Fortress lingers 2.4 s after its core dies, so FortressBrain.silence() calls it on the ring pool; otherwise the corpse keeps a ring of live bullets that kills the player and holds ENEMIES_CLEARED open. (BULLET_POOL.md:178-199)

Q38 [bullet_pool, trap]: A shooter's pool runs dry. What does acquire() do, and how often is the warning printed?
A: It returns null and the shot is silently dropped; the "Pool exhausted" warning is printed only the first time that pool runs dry (and again only under --verbose). Hence pool sizes are pinned by tests, e.g. the Fighter's AimedPool 20 = 5 x ceil(4.67 / 1.2). (BULLET_POOL.md:312-314; global.md:1096-1098)

Q39 [enemy_rounds_rockets, player]: An enemy rocket hits an enemy ship, and another explodes next to you. Which part of a rocket hurts whom?
A: The impact hurts enemies, enemy ordnance, Ram plates and asteroids; the blast (ContactBlast, layer 256) is the only thing that hurts the player or allies. A player bullet or missile and a rocket destroy each other with no blast; rockets ignore each other; an armoured hull lets a rocket through. (roster.md:866-870)

Q40 [enemy_rounds_rockets, dev]: A launcher counts its rockets' expired signal. What lag must it allow after a detonation or shoot-down, and why?
A: expired goes out two physics ticks after a detonation or shoot-down (the rocket is hidden and its shapes disabled meanwhile), because a pool recycles by re-parenting and an Area2D re-emits area_entered for an overlapping area re-entering the tree until the server delivered the exit. A lifetime fizzle emits at once. (BULLET_POOL.md:235-238; roster.md "Launcher contract" bullet after line 870)

Q41 [level_tools, dev]: A layout spawn's first route point lies inside the visible frame. Which lint rule fails, and what margin is required?
A: L2 no_pop_in (ERROR): point 0's hull must be outside spawn_views() by >= edge_margin 16 px (a rectangle uses its half-size; the Carrier needs 140 + 16 px). (assault.md:558)

Q42 [level_tools, trap]: In the timeline dock you switch the difficulty preview to Hard. Is that saved with the scene, and does it create an undo step?
A: No: it is view state. AssaultLayout.preview_difficulty is not exported (never saved), adds no undo action and does not mark the scene modified; masked spawns are only drawn dimmed. (assault.md:627-633)

Q43 [hub_map_and_recipe, dev]: How do you add a new ambient patrol group to the hub without moving the other groups' random seeds?
A: Add an entry to EncounterCatalog.hub_ambient(), appended after the last draw so earlier seeds do not move; ring and bearing are exports on sector_hub.gd; patrol_anchor and rng_seed are set before add_child(); then add it to the clearance test's _patrol_groups() and move its composition, seed and count rows. (open_space.md:311)

Q44 [hub_map_and_recipe, trap]: Where must a JammingStructure and a hazard / wreck / minefield be placed in the hub, and how far must hazards stay from patrols and pickups?
A: A JammingStructure is a child of EnemyContainer, never of TacticalSpace. A hazard, wreck, minefield or EMP zone is a child of TacticalSpace (or HeavyGround), at least patrol idle ring + perceive_radius + 100 px from every patrol, and its radius + 300 px from the spawn, triggers and pickups. (open_space.md:313-318)

# Round 2 questions (written from the OLD text at commit 01e09660)

Source keys: assault.md = docs/architecture/modules/assault.md, global.md = docs/architecture/modules/global.md,
open_space.md = docs/architecture/modules/open_space.md, BULLET_POOL.md = docs/BULLET_POOL.md,
internals = docs/assault-spawning-scoring-internals.md, roster = docs/enemy-roster.md,
RACE_HAZARDS.md = assault/scenes/race/track/RACE_HAZARDS.md. Line numbers are of the old file at 01e09660.
None of these repeats a fact asked in round 1. Spot-checked against current code: shield defaults, pool container order, Hacker pulse 1.6 s,
laser-column defaults, route limit 60 s, AnchorIdle 1.25 rule, phase-ladder "at least 2" rule, popup texts, mask 15, Easy budget,
RaceWall HP 60, Missile Corvette pools, rail round 2200 / 28, cluster 4 / 36 deg, HeavyGround positions, undo context.

Q1 [health_and_armour, player]: A directional (arc) enemy shield has soaked some of your shots but has not broken. By default, how long after your last absorbed hit does it begin to refill?
A: `regen_delay` 3.0 s, restarted by every absorbed hit (then it refills empty to full linearly over `regen_seconds` 1.5 s). (global.md:281)

Q2 [projectiles, dev]: A pooled shooter has no container set on its pool. In what order does the pool decide where its in-flight bullets live?
A: 1) the `container` export if set; 2) the nearest ancestor in group `projectile_container` (the level's enemy_container, the hub's EnemyContainer, a boss's escort container); 3) else the grandparent (pool -> ship -> container), printed only under --verbose. (BULLET_POOL.md:34-38)

Q3 [attack_warnings, player]: Besides an explosive wreck's burning fuse, which enemy shows a white light although no aim is being frozen, and for how long?
A: The Hacker Frigate, for its whole 1.6 s Hijack Pulse ("the pulse is out"). (global.md:726-727)

Q4 [hazards, dev]: In a drawn Assault level, a laser-columns event is placed with no overrides. What are its default warning and lethal (active) durations?
A: warn 3.0 s, active 4.0 s. (assault.md:459)

Q5 [wrecks_and_cover, dev]: The hub carries a separate patch of ground so the Heavy Gunship's hazard and cover behaviour can be met in play. What node holds it and what is in it?
A: `HeavyGround` (a Node2D at the hub origin beside TacticalSpace): a second gravity well at (-2900, 395), 780 px from the Gunship's anchor, and one permanent station-module derelict (r 45) at (-2130, 690). Both are scene nodes, so no patrol seed moves. (open_space.md:279)

Q6 [jamming_and_emp, trap]: You fly out of a lit jammer field. Do your abilities come back the instant you cross its edge?
A: No. The first tick outside is the exit tick and starts a stabilisation delay equal to that field's `stabilise_seconds` (no decrement that tick); only then do abilities return. (Overlapping fields report the largest `stabilise_seconds`; a timed lock such as an EMP ends with no stabilisation.) (global.md:1049-1052)

Q7 [destructible_parts, player]: You shoot off a gun part of a big enemy. Does the wreck of the part vanish, and does it block anything?
A: It stays (wreck sprite, explosion at the host's parent) until the host itself is freed, and it blocks nothing. (The cover a dead capital ship leaves is a separate thing, the capital wreck pieces.) (global.md:336-338)

Q8 [boss_phases, dev]: What authoring error does the boss phase-ladder validator report for a phase other than the first (START) one that changes only a single aspect (movement, attacks, ...)?
A: A non-START phase must change at least two aspects; one changing fewer than two is reported as an error. (global.md:379)

Q9 [squads, player]: A W formation of five fighters attacks as one squad. How many of the five actually shoot?
A: Three: LEAD plus two flanks. The two REARs only fly dry passes between windows and never fire. (roster:792; global.md:615)

Q10 [enemy_behaviour, trap]: A brain builds its idle-to-combat machine with a perceive radius that is equal to or larger than its lose radius. What happens?
A: The constructor rejects it: `push_error`, then `lose_radius = perceive_radius * 1.25` (the two radii give hysteresis on purpose). (global.md:631-632)

Q11 [waves_and_layouts, trap]: In the layout timeline editor panel, edits undo oddly and the editor prints "UndoRedo history mismatch". What was done wrong in the dock code?
A: The undo action was created without the edited scene's context, so it lands in the global history. It must be `create_action(name, UndoRedo.MERGE_DISABLE, layout)` so every edit is one undo action in the scene's own history. (assault.md:623-624)

Q12 [enemy_routes, dev]: What is the longest total travel time an authored enemy route may have before the layout lint reports an error, and which other paths does that limit also apply to?
A: 60 s (`max_route_seconds`); the same rule (L1 route_shape) also checks every launched ship's `RouteLaunchPath`. (assault.md:557, 598)

Q13 [skill_challenges, player]: When you finish a skill challenge with no damage taken, what popup text and colour appears, and what do you see if you survived but were hit?
A: Clean: "PERFECT! +N" in cyan (highlight size: 22 px font, 60 px float, 1.8 s). Partial: "SURVIVED +N" in orange (ordinary size). (internals:367-373, 390-391)

Q14 [difficulty, dev]: What is the default `difficulty_mask` of a layout spawn, cue or event, and what does a bit mean?
A: 15 (all four levels set). Bit = `1 << EnemyDifficulty.Level` (Easy, Normal, Hard, Very Hard); the compiler leaves out a node whose mask lacks the active level. Sections, waves and stops are never masked. (assault.md:489-491)

Q15 [encounters, player]: On Easy, what is the threat budget for random hub encounters, and which Carrier-bringing random encounter can still happen?
A: Easy's budget is 20 (Normal 30, Hard 38, Very Hard 45). Only `carrier_sniper` (threat 20; equality is allowed) can happen; convoy 25, carrier_escort 22, carrier_missiles 21 and strike_group 25 never roll. The hub's own patrolling Carrier exists at every difficulty. (roster:65-66, 71)

Q16 [race, player]: Can you break a wall on a race track with your normal gun? What breaks it and how much health does it have?
A: No: bullets (damage_type 0) do not. Only rockets/missiles (damage type ROCKET = 1) break it; it has 60 HP (about 1-2 warheads), then explodes and is freed after 0.7 s. (RACE_HAZARDS.md:45, 51-53)

Q17 [bullet_pool, trap]: A dev builds a shooter's BulletPool as a child of its attack controller node instead of a direct child of the enemy root. What goes wrong in a bare test harness (no container group above it)?
A: The pool falls back to its grandparent, which is then the ship: live bullets are parented under the ship and move with it. A pool must be a direct child of the enemy root, never of an AttackController. (BULLET_POOL.md:303-306)

Q18 [enemy_rounds_rockets, dev]: How many rockets does each of the Missile Corvette's four rocket pools hold, and what formula sizes them?
A: DumbPool 3, PursuitPool 6, ClusterPool 3, WarheadPool 4, each a direct root child with `persist_after_owner_death`; sized by `EnemyRocketScenes.pool_size_for(kind, config)` = count x ceil(max_time / salvo_period_min). (BULLET_POOL.md:230-231; assault.md pool_size_for line in the `enemy_rockets/` bullet)

Q19 [enemy_rounds_rockets, player]: How hard does the Sniper's rail round hit and how fast does it fly?
A: 28 damage at 2200 px/s (lifetime 4 s / 2400 px). (roster:820)

Q20 [enemy_rounds_rockets, trap]: A launcher's rockets can come back over its own hull and would hurt or detonate on it. What must the launcher answer to prevent that, and which two enemies do?
A: Duck-typed `rockets_pass_through() -> bool` true: the Heavy Gunship and the Carrier. Then the rockets neither hurt nor detonate on the launcher or its parts (the rocket's HitBox `exempt_host`); without it never put a launcher where rockets can overlap it, since `rocket_clear_radius()` covers only the launch. (roster:899; global.md:182)

Q21 [enemy_rounds_rockets, dev]: When an enemy Cluster rocket splits, into how many submunitions, in what fan, and who owns (pools) the submunitions?
A: 4 submunitions on a 36 degree fan (split within `split_distance` 260 px of the player or at `split_time` 2.0 s; no blast of its own). They are unpooled: the parent instantiates them into the container, connects `expired -> queue_free`, and each frees itself. (roster:862; BULLET_POOL.md:239-241)

Q22 [hub_map_and_recipe, dev]: You add a new `TurretGroup` (or laser fence) to the hub. Where does it go and what must you do in the hub's clearance test?
A: A child of `EnemyContainer`. The clearance sweeps (A and B) find it by themselves; you only move the row that counts one `TurretGroup`. (open_space.md:312)

Q23 [scoring, player]: In a wave of five ships you kill four and the fifth flies off. Is the wave-clear bonus paid, and what else happens?
A: No. An escape sets the tally escaped/resolved so the bonus can never fire (`if tally.escaped: return`); the escaper also multiplies the combo by 0.75 unless its config `counts_as_escape` is false (bonus drones). The bonus would otherwise be base_value_sum x (wave_clear_base_multiplier + per_enemy_bonus x expected). (internals:232-262)

Q24 [scoring, trap]: Why does a destroyed big asteroid announce its shards on a deferred call after `add_child`, and what was the symptom before?
A: `add_child` is deferred, so announcing at once made ScoreTracker connect to shards whose `_ready()` had not run: exported values like `score_value` still held the default 0. Two deferred calls go through Godot's FIFO MessageQueue, so `_announce_shard` runs after `add_child`. (internals:461-476)

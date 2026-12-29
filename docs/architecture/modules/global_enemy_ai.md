# Shared code: enemy AI, squads and difficulty

The code every enemy's behaviour is built from: brain and mover, squads and their messages, state lights, attack patterns, idle
motion, targeting and the difficulty seam. It was split off [the `global/` module](global.md).

**On this page:** [SquadController](#squadcontroller) · [AnchorIdle](#anchoridle) · [StateLight](#statelight) ·
[AttackController](#attackcontroller) · [SquadComms](#squadcomms) · [IdleProfile](#idleprofile) · [Enemy AI](#enemy-ai) ·
[EnemyWorld](#enemyworld) · [Target and line of sight](#target-and-line-of-sight) · [Going round cover](#going-round-cover) ·
[EngagementBudget](#engagementbudget) · [BurstClock](#burstclock) · [DubinsPath](#dubinspath) ·
[Enemy difficulty](#enemy-difficulty)

## SquadController

Source: `squad_controller.gd`.

`SquadController` (`class_name SquadController extends RefCounted`) is a **role board, not a
mover** — it holds `LEAD` / `FLANK_LEFT` / `FLANK_RIGHT` / `REAR` assignments for a group of
`Node2D` members and moves nothing itself, so it never touches the single-writer gate. It is
**event-driven**: roles are recomputed only inside `join()`, `leave()` and `release_lead()` —
there is no clock and no `_process`.

- `join(member)` / `leave(member)` (explicit and idempotent — route suspension calls `leave()`
  directly, same as a free) / `role_of(member)` / `members()`.
- **Assignment is a full recompute every time**, not an incremental fill: on any join/leave/
  release it re-sorts every current member by distance to `target_position_hint` (ties by join
  order) and reassigns LEAD/FLANK_LEFT/FLANK_RIGHT/REAR from scratch. LEAD always goes to
  whoever is currently closest — "the closest steals the token" is a **steady-state property**,
  not a one-time election. `release_lead(member)` is the one exception: it pins the releasing
  member to REAR for that call only, so a plain recompute cannot just re-elect the same member
  and stall the rotation.
- `update_target(position, heading)` is how members report `TargetInfo` to the board each tick
  (`target_position_hint` / `target_heading_hint`); left/right is the sign of
  `heading.cross(member_pos - position)`, falling back to the squad-centroid → target direction
  when the heading is zero.
- `claim_side(member, preferred: int)` / `release_side(member)` hand out one of four sectors
  (`Side.LEFT/RIGHT/FRONT/BACK`, relative to the target's heading) so two attackers don't
  converge on one point; if every sector is taken, the preferred one is shared. **`claim_side`
  and `role_changed` pass `Side`/`Role` as plain `int`, not the enum type** — Godot 4.6's static
  checker treats `SquadController.Side` named from outside the script as a different type from
  `Side` named from inside, so a caller passes `SquadController.Side.LEFT`-shaped values and
  compares/keys on the underlying int.
- `set_engaged(member, on)` / `is_engaged()` is shared *state*, not a message: it is how a whole
  hub squad wakes and returns together (§*AnchorIdle* below and
  [assault.md](assault.md) → *Enemy AI in Assault*). `attack_window_open` is set by the current
  LEAD entering its committed state so FLANKs know to start their own wind-up, and is cleared
  automatically whenever `_reassign()` changes who holds LEAD — not just on a clean end-of-burst.
- **Membership is weak** (a member that joins inside a tree is dropped by its own `tree_exiting`; while one that
  joined from outside any tree is on the board, every read also prunes `!is_instance_valid` entries — Ph12 t1, a
  bit-identical speed-up; the class doc names the two things that rule rests on) and **members hold the only
  strong reference to the board** — `join()` connects `member.tree_exiting -> leave(member)`, but
  that connection does not itself keep a `RefCounted` alive in this Godot version, so the board
  dies once every member drops its own reference. A caller that wants to keep a board across
  spawns (`WaveManager`, see [assault_levels.md](assault_levels.md) → *Spawning*) must store only a
  `WeakRef`.
- **Convergence fields (Ph3, `convergence_point` / `convergence_stage`).** Two plain data fields, *no clock*, for a pair
  of Gatlings that cross their streams: `convergence_point: Vector2` (`Vector2.INF` = unset) is the shared aim point
  the LEAD rewrites every tick while its window is open, and `convergence_stage: Dictionary` maps member → `0`
  answered / `1` ready / `2` stream done for the rendezvous. `_reassign()` clears both whenever the LEAD changes (the
  `attack_window_open` rule — the window and its point belong to the lead that opened them), and `leave()` erases only
  the leaving member's key. Brains read the *LEAD's intended side* through `members()` / `role_of()`; there is no
  further `SquadController` API.
- Brains read it through a duck-typed `actor.squad` property; `null` means "a squad of one".
  `EnemyBrain` itself gained nothing — this is entirely a brain-side convention.
- **Consumers:** the Swarm Drone (`swarm_drone_brain.gd`, Ph2), the Fighter (`fighter_brain.gd`, Ph3 t9) and the Gatling Interceptor (`gatling_interceptor_brain.gd`, Ph3 t11 — LEAD opens the window at SWING_IN, FLANKs answer from APPROACH / COOLDOWN / REPOSITION, the window closes on the *later* COOLDOWN). Each
  brain gives `attack_window_open` its own timing — the Fighter LEAD opens it on its RUN_IN entry and closes it on its
  own EXTEND entry, and FLANKs answer each window once; REARs fly dry passes in a slot between windows. Details beside
  each entity (`assault/scenes/enemies/fighter/ENEMY.md` → *Squad*). Every board role is recomputed by distance on
  every join/leave, so a brain must expect a role (and its station) to change after any death.

## AnchorIdle

Source: `anchor_idle.gd`.

`AnchorIdle` (`class_name AnchorIdle extends RefCounted`) is the **generic idle-around-an-anchor
→ combat handover** any brain can own — it decides *when* to fight, never *how to move*:

```
var state := anchor_idle.update(delta, actor.global_position, TargetInfo.player(tree))
# state is IDLE / NOTICING / COMBAT / RETURNING (int, same int-boundary reason as SquadController)
```

- **Two radii give hysteresis on purpose:** IDLE → NOTICING → COMBAT at `perceive_radius`;
  COMBAT only drops to RETURNING beyond the larger `lose_radius`, so a target drifting back and
  forth across `perceive_radius` alone never flips state. Construction rejects
  `perceive_radius >= lose_radius` (`push_error`, then `lose_radius = perceive_radius * 1.25`).
  RETURNING reaches IDLE within `home_radius` of `anchor` (the idle ring's own radius, not the
  anchor point) and re-enters NOTICING if the target comes back inside `perceive_radius`.
- `hold_combat` is an external reason to keep fighting (a squad mate is still engaged) — while
  true, COMBAT never drops to RETURNING regardless of distance. `force_notice()` moves IDLE or
  RETURNING straight to NOTICING (a squad mate perceived first).
- **The encounter lifecycle is opt-in (Phase 13 t2).** `EnemyBrain.new_anchor_idle(anchor, perceive, lose, notice, home)`
  builds the idle (every brain should call it instead of `AnchorIdle.new(...)`) and applies `EnemyBrain.tether` — an
  `EncounterTether` (`encounter_tether.gd`, plain fields, written by the encounter director before the first tick, never by a
  brain: `leash_radius`, `track_grace`, `search_seconds`, `reengage_notice_factor`, `engage_on_spawn`, `slot_index` /
  `slot_count`, `no_search_center` / `no_search_radius`; every default is off). **With no tether, or an all-default one, the
  machine is exactly the four transitions above** (tests/unit/test_anchor_idle.gd's differential row: 4000 ticks x 3 seeds
  against a reference model). `update()` still returns the four-state `State`; `lifecycle()` is the richer view,
  `Lifecycle { IDLE, NOTICING, VISIBLE, FAR, SEARCHING, REENGAGE, RETURNING, LEASHED, REGROUPING }` (append-only; SEARCHING, LEASHED
  and REGROUPING report RETURNING, REENGAGE reports NOTICING). Transitions, in order:
  1. **Leash first** (`leash_radius > 0`; NOTICING / COMBAT / SEARCHING / REENGAGE, actor beyond the leash from `anchor`) →
     LEASHED, overriding `hold_combat`. LEASHED ignores `perceive_radius` and `force_notice()` and ends **only within
     `home_radius`** of the anchor (→ IDLE): returning inside the leash circle is not home, which is the anti-flap rule.
  2. **Track grace, then search:** COMBAT, `hold_combat` false, target beyond `lose_radius`, not inbound → keep COMBAT (FAR) for
     `track_grace` s (re-entering `lose_radius` restarts it); then, with `search_seconds > 0` → SEARCHING at `last_known` (the
     target's position that tick, pulled onto 0.9 x leash when beyond it), else RETURNING. No target, or a target inside the
     no-search disc → straight to RETURNING.
  3. **SEARCHING:** target inside `perceive_radius` → REENGAGE (NOTICING for `notice_time x reengage_notice_factor`); after
     `search_seconds` → an ordinary RETURNING.
  4. RETURNING and IDLE as before, except IDLE with `hold_home` true (written only by `Encounter`'s unit leash) never notices.
  5. **REGROUPING (Phase 14 t7, plan §2.7):** `regroup(point, seconds)` (called only by `Encounter`, on `FORMATION_BROKEN`) turns a NOTICING / VISIBLE / FAR / REENGAGE member into a
     pulled-together RETURNING one: `regroup_point`, `is_regrouping()`, and `lifecycle()` reports **REGROUPING as its own value, never RETURNING** (the fighter's stored
     reaction slot survives exactly the interludes that are not IDLE / home-bound RETURNING / LEASHED). It is a no-op from IDLE, RETURNING, SEARCHING and LEASHED; it does not
     perceive (a player inside `perceive_radius` does not end it); `force_notice()` / `notify_damaged()` leave it alone; the leash still applies (beyond it → LEASHED, which clears
     it, as does `order_return()` and `force_combat()`); and it ends by its own clock (`seconds` of ticked time, 2.5 s from the encounter) into REENGAGE. `EnemyBrain.return_home()`
     flies `mover.regroup()` to `regroup_point` (this member's ring slot about it) while `is_regrouping()`; a committed phase (a ram's CHARGE, a burst) finishes first, as for any RETURNING.
     With no `regroup()` call the machine is exactly Phase 13's. `Encounter` lists REGROUPING in `_ENGAGED_LIFECYCLES` only (engaged, boost sensor running, never calm, never a unit-re-engage trigger)
     and calls `regroup(centroid of the live combat members, REGROUP_SECONDS)` on every live member with a leash on the tick it posts `FORMATION_BROKEN`; a bespoke member (no leash) is never ordered, and with
     `comms_enabled` false nothing breaks, so nothing regroups. Tests: `test_anchor_idle.gd` (REGROUPING rows), `test_encounter_tether.gd`, `test_encounter_lifecycle_brains.gd` (stub, scout + fighter + support, comms-off twin, ram, regrouping fighter).
  Calls: `force_notice()` (SEARCHING → REENGAGE; no-op while LEASHED), `force_combat()` (any state → COMBAT, an adopted
  engaged child), `engage_inbound()` (IDLE → NOTICING and COMBAT does not drop on `lose_radius` until the target first comes
  within it, or 20 s from the call), `order_return()` (any state but IDLE → LEASHED; the encounter calls it only on the tick another
  member *enters* LEASHED), `notify_damaged(actor_pos)` (SEARCHING / RETURNING / LEASHED → REENGAGE, but only with no leash or
  inside 0.75 x leash). `return_point()` is `last_known` while searching, else `anchor + Steering.ring_slot(slot_index,
  slot_count, slot_spacing)`; a plain-shape brain's RETURNING request is `EnemyBrain.return_home(idle, patrol_anchor, speed)`
  (no tether → `arrive(patrol_anchor)` as before, searching → `arrive(last_known)`, a ring of more than one →
  `EnemyMover.regroup()`). Open Space only (Assault never builds an `AnchorIdle`). All 17 brains build their idle through it; the 13 plain-shape families request RETURNING through `return_home()`.
- **Phase 13 movement primitives and threat (t1, t4).** `Steering.regroup(pos, vel, anchor, index, count, spacing, speed, decel)` arrives at `anchor + Steering.ring_slot(...)` (a ring of more than one, so a squad spreads instead of stacking; `EnemyMover.regroup()` wraps it, consumer `EnemyBrain.return_home()`); `Steering.lead_target(pos, target: TargetInfo, speed, t_min, t_max)` is the intercept point (`EnemyMover.lead_target()`; no migrated consumer, fighters keep `TargetInfo.aim_direction()`); `formation_slot` is Ph2's. `ShipConfig.threat_cost` (Scoring group, 0 = non-combatant) is the cost the encounter director's difficulty budget reads (table in `docs/enemy-roster.md`). Tests: `test_steering.gd`, `test_enemy_mover.gd`, `test_threat_cost.gd`.
- **It never snaps a velocity.** The handover is a state change only; the brain's own request and
  the mover's `acceleration`/`braking` produce the actual turn. Idle ticks are a squared-distance
  check only — no `TargetInfo` prediction, no squad query — so idling is cheap.
- **Assault skips it entirely:** a brain in a world with a provider (`EnemyWorld.arena(tree) !=
  null`) starts straight in combat, because the level has already decided the fight is on.
- The idle *motion* (the ring's drift, brakes, reversals, boosts) is the brain's own request, not
  `AnchorIdle`'s — see [assault.md](assault.md) → *Enemy AI in Assault* and each drone's
  `ENEMY.md` for the exact per-enemy shape.

## StateLight

Source: `state_light.gd`.

`StateLight` (`class_name StateLight extends Node2D`) is the **one small light** an enemy shows
to telegraph its own attack intent (IDEAS §21.1 — one gameplay light per state, never a recoloured
hull): `set_state(OFF | ARMED | CHARGING | COMMIT | VENTING | SHIELDED)` maps to invisible / red / yellow / white / orange / cyan
(`VENTING_COLOR`, `SHIELDED_COLOR`; the enum is append-only), and
`blink_once()` flashes CHARGING for `BLINK_SECONDS` then restores whatever state was active
before the call (used for a NOTICING beat, which is not a threat level of its own). Its texture is
a radial `GradientTexture2D` **built in code in `_ready()`**, 8×8 px, white fading to alpha 0 at
the edge — never scene-authored, so `test_entity_sprite_transparency.gd`'s `.tscn` sweep never
sees it; the state colour lives entirely in `modulate`, capped at `MAX_ALPHA = 0.85` so a
projectile stays the most vivid thing on screen. Brains resolve it duck-typed
(`actor.get_node_or_null("StateLight")`).

**Size.** The host light's `scale` is authored per scene by the hull's longest drawn side (used rect × sprite scale): up to 40 px →
1.0, up to 120 px → 1.5, above → 2.0. Part lights (`Modules/*/Light`) keep their own scale. Power Source, Bonus Drone, Support
Ship, Space Fortress and Dreadnought have no host light (glow / never attacks / projector and tether / their parts' lights);
the test's `NO_LIGHT` gives the reason. A new enemy owes `tests/integration/test_state_light_sizes.gd`.

**Seen.** A light must not lie under opaque art drawn after it, and a part's `Light` comes after its `MountSlots` (the gun heads are built
at runtime). The same file sweeps every scene under `assault/scenes/enemies/` for both (tree order, `z_index`, `show_behind_parent`).

**Red is honest.** A gun-driven brain lights ARMED for a mount that fires, or one that tracks or cools down with its last `can_fire`
(`DefenseTurretBrain`, `CarrierBrain` and `HeavyGunshipBrain` remember it per mount), so a blocked or held gun shows no red.

**The state language** (the rule, also in `state_light.gd`'s header):

| State | Colour | Means |
|---|---|---|
| ARMED | red | the threat is live |
| CHARGING | yellow | winding up |
| COMMIT | white | **the aim is frozen** ("locked on, move now"), shown from the tick the attack direction can no longer change |
| VENTING | orange | overheating, or a critical reactor (the Heavy Gunship's vents, the two bosses' `critical` core blink, the overloaded Carrier's core) |
| SHIELDED | cyan | sustaining a shield (a Space Fortress generator, the Dreadnought's generator, the Shield Generator) |
| OFF | invisible | destroyed, unpowered or harmless |

A hull is never tinted by state. A feint may only ever show CHARGING. A route dash (`RouteDash`) is COMMIT from its lock: a Ram for
the whole charge, a Swarm or Razor Drone for 0.15 s and then ARMED; the Ram brain turns white when its wind-up aim freezes, the
Carrier's final ram is white from that freeze to the end of the charge, the Dreadnought's engine lights turn white on the tick its ram line freezes, and a Swarm lunge starts white (0.12 s). A beam's own drawn line is its lock cue (its light stays yellow); the Fighter, Gatling and
Missile Corvette re-aim or fan while firing, so they go yellow → red and never white; baked cyan pixels on a sprite are cockpit
glass (a shield is always a ring, arc or bubble).

**Two exceptions** show white with no aim to freeze, and are left as they are: an explosive wreck's burning fuse blinks white /
yellow (`assault/scenes/hazards/wreck/wreck.gd`, "about to explode"), and the Hacker Frigate shows white for its whole 1.6 s
Hijack Pulse (`hacker_frigate_brain.gd`, `hacker_frigate_route_actions.gd`, "the pulse is out").

## AttackController

Source: `attack_controller.gd`.

`AttackController` (`class_name AttackController extends Node`) drives an `AttackPatternResource`
on a timer; add it as a child of any ship with `pattern` and `bullet_pool` set. Two exports beyond
the original per-ship timer: `enabled: bool = true` is a **hold-fire switch** — while `false` the
fire-interval timer keeps running and wrapping, but the shot itself is withheld, so re-enabling
mid-interval never fires early or double-fires; `driven_by_brain: bool = false` hands the timer to
the owner — `_process` becomes a no-op and something else (an `EnemyBrain`) must call `tick(delta)`
itself, on the same clock as its own AI tick. Existing timer-driven users leave both at their
defaults and are unaffected. `fire_now()` fires immediately regardless of the timer's phase, for a
telegraphed shot the caller triggers directly — it ignores `enabled` and never touches the timer.

`aimed_attack_pattern.gd` and `gatling_attack_pattern.gd` both add `accuracy: float = 0.0` and aim
through `TargetInfo.player(ship.get_tree()).aim_direction(ship.global_position, bullet_speed,
accuracy)` instead of aiming straight at the player. `accuracy = 0.0` (every shipped pattern's
default) reproduces today's direct aim exactly; `1.0` aims at the full lead/intercept point. See
`TargetInfo.aim_direction` below.

Both patterns also carry `aim_point: Vector2 = Vector2.INF` — when finite (`.is_finite()`), the
shot aims there instead of querying `TargetInfo` (a squad's shared convergence point); a per-instance
`rng: RandomNumberGenerator = null` — `null` (every existing consumer) draws jitter from the global
`randf_range`, as before; and `AimedAttackPattern` gained `spread_angle: float = 0.0` (Gatling
already had it), so both patterns jitter the same way. Their non-aimed (`aim_at_player = false`)
branch is `Vector2.RIGHT.rotated(ship.rotation + EnemyMover.sprite_forward_angle_of(ship))` — equal
to the legacy `Vector2.DOWN.rotated(ship.rotation)` only when the actor's `sprite_forward_angle` is
the default `PI/2`, and correct for any other value (see "Facing, one rule" below).

## SquadComms

Source: `squad_comms.gd`.

`SquadComms` (`class_name SquadComms extends RefCounted`) is the **encounter's message channel**: one per `Encounter` (`Encounter.comms`, built in
`Encounter._init`, cleared by `cleanup()`), handed to every member's brain (`EnemyBrain.comms`) by `EncounterDirector` before `add_child()` in
`_spawn_instance()` and in `_adopt()`. It is null for a scene-placed enemy, in Assault, and when the director's test-only `comms_enabled` export is
false. It sits **beside** `SquadController` (the same-family role board, unchanged). The Fighter reacts since t4 (`FighterBrain._read_comms()`, [fighter ENEMY.md](../../../assault/scenes/enemies/fighter/ENEMY.md) -> *Squad reactions*); the Swarm Drone, Razor Drone and Sniper since t5, the Bomber, Mine Layer and Missile Corvette since t6 and the Support Ship and Carrier since t8 (their ENEMY.md → *Squad reactions*); the rest follow later.

- **Messages are facts, never orders.** `enum Type { TARGET_MARKED, BEGIN_ATTACK, PLAYER_BOOSTING, ALLY_DAMAGED, ALLY_DESTROYED, RETREAT,
  REPOSITION, FORMATION_BROKEN }` (append-only) with `DEFAULT_TTL` 3.0 / 1.5 / 1.5 / 1.0 / 3.0 / 3.0 / 3.0 / 5.0 s. A `SquadComms.Message` holds `seq`,
  `type`, `sender` (a `Variant`: it may be freed), `sender_id`, `kind`, `position`, `direction`, `value`, `posted_at`, `ttl`, `claims`.
- **Deferred, double-buffered delivery.** `post()` goes to an outbox; `Encounter.tick()` calls `flush(delta)` **last**, which resolves queued claims, advances
  `time`, drops messages with `time - posted_at >= ttl - 1e-6` and appends the outbox in post order. A receiver reads on the next tick; a sender never reads its
  own (`unread()` skips `sender_id == reader_id`). `last_seq` counts the outbox too.
- **Claims** (`claims` 2 = two side slots −1 / +1): `claim(msg, reader_id, side, required := false)` only queues; `flush()` grants required requests first,
  then preferred ones, each in request order (a required one is refused without taking a slot when its side is taken; a preferred one falls back to the other
  free slot), so two grants never share a side. `claim_result()` is `CLAIM_PENDING` (2) until the flush, then the side or `CLAIM_NONE` (0).
  A message grants at most `claim_slots` sides (channel var, default 2; 1 = only the first resolved request, every later one is refused).
- **Brain side** (`EnemyBrain`): `comms` (its setter floors the read cursor at the channel's `last_seq`: **a brain handed a channel reads no history**, so a
  reinforcement or adopted hangar child never reacts to the message that summoned it), `comms_kind()` (virtual, default `&""`), `post()`, `inbox(type)`,
  `react_ready(type)` / `reacted(type)` (per-receiver cooldown `comms.react_cooldown`, default `REACT_COOLDOWN` 3.0 s of channel time, counted by
  `note_reaction()`; the Support Ship's damage switch reads the same value). With `comms == null` every
  brain is exactly what it was.
- **Difficulty (Phase 16 t9).** `react_cooldown` and `claim_slots` are configuration (`clear()` keeps them), set once by `Encounter._init()` from the
  director's level: `EnemyDifficulty.COMMS`, Easy 4.5 s / 1 slot, Hard and Very Hard 2.4 s / 2; Normal keeps the defaults.
- **Encounter-side sensors (t3, `Encounter.tick(delta, player, player_cruise)`, all skipped with `comms == null`, `flush()` last):** `PLAYER_BOOSTING` (only while
  `engaged()`: speed > `BOOST_START_FACTOR` 1.15 x cruise posts once and sets `player_boosting` / `boost_direction` / `boost_started_at`; below cruise for
  `BOOST_END_HOLD` 0.5 s ends it, state only; no second start before an end; the director reads the player node's duck-typed `cruise_speed()` once per tick, else
  `DEFAULT_CRUISE` 420), `ALLY_DAMAGED` (a second `Health.amount_changed` connection per member: a leading post, then one trailing post per `DAMAGE_COALESCE` 0.5 s
  window carrying the latest lower fraction; a repair back to the last post cancels it), `ALLY_DESTROYED` (the member's `died`, never a cleanup free),
  `FORMATION_BROKEN` (once: a `LINCHPIN_KINDS` (`support`) death, or killed combat members >= `BREAK_LOSS_FRACTION` 0.5 x the combat members added with
  `adopted = false`; position = centroid of the live combat members) and `support_alive`.
- **Brain-side posts (t3)**, one line at the phase entry, each family answering `comms_kind()`: Sniper LOCK `TARGET_MARKED` (claims 2) / BREAK_CONTACT `REPOSITION`;
  Hacker TELEGRAPH `TARGET_MARKED` / BREAK_OFF `REPOSITION`; Swarm WINDUP (LEAD or solo), Fighter RUN_IN (LEAD or solo), Bomber RUN, Missile Corvette TELEGRAPH, Ram
  WIND_UP and Razor WINDUP `BEGIN_ATTACK`; Mine Layer BREAK_OFF `REPOSITION`; Heavy Gunship EMERGENCY and Carrier PANIC `RETREAT`. Gatling answers a kind
  and posts nothing; the Twin-Laser, Tender, bosses, turrets and the Salvage Drone post nothing this phase.
- Single writer of motion stays: the channel never writes `velocity` / `rotation` or calls `move_and_slide()`. Gates `tests/unit/test_squad_comms.gd`,
  `tests/integration/test_squad_comms_routing.gd`, `tests/integration/test_squad_comms_sensing.gd`.

## IdleProfile

Source: `idle_profile.gd`.

`IdleProfile` (`class_name IdleProfile extends RefCounted`) is the shared idle motion a brain can use **instead of** its `mover.orbit(...)` ring line while `AnchorIdle`
says IDLE. `enum Kind { RING, LOOP, FIGURE_EIGHT, BURSTS, FORMATION, ESCORT }` and `enum Burst { PERCH, ENGINE_TEST }` are append-only; RING is "no profile object".
`IdleProfile.new(kind, anchor, radius, idle_speed, cap_speed, seed, burst)`; the brain calls `reset()` on IDLE entry and `tick(delta, mover, pos)` from `_tick_idle()` only
(**exactly one request per tick**, through `seek` / `arrive` / `orbit` / `formation_slot` / `request_velocity(ZERO)`; it never writes `velocity` / `rotation`).

- **Speeds are the family's own:** path speed `travel = idle_speed x radius`; a followed curve or hop requests `min(1.25 x travel, cap_speed)`, a SURGE `min(1.6 x travel, cap_speed)`;
  `cap_speed` is the speed the brain's RING line passes today. Nothing is clipped by the mover.
- **Own rng**, seeded `seed ^ SEED_SALT` (0 randomizes); the shape is drawn at construction and the legs on the same stream, so a brain's `rng` never moves.
- **LOOP** an ellipse (aspect 1.4-2.0, centre up to 0.2 r off the anchor, semi-major `r - |c|`, quicker round the ends), **FIGURE_EIGHT** a 1 : 2 lissajous of half-width `r`,
  both followed by a point `LOOKAHEAD_RAD` 0.35 ahead; the first tick after `reset()` picks the curve phase nearest the ship. **BURSTS** hop to a perch (0.6-1.0 r out, 60-150 degrees round),
  hold (`PERCH` 2-4 s, `ENGINE_TEST` 0.4-0.8 s) and, for ENGINE_TEST, surge 0.4 s along the ring. Requested points of these three stay within `radius` of the anchor.
- **FORMATION** `mover.formation_slot()` behind `host` (the squad lead) by `slot_index` rank, at `min(1.75 x travel + host speed, cap_speed)`; the slot frame turns toward the
  leader's heading at most `FORMATION_TURN_FACTOR` 2.0 x `idle_speed` rad/s (t13: a LOOP's tight ends would otherwise swing the slot faster than a wingman flies).
  **ESCORT** a ring of `escort_radius` 220 round `host` spaced by `Steering.ring_slot()`.
  A freed or queued-for-deletion `host` (or none) falls back: FORMATION to its own LOOP, ESCORT to the ring round the anchor (`mover.orbit`).
- **ESCORT dock legs (t13, §2.13):** on when `host` answers duck-typed `dock_point(member)` and `member` (the ship) is set. Every 3-5 escort laps (profile rng) the member claims
  the host's dock (`Carrier.dock_claim(member)`; refused = one more lap), flies IN (`arrive` at the mouth; `DOCK_REACH` 12 px), HOLDs 2-4 s keeping station on the mouth and facing
  the hull (`face_toward`), backs OUT 120 px along `dock_outward(member)` (kept in the host's frame) still facing the hull, then releases the claim (`dock_release()`) and rejoins its slot. A dock leg frees nothing and changes no hangar count.
  A mouth that turns `Vector2.INF` (the hangar died) or a 15 s IN / 6 s OUT timeout ends the leg. `release_dock()` (the brain calls it on leaving IDLE, `reset()` too) ends any
  leg at once and releases the claim; `is_docking()` / `is_docked()`; `dock_now()` is a test seam. Gate `tests/integration/test_idle_escort.gd`.
- **Brain side (t12):** `EnemyBrain.idle_profile` / `tick_idle_profile(delta, kind, burst, anchor, radius, idle_speed, cap_speed) -> bool` (builds lazily on the first IDLE tick from `rng_seed`, ticks, returns false for RING so the caller flies its own `mover.orbit` line) / `reset_idle_profile()` (IDLE entry). A family config carries `@export var idle_profile: int = IdleProfile.Kind.RING` (and `idle_burst_preset` for BURSTS); the shipped `.tres` of the Bomber, Missile Corvette and Heavy Gunship set LOOP, the Mine Layer FIGURE_EIGHT, the Sniper BURSTS PERCH, the Ram Corvette BURSTS ENGINE_TEST. Only `_tick_idle()` ticks it. Gates `tests/unit/test_idle_profile.gd`, `tests/integration/test_idle_profile_families.gd`.
- **Brain side (t13):** `EnemyBrain.tick_idle_squad(delta, kind, squad, anchor, radius, idle_speed, cap_speed)` (Fighter / Gatling pairs: the squad LEAD, a lone member and a
  squadless ship fly `kind`, every other member FORMATION on the LEAD, slot = join order among the non-LEADs; rebuilt from `rng_seed` only when the needed kind changes);
  `idle_host` (set by `EncounterDirector._adopt()` on a child whose launcher answers `dock_point(member)`, i.e. a Carrier's hangar child; `has_idle_host` stays true after
  the host dies), `follow_idle_host(idle) -> Vector2` (the swarm, fighter and Gatling brains call it at the top of their tick: while the host lives `patrol_anchor` and
  `anchor_idle.anchor` follow it, so RETURNING goes to the carrier; a Carrier's children die or leave with it since Phase 18 t2, a child that did outlive its host would keep its last position), `tick_idle_escort(...)` (ESCORT round the host at the
  family's `escort_radius`, slot = the payload squad's `member_index()`, `member` = the ship, so dock legs run) and `release_idle_dock()` (every non-IDLE `enter_phase`).
  The Fighter / Gatling configs carry `idle_profile` (shipped LOOP) and `escort_radius` 220; the Swarm Drone config `escort_radius` 220 (copied to the brain); the
  Support Ship config `idle_profile` (shipped ESCORT), `idle_escort_radius` 220 and `idle_host_period` 5.0 s: it circles `best_candidate()` (chosen on IDLE entry and
  every 5 s, no claim taken) and flies its ring line while there is none. Gate `tests/integration/test_idle_escort.gd`.

## Enemy AI

Source: `enemy_brain.gd` + `enemy_mover.gd` (`global/enemy_ai/`).

An AI-driven enemy is a `BaseEnemy` with two extra children, both resolved **by type** in
`BaseEnemy._ready()`: an `EnemyBrain` subclass (decides) and an `EnemyMover` (moves).
`BaseEnemy._physics_process` is the one clock: `brain.tick(delta)` then `mover.step(delta)`, once per
physics frame. With no brain it returns immediately, so every legacy enemy is unchanged (the ones with
their own `_physics_process` replace it outright — GDScript does not chain callbacks).

```
# my_enemy.tscn
MyEnemy (CharacterBody2D, my_enemy.gd extends BaseEnemy)
├── Health / HurtBox / HitFlashAnimationPlayer    # as every BaseEnemy
├── EnemyMover        # max_speed, acceleration, braking (0 = acceleration), turn_lerp,
│                     # max_turn_rate (rad/s, 0 = off), constraint_mode AUTO | NONE
└── Brain (my_enemy_brain.gd extends EnemyBrain)  # rng_seed export (0 = randomize)

# my_enemy_brain.gd
func tick(delta: float) -> void:
	var player := TargetInfo.player(get_tree())     # perception only through TargetInfo
	_clock += delta                                  # accumulated delta, never a Timer
	if player.has_target:
		mover.orbit(player.position, 130.0, _angle, 350.0)  # one primary request per tick
		mover.face_toward(player.position)
```

- **Requests are per step.** `request_velocity()` (or a `Steering` wrapper: `seek`, `arrive`, `orbit`,
  `intercept`, `retreat_from`, `evade`, `break_contact`, `strafe`, `hold_position`, `drift`, `spiral`, `corkscrew`,
  `formation_slot`) is the one primary request — a second call replaces it; `add_nudge()` adds an
  offered correction (flocking's `separation`/`alignment`/`cohesion`, capped at a fraction of
  `max_speed` — there is no weighted blend of every term into the primary request); `face_toward()`
  overrides the heading; all three clear after `step()`. `boost(dir, speed, duration)` overrides
  requests and limits for `duration`; `halt()` stops dead. `clamped_lead_time(distance, speed,
  t_min, t_max)` is the pure `clamp(distance / speed, t_min, t_max)` behind a prediction window
  (e.g. the Swarm Drone's 0.4–0.8 s ram lead).
- **`EnemyMover.max_turn_rate` only turns the sprite — it never bends the path.** `step()` sets
  `velocity` by `move_toward` toward the requested vector and applies `max_turn_rate` to
  `rotation` alone, so a brain that wants an actual curved path (an overshoot after a missed
  attack, a wide turn-back) must build it itself with **`Steering.turn_toward(current_dir,
  desired_dir, max_rate, delta)`**, called every tick from the actor's *current* velocity — never
  from the brain's own last request, which would let the curve run away from what the mover can
  actually follow. Because `move_toward` only ever moves the velocity along the straight segment
  from where it is to what was just requested, the true heading turns by at most `max_rate·delta`
  per tick, which is the bound every curving enemy's test asserts. A config that curves must pin
  `turn_rate × speed ≤ acceleration` so the mover's own accel/braking can keep up with the
  request — see `swarm_drone/ENEMY.md` and `razor_drone/ENEMY.md`'s OVERSHOOT sections for the
  worked numbers.
- **Facing, one rule:** `rotation → heading.angle() - sprite_forward_angle`, heading = the face
  request or the velocity; `sprite_forward_angle` is read duck-typed off the actor (default `PI/2`)
  through the one shared reader, the public static `EnemyMover.sprite_forward_angle_of(node)` —
  a route follower's own facing, and both `AimedAttackPattern`/`GatlingAttackPattern`'s forward
  (non-aimed) fire direction, call the same function instead of duplicating the duck-typed read, so
  a shot fired "forward" always leaves the actor's actual nose, whichever way its sprite was drawn.
- **Constraint:** `AUTO` asks `EnemyWorld.movement_constraint(tree)` once in `_ready()` (none in
  Open Space); `NONE` never asks; a `constraint` set before `add_child` wins.
  `MovementConstraint.inner_rect()` returns the region a brain may treat as "inside the fight"
  without naming the mode's provider — an empty `Rect2()` (the identity) means "unbounded";
  `AssaultCorridorConstraint.inner_rect()` returns its own visible rect, so a brain can keep an
  orbit or hold-position centre clear of the corridor's edge pressure. `mover.release_constraint()`
  drops the constraint for good (a field write, not a motion write — see the Assault exit below).
- **Single writer:** with a mover present, nothing else writes the body's `velocity`/`rotation` or
  calls `move_and_slide()` — gated by `tests/integration/test_enemy_mover_single_writer.gd`.
- **The idle cost tier (Phase 14 t14, plan cmug256ua004pm52wdvir9jd0 §2.14).** Before every `tick()` (past the suspension and EMP branches)
  of a brain with a `tether`, `BaseEnemy._physics_process` asks `EnemyBrain.idle_tier_skip(delta) -> bool` (a brain with none is
  ticked with `delta` and never asked: one null check on the hot path). It skips the think only when **all** hold: the brain's
  `tether` has `EncounterTether.idle_tier` (true from `EncounterCatalog.tether_for()` for every non-bespoke scene, so only
  Open Space encounter members; `EncounterDirector._adopt()` turns it off for a hangar child it gives an `idle_host`, whose escort
  ring and dock legs follow a moving carrier); the duck-typed `anchor_idle` is IDLE (`lifecycle()`) and not `hold_home`; the player distance measured
  at the last think (`TargetInfo.player_position(tree)`, allocation-free, `Vector2.INF` with no player), minus `IDLE_CLOSING_SPEED`
  1000 px/s × the seconds since, is beyond the band `max(IDLE_BAND_PERCEIVE_FACTOR 1.5 × perceive_radius, IDLE_BAND_MIN 1400)`; and
  fewer than `IDLE_THINK_TICKS − 1` (5) ticks in a row were skipped. On a skip the owner calls `EnemyMover.repeat_last_request()` (the
  previous step's primary request, nudge and facing request, saved by `step()` before it clears them once the first tiered tick has
  set `EnemyMover.keeps_last_request`; `halt()` forgets them) and `step(delta)`, so drift, avoidance and the constraint still run every
  tick; the next think is `tick(think_delta)`, its own delta plus every skipped one. Only a calm IDLE think measures the distance, so the
  first calm tick after any other state thinks (a member that starts IDLE thinks 101 times in 600 ticks). Counters for tests:
  `thinks`, `skipped` (kept by `idle_tier_skip()`, so only for a tethered brain). With no tether (Assault, scene-placed enemies, most
  tests) or the tier off, every tick thinks with `delta` itself, bit-identical to before. Gate `tests/integration/test_idle_tier.gd`
  (it prints the mean µs per idle ship-tick on the real hub, throttled against unthrottled: ≈ 15 against ≈ 22 µs, 18 tiered ships).
- **Ally hooks (Ph5 t3):** `BaseEnemy.repair(amount) -> int` restores HP silently (hit flash and burst only play when
  health goes *down*; `can_be_repaired()` is false on the Support Ship, Carrier, Space Fortress and Dreadnought); `accept_tow(v)` nudges the enemy's own mover only if
  `is_ai_driven()` (brain + mover, not suspended), not boosting, and `EnemyBrain.accepts_tow()` — false in every committed or
  telegraphed phase (Sniper DECOY/AIM/LOCK/FIRE, Ram WIND_UP/CHARGE, Bomber RUN, Fighter RUN_IN, Gatling SPIN_UP/STREAM,
  Razor WINDUP/DASH/FEINT_*, Swarm WINDUP/BURST). Gated in `tests/integration/test_base_enemy.gd` §6. `BaseEnemy.ai_mover_max_speed() -> float` is the mover cap the Support Ship scales its tow by; the Missile Corvette adds TELEGRAPH / SALVO to the refusing phases.
- **A ship with mass sets `hazard_fine_drift`** (the Carrier and the Space Fortress): the drift otherwise snaps to zero under
  0.5 px/s, and their high `hazard_resistance` would cancel a pull altogether.
- **A brain of a mover-driven ship that carries a beam must override `on_emp_started()`**: it is not ticked while an EMP
  lasts, and a beam has no other clock. `test_enemy_emp.gd` sweeps every such brain that names `EnemyBeam` or
  `TwinLaserPair`.
- **Routes override it:** a `RouteFollower` calls `suspend_ai()` (brain `on_suspended()`, mover
  `halt()`, no more ticks). A `driven_by_brain` `AttackController` stops with the brain.
  **No rail fallback (Phase 15 t11-t14, t23):** a suspended brain's ship goes quiet; on a route it acts only on cues (`RouteActions`), and the `rail_*` fields are deleted.
- Contract tests: `tests/unit/test_enemy_mover.gd`, `tests/integration/test_enemy_brain_contract.gd`;
  fixture enemy: `tests/helpers/fixture_enemy.tscn`.

## EnemyWorld

**`EnemyWorld` (`enemy_world.gd`, static-only `RefCounted`) is the one lookup of the Assault-vs-Open-Space
mode provider.** The provider is whatever node has joined group `&"assault_arena"` (today, only
`ArenaCamera` — see [assault.md](assault.md) §"Enemy AI in Assault"); `EnemyWorld` is the only file
project-wide that looks that group up, and it does so duck-typed (`has_method`), so nothing under
`global/` names the Assault-only `ArenaCamera` class. With no provider, the mode is Open Space:
every `EnemyWorld` getter returns empty/null. `arena(tree)` returns the provider node or `null`;
`projectile_world_rect(tree)`, `movement_constraint(tree)` and `view_rect(tree)` each have a
`has_*` companion, because an absent result and a legitimately empty `Rect2()` are not
distinguishable by value alone. `EnemyMover`'s `AUTO` constraint mode and `ProjectileLifetime`
([global_combat.md](global_combat.md) → *ProjectileLifetime*) are its two callers; tests inject a rect/constraint directly instead of building a provider. **`view_rect(tree)` (Ph5 t4, with `has_view_rect(tree)`) is what the camera shows right now** (`ArenaCamera.enemy_view_rect()`: centre `global_position + follow_offset()`, i.e. the camera's offset **without its shake** since Phase 15 t3, size `viewport size / zoom`), unlike the 1480 x 1480 corridor rect; enemy brains and route actions read it to stay on screen, or to act only on screen, in Assault. Gate `tests/unit/test_enemy_world.gd`.

## Target and line of sight

**`TargetInfo` (`target_info.gd`, `RefCounted`) is the one way new code finds or predicts the
player** — a snapshot (`position`, `velocity`, `facing`, `has_target`) taken once, so reading it
after the source node is freed is safe. `TargetInfo.player(tree)` is the resolver (replaces
scattered `get_nodes_in_group("player")[0]` calls); `TargetInfo.of(node)` snapshots any `Node2D`.
`intercept(from, shot_speed)` is a closed-form quadratic solve returning `{ok, point, time}` — `ok`
is `false` with no target, a non-positive `shot_speed`, or no `t >= 0` solution (the target outruns
the shot). `aim_direction(from, shot_speed, accuracy)` blends direct aim at `position` (`accuracy
0.0`) with the intercept point (`1.0`), clamped, falling back to direct aim whenever `intercept`
fails — this is what `AttackController`'s aimed/gatling patterns call (above). `line_of_sight(from, space,
exclude := [])` is a real raycast: it delegates to `LineOfSight.clear()` (mask `ENVIRONMENT | HAZARD_CONTACT`,
bodies only; a hit blocks only if the collider is in group `asteroids` or answers `blocks_line_of_sight()`
== true, every other body is excluded and the ray recast, at most 4 times, then the line counts as clear).
Physics step only; tests await a physics frame after placing bodies.

## Going round cover

**Going round cover: `CoverDetour`** (`global/enemy_ai/cover_detour.gd`, `RefCounted`, one per projectile life; Ph19 §2.5). `steer_point(from,
goal, player_pos, body_radius, tree, space)` answers the point a guided projectile should turn towards; it moves nothing. It returns `goal` outside
a physics frame, and, holding no blocker, with no hazard and no asteroid (so a world without blockers is bit-identical and hand-ticked rows never
cast). Otherwise, every `RECHECK_TICKS` 3 calls while nothing is held, it casts two parallel rays ±(`body_radius` + 4) beside the line through
`LineOfSight.first_blocker()`; the nearer hit is held by instance id (no ray meanwhile) until it is freed, stops blocking, falls behind, or the
line clears it by `body_radius` + 12. The point is beside it (radius + 24 + `body_radius`), on the side chosen when it was first found and kept for
the life; with the player within `HUG_RANGE` 90 of its edge the goal is returned, so hugging cover still works. The blocker's size is
`LineOfSight.blocker_radius()` (`hazard_info().radius`, else the `CollisionShape2D` circle × scale, else 40). A launcher asks the static
`shot_is_blocked(tree, space, from, to, exclude)` (false outside a physics frame). Users: `EnemyRocket._steer()`, `RocketBatteryMount.pick_kind()`,
`MissileCorvetteBrain._roll_kind()`; each is off on Easy (`goes_round_cover` / `swaps_blocked_dumb`, Phase 20 t11). Tests: `tests/unit/test_cover_detour.gd`, the cover rows of `tests/integration/test_enemy_rockets.gd`. `Steering.break_contact(pos, threat_pos,
threat_vel, side, max_speed, lateral_weight := 0.6)` flees the threat with a sideways share that doubles when
the threat is closing (`EnemyMover.break_contact` wraps it). First users: the Sniper (`SniperBrain` — its
firing-point choice, SETTLE and LOCK line-of-sight checks, and its BREAK_CONTACT phase). `EnemyBrain.can_see_player()` (Phase 6) wraps `TargetInfo.line_of_sight` from the enemy's body to the player: false with no player, false behind a wreck or asteroid, true behind a `DebrisFragment`. It is one ray from the body's centre, so it serves enemies that shoot from there; **turret guns ask `TurretMount.line_clear()` instead**, one ray per muzzle (Phase 19 t2).

## EngagementBudget

**`EngagementBudget` (`engagement_budget.gd`, `RefCounted`) is how an Assault AI enemy leaves the
arena in time for an `ENEMIES_CLEARED` section to advance**, rather than living until killed —
`AssaultCorridorConstraint` otherwise forces it to keep re-entering forever. A brain constructs one
with `EngagementBudget.new(seconds, tree)`: `active` resolves once, from `EnemyWorld.arena(tree)
!= null`, so it is only ever true in Assault — in Open Space `update(delta)` is a permanent no-op
and always returns `false`, and the same brain runs there without an exit. The brain calls
`update(delta)` every tick from its first one (the spawn frame); the first `true` is the signal to
enter a DISENGAGE-style state: call `mover.release_constraint()`, raise `mover.max_speed` to an
exit speed, `seek()` the nearest point outside `EnemyWorld.projectile_world_rect()`, and free the
actor once outside that rect (strict compare, as `RouteDash` does). Scoring
is unchanged — the actor leaves with `was_killed == false`, counted as an escape.
`remaining()` returns the seconds left (`INF` when inactive); the Swarm Drone reads it to never start
an attack it cannot finish before expiry, so its exit always begins exactly at `seconds`.
A level ship flies a route and ends by the route's own rule, so no budget arithmetic is pinned per enemy: layout lint L8
`clears_in_time` checks that an `ENEMIES_CLEARED` section empties within its `enemies_cleared_timeout`.

## BurstClock

**`BurstClock` (`burst_clock.gd`, `RefCounted`) counts down a fixed-size, evenly-spaced burst of
shots — no node, no `Timer`.** A brain calls `start(count, gap)` once, then `advance(delta) -> int`
from its own tick, firing `attack.fire_now()` once per shot the call reports due; the burst's size
is exact even across a long frame, because `advance()` never reports more shots due than remain in
the burst, however large `delta` is. The first shot is due immediately on the first `advance()`
call, whatever `delta` is — the internal clock starts pre-loaded with `gap`. Time accumulates with
subtract-not-reset, the same overshoot-preserving rule `AttackController.tick()` uses. `is_running()`
reports whether shots remain; `stop()` ends the burst early. `shots_fired` is a running count, reset
by `start()` (docs/plans/cmufs7ekv000lnm2x7nbswijy/3-plan.md §2.3);
the Fighter brain (t8b) and the Gatling Interceptor brain (t10, one stream per pressure window) are its callers —
an exact 3–5 / 5–7 / 8–12-round burst instead of a free-running interval timer.

## DubinsPath

**`DubinsPath` (`dubins_path.gd`, `RefCounted`) is the shortest path between two poses (position +
heading) for a vehicle with a minimum turn radius** — Dubins 1957, LaValle *Planning Algorithms*
§15.3.1: at most three pieces, each a full-rate arc or a straight. `DubinsPath.candidates(p0, h0,
p1, h1, r)` returns every valid shape **sorted by length**: the four CSC paths (RSR, LSL, and the
inner-tangent RSL/LSR only when the circle centres are ≥ 2r apart), the two CCC paths (only when
the centres are ≤ 4r apart), and a single arc when start and goal share a circle. Per path:
`kind`, `length`, `segments`, `first_arc_angle()`, `first_arc_samples(step)`, the analytic
`end_heading()` and `sample(step) -> PackedVector2Array`. Frame: Godot's y-down world, a turn's
`sign` is +1 when the heading angle increases. Pure maths — no node, no motion writes, so it passes
`test_enemy_mover_single_writer.gd`'s sweep. Its first caller is `FighterBrain`, which plans an
attack run's lead-in with it (take the first candidate whose samples are clear of the player, then
track the samples with `Steering.turn_toward`) — later attack-run enemies (the Ph4 Bomber/Ram
passes) can plan with it the same way. Tests: `tests/unit/test_dubins_path.gd`.

## Enemy difficulty

Difficulty (Easy / Normal / Hard / Very Hard, `EnemyDifficulty.Level`, `global/enemy_ai/enemy_difficulty.gd`) changes **behaviour
numbers on an enemy's private config copy**, never HP, damage, speed, size, reach or upper-bounded warnings. Plans:
`docs/plans/cmug256v6005tm52wh0nd6wxl/3-plan.md` §2.3-§2.5 (epic) and `docs/plans/cmxzvsae600vppk2xiug053oh/3-plan.md` (t3).
Nothing here was play-tested; every number is judgement.

- **The seam** (`base_enemy.gd`). `privatise_config()` (public; called from `_init()` and `_enter_tree()`) wraps
  `ShipConfig.privatise(self)` (unchanged) and remembers, whenever `config` still holds a saved `.tres`, that resource as
  `_shipped_config`, so a `.tscn` that reassigns `config` after `_init()` (Hacker Disruptor, Heavy Emplacement, Sector / Pulsed Jammer)
  is captured as shipped; an unsaved config substituted later serves as its own shipped values. The **first** `_enter_tree()` resolves
  the level, in order: a child answering `has_method(&"finish_route")` (a `RouteFollower`, never named there) → NORMAL; else
  `difficulty_override` (≥ 0; out of range → `push_error`, NORMAL); else `EnemyDifficulty.current()`. Off Normal it calls
  `EnemyDifficulty.apply(config, shipped, level)` and then the virtual `_on_difficulty_applied(level)`, before any child's `_ready()`
  and the root's own. `difficulty_level()` reports the level (NORMAL until resolved). Once per enemy; a re-parent changes nothing.
  **At NORMAL nothing is read or written.** Children an enemy spawns resolve their own level the same way.
- **An Assault mission stamps `difficulty_override`** (t10a): the level director reads the difficulty once at load,
  `WaveManager.difficulty` writes it on every wave spawn and `TurretGroup` on its members, so a setting changed mid-mission waits for
  the next one. Layout `difficulty_mask`s: [assault_levels.md](assault_levels.md) → *Difficulty variants*.
- **The maps** are consts in a config (or weapon) script: `DIFFICULTY_LEVERS { field: category }`, `DIFFICULTY_VALUES { field:
  [easy, normal, hard, very_hard] }` (absolute; the Normal entry is the shipped default), `DIFFICULTY_FLOORS` / `DIFFICULTY_CEILINGS
  { field: number }`. GDScript 4 rejects a subclass const named like its parent's, so a subclass adds a **suffixed** one
  (`DIFFICULTY_LEVERS_BURST_CANNON`). `EnemyDifficulty.merged_maps(script)` walks base → leaf and merges every own constant named
  exactly a prefix or `<prefix>_…` (a later script wins per field; a non-Dictionary constant is skipped), returning read-only
  `{levers, values, floors, ceilings}` cached per `Script` (not in the editor). **`ShipConfig` declares no map.**
  `SettingsState.DIFFICULTY_VALUES` (the saved names, an Array) shares the prefix and is not a map.
- **The applier** (`apply()`; `apply_to_object(obj, level)` takes the object's current values as shipped, for weapon objects, once on
  fresh values): (1) a field whose private value differs from the shipped one was written before `add_child()` and is left alone (types
  compared first: `==` across types is a script error in Godot 4); (2) a value entry is written only if the shipped value equals the
  Normal entry (a variant `.tres` keeps its own); (3) multipliers `shipped × FACTORS[category][level]`, `accuracy` = Easy × 0.5, Hard /
  Very Hard + 0.15, clamped 0..1; (4) an int rounds and never reaches 0 from ≥ 1, a bool only through values; (5) floors (global
  telegraph 0.25 s, decision 0.1 s, or the field's own, the larger) and ceilings, each capped on the shipped side (effective floor =
  min(floor, shipped), effective ceiling = max(ceiling, shipped)); (6) a malformed entry (missing field, non-numeric lever, unknown
  category, accuracy on an int, a value entry not an Array of 4 of the field's type, a non-numeric bound) is a `push_error` that skips
  that field or bound only.
- **`EnemyDifficulty.map_issues(script)`** is the pure validator (no `push_error`): one line per defect, a superset of rule 6 (also a
  non-Dictionary map constant, a field tagged twice in one script, a field in both levers and values, a floor / ceiling on a non-lever,
  and `*_min` / `*_max` lever pairs with different categories or unordered bounds). A clean script never errors at runtime.
- **Pools grow, never shrink:** a family whose scene `BulletPool`s are sized from a tuned field overrides `_on_difficulty_applied` and
  sets `pool_size = maxi(pool_size, …)` from a `static func difficulty_pool_sizes(cfg) -> Dictionary` on its root script (reach nodes
  with `get_node()`: `@onready` vars are still null there). The fixture enemy shows the shape.
- **Tests that write config fields on a variant scene** before `add_child()` call `enemy.privatise_config()`, never
  `ShipConfig.privatise(enemy)`: a copy made behind the seam's back makes the written values the shipped ones, so a non-Normal level
  scales them (harmless at Normal; `test_hijack_pulse.gd` / `test_enemy_dual_mode.gd` still use the old call).
- **Gates:** `tests/integration/test_difficulty_seam.gd` (37 rows on the two-level fixture `tests/fixtures/difficulty/`: every
  category, floors, ceilings, ints, values, the merge, resolution incl. a real `RouteFollower`, the variant capture, the pool hook, the
  broken-map fixture's 17 `map_issues()` lines and 10 runtime errors), `test_difficulty_identity.gd` (every
  `assault/scenes/enemies/<dir>/<dir>.tscn` × four levels: `Health`, `EnemyModule`, `ArmorPlate`, `EnemyShield`, `HitBox` and every
  untagged config field equal Normal's, a `BulletPool` read as its distinct (round scene, damage) set; the forbidden-field sweep
  `FORBIDDEN_FIELDS` over every production map). `tests/helpers/difficulty_inequalities.gd` is the fairness-inequality registry
  (`rules()`, `evaluate(rule, entity)`; static checks only, never a lambda), evaluated per difficulty by t13; t4 registered
  `fighter_cover_budget` (all four levels) and `gatling_assault_deferral` (NORMAL only: an Easy Gatling window is 2.53 s, and a level's Gatlings are route ships);
  t5 added `ram_worst_case`, `ram_post_freeze`, `ram_hard_brake`, `sniper_rail_pool` (all four) and `ram_assault_deferral` (NORMAL only: an Easy
  Ram's wind-up + charge is 2.295 s, and a level's Rams are route ships);
  t6 added `corvette_assault_deferral`, `mine_layer_lead_cycle` and `hacker_assault_one_pulse` (below).
- **Small craft (Phase 16 t4).** `FighterConfig`, `GatlingInterceptorConfig`, `RazorDroneConfig` and `SwarmDroneConfig` carry the first family
  maps (plan §2.6): telegraphs, cooldowns, accuracy / spread, squad waits, decision times and prediction leads, plus Razor's absolute
  `fake_chance` / `reverse_chance`. Promoted from brain consts to config fields (the consts stay as the Normal defaults, a test pins
  equality): Fighter `aim_lead_min` / `aim_lead_max` / `reaction_lead`, Gatling `aim_lead_*` / `convergence_lead_*`, Swarm `boost_lead`
  (the brain reads a `boost_lead` var), Razor `pulse_accuracy` (was `pattern.accuracy = 0.0`). `Fighter` and `GatlingInterceptor` override
  `_on_difficulty_applied()` and size their pools from `static difficulty_pool_sizes(cfg)`, which reads the round's lifetime without
  instancing it (`EnemyRounds.lifetime_of()`, off the scene state) and, for the Gatling, `min_window_period_of(cfg)`. Gate
  `tests/integration/test_difficulty_small_craft.gd`.
- **Specialists A (Phase 16 t5).** `SniperConfig`, `RamCorvetteConfig` and `BomberConfig` (plan §2.7). Sniper: aim time (floor 1.0),
  `break_min` / `break_cap` / `settle_cap` (promoted from `SniperBrain.SETTLE_CAP`), aim tracking rate, and Very Hard absolutes
  `decoy_telegraph`, `min_bearing_change` 60, `random_candidates` 5, `seed_jitter` 25 (`lock_seconds`, `relocate_cap` untagged). Ram:
  wind-up (floor 0.625), `lead_min`, wind-up tracking rate, `line_up_cap` (floor 0.42), stagger (`lead_max`,
  `windup_track_fraction` untagged). Bomber: re-plan / approach / reposition times, `min_run_period`, `lead_factor` (ceiling 1.0),
  `horizon`; ordnance timings and guidance untouched. `Bomber` overrides `_on_difficulty_applied()` with
  `static difficulty_pool_sizes(cfg)` (mines `pool_size_for(MINE)`, each bomb pool `maxi(4, ceil(bomb max_time / min_run_period))`).
  Gate `tests/integration/test_difficulty_specialists_a.gd`.
- **Specialists B (Phase 16 t6).** `MissileCorvetteConfig`, `SupportShipConfig`, `MineLayerConfig`, `HackerFrigateConfig`,
  `LaserTenderConfig` and `TwinLaserDroneConfig` (plan §2.8; per-level tables in each `ENEMY.md`): telegraphs, attack periods, leads
  and decision times. Frozen: the Support Ship's repair / shield numbers, the Mine Layer's mine timings, weights and caps, beam
  numbers. Very Hard adds the Hacker's `pulse_lock_seconds` 1.0 (the Disruptor keeps its 1.5). `MissileCorvette` overrides
  `_on_difficulty_applied()` with `static difficulty_pool_sizes(cfg)` (`EnemyRocketScenes.pool_size_for` per kind). Registry rules
  added: `corvette_assault_deferral` (NORMAL), `mine_layer_lead_cycle` (all four), `hacker_assault_one_pulse` (NORMAL). Gate
  `tests/integration/test_difficulty_specialists_b.gd`.
- **Weapon scenes: rockets and turret mounts (Phase 16 t7).** A weapon object is tuned by whoever launches or builds it, with
  `apply_to_object(obj, EnemyDifficulty.host_level(host))` (`host_level()` is the host's duck-typed `difficulty_level()`, else NORMAL,
  so a route ship and a test rig stay Normal). **`EnemyRocket`**: `turn_rate` (`guidance`, ceiling 1.76: PURSUIT turns at 1.2 / 1.6 /
  1.76 / 1.76 rad/s, radius ≥ 250 px) and `lead_max` (`lead`, ceiling 1.0); applied by `MissileCorvette.fire()` and
  `RocketBatteryMount._launch_one()` between `BulletPool.acquire()` (which `reset()`s the scene's numbers) and `launch()`, so it never
  compounds; `guidance_seconds` / `warning_time` are never tagged. **`TurretMount`**: `cooldown_seconds` (`cooldown`) and `lead_blend`
  (`accuracy`: 0.3 / 0.6 / 0.75 / 0.75); `charge_seconds` (`telegraph`) through the suffixed maps of `BurstCannonMount` (which also
  serves the heavy, spread and rapid pulse scenes), `RocketBatteryMount` (and the missile fan) and `TorpedoTubeMount`.
  `TurretMountBuilder.build()` applies it after `add_child()` and before `pool_specs()`, so the pools are sized for the tuned period,
  and before a host writes its own value onto the mount. **Beam, sweep, lance and pulse-ring mounts are skipped.** A host value written
  over a tuned field must carry the difficulty itself: `CarrierConfig.missile_cooldown` is tagged `cooldown`, so the dorsal bank is
  7.0 × the factor, scaled once. Registry rules added: `pursuit_turn_radius`, `rocket_launcher_speed` (all four). Gates
  `tests/integration/test_difficulty_weapons.gd` and the Very Hard self-hit row of `test_heavy_gunship.gd`.

- **Heavies, bosses and defense turrets (Phase 16 t8).** `HeavyGunshipConfig`, `CarrierConfig`, `SpaceFortressConfig`,
  `DreadnoughtConfig` and `DefenseTurretConfig` (plan §2.10; per-level tables in each `ENEMY.md`). Bosses:
  `max_concurrent_attacks` [1, 2, 3, 3] and `critical_max_concurrent_attacks` [2, 3, 4, 4]; ladder thresholds, part HP and phase
  structure are never tuned. **Busy-time rule:** a period a difficulty shortens stays ≥ the busy time + 1/60 s of a weapon that
  refuses `start()` while running, when the owner's countdown re-arms anyway (`FortressBrain._countdown()`), hence
  `critical_ring_period`'s 3.2 floor (the ring is busy 3.133 s; unfloored, the harder level would fire half as often). Registry
  rules added (all four): `dreadnought_broadside_cooldown`, `dreadnought_ram_lane`, `fortress_ring_fits_period`,
  `fortress_spoke_fits_period`, `heavy_gunship_emergency_boost`, `heavy_gunship_break_window`; Phase 18 t6 added `carrier_side_beam_fits_period` (`side_beam_period` floored at 4.0), t10 `carrier_ram_lane` (`ram_wind_up_seconds` floored at 1.0), and t6 gave the Carrier the
  bosses' `max_concurrent_attacks` values. Phase 20 t7 added `carrier_side_beam_leave` (`side_beam_telegraph`, floored at 1.0, leaves
  time to step off the line) and tagged the Carrier's ram lead, ram recovery and drone screen; t8 added the Very Hard bool
  `side_beam_answer` (the Carrier's other side beam answers a player who crosses over; carrier `ENEMY.md`); t9 added
  `broadside_wall_leave` (`BroadsideWallMount.charge_seconds`, floored at 0.5), tagged the Heavy Gunship's `heat_limit` and
  `boost_takes_cover`, t10 added the Very Hard bool `vent_takes_cover` (the Heavy Gunship vents behind a wreck), and t9 removed the host-side cap on a rocket pod's guidance: a `RocketBatteryMount`'s rockets take the host's level.
  The other structure configs (Laser Emitter, Power Source, Shield Generator) carry no map (the Jamming Structure has one since Phase 20,
  below). Gate `tests/integration/test_difficulty_heavies.gd`.
- **Late-system integration (Phase 20).** `JammingStructureConfig.link_cooldown_factor` (0.9 / 0.75 / 0.7 / 0.65: how much a linked tower
  speeds its turret group); `CarrierConfig.guard_seconds` (3 / 6 / 7 / 8); `SpaceFortressConfig.danger_side_bonus` (0 / 250 / 350 / 450),
  `DreadnoughtConfig.herds`, `EnemyRocket.goes_round_cover` and `swaps_blocked_dumb` (`RocketBatteryMount`, `MissileCorvetteConfig`), the last
  three off on Easy only. A pooled rocket gets `goes_round_cover` back from `reset()` because it is in `_RESET_PROPS`. Difficulty decides
  whether and how eagerly a tactic is used, never its distances, and the random draws are the same either way.

- **The Open Space director and the squad channel (Phase 16 t9).** `EnemyDifficulty.DIRECTOR` / `COMMS` are not map categories but two
  per-level tables, read by `EncounterDirector` ([open_space.md](open_space.md) → *Difficulty*) and `Encounter._init()`. Gates
  `tests/integration/test_difficulty_director.gd` and the difficulty rows of `tests/unit/test_squad_comms.gd`.
- **The roster gate (Phase 16 t13), `tests/integration/test_difficulty_roster.gd`: what a new enemy, weapon or pool owes.**
  (1) Every `ShipConfig` subclass under `assault/scenes/enemies/`, and every enemy scene's config, has a `levers` or `values` map, or is
  on the test's `EXEMPT` list with a reason (Bonus Drone, Salvage Drone, Laser Emitter, Power Source, Shield
  Generator). (2) Every gun mount / rocket export named like a cooldown, charge, telegraph or lead is tagged (beam and ring mounts
  excepted). (3) Every category reaches a field; `levers` never move the wrong way from Easy to Very Hard (`values` may);
  `*_min ≤ *_max`; telegraphs keep their floors. (4) Every mine actually dropped passes the Phase 7 warning rule at all four levels.
  (5) No `BulletPool` is smaller at Very Hard than at Normal; a scene pool of an enemy whose config tags a `cooldown` / `decision`
  field is in `tests/helpers/difficulty_pool_rules.gd` (`rules()`, the family's `difficulty_pool_sizes()`) or in its `POOL_EXEMPT`.
  (6) Every registry rule returns "" on its built scene at every level in its mask, and the sixteen rules of plan §2.16 exist with
  those masks. Each check has a synthetic failing case.

**EMP on structures, Phase 11 (t12).** `DefenseTurret` (and the heavy emplacement), `LaserEmitter` (a fence post) and `ShieldGenerator` override `answers_emp()` → true, so `EMPBlastModule`, `EmpZone` and a placed EMP mine reach them through `apply_emp()` instead of the legacy `PROCESS_MODE_DISABLED` freeze; they stay tangible. A turret's brain gets `on_emp_started()` once (every mount `scan(0.0)`, light OFF) and is not ticked for the window; a generator's is not ticked either, so no `sustain()` is fed and its bubbles lapse and return after the window; a post has neither brain nor mover (`apply_emp`'s null guards), so `LaserFence.step()` polls both posts' `is_emp_disrupted()`: a disrupted post darkens the whole fence on that tick (beam cancelled, `&"laser_wall"` hazard unregistered, lamps OFF, schedule frozen, the later window wins) and the fence relights through a fresh warning phase (STATIC: warn then lit; CYCLE: cycle restarts, `phase_offset` not re-applied). A collapsed or unpowered fence ignores it. The Bonus Drone keeps the legacy freeze. Gate rows: `test_enemy_emp.gd`, `test_emp_blast_module.gd`, `test_laser_fence.gd`, `test_turret_group.gd`.

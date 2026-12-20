# Research — Enemy rework, phase 14: squad communication, idle profiles and emergent encounters

Research stage, task `cmug256uf004tm52w73qaz0r0`, epic `cmug256ua004pm52wdvir9jd0`, 2026-12-07. Code read at `08f6cf3` (the Phase 13 close).
`1-context.md` (same directory) has what exists, the reuse table, the conventions, the blast radius and the requirement list R1–R21 / hand-overs H1–H10. This
file has the scope check (§1), measured idle cost (§1.2), findings from shipped games (§2), candidate approaches per subsystem with their tradeoffs (§3),
starting numbers (§4), the test and gate-time strategy (§5), risks (§6) and the questions the plan must close (§7).

## 1. Scope check (re-validated against the code, DECISIONS.md and the Ph1–Ph13 as-built reports)

The phase scope was written before Phases 2–13 ran. Measured against what they actually built:

| # | Scope item | What the code / as-built says | Effect on this phase |
|---|---|---|---|
| S1 | §18 encounter-level communication, eight messages | **Nothing exists.** Coordination today is (a) `SquadController` — a *same-family* role board, shared state, "not a message bus" (Ph2); (b) `Encounter.tick()`'s two group reactions: unit re-engage (a mate noticed → `force_notice()` on calm mates) and `_on_member_health()` (a hit → `notify_damaged()` on wired members). A sniper, a bomber and two fighters in one encounter know nothing about each other | **Fully in scope.** The two `Encounter` reactions are already the "a mate noticed" / "a mate was hit" messages in hard-coded form; the channel should absorb or sit beside them, not duplicate them (§3.1) |
| S2 | §18 example: sniper marks → two fighters flank while it relocates | The sniper has LOCK (0.5 s) and BREAK_CONTACT / RELOCATE phases; fighters have `PassKind.FLANK_LEFT / FLANK_RIGHT` and a test-only `forced_pass_kind`; nothing connects them | **In scope**: the first and canonical reaction pair (§3.3). The `sniper_ambush` definition already puts a sniper and a two-fighter squad in one encounter |
| S3 | §18.5 idle profile for **every** family | 14 of 20 brains idle on the same solo / shared **ring orbit** (13 near-identical `_tick_idle()` copies); the Razor has the irregular legs (Ph2); heavies scan their turrets; the Fortress holds and spins; the Dreadnought circles; the Tender docks returning drones; turrets scan. Ph3 built a "minimal hub idle" for fighters / Gatlings and said "richer idle stays Ph14" | **In scope, smaller than it reads**: *turret scanning arcs* and *Razor orbit reversal* are **done**; *slow orbit* exists (the ring) but nothing orbits a *station*; *asymmetric loop*, *figure-eight*, *braking bursts* (outside the Razor), *formation drift*, *escort circling a carrier* and *idle docking / undocking* are **new** (§3.5) |
| S4 | §18.5 / epic "idle runs at a lower cost than combat" | **False today, measured (§1.2):** an idle hub ship costs what it costs in combat; ≈ 75 % of it is `EnemyMover.step()`'s hazard sampling and context avoidance, which runs every idle tick (the idle orbit never requests zero velocity). No throttling, LOD or dormancy exists anywhere | **In scope and the riskiest part.** A brain-only throttle saves ≤ 25 %; the real lever is the mover's idle hazard work, which touches physics rules ("hazards affect enemies too", IDEAS §3.2.5) (§3.6) |
| S5 | §18.5 handover "naturally, not snapping" | `AnchorIdle` NOTICING (`notice_time` 0.35–0.8 s) is the handover; the brains switch from the idle request to the combat request on the COMBAT tick. The mover's `acceleration` already smooths velocity (`move_toward`), so velocity is continuous; *facing* can jump where `turn_lerp` is 0 | **Mostly done (Ph2 / Ph13)**; this phase adds a measurable "no snap" bound per profile (velocity and heading continuity across NOTICING → COMBAT) rather than new machinery (§3.5.4) |
| S6 | §19 four encounter patterns as director definitions | **Built in Ph13 t8** (`EncounterCatalog.hub_dynamic()`: scout, sniper_ambush, heavy_patrol, convoy, with weights, placements and leashes; pinned by `test_encounter_dynamic.gd`) | **Already done as data.** What is missing is §19's *role sentences* ("Mine Layer closes escape routes, Fighters force movement, Sniper attacks from outside view"), i.e. the messages and reactions of S1 (§3.7) |
| S7 | §37 seven combinations as encounters | Two exist: **Support + Ram** (the ambient `ram_support` group, Ph13) and **Carrier + Support + Drones** (inside `convoy`, which also has two fighters). Missile Corvette + Fighter exists only inside `heavy_patrol` (with a Gunship). Swarm + Sniper, Bomber + Fighter, Carrier + Sniper and Gunship + Swarm do not exist | **In scope**: five new definitions, and for most of them a reaction that delivers the stated rationale (§3.7). Adding to `hub_dynamic()` changes `test_the_catalog_holds_the_four_dynamic_definitions` and the dynamic roll (§3.7.2) |
| S8 | §42 final design target without bespoke level scripts | Every individual step except two already exists as single-enemy behaviour: the Swarm leads its target, fighters pass on flanks, the Bomber lays across the predicted path, the Sniper relocates out of view, the Corvette aims along the predicted path, the Razor attacks on a lane, the Support picks the most-hurt ally, carrier hangars launch while engaged. **Missing:** (a) anything that makes these happen *in reaction to each other* in the order the chain describes; (b) "**Carrier arrives**": no Open Space mechanism brings a new ship into a running fight, and the composition does not fit the 30-point difficulty budget (25 threat without the Carrier, 41 with it) | **In scope**: the acceptance test. "Carrier arrives" needs a decision (§3.8.2); the reproduction must be a seeded run of an authored *definition*, with only player input scripted (§3.8.3) |
| S9 | §41 Phase 6 "rebuild Open Space spawning around compositions" | Done in Ph13 (director, definitions, budgets, cleanup) | **Done**; this phase only appends definitions |
| S10 | §40 "support ship changes target when ally dies" | Built in Ph5 t11 (`test_support_ship.gd`: "a new ward the tick after the old one is freed, killed or railed") | **Done**; only an `ALLY_DESTROYED` / `ALLY_DAMAGED` re-evaluation row is new |
| S11 | §40 "squad reassigns leader", "formation recovery" | Built in Ph2 / Ph3 (`SquadController._reassign()` on `leave()`, `release_lead()`; swarm / fighter squad rows) | **Done** at squad level; `FORMATION_BROKEN` is the *encounter*-level counterpart (§3.2) |
| S12 | H1 cross-squad / cross-family attacker arbitration (Ph3 → Ph14) | Not built; each squad opens its own `attack_window_open` | **In scope as a decision**: a minimal attack-token rule or an explicit deferral to Ph16 (it is also a difficulty lever) (§3.4) |
| S13 | H2 REAR Gatling rule; H3 squad cover; H4 squad minefield use; H5 squad beams / re-pairing; H6 Hacker mark-and-flank | All deferred here "because they need messages" | **Partly in scope**: H6's mark-and-flank is the same reaction as S2 with the Hacker as marker; H4 is "bomber / mine layer + fighter" (S7). H2, H3, H5 and enemy bodies blocking LOS are recommended **out** (no composition places three Gatlings; cover and LOS are Ph19's heavy-hull work) — the plan must record each |
| S14 | H7 dormancy of far ambient groups | Not built; Ph13 measured the hub at ≈ 9.1 ms per headless frame and deferred it here | **In scope as one of the idle-cost options** (§3.6, option C4) |
| S15 | H9 / H10 Dreadnought `engaged()` proximity rule; leash drag on boost-away | Intended / accepted in Ph13 | **Recommend leaving both** (no message changes them); `PLAYER_BOOSTING` must *not* become a re-anchor of an inbound encounter, which would reverse H10 |
| S16 | Assault | Squads exist in Assault (`WaveManager`), encounters and `AnchorIdle` do not; Ph15 migrates Assault spawning | **Out of scope for behaviour**; the channel and profiles must be mode-neutral classes that are simply absent in Assault (gated), so Ph15 can hand a wave group a channel later |
| S17 | Gate time | GUT 232.131 s at the Ph13 close; ceiling 240 s, escalation 237 s | **≈ 5–8 s of headroom.** The phase must start with a gate-room task (§5.2) |

**Summary of scope changes.** §19's patterns (S6), §41 Phase 6 (S9) and three of §40's rows (S10, S11) are already done; turret scan arcs and the Razor's
reversal (S3) are done. The real work is: the channel and the reactions (S1, S2, S7, S8, S12), the new idle profiles (S3), the idle-cost tier (S4, S14) and
the §42 acceptance run (S8). Nothing here contradicts an earlier decision except possibly **Ph10 t8 "carrier children never dock"** (only if the plan picks
idle docking for hangar children, §3.5.3) and Ph2's "engagement is shared state, not a message bus" (which *anticipated* this phase: the channel is added on top
of `SquadController`, which stays unchanged).

### 1.2 Measured idle cost (headless, debug build, this container)

Two throw-away `SceneTree` scripts (copies kept as `measure_idle_cost.gd.txt` and `measure_combat_cost.gd.txt` in this directory; `.txt` so the
load-integrity gate never sees them; run with `godot --headless --path /workspaces -s <copy>.gd`) load the real `sector_hub.tscn`, let it settle 30 frames,
then call each brain-driven ship's `brain.tick()` and `mover.step()` by hand (the body's own processing disabled with `DISABLE_MODE_KEEP_ACTIVE`, so it stays in
the physics space) and time both over 240 frames. Every hub ship was IDLE.

| Family (count) | brain µs / tick | mover µs / tick |
|---|---|---|
| Swarm Drone (4) | 95.5 | 231.4 |
| Fighter (2) / Gatling (2) | 63.1 / 45.7 | 193.9 / 189.1 |
| Razor, Sniper, Bomber, Ram, Missile Corvette, Support, Mine Layer, Tender, Hacker (1 each) | 24–44 | 157–201 |
| Twin-Laser Drone (2) | 62.0 | 160.1 |
| Heavy Gunship / Carrier / Space Fortress / Dreadnought | 118.5 / 112.2 / 119.3 / 103.1 | 162.4 / 162.5 / 115.7 / 156.0 |
| Defense turret (3) / emplacement / shield generator | 16.5 / 33.6 / 72.1 | ≈ 0 (no mover) |
| **Per frame, every hub ship idle** | **1.65 ms** | **4.17 ms** |

- With `hazard_avoidance` forced to 0 on every mover the mover total fell 4.15 → 3.17 ms (avoidance ≈ 50 µs per ship). With `step()` replaced by a bare
  `move_and_slide()` it fell to 0.18 ms (≈ 8 µs per ship). So **≈ 130 µs of an idle ship's ≈ 200 µs mover tick is `Hazards.penalty_at()` + `accel_at()`**:
  three linear walks of the hub's 21 registered hazards (fields, mines, beams; asteroids do not register) with a `hazard_info()` call each.
- **Combat costs the same as idle.** With the player parked inside the swarm's perceive radius the swarm drones (VISIBLE) measured 80.4 µs brain / 216.1 µs
  mover per tick against 95.5 / 231.4 idle. Idle is not a cheaper tier today.
- The whole hub physics frame was 10.6 ms with every enemy live and 6.5 ms with every enemy body disabled (so enemies ≈ 4.1 ms of it in a normal frame; the
  hand-called figures above include timing overhead).
- Debug-build absolute numbers are 2–4× a release export; the **ratios** are what the plan should use.

## 2. Findings from shipped games and developer writeups

Web research by a subagent, merged here; every row's source was read (the Game AI Pro PDFs as text). **No source states an idle tick rate in Hz**; where a
number below is ours, it is labelled *(judgement)*.

| # | Finding | Tradeoff it implies here | Typical values | Source |
|---|---|---|---|---|
| F1 | **F.E.A.R.: the coordination players notice was mostly announced.** Short 2–3-line squad exchanges fired on an event plus "enough squad members in proximity"; "dialogue can be used to create the illusion of behavior that has never even been implemented" (the last survivor's "I need reinforcements!" had no reinforcement code). AI also avoided, for a while, regions where comrades had been shot. | A message is worth what the player can *see*. Every reaction needs a visible tell (a light, a formation flare, a turn) more than deep logic; a cheap "avoid where an ally just died" is a readable `ALLY_DESTROYED` answer. We have no audio / bark pipeline (Ph17), so tells are motion and `StateLight` only. | Squads of 4–5; a proximity condition before an exchange fires. | http://www.gameaipro.com/GameAIPro2/GameAIPro2_Chapter02_Combat_Dialogue_in_FEAR_The_Illusion_of_Communication.pdf |
| F2 | **Attack permission from a central budget, not from each agent** (Kingdoms of Amalur "stage manager": grid capacity and attack capacity round the target, a weight per creature and per attack; a creature without a slot waits outside but in front of a free slot, which "made for natural flanking behavior"; the slot is returned after the attack). **Doom 2016**: per-attack-type tokens, requested and released, stealable by a better-placed demon. | `BEGIN_ATTACK` is better as a *granted token* than a broadcast if the goal is "not everyone at once"; one weighted budget mixes families cleanly and is a difficulty knob (Ph16). But tokens gate *every* attack: in this codebase that moves every pinned fight, density and deadline row. | Amalur example: grid capacity 12 (soldier 4, troll 8), attack capacity 10 (charge 6, club 4, lunge 5, swing 3). Doom: per-type counts, none published. | http://www.gameaipro.com/GameAIPro/GameAIPro_Chapter28_Beyond_the_Kung-Fu_Circle_A_Flexible_System_for_Managing_NPC_Attacks.pdf ; https://www.gamedeveloper.com/design/cyber-demons-the-ai-of-doom-2016- |
| F3 | **The Last of Us: a global Combat Coordinator hands out roles** (Flanker, Approacher, Investigator, …) through `RequestRole()`, picking **one ideal Flanker per frame** and rejecting the rest; only one NPC needed to be shooting while others flanked. Perception is a timer that must fill. | Roles granted by a coordinator give coordination without a planner — the §18 example is exactly "TARGET_MARKED → grant up to two flank roles". First-claimant / best-claimant wins avoids the whole squad reacting at once. The perception timer is our `notice_time`. | Perception timer "around 1 or 2 seconds"; "snuck away" after > 5 m from last known; path requests capped at 1 / 20 per frame. | http://www.gameaipro.com/GameAIPro2/GameAIPro2_Chapter34_Human_Enemy_AI_in_The_Last_of_Us.pdf |
| F4 | **Days Gone: squads form / merge / split by proximity; a shared Confidence (member average) decides press / hold / retreat**, panic is "particularly infectious", retreat alternates halves, the shared frontline moves only past a threshold through a sliding-window average, and flankers are tolerated "for a set amount of time" because the goal is "good-looking combat" rather than optimal play. | `FORMATION_BROKEN` and `RETREAT` can come from one shared value with hysteresis instead of bespoke rules; any shared value needs a dead-band or the squad dithers. Infectious panic is the readable consequence of "player kills Support → formation collapses". | No numbers; thresholds plus a sliding window; casualty effects decay "on a timescale much longer than a normal combat encounter". | http://www.gameaipro.com/GameAIProOnlineEdition2021/GameAIProOnlineEdition2021_Chapter12_Squad_Coordination_in_Days_Gone.pdf |
| F5 | **Halo 2: encounters are data, not scripts.** An "order" = a set of firing positions + a style (allowed behaviours, parameter skews) + flags; orders change on a small fixed set of triggers ("x or more squad members killed?", "squad has seen the player?"). Events such as "actor died" arrive asynchronously and add a **stimulus behaviour** into the priority tree, so higher-priority behaviours (a committed attack) still win. | The model for our definitions + reactions: an entry's *role* and a few trigger → response rules, with a message inserting a prioritised, bounded impulse rather than forcing a state. Keeps "never interrupt a committed attack" for free. A small, reviewed trigger vocabulary (our eight messages) is the point. | Few trigger types; a small style library. | https://www.gamedeveloper.com/programming/gdc-2005-proceeding-handling-complexity-in-the-i-halo-2-i-ai |
| F6 | **Cheap background agents upgraded on demand**: Hitman's crowd agents are "possessed" by full NPC AI from a pool (30 by default); the LOD Trader argues distance alone is "only marginally acceptable" and picks detail by importance under a CPU budget (e.g. out-of-view characters at a lower update rate); Unreal's Significance Manager exists so objects run "complex AI code less frequently" by a significance score. | Idle should be its own cheaper tier that hands over to the combat brain on perception, not the combat brain at a lower rate. Rank by significance (engaged encounter > in view > recently hit > far idle), not raw distance. A per-frame cap on expensive work is the robust form. | Hitman: pool 30 (60 / 90 on 6 / 8 cores); 1 200 characters per zone, 500 on screen. LOD Trader runs in "tens of µs". | https://www.intel.com/content/dam/develop/external/us/en/documents/06-create-a-scalable-and-destructible-world-in-hitman2-807276.pdf ; http://www.gameaipro.com/GameAIPro/GameAIPro_Chapter14_Phenomenal_AI_Level-of-Detail_Control_with_the_LOD_Trader.pdf ; https://dev.epicgames.com/documentation/en-us/unreal-engine/significance-manager-in-unreal-engine |
| F7 | **Idle motion is cheap steering with a little memory**: Reynolds' *wander* (a target on a circle ahead plus a small random displacement, or noise, so it is not twitchy), *offset pursuit* ("fly-by" at radius R) and *leader following* cover escort circling and formation drift; momentum low-pass filters steering. **Project Highrise** reached 1 000 NPCs at 60 FPS by running routines open-loop: action selection happens only when the action queue empties. | An idle profile can be a parametric path (orbit, lissajous figure-eight, loop) plus wander, **re-decided only when a leg ends**, with the mover's acceleration smoothing in between — the Razor's leg model generalised. "Decide at leg ends" is a cost rule that needs no clock throttle. | Wander: two knobs, circle radius (strength) and displacement (rate). | https://www.red3d.com/cwr/steer/gdc99/ ; http://www.gameaipro.com/GameAIPro3/GameAIPro3_Chapter34_1000_NPCs_at_60_FPS.pdf |
| F8 | **Splinter Cell Blacklist: a world change creates an event with a lifetime, and the first NPC to witness it claims it**; detection is a timer scaled by distance and state. (Supporting source, folded in by the subagent.) | Messages need a **lifetime** (TTL) and a **claim** so one event produces a bounded number of responders — `TARGET_MARKED` claimed by at most two fighters. | — | http://www.gameaipro.com/GameAIPro2/GameAIPro2_Chapter28_Modeling_Perception_and_Awareness_in_Tom_Clancy's_Splinter_Cell_Blacklist.pdf |

**Unreachable or thin:** Orkin's "Three States and a Plan" PDF (binary through WebFetch; not retried through `fetch-page.sh` — the Game AI Pro 2 chapter by
the same author was used instead); the Doom 2016 GDC Vault talks (paywalled; the token detail comes from the Game Developer article, which gives no counts);
Fauerby's "Crowds in Hitman" (snippets only; the Intel / IOI deck substituted). **No source for space-game squad messaging or idle LOD** (Elite, Everspace,
X4, EVE) was found; the space-specific numbers in §4 are *(judgement)* built on this game's measured speeds and radii. Phase 13's L4D / Warframe / RoR2 /
WoW / Halo-territory findings (`docs/plans/cmug256tu0045m52w1pbuu54i/2-research.md` §2) still apply to placement, pacing and leashes and are not repeated.

## 3. Candidate approaches per subsystem

### 3.1 Where the messages live (R1, R3)

| Option | How | For | Against |
|---|---|---|---|
| A1. Extend `SquadController` with a queue | Messages on the existing board; brains already hold `actor.squad` | Exists in both modes; no new reference to hand out | Boards are **per family per encounter** (`EncounterEntry.squad` keys); a sniper has no board and never shares one with fighters, so the §18 example cannot route. Mixing a cross-family bus into the role board breaks Ph2's "role board, not a bus" |
| **A2. An encounter-level channel object** | A `RefCounted` channel (name for the plan, e.g. `SquadComms`) in `global/enemy_ai/` (mode-neutral, like `EncounterTether`), one per `Encounter`, handed to each member before `add_child()` by `_spawn_instance()` / `_adopt()` as a duck-typed `comms` property (on `BaseEnemy` or the brain); **null = no channel**, the brain is today's | Cross-family; scoped to one encounter (no cross-encounter leak); null-safe and so bit-identical in Assault, tests and scene-placed enemies; Ph15 can give an Assault wave group a channel later; the Encounter already ticks after its members, which is the natural delivery point | One more property per member; the channel must be cleaned with the encounter (members hold the only strong reference, as with `SquadController`) |
| A3. `EventBus` global signals | `EventBus.squad_message(type, sender, data)` | Zero plumbing | Every ship hears every encounter; scoping by filter in every receiver; delivery order = connection order (non-deterministic across spawns); reentrant |
| A4. Direct signal wiring by `Encounter` | `sniper.phase_changed → fighter._on_mark` | No new class | Synchronous: the reaction runs **inside the sender's tick**, before or after the receiver's own tick depending on child order — the outcome depends on container order; N² wiring; a freed sender leaves dangling connections |

**Recommendation: A2**, with **deferred, double-buffered delivery**: a `post()` during tick *k* lands in an outbox; `Encounter.tick()` (which already runs after
every member) swaps it into the inbox; receivers read it on tick *k + 1*. One tick of latency (16.7 ms) is invisible; in exchange there is no reentrancy,
delivery order is the post order (members tick in container order, which is deterministic), and the single-writer rule is untouched (the channel stores data,
never moves anything). `SquadController` stays exactly as it is; the Ph2 decision stands.

**What the Encounter does with its existing reactions.** Unit re-engage and the damage re-engage are pinned Ph13 behaviour. Two choices: (i) leave them as
they are and add messages beside them (the channel is additive; lowest risk); (ii) re-express them as `ALLY_DAMAGED` / a "noticed" message on the channel (one
mechanism, but every Ph13 lifecycle row must stay green bit-for-bit). **Recommend (i)**; `ALLY_DAMAGED` is *posted* from the same `_on_member_health()` hook
(extended to every member, not only wired tethers), and the lifecycle effect stays where it is.

### 3.2 What a message is, and where each comes from (R2)

Three semantics were weighed:

- **Facts** ("player boosting", "ally X destroyed at P"): receivers decide; easy to test; never commands a ship into a committed state. Risk: too many
  receivers react at once.
- **Orders** ("fighters: flank now"): a planner in disguise; the sender must know the receivers (contradicts R3 and F5).
- **Claims / tokens on facts** (F3, F8): a fact carries a small number of claim slots; a receiver that wants to answer claims one first, so exactly *n* react.

**Recommendation: facts, with optional claim slots and a lifetime.** A message record: `type`, `sender` (weak / checked with `is_instance_valid`), `position`,
`direction` (optional), `tick posted`, `ttl`, `claims_left`. The channel keeps the latest message per type (plus a short history for `ALLY_*`), so a
receiver asks `latest(type)` / `claim(type)` on its own tick; nobody iterates a growing list.

Sources per message (who posts; recommended rule):

| Message | Posted by | Rule (starting point) | Notes |
|---|---|---|---|
| `PLAYER_BOOSTING` | **the Encounter** (sensor, once per encounter, not per member) | edge-triggered when the target's speed exceeds `boost_factor × cruise` (cruise from duck-typed `cruise_speed()` when the target has it, else a channel constant), ended after the speed has been below `cruise` for a hold time; carries the velocity direction | Velocity-based so the test harness's bare `CharacterBody2D` player can raise it and the Assault fighter's dash would too; no player change. A duck-typed `is_boosting()` on `PlayerBase` is the alternative (exact, but the harness player cannot answer it) |
| `ALLY_DAMAGED` | the Encounter (`_on_member_health()`, every member) | a `Health` decrease; position, member, fraction left; coalesced per member per ~0.5 s | Today wired only for tethers with a leash / search |
| `ALLY_DESTROYED` | the Encounter | a member's `died` (or `tree_exiting` while `was_killed`), **not** a cleanup free or a warp-out; position, scene | `BaseEnemy.died` exists; a cleaned encounter posts nothing |
| `FORMATION_BROKEN` | the Encounter (derived) | edge-triggered once when **either** a member flagged as a linchpin dies (the Support Ship; a squad LEAD with no successor) **or** the encounter has lost ≥ 50 % of its combat members at spawn; never again for that encounter (or re-armed only after a regroup) | F4/F5: a small fixed trigger, Halo's "x members killed". Its consequences are R16's "formation collapses" and "Carrier arrives" |
| `TARGET_MARKED` | a brain: Sniper on LOCK entry (the Hacker on its TELEGRAPH, H6) | position = the locked aim point; claim slots 2; ttl ≈ the sniper's lock + relocate window | §18 example |
| `BEGIN_ATTACK` | a brain: a lead / solo attacker entering its committed phase (Swarm BURST by a LEAD, fighter RUN_IN by LEAD or solo, Bomber RUN, Corvette TELEGRAPH, Ram WIND_UP, Razor WINDUP) | carries the attack's direction / line | Facts only; whether this becomes a token gate is §3.4 |
| `RETREAT` | a brain on a health-driven withdrawal: Heavy Gunship EMERGENCY boost, Carrier PANIC, a brain's DISENGAGE with low health | position | Receivers may cover (Support follows, fighters screen) |
| `REPOSITION` | a brain leaving a firing position: Sniper BREAK_CONTACT, Missile Corvette break-off, Hacker BREAK_OFF, Mine Layer BREAK_OFF | old and new point when known | §18 "while the sniper relocates" |

**Brain-side posting vs Encounter observing `phase_changed`.** Every brain already emits `phase_changed(new_phase)`; the Encounter could map phases to
messages through a per-family table and no brain would change. Against: phase enums are ints per family, so the table duplicates knowledge and silently
rots on an append; a brain-side one-liner (`post(&"TARGET_MARKED", aim_point)` through an `EnemyBrain` helper that is a no-op without a channel) is explicit and
testable per family. **Recommend brain-side posting** for the four brain messages and Encounter-side sensing for the other four.

### 3.3 Reactions: who answers what (R4, R5, R16)

Principles (F1, F5): a reaction is a **bounded impulse** that changes the receiver's *next* decision for a limited time; it never interrupts a committed or
telegraphed phase (the brain only consults messages where it would make that decision anyway); it has a per-receiver cooldown; it draws randomness only
when a message is actually consumed (so a channel-less run keeps its rng sequence); it shows a tell where one exists (the `StateLight`, a visible turn).

Proposed reaction table (the plan prunes it; **bold** = needed by the §42 chain or the §18 example):

| Family | Message → reaction (starting point) | Existing seam it rides on |
|---|---|---|
| **Fighter** | **`TARGET_MARKED` → claim one of 2 slots; the next pass is a FLANK on the side away from its squad mate's claim (opposite sides), toward the marked point.** `PLAYER_BOOSTING` → derive the next pass from the predicted path (longer lead), turning for a flank on the side the player turns from. `BEGIN_ATTACK` from a Bomber → choose the pass bearing on the open side of the bomb line (Bomber + Fighter); from a Corvette → time the pass to arrive after the salvo along the player's predicted new heading (Corvette + Fighter) | `PassKind`, `_derive_pass()`, a production twin of `forced_pass_kind` valid for one pass |
| **Swarm Drone** | **`PLAYER_BOOSTING` → the LEAD's predicted-intercept lookahead lengthens for the boost (+ `Steering.lead_target`)**; `ALLY_DESTROYED` of the lead is already handled by `_reassign()` | CLOSE_IN aim, `Steering.lead_target()` (Ph13, no consumer yet) |
| **Bomber** | **`PLAYER_BOOSTING` → if in APPROACH and the run would be legal, start the next run now with the line across the predicted retreat path** | `_choose()` / `_build_line()` already predictive |
| **Sniper** | **posts `TARGET_MARKED` on LOCK and `REPOSITION` on BREAK_CONTACT**; `BEGIN_ATTACK` from a Swarm LEAD → if SETTLE and the line is clear, start AIM now (Swarm + Sniper: "punish predictable escape paths") | phases unchanged; AIM entry earlier only from SETTLE |
| **Missile Corvette** | **`PLAYER_BOOSTING` → bias the next salvo kind to the predicted-path pattern and allow it as soon as the arc permits** | `_roll_kind()`, `_aim_point()` along the path |
| **Razor Drone** | **"attacks from the previous blind side": on `PLAYER_BOOSTING` end (the player turns back), its next attack lane is chosen on the target's rear sector relative to the *previous* facing** | `_try_start_attack()` lane test, `_roll()` |
| **Support Ship** | **`ALLY_DAMAGED` → re-run ward selection now (it already prefers the most hurt), bounded by its existing switch hysteresis (1.2× / 1.4× after `min_ward_seconds`)**; its own death is a linchpin for `FORMATION_BROKEN` | `best_candidate()`, `_update_selection()` |
| **Carrier** | **`FORMATION_BROKEN` → pull the next hangar launch forward (respecting caps and the 0.8 s door telegraph)**; as a reserve member, `FORMATION_BROKEN` → come in (§3.8.2) | `CarrierHangars` due times, `emergency_deploy()` precedent |
| Mine Layer | `PLAYER_BOOSTING` → plan the next fence ahead of the predicted path (sniper ambush: "closes escape routes") | `plan_pass()` with the fence form |
| Heavy Gunship | posts `RETREAT` on EMERGENCY; `TARGET_MARKED` → none | — |
| Hacker Frigate | posts `TARGET_MARKED` on Hijack TELEGRAPH (H6 mark-and-flank, so fighters flank a Hacker's pulse) | — |
| Ram Corvette | `ALLY_DAMAGED` of its ward-Support → none; `TARGET_MARKED` → none (it already charges the predicted point) | — |
| Gatling, Twin-Laser, Tender, Fortress, Dreadnought, turrets | **no reactions this phase** (recorded): the Gatling's convergence is already a squad protocol; the bosses run their own phase ladders; turrets do not move | — |

**`RETREAT` / `FORMATION_BROKEN` and morale (F4).** A shared morale value (casualties raise "panic", decaying slowly) driving press / hold / retreat is the
Days Gone answer and would make "formation collapses" visible: survivors break off and regroup. It is also new behaviour on every family. The cheaper reading
of "formation collapses": `FORMATION_BROKEN` makes the survivors of the same *squad* regroup (`return_home()`-style regroup round the encounter anchor for a short
hold) before re-engaging, which reuses Ph13's regroup and is testable. **Recommend the regroup reading**; record morale as a Ph16 candidate.

### 3.4 Attack arbitration (H1, H2)

| Option | For | Against |
|---|---|---|
| T1. Per-encounter attack tokens gating every committed attack (F2) | Real cross-family arbitration; a difficulty knob (Ph16) | Moves every fight; Assault density / deadline gates would need tokens too or a mode split; large |
| **T2. Tokens only on message reactions** (the `TARGET_MARKED` claim slots, one Carrier pull-forward) | Bounded responders exactly where coordination is new; zero change without a channel | Not general arbitration: a sniper shot and a ram charge can still coincide |
| T3. Defer arbitration to Ph16 | No risk now | H1 has been deferred since Ph3 "because it needs messages" |

**Recommendation: T2 now, T1 recorded as a Ph16 lever** (it is behaviour-driven difficulty: "fewer coordinated attacks" on Easy, IDEAS §29). H2 (a third
Gatling's REAR rule): **not built** — no definition places three Gatlings in a squad; record it again.

### 3.5 Idle profiles (R6–R13)

#### 3.5.1 Shape of the code

| Option | How | For | Against |
|---|---|---|---|
| P1. Per-brain bespoke idle | Each brain's `_tick_idle()` grows its own pattern | Full freedom | 13 copies already; 20 families × patterns; each needs its own tests |
| **P2. A shared idle-motion helper** | A `RefCounted` (e.g. `IdleProfile` in `global/enemy_ai/`) built by the brain next to its `AnchorIdle`, with `Kind { RING, LOOP, FIGURE_EIGHT, BURSTS, FORMATION_DRIFT, ESCORT, HOLD_SPIN, … }` (append-only) and its numbers from the family config; the brain's IDLE branch calls `profile.request(mover, delta, anchor, …)`, which issues an ordinary mover request (`orbit` / `arrive` / `formation_slot` / `hold_position`) | One implementation and one test file for every shape; `RING` reproduces today's ring exactly (a differential row) so families opt in by config; pure motion — `AnchorIdle` still decides *when* | A helper that issues mover requests lives in `global/enemy_ai/`, which the single-writer sweep reads for receiver writes — requests are allowed, writes are not (same as `EnemyBrain.return_home()`) |
| P3. Parametric position f(t) followed by `arrive` | The profile is a curve; the mover chases a point on it | Simplest maths; a figure-eight is `(a·sin t, b·sin 2t)` | Following a moving point with `arrive` brakes at every sample; needs a lookahead point and speed matching (it becomes P2 internals) |

**Recommendation: P2, with P3 as its internals for the curve kinds** (a point a fixed lead ahead on the curve, requested with `seek` at the family's idle
speed, so the path is smooth and the mover's acceleration filters it — F7's "momentum low-pass"). Re-decide only at leg ends (F7 / Zubek): a leg kind and
its parameters are drawn once per leg from the brain's `rng`, so the per-tick work is a few vector ops.

#### 3.5.2 Pattern catalogue against R9

| §18.5 pattern | Status | How (starting point) |
|---|---|---|
| Slow orbit around a station | ring exists; nothing orbits a *structure* | `RING` with `anchor` = a structure's position (the hub's derelict site / `EncounterObjective`, a turret group, a Carrier); slow = family `idle_speed` |
| Asymmetric patrol loop | new | `LOOP`: an ellipse or "egg" round an offset centre (major 1.4–2 × minor), speed varying ± 25 % with curvature; direction from `rng` once |
| Figure-eight drift | new | `FIGURE_EIGHT`: lissajous 1 : 2 (`x = a·sin θ`, `y = b·sin 2θ`), rotated by a random axis per encounter |
| Short braking bursts | Razor only | `BURSTS`: generalise the Razor legs (cruise leg → brake 0.4–0.8 s → re-accelerate), usable by heavies as an "engine test" |
| Gentle formation drift | new | `FORMATION_DRIFT`: the squad LEAD flies `LOOP` / `FIGURE_EIGHT` slowly; others hold `formation_slot()` offsets behind it (fighters / Gatlings pairs, swarm as a loose flock) |
| Escort circling a carrier | new | `ESCORT`: `anchor` follows a host node (the Carrier) every tick; members spaced by `ring_slot()`; the host's own idle drives the group |
| Docking / undocking | combat-only (Tender) | either the Tender's twin pair undocks, patrols a short loop and re-docks while idle; or hangar children dock / relaunch while calm — **the latter reverses Ph10 t8 "children never dock"** |
| Turret scanning arcs | **done** (`TurretMount.scan`) | nothing; a profile may *also* scan |
| Razor reversing orbit | **done** (Ph2) | the reference implementation for `BURSTS` |

Proposed family → profile table (judgement; the plan decides): Swarm `FORMATION_DRIFT` (flock wanders round the anchor); Razor unchanged; Fighter / Gatling
`FORMATION_DRIFT` pairs; Bomber wide `LOOP`; Sniper `BURSTS` between perches (short hops, long holds — "hide"); Ram `BURSTS` (engine test); Missile
Corvette `LOOP`; Support `ESCORT` round the encounter's highest-threat member (it already wants to stay behind it); Mine Layer `FIGURE_EIGHT`; Hacker unchanged
(lopsided ring); Tender: dock / undock cycle of its pair; Heavy Gunship slow `LOOP` + scan; Carrier unchanged (slow ring + scan) with its hangar children
`ESCORT`-circling it when calm; Fortress / Dreadnought / turrets unchanged.

#### 3.5.3 Escort circling and docking against Ph10 / Ph13

Hangar children today are `start_engaged`, adopted by the Carrier's encounter, and return to the *encounter anchor* when they lose the player (Ph13). For
"escort circling a carrier", their return point would become the Carrier (a moving anchor) while it lives, falling back to the encounter anchor after its
death. That keeps "never dock". Real docking (a child flying into a hangar mouth and being freed, then relaunched) **changes Ph10 t8** and interacts with the
hangar caps (a docked child frees a cap slot); recommend **escort circling for hangar children** and **docking only for the Tender's pair** (which already
docks), so no earlier decision changes.

#### 3.5.4 The handover ("natural, not snapping")

`AnchorIdle` already provides NOTICING (0.35–0.8 s). Snapping can come from (a) facing (`turn_lerp` 0 families point instantly at the new velocity) and (b)
the first COMBAT request being far from the idle velocity with a high `acceleration`. A testable definition: across NOTICING → COMBAT, the per-tick change
of velocity never exceeds `acceleration × delta` (already guaranteed by `move_toward`) **and** the per-tick heading change never exceeds the family's
`max_turn_rate × delta` where it has one. During NOTICING a brain may already *turn toward* the target (the Razor does), which is the "natural" part (R10).
This needs rows per profile, not new machinery.

### 3.6 Idle cost (R12, R13, H7)

Measured (§1.2): brain ≈ 25 %, mover ≈ 75 % of an idle ship; mover = hazard sampling ≈ 130 µs + avoidance ≈ 50 µs + `move_and_slide` ≈ 8 µs.

| Option | What it saves | For | Against |
|---|---|---|---|
| C1. Idle **think rate**: an IDLE brain far from the player (beyond `perceive_radius` × k) decides every *N* ticks (accumulated delta), the mover steps every tick with the last request | ≤ the brain share (≈ 25 %); with profiles that decide at leg ends (F7) it is already most of the brain saving | Simple; perception latency bounded by the distance band; deterministic (counter) | Leaves the 75 % alone; `TargetInfo.player()` still runs each tick unless the cheap distance check reads a cached player |
| C2. Idle **mover tier**: while the brain reports a calm idle, skip `_avoid()` and sample `penalty_at` / `accel_at` only when a hazard could reach (a bounding test), else every tick as today | ≈ 65–90 % of the mover share (hub anchors are placed clear of hazards by the Ph6 / Ph7 / Ph13 sweeps) | The big lever; physics still applies inside any field's reach | Touches `EnemyMover.step()` (every mover row in both modes); must be gated on a flag only an idle brain sets; idle ships drifting near a minefield lose avoidance (they could idle *into* a mine: the bounding test must use the avoidance reach, not only the field radius) |
| C3. **Bit-identical `Hazards` pre-filter** (rule 4): cache each node's `HazardInfo` bounds once per physics frame and skip nodes whose bound cannot reach the query point before calling `hazard_info()` / the per-hazard maths | Most of the 130 µs for idle **and combat** ships alike | No behaviour change (proved by the rule-4 differential); also buys **gate time** for every hub / hazard row; benefits combat CPU | A cache keyed on a frame counter is forbidden inside hand-ticked loops (rule 4: key on node / input identity); must be exactly equal for moving hazards (beams, drifting mines) |
| C4. **Dormancy** (H7): an ambient encounter whose every member is IDLE and whose anchor is beyond `reach + view_floor + margin` from the player freezes its members (process off, physics kept) until the player comes within the band again | ≈ 100 % for far groups (most of the hub at any time) | The biggest saving; nobody sees a far group | A visible-but-frozen ship if the band is wrong; frame-0 hub rows and real-physics hub tests must still see ships; mines / wrecks near a frozen group still drift; leaves "ships operating in the world" true only where the player can see — which is all R7 asks |

**Recommendation:** **C3 first** (it is the gate-room task's best production lever and lowers idle and combat cost without changing a single outcome), then
**C1 inside the idle-profile helper** (decide at leg ends; the far-band check reads a cached distance), and **C2 only if** the measured idle/combat ratio after
C3 + C1 is not clearly below 1 (the plan states the target, e.g. "a far idle ship ≤ 40 % of a combat ship's tick"). **C4 is an owner choice**: it is the honest
answer to H7 and the cheapest at scale, but it is the only option a player could ever *see* go wrong.

**How a test proves "idle costs less" (R19).** Timing rows would be flaky on a shared machine. Count work instead: the brain exposes (or a test probe reads)
counters such as *thinks*, *player queries*, *hazard samples* and *avoidance calls* per tick; the row asserts that a far idle member does ≤ 1 think per *N*
ticks and 0 avoidance calls with no hazard in reach, and that the same member in combat does one of each per tick. A single coarse timing row with a wide
ratio (idle ≤ 0.6 × combat over 600 ticks) is optional and should only print, not assert, unless it proves stable.

### 3.7 Encounter definitions (R14, R15, H4)

#### 3.7.1 Budget fit

Threat costs (`ShipConfig.threat_cost`): Swarm 1, Razor 2, Fighter 2, Gatling 3, Support 3, Bomber 4, Sniper 4, Ram 4, Tender 4, Missile Corvette 5, Mine Layer
5, Hacker 6, Heavy Gunship 10, Carrier 16. Director: difficulty 30 (engaged + live dynamic threat), 2 live dynamic encounters, 12 dynamic members, type caps
Carrier 1 / Gunship 1 / Sniper 2 / Mine Layer 1.

| §37 / §19 | Today | Proposed composition | Threat / members | Mechanic that delivers the rationale |
|---|---|---|---|---|
| Scout (§19) | `scout` | — | 4 / 3 | `PLAYER_BOOSTING` → swarm lead; Razor intercept unchanged |
| Sniper ambush (§19) | `sniper_ambush` | — | 13 / 4 | `TARGET_MARKED` → fighters flank; Mine Layer fence ahead on `PLAYER_BOOSTING`; Sniper `REPOSITION` |
| Heavy patrol (§19) | `heavy_patrol` | — | 19 / 4 | Corvette `BEGIN_ATTACK` → fighters time the pass ("chase out of safe angles") |
| Convoy (§19) | `convoy` | — | 25 / 6 | Support wards escorts; `FORMATION_BROKEN` → Carrier launch pulled forward |
| Swarm + Sniper | — | 3 Swarm + Sniper | 7 / 4 | Swarm `BEGIN_ATTACK` → Sniper starts AIM from SETTLE |
| Bomber + Fighter | — | Bomber + 2 Fighters | 8 / 3 | Bomber `BEGIN_ATTACK` (line) → fighters pass on the open side |
| Support + Ram | ambient `ram_support` | dynamic twin: Ram + Support | 7 / 2 | existing ward / repair; `ALLY_DAMAGED` re-evaluation |
| Carrier + Sniper | — | Carrier + Sniper | 20 / 2 (+ hangar children) | Sniper relocates outside the hangar fight; Carrier type cap 1 |
| Gunship + Swarm | — | Heavy Gunship + 3 Swarm | 13 / 4 | Swarm `PLAYER_BOOSTING` lead; Gunship suppression unchanged |
| Missile Corvette + Fighter | inside `heavy_patrol` | Corvette + 2 Fighters | 9 / 3 | Corvette `BEGIN_ATTACK` → fighters attack the new heading |
| Carrier + Support + Drones | inside `convoy` (with 2 fighters) | Carrier + Support + 2–3 Swarm | 21–22 / 4–5 | the rationale "destroying the support first reduces the carrier's ability to regenerate its escort force" needs a link: **the Support's presence shortens the Carrier's `launch_period` (or a live Support lets a hangar relaunch past its cap)**, ended by `ALLY_DESTROYED` of the Support. The Support cannot ward the Carrier (`accepts_ward()` false), so "repairs escorts" alone is the weak reading |

All fit the 30-point budget alone; a Carrier composition plus anything over 14 cannot run beside it (intended pacing).

#### 3.7.2 How new definitions enter the roll

`hub_dynamic()` is pinned as exactly four ids with their weights, threats and member counts (`test_the_catalog_holds_the_four_dynamic_definitions`), and the
roll is weight-proportional, so appending changes which encounter any seed rolls. Options: (a) append to `hub_dynamic()` and update that intent row deliberately
(DECISIONS entry; every other dynamic row sets `dynamic_defs` or is self-relative — `test_the_same_encounter_seed_reproduces_600_s` compares a seed with itself);
(b) a second table `hub_combinations()` mixed in by a director export (0 = today's roll); (c) the combinations only as ambient groups (they would then need
hub anchors, `_patrol_groups()` entries and the clearance sweeps). **Recommend (a)** with weights chosen so the §19 four keep the majority (e.g. combinations
0.5 each), and **(c) for none** (the hub is already 16 groups at ≈ 4 ms of enemy CPU).

### 3.8 The §42 acceptance scenario (R16, R19)

#### 3.8.1 The chain against mechanics

| Step | Delivered by | Status |
|---|---|---|
| Player boosts away | test input: player velocity ≥ 700 px/s along a heading for ~1 s | harness |
| Swarm predicts the new path | `PLAYER_BOOSTING` → lead lookahead | new reaction |
| Fighters turn for a flank | `PLAYER_BOOSTING` (and `TARGET_MARKED`) → flank pass | new reaction |
| Bomber drops mines across the retreat route | `PLAYER_BOOSTING` → run now, line across the predicted path | new reaction on existing planner |
| Sniper disappears off-screen | Sniper BREAK_CONTACT / RELOCATE beyond the view (posts `REPOSITION`) | existing |
| Missile Corvette launches a predicted salvo | `PLAYER_BOOSTING` → predicted-path salvo | new reaction on existing aim |
| Player turns back | test input: reverse heading | harness |
| Razor attacks from the previous blind side | boost-end → rear-sector lane | new reaction |
| Support repairs the wounded Fighter | the player's hits on a fighter (test damages it through its `HurtBox`) → `ALLY_DAMAGED` → ward re-evaluation → repair | existing + re-evaluation |
| Player kills Support | test damages the Support to 0 | harness |
| Formation collapses | `FORMATION_BROKEN` (Support is a linchpin) → survivors regroup | new |
| Carrier arrives and launches another squad | §3.8.2 | new |

#### 3.8.2 "Carrier arrives" inside the budget

The composition is Swarm ×3 (3) + Fighter ×2 (4) + Bomber (4) + Sniper (4) + Missile Corvette (5) + Razor (2) + Support (3) = **25 threat, 10 members**; a
Carrier is 16 more.

| Option | How | For | Against |
|---|---|---|---|
| R-a. **Reserve member** | The Carrier is an entry of the same definition, placed far (≈ 2500 px from the anchor, outside the view, inside the leash) and *held* (IDLE, not inbound) until `FORMATION_BROKEN`, then it comes in (inbound) and its hangars run while engaged | All emergent from one definition; no director change; the channel already reaches it | 41 threat for one definition: exceeds the 30 budget, so it cannot be *rolled* — only spawned through `spawn_at()` (or the budget raised); a held Carrier counts as live threat the whole time |
| R-b. **Reinforcement request to the director** | `FORMATION_BROKEN` (or `RETREAT` of the last attacker) → `EncounterDirector.request_reinforcement(enc)`: spawns a small Carrier definition 1200–2000 px out on the player's far side through the normal placement, inbound, at most once per encounter, refused by the usual budget | Reuses `try_spawn()`; "arrives" literally; the budget stays meaningful | With the budget at 30, the request after the collapse sees ≈ 25 − 3 (Support) − 2–4 (fighters) ≈ 18–20 live + 16 → refused. Needs either a **reinforcement allowance** (e.g. budget + 16, once per encounter) or freed budget |
| R-c. Smaller scenario | Drop members until 25 → 14 | Fits the budget | No longer the §42 chain |

**Recommendation: R-b with an explicit, capped reinforcement allowance** (one reinforcement per encounter, its own threat ceiling, counted toward the 48
owned / type caps), because "arrives" is the point of the last step and a reserve that sits in the world for minutes is visible scaffolding. **Owner choice**
between R-a and R-b, and on the allowance number. Either way the §42 composition is a *definition* (`strike_group` or similar) with weight 0 in the hub roll
(acceptance-only) or a weight the owner picks.

#### 3.8.3 Reproducing it without a level script

"No bespoke level script" (R16) means no code says "move enemy X to (x, y), spawn Y at t". It does not forbid scripting the **player**. The acceptance row:
spawn the definition with `spawn_at()` at a fixed anchor and seed in an Open Space harness world with a director; drive only the fake player (velocity
profile, turn, and damage applied through real `HurtBox` hits or `Health.decrease()` on the fighter and the Support — the player's "shots"); hand-tick members
then `director.tick()`; record an **event log** from the channel (message type, tick) and from brain `phase_changed` signals; assert the chain as a
**partial order with time windows** (e.g. `PLAYER_BOOSTING` before any flank pass; a fighter FLANK pass begins within *t* s of it; a Bomber RUN line crosses the
predicted path; the Sniper is beyond the view during RELOCATE; a Corvette salvo is aimed within *x* px of the predicted path; a Razor WINDUP from the rear
sector after the turn; the Support's ward is the damaged fighter; `FORMATION_BROKEN` within a tick of the Support's death; a Carrier member exists and a hangar
reaches LAUNCH). A **negative control**: the same run with the channel removed must fail at least the reaction steps (this is what proves the chain is
emergent from messages rather than coincidental).

Determinism: every member is seeded by the director; delivery order = post order; the fake player is scripted. Cost: ≈ 11 ships × 60 s × 60 ticks ≈ 40 000
member-ticks; at the measured ≈ 0.3 ms per combat ship-tick (debug, hazards absent in the harness, so lower) that is ≈ 4–8 s if run once. It must be one
shared replay (`before_all`, rule 2) whose log every row asserts on, with ordnance expired every 30 ticks as Ph13's `_fight()` does.

### 3.9 Assault

The channel and profiles are classes in `global/enemy_ai/`; nothing hands an Assault enemy a channel (no encounters there), and `AnchorIdle` / idle profiles are
never built in Assault. A guard row (extend `test_open_space_no_camera_despawn.gd`'s Assault row or `test_enemy_dual_mode.gd`) should prove an Assault wave
spawn has `comms == null` and no idle tier, so level-1 density, deadline and exit gates cannot move. Ph15 decides whether wave groups get a channel.

## 4. Starting numbers (all *(judgement)* unless sourced)

| Number | Value | Basis |
|---|---|---|
| Delivery latency | 1 tick (post on *k*, read on *k + 1*) | determinism; invisible at 60 Hz |
| `PLAYER_BOOSTING` start | target speed > 1.15 × cruise (Open Space 420 → 483 px/s) | boost exit 700 px/s, normal max 420; a 15 % margin clears thrust overshoot |
| `PLAYER_BOOSTING` end | speed < cruise for 0.5 s | the ceiling decays 700 → 420 at 400 px/s² ≈ 0.7 s; hysteresis (F4) |
| Reaction cooldown per receiver per type | 3 s | ≥ one fighter pass / one Gatling window; stops boost-tap dithering |
| `TARGET_MARKED` claim slots / ttl | 2 / lock 0.5 s + 2.5 s | §18 "two fighters"; F3 / F8 one responder per role |
| `ALLY_DAMAGED` coalescing | ≤ 1 per member per 0.5 s | a Gatling stream would otherwise post 10 / s |
| `FORMATION_BROKEN` | linchpin death (Support, leaderless squad) or ≥ 50 % combat members lost; once per encounter | F5 "x members killed" |
| Regroup hold after `FORMATION_BROKEN` | 2–3 s, then re-engage | visible collapse without leaving the fight |
| Reinforcement allowance | one per encounter, ≤ 16 threat over the budget, placed 1200–2000 px on the side away from the player's heading | Ph13 placement rules; Carrier threat 16 |
| Idle think band | full rate within 1.5 × `perceive_radius`; beyond it decide at leg ends or every 6 ticks (10 Hz) | F6 (lower rate out of view); 700 px/s × 0.1 s = 70 px latency ≪ perceive 380–1400 px |
| Idle profile speeds | each family's current `idle_speed` / `idle_radius` (unchanged defaults) | keeps the hub's look and the clearance sweeps valid |
| `LOOP` aspect / speed variation | major 1.4–2.0 × minor, ± 25 % speed | "asymmetric" visibly; F7 |
| `FIGURE_EIGHT` | lissajous 1 : 2, half-width = `idle_radius` | fits inside the same reach as the ring, so `reach_of()` and the hub sweeps hold |
| Idle-cost target | far idle ship ≤ 40 % of a combat ship's measured tick | §1.2: brain 25 % + mover hazard 65 % are the removable shares |

## 5. Testing strategy and gate time

### 5.1 Rows the scope requires (R18, R19)

- **Routing (unit, hand-ticked, no physics):** post → not visible the same tick → visible next tick → expires at ttl; claims (exactly *n*); scope (a second
  encounter's members never see it); a freed sender; a cleaned encounter drops its channel (leak check); **no channel = bit-identical** (differential row over
  one family's seeded run, as `test_anchor_idle.gd` does for tethers).
- **Sensing (integration, harness player):** `PLAYER_BOOSTING` edge, hysteresis and a tap that does not re-post inside the cooldown; `ALLY_DAMAGED`
  coalescing; `ALLY_DESTROYED` on death but not on cleanup / warp-out; `FORMATION_BROKEN` once on a Support death and on the 50 % rule.
- **Reactions (per family, both harnesses where the family runs in both, with the channel null in Assault):** the §18 pair (sniper LOCK → exactly two
  fighters flank on opposite sides; a third fighter does not), each §42 reaction, each §37 rationale mechanic, and a **boundary** per reaction: a committed /
  telegraphed phase is never interrupted (sniper LOCK, ram charge, corvette salvo).
- **Idle profiles:** each kind stays inside its declared reach (so the hub sweeps remain valid), returns to the anchor, `RING` is bit-identical to today's
  ring (differential), seeds drawn after existing draws (the hub's frozen 22 draws unchanged — `test_sector_hub_patrol.gd` green unedited).
- **Handover:** per profile, velocity and heading continuity across NOTICING → COMBAT; a boundary row where a profile mid-burst perceives the player.
- **Idle cost:** the counter rows of §3.6; if C3 is built, the rule-4 proofs.
- **§42 acceptance:** one shared replay, the partial-order assertions, the negative control.

### 5.2 Gate room

GUT is 232.1 s of 240 s. Rough allotment for the rows above: routing / sensing ≈ 1 s, reactions ≈ 3–4 s (hand-ticked dual-mode rows cost 0.02–0.06 s each,
real-physics 8× rows 0.25–0.4 s), profiles / handover ≈ 1.5 s, idle cost ≈ 0.5 s, definitions ≈ 1 s, acceptance ≈ 5–8 s: **≈ 12–16 s**. The phase must open with
a gate-room task freeing **≥ 15 s** by the `tests/README.md` rules (Ph5 t1 and Ph12 t1 are the precedents: −76.5 s and −13.7 s). Candidates to measure first
with `scripts/gate-time.sh`: rule 4 on `Hazards` (C3 above, which also serves this phase's idle-cost goal); rule 4 on the remaining hot paths of
`test_fighter_squad.gd` (≈ 39 s, the single largest file); rule 1 (16×) on tick-paced files added since Ph12 (the Ph13 encounter files); rule 2 on any repeated
encounter fight. Never by cutting ticks, samples or assertions.

## 6. Risks

1. **Reactions change existing fights.** Mitigation: every reaction is consulted only when a channel exists; every existing family spec runs without one and
   stays bit-identical (differential rows); encounter rows that do have channels (Ph13's) must stay green — the plan should check which Ph13 rows run real
   definitions (`_fight()`, the sweeps) and whether reactions alter their measured farthest-member distances (the leash rows assert `farthest < leash`).
2. **Dithering on `PLAYER_BOOSTING`.** A player who taps Shift every second would re-post constantly. Edge + hysteresis + per-receiver cooldown (§4).
3. **The acceptance row is brittle** if it asserts exact ticks. Assert a partial order with windows, and log enough to diagnose a failure.
4. **Idle mover tier (C2) breaks the hazard rule** if the reach test is too small. Use the avoidance reach (`HazardInfo.radius + hazard_pad + speed × lookahead`),
   not the field radius; keep `accel_at` exact inside any field's pull radius.
5. **Dormancy (C4) shows a frozen ship** if the band is wrong or the player zooms out (speed zoom 0.85 at 400 px/s). Band = reach + 1200 view floor + margin.
6. **Seed drift:** a profile drawing from `rng` before an existing draw changes every pinned seeded row. Draw after, or only for non-`RING` kinds.
7. **Budget creep:** a reinforcement allowance makes 46 threat possible at once; the plan must bound it (once per encounter, never while another reinforcement
   lives) and gate it with a refusal row.
8. **Gate time** (§5.2): the phase cannot land without the gate-room task first.
9. **Nothing here can be judged headless**: whether the flank reads as "because the sniper marked me", whether idle looks alive, whether the collapse is
   visible. The dossier must say so (Ph13 precedent).

## 7. Questions the plan must close (owner choices marked)

1. Channel class name and owner (recommended: a mode-neutral `RefCounted` in `global/enemy_ai/`, one per `Encounter`, handed out by `_spawn_instance()` /
   `_adopt()`; `comms` on `BaseEnemy` or on the brain).
2. Encounter's existing re-engage reactions: keep beside the channel (recommended) or re-express as messages.
3. `PLAYER_BOOSTING`: velocity rule (recommended) or a public `is_boosting()` on the player ships.
4. `FORMATION_BROKEN` rule and its consequence (recommended: linchpin or 50 % loss; survivors regroup 2–3 s). Morale (F4) → Ph16?
5. The reaction table (§3.3): which rows ship; which families explicitly do not react.
6. Attack arbitration (H1): claim slots only (recommended, T2) or full tokens; H2 recorded again.
7. Idle profile helper (P2) and the family → profile table; **docking for hangar children (reverses Ph10 t8)** or escort circling (recommended).
8. Idle-cost levers and target: C3 + C1 (recommended), C2 conditional; **dormancy C4 — owner choice**.
9. New definitions: append to `hub_dynamic()` with what weights (recommended 0.5 each) and accept the edit to the four-ids intent row; the convoy-style
   "Support regenerates the escort" mechanic.
10. **"Carrier arrives": reserve member (R-a) or reinforcement request with an allowance (R-b, recommended) — owner choice, and the allowance number.**
11. The §42 definition: in the hub roll (weight) or acceptance-only (weight 0).
12. Gate room: the task, its target (≥ 15 s), and the per-task allotments.
13. Assault: a guard row only (recommended) — confirm nothing in this phase changes Assault behaviour.

## 8. Sources

Read and used: F1–F8 URLs in §2. Earlier phases' sources on placement, pacing, leashes and search are in `docs/plans/cmug256tu0045m52w1pbuu54i/2-research.md`
§2. Unreachable: Orkin GDC 2006 PDF, Doom 2016 GDC Vault, Fauerby GDC 2012 (see §2). Measurements: §1.2 (this container, 2026-12-07, scripts kept here as
`.gd.txt`).

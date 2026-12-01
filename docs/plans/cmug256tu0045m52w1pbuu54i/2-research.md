# Research — Enemy rework, phase 13: Open Space EncounterDirector and encounter-owned enemy lifecycle

Research stage, task `cmug256tz0049m52wn9d7bk1v`, epic `cmug256tu0045m52w1pbuu54i`, 2026-12-02. Code read at `9a197cd`.
`1-context.md` (same directory) has what exists, the conventions and the requirement list R1–R21. This file has the scope check, the findings from shipped games,
the candidate approaches per subsystem with their tradeoffs, starting numbers, and the questions the plan must close.

## 1. Scope check (re-validated against the code, DECISIONS.md and the Ph1–Ph12 as-built reports)

The phase scope was written before Phases 2–12 ran. Measured against what they actually built:

| # | Scope item | What the code / as-built says | Effect on this phase |
|---|---|---|---|
| S1 | §32 EncounterDirector (definitions, spawn budget, difficulty budget, world anchor, active list, cleanup) | **Nothing exists.** `SectorHub._spawn_patrol()` places 17 groups (22 rng draws, ~25 ships) on fixed rings on frame 0, never respawns, never despawns (`sector_hub.gd:111-141`). No budget, no registry, no cleanup | **Fully in scope**, as planned. The hub has grown from "three random drones" (the ENEMIES.md snapshot) to 17 *anchored* groups with a 2107-line clearance gate; the director must **absorb** them, not discard them (§3.1). |
| S2 | §32 semantic spawn positions | Nothing. Assault places by camera offset × `WORLD_SCALE` (`WaveManager`, Ph15's to migrate); the hub places by ring + bearing | **Fully in scope**, Open Space only. A pure `SpawnPlacement` helper over `TargetInfo` (§3.3). |
| S3 | §3.3 / §33 lifecycle and leash | `AnchorIdle` (Ph2) gives IDLE / NOTICING / COMBAT / RETURNING with perceive / lose hysteresis, measured actor → player; 17 brains use it. **No SEARCHING, no last-known position, no anchor leash** (grep: no search state anywhere). Bespoke leashes exist only on the Dreadnought (`hunt_leash_radius` 1400 + `lose_seconds` 4.0), the Carrier (900 px positional clamp) and the Fortress (600 px zone) | **In scope, but as an opt-in extension of `AnchorIdle`**, not a new state machine (Ph2 rule: "later families must use `AnchorIdle`"). The three bespoke boss leashes stay; the encounter leash is an outer bound that is a no-op for them (§3.4). |
| S4 | §38 scrap camera-edge despawning, Open Space side | **Already true in the code.** No enemy is freed by camera, screen or distance in Open Space: `EnemyPathMover` has no Open Space user; `EnemyWorld.cull_rect()` / `projectile_world_rect()` return empty rects there; the Razor's `dash_max_distance` free was removed in Ph2; `EngagementBudget` is inactive; `ProjectileLifetime.use_world_rect` is a no-op. Ships leave the tree only by dying | **Shrinks to a guard**: a sweep test that keeps it true (no Open Space enemy-freeing path keyed on the camera/viewport; the single-writer gates' shape) plus the encounter cleanup as the *only* non-death removal. `cull_rect()` / `enemy_cull_rect()` (no production consumer since Ph2) are Assault API and stay for Ph15. |
| S5 | §3.2 `regroup(anchor)` | Not built (Ph1 planned it for Ph14; this phase's scope moved it here) | **Build** as a `Steering` primitive + `EnemyMover` wrapper; first consumer is the encounter's return / re-entry (§3.6). Ph14 still owns squad *messages*. |
| S6 | §3.2 `formation_slot(anchor, slot)` | **Built in Ph2**: `Steering.formation_slot(pos, vel, anchor, heading, slot_offset, speed, decel)` (`steering.gd:114`), `EnemyMover.formation_slot()` (`enemy_mover.gd:210`) | **Already done** — no work; `regroup` reuses it. |
| S7 | §3.2 `lead_target(target)` | Not built as a name. Ph1: "`lead_target` → Ph3 (it is `TargetInfo.aim_direction`)"; Ph3 decision 20: "Not built (lead = `TargetInfo.aim_direction()`)". `Steering.intercept(pos, target, speed, lookahead)` is the velocity form, `TargetInfo.intercept()` the closed-form point | **Small**: either a thin named `Steering.lead_target()` over `TargetInfo.intercept()` (falls back to `predicted_position(clamped_lead_time)`) so §3.2's list is complete, or record "satisfied by Ph3 decision 20". Recommended: build the thin primitive (the epic text asks for it) with no consumer change. |
| S8 | `break_contact`, tactical retreat (§3.3 R7) | **Built in Ph4** (`Steering.break_contact`, the Sniper / Missile Corvette / Hacker break-offs) | Retreat exists per family; this phase adds encounter **re-entry** (regroup at the anchor, then re-engage as a unit), not another retreat. |
| S9 | §2 / §38 Salvage / Emergency Cache Drone | `BonusDrone` unchanged since Ph1: rail-only, **no brain, no mover**, so it would sit still in Open Space; 1 HP; gold-modulated `drone.png`. Open Space has **no score, currency or salvage system**; its only reward vocabulary is `PickupBase` scenes | **In scope**: a new brain-driven Open Space variant that pays out pickups (§3.8). Assault's Bonus Drone stays bit-identical. |
| S10 | §41 Phase 6 "SectorHub ambient spawn replaced by the director" + Ph2 hand-over "keep an equivalent clearance check" | `test_sector_hub_patrol.gd` (75 rows) reads `hub.<ring/bearing export>`, `EnemyContainer` children, and 22 ordered seeds (`_expected_seeds()`) | **The migration must keep seeds, anchors and the container** (§3.1, approach A), so the 75 rows move with at most mechanical edits, and dynamic spawns need a **runtime** clearance check plus a gate row (§3.3). |
| S11 | ENEMIES.md Part 1 §6 "unbounded plane" | Still true: no world bounds; `Background` covers x −2280…4400, y −1791…2209 while the fortress / Dreadnought / Carrier anchors sit outside it | The director needs a **sector disc** (a radius round the hub origin) to bound dynamic spawns and wandering; no physical wall (§3.3). |
| S12 | Runtime children (decision-log hand-overs Ph3 / Ph10 / Ph11 / Ph12) | Carrier hangar children and Laser Tender pairs are `start_engaged` / orphan siblings that **never return** (no `AnchorIdle`); fortress / Dreadnought escorts die with their boss (`escort_container.gd`) but fight forever while it lives; the hub Dreadnought can be dragged into a neighbour's fight | **In scope** as encounter ownership: children adopted by the launching ship's encounter (via `EventBus.enemy_spawned_orphan` / `boss_escort_spawned`, which already exist), leashed with it (§3.5). |
| S13 | §19 encounter patterns (Phase 1 roadmap §7 row 13) | Mechanically possible since Ph5–Ph10, unauthored (decision log: "Encounter compositions … Ph13 / Ph14") | **In scope as data** (definitions: scout, convoy, sniper ambush, heavy patrol); *emergent* coordination between members (marking, flank calls) stays **Ph14**. |
| S14 | §12 `max_distance_from_player` lifetime (Ph1 deferred it here) | Every enemy projectile already has `max_time` + `max_distance` from origin (rounds 18 s / 2400 px; rockets 4–7 s / 1200–1300 px); mines have their own life (`placed_life`, the Mine Layer's 240 s backstop) | **Recommend not building**: nothing outlives its caps, and a player-distance rule would make rounds vanish when the player boosts away (a visible pop with no gain). Record the decision. |
| S15 | Ph6 note: "the director should own a `HazardContainer` per encounter" | `Hazards.container(tree)` is a global group lookup; wrecks and debris free themselves; nothing needs per-encounter hazard cleanup | **Recommend not building**; record it. Persistent mines stay after cleanup by design (IDEAS §6.3 "spatial memory"). |
| S16 | "difficulty budget" vs Ph16 tiers | Ph16 owns behaviour-driven tiers; only `accuracy` hooks exist | This phase's difficulty budget is **a threat-point cap** with one Normal value exposed for Ph16 to scale; no tier logic here. |
| S17 | §18.5 "idle should not consume combat CPU when the player is far" | Ph14 owns idle profiles. The whole hub is ≈ 9.1 ms per headless frame with every group alive | **Out of scope** beyond measuring; no dormancy/streaming of ambient groups unless the plan's measurement says the director's additions need it (§3.1 option C). |
| S18 | Gate time | GUT ≈ 222.3 s at the Ph12 close; ceiling 240 s, escalation 237 s | ≈ 15–18 s of headroom. Lifecycle rows must be hand-ticked; a gate-room task first only if the plan's allotment exceeds ≈ 10 s. |

**Summary of scope changes:** S4 is mostly already done (becomes a guard test), S6 is done, S7 is a thin alias, S14 and S15 are recommended *not* to build (recorded
decisions), S17 is deferred. S12 (children ownership) and S13 (compositions as data) are added explicitly from the decision log. Nothing contradicts an earlier
decision except **Ph1's "`regroup` → Ph14"**, which this phase's own scope overrides; the plan must say so in DECISIONS.md.

## 2. Findings from shipped games and developer writeups

Web research done by a subagent and merged here; every row's source was read (through `scripts/fetch-page.sh` where WebFetch was blocked). Values marked
*(judgement)* are derived for this game, not quoted.

| # | Finding | Tradeoff | Typical values | Source |
|---|---|---|---|---|
| F1 | **Left 4 Dead's AI Director creates and destroys enemies only inside an Active Area Set round the team**; spawn modes are Behind, Ahead, Near-a-target and **Anywhere as the fallback**; specials spawn only where the survivors cannot see; pacing is Build Up → Sustain Peak → Peak Fade → Relax on a per-player intensity that rises with damage and decays; **bosses are exempt from pacing**. | A semantic slot (ahead / behind / flank) should be a *filter* over candidate points with a guaranteed fallback, so a spawn never fails silently or lands in view. Pacing must only throttle optional pressure spawns, never an anchored encounter's required composition. L4D deletes wanderers that leave the area set — fine for ambient fodder, **contrary to our "owned until cleanup" rule** for encounters. | Mob every 90–180 s; Sustain Peak 3–5 s; Relax 30–45 s; "75 % of Mobs come from behind" (horde pressure). | https://www.readkong.com/page/the-ai-systems-of-left-4-dead-michael-booth-valve-9664541 (text mirror of Booth's Valve paper) |
| F2 | **Warframe's director spawns "ahead of the players and close to them, but out of sight"**, searching breadth-first outward and picking with a Gaussian (σ 0.5) biased to the nearest valid point; active areas and visibility **decay before deactivating** "in case the players are moving back and forth across block boundaries" (hysteresis); enemy type from a weighted roll **plus a max-simultaneous cap per type**; the active-enemy limit is lower before the alarm. | The closest analogue to ours. "Spawned behind = wasted" argues for ahead / flank over behind for pursuers; decay is exactly the hysteresis needed for FAR / leash transitions; a per-type cap stops a budget buying a sky full of heavies. Warframe teleports out-of-bubble enemies — again a pressure-enemy choice we reject for owned encounters. | Intensity cap 100, no spawns until it decays to 0; Gaussian σ 0.5 over a distance-sorted list. | http://www.gameaipro.com/GameAIProOnlineEdition2021/GameAIProOnlineEdition2021_Chapter07_Managing_Pacing_in_Procedural_Levels_in_Warframe.pdf |
| F3 | **Risk of Rain 2's Combat Director accrues credits and spends them on "cards" (enemy cost × elite multiplier)**; a failed spawn discards the card and waits; a map-wide cap is a separate valve from the budget. | Per-type cost lets one budget buy many cheap enemies or a few heavy ones; a separate live cap is still needed. Credit *accrual* over time escalates — fine for a run-based game, wrong for a hub the player returns to; a **fixed** threat cap with a refill on cleanup fits better *(judgement)*. | `credits/s = mult × (1 + 0.4·coeff) × (players + 1) / 2`; between waves 4.5–9 s (fast) / 22.5–30 s (slow); ≤ 5 per wave; map cap 40; elite cost × 6 / × 36. | https://riskofrain2.wiki.gg/wiki/Directors |
| F4 | **Minecraft uses three distance bands, not one threshold**: nothing spawns within 24 blocks of a player; a mob beyond 32 for 30 s becomes despawn-eligible; beyond 128 it despawns at once; **the idle timer resets when the mob takes damage or fights**; persistent mobs (named, structure-spawned) never despawn **and fall outside the caps**. | Cleanup needs an inner never-remove band, a dwell timer, and combat resetting the timer, so a fight never pops. Owned-until-cleanup is Minecraft's persistence flag — and its cost: **our live cap must count owned enemies even when they are far**, or persistence silently overflows the budget. | Spawn min 24 / max 128; safe 32; dwell 30 s; ≈ 40 s mean removal; hard 128. | https://minecraft.wiki/w/Mob_spawning |
| F5 | **WoW's leash**: past it a mob clears aggro, runs home, resets fully, and ignores players it passes; failure modes are **evade-bugging** (unreachable spot → mob gives up or re-engages and blocks leaving combat), **training** onto other players, and **kiting**. Community testing says Classic's leash was **time-based** (no damage exchanged), and each hostile action reset it, so mobs could be dragged across zones. | Pure distance leash → oscillation at the edge; pure timer leash → infinite kiting. Use **both**: an anchor-distance leash plus a no-damage-exchanged timer, a re-acquire radius smaller than the leash, no re-notice on the way home. Decide whether a returning enemy heals: WoW resets (anti-exploit for the mob), our fortress keeps damage (anti-exploit for the player). | Leash timer ≈ 11 s (levels 1–29) to ≈ 15 s (50–60); home radius ≈ 10–15 yd — **one tester's beta measurements, not Blizzard**. | https://warcraft.wiki.gg/wiki/leash ; https://www.warcrafttavern.com/wow-classic/guides/leash-behavior |
| F6 | **NPC search (Welsh, Game AI Pro 2 ch. 27)**: after losing a target, let the NPC still "know" where it is for a few seconds ("intuition"; Halo, Crysis, Crackdown); phase 1 checks the last known position; only an aggressive search goes on to a coordinator handing out search spots; NPCs should "filter back … in their own time" (stopping all at once reads as a hive mind); a subtle bias toward the true position steers the search. | Maps one-to-one onto VISIBLE → FAR → SEARCHING → return: a tracking grace, then last-known position, then (optionally) a sweep, then home with **staggered** timers. The encounter is the natural search coordinator (caps investigators); a strong true-position cheat reads as unfair. | Tracking grace 2–3 s; 2–3 searchers at once; LOS re-check every 1–2 s. | http://www.gameaipro.com/GameAIPro2/GameAIPro2_Chapter27_Looking_for_Trouble_Making_NPCs_Search_Realistically.pdf |
| F7 | **Halo's territoriality (Isla)**: enemies hold assigned areas so players can read whether a shot pulls the whole room; encounters play as puzzles and progress is the player expanding their safe zone; an AI's target model "can be wrong" (assumes the player is still where last seen) — a "good mistake". | A design argument *for* the leash: a bounded encounter makes threat readable and gives the player a retreat to recover in — tactical retreat / re-entry without despawning. The wrong-but-plausible last-known model *is* the search state. | ≈ 30 s per encounter cycle. | https://www.gamedeveloper.com/game-platforms/in-depth-bungie-on-eight-years-of-i-halo-i-ai |
| F8 | **Diablo III's Treasure Goblin**: never attacks, idle until hit; takes reduced damage for a few seconds after the first hit (no one-shot), then flees toward other monsters dropping a gold trail; channels a portal and escapes with no loot if not struck within 6 s, each interrupt re-flees it faster; immune to slows; **a minimap icon was added (2.1.1) so players spot it**. | A fleeing reward needs a guaranteed minimum chase window, a readable escape countdown that damage interrupts, and a way to be found. Fleeing toward enemies mixes reward with combat (good tension, but here it must not drag the player into the hub bench). Our player's bullets free off-screen (`bullet.gd:71-77`), so an off-screen goblin is unkillable — it must stay reachable. | Escape channel 6 s; post-interrupt burst ≈ 2 s. | https://diablo.fandom.com/wiki/Treasure_Goblin (via `fetch-page.sh`) |

**Unreachable or thin:** the AAAI "Third Eye Crime" occupancy-map search paper (bot wall, both routes); di.diablowiki.net goblin page (403, stub only); Booth's
original PDF (downloaded, text not extractable — the readkong mirror was used); the RoR2 per-enemy spawn distances; **no primary source for space-game encounter
spawning** (Elite, EVE, Everspace, Starfield) was found. The space-specific numbers below are therefore *(judgement)* built on this game's measured speeds and view.

## 3. Candidate approaches per subsystem

### 3.1 What the director spawns: the 17 hub groups and dynamic encounters (S1, S10, R13, R16)

| Option | How | For | Against |
|---|---|---|---|
| **A. Ambient encounters + dynamic encounters (recommended)** | Every existing `_spawn_*` group becomes an **ambient encounter definition** (same scenes, counts, squads, anchors read from the hub's existing ring/bearing exports, same order, same `_next_seed` draws) spawned by the director on frame 0 into the same `EnemyContainer`. **On top**, the director spawns **dynamic encounters** (§19 compositions) relative to the player under the budgets, from a **separate rng stream** | Seeds, anchors, container and frame-0 composition are bit-identical, so most of the 75 hub rows survive with mechanical edits; every new behaviour is additive; ambient groups get ownership, leash and cleanup / respawn for free | Two kinds of encounter to explain; the hub still carries ~25 ambient ships (unchanged frame cost) |
| B. Dynamic only | Delete the rings; the director spawns everything relative to the player by budget | Simplest model; most "director-like" | Throws away 10 phases of tuned placement and the clearance gate; every hub row rewritten; the bosses' hunting zones lose their geography; large churn for no player gain |
| C. Streamed ambient encounters | As A, but an ambient group materialises only when the player comes within its reach + view, and dematerialises after a dwell when the player leaves | Cuts CPU (R20); a natural "sector despawn rule" | Breaks frame-0 rows (Dreadnought, carrier, twin pair exist on frame 0), changes what the player sees from afar (§18.5 wants ships visibly operating in the distance), and is Ph14-adjacent. **Defer** unless measured frame cost requires it |

**Ambient groups' lifecycle under A:** owned by their encounter; members leash to the anchor (§3.4); when every *combat* member is dead the encounter is CLEARED and
**respawns after a cooldown, only while the player is outside its reach + the off-screen distance** (Ph2 deferred "hub respawn" here; F1 relax / F4 never-in-view).
Respawn seeds come from the dynamic stream (the ambient seeds stay the 22 pinned ones for the first population).

### 3.2 Definitions and budgets (R1, S16)

| Choice | Options | Recommendation and why |
|---|---|---|
| Definition format | (a) `.tres` `Resource` with a nested array of entries; (b) code-built definitions (a small builder / static table script, the `WaveBuilder` precedent) | **(b)**: hand-written nested `.tres` sub-resources are where UID mistakes happen (CLAUDE.md UID rules), and a code table is diffable and unit-testable. Definitions are immutable data; the director never writes to them (the shared-`load()` rule). |
| Placement of ships | (a) per-encounter `Node2D` parent; (b) flat in `EnemyContainer`, membership as a registry | **(b)**: `BulletPool` resolves its container as the ship's **grandparent** (`bullet_pool.gd:66`) — a per-encounter parent would make every encounter node the round container (rounds and persistent mines freed with the encounter), and the hub rows assert ordnance lands in `EnemyContainer`. |
| Threat cost per enemy | (a) a flat `threat_cost` field on each `ShipConfig` (Scoring group); (b) a table in the director keyed by scene | **(a)** fits "config-driven" (each enemy declares its own weight, like RoR2's card cost; F3) and is swept by `test_config_instance_isolation.gd` for free; (b) is a second place to forget a new enemy. Either way a roster-completeness row must fail a scene with no cost. |
| Spawn budget | live owned members (all, including far ones — F4), live encounters, **per-type caps** (F2) | Count every owned member wherever it is; cap concurrent dynamic encounters (1–2) and per-type live counts. |
| Difficulty budget | (a) RoR2 accrual; (b) fixed threat cap, refilled as encounters clear | **(b)** for a hub the player returns to (F3 tradeoff); ambient threat counts toward the live total (so dynamic pressure throttles while the player fights an ambient group) but ambient encounters are never refused (L4D bosses exempt, F1). One Normal value; Ph16 scales it. |
| Pacing | none / L4D-lite (interval + relax after a clear + not while engaged) | **L4D-lite** *(judgement values in §4)*; no intensity model (Ph16 / owner). |

### 3.3 Semantic spawn positions (R2, S2, S11)

- A pure static helper (e.g. `SpawnPlacement`) over `TargetInfo` and an rng: `RelativeTo { PLAYER_AHEAD, PLAYER_BEHIND, PLAYER_LEFT, PLAYER_RIGHT, ABOVE, BELOW, ANCHOR,
  OUTSIDE_VIEW, OBJECTIVE }` + `distance` + an angular spread; append-only enum.
- **"Ahead" is the velocity direction when the player moves faster than a threshold, else the facing** (IDEAS §5.6: "relative to the player's current velocity and facing";
  the camera rig already leads by `velocity`, not `rotation`). Left / right are ⟂ to that. **Above / below are world −Y / +Y** (screen up / down in a top-down plane).
- **OUTSIDE_VIEW** is a distance floor, not a direction: ≥ the camera's visible half-diagonal at its widest zoom + the 90 px lead + the ship's radius + a margin
  (≈ 1050 px + radius, from `open_space_camera_rig.gd` numbers); every other mode also enforces it unless the definition opts out (an ANCHOR spawn far from the player
  is already out of view).
- **Validation and fallback** (F1, F2): candidates are rejected if they are in view, outside the sector disc, or if the encounter's reach would cover the player spawn,
  a `MissionTrigger`, a `PickupBase` or a hazard element (the runtime twin of R18's sweeps); try N jittered candidates, then widen to ANYWHERE-out-of-view, else **defer
  the spawn** (never place in view, never fail silently — a verbose print).
- **OBJECTIVE**: there is no objective system; a scene-placed marker node (group `encounter_objective`, no rng draw) at the derelict site is the smallest thing that
  works; a `MissionTrigger` is a bad objective (the clearance rules forbid enemies near it).
- Bias: ahead / flank for pursuers, BEHIND only for ambushers (Sniper; F2 "behind = wasted" vs L4D's horde choice).

### 3.4 Lifecycle and leash (R3–R9, S3)

Mapping §33 onto the existing state machine (all distances in px, measured as today):

| §33 state | Meaning here | Exists today? |
|---|---|---|
| VISIBLE | `AnchorIdle` COMBAT with the player within `perceive_radius` | yes (COMBAT) |
| FAR | COMBAT with the player between `perceive_radius` and `lose_radius` (pursuing; the hysteresis band) **plus a tracking grace** after it passes `lose_radius` (F6 "intuition") | band yes; grace no |
| SEARCHING | go to the **last known position** (and optionally a short sweep) for `search_seconds`; reacquire within `perceive_radius` (+ LOS where the family uses it) | **no** |
| REENGAGE | reacquired during SEARCHING → COMBAT with a shortened (or no) notice | **no** |
| (return) | RETURNING to the anchor; **ends only at home** (Ph12 rule) | yes |
| leash | actor beyond `leash_radius` of the **encounter anchor** → disengage to RETURNING, overriding `hold_combat`, never interrupting a committed attack | **no** (bosses bespoke) |

| Option | How | For | Against |
|---|---|---|---|
| **L-A. Opt-in `AnchorIdle` extension, SEARCHING reported through RETURNING's motion (recommended)** | `AnchorIdle` gains appended internal states / fields: `search_seconds` (0 = off, bit-identical), `track_grace`, `last_known`, `leash_radius` (0 = off), and a `return_point()` that is the last known position while searching and the anchor otherwise; it still **returns RETURNING to the brain while searching**, so brains' phase enums do not change. Each brain's RETURNING request changes from `arrive(patrol_anchor)` to `arrive(anchor_idle.return_point())`, and its constructor call goes through one `EnemyBrain` factory that applies the encounter's tether | One seam; defaults bit-identical; per-brain edit is two mechanical lines × 17; committed-attack protection is inherited (brains already defer RETURNING while bursting); a `lifecycle()` getter exposes VISIBLE / FAR / SEARCHING / REENGAGE / RETURNING for tests and the encounter | The search motion is "return-shaped" (arrive at a point) for every family — no per-family sweep pattern (acceptable: Welsh's phase 1 is exactly "check the last known position") |
| L-B. A visible new `SEARCHING` value every brain maps | Append `State.SEARCHING`; 17 brains add a phase / arm | Each family can search in character | 17 bespoke phases, 17 new row sets; an unmapped arm silently keeps a brain in combat |
| L-C. Target substitution (a "ghost" `TargetInfo` at the last known position) | The brain keeps fighting a stale target during search | Zero brain phase changes | Brains fire at the ghost (suppressive fire at nothing), attack logic sees a zero-velocity target; hard to reason about and to test |
| L-D. Encounter-side supervisor only | The encounter watches distances and calls `force_notice()` / rewrites `patrol_anchor` | No brain edits | Cannot express search (no motion request seam) and races the brain's own `AnchorIdle` |

**Leash rules** *(judgement on F5 / Ph12)*: distance leash on the **actor → encounter anchor**, plus a **no-damage-exchanged timer** so a player cannot kite a member
forever just inside the leash; damage taken while RETURNING re-arms combat **only inside the leash**; RETURNING ends only at home (no re-notice on the way — the Ph12
anti-flap rule); a leashed member **keeps its damage** (the fortress precedent; no free reset for the player, no heal exploit for the enemy); the leash acts on the
**encounter as a unit** (it clears `hold_combat` for every squad in the encounter), else a squad mate holds a leashed member in COMBAT forever. The Dreadnought,
Carrier and Fortress keep their own leashes; the encounter leash for them is set ≥ their own reach, so it never fires first.

### 3.5 Ownership of runtime children (S12, R19)

| Option | How | For | Against |
|---|---|---|---|
| **O-A. Adopt via the existing signals (recommended)** | The director listens to `EventBus.enemy_spawned_orphan` and `boss_escort_spawned`; it assigns the child to the encounter of the ship that launched it (the escort signal names the boss; for orphans, the child's owner group / nearest owned launcher) and gives it the encounter's anchor and tether before its first tick (brains build `AnchorIdle` lazily in `_start()`), with `start_engaged` children starting in COMBAT | No change to the four child sources; children finally leash and are cleaned with their encounter | Orphans carry no "launched by" field: attribution by owner group is indirect (a small, explicit `launcher` field on the signal payload is the alternative, a signal-arity change) |
| O-B. Leave children as today | — | Zero risk | Carrier children and tender pairs fight forever, never cleaned (the gap three phases handed over) |

### 3.6 `regroup` and re-entry (R7, R12, S5)

- `Steering.regroup(pos, vel, anchor, index, count, spacing, speed, decel)`: `arrive` at `anchor + ring_slot(index, count, spacing)` — i.e. `formation_slot` with a
  heading-free ring slot, so a returning squad fans out round its anchor instead of stacking on one point (today every member arrives at the same `patrol_anchor`).
  Plus an `EnemyMover.regroup()` wrapper (the single-writer rule: requests only).
- Consumer this phase: the encounter's return (members regroup on slots) and **re-entry** — the encounter re-engages as a unit once regrouped (`force_notice()` on all
  members when any one perceives), which is the "tactical re-entry" of §3.3. Squad *messages* stay Ph14.
- `Steering.lead_target(pos, target, speed, t_min, t_max)`: seek `TargetInfo.intercept(pos, speed).point`, falling back to `predicted_position(clamped_lead_time(...))`;
  no consumer migration (S7).

### 3.7 Cleanup and sector despawn rules (R6, R8, R9, S4)

- **CLEARED**: every *combat* member dead (the Salvage Drone and other non-combatants excluded — `counts_toward_wave_clear` is the existing per-entity flag the encounter
  can read) → the encounter ends; ambient encounters schedule their respawn (§3.1).
- **Dynamic encounter cleanup** (F4 bands): the player beyond `despawn_radius` of the anchor for `despawn_seconds`, **no member engaged or searching**, every member out
  of view → free the members (`queue_free`), release budget. Any damage or engagement resets the dwell. This is the *only* non-death removal path in Open Space.
- **Sector disc**: dynamic encounters never spawn outside `sector_radius` round the hub origin; members that leash return toward an anchor inside it.
- **What cleanup leaves**: persistent mines (own life / backstop), wrecks and debris (self-freeing in `HazardContainer`), in-flight rounds (their pool frees them with the
  ship, `BulletPool._exit_tree`). Scene exit (mission launch) and the death reload remove everything as today.

### 3.8 The Salvage / Emergency Cache Drone (R11, S9)

| Choice | Options | Recommendation |
|---|---|---|
| Code shape | (a) a mode switch inside `BonusDrone`; (b) a new scene that inherits `bonus_drone.tscn` + a brain and mover (`SalvageDrone extends BonusDrone`, own flat config); (c) an unrelated scene | **(b)**: same visual family (§2), Assault's `bonus_drone.tscn` untouched; a new directory under `assault/scenes/enemies/` joins every roster gate (contact-damage `no_hitbox` exception like the Bonus Drone's) — or under `open_space/` and then it escapes the invariant sweeps. The plan picks; the sweeps argue for `assault/scenes/enemies/`. |
| Behaviour (F8) | idle drift near its spawn until the player is within notice range or hits it → flee (`break_contact` / `evade`, `max_speed` ≈ 0.85–0.9 × the player's 420 so a boost catches it) → after `escape_after` seconds, an escape telegraph (`StateLight` CHARGING) that damage interrupts → warp out (frees itself; not a kill, no payout). Stays inside a radius of its spawn / off the hub bench (it must not drag the player into the triggers), and never leaves the player's view distance for long (player bullets free off-screen) | — |
| Reward | No currency exists; pays out 1–2 `PickupBase` scenes (health / shield / temp buff) spawned deferred at its death point from a seeded table; never a permanent unlock (those are bench-placed and `persistent_id`-tracked) | — |
| Counting | `counts_toward_wave_clear` / `counts_as_escape` false (already on the Bonus Drone config), `ContactProfile` NONE (§16), excluded from encounter clearance and the threat budget, excluded from the Support Ship's ward filter (already excludes non-combatants) | — |
| Visual | gold-modulated `drone.png` (the Assault identity) vs a new top-down sprite | A distinct "cache carrier" sprite (drone + cargo pod + a beacon light) generated with PixelLab under the `pixel-art-generation` skill (strict top-down), so it never reads as the Assault score drone or as a combat drone. Owner choice; recommended yes. |
| Finding it | Diablo added a minimap icon (F8); Open Space has no minimap | An off-screen indicator is new HUD: recommend deferring to Ph17 (readability) and spawning the event ahead of the player within notice range instead. |

## 4. Starting numbers *(all judgement unless a source is named)*

| Quantity | Starting value | Basis |
|---|---|---|
| Off-screen floor (OUTSIDE_VIEW) | ≥ 1050 px + ship radius from the player | visible half-diagonal 930 px boosting (zoom ≈ 0.79) + 90 px lead + margin (`open_space_camera_rig.gd`) |
| Dynamic spawn distance | 1200–1600 px, ahead / flank biased | F2 "close but out of sight"; 1.7–2.3 s of boost travel |
| "Ahead" uses velocity above | 60 px/s, else facing | IDEAS §5.6; camera rig leads by velocity |
| Tracking grace (FAR past lose) | 2.0 s | F6 2–3 s; Dreadnought `lose_seconds` 4.0 is the boss end |
| `search_seconds` | 5.0 s, at the last known position | F6 phase 1; ≈ 30 s encounter cycle (F7) |
| Re-engage notice during search | 0.5 × the family's `notice_time` | judgement (the player was just seen) |
| Encounter leash | default `max(member lose_radius) + 800` px from the anchor, clamped 1800–3000; bosses ≥ their own reach | Ph12 hunt leash 1400 + perceive 1100 = 2500; F5 |
| No-damage leash timer | 12 s | F5 ≈ 11–15 s (community measurement) |
| Dynamic cleanup | player beyond leash + 1050 px for 30 s, nobody engaged / searching / in view | F4 32-block / 30 s band |
| Ambient respawn | 150 s after CLEARED, only while the player is beyond reach + 1050 px | F1 mob 90–180 s; F4 never in view |
| Pacing | a dynamic encounter at most every 90–150 s; 40 s relax after any clear; never while an ambient or dynamic encounter is engaged; never within `safe_radius` 2000 px of the hub origin | F1 (90–180 s, relax 30–45 s); the bench / triggers sit within ≈ 800 px of the origin |
| Concurrency | ≤ 2 dynamic encounters; ≤ 12 live dynamic members; per-type caps (e.g. ≤ 1 heavy, ≤ 2 snipers) | F2, F3 (map cap 40 is for a 4-player game) |
| Threat costs | swarm 1, razor 2, fighter 2, gatling 3, support 3, sniper 4, bomber 4, ram 4, missile corvette 5, mine layer 5, tender (+ pair) 6, hacker 6, heavy gunship 10, carrier 16, fortress / Dreadnought 30 | judgement from HP, weapons and the Ph2–Ph12 roles |
| Difficulty budget (Normal) | 20 threat points of live *dynamic* threat; ambient threat counted toward a total cap of ≈ 60 that blocks new dynamic spawns | judgement; F3 cost-card model |
| Sector disc | radius 6000 px round the hub origin | the outermost anchor is the Dreadnought at 4800 + leash |
| Salvage Drone | HP 120 (3 Standard shots of 50), speed 370 px/s, escape telegraph 2.0 s after 18 s, interrupted by damage (+ a 1.5 s burst), payout 1–2 pickups; event chance 1 in 3 per pacing tick | F8 (6 s channel, no one-shot); player 420 px/s |

## 5. Testing approach and gate time

- **Pure unit tests (fast, no physics)**: `SpawnPlacement` per mode (ahead by velocity and by facing at rest, flanks ⟂, above / below world axes, OUTSIDE_VIEW floor at
  every zoom, rejection near an interactable, fallback, deferral when nothing is valid — boundary rows at the exact floor); budgets (threat cap refuses the card that
  would exceed it, per-type cap, live cap counts far members — F4's lesson as a row); `AnchorIdle` extension (default bit-identical: a differential row against the
  old transitions; FAR grace; SEARCHING → REENGAGE; SEARCHING → RETURNING on timeout; leash overrides `hold_combat`; **flap boundary**: a player oscillating at
  the leash edge never re-engages before home); `Steering.regroup` / `lead_target`.
- **Hand-ticked integration** (the `_spawn_hub()` technique of `test_sector_hub_patrol.gd`, `HARNESS.open_space()`): the director reproduces the 22 pinned seeds and
  anchors; an ambient group leashes and regroups; cleanup frees exactly one encounter's members and nothing else (the container's other children, mines and wrecks
  survive); a carrier's child is adopted and leashed; the Salvage Drone flees, escapes on its timer, pays on kill, and never counts.
- **Guards**: Open Space has no camera-keyed enemy-freeing path (a source sweep with a rejecting boundary, the single-writer gates' shape); every director-placed group
  and every dynamic definition is covered by the hub clearance sweeps (`_patrol_groups()` generalised to read the director's definitions); Assault rows prove
  the extension and the director are inert with an `ArenaCamera` provider (both harnesses for the `AnchorIdle` rows; Assault never builds `AnchorIdle`).
- **Gate time**: ≈ 15–18 s of headroom. Everything above can be hand-ticked except a small number of real-physics rows (8× clock). The plan should budget ≤ 8 s and
  measure with `scripts/gate-time.sh` per task; if the allotment grows past ≈ 10 s, put a gate-room task (rule 4 / rule 1) first, as Ph12 did.

## 6. Risks

1. **Hub migration breaks the 75 clearance rows** — mitigated by approach A (same order, same draws, same container, same exports) and a differential seed row first.
2. **Seventeen brains touched** for the return-point and factory lines — mechanical but wide; defaults bit-identical; each family's existing hub-idle rows are the
   regression net (they must stay green without edits).
3. **Leash exploits both ways** (kiting vs free reset) — the two-part leash and "keeps its damage" rule; a flap boundary row.
4. **Dynamic spawns ambushing a dwelling player** — the runtime clearance check, the hub `safe_radius`, never while engaged, never in view.
5. **Children attribution** for orphans (no launcher field) — the plan must pick owner-group attribution or a payload change.
6. **Unbounded plane** — the sector disc bounds spawns; nothing bounds the player (a player 20 000 px out gets no dynamic encounters: acceptable, owner may decide).
7. **Nothing in this phase is play-testable by the gate** — pacing, leash feel and the Salvage chase need an owner playtest; say so in the dossier.
8. **Gate time** — see §5.

## 7. Questions the plan must close (owner choices marked)

1. Approach A (ambient + dynamic) vs B vs C (§3.1). Recommended A; C deferred.
2. Ambient respawn: yes after a cooldown out of view (recommended), or "dead until reload" (today's behaviour). **Owner choice.**
3. Dynamic encounters in the hub at all this phase (recommended: yes, with the §19 compositions, `safe_radius` and pacing), or director + ambient only and dynamic
   pacing in Ph14. **Owner choice.**
4. Lifecycle seam: L-A (recommended) vs L-B.
5. Leash measure and defaults; whether a leashed member keeps damage (recommended) or heals.
6. Children adoption O-A with owner-group attribution vs a `launcher` argument on `enemy_spawned_orphan`.
7. `threat_cost` on `ShipConfig` (recommended) vs a director table.
8. Objective marker node (recommended) vs none (drop OBJECTIVE until a mission system exists — would leave R2 partly unbuilt).
9. Salvage Drone: directory (assault vs open_space), new sprite (recommended) vs modulate, payout table, HUD indicator deferred to Ph17.
10. `max_distance_from_player` and per-encounter hazard containers: not built (recommended), recorded in DECISIONS.md.
11. `lead_target` as a thin primitive (recommended) vs "satisfied by Ph3".
12. Gate-room task first or not, from the plan's test allotment.

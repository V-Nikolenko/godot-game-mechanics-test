# Phase 16 — behaviour-driven difficulty tiers: research

Research stage, epic `cmug256v6005tm52wh0nd6wxl`, task `cmug256va005xm52wvku58vt5` (2026-12-22). `1-context.md` (same directory)
holds what exists: requirements R1-R12 from the attached documents, the earlier phases' hand-overs H1-H13, the files, the lever
inventory, conventions, blast radius, risks and open questions. This file holds the **scope check**, what shipped games teach, the
candidate designs with their tradeoffs, a recommendation, starting values and the testing requirements. Nothing here is decided;
the plan stage decides and the owner approves.

---

## 0. Scope check (re-validated against the code, DECISIONS.md and the as-built reports)

The phase description was written before Phases 13-15 ran. Against the code at `be7f843`:

| # | Scope item as written | What the code and decisions say | Adjustment |
|---|---|---|---|
| S1 | "Easy / Normal / Hard / Very Hard … change how enemies behave, not their HP" (§29) | Nothing exists: no setting, no tier type, no consumer. `grep -i difficulty` finds only the sniper's flag comment, the rocket's "a tier sets exports before `launch()`" comment, `threat_cost` and the director's `difficulty_budget`. | **In scope, unchanged.** Normal must be bit-identical to today (every existing gate is a Normal characterisation). |
| S2 | "applied through the profile groups (§30)" | Phase 1 decided groups would be Movement / Attack / Defense / Tactics / Scoring (DECISIONS L118-121). **Phases 2-12 did not keep that**: the 24 configs use family-specific groups (Sniper: Movement / Firing point / Cover / Shot / Engagement / Decoy / Idle; Bomber: Bombing line / Choice / Gravity bomb / Mine / Prediction / Pursuit bomb …). A tier keyed on group names cannot be generic. | **Re-read as: the tier is applied by lever *category* (decision, telegraph, cooldown, prediction, coordination, branch, variety), which is what §30's profiles mean semantically.** Each config declares which of its fields belong to which category (a tag map, §3.3); the groups in the inspector stay as they are. Renaming ≈ 900 fields' groups is not proposed (churn, no behaviour). |
| S3 | "the per-instance config copy stays intact" | `ShipConfig.privatise()` copies once per entity; `test_config_instance_isolation.gd` asserts the copy is value-identical to the shipped `.tres` and that nothing writes the shared object. | **Holds if the tier writes only the private copy and Normal is identity.** The value-identity row keeps passing at Normal; a new row asserts the shared `.tres` is unchanged after a Hard spawn. |
| S4 | "the §27 TargetInfo accuracy knob driven by the tier" | `TargetInfo.aim_direction(from, speed, accuracy)` exists; consumers: Fighter `aimed_accuracy` 0.7 (copied into its pattern at `fighter.gd:72`), Gatling `accuracy` 0.8 (`gatling_interceptor.gd:66`), Razor hard-coded 0.0 (`razor_drone.gd:52`). Most other "prediction" lives elsewhere: brain lead consts (`LEAD_MIN/MAX`), config lead fields (ram, bomber, swarm, dreadnought), rocket and turret-mount scene exports (`lead_max`, `lead_blend`). | **In scope, widened from "the accuracy hook" to "every prediction lever"**: the accuracy fields are three of ≈ 20 prediction levers; "Hard: better prediction" needs the lead fields too. Brain consts that a tier needs are promoted to config fields (a short, named list, §3.3). |
| S5 | "the §5.6 decoy telegraph and other higher-difficulty-only branches wired to the tier" | Built: `SniperConfig.decoy_telegraph` + `SniperBrain.Phase.DECOY` (Ph4 t14). Other built branch hooks: Razor `fake_chance` / `reverse_chance` (feints, orbit reversals), Hacker `pulse_lock_seconds` (the Disruptor hook, Ph9), Mine Layer mine-type weights (EMP / drifting 0), boss `max_concurrent_attacks` / critical, salvo / burst counts. | **In scope.** Very Hard = Hard values + these flags / chances. "More feints" maps to `fake_chance`; "relocates sooner, more varied angles" to `relocate_cap` / `break_cap` / `min_bearing_change` / `random_candidates` / `seed_jitter`. No new AI branch needs writing for R6. |
| S6 | "§32 difficulty budget connected to the tier" | `EncounterDirector.difficulty_budget` 30 (export), `reinforcement_allowance` 16, pacing consts. Ph13: "**Ph16 scales `difficulty_budget`, the pacing numbers and the lifecycle numbers; it must not add a second budget**." | **In scope as Ph13 framed it**: scale the one budget and the pacing; no second budget. Lifecycle numbers: only time-based ones (`search_seconds`, `track_grace`, `reengage_notice_factor`); radii / leashes stay (hub clearance sweeps read them at Normal). |
| S7 | "§40 tests for tier behaviour" + "HP identical across tiers" | Test infrastructure is rich (dual harnesses, roster sweeps, `SaveSandbox`). | **In scope.** "HP" must be defined: `max_health`, part HP on modular hulls, armour plates, `EnemyShield` capacity (§4, open question Q2). |
| S8 | "a player-facing way to choose the tier if none exists" | None exists. `SettingsState` (autoload, `user://settings.cfg`) + `SettingsPanel` (ESC → Settings, two rows) exist and invite "another key in this same store". No title screen. | **In scope as a third Settings row** + a `SettingsState` key. No new menu. |
| S9 | — (not in the phase text) | **Phase 15 changed Assault**: every non-boss level ship flies an authored route with its brain suspended (lint L7), and DECISIONS L5401 hands Phase 16 "difficulty variants of a layout (a `RouteCue.min_difficulty`-style hook) … **express Assault difficulty as route / cue variants, not AI tuning**". Route actions read the entity's private config at run time (`cfg.aim_seconds`, `cfg.salvo_telegraph`, `cfg.windup_seconds` …) while `describe()` / lint read the shipped `.tres`. | **Added to scope:** Assault difficulty is layout content (per-difficulty spawn / cue / event masks, compiled per difficulty, linted per difficulty). **Route ships must keep Normal config**, or lint checks a different level than the one that plays. Bosses / structures (`LayoutMotion.OWN`) still run their own logic in Assault — whether they take the config tier is open question Q7. |
| S10 | — | Phase 14 deferred **attack tokens (its H1) and morale (F4)** to Ph16 "as difficulty levers". | **Recorded as candidates, recommended mostly out** (§3.5): Easy's "fewer coordinated attacks" is reachable through the existing coordination levers; the bosses already have a token gate (`max_concurrent_attacks`) that the tier can scale. A general per-encounter token system gates every brain's commit point (13 brains) — its own phase-sized change. |
| S11 | — | Phase 4 left an owner question: a boosting player (> 440 px/s) gets a pursuit bomb, never a mine wall (DECISIONS L1632, L1822). | **Not a tier lever by itself.** Surface it to the owner again; a "Hard+ allows the longer-lead wall" answer would be a Very Hard branch, otherwise it stays as is. |
| S12 | — | Phase 6 / 7 / 8 / 9 hand-overs ask for hazard values, mine numbers, beam telegraphs and EW numbers "by difficulty". | Mines / beams / turret mounts / rockets are **weapon-scene exports**, reached only through their launcher (§3.4). **Hazards (wells, anomalies, fields) are environment, not enemy behaviour → recommend out of scope** (the IDEAS §29 text is about enemies). |

---

## 1. Findings from shipped games and developer writeups

Web research by a subagent, merged and checked here. Every row's page was opened unless marked. **No source publishes per-tier
numbers** (aim error, cooldown multipliers, token counts); every number in §3.6 that is ours is labelled *(judgement)*.

| # | Finding | Tradeoff it implies here | Typical values | Source |
|---|---|---|---|---|
| F1 | **Halo 3 expresses difficulty as per-difficulty scale factors over named behaviour parameters**: rate of fire, projectile error, burst error, burst separation, new-target delay, target tracking, target leading, special-fire delay, "guidance vs. player", grenade chance / timer, AI projectile velocity; accuracy "blends from inaccurate to accurate at different rates depending on difficulty level"; scenario task flags switch squad tasks on / off per difficulty. | The exact shape of a *category × multiplier* design: a few global factors per difficulty applied to tagged parameters, plus per-difficulty content flags. The page also admits some globals "aren't actually linked up in code" — a factor table needs a gate that proves every factor reaches a consumer. | Factor names only; no values published. | https://learn.microsoft.com/en-us/halo-master-chief-collection/h3/ai/difficultylevels |
| F2 | **Halo (GDC 2002, Butcher & Griesemer): players read behaviour changes only when they are obvious.** Weak enemies were called "too easy" by 36 % and "very intelligent" by 8 %; after more HP and damage, 0 % and 43 % — "tougher AI = smarter AI". "If it isn't totally obvious, it's too subtle"; an easy-hard-easy swing makes players blame the AI for the easy parts. | The strongest argument *against* behaviour-only difficulty: a Hard tier of slightly shorter cooldowns may go unnoticed. So Very Hard's branches must be **visible** (the decoy line, feints, reversals — all already have tells), and the tier must stay fixed through a run (no adaptive swing). R2 forbids the HP route the playtest found effective; the plan should say so and accept it. | 36 % / 8 % → 0 % / 43 %. | https://halo.bungie.org/misc/gdc.2002.haloai/talk.html?page=16 (also pages 17, 19) |
| F3 | **Attack permission from a budget, with per-difficulty counts.** Doom (2016): each attack type has a token pool; a demon takes a token to attack and returns it; tokens can be stolen; "each difficulty level has a different set of token counts for each attack type", and aim compensates for player movement faster on higher difficulties. Kingdoms of Amalur's stage manager (Phase 14 `2-research.md` F2) uses weighted attack capacity round the target. | Tokens are the cleanest "fewer coordinated attacks on Easy" lever, but they gate every committed attack: here that is 13 brains' commit points and every pinned fight row. The codebase already has the small form — the bosses' `max_concurrent_attacks` (2, critical 3) — which a tier can scale with no new mechanism. | No published counts (Doom); Amalur example: attack capacity 10 (charge 6, club 4, lunge 5, swing 3). | https://www.gamedeveloper.com/design/cyber-demons-the-ai-of-doom-2016- ; Amalur via Phase 14 F2 |
| F4 | **Left 4 Dead's Director: "amplitude (difficulty) is not changed, frequency (pacing) is."** Build up → sustain peak → peak fade → relax, from an estimated survivor intensity. | For our director: the tier should scale the **amount** (the one `difficulty_budget`, reinforcement allowance) and possibly the **spacing** of dynamic encounters, while the director's own logic (relax, retry, caps) stays identical — matching Ph13's "no second budget". | Sustain peak 3-5 s, relax 30-45 s; mobs every 90-180 s on Normal (ours: dynamic 90-150 s, relax 40 s). | https://www.readkong.com/page/the-ai-systems-of-left-4-dead-michael-booth-valve-9664541 (text mirror of Booth's slides; the Valve PDF's text was not extractable) |
| F5 | **Higher tiers add behaviour or content instead of only scaling numbers.** Hades' Pact of Punishment keeps stat conditions ("Hard Labor", +20 % damage) apart from "Benefits Package", which gives armoured enemies extra perks (+1 per rank); Touhou varies one pattern skeleton per difficulty (Doremy Sweet: Easy drops the pellets, Hard adds density and a partial second cycle, Lunatic a full second wave). (Devil May Cry 3's "Dante Must Die" enemy Devil Trigger: search snippet only, page not opened.) | Very Hard = additive branches (our decoy, feints, Disruptor lock) is the shipped pattern; for **Assault**, Touhou's per-difficulty variants of one authored pattern are the exact model for per-difficulty spawn / cue masks on one layout. Cost: authoring per difficulty, and every variant needs the same lint coverage as the base. | Hades: +1 perk per rank, 2 ranks. | https://www.rpgsite.net/feature/10287-hades-pact-of-punishment-heat-modifiers-and-how-to-maximize-your-rewards ; https://wiki.maribelhearn.com/wiki/Touhou_15:_Legacy_of_Lunatic_Kingdom/Doremy_Sweet |
| F6 | **Telegraphs have a human floor.** Simple visual reaction time: median 273 ms, mean 284 ms (≈ 81 M samples), plus ≈ 30 ms display lag; a dodge also needs the move itself. The Last of Us Part II splits enemy difficulty into separate settings (accuracy and projectile frequency, aggression of advancing and flanking, melee combo complexity, speed of certain enemies). | Hard / Very Hard must shorten telegraphs only down to floors that already encode reaction + move (sniper `lock_seconds` 0.5, the beam inequalities' 0.25 s margin + travel at 360 px/s, lance commit 0.5); below that, change *what* is telegraphed (decoys, feints), not how long. Separate per-axis settings are good accessibility but multiply the test matrix — one tier setting is enough for this phase. | 273 ms median (a click test: dodge decisions need more). | https://humanbenchmark.com/tests/reactiontime/statistics ; https://www.playstation.com/en-us/games/the-last-of-us-part-ii/accessibility/ |

**Failure modes reported** (merged from the sources above): (1) players do not notice behaviour changes (F2) — tells are mandatory;
(2) hidden or shifting difficulty feels unfair or gets gamed (RE4's undisclosed adaptive difficulty, Engadget; Battle Garegga's rank,
Wikipedia — both from search results, not opened) — keep the tier fixed per run and separate from the director's pacing; (3)
telegraphs cut below reaction time (F6); (4) per-tier randomness breaking replays — no source covers it; our own inference: a branch
must draw from `brain.rng` only when on, and each difficulty is its own deterministic run.

**Unreachable / thin:** GameSpot Doom Eternal difficulty article (403, also through `scripts/fetch-page.sh`); hades.fandom.com
(402 / Cloudflare 403); Valve's Booth PDF (fonts glyph-encoded, no text); 80.lv Doom GDC write-up (opened, no token content);
Halopedia Difficulty (opened, no values); GDC Vault "Embracing Push Forward Combat" (members only, not tried).

---

## 2. Requirements → where the code already helps

| Req | Existing support | Gap |
|---|---|---|
| R1 four tiers | — | A difficulty type, a store, a getter. |
| R2 no HP inflation | HP lives in `ShipConfig.max_health` (Defense group), part HP fields, shields, plates. | A sweep that fails if any difficulty changes them. |
| R3 Easy | Telegraph / decision / cooldown fields exist in every family (lever inventory). | Category multipliers; coordination levers for "fewer coordinated attacks". |
| R5 Hard | Prediction fields exist; some leads are brain consts. | Promote the named consts; floors. |
| R6 Very Hard | Decoy flag, feint / reversal chances, Disruptor lock, mine weights, boss concurrency. | Per-difficulty overrides (absolute values for flags / chances). |
| R7 through profiles | Flat grouped configs, private copy. | The category tag map per config (§3.3). |
| R8 accuracy | `TargetInfo.aim_direction(accuracy)` + patterns. | Only the numbers. |
| R9 budget | `difficulty_budget`, pacing consts. | Per-difficulty scaling at the read sites. |
| R10 choice | `SettingsState`, `SettingsPanel`. | A key and a row. |
| R11 tests | Roster sweeps, dual harnesses, `SaveSandbox`. | Per-difficulty sweeps, a suite-starts-at-Normal guard. |

---

## 3. Candidate designs and tradeoffs

### 3.1 Where the chosen difficulty lives

| Option | For | Against |
|---|---|---|
| **A. A third key in `SettingsState`** (`difficulty`, StringName `easy/normal/hard/very_hard`, default `normal`, own section `gameplay`), validated setter + `difficulty_changed(value: StringName)` signal; a small static helper (e.g. `global/enemy_ai/enemy_difficulty.gd`, `enum Level { EASY, NORMAL, HARD, VERY_HARD }`, `current()`) that every consumer calls. | `SettingsState`'s own header asks for exactly this ("another key in this same store rather than a second autoload"); persistence, validation and the change-signal idiom already tested. | A settings file is per machine, not per save slot (there are no save slots). |
| B. A new `DifficultyState` autoload | Separable | Contradicts the store's stated rule; one more autoload for one value. |
| C. Per-mission choice on the mission-select screen | Fits "choose before you play" | Open Space has enemies too; a hub-wide value is needed anyway. |

**Recommend A.** Name everything `difficulty` (never bare `tier`: `EncounterTether.idle_tier`, the idle think tier and the sniper's
firing-point tiers A/B/C already use that word).

**Test guard (risk 1 in `1-context.md`).** `SettingsState` reads `user://settings.cfg` at boot, before GUT runs a test, so a
developer who last played on Hard runs the whole Normal-characterised suite on Hard. Options: (a) the helper's `current()` returns an
explicit override when one is set and the stored value otherwise, and a GUT pre-run hook sets the override to Normal. GUT's
command line loads `res://.gutconfig.json` by default (`addons/gut/cli/gut_cli.gd:91`, `gut_config.gd:20`; CLI options win over
it) and it accepts `pre_run_script` (`gut_cli.gd:120`), so the gate command in `/agent/verify.sh` (read-only) would pick it up
unchanged; the project has no `.gutconfig.json` today, so the plan must check that adding one changes no other GUT default; (b) `SettingsState` ignores the stored difficulty while `OS.has_feature("editor")` / a headless test flag is set
(fragile, affects real headless runs); (c) every per-difficulty test sets and restores the live value, and one gate row asserts the
suite started at Normal (cheap, catches the problem but does not prevent it). **Recommend (a) + (c)**: prevention plus a row that
fails if the hook ever stops running.

### 3.2 How the difficulty reaches an enemy (the application seam)

The difficulty must land on the private config **before the root's `_ready()`** (Razor / Swarm / Fighter / Gatling / Carrier /
Jammer copy fields out there; `1-context.md` → *Values copied out of the config*), **never on a route ship**, and never on the
shared `.tres`.

| Option | For | Against |
|---|---|---|
| A. Inside `ShipConfig.privatise()` | One line, every entity | Also hits `AllyFighter` and `ScoreTracker.score_config` (not enemies); runs in `_init()` with no way to know the entity is a route ship. |
| B. `BaseEnemy._init()` right after `privatise()`, from the global | Before every spawner / test write, so explicit writes win naturally | `_init()` cannot see a `RouteFollower` (added later, before `add_child()`), so route ships would need an undo — which needs the shipped values again. |
| **C. Once, at the first `BaseEnemy._enter_tree()`**, after `privatise()`, guarded by a flag; level = per-instance `difficulty_override` if set (≥ 0) → **Normal if the node carries a `RouteFollower` child** (WaveManager, the tender and the carrier cue launch all attach it before `add_child()`; verified `wave_manager.gd:415-417`, `laser_tender.gd:149-152`) → else the global. Each tagged field is computed **from the shipped value** (`load(original path)`, captured by `privatise()` before it blanks the path) and written only if the private field still equals the shipped value. | Mode-free route exemption; runs before any child's `_ready()` (the Fortress ordering row holds); "a spawner's or test's explicit write wins" without depending on call order; idempotent on re-parent. | Needs the shipped reference: a plain (non-`@export`) member set by `privatise()` — the flatness sweep counts only `PROPERTY_USAGE_STORAGE` script properties (`test_config_instance_isolation.gd:132-137`), which a non-exported `var` is not, and `duplicate()` does not copy it (the plan should still pin both with a row). A write equal to the shipped value is treated as untouched (harmless). |
| D. Spawners stamp it before `add_child()` (Phase 15 seed precedent: director, WaveManager, every runtime spawner forwards its host's level; a sweep lists `SEEDED`-style spawners) | Fully explicit, testable per spawner | Every spawner of members (hangars, bays, tender, turret groups, twin spawn, asteroid splits, reinforcements, scene-placed hub structures) needs plumbing; a forgotten one silently plays Normal. |
| E. Read-time overlay (`config.tuned(&"aim_seconds")`) | Config never written | Hundreds of read sites, plus every value copied at `_ready()`; unreadable; the opposite of R7. |

**Recommend C** (with D's sweep idea reused only as a gate: a row that spawns every enemy scene through `difficulty_override` and
proves the tagged fields moved). Bosses and structures in Assault (OWN) would take the global level under C — see Q7.

### 3.3 What a difficulty does to a config (the table format)

| Option | For | Against |
|---|---|---|
| T1. Per-field values for each difficulty inside the config (`aim_seconds_easy` …) | Explicit | ×4 the fields; destroys "readable at a glance" (R7). |
| T2. One central table (`{SniperConfig: {aim_seconds: [1.6, 1.3, 1.1, 1.0]}}`) | Single place | Far from the field it changes; ≈ 150 rows to keep in sync with renames. |
| **T3. Category tags + global category multipliers + per-field overrides**: each config script declares a `const DIFFICULTY_LEVERS := { &"aim_seconds": &"telegraph", &"relocate_cap": &"decision", &"aimed_accuracy": &"prediction", &"decoy_telegraph": &"branch", … }` (a `const`, so not a stored property: flatness and `duplicate()` are untouched); one global difficulty profile per level holds a factor per category; optional per-field entries give a floor / ceiling or an absolute per-difficulty value (flags, chances, counts). | The config file still reads at a glance (Normal values + one map); retuning a whole category is one number (F1's Halo shape); floors sit next to the field they protect; a gate can sweep "every tagged field exists and has a numeric / bool type" and "every category factor reaches at least one field" (F1's "not linked up in code" failure). | A multiplier is a blunt instrument for some fields (accuracy saturates at 1.0; counts need rounding; a `*_min/*_max` pair must keep min ≤ max). Needs per-kind rules: time fields × factor; `accuracy` / `*_chance` lerp toward a target and clamp 0..1; ints rounded; floors applied after. |

**Recommend T3.** Categories (the §30 profiles re-read, S2): `decision`, `telegraph`, `cooldown`, `prediction`, `coordination`,
`branch` (absolute overrides only), `variety`. **Never tagged** (the R2 / R11 sweep enforces it): `max_health`, every part / module
HP, `collision_damage`, every `*damage*`, shield capacity, armour, radii (`perceive_radius`, `lose_radius`, `idle_radius`, leashes),
speeds, geometry, scoring, `threat_cost`, hazard fields, `engage_seconds` (Assault budgets), death-sequence and round-lifetime fields
(lint L8 tails).

**Consts to promote** (only those a difficulty needs; each becomes a config field with today's value, bit-identical at Normal):
`fighter_brain.gd` `LEAD_MIN/MAX` 0.3/0.8, `REACTION_LEAD` 1.2; `gatling_interceptor_brain.gd` `LEAD_MIN/MAX`, `CONVERGENCE_LEAD_MIN/MAX`;
`swarm_drone_brain.gd` `SWARM_BOOST_LEAD` 0.6; `sniper_brain.gd` `SETTLE_CAP` 1.5; `missile_corvette_brain.gd` `DUMB_SWAP_CHANCE` 0.25;
`squad_comms.gd` `REACT_COOLDOWN` 3.0 (shared: lives on the channel, so the director sets it per difficulty rather than a config).
The plan may trim this list; each promotion is a mechanical, Normal-identical change.

### 3.4 Weapon-scene levers (rockets, turret mounts, beams, mines)

These are exports on pooled scenes; `BulletPool.acquire()` → `reset()` restores the scene's values, and the rocket re-applies its
exports in `launch()` (`enemy_rocket.gd:201`). Options: (i) **leave them out** this phase (only config fields move); (ii) the launcher
applies the host's difficulty profile to a short tagged list of exports between `acquire()` and `launch()` (rockets: `turn_rate`,
`guidance_seconds`, `lead_max` as prediction; `warning_time` as telegraph), and `TurretMountBuilder.build()` does the same once per
mount (`cooldown_seconds`, `charge_seconds`, `lead_blend`); (iii) per-difficulty weapon scenes (rejected: four copies of each scene).

**Recommend (ii) for rockets and turret mounts** (they carry the heavies' and bosses' whole attack timing — without them "Hard: shorter
cooldowns" does nothing to a Heavy Gunship or a Fortress battery), **(i) for beams and mines** this phase: beams sit on documented
fairness inequalities whose gates read scene exports, and a mine's warning time is already set per drop by its layer; both can follow
in Phase 20 ("late-system integration … difficulty tiers"). The fairness gates that read rockets (`warning_time` warhead rule) must
then evaluate per difficulty.

### 3.5 Coordination: "fewer coordinated attacks" (Easy) / "tighter coordination" (Hard)

| Option | For | Against |
|---|---|---|
| **K1. Existing coordination fields**: fighter `flank_wait_max`, `lead_wait_max`, `flank_stagger`, `run_in_max`; gatling `sync_wait_max`, `swing_in_max`; `SquadComms.REACT_COOLDOWN` and the `TARGET_MARKED` claim slots (2 → 1 on Easy); boss `max_concurrent_attacks` / critical (Easy −1, Hard +1, floor 1). | No new mechanism; every lever has rows today; the boss gate is a token system already (F3). | Squads of different families still never arbitrate (Phase 14's open gap). |
| K2. A general per-encounter attack-token budget (Phase 14 H1, F3) | True "only N attackers at once" | 13 brains' commit points; moves every pinned Open Space fight row; Assault would need a mode split; phase-sized. |
| K3. Morale / infectious panic (Phase 14 F4) | Readable collapse | New shared state with hysteresis; not a difficulty lever per se. |

**Recommend K1**; record K2 / K3 again as deferred (Phase 17 / 20 candidates), with the reason. A minimal K2 restricted to Easy
("at most two committed attacks per encounter") could be revisited if the plan finds K1 too weak — but it is the one item here that
would touch every brain.

### 3.6 Starting values *(judgement — no source publishes per-tier numbers; F1-F6 justify the shape, not the numbers)*

| Category | Easy | Normal | Hard | Very Hard | Rule |
|---|---|---|---|---|---|
| decision (notice, re-pick caps, holds) | × 1.4 | × 1.0 | × 0.8 | × 0.7 | floor 0.1 s |
| telegraph (wind-up, aim, salvo / pulse telegraph, charge) | × 1.3 | × 1.0 | × 0.85 | × 0.8 | per-field floors: sniper `lock_seconds` untagged (0.5 s floor, H3); every value ≥ 0.25 s where it is a dodge window (F6 + the beam margin) |
| cooldown (periods, gaps between bursts / salvos / passes) | × 1.3 | × 1.0 | × 0.8 | × 0.75 | `*_min ≤ *_max` kept; gaps inside a burst untouched (density, rounds lifetime sweep) |
| prediction (accuracy, lead fractions, lead times) | accuracy × 0.5, leads × 0.6 | — | accuracy → min(1, +0.15), leads × 1.2 | same as Hard | accuracy clamped 0..1; lead caps respect `LEAD_MAX`-style ceilings |
| coordination (K1) | waits × 1.5, claim slots 1, boss concurrency −1 | — | waits × 0.8, boss concurrency +1 | same as Hard | concurrency ≥ 1 |
| branch (absolute) | — | — | — | sniper `decoy_telegraph` true; Hacker `pulse_lock_seconds` 1.0 (Disruptor is 1.5) *or* leave the Disruptor as the only lock ship | — |
| variety | Razor `fake_chance` 0.15, `reverse_chance` 0.2 | 0.35 / 0.35 | 0.45 / 0.45 | 0.6 / 0.5; sniper `min_bearing_change` 60°, `random_candidates` 5, `seed_jitter` 25°, `relocate_cap` × 0.75, `break_cap` × 0.75 | chances clamped 0..1 |
| director | `difficulty_budget` 20, dynamic interval × 1.3, first dynamic 60 s, reinforcement allowance 10 | 30, 90-150 s, 45 s, 16 | 38, × 0.85, 40 s, 20 | 45, × 0.75, 35 s, 24 | `max_dynamic_encounters` / member caps unchanged (cost and placement were measured at today's caps) |

These are starting points for a play-test nobody has done; the plan should keep them in one table the owner can edit.

### 3.7 Assault: difficulty as layout variants (S9, H13)

| Option | For | Against |
|---|---|---|
| **V1. A `difficulty_mask` (bit per level, default all four = today) on `LayoutSpawn`, `RouteCueMarker` and `LayoutEvent`**; `LayoutCompiler.compile(layout, issues, difficulty := NORMAL)` drops masked-out nodes; `Level1Director` compiles with the current level at load; `LayoutLint` runs per difficulty; `LayoutTimelineModel` / the dock gets a preview difficulty. | Exactly H13's "route / cue variants"; Touhou's model (F5); default mask = bit-identical; covers "Easy drops a coordinated cue", "Very Hard adds a spawn or a cue with shorter `aim` / `lock` params". | Lint runs ×4 (level 1 `check()` ≈ 0.40 s → ≈ +1.2 s); cross-references (`partner` / `target` cue params naming a spawn masked out at some difficulty) need a new lint error; L10 density budget per difficulty (Very Hard adds ships). |
| V2. `RouteCue.min_difficulty` only (the Phase 15 wording) | Smallest | Cannot express "Easy-only" or "replace"; spawns not covered. |
| V3. Separate layout files per difficulty | Simple compiler | Four copies of a level to keep in step; contradicts F5's one-skeleton model. |

**Recommend V1**, with: a lint rule "every cue param that names a spawn names one present at that difficulty"; L10 budgets per
difficulty (a per-difficulty multiplier array on `LayoutBudget`, Normal = today's peaks); L5 (stop long enough) computed with the cue's
own `aim` / `lock` params where set; and a **small authored set of level-1 variants** so the feature is exercised (e.g. Easy masks one
of the 11.0 s sniper pair's shots and the diagonal five's second burst; Very Hard adds a cue or a spawn) — the plan picks them, and
nobody can play-test them (Phase 15's caveat). Route actions stay Normal-config (§3.2 C exempts route ships); a Very Hard Assault
decoy would be a new `rail_shot(decoy)` route-action param — optional, the plan decides.

### 3.8 Changing the difficulty mid-session

| Option | For | Against |
|---|---|---|
| **M1. Applies to what spawns next**: live enemies keep their copy; the director reads the level at each budget check; an Assault level reads it once when its layout compiles (a change takes effect at the next mission). The Settings row shows the value; the plan may add a one-line hint. | No live mutation; deterministic within a level; simple to test. | A player who lowers it mid-fight still faces the current enemies. |
| M2. Lock the row during Assault missions | Prevents mid-level confusion | A disabled row needs its own UI state. |
| M3. Re-apply live to every enemy | Immediate | Values copied at `_ready()` (lever inventory) would need re-copying; breaks determinism; F2's "consistent challenge". |

**Recommend M1.**

---

## 4. Testing requirements (for the plan's test plan)

Deterministic, mostly data-level, Normal-identical; behaviour rows hand-ticked at two or three difficulties, not four × every family.

1. **Settings** (`test_settings_state.gd` style, `SaveSandbox`): default Normal on empty disk, round trip, unknown value → Normal with a
   warning, redundant set emits nothing, signal arity. **Suite guard**: a row asserting the level is Normal at suite start (fails if
   the pre-run hook stops running). Panel: a third row cycles easy → normal → hard → very hard → easy and reflects a change made behind
   its back (`test_pause_menu_settings.gd` style; rows 0 / 1 addressed by index keep their tests).
2. **HP / stat identity** (R2 / R11; sweep shape of `test_config_instance_isolation.gd`): for every enemy scene (directory-swept
   roster) at each of the four levels, the built entity's `Health.max_health` / `current_health`, every `EnemyModule` / part health,
   every `ArmorPlate`, every `EnemyShield` capacity, the contact `HitBox.damage` and every config field outside the tag maps are
   identical to Normal. Boundary: a synthetic config that tags `max_health` must fail the sweep.
3. **Each difficulty changes behaviour parameters** (R11): for every config class with a tag map, at least one tagged field differs at
   Easy, Hard and Very Hard from Normal; monotonic order per category (Easy ≥ Normal ≥ Hard ≥ Very Hard for time categories; the
   reverse for prediction); `*_min ≤ *_max` holds; every category factor reaches at least one field (F1's failure). Normal tiered copy
   is value-identical to the shipped `.tres` (the existing isolation row, unchanged) and the shared `.tres` is untouched after a Hard
   spawn.
4. **Floors per difficulty** (H3 / H8 / F6): sniper `lock_seconds` = 0.5 at every level; every tagged telegraph ≥ its floor; the
   rocket warhead fairness and round-lifetime sweeps evaluated with each level's values; turret-mount values per level.
5. **Seam rows**: `difficulty_override` beats the global; a ship with a `RouteFollower` child stays Normal under a Hard global; an
   explicit pre-`add_child()` config write survives a Hard spawn; re-parenting does not re-apply; the Razor / Swarm / Fighter /
   Gatling values copied at `_ready()` carry the tiered value (identity read from the brain / pattern, not the config).
6. **Behaviour rows** (both harnesses only where the behaviour is mode-neutral; Open Space only for Very Hard branches): Very Hard
   sniper enters `Phase.DECOY` before AIM, Normal never does (same seed); Easy aim lasts `1.3 × 1.3` s, measured in ticks; Razor feint
   counts over a fixed seed set ordered Easy < Normal < Very Hard; Fighter aim point against a moving target is nearer the intercept
   on Hard than on Easy; boss `attack_gate()` admits one more mount on Hard; corvette salvo period measured on Hard < Normal.
7. **Director** (R9): at a fixed seed the same encounter is refused with `SpawnResult.THREAT` on Easy and spawned on Hard; the
   dynamic clock interval differs; Normal reproduces every pinned `test_encounter_dynamic.gd` row unedited (`difficulty_budget`
   export stays 30 = Normal).
8. **Assault** (S9): `compile(layout, issues, d)` drops exactly the masked nodes; default masks compile identically to today; lint
   zero errors at every difficulty for every `*_layout.tscn`; the new cross-reference rule fails on a synthetic layout; a short
   determinism row per difficulty (same difficulty → same hash; level 1 Easy ≠ Normal where a variant exists).
9. **Boundary cases**: an out-of-range stored value; a tag naming a field that does not exist (gate fails loudly); `accuracy` already at
   1.0 on Hard stays 1.0; an int count rounds, never to 0 where 0 disables the attack.

**Gate time.** Data sweeps over ≈ 30 scenes × 4 levels are instantiate-and-read (≈ 0.5-1.5 s); lint ×4 ≈ +1.2 s; behaviour rows
hand-ticked ≈ 2-4 s; total plausibly ≈ 5-8 s against ≈ 39 s of room (198.0 s at the Phase 15 close, 237 s phase line). Allotments
per task are the plan's job.

---

## 5. Recommendation in one paragraph

Store the difficulty as a `SettingsState` key with a third Settings row (no new autoload, no new menu) and a GUT pre-run guard that
pins Normal. Apply it once per enemy at the first `_enter_tree()`, onto the private config, from the shipped values, only to fields
the config's own `DIFFICULTY_LEVERS` map tags by category, with global per-category factors, per-field floors and absolute Very Hard
overrides — Normal is identity, so every existing gate stays green unedited. Route ships (anything carrying a `RouteFollower`) stay
Normal; Assault difficulty is a per-difficulty mask on layout spawns, cues and events, compiled and linted per difficulty. Promote a
short list of brain consts so prediction and coordination reach the tier; scale rockets and turret mounts through their launcher;
leave beams, mines and hazards for later. Scale the director's one budget, its pacing and its time-based lifecycle numbers. Very
Hard turns on branches that already exist (sniper decoy, more feints and reversals, varied relocation), each with a visible tell.
Prove it with an HP / damage identity sweep, a per-difficulty "moves every category, respects every floor" sweep, a handful of
behaviour rows and per-difficulty lint.

## 6. Questions for the owner (carried to the plan)

1. **Damage and speed**: frozen across difficulties (strict behaviour-only, recommended) or may Very Hard raise them?
2. **Shields, repair and plates**: HP-like and frozen (recommended), or behaviour?
3. **Weapon scenes**: rockets + turret mounts this phase, beams / mines later (recommended) — or all, or none?
4. **Attack tokens / morale** (Phase 14 hand-over): existing coordination levers only (recommended), or a minimal Easy-only token cap?
5. **Phase 4's boosting-player mine wall**: keep as is, or make the longer-lead wall a Very Hard branch?
6. **Assault**: which level-1 variants to author (and whether Very Hard gets a route-action decoy)?
7. **Bosses and structures in Assault** (`LayoutMotion.OWN`): take the config difficulty (recommended: they are the only Assault
   entities whose own logic runs; their tails and phase gates are then checked per difficulty), or stay Normal like route ships?
8. **Hazards**: out of scope (recommended)?

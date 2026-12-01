# Phase 12 t8 — the Dreadnought fights back (weapons, per-part gate, extreme weapons)

Builds epic plan §2.8 (`docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md`) on the t6 shell and the t7 movement. The epic plan is approved; this file fixes the
implementation choices §2.8 leaves open and the row mechanics. Nothing here changes an epic-plan number.

## Problem

Today the Dreadnought hunts the player but never shoots. After this task it fires three readable weapons from its four WEAPON parts: two broadside batteries
that ripple six heavy shells abeam while the hull's own long arc walks the lanes across the player, a missile rack that throws a five-rocket fan, and a
bow-chasing torpedo tube that fires when the player is ahead of the nose. Killing a part silences exactly that weapon. Losing both engines or critical core
damage shortens every cooldown (the extreme-weapons phase). It never fires broadsides while slewing hard (jets, U-turns), never fires its own rockets and its
own torpedoes into each other, and never shoots from outside the Assault view.

## Design

### D1. Scene: `MountSlots` on the four WEAPON parts (`dreadnought.tscn`)

`TurretMountSlot` markers, every one `pool_period_factor` 0.45 (= `crippled_cooldown_factor` 0.6 × `critical_cooldown_factor` 0.75, pinned by a row):

| Part | Slot (part-local position) | `variant` | `rest_bearing_deg` | `traverse_deg_override` |
|---|---|---|---|---|
| `BroadsidePort` | `Bow` (0, 60), `Mid` (0, 0), `Stern` (0, −60) | 6 HEAVY_CANNON | 0 (port abeam) | 40 |
| `BroadsideStarboard` | same, mirrored order Bow / Mid / Stern | 6 | 180 (starboard abeam) | 40 |
| `MissileRack` | `Slot0` (0, 0) | 9 MISSILE_FAN | 90 (bow) | none (360) |
| `TorpedoTube` | `Slot0` (0, 0) | 10 TORPEDO_TUBE | 90 (bow) | 110 (±55°) |

Bearings are local to the slot's parent chain (the part, then the hull), Godot convention; the nose is local +y = 90°. Tick order = module order then slot order
(`ModularHull.build_mounts`), so a side ticks bow → mid → stern. Slot ext_resource reference is UID-less (path only).

### D2. One wiring call: `DreadnoughtBrain.wire_mounts()`

The root keeps `_hull.build_mounts(self, rng, owner_group, Callable(), 0)` and replaces its inline gate loop with `_brain_node.wire_mounts()`, which, for every
mount of every WEAPON part (part id bound):
- `mount.telegraph_gate = attack_gate_for.bind(id)`;
- `mount.phase_changed` → `_on_mount_phase(phase, id)`: records `_last_telegraph[id] = _clock` on TELEGRAPH entry (the ripple rule; `_clock` is the brain's own
  accumulated tick time);
- `mount.round_fired` → `_on_round_fired(projectile, id)`: a rack projectile joins `_own_rockets`, a tube projectile `_own_torpedoes` (Dictionaries used as sets),
  and its `expired` is connected `CONNECT_ONE_SHOT` to `_on_own_expired(projectile)`, which erases it from both sets. `live_own_rockets()` /
  `live_own_torpedoes()` prune freed instances and return the size (public);
- broadside mounts only: `cooldown_seconds = maxf(cooldown_seconds, config.broadside_cooldown_seconds)` (only upward: build-time pools stay sufficient).
Why in the brain: the gate, the ripple record and the own-ordnance record must agree on which part a mount belongs to; one loop keeps them from drifting.

### D3. The gate `attack_gate_for(part_id)` (epic §2.8 rules, in order)

1. **Ram** — reads the brain's own `phase` field: `WIND_UP` or `CHARGE` → false for every part; `LINE_UP` → false for `missile_rack`. t7 never enters them,
   so this is inert until t10 sets the phase (a direct-gate row pins it now).
2. **Own-ordnance separation** — `missile_rack`: false while `torpedo_tube` is committed or `live_own_torpedoes() > 0`; `torpedo_tube`: false while
   `missile_rack` is committed or `live_own_rockets() > 0`.
3. **Ripple** — a broadside part: false while `_clock − _last_telegraph[id] < broadside_ripple_gap − CLOCK_EPS`.
4. **Already committed** → true (a side counts once).
5. **Cap** → `committed_parts() < attack_cap()` (unchanged from t6).

### D4. Weapons tick `_tick_weapons(delta, target)` (after movement in `tick()`; the fortress's shape)

- `_clock += delta` first.
- Not engaged (`phase < HUNT`: IDLE, NOTICING, RETURNING, ENTER) or no target → every mount `scan(delta)`.
- EMP window (`actor.emp_seconds_left() > 0`) → `can_fire` false (the brain is not ticked then anyway; `on_emp_started()` already scans).
- Line of sight: `can_see_player()` on a physics frame only (a hand-ticked row counts it clear); a mount that `fires_past_cover()` (rack, tube) ignores it.
- **Assault: per mount**, `EnemyWorld.view_rect()` must contain the mount's own pivot (the rect read once per tick). Stricter than the fortress's hull-centre
  test, and needed: the hull is 448 px long, so its centre can be in view with the bow tube outside it.
- **Broadside hold:** a broadside mount gets `can_fire` false while `jets_active()` or `commanded_turn_rate() > broadside_fire_turn_cap + 1e-6`.
  `commanded_turn_rate()` = |angle the brain's heading turned this tick| / delta (the bias included), recorded in `_tick_movement` (public, read by rows).
  A telegraph in progress then drops back to TRACK and a burst stops (`TurretMount`'s own rule for a withdrawn `can_fire`).

### D5. Extreme weapons (`_set_attacks()`, called from `on_boss_phase()`)

On the first `crippled` entry: every live (non-destroyed part's, valid) mount's `cooldown_seconds *= crippled_cooldown_factor`, guarded by `_crippled_cut`; on the
first `critical` entry the same with `critical_cooldown_factor`, guarded by `_critical_cut`. `_cooldown_factor` = product of the factors applied (1.0, 0.6, 0.75 or
0.45). The cap already rises to `critical_max_concurrent_attacks` (t6's `attack_cap()`).

`attacks_snapshot()` = `[_cooldown_factor, attack_cap(), config.broadside_ripple_gap]` (phase-driven fields only).

### D6. Config (`Weapons` group, flat; values from epic §2.16)

`broadside_cooldown_seconds` 3.2, `broadside_ripple_gap` 0.25, `broadside_fire_turn_cap` 0.30, `crippled_cooldown_factor` 0.6, `critical_cooldown_factor` 0.75.

### D7. Fixture

No change unless the gate-time delta needs it; then `opts.bare` (frees every `MountSlots` node before `add_child()`), used only by `test_dreadnought_movement.gd`
rows (they assert nothing about weapons). Recorded in `tests/README.md` → *Gate time* either way.

Alternatives rejected: a separate gate Callable per mount kind (the epic fixes `attack_gate_for.bind(id)`); counting own ordnance by scanning the pools'
`_active` lists every gate call (reads pool internals and costs a scan per ask); hull-centre in-view test (D4).

## Build sequence

1. Config fields + `.tres`; `test_dreadnought_weapons.gd` rows written first (they fail: no slots).
2. Scene slots (D1).
3. Brain: `wire_mounts()`, own-ordnance sets, ripple record, gate rules 1–3, `_tick_weapons`, `commanded_turn_rate()`, `_set_attacks()`, `attacks_snapshot()`; root
   calls `wire_mounts()`.
4. `test_dreadnought.gd` `BUILT_KEYS` += ATTACKS.
5. Run the touched files, then the gate twice (`scripts/gate-time.sh`); apply `opts.bare` only if the delta over the baseline exceeds 2.8 s.
6. `ENEMY.md` (weapons, the bow-chaser and its windows measured from the tube's pivot), `tests/README.md` gate-time line, `DECISIONS.md` lines.

## Test plan — `tests/integration/test_dreadnought_weapons.gd`

Spawned through the fixture (`quiet: false`, escort caps 0 via `props`), physics off, **brain-ticked** (`d.brain().tick(DT)`, DT = 1/60) with
`turn_request = STRAIGHT` so the brain's heading holds and the hull (whose mover is not stepped) keeps the bearings of the part table; rounds never get a
physics step, so a row returns each fired round to its pool at its own `max_time` (emitting `expired`, the fortress's `_expire`). Assault spawns at y ≥ 160
(HUNT, not ENTER). Rows 1 and 11 in both harnesses; the rest in one harness unless noted.

1. **Module death disables its attack** (both harnesses; one test per part): the other three weapon parts killed first; player inside the part's arc / cone /
   range (port broadside: 600 px abeam port; starboard: 600 px abeam starboard; tube: 600 px ahead of the bow; rack: 600 px at a quarter bearing). **Control:**
   ≥ 1 projectile from that part within 20 s (a part that never fired fails). Then `kill_part` → every mount of it `UNPOWERED`, and 0 projectiles from any mount
   over the next 20 s with the player still there (for a broadside: no broadside round at all, so the dead side is safe).
2. **Ripple** (Open Space): player abeam port; one volley = `3 × burst_count` shells (read from the mounts); first-shell times bow < mid < stern, each gap ≥
   `broadside_ripple_gap − DT`; telegraph entries likewise.
3. **Whole volley while another weapon is busy** (Open Space): cap 2; the rack held by its cooldown until the port bow enters TELEGRAPH, then released so it
   enters TELEGRAPH ≈ 0.1 s later; while both are committed the port mid and stern still telegraph and the volley is 6 shells. **Boundary:** rack in TELEGRAPH and
   a starboard mount in TELEGRAPH (cap reached) → `attack_gate_for(broadside_port)` false; control: without the starboard commit, true.
4. **Fan:** one rack salvo = 5 rockets on one tick, headings −20…+20° about the barrel (from the instantiated mount's `fan_spread_deg`).
5. **Cap over a 60 s stress** (Open Space, arcs opened to 360 on the instanced mounts, player 600 px off the port bow quarter): `committed_parts()` ≤ 2 on every tick
   and reaches 2; then `critical` + `crippled` (ladder) → ≤ 3 and reaches 3.
6. **Extreme weapons:** `crippled` multiplies each live mount's cooldown by 0.6 once (a second `on_boss_phase` call changes nothing), `critical` by 0.75 (product 0.45,
   either order), a dead part's mount untouched, the scene untouched (`export_of`); every slot's `pool_period_factor` == the config product;
   `broadside_cooldown_seconds` ≥ the HEAVY_CANNON scene's `cooldown_seconds`; broadside mounts carry `max(scene, config)`; **30 s worst-case stress**
   (`critical` + `crippled`, all weapons live, arcs opened): `shots_refused` + `rockets_refused` + `torpedoes_refused` == 0 on every mount, with launches from
   all four parts (non-vacuous).
7. **Broadside hold:** jets started by the real trigger (player parked in the stern arc 1.5 s), then the player moved abeam: no broadside TELEGRAPH while
   `jets_active()`; telegraphs after the jets end. Turn hold: `turn_request = PORT` with `turn_rate` 0.31 (props) → no broadside telegraph in 6 s; **boundary**
   `turn_rate` 0.29 → telegraphs; a broadside in TELEGRAPH when the turn starts drops back to TRACK with no shell.
8. **Fairness:** `broadside_fire_turn_cap × fire_range` (the instanced HEAVY_CANNON mount) ≤ 0.8 × `cruise_speed()` of `player_fighter.tscn` and of the Open
   Space ship (instantiated); and the commanded rates of the hunting orbit (`cruise_speed / loiter_radius`) and the listing orbit
   (`cruise_speed × one_engine_speed / loiter_radius`) are under the cap, jets' `turn_rate × jets_turn_factor` and the Assault U-turn (`assault_cruise_speed / r`)
   over it.
9. **Own fire static:** from instanced nodes: the Heavy Shell's HitBox mask has no 512 bit; the DUMB rocket's impact box opens only beyond the root's
   `rocket_clear_radius()` = √(104² + 224²) + 8 (and that exceeds every part's farthest corner from the root); the torpedo's Proximity mask is 128 only, its
   HurtBox mask has no 512 / 256 bit, and its `ContactBlast` layer (256) is in no part hurtbox's mask nor the hull's.
10. **§25:** `test_dreadnought.gd` `BUILT_KEYS` gains `Change.ATTACKS: &"attacks"`; every pinned path passes (crippled and critical change the factor; listing does
    not declare ATTACKS). Plus `attacks_snapshot()` values per phase in this file.
11. **Separation, both orders** (both harnesses): rack-then-tube (tube held by its cooldown 2 s): the tube is refused while `live_own_rockets() > 0` and enters
    TELEGRAPH on the tick the last rocket expires (within one tick); tube-then-rack: the rack is refused while `live_own_torpedoes() > 0`, and a torpedo shot down
    early (its `HurtBox.received_damage` with ≥ its health) frees the rack that tick; rack and tube never committed on the same tick. **Stress:** 60 s in
    `critical` + `crippled`, player 600 px ahead of the bow: on no tick a live own rocket and a live own torpedo together, and both kinds launched.
    Gate rule 1 rows (direct gate calls): `phase = LINE_UP` refuses the rack only; `WIND_UP` / `CHARGE` refuse every part.
12. **Why rule 2 is load-bearing** (Assault harness, real physics at 16×): the rack's `telegraph_gate` replaced by `func(): return true`, the tube's by
    `func(): return false`; a torpedo from the Dreadnought's own `TorpedoPool` parked (launch speed 0) 400 px ahead of the hull centre on the bow line, the
    player 700 px ahead; the brain ticked each physics frame; the fan's centre rocket detonates on the torpedo and the torpedo's health drops by exactly the
    rocket scene's `impact_damage`.

Boundary cases: row 3's capped port side, row 7's 0.29 / 0.31 turn rates, row 11's rule-1 direct calls, row 1's alive controls.

## Risks

- **Gate time** (≈ 150 pooled nodes built by every Dreadnought spawn, eight mounts ticked by every quiet movement row). Mitigation: measure; `opts.bare` lever.
- **Hand-ticked rounds never move**, so "live" is decided by the row's `_expire` at `max_time`: conservative for the pool stress (real rounds end earlier).
- **Movement rows in t7** now have mounts that aim while quiet: they assert nothing about weapons; the quiet caps keep them silent.
- **Real-physics row 12**: arming distance and alignment; the parked torpedo sits on the barrel line, 400 px from the root (> the 255 px clear radius).

## Out of scope

The ram's own phases (t10 fills LINE_UP / WIND_UP / CHARGE), the wake (t9), the escorts (t11), the measured density (t12), art (t13).

## Revision after review round 1 (4-review.md, CHANGES_REQUESTED)

Every finding is taken; the rows below were written and run (all green) before this revision was sent back, so it describes code that exists.

- **M1 (lockout) → D3 rule 2 gains turn-taking (route (a), the reviewer's preferred).** The rack or the tube, refused by rule 2 for the other's
  commit or ordnance, *claims the turn* (`_turn_claim`, `_turn_claim_clock`); while the claim is fresh (the claimant asked again within the last tick:
  `_clock − _turn_claim_clock ≤ last delta`) the other is refused by rule 2 too. A claimant that passes rule 2 refreshes its claim (a later rule may still
  refuse it that tick); its TELEGRAPH entry clears it. A claimant that stops asking (out of arc, range or sight; dead) loses the claim one tick later.
  Tick order (tube before rack, module order) never matters: the claim is written by the first refused asker and read by the other. Result in the
  60 s `critical` + `crippled` stress: launches alternate rack, tube, rack … (row 11 asserts ≥ 2 of each and no two consecutive of one kind), and
  row 6's 30 s pool stress launches from all four parts. It adds to the epic's rule 2 and contradicts none of it; recorded in `DECISIONS.md` (Phase 12,
  built in t8) and `ENEMY.md`. Rejected: "the one that launched less recently goes first" (needs both asking on the same tick, which a 1-tick-staggered
  readiness rarely gives); route (b), accepting the monopoly (the extreme phase would lose one of its two ordnance weapons, seed-dependently).
- **M2 (seeded readiness) → rows 2 and 3 set readiness up deliberately:** the player abeam with the config's own cap at 0 for 2 s (each mount tracks in its
  arc, rule 5 refuses), and the row asserts every port mount is in TRACK, cooled and aimed inside its cone before the cap reopens. All three are then
  ready on one tick and the ripple runs bow → mid → stern by tick order.
- **M3 (D4 untested) → three rows (section 13):** Assault, hull centre (640, 600) in view with the tube pivot (640, 796) below the view: no tube telegraph
  in 5 s; control at (640, 364): it telegraphs (the fortress's hull-centre test fails the first half). Assault ENTER (spawned at y 40, brain-ticked so it
  stays in ENTER): every mount SCAN, nothing telegraphs; control moved to y 360 → HUNT → fires. Open Space IDLE: player 1150 px ahead (beyond
  `perceive_radius` 1100, 954 px from the tube pivot, inside its reach): nothing telegraphs; control at 796 px → noticed → fires.
- **S1 (row 12):** fixture `physics: false`, `turn_request = STRAIGHT`, the brain ticked from a `physics_frame` await (the hull never moves); the torpedo
  is acquired and launched at speed 0 before the loop (its 3 s steer window holds it; the rocket arrives in ≈ 1.6 s); the row asserts its health is
  full before the hit, then the drop equals `impact_damage`.
- **S2 (row 7 jets):** telegraphs are counted only on ticks the jets burn, and the row asserts some port mount sat in TRACK, cooled and aimed during
  them; the first telegraph comes within one tick of `jets_active()` going false.
- **S3 (measured orbit) → section 14:** hand-ticked Open Space orbit round a parked player (twin engines, port dead, starboard dead): after 25 s, over
  20 s the peak `commanded_turn_rate()` ≤ `broadside_fire_turn_cap` (measured 0.171 / 0.136 / 0.136 rad/s) and the engaged side telegraphs and fires
  (10–13 telegraphs). Row 8 keeps the config inequalities as the fairness statement.
- **S4:** every factor comparison is `assert_almost_eq` (1e-6).
- **S5 (row 3 boundary):** no `_enter()`. Player starboard abeam, mounts aimed with the cap at 0, cap reopened: the rack and the starboard bow telegraph on
  one tick (committed 2) → `attack_gate_for(broadside_port)` false; control: the same with the starboard battery destroyed (committed 1) → true.
- **S6 (`_expire`):** the row's live set is a Dictionary, and each recorded round's `expired` (one-shot) erases it, so a shot-down torpedo is never
  re-expired at its old `max_time` after the pool has relaunched it.
- **S7 (rng draws):** the eight mounts draw 16 numbers from the brain's rng in `setup()` before `_start()` draws the engaged side, so seeded spawns now
  get a different side than in t6/t7; every t7 row reads `engaged_side()` and stays green (run). If `opts.bare` is ever used, movement rows draw a
  different sequence from weapon rows; that goes into the gate-time line with it.

Also found while running: `test_dreadnought.gd` row 4 (the 0.2 s timed death) failed in-file because the previous test's freed worlds (now each with
≈ 113 pooled rounds) are deleted in the next frame, long enough to fire a 0.2 s timer: the row now flushes a frame (`await _settle()`) before it starts.
The row's assertions are unchanged.

## Revision after review round 2 (4-review.md, CHANGES_REQUESTED)

- **N1 (the claim lapsed for a moving player) → the claim has a bounded grace.** `DreadnoughtConfig.ordnance_turn_grace` 1.0 s (Weapons group;
  judgement, the reviewer's probe value): the claim stands while the claimant has asked within the grace (it asks only while aimed inside its ±4° / ±5°
  cone, which a strafing or jinking player's lead point leaves for a few ticks). Still bounded: a claimant that has left its arc, died, or is held by ram
  rule 1 frees the other within 1.0 s. Rows: row 11's 60 s stress is parameterised over the player parked (the epic's row), strafing (±100 px across the
  bow line over 2 s, peak 314 px/s) and jinking (±20 px every 1.5 s at 360 px/s), in both harnesses: no tick with both kinds in flight or both committed,
  ≥ 2 launches of each, strict alternation. New row: the tube holds the turn while the fan flies, the player moves to the port beam (out of the tube's arc,
  in the rack's), and the ready rack telegraphs at the grace, not before (within two ticks after). With the grace at 0 the stress rows fail.
- **N2 (gate time) → measured (two `scripts/gate-time.sh` runs), recorded in `tests/README.md` → *Gate time*.** Trims that keep each row's meaning: the
  60 s / 30 s stresses step at `COARSE` 0.05 s (they assert counts over ≥ 0.35 s windows), the orbit row at 1/30 s; `opts.bare` on the movement file.
- **S-a:** the tube's cut period is 1.0 + 7.0 × 0.45 = 4.15 s (fixed in the brain comment, `ENEMY.md`, `DECISIONS.md`).
- **S-b:** row 12 asserts that the rack's pivot was inside the (player-following) Assault view at each of the five launches.
- **Process note:** round 2 is the workflow's last review round; the fixes above are small and were made with the rows proving them, and a round-3
  confirmation review was asked for rather than stopping with the round-2 defect (N1) left in the working tree.

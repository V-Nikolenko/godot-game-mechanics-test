# t14 — Bombers, Mine Layers and Missile Corvettes drop and launch their ordnance on cue

Builds epic plan §2.15 on the t4 cue machinery (§2.5). Context: `1-context.md`.

## Problem
On a strict Assault route these three ships are silent: their brain is suspended, and the only thing that still fires is
a legacy "rail fallback" clock in each root's `_process` (a bomb / mine / rocket straight down every N seconds, on the
render clock, unaimed). The level author needs to place exactly when and where a bomber lays mines or drops a bomb, a mine
layer lays a line, and a corvette telegraphs and fires a salvo, so the player sees the same thing every run.

## Design

Three new `RouteActions` subclasses, each `<root basename>_route_actions.gd` beside its root script (found by
`RouteActions.script_for_script()`), no `class_name`, in the t13 sniper shape: timing measured on `follower.route_time()`
from the tick the cue started (the follower ticks actions on the same tick it starts them, so offset 0 happens on the cue
tick), `CLOCK_EPSILON` rule, `describe()` static (shipped `.tres` through `load()`, ordnance scenes through `get_state()`),
nothing random, a round/mine/bomb released only while `in_view()` (a skipped slot is not re-tried and does not shift the
later ones). Params: 0 (or −1 where 0 is meaningful) = the default named below.

### `bomber_route_actions.gd`
- `mines(count = 4, spacing = 0.25)`: one-at-a-time. Mine *k* (0-based) drops at start + *k*·spacing through
  `Bomber.drop(MINE, nose, 0.0, hull position)` — launched at speed 0, so its rest point is exactly where it was dropped.
  Light ARMED while running, OFF at the end and on `cancel()` (the brain's RUN light). `duration` = (4 − 1) × 0.25.
- `gravity_bomb(speed = 0 → config.gravity_bomb_speed)`: instant. A `speed` below the bomb's own floor
  `max_distance / max_time` of `gravity_bomb.tscn`'s `ProjectileLifetime` (1800 / 16 = 112.5 px/s, read through
  `get_state()`, static `min_gravity_bomb_speed()`) is raised to it (verbose log), so the distance cap, not the clock, still
  ends every bomb the action fires (review round 1, finding 3). `Bomber.drop(GRAVITY_BOMB, nose, speed, target)`,
  `nose` = the hull's facing (`rotation + sprite_forward_angle_of`). `target` (sets the bomb's self-detonation travel) =
  hull + nose × max((player − hull)·nose, `release_floor(cfg, speed)`): the player's distance along the nose, never
  closer than max(`gravity_release_lead`, `trigger_radius + speed × gravity_bomb_arm_delay`), the config's own rule for that
  lead scaled to the cue's speed (review round 2, note A). No new config field.
- `pursuit_bomb()`: instant. target = `aim_point(config.pursuit_lead)` (the plan's 0.6 is that field),
  `Bomber.drop(PURSUIT_BOMB, target − hull, config.pursuit_launch_speed, target)`.

### `mine_layer_route_actions.gd`
- `lay(variant = &"PROXIMITY", count = 0 → config.mines_per_pass, interval = 0 → config.mine_step / config.lay_speed)`:
  the brain's own spacing in time. `variant` is a name or an int among PROXIMITY | CHAIN | PULSE | HOMING; anything else is
  refused. One-at-a-time. Mine *k* at start + *k*·interval through `MineLayer.drop_mine(variant, dispenser position)` (rest
  point = the dispenser, so it ejects at speed 0 and rests where dropped; Assault life `assault_mine_life` as `drop_mine()`
  already sets it). **Pool fallback (review round 1, finding 1, option b):** `drop_mine()` falls back to the PROXIMITY pool
  when the variant's own pool is dry (Pulse / Homing pools hold 5, Chain 6), so a 6-mine `lay(PULSE)` gives 5 PULSE + 1
  PROXIMITY. Kept (the root's one seam, deterministic, same life); documented on the action and in ENEMY.md and gated by a
  boundary row. The brain's live-mine cap (`assault_max_live_mines` 8) is not applied: a route's count is the author's
  (review round 2, note B; ENEMY.md and DECISIONS say so). The hatch eases toward open over `config.hatch_seconds` while the action runs and toward closed after
  (`tick()` keeps easing while idle, like the sniper's barrel); `cancel()` snaps it closed (the follower stops ticking
  actions once the route ends). Light ARMED while running. `duration` from the shipped config.

### `missile_corvette_route_actions.gd`
- `salvo(kind = &"DUMB", count = 0 → brain.salvo_size(kind), gap = −1 → config.salvo_gap,
  telegraph = −1 → config.salvo_telegraph, lead = 0.0)`: one-at-a-time; kind DUMB | PURSUIT | CLUSTER | WARHEAD (name or
  int), else refused. TELEGRAPH: light CHARGING, tube glow = elapsed / telegraph. At elapsed ≥ telegraph the point
  **locks** = `aim_point(lead)` and the light goes ARMED; rocket *i* leaves at telegraph + *i*·gap (the first on the
  telegraph's last tick, as the brain) through `MissileCorvette.fire(kind, point_i)` (tubes alternate inside `fire()`).
  `point_i` = the locked point; for WARHEAD the pair is spread ± `config.warhead_offset` across the hull→lock line
  (even *i* +, odd −), the brain's pair rule with a deterministic "across". Glow flashes to 1 on each launch and decays
  over `gap` to `MissileCorvetteBrain.SALVO_GLOW_FLOOR`, as the brain. End / `cancel()`: light OFF, glow 0.
  `duration` = shipped telegraph + (max(salvo_count, warhead_salvo_count) − 1) × gap.

### `ordnance_tail` (seconds the ordnance can outlive the action; lint L8 reads one number per action, so it is the worst
case over the action's params)
- A mine (Bomber `mines`, Mine Layer `lay`): `min(life + max(fizzle_time, warning + D), backstop)` (review round 1, finding
  2): a mine set off just before its life ends warns, and while warning any CHAIN mine (any ship's) may chain it, after which
  it goes off `D` later; a fizzling mine ignores chains. `life` is the life the dropper sets (Bomber `config.mine_life`, Layer
  `config.assault_mine_life`), `warning` the dropper's (Bomber `config.mine_warning`) or the variant scene's, `fizzle_time` and
  the `ProjectileLifetime` `max_time` backstop the variant scene's, `D` the largest `chain_delay` any mine scene authors
  (script default as fallback). `EnemyMineScenes.tail_of(variant, life, warning)`. `life ≤ 0` → INF. Shipped: `mines` 8.45,
  `lay` 9.45.
  `lay` = the max over its four variants. **Deviation:** §2.15 says "the mine's `mine_life`"; a mine set off just before
  its life ends still warns and blasts, and a fizzle fades, so `mine_life` alone under-reports L8 by up to 0.3 s. Logged in
  DECISIONS.
- `gravity_bomb` / `pursuit_bomb`: the scene's `ProjectileLifetime.max_time` (16 / 10), the only bound that holds for any
  `speed`, read by a new `EnemyOrdnanceScenes.export_of(scene, property, fallback, node_path)` (the `EnemyMineScenes.export_of`
  shape, `get_state()`, never instantiates).
- **`describe()` durations are those of the default params** (as the sniper's): a cue that overrides `count` / `spacing` /
  `interval` / `gap` / `telegraph` with longer values is not seen by lint L6's sweep; runtime still releases nothing out of
  view. Stated on each action.
- `salvo`: the max over the four kinds of `EnemyRocketScenes.max_time_of(kind)`, CLUSTER as max(its own, `split_time` +
  the submunition's `max_time`).

### Deletions (the rail fallbacks)
`Bomber._process` + `_rail_clock`, `BomberConfig` Rail group (`rail_bomb_interval`, `rail_bomb_speed`, `rail_bomb_range`);
`MineLayer._process` + `_rail_clock`, `MineLayerConfig.rail_mine_interval`; `MissileCorvette._process` + `_rail_clock` +
`RAIL_AIM_RANGE`, `MissileCorvetteConfig.rail_rocket_interval` (and its line in `missile_corvette_config.tres`). The
corvette keeps its per-physics-tick observed velocity (`launch_velocity()` while suspended): a route writes the position
too. Doc comments and the three brains' `on_suspended()` comments updated.

Alternatives rejected: a per-kind `salvo_dumb` / `salvo_warhead` action set (would give exact per-kind tails, but the plan
names one `salvo(kind)` and the lint/timeline already list it); routing through the brain's `_drop_*` / SALVO phases (the
brain is suspended and its phases draw RNG and plan on a corridor).

## Build sequence
1. Write `tests/integration/test_route_actions_ordnance.gd` (below); watch it fail (no actions files).
2. The three actions files.
3. Delete the rail fallbacks and `rail_*` fields; the sanctioned test edits.
4. Docs: three `ENEMY.md`, `docs/enemy-roster.md`, `assault.md` (*Cues and route actions* family list / ordnance), CLAUDE.md
   one line, DECISIONS `### Phase 15, built in t14`, `tests/README.md` gate-time line.
5. `bash /agent/verify.sh`, `scripts/check-test-leaks.sh`.

## Test plan — `tests/integration/test_route_actions_ordnance.gd`
Assault harness (`enemy_ai_harness.gd`, camera physics off, view (0,0)–(1280,720)), real scenes, a `RouteFollower`
hand-ticked at 1/64 (the t13 shape); ordnance found as children of the harness root (the pool container).
- **describe:** each action listed with `fires` true, `needs_stop` false, `ends_route` false, durations from the shipped
  configs; `script_for_scene()` resolves each scene to its file.
- **tails equal scene numbers:** literal pins of the shipped results (`mines` 8.45, `gravity_bomb` 16, `pursuit_bomb` 10,
  `lay` 9.45, `salvo` 7), plus each recomputed from the scenes / configs; boundary: a mine tail with life 0 is INF.
- **tails are real bounds (behavioural):** a mine dropped by `mines` and set off on the last tick before its life, and one
  of them chained while warning, each emit `expired` no later than the action's `ordnance_tail` after the drop; a mine left
  alone fizzles inside it too.
- **Bomber mines:** exactly 4 at start + k·0.25 (±0 ticks), each at the hull position of its drop tick, still there after
  1.5 s of mine ticks (rest where dropped); light ARMED during, OFF after; `count` / `spacing` params honoured.
- **Bomber gravity bomb:** heading = the nose, moves at `gravity_bomb_speed` (and at a `speed` param); **pursuit bomb**:
  launched at `pursuit_launch_speed` toward player + v × `pursuit_lead` (moving player).
- **Mine Layer lay:** exact count and times (first tick at or after cue + k·interval), the requested variant (CHAIN, a
  "rests where dropped" is checked on the static variants PROXIMITY / CHAIN / PULSE only, since a HOMING mine creeps toward a player
  inside its notice radius), rest at the dispenser position of each drop tick, life
  `assault_mine_life`; hatch opens during and is closed again `hatch_seconds` after; EMP / DRIFTING refused.
- **Corvette salvo:** light CHARGING through the telegraph, ARMED from the lock; rocket i on the first tick at or after
  cue + telegraph + i·gap (0.7 and 0.22 s are off the 1/64 grid), measured from the cue;
  every DUMB rocket's `aim_point()` = the point locked at the telegraph end even though the player keeps moving after it;
  tubes alternate; WARHEAD pair at lock ± `warhead_offset` across; `count` param; glow 0 after.
- **Out of view:** each of the five actions with the hull outside the view launches nothing (the action still runs and
  ends); boundary: the same route moved inside the view launches.
- **Cancel:** a `cancel()` mid-salvo / mid-lay stops later launches; light OFF, hatch closed.
- **Determinism:** the same route and player trajectory twice → identical launch ticks, positions and aim points.
- **Rail fallbacks gone:** no `rail_*` property on the three configs; a suspended ship with no cue launches nothing over
  3 s of follower ticks.
- **Pool fallback boundary:** a default `lay(PULSE)` (6) gives 5 PULSE then 1 PROXIMITY.
- **Gravity speed floor:** a `gravity_bomb(speed = 60)` bomb moves at `min_gravity_bomb_speed()` (112.5).
- **Real physics (16×, one row):** a route corvette moving down at 330 px/s fires a DUMB salvo; it keeps its health, each
  rocket's distance to it only grows, each arms, and `launch_velocity()` reads ≈ (0, 330) (the deleted railed row's intent,
  on a route).
- **Ordnance outlives its dropper:** a route bomber's gravity bomb survives the bomber dying (the deleted rail row's intent).

Sanctioned edits (§2.15): `test_bomber.gd` (two rail rows; the "bomb survives its bomber" row used the rail clock → deleted,
intent moved to the new file), `test_missile_corvette.gd` (the `rail_rocket_interval` assert, the two rail rows, the railed
real-physics row → moved), `test_mine_layer.gd` (two rail rows + `_railed`), `test_enemy_bullet_lifetime.gd` (gravity bomb
row reads min(`gravity_bomb_speed`, the action's `min_gravity_bomb_speed()` floor); `rail_bomb_speed` dropped from the no-ordnance-speed list).
`test_enemy_rockets.gd` and `test_enemy_emp.gd` have no such row (checked).

## Risks
- A `speed` param below 1800 / 16 = 112.5 px/s would make a gravity bomb end on its clock, not its distance cap; the action
  raises it to that floor (Design), so the lifetime sweep's floor row holds for every speed a cue can ask for.
- Pool sizes (bomber gravity 4, mines 10; corvette Dumb 3; layer per variant) cap a cue-dense layout: `drop()` / `fire()`
  return null and the slot is skipped; `drop_mine()` falls back to PROXIMITY first and skips only when that pool is dry too (above). Test counts stay inside one pool.
- Gate time: hand-ticked rows plus one short 16× row; target ≤ 0.7 s.

## Out of scope
Default per-family paths (t18), level 1 placement (t19+), lint changes, the `EnemyPathMover` itself (t23).

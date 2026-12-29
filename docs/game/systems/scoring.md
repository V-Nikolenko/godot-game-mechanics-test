# Scoring — points, combo and stars

**Status:** Implemented

Scoring turns what you destroy in an Assault mission into a total and a star rating. To score high, keep destroying
things without taking a hit or letting anything slip past.

**On this page:** [Points for kills](#points-for-kills) · [The combo multiplier](#the-combo-multiplier) ·
[Wave clear bonuses](#wave-clear-bonuses) · [Carrier and boss launches](#ships-launched-by-a-carrier-or-a-boss) ·
[Asteroid shards](#asteroids-split-and-the-shards-score-too) · [Bonus Drones](#bonus-drones) ·
[Skill challenges](#skill-challenges) · [Survival bonus](#survival-bonus) · [Star ratings](#star-ratings) ·
[Unlocks](#unlocking-content-with-score) · [Screen](#what-the-screen-tells-you) ·
[Debrief](#the-end-of-mission-debrief) · [Interactions](#interactions) · [Stats](#stats) ·
[Implementation](#implementation)

## Design

Only Assault missions score, and the one built today is Edelia's Orbit.

### Rules of play

#### Points for kills

Every enemy and asteroid you destroy is worth a base amount, set by what it is. A kill pays that amount times your
current combo multiplier, rounded down, and then the multiplier grows. Enemy mines, bombs and rockets are worth
nothing.

Destroying things one at a time is only the floor. The real score comes from the combo multiplier and the wave clear
bonus stacked on top.

#### The combo multiplier

Every kill raises the multiplier by a step, up to a cap. It is shown in the top-right of the screen with a thin yellow
bar under it. **The bar is your combo timer.**

Three things hurt your combo, each in a different way:

1. **Staying idle.** If the bar runs out before your next kill, the combo snaps all the way back to the start. Every
   kill fills the bar again.
2. **Taking damage.** A hit to your hull cuts the multiplier sharply. A hit that a shield or temporary health soaks up
   entirely does not count. Stay clean.
3. **Letting something escape.** A ship or rock that leaves the screen alive cuts the multiplier too. It hurts less
   than a hit, but it stacks, so a handful of escapes can wipe out a strong streak. Bonus Drones and fixed
   installations (turrets, power sources, shield generators, laser fence posts and jamming towers) cost nothing when
   they pass by.

Keeping a high combo for the whole mission is what separates a poor run from a great one. Mastery rewards itself.

> **Undecided:** the first change to your hull in a mission is not read as damage. Unless a module or a pickup changed
> it first, your first hit costs no combo and does not restart the survival timer. Whether that is meant is open (see
> [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)).

#### Wave clear bonuses

Enemies and asteroids arrive in **waves**: groups that the level sends in together, some of them a moment apart. If
you destroy every ship of a wave before any of them escapes, you get a **wave clear bonus** on top of the kill points.

- The bigger the wave, the bigger the bonus.
- The bonus is worked out from the base values, so your combo does not change it.
- One ship of the wave escaping **cancels** the bonus. The kills still count.
- Bonus Drones are not part of any wave. Letting one fly past does not spoil a wave clear.
- A wave you have not finished when the mission moves on to its next stretch loses its bonus.

> **Undecided:** the bonus is paid as soon as every ship of the wave **that has appeared so far** is destroyed. Kill
> the first ships before the last ones arrive and the bonus covers only those first ships; the later ones add nothing.
> Whether that is meant is open (see [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)).

> **Undecided:** a ship left over from the last stretch still counts towards a wave of the new one, so destroying it
> can pay a bonus early and letting it escape can cancel one. Whether that is meant is open (see
> [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)).

#### Ships launched by a carrier or a boss

A ship that a Carrier or a boss launches pays its kill and grows the combo. It belongs to no wave and costs nothing if
it leaves. If the ship that launched it is destroyed or dying, it pays nothing.

#### Asteroids split, and the shards score too

A [big asteroid](../../../assault/scenes/hazards/big_asteroid/HAZARD.md) breaks into small shards when destroyed. The
shards:

- travel on the way the big asteroid was going, but slower, in a narrow cone;
- are worth points of their own, multiplied by your combo like any other kill;
- do not belong to the asteroid's wave, so missing one does not spoil that wave clear. It does cost combo, like any
  other escape.

So a big asteroid is worth its own points plus whatever you collect from the shards. Aggressive players go after every
shard for the combo growth.

> **Undecided:** shards, and other things that arrive outside a wave (turret group members, laser fence posts, drones
> launched by a Laser Tender or a twin pair), are all counted as one extra wave in each stretch of the mission.
> Destroying all of them that have appeared so far pays a wave bonus, once per stretch. Whether they should is open
> (see [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)).

#### Bonus Drones

Sometimes a **gold drone** streaks across the screen. It does not shoot, does not hurt you, and any hit destroys it
(see [Bonus Drone](../../../assault/scenes/enemies/bonus_drone/ENEMY.md)). It is worth far more than an ordinary
fighter, multiplied by your combo.

- It flies straight across, from one side to the other, and is gone almost as soon as it appears.
- Missing one does not break your combo and does not spoil a wave clear. The reward is entirely upside.
- A few show up at set moments of the mission, none during the asteroid belt or the Space Fortress fight.

#### Skill challenges

The mission has short **skill challenges**: windows that pay for getting through without damage.

- Nothing announces that a window has started. You see the result when it ends.
- The bonus is paid at the end of the window, as long as you are alive.
- Coming out **without hull damage** pays the full bonus and also pushes your combo up and fills its bar.
- If you were hit, you get the smaller bonus and no combo growth.

> **Undecided:** the first change to your hull inside a window is not read as damage, so a single hit there still
> counts as a clean challenge. Whether that is meant is open (see
> [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)).

#### Survival bonus

Quiet moments still pay. Each stretch of play without hull damage earns a small flat bonus, and the timer starts over
the moment you take damage. It is small each time, but it adds up over a long mission, and it is pure reward for not
being lazy with dodging.

#### Star ratings

At the end of a mission your total becomes a **star rating**, shown in the mission list.

| Stars | Earned by |
|:-----:|---|
| ★ | completing the mission, with any score |
| ★★ | reaching the mission's second star threshold |
| ★★★ | reaching the mission's third star threshold |

Your best result is what counts. Replaying a mission never lowers your score or your stars.

#### Unlocking content with score

A mission can ask for a score on an earlier mission as well as for a mission to be completed. Both conditions must be
met. A locked mission's panel tells you what it is waiting for.

Today one mission asks for a score: **Edelia's Moon Base** needs Edelia's second mission completed **and** the
three-star score on Edelia's Orbit. The second mission cannot be completed yet, so the Moon Base stays locked (see
[known problems](../../game-structure.md#known-problems)).

#### Tips for hunting high scores

1. **Don't let anything escape.** It is not only about wave clears: every escape chips at your combo, and a strong
   streak soon becomes a weak one.
2. **Group your kills tight.** The faster you string kills together, the longer the combo bar stays full. Aim to make
   the next kill before the bar is half empty.
3. **Always finish the wave, even after a mistake.** Took damage and your combo dropped? The wave clear bonus is still
   on the table: it does not depend on the multiplier.
4. **Bonus Drones are non-negotiable.** At a high combo one is among the biggest single kills in the mission.
5. **Skill challenges are free combo growth.** A clean one gives a big chunk of points and pushes your combo up,
   which sets up the next wave clear.
6. **Big asteroids are score plays.** Hit them, clean up the shards, and ride the combo into the next wave.
7. **The survival bonus is free.** If you are already not getting hit, you are already getting paid. Just keep doing
   it.

#### What the screen tells you

- **Top-right, big number:** your total score. It counts up smoothly so you see every chunk land.
- **Below it, the multiplier:** your current combo, hidden while there is none.
- **Thin yellow bar under it:** the combo timer. Full means you just made a kill; empty means the combo is about to
  reset.
- **Floating labels:** every scoring event has its own. Kill, wave and Bonus Drone labels appear where the target died.
  Wave clear, survival and clean challenge labels are larger and stay longer.

| Label | Colour | Event |
|---|---|---|
| `+N` | white | a kill |
| `WAVE! +N` | gold | a wave clear bonus |
| `BONUS +N` | gold | a Bonus Drone |
| `SAFE +N` | green | a survival bonus |
| `PERFECT! +N` | cyan | a clean skill challenge |
| `SURVIVED +N` | orange | a skill challenge finished after a hit |

> **Undecided:** the survival and skill challenge labels are meant to appear beside your ship, but appear near the
> top-left corner of the screen. Whether to change it is open (see
> [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)).

#### The end-of-mission debrief

After the mission's closing dialog a **debrief screen** appears:

1. A score counter ticks up from zero to your final total.
2. A breakdown fades in line by line: kills, wave bonuses, bonus targets, skill bonuses and survival.
3. Stars pop in from left to right, filled if earned and hollow if not.
4. Any key or button continues.

That is your scorecard. Beat it next time.

### States

| Part | States | What moves it |
|---|---|---|
| Combo | no streak, streak running | a kill or a clean challenge starts it; the empty bar ends it; damage and escapes can push it back to no streak |
| Wave | open, paid, spoiled | paid when its ships that have appeared are destroyed; spoiled when one escapes while it is open |
| Skill challenge | waiting, window open, paid | opens at its set time and pays when the window ends |

### Interactions

| With | What happens | Where it is defined |
|---|---|---|
| Big asteroid | splits into shards that score | [Big asteroid](../../../assault/scenes/hazards/big_asteroid/HAZARD.md) |
| Bonus Drone | a high-value target outside every wave | [Bonus Drone](../../../assault/scenes/enemies/bonus_drone/ENEMY.md) |
| Mission list | shows stars and keeps score-locked missions shut | [this page](#unlocking-content-with-score) |

### What is saved

Each mission keeps your best score, your best star count and whether you completed it. The combo and the running total
last only as long as the mission.

## Stats

### Settings

| Property | Value | Setting |
|---|---|---|
| Combo growth per kill | +0.1 | `combo_step` |
| Highest multiplier | ×8.0 | `combo_cap` |
| Idle time before the combo resets | 4.0 s | `combo_decay_seconds` |
| Multiplier kept after a hit | ×0.5 | `damage_combo_multiplier` |
| Multiplier kept after an escape | ×0.75 | `escape_combo_multiplier` |
| Damage-free time per survival bonus | 15.0 s | `survival_interval` |
| Survival bonus | 50 points | `survival_bonus` |
| Wave bonus, fixed part | 1.0 | `wave_clear_base_multiplier` |
| Wave bonus, part per ship | 0.5 | `wave_clear_per_enemy_bonus` |
| Lowest multiplier, and the one you start with | ×1.0 | fixed in `score_tracker.gd` |
| Combo growth for a clean challenge | three steps, +0.3 | `combo_step` × 3, fixed in `_on_skill_completed()` |

The settings are fields of `global/resources/score_config_default.tres`, except the last two.

The wave clear bonus is the sum of the wave's base values × (`wave_clear_base_multiplier` +
`wave_clear_per_enemy_bonus` × the number of ships), rounded down.

### Base points

An enemy's value is `score_value` in `assault/scenes/enemies/<id>/<id>_config.tres`; an asteroid's is `score_value` in
its scene. An enemy that is not placed in an Assault mission still has a value.

| Target | Points |
|---|---:|
| Small asteroid (`small_asteroid`) | 5 |
| Swarm Drone (`swarm_drone`) | 10 |
| Big asteroid (`big_asteroid`) | 15 |
| Fighter (`fighter`) | 25 |
| Twin-Laser Drones, each (`twin_laser_drone`) | 30 |
| Ram Corvette (`ram_corvette`) | 35 |
| Razor Drone (`razor_drone`) | 40 |
| Laser Emitter (`laser_emitter`) | 40 |
| Sniper (`sniper`) | 50 |
| Defense Turret (`defense_turret`) | 60 |
| Jamming Structure (`jamming_structure`) | 60 |
| Mine Layer (`mine_layer`) | 60 |
| Support Ship (`support_ship`) | 60 |
| Missile Corvette (`missile_corvette`) | 70 |
| Gatling Interceptor (`gatling_interceptor`) | 75 |
| Bomber (`bomber`) | 80 |
| Power Source (`power_source`) | 80 |
| Pulsed Jammer (`pulsed_jammer`) | 80 |
| Shield Generator (`shield_generator`) | 80 |
| Hacker Frigate (`hacker_frigate`) | 90 |
| Hacker Disruptor (`hacker_disruptor`) | 110 |
| Laser Tender (`laser_tender`) | 120 |
| Sector Jammer (`sector_jammer`) | 120 |
| Heavy Emplacement (`heavy_emplacement`) | 150 |
| Heavy Gunship (`heavy_gunship`) | 300 |
| Bonus Drone (`bonus_drone`) | 500 |
| Carrier (`carrier`) | 600 |
| Space Fortress (`space_fortress`) | 1500 |
| Dreadnought (`dreadnought`) | 1500 |

### Values set per level or mission

| Property | Value | Setting |
|---|---|---|
| ASTEROID CORRIDOR: start | 10 s into the deep space stretch | the event's `trigger_time`, in `level_1_layout.tscn` |
| ASTEROID CORRIDOR: window | 4.0 s | `duration` |
| ASTEROID CORRIDOR: clean / hit | 500 / 150 points | `clean_bonus` / `partial_bonus` |
| BULLET WEAVE: start | 70 s into the planet approach | the event's `trigger_time`, in `level_1_layout.tscn` |
| BULLET WEAVE: window | 5.0 s | `duration` |
| BULLET WEAVE: clean / hit | 700 / 200 points | `clean_bonus` / `partial_bonus` |
| Bonus Drones in Edelia's Orbit | 4: one in deep space, two on the planet approach, one in the cloud descent | `BONUS_DRONE` events of `level_1_layout.tscn` |
| Time a Bonus Drone takes to cross the screen | about 1.2 s | `_BONUS_DRONE_SPEED` = 1120 px/s in `level_1_director.gd`, across a 1280 px view |
| Edelia's Orbit: two and three stars | 6000 / 11000 points | `star_2_score` / `star_3_score` |
| Race: First Cup: two and three stars | 8000 / 11000 points; the race records no score | `star_2_score` / `star_3_score` |
| Edelia's Moon Base: score it asks for | 11000 points on mission 1, Edelia's Orbit | `required_score` / `required_score_mission` |
| Edelia's Moon Base: mission to complete first | mission 2 | `required_mission` |

The two challenges are resources inside `level_1_layout.tscn`; a field the scene does not write has the default of
`skill_challenge_resource.gd`. The mission values are in the mission resources under
`open_space/scenes/mission_data/`.

### Worked examples

Examples, using the values above.

Fighters killed one after another, from no combo:

| Kill | Multiplier | Points |
|---|---|---|
| first | ×1.0 | 25 × 1.0 = 25 |
| second | ×1.1 | 25 × 1.1 = 27 |
| third | ×1.2 | 25 × 1.2 = 30 |
| fiftieth in a row | ×5.9 | 25 × 5.9 = 147 |

- A hit at ×6.0 leaves ×3.0.
- Five escapes in a row take ×4.0 down to ×1.0.
- A Bonus Drone at the cap pays 500 × 8.0 = 4000 points.

Wave clear bonus by size:

| Wave size | Bonus |
|---:|---|
| 3 ships | sum of base values × 2.5 |
| 4 ships | sum × 3.0 |
| 5 ships | sum × 3.5 |

A wave of five fighters is worth 125 in base values, so its bonus is 437 points, about three times what the five kills
pay from no combo (149).

## Implementation

The detail of spawning, tracking and the scoring code is in
[spawning and scoring internals](../../assault-spawning-scoring-internals.md).

### Owner scripts

- `assault/scenes/systems/score_tracker/score_tracker.gd`: all scoring math.
- `assault/scenes/systems/skill_challenge/skill_challenge_runner.gd`: one challenge window.
- `assault/scenes/levels/edelia/1/level_1_director.gd`: starts scoring, the challenges and Bonus Drones, the debrief,
  and saves the result.
- `assault/scenes/gui/`: `hud_score_widget.gd`, `score_popup_spawner.gd`, `score_popup.gd`, `level_debrief.gd`.
- `open_space/scenes/mission_data/assault_mission_resource.gd` (stars), `global/autoloads/mission_state.gd` (saves)
  and `open_space/scenes/mission_select_ui/mission_select_menu.gd` (locks).

### Signals

`ScoreTracker` listens to `WaveManager.enemy_spawned` and `section_loaded`, each target's `died` and `tree_exited`,
and `EventBus.enemy_spawned_orphan`, `boss_escort_spawned`, `player_health_changed` and `skill_challenge_completed`.
It emits `EventBus.score_changed`, `combo_changed` and `score_event`, which the HUD listens to.

### Data

`global/resources/score_config_default.tres` (`ScoreConfig`). Results are saved by `MissionState` to
`user://mission_state.cfg`.

### Tests

- `tests/integration/test_score_tracker_escape_penalty.gd`: which escapes cost combo.
- `tests/integration/test_boss_reinforcements.gd`: what a launched escort pays.
- `tests/unit/test_mission_state.gd`: what is saved.
- `tests/integration/test_docs_integrity.gd`: the enemy rows of *Base points* match the configs.

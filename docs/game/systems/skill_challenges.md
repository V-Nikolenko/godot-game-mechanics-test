# Skill challenges — timed windows that pay for taking no damage

**Status:** Implemented

A skill challenge is a short window inside an Assault mission. If your hull takes no damage until the window ends, it pays a
large bonus and pushes your combo up. If you are hit, it pays a smaller one. The window is not announced, so the safe
habit is to fly cleanly all the time.

**Concepts:** [scoring](scoring.md) (what the bonus does to the score and the combo) ·
[waves and layouts](waves_and_layouts.md) (the event that opens a window) · [difficulty](difficulty.md)

## Design

### Rules of play

#### When a window opens

A level places a challenge at a set time of one of its stretches. When that time comes the window opens and runs for its own
length. The two challenges of Edelia's Orbit are listed in [Stats](#stats).

- Nothing on screen says that a window has started or ended. You see only the result, as a floating label.
- A challenge has no danger of its own: neither of the two in the game brings an obstacle with it. The danger is whatever
  the stretch is already sending at that moment.

#### What spoils a window

- **Damage to the hull spoils it.** Any loss of hull health is enough; how much was lost does not matter, and nothing in
  the window can undo it.
- **A hit that a shield charge or temporary health takes up entirely does not spoil it**, because the hull did not change.
- **Healing never spoils it**, and it does not repair a window that is already spoiled.

> **Undecided:** the first change to your hull inside a window is not read as damage, only as a starting value. A single
> hit that is the first change of the window still counts as a clean challenge, and a healing first change does the same.
> Whether that is meant is open (see [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)).

#### What it pays

When the window ends it pays once:

- **Clean** (no damage): the full bonus, and the combo grows by a fixed amount and its bar fills again (the amount is in [Stats](#stats)).
- **Hit**: the smaller bonus. The combo is not touched.

The combo multiplier never multiplies the bonus: it is the same at ×1 and at the cap. A clean window is therefore worth
more at a high combo only through what it does to the combo, not through its own points. The label is cyan "PERFECT!" for
a clean window and orange "SURVIVED" after a hit (see [scoring](scoring.md#what-the-screen-tells-you)).

#### What does not change it

- The difficulty setting. Neither challenge of the level is switched by it, so the windows, their times and their bonuses
  are the same on every setting. Only the enemies of the stretch around them differ.
- Where you are or what you destroy. Only your hull counts.

> **Undecided:** a window keeps running while the game is paused, so a pause as long as the window ends it, and pays the
> clean bonus if nothing hurt you before. The rest of a stretch's clock stops during a pause. Whether the window should
> stop too is open (see [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)). This is read from the
> code, not run.

### States

| State | What moves it |
|---|---|
| Waiting | the level's clock reaches the challenge's time |
| Window open, clean | opened; stays clean until the hull takes damage |
| Window open, spoiled | the hull took damage (the first change excepted, see above) |
| Paid | the window's length has passed: one payment, clean or smaller |

### Interactions

| With | What happens | Where it is defined |
|---|---|---|
| Scoring | adds the bonus to the total and, if clean, grows the combo | [scoring](scoring.md#skill-challenges) |
| Waves and layouts | a layout event opens the window at its time | [waves and layouts](waves_and_layouts.md#events) |
| Player damage | hull damage spoils it; shields and temporary health do not | [health and armour](health_and_armour.md) |
| Difficulty | none: the windows do not depend on the setting | [difficulty.md](difficulty.md) |

### What is saved

Nothing. The bonus is part of the mission's score.

## Stats

### The two challenges of Edelia's Orbit

| Challenge | Starts | Window | Clean | Hit |
|---|---|---|---:|---:|
| ASTEROID CORRIDOR | 10 s into the deep space stretch | 4 s | 500 | 150 |
| BULLET WEAVE | 70 s into the planet approach | 5 s | 700 | 200 |

The names are never shown to the player. ASTEROID CORRIDOR runs in deep space, not in the asteroid belt. Neither challenge
sets a hazard, and neither event has a difficulty filter.

### Settings of a challenge

| Property | Default | Setting |
|---|---|---|
| Window length | 4.0 s | `duration` (1.0 to 30.0 s) |
| Bonus after no damage | 500 points | `clean_bonus` |
| Bonus after a hit | 150 points | `partial_bonus` |
| Hazard scene started with the window | none | `hazard_pattern` |
| Combo growth for a clean window | three steps, +0.3 | `combo_step` × 3, fixed in `score_tracker.gd` |

ASTEROID CORRIDOR writes only its name in `level_1_layout.tscn`, so its length and bonuses are the defaults. BULLET WEAVE
writes its own. The start time is the `trigger_time` of the layout event, not a field of the resource.

## Implementation

The code that runs a window and the score code that receives its result are described in
[Assault](../../architecture/modules/assault.md#scoring); how events are scheduled is in
[assault_levels.md](../../architecture/modules/assault_levels.md).

### Owner scripts

- `global/resources/skill_challenge_resource.gd` (`SkillChallengeResource`): one challenge's designer data.
- `assault/scenes/systems/skill_challenge/skill_challenge_runner.gd` (`SkillChallengeRunner`): runs one window.
- `assault/scenes/levels/edelia/1/level_1_director.gd`: starts a runner when a `SKILL_CHALLENGE` event of the layout comes
  due (`_launch_skill_challenge()`), with a copy of the resource.
- `assault/scenes/systems/score_tracker/score_tracker.gd`: `_on_skill_completed()` pays the result.

### How one window runs

1. The director adds a runner to the level and gives it the copy of the resource.
2. The runner connects to `EventBus.player_health_changed`. If the resource names a `hazard_pattern`, the runner
   instantiates it as a child of the level (neither level challenge does).
3. A deferred `_run()` awaits `get_tree().create_timer(duration)`. Its default keeps it running while the tree is paused.
   A `TODO` in `_run()` marks where a prompt for the player should be sent; nothing sends one.
4. On each `player_health_changed` the runner treats the first value as the starting health and marks the window spoiled
   when a later value is lower than the one before. A higher value only updates the stored value.
5. When the timer ends and the runner is still in the tree, it emits `EventBus.skill_challenge_completed(clean, bonus)`
   with the clean or the smaller bonus. It then frees its hazard, emits `finished` and frees itself.
6. `ScoreTracker._on_skill_completed()` adds the bonus to the total and to the breakdown, and for a clean result raises
   the combo by `combo_step * 3.0` (up to the cap) and refills its timer. It emits the `skill_clean` or `skill_partial`
   score event. It does nothing once tracking has stopped.

`EventBus.player_health_changed` is emitted by `PlayerBase._on_health_changed()` for each change of the hull's health
component, so a hit that a shield or temporary health takes up emits nothing.

### Data

Both challenges are sub-resources of `level_1_layout.tscn` that a `SKILL_CHALLENGE` event holds. The comments of
`skill_challenge_resource.gd` still say that the resource lives in a section's `skill_challenges` array, that the director
spawns the runner when `trigger_time` elapses, and that the runner "displays the prompt"; none of that is how the code
works (see [discrepancies](../../discrepancies.md#the-document-is-wrong)).

### Tests

No test covers `SkillChallengeRunner`. `tests/unit/test_event_bus.gd` checks only the shape of the signal.

# Migration record: projectiles, armour, difficulty and what a new enemy owes (t3)

Source: `CLAUDE.md` at commit `1142efbe`. `CLAUDE.md` itself is not edited by this task.

## Difficulty

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 56 | `tests/integration/test_config_instance_isolation.gd` | already there | global.md → ShipConfig and per-instance config resources |
| 56-58 | **Difficulty (Phase 16 t3)** tunes that private copy | already there | global.md → Enemy difficulty: the seam |
| 59-60 | writes nothing, a `finish_route` child | already there | global.md → Enemy difficulty: the seam |
| 60-62 | **A new enemy owes the roster | merged | tests/README.md → What a new enemy owes; tests/README.md → Difficulty in tests; global.md → The roster gate |
| 62-63 | Before tagging a field | merged | tests/README.md → Difficulty in tests |
| 64-67 | **Weapon scenes (t7)** are tuned | already there | global.md → Weapon scenes: rockets and turret mounts |
| 68 | **Heavies and bosses (t8):** | already there | global.md → Heavies, bosses and defense turrets |
| 68-69 | (weapon arcs let only two ever | already there | space_fortress/ENEMY.md → Difficulty; dreadnought/ENEMY.md → Weapons |
| 69-70 | a period that restarts a weapon | already there | global.md → Busy-time rule |

## Projectiles, armour and shields

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 89-92 | **Every projectile has exactly one owner** | already there | standards/gdscript.md → Coupling and ownership; assault.md → The player's bullets are not pooled |
| 92-97 | **A default bullet stops on the first hit | already there | assault.md → A default bullet stops; global.md → Armour that deflects bullets |
| 97 | **A shielded enemy consumes the bullet:** | already there | global.md → Enemy shields |
| 97-101 | This is load-bearing | merged | global.md → Armour that deflects bullets |
| 101-102 | `PierceModule` raises the number | already there | assault.md → A default bullet stops |
| 102-103 | Any future entity that needs to deflect | merged | global.md → Armour that deflects bullets |
| 103-107 | **Breakable armour is parts, not a mask** | merged | global.md → Armour that deflects bullets; ram_corvette/ENEMY.md → Armour |
| 107-109 | The hull stays a full-size `HurtBox` | already there | global.md → Armour that deflects bullets; ram_corvette/ENEMY.md → Armour |
| 109-111 | The armour's **shove** on touch | merged | global.md → ContactProfile and ContactBlast |
| 111-115 | Persistent enemy ordnance | already there | BULLET_POOL.md → Outliving the Owner; assault.md → Projectiles & bullet pool; global.md → Armour that deflects bullets |

## Wrecks, runtime hazards and the bullet pool

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 142-145 | **A wreck is cover for both sides | already there | wreck/HAZARD.md → Shots from both sides stop on it |
| 145-146 | A runtime hazard (wreck | already there | PROJECT.md → Conventions; wreck/HAZARD.md → Runtime spawns |
| 254 | **A `BulletPool` resolves its bullet container | already there | global.md → Container; BULLET_POOL.md → Usage From a Ship |

## What a new enemy owes

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 272-277 | **A new enemy scene owes a both-modes entry | already there | tests/README.md → Both modes |
| 278-281 | **A new enemy also owes a design checklist | already there | tests/README.md → Coverage today; documentation.md → Where it goes; tests/README.md → What a new enemy owes |
| 281-283 | It cannot tell whether an answer | merged | global.md → StateLight; tests/README.md → Coverage today; tests/README.md → What a new enemy owes |
| 284 | `global/components/state_light.gd` | already there | global.md → The state language |

Lines 68-69 say the raised attack caps do nothing against one player. The two boss documents say the same with the
reason for each boss.

## Names the `names` command still prints

| Name | Why |
|---|---|
| `Bullet.expired -> Bullet.queue_free` | lines 89-92: `assault.md` says `_launch()` connects `expired` to `queue_free`, in words |
| `global/components/armor_query.gd` | lines 92-97: `global.md` names the file in its heading as `armor_query.gd` |
| `tests/helpers/mode_specs.gd::SPECS` | lines 272-277: `tests/README.md` writes it from its own folder, `helpers/mode_specs.gd::SPECS` |

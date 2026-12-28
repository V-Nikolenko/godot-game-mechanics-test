# Bullet Pool System

## Architecture

```
┌─────────────┐            ┌───────────┐
│ BulletPool  │◄──signal───│  Bullet   │
│  (manager)  │ "expired"  │  (dumb)   │
└──────┬──────┘            └───────────┘
	   │ owns/resets/recycles
	   ▼
   [idle bullets]
```

**Core principle**: The **pool is smart, bullets are dumb**. Bullets know nothing about pooling—they only emit a signal when they're done. The pool observes that signal and handles all recycling.

---

## How It Works

### 1. **Initialization** (`BulletPool._ready()`)

When a ship adds a `BulletPool` as a child:

```gdscript
bullet_pool = BulletPool.new()
bullet_pool.bullet_scene = _BULLET_SCENE
bullet_pool.pool_size = 10
add_child(bullet_pool)  # ← triggers pool._ready()
```

The pool's `_ready()` fires immediately and:

1. **Resolves the active container** (`resolved_container()`). The first match wins:
   - the `container` export, when it is set
   - the nearest ancestor in the group `BulletPool.CONTAINER_GROUP` (`projectile_container`): the level's
     `enemy_container`, the hub's `EnemyContainer`, a boss's escort container
   - else the grandparent, `get_parent().get_parent()` (pool → ship → container)

2. **Calls `_prewarm()`** to pre-allocate bullets
   - Creates `pool_size` bullet instances
   - Each bullet starts disabled (`process_mode = DISABLED`) and invisible
   - Each bullet is a child of the pool (idle state)

3. **Connects signals** — the critical decoupling moment
   - For each bullet: `bullet.expired.connect(func(): call_deferred("_recycle", bullet))`
   - The pool listens. The bullet broadcasts. Neither knows the other.
   - This connection is permanent and survives reparenting
   - **Important**: The call is deferred because `expired` often fires from a physics callback (`_on_hit_box_area_entered`), and Godot forbids physics state changes during physics callbacks

### 2. **Firing** (Ship calls `acquire()`)

When a ship fires:

```gdscript
var bullet := bullet_pool.acquire(global_position + Vector2(0, 10)) as EnemyBullet
if not bullet:
	return  # pool exhausted
bullet.set_direction(aim_direction)  # ship configures the bullet
```

The pool's `acquire()`:

1. **Pops a bullet** from the idle array
2. **Reparents it** from the pool to the level container
   - Idle bullets were children of the pool (grandchild of container)
   - Active bullets become direct children of the container
   - This separation ensures bullets travel independently of the ship
3. **Sets position** to the spawn point
4. **Calls `reset()`** on the bullet
   - Clears any state from previous use (rotation, direction, speed)
   - For `Bullet`: resets rotation to 0
   - For `EnemyBullet`: resets direction to DOWN, rotation to 0, speed to 250
5. **Enables the bullet** (`process_mode = INHERIT`, `visible = true`)
6. **Returns it** to the ship

The ship then configures direction/rotation as needed for its attack style.

### 3. **Recycling** (Signal-driven automatic)

When a bullet hits something or goes off-screen, it emits:

```gdscript
# In Bullet or EnemyBullet
func _on_visible_on_screen_notifier_2d_screen_exited() -> void:
	expired.emit()  # ← the bullet never knows what happens next

func _on_hit_box_area_entered(_area: Area2D) -> void:
	expired.emit()  # ← same here
```

The pool's `_recycle()` method fires automatically (connected during init):

```gdscript
func _recycle(bullet: Node) -> void:
	# Guard against `expired` firing twice (hit AND off-screen in same frame)
	if _idle.has(bullet):
		return
	
	# Deactivate the bullet
	bullet.visible = false
	bullet.process_mode = Node.PROCESS_MODE_DISABLED
	
	# Reclaim it
	if not is_queued_for_deletion():
		bullet.reparent(self, false)  # move back under the pool
		_idle.append(bullet)           # return to idle state
	else:
		# If the pool (and its ship) is being freed, just destroy the bullet
		bullet.queue_free()
```

The bullet is now idle again, awaiting the next `acquire()` call.

---

## Key Design Decisions

### **1. Bullets Are Pool-Agnostic**

Bullets have **zero references** to `BulletPool`:
- No `var _pool` property
- No `set_pool()` method
- No dependency on `BulletPool` type

**Why?** Bullets can be used in any context (boss battles, cutscenes, tests) without a pool. The bullet class is reusable and testable in isolation.

### **2. Signal-Based Observation**

Bullets emit `signal expired`. The pool listens.

```gdscript
# Bullet (broadcasts state)
signal expired

func _on_hit() -> void:
	expired.emit()

# Pool (observes)
bullet.expired.connect(_recycle.bind(bullet))
```

**Why?** Decouples bullet behavior from pool mechanics. The bullet doesn't need to know HOW recycling works—it just reports "I'm done." The pool handles the rest.

### **3. Container Separation**

- **Idle bullets** live under the pool (child of pool, grandchild of ship)
- **Active bullets** live under the level container (direct child of container)

**Why?** When the ship moves (especially with `EnemyPathMover`), idle bullets don't move with it. Active bullets travel independently. When the ship dies, active bullets finish their trajectory.

### **4. Pool-Driven Reset**

The pool calls `bullet.reset()` right after `acquire()`, before returning to the ship.

```gdscript
var bullet = _idle.pop_back()
bullet.reparent(_container)
if bullet.has_method("reset"):
	bullet.reset()
bullet.process_mode = Node.PROCESS_MODE_INHERIT
return bullet
```

**Why?** State restoration is the pool's responsibility, not the bullet's. This ensures every acquired bullet starts in a known, clean state.

### **5. Double-Fire Guard**

```gdscript
if _idle.has(bullet):
	return  # already recycled
```

If a bullet goes off-screen AND hits something in the same frame, `expired` fires twice. The guard prevents double-recycling (which would corrupt the idle list).

---

### **6. Cancelling In-Flight Bullets** (`cancel_active()`)

`_exit_tree()` calls the public **`cancel_active()`** (unless the pool sets
`persist_after_owner_death` — it then hands in-flight bullets over instead), which frees every in-flight
bullet and clears `_active`. A ship can call it directly when it must stop being dangerous
*before* it leaves the tree.

That case is real, not hypothetical: the Space Fortress lingers `death_duration` (2.4 s) after its core
dies to play a death sequence, so `_exit_tree()` no longer fires at the moment of death.
`FortressBrain.silence()` calls `cancel_active()` on its core-ring pool when the death starts (the retired
space station's gunnery did the same) — without it the
corpse would keep a full ring of live bullets in the air, which both kills the player after the
boss is dead and holds `LevelSection.ENEMIES_CLEARED` open, since in-flight bullets are reparented
into the same enemy container the director polls.

⚠️ **`cancel_active()` permanently shrinks the pool.** `_recycle()` is the only path back into
`_idle`, and this frees the bullets instead of recycling them, so capacity is *not* recovered —
`acquire()` keeps working only while `_idle` is non-empty. That is correct for a dying ship (the
pool is about to be freed anyway) but do not reach for it as a general "clear the screen" tool
without re-reading this note. Pinned by
`tests/unit/test_bullet_pool.gd` (the `cancel_active()` rows).

### **7. Outliving the Owner** (`persist_after_owner_death`, Ph4)

Mines and bombs must stay where the Bomber left them, which is the opposite of the rule above. The flag is a
`BulletPool` `@export` (default `false`, so every round family is unchanged):

- On `_exit_tree()` with the flag on, `_hand_over_active()` runs instead of `cancel_active()`. For every in-flight
  projectile the pool **disconnects its stored recycle `Callable`**, connects a one-shot `expired -> queue_free`, and
  drops it from `_active`. From that instant the projectile has exactly one owner, itself, which keeps the
  "every projectile has exactly one owner" rule intact.
- A projectile whose `expired` already fired this frame (its deferred recycle is queued) is freed on the spot: nothing
  would ever emit `expired` for it again.
- `_recycle()` ignores a projectile the pool no longer owns, so a late `expired` cannot put a handed-over projectile
  back in the idle list.
- `cancel_active()` is unchanged and ignores the flag: a ship that must stop being dangerous (the station's death
  sequence) still frees everything.
- The projectiles keep ticking in the container, so each one **must carry its own lifetime cap**. The ordnance family
  (`assault/scenes/projectiles/enemy_ordnance/`: gravity bomb 16 s / 1800 px, pursuit bomb 10 s / 2400 px, mine 10 s
  with a life of 8 s) has one; a persisting pool of an uncapped projectile would leak it.
- Consequences for levels: ordnance sits in the enemy container, whose child count is what an `ENEMIES_CLEARED`
  section polls, so a Bomber must never spawn in one (a boundary row in `test_engagement_deadline.gd` *(retired in Phase 15 t20b)*). Ordnance never
  enters `enemies` or `ScoreTracker`.

The Bomber owns three such pools (`GravityBombPool`, `MinePool`, `PursuitBombPool`, direct root children, sized
4 / 10 / 4 and gated against `EnemyOrdnanceScenes.pool_size_for()`). Pinned by `tests/unit/test_bullet_pool.gd`,
`tests/integration/test_enemy_ordnance.gd` and `tests/integration/test_bomber.gd`. The enemy *round* family, the
Sniper's `rail_round.tscn` included, still vanishes with its shooter.

### **8. Enemy rockets** (Ph5)

The Missile Corvette fires `EnemyRocket`s (`assault/scenes/projectiles/enemy_rockets/`), a second consumer of
`persist_after_owner_death`. It owns four such pools, direct root children (`DumbPool` 3, `PursuitPool` 6, `ClusterPool` 3,
`WarheadPool` 4), sized by `EnemyRocketScenes.pool_size_for(kind, config)` and pinned by `test_missile_corvette.gd`. Rules:

- **Every rocket carries its own `max_time` and `max_distance`** (cap from its origin, not from its owner: a rocket that
  outlives its owner has nothing to measure from), so a handed-over rocket cannot leak. The owner-distance rule is not built.
- A rocket's `expired` goes out **two physics ticks after** a detonation or shoot-down (the rocket is hidden and both shapes are
  disabled meanwhile): a pool recycles by re-parenting, and `Area2D` re-emits `area_entered` for an overlapping area re-entering
  the tree until the server has delivered the exit. A lifetime fizzle emits at once. `launch()` re-applies the exports to the
  children, so values set between `acquire()` and `launch()` take effect.
- **Cluster submunitions are unpooled**: the parent instantiates them into its own parent (the container), connects
  `expired -> queue_free`, and each frees itself. Still exactly one owner at every instant.
- Rockets stay in the enemy container, whose child count an `ENEMIES_CLEARED` section polls, so a Missile Corvette must never
  spawn in one (`test_engagement_deadline.gd` *(retired in Phase 15 t20b)*). Rockets never enter `enemies` or `ScoreTracker`.

Tests: `tests/integration/test_enemy_rockets.gd`, `test_enemy_bullet_lifetime.gd`, fixture `tests/helpers/rocket_launcher_fixture.gd`.

## Container Hierarchy

```
Level
├── EnemyContainer      ← active bullets live here
│   ├── Ship (Fighter)
│   │   └── BulletPool (grandchild of EnemyContainer)
│   │       ├── Bullet (idle) — process disabled, invisible
│   │       └── Bullet (idle)
│   ├── Bullet (active) ← from pool, reparented here
│   ├── Bullet (active)
│   └── ...
└── ...
```

When a ship is created via `WaveManager`:
1. `entity = scene.instantiate()` — creates the ship
2. `entity.global_position = spawn_pos` — position it
3. `enemy_container.add_child(entity)` — add to level, triggers `entity._ready()`
4. In `entity._ready()`: `add_child(bullet_pool)` — pool added as ship child, triggers `pool._ready()`
5. Pool's `_ready()`: `resolved_container()` → `enemy_container`, found by its group (`WaveManager` adds it) ✓

The pool finds where to deploy active bullets by itself. The `container` export overrides the search.

---

## Usage From a Ship

### Creating a pool:

```gdscript
class_name MyShooter
extends BaseEnemy

# Legacy bolt. A Ph3-style shooter picks one of the round family instead (see below).
const _BULLET_SCENE: PackedScene = preload("res://assault/scenes/projectiles/enemy_bullet/enemy_bullet.tscn")
@export var bullet_pool: BulletPool

func _ready() -> void:
	# ... other setup ...
	
	# Create and configure the pool
	bullet_pool = BulletPool.new()
	bullet_pool.bullet_scene = _BULLET_SCENE
	bullet_pool.pool_size = 10
	add_child(bullet_pool)
	
	# Pool._ready() fires on add_child and handles prewarm + container resolution
```

### Picking a round (the enemy bullet family, Ph3)

The Fighter, the Gatling Interceptor and the Sniper (a `RailPool` of 2, not persistent) do not build a pool in code. Their scenes author a `BulletPool` node whose
`bullet_scene` is one of the six rounds in `assault/scenes/projectiles/enemy_bullet/rounds/`
(`EnemyRounds.PULSE / SCATTER / GATLING_STREAM / RAIL / HEAVY_SHELL / RING` — inherited scenes of `enemy_bullet.tscn`, each with its
own speed, damage, look and `ProjectileLifetime`). Rules the pool relies on:

- **A pool is a direct child of the enemy root**, never of an `AttackController`. Where no ancestor is in the container
  group (a bare test harness), the pool takes its grandparent: a pool under a controller would put live bullets under the
  *ship*, and they would move with it. (`FighterBrain`'s `AimedPool` / `ForwardPool` and the Gatling's `StreamPool` follow this;
  `test_fighter.gd` asserts it.)
- **One pool per round per shooter.** The Fighter has two (Pulse for its aimed burst, Scatter for its forward burst).
- **`EnemyBullet.reset()` restores the scene's own authored speed and damage** (captured in `_ready()`), so a pooled round
  always comes back as itself even after a pattern overwrote `speed` / `damage` on the acquired bullet.
- **Size a pool with `EnemyRounds.pool_size_for(max_burst, round_lifetime, min_burst_period)`** = `max_burst ×
  ceil(round_lifetime / min_burst_period)`, taking the larger of the AI burst need and the rail-fallback cadence (a
  self-timed pattern is a burst of 1 at its own interval). The Fighter's `AimedPool` is 20 (5 × ceil(4.67 / 1.2)),
  `ForwardPool` 8, the Gatling's `StreamPool` 36. `acquire()` returns `null` plus a warning on exhaustion and the shot is
  silently dropped — which is why the sizes are pinned by tests rather than eyeballed.
  - **The one deliberate exception:** a Gatling on a rail (the station's reinforcements) keeps 36, although a true 11
    shots/s hose would need 71; it fires about 36 rounds and stalls until they expire, as its legacy 20-round pool did.
- A round's lifetime is checked against the slowest speed any shooter fires it at (`test_enemy_bullet_lifetime.gd`);
  the speeds come from config fields, never typed in the test.

### Firing bullets:

```gdscript
func _fire() -> void:
	# Acquire a bullet
	var bullet := bullet_pool.acquire(global_position + Vector2(0.0, 10.0)) as EnemyBullet
	if not bullet:
		return  # pool exhausted
	
	# Configure it (ship's responsibility)
	if aim_mode == "PLAYER":
		var players := get_tree().get_nodes_in_group("player")
		if players.size() > 0:
			var dir := ((players[0] as Node2D).global_position - global_position).normalized()
			bullet.set_direction(dir)
	# else: default direction (Vector2.DOWN) is fine
```

That's it. The pool handles the rest automatically.

---

## Failure Modes & Handling

### **Pool Exhausted**

If `acquire()` is called but all bullets are in flight:

```gdscript
if _idle.is_empty():
	push_warning("[BulletPool] Pool exhausted (enemy_bullet.tscn)")
	return null
```

Ships check for `null` and skip firing:

```gdscript
var bullet := bullet_pool.acquire(pos)
if not bullet:
	return
```

**Mitigation**: Size pools from the formula above, not by feel. (The old rule of thumb — "a fighter at 0.8 s and 3–4 s bullets fits 10" — predates bursts: a 5-round burst every 1.2 s with a 4.67 s round life needs 20.)

### **Double-Fire of `expired` Signal**

If a bullet goes off-screen AND hits something simultaneously:

```gdscript
func _recycle(bullet: Node) -> void:
	if _idle.has(bullet):
		return  # already in idle list, skip
```

The first `expired.emit()` triggers recycle, puts bullet in `_idle`. The second call sees it's already idle and returns silently.

### **Ship Dies While Bullets Are In Flight**

```gdscript
def _recycle(bullet: Node) -> void:
	if not is_queued_for_deletion():
		bullet.reparent(self, false)
		_idle.append(bullet)
	else:
		# Pool is being freed, so just destroy the bullet too
		bullet.queue_free()
```

**A shooter's in-flight bullets vanish when it dies or leaves**: `BulletPool._exit_tree()` calls `cancel_active()`, so no enemy round outlives its owner (the default; a pool with `persist_after_owner_death = true`, built in Ph4, instead hands its in-flight bullets over so they free themselves on their own `expired`; `cancel_active()` ignores the flag). It means an ENEMIES_CLEARED deadline needs no bullet-flight term, and that a leaving fighter's rounds disappear mid-screen.

If the pool's `_ready()` never fires (ship not added to tree), `_container` remains null and `acquire()` will crash on `bullet.reparent(_container)`. But this shouldn't happen in normal flow since ships are spawned via `WaveManager`, which guarantees `add_child()` before ship's `_ready()`.

---

## Physics Safety

### The Physics Callback Problem

When a bullet hits something, the signal fires **inside a physics callback**:

```gdscript
# In EnemyBullet._on_hit_box_area_entered()
func _on_hit_box_area_entered(_area: Area2D) -> void:
	expired.emit()  # ← we're inside a Godot physics frame right now
```

If `_recycle()` tries to disable physics immediately, Godot throws:
```
Disabling a CollisionObject node during a physics callback is not allowed
Can't change this state while flushing queries
```

### The Solution: Deferred Calls

In `BulletPool._prewarm()`, we defer the recycle operation:

```gdscript
bullet.expired.connect(func(): call_deferred("_recycle", bullet))
```

Instead of calling `_recycle()` directly, we **queue it for later**. Godot runs the deferred call after the physics frame completes, when it's safe to modify physics state.

**Why this works**:
1. Physics callback fires: `expired.emit()`
2. Signal handler queues: `call_deferred("_recycle", bullet)`
3. Physics frame finishes
4. Deferred calls execute: `_recycle()` now safely disables physics

This is Godot best practice for physics-triggered events.

---

## Testing & Debugging

### **Verify Pool-Agnosticism**

Instantiate a `Bullet` or `EnemyBullet` standalone (no pool):

```gdscript
var bullet = EnemyBullet.new()
bullet.set_direction(Vector2.DOWN)
get_parent().add_child(bullet)
```

It works fine—it just travels and emits `expired` to nobody. This proves bullets have no pool dependency.

### **Monitor Pool State**

Add temporary debug output in `_prewarm()` and `_recycle()`:

```gdscript
func _prewarm() -> void:
	print("[Pool] Initializing %d bullets for %s" % [pool_size, bullet_scene.resource_path.get_file()])

func _recycle(bullet: Node) -> void:
	print("[Pool] Recycling bullet, idle count: %d" % [_idle.size()])
```

### **Check Idle Count**

If bullets are mysteriously disappearing, check if they're stuck in active state:

```gdscript
print("Idle bullets: %d / %d" % [bullet_pool._idle.size(), bullet_pool.pool_size])
```

---

## Summary

| Aspect | Implementation |
|--------|---|
| **Ownership** | Pool owns bullets; ships acquire and use them |
| **Signal** | `expired` — emitted by bullet when done, observed by pool |
| **Reset** | Pool calls `bullet.reset()` on acquire |
| **Container** | Active bullets live in level container, idle bullets under pool |
| **Recycling** | Automatic via signal; ships never touch recycle logic |
| **Decoupling** | Bullets have zero knowledge of pool; pool is self-contained |

The result: bullets are reusable everywhere, pools are self-managing, and ships just acquire and configure—nothing else.

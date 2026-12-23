## The difficulty seam's fixture enemy (Phase 16 t3): a `BaseEnemy` whose `config` is the two-level fixture chain, with one
## `BulletPool` (`FixturePool`) sized from the cooldown-tagged `fire_cooldown` and the `_on_difficulty_applied` pool hook every
## resizing family copies (Fighter, Gatling, Bomber, Missile Corvette: epic plan §2.3 "Pools"). Scenes:
## `difficulty_fixture.tscn` (config = the script default `difficulty_fixture.tres`) and `difficulty_variant_fixture.tscn` (its
## `.tscn` reassigns `config` to `difficulty_fixture_variant.tres`, like the four real variant scenes).
##
## No `class_name` (test-only). No brain or mover, so `BaseEnemy._physics_process` is inert.
extends BaseEnemy

## Seconds a pooled round lives: the pool needs ceil(life / fire_cooldown) rounds (4 at the Normal 1.0 s, the scene's size).
const POOL_ROUND_LIFE := 3.5

@export var config: Resource = load("res://tests/fixtures/difficulty/difficulty_fixture.tres")

## Every level `_on_difficulty_applied` was called with, in order.
var applied_levels: Array[int] = []


## Pool node path -> rounds needed on this config (the shape t4-t6 give each resizing family's root script).
static func difficulty_pool_sizes(cfg: Resource) -> Dictionary:
	return {^"FixturePool": ceili(POOL_ROUND_LIFE / float(cfg.get(&"fire_cooldown")))}


## Runs inside `_enter_tree()`, before the pool's `_ready()` allocates: grow, never shrink.
func _on_difficulty_applied(level: int) -> void:
	applied_levels.append(level)
	var sizes := difficulty_pool_sizes(config)
	for path: NodePath in sizes:
		var pool := get_node(path) as BulletPool
		pool.pool_size = maxi(pool.pool_size, int(sizes[path]))

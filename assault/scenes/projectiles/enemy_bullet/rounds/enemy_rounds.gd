## EnemyRounds — the pooled enemy bullet family: Pulse, Scatter, Gatling Stream, Rail, Heavy Shell and Ring.
## Each is an inherited scene of enemy_bullet.tscn (rounds/*.tscn); a shooter that wants a
## different speed/damage still sets it on the acquired bullet, same as today's pattern.
## See docs/plans/cmufs7ekv000lnm2x7nbswijy/3-plan.md §2.2.
class_name EnemyRounds
extends RefCounted

const PULSE: PackedScene = \
		preload("res://assault/scenes/projectiles/enemy_bullet/rounds/pulse_round.tscn")
const SCATTER: PackedScene = \
		preload("res://assault/scenes/projectiles/enemy_bullet/rounds/scatter_round.tscn")
const GATLING_STREAM: PackedScene = \
		preload("res://assault/scenes/projectiles/enemy_bullet/rounds/gatling_stream_round.tscn")
const RAIL: PackedScene = \
		preload("res://assault/scenes/projectiles/enemy_bullet/rounds/rail_round.tscn")
const HEAVY_SHELL: PackedScene = \
		preload("res://assault/scenes/projectiles/enemy_bullet/rounds/heavy_shell.tscn")
## The Space Fortress's core ring bead: the base round's speed, damage and lifetime, a stubby look of its own.
const RING: PackedScene = \
		preload("res://assault/scenes/projectiles/enemy_bullet/rounds/ring_round.tscn")

## A burst of max_burst rounds, each alive for round_lifetime seconds, fired no more often than
## every min_burst_period seconds, needs this many pooled rounds so a burst never starves the
## pool while the previous burst's rounds are still in flight. A self-timed rail cadence with no
## burst grouping is max_burst = 1 and min_burst_period = its fire interval.
static func pool_size_for(max_burst: int, round_lifetime: float, min_burst_period: float) -> int:
	return max_burst * int(ceil(round_lifetime / min_burst_period))


## How long a pooled [param round_scene] round lives flying at [param speed] (s): its `ProjectileLifetime.max_distance / speed`, read off
## the scene's authored state WITHOUT instancing it (Phase 16 t4: a difficulty pool hook runs inside `_enter_tree()`, where an instance per
## spawn would be a cost and a leak risk). The rounds author `max_distance` on their own `ProjectileLifetime`; the base scene's 2400 is the
## fallback.
static func lifetime_of(round_scene: PackedScene, speed: float) -> float:
	var max_distance: float = EnemyBeamScenes.export_of_scene(round_scene, &"max_distance", 2400.0, ^"ProjectileLifetime")
	return max_distance / speed

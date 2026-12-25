## The registry of `BulletPool`s a difficulty can outrun (Phase 16 t13; epic plan docs/plans/cmug256v6005tm52wh0nd6wxl/3-plan.md
## §2.3 "Pools" / §2.16). `BulletPool.acquire()` returns null when empty, so a pool sized in a `.tscn` for a Normal period silently
## fires LESS when a difficulty shortens that period. `tests/integration/test_difficulty_roster.gd` requires every scene-authored
## pool of an enemy whose config tags a `cooldown` / `decision` field to be in `rules()` or in `POOL_EXEMPT`, and every registered
## pool, built at Very Hard, to hold what its family's formula needs.
##
## To add one: give the family root `static func difficulty_pool_sizes(cfg) -> Dictionary` (pool node path -> needed size), grow the
## pools from it in `_on_difficulty_applied()`, and add a row per pool here.
##
## No class_name: test-only, preload it.
extends RefCounted

const ENEMIES := "res://assault/scenes/enemies/"

const FIGHTER := ENEMIES + "fighter/fighter.tscn"
const GATLING := ENEMIES + "gatling_interceptor/gatling_interceptor.tscn"
const BOMBER := ENEMIES + "bomber/bomber.tscn"
const CORVETTE := ENEMIES + "missile_corvette/missile_corvette.tscn"

const _SNIPER_REASON := "one rail round per aim-and-lock cycle, far longer than the round's life (rule sniper_rail_pool holds it)"
const _DART_REASON := "at most 3 darts per pulse, each gone long before the next pulse"
const _RAZOR_REASON := "one post-miss pulse per dash"
const _MINE_REASON := "sized by the live mine cap and the variant weights, which are never tagged: a shorter pass period only reaches the cap sooner"

const _WALL_REASON := "built by TurretMountBuilder, which tunes the mount before it sizes the pool from that tuned period (never scene-authored)"

## "<scene path>::<pool node path>" -> why no difficulty can starve it.
const POOL_EXEMPT: Dictionary = {
	ENEMIES + "sniper/sniper.tscn::RailPool": _SNIPER_REASON,
	ENEMIES + "hacker_frigate/hacker_frigate.tscn::DartPool": _DART_REASON,
	ENEMIES + "hacker_disruptor/hacker_disruptor.tscn::DartPool": _DART_REASON,
	ENEMIES + "razor_drone/razor_drone.tscn::BulletPool": _RAZOR_REASON,
	ENEMIES + "mine_layer/mine_layer.tscn::ProximityPool": _MINE_REASON,
	ENEMIES + "mine_layer/mine_layer.tscn::HomingPool": _MINE_REASON,
	ENEMIES + "mine_layer/mine_layer.tscn::ChainPool": _MINE_REASON,
	ENEMIES + "mine_layer/mine_layer.tscn::PulsePool": _MINE_REASON,
	ENEMIES + "heavy_gunship/heavy_gunship.tscn::PulsePool_1": _WALL_REASON,  # the port broadside wall
	ENEMIES + "heavy_gunship/heavy_gunship.tscn::PulsePool_3": _WALL_REASON,  # the starboard one
}


## One row per resized pool: {scene: String, pool: String (node path from the root), sizes: Callable (the family root's static
## `difficulty_pool_sizes(cfg)`)}.
static func rules() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pool: String in ["AimedPool", "ForwardPool"]:
		out.append({"scene": FIGHTER, "pool": pool, "sizes": Fighter.difficulty_pool_sizes})
	out.append({"scene": GATLING, "pool": "StreamPool", "sizes": GatlingInterceptor.difficulty_pool_sizes})
	for pool: String in ["GravityBombPool", "MinePool", "PursuitBombPool"]:
		out.append({"scene": BOMBER, "pool": pool, "sizes": Bomber.difficulty_pool_sizes})
	for pool: String in ["DumbPool", "PursuitPool", "ClusterPool", "WarheadPool"]:
		out.append({"scene": CORVETTE, "pool": pool, "sizes": MissileCorvette.difficulty_pool_sizes})
	return out

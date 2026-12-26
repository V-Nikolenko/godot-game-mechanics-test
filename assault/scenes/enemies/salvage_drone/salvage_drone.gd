class_name SalvageDrone
extends BaseEnemy

## The Salvage / Emergency Cache Drone (docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.13; task t10): a reward object
## the player chases, never a combatant. It drifts on a small ring, flees when the player closes in, warps out unless
## the player keeps hitting it, and pays out pickups when destroyed. `SalvageDroneBrain` decides, `EnemyMover` moves it
## through `BaseEnemy`'s shared tick, so this script defines no `_physics_process`.
##
## It touches nobody: no `ContactHitBox`, one scene-authored `ContactProfile` in mode NONE. It counts toward no wave
## clear, no escape penalty and no difficulty budget (`threat_cost` 0), and the Support Ship never wards it.
##
## PAYOUT. A kill draws `payout_min..payout_max` pickups from `config.payout_scenes` with the brain's seeded rng and
## adds them **deferred** (death runs inside a hurtbox signal, where adding an Area2D is refused) at the death position
## into `reward_parent`, or the drone's own parent when none is set. A pickup keeps an empty `persistent_id`, so
## `PickupState` never records it. A warp-out pays nothing and never sets `was_killed`.
##
## Visual: `salvage_drone.png`, untinted at scale 1 (see ENEMY.md); body and hurtbox share one r 22 circle.

## The warp-out burst colour.
const WARP_COLOR := Color(0.55, 1.0, 0.95)

@export var config: SalvageDroneConfig = load("res://assault/scenes/enemies/salvage_drone/salvage_drone_config.tres")

## Where a kill's pickups go; null means this drone's parent. Set by the encounter director before `add_child()`.
var reward_parent: Node = null

@onready var _salvage_brain: SalvageDroneBrain = $Brain
@onready var _salvage_mover: EnemyMover = $EnemyMover


func _ready() -> void:
	super._ready()
	add_to_group("enemies")
	if config:
		_apply_config(config)


func _apply_config(cfg: SalvageDroneConfig) -> void:
	health.max_health = cfg.max_health
	health.current_health = cfg.max_health
	score_value = cfg.score_value
	_salvage_mover.max_speed = maxf(cfg.flee_speed, cfg.burst_speed)
	_salvage_mover.acceleration = cfg.acceleration
	_salvage_mover.max_turn_rate = cfg.max_turn_rate
	_salvage_brain.config = cfg


## A hit (health went down, and it survived) tells the brain, which turns IDLE into FLEE and cancels an escape.
func _on_health_changed(current: int) -> void:
	var previous := health.max_health if _last_health < 0 else _last_health
	if current == 0 and not _death_run:
		_queue_payout()
	super._on_health_changed(current)
	if current > 0 and current < previous:
		_salvage_brain.notify_damaged()


## Warps out: a teal burst, then freed. Not a kill: `was_killed` stays false and nothing is paid.
func warp_out() -> void:
	if is_queued_for_deletion():
		return
	_hit_effect.burst()
	_explosion_effect.color = WARP_COLOR
	_explosion_effect.explode()
	queue_free()


## Draws the payout now (the brain's seeded rng, so a seeded run is reproducible) and adds it on the next idle frame.
func _queue_payout() -> void:
	if config == null or config.payout_scenes.is_empty() or not is_inside_tree():
		return
	var parent: Node = reward_parent if reward_parent != null and is_instance_valid(reward_parent) else get_parent()
	if parent == null:
		return
	var count := _salvage_brain.rng.randi_range(config.payout_min, maxi(config.payout_min, config.payout_max))
	var scenes: Array[PackedScene] = []
	for i in count:
		var path := config.payout_scenes[_salvage_brain.rng.randi_range(0, config.payout_scenes.size() - 1)]
		var scene := load(path) as PackedScene
		if scene != null:
			scenes.append(scene)
	_deliver.bind(parent, scenes, global_position).call_deferred()


## Static so the deferred call outlives the drone, which is freed the same frame.
static func _deliver(parent: Node, scenes: Array[PackedScene], at: Vector2) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	for scene in scenes:
		var pickup := scene.instantiate() as Node2D
		if pickup == null:
			continue
		parent.add_child(pickup)
		pickup.global_position = at

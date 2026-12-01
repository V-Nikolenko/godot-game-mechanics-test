class_name DreadnoughtChunk
extends Sprite2D

## A piece of hull a destroyed Dreadnought part throws off (docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.13; Phase 12 t13). PURELY VISUAL: a plain `Sprite2D`
## with no collision area, no hazard registration, no group and no damage (boss debris that hurts belongs to Phase 19). `Dreadnought` adds it as its own CHILD,
## deferred, at the part's global position; being a child it is freed with the boss, so it has exactly one owner and needs no container. `top_level` keeps the
## hull's turning from carrying it. Its only clock is `_process(delta)` (accumulated delta, no `Timer`).

## Seconds it stays in the tree.
@export var lifetime: float = 2.5
## It fades over this many seconds at the end of its life.
@export var fade_seconds: float = 1.0
## px/s² against its velocity: it drifts to a stop, never turns back.
@export var deceleration: float = 40.0

## px/s, set by `Dreadnought` (60-90, outward from the hull centre).
var velocity: Vector2 = Vector2.ZERO
## rad/s.
var spin: float = 0.0

var _age: float = 0.0


func _process(delta: float) -> void:
	_age += delta
	if _age >= lifetime - 1e-6:
		queue_free()
		return
	position += velocity * delta
	velocity = velocity.move_toward(Vector2.ZERO, deceleration * delta)
	rotation += spin * delta
	var fade_start := lifetime - fade_seconds
	modulate.a = 1.0 if _age <= fade_start else clampf((lifetime - _age) / maxf(fade_seconds, 1e-6), 0.0, 1.0)

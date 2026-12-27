## global/components/state_light.gd
## StateLight — the single small light an enemy shows to telegraph its attack intent.
##
## The state language (Phase 17 t3, docs/plans/cmug256vl006dm52w4lr1k3yt/3-plan.md): red (ARMED) = the threat is live;
## yellow (CHARGING) = winding up; **white (COMMIT) = the aim is frozen**, shown from the tick the attack direction can no longer
## change ("locked on, move now"), so it must read as rarer than either colour before it (docs/plans/
## cmufs7ek60001nm2x6d0bt2et/3-plan.md §2.9, R2.11); orange (VENTING) = overheating or a critical reactor; cyan (SHIELDED) =
## sustaining a shield; OFF = destroyed, unpowered or harmless. A hull is never tinted by state. A beam's own drawn line is its
## lock cue (its light stays yellow); a gun that re-aims or fans while firing goes yellow → red and never white.
##
## **Two exceptions** show white with no aim to freeze: an explosive wreck's burning fuse blinks white / yellow ("about to
## explode", `assault/scenes/hazards/wreck/wreck.gd`), and the Hacker Frigate is white for its whole Hijack Pulse ("the pulse is
## out", `hacker_frigate_brain.gd`, `hacker_frigate_route_actions.gd`).
##
## OFF is invisible. `blink_once()` flashes CHARGING for BLINK_SECONDS and restores
## whatever state was active before the call — used for NOTICING, which is a beat, not a
## threat level of its own. Orange first marked the Heavy Gunship's open vents (Phase 10 t5, docs/plans/
## cmug23oo90029m52wae4clve0/3-plan.md §2.9) and is also the critical boss core's blink; cyan is a Space Fortress generator
## still feeding its sector's bubbles (`ShieldSector`) and the Shield Generator while it holds one.
##
## The texture is a radial GradientTexture2D built in code in _ready(), never scene-authored,
## so test_entity_sprite_transparency.gd's sweep of .tscn files never sees it (rev 2, N8). The
## state colour lives entirely in modulate; the hull sprite keeps the faction palette (IDEAS
## §21.1). modulate.a is capped below EnemyBullet's so a projectile stays the most vivid thing
## on screen (finding 9).
class_name StateLight
extends Node2D

## Append-only.
enum State { OFF, ARMED, CHARGING, COMMIT, VENTING, SHIELDED }

## VENTING's colour: orange, apart from CHARGING's yellow.
const VENTING_COLOR := Color(1.0, 0.55, 0.1)
## SHIELDED's colour: cyan, the shield bubble's own (`EnemyShield.COLOR`).
const SHIELDED_COLOR := Color(0.35, 0.9, 1.0)

const MAX_ALPHA := 0.85
const TEXTURE_SIZE := 8
const BLINK_SECONDS := 0.15

var _state: int = State.OFF
var _blink_seconds_left: float = 0.0
var _blink_return_state: int = State.OFF


func _ready() -> void:
	var sprite := Sprite2D.new()
	sprite.name = "Light"
	sprite.texture = _build_texture()
	add_child(sprite)
	_apply(_state)


func get_state() -> int:
	return _state


func set_state(new_state: int) -> void:
	_blink_seconds_left = 0.0
	_state = new_state
	_apply(new_state)


## Used by NOTICING (§2.5, §2.8.4): flashes CHARGING (yellow) for BLINK_SECONDS, then restores
## whatever state was active before the call.
func blink_once() -> void:
	_blink_return_state = _state
	_blink_seconds_left = BLINK_SECONDS
	_apply(State.CHARGING)


func _process(delta: float) -> void:
	if _blink_seconds_left <= 0.0:
		return
	_blink_seconds_left -= delta
	if _blink_seconds_left <= 0.0:
		_blink_seconds_left = 0.0
		_state = _blink_return_state
		_apply(_state)


func _apply(s: int) -> void:
	match s:
		State.OFF:
			modulate = Color(1.0, 1.0, 1.0, 0.0)
		State.ARMED:
			modulate = Color(Color.RED, MAX_ALPHA)
		State.CHARGING:
			modulate = Color(Color.YELLOW, MAX_ALPHA)
		State.COMMIT:
			modulate = Color(Color.WHITE, MAX_ALPHA)
		State.VENTING:
			modulate = Color(VENTING_COLOR, MAX_ALPHA)
		State.SHIELDED:
			modulate = Color(SHIELDED_COLOR, MAX_ALPHA)


## TEXTURE_SIZE px, white at the centre fading to alpha 0 at the edge. One texture serves
## every state; the colour comes from modulate.
func _build_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = TEXTURE_SIZE
	texture.height = TEXTURE_SIZE
	return texture

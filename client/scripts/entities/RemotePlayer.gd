extends Node2D

## Visual karakter rekan co-op (Pemain ke-2) dengan lerp interpolation halus (Tiket T-006).

@export var outfit_color: Color = Color("#3c6ea8")
@export var hair_color: Color = Color("#4a2d2d")

const INTERPOLATION_SPEED: float = 12.0
const WALK_ANIM_INTERVAL: float = 0.18

var target_position: Vector2 = Vector2.ZERO
var facing: String = "down"
var is_moving: bool = false

var _anim_timer: float = 0.0
var _step_frame: int = 0

@onready var sprite: Sprite2D = $Sprite2D
@onready var name_label: Label = $NameLabel


func _ready() -> void:
	target_position = global_position
	_refresh_sprite()


func apply_initial_state(data: Dictionary) -> void:
	var char_name := str(data.get("name", "Rekan"))
	if name_label != null:
		name_label.text = char_name
	var pos := Vector2(float(data.get("x", 176.0)), float(data.get("y", 152.0)))
	global_position = pos
	target_position = pos
	facing = str(data.get("facing", "down"))
	is_moving = bool(data.get("is_moving", false))
	_refresh_sprite()


func apply_network_update(data: Dictionary) -> void:
	target_position = Vector2(float(data.get("x", target_position.x)), float(data.get("y", target_position.y)))
	var new_facing := str(data.get("facing", facing))
	is_moving = bool(data.get("is_moving", false))
	if new_facing != facing:
		facing = new_facing
		_refresh_sprite()


func _physics_process(delta: float) -> void:
	global_position = global_position.lerp(target_position, minf(1.0, delta * INTERPOLATION_SPEED))

	var still_gliding := global_position.distance_squared_to(target_position) > 1.5
	if is_moving or still_gliding:
		_anim_timer += delta
		if _anim_timer >= WALK_ANIM_INTERVAL:
			_anim_timer = 0.0
			_step_frame = 1 - _step_frame
			_refresh_sprite()
	elif _step_frame != 0:
		_step_frame = 0
		_anim_timer = 0.0
		_refresh_sprite()


func _refresh_sprite() -> void:
	if sprite != null:
		sprite.texture = PixelArtFactory.create_character_texture(
			outfit_color,
			hair_color,
			facing,
			_step_frame
		)

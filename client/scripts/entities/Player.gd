extends CharacterBody2D

## Karakter pemain lokal untuk Prototype (Fase 3 - Tiket T-005).
## Mendukung kontrol Keyboard (WASD/Panah) dan siap menerima arah dari Touch Joystick.

signal moved_network_tick(pos: Vector2, facing: String, is_moving: bool)

@export var move_speed: float = 90.0
@export var display_name: String = "Player 1"
@export var outfit_color: Color = Color("#3a8f5c")
@export var hair_color: Color = Color("#3b2f2f")

const PLAYER_SHEET: Texture2D = preload("res://assets/sprites/mystic_woods/characters/player.png")
const DUST_SHEET: Texture2D = preload("res://assets/sprites/mystic_woods/particles/dust_particles_01.png")
const NETWORK_SEND_INTERVAL: float = 0.08  # ~12.5 Hz sesuai API_SPEC.md
const WALK_ANIM_INTERVAL: float = 0.12
const DUST_SPAWN_INTERVAL: float = 0.22

var facing: String = "down"
var is_moving: bool = false
var touch_direction: Vector2 = Vector2.ZERO

var _anim_timer: float = 0.0
var _dust_timer: float = 0.0
var _step_frame: int = 0
var _net_timer: float = 0.0
var _last_sent_moving: bool = false
var _last_sent_pos: Vector2 = Vector2.ZERO

@onready var sprite: Sprite2D = $Sprite2D
@onready var name_label: Label = $NameLabel
@onready var camera: Camera2D = $Camera2D


func _ready() -> void:
	name_label.text = display_name
	name_label.add_theme_font_size_override("font_size", 7)
	name_label.add_theme_color_override("font_color", Color(1.0, 1.0, 0.94))
	name_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.09))
	name_label.add_theme_constant_override("outline_size", 2)
	_last_sent_pos = global_position
	_add_ground_shadow()
	if sprite != null:
		sprite.texture = PLAYER_SHEET
		sprite.hframes = 6
		sprite.vframes = 10
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_refresh_sprite()


func _add_ground_shadow() -> void:
	if get_node_or_null("FootShadow") != null:
		return
	var shadow := Polygon2D.new()
	shadow.name = "FootShadow"
	shadow.color = Color(0.0, 0.0, 0.0, 0.28)
	var pts := PackedVector2Array()
	for i in range(10):
		var a := float(i) * TAU / 10.0
		pts.append(Vector2(cos(a) * 6.5, sin(a) * 2.6))
	shadow.polygon = pts
	shadow.position = Vector2(0, 3)
	shadow.z_index = -1
	add_child(shadow)


func set_character_identity(char_name: String, new_outfit: Color, new_hair: Color) -> void:
	display_name = char_name
	outfit_color = new_outfit
	hair_color = new_hair
	if is_node_ready():
		name_label.text = display_name
		_refresh_sprite()


func set_camera_limits(left: int, top: int, right: int, bottom: int) -> void:
	if camera == null:
		return
	camera.limit_left = left
	camera.limit_top = top
	camera.limit_right = right
	camera.limit_bottom = bottom


func _physics_process(delta: float) -> void:
	var input_dir := _read_movement_input()
	velocity = input_dir * move_speed
	move_and_slide()

	is_moving = velocity.length_squared() > 1.0
	if is_moving:
		_update_facing(input_dir)
		_anim_timer += delta
		if _anim_timer >= WALK_ANIM_INTERVAL:
			_anim_timer = 0.0
			_step_frame = (_step_frame + 1) % 6
			_refresh_sprite()
		_dust_timer += delta
		if _dust_timer >= DUST_SPAWN_INTERVAL:
			_dust_timer = 0.0
			_spawn_footstep_dust()
	elif _step_frame != 0:
		_step_frame = 0
		_anim_timer = 0.0
		_dust_timer = 0.0
		_refresh_sprite()
	else:
		_dust_timer = 0.0

	_emit_network_sync(delta)


func _read_movement_input() -> Vector2:
	if touch_direction.length_squared() > 0.01:
		return touch_direction.normalized()
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")


func _update_facing(dir: Vector2) -> void:
	var new_facing := facing
	if absf(dir.x) > absf(dir.y):
		new_facing = "right" if dir.x > 0.0 else "left"
	else:
		new_facing = "down" if dir.y > 0.0 else "up"

	if new_facing != facing:
		facing = new_facing
		_refresh_sprite()


func _refresh_sprite() -> void:
	if sprite == null:
		return
	var row := 3 if is_moving else 0
	match facing:
		"down":
			sprite.flip_h = false
		"right":
			row += 1
			sprite.flip_h = false
		"left":
			row += 1
			sprite.flip_h = true
		"up":
			row += 2
			sprite.flip_h = false
	sprite.frame_coords = Vector2i(_step_frame % 6, row)


func _emit_network_sync(delta: float) -> void:
	_net_timer += delta
	if _net_timer < NETWORK_SEND_INTERVAL:
		return

	var pos_changed := global_position.distance_squared_to(_last_sent_pos) > 0.25
	var state_changed := is_moving != _last_sent_moving
	if pos_changed or state_changed:
		_net_timer = 0.0
		_last_sent_pos = global_position
		_last_sent_moving = is_moving
		moved_network_tick.emit(global_position, facing, is_moving)


func _spawn_footstep_dust() -> void:
	var host := get_parent()
	if host == null:
		return
	var puff := Sprite2D.new()
	puff.texture = DUST_SHEET
	puff.hframes = 4
	puff.vframes = 1
	puff.frame = 0
	puff.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	puff.position = position + Vector2(randf_range(-2.5, 2.5), 2.5)
	puff.scale = Vector2(0.85, 0.85)
	puff.modulate = Color(1.0, 1.0, 1.0, 0.72)
	puff.z_index = -1
	host.add_child(puff)

	var tw := puff.create_tween()
	tw.tween_property(puff, "frame", 3, 0.32)
	tw.parallel().tween_property(puff, "position:y", puff.position.y - 4.0, 0.34)
	tw.parallel().tween_property(puff, "modulate:a", 0.0, 0.34)
	tw.tween_callback(puff.queue_free)

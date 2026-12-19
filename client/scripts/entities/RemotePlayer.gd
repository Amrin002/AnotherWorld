extends Node2D

## Visual karakter rekan co-op (Pemain ke-2) dengan lerp interpolation halus (Tiket T-006).

@export var outfit_color: Color = Color("#3c6ea8")
@export var hair_color: Color = Color("#4a2d2d")

const PLAYER_SHEET: Texture2D = preload("res://assets/sprites/mystic_woods/characters/player.png")
const DUST_SHEET: Texture2D = preload("res://assets/sprites/mystic_woods/particles/dust_particles_01.png")
const INTERPOLATION_SPEED: float = 12.0
const WALK_ANIM_INTERVAL: float = 0.12
const DUST_SPAWN_INTERVAL: float = 0.24

var target_position: Vector2 = Vector2.ZERO
var facing: String = "down"
var is_moving: bool = false

var _anim_timer: float = 0.0
var _dust_timer: float = 0.0
var _step_frame: int = 0

@onready var sprite: Sprite2D = $Sprite2D
@onready var name_label: Label = $NameLabel


func _ready() -> void:
	target_position = global_position
	if name_label != null:
		name_label.add_theme_font_size_override("font_size", 7)
		name_label.add_theme_color_override("font_color", Color(0.84, 0.96, 1.0))
		name_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.09))
		name_label.add_theme_constant_override("outline_size", 2)
	if get_node_or_null("FootShadow") == null:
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
	if sprite != null:
		sprite.texture = PLAYER_SHEET
		sprite.hframes = 6
		sprite.vframes = 10
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.modulate = Color(0.85, 0.95, 1.0, 1.0)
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
	if visible and (is_moving or still_gliding):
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
	puff.scale = Vector2(0.8, 0.8)
	puff.modulate = Color(0.85, 0.95, 1.0, 0.65)
	puff.z_index = -1
	host.add_child(puff)

	var tw := puff.create_tween()
	tw.tween_property(puff, "frame", 3, 0.30)
	tw.parallel().tween_property(puff, "position:y", puff.position.y - 3.5, 0.32)
	tw.parallel().tween_property(puff, "modulate:a", 0.0, 0.32)
	tw.tween_callback(puff.queue_free)


func _refresh_sprite() -> void:
	if sprite == null:
		return
	var moving_now := is_moving or (global_position.distance_squared_to(target_position) > 1.5)
	var row := 3 if moving_now else 0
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

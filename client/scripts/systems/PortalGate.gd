class_name PortalGate
extends Area2D

## Gerbang / Portal perpindahan peta alami di tepi wilayah (Tiket Q-004).
## Otomatis memindahkan pemain saat berjalan masuk dengan transisi fade singkat & posisi spawn tujuan akurat.

const ARM_DELAY_SECONDS: float = 0.45

var target_scene_path: String = ""
var target_region: String = ""
var target_spawn: Vector2 = Vector2(120, 120)
var gate_label: String = "Portal"
var gate_size: Vector2 = Vector2(28, 48)
var accent_color: Color = Color(0.96, 0.84, 0.42, 0.9)

var _armed: bool = false
var _transitioning: bool = false
var _pulse_time: float = 0.0
var _glow_rect: ColorRect = null
var _label_node: Label = null


static func create_portal(
	parent: Node,
	pos: Vector2,
	size: Vector2,
	label_text: String,
	scene_path: String,
	region_code: String,
	spawn_pos: Vector2,
	color: Color = Color(0.96, 0.84, 0.42, 0.85)
) -> PortalGate:
	var gate := PortalGate.new()
	gate.position = pos
	gate.gate_size = size
	gate.gate_label = label_text
	gate.target_scene_path = scene_path
	gate.target_region = region_code
	gate.target_spawn = spawn_pos
	gate.accent_color = color

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	col.shape = shape
	gate.add_child(col)

	parent.add_child(gate)
	return gate


func _ready() -> void:
	z_index = -2
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	_build_visuals()

	# Jeda singkat agar pemain yang baru muncul dekat gerbang tidak langsung terlempar balik
	var timer := get_tree().create_timer(ARM_DELAY_SECONDS)
	timer.timeout.connect(func():
		if is_instance_valid(self):
			_armed = true
	)


func _build_visuals() -> void:
	# Alas cahaya portal tipis di tanah
	_glow_rect = ColorRect.new()
	_glow_rect.position = -gate_size * 0.5
	_glow_rect.size = gate_size
	_glow_rect.color = Color(accent_color.r, accent_color.g, accent_color.b, 0.28)
	_glow_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glow_rect)

	# Bingkai tepi jalan/gerbang tipis
	var inner := ColorRect.new()
	inner.position = -gate_size * 0.5 + Vector2(2, 2)
	inner.size = Vector2(maxf(4.0, gate_size.x - 4.0), maxf(4.0, gate_size.y - 4.0))
	inner.color = Color(accent_color.r, accent_color.g, accent_color.b, 0.18)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(inner)

	# Papan petunjuk arah ringkas
	_label_node = Label.new()
	_label_node.text = gate_label
	_label_node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_node.custom_minimum_size = Vector2(96, 12)
	_label_node.position = Vector2(-48.0, -gate_size.y * 0.5 - 12.0)
	_label_node.z_index = 20
	_label_node.add_theme_font_size_override("font_size", 7)
	_label_node.add_theme_color_override("font_color", Color(1.0, 0.96, 0.80))
	_label_node.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.09))
	_label_node.add_theme_constant_override("outline_size", 3)
	add_child(_label_node)


func _process(delta: float) -> void:
	_pulse_time += delta * 3.2
	if _glow_rect != null:
		_glow_rect.color.a = 0.20 + (sin(_pulse_time) * 0.5 + 0.5) * 0.18


func _on_body_entered(body: Node) -> void:
	if not _armed or _transitioning:
		return
	if not (body.is_in_group("local_player") or body.name == "Player"):
		return
	if target_scene_path.is_empty():
		return

	_transitioning = true
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("portal")
	if body is CharacterBody2D:
		body.set_physics_process(false)
		body.velocity = Vector2.ZERO

	GameState.set_pending_spawn(target_spawn)
	if not target_region.is_empty():
		NetworkManager.send_ws_event(
			"change_region",
			{
				"target_region": target_region,
				"spawn_x": target_spawn.x,
				"spawn_y": target_spawn.y,
			}
		)

	# Transisi fade hitam singkat (0.16 detik) agar perpindahan peta terasa mulus
	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 100
	var fade_rect := ColorRect.new()
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.color = Color(0.03, 0.04, 0.06, 0.0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(fade_rect)
	get_tree().root.add_child(fade_layer)

	var tw := get_tree().create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, 0.16)
	await tw.finished

	if is_instance_valid(fade_layer):
		fade_layer.queue_free()
	if is_inside_tree():
		get_tree().change_scene_to_file(target_scene_path)

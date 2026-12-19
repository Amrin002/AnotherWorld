class_name InteractableZone
extends Area2D

## Zona interaksi langsung di peta dengan indikator prompt [E] mengambang (Tiket Q-003).
## Jika beberapa zona berdekatan, hanya zona terdekat dari pemain yang menampilkan prompt & aktif saat menekan E/Spasi/Aksi.

static var _overlapping_zones: Array = []

var prompt_text: String = "Interaksi"
var prompt_provider: Callable = Callable()
var action_callback: Callable = Callable()
var prompt_offset: Vector2 = Vector2(0, -26)

var _player_inside: Node2D = null
var _prompt_root: Node2D = null
var _prompt_label: Label = null
var _bob_time: float = 0.0


static func create_zone(
	parent: Node,
	pos: Vector2,
	radius: float,
	prompt: String,
	callback: Callable,
	offset: Vector2 = Vector2(0, -26),
	dynamic_prompt: Callable = Callable()
) -> InteractableZone:
	var zone := InteractableZone.new()
	zone.position = pos
	zone.prompt_text = prompt
	zone.action_callback = callback
	zone.prompt_offset = offset
	zone.prompt_provider = dynamic_prompt

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = radius
	col.shape = shape
	zone.add_child(col)

	parent.add_child(zone)
	return zone


static func get_nearest_active(player_pos: Vector2) -> InteractableZone:
	var nearest: InteractableZone = null
	var best_dist_sq := INF
	var valid_zones: Array = []

	for z in _overlapping_zones:
		if is_instance_valid(z) and z.is_inside_tree():
			valid_zones.append(z)
			var d_sq: float = float(z.global_position.distance_squared_to(player_pos))
			if d_sq < best_dist_sq:
				best_dist_sq = d_sq
				nearest = z

	_overlapping_zones = valid_zones
	return nearest


static func trigger_nearest(player_pos: Vector2) -> bool:
	var nearest := get_nearest_active(player_pos)
	if nearest == null:
		return false
	nearest.trigger()
	return true


static func clear_all_active() -> void:
	_overlapping_zones.clear()


func _ready() -> void:
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_build_prompt_bubble()


func _exit_tree() -> void:
	_overlapping_zones.erase(self)


func _build_prompt_bubble() -> void:
	_prompt_root = Node2D.new()
	_prompt_root.position = prompt_offset
	_prompt_root.z_index = 45
	_prompt_root.visible = false
	add_child(_prompt_root)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.11, 0.16, 0.92)
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = Color(1.0, 0.85, 0.35, 0.95)
	style.corner_radius_top_left = 3
	style.corner_radius_top_right = 3
	style.corner_radius_bottom_right = 3
	style.corner_radius_bottom_left = 3
	style.content_margin_left = 4.0
	style.content_margin_right = 4.0
	style.content_margin_top = 1.0
	style.content_margin_bottom = 1.0
	panel.add_theme_stylebox_override("panel", style)
	_prompt_root.add_child(panel)

	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 7)
	_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.65))
	_prompt_label.text = "[E] %s" % prompt_text
	panel.add_child(_prompt_label)

	# Pusatkan panel di atas objek secara dinamis setelah ukuran label dihitung
	panel.resized.connect(func():
		panel.position = Vector2(-panel.size.x * 0.5, -panel.size.y)
	)
	panel.position = Vector2(-34.0, -14.0)


func _process(delta: float) -> void:
	if _player_inside == null or not is_instance_valid(_player_inside):
		if _prompt_root != null:
			_prompt_root.visible = false
		return

	var nearest := InteractableZone.get_nearest_active(_player_inside.global_position)
	var is_focused := (nearest == self)
	_prompt_root.visible = is_focused
	if not is_focused:
		return

	var label_txt := prompt_text
	if prompt_provider.is_valid():
		label_txt = str(prompt_provider.call())
	var full_txt := "[E] %s" % label_txt if not label_txt.begins_with("[") else label_txt
	if _prompt_label.text != full_txt:
		_prompt_label.text = full_txt

	_bob_time += delta * 5.0
	_prompt_root.position = prompt_offset + Vector2(0, sin(_bob_time) * 1.6)


func trigger() -> void:
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("interact")
	if action_callback.is_valid():
		action_callback.call()


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("local_player") or body.name == "Player":
		_player_inside = body as Node2D
		if not _overlapping_zones.has(self):
			_overlapping_zones.append(self)


func _on_body_exited(body: Node) -> void:
	if body == _player_inside:
		_player_inside = null
		_overlapping_zones.erase(self)
		if _prompt_root != null:
			_prompt_root.visible = false

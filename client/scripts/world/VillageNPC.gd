extends Node2D
class_name VillageNPC

## Warga & NPC desa dinamis (Fase 16: V-004).
## Mendukung patroli santai dalam batas aman, animasi jalan/bernapas, bayangan kaki,
## menoleh saat diajak bicara [E], serta balon obrolan mini (ambient speech bubble)
## yang responsif terhadap fase siang/malam GameState.world_clock.

enum State { IDLE, WALK }

var npc_name: String = "Warga"
var npc_role: String = "Warga Desa"
var texture_path: String = ""
var sprite_scale: float = 0.85
var sprite_y_offset: float = -12.0
var can_wander: bool = true
var wander_rect: Rect2 = Rect2(0, 0, 48, 36)
var move_speed: float = 16.0
var ambient_lines: Dictionary = {}
var dialogue_lines: Dictionary = {}

var _sprite: Sprite2D = null
var _shadow: Polygon2D = null
var _name_label: Label = null
var _bubble_node: Node2D = null
var _base_scale: Vector2 = Vector2.ONE

var _state: State = State.IDLE
var _state_timer: float = 2.0
var _anim_time: float = 0.0
var _target_pos: Vector2 = Vector2.ZERO
var _facing_right: bool = false
var _dialogue_idx: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func spawn_villager(
	parent: Node,
	cfg: Dictionary,
	seed_offset: int = 1
) -> VillageNPC:
	var npc := VillageNPC.new()
	npc.npc_name = str(cfg.get("name", "Warga"))
	npc.npc_role = str(cfg.get("role", "Warga Desa"))
	npc.texture_path = str(cfg.get("texture", ""))
	npc.position = cfg.get("pos", Vector2.ZERO)
	npc.sprite_scale = float(cfg.get("scale", 0.85))
	npc.sprite_y_offset = float(cfg.get("sprite_y_offset", -12.0))
	npc.can_wander = bool(cfg.get("can_wander", true))
	npc.wander_rect = cfg.get("wander_rect", Rect2(npc.position.x - 24.0, npc.position.y - 16.0, 48.0, 32.0))
	npc.move_speed = float(cfg.get("speed", 16.0))
	npc.ambient_lines = cfg.get("ambient_lines", {})
	npc.dialogue_lines = cfg.get("dialogue_lines", {})
	npc._rng.seed = int(Time.get_ticks_usec()) + seed_offset * 13171
	parent.add_child(npc)
	return npc


static func attach_ambient_bubble(
	target_node: Node2D,
	lines_by_phase: Dictionary,
	bubble_y_offset: float = -44.0,
	seed_offset: int = 7
) -> Node2D:
	var bubble := _AmbientSpeechBubble.new()
	bubble.name = "AmbientSpeechBubble"
	bubble.lines_by_phase = lines_by_phase
	bubble.position = Vector2(0.0, bubble_y_offset)
	bubble.z_index = 20
	bubble.seed_val = seed_offset
	target_node.add_child(bubble)
	return bubble


func _ready() -> void:
	_base_scale = Vector2(sprite_scale, sprite_scale)
	_anim_time = _rng.randf_range(0.0, TAU)
	_facing_right = _rng.randf() > 0.5
	_build_visuals()
	if can_wander:
		_pick_next_behavior(true)
	else:
		_state = State.IDLE
		_state_timer = 999.0


func _build_visuals() -> void:
	# Bayangan kaki lembut
	_shadow = Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(10):
		var a := float(i) * TAU / 10.0
		pts.append(Vector2(cos(a) * 6.5, sin(a) * 2.5))
	_shadow.polygon = pts
	_shadow.color = Color(0.05, 0.07, 0.04, 0.34)
	_shadow.position = Vector2(0.0, 1.0)
	_shadow.z_index = -1
	add_child(_shadow)

	# Sprite warga
	_sprite = Sprite2D.new()
	if not texture_path.is_empty() and ResourceLoader.exists(texture_path):
		_sprite.texture = load(texture_path)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = _base_scale
	_sprite.position = Vector2(0.0, sprite_y_offset)
	_sprite.flip_h = _facing_right
	add_child(_sprite)

	# Collider kaki ringkas agar pemain tidak menembus tubuh warga desa
	var npc_body := StaticBody2D.new()
	npc_body.name = "NPCCollider"
	npc_body.collision_layer = 1
	npc_body.collision_mask = 1
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(12, 8)
	col.shape = rect
	col.position = Vector2(0.0, -1.0)
	npc_body.add_child(col)
	add_child(npc_body)

	# Label nama warga dengan outline tajam
	_name_label = Label.new()
	_name_label.text = npc_name
	_name_label.position = Vector2(-36.0, sprite_y_offset - 22.0)
	_name_label.size = Vector2(72.0, 12.0)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_size_override("font_size", 7)
	_name_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
	_name_label.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.08))
	_name_label.add_theme_constant_override("outline_size", 2)
	add_child(_name_label)

	# Balon obrolan mini (ambient speech bubble)
	if not ambient_lines.is_empty():
		_bubble_node = attach_ambient_bubble(self, ambient_lines, sprite_y_offset - 31.0, int(abs(position.x + position.y)))


func face_point(world_pos: Vector2) -> void:
	_facing_right = world_pos.x < global_position.x
	if _sprite != null:
		_sprite.flip_h = _facing_right
	# Berhenti sejenak saat diajak bicara agar terasa responsif
	_state = State.IDLE
	_state_timer = 3.2


func get_next_dialogue() -> String:
	var phase := _get_current_phase()
	var pool: Array = []
	if dialogue_lines.has(phase):
		pool = dialogue_lines[phase]
	elif dialogue_lines.has("default"):
		pool = dialogue_lines["default"]
	if pool.is_empty():
		return "Halo, petualang! Semoga harimu menyenangkan di Greenvale Village."
	var line := str(pool[_dialogue_idx % pool.size()])
	_dialogue_idx += 1
	return line


func get_speaker_title() -> String:
	return "%s (%s)" % [npc_name, npc_role]


func _get_current_phase() -> String:
	var phase := str(GameState.world_clock.get("phase", "day")).to_lower()
	if phase in ["morning", "day", "evening", "night"]:
		return phase
	return "day"


func _process(delta: float) -> void:
	_anim_time += delta
	if not can_wander:
		_animate_idle()
		return

	_state_timer -= delta
	if _state == State.WALK:
		_process_walk(delta)
		if _state_timer <= 0.0:
			_pick_next_behavior(false)
	else:
		_animate_idle()
		if _state_timer <= 0.0:
			_pick_next_behavior(false)


func _pick_next_behavior(is_initial: bool) -> void:
	var roll := _rng.randf()
	if is_initial or _state == State.IDLE:
		if roll < 0.62:
			_start_walk()
		else:
			_start_idle()
	else:
		_start_idle()


func _start_idle() -> void:
	_state = State.IDLE
	_state_timer = _rng.randf_range(2.2, 4.8)


func _start_walk() -> void:
	_state = State.WALK
	_target_pos = Vector2(
		_rng.randf_range(wander_rect.position.x, wander_rect.position.x + wander_rect.size.x),
		_rng.randf_range(wander_rect.position.y, wander_rect.position.y + wander_rect.size.y)
	)
	var dist := position.distance_to(_target_pos)
	_state_timer = clampf(dist / maxf(move_speed, 1.0) + 0.4, 1.0, 4.5)


func _process_walk(delta: float) -> void:
	var diff := _target_pos - position
	var dist := diff.length()
	if dist <= 2.5:
		_start_idle()
		return

	var step := diff.normalized() * move_speed * delta
	if step.length() > dist:
		step = diff
	position += step
	position.x = clampf(position.x, wander_rect.position.x, wander_rect.position.x + wander_rect.size.x)
	position.y = clampf(position.y, wander_rect.position.y, wander_rect.position.y + wander_rect.size.y)

	if absf(diff.x) > 0.6:
		_facing_right = diff.x < 0.0
		if _sprite != null:
			_sprite.flip_h = _facing_right

	if _sprite != null:
		var hop := absf(sin(_anim_time * 9.5)) * 1.8
		var lean := sin(_anim_time * 9.5) * 0.055
		_sprite.position = Vector2(0.0, sprite_y_offset - hop)
		_sprite.rotation = lean
		_sprite.scale = Vector2(_base_scale.x * (1.0 - hop * 0.015), _base_scale.y * (1.0 + hop * 0.02))


func _animate_idle() -> void:
	if _sprite == null:
		return
	var breathe := sin(_anim_time * 2.4)
	_sprite.position = Vector2(0.0, sprite_y_offset + breathe * 0.35)
	_sprite.rotation = lerpf(_sprite.rotation, 0.0, 0.18)
	_sprite.scale = Vector2(_base_scale.x * (1.0 - breathe * 0.014), _base_scale.y * (1.0 + breathe * 0.018))


class _AmbientSpeechBubble extends Node2D:
	var lines_by_phase: Dictionary = {}
	var seed_val: int = 1

	var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var _cooldown: float = 2.5
	var _show_timer: float = 0.0
	var _max_show: float = 3.4
	var _active_text: String = ""
	var _alpha: float = 0.0
	var _player_ref: Node2D = null

	func _ready() -> void:
		_rng.seed = int(Time.get_ticks_usec()) + seed_val * 5413
		_cooldown = _rng.randf_range(1.6, 5.2)

	func _process(delta: float) -> void:
		if _player_ref == null or not is_instance_valid(_player_ref):
			var scene := get_tree().current_scene
			if scene != null:
				_player_ref = scene.get_node_or_null("YSortEntities/Player") as Node2D
				if _player_ref == null:
					_player_ref = scene.get_node_or_null("Player") as Node2D

		var near_player := false
		if _player_ref != null and is_instance_valid(_player_ref):
			near_player = global_position.distance_to(_player_ref.global_position) <= 132.0

		if _show_timer > 0.0:
			_show_timer = maxf(0.0, _show_timer - delta)
			var target_a := 1.0 if (_show_timer > 0.45 and near_player) else 0.0
			_alpha = move_toward(_alpha, target_a, delta * 3.8)
			if _show_timer <= 0.0:
				_cooldown = _rng.randf_range(5.5, 10.5)
			queue_redraw()
		else:
			if _alpha > 0.005:
				_alpha = move_toward(_alpha, 0.0, delta * 4.5)
				queue_redraw()
			if near_player:
				_cooldown -= delta
				if _cooldown <= 0.0:
					_pick_ambient_line()
					_show_timer = _max_show
					queue_redraw()

	func _pick_ambient_line() -> void:
		var phase := str(GameState.world_clock.get("phase", "day")).to_lower()
		var pool: Array = []
		if lines_by_phase.has(phase):
			pool = lines_by_phase[phase]
		elif lines_by_phase.has("default"):
			pool = lines_by_phase["default"]
		if pool.is_empty():
			_active_text = ""
			return
		_active_text = str(pool[_rng.randi() % pool.size()])

	func _draw() -> void:
		if _alpha <= 0.01 or _active_text.is_empty():
			return
		var font := ThemeDB.fallback_font
		if font == null:
			return
		var font_size := 7
		var text_size := font.get_string_size(_active_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var pad_x := 5.0
		var pad_y := 3.0
		var box_w := text_size.x + pad_x * 2.0
		var box_h := text_size.y + pad_y * 2.0
		var box_pos := Vector2(-box_w * 0.5, -box_h - 4.0)

		var bg_col := Color(0.99, 0.96, 0.89, 0.94 * _alpha)
		var border_col := Color(0.28, 0.19, 0.14, 0.96 * _alpha)
		var txt_col := Color(0.16, 0.11, 0.09, _alpha)

		# Bingkai luar & isi balon obrolan pixel-crisp
		draw_rect(Rect2(box_pos - Vector2(1.0, 1.0), Vector2(box_w + 2.0, box_h + 2.0)), border_col)
		draw_rect(Rect2(box_pos, Vector2(box_w, box_h)), bg_col)
		# Ekor segitiga kecil ke bawah
		var tail := PackedVector2Array([
			Vector2(-3.0, -4.0),
			Vector2(3.0, -4.0),
			Vector2(0.0, 0.0),
		])
		draw_colored_polygon(tail, bg_col)
		draw_line(Vector2(-3.0, -4.0), Vector2(0.0, 0.0), border_col, 1.0)
		draw_line(Vector2(3.0, -4.0), Vector2(0.0, 0.0), border_col, 1.0)

		# Teks balon obrolan
		var text_origin := Vector2(box_pos.x + pad_x, box_pos.y + pad_y + font.get_ascent(font_size) - 1.0)
		draw_string(font, text_origin, _active_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, txt_col)

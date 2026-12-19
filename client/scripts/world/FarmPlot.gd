extends Area2D

## Petak kebun interaktif 16x16 untuk Shared Farming (Tiket T-011 + Q-003 + Q-007).
## Dilengkapi alur tanah pixel-art, tahap pertumbuhan visual, efek kilau siap panen, & teks umpan balik melayang.

@export var grid_x: int = 0
@export var grid_y: int = 0
@export var default_seed_code: String = "turnip_seed"

@onready var soil_rect: ColorRect = $SoilRect
@onready var crop_rect: ColorRect = $CropRect

var status: String = "empty"
var crop_code: String = ""

var _border_rect: ColorRect = null
var _furrow_a: ColorRect = null
var _furrow_b: ColorRect = null
var _sparkle_dot: ColorRect = null
var _bob_time: float = 0.0


func _ready() -> void:
	GameState.farm_plot_updated.connect(_on_farm_plot_updated)
	_build_pixel_details()
	_update_visuals()


func _build_pixel_details() -> void:
	# Bingkai tanah lebih gelap agar petak kebun rapi & terpisah jelas di TileMap
	_border_rect = ColorRect.new()
	_border_rect.color = Color(0.27, 0.17, 0.09, 0.95)
	_border_rect.position = Vector2(-9, -9)
	_border_rect.size = Vector2(18, 18)
	_border_rect.z_index = -2
	add_child(_border_rect)

	# Alur bajakan tanah (2 garis horizontal halus)
	_furrow_a = ColorRect.new()
	_furrow_a.color = Color(0.32, 0.20, 0.11, 0.55)
	_furrow_a.position = Vector2(-6, -3)
	_furrow_a.size = Vector2(12, 1)
	add_child(_furrow_a)

	_furrow_b = ColorRect.new()
	_furrow_b.color = Color(0.32, 0.20, 0.11, 0.55)
	_furrow_b.position = Vector2(-6, 3)
	_furrow_b.size = Vector2(12, 1)
	add_child(_furrow_b)

	# Titik kilau saat tanaman siap panen
	_sparkle_dot = ColorRect.new()
	_sparkle_dot.color = Color(1.0, 0.98, 0.72, 1.0)
	_sparkle_dot.size = Vector2(2, 2)
	_sparkle_dot.position = Vector2(3, -6)
	_sparkle_dot.visible = false
	add_child(_sparkle_dot)


func _process(delta: float) -> void:
	if status == "ready" and crop_rect != null:
		_bob_time += delta * 4.5
		var pulse := sin(_bob_time)
		crop_rect.position.y = -5.0 + pulse * 1.1
		if _sparkle_dot != null:
			_sparkle_dot.visible = true
			_sparkle_dot.modulate.a = 0.45 + 0.55 * absf(pulse)
	elif _sparkle_dot != null and _sparkle_dot.visible:
		_sparkle_dot.visible = false


func get_prompt_text() -> String:
	match status:
		"empty":
			return "Tanam Bibit"
		"planted":
			return "Siram Tanaman"
		"growing":
			return "Sedang Tumbuh"
		"ready":
			return "Panen!"
		_:
			return "Kebun"


func interact(seed_code: String = "") -> void:
	if not GameState.is_ws_connected:
		# Mode offline uji lokal: simulasikan siklus kebun dengan feedback visual langsung
		var prev_status := status
		match status:
			"empty":
				status = "planted"
			"planted":
				status = "growing"
			"growing":
				status = "ready"
			"ready":
				status = "empty"
		_update_visuals()
		_emit_feedback(prev_status, status)
		return

	match status:
		"empty":
			var chosen := seed_code if not seed_code.is_empty() else default_seed_code
			NetworkManager.send_farm_plant(grid_x, grid_y, chosen)
			_emit_feedback("empty", "planted")
		"planted":
			NetworkManager.send_farm_water(grid_x, grid_y)
			_emit_feedback("planted", "growing")
		"ready":
			NetworkManager.send_farm_harvest(grid_x, grid_y)
			_emit_feedback("ready", "empty")
		_:
			MapVisualHelper.spawn_world_floating_text(get_parent(), position, "Menunggu panen...", Color(0.82, 0.94, 0.85))


func _emit_feedback(from_status: String, to_status: String) -> void:
	var host := get_parent()
	if host == null:
		return
	if from_status == "empty" and to_status == "planted":
		MapVisualHelper.spawn_world_floating_text(host, position, "Ditanam!", Color(0.75, 0.96, 0.52))
		MapVisualHelper.spawn_pixel_burst(host, position, Color(0.62, 0.88, 0.36), 5)
		if AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("interact")
	elif from_status == "planted" and to_status == "growing":
		MapVisualHelper.spawn_world_floating_text(host, position, "Disiram!", Color(0.48, 0.84, 1.0))
		MapVisualHelper.spawn_pixel_burst(host, position, Color(0.42, 0.80, 1.0), 6)
		if AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("water")
	elif from_status == "growing" and to_status == "ready":
		MapVisualHelper.spawn_world_floating_text(host, position, "Siap Panen!", Color(1.0, 0.90, 0.38))
		MapVisualHelper.spawn_pixel_burst(host, position, Color(1.0, 0.88, 0.35), 6)
	elif from_status == "ready" and to_status == "empty":
		MapVisualHelper.spawn_world_floating_text(host, position, "+1 Panen!", Color(1.0, 0.92, 0.42))
		MapVisualHelper.spawn_pixel_burst(host, position, Color(1.0, 0.88, 0.32), 8)
		if AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("harvest")


func apply_plot_data(data: Dictionary) -> void:
	var old_status := status
	status = str(data.get("status", "empty"))
	crop_code = str(data.get("crop_code", ""))
	_update_visuals()
	if old_status != status:
		_emit_feedback(old_status, status)


func _on_farm_plot_updated(plot_data: Dictionary) -> void:
	if int(plot_data.get("grid_x", -1)) == grid_x and int(plot_data.get("grid_y", -1)) == grid_y:
		apply_plot_data(plot_data)


func _update_visuals() -> void:
	match status:
		"empty":
			soil_rect.color = Color("#7a5230")
			crop_rect.visible = false
		"planted":
			soil_rect.color = Color("#7a5230")
			crop_rect.visible = true
			crop_rect.position = Vector2(-2, -2)
			crop_rect.size = Vector2(4, 4)
			crop_rect.color = Color("#9ccc65")
		"growing":
			soil_rect.color = Color("#4a3022")
			crop_rect.visible = true
			crop_rect.position = Vector2(-4, -4)
			crop_rect.size = Vector2(8, 7)
			crop_rect.color = Color("#43a047")
		"ready":
			soil_rect.color = Color("#4a3022")
			crop_rect.visible = true
			crop_rect.position = Vector2(-5, -5)
			crop_rect.size = Vector2(10, 9)
			crop_rect.color = Color("#ffca28")

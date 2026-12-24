extends Area2D

## Petak kebun interaktif 16x16 untuk Shared Farming (Tiket T-011 + Q-003 + Q-007).
## Dilengkapi alur tanah pixel-art, tahap pertumbuhan visual, efek kilau siap panen, & teks umpan balik melayang.

const OFFLINE_GROW_SECONDS: float = 15.0
const INTERACT_DEBOUNCE_SEC: float = 0.45
const ONLINE_LOCK_TIMEOUT_SEC: float = 2.5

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
var _ready_at_unix: float = 0.0
var _last_interact_unix: float = 0.0
var _online_lock_until: float = 0.0


func _ready() -> void:
	GameState.farm_plot_updated.connect(_on_farm_plot_updated)
	GameState.server_error_received.connect(_on_server_error)
	_build_pixel_details()
	_restore_offline_state()
	_update_visuals()


func _on_server_error(_code: String, _message: String) -> void:
	_online_lock_until = 0.0


func _plot_key() -> String:
	return "%d,%d" % [grid_x, grid_y]


func _restore_offline_state() -> void:
	if GameState.is_ws_connected:
		return
	var saved: Variant = GameState.offline_farm_plots.get(_plot_key(), null)
	if typeof(saved) == TYPE_DICTIONARY:
		status = str(saved.get("status", "empty"))
		crop_code = str(saved.get("crop_code", ""))
		_ready_at_unix = float(saved.get("ready_at_unix", 0.0))
		if status == "growing" and _ready_at_unix > 0.0 and Time.get_unix_time_from_system() >= _ready_at_unix:
			status = "ready"
			_save_offline_state()


func _save_offline_state() -> void:
	GameState.offline_farm_plots[_plot_key()] = {
		"status": status,
		"crop_code": crop_code,
		"ready_at_unix": _ready_at_unix,
	}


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
	if status == "growing" and _ready_at_unix > 0.0:
		if Time.get_unix_time_from_system() >= _ready_at_unix:
			status = "ready"
			if not GameState.is_ws_connected:
				_save_offline_state()
			_update_visuals()
			_emit_feedback("growing", "ready")

	if status == "ready" and crop_rect != null:
		_bob_time += delta * 4.5
		var pulse := sin(_bob_time)
		crop_rect.position.y = -5.0 + pulse * 1.1
		if _sparkle_dot != null:
			_sparkle_dot.visible = true
			_sparkle_dot.modulate.a = 0.45 + 0.55 * absf(pulse)
	elif _sparkle_dot != null and _sparkle_dot.visible:
		_sparkle_dot.visible = false


func _get_remaining_grow_seconds() -> float:
	if status != "growing" or _ready_at_unix <= 0.0:
		return 0.0
	return maxf(0.0, _ready_at_unix - Time.get_unix_time_from_system())


func get_prompt_text() -> String:
	match status:
		"empty":
			return "Tanam Bibit"
		"planted":
			return "Siram Tanaman"
		"growing":
			var rem := _get_remaining_grow_seconds()
			if rem > 0.0:
				return "Tumbuh (%dd)" % int(ceil(rem))
			return "Sedang Tumbuh"
		"ready":
			return "Panen!"
		_:
			return "Kebun"


func interact(seed_code: String = "") -> void:
	var now_unix := Time.get_unix_time_from_system()
	if (now_unix - _last_interact_unix) < INTERACT_DEBOUNCE_SEC:
		return
	_last_interact_unix = now_unix

	if not GameState.is_ws_connected:
		# B-006 + I-005: Mode offline menegakkan timer pertumbuhan (dipercepat farm_level) & hasil panen masuk tas
		var prev_status := status
		match status:
			"empty":
				status = "planted"
				crop_code = seed_code if not seed_code.is_empty() else default_seed_code
				_ready_at_unix = 0.0
			"planted":
				status = "growing"
				var speed_mult := maxf(1.0, GameState.get_farm_growth_speed_mult())
				_ready_at_unix = now_unix + (OFFLINE_GROW_SECONDS / speed_mult)
			"growing":
				var rem := _get_remaining_grow_seconds()
				if rem > 0.0:
					MapVisualHelper.spawn_world_floating_text(
						get_parent(),
						position,
						"Tumbuh %dd lagi" % int(ceil(rem)),
						Color(0.82, 0.94, 0.85)
					)
					return
				status = "ready"
			"ready":
				var f_lvl := GameState.get_farm_level()
				var bonus_y := int(GameState.FARM_LEVELS.get(f_lvl, GameState.FARM_LEVELS[1]).get("bonus_yield", 0))
				var total_qty := 1 + bonus_y
				GameState.offline_ranch_bag["turnip"] = int(GameState.offline_ranch_bag.get("turnip", 0)) + total_qty
				status = "empty"
				crop_code = ""
				_ready_at_unix = 0.0
		_save_offline_state()
		_update_visuals()
		_emit_feedback(prev_status, status)
		return

	if now_unix < _online_lock_until:
		return

	match status:
		"empty":
			var chosen := seed_code if not seed_code.is_empty() else default_seed_code
			_online_lock_until = now_unix + ONLINE_LOCK_TIMEOUT_SEC
			NetworkManager.send_farm_plant(grid_x, grid_y, chosen)
		"planted":
			_online_lock_until = now_unix + ONLINE_LOCK_TIMEOUT_SEC
			NetworkManager.send_farm_water(grid_x, grid_y)
		"ready":
			_online_lock_until = now_unix + ONLINE_LOCK_TIMEOUT_SEC
			NetworkManager.send_farm_harvest(grid_x, grid_y)
		_:
			var rem := _get_remaining_grow_seconds()
			var wait_txt := "Tumbuh %dd lagi" % int(ceil(rem)) if rem > 0.0 else "Menunggu panen..."
			MapVisualHelper.spawn_world_floating_text(get_parent(), position, wait_txt, Color(0.82, 0.94, 0.85))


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


func _parse_ready_at_iso(iso_val: Variant) -> float:
	if iso_val == null:
		return 0.0
	var cleaned := str(iso_val).strip_edges()
	if cleaned.is_empty():
		return 0.0
	if cleaned.ends_with("Z"):
		cleaned = cleaned.substr(0, cleaned.length() - 1)
	var plus_idx := cleaned.find("+")
	if plus_idx > 10:
		cleaned = cleaned.substr(0, plus_idx)
	var dot_idx := cleaned.find(".")
	if dot_idx > 10:
		cleaned = cleaned.substr(0, dot_idx)
	return float(Time.get_unix_time_from_datetime_string(cleaned))


func apply_plot_data(data: Dictionary, silent: bool = false) -> void:
	_online_lock_until = 0.0
	var old_status := status
	status = str(data.get("status", "empty"))
	crop_code = str(data.get("crop_code", ""))
	_ready_at_unix = _parse_ready_at_iso(data.get("ready_at", null))
	_update_visuals()
	if not silent and old_status != status:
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

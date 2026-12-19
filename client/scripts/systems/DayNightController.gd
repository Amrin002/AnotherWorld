class_name DayNightController
extends CanvasModulate

## Pengontrol pencahayaan Siang/Sore/Malam, Cuaca Hujan, & Atmosfer Wilayah (Tiket T-020 + Q-008).

const PHASE_COLORS: Dictionary = {
	"morning": Color(1.0, 0.96, 0.88, 1.0),
	"day": Color(1.0, 1.0, 1.0, 1.0),
	"evening": Color(0.92, 0.76, 0.62, 1.0),
	"night": Color(0.56, 0.62, 0.82, 1.0),
}

@export var region_mode: String = "outdoor"  # "outdoor" | "indoor" | "dungeon"
@export var region_tint: Color = Color.WHITE

var _rain_layer: CanvasLayer = null
var _rain_node: _RainOverlay = null
var _color_tween: Tween = null


static func attach_to_region(
	parent: Node,
	mode: String = "outdoor",
	tint: Color = Color.WHITE
) -> DayNightController:
	if parent == null:
		return null
	var existing := parent.get_node_or_null("DayNightController")
	if existing is DayNightController:
		return existing
	var ctrl := DayNightController.new()
	ctrl.name = "DayNightController"
	ctrl.region_mode = mode
	ctrl.region_tint = tint
	parent.add_child(ctrl)
	return ctrl


func _ready() -> void:
	if region_mode == "outdoor":
		GameState.world_joined.connect(_on_world_joined)
		if not GameState.world_clock.is_empty():
			apply_clock(GameState.world_clock, false)
		else:
			color = region_tint
	elif region_mode == "indoor":
		color = Color(1.0, 0.96, 0.90, 1.0) * region_tint
	else:
		color = Color(0.86, 0.82, 0.94, 1.0) * region_tint


func set_dungeon_boss_atmosphere(is_boss: bool) -> void:
	if region_mode != "dungeon":
		return
	var target := Color(0.88, 0.72, 0.80, 1.0) if is_boss else Color(0.86, 0.82, 0.94, 1.0)
	_tween_to_color(target * region_tint, 0.6)


func _on_world_joined(payload: Dictionary) -> void:
	apply_clock(payload.get("world_clock", {}), true)


func apply_clock(clock: Dictionary, smooth: bool = true) -> void:
	if region_mode != "outdoor":
		return
	var phase: String = str(clock.get("phase", "day"))
	var weather: String = str(clock.get("weather", "sunny"))
	var target_color: Color = PHASE_COLORS.get(phase, Color.WHITE) * region_tint
	if weather == "rain":
		target_color = target_color.darkened(0.12)

	if smooth:
		_tween_to_color(target_color, 1.1)
	else:
		color = target_color

	_set_rain_active(weather == "rain")


func _tween_to_color(target_color: Color, duration: float) -> void:
	if _color_tween != null and _color_tween.is_valid():
		_color_tween.kill()
	_color_tween = create_tween()
	_color_tween.tween_property(self, "color", target_color, duration).set_trans(Tween.TRANS_SINE)


func _set_rain_active(active: bool) -> void:
	if active:
		if _rain_layer == null:
			_rain_layer = CanvasLayer.new()
			_rain_layer.name = "WeatherRainLayer"
			_rain_layer.layer = 2
			add_child(_rain_layer)

			_rain_node = _RainOverlay.new()
			_rain_node.name = "RainOverlay"
			_rain_layer.add_child(_rain_node)
		_rain_layer.visible = true
	elif _rain_layer != null:
		_rain_layer.visible = false


class _RainOverlay extends Node2D:
	var _drops: Array[Vector2] = []

	func _ready() -> void:
		for _i in range(42):
			_drops.append(Vector2(randf_range(0.0, 480.0), randf_range(0.0, 270.0)))

	func _process(delta: float) -> void:
		for i in range(_drops.size()):
			var p := _drops[i]
			p.x -= 48.0 * delta
			p.y += 220.0 * delta
			if p.y > 276.0 or p.x < -8.0:
				p.x = randf_range(0.0, 500.0)
				p.y = randf_range(-20.0, -2.0)
			_drops[i] = p
		queue_redraw()

	func _draw() -> void:
		var rain_col := Color(0.68, 0.84, 1.0, 0.42)
		for p in _drops:
			draw_line(p, p + Vector2(-2.5, 9.0), rain_col, 1.0)

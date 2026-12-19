extends CanvasModulate

## Pengontrol pencahayaan Siang/Sore/Malam & Cuaca berdasarkan World Clock server (Tiket T-020).

const PHASE_COLORS: Dictionary = {
	"morning": Color(1.0, 0.96, 0.88, 1.0),
	"day": Color(1.0, 1.0, 1.0, 1.0),
	"evening": Color(0.92, 0.72, 0.58, 1.0),
	"night": Color(0.45, 0.50, 0.72, 1.0),
}


func _ready() -> void:
	GameState.world_joined.connect(_on_world_joined)
	if not GameState.world_clock.is_empty():
		apply_clock(GameState.world_clock)


func _on_world_joined(payload: Dictionary) -> void:
	apply_clock(payload.get("world_clock", {}))


func apply_clock(clock: Dictionary) -> void:
	var phase: String = str(clock.get("phase", "day"))
	var weather: String = str(clock.get("weather", "sunny"))
	var target_color: Color = PHASE_COLORS.get(phase, Color.WHITE)
	if weather == "rain":
		target_color = target_color.darkened(0.15)
	color = target_color

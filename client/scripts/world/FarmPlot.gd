extends Area2D

## Petak kebun interaktif 16x16 untuk Shared Farming (Tiket T-011).
## Status visual: empty (cokelat kering) | planted (bibit) | growing (basah) | ready (siap panen emas).

@export var grid_x: int = 0
@export var grid_y: int = 0
@export var default_seed_code: String = "turnip_seed"

@onready var soil_rect: ColorRect = $SoilRect
@onready var crop_rect: ColorRect = $CropRect

var status: String = "empty"
var crop_code: String = ""


func _ready() -> void:
	GameState.farm_plot_updated.connect(_on_farm_plot_updated)
	_update_visuals()


func interact(seed_code: String = "") -> void:
	match status:
		"empty":
			var chosen := seed_code if not seed_code.is_empty() else default_seed_code
			NetworkManager.send_farm_plant(grid_x, grid_y, chosen)
		"planted":
			NetworkManager.send_farm_water(grid_x, grid_y)
		"ready":
			NetworkManager.send_farm_harvest(grid_x, grid_y)
		_:
			pass


func apply_plot_data(data: Dictionary) -> void:
	status = str(data.get("status", "empty"))
	crop_code = str(data.get("crop_code", ""))
	_update_visuals()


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
			crop_rect.color = Color("#8bc34a")
		"growing":
			soil_rect.color = Color("#4e342e")
			crop_rect.visible = true
			crop_rect.color = Color("#4caf50")
		"ready":
			soil_rect.color = Color("#4e342e")
			crop_rect.visible = true
			crop_rect.color = Color("#ffd54f")

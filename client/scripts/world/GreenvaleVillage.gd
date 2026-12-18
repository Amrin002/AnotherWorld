extends Node2D

## Peta Uji Greenvale Village untuk Prototype (Tiket T-005).
## Menampilkan Rumah Bersama, Kebun Bersama (grid 6x3), jalur desa, serta batas tabrakan.

const MAP_WIDTH: int = 640
const MAP_HEIGHT: int = 400

@onready var ground_layer: Node2D = $GroundLayer
@onready var farm_layer: Node2D = $FarmLayer
@onready var player: CharacterBody2D = $YSortEntities/Player
@onready var coord_label: Label = $HUD/MarginContainer/VBoxContainer/CoordLabel


func _ready() -> void:
	_build_ground_tiles()
	_build_farm_grid()
	if player != null and player.has_method("set_camera_limits"):
		player.set_camera_limits(0, 0, MAP_WIDTH, MAP_HEIGHT)


func _process(_delta: float) -> void:
	if player != null and coord_label != null:
		coord_label.text = "Posisi: (%.0f, %.0f) | Arah: %s" % [
			player.global_position.x,
			player.global_position.y,
			player.facing
		]


func _build_ground_tiles() -> void:
	var grass_tex := PixelArtFactory.create_grass_tile()
	var grass_rect := TextureRect.new()
	grass_rect.texture = grass_tex
	grass_rect.stretch_mode = TextureRect.STRETCH_TILE
	grass_rect.size = Vector2(MAP_WIDTH, MAP_HEIGHT)
	grass_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground_layer.add_child(grass_rect)

	# Jalan tanah hangat dari depan Rumah Bersama menuju Kebun & gerbang timur
	var path_h := ColorRect.new()
	path_h.color = Color("#c8a878")
	path_h.position = Vector2(110, 176)
	path_h.size = Vector2(460, 32)
	ground_layer.add_child(path_h)

	var path_v := ColorRect.new()
	path_v.color = Color("#c8a878")
	path_v.position = Vector2(160, 118)
	path_v.size = Vector2(32, 80)
	ground_layer.add_child(path_v)


func _build_farm_grid() -> void:
	# Grid 6x3 petak lahan tani bersama (siap disambungkan ke farm_plots di Fase 5)
	var soil_tex := PixelArtFactory.create_farm_soil_tile()
	var origin := Vector2(310, 232)
	var tile_size := 20

	for gy in range(3):
		for gx in range(6):
			var plot := Sprite2D.new()
			plot.texture = soil_tex
			plot.centered = false
			plot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			plot.position = origin + Vector2(gx * tile_size, gy * tile_size)
			farm_layer.add_child(plot)

extends Node2D

## Peta Whispering Forest (Tiket T-016): area petualangan pertama di timur Greenvale Village.

@onready var back_button: Button = $CanvasLayer/HUD/TopBar/BackToVillageButton
@onready var dungeon_button: Button = $CanvasLayer/HUD/TopBar/EnterDungeonButton
@onready var region_label: Label = $CanvasLayer/HUD/TopBar/RegionLabel
@onready var remote_player: Node2D = $RemotePlayer


func _ready() -> void:
	back_button.pressed.connect(_on_back_to_village)
	dungeon_button.pressed.connect(_on_enter_dungeon)
	GameState.partner_moved.connect(_on_partner_updated)
	GameState.partner_connected.connect(_on_partner_updated)
	GameState.partner_disconnected.connect(_on_partner_disconnected)

	NetworkManager.send_ws_event(
		"change_region",
		{"region": "whispering_forest", "spawn_x": 64.0, "spawn_y": 135.0}
	)
	_sync_remote_visibility()
	_decorate_forest()


func _decorate_forest() -> void:
	var props := [
		{"path": "res://assets/sprites/custom/environment/tree_pine.png", "pos": Vector2(46, 56), "scale": 0.16},
		{"path": "res://assets/sprites/custom/environment/tree_oak.png", "pos": Vector2(150, 52), "scale": 0.15},
		{"path": "res://assets/sprites/custom/environment/tree_pine.png", "pos": Vector2(410, 62), "scale": 0.16},
		{"path": "res://assets/sprites/custom/environment/tree_oak.png", "pos": Vector2(430, 215), "scale": 0.15},
		{"path": "res://assets/sprites/custom/environment/fallen_log.png", "pos": Vector2(165, 205), "scale": 0.16},
		{"path": "res://assets/sprites/custom/environment/rock_mossy.png", "pos": Vector2(280, 75), "scale": 0.15},
		{"path": "res://assets/sprites/custom/environment/bush.png", "pos": Vector2(95, 225), "scale": 0.15},
	]
	for p in props:
		var spr := Sprite2D.new()
		spr.texture = load(p["path"])
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var s: float = float(p["scale"])
		spr.scale = Vector2(s, s)
		spr.position = p["pos"]
		add_child(spr)


func _sync_remote_visibility() -> void:
	var partner: Dictionary = GameState.partner_state
	var same_region: bool = bool(partner.get("online", false)) and str(partner.get("region", "")) == "whispering_forest"
	remote_player.visible = same_region


func _on_partner_updated(_data: Dictionary) -> void:
	_sync_remote_visibility()


func _on_partner_disconnected(_data: Dictionary) -> void:
	remote_player.visible = false


func _on_back_to_village() -> void:
	NetworkManager.send_ws_event(
		"change_region",
		{"region": "greenvale_village", "spawn_x": 380.0, "spawn_y": 135.0}
	)
	get_tree().change_scene_to_file("res://scenes/world/GreenvaleVillage.tscn")


func _on_enter_dungeon() -> void:
	NetworkManager.send_ws_event(
		"change_region",
		{"region": "ancient_depths", "spawn_x": 120.0, "spawn_y": 135.0}
	)
	get_tree().change_scene_to_file("res://scenes/world/AncientDepthsFloor.tscn")

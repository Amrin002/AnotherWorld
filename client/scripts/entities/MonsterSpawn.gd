extends Area2D

## Titik spawn monster berkeliaran di peta yang memicu `battle_start` saat disentuh pemain (Tiket T-016).

@export var monster_code: String = "forest_slime"
@export var display_name: String = "Forest Slime"
@export var body_color: Color = Color("#66bb6a")

@onready var sprite_rect: ColorRect = $SpriteRect
@onready var name_label: Label = $NameLabel

var _triggered: bool = false


func _ready() -> void:
	sprite_rect.color = body_color
	name_label.text = display_name
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if _triggered:
		return
	if body.is_in_group("local_player") or body.name == "Player":
		_triggered = true
		NetworkManager.send_battle_start([monster_code], "whispering_forest")
		get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")

extends Area2D

## Titik spawn monster berkeliaran di peta yang memicu `battle_start` saat disentuh pemain (Tiket T-016).

@export var monster_code: String = "forest_slime"
@export var display_name: String = "Forest Slime"
@export var body_color: Color = Color("#66bb6a")

@onready var sprite_rect: ColorRect = $SpriteRect
@onready var name_label: Label = $NameLabel

var _triggered: bool = false


const MONSTER_SPRITES: Dictionary = {
	"forest_slime": "res://assets/sprites/custom/mobs/green_slime.png",
	"shadow_wolf": "res://assets/sprites/custom/mobs/goblin_warrior.png",
	"cave_golem": "res://assets/sprites/custom/mobs/armored_minotaur.png",
	"ancient_guardian": "res://assets/sprites/custom/mobs/dark_minotaur.png",
}

func _ready() -> void:
	name_label.text = display_name
	var tex_path: String = str(MONSTER_SPRITES.get(monster_code, "res://assets/sprites/custom/mobs/green_slime.png"))
	if ResourceLoader.exists(tex_path):
		sprite_rect.visible = false
		var spr := Sprite2D.new()
		spr.texture = load(tex_path)
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.scale = Vector2(0.11, 0.11)
		add_child(spr)
	else:
		sprite_rect.color = body_color
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if _triggered:
		return
	if body.is_in_group("local_player") or body.name == "Player":
		_triggered = true
		NetworkManager.send_battle_start([monster_code], "whispering_forest")
		get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")

extends Area2D

## Titik spawn monster berkeliaran di peta yang memicu `battle_start` saat disentuh pemain (Tiket T-016 + Q-005).
## Dilengkapi bayangan kaki, animasi idle/lompat ringan, dan label nama ber-outline.

@export var monster_code: String = "forest_slime"
@export var display_name: String = "Forest Slime"
@export var body_color: Color = Color("#66bb6a")

@onready var sprite_rect: ColorRect = $SpriteRect
@onready var name_label: Label = $NameLabel

const MapVisualHelperScript := preload("res://scripts/systems/MapVisualHelper.gd")

const MONSTER_SPRITES: Dictionary = {
	"forest_slime": "res://assets/sprites/custom/mobs/green_slime.png",
	"shadow_wolf": "res://assets/sprites/custom/mobs/goblin_warrior.png",
	"cave_golem": "res://assets/sprites/custom/mobs/armored_minotaur.png",
	"ancient_guardian": "res://assets/sprites/custom/mobs/dark_minotaur.png",
}

var _triggered: bool = false


func _ready() -> void:
	name_label.text = display_name
	name_label.add_theme_font_size_override("font_size", 7)
	name_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.85))
	name_label.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.08))
	name_label.add_theme_constant_override("outline_size", 2)

	# Bayangan lembut di bawah monster
	var shadow := Polygon2D.new()
	shadow.color = Color(0.0, 0.0, 0.0, 0.30)
	var pts := PackedVector2Array()
	for i in range(10):
		var a := float(i) * TAU / 10.0
		pts.append(Vector2(cos(a) * 9.0, sin(a) * 3.5))
	shadow.polygon = pts
	shadow.position = Vector2(0, 8)
	shadow.z_index = -1
	add_child(shadow)

	var tex_path: String = str(MONSTER_SPRITES.get(monster_code, "res://assets/sprites/custom/mobs/green_slime.png"))
	if ResourceLoader.exists(tex_path):
		sprite_rect.visible = false
		var spr := Sprite2D.new()
		spr.texture = load(tex_path)
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var mob_scale := 0.095 if monster_code == "forest_slime" else (0.135 if monster_code == "cave_golem" else 0.105)
		spr.scale = Vector2(mob_scale, mob_scale)
		add_child(spr)
		# Animasi idle ringan (slime sedikit lebih memantul)
		var bob := 1.4 if monster_code == "forest_slime" else 0.9
		var spd := 3.6 if monster_code == "forest_slime" else 2.8
		MapVisualHelperScript.attach_idle_bob(spr, bob, 0.04, spd)
	else:
		sprite_rect.color = body_color
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if _triggered:
		return
	if body.is_in_group("local_player") or body.name == "Player":
		_triggered = true
		GameState.set_pending_battle_request([monster_code], "whispering_forest", null)
		NetworkManager.send_battle_start([monster_code], "whispering_forest")
		get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")

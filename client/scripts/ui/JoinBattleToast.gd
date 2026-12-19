extends PanelContainer

## Pop-up notifikasi 1C ("Rekan sedang bertarung — [Gabung Bantu]") (Tiket T-010).

@onready var message_label: Label = $Margin/HBox/MessageLabel
@onready var join_button: Button = $Margin/HBox/JoinButton
@onready var dismiss_button: Button = $Margin/HBox/DismissButton

var _waiting_for_battle_scene: bool = false


func _ready() -> void:
	visible = false
	join_button.pressed.connect(_on_join_pressed)
	dismiss_button.pressed.connect(_on_dismiss_pressed)
	GameState.partner_battle_invite.connect(_on_partner_battle_invite)
	GameState.battle_started.connect(_on_battle_started)


func _on_partner_battle_invite(invite_data: Dictionary) -> void:
	var partner_name: String = str(invite_data.get("initiator_name", "Rekan"))
	var boss_tag := " (BOSS!)" if bool(invite_data.get("is_boss", false)) else ""
	message_label.text = "%s sedang bertarung%s" % [partner_name, boss_tag]
	_waiting_for_battle_scene = false
	join_button.disabled = false
	visible = true
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("interact")


func _on_join_pressed() -> void:
	_waiting_for_battle_scene = true
	join_button.disabled = true
	NetworkManager.send_battle_join_assist()


func _on_battle_started(_battle_data: Dictionary) -> void:
	if _waiting_for_battle_scene:
		_waiting_for_battle_scene = false
		visible = false
		get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")


func _on_dismiss_pressed() -> void:
	visible = false

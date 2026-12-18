extends Control

## Layar Login & Register (Tiket T-006).
## Menyediakan tombol "Tes Map Offline" agar peta bisa tetap dicoba tanpa server menyala.

@onready var email_input: LineEdit = $CenterContainer/Panel/VBox/EmailInput
@onready var username_input: LineEdit = $CenterContainer/Panel/VBox/UsernameInput
@onready var password_input: LineEdit = $CenterContainer/Panel/VBox/PasswordInput
@onready var status_label: Label = $CenterContainer/Panel/VBox/StatusLabel
@onready var login_btn: Button = $CenterContainer/Panel/VBox/ButtonRow/LoginButton
@onready var register_btn: Button = $CenterContainer/Panel/VBox/ButtonRow/RegisterButton


func _ready() -> void:
	status_label.text = "Server: " + GameConfig.api_base_url


func _set_busy(busy: bool) -> void:
	login_btn.disabled = busy
	register_btn.disabled = busy


func _on_login_button_pressed() -> void:
	var email := email_input.text.strip_edges()
	var password := password_input.text
	if email.is_empty() or password.is_empty():
		status_label.text = "Isi email dan password terlebih dahulu."
		return

	_set_busy(true)
	status_label.text = "Masuk ke server..."
	var res := await NetworkManager.login(email, password)
	_set_busy(false)

	if res["ok"]:
		get_tree().change_scene_to_file("res://scenes/main/WorldLobbyScene.tscn")
	else:
		status_label.text = str(res["error_message"])


func _on_register_button_pressed() -> void:
	var email := email_input.text.strip_edges()
	var username := username_input.text.strip_edges()
	var password := password_input.text
	if email.is_empty() or username.is_empty() or password.length() < 8:
		status_label.text = "Isi email, username, & password (min. 8 karakter)."
		return

	_set_busy(true)
	status_label.text = "Mendaftarkan akun..."
	var res := await NetworkManager.register(email, username, password)
	_set_busy(false)

	if res["ok"]:
		get_tree().change_scene_to_file("res://scenes/main/WorldLobbyScene.tscn")
	else:
		status_label.text = str(res["error_message"])


func _on_offline_test_button_pressed() -> void:
	GameState.clear_session()
	get_tree().change_scene_to_file("res://scenes/world/GreenvaleVillage.tscn")

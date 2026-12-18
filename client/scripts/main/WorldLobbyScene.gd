extends Control

## Layar Lobby Dunia: Buat Dunia (Invite Code), Gabung Dunia, & Masuk ke Greenvale Village.

var _worlds: Array = []

@onready var header_label: Label = $Margin/VBox/HeaderLabel
@onready var world_name_input: LineEdit = $Margin/VBox/CreateRow/WorldNameInput
@onready var invite_input: LineEdit = $Margin/VBox/JoinRow/InviteCodeInput
@onready var char_name_input: LineEdit = $Margin/VBox/CharNameInput
@onready var world_list: ItemList = $Margin/VBox/WorldList
@onready var status_label: Label = $Margin/VBox/StatusLabel


func _ready() -> void:
	var username := str(GameState.account.get("username", "Petualang"))
	header_label.text = "Lobby Dunia — Halo, %s!" % username
	char_name_input.text = username
	await _refresh_worlds()


func _refresh_worlds() -> void:
	status_label.text = "Memuat daftar dunia..."
	var res := await NetworkManager.list_worlds()
	world_list.clear()
	_worlds = []

	if not res["ok"]:
		status_label.text = str(res["error_message"])
		return

	if typeof(res["data"]) == TYPE_ARRAY:
		_worlds = res["data"]
		for w in _worlds:
			var label := "%s | Kode: %s | Pemain: %d/2" % [
				str(w.get("name", "Dunia")),
				str(w.get("invite_code", "-")),
				int(w.get("member_count", 1)),
			]
			world_list.add_item(label)

	status_label.text = "Pilih dunia di atas lalu klik 'Masuk Dunia', atau buat/gabung dunia baru."


func _on_create_world_pressed() -> void:
	var w_name := world_name_input.text.strip_edges()
	if w_name.length() < 2:
		status_label.text = "Nama dunia minimal 2 karakter."
		return

	status_label.text = "Membuat dunia..."
	var res := await NetworkManager.create_world(w_name)
	if res["ok"]:
		var code := str(res["data"].get("invite_code", ""))
		world_name_input.text = ""
		await _refresh_worlds()
		status_label.text = "Dunia dibuat! Bagikan Invite Code ke rekanmu: " + code
	else:
		status_label.text = str(res["error_message"])


func _on_join_world_pressed() -> void:
	var code := invite_input.text.strip_edges().to_upper()
	if code.length() < 4:
		status_label.text = "Masukkan Invite Code (contoh: AW-7K9P)."
		return

	status_label.text = "Bergabung ke dunia..."
	var res := await NetworkManager.join_world(code)
	if res["ok"]:
		invite_input.text = ""
		await _refresh_worlds()
		status_label.text = "Berhasil bergabung! Pilih dunia lalu klik 'Masuk Dunia'."
	else:
		status_label.text = str(res["error_message"])


func _on_enter_world_pressed() -> void:
	var selected := world_list.get_selected_items()
	if selected.is_empty():
		status_label.text = "Klik salah satu dunia di daftar terlebih dahulu."
		return

	var world_data: Dictionary = _worlds[selected[0]]
	var world_id := str(world_data.get("world_id", ""))
	GameState.active_world = world_data

	# Jika belum punya karakter di dunia ini, buat otomatis dari input nama karakter
	if not bool(world_data.get("has_character", false)):
		var char_name := char_name_input.text.strip_edges()
		if char_name.length() < 2:
			status_label.text = "Isi nama karakter (min. 2 karakter)."
			return
		status_label.text = "Membuat karakter..."
		var c_res := await NetworkManager.create_character(world_id, char_name)
		if not c_res["ok"]:
			status_label.text = str(c_res["error_message"])
			return
		GameState.self_character = c_res["data"]
	else:
		status_label.text = "Memuat karakter..."
		var g_res := await NetworkManager.get_character(world_id)
		if g_res["ok"]:
			GameState.self_character = g_res["data"]

	# Buka koneksi WebSocket & pindah ke Greenvale Village
	NetworkManager.connect_to_world(world_id)
	get_tree().change_scene_to_file("res://scenes/world/GreenvaleVillage.tscn")

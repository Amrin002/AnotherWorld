extends Node

## Pengelola komunikasi REST API (HTTPRequest) dan Real-Time WebSocket (WebSocketPeer).
## Bekerja seragam di Windows PC, Web Browser, Android, dan iOS.

const PING_INTERVAL_SECONDS: float = 15.0
const RECONNECT_DELAY_SECONDS: float = 3.0
const MAX_RECONNECT_ATTEMPTS: int = 5

var _ws: WebSocketPeer = WebSocketPeer.new()
var _active_world_id: String = ""
var _ws_should_connect: bool = false
var _auth_sent: bool = false
var _was_open: bool = false
var _ping_timer: float = 0.0
var _reconnect_timer: float = 0.0
var _reconnect_attempts: int = 0


# ==============================================================================
# REST API (HTTP/HTTPS)
# ==============================================================================

func request_json(
	method: int,
	path: String,
	body: Dictionary = {},
	auth_required: bool = true
) -> Dictionary:
	var http := HTTPRequest.new()
	add_child(http)

	var url := GameConfig.api_base_url + path
	var headers := PackedStringArray(["Content-Type: application/json"])
	if auth_required and not GameState.jwt_token.is_empty():
		headers.append("Authorization: Bearer " + GameState.jwt_token)

	var body_text := "" if method == HTTPClient.METHOD_GET else JSON.stringify(body)
	var err := http.request(url, headers, method, body_text)
	if err != OK:
		http.queue_free()
		return {"ok": false, "status": 0, "data": {}, "error_message": "Gagal menghubungi server."}

	var response: Array = await http.request_completed
	http.queue_free()

	var result_code: int = response[0]
	var status_code: int = response[1]
	var raw_bytes: PackedByteArray = response[3]

	if result_code != HTTPRequest.RESULT_SUCCESS:
		return {
			"ok": false,
			"status": 0,
			"data": {},
			"error_message": "Tidak bisa terhubung ke server (%s)." % GameConfig.api_base_url,
		}

	var text := raw_bytes.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text) if not text.is_empty() else {}
	if parsed == null:
		parsed = {}

	if status_code >= 200 and status_code < 300:
		return {"ok": true, "status": status_code, "data": parsed, "error_message": ""}

	var err_msg := "Permintaan ditolak server (HTTP %d)." % status_code
	if typeof(parsed) == TYPE_DICTIONARY and parsed.has("error"):
		err_msg = str(parsed["error"].get("message", err_msg))
	elif typeof(parsed) == TYPE_DICTIONARY and parsed.has("detail"):
		err_msg = str(parsed["detail"])

	return {"ok": false, "status": status_code, "data": parsed, "error_message": err_msg}


func register(email: String, username: String, password: String) -> Dictionary:
	var res := await request_json(
		HTTPClient.METHOD_POST,
		"/auth/register",
		{"email": email, "username": username, "password": password},
		false
	)
	if res["ok"]:
		GameState.jwt_token = str(res["data"].get("access_token", ""))
		GameState.account = res["data"].get("account", {})
	return res


func login(email: String, password: String) -> Dictionary:
	var res := await request_json(
		HTTPClient.METHOD_POST,
		"/auth/login",
		{"email": email, "password": password},
		false
	)
	if res["ok"]:
		GameState.jwt_token = str(res["data"].get("access_token", ""))
		GameState.account = res["data"].get("account", {})
	return res


func create_world(world_name: String) -> Dictionary:
	return await request_json(HTTPClient.METHOD_POST, "/worlds", {"name": world_name}, true)


func join_world(invite_code: String) -> Dictionary:
	return await request_json(HTTPClient.METHOD_POST, "/worlds/join", {"invite_code": invite_code}, true)


func list_worlds() -> Dictionary:
	return await request_json(HTTPClient.METHOD_GET, "/worlds", {}, true)


func create_character(world_id: String, char_name: String) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_POST,
		"/worlds/%s/character" % world_id,
		{"name": char_name},
		true
	)


func get_character(world_id: String) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_GET,
		"/worlds/%s/character" % world_id,
		{},
		true
	)


func allocate_stats(world_id: String, allocation: Dictionary) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_POST,
		"/worlds/%s/character/allocate-stats" % world_id,
		allocation,
		true
	)


func update_customization(world_id: String, customization: Dictionary) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_PATCH,
		"/worlds/%s/character/customization" % world_id,
		customization,
		true
	)


func get_master_config() -> Dictionary:
	return await request_json(HTTPClient.METHOD_GET, "/config/master", {}, false)


func get_storage(world_id: String) -> Dictionary:
	return await request_json(HTTPClient.METHOD_GET, "/worlds/%s/storage" % world_id, {}, true)


func transfer_storage(world_id: String, direction: String, item_code: String, quantity: int) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_POST,
		"/worlds/%s/storage/transfer" % world_id,
		{"direction": direction, "item_code": item_code, "quantity": quantity},
		true
	)


func equip_item(world_id: String, slot: String, item_code: Variant) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_POST,
		"/worlds/%s/character/equip" % world_id,
		{"slot": slot, "item_code": item_code},
		true
	)


func get_shop_catalog(world_id: String) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_GET,
		"/worlds/%s/shop/catalog" % world_id,
		{},
		true
	)


func shop_buy(world_id: String, item_code: String, quantity: int = 1, use_household_gold: bool = false) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_POST,
		"/worlds/%s/shop/buy" % world_id,
		{"item_code": item_code, "quantity": quantity, "use_household_gold": use_household_gold},
		true
	)


func shop_sell(world_id: String, item_code: String, quantity: int = 1) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_POST,
		"/worlds/%s/shop/sell" % world_id,
		{"item_code": item_code, "quantity": quantity},
		true
	)


func economy_donate(world_id: String, amount: int) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_POST,
		"/worlds/%s/economy/donate" % world_id,
		{"amount": amount},
		true
	)


func harvest_resource(world_id: String, region: String, node_key: String, resource_code: String) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_POST,
		"/worlds/%s/resources/harvest" % world_id,
		{"region": region, "node_key": node_key, "resource_code": resource_code},
		true
	)


func get_recipes(world_id: String) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_GET,
		"/worlds/%s/recipes" % world_id,
		{},
		true
	)


func craft_recipe(world_id: String, recipe_code: String) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_POST,
		"/worlds/%s/craft" % world_id,
		{"recipe_code": recipe_code},
		true
	)


func get_dungeon_progress(world_id: String) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_GET,
		"/worlds/%s/dungeon/progress" % world_id,
		{},
		true
	)


func clear_dungeon_floor(world_id: String, cleared_floor: int) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_POST,
		"/worlds/%s/dungeon/clear-floor" % world_id,
		{"cleared_floor": cleared_floor},
		true
	)


func get_animals(world_id: String) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_GET,
		"/worlds/%s/animals" % world_id,
		{},
		true
	)


func buy_animal(world_id: String, species: String, animal_name: String = "") -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_POST,
		"/worlds/%s/animals/buy" % world_id,
		{"species": species, "name": animal_name},
		true
	)


func feed_animal(world_id: String, animal_id: String) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_POST,
		"/worlds/%s/animals/%s/feed" % [world_id, animal_id],
		{},
		true
	)


func collect_animal(world_id: String, animal_id: String) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_POST,
		"/worlds/%s/animals/%s/collect" % [world_id, animal_id],
		{},
		true
	)


func get_housing_status(world_id: String) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_GET,
		"/worlds/%s/housing/status" % world_id,
		{},
		true
	)


func upgrade_housing(world_id: String, target: String) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_POST,
		"/worlds/%s/housing/upgrade" % world_id,
		{"target": target},
		true
	)


func get_quests_catalog(world_id: String) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_GET,
		"/worlds/%s/quests/catalog" % world_id,
		{},
		true
	)


func start_quest(world_id: String, quest_code: String) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_POST,
		"/worlds/%s/quests/start" % world_id,
		{"quest_code": quest_code},
		true
	)


func complete_quest(world_id: String, quest_code: String) -> Dictionary:
	return await request_json(
		HTTPClient.METHOD_POST,
		"/worlds/%s/quests/complete" % world_id,
		{"quest_code": quest_code},
		true
	)


# ==============================================================================
# REAL-TIME WEBSOCKET
# ==============================================================================

func connect_to_world(world_id: String) -> void:
	disconnect_world()
	_active_world_id = world_id
	_ws_should_connect = true
	_reconnect_attempts = 0
	_open_socket()


func disconnect_world() -> void:
	_ws_should_connect = false
	_active_world_id = ""
	_auth_sent = false
	_was_open = false
	GameState.is_ws_connected = false
	if _ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_ws.close()


func send_ws_event(event_type: String, payload: Dictionary = {}) -> void:
	if _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var envelope := {"type": event_type, "payload": payload}
	_ws.send_text(JSON.stringify(envelope))


func send_player_move(pos: Vector2, facing: String, is_moving: bool) -> void:
	if not GameState.is_ws_connected:
		return
	send_ws_event("player_move", {
		"x": snappedf(pos.x, 0.1),
		"y": snappedf(pos.y, 0.1),
		"facing": facing,
		"is_moving": is_moving,
	})


func send_battle_start(monster_codes: Array, region: String = "whispering_forest", floor: Variant = null) -> void:
	var payload := {"monster_codes": monster_codes, "region": region}
	if floor != null:
		payload["floor"] = int(floor)
	send_ws_event("battle_start", payload)


func send_battle_join_assist() -> void:
	send_ws_event("battle_join_assist", {})


func send_battle_action(action: String, target_id: String = "", item_code: String = "") -> void:
	var payload := {"action": action}
	if not target_id.is_empty():
		payload["target_id"] = target_id
	if not item_code.is_empty():
		payload["item_code"] = item_code
	send_ws_event("battle_action", payload)


func send_farm_plant(grid_x: int, grid_y: int, seed_item_code: String) -> void:
	send_ws_event("farm_plant", {"grid_x": grid_x, "grid_y": grid_y, "seed_item_code": seed_item_code})


func send_farm_water(grid_x: int, grid_y: int) -> void:
	send_ws_event("farm_water", {"grid_x": grid_x, "grid_y": grid_y})


func send_farm_harvest(grid_x: int, grid_y: int) -> void:
	send_ws_event("farm_harvest", {"grid_x": grid_x, "grid_y": grid_y})


func send_request_mobs_sync(region: String, floor_num: int = 0) -> void:
	if not GameState.is_ws_connected:
		return
	send_ws_event("request_mobs_sync", {"region": region, "floor": floor_num})


func send_player_attack(
	region: String,
	floor_num: int,
	facing: String,
	pos: Vector2,
	target_mob_ids: Array,
	mob_positions: Dictionary = {}
) -> void:
	if not GameState.is_ws_connected:
		return
	send_ws_event("player_attack", {
		"region": region,
		"floor": floor_num,
		"facing": facing,
		"x": snappedf(pos.x, 0.1),
		"y": snappedf(pos.y, 0.1),
		"target_mob_ids": target_mob_ids,
		"mob_positions": mob_positions,
	})


func send_player_skill(
	region: String,
	floor_num: int,
	skill_code: String,
	facing: String,
	pos: Vector2,
	target_mob_ids: Array = [],
	mob_positions: Dictionary = {},
	impact_only: bool = false
) -> void:
	if not GameState.is_ws_connected or skill_code.is_empty():
		return
	send_ws_event("player_skill", {
		"region": region,
		"floor": floor_num,
		"skill_code": skill_code,
		"facing": facing,
		"x": snappedf(pos.x, 0.1),
		"y": snappedf(pos.y, 0.1),
		"target_mob_ids": target_mob_ids,
		"mob_positions": mob_positions,
		"impact_only": impact_only,
	})


func send_player_damaged(region: String, mob_id: String) -> void:
	if not GameState.is_ws_connected or mob_id.is_empty():
		return
	send_ws_event("player_damaged", {"region": region, "mob_id": mob_id})


func send_quick_use_item(item_code: String) -> void:
	if not GameState.is_ws_connected or item_code.is_empty():
		return
	send_ws_event("quick_use_item", {"item_code": item_code})


func send_player_revive() -> void:
	if not GameState.is_ws_connected:
		return
	send_ws_event("player_revive", {})


func send_boss_assist_teleport() -> void:
	if not GameState.is_ws_connected:
		return
	send_ws_event("boss_assist_teleport", {})


func _open_socket() -> void:
	_ws = WebSocketPeer.new()
	_auth_sent = false
	_was_open = false
	var url := "%s/worlds/%s" % [GameConfig.ws_base_url, _active_world_id]
	var err := _ws.connect_to_url(url)
	if err != OK:
		GameState.ws_status_changed.emit(false, "Gagal membuka WebSocket...")
	else:
		GameState.ws_status_changed.emit(false, "Menghubungkan ke dunia...")


func _process(delta: float) -> void:
	if not _ws_should_connect:
		return

	_ws.poll()
	var state := _ws.get_ready_state()

	if state == WebSocketPeer.STATE_OPEN:
		if not _auth_sent:
			_auth_sent = true
			_was_open = true
			_reconnect_attempts = 0
			_ping_timer = 0.0
			# Kirim token JWT lewat pesan pertama "auth" sesuai API_SPEC.md
			send_ws_event("auth", {"token": GameState.jwt_token})

		while _ws.get_available_packet_count() > 0:
			var raw := _ws.get_packet().get_string_from_utf8()
			_handle_ws_message(raw)

		_ping_timer += delta
		if _ping_timer >= PING_INTERVAL_SECONDS:
			_ping_timer = 0.0
			send_ws_event("ping", {})

	elif state == WebSocketPeer.STATE_CLOSED:
		if _was_open or GameState.is_ws_connected:
			_was_open = false
			GameState.is_ws_connected = false
			GameState.ws_status_changed.emit(false, "Terputus. Menghubungkan ulang...")

		if _reconnect_attempts < MAX_RECONNECT_ATTEMPTS:
			_reconnect_timer += delta
			if _reconnect_timer >= RECONNECT_DELAY_SECONDS:
				_reconnect_timer = 0.0
				_reconnect_attempts += 1
				GameState.ws_status_changed.emit(
					false,
					"Menghubungkan ulang (%d/%d)..." % [_reconnect_attempts, MAX_RECONNECT_ATTEMPTS]
				)
				_open_socket()


func _handle_ws_message(raw_text: String) -> void:
	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return

	var msg_type := str(parsed.get("type", ""))
	var payload: Dictionary = parsed.get("payload", {})

	match msg_type:
		"world_joined":
			GameState.is_ws_connected = true
			GameState.ws_status_changed.emit(true, "Terhubung")
			GameState.apply_world_joined(payload)
		"partner_connected":
			GameState.apply_partner_connected(payload)
		"partner_disconnected":
			GameState.apply_partner_disconnected(payload)
		"player_moved":
			GameState.apply_partner_moved(payload)
		"partner_region_changed":
			GameState.apply_partner_region_changed(payload)
		"region_changed":
			var self_cid := str(GameState.self_character.get("character_id", GameState.self_character.get("id", "")))
			var changed_cid := str(payload.get("character_id", ""))
			if not changed_cid.is_empty() and changed_cid != self_cid:
				GameState.apply_partner_region_changed(payload)
		"battle_started":
			GameState.apply_battle_started(payload)
		"partner_battle_invite":
			GameState.apply_partner_battle_invite(payload)
		"battle_turn_resolved":
			GameState.apply_battle_turn_resolved(payload)
		"battle_ended":
			GameState.apply_battle_ended(payload)
		"farm_plot_updated":
			GameState.apply_farm_plot_updated(payload)
		"world_mobs_sync":
			GameState.apply_world_mobs_sync(payload)
		"partner_attacked":
			GameState.apply_partner_attacked(payload)
		"partner_skill_used":
			GameState.apply_partner_skill_used(payload)
		"player_healed":
			GameState.apply_player_healed_sync(payload)
		"player_vitals_synced":
			GameState.apply_player_vitals_synced(payload)
		"mob_damaged":
			GameState.apply_mob_damaged(payload)
		"mob_killed":
			GameState.apply_mob_killed(payload)
		"player_damaged":
			GameState.apply_player_damaged_sync(payload)
		"player_respawned":
			GameState.apply_player_respawned_sync(payload)
		"quick_item_used":
			GameState.apply_quick_item_used_sync(payload)
		"player_revived":
			GameState.apply_player_revived_sync(payload)
		"boss_assist_invite":
			GameState.apply_boss_assist_invite(payload)
		"boss_assist_teleported":
			GameState.apply_boss_assist_teleported(payload)
		"animals_updated":
			GameState.apply_animals_updated(payload)
		"housing_updated":
			GameState.apply_housing_updated(payload)
		"partner_appearance_updated":
			GameState.apply_partner_appearance_updated(payload)
		"economy_updated":
			GameState.apply_economy_updated(payload)
		"shared_storage_updated":
			GameState.apply_shared_storage_updated(payload)
		"quests_updated":
			GameState.apply_quests_updated(payload)
		"pong":
			pass
		"action_error":
			var code := str(payload.get("code", "ERROR"))
			var message := str(payload.get("message", "Terjadi kesalahan di server."))
			GameState.server_error_received.emit(code, message)

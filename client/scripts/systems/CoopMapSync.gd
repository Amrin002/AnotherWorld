class_name CoopMapSync
extends Node

## Utilitas sinkronisasi Co-op 2 Pemain seragam di semua wilayah (Tiket Q-010 + AC-004):
## - Mengirim pergerakan Player lokal ke server (moved_network_tick -> send_player_move)
## - Menampilkan/menyembunyikan RemotePlayer + animasi tebasan pedang & status Downed/Revive (5A)
## - Merekonsiliasi HP & kematian ActionEnemy dari server Hybrid Authoritative (AC-004)
## - Memasang JoinBattleToast (aturan 1C "Teleport Bantu" Boss / legacy "Gabung Bantu") di HUD

const REMOTE_PLAYER_SCENE: PackedScene = preload("res://scenes/entities/RemotePlayer.tscn")
const JOIN_TOAST_SCENE: PackedScene = preload("res://scenes/ui/JoinBattleToast.tscn")

var region_code: String = ""
var _world_root: Node2D = null
var _remote_player: Node2D = null


static func attach(
	world_root: Node2D,
	hud_root: Node,
	local_player: CharacterBody2D,
	region: String,
	existing_remote: Node2D = null
) -> CoopMapSync:
	GameState.current_region = region
	var sync := CoopMapSync.new()
	sync.name = "CoopMapSync"
	sync.region_code = region
	sync._world_root = world_root
	sync._remote_player = existing_remote
	world_root.add_child(sync)

	if local_player != null and local_player.has_signal("moved_network_tick"):
		if not local_player.moved_network_tick.is_connected(sync._on_local_player_moved):
			local_player.moved_network_tick.connect(sync._on_local_player_moved)

	if hud_root != null and hud_root.get_node_or_null("JoinBattleToast") == null:
		var toast: Control = JOIN_TOAST_SCENE.instantiate()
		toast.name = "JoinBattleToast"
		hud_root.add_child(toast)

	sync._sync_partner_state(true)
	sync.call_deferred("_apply_cached_mobs_snapshot")
	return sync


func _ready() -> void:
	GameState.world_joined.connect(_on_world_joined)
	GameState.partner_connected.connect(_on_partner_connected)
	GameState.partner_disconnected.connect(_on_partner_disconnected)
	GameState.partner_moved.connect(_on_partner_moved)
	GameState.partner_region_changed.connect(_on_partner_region_changed)
	GameState.partner_appearance_changed.connect(_on_partner_appearance_changed)
	GameState.partner_attacked.connect(_on_partner_attacked)
	GameState.partner_skill_used.connect(_on_partner_skill_used)
	GameState.player_healed_synced.connect(_on_player_healed_synced)
	GameState.world_mobs_synced.connect(_on_world_mobs_synced)
	GameState.mob_damaged_synced.connect(_on_mob_damaged_synced)
	GameState.mob_killed_synced.connect(_on_mob_killed_synced)
	GameState.player_damaged_synced.connect(_on_player_damaged_synced)
	GameState.player_revived_synced.connect(_on_player_revived_synced)


func _on_local_player_moved(pos: Vector2, facing: String, is_moving: bool) -> void:
	NetworkManager.send_player_move(pos, facing, is_moving)


func _on_world_joined(_payload: Dictionary) -> void:
	_sync_partner_state(true)
	_apply_cached_mobs_snapshot()


func _on_partner_connected(_partner_data: Dictionary) -> void:
	_sync_partner_state(true)


func _on_partner_disconnected(_partner_data: Dictionary) -> void:
	if _remote_player != null and is_instance_valid(_remote_player):
		_remote_player.visible = false


func _on_partner_moved(_move_data: Dictionary) -> void:
	_sync_partner_state(false)


func _on_partner_region_changed(_region_data: Dictionary) -> void:
	_sync_partner_state(true)


func _on_partner_appearance_changed(partner_data: Dictionary) -> void:
	if _remote_player != null and is_instance_valid(_remote_player):
		var custom: Variant = partner_data.get("customization", null)
		if typeof(custom) == TYPE_DICTIONARY and _remote_player.has_method("apply_customization"):
			_remote_player.call("apply_customization", custom as Dictionary)
		if partner_data.has("equipped_weapon") and partner_data["equipped_weapon"] != null and _remote_player.has_method("set_weapon_code"):
			_remote_player.call("set_weapon_code", str(partner_data["equipped_weapon"]))


func _on_partner_attacked(payload: Dictionary) -> void:
	var atk_region := str(payload.get("region", ""))
	if atk_region != region_code:
		return
	if region_code == "ancient_depths":
		var atk_floor := int(payload.get("floor", 0))
		if atk_floor > 0 and atk_floor != GameState.current_dungeon_floor:
			return
	if _remote_player != null and is_instance_valid(_remote_player) and _remote_player.visible:
		if _remote_player.has_method("play_attack_animation"):
			_remote_player.call("play_attack_animation", str(payload.get("facing", "down")), str(payload.get("weapon_code", "")))


func _on_partner_skill_used(payload: Dictionary) -> void:
	var sk_region := str(payload.get("region", ""))
	if sk_region != region_code:
		return
	if region_code == "ancient_depths":
		var sk_floor := int(payload.get("floor", 0))
		if sk_floor > 0 and sk_floor != GameState.current_dungeon_floor:
			return
	if _remote_player != null and is_instance_valid(_remote_player) and _remote_player.visible:
		if _remote_player.has_method("play_skill_animation"):
			_remote_player.call(
				"play_skill_animation",
				str(payload.get("skill_code", "whirlwind")),
				str(payload.get("facing", "down")),
				str(payload.get("weapon_code", ""))
			)


func _on_player_healed_synced(payload: Dictionary) -> void:
	if _world_root == null or not is_instance_valid(_world_root):
		return
	var cid := str(payload.get("character_id", ""))
	var healer_id := str(payload.get("healer_id", ""))
	var heal_amt := int(payload.get("heal_amount", 0))
	if heal_amt <= 0 or cid.is_empty():
		return
	var self_cid := GameState.get_self_character_id()
	if cid == self_cid and healer_id != self_cid:
		var players := get_tree().get_nodes_in_group("local_player")
		if not players.is_empty() and is_instance_valid(players[0]) and players[0] is Node2D:
			var lp := players[0] as Node2D
			MapVisualHelper.spawn_world_floating_text(_world_root, lp.position + Vector2(0, -24), "+%d HP (Light!)" % heal_amt, Color(0.54, 1.0, 0.78))
			MapVisualHelper.spawn_pixel_burst(_world_root, lp.position + Vector2(0, -4), Color(0.54, 1.0, 0.78), 8)
	elif cid != self_cid and _remote_player != null and is_instance_valid(_remote_player) and _remote_player.visible:
		MapVisualHelper.spawn_world_floating_text(_world_root, _remote_player.position + Vector2(0, -24), "+%d HP" % heal_amt, Color(0.54, 1.0, 0.78))
		MapVisualHelper.spawn_pixel_burst(_world_root, _remote_player.position + Vector2(0, -4), Color(0.54, 1.0, 0.78), 6)


func _on_player_damaged_synced(payload: Dictionary) -> void:
	var cid := str(payload.get("character_id", ""))
	if cid.is_empty() or cid == GameState.get_self_character_id():
		return
	if _remote_player != null and is_instance_valid(_remote_player):
		if _remote_player.has_method("set_downed_state"):
			_remote_player.call("set_downed_state", bool(payload.get("is_downed", false)))


func _on_player_revived_synced(payload: Dictionary) -> void:
	var target_id := str(payload.get("target_id", ""))
	if target_id.is_empty() or target_id == GameState.get_self_character_id():
		return
	if _remote_player != null and is_instance_valid(_remote_player):
		if _remote_player.has_method("set_downed_state"):
			_remote_player.call("set_downed_state", false)


func _apply_cached_mobs_snapshot() -> void:
	if GameState.last_world_mobs_snapshot.is_empty():
		return
	_on_world_mobs_synced(GameState.last_world_mobs_snapshot)


func _on_world_mobs_synced(payload: Dictionary) -> void:
	if str(payload.get("region", "")) != region_code:
		return
	var mobs_var: Variant = payload.get("mobs", [])
	if typeof(mobs_var) != TYPE_ARRAY:
		return
	for entry in mobs_var:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var enemy := _find_enemy_by_mob_id(str(entry.get("mob_id", "")))
		if enemy != null and enemy.has_method("apply_network_sync"):
			enemy.call(
				"apply_network_sync",
				int(entry.get("hp", 1)),
				int(entry.get("max_hp", 1)),
				bool(entry.get("alive", entry.get("is_alive", true))),
				bool(entry.get("enraged", false))
			)


func _on_mob_damaged_synced(payload: Dictionary) -> void:
	if str(payload.get("region", "")) != region_code:
		return
	var enemy := _find_enemy_by_mob_id(str(payload.get("mob_id", "")))
	if enemy == null or not enemy.has_method("apply_remote_damage"):
		return
	var attacker_id := str(payload.get("attacker_id", ""))
	var show_popup := attacker_id != GameState.get_self_character_id()
	var kb_dir := Vector2(float(payload.get("kb_x", 0.0)), float(payload.get("kb_y", 0.0)))
	enemy.call(
		"apply_remote_damage",
		int(payload.get("damage", 0)),
		bool(payload.get("is_crit", false)),
		int(payload.get("hp_after", 1)),
		kb_dir,
		show_popup,
		bool(payload.get("enraged", false))
	)


func _on_mob_killed_synced(payload: Dictionary) -> void:
	if str(payload.get("region", "")) != region_code:
		return
	var enemy := _find_enemy_by_mob_id(str(payload.get("mob_id", "")))
	if enemy == null or not enemy.has_method("apply_remote_kill"):
		return
	var rewards: Variant = payload.get("rewards_by_character", {})
	var my_reward: Dictionary = {}
	if typeof(rewards) == TYPE_DICTIONARY:
		my_reward = GameState._find_self_reward_entry(rewards as Dictionary)
	enemy.call("apply_remote_kill", my_reward)


func _find_enemy_by_mob_id(target_mob_id: String) -> Node2D:
	if target_mob_id.is_empty() or not is_inside_tree():
		return null
	for node in get_tree().get_nodes_in_group("action_enemies"):
		if is_instance_valid(node) and node is Node2D and str(node.get("mob_id")) == target_mob_id:
			return node as Node2D
	return null


func _sync_partner_state(is_initial: bool) -> void:
	var partner: Dictionary = GameState.partner_state
	var is_online := bool(partner.get("online", false))
	var partner_region := str(partner.get("region", ""))
	var same_region := is_online and (partner_region == region_code or (partner_region.is_empty() and region_code == "greenvale_village"))
	if same_region and region_code == "ancient_depths":
		var p_floor := int(partner.get("floor", 0))
		if p_floor > 0 and p_floor != GameState.current_dungeon_floor:
			same_region = false

	if not same_region:
		if _remote_player != null and is_instance_valid(_remote_player):
			_remote_player.visible = false
		return

	if _remote_player == null or not is_instance_valid(_remote_player):
		if _world_root == null:
			return
		_remote_player = REMOTE_PLAYER_SCENE.instantiate()
		_world_root.add_child(_remote_player)
		is_initial = true

	_remote_player.visible = true
	if is_initial:
		_remote_player.apply_initial_state(partner)
	else:
		_remote_player.apply_network_update(partner)

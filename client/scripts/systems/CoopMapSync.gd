class_name CoopMapSync
extends Node

## Utilitas sinkronisasi Co-op 2 Pemain seragam di semua wilayah (Tiket Q-010):
## - Mengirim pergerakan Player lokal ke server (moved_network_tick -> send_player_move)
## - Menampilkan/menyembunyikan RemotePlayer hanya jika rekan online di wilayah yang sama
## - Memasang JoinBattleToast (aturan 1C "Gabung Bantu") di HUD agar aktif di semua peta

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
	return sync


func _ready() -> void:
	GameState.world_joined.connect(_on_world_joined)
	GameState.partner_connected.connect(_on_partner_connected)
	GameState.partner_disconnected.connect(_on_partner_disconnected)
	GameState.partner_moved.connect(_on_partner_moved)
	GameState.partner_region_changed.connect(_on_partner_region_changed)


func _on_local_player_moved(pos: Vector2, facing: String, is_moving: bool) -> void:
	NetworkManager.send_player_move(pos, facing, is_moving)


func _on_world_joined(_payload: Dictionary) -> void:
	_sync_partner_state(true)


func _on_partner_connected(_partner_data: Dictionary) -> void:
	_sync_partner_state(true)


func _on_partner_disconnected(_partner_data: Dictionary) -> void:
	if _remote_player != null and is_instance_valid(_remote_player):
		_remote_player.visible = false


func _on_partner_moved(_move_data: Dictionary) -> void:
	_sync_partner_state(false)


func _on_partner_region_changed(_region_data: Dictionary) -> void:
	_sync_partner_state(true)


func _sync_partner_state(is_initial: bool) -> void:
	var partner: Dictionary = GameState.partner_state
	var is_online := bool(partner.get("online", false))
	var partner_region := str(partner.get("region", ""))
	var same_region := is_online and (partner_region == region_code or (partner_region.is_empty() and region_code == "greenvale_village"))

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

extends Node

## Menyimpan state klien hasil kiriman server dan memancarkan sinyal ke UI/Scene.

signal world_joined(payload: Dictionary)
signal partner_connected(partner_data: Dictionary)
signal partner_disconnected(partner_data: Dictionary)
signal partner_moved(move_data: Dictionary)
signal partner_region_changed(region_data: Dictionary)
signal ws_status_changed(connected: bool, status_text: String)
signal server_error_received(code: String, message: String)
signal battle_started(battle_data: Dictionary)
signal partner_battle_invite(invite_data: Dictionary)
signal battle_turn_resolved(turn_data: Dictionary)
signal battle_ended(ended_data: Dictionary)
signal farm_plot_updated(plot_data: Dictionary)
signal action_stats_changed
signal quick_slots_changed
signal player_downed_changed(is_downed: bool)
signal action_combat_message(text: String, color: Color)
signal world_mobs_synced(payload: Dictionary)
signal partner_attacked(payload: Dictionary)
signal partner_skill_used(payload: Dictionary)
signal player_healed_synced(payload: Dictionary)
signal mob_damaged_synced(payload: Dictionary)
signal mob_killed_synced(payload: Dictionary)
signal player_damaged_synced(payload: Dictionary)
signal player_revived_synced(payload: Dictionary)
signal boss_assist_invite_received(payload: Dictionary)
signal boss_assist_teleported(payload: Dictionary)
signal animals_changed
signal housing_changed
signal self_appearance_changed(customization: Dictionary)
signal partner_appearance_changed(partner_data: Dictionary)
signal economy_updated(payload: Dictionary)
signal shared_storage_updated(payload: Dictionary)
signal quests_updated(payload: Dictionary)

var jwt_token: String = ""
var account: Dictionary = {}
var active_world: Dictionary = {}
var self_character: Dictionary = {}
var partner_state: Dictionary = {"online": false}
var world_clock: Dictionary = {}
var active_battle: Dictionary = {}
var pending_battle_request: Dictionary = {}
var resource_cooldowns: Dictionary = {}  # "region:node_key" -> unix timestamp (float)
var offline_farm_plots: Dictionary = {}  # "x,y" -> {"status", "crop_code", "ready_at_unix"}
var farm_plots_snapshot: Array = []
var dungeon_progress: Dictionary = {
	"dungeon_code": "ancient_depths",
	"highest_floor_unlocked": 1,
	"checkpoint_floor": 1,
}
var current_dungeon_floor: int = 1
var current_region: String = "greenvale_village"
var is_ws_connected: bool = false
var pending_spawn_position: Vector2 = Vector2(-1.0, -1.0)
var last_world_mobs_snapshot: Dictionary = {}

# Peternakan & Housing/Farm Upgrades Co-op + Offline Progression (I-005)
const MAX_UPGRADE_LEVEL: int = 5
const ANIMAL_CATALOG: Dictionary = {
	"chicken": {"name_id": "Ayam", "cost": 100, "product": "egg", "product_name": "Telur Segar", "interval_minutes": 30, "offline_sec": 25.0},
	"sheep": {"name_id": "Domba", "cost": 200, "product": "wool", "product_name": "Wol Domba", "interval_minutes": 45, "offline_sec": 35.0},
	"cow": {"name_id": "Sapi", "cost": 250, "product": "milk", "product_name": "Susu Sapi", "interval_minutes": 60, "offline_sec": 45.0},
}
const HOUSE_LEVELS: Dictionary = {
	1: {"title": "Pondok Awal", "barn_capacity": 4, "facility_code": "shared_storage", "facility_name": "Gudang Bersama & Dapur Dasar", "facility_desc": "Simpan barang bersama & memasak resep dasar."},
	2: {"title": "Rumah Hangat", "barn_capacity": 6, "facility_code": "cozy_bed", "facility_name": "Ranjang Istirahat", "facility_desc": "Pulihkan HP/MP/STA 100% di rumah + Kandang 6 ternak."},
	3: {"title": "Rumah Pengrajin", "barn_capacity": 8, "facility_code": "alchemy_bench", "facility_name": "Meja Alkimia", "facility_desc": "Racik ramuan gratis di rumah + Kandang 8 ternak."},
	4: {"title": "Villa Greenvale", "barn_capacity": 10, "facility_code": "warm_hearth", "facility_name": "Perapian Hangat", "facility_desc": "Buff +6 ATK / +4 DEF dari perapian + Kandang 10 ternak."},
	5: {"title": "Sanctuary Bersama", "barn_capacity": 12, "facility_code": "prosperity_shrine", "facility_name": "Altar Kemakmuran", "facility_desc": "Buff +10 ATK / +6 DEF + Kandang maksimal 12 ternak!"},
}
const FARM_LEVELS: Dictionary = {
	1: {"title": "Kebun Pemula", "plot_capacity": 18, "grid_rows": 3, "speed_mult": 1.0, "bonus_yield": 0, "perk_desc": "18 petak kebun aktif (6x3)."},
	2: {"title": "Kebun Luas", "plot_capacity": 24, "grid_rows": 4, "speed_mult": 1.15, "bonus_yield": 0, "perk_desc": "Buka 6 petak ekspansi (24 petak) + tumbuh 15% lebih cepat."},
	3: {"title": "Kebun Subur", "plot_capacity": 30, "grid_rows": 4, "speed_mult": 1.25, "bonus_yield": 1, "perk_desc": "Bonus +1 hasil panen per petak + tumbuh 25% lebih cepat."},
	4: {"title": "Kebun Makmur", "plot_capacity": 36, "grid_rows": 4, "speed_mult": 1.35, "bonus_yield": 2, "perk_desc": "Bonus +2 hasil panen per petak + tumbuh 35% lebih cepat."},
	5: {"title": "Kebun Agung", "plot_capacity": 42, "grid_rows": 4, "speed_mult": 1.50, "bonus_yield": 3, "perk_desc": "Bonus +3 hasil panen per petak + tumbuh 50% lebih cepat!"},
}

var world_animals: Array = []
var housing_status: Dictionary = {}
var offline_household_gold: int = 350
var offline_house_level: int = 1
var offline_farm_level: int = 1
var offline_animals: Array = []
var offline_ranch_bag: Dictionary = {}  # item_code -> qty (offline mode)
var _offline_animal_seq: int = 1
var _offline_craft_seeded: bool = false

# Katalog dinamis dari server (I-007B & I-007C) + cache sinkron co-op
var master_items_catalog: Dictionary = {}
var shop_catalog_cache: Array = []
var recipes_catalog_cache: Dictionary = {}
var personal_inventory_snapshot: Array = []
var shared_storage_snapshot: Array = []

# Sistem Quest Utama & Lore Bersama (I-004) + Fallback Offline
const OFFLINE_QUEST_CATALOG: Array = [
	{
		"code": "q1_panen_pertama",
		"title": "Panen Pertama di Greenvale",
		"npc_name": "Pak Budi (Pedagang Desa)",
		"npc_key": "pak_budi",
		"dialogue_intro": "Selamat datang di Greenvale! Cobalah menanam dan memanen Lobak di kebun rumah kalian. Setelah itu, mampir lagi ke sini ya.",
		"dialogue_complete": "Hebat! Lobak kalian segar sekali. Ngomong-ngomong, kemarin aku melihat cahaya biru aneh di Hutan Berbisik...",
		"lore_hint": "Prasasti desa mencatat bahwa dua pengembara dari dunia lain pernah muncul di Greenvale seratus tahun lalu.",
		"reward_exp": 60,
		"reward_gold": 50,
	},
	{
		"code": "q2_prasasti_hutan",
		"title": "Prasasti Cahaya di Hutan Berbisik",
		"npc_name": "Tetua Sari (Penjaga Desa)",
		"npc_key": "tetua_sari",
		"dialogue_intro": "Apakah kalian merasakan getaran aneh sejak tiba di dunia ini? Periksalah prasasti kuno di Whispering Forest bersama rekanmu.",
		"dialogue_complete": "Simbol pada prasasti itu cocok dengan tanda di gerbang Ancient Depths! Jawaban tentang cara pulang mungkin ada di Lantai 5.",
		"lore_hint": "Terdapat ukiran: 'Hanya dua jiwa yang melangkah bersama yang dapat membuka segel Penjaga Kuno.'",
		"reward_exp": 120,
		"reward_gold": 100,
	},
	{
		"code": "q3_penjaga_lantai_5",
		"title": "Misteri Penjaga Kuno",
		"npc_name": "Tetua Sari (Penjaga Desa)",
		"npc_key": "tetua_sari",
		"dialogue_intro": "Jika kalian sudah siap, tantanglah Ancient Guardian di Lantai 5 Ancient Depths dan bawa pulang artefak peninggalannya.",
		"dialogue_complete": "Luar biasa! Artefak ini memancarkan peta menuju lantai terdalam... petualangan sejati kalian baru saja dimulai.",
		"lore_hint": "Artefak berbisik: 'Gerbang antar dunia tertidur di bawah Lantai 15, dijaga oleh Abyssal Overlord.'",
		"reward_exp": 250,
		"reward_gold": 200,
	},
]
var world_quests_snapshot: Array = []
var offline_quest_statuses: Dictionary = {}  # quest_code -> "available" | "active" | "completed"

# Real-Time Action RPG Combat state (AC-001, AC-002, AC-003, AC-008)
const MAGIC_MIN_INT: int = 10
var action_max_hp: int = 120
var action_hp: int = 120
var action_max_mp: float = 74.0
var action_mp: float = 74.0
var action_mp_regen_rate: float = 6.25
var action_max_stamina: float = 100.0
var action_stamina: float = 100.0
var action_downed: bool = false
var action_atk_buff: int = 0
var action_def_buff: int = 0
var action_buff_timer: float = 0.0
var skill_cooldowns: Dictionary = {
	"whirlwind": 0.0,
	"fireball": 0.0,
	"healing_light": 0.0,
}
var offline_level: int = 1
var offline_exp: int = 0
var offline_personal_gold: int = 150
var quick_slots: Array = [
	{
		"code": "health_potion_s",
		"short_name": "Pot",
		"name": "Health Potion",
		"qty": 4,
		"hp_restore": 45,
		"stamina_restore": 0.0,
		"atk_buff": 0,
		"def_buff": 0,
		"buff_sec": 0.0,
		"revive": false,
	},
	{
		"code": "turnip_soup",
		"short_name": "Sup",
		"name": "Turnip Soup",
		"qty": 3,
		"hp_restore": 30,
		"stamina_restore": 65.0,
		"atk_buff": 6,
		"def_buff": 4,
		"buff_sec": 25.0,
		"revive": false,
	},
	{
		"code": "revive_herb",
		"short_name": "Herb",
		"name": "Revive Herb",
		"qty": 2,
		"hp_restore": 35,
		"stamina_restore": 25.0,
		"atk_buff": 0,
		"def_buff": 0,
		"buff_sec": 0.0,
		"revive": true,
	},
]


func clear_session() -> void:
	jwt_token = ""
	account = {}
	active_world = {}
	self_character = {}
	partner_state = {"online": false}
	world_clock = {}
	active_battle = {}
	pending_battle_request = {}
	resource_cooldowns = {}
	offline_farm_plots = {}
	farm_plots_snapshot = []
	dungeon_progress = {
		"dungeon_code": "ancient_depths",
		"highest_floor_unlocked": 1,
		"checkpoint_floor": 1,
	}
	current_dungeon_floor = 1
	is_ws_connected = false
	pending_spawn_position = Vector2(-1.0, -1.0)
	world_animals = []
	housing_status = {}
	offline_household_gold = 350
	offline_house_level = 1
	offline_farm_level = 1
	offline_animals = []
	offline_ranch_bag = {}
	_offline_animal_seq = 1
	_offline_craft_seeded = false
	master_items_catalog = {}
	shop_catalog_cache = []
	recipes_catalog_cache = {}
	personal_inventory_snapshot = []
	shared_storage_snapshot = []
	world_quests_snapshot = []
	offline_quest_statuses = {}
	reset_action_combat_state()


func set_pending_spawn(pos: Vector2) -> void:
	pending_spawn_position = pos


func consume_pending_spawn(default_pos: Vector2) -> Vector2:
	if pending_spawn_position.x >= 0.0 and pending_spawn_position.y >= 0.0:
		var target := pending_spawn_position
		pending_spawn_position = Vector2(-1.0, -1.0)
		return target
	return default_pos


func set_pending_battle_request(monster_codes: Array, region: String, floor_val: Variant = null) -> void:
	pending_battle_request = {
		"monster_codes": monster_codes.duplicate(),
		"region": region,
		"floor": floor_val,
	}


func consume_pending_battle_request() -> Dictionary:
	var req := pending_battle_request.duplicate(true)
	pending_battle_request = {}
	return req


func set_resource_cooldown_seconds(resource_key: String, seconds: float) -> void:
	if seconds <= 0.0:
		resource_cooldowns.erase(resource_key)
		return
	resource_cooldowns[resource_key] = Time.get_unix_time_from_system() + seconds


func set_resource_cooldown_iso(resource_key: String, iso_utc: String, fallback_seconds: float = 30.0) -> void:
	if iso_utc.is_empty():
		set_resource_cooldown_seconds(resource_key, fallback_seconds)
		return
	var cleaned := iso_utc.strip_edges()
	if cleaned.ends_with("Z"):
		cleaned = cleaned.substr(0, cleaned.length() - 1)
	var plus_idx := cleaned.find("+")
	if plus_idx > 10:
		cleaned = cleaned.substr(0, plus_idx)
	var dot_idx := cleaned.find(".")
	if dot_idx > 10:
		cleaned = cleaned.substr(0, dot_idx)
	var target_unix := Time.get_unix_time_from_datetime_string(cleaned)
	var now_unix := Time.get_unix_time_from_system()
	if target_unix > now_unix:
		resource_cooldowns[resource_key] = float(target_unix)
	else:
		set_resource_cooldown_seconds(resource_key, fallback_seconds)


func get_resource_cooldown_remaining(resource_key: String) -> float:
	if not resource_cooldowns.has(resource_key):
		return 0.0
	var rem := float(resource_cooldowns[resource_key]) - Time.get_unix_time_from_system()
	if rem <= 0.0:
		resource_cooldowns.erase(resource_key)
		return 0.0
	return rem


func apply_world_joined(payload: Dictionary) -> void:
	world_clock = payload.get("world_clock", {})
	var self_data: Dictionary = payload.get("self", {})
	if not self_data.is_empty():
		self_character.merge(self_data, true)
		if self_data.has("household_gold"):
			active_world["household_gold"] = int(self_data["household_gold"])
	partner_state = payload.get("partner", {"online": false})
	var battle_data: Variant = payload.get("active_battle", null)
	if typeof(battle_data) == TYPE_DICTIONARY and not battle_data.is_empty():
		active_battle = battle_data.duplicate(true)
	else:
		active_battle = {}
	var plots_data: Variant = payload.get("farm_plots", null)
	if typeof(plots_data) == TYPE_ARRAY:
		farm_plots_snapshot = plots_data.duplicate(true)
	var animals_data: Variant = payload.get("animals", null)
	if typeof(animals_data) == TYPE_DICTIONARY:
		apply_animals_updated(animals_data)
	var housing_data: Variant = payload.get("housing", null)
	if typeof(housing_data) == TYPE_DICTIONARY and not housing_data.is_empty():
		apply_housing_updated(housing_data)
	var quests_data: Variant = payload.get("quests", null)
	if typeof(quests_data) == TYPE_ARRAY:
		world_quests_snapshot = (quests_data as Array).duplicate(true)
	var prog_data: Variant = payload.get("dungeon_progress", null)
	if typeof(prog_data) == TYPE_DICTIONARY and not prog_data.is_empty():
		dungeon_progress.merge(prog_data, true)
	var mobs_data: Variant = payload.get("world_mobs", null)
	if typeof(mobs_data) == TYPE_ARRAY:
		var reg := str(self_data.get("region", current_region))
		var fl := int(self_data.get("dungeon_floor", current_dungeon_floor)) if reg == "ancient_depths" else 0
		last_world_mobs_snapshot = {"region": reg, "floor": fl, "mobs": mobs_data.duplicate(true)}
	sync_action_stats_from_character()
	self_appearance_changed.emit(get_self_customization())
	if bool(partner_state.get("online", false)):
		partner_appearance_changed.emit(partner_state)
	world_joined.emit(payload)


func apply_partner_connected(payload: Dictionary) -> void:
	partner_state = payload.duplicate(true)
	partner_state["online"] = true
	partner_connected.emit(partner_state)


func apply_partner_disconnected(payload: Dictionary) -> void:
	partner_state["online"] = false
	partner_disconnected.emit(payload)


func apply_partner_moved(payload: Dictionary) -> void:
	partner_state["online"] = true
	partner_state.merge(payload, true)
	partner_moved.emit(payload)


func apply_partner_region_changed(payload: Dictionary) -> void:
	partner_state["online"] = true
	partner_state.merge(payload, true)
	partner_region_changed.emit(partner_state)


func apply_battle_started(payload: Dictionary) -> void:
	active_battle = payload.duplicate(true)
	battle_started.emit(active_battle)


func apply_partner_battle_invite(payload: Dictionary) -> void:
	partner_battle_invite.emit(payload)


func apply_battle_turn_resolved(payload: Dictionary) -> void:
	if payload.has("battle"):
		active_battle = payload["battle"].duplicate(true)
	battle_turn_resolved.emit(payload)


func apply_battle_ended(payload: Dictionary) -> void:
	active_battle = {}
	var prog_data: Variant = payload.get("dungeon_progress", null)
	if typeof(prog_data) == TYPE_DICTIONARY and not prog_data.is_empty():
		dungeon_progress.merge(prog_data, true)
	battle_ended.emit(payload)


func apply_farm_plot_updated(payload: Dictionary) -> void:
	var gx := int(payload.get("grid_x", -1))
	var gy := int(payload.get("grid_y", -1))
	if gx >= 0 and gy >= 0:
		var updated := false
		for i in range(farm_plots_snapshot.size()):
			var existing: Variant = farm_plots_snapshot[i]
			if typeof(existing) == TYPE_DICTIONARY and int(existing.get("grid_x", -1)) == gx and int(existing.get("grid_y", -1)) == gy:
				farm_plots_snapshot[i] = payload.duplicate(true)
				updated = true
				break
		if not updated:
			farm_plots_snapshot.append(payload.duplicate(true))
	farm_plot_updated.emit(payload)


# ==============================================================================
# REAL-TIME ACTION RPG COMBAT STATE (AC-001, AC-002, AC-003)
# ==============================================================================

func reset_action_combat_state() -> void:
	action_max_hp = 120
	action_hp = 120
	action_max_mp = 74.0
	action_mp = 74.0
	action_mp_regen_rate = 6.25
	action_max_stamina = 100.0
	action_stamina = 100.0
	action_downed = false
	action_atk_buff = 0
	action_def_buff = 0
	action_buff_timer = 0.0
	skill_cooldowns = {
		"whirlwind": 0.0,
		"fireball": 0.0,
		"healing_light": 0.0,
	}
	offline_level = 1
	offline_exp = 0
	offline_personal_gold = 150
	quick_slots = [
		{
			"code": "health_potion_s",
			"short_name": "Pot",
			"name": "Health Potion",
			"qty": 4,
			"hp_restore": 45,
			"stamina_restore": 0.0,
			"atk_buff": 0,
			"def_buff": 0,
			"buff_sec": 0.0,
			"revive": false,
		},
		{
			"code": "turnip_soup",
			"short_name": "Sup",
			"name": "Turnip Soup",
			"qty": 3,
			"hp_restore": 30,
			"stamina_restore": 65.0,
			"atk_buff": 6,
			"def_buff": 4,
			"buff_sec": 25.0,
			"revive": false,
		},
		{
			"code": "revive_herb",
			"short_name": "Herb",
			"name": "Revive Herb",
			"qty": 2,
			"hp_restore": 35,
			"stamina_restore": 25.0,
			"atk_buff": 0,
			"def_buff": 0,
			"buff_sec": 0.0,
			"revive": true,
		},
	]
	action_stats_changed.emit()
	quick_slots_changed.emit()
	player_downed_changed.emit(false)


func exp_required_for_level(level: int) -> int:
	if level >= 50:
		return 0
	return 50 * level * (level + 1)


func ensure_self_character_defaults() -> void:
	if not self_character.has("name"):
		self_character["name"] = "Petualang"
	if not self_character.has("level"):
		self_character["level"] = maxi(1, offline_level)
	if not self_character.has("exp"):
		self_character["exp"] = maxi(0, offline_exp)
	var lvl := maxi(1, int(self_character.get("level", 1)))
	if not self_character.has("exp_to_next_level") or int(self_character.get("exp_to_next_level", 0)) <= 0:
		self_character["exp_to_next_level"] = exp_required_for_level(lvl)
	if not self_character.has("stat_points"):
		self_character["stat_points"] = 0
	for k in ["str", "vit", "agi", "int_stat", "luk"]:
		if not self_character.has(k):
			self_character[k] = 5
	if not self_character.has("personal_gold"):
		self_character["personal_gold"] = offline_personal_gold
	if not self_character.has("equipped_weapon") or self_character["equipped_weapon"] == null or str(self_character["equipped_weapon"]).is_empty():
		self_character["equipped_weapon"] = "wooden_sword"
	if not self_character.has("customization") or typeof(self_character.get("customization")) != TYPE_DICTIONARY or (self_character["customization"] as Dictionary).is_empty():
		self_character["customization"] = {
			"gender": "neutral",
			"skin": "warm_1",
			"hair_style": "short_1",
			"hair_color": "#3b2f2f",
			"outfit": "tunic_green",
		}
	if not self_character.has("derived") or typeof(self_character.get("derived")) != TYPE_DICTIONARY or (self_character["derived"] as Dictionary).is_empty():
		recompute_local_derived_stats()


func get_equipped_weapon_code() -> String:
	ensure_self_character_defaults()
	var w := str(self_character.get("equipped_weapon", "wooden_sword"))
	return w if not w.is_empty() else "wooden_sword"


func set_equipped_weapon_code(weapon_code: Variant) -> void:
	ensure_self_character_defaults()
	var next_code := "wooden_sword"
	if weapon_code != null and not str(weapon_code).strip_edges().is_empty():
		next_code = str(weapon_code).strip_edges()
	self_character["equipped_weapon"] = next_code
	action_stats_changed.emit()


func recompute_local_derived_stats() -> Dictionary:
	var lvl := maxi(1, int(self_character.get("level", offline_level)))
	var s_str := int(self_character.get("str", 5))
	var s_vit := int(self_character.get("vit", 5))
	var s_int := int(self_character.get("int_stat", 5))
	var s_luk := int(self_character.get("luk", 5))
	var max_hp_val := 100 + (lvl * 10) + (s_vit * 12)
	var max_mp_val := 30 + (lvl * 4) + (s_int * 8)
	var mp_regen_val := snappedf(4.0 + (float(s_int) * 0.45), 0.01)
	var phys_atk := 10 + int(floor(float(s_str) * 2.5))
	var mag_atk := 10 + int(floor(float(s_int) * 2.5))
	var def_val := 5 + int(floor(float(s_vit) * 1.5))
	var crit_val := minf(0.5, 0.05 + (float(s_luk) * 0.005))
	var derived := {
		"max_hp": max_hp_val,
		"max_mp": max_mp_val,
		"mp_regen": mp_regen_val,
		"magic_min_int": MAGIC_MIN_INT,
		"can_use_magic": s_int >= MAGIC_MIN_INT,
		"physical_atk": phys_atk,
		"magic_atk": mag_atk,
		"defense": def_val,
		"crit_chance": crit_val,
	}
	self_character["derived"] = derived
	self_character["max_hp"] = max_hp_val
	self_character["max_mp"] = max_mp_val
	if not self_character.has("current_hp"):
		self_character["current_hp"] = max_hp_val
	else:
		self_character["current_hp"] = clampi(int(self_character["current_hp"]), 0, max_hp_val)
	return derived


func allocate_offline_stats(allocation: Dictionary) -> Dictionary:
	ensure_self_character_defaults()
	var total := 0
	var keys := ["str", "vit", "agi", "int_stat", "luk"]
	for k in keys:
		var v := int(allocation.get(k, 0))
		if v < 0:
			return {"ok": false, "message": "Nilai alokasi stat tidak boleh negatif."}
		total += v
	if total <= 0:
		return {"ok": false, "message": "Pilih minimal +1 stat terlebih dahulu."}
	var available := int(self_character.get("stat_points", 0))
	if total > available:
		return {"ok": false, "message": "Stat points tidak mencukupi."}

	self_character["stat_points"] = available - total
	for k in keys:
		self_character[k] = int(self_character.get(k, 5)) + int(allocation.get(k, 0))

	var vit_add := int(allocation.get("vit", 0))
	var int_add := int(allocation.get("int_stat", 0))
	var derived := recompute_local_derived_stats()
	var new_max := int(derived["max_hp"])
	var new_max_mp := float(derived["max_mp"])
	action_max_hp = new_max
	action_max_mp = new_max_mp
	action_mp_regen_rate = float(derived.get("mp_regen", 6.25))
	if vit_add > 0 and not action_downed:
		action_hp = mini(new_max, action_hp + (vit_add * 12))
	else:
		action_hp = clampi(action_hp, 0, new_max)
	if int_add > 0 and not action_downed:
		action_mp = minf(new_max_mp, action_mp + float(int_add * 8))
	else:
		action_mp = clampf(action_mp, 0.0, new_max_mp)
	self_character["current_hp"] = action_hp
	action_stats_changed.emit()
	return {"ok": true, "stat_points_remaining": int(self_character["stat_points"]), "derived": derived}


func sync_action_stats_from_character() -> void:
	ensure_self_character_defaults()
	offline_level = maxi(1, int(self_character.get("level", offline_level)))
	offline_exp = maxi(0, int(self_character.get("exp", offline_exp)))
	if self_character.has("personal_gold"):
		offline_personal_gold = int(self_character["personal_gold"])
	var derived: Dictionary = self_character.get("derived", {})
	var s_int := get_character_int()
	var target_max_hp := int(derived.get("max_hp", 110 + (offline_level * 10)))
	target_max_hp = maxi(80, target_max_hp)
	var prev_max := maxi(1, action_max_hp)
	action_max_hp = target_max_hp
	if action_hp <= 0 and not action_downed:
		action_hp = action_max_hp
	elif prev_max != target_max_hp and not action_downed:
		var ratio := clampf(float(action_hp) / float(prev_max), 0.1, 1.0)
		action_hp = clampi(int(round(ratio * float(action_max_hp))), 1, action_max_hp)
	else:
		action_hp = clampi(action_hp, 0, action_max_hp)

	var target_max_mp := float(derived.get("max_mp", 30 + (offline_level * 4) + (s_int * 8)))
	target_max_mp = maxf(30.0, target_max_mp)
	var prev_max_mp := maxf(1.0, action_max_mp)
	action_max_mp = target_max_mp
	action_mp_regen_rate = float(derived.get("mp_regen", 4.0 + (float(s_int) * 0.45)))
	if action_mp <= 0.0 and not action_downed:
		action_mp = action_max_mp
	elif absf(prev_max_mp - target_max_mp) > 0.5 and not action_downed:
		var mp_ratio := clampf(action_mp / prev_max_mp, 0.1, 1.0)
		action_mp = clampf(mp_ratio * action_max_mp, 0.0, action_max_mp)
	else:
		action_mp = clampf(action_mp, 0.0, action_max_mp)

	self_character["max_hp"] = action_max_hp
	self_character["max_mp"] = int(round(action_max_mp))
	self_character["current_hp"] = action_hp
	action_stats_changed.emit()


func get_character_int() -> int:
	ensure_self_character_defaults()
	return maxi(1, int(self_character.get("int_stat", 5)))


func can_use_magic() -> bool:
	return get_character_int() >= MAGIC_MIN_INT


func get_action_magic_power() -> int:
	ensure_self_character_defaults()
	var derived: Dictionary = self_character.get("derived", {})
	var base_matk := int(derived.get("magic_atk", 10 + int(floor(float(get_character_int()) * 2.5))))
	return maxi(10, base_matk + action_atk_buff)


func consume_action_mp(cost: float) -> bool:
	if action_downed:
		return false
	if action_mp < cost:
		return false
	action_mp = maxf(0.0, action_mp - cost)
	action_stats_changed.emit()
	return true


func regen_action_mp(delta: float) -> void:
	if action_downed or action_mp >= action_max_mp:
		return
	var prev := action_mp
	action_mp = minf(action_max_mp, action_mp + (action_mp_regen_rate * delta))
	if absf(action_mp - prev) >= 0.05:
		action_stats_changed.emit()


func tick_skill_cooldowns(delta: float) -> void:
	for k in skill_cooldowns.keys():
		var cur := float(skill_cooldowns[k])
		if cur > 0.0:
			skill_cooldowns[k] = maxf(0.0, cur - delta)


func set_skill_cooldown(skill_code: String, seconds: float) -> void:
	skill_cooldowns[skill_code] = maxf(0.0, seconds)


func get_skill_cooldown(skill_code: String) -> float:
	return maxf(0.0, float(skill_cooldowns.get(skill_code, 0.0)))


func get_action_attack_power() -> int:
	ensure_self_character_defaults()
	var derived: Dictionary = self_character.get("derived", {})
	var base_atk := int(derived.get("physical_atk", derived.get("attack", 16 + (offline_level * 3))))
	return maxi(10, base_atk + action_atk_buff)


func get_action_defense() -> int:
	ensure_self_character_defaults()
	var derived: Dictionary = self_character.get("derived", {})
	var base_def := int(derived.get("defense", 5 + offline_level))
	return maxi(1, base_def + action_def_buff)


func get_action_crit_chance() -> float:
	ensure_self_character_defaults()
	var derived: Dictionary = self_character.get("derived", {})
	var crit_pct := float(derived.get("crit_chance", 0.075))
	if crit_pct > 1.0:
		crit_pct *= 0.01
	return clampf(crit_pct, 0.05, 0.50)


func consume_combat_stamina(cost: float) -> bool:
	if action_downed:
		return false
	if action_stamina < cost:
		return false
	action_stamina = maxf(0.0, action_stamina - cost)
	action_stats_changed.emit()
	return true


func regen_combat_stamina(delta: float, rate: float = 28.0) -> void:
	if action_downed or action_stamina >= action_max_stamina:
		return
	var prev := action_stamina
	action_stamina = minf(action_max_stamina, action_stamina + (rate * delta))
	if absf(action_stamina - prev) >= 0.05:
		action_stats_changed.emit()


func tick_action_buffs(delta: float) -> void:
	if action_buff_timer <= 0.0:
		return
	action_buff_timer = maxf(0.0, action_buff_timer - delta)
	if action_buff_timer <= 0.0:
		action_atk_buff = 0
		action_def_buff = 0
		action_stats_changed.emit()


func apply_action_damage(raw_damage: int) -> int:
	if action_downed:
		return 0
	var defense := get_action_defense()
	var mitigated := maxi(2, raw_damage - int(floor(float(defense) * 0.45)))
	action_hp = maxi(0, action_hp - mitigated)
	action_stats_changed.emit()
	if action_hp <= 0:
		action_downed = true
		action_stamina = 0.0
		player_downed_changed.emit(true)
		action_stats_changed.emit()
	return mitigated


func heal_action_hp(amount: int) -> int:
	if amount <= 0 or action_downed:
		return 0
	var before := action_hp
	action_hp = mini(action_max_hp, action_hp + amount)
	var gained := action_hp - before
	if gained > 0:
		self_character["current_hp"] = action_hp
		action_stats_changed.emit()
	return gained


func restore_full_village_vitals() -> Dictionary:
	# V-005: Air Mancur Alun-alun memulihkan HP, MP, & Stamina penuh di desa
	if action_downed:
		action_downed = false
		player_downed_changed.emit(false)
	var hp_gain := maxi(0, action_max_hp - action_hp)
	var mp_gain := maxf(0.0, action_max_mp - action_mp)
	var sta_gain := maxf(0.0, action_max_stamina - action_stamina)
	action_hp = action_max_hp
	action_mp = action_max_mp
	action_stamina = action_max_stamina
	self_character["current_hp"] = action_hp
	action_stats_changed.emit()
	return {"hp": hp_gain, "mp": int(round(mp_gain)), "stamina": int(round(sta_gain))}


func restore_partial_village_vitals(hp_add: int, mp_add: float, sta_add: float) -> void:
	# V-005: Istirahat santai di bangku, tikar piknik, atau api unggun
	if action_downed:
		return
	action_hp = mini(action_max_hp, action_hp + maxi(0, hp_add))
	action_mp = minf(action_max_mp, action_mp + maxf(0.0, mp_add))
	action_stamina = minf(action_max_stamina, action_stamina + maxf(0.0, sta_add))
	self_character["current_hp"] = action_hp
	action_stats_changed.emit()


func use_quick_slot(slot_idx: int) -> Dictionary:
	if slot_idx < 0 or slot_idx >= quick_slots.size():
		return {"ok": false, "message": "Slot tidak valid."}
	var slot: Dictionary = quick_slots[slot_idx]
	var qty := int(slot.get("qty", 0))
	if qty <= 0:
		return {"ok": false, "message": "%s habis!" % str(slot.get("name", "Item"))}

	var is_revive := bool(slot.get("revive", false))
	if action_downed:
		return {"ok": false, "message": "Sedang tumbang! Tunggu rekan atau bangkit di desa."}

	var hp_add := int(slot.get("hp_restore", 0))
	var sta_add := float(slot.get("stamina_restore", 0.0))
	var atk_b := int(slot.get("atk_buff", 0))
	var def_b := int(slot.get("def_buff", 0))
	var buff_sec := float(slot.get("buff_sec", 0.0))

	if hp_add > 0 and sta_add <= 0.0 and buff_sec <= 0.0 and action_hp >= action_max_hp and not is_revive:
		return {"ok": false, "message": "HP sudah penuh!"}

	slot["qty"] = qty - 1
	quick_slots[slot_idx] = slot

	var hp_gained := heal_action_hp(hp_add)
	if sta_add > 0.0:
		action_stamina = minf(action_max_stamina, action_stamina + sta_add)
	if buff_sec > 0.0:
		action_atk_buff = maxi(action_atk_buff, atk_b)
		action_def_buff = maxi(action_def_buff, def_b)
		action_buff_timer = maxf(action_buff_timer, buff_sec)

	action_stats_changed.emit()
	quick_slots_changed.emit()

	var msg_parts: Array[String] = []
	if hp_gained > 0:
		msg_parts.append("+%d HP" % hp_gained)
	if sta_add > 0.0:
		msg_parts.append("+%d STA" % int(sta_add))
	if buff_sec > 0.0:
		msg_parts.append("+%d ATK" % atk_b)
	var summary := " ".join(msg_parts) if not msg_parts.is_empty() else str(slot.get("name", "Item"))
	return {
		"ok": true,
		"item_name": str(slot.get("name", "Item")),
		"summary": summary,
		"hp_gained": hp_gained,
		"stamina_gained": sta_add,
		"buff_applied": buff_sec > 0.0,
		"revive": is_revive,
	}


func revive_player(hp_ratio: float = 0.5) -> void:
	action_downed = false
	action_hp = maxi(1, int(round(float(action_max_hp) * clampf(hp_ratio, 0.25, 1.0))))
	action_mp = maxf(action_mp, action_max_mp * 0.65)
	action_stamina = action_max_stamina * 0.65
	player_downed_changed.emit(false)
	action_stats_changed.emit()


func apply_soft_death_penalty() -> Dictionary:
	# Keputusan 5A: Soft Death Penalty -5% Personal Gold, respawn penuh di Desa.
	var current_gold := int(self_character.get("personal_gold", offline_personal_gold))
	var penalty := int(floor(float(current_gold) * 0.05))
	var remaining := maxi(0, current_gold - penalty)
	if self_character.has("personal_gold"):
		self_character["personal_gold"] = remaining
	offline_personal_gold = remaining
	action_downed = false
	action_hp = action_max_hp
	action_mp = action_max_mp
	action_stamina = action_max_stamina
	action_atk_buff = 0
	action_def_buff = 0
	action_buff_timer = 0.0
	player_downed_changed.emit(false)
	action_stats_changed.emit()
	return {"penalty_gold": penalty, "remaining_gold": remaining}


func grant_action_reward(exp_gain: int, gold_gain: int, refill_potion: bool = false) -> Dictionary:
	ensure_self_character_defaults()

	var cur_level := maxi(1, int(self_character.get("level", offline_level)))
	var cur_exp := maxi(0, int(self_character.get("exp", offline_exp))) + maxi(0, exp_gain)
	var cur_pts := maxi(0, int(self_character.get("stat_points", 0)))
	var cur_gold := maxi(0, int(self_character.get("personal_gold", offline_personal_gold))) + maxi(0, gold_gain)

	var leveled_up := false
	var levels_gained := 0
	var needed := exp_required_for_level(cur_level)
	while cur_level < 50 and needed > 0 and cur_exp >= needed:
		cur_exp -= needed
		cur_level += 1
		cur_pts += 5
		levels_gained += 1
		leveled_up = true
		needed = exp_required_for_level(cur_level)

	if cur_level >= 50:
		cur_exp = 0
		needed = 0

	offline_level = cur_level
	offline_exp = cur_exp
	offline_personal_gold = cur_gold

	self_character["level"] = cur_level
	self_character["exp"] = cur_exp
	self_character["exp_to_next_level"] = needed
	self_character["stat_points"] = cur_pts
	self_character["personal_gold"] = cur_gold

	var derived := recompute_local_derived_stats()
	action_max_hp = int(derived["max_hp"])
	action_max_mp = float(derived.get("max_mp", action_max_mp))
	action_mp_regen_rate = float(derived.get("mp_regen", action_mp_regen_rate))
	if leveled_up:
		action_hp = action_max_hp
		action_mp = action_max_mp
		action_stamina = action_max_stamina
	self_character["max_hp"] = action_max_hp
	self_character["max_mp"] = int(round(action_max_mp))
	self_character["current_hp"] = action_hp

	if refill_potion and quick_slots.size() > 0:
		quick_slots[0]["qty"] = mini(9, int(quick_slots[0].get("qty", 0)) + 1)
		quick_slots_changed.emit()

	action_stats_changed.emit()
	return {
		"exp": exp_gain,
		"gold": gold_gain,
		"leveled_up": leveled_up,
		"levels_gained": levels_gained,
		"level": cur_level,
		"stat_points": cur_pts,
	}


func get_self_character_id() -> String:
	var cid := str(self_character.get("character_id", "")).strip_edges()
	if cid.is_empty():
		cid = str(self_character.get("id", "")).strip_edges()
	return cid


func _find_self_reward_entry(rewards: Dictionary) -> Dictionary:
	if rewards.is_empty():
		return {}
	var self_cid := get_self_character_id()
	if not self_cid.is_empty():
		if rewards.has(self_cid) and typeof(rewards[self_cid]) == TYPE_DICTIONARY:
			return rewards[self_cid] as Dictionary
		var lower_self := self_cid.to_lower()
		for k in rewards.keys():
			if str(k).strip_edges().to_lower() == lower_self and typeof(rewards[k]) == TYPE_DICTIONARY:
				return rewards[k] as Dictionary
	# Fallback aman saat bermain sendiri (1 kontributor) dan ID lokal belum terisi
	if rewards.size() == 1 and not bool(partner_state.get("online", false)):
		var only_key: Variant = rewards.keys()[0]
		if typeof(rewards[only_key]) == TYPE_DICTIONARY:
			return rewards[only_key] as Dictionary
	return {}


func apply_world_mobs_sync(payload: Dictionary) -> void:
	last_world_mobs_snapshot = payload.duplicate(true)
	world_mobs_synced.emit(payload)


func apply_partner_attacked(payload: Dictionary) -> void:
	partner_attacked.emit(payload)


func apply_partner_skill_used(payload: Dictionary) -> void:
	partner_skill_used.emit(payload)


func apply_player_vitals_synced(payload: Dictionary) -> void:
	var cid := str(payload.get("character_id", ""))
	var self_cid := get_self_character_id()
	if not self_cid.is_empty() and cid.to_lower() != self_cid.to_lower():
		return
	if payload.has("max_hp"):
		action_max_hp = maxi(80, int(payload["max_hp"]))
	if payload.has("hp_after"):
		action_hp = clampi(int(payload["hp_after"]), 0, action_max_hp)
		self_character["current_hp"] = action_hp
	if payload.has("max_mp"):
		action_max_mp = maxf(30.0, float(payload["max_mp"]))
	if payload.has("mp_after"):
		action_mp = clampf(float(payload["mp_after"]), 0.0, action_max_mp)
	if payload.has("stamina_after"):
		action_stamina = clampf(float(payload["stamina_after"]), 0.0, action_max_stamina)
	action_stats_changed.emit()


func apply_player_healed_sync(payload: Dictionary) -> void:
	var cid := str(payload.get("character_id", ""))
	var self_cid := get_self_character_id()
	if not self_cid.is_empty() and cid == self_cid:
		if payload.has("max_hp"):
			action_max_hp = maxi(80, int(payload["max_hp"]))
		action_hp = clampi(int(payload.get("hp_after", action_hp)), 0, action_max_hp)
		self_character["current_hp"] = action_hp
		action_stats_changed.emit()
		var healer_id := str(payload.get("healer_id", ""))
		var heal_amt := int(payload.get("heal_amount", 0))
		if not healer_id.is_empty() and healer_id != self_cid and heal_amt > 0:
			action_combat_message.emit("%s memulihkan +%d HP (Healing Light)!" % [str(payload.get("healer_name", "Rekan")), heal_amt], Color(0.54, 1.0, 0.78))
	elif not cid.is_empty():
		partner_state["current_hp"] = int(payload.get("hp_after", partner_state.get("current_hp", 100)))
	player_healed_synced.emit(payload)


func apply_mob_damaged(payload: Dictionary) -> void:
	mob_damaged_synced.emit(payload)


func apply_mob_killed(payload: Dictionary) -> void:
	var prog_data: Variant = payload.get("dungeon_progress", null)
	if typeof(prog_data) == TYPE_DICTIONARY and not prog_data.is_empty():
		dungeon_progress.merge(prog_data, true)
	var rewards: Variant = payload.get("rewards_by_character", null)
	if typeof(rewards) == TYPE_DICTIONARY:
		var mine := _find_self_reward_entry(rewards as Dictionary)
		if not mine.is_empty():
			if mine.has("personal_gold"):
				self_character["personal_gold"] = int(mine["personal_gold"])
				offline_personal_gold = int(mine["personal_gold"])
			if mine.has("new_level"):
				self_character["level"] = int(mine["new_level"])
				offline_level = int(mine["new_level"])
			if mine.has("current_exp"):
				self_character["exp"] = int(mine["current_exp"])
				offline_exp = int(mine["current_exp"])
			if mine.has("exp_to_next_level"):
				self_character["exp_to_next_level"] = int(mine["exp_to_next_level"])
			if mine.has("stat_points"):
				self_character["stat_points"] = int(mine["stat_points"])
			if mine.has("derived") and typeof(mine["derived"]) == TYPE_DICTIONARY:
				self_character["derived"] = (mine["derived"] as Dictionary).duplicate(true)
			if mine.has("max_hp"):
				self_character["max_hp"] = int(mine["max_hp"])
				action_max_hp = maxi(80, int(mine["max_hp"]))
			if bool(mine.get("leveled_up", false)):
				action_hp = action_max_hp
				action_mp = action_max_mp
				action_stamina = action_max_stamina
				self_character["current_hp"] = action_hp
				action_combat_message.emit(
					"LEVEL UP! Lv.%d (+%d Poin Stat — tekan [C])" % [
						int(mine.get("new_level", offline_level)),
						int(mine.get("stat_points_gained", 5)),
					],
					Color(1.0, 0.92, 0.38)
				)
			sync_action_stats_from_character()
	mob_killed_synced.emit(payload)


func apply_player_damaged_sync(payload: Dictionary) -> void:
	var cid := str(payload.get("character_id", ""))
	var self_cid := get_self_character_id()
	if not self_cid.is_empty() and cid == self_cid:
		action_hp = clampi(int(payload.get("hp_after", action_hp)), 0, action_max_hp)
		var now_downed := bool(payload.get("is_downed", action_hp <= 0))
		if now_downed != action_downed:
			action_downed = now_downed
			player_downed_changed.emit(action_downed)
		action_stats_changed.emit()
	elif not cid.is_empty():
		partner_state["current_hp"] = int(payload.get("hp_after", 0))
		partner_state["is_downed"] = bool(payload.get("is_downed", false))
	player_damaged_synced.emit(payload)


func apply_player_respawned_sync(payload: Dictionary) -> void:
	var cid := str(payload.get("character_id", ""))
	var self_cid := get_self_character_id()
	if not self_cid.is_empty() and cid == self_cid:
		if payload.has("remaining_gold"):
			self_character["personal_gold"] = int(payload["remaining_gold"])
			offline_personal_gold = int(payload["remaining_gold"])
		action_downed = false
		action_hp = int(payload.get("hp_after", action_max_hp))
		action_mp = action_max_mp
		action_stamina = action_max_stamina
		player_downed_changed.emit(false)
		action_stats_changed.emit()


func apply_quick_item_used_sync(payload: Dictionary) -> void:
	var cid := str(payload.get("character_id", ""))
	var self_cid := get_self_character_id()
	if not self_cid.is_empty() and cid == self_cid:
		action_hp = clampi(int(payload.get("hp_after", action_hp)), 0, action_max_hp)
		action_stamina = clampf(float(payload.get("stamina_after", action_stamina)), 0.0, action_max_stamina)
		action_stats_changed.emit()


func apply_player_revived_sync(payload: Dictionary) -> void:
	var target_id := str(payload.get("target_id", ""))
	var self_cid := get_self_character_id()
	if not self_cid.is_empty() and target_id == self_cid:
		action_downed = false
		action_hp = clampi(int(payload.get("hp_after", int(action_max_hp * 0.5))), 1, action_max_hp)
		action_stamina = clampf(float(payload.get("stamina_after", action_max_stamina * 0.65)), 0.0, action_max_stamina)
		player_downed_changed.emit(false)
		action_stats_changed.emit()
	else:
		partner_state["is_downed"] = false
		partner_state["current_hp"] = int(payload.get("hp_after", 60))
	player_revived_synced.emit(payload)


func apply_boss_assist_invite(payload: Dictionary) -> void:
	boss_assist_invite_received.emit(payload)


func apply_boss_assist_teleported(payload: Dictionary) -> void:
	var fl := clampi(int(payload.get("floor", 5)), 1, 15)
	current_dungeon_floor = fl
	set_pending_spawn(Vector2(float(payload.get("spawn_x", 92.0)), float(payload.get("spawn_y", 148.0))))
	if payload.has("mobs"):
		last_world_mobs_snapshot = {
			"region": "ancient_depths",
			"floor": fl,
			"mobs": payload["mobs"],
		}
	boss_assist_teleported.emit(payload)


# ==============================================================================
# PETERNAKAN & HOUSING UPGRADES CO-OP + OFFLINE PROGRESSION (I-005)
# ==============================================================================

func is_online_world() -> bool:
	return not str(active_world.get("world_id", "")).is_empty()


func get_household_gold() -> int:
	if is_online_world():
		return int(active_world.get("household_gold", housing_status.get("household_gold", 0)))
	return offline_household_gold


func set_household_gold(val: int) -> void:
	var clamped := maxi(0, val)
	if is_online_world():
		active_world["household_gold"] = clamped
		if not housing_status.is_empty():
			housing_status["household_gold"] = clamped
	else:
		offline_household_gold = clamped
	housing_changed.emit()


func get_house_level() -> int:
	if is_online_world():
		return clampi(int(housing_status.get("house_level", active_world.get("house_level", 1))), 1, MAX_UPGRADE_LEVEL)
	return clampi(offline_house_level, 1, MAX_UPGRADE_LEVEL)


func get_farm_level() -> int:
	if is_online_world():
		return clampi(int(housing_status.get("farm_level", active_world.get("farm_level", 1))), 1, MAX_UPGRADE_LEVEL)
	return clampi(offline_farm_level, 1, MAX_UPGRADE_LEVEL)


func get_barn_capacity() -> int:
	var h_lvl := get_house_level()
	return int(HOUSE_LEVELS.get(h_lvl, HOUSE_LEVELS[1])["barn_capacity"])


func get_farm_capacity() -> int:
	var f_lvl := get_farm_level()
	return int(FARM_LEVELS.get(f_lvl, FARM_LEVELS[1])["plot_capacity"])


func get_farm_grid_rows() -> int:
	var f_lvl := get_farm_level()
	return int(FARM_LEVELS.get(f_lvl, FARM_LEVELS[1])["grid_rows"])


func get_farm_growth_speed_mult() -> float:
	var f_lvl := get_farm_level()
	return float(FARM_LEVELS.get(f_lvl, FARM_LEVELS[1])["speed_mult"])


func get_unlocked_facilities() -> Array:
	var h_lvl := get_house_level()
	var list: Array = []
	for k in range(1, h_lvl + 1):
		var entry: Dictionary = HOUSE_LEVELS[k]
		list.append({
			"level": k,
			"code": entry["facility_code"],
			"name": entry["facility_name"],
			"description": entry["facility_desc"],
		})
	return list


func has_house_facility(facility_code: String) -> bool:
	for f in get_unlocked_facilities():
		if str(f.get("code", "")) == facility_code:
			return true
	return false


func apply_animals_updated(payload: Dictionary) -> void:
	var list: Variant = payload.get("animals", null)
	if typeof(list) == TYPE_ARRAY:
		world_animals = list.duplicate(true)
	if payload.has("household_gold"):
		active_world["household_gold"] = int(payload["household_gold"])
	if payload.has("house_level"):
		active_world["house_level"] = int(payload["house_level"])
	animals_changed.emit()


func apply_housing_updated(payload: Dictionary) -> void:
	housing_status = payload.duplicate(true)
	if payload.has("household_gold"):
		active_world["household_gold"] = int(payload["household_gold"])
	if payload.has("house_level"):
		active_world["house_level"] = int(payload["house_level"])
	if payload.has("farm_level"):
		active_world["farm_level"] = int(payload["farm_level"])
	housing_changed.emit()


func ensure_offline_ranch_defaults() -> void:
	if is_online_world() or not offline_animals.is_empty():
		return
	var now_unix := Time.get_unix_time_from_system()
	# Beri 1 ayam starter di Mode Offline agar pemain langsung bisa mencoba memberi makan & mengambil telur
	offline_animals.append({
		"id": "offline_animal_%d" % _offline_animal_seq,
		"species": "chicken",
		"name": "Koko",
		"happiness": 75,
		"last_fed_unix": now_unix - 120.0,
		"next_product_unix": now_unix + 12.0,
	})
	_offline_animal_seq += 1


func get_animals_view() -> Array:
	if is_online_world():
		var now_unix := Time.get_unix_time_from_system()
		var out: Array = []
		for a in world_animals:
			if typeof(a) != TYPE_DICTIONARY:
				continue
			var item: Dictionary = a.duplicate(true)
			var next_iso := str(item.get("next_product_at", ""))
			if not next_iso.is_empty():
				var target_unix := _parse_iso_to_unix(next_iso)
				if target_unix > 0.0:
					var rem := maxf(0.0, target_unix - now_unix)
					item["seconds_until_ready"] = int(ceil(rem))
					if rem <= 0.0 and not bool(item.get("can_collect", false)):
						item["can_collect"] = true
						item["ready_quantity"] = maxi(1, int(item.get("ready_quantity", 1)))
			out.append(item)
		return out

	ensure_offline_ranch_defaults()
	var now_u := Time.get_unix_time_from_system()
	var result: Array = []
	for raw in offline_animals:
		var sp := str(raw.get("species", "chicken"))
		var cfg: Dictionary = ANIMAL_CATALOG.get(sp, ANIMAL_CATALOG["chicken"])
		var interval_sec := float(cfg["offline_sec"])
		var next_u := float(raw.get("next_product_unix", now_u))
		var last_fed_u := float(raw.get("last_fed_unix", 0.0))
		var happy := clampi(int(raw.get("happiness", 75)), 0, 100)
		var is_fed := last_fed_u > 0.0 and (now_u - last_fed_u) < 180.0
		var can_feed := last_fed_u <= 0.0 or (now_u - last_fed_u) >= 8.0
		var can_collect := now_u >= next_u
		var rem_sec := 0 if can_collect else int(ceil(next_u - now_u))
		var ready_qty := 0
		if can_collect:
			var cycles := 1 + int(floor(maxf(0.0, now_u - next_u) / maxf(5.0, interval_sec)))
			ready_qty = mini(3, cycles)
			if is_fed and happy >= 85:
				ready_qty = mini(4, ready_qty + 1)
		var cond_lbl := "Bahagia & Kenyang" if (is_fed and happy >= 85) else ("Kenyang" if is_fed else "Lapar (Beri Makan)")
		result.append({
			"id": str(raw["id"]),
			"species": sp,
			"species_label": str(cfg["name_id"]),
			"name": str(raw.get("name", cfg["name_id"])),
			"product_code": str(cfg["product"]),
			"product_name": str(cfg["product_name"]),
			"interval_minutes": int(cfg["interval_minutes"]),
			"happiness": happy,
			"is_fed": is_fed,
			"condition_label": cond_lbl,
			"can_feed": can_feed,
			"seconds_until_ready": rem_sec,
			"can_collect": can_collect,
			"ready_quantity": ready_qty,
		})
	return result


func get_total_ready_animal_products() -> int:
	var total := 0
	for a in get_animals_view():
		if bool(a.get("can_collect", false)):
			total += maxi(1, int(a.get("ready_quantity", 1)))
	return total


func offline_buy_animal(species: String, custom_name: String = "") -> Dictionary:
	ensure_offline_ranch_defaults()
	if not ANIMAL_CATALOG.has(species):
		return {"ok": false, "message": "Jenis hewan tidak dikenali."}
	var cap := get_barn_capacity()
	if offline_animals.size() >= cap:
		return {"ok": false, "message": "Kandang penuh (%d/%d). Upgrade Rumah Bersama untuk menambah kapasitas!" % [offline_animals.size(), cap]}
	var cfg: Dictionary = ANIMAL_CATALOG[species]
	var cost := int(cfg["cost"])
	if offline_household_gold < cost:
		return {"ok": false, "message": "Kas Rumah kurang! Butuh %dG (tersedia %dG)." % [cost, offline_household_gold]}
	offline_household_gold -= cost
	var clean_name := custom_name.strip_edges().substr(0, 32)
	if clean_name.is_empty():
		clean_name = "%s #%d" % [str(cfg["name_id"]), _offline_animal_seq]
	var now_u := Time.get_unix_time_from_system()
	offline_animals.append({
		"id": "offline_animal_%d" % _offline_animal_seq,
		"species": species,
		"name": clean_name,
		"happiness": 75,
		"last_fed_unix": now_u,
		"next_product_unix": now_u + float(cfg["offline_sec"]),
	})
	_offline_animal_seq += 1
	animals_changed.emit()
	housing_changed.emit()
	return {"ok": true, "message": "%s (%s) bergabung ke kandang!" % [clean_name, str(cfg["name_id"])]}


func offline_feed_animal(animal_id: String) -> Dictionary:
	ensure_offline_ranch_defaults()
	var now_u := Time.get_unix_time_from_system()
	for i in range(offline_animals.size()):
		var raw: Dictionary = offline_animals[i]
		if str(raw.get("id", "")) == animal_id:
			var last_fed := float(raw.get("last_fed_unix", 0.0))
			if last_fed > 0.0 and (now_u - last_fed) < 8.0:
				return {"ok": false, "message": "%s baru saja makan. Tunggu sebentar ya!" % str(raw.get("name", "Ternak"))}
			var used_feed := int(offline_ranch_bag.get("animal_feed", 0)) > 0
			if used_feed:
				offline_ranch_bag["animal_feed"] = maxi(0, int(offline_ranch_bag["animal_feed"]) - 1)
			raw["happiness"] = mini(100, int(raw.get("happiness", 75)) + (25 if used_feed else 15))
			raw["last_fed_unix"] = now_u
			var next_u := float(raw.get("next_product_unix", now_u))
			if next_u > now_u:
				var ratio := 0.30 if used_feed else 0.15
				raw["next_product_unix"] = next_u - ((next_u - now_u) * ratio)
			offline_animals[i] = raw
			animals_changed.emit()
			return {"ok": true, "message": "%s diberi makan (%s)! Kebahagiaan %d%%." % [str(raw["name"]), "Pakan Premium" if used_feed else "Jerami", int(raw["happiness"])]}
	return {"ok": false, "message": "Ternak tidak ditemukan."}


func offline_collect_animal(animal_id: String) -> Dictionary:
	ensure_offline_ranch_defaults()
	var now_u := Time.get_unix_time_from_system()
	for i in range(offline_animals.size()):
		var raw: Dictionary = offline_animals[i]
		if str(raw.get("id", "")) == animal_id:
			var sp := str(raw.get("species", "chicken"))
			var cfg: Dictionary = ANIMAL_CATALOG.get(sp, ANIMAL_CATALOG["chicken"])
			var next_u := float(raw.get("next_product_unix", now_u))
			if now_u < next_u:
				return {"ok": false, "message": "Hasil %s belum siap diambil." % str(raw.get("name", "ternak"))}
			var interval_sec := float(cfg["offline_sec"])
			var cycles := 1 + int(floor(maxf(0.0, now_u - next_u) / maxf(5.0, interval_sec)))
			var qty := mini(3, cycles)
			var happy := int(raw.get("happiness", 75))
			var is_fed := (now_u - float(raw.get("last_fed_unix", 0.0))) < 180.0
			if is_fed and happy >= 85:
				qty = mini(4, qty + 1)
			raw["next_product_unix"] = now_u + interval_sec
			offline_animals[i] = raw
			var prod_code := str(cfg["product"])
			offline_ranch_bag[prod_code] = int(offline_ranch_bag.get(prod_code, 0)) + qty
			animals_changed.emit()
			return {"ok": true, "product_code": prod_code, "product_name": str(cfg["product_name"]), "quantity": qty, "message": "Mengumpulkan %s x%d!" % [str(cfg["product_name"]), qty]}
	return {"ok": false, "message": "Ternak tidak ditemukan."}


func offline_upgrade_housing(target: String) -> Dictionary:
	if target != "house" and target != "farm":
		return {"ok": false, "message": "Target upgrade tidak valid."}
	var cur_lvl := offline_house_level if target == "house" else offline_farm_level
	if cur_lvl >= MAX_UPGRADE_LEVEL:
		return {"ok": false, "message": "Level sudah maksimal (Lv.%d)!" % MAX_UPGRADE_LEVEL}
	var cost := 200 * cur_lvl
	if offline_household_gold < cost:
		return {"ok": false, "message": "Kas Rumah tidak cukup! Butuh %dG (tersedia %dG)." % [cost, offline_household_gold]}
	offline_household_gold -= cost
	var summary := ""
	if target == "house":
		offline_house_level += 1
		var info: Dictionary = HOUSE_LEVELS[offline_house_level]
		summary = "Rumah Lv.%d (%s) — %s!" % [offline_house_level, info["title"], info["facility_name"]]
	else:
		offline_farm_level += 1
		var finfo: Dictionary = FARM_LEVELS[offline_farm_level]
		summary = "Kebun Lv.%d (%s) — %s" % [offline_farm_level, finfo["title"], finfo["perk_desc"]]
	housing_changed.emit()
	return {"ok": true, "message": summary, "new_level": cur_lvl + 1}


func offline_donate_to_household(amount: int) -> Dictionary:
	ensure_self_character_defaults()
	var amt := maxi(1, amount)
	var cur_p := int(self_character.get("personal_gold", offline_personal_gold))
	if cur_p < amt:
		return {"ok": false, "message": "Gold Pribadi tidak cukup (%dG)." % cur_p}
	cur_p -= amt
	self_character["personal_gold"] = cur_p
	offline_personal_gold = cur_p
	offline_household_gold += amt
	housing_changed.emit()
	action_stats_changed.emit()
	return {"ok": true, "message": "Berhasil menyumbang %dG ke Kas Rumah!" % amt}


func apply_village_hearth_buff(atk_bonus: int, def_bonus: int, duration_sec: float = 60.0) -> void:
	action_atk_buff = maxi(action_atk_buff, atk_bonus)
	action_def_buff = maxi(action_def_buff, def_bonus)
	action_buff_timer = maxf(action_buff_timer, duration_sec)
	action_stats_changed.emit()


func _parse_iso_to_unix(iso_utc: String) -> float:
	var cleaned := iso_utc.strip_edges()
	if cleaned.is_empty():
		return 0.0
	if cleaned.ends_with("Z"):
		cleaned = cleaned.substr(0, cleaned.length() - 1)
	var plus_idx := cleaned.find("+")
	if plus_idx > 10:
		cleaned = cleaned.substr(0, plus_idx)
	var dot_idx := cleaned.find(".")
	if dot_idx > 10:
		cleaned = cleaned.substr(0, dot_idx)
	return float(Time.get_unix_time_from_datetime_string(cleaned))


# ==============================================================================
# APPEARANCE SYNC, DYNAMIC CATALOGS & CO-OP INVENTORY/ECONOMY SYNC (I-007A/B/C)
# ==============================================================================

func get_self_customization() -> Dictionary:
	ensure_self_character_defaults()
	var custom: Variant = self_character.get("customization", {})
	if typeof(custom) == TYPE_DICTIONARY:
		return (custom as Dictionary).duplicate(true)
	return {
		"gender": "neutral",
		"skin": "warm_1",
		"hair_style": "short_1",
		"hair_color": "#3b2f2f",
		"outfit": "tunic_green",
	}


func set_self_customization(custom: Dictionary) -> void:
	ensure_self_character_defaults()
	var merged := get_self_customization()
	merged.merge(custom, true)
	self_character["customization"] = merged
	self_appearance_changed.emit(merged.duplicate(true))


func apply_partner_appearance_updated(payload: Dictionary) -> void:
	var cid := str(payload.get("character_id", ""))
	if not cid.is_empty() and cid == get_self_character_id():
		return
	partner_state["online"] = true
	if payload.has("name"):
		partner_state["name"] = str(payload["name"])
	if payload.has("customization") and typeof(payload["customization"]) == TYPE_DICTIONARY:
		partner_state["customization"] = (payload["customization"] as Dictionary).duplicate(true)
	if payload.has("equipped_weapon") and payload["equipped_weapon"] != null:
		partner_state["equipped_weapon"] = str(payload["equipped_weapon"])
	partner_appearance_changed.emit(partner_state.duplicate(true))


func apply_economy_updated(payload: Dictionary) -> void:
	if payload.has("household_gold"):
		var hg := maxi(0, int(payload["household_gold"]))
		if is_online_world():
			active_world["household_gold"] = hg
			if not housing_status.is_empty():
				housing_status["household_gold"] = hg
		else:
			offline_household_gold = hg
		housing_changed.emit()
	economy_updated.emit(payload)


func apply_shared_storage_updated(payload: Dictionary) -> void:
	var shared: Variant = payload.get("shared_storage", null)
	if typeof(shared) == TYPE_ARRAY:
		shared_storage_snapshot = (shared as Array).duplicate(true)
	shared_storage_updated.emit(payload)


func extract_items_catalog(raw_data: Variant) -> Dictionary:
	if typeof(raw_data) != TYPE_DICTIONARY:
		return {}
	var data := raw_data as Dictionary
	var items_node: Variant = data.get("items", data)
	if typeof(items_node) == TYPE_DICTIONARY:
		var items_dict := items_node as Dictionary
		if items_dict.has("items") and typeof(items_dict["items"]) == TYPE_DICTIONARY:
			return (items_dict["items"] as Dictionary).duplicate(true)
		return items_dict.duplicate(true)
	return {}


func ensure_offline_craft_starter_materials() -> void:
	if is_online_world() or _offline_craft_seeded:
		return
	_offline_craft_seeded = true
	var starter := {
		"turnip": 2,
		"wild_herb_leaf": 2,
		"silver_fish": 1,
		"iron_ore": 3,
		"oak_wood": 2,
	}
	for k in starter.keys():
		if int(offline_ranch_bag.get(k, 0)) < int(starter[k]):
			offline_ranch_bag[k] = int(starter[k])


func offline_craft_recipe(recipe: Dictionary) -> Dictionary:
	ensure_offline_craft_starter_materials()
	var ingredients: Variant = recipe.get("ingredients", [])
	if typeof(ingredients) != TYPE_ARRAY or (ingredients as Array).is_empty():
		return {"ok": false, "message": "Resep tidak valid."}
	for ing in ingredients:
		var ic := str(ing.get("item_code", ""))
		var needed := int(ing.get("quantity", 1))
		var have := int(offline_ranch_bag.get(ic, 0))
		if have < needed:
			var iname := str(ing.get("item_name", ic))
			return {"ok": false, "message": "Bahan '%s' kurang (%d/%d)." % [iname, have, needed]}
	for ing in ingredients:
		var ic := str(ing.get("item_code", ""))
		var needed := int(ing.get("quantity", 1))
		offline_ranch_bag[ic] = maxi(0, int(offline_ranch_bag.get(ic, 0)) - needed)
	var out_code := str(recipe.get("output_item_code", recipe.get("code", "")))
	var out_qty := maxi(1, int(recipe.get("output_quantity", 1)))
	offline_ranch_bag[out_code] = int(offline_ranch_bag.get(out_code, 0)) + out_qty
	if out_code == "turnip_soup" and quick_slots.size() > 1:
		quick_slots[1]["qty"] = mini(9, int(quick_slots[1].get("qty", 0)) + out_qty)
		quick_slots_changed.emit()
	return {
		"ok": true,
		"output_item_code": out_code,
		"output_quantity": out_qty,
		"message": "Berhasil membuat %s x%d (Mode Offline)!" % [str(recipe.get("name", out_code)), out_qty],
	}


# ==============================================================================
# SISTEM QUEST UTAMA & LORE BERSAMA + FALLBACK OFFLINE (I-004)
# ==============================================================================

func apply_quests_updated(payload: Dictionary) -> void:
	var list: Variant = payload.get("quests", payload.get("world_quests", null))
	if typeof(list) == TYPE_ARRAY:
		world_quests_snapshot = (list as Array).duplicate(true)
	quests_updated.emit(payload)


func apply_quest_completion_rewards(data: Dictionary) -> void:
	ensure_self_character_defaults()
	if data.has("personal_gold"):
		var pg := maxi(0, int(data["personal_gold"]))
		self_character["personal_gold"] = pg
		offline_personal_gold = pg
	if data.has("level"):
		var lvl := maxi(1, int(data["level"]))
		self_character["level"] = lvl
		offline_level = lvl
	if data.has("exp"):
		var ex := maxi(0, int(data["exp"]))
		self_character["exp"] = ex
		offline_exp = ex
	if data.has("exp_to_next_level"):
		self_character["exp_to_next_level"] = maxi(0, int(data["exp_to_next_level"]))
	if data.has("stat_points"):
		self_character["stat_points"] = maxi(0, int(data["stat_points"]))
	if data.has("derived") and typeof(data["derived"]) == TYPE_DICTIONARY:
		self_character["derived"] = (data["derived"] as Dictionary).duplicate(true)
	sync_action_stats_from_character()
	if int(data.get("levels_gained", 0)) > 0:
		action_hp = action_max_hp
		action_mp = action_max_mp
		action_stamina = action_max_stamina
		self_character["current_hp"] = action_hp
		action_stats_changed.emit()


func get_quests_view() -> Array:
	if is_online_world() and not world_quests_snapshot.is_empty():
		return world_quests_snapshot.duplicate(true)
	var list: Array = []
	for raw in OFFLINE_QUEST_CATALOG:
		var q: Dictionary = (raw as Dictionary).duplicate(true)
		var code := str(q["code"])
		var status := str(offline_quest_statuses.get(code, "available"))
		q["status"] = status
		q["lore_unlocked"] = (status == "completed")
		if status != "completed":
			q["lore_hint"] = ""
		list.append(q)
	return list


func get_pending_quest_count_for_npc(npc_key: String) -> int:
	var count := 0
	for q_var in get_quests_view():
		if typeof(q_var) != TYPE_DICTIONARY:
			continue
		var q := q_var as Dictionary
		if str(q.get("npc_key", "")) == npc_key and str(q.get("status", "available")) != "completed":
			count += 1
	return count


func get_total_pending_quests() -> int:
	var count := 0
	for q_var in get_quests_view():
		if typeof(q_var) != TYPE_DICTIONARY:
			continue
		if str((q_var as Dictionary).get("status", "available")) != "completed":
			count += 1
	return count


func offline_start_quest(quest_code: String) -> Dictionary:
	for raw in OFFLINE_QUEST_CATALOG:
		var q := raw as Dictionary
		if str(q["code"]) == quest_code:
			var cur := str(offline_quest_statuses.get(quest_code, "available"))
			if cur == "completed":
				return {"ok": false, "message": "Misi '%s' sudah pernah diselesaikan." % str(q["title"])}
			offline_quest_statuses[quest_code] = "active"
			var updated_list := get_quests_view()
			quests_updated.emit({"action": "started", "quest_code": quest_code, "quests": updated_list})
			return {
				"ok": true,
				"quest_code": quest_code,
				"title": str(q["title"]),
				"status": "active",
				"dialogue_intro": str(q["dialogue_intro"]),
			}
	return {"ok": false, "message": "Misi tidak ditemukan."}


func offline_complete_quest(quest_code: String) -> Dictionary:
	for raw in OFFLINE_QUEST_CATALOG:
		var q := raw as Dictionary
		if str(q["code"]) == quest_code:
			var cur := str(offline_quest_statuses.get(quest_code, "available"))
			if cur == "completed":
				return {"ok": false, "message": "Hadiah misi '%s' sudah diklaim sebelumnya." % str(q["title"])}
			offline_quest_statuses[quest_code] = "completed"
			var exp_g := int(q.get("reward_exp", 0))
			var gold_g := int(q.get("reward_gold", 0))
			var rew := grant_action_reward(exp_g, gold_g, false)
			var updated_list := get_quests_view()
			quests_updated.emit({"action": "completed", "quest_code": quest_code, "quests": updated_list})
			return {
				"ok": true,
				"quest_code": quest_code,
				"title": str(q["title"]),
				"status": "completed",
				"dialogue_complete": str(q["dialogue_complete"]),
				"lore_hint": str(q["lore_hint"]),
				"reward_exp": exp_g,
				"reward_gold": gold_g,
				"levels_gained": int(rew.get("levels_gained", 0)),
				"new_level": int(rew.get("level", offline_level)),
				"personal_gold": int(self_character.get("personal_gold", offline_personal_gold)),
			}
	return {"ok": false, "message": "Misi tidak ditemukan."}




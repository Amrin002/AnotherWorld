extends Control

## Kontrol Layar Sentuh (D-Pad / Virtual Joystick + Tombol Aksi) (Tiket T-022).
## Otomatis tampil di perangkat layar sentuh (Android/iOS/Tablet) dan tersembunyi di desktop.

signal direction_changed(dir: Vector2)
signal interact_pressed
signal attack_pressed

@onready var btn_up: Button = $DPad/UpButton
@onready var btn_down: Button = $DPad/DownButton
@onready var btn_left: Button = $DPad/LeftButton
@onready var btn_right: Button = $DPad/RightButton
@onready var btn_interact: Button = $InteractButton
@onready var btn_attack: Button = $AttackButton

var _pressed_dirs: Dictionary = {"up": false, "down": false, "left": false, "right": false}


func _ready() -> void:
	visible = DisplayServer.is_touchscreen_available()

	btn_up.button_down.connect(_set_dir.bind("up", true))
	btn_up.button_up.connect(_set_dir.bind("up", false))
	btn_down.button_down.connect(_set_dir.bind("down", true))
	btn_down.button_up.connect(_set_dir.bind("down", false))
	btn_left.button_down.connect(_set_dir.bind("left", true))
	btn_left.button_up.connect(_set_dir.bind("left", false))
	btn_right.button_down.connect(_set_dir.bind("right", true))
	btn_right.button_up.connect(_set_dir.bind("right", false))
	btn_interact.pressed.connect(func(): interact_pressed.emit())
	if btn_attack != null:
		btn_attack.pressed.connect(func(): attack_pressed.emit())


func _set_dir(key: String, active: bool) -> void:
	_pressed_dirs[key] = active
	var vec := Vector2.ZERO
	if _pressed_dirs["up"]:
		vec.y -= 1.0
	if _pressed_dirs["down"]:
		vec.y += 1.0
	if _pressed_dirs["left"]:
		vec.x -= 1.0
	if _pressed_dirs["right"]:
		vec.x += 1.0
	direction_changed.emit(vec.normalized())

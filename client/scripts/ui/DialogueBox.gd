extends PanelContainer

## Kotak Dialog NPC & Prasasti Lore (100% Bahasa Indonesia, Tiket T-019).

signal closed

@onready var speaker_label: Label = $Margin/VBox/SpeakerLabel
@onready var body_label: Label = $Margin/VBox/BodyLabel
@onready var next_button: Button = $Margin/VBox/NextButton


func _ready() -> void:
	visible = false
	next_button.pressed.connect(_on_next_pressed)


func show_dialogue(speaker_name: String, text: String) -> void:
	speaker_label.text = speaker_name
	body_label.text = text
	visible = true


func _on_next_pressed() -> void:
	visible = false
	closed.emit()

extends Node

@onready var win_label: Label = $CanvasLayer/WinControlWindow/WinLabel
@onready var auto_play_sound: AudioStreamPlayer = $AutoPlaySound
@onready var win_play_sound: AudioStreamPlayer = $WinPlaySound
@onready var UI_click_sound: AudioStreamPlayer = $UIClickSound

func _ready() -> void:
	win_label.visible = false
	
	Game.win.connect(_on_game_win)
	Game.autoplay_sound.connect(_on_game_autoplay_sound)
	Game.ui_click_sound.connect(_on_ui_click)

func _on_btn_new_deal_pressed() -> void:
	win_label.visible = false
	Game.restart_game()

func _on_game_win() -> void:
	win_label.visible = true
	win_play_sound.play()

func _on_ui_click() -> void:
	UI_click_sound.play()

func _on_game_autoplay_sound(pitch: float) -> void:
	if auto_play_sound == null:
		return
	
	auto_play_sound.pitch_scale = pitch
	auto_play_sound.play()

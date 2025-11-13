extends "res://scripts/grabbable_object.gd"

@onready var model = $HotdogModel
@onready var goat = get_node("/root/GameScene/goat")
@onready var pos1 = get_node("/root/GameScene/Goat Positions/Pos1")
@onready var goat_sound: AudioStreamPlayer3D = goat.get_node("GoatSound") if goat and goat.has_node("GoatSound") else null

func grab():
	super.grab()
	var timer = Timer.new()
	timer.wait_time = 1.0
	timer.one_shot = true
	timer.timeout.connect(_on_hotdog_timer_timeout)
	add_child(timer)
	timer.start()

func _on_hotdog_timer_timeout():
	model.visible = false
	# Spawn goat at Pos1
	goat.global_transform = pos1.global_transform
	goat.visible = true
	if goat_sound:
		goat_sound.play()

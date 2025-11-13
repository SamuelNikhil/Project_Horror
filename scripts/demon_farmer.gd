extends Node3D

@export var default_animation: String = "Walking"

@onready var anim_player: AnimationPlayer = $AnimationPlayer

func _ready():
	play_animation(default_animation)

func play_animation(anim_name: String):
	if anim_player.has_animation(anim_name):
		anim_player.play(anim_name)
	else:
		push_error("❌ Animation '" + anim_name + "' not found!")
		var all_anims = anim_player.get_animation_list()
		if !all_anims.is_empty():
			anim_player.play(all_anims[0])

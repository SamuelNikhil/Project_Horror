extends Node3D

@export var vignette_path: NodePath = NodePath("Control/Vignette")
@export var nightAmb_path: NodePath = NodePath("SoundEffects/Night")
@export var SoundSwap_Path: NodePath = NodePath("SoundsPos")
@export var GoatSpawn_Path: NodePath = NodePath("GoatSpawns")

@onready var protagonist: CharacterBody3D = owner.get_node_or_null("Protagonist")
@onready var black_screen: ColorRect = owner.get_node_or_null("Control/BlackScreen")
@onready var vignette: ColorRect = get_node_or_null(vignette_path)
@onready var night_node: AudioStreamPlayer3D = get_node_or_null(nightAmb_path)
@onready var Sound_Pos: Node3D = get_node_or_null(SoundSwap_Path)
@onready var Goat_Pos: Node3D = get_node_or_null(GoatSpawn_Path)

var sleep_paralysis_active: bool = false
var eye_flicker_shader: Shader = load("res://shader/eye_flicker.gdshader")

func _ready() -> void:
	pass


func _wake_player_from_bed() -> void:
	"""Wake player from bed and enable controls"""
	if not protagonist:
		return

	# Re-enable player controls
	protagonist.inputs_disabled = false

	# Set bed state to false
	if protagonist.has_method("set_bed_state"):
		protagonist.set_bed_state(false)

	# Enable water dispenser interaction for post-sleep paralysis
	_enable_water_dispenser_interaction()


func _switch_to_protagonist_camera() -> void:
	"""Switch camera from cutscene to protagonist camera"""
	if not protagonist:
		return

	# Get protagonist camera
	var protagonist_camera = protagonist.get_node_or_null("Camera3D")
	if protagonist_camera and protagonist_camera is Camera3D:
		protagonist_camera.current = true

func _show_eye_flicker_effect() -> void:
	"""Show eye flicker effect for 5 seconds during wake-up, synchronized with sleepParalysis_Wake animation"""
	if not vignette:
		return

	Sound_Pos.start_audio_sequence()
	Goat_Pos.start_goat_spawn_sequence()
	# Store original shader
	var original_material = vignette.material

	# Create new material with eye flicker shader
	var eye_material = ShaderMaterial.new()
	eye_material.shader = eye_flicker_shader

	# Apply the shader material
	vignette.material = eye_material
	vignette.visible = true

	# Play the sleepParalysis_Wake animation from Protagonist's AnimationPlayer
	if protagonist:
		var anim_player = protagonist.get_node_or_null("PlayerCam")
		if anim_player and anim_player is AnimationPlayer:
			anim_player.play("sleepParalysis_Wake")

	# Show eye flicker for 5 seconds (synchronized with animation)
	await get_tree().create_timer(5.0).timeout

	# Restore original material and hide
	vignette.material = original_material
	vignette.visible = false

func _enable_water_dispenser_interaction() -> void:
	"""Enable water dispenser interaction after sleep paralysis wake-up"""
	var water_dispenser = get_tree().current_scene.get_node_or_null("Water_dispenser")
	if not water_dispenser:
		return

	# Try to find child script with enable_interaction method
	for child in water_dispenser.get_children():
		if child.has_method("enable_interaction"):
			child.enable_interaction()
			return

	# Fallback: Check if water dispenser has enable_interaction_mode
	if water_dispenser.has_method("enable_interaction_mode") and water_dispenser.get("has_interaction_mode"):
		water_dispenser.enable_interaction_mode()

func fade_out_ambience() -> void:
	"""Fade out ambience audio immediately"""
	var ambience_node = get_tree().current_scene.get_node_or_null("SoundEffects/Ambience")
	if not ambience_node:
		return

	var tween = create_tween()
	tween.tween_property(ambience_node, "volume_db", -80, 1.0)
	await tween.finished
	ambience_node.stop()

func fade_in_night_audio() -> void:
	"""Fade in night audio immediately"""
	# Try multiple ways to find the night audio node
	var night_audio_node = null

	# Method 1: Get from owner (game_scene)
	if owner:
		night_audio_node = owner.get_node_or_null("SoundEffects/Night")

	# Method 2: Get from current scene
	if not night_audio_node:
		night_audio_node = get_tree().current_scene.get_node_or_null("SoundEffects/Night")

	# Method 3: Get from root scene
	if not night_audio_node:
		var root = get_tree().root.get_child(get_tree().root.get_child_count() - 1)
		night_audio_node = root.get_node_or_null("SoundEffects/Night")

	if not night_audio_node:
		return

	# Start at silent
	night_audio_node.volume_db = -80

	# Make sure it's not playing first
	if night_audio_node.playing:
		night_audio_node.stop()

	night_audio_node.play()

	# Fade in
	var tween = create_tween()
	tween.tween_property(night_audio_node, "volume_db", 0, 1.0)
	await tween.finished

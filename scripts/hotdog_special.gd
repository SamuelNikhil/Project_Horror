extends "res://scripts/grabbable_object.gd"

@onready var model = $HotdogModel
@onready var goat = get_node("/root/GameScene/goat")
@onready var pos1 = get_node("/root/GameScene/Goat Positions/Pos1")
@onready var goat_sound: AudioStreamPlayer3D = goat.get_node("GoatSound") if goat and goat.has_node("GoatSound") else null
@onready var dissolve_sound: AudioStreamPlayer3D = $"../../../SoundEffects/HotDog_Dissolve"
@onready var depo1 = get_node("/root/GameScene/Goat Despawn Points/DePos1")
@onready var out_light = get_node("/root/GameScene/Light/OutLight")
@onready var sleep_pos = get_node("/root/GameScene/ProtagonistPos/SleepPos")
@onready var wake_pos = get_node("/root/GameScene/ProtagonistPos/WakeUpPos")
@onready var vignette = get_node("/root/GameScene/Control/Vigentte")
@onready var protagonist = get_node("/root/GameScene/Protagonist")
@onready var sleep_system = _find_sleep_system()
@onready var knife: GrabbableObject = $"../../Knife"
@onready var cine_cams = get_node("/root/GameScene/Cine_Cams")
@onready var flicker_sound: AudioStreamPlayer3D = null  # Will load from music/HorrorEffect
@onready var task_manager = get_node("/root/GameScene/TaskManager")

# Dissolve shader material
var dissolve_material: ShaderMaterial = null
var dissolve_tween: Tween = null

var _has_been_grabbed: bool = false
var player_sleeping: bool = false

# Timer references for cleanup
var _grab_timer: Timer = null
var _effect_timer: Timer = null
var _glitch_timer: Timer = null
var _knife_enable_timer: Timer = null
var _flicker_timer: Timer = null
var _cutscene_freeze_timer: Timer = null
var _flicker_active: bool = false

func _ready():
	
	super._ready()
	if depo1 and depo1 is Area3D:
		depo1.monitoring = false  # Disable until goat spawns
		depo1.body_entered.connect(_on_depo1_body_entered)

	# Initially disable the knife (will be enabled after dream sequence)


	if knife and knife is RigidBody3D:
		knife.collision_layer = 0  # Make it non-grabbable initially

			# Keep it visible, just not interactable
	
	# Load flicker sound
	var flicker_audio_path = "res://music/HorrorEffects/flickeringlight.ogg"
	if ResourceLoader.exists(flicker_audio_path):
		flicker_sound = AudioStreamPlayer3D.new()
		flicker_sound.stream = load(flicker_audio_path)
		flicker_sound.bus = "SFX"
		add_child(flicker_sound)
	
	# Setup dissolve shader material
	_setup_dissolve_shader()
	
	# Connect to protagonist for interaction handling
	if protagonist and protagonist.has_signal("hotdog_interaction"):
		protagonist.hotdog_interaction.connect(_on_hotdog_interaction)

func _on_hotdog_interaction():
	# Handle E key press when hotdog is hovered
	grab()

func grab():
	# Override parent grab - don't pick up the hotdog
	# Instead, trigger dissolve animation in place
	
	_has_been_grabbed = true
	
	# FREEZE CAMERA during dissolve
	if protagonist:
		protagonist.inputs_disabled = true
	
	# Start 2-second dissolve animation
	_start_dissolve_animation()

func _setup_dissolve_shader():
	# Get the hotdog model
	model = get_node_or_null("HotdogModel")
	if not model:
		push_error("HotdogModel not found")
		return
	
	# Load the dissolve shader
	var shader = load("res://shaders/hotdog_dissolve.gdshader")
	if not shader:
		push_error("Dissolve shader not found at res://shaders/hotdog_dissolve.gdshader")
		return
	
	# Create material with shader (use ShaderMaterial for custom shaders in Godot 4.x)
	dissolve_material = ShaderMaterial.new()
	dissolve_material.shader = shader
	
	# Copy the albedo texture from the original material
	# Find the first MeshInstance3D in the model to get its material
	var mesh_instance = _find_mesh_instance(model)
	if mesh_instance and mesh_instance is MeshInstance3D:
		var original_material = mesh_instance.get_surface_override_material(0)
		if not original_material:
			# If no override material, get the mesh's default material
			original_material = mesh_instance.mesh.surface_get_material(0)
		
		if original_material and original_material is StandardMaterial3D:
			var albedo_texture = original_material.albedo_texture
			if albedo_texture:
				dissolve_material.set_shader_parameter("albedo_texture", albedo_texture)
				print("Copied albedo texture from original material to dissolve shader")
	
	# Apply to all meshes in the model
	_apply_material_to_meshes(model, dissolve_material)
	print("Dissolve shader setup complete")

func _find_mesh_instance(node: Node) -> MeshInstance3D:
	"""Recursively find the first MeshInstance3D in the node tree"""
	if node is MeshInstance3D:
		return node
	
	for child in node.get_children():
		var result = _find_mesh_instance(child)
		if result:
			return result
	
	return null

func _apply_material_to_meshes(node: Node, material: Material):
	"""Recursively apply material to all MeshInstance3D nodes"""
	if node is MeshInstance3D:
		node.set_surface_override_material(0, material)
	
	for child in node.get_children():
		_apply_material_to_meshes(child, material)

func _start_dissolve_animation():
	"""Start 2-second dissolve animation"""
	if not dissolve_material:
		push_error("Dissolve material not initialized")
		_on_dissolve_complete()
		return
	
	# PLAY DISSOLVE SOUND when animation starts
	if dissolve_sound:
		dissolve_sound.play()
	
	# Kill any existing tween
	if dissolve_tween and dissolve_tween.is_running():
		dissolve_tween.kill()
	
	# Tween the dissolve_amount from 0 to 1 over 2 seconds
	dissolve_tween = create_tween()
	dissolve_tween.set_trans(Tween.TRANS_LINEAR)
	dissolve_tween.tween_method(
		func(value: float): dissolve_material.set_shader_parameter("dissolve_amount", value),
		0.0,
		1.0,
		2.0
	)
	dissolve_tween.finished.connect(_on_dissolve_complete)

func _on_dissolve_complete():
	"""Called when dissolve animation completes - trigger goat spawn"""
	# Hide the model after dissolve
	model.visible = false
	
	# Disable collision so hotdog can't be detected anymore
	collision_layer = 0
	collision_mask = 0
	
	# Spawn goat at Pos1
	goat.global_transform = pos1.global_transform
	goat.visible = true
	if goat_sound:
		goat_sound.play()
	
	# Change OutLight to negative effect
	if out_light and out_light is Light3D:
		out_light.light_negative = true
	
	# Enable DePos1 monitoring now that goat has spawned
	if depo1 and depo1 is Area3D:
		depo1.monitoring = true
	
	# Re-enable player controls after goat spawn
	if protagonist:
		protagonist.inputs_disabled = false

func _on_depo1_body_entered(body):
	if body.name == "Protagonist":
		# KEEP GOAT VISIBLE (removed goat.visible = false)
		
		# DISABLE PLAYER MOVEMENT CONTROLS
		if protagonist:
			protagonist.inputs_disabled = true
		
		# Start GoatDream_Cutscene immediately (8 seconds)
		if cine_cams and cine_cams.has_node("AnimationPlayer"):
			var anim_player = cine_cams.get_node("AnimationPlayer")
			if anim_player.has_animation("GoatDream_Cutscene"):
				anim_player.play("GoatDream_Cutscene")
				
				# Disable protagonist camera and enable Cine_Cams camera
				if protagonist:
					var protagonist_camera = protagonist.get_node_or_null("Camera3D")
					if protagonist_camera and protagonist_camera is Camera3D:
						protagonist_camera.current = false
				
				# Enable Cine_Cams Cam1
				var cam1 = cine_cams.get_node_or_null("Cam1")
				if cam1 and cam1 is Camera3D:
					cam1.current = true
				
				# Timer to freeze camera at 8 seconds (cutscene end)
				_cutscene_freeze_timer = Timer.new()
				_cutscene_freeze_timer.wait_time = 8.0
				_cutscene_freeze_timer.one_shot = true
				_cutscene_freeze_timer.timeout.connect(_freeze_camera_at_cutscene_end)
				add_child(_cutscene_freeze_timer)
				_cutscene_freeze_timer.start()
		
		# Add reverb/delay effect for 10 seconds
		var reverb = AudioEffectReverb.new()
		reverb.room_size = 0.8
		reverb.damping = 0.3
		reverb.spread = 1.0
		reverb.hipass = 0.1
		var master_bus = AudioServer.get_bus_index("Master")
		AudioServer.add_bus_effect(master_bus, reverb)
		
		# Timer for 5 seconds to start OutLight flickering
		_flicker_timer = Timer.new()
		_flicker_timer.wait_time = 5.0
		_flicker_timer.one_shot = true
		_flicker_timer.timeout.connect(_start_outlight_flickering)
		add_child(_flicker_timer)
		_flicker_timer.start()
		
		# Timer for 10 seconds to trigger glitch
		_effect_timer = Timer.new()
		_effect_timer.wait_time = 10.0
		_effect_timer.one_shot = true
		_effect_timer.timeout.connect(_start_glitch_effect)
		add_child(_effect_timer)
		_effect_timer.start()

func _freeze_camera_at_cutscene_end():
	# Clean up cutscene freeze timer
	if _cutscene_freeze_timer:
		_cutscene_freeze_timer.queue_free()
		_cutscene_freeze_timer = null
	
	# Stop the animation to freeze camera at 8-second position
	if cine_cams and cine_cams.has_node("AnimationPlayer"):
		var anim_player = cine_cams.get_node("AnimationPlayer")
		if anim_player.is_playing():
			anim_player.pause()

func _start_outlight_flickering():
	# Clean up flicker timer
	if _flicker_timer:
		_flicker_timer.queue_free()
		_flicker_timer = null
	
	_flicker_active = true
	
	# Play flicker sound
	if flicker_sound:
		flicker_sound.play()
	
	# Start flickering effect (toggle light visibility rapidly)
	_flicker_outlight()

func _flicker_outlight():
	if not _flicker_active or not out_light:
		return
	
	# Toggle light visibility for flicker effect
	out_light.visible = not out_light.visible
	
	# Continue flickering with random intervals
	var flicker_interval = randf_range(0.05, 0.15)
	await get_tree().create_timer(flicker_interval).timeout
	
	if _flicker_active:
		_flicker_outlight()

func _start_glitch_effect():
	# Clean up effect timer
	if _effect_timer:
		_effect_timer.queue_free()
		_effect_timer = null

	# Ensure the dinner task label hides immediately when the black screen begins
	if task_manager and task_manager.has_method("_hide_task_label_immediate"):
		task_manager._hide_task_label_immediate()
		print("Task label hidden immediately for dinner task during 10s black screen")
	
	# Remove reverb effect
	var master_bus = AudioServer.get_bus_index("Master")
	if AudioServer.get_bus_effect_count(master_bus) > 0:
		AudioServer.remove_bus_effect(master_bus, 0)
	
	# REMOVE DREAM SHADER when black screen appears
	if vignette and vignette is ColorRect:
		vignette.material = null  # Remove shader material
	
	# Glitch/black screen effect - mute all sounds for 1 second
	AudioServer.set_bus_volume_db(master_bus, -80)
	
	# Create black screen overlay
	var black_screen = ColorRect.new()
	black_screen.color = Color(0, 0, 0, 1)
	black_screen.size = get_viewport().size
	get_tree().root.add_child(black_screen)
	
	# Timer for 1 second glitch
	_glitch_timer = Timer.new()
	_glitch_timer.wait_time = 1.0
	_glitch_timer.one_shot = true
	_glitch_timer.timeout.connect(_wake_up.bind(black_screen))
	add_child(_glitch_timer)
	_glitch_timer.start()

func _wake_up(black_screen):
	# Clean up glitch timer
	if _glitch_timer:
		_glitch_timer.queue_free()
		_glitch_timer = null
	
	# Remove black screen
	black_screen.queue_free()
	
	# Unmute sounds
	var master_bus = AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(master_bus, 0)
	
	if goat_sound and goat_sound.playing:
		goat_sound.stop()
	
	# Stop OutLight flickering (keep negative effect for now)
	_flicker_active = false
	if out_light and out_light is Light3D:
		out_light.visible = true  # Ensure light is visible after flickering
	
	# Manually put player to sleep (mimic sleep system behavior)
	if protagonist and sleep_pos:
		protagonist.velocity = Vector3.ZERO
		protagonist.global_position = sleep_pos.global_position
		protagonist.global_rotation = sleep_pos.global_rotation
		
		var sleep_euler: Vector3 = sleep_pos.global_rotation
		if "camera_rotation_y" in protagonist:
			protagonist.camera_rotation_y = sleep_euler.y
		if "camera_rotation_x" in protagonist:
			protagonist.camera_rotation_x = 0.0
		if protagonist.has_method("set_bed_state"):
			protagonist.set_bed_state(true)
		
		# Set as sleeping for wake-up handling
		player_sleeping = true
	
	# IMMEDIATELY start WakeUp_Cutscene (2.5 seconds)
	if cine_cams and cine_cams.has_node("AnimationPlayer"):
		var anim_player = cine_cams.get_node("AnimationPlayer")
		if anim_player.has_animation("WakeUp_Cutscene"):
			anim_player.play("WakeUp_Cutscene")
			
			# Wait for animation to complete before enabling input
			await anim_player.animation_finished
			
			# Re-enable protagonist camera after cutscene
			if protagonist:
				var protagonist_camera = protagonist.get_node_or_null("Camera3D")
				if protagonist_camera and protagonist_camera is Camera3D:
					protagonist_camera.current = true
			
			# NOW enable input processing for wake-up
			set_process_input(true)
	else:
		# Fallback if cutscene not found
		set_process_input(true)
	
	# Change vignette back to normal
	# Removed color setting to keep default white vignette

func _input(event):
	if event.is_action_pressed("grab") and player_sleeping:
		_wake_player_from_dream()

func _wake_player_from_dream():
	if not protagonist:
		return
	
	# FLAG: Disable goat and its sound when player wakes up from dream
	if goat:
		goat.visible = false
	
	if goat_sound and goat_sound.playing:
		goat_sound.stop()
	
	# Wake up - move to wake position
	var target_transform: Transform3D
	if wake_pos:
		target_transform = wake_pos.global_transform
	else:
		return
	
	protagonist.velocity = Vector3.ZERO
	protagonist.global_position = target_transform.origin
	protagonist.global_rotation = target_transform.basis.get_euler()
	
	var target_euler := target_transform.basis.get_euler()
	if "camera_rotation_y" in protagonist:
		protagonist.camera_rotation_y = target_euler.y
	if "camera_rotation_x" in protagonist:
		protagonist.camera_rotation_x = 0.0
	if protagonist.has_method("set_bed_state"):
		protagonist.set_bed_state(false)
	
	# Revert OutLight to normal (remove negative effect)
	if out_light and out_light is Light3D:
		out_light.light_negative = false
	
	player_sleeping = false
	set_process_input(false)
	
	# Start 15-second timer to enable knife flow
	_knife_enable_timer = Timer.new()
	_knife_enable_timer.wait_time = 15.0
	_knife_enable_timer.one_shot = true
	_knife_enable_timer.timeout.connect(_enable_knife_flow)
	add_child(_knife_enable_timer)
	_knife_enable_timer.start()
	
	# Disable DePos1 after wake-up
	if depo1 and depo1 is Area3D:
		depo1.monitoring = false

func _enable_knife_flow():
	# Clean up knife timer
	if _knife_enable_timer:
		_knife_enable_timer.queue_free()
		_knife_enable_timer = null
	
	# Find and enable the knife object (make it interactable)
	if knife and knife is RigidBody3D:
		knife.collision_layer = 1  # Make it grabbable
		knife.collision_mask = 1
	
	# Advance to the apple preparation task
	if task_manager and task_manager.has_method("_advance_to_next_task"):
		task_manager._advance_to_next_task()
		if task_manager.has_method("_animate_task_fade_in"):
			task_manager._animate_task_fade_in()

func _find_sleep_system():
	var game_scene = get_tree().root.get_node_or_null("GameScene")
	if not game_scene:
		return null
	
	# Prefer finding by script resource so name doesn't matter
	for child in game_scene.get_children():
		var node = child
		if node.get_script() and node.get_script().resource_path.ends_with("sleep_system.gd"):
			return node
	
	# Fallback: search by name if script lookup fails
	var by_name = game_scene.find_child("SleepSystem", true, false)
	return by_name

func _exit_tree():
	# Clean up all timers when node is destroyed
	_cleanup_timers()

func _cleanup_timers():
	if _grab_timer:
		_grab_timer.queue_free()
		_grab_timer = null
	if _effect_timer:
		_effect_timer.queue_free()
		_effect_timer = null
	if _glitch_timer:
		_glitch_timer.queue_free()
		_glitch_timer = null
	if _knife_enable_timer:
		_knife_enable_timer.queue_free()
		_knife_enable_timer = null
	if _flicker_timer:
		_flicker_timer.queue_free()
		_flicker_timer = null
	if _cutscene_freeze_timer:
		_cutscene_freeze_timer.queue_free()
		_cutscene_freeze_timer = null
	if dissolve_tween and dissolve_tween.is_running():
		dissolve_tween.kill()
		dissolve_tween = null

func can_be_grabbed() -> bool:
	return false  # Hotdog grab functionality disabled

func has_been_grabbed() -> bool:
	return _has_been_grabbed

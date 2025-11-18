extends "res://scripts/grabbable_object.gd"

@onready var model = $HotdogModel
@onready var goat = get_node("/root/GameScene/goat")
@onready var pos1 = get_node("/root/GameScene/Goat Positions/Pos1")
@onready var goat_sound: AudioStreamPlayer3D = goat.get_node("GoatSound") if goat and goat.has_node("GoatSound") else null
@onready var depo1 = get_node("/root/GameScene/Goat Despawn Points/DePos1")
@onready var out_light = get_node("/root/GameScene/Light/OutLight")
@onready var sleep_pos = get_node("/root/GameScene/ProtagonistPos/SleepPos")
@onready var wake_pos = get_node("/root/GameScene/ProtagonistPos/WakeUpPos")
@onready var vignette = get_node("/root/GameScene/Control/Vigentte")
@onready var protagonist = get_node("/root/GameScene/Protagonist")
@onready var sleep_system = _find_sleep_system()
@onready var knife: GrabbableObject = $"../../Knife"

var _has_been_grabbed: bool = false
var player_sleeping: bool = false

# Timer references for cleanup
var _grab_timer: Timer = null
var _effect_timer: Timer = null
var _glitch_timer: Timer = null
var _knife_enable_timer: Timer = null

func _ready():
	
	super._ready()
	if depo1 and depo1 is Area3D:
		depo1.monitoring = false  # Disable until goat spawns
		depo1.body_entered.connect(_on_depo1_body_entered)

	# Initially disable the knife (will be enabled after dream sequence)


	if knife and knife is RigidBody3D:
		knife.collision_layer = 0  # Make it non-grabbable initially

		# Keep it visible, just not interactable
		print("Knife initially non-interactable - will be enabled after goat dream")

func grab():
	super.grab()
	_has_been_grabbed = true
	_grab_timer = Timer.new()
	_grab_timer.wait_time = 1.0
	_grab_timer.one_shot = true
	_grab_timer.timeout.connect(_on_hotdog_timer_timeout)
	add_child(_grab_timer)
	_grab_timer.start()

func _on_hotdog_timer_timeout():
	# Clean up grab timer
	if _grab_timer:
		_grab_timer.queue_free()
		_grab_timer = null
	
	model.visible = false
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

func _on_depo1_body_entered(body):
	if body.name == "Protagonist":
		goat.visible = false
		
		# Add reverb/delay effect for 10 seconds
		var reverb = AudioEffectReverb.new()
		reverb.room_size = 0.8
		reverb.damping = 0.3
		reverb.spread = 1.0
		reverb.hipass = 0.1
		var master_bus = AudioServer.get_bus_index("Master")
		AudioServer.add_bus_effect(master_bus, reverb)
		
		# Timer for 10 seconds to trigger glitch
		_effect_timer = Timer.new()
		_effect_timer.wait_time = 10.0
		_effect_timer.one_shot = true
		_effect_timer.timeout.connect(_start_glitch_effect)
		add_child(_effect_timer)
		_effect_timer.start()

func _start_glitch_effect():
	# Clean up effect timer
	if _effect_timer:
		_effect_timer.queue_free()
		_effect_timer = null
	
	# Remove reverb effect
	var master_bus = AudioServer.get_bus_index("Master")
	if AudioServer.get_bus_effect_count(master_bus) > 0:
		AudioServer.remove_bus_effect(master_bus, 0)
	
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
	
	# Revert OutLight to normal
	if out_light and out_light is Light3D:
		out_light.light_negative = false
	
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
	
	# Enable input processing for wake-up
	set_process_input(true)
	
	# Change vignette back to normal
	if vignette:
		vignette.color = Color(0.12955853, 0.12955844, 0.12955844, 0.47058824)

func _input(event):
	if event.is_action_pressed("grab") and player_sleeping:
		_wake_player_from_dream()

func _wake_player_from_dream():
	if not protagonist:
		return
	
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
	
	player_sleeping = false
	set_process_input(false)
	
	# Start 15-second timer to enable knife flow
	_knife_enable_timer = Timer.new()
	_knife_enable_timer.wait_time = 15.0
	_knife_enable_timer.one_shot = true
	_knife_enable_timer.timeout.connect(_enable_knife_flow)
	add_child(_knife_enable_timer)
	_knife_enable_timer.start()
	print("Started 15-second timer to enable knife flow")
	
	# Disable DePos1 after wake-up
	if depo1 and depo1 is Area3D:
		depo1.monitoring = false

func _enable_knife_flow():
	# Clean up knife timer
	if _knife_enable_timer:
		_knife_enable_timer.queue_free()
		_knife_enable_timer = null
	
	print("15-second timer complete - enabling knife flow")
	
	# Find and enable the knife object (make it interactable)
	if knife and knife is RigidBody3D:
		knife.collision_layer = 1  # Make it grabbable
		knife.collision_mask = 1
		print("Knife now interactable for apple slicing flow")
	else:
		push_error("Knife object not found at GameScene/Kitchen/Knife")
	
	# Advance to the apple preparation task
	var task_manager = get_tree().root.get_node_or_null("GameScene/TaskManager")
	if task_manager and task_manager.has_method("_advance_to_next_task"):
		task_manager._advance_to_next_task()
		if task_manager.has_method("_animate_task_fade_in"):
			task_manager._animate_task_fade_in()
		print("Advanced to apple preparation task")
	else:
		push_error("TaskManager not found or missing _advance_to_next_task method")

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

func has_been_grabbed() -> bool:
	return _has_been_grabbed

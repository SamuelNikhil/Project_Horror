extends Node

@onready var cam_1: Camera3D = $Cam1
@onready var owl: Node3D = $owl
@onready var owl_anim: AnimationPlayer = $owl/AnimationPlayer
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var protagonist: CharacterBody3D = get_tree().root.get_node_or_null("GameScene/Protagonist")
@onready var black_screen: ColorRect = get_tree().root.get_node_or_null("GameScene/Control/BlackScreen")
@onready var sliced_apple: Node3D = $"../Kitchen/Plate/slicedApple"
@onready var sliced_apple_2: Node3D = $"../Kitchen/Plate/slicedApple2"
@onready var owl_spot_light: SpotLight3D = $OwlSpotLight
@onready var task_manager = get_tree().root.get_node_or_null("GameScene/TaskManager")
@onready var sleep_system = get_tree().root.get_node_or_null("GameScene/SleepSystem")
@onready var sleep_cutscene: SpotLight3D = $SleepCutscene
@onready var time_label: Label = get_tree().root.get_node_or_null("GameScene/Control/Time")

var fade_state: int = 0  # 0 = idle, 1 = fading in, 2 = fading out
var owl_anim_timer: Timer = null
var end_cutscene_timer: Timer = null
var current_cutscene: String = ""  # "owl" or "sleep"
var sleep_cutscene_played: bool = false  # Flag to prevent sleep cutscene from playing multiple times
var sleep_paralysis_active: bool = false  # Flag to track if sleep paralysis is currently active

@onready var sleep_paralysis_manager: Node = get_tree().root.get_node_or_null("GameScene/SleepParalysisManager")

func _ready() -> void:
	cam_1.current = false
	owl.visible = false
	owl_spot_light.visible = false
	sleep_cutscene.visible = false
	
	# Create timer for owl animation delay
	owl_anim_timer = Timer.new()
	owl_anim_timer.one_shot = true
	owl_anim_timer.timeout.connect(_on_owl_anim_timer_timeout)
	add_child(owl_anim_timer)
	
	# Create timer for end of cutscene (1 second after cutscene ends)
	end_cutscene_timer = Timer.new()
	end_cutscene_timer.one_shot = true
	end_cutscene_timer.timeout.connect(_on_end_cutscene_timer_timeout)
	add_child(end_cutscene_timer)

func _physics_process(_delta: float) -> void:
	# Cutscene is now triggered externally by plate.gd
	pass

func _start_fade_sequence() -> void:
	if not black_screen:
		print("WARNING: BlackScreen not found, playing cutscene directly")
		_play_cutscene()
		return
	
	print("Starting immediate fade in to black")
	fade_state = 1  # Start fading in
	
	# Ensure black screen is set up correctly
	black_screen.visible = true
	black_screen.color = Color(0, 0, 0, 0)  # Start fully transparent
	
	var tween = create_tween()
	tween.tween_property(black_screen, "color:a", 1.0, 0.5)  # Fade to fully black over 0.5 seconds
	tween.finished.connect(_on_fade_in_complete)
	print("Black screen fade started - alpha: ", black_screen.color.a)
	

func _on_fade_in_complete() -> void:
	# Hide sliced apples immediately when fade starts
	sliced_apple.visible = false
	sliced_apple_2.visible = false
	# Start 3-second timer
	var hold_timer = Timer.new()
	hold_timer.wait_time = 3.0
	hold_timer.one_shot = true
	hold_timer.timeout.connect(_on_hold_timer_timeout)
	add_child(hold_timer)
	hold_timer.start()

func _on_hold_timer_timeout() -> void:
	fade_state = 2  # Start fading out
	var tween = create_tween()
	tween.tween_property(black_screen, "color:a", 0.0, 0.5)  # Fade out over 0.5 seconds
	tween.finished.connect(_on_fade_out_complete)
	
	# Start cutscene when fade out begins
	_play_cutscene()

func _on_fade_out_complete() -> void:
	fade_state = 0  # Fade complete
	black_screen.visible = false
	# Cutscene is already playing, no need to start it again

func start_cutscene_sequence() -> void:
	_start_fade_sequence()

func start_sleep_cutscene_sequence() -> void:
	# Check if sleep cutscene has already been played
	if sleep_cutscene_played:
		print("Sleep cutscene already played - skipping")
		return
	
	_start_sleep_fade_sequence()

func _start_sleep_fade_sequence() -> void:
	if not black_screen:
		_play_sleep_cutscene()
		return
	
	fade_state = 1  # Start fading in
	
	# Ensure black screen is set up correctly
	black_screen.visible = true
	black_screen.color = Color(0, 0, 0, 0)  # Start fully transparent
	
	var tween = create_tween()
	tween.tween_property(black_screen, "color:a", 1.0, 0.5)  # Fade to fully black over 0.5 seconds
	tween.finished.connect(_on_sleep_fade_in_complete)

func _on_sleep_fade_in_complete() -> void:
	# Start 3-second timer
	var hold_timer = Timer.new()
	hold_timer.wait_time = 3.0
	hold_timer.one_shot = true
	hold_timer.timeout.connect(_on_sleep_hold_timer_timeout)
	add_child(hold_timer)
	hold_timer.start()

func _on_sleep_hold_timer_timeout() -> void:
	fade_state = 2  # Start fading out
	var tween = create_tween()
	tween.tween_property(black_screen, "color:a", 0.0, 0.8)  # Fade out over 0.8 seconds
	tween.finished.connect(_on_sleep_fade_out_complete)

func _on_sleep_fade_out_complete() -> void:
	fade_state = 0  # Fade complete
	black_screen.visible = false
	# Start sleep cutscene
	_play_sleep_cutscene()

func _on_owl_anim_timer_timeout() -> void:
	if owl_anim:
		owl_anim.play("OwlAnim")

func _on_end_cutscene_timer_timeout() -> void:
	if current_cutscene == "owl":
		# For owl cutscene: add 1-second blackout, then advance to task
		if black_screen:
			black_screen.visible = true
			black_screen.color = Color(0, 0, 0, 1)  # Instantly black
			
			# Wait 1 second, then switch back to player and advance task
			await get_tree().create_timer(1.0).timeout
			black_screen.visible = false
		
		_switch_back_to_player()
		_on_final_fade_complete()
		return
	
	# For sleep cutscene: show Time label and 5-second blackout
	
	if not black_screen:
		print("ERROR: BlackScreen not found for end sequence")
		_switch_back_to_player()
		return
	
	# Set time label to "Time : 1:11Am" with fade in animation
	if time_label:
		time_label.text = "Time : 1:11Am"
		time_label.visible = true
		time_label.modulate.a = 0.0  # Start transparent
		var time_label_tween = create_tween()
		time_label_tween.tween_property(time_label, "modulate:a", 1.0, 2.0)  # Fade in over 2 seconds
	
	# Immediately start 5-second fade to black (instead of instant black + 2-second hold)
	black_screen.visible = true
	black_screen.color = Color(0, 0, 0, 0)  # Start transparent
	
	var tween = create_tween()
	tween.tween_property(black_screen, "color:a", 1.0, 5.0)  # Fade to fully black over 5 seconds
	tween.finished.connect(_on_sleep_black_screen_complete)

func _on_sleep_black_screen_complete() -> void:
	# Hide time label when dream sequence starts
	if time_label:
		time_label.visible = false
	
	# Switch back to player camera and start dream sequence
	_switch_back_to_player()
	
	# Start the dream sequence (this is where the dream begins)
	if current_cutscene == "sleep":
		_start_dream_sequence()
	
	current_cutscene = ""  # Reset

func _on_final_fade_complete() -> void:
	if black_screen:
		black_screen.visible = false
	
	if current_cutscene == "owl":
		# Disable sliced apples (make them non-interactable)
		_disable_sliced_apples()
		
		# Start 15-second timer to advance to "Time to Sleep" task
		var task_timer = Timer.new()
		task_timer.wait_time = 15.0
		task_timer.one_shot = true
		task_timer.timeout.connect(_on_owl_cutscene_task_timer_timeout)
		add_child(task_timer)
		task_timer.start()
		
		# Mark the owl cutscene as played to prevent it from triggering again
		if task_manager and task_manager.plate and task_manager.plate.has_method("mark_owl_cutscene_played"):
			task_manager.plate.mark_owl_cutscene_played()
	elif current_cutscene == "sleep":
		# Start pre-sleep paralysis dream sequence instead of putting player to sleep
		_start_dream_sequence()
	
	current_cutscene = ""  # Reset

func _on_owl_cutscene_task_timer_timeout() -> void:
	# Advance to the next task (Time to Sleep)
	if task_manager and task_manager.has_method("_advance_to_next_task"):
		task_manager._advance_to_next_task()
		if task_manager.has_method("_animate_task_fade_in"):
			task_manager._animate_task_fade_in()

func _reposition_player_to_stand() -> void:
	if not protagonist:
		return
	
	# Find the chair node with sit_system script
	var chair_node = _find_chair_node()
	if not chair_node:
		push_error("Chair node with sit_system script not found")
		return
	
	# Access the stand_position from the chair node
	if not "stand_position" in chair_node:
		push_error("stand_position not found in chair node")
		return
	
	var stand_position = chair_node.stand_position
	if not stand_position:
		push_error("stand_position is null in chair node")
		return
	
	# Reposition player to stand position
	var stand_transform: Transform3D = stand_position.global_transform
	protagonist.velocity = Vector3.ZERO
	protagonist.global_position = stand_transform.origin
	protagonist.global_rotation = stand_transform.basis.get_euler()
	
	var stand_euler: Vector3 = stand_transform.basis.get_euler()
	if "camera_rotation_y" in protagonist:
		protagonist.camera_rotation_y = stand_euler.y
	if "camera_rotation_x" in protagonist:
		protagonist.camera_rotation_x = 0.0
	
	# Set chair state to false to disable sitting
	if protagonist.has_method("set_chair_state"):
		protagonist.set_chair_state(false)
	
	# Disable chair interaction by removing collision
	if chair_node and chair_node is CollisionObject3D:
		chair_node.collision_layer = 0
		chair_node.collision_mask = 0

func _find_chair_node() -> Node:
	# Find all nodes with sit_system script
	var all_nodes = get_tree().root.get_children()
	for node in all_nodes:
		var chairs = _find_chairs_recursive(node)
		if chairs.size() > 0:
			return chairs[0]  # Return first chair found
	return null

func _find_chairs_recursive(node: Node) -> Array:
	var chairs = []
	if node.get_script() != null:
		var script_path = node.get_script().resource_path
		if "sit_system.gd" in script_path:
			chairs.append(node)
	
	for child in node.get_children():
		chairs.append_array(_find_chairs_recursive(child))
	
	return chairs

func _disable_sliced_apples() -> void:
	# Find and disable both sliced apples (already hidden, just disable collision)
	var sliced_apple1 = get_tree().root.get_node_or_null("GameScene/Kitchen/Plate/slicedApple")
	var sliced_apple2 = get_tree().root.get_node_or_null("GameScene/Kitchen/Plate/slicedApple2")
	
	if sliced_apple1 and sliced_apple1 is RigidBody3D:
		sliced_apple1.collision_layer = 0
		sliced_apple1.collision_mask = 0
	
	if sliced_apple2 and sliced_apple2 is RigidBody3D:
		sliced_apple2.collision_layer = 0
		sliced_apple2.collision_mask = 0

func _switch_back_to_player() -> void:
	# Disable cutscene camera
	if cam_1:
		cam_1.current = false
	
	# Enable protagonist camera
	if protagonist:
		var protagonist_camera = protagonist.get_node_or_null("Camera3D")
		if protagonist_camera and protagonist_camera is Camera3D:
			protagonist_camera.current = true
	
	# Re-enable player controls
	if protagonist:
		protagonist.inputs_disabled = false
	
	# Hide owl if owl cutscene
	if current_cutscene == "owl":
		if owl:
			owl.visible = false
			owl_spot_light.visible = false
	
	# Hide owl if owl cutscene
	if current_cutscene == "sleep":
		sleep_cutscene.visible = false
	
func _play_sleep_cutscene() -> void:
	current_cutscene = "sleep"
	
	# Mark sleep cutscene as played
	sleep_cutscene_played = true
	
	# Close any open doors silently before starting cutscene
	_close_all_doors_silently()
	
	# Fade out "Time to Sleep" task before starting cutscene
	if task_manager and task_manager.has_method("_animate_task_fade_out"):
		task_manager._animate_task_fade_out()
	
	# Disable player controls
	if protagonist:
		protagonist.inputs_disabled = true
	
	# Switch to cutscene camera
	if cam_1:
		cam_1.current = true
	
	# Play the sleep cutscene animation
	var cutscene_length: float = 0.0
	if animation_player:
		animation_player.play("SleepCutscene")
		sleep_cutscene.visible = true
		if animation_player.has_animation("SleepCutscene"):
			cutscene_length = animation_player.get_animation("SleepCutscene").length
	
	# Start timer for end of cutscene (animation length + 1 second)
	if end_cutscene_timer and cutscene_length > 0:
		end_cutscene_timer.start(cutscene_length + 1.0)

func _play_cutscene() -> void:
	current_cutscene = "owl"
	# Disable player controls
	if protagonist:
		protagonist.inputs_disabled = true
	
	# Disable protagonist camera first
	if protagonist:
		var protagonist_camera = protagonist.get_node_or_null("Camera3D")
		if protagonist_camera and protagonist_camera is Camera3D:
			protagonist_camera.current = false
	
	# Switch to cutscene camera
	if cam_1:
		cam_1.current = true
	
	# Make owl visible
	if owl:
		owl.visible = true
		owl_spot_light.visible = true
	
	# Play the cutscene animation
	var cutscene_length: float = 0.0
	if animation_player:
		animation_player.play("Owl_Cutscene")
		if animation_player.has_animation("Owl_Cutscene"):
			cutscene_length = animation_player.get_animation("Owl_Cutscene").length
	
	# Start 11-second timer for owl animation
	if owl_anim_timer:
		owl_anim_timer.start(11.0)
	
	# Start timer for end of cutscene (animation length + 1 second)
	if end_cutscene_timer and cutscene_length > 0:
		end_cutscene_timer.start(cutscene_length + 1.0)

func _start_dream_sequence() -> void:
	
	# First, put player in bed for 5 seconds before dream starts
	_put_player_in_bed_for_delay()
	
	# Start footsteps immediately after cutscene
	var dream_manager = get_tree().root.get_node_or_null("GameScene/PreDreamManager")
	if dream_manager and dream_manager.has_method("start_eye_opening_sequence"):
		dream_manager.start_eye_opening_sequence()
	
	# Wait 5 seconds for eye opening sequence
	await get_tree().create_timer(5.0).timeout
	
	# Add black screen transition before dream starts
	if black_screen:
		black_screen.visible = true
		black_screen.color = Color(0, 0, 0, 0)  # Start transparent
		
		# Quick fade to black
		var tween = create_tween()
		tween.tween_property(black_screen, "color:a", 1.0, 0.5)  # Fade to black over 0.5s
		await tween.finished
		
		# Hold black for 1 second
		await get_tree().create_timer(1.0).timeout
		
		# Fade out from black
		tween = create_tween()
		tween.tween_property(black_screen, "color:a", 0.0, 0.5)  # Fade to transparent over 0.5s
		await tween.finished
		
		black_screen.visible = false
	
	# Then start the actual dream sequence
	if dream_manager and dream_manager.has_method("start_dream_sequence"):
		dream_manager.start_dream_sequence()

func _put_player_in_bed_for_delay():
	"""Position player in bed for the 5-second delay before dream starts"""
	var player = get_tree().root.get_node_or_null("GameScene/Protagonist")
	if not player:
		return
		
	# Find bed and position player like sleep system does
	var bed = get_tree().root.get_node_or_null("GameScene/bed")
	if bed and bed.has_node("StaticBody3D"):
		var sleep_pos_path = bed.get_node("StaticBody3D").sleep_position_path
		var sleep_pos = bed.get_node_or_null(sleep_pos_path)
		if sleep_pos:
			var sleep_transform = sleep_pos.global_transform
			player.velocity = Vector3.ZERO
			player.global_position = sleep_transform.origin
			player.global_rotation = sleep_transform.basis.get_euler()

			# Set camera rotations like sleep system
			var sleep_euler = sleep_transform.basis.get_euler()
			if "camera_rotation_y" in player:
				player.camera_rotation_y = sleep_euler.y
			if "camera_rotation_x" in player:
				player.camera_rotation_x = 0.0

	# Apply bed state for the delay period
	if player.has_method("set_bed_state"):
		player.set_bed_state(true)
	else:
		player.inputs_disabled = true

func _close_all_doors_silently() -> void:
	"""Close all open doors in the scene without playing sound"""
	var all_doors = get_tree().root.find_children("*", "Node3D", true, false).filter(
		func(node): return node.get_script() != null and "door_trigger.gd" in node.get_script().resource_path.to_lower()
	)
	
	var closed_count = 0
	for door in all_doors:
		if door.has_method("close_door_silent") and door.is_door_open:
			door.close_door_silent()
			closed_count += 1
	

func start_sleep_paralysis() -> void:
	"""Start sleep paralysis sequence - player can't move for 2-3 minutes with horror elements"""
	sleep_paralysis_active = true  # Set flag to prevent wake-up

	# Ensure player stays frozen
	if protagonist:
		protagonist.inputs_disabled = true

	# Start the sleep paralysis horror system
	if sleep_paralysis_manager and sleep_paralysis_manager.has_method("start_sleep_paralysis"):
		sleep_paralysis_manager.start_sleep_paralysis()

		# Fallback: simple timer if manager not available
		var paralysis_timer = Timer.new()
		paralysis_timer.one_shot = true
		paralysis_timer.wait_time = 150.0  # 2.5 minutes
		paralysis_timer.timeout.connect(_on_sleep_paralysis_end)
		add_child(paralysis_timer)
		paralysis_timer.start()

func _on_sleep_paralysis_end() -> void:
	"""Called when sleep paralysis ends - show black screen before returning to normal"""
	sleep_paralysis_active = false  # Reset flag to allow wake-up

	# End the sleep paralysis horror system
	if sleep_paralysis_manager and sleep_paralysis_manager.has_method("end_sleep_paralysis"):
		sleep_paralysis_manager.end_sleep_paralysis()

	# Show black screen transition
	if black_screen:
		black_screen.visible = true
		black_screen.color = Color(0, 0, 0, 1)  # Instantly black
		
		# CLOSE DOOR SILENTLY DURING BLACK SCREEN
		_close_all_doors_silently()
		
		# Hold black screen for 2 seconds
		await get_tree().create_timer(2.0).timeout
		
		# Stop goat sound AFTER black screen hold
		var goat = get_tree().root.get_node_or_null("GameScene/goat")
		if goat and goat.get_node_or_null("GoatSound"):
			var goat_sound = goat.get_node("GoatSound")
			if goat_sound.playing:
				goat_sound.stop()
		
		# Fade out black screen
		var tween = create_tween()
		tween.tween_property(black_screen, "color:a", 0.0, 1.0)  # Fade to transparent over 1 second
		await tween.finished
		
		black_screen.visible = false

	# Re-enable player controls (they can now interact with bed to wake up)
	if protagonist:
		protagonist.inputs_disabled = false

func trigger_goat_black_screen() -> void:
	"""Trigger immediate black screen when goat reaches DePos2"""
	# IMMEDIATE BLACK SCREEN - no fade, just instant black
	if black_screen:
		black_screen.visible = true
		black_screen.color = Color(0, 0, 0, 1)  # Instantly black
	
	# Stop all sleep paralysis audio and timers immediately
	if sleep_paralysis_manager and sleep_paralysis_manager.has_method("stop_all_audio_and_timers"):
		sleep_paralysis_manager.stop_all_audio_and_timers()
	
	# Stop goat sound IMMEDIATELY when black screen appears
	var goat = get_tree().root.get_node_or_null("GameScene/goat")
	if goat and goat.get_node_or_null("GoatSound"):
		var goat_sound = goat.get_node("GoatSound")
		if goat_sound.playing:
			goat_sound.stop()
	
	# FORCE STOP FARMER FOOTSTEPS - ensure they stop before black screen
	if sleep_paralysis_manager and sleep_paralysis_manager.has_method("_stop_farmer_footstep_sequence"):
		sleep_paralysis_manager._stop_farmer_footstep_sequence()
	
	# CONDITION: Flag and stop FarmerSound directly if it exists
	var jumpscare_farmer = get_tree().root.get_node_or_null("GameScene/Goat Despawn Points/JumpscareFarmer")
	if jumpscare_farmer and jumpscare_farmer.has_node("FarmerSound"):
		var farmer_sound = jumpscare_farmer.get_node("FarmerSound")
		if farmer_sound.playing:
			farmer_sound.stop()
	
	# Set sleep paralysis inactive
	sleep_paralysis_active = false
	
	# Hold black screen for 2 seconds then wake up
	await get_tree().create_timer(2.0).timeout
	
	# Close door silently
	_close_all_doors_silently()
	
	# Hide canvas to show game world
	if sleep_paralysis_manager and sleep_paralysis_manager.get("sleep_paralysis_canvas"):
		var canvas = sleep_paralysis_manager.sleep_paralysis_canvas
		canvas.visible = false
	
	# Fade out black screen
	if black_screen:
		var tween = create_tween()
		tween.tween_property(black_screen, "color:a", 0.0, 1.0)  # Fade to transparent over 1 second
		await tween.finished
		black_screen.visible = false
	
	# Re-enable player controls
	if protagonist:
		protagonist.inputs_disabled = false

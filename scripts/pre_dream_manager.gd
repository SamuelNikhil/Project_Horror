extends Node

@onready var protagonist: CharacterBody3D = get_tree().root.get_node_or_null("GameScene/Protagonist")
@onready var task_manager = get_tree().root.get_node_or_null("GameScene/TaskManager")
@onready var cine_cams = get_tree().root.get_node_or_null("GameScene/Cine_Cams")

# Dream sequence nodes
@onready var dream_canvas: CanvasLayer = $DreamCanvas
@onready var dream_shader: ColorRect = $DreamCanvas/DreamShader
@onready var footsteps_audio: AudioStreamPlayer = $FootstepsAudio
@onready var creepy_figure: Node3D = $CreepyFigure
@onready var door_area: Area3D = $DoorArea # Local door area for proximity detection

# Door detection
var door_triggers: Array = []
var initial_door_states: Dictionary = {}
var jumpscare_farmer_area: Area3D = null
# Dream state
var dream_active: bool = false
var footsteps_timer: Timer
var dream_timer: Timer
var door_opened: bool = false
var jumpscare_triggered: bool = false

# Dream shader material
var dream_material: ShaderMaterial

func _ready():
	# Create timers
	footsteps_timer = Timer.new()
	footsteps_timer.one_shot = false
	footsteps_timer.wait_time = 3.0  # Footsteps every 3 seconds
	footsteps_timer.timeout.connect(_play_footsteps)
	add_child(footsteps_timer)

	dream_timer = Timer.new()
	dream_timer.one_shot = true
	dream_timer.wait_time = 30.0  # 30 second dream duration
	dream_timer.timeout.connect(_trigger_jumpscare)
	add_child(dream_timer)

	# Setup dream shader
	if dream_shader:
		dream_material = ShaderMaterial.new()
		dream_material.shader = load("res://scripts/dream_shader.gdshader")
		dream_shader.material = dream_material

	# Find all door triggers in the scene
	_find_door_triggers()
	
	# Find jumpscare farmer area
	jumpscare_farmer_area = get_tree().root.get_node_or_null("GameScene/Goat Despawn Points/JumpscareFarmer")
	if jumpscare_farmer_area:
		jumpscare_farmer_area.body_entered.connect(_on_jumpscare_farmer_entered)
		print("Connected to JumpscareFarmer area")
	else:
		push_error("JumpscareFarmer area not found!")

	# Connect to local door area for proximity detection
	if door_area:
		door_area.body_entered.connect(_on_door_proximity_entered)

	# Hide dream elements initially
	if dream_canvas:
		dream_canvas.visible = false
	if creepy_figure:
		creepy_figure.visible = false

func start_dream_sequence():
	if dream_active:
		return

	dream_active = true
	print("Starting pre-sleep paralysis dream sequence")
	print("Switching from eye opening shader to dream shader")

	# Keep player in bed state - don't allow movement yet
	# Player stays in sleep position with bed constraints
	# Will wake up normally with left click like sleep system
	print("Player remains in bed during dream sequence")

	# Apply dream shader (switch from eye opening shader)
	if dream_canvas:
		dream_canvas.visible = true
		print("dream_canvas is visible for dream shader")
		# Apply the actual dream shader
		if dream_shader:
			dream_material = ShaderMaterial.new()
			var dream_shader_resource = load("res://scripts/dream_shader.gdshader")
			if dream_shader_resource:
				dream_material.shader = dream_shader_resource
				dream_shader.material = dream_material
				print("Dream shader loaded and applied successfully")
			else:
				push_error("Failed to load dream shader from res://scripts/dream_shader.gdshader")
		else:
			push_error("dream_shader node not found")

	# Store initial door states when dream starts
	for door in door_triggers:
		initial_door_states[door] = door.is_door_open

	# Footsteps should already be playing from eye opening sequence
	# Start dream timer
	dream_timer.start()

	# Player will wake up from dream with left click (handled by sleep system)
	print("Dream sequence active - player can wake up by left-clicking")

func is_eye_opening_phase() -> bool:
	"""Check if we're still in the eye opening phase (before dream exploration)"""
	# During eye opening, dream_active is true but player is still in bed
	# After dream starts, player can wake up and explore
	return dream_active and protagonist and protagonist.has_method("is_in_bed") and protagonist.is_in_bed

func start_eye_opening_sequence():
	"""Start the eye opening sequence with footsteps, shader, and blinking"""
	print("Starting eye opening sequence")
	print("dream_canvas: ", dream_canvas, " visible: ", str(dream_canvas.visible) if dream_canvas else "null")
	print("dream_shader: ", dream_shader)
	
	# Set dream active flag so sleep system uses dream wake logic
	dream_active = true
	
	# Start footsteps immediately
	if footsteps_audio:
		footsteps_timer.start()
	
	# Show eye opening shader
	if dream_canvas:
		dream_canvas.visible = true
		print("dream_canvas set to visible")
		# Apply eye opening shader (to be created)
		_apply_eye_opening_shader()
	
	# Start blinking animation
	_start_blinking_animation()
	
	print("Eye opening sequence active - 5 seconds of blinking")

func _apply_eye_opening_shader():
	"""Apply eye opening effect using ColorRect fade instead of shader"""
	if not dream_canvas:
		return
		
	# Create a black ColorRect overlay for fade effect
	var fade_rect = ColorRect.new()
	fade_rect.color = Color(0, 0, 0, 1)  # Start fully black
	fade_rect.size = Vector2(1920, 1080)  # Full screen
	fade_rect.position = Vector2.ZERO
	
	# Add to canvas layer
	dream_canvas.add_child(fade_rect)
	
	print("Eye opening fade overlay created")
	
	# Animate fade out over 5 seconds
	var tween = create_tween()
	tween.tween_property(fade_rect, "color:a", 0.0, 5.0)  # Fade to transparent
	
	# Remove the overlay when done
	tween.finished.connect(func(): fade_rect.queue_free())
	
	print("Eye opening fade animation started (5 seconds)")

func _apply_wake_up_eye_opening_shader():
	"""Apply eye opening effect when waking up from sleep paralysis"""
	if not dream_canvas:
		return
		
	# Create a black ColorRect overlay for wake-up fade effect
	var wake_fade_rect = ColorRect.new()
	wake_fade_rect.color = Color(0, 0, 0, 1)  # Start fully black
	wake_fade_rect.size = Vector2(1920, 1080)  # Full screen
	wake_fade_rect.position = Vector2.ZERO
	
	# Add to canvas layer
	dream_canvas.add_child(wake_fade_rect)
	
	print("Wake-up eye opening fade overlay created")
	
	# Animate fade out over 3 seconds (faster than initial eye opening)
	var tween = create_tween()
	tween.tween_property(wake_fade_rect, "color:a", 0.0, 3.0)  # Fade to transparent
	
	# Remove the overlay when done
	tween.finished.connect(func(): wake_fade_rect.queue_free())
	
	print("Wake-up eye opening fade animation started (3 seconds)")

func _apply_jumpscare_wake_up_eye_opening_shader():
	"""Apply fast eye opening effect when waking up from jumpscare back to sleep paralysis"""
	if not dream_canvas:
		return
		
	# Create a black ColorRect overlay for jumpscare wake-up fade effect
	var jumpscare_fade_rect = ColorRect.new()
	jumpscare_fade_rect.color = Color(0, 0, 0, 1)  # Start fully black
	jumpscare_fade_rect.size = Vector2(1920, 1080)  # Full screen
	jumpscare_fade_rect.position = Vector2.ZERO
	
	# Add to canvas layer
	dream_canvas.add_child(jumpscare_fade_rect)
	
	print("Jumpscare wake-up eye opening fade overlay created")
	
	# Animate fade out over 1.5 seconds (faster than before for immediate wake effect)
	var tween = create_tween()
	tween.tween_property(jumpscare_fade_rect, "color:a", 0.0, 1.5)  # Fade to transparent
	
	# Remove the overlay when done
	tween.finished.connect(func(): jumpscare_fade_rect.queue_free())
	
	print("Fast jumpscare wake-up eye opening fade animation started (1.5 seconds)")

func _start_blinking_animation():
	"""Start slow blinking animation for 5 seconds"""
	if not protagonist:
		return
		
	# Get the character's mesh/animation player
	var animation_player = protagonist.get_node_or_null("AnimationPlayer")
	if animation_player and animation_player.has_animation("Idle"):
		# Slow down the idle animation for blinking effect
		animation_player.speed_scale = 0.2  # Very slow blinking
		print("Blinking animation started (slow idle)")
	
	# Remove shader blinking tween - causing errors
	# The eye opening animation already provides the effect we want

func _wake_from_dream():
	"""Wake from dream bed state - allow player to move while keeping dream effects"""
	print("Player waking from dream - allowing movement")
	
	# Apply eye opening shader effect
	_apply_wake_up_eye_opening_shader()
	
	# Call sleep system's wake function to handle positioning and state
	var bed = get_tree().root.get_node_or_null("GameScene/bed")
	if bed and bed.has_node("StaticBody3D"):
		var sleep_system = bed.get_node("StaticBody3D")
		if sleep_system and sleep_system.has_method("_wake_player"):
			sleep_system._wake_player()
			print("Called sleep_system._wake_player()")
	
	# Keep dream effects active
	# Shader remains visible, footsteps continue, door detection active
	
	print("Player can now move around the house in dream state...")

func _play_footsteps():
	if footsteps_audio and not footsteps_audio.is_playing():
		footsteps_audio.play()

func _find_door_triggers():
	"""Find all door triggers in the scene and store their initial states"""
	door_triggers = get_tree().root.find_children("*", "Node3D", true, false).filter(
		func(node): return node.get_script() != null and "door_trigger.gd" in node.get_script().resource_path.to_lower()
	)
	
	# Store initial door states
	for door in door_triggers:
		initial_door_states[door] = door.is_door_open
	
	print("Found ", door_triggers.size(), " door triggers for dream sequence")

func _check_doors_opened() -> bool:
	"""Check if any door has been opened since dream started"""
	for door in door_triggers:
		if door.is_door_open != initial_door_states.get(door, false):
			return true
	return false

func _on_door_proximity_entered(body):
	"""Called when player enters door proximity area"""
	if not dream_active or door_opened:
		return

	if body == protagonist:
		print("Player entered door proximity area")
		# Check if any door is open after a brief delay
		await get_tree().create_timer(0.5).timeout
		if _check_doors_opened():
			_on_door_opened()

func _on_door_opened():
	"""Called when a door has been opened"""
	if door_opened:
		return

	door_opened = true
	print("Door opened during dream - stopping footsteps")
	# Stop footsteps temporarily for false security
	footsteps_timer.stop()
	if footsteps_audio:
		footsteps_audio.stop()

	# Jumpscare will now be triggered when player enters JumpscareFarmer area
	print("Player must now find the source of the footsteps...")

func _on_jumpscare_farmer_entered(body):
	"""Triggered when player enters JumpscareFarmer collision area"""
	if not dream_active or jumpscare_triggered or not door_opened:
		return

	if body == protagonist:
		print("Player entered JumpscareFarmer area - IMMEDIATE jumpscare!")
		
		jumpscare_triggered = true
		
		# IMMEDIATE: Freeze player and spawn figure
		if protagonist:
			protagonist.inputs_disabled = true
			print("Player frozen immediately for jumpscare")

		# IMMEDIATE: Position creepy figure at spawnpos location facing protagonist
		if creepy_figure and jumpscare_farmer_area:
			var spawn_pos_node = jumpscare_farmer_area.get_node_or_null("spawnpos")
			if spawn_pos_node:
				creepy_figure.global_position = spawn_pos_node.global_position
				print("Farmer spawned immediately at spawnpos: ", spawn_pos_node.global_position)
			else:
				# Fallback to JumpscareFarmer area position
				creepy_figure.global_position = jumpscare_farmer_area.global_position
				print("spawnpos not found, using JumpscareFarmer position as fallback")

			creepy_figure.visible = true

			# Make figure face player immediately
			if protagonist:
				creepy_figure.look_at(protagonist.global_position, Vector3.UP)
				print("Figure immediately facing protagonist")

		# IMMEDIATE: Play jumpscare sound
		if creepy_figure.has_method("play_jumpscare"):
			creepy_figure.play_jumpscare()
		elif creepy_figure.get_node_or_null("FigureAudio"):
			creepy_figure.get_node("FigureAudio").play()

		# NEW FLOW: 3-second freeze, then 1-second pitch black, then transition
		await get_tree().create_timer(3.0).timeout
		
		# 1-second pitch black
		if dream_canvas:
			var black_screen = ColorRect.new()
			black_screen.color = Color(0, 0, 0, 1)  # Fully black
			black_screen.size = Vector2(1920, 1080)
			black_screen.position = Vector2.ZERO
			dream_canvas.add_child(black_screen)
			print("Pitch black for 1 second")
			
			await get_tree().create_timer(1.0).timeout
			
			# Remove black screen and transition
			black_screen.queue_free()
		
		# Transition to sleep paralysis with eye opening
		_end_dream_transition_to_paralysis()

func _add_camera_shake(duration: float):
	"""Add subtle camera shake effect"""
	if not protagonist:
		return

	var camera = protagonist.get_node_or_null("Camera3D")
	if not camera:
		return

	# Store original camera position
	var original_position = camera.position

	# Create shake timer
	var shake_timer = Timer.new()
	shake_timer.one_shot = true
	shake_timer.wait_time = duration
	shake_timer.timeout.connect(func():
		# Reset camera position
		if camera:
			var tween = create_tween()
			tween.tween_property(camera, "position", original_position, 0.2)
		shake_timer.queue_free()
	)
	add_child(shake_timer)
	shake_timer.start()

	# Continuous shake effect
	var shake_tween = create_tween()
	shake_tween.set_loops(int(duration * 10))  # 10 oscillations per second

	for i in range(int(duration * 10)):
		var shake_offset = Vector3(
			randf_range(-0.0006, 0.0006),  # Very subtle horizontal shake (2% of original)
			randf_range(-0.0006, 0.0006),  # Very subtle vertical shake (2% of original)
			0
		)
		shake_tween.tween_property(camera, "position", shake_offset, 0.05)
		shake_tween.tween_property(camera, "position", original_position, 0.05)

	print("Camera shake started for ", duration, " seconds")

func _trigger_turn_around_jumpscare():
	if jumpscare_triggered:
		return

	jumpscare_triggered = true
	print("Turn around jumpscare triggered!")

	# Position creepy figure behind player
	if creepy_figure and protagonist:
		var behind_player = protagonist.global_position - protagonist.global_transform.basis.z * 2.0
		behind_player.y = protagonist.global_position.y
		creepy_figure.global_position = behind_player
		creepy_figure.look_at(protagonist.global_position, Vector3.UP)
		creepy_figure.visible = true

		# Play jumpscare sound/animation
		if creepy_figure.has_method("play_jumpscare"):
			creepy_figure.play_jumpscare()

	# Transition to sleep paralysis after jumpscare
	await get_tree().create_timer(2.0).timeout
	_end_dream_transition_to_paralysis()

func _trigger_jumpscare():
	# Fallback jumpscare if door not opened
	if not jumpscare_triggered:
		print("Dream timeout - triggering fallback jumpscare")
		_trigger_turn_around_jumpscare()

func _end_dream_transition_to_paralysis():
	print("Ending dream sequence - transitioning to sleep paralysis")
	
	# Apply eye opening shader effect before transitioning
	_apply_jumpscare_wake_up_eye_opening_shader()
	
	# Hide dream elements
	if dream_canvas:
		dream_canvas.visible = false
	if creepy_figure:
		creepy_figure.visible = false

	# Clean up
	dream_active = false
	footsteps_timer.stop()
	dream_timer.stop()

	# Get bed reference for positioning
	var bed = get_tree().root.get_node_or_null("GameScene/bed")
	if bed and bed.has_node("StaticBody3D"):
		var bed_body = bed.get_node("StaticBody3D")
		if bed_body and bed_body.has_method("_put_player_to_sleep"):
			# Use bed's sleep positioning method
			bed_body._put_player_to_sleep()
		else:
			# Fallback: position player manually like sleep system
			_position_player_for_sleep_paralysis()
	else:
		# Fallback if bed not found
		_position_player_for_sleep_paralysis()

	# Keep player frozen during transition
	if protagonist:
		protagonist.inputs_disabled = true

	# Trigger sleep paralysis (to be implemented)
	if cine_cams and cine_cams.has_method("start_sleep_paralysis"):
		cine_cams.start_sleep_paralysis()
		print("Sleep paralysis sequence started")
	else:
		print("Sleep paralysis method not found - implement in cine_cams.gd")

func _position_player_for_sleep_paralysis():
	"""Position player for sleep paralysis like the bed system does"""
	if not protagonist:
		return

	# Find sleep position from bed
	var bed = get_tree().root.get_node_or_null("GameScene/bed")
	if bed and bed.has_node("StaticBody3D"):
		var sleep_pos_path = bed.get_node("StaticBody3D").sleep_position_path
		var sleep_pos = bed.get_node_or_null(sleep_pos_path)
		if sleep_pos:
			var sleep_transform = sleep_pos.global_transform
			protagonist.velocity = Vector3.ZERO
			protagonist.global_position = sleep_transform.origin
			protagonist.global_rotation = sleep_transform.basis.get_euler()

			# Set camera rotations like sleep system
			var sleep_euler = sleep_transform.basis.get_euler()
			if "camera_rotation_y" in protagonist:
				protagonist.camera_rotation_y = sleep_euler.y
			if "camera_rotation_x" in protagonist:
				protagonist.camera_rotation_x = 0.0

	# Apply bed state
	if protagonist.has_method("set_bed_state"):
		protagonist.set_bed_state(true)
		print("Player positioned for sleep paralysis with bed constraints")
	else:
		# Fallback if set_bed_state not available
		protagonist.inputs_disabled = true
		print("Player frozen for sleep paralysis (fallback)")

func _process(_delta):
	if dream_active and dream_material:
		# Update shader time
		dream_material.set_shader_parameter("time", Time.get_ticks_msec() / 1000.0)
		
		# Check for door opening (backup method)
		if not door_opened and _check_doors_opened():
			_on_door_opened()

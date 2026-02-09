extends Node

@onready var cam_1: Camera3D = $Cam1
@onready var owl: Node3D = $owl
@onready var owl_anim: AnimationPlayer = $owl/AnimationPlayer
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var protagonist: CharacterBody3D = owner.get_node_or_null("Protagonist")
@onready var black_screen: ColorRect = owner.get_node_or_null("Control/BlackScreen")
# Sliced apple references removed for Day 2 compatibility
# @onready var sliced_apple: Node3D = $"../Kitchen/Plate/slicedApple"
# @onready var sliced_apple_2: Node3D = $"../Kitchen/Plate/slicedApple2"
@onready var owl_spot_light: SpotLight3D = $OwlSpotLight
@onready var task_manager = owner.get_node_or_null("TaskManager")
@onready var sleep_system = owner.get_node_or_null("bed/SleepSystem")
@onready var sleep_cutscene: SpotLight3D = get_node_or_null("SleepCutscene")
@onready var time_label: Label = owner.get_node_or_null("Control/Time")

const SLEEP_TIME_TARGET: float = 1.1833  # 1:11 AM in hours
const SLEEP_TIME_TRANSITION_DURATION: float = 5.5  # seconds to reach 1:11 AM before cutscene ends

var fade_state: int = 0  # 0 = idle, 1 = fading in, 2 = fading out
var owl_anim_timer: Timer = null
var end_cutscene_timer: Timer = null
var current_cutscene: String = ""  # "owl" or "sleep"
var sleep_cutscene_played: bool = false  # Flag to prevent sleep cutscene from playing multiple times
var task_6_completed: bool = false  # Flag to prevent Task 6 from being re-checked after completion

# Deleted manager reference removed
# @onready var sleep_paralysis_manager: Node = owner.get_node_or_null("SleepParalysisManager")
var environment_cycle: Node3D = null
var sleep_time_transition_started: bool = false

func _ready() -> void:
	environment_cycle = _get_environment_cycle_node()
	cam_1.current = false
	owl.visible = false
	owl_spot_light.visible = false
	if sleep_cutscene:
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
		_play_cutscene()
		return

	fade_state = 1  # Start fading in

	# Ensure black screen is set up correctly
	black_screen.visible = true
	black_screen.color = Color(0, 0, 0, 0)  # Start fully transparent

	var tween = create_tween()
	tween.tween_property(black_screen, "color:a", 1.0, 0.5)  # Fade to fully black over 0.5 seconds
	tween.finished.connect(_on_fade_in_complete)


func _on_fade_in_complete() -> void:
	# Hide sliced apples immediately when fade starts (if they exist)
	var sliced_apple = get_node_or_null("../Kitchen/Plate/slicedApple")
	var sliced_apple_2 = get_node_or_null("../Kitchen/Plate/slicedApple2")
	if sliced_apple:
		sliced_apple.visible = false
	if sliced_apple_2:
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
		return

	_start_sleep_fade_sequence()

func _get_environment_cycle_node() -> Node3D:
	var cycle = get_tree().current_scene.get_node_or_null("EnvironmentCycle")
	if cycle:
		return cycle
	var map_node = get_tree().current_scene.get_node_or_null("Map")
	if map_node:
		cycle = map_node.get_node_or_null("EnvironmentCycle")
		if cycle:
			return cycle
	return null

func _get_sun_moon_cycle_node() -> Node:
	if environment_cycle:
		var smc = environment_cycle.get_node_or_null("SunMoonCycle")
		if smc:
			return smc
	var map_node = get_tree().current_scene.get_node_or_null("Map")
	if map_node:
		var smc_from_map = map_node.get_node_or_null("EnvironmentCycle/SunMoonCycle")
		if smc_from_map:
			return smc_from_map
	return get_tree().current_scene.get_node_or_null("Map/EnvironmentCycle/SunMoonCycle")

func _start_sleep_time_transition(duration: float) -> void:
	if sleep_time_transition_started:
		return
	sleep_time_transition_started = true
	if _smooth_transition_time_to_target(duration):
		pass
	else:
		_set_time_immediate(SLEEP_TIME_TARGET)

func _smooth_transition_time_to_target(duration: float) -> bool:
	var sun_moon_cycle = _get_sun_moon_cycle_node()
	if sun_moon_cycle:
		if sun_moon_cycle.has_method("transition_to_time"):
			sun_moon_cycle.transition_to_time(SLEEP_TIME_TARGET, duration)
			return true
		elif sun_moon_cycle.has_method("set_time"):
			sun_moon_cycle.set_time(SLEEP_TIME_TARGET, 0)
			return true
	if environment_cycle:
		if environment_cycle.has_method("transition_to_time"):
			environment_cycle.transition_to_time(SLEEP_TIME_TARGET, duration)
			return true
		elif environment_cycle.has_method("set_time"):
			environment_cycle.set_time(SLEEP_TIME_TARGET, 0)
			return true
	return false

func _set_time_immediate(target_time: float) -> void:
	var sun_moon_cycle = _get_sun_moon_cycle_node()
	if sun_moon_cycle and sun_moon_cycle.has_method("set_time"):
		sun_moon_cycle.set_time(target_time, 0)
		return
	if environment_cycle and environment_cycle.has_method("set_time"):
		environment_cycle.set_time(target_time, 0)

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
	# Start sleep cutscene immediately (before black screen fades out)
	_play_sleep_cutscene()

	var tween = create_tween()
	tween.tween_property(black_screen, "color:a", 0.0, 0.8)  # Fade out over 0.8 seconds
	tween.finished.connect(_on_sleep_fade_out_complete)

func _on_sleep_fade_out_complete() -> void:
	fade_state = 0  # Fade complete
	black_screen.visible = false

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

	# For sleep cutscene: fade out ambience immediately, then fade to black (5 seconds), then show label after 2 seconds

	# Fade out ambience when sleep cutscene ends
	var sleep_paralysis_manager = owner.get_node_or_null("SleepParalysis_manager")
	if sleep_paralysis_manager and sleep_paralysis_manager.has_method("fade_out_ambience"):
		await sleep_paralysis_manager.fade_out_ambience()

	if not black_screen:
		_switch_back_to_player()
		return

	# Immediately start 5-second fade to black when cutscene ends
	black_screen.visible = true
	black_screen.color = Color(0, 0, 0, 0)  # Start transparent

	var tween = create_tween()
	tween.tween_property(black_screen, "color:a", 1.0, 5.0)  # Fade to fully black over 5 seconds

	# Wait 2 seconds after cutscene ends, then show time label
	await get_tree().create_timer(2.0).timeout

	# Set time label to "Time : 1:11Am" with fade in animation
	if time_label:
		time_label.text = "Time : 1:11Am"
		time_label.visible = true
		time_label.modulate.a = 0.0  # Start transparent
		var time_label_tween = create_tween()
		time_label_tween.tween_property(time_label, "modulate:a", 1.0, 2.0)  # Fade in over 2 seconds
		time_label_tween.tween_property(time_label, "modulate:a", 0.0, 2.0)  # Fade out over 2 seconds
		time_label_tween.finished.connect(_on_time_label_faded_out)

	# Wait for black screen fade to complete
	await tween.finished
	tween.finished.connect(_on_sleep_black_screen_complete)

func _on_time_label_faded_out() -> void:
	# Hide time label when it fades out
	if time_label:
		time_label.visible = false

	# Fade in night audio immediately when 1:11 AM label fades out
	var sleep_paralysis_manager = owner.get_node_or_null("SleepParalysis_manager")
	if sleep_paralysis_manager and sleep_paralysis_manager.has_method("fade_in_night_audio"):
		await sleep_paralysis_manager.fade_in_night_audio()

	# Switch back to player camera
	_switch_back_to_player()

	# Set time to 1:11 AM
	_set_time_immediate(SLEEP_TIME_TARGET)
	sleep_time_transition_started = false

	# Show black screen for 2 seconds
	if black_screen:
		black_screen.visible = true
		black_screen.color = Color(0, 0, 0, 1)  # Instantly black
		await get_tree().create_timer(2.0).timeout

		# Start fading out black screen
		var tween = create_tween()
		tween.tween_property(black_screen, "color:a", 0.0, 1.0)

		# Show eye flicker effect while black screen is fading out

		if sleep_paralysis_manager and sleep_paralysis_manager.has_method("_show_eye_flicker_effect"):
			await sleep_paralysis_manager._show_eye_flicker_effect()

		# Wait for black screen fade to complete
		await get_tree().create_timer(1.0).timeout
		black_screen.visible = false

	# Re-enable wake-up interactions after eye flicker completes
	# Commented out to keep player in bed permanently
	# if sleep_system:
	# 	sleep_system.disable_wake_up = false

	# Re-enable player controls
	if protagonist:
		protagonist.inputs_disabled = true

func _on_sleep_black_screen_complete() -> void:
	# Hide time label when dream sequence starts
	if time_label:
		time_label.visible = false

	# Force set time to 1:11 AM immediately after black screen
	_set_time_immediate(SLEEP_TIME_TARGET)
	sleep_time_transition_started = false

	# Switch back to player camera and start dream sequence
	_switch_back_to_player()

	# Advance task since sleep cutscene is complete
	if task_manager and task_manager.has_method("_advance_to_next_task"):
		task_manager._advance_to_next_task()

	current_cutscene = ""  # Reset

func _on_final_fade_complete() -> void:
	if black_screen:
		black_screen.visible = false

	if current_cutscene == "owl":
		# Disable sliced apples (make them non-interactable) - only if they exist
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
	# Uses get_node_or_null for Day 2 compatibility where apples may not exist
	var sliced_apple1 = get_tree().current_scene.get_node_or_null("Kitchen/Plate/slicedApple")
	var sliced_apple2 = get_tree().current_scene.get_node_or_null("Kitchen/Plate/slicedApple2")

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

	# Hide sleep cutscene if sleep cutscene
	if current_cutscene == "sleep":
		if sleep_cutscene:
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
	if animation_player and animation_player.has_animation("SleepCutscene"):
		cutscene_length = animation_player.get_animation("SleepCutscene").length
		animation_player.play("SleepCutscene")
		# Start time transition during the cutscene (8 seconds)
		_start_sleep_time_transition(cutscene_length)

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

func _close_all_doors_silently() -> void:
	"""Close all open doors in the scene without playing sound"""
	var all_doors = get_tree().root.find_children("*", "Node3D", true, false).filter(
		func(node): return node.get_script() != null and "door_trigger.gd" in node.get_script().resource_path.to_lower()
	)

	var _closed_count = 0
	for door in all_doors:
		if door.has_method("close_door_silent") and door.is_door_open:
			door.close_door_silent()
			_closed_count += 1

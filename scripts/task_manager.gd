extends Node

## Task Manager Script
## Monitors game progress and updates the Task label in the UI with timed delays

# Configurable Node Paths
@export_category("Node Paths")
@export var task_label_path: NodePath = NodePath("../Control/Task")
@export var protagonist_path: NodePath = NodePath("../Protagonist")
@export var goat_path: NodePath = NodePath("../goat")
@export var nokia_n_95_path: NodePath = NodePath("../Nokia_N95")
@export var black_screen_path: NodePath = NodePath("../Control/BlackScreen")
@export var vignette_path: NodePath = NodePath("../Control/Vignette")
@export var hotdog_path: NodePath = NodePath("../Kitchen/cutlery(spoon plate)/Hotdog")
@export var plate_path: NodePath = NodePath("../Kitchen/Plate")
@export var time_label_path: NodePath = NodePath("../Control/Time")
@export var environment_cycle_path: NodePath = NodePath("../EnvironmentCycle")
@export var save_manager_path: NodePath = NodePath("../SaveManager")

# References
var task_label: Label
var protagonist: Node3D
var goat: Node3D
var nokia_n_95: Node3D
var black_screen: ColorRect
var vignette: ColorRect
var hotdog: Node3D
var plate: PlateObject
var environment_cycle: Node3D = null
var time_label: Label
var save_manager: SaveManager = null
# Task data
var current_task_index: int = 0

# Time period constraints for tasks
var task_time_periods = {
	0: {"start": 17.0, "end": 18.5},   # Task 0: 5:00 PM - 6:30 PM
	1: {"start": 17.0, "end": 18.5},   # Task 1: 5:00 PM - 6:30 PM
	2: {"start": 17.0, "end": 18.5},   # Task 2: 5:00 PM - 6:30 PM
	3: {"start": 17.0, "end": 18.5},   # Task 3: 5:00 PM - 6:30 PM
	4: {"start": 20.5, "end": 23.0},   # Task 4: 8:30 PM - 11:00 PM
	5: {"start": 20.5, "end": 23.0},   # Task 5: 8:30 PM - 11:00 PM
	6: {"start": 20.5, "end": 23.0}    # Task 6: 8:30 PM - 11:00 PM
}

var time_frozen_for_task: bool = false
var original_time_speed: float = 0.0

var tasks = [
	{
		"id": Constants.TaskID.TASK_EXPLORE_HOUSE,
		"description": "Explore your new House",
		"check_function": "_check_task_0_explore",
		"day": Constants.GameDay.DAY_1
	},
	{
		"id": Constants.TaskID.TASK_ARRANGE_ITEMS,
		"description": "Arrange things inside your House",
		"check_function": "_check_task_1_house_arrangement",
		"day": Constants.GameDay.DAY_1
	},
	{
		"id": Constants.TaskID.TASK_BULB_PLACEMENT,
		"description": "Take Bulbs from Box and Attach it to Lamps",
		"check_function": "_check_task_2_bulb_placement",
		"day": Constants.GameDay.DAY_1
	},
	{
		"id": Constants.TaskID.TASK_PHONE,
		"description": "Take Phone (F1) and Inform your friend",
		"check_function": "_check_task_3_phone_taken",
		"day": Constants.GameDay.DAY_1
	},
	{
		"id": Constants.TaskID.TASK_DINNER,
		"description": "Have your Dinner",
		"check_function": "_check_task_4_have_dinner",
		"day": Constants.GameDay.DAY_1
	},
	{
		"id": Constants.TaskID.TASK_APPLE,
		"description": "Prepare Your Dinner (Apple)",
		"check_function": "_check_task_5_prepare_dinner",
		"day": Constants.GameDay.DAY_1
	},
	{
		"id": Constants.TaskID.TASK_SLEEP,
		"description": "Time to Sleep",
		"check_function": "_check_task_6_time_to_sleep",
		"day": Constants.GameDay.DAY_1
	}
]

# Cached nodes
var all_grabbable_objects: Array = []
var all_light_switches: Array = []

# Timers
var initial_timer: Timer
var task_transition_timer: Timer
var black_screen_timer: Timer
var dinner_task_timer: Timer
var waiting_for_initial: bool = true
var waiting_for_transition: bool = false
var waiting_for_black_screen: bool = false
var phone_time_transition_started: bool = false

# Animation
var tween: Tween
var original_label_position: Vector2
const SLIDE_DISTANCE: float = 200.0  # Pixels to slide left/right
const ANIMATION_DURATION: float = 0.5  # Seconds for animation

# Explore task
var explore_task_start_time: int = 0
const EXPLORE_DURATION: float = 10.0  # Seconds to explore before task completes

const PHONE_TIME_TARGET: float = 20.5  # 8:30 PM
const PHONE_TIME_TRANSITION_DURATION: float = 5.0

func _ready():
	# Validate scene structure first
	if not _validate_scene_structure():
		push_error("TaskManager: Scene validation failed. Some features may not work.")
		# Continue anyway - we'll handle missing nodes gracefully

	# Initialize node references from exported paths
	_initialize_node_references()

	# Early return if critical nodes are missing
	if not task_label or not protagonist:
		push_error("TaskManager: Critical nodes missing. Cannot initialize.")
		return

	# Initialize hotdog and goat if they exist
	if hotdog:
		hotdog.collision_layer = 0
	if goat:
		goat.visible = false

	# Store original position for animations
	original_label_position = task_label.position

	# Hide task label initially
	task_label.visible = false

	# Cache all grabbable objects and light switches
	_cache_scene_nodes()

	# Cache environment cycle reference with fallback
	environment_cycle = _get_environment_cycle_node()

	# Set vignette to original dark color initially
	if vignette:
		vignette.color = Color(0.12955853, 0.12955844, 0.12955844, 0.47058824)

	# Set up initial timer (5 second delay)
	initial_timer = Timer.new()
	initial_timer.wait_time = 5.0  # 5 seconds
	initial_timer.one_shot = true
	initial_timer.timeout.connect(_on_initial_timer_timeout)
	add_child(initial_timer)
	initial_timer.start()

func _process(_delta):
	# Auto-skip tasks from previous days to ensure scene isolation
	if not waiting_for_transition and not waiting_for_black_screen and current_task_index < tasks.size():
		var current_task = tasks[current_task_index]
		var dp = get_node_or_null("/root/DayProgression")
		if dp and current_task["day"] < dp.current_day:
			_advance_to_next_task()
			return

	# Only check for task completion after initial delay and not during transition or black screen
	if not waiting_for_initial and not waiting_for_transition and not waiting_for_black_screen:
		_manage_task_time_constraints()
		if _is_current_task_completed():
			_start_task_transition()

func _manage_task_time_constraints():
	"""Freeze time based on task time periods (tasks can be done anytime)"""
	if current_task_index >= task_time_periods.size():
		# No time constraints for tasks beyond the defined periods
		if time_frozen_for_task:
			_unfreeze_time()
		return

	var period = task_time_periods[current_task_index]
	var start_time = period["start"]
	var end_time = period["end"]

	var sun_moon_cycle = _get_sun_moon_cycle_node()
	if not sun_moon_cycle:
		return

	var current_time = sun_moon_cycle.current_time if "current_time" in sun_moon_cycle else 0.0

	# Freeze time if outside task period (but don't block task completion)
	if current_time < start_time or current_time > end_time:
		if not time_frozen_for_task:
			_freeze_time()
	else:
		# Within task period - unfreeze time
		if time_frozen_for_task:
			_unfreeze_time()

func _freeze_time():
	"""Freeze time progression"""
	var sun_moon_cycle = _get_sun_moon_cycle_node()
	if sun_moon_cycle and "time_speed" in sun_moon_cycle:
		original_time_speed = sun_moon_cycle.time_speed
		sun_moon_cycle.time_speed = 0.0
		time_frozen_for_task = true

func _unfreeze_time():
	"""Unfreeze time progression"""
	var sun_moon_cycle = _get_sun_moon_cycle_node()
	if sun_moon_cycle and "time_speed" in sun_moon_cycle:
		sun_moon_cycle.time_speed = original_time_speed
		time_frozen_for_task = false

func _cache_scene_nodes():
	var root = get_tree().root

	# Find all GrabbableObject instances
	all_grabbable_objects = get_tree().get_nodes_in_group("grabbable_objects")
	if all_grabbable_objects.is_empty():
		# Fallback: find by class
		all_grabbable_objects = root.find_children("*", "GrabbableObject", true, false)

	# Find all LightSwitch instances
	all_light_switches = root.find_children("*", "Node3D", true, false).filter(
		func(node): return node.has_method("_is_bulb_placed")
	)

func _on_initial_timer_timeout():
	waiting_for_initial = false
	_update_task_display()
	_animate_task_fade_in()

func _update_task_display():
	if current_task_index < tasks.size():
		var current_task = tasks[current_task_index]
		task_label.text = current_task["description"]

		# Start timing for explore task
		if current_task_index == 0:
			explore_task_start_time = Time.get_ticks_msec()
	else:
		# No more tasks - show "No Task" message
		task_label.text = "No Task"
		task_label.visible = true

func _start_task_transition():
	waiting_for_transition = true

	# Auto-save when task is completed
	_auto_save_task_completion()

	# Special handling for task 3 (4th task) completion - show black screen for 10 seconds
	if current_task_index == 3:  # Task 3 is the 4th task (0-indexed)
		_show_black_screen()
		return

	# Special handling for task 4 (dinner task) - don't advance automatically, let knife timer handle it
	if current_task_index == 4:  # Task 4 is the dinner task
		waiting_for_transition = false
		_animate_task_fade_out()
		return

	# Special handling for task 5 (apple task) - don't advance automatically, let cutscene handle it
	if current_task_index == 5:  # Task 5 is the apple task
		waiting_for_transition = false
		_animate_task_fade_out()
		return

	_animate_task_fade_out()

	if not task_transition_timer:
		task_transition_timer = Timer.new()
		task_transition_timer.wait_time = 15.0  # 15 seconds
		task_transition_timer.one_shot = true
		task_transition_timer.timeout.connect(_on_task_transition_timeout)
		add_child(task_transition_timer)

	task_transition_timer.start()

func _on_task_transition_timeout():
	waiting_for_transition = false
	_advance_to_next_task()

	# Enable grabbing when arrange task appears (task index 1)
	if current_task_index == 1 and protagonist:
		protagonist.can_grab = true
		if protagonist.has_node("Camera3D/RayTarget"):
			protagonist.get_node("Camera3D/RayTarget").enabled = true

	# Unlock bulb objects when task 3 appears (task index 2)
	if current_task_index == 2:
		for obj in all_grabbable_objects:
			if obj.align_to_light and obj.is_locked_in_container:
				obj.is_locked_in_container = false

	_animate_task_fade_in()

func _advance_to_next_task():
	current_task_index += 1
	_update_task_display()

## Auto-save when a task is completed
## NOTE: We save the NEXT task index so loading starts at the correct task
func _auto_save_task_completion() -> void:
	if save_manager:
		var next_task_index = current_task_index + 1
		save_manager.auto_save_task_completed(next_task_index)
	else:
		pass

# Animation functions

func _animate_task_fade_in():
	# Kill any existing tween
	if tween and tween.is_running():
		tween.kill()

	task_label.visible = true
	# Start from left (off-screen), faded out
	task_label.position.x = original_label_position.x - SLIDE_DISTANCE
	task_label.modulate.a = 0.0

	tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(task_label, "position:x", original_label_position.x, ANIMATION_DURATION)
	tween.parallel().tween_property(task_label, "modulate:a", 1.0, ANIMATION_DURATION)

func _animate_task_fade_out():
	# Kill any existing tween
	if tween and tween.is_running():
		tween.kill()

	tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	# Slide to right, fade out
	tween.tween_property(task_label, "position:x", original_label_position.x + SLIDE_DISTANCE, ANIMATION_DURATION)
	tween.parallel().tween_property(task_label, "modulate:a", 0.0, ANIMATION_DURATION)
	# Hide when animation completes
	tween.finished.connect(func(): task_label.visible = false)

func _hide_task_label_immediate():
	if not task_label:
		return
	if tween and tween.is_running():
		tween.kill()
	task_label.position.x = original_label_position.x
	task_label.modulate.a = 0.0
	task_label.visible = false

# Black screen functions

func _show_black_screen():
	if not black_screen:
		push_error("TaskManager: BlackScreen node not found")
		return

	waiting_for_black_screen = true

	_start_phone_time_transition(PHONE_TIME_TRANSITION_DURATION)

	# Disable inputs and schedule repositioning after 3 seconds
	if protagonist:
		protagonist.inputs_disabled = true
		# Create timer for delayed repositioning
		var reposition_timer = Timer.new()
		reposition_timer.wait_time = 3.0
		reposition_timer.one_shot = true
		reposition_timer.timeout.connect(_reposition_protagonist)
		add_child(reposition_timer)
		reposition_timer.start()

	# First, fade out the task label
	if task_label:
		var label_tween = create_tween()
		label_tween.tween_property(task_label, "modulate:a", 0.0, 0.5)  # Fade out over 0.5 seconds
		label_tween.finished.connect(_on_task_label_faded_out)
	else:
		_on_task_label_faded_out()

func _on_task_label_faded_out():
	# After task label fades out, start the black screen fade-in
	# Create and start black screen timer
	black_screen_timer = Timer.new()
	black_screen_timer.wait_time = 10.0  # 10 seconds total
	black_screen_timer.one_shot = true
	black_screen_timer.timeout.connect(_on_black_screen_timeout)
	add_child(black_screen_timer)

	# Create timer for night transition and time label fade in at 5 seconds
	var night_transition_timer = Timer.new()
	night_transition_timer.wait_time = 5.0  # 5 seconds into black screen
	night_transition_timer.one_shot = true
	night_transition_timer.timeout.connect(func():
		_trigger_night_transition()
		_show_time_label()
	)
	add_child(night_transition_timer)

	# Create timer for time label fade out at 8 seconds
	var time_label_fade_out_timer = Timer.new()
	time_label_fade_out_timer.wait_time = 8.0  # 8 seconds into black screen
	time_label_fade_out_timer.one_shot = true
	time_label_fade_out_timer.timeout.connect(_hide_time_label)
	add_child(time_label_fade_out_timer)

	# Fade in black screen
	var black_tween = create_tween()
	black_tween.tween_property(black_screen, "color:a", 1.0, 1.0)  # Fade to fully black over 1 second
	black_tween.finished.connect(func():
		black_screen_timer.start()
		night_transition_timer.start()
		time_label_fade_out_timer.start()
	)

func _reposition_protagonist():
	"""Reposition the protagonist to the ProtagonistPos node location"""
	if not protagonist:
		return

	# Get ProtagonistPos node for repositioning
	var protagonist_pos = get_node_or_null("../ProtagonistPos")
	if protagonist_pos:
		protagonist.global_position = protagonist_pos.global_position
		protagonist.global_rotation = protagonist_pos.global_rotation
		# Reset camera rotation to match body rotation
		protagonist.camera_rotation_y = protagonist.global_rotation.y
		protagonist.camera_rotation_x = 0
	else:
		push_error("TaskManager: ProtagonistPos node not found for repositioning")

func _trigger_night_transition():
	"""Trigger immediate night transition at 5 seconds into black screen"""
	_set_time_immediate(PHONE_TIME_TARGET)
	phone_time_transition_started = false

func _show_time_label():
	"""Fade in the time label during black screen"""
	if time_label:
		time_label.text = "Time 8:30PM"
		time_label.visible = true
		time_label.modulate.a = 0.0  # Start transparent
		var fade_in_tween = create_tween()
		fade_in_tween.tween_property(time_label, "modulate:a", 1.0, 1.0)  # Fade in over 1 second

func _hide_time_label():
	"""Fade out the time label"""
	if time_label:
		var fade_out_tween = create_tween()
		fade_out_tween.tween_property(time_label, "modulate:a", 0.0, 1.0)  # Fade out over 1 second
		fade_out_tween.finished.connect(func(): time_label.visible = false)

func _on_black_screen_timeout():
	_hide_black_screen()

func _hide_black_screen():
	if not black_screen:
		return

	# Fade out black screen
	var black_tween = create_tween()
	black_tween.tween_property(black_screen, "color:a", 0.0, 1.0)  # Fade to transparent over 1 second
	black_tween.finished.connect(_on_black_screen_faded_out)

func _on_black_screen_faded_out():
	waiting_for_black_screen = false
	waiting_for_transition = false  # Reset transition state
	phone_time_transition_started = false

	# Make vignette visible with shader effect
	if vignette:
		vignette.visible = true

	# Make hotdog visible after transition
	if hotdog:
		hotdog.collision_layer = 0
		hotdog.visible = false

	# Re-enable inputs
	if protagonist:
		protagonist.inputs_disabled = false

	# Unfreeze time after black screen (timeskips are not constrained)
	if time_frozen_for_task:
		_unfreeze_time()

	# Advance to next task (beyond tasks array)
	_advance_to_next_task()

	# Delay revealing the dinner task to give a brief pause after the blackout
	if dinner_task_timer:
		dinner_task_timer.queue_free()
		dinner_task_timer = null
	dinner_task_timer = Timer.new()
	dinner_task_timer.wait_time = 5.0
	dinner_task_timer.one_shot = true
	dinner_task_timer.timeout.connect(_on_dinner_task_timer_timeout)
	add_child(dinner_task_timer)
	dinner_task_timer.start()

func _on_dinner_task_timer_timeout():
	if dinner_task_timer:
		dinner_task_timer.queue_free()
		dinner_task_timer = null

	if current_task_index < tasks.size():
		if hotdog:
			hotdog.collision_layer = 1
			hotdog.visible = true
		_animate_task_fade_in()

func _get_environment_cycle_node() -> Node3D:
	if environment_cycle and environment_cycle.is_inside_tree():
		return environment_cycle
	var cycle = get_tree().current_scene.get_node_or_null("EnvironmentCycle")
	if cycle:
		environment_cycle = cycle
		return environment_cycle
	var map_node = get_tree().current_scene.get_node_or_null("Map")
	if map_node:
		cycle = map_node.get_node_or_null("EnvironmentCycle")
		if cycle:
			environment_cycle = cycle
			return environment_cycle
	return null

func _get_sun_moon_cycle_node() -> Node:
	var cycle = _get_environment_cycle_node()
	if cycle:
		var smc = cycle.get_node_or_null("SunMoonCycle")
		if smc:
			return smc
	var map_node = get_tree().current_scene.get_node_or_null("Map")
	if map_node:
		var smc_from_map = map_node.get_node_or_null("EnvironmentCycle/SunMoonCycle")
		if smc_from_map:
			return smc_from_map
	return get_tree().current_scene.get_node_or_null("Map/EnvironmentCycle/SunMoonCycle")

func _start_phone_time_transition(duration: float) -> void:
	if phone_time_transition_started:
		return
	phone_time_transition_started = true
	if _smooth_transition_to_time(PHONE_TIME_TARGET, duration):
		pass
	else:
		_set_time_immediate(PHONE_TIME_TARGET)

func _smooth_transition_to_time(target_time: float, duration: float) -> bool:
	var sun_moon_cycle = _get_sun_moon_cycle_node()
	if sun_moon_cycle:
		if sun_moon_cycle.has_method("transition_to_time"):
			sun_moon_cycle.transition_to_time(target_time, duration)
			return true
		elif sun_moon_cycle.has_method("set_time"):
			sun_moon_cycle.set_time(target_time, 0)
			return true
	var cycle = _get_environment_cycle_node()
	if cycle:
		if cycle.has_method("transition_to_time"):
			cycle.transition_to_time(target_time, duration)
			return true
		elif cycle.has_method("set_time"):
			cycle.set_time(target_time, 0)
			return true
	return false

func _set_time_immediate(target_time: float) -> void:
	var sun_moon_cycle = _get_sun_moon_cycle_node()
	if sun_moon_cycle and sun_moon_cycle.has_method("set_time"):
		sun_moon_cycle.set_time(target_time, 0)
		return
	var cycle = _get_environment_cycle_node()
	if cycle and cycle.has_method("set_time"):
		cycle.set_time(target_time, 0)

func _is_current_task_completed() -> bool:
	if current_task_index >= tasks.size():
		return false

	var current_task = tasks[current_task_index]

	# Check if the task is allowed on the current day
	var dp = get_node_or_null("/root/DayProgression")
	if dp and not dp.is_task_allowed(current_task["day"]):
		return false

	var check_func_name = current_task["check_function"]

	if has_method(check_func_name):
		return call(check_func_name)
	else:
		push_error("TaskManager: Check function not found: ", check_func_name)
		return false

# Task check functions

func _check_task_0_explore() -> bool:
	# Explore task completes after EXPLORE_DURATION seconds
	var elapsed_time = (Time.get_ticks_msec() - explore_task_start_time) / 1000.0
	if elapsed_time >= EXPLORE_DURATION:
		return true
	return false

func _check_task_1_house_arrangement() -> bool:
	# Task 1 completes only when all 4 required objects are placed in their placement spots:
	# 1. BulbBox
	# 2. Water_dispenser
	# 3. ChairGrab1
	# 4. ChairGrab2

	var bulb_box_placed = false
	var water_dispenser_placed = false
	var chair_grab1_placed = false
	var chair_grab2_placed = false

	for obj in all_grabbable_objects:
		# Check BulbBox
		if obj.name == "BulbBox" and obj.is_container:
			if obj.is_placed_correctly and obj.has_placement_spot:
				bulb_box_placed = true

		# Check Water_dispenser
		if obj.name == "Water_dispenser":
			if obj.is_placed_correctly and obj.has_placement_spot:
				water_dispenser_placed = true

		# Check ChairGrab1
		if obj.name == "ChairGrab1":
			if obj.is_placed_correctly and obj.has_placement_spot:
				chair_grab1_placed = true

		# Check ChairGrab2
		if obj.name == "ChairGrab2":
			if obj.is_placed_correctly and obj.has_placement_spot:
				chair_grab2_placed = true

	# All 4 objects must be placed
	if bulb_box_placed and water_dispenser_placed and chair_grab1_placed and chair_grab2_placed:
		return true

	return false

func _check_task_2_bulb_placement() -> bool:
	# Check if all light switches that require bulbs have bulbs placed
	var switches_requiring_bulbs = all_light_switches.filter(
		func(switch): return switch.require_bulb
	)

	if switches_requiring_bulbs.is_empty():
		return true  # No switches require bulbs

	var bulbs_placed = 0
	for switch in switches_requiring_bulbs:
		if switch._is_bulb_placed():
			bulbs_placed += 1

	if bulbs_placed == switches_requiring_bulbs.size():
		return true

	return false

func _check_task_3_phone_taken() -> bool:
	# Phone task completes when protagonist is actively holding the phone
	if not protagonist:
		push_error("TaskManager: Protagonist reference missing for phone check")
		return false

	var phone_active := false
	if "is_holding_phone" in protagonist:
		phone_active = protagonist.is_holding_phone
	elif protagonist.has_method("is_phone_active"):
		phone_active = protagonist.is_phone_active()

	if phone_active:
		return true

	return false

func _check_task_4_have_dinner() -> bool:
	if not hotdog:
		return false

	if hotdog.has_method("has_been_grabbed"):
		return hotdog.has_been_grabbed()

	if "_has_been_grabbed" in hotdog:
		return hotdog._has_been_grabbed

	if hotdog.has_method("has_been_eaten"):
		return hotdog.has_been_eaten()

	var hotdog_model = hotdog.get_node_or_null("HotdogModel")
	if hotdog_model:
		return not hotdog_model.visible

	return false

func _check_task_5_prepare_dinner() -> bool:
	# Check if both apples are sliced (sliced apples are visible)
	if not plate:
		return false

	var sliced1 = plate.get_node_or_null("slicedApple")
	var sliced2 = plate.get_node_or_null("slicedApple2")

	if sliced1 and sliced2:
		plate.collision_layer = 1
		return sliced1.visible and sliced2.visible

	return false

func _check_task_6_time_to_sleep() -> bool:
	# Task completes after sleep cutscene sequence finishes
	# The sleep cutscene is handled by cine_cams.gd which triggers the time skip
	# We need to check if the sleep cutscene has been played
	var cine_cams = get_node_or_null("../Cine_Cams")
	if cine_cams and "task_6_completed" in cine_cams:
		# If task 6 is already completed, don't re-check
		if cine_cams.task_6_completed:
			return false

		# Check if sleep cutscene has been played
		if "sleep_cutscene_played" in cine_cams and cine_cams.sleep_cutscene_played:
			# Mark task 6 as completed to prevent re-checking
			cine_cams.task_6_completed = true
			return true
	return false

# ============================================
# SCENE VALIDATION AND INITIALIZATION
# ============================================

func _initialize_node_references() -> void:
	"""Initialize all node references from exported paths"""
	task_label = get_node_or_null(task_label_path)
	protagonist = get_node_or_null(protagonist_path)
	goat = get_node_or_null(goat_path)
	nokia_n_95 = get_node_or_null(nokia_n_95_path)
	black_screen = get_node_or_null(black_screen_path)
	vignette = get_node_or_null(vignette_path)
	hotdog = get_node_or_null(hotdog_path)
	plate = get_node_or_null(plate_path)
	time_label = get_node_or_null(time_label_path)
	environment_cycle = get_node_or_null(environment_cycle_path)
	save_manager = get_node_or_null(save_manager_path)

	# Log warnings for missing optional nodes
	if not goat:
		push_warning("TaskManager: Goat node not found at %s" % goat_path)
	if not nokia_n_95:
		push_warning("TaskManager: Nokia N95 node not found at %s" % nokia_n_95_path)
	if not black_screen:
		push_warning("TaskManager: BlackScreen node not found at %s" % black_screen_path)
	if not vignette:
		push_warning("TaskManager: Vignette node not found at %s" % vignette_path)
	if not hotdog:
		push_warning("TaskManager: Hotdog node not found at %s" % hotdog_path)
	if not plate:
		push_warning("TaskManager: Plate node not found at %s" % plate_path)
	if not time_label:
		push_warning("TaskManager: Time label node not found at %s" % time_label_path)
	if not save_manager:
		push_warning("TaskManager: SaveManager node not found at %s" % save_manager_path)

func _validate_scene_structure() -> bool:
	"""Validate that critical scene nodes exist"""
	var validation_errors = []

	# Check critical nodes
	if not has_node(task_label_path):
		validation_errors.append("Task label not found at %s" % task_label_path)
	if not has_node(protagonist_path):
		validation_errors.append("Protagonist not found at %s" % protagonist_path)

	# Log all validation errors
	for error in validation_errors:
		push_error("TaskManager: " + error)

	# Return true if no critical errors
	return validation_errors.is_empty()

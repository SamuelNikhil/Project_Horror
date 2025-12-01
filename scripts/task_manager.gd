extends Node

## Task Manager Script
## Monitors game progress and updates the Task label in the UI with timed delays

# References
var task_label: Label
var protagonist: Node3D
@onready var nokia_n_95: Node3D = $"../Nokia_N95"
@onready var black_screen: ColorRect = $"../Control/BlackScreen"
@onready var vignette: ColorRect = $"../Control/Vigentte"
@onready var hotdog: Node3D = $"../Kitchen/cutlery(spoon plate)/Hotdog"
@onready var plate: PlateObject = $"../Kitchen/Plate"
@onready var environment_cycle: Node3D = $"../EnvironmentCycle"
@onready var time_label: Label = $"../Control/Time"

# Task data
var current_task_index: int = 0
var tasks = [
	{
		"description": "Explore your new House",
		"check_function": "_check_task_0_explore"
	},
	{
		"description": "Arrange things inside your House",
		"check_function": "_check_task_1_house_arrangement"
	},
	{
		"description": "Take Bulbs from Box and Attach it to Lamps",
		"check_function": "_check_task_2_bulb_placement"
	},
	{
		"description": "Take Phone (F1) and Inform your friend",
		"check_function": "_check_task_3_phone_taken"
	},
	{
		"description": "Have your Dinner",
		"check_function": "_check_task_4_have_dinner"
	},
	{
		"description": "Prepare Your Dinner (Apple)",
		"check_function": "_check_task_5_prepare_dinner"
	},
	{
		"description": "Time to Sleep",
		"check_function": "_check_task_6_time_to_sleep"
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

# Animation
var tween: Tween
var original_label_position: Vector2
const SLIDE_DISTANCE: float = 200.0  # Pixels to slide left/right
const ANIMATION_DURATION: float = 0.5  # Seconds for animation

# Explore task
var explore_task_start_time: int = 0
const EXPLORE_DURATION: float = 10.0  # Seconds to explore before task completes

func _ready():
	
	hotdog.collision_layer = 0

	# Find the Task label
	task_label = get_node_or_null("../Control/Task")
	if not task_label:
		push_error("Task label not found at ../Control/Task")
		return

	# Store original position for animations
	original_label_position = task_label.position

	# Hide task label initially
	task_label.visible = false

	# Find protagonist
	protagonist = get_node_or_null("../Protagonist")
	if not protagonist:
		push_error("Protagonist not found at ../Protagonist")
		return

	# Cache all grabbable objects and light switches
	_cache_scene_nodes()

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
	# Only check for task completion after initial delay and not during transition or black screen
	if not waiting_for_initial and not waiting_for_transition and not waiting_for_black_screen:
		if _is_current_task_completed():
			_start_task_transition()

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
		task_label.text = "All tasks completed!"

func _start_task_transition():
	waiting_for_transition = true
	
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
	if environment_cycle:
		environment_cycle._immediately_complete_night_transition()
		print("Night transition triggered at 5 seconds into black screen")

func _show_time_label():
	"""Fade in the time label during black screen"""
	if time_label:
		time_label.text = "Time 8:30PM"
		time_label.visible = true
		time_label.modulate.a = 0.0  # Start transparent
		var fade_in_tween = create_tween()
		fade_in_tween.tween_property(time_label, "modulate:a", 1.0, 1.0)  # Fade in over 1 second
		print("Time label fading in: 8:30PM")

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
	
	# APPLY DREAM SHADER when black screen fades out
	if vignette:
		var dream_material = ShaderMaterial.new()
		var dream_shader_resource = load("res://scripts/dream_shader.gdshader")
		if dream_shader_resource:
			dream_material.shader = dream_shader_resource
			vignette.material = dream_material
			print("Dream shader applied to vignette after phone task black screen fades")
		else:
			push_error("Failed to load dream shader from res://scripts/dream_shader.gdshader")
	
	# Make hotdog visible after transition
	if hotdog:
		hotdog.collision_layer = 0
		hotdog.visible = false
	
	# Re-enable inputs
	if protagonist:
		protagonist.inputs_disabled = false
	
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

func _is_current_task_completed() -> bool:
	if current_task_index >= tasks.size():
		return false

	var current_task = tasks[current_task_index]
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
	# Check if the BulbBox container is placed correctly
	var bulb_box = null
	for obj in all_grabbable_objects:
		if obj.name == "BulbBox" and obj.is_container:
			bulb_box = obj
			break

	if not bulb_box or not bulb_box.is_placed_correctly:
		return false

	# Check if Water_dispenser is placed correctly
	var water_dispenser_placed = false
	for obj in all_grabbable_objects:
		if obj.name == "Water_dispenser" and obj.is_placed_correctly:
			water_dispenser_placed = true
			break

	if not water_dispenser_placed:
		return false

	# Check if at least 2 chairs (non-container, non-bulb objects with placement spots) are placed
	var placed_chairs = 0
	for obj in all_grabbable_objects:
		if obj.has_placement_spot and not obj.is_container and not obj.align_to_light and obj.is_placed_correctly:
			placed_chairs += 1

	if placed_chairs >= 2:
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
		print("Task 2: All bulbs placed, task complete!")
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
	# Task completes after SleepCutScene finishes
	return false

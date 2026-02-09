extends Resource
class_name SaveData

## SaveData Resource
## Stores the state of the game world including protagonist, tasks, and interactable objects.
## Uses robust path-based keys relative to the 'Map' node to ensure compatibility across scenes.

@export var save_version: int = 3
@export var save_timestamp: int = 0

@export var current_day: int = 1
@export var current_task_index: int = 0
@export var protagonist_position: Vector3
@export var protagonist_rotation: Vector3
@export var camera_rotation_y: float
@export var camera_rotation_x: float
@export var vignette_color: Color
@export var hotdog_visible: bool = false
@export var grabbable_objects_data: Dictionary = {}
@export var light_switches_data: Dictionary = {}
@export var environment_cycle_data: Dictionary = {}
@export var water_dispenser_data: Dictionary = {}
@export var task_manager_data: Dictionary = {}
@export var apple_objects_data: Dictionary = {}
@export var knife_data: Dictionary = {}

func save_from_scene(game_scene: Node) -> void:
	save_timestamp = int(Time.get_unix_time_from_system())
	var dp = game_scene.get_node_or_null("/root/DayProgression")
	current_day = dp.get_current_day_int() if dp else 1

	# Save task manager data
	var task_manager = game_scene.get_node_or_null("TaskManager")
	if task_manager:
		if task_manager.get_script() == load("res://scripts/day2_manager.gd"):
			if task_manager.has_method("get_save_data"):
				task_manager_data = task_manager.get_save_data()
				current_task_index = task_manager_data.get("current_task_index", 0)
		else:
			current_task_index = task_manager.current_task_index
			task_manager_data = {
				"waiting_for_initial": task_manager.waiting_for_initial if "waiting_for_initial" in task_manager else false,
				"waiting_for_transition": task_manager.waiting_for_transition if "waiting_for_transition" in task_manager else false,
				"waiting_for_black_screen": task_manager.waiting_for_black_screen if "waiting_for_black_screen" in task_manager else false,
				"time_frozen_for_task": task_manager.time_frozen_for_task if "time_frozen_for_task" in task_manager else false,
				"phone_time_transition_started": task_manager.phone_time_transition_started if "phone_time_transition_started" in task_manager else false
			}

	# Save protagonist
	var protagonist = game_scene.get_node_or_null("Protagonist")
	if protagonist:
		protagonist_position = protagonist.global_position
		protagonist_rotation = protagonist.global_rotation
		camera_rotation_y = protagonist.camera_rotation_y if "camera_rotation_y" in protagonist else 0.0
		camera_rotation_x = protagonist.camera_rotation_x if "camera_rotation_x" in protagonist else 0.0

	# Save UI state
	var vignette = game_scene.get_node_or_null("Control/Vignette")
	if vignette: vignette_color = vignette.color

	var hotdog = game_scene.get_node_or_null("Kitchen/cutlery(spoon plate)/Hotdog")
	if hotdog: hotdog_visible = hotdog.visible

	# Save ALL grabbable objects
	grabbable_objects_data.clear()
	var all_grabbables = game_scene.find_children("*", "GrabbableObject", true, false)
	for obj in all_grabbables:
		if obj is GrabbableObject:
			var obj_key = _get_unique_node_key(obj, game_scene)
			if obj.has_method("get_save_data"):
				grabbable_objects_data[obj_key] = obj.get_save_data()
			else:
				grabbable_objects_data[obj_key] = {
					"position": obj.global_position,
					"rotation": obj.global_rotation,
					"is_placed_correctly": obj.is_placed_correctly if "is_placed_correctly" in obj else false,
					"visible": obj.visible
				}

	# Save light switches
	light_switches_data.clear()
	var all_switches = game_scene.find_children("*", "Node3D", true, false)
	for switch in all_switches:
		if switch.has_method("_is_bulb_placed") and switch.has_method("get_save_data"):
			var switch_key = _get_unique_node_key(switch, game_scene)
			light_switches_data[switch_key] = switch.get_save_data()

	# Environment
	var cycle = game_scene.get_node_or_null("EnvironmentCycle")
	if not cycle: cycle = game_scene.find_child("SunMoonCycle", true, false)
	if cycle and cycle.has_method("get_save_data"):
		environment_cycle_data = cycle.get_save_data()

func _get_unique_node_key(node: Node, game_scene: Node) -> String:
	# Try to make path relative to 'Map' node to handle different Day scenes
	var map_node = game_scene.get_node_or_null("Map")
	if map_node:
		return str(map_node.get_path_to(node))
	# Fallback to relative to scene root
	return str(game_scene.get_path_to(node))

func load_to_scene(game_scene: Node) -> void:
	var dp = game_scene.get_node_or_null("/root/DayProgression")
	if dp:
		dp.set_day(current_day)

	# Day 1 to Day 2 bridge
	if current_day == 1 and current_task_index >= 6:
		if dp:
			dp.set_day(2)
		game_scene.get_tree().change_scene_to_file("res://scenes/Day2.tscn")
		return

	# Load task manager
	var task_manager = game_scene.get_node_or_null("TaskManager")
	if task_manager:
		if task_manager.get_script() == load("res://scripts/day2_manager.gd"):
			if task_manager.has_method("load_save_data"):
				task_manager.load_save_data(task_manager_data)
		else:
			var dp_check = game_scene.get_node_or_null("/root/DayProgression")
			if dp_check and dp_check.is_day_1():
				task_manager.current_task_index = current_task_index
				task_manager.waiting_for_initial = true
				_start_task_initialization(task_manager)

	# Load protagonist
	var protagonist = game_scene.get_node_or_null("Protagonist")
	if protagonist:
		protagonist.global_position = protagonist_position
		protagonist.global_rotation = protagonist_rotation
		if "camera_rotation_y" in protagonist: protagonist.camera_rotation_y = camera_rotation_y
		if "camera_rotation_x" in protagonist: protagonist.camera_rotation_x = camera_rotation_x

	# Load ALL grabbables with robust fallback
	var all_grabbables = game_scene.find_children("*", "GrabbableObject", true, false)
	for obj in all_grabbables:
		if obj is GrabbableObject:
			var obj_key = _get_unique_node_key(obj, game_scene)
			var data = grabbable_objects_data.get(obj_key)

			# Fallback 1: By name
			if not data: data = grabbable_objects_data.get(obj.name)

			# Fallback 2: Search for any key that ends with this node's name
			if not data:
				for saved_key in grabbable_objects_data.keys():
					if saved_key.ends_with("/" + obj.name):
						data = grabbable_objects_data[saved_key]
						break

			if data:
				if obj.has_method("load_save_data"):
					obj.load_save_data(data)
				else:
					if data.has("position"): obj.global_position = data["position"]
					if data.has("is_placed_correctly"): obj.is_placed_correctly = data["is_placed_correctly"]
					if obj.is_placed_correctly:
						obj.freeze = true
						obj.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC

	# Environment
	var cycle = game_scene.get_node_or_null("EnvironmentCycle")
	if not cycle: cycle = game_scene.find_child("SunMoonCycle", true, false)
	if cycle and cycle.has_method("load_save_data"):
		cycle.load_save_data(environment_cycle_data)

	_restore_task_specific_states(game_scene, current_task_index)

func _start_task_initialization(task_manager: Node) -> void:
	if task_manager.task_label: task_manager.task_label.visible = false
	var timer = task_manager.get_tree().create_timer(5.0)
	timer.timeout.connect(func():
		task_manager.waiting_for_initial = false
		task_manager._update_task_display()
		task_manager._animate_task_fade_in()
		_enable_task_functionalities(task_manager)
	)

func _enable_task_functionalities(task_manager: Node) -> void:
	var idx = task_manager.current_task_index
	var pr = task_manager.get_node_or_null("../Protagonist")
	if idx >= 1 and pr:
		pr.can_grab = true
		if pr.has_node("Camera3D/RayTarget"): pr.get_node("Camera3D/RayTarget").enabled = true
	if idx >= 2:
		var grs = task_manager.get_tree().current_scene.find_children("*", "GrabbableObject", true, false)
		for g in grs:
			if "align_to_light" in g and g.align_to_light: g.is_locked_in_container = false

func _restore_task_specific_states(game_scene: Node, task_index: int) -> void:
	var dp = game_scene.get_node_or_null("/root/DayProgression")
	if dp and dp.is_day_1():
		if task_index == 4:
			var hd = game_scene.get_node_or_null("Kitchen/cutlery(spoon plate)/Hotdog")
			if hd:
				hd.collision_layer = 1
				hd.visible = true
		if task_index >= 5:
			var kn = game_scene.get_node_or_null("Kitchen/Knife")
			if kn:
				kn.collision_layer = 1
				kn.collision_mask = 1
		if task_index >= 6:
			var ss = game_scene.find_child("SleepSystem", true, false)
			if ss and ss.has_method("enable_sleep"): ss.enable_sleep()

func is_save_valid() -> bool:
	return protagonist_position != Vector3.ZERO or current_task_index > 0

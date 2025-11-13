extends Resource
class_name SaveData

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

func save_from_scene(game_scene: Node) -> void:
	# Save task manager data
	var task_manager = game_scene.get_node("TaskManager")
	if task_manager:
		current_task_index = task_manager.current_task_index

	# Save protagonist data
	var protagonist = game_scene.get_node("Protagonist")
	if protagonist:
		protagonist_position = protagonist.global_position
		protagonist_rotation = protagonist.global_rotation
		if "camera_rotation_y" in protagonist:
			camera_rotation_y = protagonist.camera_rotation_y
		if "camera_rotation_x" in protagonist:
			camera_rotation_x = protagonist.camera_rotation_x

	# Save vignette
	var vignette = game_scene.get_node("Control/Vigentte")
	if vignette:
		vignette_color = vignette.color

	# Save hotdog visibility
	var hotdog = game_scene.get_node("Kitchen/cutlery(spoon plate)/HotdogModel/Hotdog")
	if hotdog:
		hotdog_visible = hotdog.visible

	# Save grabbable objects
	grabbable_objects_data.clear()
	var grabbable_objects = game_scene.get_tree().get_nodes_in_group("grabbable_objects")
	for obj in grabbable_objects:
		if obj.has_method("get_save_data"):
			grabbable_objects_data[obj.name] = obj.get_save_data()
		else:
			# Fallback save basic properties
			grabbable_objects_data[obj.name] = {
				"position": obj.global_position,
				"rotation": obj.global_rotation,
				"is_placed_correctly": obj.is_placed_correctly if "is_placed_correctly" in obj else false,
				"is_locked_in_container": obj.is_locked_in_container if "is_locked_in_container" in obj else false,
				"visible": obj.visible
			}

	# Save light switches
	light_switches_data.clear()
	var light_switches = game_scene.find_children("*", "Area3D", true, false).filter(
		func(node): return node.has_method("_is_bulb_placed")
	)
	for switch in light_switches:
		if switch.has_method("get_save_data"):
			light_switches_data[switch.name] = switch.get_save_data()
		else:
			# Fallback
			light_switches_data[switch.name] = {
				"require_bulb": switch.require_bulb if "require_bulb" in switch else false
			}

	# Save environment cycle
	var env_cycle = game_scene.get_node("EnvironmentCycle")
	if env_cycle and env_cycle.has_method("get_save_data"):
		environment_cycle_data = env_cycle.get_save_data()

func load_to_scene(game_scene: Node) -> void:
	# Load task manager data
	var task_manager = game_scene.get_node("TaskManager")
	if task_manager:
		task_manager.current_task_index = current_task_index
		task_manager.waiting_for_initial = false
		task_manager.waiting_for_transition = false
		task_manager.waiting_for_black_screen = false

	# Load protagonist data
	var protagonist = game_scene.get_node("Protagonist")
	if protagonist:
		protagonist.global_position = protagonist_position
		protagonist.global_rotation = protagonist_rotation
		if "camera_rotation_y" in protagonist:
			protagonist.camera_rotation_y = camera_rotation_y
		if "camera_rotation_x" in protagonist:
			protagonist.camera_rotation_x = camera_rotation_x

	# Load vignette
	var vignette = game_scene.get_node("Control/Vigentte")
	if vignette:
		vignette.color = vignette_color

	# Load hotdog visibility
	var hotdog = game_scene.get_node("Kitchen/cutlery(spoon plate)/Hotdog")
	if hotdog:
		hotdog.visible = hotdog_visible

	# Load grabbable objects
	var grabbable_objects = game_scene.get_tree().get_nodes_in_group("grabbable_objects")
	for obj in grabbable_objects:
		if obj.name in grabbable_objects_data:
			var data = grabbable_objects_data[obj.name]
			if obj.has_method("load_save_data"):
				obj.load_save_data(data)
			else:
				# Fallback load basic properties
				obj.global_position = data.get("position", obj.global_position)
				obj.global_rotation = data.get("rotation", obj.global_rotation)
				if "is_placed_correctly" in obj:
					obj.is_placed_correctly = data.get("is_placed_correctly", false)
				if "is_locked_in_container" in obj:
					obj.is_locked_in_container = data.get("is_locked_in_container", false)
				obj.visible = data.get("visible", obj.visible)

	# Load light switches
	var light_switches = game_scene.find_children("*", "Area3D", true, false).filter(
		func(node): return node.has_method("_is_bulb_placed")
	)
	for switch in light_switches:
		if switch.name in light_switches_data:
			var data = light_switches_data[switch.name]
			if switch.has_method("load_save_data"):
				switch.load_save_data(data)
			else:
				# Fallback
				if "require_bulb" in switch:
					switch.require_bulb = data.get("require_bulb", false)

	# Load environment cycle
	var env_cycle = game_scene.get_node("EnvironmentCycle")
	if env_cycle and env_cycle.has_method("load_save_data"):
		env_cycle.load_save_data(environment_cycle_data)

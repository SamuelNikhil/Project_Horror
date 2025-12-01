extends Node
class_name DebugSaveLoader

## Debug Save/Load System for quick task debugging
## Provides instant checkpoints for each task to speed up development

const SAVE_DIR = "user://saves/"
const TASK_CHECKPOINT_PREFIX = "task_"

# Quick reference to save manager
var save_manager: SaveManager
var game_scene: Node

func _ready():
	game_scene = get_parent()
	save_manager = game_scene.get_node_or_null("SaveManager")
	
	if not save_manager:
		push_error("DebugSaveLoader: SaveManager not found in parent")
		return
	
	# Ensure save directory exists
	var dir = DirAccess.open("user://")
	if not dir.dir_exists("saves"):
		dir.make_dir("saves")
	
	print("DebugSaveLoader: Ready. Use save_task_checkpoint(index) and load_task_checkpoint(index)")
	
	# Auto-create checkpoints on startup if they don't exist
	_auto_create_checkpoints()

## Auto-create basic checkpoints if they don't exist
func _auto_create_checkpoints() -> void:
	"""Create basic checkpoints automatically when the game starts"""
	var task_manager = game_scene.get_node_or_null("TaskManager")
	if not task_manager:
		print("DebugSaveLoader: TaskManager not found, skipping auto-checkpoints")
		return
	
	var _total_tasks = task_manager.tasks.size()
	
	# Check if any checkpoints exist
	var available_checkpoints = list_available_checkpoints()
	
	if available_checkpoints.is_empty():
		print("DebugSaveLoader: No checkpoints found, creating basic ones...")
		_create_basic_checkpoints()
	else:
		print("DebugSaveLoader: Found %d checkpoints, skipping auto-creation" % available_checkpoints.size())

## Create basic checkpoints for debugging
func _create_basic_checkpoints() -> void:
	"""Create basic checkpoint states for common debugging scenarios"""
	print("DebugSaveLoader: Creating basic checkpoints...")
	
	# Create checkpoint 0 (game start)
	_create_checkpoint_0()
	
	# Create checkpoint 3 (after phone task - common debugging point)
	_create_checkpoint_3()
	
	# Create checkpoint 6 (time to sleep - end state)
	_create_checkpoint_6()
	
	print("DebugSaveLoader: Basic checkpoints created!")

## Create checkpoint 0 - Game start state
func _create_checkpoint_0() -> void:
	print("DebugSaveLoader: Creating checkpoint 0 (game start)...")
	
	# Set game to task 0 state
	var task_manager = game_scene.get_node_or_null("TaskManager")
	if task_manager:
		task_manager.current_task_index = 0
		task_manager.waiting_for_initial = false
		task_manager.waiting_for_transition = false
		task_manager.waiting_for_black_screen = false
		if task_manager.task_label:
			task_manager.task_label.text = "Explore your new House"
			task_manager.task_label.visible = true
	
	# Reset protagonist
	var protagonist = game_scene.get_node_or_null("Protagonist")
	var protagonist_pos = game_scene.get_node_or_null("ProtagonistPos")
	if protagonist and protagonist_pos:
		protagonist.global_position = protagonist_pos.global_position
		protagonist.global_rotation = protagonist_pos.global_rotation
	
	# Reset environment
	var vignette = game_scene.get_node_or_null("Control/Vigentte")
	if vignette:
		vignette.color = Color(0.12955853, 0.12955844, 0.12955844, 0.47058824)
	
	# Hide hotdog
	var hotdog = game_scene.get_node_or_null("Kitchen/cutlery(spoon plate)/Hotdog")
	if hotdog:
		hotdog.visible = false
	
	# Save the checkpoint
	save_task_checkpoint(0)

## Create checkpoint 3 - After phone task (common debugging point)
func _create_checkpoint_3() -> void:
	print("DebugSaveLoader: Creating checkpoint 3 (after phone task)...")
	
	# Set game to task 3 state (after phone task)
	var task_manager = game_scene.get_node_or_null("TaskManager")
	if task_manager:
		task_manager.current_task_index = 3
		task_manager.waiting_for_initial = false
		task_manager.waiting_for_transition = false
		task_manager.waiting_for_black_screen = true
		
		# Hide task label for black screen state
		if task_manager.task_label:
			task_manager.task_label.visible = false
		
		# Set up black screen
		if task_manager.black_screen:
			task_manager.black_screen.color = Color(0, 0, 0, 1)  # Fully black
	
	# Reset protagonist position
	var protagonist = game_scene.get_node_or_null("Protagonist")
	var protagonist_pos = game_scene.get_node_or_null("ProtagonistPos")
	if protagonist and protagonist_pos:
		protagonist.global_position = protagonist_pos.global_position
		protagonist.global_rotation = protagonist_pos.global_rotation
	
	# Save the checkpoint
	save_task_checkpoint(3)

## Create checkpoint 6 - Time to Sleep (end state)
func _create_checkpoint_6() -> void:
	print("DebugSaveLoader: Creating checkpoint 6 (time to sleep)...")
	
	# Set game to task 6 state (time to sleep)
	var task_manager = game_scene.get_node_or_null("TaskManager")
	if task_manager:
		task_manager.current_task_index = 6
		task_manager.waiting_for_initial = false
		task_manager.waiting_for_transition = false
		task_manager.waiting_for_black_screen = false
		
		# Show "All tasks completed!" or final task
		if task_manager.task_label:
			task_manager.task_label.text = "Time to Sleep"
			task_manager.task_label.visible = true
	
	# Reset protagonist to bed position
	var protagonist = game_scene.get_node_or_null("Protagonist")
	var bed_pos = game_scene.get_node_or_null("Bed/BedPos")
	if protagonist and bed_pos:
		protagonist.global_position = bed_pos.global_position
		protagonist.global_rotation = bed_pos.global_rotation
	
	# Set environment to night
	var vignette = game_scene.get_node_or_null("Control/Vigentte")
	if vignette:
		vignette.color = Color(0.1, 0.1, 0.1, 0.8)  # Dark night vignette
	
	# Make sure hotdog is visible (dinner completed)
	var hotdog = game_scene.get_node_or_null("Kitchen/cutlery(spoon plate)/Hotdog")
	if hotdog:
		hotdog.visible = true
	
	# Save the checkpoint
	save_task_checkpoint(6)

func save_task_checkpoint(task_index: int) -> bool:
	if not game_scene:
		push_error("DebugSaveLoader: Game scene not found")
		return false
	
	var checkpoint_name = TASK_CHECKPOINT_PREFIX + str(task_index) + ".tres"
	var success = save_manager.save_checkpoint(checkpoint_name)
	
	if success:
		print("DebugSaveLoader: Task %d checkpoint saved" % task_index)
	
	return success

## Load a checkpoint for a specific task
func load_task_checkpoint(task_index: int) -> bool:
	if not game_scene:
		push_error("DebugSaveLoader: Game scene not found")
		return false
	
	var checkpoint_name = TASK_CHECKPOINT_PREFIX + str(task_index) + ".tres"
	var success = save_manager.load_checkpoint(checkpoint_name)
	
	if success:
		print("DebugSaveLoader: Task %d checkpoint loaded" % task_index)
	
	return success

## Quick save all task checkpoints at once (for setup)
func save_all_task_checkpoints() -> void:
	var task_manager = game_scene.get_node_or_null("TaskManager")
	if not task_manager:
		push_error("DebugSaveLoader: TaskManager not found")
		return
	
	var total_tasks = task_manager.tasks.size()
	print("DebugSaveLoader: Saving checkpoints for all %d tasks..." % total_tasks)
	
	# Store current game state to restore later
	var original_task_index = task_manager.current_task_index
	var original_waiting_states = {
		"waiting_for_initial": task_manager.waiting_for_initial,
		"waiting_for_transition": task_manager.waiting_for_transition,
		"waiting_for_black_screen": task_manager.waiting_for_black_screen
	}
	
	# Create checkpoints for each task
	for i in range(total_tasks):
		print("DebugSaveLoader: Creating checkpoint for task %d..." % i)
		
		# Reset UI elements before creating checkpoint
		_reset_ui_elements()
		
		# Set task state manually (don't use the task manager's advancement)
		_set_game_to_task_state(i)
		
		# Save the checkpoint
		if save_task_checkpoint(i):
			print("DebugSaveLoader: Task %d checkpoint created successfully" % i)
		else:
			print("DebugSaveLoader: Failed to create task %d checkpoint" % i)
	
	# Restore original game state
	task_manager.current_task_index = original_task_index
	task_manager.waiting_for_initial = original_waiting_states["waiting_for_initial"]
	task_manager.waiting_for_transition = original_waiting_states["waiting_for_transition"]
	task_manager.waiting_for_black_screen = original_waiting_states["waiting_for_black_screen"]
	task_manager._update_task_display()
	
	# Final UI reset to match the restored game state
	_reset_ui_elements()
	
	# Apply current game state UI settings
	if original_waiting_states["waiting_for_black_screen"]:
		# If we were in black screen state, restore it
		if task_manager.black_screen:
			task_manager.black_screen.color = Color(0, 0, 0, 1)  # Black
		if task_manager.task_label:
			task_manager.task_label.visible = false
	else:
		# Normal state
		if task_manager.black_screen:
			task_manager.black_screen.color = Color(0, 0, 0, 0)  # Transparent
	
	print("DebugSaveLoader: All task checkpoints saved!")
	print("DebugSaveLoader: Available checkpoints: Tasks 0-%d" % (total_tasks - 1))

## Reset UI elements to default state
func _reset_ui_elements() -> void:
	"""Reset all UI elements to prevent them from persisting between checkpoints"""
	
	# Reset black screen
	var task_manager = game_scene.get_node_or_null("TaskManager")
	if task_manager and task_manager.black_screen:
		task_manager.black_screen.color = Color(0, 0, 0, 0)  # Transparent
	
	# Reset vignette to default
	var vignette = game_scene.get_node_or_null("Control/Vigentte")
	if vignette:
		vignette.color = Color(0.12955853, 0.12955844, 0.12955844, 0.47058824)  # Default dark
	
	# Reset task label visibility
	if task_manager and task_manager.task_label:
		task_manager.task_label.visible = true

## Set the game to a specific task state without advancing the actual task manager
func _set_game_to_task_state(task_index: int) -> void:
	"""Manually set the game to display a specific task state for checkpoint creation"""
	var task_manager = game_scene.get_node_or_null("TaskManager")
	if not task_manager:
		return
	
	# Set task manager to the desired state
	task_manager.current_task_index = task_index
	task_manager.waiting_for_initial = false
	task_manager.waiting_for_transition = false
	task_manager.waiting_for_black_screen = false
	
	# Update task display
	if task_index < task_manager.tasks.size():
		var task_data = task_manager.tasks[task_index]
		if task_manager.task_label:
			task_manager.task_label.text = task_data["description"]
			task_manager.task_label.visible = true
	
	# Set appropriate game state based on task
	match task_index:
		0: # Explore - basic state
			_reset_to_start_state()
		1: # Arrange things - enable grabbing
			_reset_to_start_state()
			_setup_task_1_state()
		2: # Bulb placement - unlock bulbs, enable grabbing
			_reset_to_start_state()
			_setup_task_1_state()  # Need grabbing for task 1 first
			_setup_task_2_state()
		3: # Phone task - all previous states
			_reset_to_start_state()
			_setup_task_1_state()
			_setup_task_2_state()
			_set_to_after_phone_state()
		4: # Have dinner - all previous + dinner setup
			_reset_to_start_state()
			_setup_task_1_state()
			_setup_task_2_state()
			_setup_task_4_state()
		5: # Prepare dinner - all previous + apple setup
			_reset_to_start_state()
			_setup_task_1_state()
			_setup_task_2_state()
			_setup_task_4_state()
			_setup_task_5_state()
		6: # Time to sleep - end state
			_reset_to_start_state()
			_setup_task_1_state()
			_setup_task_2_state()
			_setup_task_4_state()
			_setup_task_5_state()
			_set_to_end_state()
		_: # Default state for other tasks
			_reset_to_start_state()

## Set up game state for task 1 (house arrangement)
func _setup_task_1_state() -> void:
	"""Enable grabbing system for house arrangement task"""
	var protagonist = game_scene.get_node_or_null("Protagonist")
	if protagonist:
		protagonist.can_grab = true
		if protagonist.has_node("Camera3D/RayTarget"):
			protagonist.get_node("Camera3D/RayTarget").enabled = true

## Set up game state for task 2 (bulb placement)
func _setup_task_2_state() -> void:
	"""Unlock bulb objects from containers"""
	var grabbable_objects = game_scene.get_tree().get_nodes_in_group("grabbable_objects")
	for obj in grabbable_objects:
		if obj.align_to_light and obj.is_locked_in_container:
			obj.is_locked_in_container = false

## Set up game state for task 4 (have dinner)
func _setup_task_4_state() -> void:
	"""Set up dinner task - make hotdog available"""
	var hotdog = game_scene.get_node_or_null("Kitchen/cutlery(spoon plate)/Hotdog")
	if hotdog:
		hotdog.collision_layer = 1
		hotdog.visible = true

## Set up game state for task 5 (prepare dinner)
func _setup_task_5_state() -> void:
	"""Set up apple preparation task"""
	var plate = game_scene.get_node_or_null("Kitchen/Plate")
	if plate:
		plate.collision_layer = 2  # Make plate interactive for apple placement
	
	# Enable knife for apple slicing (skip the 15-second timer)
	var knife = game_scene.get_node_or_null("Kitchen/Knife")
	if knife and knife is RigidBody3D:
		knife.collision_layer = 1  # Make it grabbable
		knife.collision_mask = 1
		print("Knife enabled for task 5 debugging")
	
	# Make sure apples are available if they exist
	var apple1 = game_scene.get_node_or_null("Kitchen/Plate/slicedApple")
	var apple2 = game_scene.get_node_or_null("Kitchen/Plate/slicedApple2")
	if apple1:
		apple1.visible = false  # Start unsliced
	if apple2:
		apple2.visible = false  # Start unsliced
	
	# Make whole apples available for slicing
	# Look for apple objects in common locations
	var whole_apples = []
	var kitchen = game_scene.get_node_or_null("Kitchen")
	if kitchen:
		# Search for any nodes with "apple" in the name (case insensitive)
		for child in kitchen.get_children():
			if "apple" in child.name.to_lower():
				whole_apples.append(child)
	
	# Make whole apples visible and interactive
	for apple in whole_apples:
		if apple and apple is RigidBody3D:
			apple.visible = true
			apple.collision_layer = 1  # Make interactive
			print("Made whole apple available for slicing:", apple.name)

## Reset game to start state
func _reset_to_start_state() -> void:
	# Reset protagonist
	var protagonist = game_scene.get_node_or_null("Protagonist")
	var protagonist_pos = game_scene.get_node_or_null("ProtagonistPos")
	if protagonist and protagonist_pos:
		protagonist.global_position = protagonist_pos.global_position
		protagonist.global_rotation = protagonist_pos.global_rotation
	
	# Reset environment
	var vignette = game_scene.get_node_or_null("Control/Vigentte")
	if vignette:
		vignette.color = Color(0.12955853, 0.12955844, 0.12955844, 0.47058824)
	
	# Hide hotdog
	var hotdog = game_scene.get_node_or_null("Kitchen/cutlery(spoon plate)/Hotdog")
	if hotdog:
		hotdog.visible = false

## Set game to after phone task state
func _set_to_after_phone_state() -> void:
	_reset_to_start_state()
	
	# Set black screen state (after phone task)
	var task_manager = game_scene.get_node_or_null("TaskManager")
	if task_manager and task_manager.black_screen:
		task_manager.black_screen.color = Color(0, 0, 0, 1)  # Fully black
		if task_manager.task_label:
			task_manager.task_label.visible = false

## Set game to end state
func _set_to_end_state() -> void:
	_reset_to_start_state()
	
	# Set to bed position
	var protagonist = game_scene.get_node_or_null("Protagonist")
	var bed_pos = game_scene.get_node_or_null("Bed/BedPos")
	if protagonist and bed_pos:
		protagonist.global_position = bed_pos.global_position
		protagonist.global_rotation = bed_pos.global_rotation
	
	# Set environment to night
	var vignette = game_scene.get_node_or_null("Control/Vigentte")
	if vignette:
		vignette.color = Color(0.1, 0.1, 0.1, 0.8)  # Dark night vignette
	
	# Make sure hotdog is visible (dinner completed)
	var hotdog = game_scene.get_node_or_null("Kitchen/cutlery(spoon plate)/Hotdog")
	if hotdog:
		hotdog.visible = true

## List all available task checkpoints
func list_available_checkpoints() -> Array:
	var checkpoints = []
	var dir = DirAccess.open(SAVE_DIR)
	
	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		
		while file_name != "":
			if file_name.begins_with(TASK_CHECKPOINT_PREFIX) and file_name.ends_with(".tres"):
				# Extract task index from filename
				var task_str = file_name.trim_suffix(".tres").trim_prefix(TASK_CHECKPOINT_PREFIX)
				if task_str.is_valid_int():
					checkpoints.append(int(task_str))
			
			file_name = dir.get_next()
	
	checkpoints.sort()
	return checkpoints

## Get checkpoint file size (for debugging)
func get_checkpoint_size(task_index: int) -> int:
	var checkpoint_name = TASK_CHECKPOINT_PREFIX + str(task_index) + ".tres"
	var save_path = SAVE_DIR + checkpoint_name
	
	var file = FileAccess.open(save_path, FileAccess.READ)
	if file:
		return file.get_length()
	
	return 0

## Delete a specific task checkpoint
func delete_task_checkpoint(task_index: int) -> bool:
	var checkpoint_name = TASK_CHECKPOINT_PREFIX + str(task_index) + ".tres"
	var save_path = SAVE_DIR + checkpoint_name
	
	var dir = DirAccess.open(SAVE_DIR)
	if dir:
		var error = dir.remove(save_path)
		if error == OK:
			print("DebugSaveLoader: Task %d checkpoint deleted" % task_index)
			return true
	
	return false

## Delete all task checkpoints
func delete_all_checkpoints() -> void:
	var checkpoints = list_available_checkpoints()
	for task_index in checkpoints:
		delete_task_checkpoint(task_index)
	print("DebugSaveLoader: All checkpoints deleted")

## Print debug info about all checkpoints
func print_checkpoint_info() -> void:
	var checkpoints = list_available_checkpoints()
	
	if checkpoints.is_empty():
		print("DebugSaveLoader: No checkpoints found")
		return
	
	print("\n=== Available Task Checkpoints ===")
	for task_index in checkpoints:
		var size = get_checkpoint_size(task_index)
		print("Task %d: %d bytes" % [task_index, size])
	print("==================================\n")

extends Control

var save_manager: SaveManager
var debug_save_loader: DebugSaveLoader
var checkpoint1_button: Button
var checkpoint2_button: Button
var task_buttons: Dictionary = {}  # task_index -> Button
var create_checkpoints_button: Button  # New button to create checkpoints
var auto_save_buttons: Dictionary = {}  # save_name -> Button
var checkpoint_node_buttons: Dictionary = {}  # checkpoint_id -> Button
var load_latest_button: Button  # Button to load latest auto-save
var wipe_all_button: Button  # Button to wipe all save data

func _ready():
	# Hide debug menu initially
	visible = false

	# Find buttons
	checkpoint1_button = get_node_or_null("ColorRect/CheckPoint1")
	checkpoint2_button = get_node_or_null("ColorRect/CheckPoint2")

	if checkpoint1_button:
		checkpoint1_button.pressed.connect(_on_checkpoint1_pressed)
	if checkpoint2_button:
		checkpoint2_button.pressed.connect(_on_checkpoint2_pressed)

	# Find save manager and debug loader from scene root
	var root = get_tree().root
	if root:
		save_manager = root.find_child("SaveManager", true, false)
		debug_save_loader = root.find_child("DebugSaveLoader", true, false)
		if not save_manager:
			push_error("DebugMenu: SaveManager not found in scene tree")

	# Create task checkpoint buttons dynamically (only for available checkpoints)
	_create_task_buttons()

	# Create manual checkpoint creation button
	_create_checkpoints_button()

	# Create auto-save section
	_create_auto_save_section()

	# Create checkpoint node section (for future checkpoint nodes)
	_create_checkpoint_node_section()
	_create_wipe_button()

	# Connect to SaveManager signals for auto-refresh
	if save_manager:
		save_manager.auto_save_completed.connect(_on_auto_save_completed)
		save_manager.checkpoint_triggered.connect(_on_checkpoint_triggered)
		save_manager.save_wiped.connect(_on_save_wiped)

func _process(_delta):
	# Toggle debug menu with F2 (Debug input action)
	if Input.is_action_just_pressed("Debug"):
		visible = !visible
		_toggle_mouse()

func _on_checkpoint1_pressed():
	if save_manager:
		_load_checkpoint_godmode(1)
	else:
		push_error("DebugMenu: SaveManager reference is null")

func _on_checkpoint2_pressed():
	if save_manager:
		_load_checkpoint_godmode(2)
	else:
		push_error("DebugMenu: SaveManager reference is null")

func _load_checkpoint_godmode(checkpoint_id: int):
	"""Load checkpoint state directly without save files (godmode debugging)"""

	# Find GameScene by name
	var game_scene = get_tree().root.find_child("GameScene", true, false)
	if not game_scene:
		push_error("DebugMenu: Cannot find GameScene")
		return

	if checkpoint_id == 1:
		# Checkpoint 1: Start of GameScene

		# Reset task manager
		var task_manager = game_scene.get_node("TaskManager")
		if task_manager:
			task_manager.current_task_index = 0
			task_manager.waiting_for_initial = false
			task_manager.waiting_for_transition = false
			task_manager.waiting_for_black_screen = false
			task_manager.explore_task_start_time = Time.get_ticks_msec()

			# Update task display
			var task_label = task_manager.task_label
			if task_label:
				task_label.visible = true
				task_label.text = "Explore your new House"

		# Reset protagonist position
		var protagonist = game_scene.get_node("Protagonist")
		var protagonist_pos = game_scene.get_node("ProtagonistPos")
		if protagonist and protagonist_pos:
			protagonist.global_position = protagonist_pos.global_position
			protagonist.global_rotation = protagonist_pos.global_rotation
			# Reset camera rotation
			if "camera_rotation_y" in protagonist:
				protagonist.camera_rotation_y = protagonist_pos.global_rotation.y
			if "camera_rotation_x" in protagonist:
				protagonist.camera_rotation_x = 0.0

		# Reset environment
		var vignette = game_scene.get_node("Control/Vignette")
		if vignette:
			vignette.color = Color(0.12955853, 0.12955844, 0.12955844, 0.47058824)

		# Hide hotdog
		var hotdog = game_scene.get_node("Kitchen/cutlery(spoon plate)/Hotdog")
		if hotdog:
			hotdog.visible = false

	elif checkpoint_id == 2:
		# Checkpoint 2: 10sec BlackScreen state

		# Set task manager to black screen state
		var task_manager = game_scene.get_node("TaskManager")
		if task_manager:
			task_manager.current_task_index = 3  # After phone task
			task_manager.waiting_for_initial = false
			task_manager.waiting_for_transition = false
			task_manager.waiting_for_black_screen = true

			# Hide task label
			var task_label = task_manager.task_label
			if task_label:
				task_label.visible = false

			# Start black screen sequence
			var black_screen = task_manager.black_screen
			if black_screen:
				black_screen.color = Color(0, 0, 0, 0)  # Start transparent
				var tween = task_manager.create_tween()
				tween.tween_property(black_screen, "color:a", 1.0, 1.0)  # Fade to black

				# Start 10-second timer
				var black_screen_timer = Timer.new()
				black_screen_timer.wait_time = 10.0
				black_screen_timer.one_shot = true
				black_screen_timer.timeout.connect(func():
					task_manager._on_black_screen_timeout()
				)
				task_manager.add_child(black_screen_timer)
				black_screen_timer.start()

		# Move protagonist to position
		var protagonist = game_scene.get_node("Protagonist")
		var protagonist_pos = game_scene.get_node("ProtagonistPos")
		if protagonist and protagonist_pos:
			protagonist.global_position = protagonist_pos.global_position
			protagonist.global_rotation = protagonist_pos.global_rotation
			# Reset camera rotation
			if "camera_rotation_y" in protagonist:
				protagonist.camera_rotation_y = protagonist_pos.global_rotation.y
			if "camera_rotation_x" in protagonist:
				protagonist.camera_rotation_x = 0.0

			# Disable inputs during black screen
			protagonist.inputs_disabled = true

		# Set vignette to dark
		var vignette = game_scene.get_node("Control/Vignette")
		if vignette:
			vignette.color = Color(0.12955853, 0.12955844, 0.12955844, 0.47058824)

func _toggle_mouse():
	if visible:
		# Debug menu is now visible - show and enable mouse
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		# Debug menu is now hidden - capture mouse for game
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _create_checkpoints_button() -> void:
	"""Create a button to manually create all checkpoints"""
	if not debug_save_loader:
		return

	var color_rect = get_node_or_null("ColorRect")
	if not color_rect:
		return

	create_checkpoints_button = Button.new()
	create_checkpoints_button.text = "CREATE ALL CHECKPOINTS"
	create_checkpoints_button.custom_minimum_size = Vector2(150, 30)
	create_checkpoints_button.pressed.connect(_on_create_checkpoints_pressed)

	color_rect.add_child(create_checkpoints_button)

	# Position it at the top
	create_checkpoints_button.position = Vector2(10, 10)
func _create_task_buttons() -> void:
	"""Create buttons for each task checkpoint"""
	if not debug_save_loader:
		return

	var game_scene = get_tree().root.find_child("GameScene", true, false)
	if not game_scene:
		return

	var task_manager = game_scene.get_node_or_null("TaskManager")
	if not task_manager:
		return

	var total_tasks = task_manager.tasks.size()

	# Create a container for task buttons if it doesn't exist
	var color_rect = get_node_or_null("ColorRect")
	if not color_rect:
		return

	# Create buttons for each task (0 to total_tasks-1)
	for i in range(total_tasks):
		var button = Button.new()
		button.text = "Task %d" % i
		button.custom_minimum_size = Vector2(100, 30)
		button.pressed.connect(_on_task_button_pressed.bindv([i]))

		color_rect.add_child.call_deferred(button)
		task_buttons[i] = button

		# Position buttons in a grid (3 columns for better layout)
		var row = int(i / 3.0)
		var col = i % 3
		button.position = Vector2(10 + col * 110, 80 + row * 40)

func _on_task_button_pressed(task_index: int) -> void:
	"""Load a task checkpoint when button is pressed"""
	if not debug_save_loader:
		push_error("DebugMenu: DebugSaveLoader not available")
		return

	# Try to load the checkpoint
	if debug_save_loader.load_task_checkpoint(task_index):
		pass
	else:
		pass

func _on_create_checkpoints_pressed() -> void:
	"""Create all task checkpoints when button is pressed"""

	if not debug_save_loader:
		push_error("DebugMenu: DebugSaveLoader not available")
		return

	# Create all checkpoints
	debug_save_loader.save_all_task_checkpoints()

	# Refresh the task buttons after creating checkpoints
	_refresh_task_buttons()

func _refresh_task_buttons() -> void:
	"""Refresh task buttons after checkpoints are created"""
	# Remove existing task buttons using deferred calls to avoid blocking errors
	for button in task_buttons.values():
		if button and button.get_parent():
			button.get_parent().remove_child.call_deferred(button)
			button.queue_free()

	task_buttons.clear()

	# Recreate task buttons
	_create_task_buttons()

# ============================================
# AUTO-SAVE SECTION
# ============================================

func _create_auto_save_section() -> void:
	"""Create buttons for loading auto-saves"""
	if not save_manager:
		return

	var color_rect = get_node_or_null("ColorRect")
	if not color_rect:
		return

	# Create "Load Latest" button
	load_latest_button = Button.new()
	load_latest_button.text = "LOAD LATEST AUTO-SAVE"
	load_latest_button.custom_minimum_size = Vector2(180, 30)
	load_latest_button.pressed.connect(_on_load_latest_pressed)
	color_rect.add_child(load_latest_button)
	load_latest_button.position = Vector2(10, 200)

	# Create section label
	var label = Label.new()
	label.text = "=== AUTO-SAVES ==="
	label.add_theme_font_size_override("font_size", 14)
	color_rect.add_child(label)
	label.position = Vector2(10, 235)

	# Create buttons for existing auto-saves
	_refresh_auto_save_buttons()

func _refresh_auto_save_buttons() -> void:
	"""Refresh auto-save buttons based on available saves"""
	if not save_manager:
		return

	var color_rect = get_node_or_null("ColorRect")
	if not color_rect:
		return

	# Remove existing auto-save buttons
	for button in auto_save_buttons.values():
		if button and button.get_parent():
			button.get_parent().remove_child(button)
			button.queue_free()
	auto_save_buttons.clear()

	# Get all auto-saves
	var auto_saves = save_manager.get_auto_save_checkpoints()

	# Create buttons for each auto-save
	var button_index = 0
	for save_name in auto_saves:
		var task_index = save_manager.get_task_index_from_auto_save(save_name)

		var button = Button.new()
		button.text = "Task %d Auto" % task_index
		button.custom_minimum_size = Vector2(100, 25)
		button.pressed.connect(_on_auto_save_button_pressed.bind(save_name))

		color_rect.add_child(button)
		auto_save_buttons[save_name] = button

		# Position in a grid (3 columns)
		var row = int(button_index / 3)
		var col = button_index % 3
		button.position = Vector2(10 + col * 110, 260 + row * 30)
		button_index += 1

func _on_load_latest_pressed() -> void:
	"""Load the most recent auto-save"""
	if save_manager:
		save_manager.load_latest_auto_save()
	else:
		push_error("DebugMenu: SaveManager not available")

func _on_auto_save_button_pressed(save_name: String) -> void:
	"""Load a specific auto-save"""
	if save_manager:
		save_manager.load_checkpoint(save_name)
	else:
		push_error("DebugMenu: SaveManager not available")

func _on_auto_save_completed(_save_name: String) -> void:
	"""Called when a new auto-save is created - refresh buttons"""
	_refresh_auto_save_buttons()

# ============================================
# CHECKPOINT NODE SECTION
# ============================================

func _create_checkpoint_node_section() -> void:
	"""Create section for checkpoint node saves (for future use)"""
	if not save_manager:
		return

	var color_rect = get_node_or_null("ColorRect")
	if not color_rect:
		return

	# Create section label
	var label = Label.new()
	label.text = "=== CHECKPOINT NODES ==="
	label.add_theme_font_size_override("font_size", 14)
	color_rect.add_child(label)
	label.position = Vector2(10, 350)

	# Refresh checkpoint node buttons
	_refresh_checkpoint_node_buttons()

func _refresh_checkpoint_node_buttons() -> void:
	"""Refresh checkpoint node buttons based on available saves"""
	if not save_manager:
		return

	var color_rect = get_node_or_null("ColorRect")
	if not color_rect:
		return

	# Remove existing checkpoint node buttons
	for button in checkpoint_node_buttons.values():
		if button and button.get_parent():
			button.get_parent().remove_child(button)
			button.queue_free()
	checkpoint_node_buttons.clear()

	# Get all checkpoint node saves
	var checkpoint_saves = save_manager.get_checkpoint_node_saves()

	if checkpoint_saves.is_empty():
		# Show placeholder text
		var placeholder = Label.new()
		placeholder.text = "(No checkpoint nodes yet)"
		placeholder.add_theme_font_size_override("font_size", 12)
		placeholder.modulate = Color(0.7, 0.7, 0.7, 1.0)
		color_rect.add_child(placeholder)
		placeholder.position = Vector2(10, 375)
		checkpoint_node_buttons["_placeholder"] = placeholder
		return

	# Create buttons for each checkpoint node save
	var button_index = 0
	for save_name in checkpoint_saves:
		var checkpoint_id = save_manager.get_checkpoint_id_from_save(save_name)

		var button = Button.new()
		button.text = checkpoint_id
		button.custom_minimum_size = Vector2(100, 25)
		button.pressed.connect(_on_checkpoint_node_button_pressed.bind(checkpoint_id))

		color_rect.add_child(button)
		checkpoint_node_buttons[checkpoint_id] = button

		# Position in a grid (3 columns)
		var row = int(button_index / 3)
		var col = button_index % 3
		button.position = Vector2(10 + col * 110, 375 + row * 30)
		button_index += 1

func _on_checkpoint_node_button_pressed(checkpoint_id: String) -> void:
	"""Load a checkpoint node save"""
	if save_manager:
		if save_manager.load_from_checkpoint_node(checkpoint_id):
			pass
	else:
		push_error("DebugMenu: SaveManager not available")

func _on_checkpoint_triggered(_checkpoint_name: String) -> void:
	"""Called when a checkpoint node is triggered - refresh buttons"""
	_refresh_checkpoint_node_buttons()

func _create_wipe_button() -> void:
	"""Create a button to wipe all save data"""
	if not save_manager:
		return

	var color_rect = get_node_or_null("ColorRect")
	if not color_rect:
		return

	wipe_all_button = Button.new()
	wipe_all_button.text = "WIPE ALL SAVES"
	wipe_all_button.custom_minimum_size = Vector2(120, 30)
	wipe_all_button.add_theme_color_override("font_color", Color.RED)
	wipe_all_button.pressed.connect(_on_wipe_all_pressed)

	color_rect.add_child(wipe_all_button)

	# Position at the bottom of the debug menu
	wipe_all_button.position = Vector2(10, 480)

func _on_wipe_all_pressed() -> void:
	if save_manager:
		save_manager.delete_all_save_data()

func _on_save_wiped() -> void:
	"""Refresh all button lists when saves are wiped"""
	_refresh_task_buttons()
	_refresh_auto_save_buttons()
	_refresh_checkpoint_node_buttons()

# Console test functions
func test_checkpoint_1():
	_load_checkpoint_godmode(1)

func test_checkpoint_2():
	_load_checkpoint_godmode(2)

func test_save_all_tasks():
	"""Console command to save all task checkpoints"""
	if debug_save_loader:
		debug_save_loader.save_all_task_checkpoints()

func test_list_checkpoints():
	"""Console command to list all available checkpoints"""
	if debug_save_loader:
		debug_save_loader.print_checkpoint_info()

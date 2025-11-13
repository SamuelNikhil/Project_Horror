extends Control

var save_manager: Node
var checkpoint1_button: Button
var checkpoint2_button: Button

func _ready():
	# Hide debug menu initially
	visible = false
	
	# Find buttons
	checkpoint1_button = get_node_or_null("ColorRect/CheckPoint1")
	checkpoint2_button = get_node_or_null("ColorRect/CheckPoint2")
	
	print("DebugMenu: Found buttons - CheckPoint1: ", checkpoint1_button != null, ", CheckPoint2: ", checkpoint2_button != null)
	
	if checkpoint1_button:
		checkpoint1_button.pressed.connect(_on_checkpoint1_pressed)
		print("DebugMenu: Connected CheckPoint1 button")
	if checkpoint2_button:
		checkpoint2_button.pressed.connect(_on_checkpoint2_pressed)
		print("DebugMenu: Connected CheckPoint2 button")
	
	# Find save manager from scene root
	var root = get_tree().root
	if root:
		save_manager = root.find_child("SaveManager", true, false)
		print("DebugMenu: SaveManager found: ", save_manager != null)
		if not save_manager:
			push_error("DebugMenu: SaveManager not found in scene tree")

func _process(_delta):
	# Toggle debug menu with F2 (Debug input action)
	if Input.is_action_just_pressed("Debug"):
		visible = !visible
		_toggle_mouse()

func _on_checkpoint1_pressed():
	print("DebugMenu: Checkpoint 1 button pressed (GODMODE)")
	if save_manager:
		print("DebugMenu: Using godmode checkpoint loading")
		_load_checkpoint_godmode(1)
	else:
		push_error("DebugMenu: SaveManager reference is null")

func _on_checkpoint2_pressed():
	print("DebugMenu: Checkpoint 2 button pressed (GODMODE)")
	if save_manager:
		print("DebugMenu: Using godmode checkpoint loading")
		_load_checkpoint_godmode(2)
	else:
		push_error("DebugMenu: SaveManager reference is null")

func _load_checkpoint_godmode(checkpoint_id: int):
	"""Load checkpoint state directly without save files (godmode debugging)"""
	print("DebugMenu: _load_checkpoint_godmode called with checkpoint_id: ", checkpoint_id)
	
	# Find GameScene by name
	var game_scene = get_tree().root.find_child("GameScene", true, false)
	if not game_scene:
		push_error("DebugMenu: Cannot find GameScene")
		return
	
	print("DebugMenu: Found GameScene: ", game_scene.name)
	
	if checkpoint_id == 1:
		# Checkpoint 1: Start of GameScene
		print("DebugMenu: Loading Checkpoint 1 - Start of GameScene")
		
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
		var vignette = game_scene.get_node("Control/Vigentte")
		if vignette:
			vignette.color = Color(0.12955853, 0.12955844, 0.12955844, 0.47058824)
		
		# Hide hotdog
		var hotdog = game_scene.get_node("Kitchen/cutlery(spoon plate)/Hotdog")
		if hotdog:
			hotdog.visible = false
		
		print("DebugMenu: Checkpoint 1 loaded successfully")
		
	elif checkpoint_id == 2:
		# Checkpoint 2: 10sec BlackScreen state
		print("DebugMenu: Loading Checkpoint 2 - 10sec BlackScreen")
		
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
					print("DebugMenu: Black screen timeout reached")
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
		var vignette = game_scene.get_node("Control/Vigentte")
		if vignette:
			vignette.color = Color(0.12955853, 0.12955844, 0.12955844, 0.47058824)
		
		print("DebugMenu: Checkpoint 2 loaded successfully")
	
	print("DebugMenu: Godmode checkpoint loading complete")

func _toggle_mouse():
	print("DebugMenu: Toggling mouse, visible: ", visible)
	if visible:
		# Debug menu is now visible - show and enable mouse
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		print("DebugMenu: Mouse mode set to VISIBLE")
	else:
		# Debug menu is now hidden - capture mouse for game
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		print("DebugMenu: Mouse mode set to CAPTURED")

# Console test functions
func test_checkpoint_1():
	print("DebugMenu: Testing Checkpoint 1 from console")
	_load_checkpoint_godmode(1)

func test_checkpoint_2():
	print("DebugMenu: Testing Checkpoint 2 from console")
	_load_checkpoint_godmode(2)

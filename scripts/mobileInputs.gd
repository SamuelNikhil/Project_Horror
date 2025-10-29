# MobileInput.gd — Handles joypad thumb drag and character movement with multi-touch support
extends CanvasLayer

# --- Signals ---
signal interact_pressed()
signal camera_drag(relative: Vector2)

# --- Node References ---
@onready var joypad_thumb = $JoypadBg/JoypadThumb
@onready var sprint_button: Button = $SprintIcon/SprintButton
@onready var joypad_bg: TextureRect = $JoypadBg
@onready var camera_touch_area = $CameraTouchArea
@onready var protagonist = get_tree().root.get_node("GameScene/Protagonist")

# Multi-touch tracking
var touch_ids := {}  # Maps touch IDs to their purposes
var is_dragging := false
var drag_start_pos: Vector2 = Vector2.ZERO
var original_thumb_pos: Vector2 = Vector2.ZERO
var joypad_center: Vector2 = Vector2.ZERO
var is_sprint_button_pressed := false

func _ready():
	# Only show mobile UI on Android
	##if OS.get_name() != "Android":
		#visible = false
		#return
	
	# Connect sprint button for hold-to-sprint
	# Note: Button signals will still work as before
	# We're adding multi-touch support through _input for simultaneous actions
	sprint_button.pressed.connect(_on_sprint_button_pressed)
	if sprint_button.has_signal("released"):
		sprint_button.released.connect(_on_sprint_button_released)
	
	# Connect camera touch area
	if camera_touch_area and camera_touch_area.has_signal("gui_input"):
		camera_touch_area.gui_input.connect(_on_camera_gui_input)
	
	# Store original thumb position and joypad center
	original_thumb_pos = joypad_thumb.position
	joypad_center = joypad_bg.size / 2
	
	# Hide mouse for mobile
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func _on_interact_pressed():
	interact_pressed.emit()

# Handle joypad thumb drag and character movement with multi-touch support
func _input(event):
	if !visible:
		return
	
	var thumb_rect = joypad_thumb.get_global_rect()
	
	# Handle mouse input (for testing on desktop)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and thumb_rect.has_point(event.position):
			print("Joypad thumb pressed - starting drag (mouse)")
			is_dragging = true
			drag_start_pos = event.position
			touch_ids[-1] = "joystick"  # Use -1 for mouse
		elif !event.pressed and is_dragging and touch_ids.has(-1):
			print("Joypad thumb released - switching to idle (mouse)")
			is_dragging = false
			joypad_thumb.position = original_thumb_pos
			touch_ids.erase(-1)
			if protagonist and protagonist.has_method("handle_movement_input"):
				protagonist.mobile_direction = Vector2.ZERO
				protagonist.handle_movement_input()
				# Force idle state
				if protagonist.has_method("play_animation"):
					protagonist.play_animation("Idle")
	
	# Handle mouse motion
	elif event is InputEventMouseMotion and is_dragging and touch_ids.has(-1):
		handle_joystick_drag(event.position)
	
	# Handle multi-touch events
	elif event is InputEventScreenTouch:
		if event.pressed:
			# Check if touch is on the joystick
			if thumb_rect.has_point(event.position):
				print("Joypad thumb touched - starting drag (touch ID: ", event.index, ")")
				is_dragging = true
				drag_start_pos = event.position
				touch_ids[event.index] = "joystick"
			# For other UI elements, we let their built-in signals handle them
			# This allows simultaneous touches on different elements
			# The sprint button and other UI elements will handle their own touches
		else:
			# Touch released
			if touch_ids.has(event.index):
				if touch_ids[event.index] == "joystick":
					print("Joypad thumb released - switching to idle (touch ID: ", event.index, ")")
					is_dragging = false
					joypad_thumb.position = original_thumb_pos
					if protagonist and protagonist.has_method("handle_movement_input"):
						protagonist.mobile_direction = Vector2.ZERO
						protagonist.handle_movement_input()
						# Force idle state
						if protagonist.has_method("play_animation"):
							protagonist.play_animation("Idle")
				touch_ids.erase(event.index)
	
	# Handle touch drag events
	elif event is InputEventScreenDrag:
		if touch_ids.has(event.index) and touch_ids[event.index] == "joystick":
			handle_joystick_drag(event.position)

# Helper function to handle joystick dragging
func handle_joystick_drag(current_pos: Vector2):
	var drag_offset = current_pos - drag_start_pos
	var new_pos = original_thumb_pos + drag_offset
	
	# Clamp within JoypadBg bounds
	var max_offset = joypad_bg.size / 2 - joypad_thumb.size / 2
	new_pos.x = clamp(new_pos.x, original_thumb_pos.x - max_offset.x, original_thumb_pos.x + max_offset.x)
	new_pos.y = clamp(new_pos.y, original_thumb_pos.y - max_offset.y, original_thumb_pos.y + max_offset.y)
	
	joypad_thumb.position = new_pos
	
	# Calculate normalized direction for character movement
	var joypad_center_pos = joypad_bg.get_global_position() + joypad_center
	var thumb_center_pos = joypad_thumb.get_global_position() + joypad_thumb.size / 2
	var direction = (thumb_center_pos - joypad_center_pos) / max_offset
	
	# Limit direction to -1 to 1 range
	direction.x = clamp(direction.x, -1.0, 1.0)
	direction.y = clamp(direction.y, -1.0, 1.0)
	
	# Call character movement
	if protagonist and protagonist.has_method("handle_movement_input"):
		protagonist.mobile_direction = Vector2(direction.x, direction.y)
		protagonist.handle_movement_input()

func _on_sprint_button_pressed() -> void:
	# Trigger sprint functionality in protagonist (hold to sprint)
	print("Sprint button pressed - sprinting")
	is_sprint_button_pressed = true
	# Simulate pressing the sprint action to work with protagonist's input system
	Input.action_press("sprint", 1.0)
	
	# Force update protagonist state
	if protagonist and protagonist.has_method("handle_movement_input"):
		protagonist.handle_movement_input()
		# Update animations
		if protagonist.has_method("update_animations"):
			protagonist.update_animations(0.0)

func _on_sprint_button_released() -> void:
	# Stop sprint functionality in protagonist
	print("Sprint button released - walking")
	is_sprint_button_pressed = false
	# Simulate releasing the sprint action
	Input.action_release("sprint")
	
	# Force update protagonist state
	if protagonist and protagonist.has_method("handle_movement_input"):
		protagonist.handle_movement_input()
		# Update animations
		if protagonist.has_method("update_animations"):
			protagonist.update_animations(0.0)

func _process(_delta):
	# Continuous check for sprint button hold/release state
	if sprint_button:
		if sprint_button.button_pressed and not is_sprint_button_pressed:
			# Button just started being pressed
			is_sprint_button_pressed = true
			Input.action_press("sprint", 1.0)
			print("Sprint button pressed (hold) - sprinting")
			
			# Force update protagonist state
			if protagonist and protagonist.has_method("handle_movement_input"):
				protagonist.handle_movement_input()
				# Update animations
				if protagonist.has_method("update_animations"):
					protagonist.update_animations(0.0)
					
		elif not sprint_button.button_pressed and is_sprint_button_pressed:
			# Button just got released
			is_sprint_button_pressed = false
			Input.action_release("sprint")
			print("Sprint button released (hold) - walking")
			
			# Force update protagonist state
			if protagonist and protagonist.has_method("handle_movement_input"):
				protagonist.handle_movement_input()
				# Update animations
				if protagonist.has_method("update_animations"):
					protagonist.update_animations(0.0)

# Camera drag handling

# Handle camera movement using CameraTouchArea TouchScreenButton
func _on_joypad_thumb_mouse_entered() -> void:
	# This method is connected to the mouse_entered signal in the scene
	# No specific action needed as mouse input is handled in _input function
	pass


func _on_camera_gui_input(event):
	if event is InputEventScreenDrag:
		# For touch on mobile only
		camera_drag.emit(event.relative)

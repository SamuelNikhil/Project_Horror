# MobileInput.gd — Handles joypad thumb drag and character movement with multi-touch support
extends CanvasLayer

# --- Signals ---
signal interact_pressed()
signal camera_drag(relative: Vector2)
signal phone_pressed()

# --- Node References ---
@onready var joypad_thumb = $JoypadBg/JoypadThumb
@onready var sprint_button: Button = $SprintIcon/SprintButton
@onready var interact_button: Button = $InteractIcon/InteractButton
@onready var phone_button: Button = $PhoneIcon/PhoneButton
@onready var joypad_bg: TextureRect = $JoypadBg
@onready var camera_touch_area = $touchArea
@onready var protagonist = get_tree().root.get_node("GameScene/Protagonist")

@export_category("Camera")
@export var camera_drag_scale: float = 0.35  # sensitivity multiplier for camera drag

# Multi-touch tracking
var touch_ids := {}  # Maps touch IDs to their purposes
var is_dragging := false
var drag_start_pos: Vector2 = Vector2.ZERO
var original_thumb_pos: Vector2 = Vector2.ZERO
var joypad_center: Vector2 = Vector2.ZERO
var is_sprint_button_pressed := false
var camera_touch_id: int = -1
var sprint_touch_id: int = -1

func _is_camera_touch_position(position: Vector2) -> bool:
	if sprint_button and sprint_button.get_global_rect().has_point(position):
		return false
	if camera_touch_area:
		var rect: Rect2 = camera_touch_area.get_global_rect()
		return rect.has_point(position)
	# Fallback: accept touches on right half of screen
	var viewport_size := get_viewport().get_visible_rect().size
	return position.x >= viewport_size.x * 0.55

func _resolve_camera_touch_area() -> ColorRect:
	var area: ColorRect = get_node_or_null("TouchArea") as ColorRect
	if area:
		return area
	area = get_node_or_null("CameraTouchArea") as ColorRect
	if area:
		return area
	return null

func _emit_camera_drag(delta: Vector2) -> void:
	camera_drag.emit(delta * camera_drag_scale)

func _press_sprint() -> void:
	if sprint_button:
		sprint_button.button_pressed = true
		if sprint_button.has_method("set_pressed"):
			sprint_button.set_pressed(true)
	if not is_sprint_button_pressed:
		_on_sprint_button_pressed()

func _release_sprint() -> void:
	if sprint_button:
		sprint_button.button_pressed = false
		if sprint_button.has_method("set_pressed"):
			sprint_button.set_pressed(false)
	if is_sprint_button_pressed:
		_on_sprint_button_released()

func _ready():
	# Only show mobile UI on Android
	if OS.get_name() != "Android":
		visible = false
		return
	
	# Connect sprint button for hold-to-sprint
	# Note: Button signals will still work as before
	# We're adding multi-touch support through _input for simultaneous actions
	sprint_button.pressed.connect(_on_sprint_button_pressed)
	if sprint_button.has_signal("released"):
		sprint_button.released.connect(_on_sprint_button_released)

	# Connect interact button (in case the signal isn't wired in the scene)
	if interact_button and not interact_button.pressed.is_connected(_on_interact_button_pressed):
		interact_button.pressed.connect(_on_interact_button_pressed)
	
	# Connect phone button
	if phone_button and not phone_button.pressed.is_connected(_on_phone_button_pressed):
		phone_button.pressed.connect(_on_phone_button_pressed)

	# Connect camera touch area for optional GUI input (drag debugging)
	if camera_touch_area and camera_touch_area.has_signal("gui_input"):
		camera_touch_area.gui_input.connect(_on_camera_gui_input)
	
	# Store original thumb position and joypad center
	original_thumb_pos = joypad_thumb.position
	joypad_center = joypad_bg.size / 2
	
	# Hook camera drag signal to protagonist for mobile look control
	connect_camera_drag_signal()
	
	# Hide mouse only on mobile builds so desktop keeps its capture behaviour
	if OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _trigger_interact_action():
	# Only emit signal for doors/switches, NOT for objects
	interact_pressed.emit()

func connect_camera_drag_signal() -> void:
	if not protagonist:
		return
	if not protagonist.has_method("_on_mobile_camera_drag"):
		return
	if camera_drag.is_connected(protagonist._on_mobile_camera_drag):
		return
	camera_drag.connect(protagonist._on_mobile_camera_drag)

# Handle joypad thumb drag and character movement with multi-touch support
func _input(event):
	if !visible:
		return
	
	var thumb_rect = joypad_thumb.get_global_rect()
	
	# Handle mouse input (for testing on desktop)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and thumb_rect.has_point(event.position):
			is_dragging = true
			drag_start_pos = event.position
			touch_ids[-1] = "joystick"  # Use -1 for mouse
		elif event.pressed and sprint_button and sprint_button.get_global_rect().has_point(event.position):
			sprint_touch_id = -999  # dedicated mouse sprint marker
			touch_ids[-1] = "sprint"
			_press_sprint()
		elif event.pressed and _is_camera_touch_position(event.position):
			camera_touch_id = -1
			touch_ids[-1] = "camera"
		elif !event.pressed and touch_ids.has(-1):
			if touch_ids[-1] == "joystick" and is_dragging:
				is_dragging = false
				# Reset thumb to center of joypad background
				var center_pos = joypad_center - (joypad_thumb.size / 2)
				joypad_thumb.position = center_pos
				if protagonist and protagonist.has_method("handle_movement_input"):
					protagonist.mobile_direction = Vector2.ZERO
					protagonist.handle_movement_input()
					# Force idle state
					if protagonist.has_method("play_animation"):
						protagonist.play_animation("Idle")
			elif touch_ids[-1] == "camera":
				camera_touch_id = -1
			elif touch_ids[-1] == "sprint":
				sprint_touch_id = -1
				_release_sprint()
			touch_ids.erase(-1)

	# Handle mouse motion
	elif event is InputEventMouseMotion and touch_ids.has(-1):
		if touch_ids[-1] == "joystick" and is_dragging:
			handle_joystick_drag(event.position)
		elif touch_ids[-1] == "camera":
			_emit_camera_drag(event.relative)
	
	# Handle multi-touch events
	elif event is InputEventScreenTouch:
		if event.pressed:
			# Check if touch is on the joystick
			if thumb_rect.has_point(event.position):
				is_dragging = true
				drag_start_pos = event.position
				touch_ids[event.index] = "joystick"
			# Check for camera touch area
			elif sprint_button and sprint_button.get_global_rect().has_point(event.position):
				sprint_touch_id = event.index
				touch_ids[event.index] = "sprint"
				_press_sprint()
			elif _is_camera_touch_position(event.position):
				camera_touch_id = event.index
				touch_ids[event.index] = "camera"
			# For other UI elements, we let their built-in signals handle them
			# This allows simultaneous touches on different elements
			# The sprint button and other UI elements will handle their own touches
		else:
			# Touch released
			if touch_ids.has(event.index):
				if touch_ids[event.index] == "joystick":
					is_dragging = false
					# Reset thumb to center of joypad background
					var center_pos = joypad_center - (joypad_thumb.size / 2)
					joypad_thumb.position = center_pos
					if protagonist and protagonist.has_method("handle_movement_input"):
						protagonist.mobile_direction = Vector2.ZERO
						protagonist.handle_movement_input()
						# Force idle state
						if protagonist.has_method("play_animation"):
							protagonist.play_animation("Idle")
				elif touch_ids[event.index] == "camera":
					camera_touch_id = -1
				elif touch_ids[event.index] == "sprint":
					sprint_touch_id = -1
					_release_sprint()
				touch_ids.erase(event.index)
	
	# Handle touch drag events
	elif event is InputEventScreenDrag:
		if touch_ids.has(event.index):
			if touch_ids[event.index] == "joystick":
				handle_joystick_drag(event.position)
			elif touch_ids[event.index] == "camera" and camera_touch_id == event.index:
				_emit_camera_drag(event.relative)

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
		protagonist.mobile_direction = Vector2(-direction.x, direction.y)
		protagonist.handle_movement_input()

func _on_sprint_button_pressed() -> void:
	# Trigger sprint functionality in protagonist (hold to sprint)
	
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
		var sprint_down := sprint_touch_id != -1 or sprint_button.button_pressed
		if sprint_down and not is_sprint_button_pressed:
			_on_sprint_button_pressed()
		elif not sprint_down and is_sprint_button_pressed:
			_on_sprint_button_released()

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


func _on_interact_button_pressed() -> void:
	_trigger_interact_action()

func _on_phone_button_pressed() -> void:
	phone_pressed.emit()

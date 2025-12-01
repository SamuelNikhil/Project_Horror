extends CharacterBody3D

# Movement Settings
@export_category("Movement")
@export var walk_speed: float = 2.5  # Slower for horror atmosphere
@export var sprint_speed: float = 4.5  # Limited sprint for tension
@export var crouch_speed: float = 1.5  # Sneaking speed
@export var acceleration: float = 8.0  # Slower acceleration for weight
@export var deceleration: float = 10.0

# Physics
@export_category("Physics")
@export var gravity: float = 15.0
@export var jump_velocity: float = 4.5

# Camera Settings - First Person Horror
@export_category("Camera")
@export var mouse_sensitivity: float = 0.003  # Adjusted for horror feel
@export var camera_bob_speed: float = 10.0
@export var camera_bob_intensity: float = 0.06  # Subtle bobbing
@export var head_bob_intensity: float = 0.08  # Head movement when walking
@export var sprint_fov_increase: float = 5.0  # FOV change when sprinting
@export var camera_sway_amount: float = 0.02  # Slight camera sway
@export var camera_tilt_amount: float = 0.05  # Camera tilt when strafing

# Grab System Settings
@export_category("Grab System")
@export var grab_ray_distance: float = 3.0  # How far to detect grabbable objects
@export var grab_smooth_speed: float = 12.0  # How smoothly grabbed objects follow
@export var throw_force: float = 5.0  # Force when throwing objects

# Animation
@export_category("Animation")
@export var animation_player_path: NodePath = NodePath("Model/AnimationPlayer")
@onready var animation_player: AnimationPlayer = get_node(animation_player_path) if has_node(animation_player_path) else null

# Nodes
@onready var camera: Camera3D = $Camera3D
@onready var ray_target: RayCast3D = $Camera3D/RayTarget
@onready var grab_target: Node3D = $Camera3D/GrabTarget
@onready var phone_target: Node3D = $Camera3D/PhoneTarget
@onready var mobile_input = get_tree().root.get_node("GameScene/Control/MobileUI") if get_tree().root.has_node("GameScene/Control/MobileUI") else null
@onready var take_drop_label: Label = get_tree().root.get_node_or_null("GameScene/Control/Take_Drop")
@onready var nokia_phone: Node3D = get_tree().root.get_node_or_null("GameScene/Nokia_N95")
@onready var task_manager: Node = get_tree().root.get_node_or_null("GameScene/TaskManager")
@onready var walk_sound: AudioStreamPlayer3D = $Walk
@onready var run_sound: AudioStreamPlayer3D = $Run

# Mobile input
var mobile_direction: Vector2 = Vector2.ZERO

# Camera variables
var camera_rotation_x: float = 0.0  # Vertical rotation (pitch)
var camera_rotation_y: float = 0.0  # Horizontal rotation (yaw)
var camera_bob_time: float = 0.0
var camera_sway_time: float = 0.0
var base_fov: float = 75.0
var target_fov: float = 75.0
var camera_yaw_offset: float = 0.0
const BED_YAW_HALF_RANGE: float = PI / 2.0
const BED_HEAD_PIVOT_RADIUS: float = 0.12
var is_in_bed: bool = false
var bed_yaw_center: float = 0.0
var is_in_chair: bool = false
var chair_yaw_center: float = 0.0

# Movement variables
var input_direction: Vector3 = Vector3.ZERO
var is_sprinting: bool = false
var is_crouching: bool = false

# Camera position from scene
var camera_base_position: Vector3 = Vector3.ZERO

# Grab system variables
var grabbed_object: GrabbableObject = null
var hovered_object: GrabbableObject = null
var is_holding_object: bool = false
var can_grab: bool = false  # Controls whether raycast interaction is enabled

var is_mobile_platform: bool = OS.has_feature("mobile")
var mobile_interact_requested: bool = false

# Phone system
var is_holding_phone: bool = false
var phone_close_timer: Timer

# Hotdog interaction system
signal hotdog_interaction
var hotdog_hovered: bool = false

# Input control
var inputs_disabled: bool = false
var allow_camera_while_disabled: bool = false

# Mobile tap detection for grab system
var mobile_tap_time: float = 0.0
var mobile_tap_count: int = 0
var mobile_double_tap_threshold: float = 0.3  # Time window for double tap
var mobile_touch_start_pos: Vector2 = Vector2.ZERO
var mobile_touch_moved: bool = false
var mobile_drag_threshold: float = 20.0  # Pixels moved to consider it a drag

# Animation states
enum MovementState { IDLE, WALKING, SPRINTING, CROUCHING}
var current_state: MovementState = MovementState.IDLE

func _ready():
	if OS.get_name() == "Android":
		Engine.max_fps = 60
	if is_mobile_platform:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	
	# Set up phone auto-close timer
	phone_close_timer = Timer.new()
	phone_close_timer.one_shot = true
	phone_close_timer.timeout.connect(_on_phone_close_timeout)
	add_child(phone_close_timer)
	
	# Capture initial camera transform (use height from scene, align forward)
	var initial_camera_pos: Vector3 = camera.position
	camera_base_position = Vector3(0.0, initial_camera_pos.y, abs(initial_camera_pos.z))
	camera_yaw_offset = camera.rotation.y
	
	# Store base FOV (override for mobile)
	base_fov = camera.fov
	if is_mobile_platform:
		base_fov = 70.0
		camera.fov = base_fov
	target_fov = base_fov
	
	# Initialize camera rotation to face forward
	camera_rotation_y = rotation.y
	camera_rotation_x = camera.rotation.x
	camera.rotation = Vector3(0.0, camera_yaw_offset, 0.0)
	camera.position = camera_base_position
	
	# Connect mobile input if available
	if mobile_input:
		if mobile_input.has_signal("camera_drag") and not mobile_input.camera_drag.is_connected(_on_mobile_camera_drag):
			mobile_input.camera_drag.connect(_on_mobile_camera_drag)
		if mobile_input.has_signal("interact_pressed") and not mobile_input.interact_pressed.is_connected(_on_mobile_interact_pressed):
			mobile_input.interact_pressed.connect(_on_mobile_interact_pressed)
		if mobile_input.has_signal("phone_pressed") and not mobile_input.phone_pressed.is_connected(_on_mobile_phone_pressed):
			mobile_input.phone_pressed.connect(_on_mobile_phone_pressed)
	if take_drop_label:
		take_drop_label.visible = false
	
	# Ensure phone references are valid for dedicated phone system
	if not phone_target:
		push_warning("PhoneTarget node not found under Camera3D")
	if not nokia_phone:
		push_warning("Nokia_N95 node not found in scene")
	else:
		nokia_phone.visible = false
	
	# Set up raycast for grab system
	if ray_target:
		ray_target.enabled = can_grab
		ray_target.target_position = Vector3(0, 0, -grab_ray_distance)
		ray_target.collision_mask = 1  # Adjust based on your layer setup
	
	if walk_sound:
		walk_sound.stream.loop = true
	if run_sound:
		run_sound.stream.loop = true
	
	# Preload sounds to avoid delay
	if walk_sound:
		walk_sound.play()
		walk_sound.stop()
	if run_sound:
		run_sound.play()
		run_sound.stop()

func _input(event):
	# Skip all input processing if inputs are disabled
	if inputs_disabled:
		if allow_camera_while_disabled and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			camera_rotation_y -= event.relative.x * mouse_sensitivity
			camera_rotation_x -= event.relative.y * mouse_sensitivity
			camera_rotation_x = clamp(camera_rotation_x, deg_to_rad(-85), deg_to_rad(85))
			_apply_camera_yaw_constraints()
		return
	
	# Handle mouse camera movement (desktop)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_rotation_y -= event.relative.x * mouse_sensitivity
		camera_rotation_x -= event.relative.y * mouse_sensitivity
		# Clamp vertical rotation for realistic head movement
		camera_rotation_x = clamp(camera_rotation_x, deg_to_rad(-85), deg_to_rad(85))
		_apply_camera_yaw_constraints()
	
	# Mobile: Handle screen touches for object interaction
	if is_mobile_platform:
		if event is InputEventScreenTouch:
			if event.pressed:
				# Touch started - record position
				if _is_tap_on_object(event.position):
					mobile_touch_start_pos = event.position
					mobile_touch_moved = false
			else:
				# Touch released - check if it was a tap (not a drag)
				if _is_tap_on_object(event.position) and not mobile_touch_moved:
					mobile_tap_count += 1
					mobile_tap_time = 0.0
					update_take_drop_prompt()
					
					if mobile_tap_count == 2:
						# Double tap detected - place object
						if is_holding_object:
							release_object()
						mobile_tap_count = 0
						mobile_tap_time = 0.0
						
		elif event is InputEventScreenDrag:
			# Track if touch moved (for camera drag)
			if _is_tap_on_object(event.position):
				var distance = event.position.distance_to(mobile_touch_start_pos)
				if distance > mobile_drag_threshold:
					mobile_touch_moved = true
	
	# Phone grab system (F1 key on desktop)
	if event is InputEventKey and event.keycode == KEY_F1 and event.pressed:
		toggle_phone()
	
	# Hotdog interaction (E key on desktop)
	if event is InputEventKey and event.keycode == KEY_E and event.pressed and hotdog_hovered:
		hotdog_interaction.emit()
		return
	
	# Toggle mouse capture
	if Input.is_action_just_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_mobile_camera_drag(relative: Vector2):
	# Handle camera movement on mobile devices
	camera_rotation_y -= relative.x * mouse_sensitivity
	camera_rotation_x -= relative.y * mouse_sensitivity
	# Clamp vertical rotation
	camera_rotation_x = clamp(camera_rotation_x, deg_to_rad(-85), deg_to_rad(85))
	_apply_camera_yaw_constraints()

func _apply_camera_yaw_constraints() -> void:
	if is_in_bed:
		var delta := wrapf(camera_rotation_y - bed_yaw_center, -PI, PI)
		delta = clamp(delta, -BED_YAW_HALF_RANGE, BED_YAW_HALF_RANGE)
		camera_rotation_y = bed_yaw_center + delta
	elif is_in_chair:
		var delta := wrapf(camera_rotation_y - chair_yaw_center, -PI, PI)
		delta = clamp(delta, -BED_YAW_HALF_RANGE, BED_YAW_HALF_RANGE)
		camera_rotation_y = chair_yaw_center + delta

func _on_mobile_interact_pressed() -> void:
	# Receive interact button presses from mobile UI (for doors, switches, etc)
	# NOT used for object grabbing anymore
	mobile_interact_requested = true

func _on_mobile_phone_pressed() -> void:
	# Handle phone button press from mobile UI
	toggle_phone()

func _is_tap_on_object(tap_position: Vector2) -> bool:
	# Check if tap is in center area (not on UI elements)
	# Exclude joystick area (left side) and buttons (right side edges)
	var viewport_size := get_viewport().get_visible_rect().size
	
	# Joystick is on left side (roughly 20% of screen width)
	if tap_position.x < viewport_size.x * 0.2:
		return false
	
	# Sprint/interact buttons are on right edge (roughly 15% of screen width)
	if tap_position.x > viewport_size.x * 0.85:
		return false
	
	# Center area is for object interaction
	return true

func _physics_process(delta):
	handle_movement_input()
	handle_gravity(delta)
	apply_movement(delta)
	update_camera(delta)
	update_grab_system(delta)
	update_phone_position(delta)  # Add phone position update
	update_animations(delta)
	move_and_slide()
	if is_in_bed:
		rotation.y = fmod(bed_yaw_center, TAU)
	elif is_in_chair:
		rotation.y = fmod(chair_yaw_center, TAU)
	else:
		rotation.y = fmod(camera_rotation_y, TAU)

func handle_movement_input() -> void:
	# Skip movement input processing if inputs are disabled
	if inputs_disabled:
		input_direction = Vector3.ZERO
		is_sprinting = false
		return
	
	# Get input direction
	input_direction = Vector3.ZERO
	
	# Use mobile input if available, otherwise fall back to keyboard
	var move_forward = mobile_direction.y < -0.1 or Input.is_action_pressed("ui_up")
	var move_backward = mobile_direction.y > 0.1 or Input.is_action_pressed("ui_down")
	var strafe_left = mobile_direction.x < -0.1 or Input.is_action_pressed("ui_left")
	var strafe_right = mobile_direction.x > 0.1 or Input.is_action_pressed("ui_right")
	
	# Build direction based on camera's forward/right vectors
	var camera_basis = Transform3D(Basis(), Vector3.ZERO).rotated(Vector3.UP, rotation.y)
	var forward = camera_basis.basis.z
	var right = camera_basis.basis.x
	
	if move_forward:
		input_direction += forward
	if move_backward:
		input_direction -= forward
	if strafe_left:
		input_direction -= right
	if strafe_right:
		input_direction += right
	
	input_direction = input_direction.normalized()
	
	# Check for sprinting (mobile or keyboard)
	is_sprinting = Input.is_action_pressed("sprint") and input_direction != Vector3.ZERO and is_on_floor()
	
	# Determine current speed based on state
	var current_speed = walk_speed
	if is_sprinting:
		current_speed = sprint_speed
		target_fov = base_fov + sprint_fov_increase  # FOV effect when sprinting
	elif is_crouching:
		current_speed = crouch_speed
	else:
		target_fov = base_fov
	
	# Apply movement
	var target_velocity = input_direction * current_speed
	velocity.x = lerp(velocity.x, target_velocity.x, acceleration * get_physics_process_delta_time())
	velocity.z = lerp(velocity.z, target_velocity.z, acceleration * get_physics_process_delta_time())

func handle_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = -0.1  # Small downward force to stay grounded

func apply_movement(delta: float) -> void:
	# Apply friction when no input
	if input_direction == Vector3.ZERO and is_on_floor():
		velocity.x = lerp(velocity.x, 0.0, deceleration * delta)
		velocity.z = lerp(velocity.z, 0.0, deceleration * delta)

func update_animations(_delta: float) -> void:
	# Skip animation updates when in bed or chair to preserve sitting/sleeping animations
	if is_in_bed or is_in_chair:
		return
	# Determine movement state using horizontal speed only
	var new_state: MovementState = MovementState.IDLE
	var horizontal_speed = Vector2(velocity.x, velocity.z).length()
	
	if horizontal_speed > 0.05:
		if is_sprinting:
			new_state = MovementState.SPRINTING
		elif is_crouching:
			new_state = MovementState.CROUCHING
		else:
			new_state = MovementState.WALKING
	
	# Update animation only if state changed
	if new_state != current_state:
		current_state = new_state
		
		# Handle sound playback based on movement state
		if new_state == MovementState.WALKING or new_state == MovementState.CROUCHING:
			if walk_sound and not walk_sound.is_playing():
				walk_sound.play()
			if run_sound and run_sound.is_playing():
				run_sound.stop()
		elif new_state == MovementState.SPRINTING:
			if run_sound and not run_sound.is_playing():
				run_sound.play()
			if walk_sound and walk_sound.is_playing():
				walk_sound.stop()
		else:  # IDLE
			if walk_sound and walk_sound.is_playing():
				walk_sound.stop()
			if run_sound and run_sound.is_playing():
				run_sound.stop()
		
		if animation_player:
			match current_state:
				MovementState.IDLE:
					if animation_player.has_animation("Idle"):
						animation_player.play("Idle")
						animation_player.speed_scale = 1.0
				MovementState.WALKING:
					if animation_player.has_animation("Walking"):
						animation_player.play("Walking")
						animation_player.speed_scale = 1.0
				MovementState.SPRINTING:
					if animation_player.has_animation("Running"):
						animation_player.play("Running")
						animation_player.speed_scale = 1.3
				MovementState.CROUCHING:
					if animation_player.has_animation("Walking"):
						animation_player.play("Walking")
						animation_player.speed_scale = 0.7

func update_camera(delta: float) -> void:
	# Apply camera rotation (pitch + fixed yaw offset; yaw handled by body)
	camera.rotation.x = camera_rotation_x
	var yaw_local = camera_yaw_offset
	var bed_head_delta: float = 0.0
	var chair_head_delta: float = 0.0
	if is_in_bed:
		bed_head_delta = wrapf(camera_rotation_y - bed_yaw_center, -PI, PI)
		yaw_local += bed_head_delta
	elif is_in_chair:
		chair_head_delta = wrapf(camera_rotation_y - chair_yaw_center, -PI, PI)
		yaw_local += chair_head_delta
	camera.rotation.y = yaw_local
	
	# Calculate camera position with effects
	var camera_pos = camera_base_position
	
	var horizontal_speed = Vector2(velocity.x, velocity.z).length()

	# Head bobbing effect when moving
	if is_on_floor() and horizontal_speed > 0.1:
		var bob_speed = camera_bob_speed
		var bob_intensity = camera_bob_intensity
		
		if is_sprinting:
			bob_speed *= 1.5
			bob_intensity *= 1.3
		elif is_crouching:
			bob_speed *= 0.7
			bob_intensity *= 0.5
		
		camera_bob_time += delta * bob_speed
		
		# Vertical bobbing
		var bob_y = sin(camera_bob_time) * bob_intensity
		# Horizontal bobbing (subtle side-to-side)
		var bob_x = cos(camera_bob_time * 0.5) * (bob_intensity * 0.5)
		
		camera_pos.y += bob_y
		camera_pos.x += bob_x
	else:
		# Smoothly reset bobbing when stopped
		camera_bob_time = lerp(camera_bob_time, 0.0, delta * 5.0)
	
	# Camera sway (only when moving)
	if horizontal_speed > 0.1:
		camera_sway_time += delta * 0.5
		var sway_x = sin(camera_sway_time) * camera_sway_amount
		var sway_y = cos(camera_sway_time * 0.7) * camera_sway_amount * 0.5
		camera_pos.x += sway_x
		camera_pos.y += sway_y

	if is_in_bed:
		var sin_delta = sin(bed_head_delta)
		var cos_delta = cos(bed_head_delta)
		camera_pos.x += sin_delta * BED_HEAD_PIVOT_RADIUS
		camera_pos.z -= (1.0 - cos_delta) * BED_HEAD_PIVOT_RADIUS
	elif is_in_chair:
		var sin_delta = sin(chair_head_delta)
		var cos_delta = cos(chair_head_delta)
		camera_pos.x += sin_delta * BED_HEAD_PIVOT_RADIUS
		camera_pos.z -= (1.0 - cos_delta) * BED_HEAD_PIVOT_RADIUS
		# Lower camera Y for sitting perspective
		camera_pos.y -= 0.5
	
	# Camera tilt when strafing (adds realism)
	var strafe_input = 0.0
	if Input.is_action_pressed("ui_left") or mobile_direction.x < -0.1:
		strafe_input = -1.0
	elif Input.is_action_pressed("ui_right") or mobile_direction.x > 0.1:
		strafe_input = 1.0
	
	var target_tilt = strafe_input * camera_tilt_amount
	camera.rotation.z = lerp(camera.rotation.z, target_tilt, delta * 5.0)
	
	# Smooth FOV transition for sprint effect
	camera.fov = lerp(camera.fov, target_fov, delta * 8.0)
	
	# Apply final camera position
	camera.position = camera_pos

func update_grab_system(delta: float) -> void:
	if not can_grab or not ray_target:
		return

	# Update raycast
	ray_target.force_raycast_update()

	# Update mobile tap timer
	if is_mobile_platform and mobile_tap_count > 0:
		mobile_tap_time += delta
		if mobile_tap_time > mobile_double_tap_threshold:
			# Single tap detected (timeout)
			if mobile_tap_count == 1 and not is_holding_object:
				# Single tap to grab
				if hovered_object:
					grab_object(hovered_object)
			mobile_tap_count = 0
			mobile_tap_time = 0.0
			update_take_drop_prompt()

	# PC input only - left click for grab/release
	var grab_pressed := Input.is_action_just_pressed("grab") if not is_mobile_platform else false

	if is_holding_object and grabbed_object:
		# Update held object position
		update_held_object(delta)
		
		# PC: left click to release
		if grab_pressed:
			release_object()
	else:
		# Check for grabbable objects
		detect_grabbable_objects()
		
		# PC: left click to grab
		if grab_pressed:
			if hovered_object:
				grab_object(hovered_object)

	update_take_drop_prompt()

func set_bed_state(in_bed: bool) -> void:
	inputs_disabled = in_bed
	allow_camera_while_disabled = in_bed
	can_grab = not in_bed
	if ray_target:
		ray_target.enabled = can_grab
	is_in_bed = in_bed
	if in_bed:
		bed_yaw_center = camera_rotation_y
		_apply_camera_yaw_constraints()
	if in_bed:
		velocity = Vector3.ZERO
		hovered_object = null
		hotdog_hovered = false  # Reset hotdog interaction
		mobile_tap_count = 0
		mobile_tap_time = 0.0
		if take_drop_label:
			take_drop_label.visible = false
		# Stop walk/run audio and play idle animation
		if walk_sound and walk_sound.playing:
			walk_sound.stop()
		if run_sound and run_sound.playing:
			run_sound.stop()
		if animation_player and animation_player.has_animation("Idle"):
			animation_player.play("Idle")
			animation_player.speed_scale = 1.0
	else:
		bed_yaw_center = 0.0
		update_take_drop_prompt()

func set_chair_state(in_chair: bool) -> void:
	inputs_disabled = in_chair
	allow_camera_while_disabled = in_chair
	can_grab = not in_chair
	if ray_target:
		ray_target.enabled = can_grab
	is_in_chair = in_chair
	if in_chair:
		chair_yaw_center = camera_rotation_y
		_apply_camera_yaw_constraints()
	if in_chair:
		velocity = Vector3.ZERO
		hovered_object = null
		hotdog_hovered = false  # Reset hotdog interaction
		mobile_tap_count = 0
		mobile_tap_time = 0.0
		if take_drop_label:
			take_drop_label.visible = false
		# Stop walk/run audio
		if walk_sound and walk_sound.playing:
			walk_sound.stop()
		if run_sound and run_sound.playing:
			run_sound.stop()
		if animation_player and animation_player.has_animation("Sitting"):
			animation_player.play("Sitting")
			animation_player.speed_scale = 1.0
	else:
		chair_yaw_center = 0.0
		update_take_drop_prompt()
		if animation_player and animation_player.has_animation("Idle"):
			animation_player.play("Idle")
			animation_player.speed_scale = 1.0

func detect_grabbable_objects() -> void:
	var previous_hovered = hovered_object
	hovered_object = null
	
	# Reset hotdog hovered flag
	hotdog_hovered = false
	
	if ray_target.is_colliding():
		var collider = ray_target.get_collider()
		
		# Check if it's the hotdog
		if collider and collider.name == "Hotdog":
			hotdog_hovered = true
		# Check if it's a grabbable object
		elif collider is GrabbableObject:
			var grabbable = collider as GrabbableObject
			if grabbable.can_be_grabbed():
				hovered_object = grabbable
				if hovered_object != previous_hovered:
					hovered_object.show_highlight()
			else:
				# Check if this is a placed container with extractable items
				var extractable = grabbable.get_extractable_child()
				if extractable and extractable.can_be_grabbed():
					hovered_object = extractable
					if hovered_object != previous_hovered:
						hovered_object.show_highlight()
	
	# Remove highlight from previous object
	if previous_hovered and previous_hovered != hovered_object:
		previous_hovered.hide_highlight()
	
	update_take_drop_prompt()

func grab_object(obj: GrabbableObject) -> void:
	if not obj or is_holding_object:
		return
	
	grabbed_object = obj
	is_holding_object = true
	
	# Call grab on the object
	grabbed_object.grab()
	grabbed_object.hide_highlight()
	update_take_drop_prompt()

func update_take_drop_prompt() -> void:
	if not take_drop_label:
		return

	var should_show := hovered_object != null or is_holding_object or hotdog_hovered
	take_drop_label.visible = should_show

	if not should_show:
		return

	if is_holding_object:
		take_drop_label.text = "Drop"
	elif hotdog_hovered:
		take_drop_label.text = "Eat"
	else:
		take_drop_label.text = "Take"

func _on_phone_close_timeout() -> void:
	# Auto-close the phone when timer completes
	if is_holding_phone:
		toggle_phone()

func update_phone_position(delta: float) -> void:
	if not is_holding_phone or not nokia_phone or not phone_target:
		return
	
	# Use PhoneTarget for positioning
	var target_pos = phone_target.global_position
	var target_rot = phone_target.global_rotation
	
	# Smoothly move and rotate phone to PhoneTarget
	nokia_phone.global_position = nokia_phone.global_position.lerp(target_pos, delta * grab_smooth_speed)
	nokia_phone.global_rotation = nokia_phone.global_rotation.lerp(target_rot, delta * grab_smooth_speed)

func update_held_object(delta: float) -> void:
	if not grabbed_object or not grab_target:
		return
	
	# Smoothly move object to grab target position
	var target_pos = grab_target.global_position
	var target_rot = grab_target.global_transform.basis.get_rotation_quaternion()
	
	grabbed_object.global_position = grabbed_object.global_position.lerp(target_pos, delta * grab_smooth_speed)
	grabbed_object.quaternion = grabbed_object.quaternion.slerp(target_rot, delta * grab_smooth_speed)

func release_object() -> void:
	if not grabbed_object:
		return
	
	var final_pos = grabbed_object.global_position
	var final_rot = grabbed_object.quaternion
	
	# Release the object
	grabbed_object.release(final_pos, final_rot)
	
	grabbed_object = null
	update_take_drop_prompt()
	is_holding_object = false

func toggle_phone() -> void:
	if not nokia_phone:
		return
	
	# Allow closing phone even if task is no longer active
	if is_holding_phone:
		is_holding_phone = false
		nokia_phone.visible = false
		if phone_close_timer and phone_close_timer.time_left > 0:
			phone_close_timer.stop()
		return

	# Only allow opening when "Take Phone" task is active (task index 3)
	if not task_manager or task_manager.current_task_index != 3:
		return

	is_holding_phone = true
	nokia_phone.visible = true
	nokia_phone.global_position = phone_target.global_position
	nokia_phone.global_rotation = phone_target.global_rotation
	
	# If this is the first time taking the phone (task just completed), start auto-close timer
	if task_manager and task_manager.current_task_index == 3 and task_manager._check_task_3_phone_taken():
		phone_close_timer.start(3.0)  # Close after 3 seconds

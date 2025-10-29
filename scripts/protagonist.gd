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

# Animation
@export_category("Animation")
@export var animation_player_path: NodePath = NodePath("Model/AnimationPlayer")
@onready var animation_player: AnimationPlayer = get_node(animation_player_path) if has_node(animation_player_path) else null

# Nodes
@onready var camera: Camera3D = $Camera3D
@onready var mobile_input = get_tree().root.get_node("GameScene/Control/MobileUI") if get_tree().root.has_node("GameScene/Control/MobileUI") else null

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

# Movement variables
var input_direction: Vector3 = Vector3.ZERO
var is_sprinting: bool = false
var is_crouching: bool = false

# Camera position from scene
var camera_base_position: Vector3 = Vector3.ZERO

# Animation states
enum MovementState { IDLE, WALKING, SPRINTING, CROUCHING}
var current_state: MovementState = MovementState.IDLE

func _ready():
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	
	# Capture initial camera transform (use height from scene, align forward)
	var initial_camera_pos: Vector3 = camera.position
	camera_base_position = Vector3(0.0, initial_camera_pos.y, abs(initial_camera_pos.z))
	camera_yaw_offset = camera.rotation.y
	
	# Store base FOV
	base_fov = camera.fov
	target_fov = base_fov
	
	# Initialize camera rotation to face forward
	camera_rotation_y = rotation.y
	camera_rotation_x = camera.rotation.x
	camera.rotation = Vector3(0.0, camera_yaw_offset, 0.0)
	camera.position = camera_base_position
	
	# Connect mobile input if available
	if mobile_input and mobile_input.has_signal("camera_drag"):
		mobile_input.camera_drag.connect(_on_mobile_camera_drag)

func _input(event):
	# Handle mouse camera movement (desktop)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_rotation_y -= event.relative.x * mouse_sensitivity
		camera_rotation_x -= event.relative.y * mouse_sensitivity
		# Clamp vertical rotation for realistic head movement
		camera_rotation_x = clamp(camera_rotation_x, deg_to_rad(-85), deg_to_rad(85))
	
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

func _physics_process(delta):
	handle_movement_input()
	handle_gravity(delta)
	apply_movement(delta)
	update_camera(delta)
	update_animations(delta)
	move_and_slide()
	rotation.y = fmod(camera_rotation_y, TAU)

func handle_movement_input() -> void:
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
	camera.rotation.y = camera_yaw_offset
	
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

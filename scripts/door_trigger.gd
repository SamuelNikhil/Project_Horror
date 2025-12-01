extends Node3D

# Door opening variables
@export var door_node_path: NodePath  # Path to the door node to animate
@export var open_rotation_degrees: float = 90.0  # Degrees to rotate the door when opening
@export var open_duration: float = 1.0  # Time in seconds for door to fully open
@export var rotation_axis: int = 1  # 0=X, 1=Y, 2=Z axis (local door axes)
@export var hinge_offset_local: Vector3 = Vector3.ZERO  # Local-space offset from door origin to hinge pivot
@onready var open_close: Label = $"../Control/Open_Close"

@onready var door_node = get_node(door_node_path) if door_node_path else null
@onready var door_open_sound: AudioStreamPlayer3D = $Door/DoorOpen if has_node("Door/DoorOpen") else null
@onready var door_close_sound: AudioStreamPlayer3D = $Door/DoorClose if has_node("Door/DoorClose") else null

var player_in_area = false
var is_door_open = false
var door_open_progress = 0.0
var initial_transform: Transform3D
var hinge_global: Vector3
var rotation_axis_vector: Vector3
var _label_tween: Tween
var protagonist: CharacterBody3D = null
var ray_target: RayCast3D = null

func _ready():
	if open_close:
		open_close.visible = false
		var mod_color := open_close.modulate
		mod_color.a = 0.0
		open_close.modulate = mod_color
	# Connect to mobile input interact signal if available
	var mobile_ui = get_tree().root.get_node_or_null("GameScene/Control/MobileUI")
	if mobile_ui and mobile_ui.has_signal("interact_pressed"):
		mobile_ui.interact_pressed.connect(_on_interact_pressed)
	
	# Find protagonist and get rayTarget
	protagonist = get_tree().root.get_node_or_null("GameScene/Protagonist")
	if protagonist:
		ray_target = protagonist.get_node_or_null("Camera3D/RayTarget")
	
	# Store initial door transform & pivot data
	if door_node:
		initial_transform = door_node.global_transform
		rotation_axis_vector = _resolve_rotation_axis(initial_transform, rotation_axis)
		hinge_global = initial_transform.origin + initial_transform.basis * hinge_offset_local
		door_node.global_transform = initial_transform
		# Ensure process is disabled until needed
		set_process(false)

func _show_interaction_prompt():
	# Show interaction prompt
	_fade_label(open_close, 1.0)

func _hide_interaction_prompt():
	# Hide interaction prompt
	_fade_label(open_close, 0.0)

func _on_interact_pressed():
	# Handle mobile interaction
	if player_in_area:
		_interact()

func _input(event):
	# Handle PC interaction with 'E' key
	if event.is_action_pressed("interact"):
		if player_in_area:
			_interact()

func _physics_process(_delta: float) -> void:
	# Check if player is looking at this door using rayTarget
	_update_door_detection()

func _update_door_detection() -> void:
	var was_in_area = player_in_area
	player_in_area = false
	
	if not ray_target:
		return
	
	# Force raycast update to get latest collision
	ray_target.force_raycast_update()
	
	# Check if rayTarget is colliding with this door trigger
	if ray_target.is_colliding():
		var collider = ray_target.get_collider()
		
		# Check if the raycast hit this door trigger or any of its descendants
		var current_node = collider
		while current_node:
			if current_node == self:
				player_in_area = true
				break
			current_node = current_node.get_parent()
	
	# Update prompt visibility based on state change
	if player_in_area and not was_in_area:
		# Only show prompt if not holding an object
		if not _is_player_holding_object():
			_show_interaction_prompt()
	elif not player_in_area and was_in_area:
		_hide_interaction_prompt()

func _interact():
	# Check if player is holding an object - if so, disable door interaction
	if _is_player_holding_object():
		return
	
	# Toggle door open/close state
	if not is_door_open:
		open_door()
	else:
		close_door()

func open_door():
	if not door_node:
		return
	
	is_door_open = true
	if door_open_sound:
		door_open_sound.play()
	# Start opening animation
	set_process(true)

func close_door():
	if not door_node:
		return
	
	is_door_open = false
	if door_close_sound:
		door_close_sound.play()
	# Start closing animation
	set_process(true)

func close_door_silent():
	"""Close the door without playing any sound"""
	if not door_node or not is_door_open:
		return
	
	is_door_open = false
	# Start closing animation without sound
	set_process(true)

func _process(delta):
	if not door_node:
		set_process(false)
		return

	# Update door opening progress
	if is_door_open:
		door_open_progress = min(door_open_progress + delta / open_duration, 1.0)
	else:
		door_open_progress = max(door_open_progress - delta / open_duration, 0.0)

	# Apply rotation to door around hinge
	var rotation_amount = door_open_progress * deg_to_rad(open_rotation_degrees)
	var rotation_basis = Basis(rotation_axis_vector, rotation_amount)
	var offset = initial_transform.origin - hinge_global
	var rotated_offset = rotation_basis * offset
	var new_origin = hinge_global + rotated_offset
	var new_basis = rotation_basis * initial_transform.basis
	door_node.global_transform = Transform3D(new_basis, new_origin)

	# Stop processing when animation is complete
	if (is_door_open and is_equal_approx(door_open_progress, 1.0)) or (not is_door_open and is_equal_approx(door_open_progress, 0.0)):
		set_process(false)
		# Snap to exact transform to avoid floating error
		var final_angle = deg_to_rad(open_rotation_degrees) if is_door_open else 0.0
		_apply_rotation(final_angle)
		door_open_progress = 1.0 if is_door_open else 0.0

func _apply_rotation(angle: float):
	var rotation_basis = Basis(rotation_axis_vector, angle)
	var offset = initial_transform.origin - hinge_global
	var rotated_offset = rotation_basis * offset
	var new_origin = hinge_global + rotated_offset
	var new_basis = rotation_basis * initial_transform.basis
	door_node.global_transform = Transform3D(new_basis, new_origin)

func _fade_label(label: Label, target_alpha: float, duration: float = 0.25):
	if not label:
		return

	var alpha = clamp(target_alpha, 0.0, 1.0)
	if _label_tween and _label_tween.is_running():
		_label_tween.kill()

	label.visible = true
	var tween := create_tween()
	_label_tween = tween
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", alpha, duration)
	if is_zero_approx(alpha):
		tween.finished.connect(func():
			if is_instance_valid(label):
				label.visible = false
		)

func _resolve_rotation_axis(source_transform: Transform3D, axis_index: int) -> Vector3:
	match axis_index:
		0:
			return source_transform.basis.x.normalized()
		1:
			return source_transform.basis.y.normalized()
		2:
			return source_transform.basis.z.normalized()
		_:
			return source_transform.basis.y.normalized()

func _is_player_holding_object() -> bool:
	## Check if the player is currently holding a grabbed object
	if not protagonist:
		return false
	
	# Direct property check
	if "is_holding_object" in protagonist:
		return protagonist.is_holding_object
	
	return false

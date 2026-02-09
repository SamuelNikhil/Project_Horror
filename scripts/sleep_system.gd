extends StaticBody3D

@export var sleep_position_path: NodePath
@export var interaction_label_path: NodePath
@export var wake_position_path: NodePath
@export var interaction_prompt: String = "Left Click to sleep"

# Node references - initialized safely
var sleep_position: Node3D
var protagonist: CharacterBody3D
var wake_position: Node3D
var task_manager: Node
var cine_cams: Node

var interaction_label: Label = null
var ray_target: RayCast3D = null
var player_in_range: bool = false
var _label_tween: Tween = null
var player_sleeping: bool = false
var disable_wake_up: bool = false

func _ready():
	# Initialize node references safely
	_initialize_node_references()

	# Validate scene structure
	if not _validate_scene_structure():
		push_warning("SleepSystem: Scene validation incomplete. Some features may not work.")

	# Setup interaction label
	if interaction_label:
		interaction_label.text = interaction_prompt
		interaction_label.visible = false
		var modulate: Color = interaction_label.modulate
		modulate.a = 0.0
		interaction_label.modulate = modulate

	# Mobile input logic removed

	set_physics_process(true)

func _initialize_node_references() -> void:
	"""Initialize all node references safely with null checks"""
	# Get sleep position (required)
	sleep_position = get_node_or_null(sleep_position_path)
	if not sleep_position:
		push_error("SleepSystem: Sleep position not found at %s. Sleep functionality will not work." % sleep_position_path)

	# Get protagonist (required)
	protagonist = owner.get_node_or_null("Protagonist")
	if not protagonist:
		push_error("SleepSystem: Protagonist not found in scene tree. Sleep functionality will not work.")
	else:
		# Get ray target from protagonist
		ray_target = protagonist.get_node_or_null("Camera3D/RayTarget")
		if not ray_target:
			push_warning("SleepSystem: RayTarget not found on protagonist. Bed interaction will not work.")

	# Get wake position (optional but recommended)
	wake_position = get_node_or_null(wake_position_path)
	if not wake_position:
		push_warning("SleepSystem: Wake position not found at %s. Will use sleep position for wake-up." % wake_position_path)

	# Get task manager (optional)
	task_manager = owner.get_node_or_null("TaskManager")
	if not task_manager:
		push_warning("SleepSystem: TaskManager not found. Task-based sleep sequences will not work.")

	# Get cinematic cameras (optional)
	cine_cams = owner.get_node_or_null("Cine_Cams")
	if not cine_cams:
		push_warning("SleepSystem: Cine_Cams not found. Sleep cutscenes will not work.")

	# Get interaction label (optional)
	if interaction_label_path != NodePath():
		interaction_label = get_node_or_null(interaction_label_path)
		if not interaction_label:
			push_warning("SleepSystem: Interaction label not found at %s. UI prompts will not display." % interaction_label_path)

func _validate_scene_structure() -> bool:
	"""Validate that all required nodes are present in the scene"""
	var validation_errors: Array[String] = []
	var is_valid: bool = true

	# Check required nodes
	if not sleep_position:
		validation_errors.append("Sleep position is required but not found")
		is_valid = false

	if not protagonist:
		validation_errors.append("Protagonist is required but not found")
		is_valid = false

	if not ray_target:
		validation_errors.append("RayTarget is required but not found on protagonist")
		is_valid = false

	# Log validation results
	if not is_valid:
		push_error("SleepSystem: Scene validation failed:")
		for error in validation_errors:
			push_error("  - %s" % error)
	else:
		print("SleepSystem: Scene validation passed")

	return is_valid

func _physics_process(_delta: float) -> void:
	_update_detection()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("grab"):
		_handle_interaction_request()

func _on_interact_pressed() -> void:
	_handle_interaction_request()

func _update_detection() -> void:
	var was_in_range := player_in_range
	player_in_range = false

	if not ray_target:
		return

	ray_target.force_raycast_update()
	if ray_target.is_colliding():
		var collider: Node = ray_target.get_collider()
		var current: Node = collider
		while current:
			if current == self:
				player_in_range = true
				break
			current = current.get_parent()

	if _is_player_holding_object():
		if was_in_range:
			_hide_interaction_prompt()
		player_in_range = false
		return

	if player_in_range and not was_in_range and not player_sleeping:
		_show_interaction_prompt()
	elif was_in_range and not player_in_range:
		_hide_interaction_prompt()

func _handle_interaction_request() -> void:
	if not protagonist:
		push_warning("SleepSystem: Cannot handle interaction - protagonist not found")
		return

	# Check if sleep paralysis is active - prevent wake-up
	if cine_cams and "sleep_paralysis_active" in cine_cams and cine_cams.sleep_paralysis_active:
		return

	if player_sleeping:
		# Prevent wake-up if disabled (Task 6 sleep sequence)
		if disable_wake_up:
			return

		# Normal wake up
		_wake_player()
		return

	if player_in_range and not _is_player_holding_object():
		# Check if task 6 (Time to Sleep) is active
		if task_manager and task_manager.current_task_index == 6 and cine_cams and cine_cams.has_method("start_sleep_cutscene_sequence"):
			_tp_player_and_start_cutscene()
		else:
			_put_player_to_sleep()

func _tp_player_and_start_cutscene() -> void:
	if not protagonist:
		push_warning("SleepSystem: Cannot start cutscene - protagonist not found")
		return

	if not sleep_position:
		push_warning("SleepSystem: Cannot start cutscene - sleep position not found")
		return

	var sleep_transform := sleep_position.global_transform
	protagonist.velocity = Vector3.ZERO
	protagonist.global_position = sleep_transform.origin
	protagonist.global_rotation = sleep_transform.basis.get_euler()

	var sleep_euler := sleep_transform.basis.get_euler()
	if "camera_rotation_y" in protagonist:
		protagonist.camera_rotation_y = sleep_euler.y
	if "camera_rotation_x" in protagonist:
		protagonist.camera_rotation_x = 0.0
	if protagonist.has_method("set_bed_state"):
		protagonist.set_bed_state(true)

	player_sleeping = true
	_hide_interaction_prompt()
	player_in_range = false

	# Disable wake-up interactions during sleep sequence (until 1:11am label fades out)
	disable_wake_up = true

	# Disable grab input to prevent re-interaction during sleep cutscene
	if protagonist:
		protagonist.can_grab = false

	# Start the sleep cutscene after TP
	if cine_cams and cine_cams.has_method("start_sleep_cutscene_sequence"):
		cine_cams.start_sleep_cutscene_sequence()
	else:
		push_warning("SleepSystem: Cannot start sleep cutscene - cine_cams not found or missing method")

func _put_player_to_sleep() -> void:
	if not protagonist:
		push_warning("SleepSystem: Cannot put player to sleep - protagonist not found")
		return

	if not sleep_position:
		push_warning("SleepSystem: Cannot put player to sleep - sleep position not found")
		return

	var sleep_transform := sleep_position.global_transform
	protagonist.velocity = Vector3.ZERO
	protagonist.global_position = sleep_transform.origin
	protagonist.global_rotation = sleep_transform.basis.get_euler()

	var sleep_euler := sleep_transform.basis.get_euler()
	if "camera_rotation_y" in protagonist:
		protagonist.camera_rotation_y = sleep_euler.y
	if "camera_rotation_x" in protagonist:
		protagonist.camera_rotation_x = 0.0
	if protagonist.has_method("set_bed_state"):
		protagonist.set_bed_state(true)

	player_sleeping = true
	_hide_interaction_prompt()
	player_in_range = false

func _wake_player() -> void:
	if not protagonist:
		push_warning("SleepSystem: Cannot wake player - protagonist not found")
		return

	var target_transform: Transform3D
	if wake_position:
		target_transform = wake_position.global_transform
	elif sleep_position:
		target_transform = sleep_position.global_transform
	else:
		push_warning("SleepSystem: Cannot wake player - no wake or sleep position available")
		return

	protagonist.velocity = Vector3.ZERO
	protagonist.global_position = target_transform.origin
	protagonist.global_rotation = target_transform.basis.get_euler()

	var target_euler := target_transform.basis.get_euler()
	if "camera_rotation_y" in protagonist:
		protagonist.camera_rotation_y = target_euler.y
	if "camera_rotation_x" in protagonist:
		protagonist.camera_rotation_x = 0.0
	if protagonist.has_method("set_bed_state"):
		protagonist.set_bed_state(false)

	player_sleeping = false
	_hide_interaction_prompt()
	player_in_range = false

	# Check if sleep paralysis was active and enable water dispenser
	if disable_wake_up == false:  # This was just reset to false after sleep paralysis
		_enable_water_dispenser_after_sleep_paralysis()

func _enable_water_dispenser_after_sleep_paralysis() -> void:
	"""Enable water dispenser interaction after sleep paralysis ends"""
	var water_dispenser = get_tree().current_scene.get_node_or_null("Water_dispenser")
	if not water_dispenser:
		return

	# Try to find child script with enable_interaction method
	for child in water_dispenser.get_children():
		if child.has_method("enable_interaction"):
			child.enable_interaction()
			return

func _show_interaction_prompt() -> void:
	if interaction_label:
		interaction_label.text = interaction_prompt
		_fade_label(interaction_label, 1.0)

func _hide_interaction_prompt() -> void:
	if interaction_label:
		_fade_label(interaction_label, 0.0)

func _fade_label(label: Label, target_alpha: float, duration: float = 0.2) -> void:
	if not label:
		return

	var alpha: float = clamp(target_alpha, 0.0, 1.0)
	if _label_tween and _label_tween.is_running():
		_label_tween.kill()

	label.visible = true
	var tween: Tween = create_tween()
	_label_tween = tween
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", alpha, duration)
	if is_zero_approx(alpha):
		tween.finished.connect(func():
			if is_instance_valid(label):
				label.visible = false)

func _is_player_holding_object() -> bool:
	if not protagonist:
		return false
	if "is_holding_object" in protagonist:
		return protagonist.is_holding_object
	if "grabbed_object" in protagonist:
		return protagonist.grabbed_object != null
	return false

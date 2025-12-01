extends StaticBody3D

@export var sleep_position_path: NodePath
@export var interaction_label_path: NodePath
@export var wake_position_path: NodePath
@export var interaction_prompt: String = "Left Click to sleep"

@onready var sleep_position: Node3D = get_node_or_null(sleep_position_path)
@onready var mobile_ui = get_tree().root.get_node_or_null("GameScene/Control/MobileUI")
@onready var protagonist: CharacterBody3D = get_tree().root.get_node_or_null("GameScene/Protagonist")
@onready var wake_position: Node3D = get_node_or_null(wake_position_path)
@onready var task_manager = get_tree().root.get_node_or_null("GameScene/TaskManager")
@onready var cine_cams = get_tree().root.get_node_or_null("GameScene/Cine_Cams")

var interaction_label: Label = null
var ray_target: RayCast3D = null
var player_in_range: bool = false
var _label_tween: Tween = null
var player_sleeping: bool = false

func _ready():
	if interaction_label_path != NodePath():
		interaction_label = get_node_or_null(interaction_label_path)
	if interaction_label:
		interaction_label.text = interaction_prompt
		interaction_label.visible = false
		var modulate: Color = interaction_label.modulate
		modulate.a = 0.0
		interaction_label.modulate = modulate
	
	if not sleep_position:
		push_warning("Sleep position path is not set on %s" % name)
	if not wake_position:
		push_warning("Wake position path is not set on %s" % name)
	
	if protagonist:
		ray_target = protagonist.get_node_or_null("Camera3D/RayTarget")
		if not ray_target:
			push_warning("RayTarget not found on protagonist. Bed interaction will not work.")
	else:
		push_warning("Protagonist not found in scene tree. Bed interaction will not work.")
	
	if mobile_ui and mobile_ui.has_signal("interact_pressed"):
		mobile_ui.interact_pressed.connect(_on_interact_pressed)
	
	set_physics_process(true)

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
		return

	# Check if sleep paralysis is active - prevent wake-up
	if cine_cams and "sleep_paralysis_active" in cine_cams and cine_cams.sleep_paralysis_active:
		print("Cannot wake up - sleep paralysis is active")
		return

	if player_sleeping:
		# Check if dream sequence is active - wake from dream instead of normal sleep
		var dream_manager = get_tree().root.get_node_or_null("GameScene/PreDreamManager")
		if dream_manager and dream_manager.dream_active:
			# Check if we're still in eye opening phase (before dream exploration)
			if dream_manager.has_method("is_eye_opening_phase") and dream_manager.is_eye_opening_phase():
				# Don't allow wake up during eye opening - must wait 5 seconds
				print("Cannot wake up yet - eye opening sequence in progress")
				return
			else:
				# Wake from dream - allow movement
				dream_manager._wake_from_dream()
				return
		else:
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
	if not protagonist or not sleep_position:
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

	# Start the sleep cutscene after TP
	if cine_cams and cine_cams.has_method("start_sleep_cutscene_sequence"):
		cine_cams.start_sleep_cutscene_sequence()

func _put_player_to_sleep() -> void:
	if not protagonist or not sleep_position:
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
		return

	var target_transform: Transform3D
	if wake_position:
		target_transform = wake_position.global_transform
	elif sleep_position:
		target_transform = sleep_position.global_transform
	else:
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

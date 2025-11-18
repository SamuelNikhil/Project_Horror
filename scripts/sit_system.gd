extends StaticBody3D

@export var sit_position_path: NodePath
@export var interaction_label_path: NodePath
@export var stand_position_path: NodePath
@export var interaction_prompt: String = "Left Click to sit"

@onready var sit_position: Node3D = get_node_or_null(sit_position_path)
@onready var mobile_ui = get_tree().root.get_node_or_null("GameScene/Control/MobileUI")
@onready var protagonist: CharacterBody3D = get_tree().root.get_node_or_null("GameScene/Protagonist")
@onready var stand_position: Node3D = get_node_or_null(stand_position_path)

var interaction_label: Label = null
var ray_target: RayCast3D = null
var player_in_range: bool = false
var _label_tween: Tween = null
var player_sitting: bool = false
var original_collision_layer: int = 0
var original_collision_mask: int = 0

func _ready():
	# Store original collision settings
	original_collision_layer = collision_layer
	original_collision_mask = collision_mask
	
	if interaction_label_path != NodePath():
		interaction_label = get_node_or_null(interaction_label_path)
	if interaction_label:
		interaction_label.text = interaction_prompt
		interaction_label.visible = false
		var modulate: Color = interaction_label.modulate
		modulate.a = 0.0
		interaction_label.modulate = modulate
	
	if not sit_position:
		push_warning("Sit position path is not set on %s" % name)
	if not stand_position:
		push_warning("Stand position path is not set on %s" % name)
	
	if protagonist:
		ray_target = protagonist.get_node_or_null("Camera3D/RayTarget")
		if not ray_target:
			push_warning("RayTarget not found on protagonist. Chair interaction will not work.")
	else:
		push_warning("Protagonist not found in scene tree. Chair interaction will not work.")
	
	if mobile_ui and mobile_ui.has_signal("interact_pressed"):
		mobile_ui.interact_pressed.connect(_on_interact_pressed)
	
	# Disable collision if plate is not placed
	if not _is_plate_placed():
		collision_layer = 0
		collision_mask = 0
	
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
	
	# Check if PLATE is placed correctly (not chair)
	if not _is_plate_placed():
		player_in_range = false
	
	# Update collision based on plate placement
	var is_placed = _is_plate_placed()
	if is_placed and collision_layer == 0:
		collision_layer = original_collision_layer
		collision_mask = original_collision_mask
	elif not is_placed and collision_layer != 0:
		collision_layer = 0
		collision_mask = 0
	
	if _is_player_holding_object():
		if was_in_range:
			_hide_interaction_prompt()
		player_in_range = false
	
	if player_in_range and not was_in_range and not player_sitting:
		_show_interaction_prompt()
	elif was_in_range and not player_in_range:
		_hide_interaction_prompt()

func _handle_interaction_request() -> void:
	if not protagonist:
		return

	if player_sitting:
		_stand_player()
		return

	if player_in_range and not _is_player_holding_object():
		_put_player_to_sit()

func _put_player_to_sit() -> void:
	if not protagonist or not sit_position:
		return

	var sit_transform := sit_position.global_transform
	protagonist.velocity = Vector3.ZERO
	protagonist.global_position = sit_transform.origin
	protagonist.global_rotation = sit_transform.basis.get_euler()

	var sit_euler := sit_transform.basis.get_euler()
	if "camera_rotation_y" in protagonist:
		protagonist.camera_rotation_y = sit_euler.y
	if "camera_rotation_x" in protagonist:
		protagonist.camera_rotation_x = 0.0
	
	if protagonist.has_method("set_chair_state"):
		protagonist.set_chair_state(true)

	player_sitting = true
	_hide_interaction_prompt()
	player_in_range = false

func _stand_player() -> void:
	if not protagonist:
		return

	var target_transform: Transform3D
	if stand_position:
		target_transform = stand_position.global_transform
	elif sit_position:
		target_transform = sit_position.global_transform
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
	
	if protagonist.has_method("set_chair_state"):
		protagonist.set_chair_state(false)

	player_sitting = false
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

func _is_plate_placed() -> bool:
	# Find the plate node in the scene
	var plate = get_tree().root.get_node_or_null("GameScene/Kitchen/Plate")
	if not plate:
		return false
	
	# Check if plate has is_placed_correctly property and it's true
	return "is_placed_correctly" in plate and plate.is_placed_correctly

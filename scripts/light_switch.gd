extends Node3D

## Light Switch Script
## Uses raycast detection (like door_trigger) to detect player looking at switch

@export var light_group: String = ""  ## Optional group name for lights controlled by this switch
@export var is_on: bool = false  ## Current state of the lights
@export var interaction_prompt: String = "Press E to toggle lights"
@export var light_node_path: NodePath  ## Path to the light node to align
@export var on_rotation_degrees: float = 0.0  ## Degrees to rotate when light turns on (optional alignment)
@export var toggle_duration: float = 0.5  ## Time in seconds for light alignment animation
@export var rotation_axis: int = 1  ## 0=X, 1=Y, 2=Z axis (local light axes)
@export var hinge_offset_local: Vector3 = Vector3.ZERO  ## Local-space offset for pivot
@export var controlled_light_paths: Array[NodePath] = []  ## Explicit lights this switch controls
@export var require_bulb: bool = false  ## Require a bulb to be placed at light position to turn on?
@export var bulb_detection_radius: float = 0.5  ## Radius to check for bulb placement

@onready var light_node: Node3D = get_node_or_null(light_node_path)
@onready var mobile_ui = get_tree().root.get_node_or_null("GameScene/Control/MobileUI")
@onready var interact_label: Label = get_tree().root.get_node_or_null("GameScene/Control/On_Off")
@onready var light_on_audio: AudioStreamPlayer3D = get_tree().root.get_node_or_null("GameScene/SoundEffects/LightOn")
@onready var light_off_audio: AudioStreamPlayer3D = get_tree().root.get_node_or_null("GameScene/SoundEffects/LightOff")

var player_in_area: bool = false
var alignment_progress: float = 0.0
var rotation_axis_vector: Vector3 = Vector3.UP
var initial_transform: Transform3D
var hinge_global: Vector3
var _light_default_energy := {}
var _controlled_lights: Array[Light3D] = []
var _label_tween: Tween
var protagonist: CharacterBody3D = null
var ray_target: RayCast3D = null

func _ready():
	if interact_label:
		interact_label.visible = false
		var mod_color := interact_label.modulate
		mod_color.a = 0.0
		interact_label.modulate = mod_color
	
	# Mobile interaction hookup
	if mobile_ui and mobile_ui.has_signal("interact_pressed"):
		mobile_ui.interact_pressed.connect(_on_interact_pressed)

	# Find protagonist and get rayTarget
	protagonist = get_tree().root.get_node_or_null("GameScene/Protagonist")
	if protagonist:
		ray_target = protagonist.get_node_or_null("Camera3D/RayTarget")

	# Resolve controlled lights and cache defaults FIRST before modifying state
	_resolve_controlled_lights()
	_cache_light_defaults()
	
	# Cache transforms
	if light_node:
		initial_transform = light_node.global_transform
		rotation_axis_vector = _resolve_rotation_axis(initial_transform, rotation_axis)
		hinge_global = initial_transform.origin + initial_transform.basis * hinge_offset_local
		alignment_progress = 1.0 if is_on else 0.0
		_apply_alignment(_target_angle())
		set_process(false)
	
	# Set initial light state AFTER caching defaults
	_set_lights_state(is_on)

func _process(delta):
	if not light_node:
		set_process(false)
		return

	if is_on:
		alignment_progress = min(alignment_progress + delta / toggle_duration, 1.0)
	else:
		alignment_progress = max(alignment_progress - delta / toggle_duration, 0.0)

	var angle = lerp(0.0, deg_to_rad(on_rotation_degrees), alignment_progress)
	_apply_alignment(angle)

	if is_equal_approx(alignment_progress, 1.0 if is_on else 0.0):
		set_process(false)
		_apply_alignment(_target_angle())

func _physics_process(_delta: float) -> void:
	# Check if player is looking at this switch using rayTarget
	_update_switch_detection()

func _update_switch_detection() -> void:
	var was_in_area = player_in_area
	player_in_area = false
	
	if not ray_target:
		return
	
	# Force raycast update to get latest collision
	ray_target.force_raycast_update()
	
	# Check if rayTarget is colliding with this switch
	if ray_target.is_colliding():
		var collider = ray_target.get_collider()
		
		# Check if the raycast hit this switch or any of its descendants
		var current_node = collider
		while current_node:
			if current_node == self:
				player_in_area = true
				break
			current_node = current_node.get_parent()
	
	# Update prompt visibility based on state change
	if player_in_area and not was_in_area:
		_show_interaction_prompt()
	elif not player_in_area and was_in_area:
		_hide_interaction_prompt()
	
	# Also hide prompt if player starts holding an object while looking at switch
	if player_in_area and _is_player_holding_object() and interact_label and interact_label.visible:
		_hide_interaction_prompt()

func _input(event):
	if event.is_action_pressed("interact"):
		if player_in_area:
			_on_interact()

func _on_interact_pressed():
	if player_in_area:
		_on_interact()

func _on_interact():
	# Check if player is holding an object - if so, disable light interaction
	if _is_player_holding_object():
		return
	
	# Check if bulb is required and if one is placed at THIS switch's light
	if require_bulb:
		if not light_node:
			return
		var bulb_placed = _is_bulb_placed()
		if not bulb_placed:
			return
	
	is_on = !is_on
	_set_lights_state(is_on)
	set_process(true)

func _set_lights_state(state: bool):
	# This switch controls only its assigned light_node
	if not light_node or not is_instance_valid(light_node):
		return
	
	var key = light_node.get_instance_id()
	
	if state:
		# Turn ON: restore cached energy and make visible
		if _light_default_energy.has(key):
			light_node.light_energy = _light_default_energy[key]
		light_node.visible = true
		
		# Play light on audio
		if light_on_audio:
			light_on_audio.play()
	else:
		# Turn OFF: set energy to 0 and hide
		light_node.light_energy = 0.0
		light_node.visible = false
		
		# Play light off audio
		if light_off_audio:
			light_off_audio.play()

func _show_interaction_prompt():
	if interact_label:
		# Only show prompt if not holding an object
		if not _is_player_holding_object():
			interact_label.text = interaction_prompt
			_fade_label(interact_label, 1.0)
		else:
			# Hide prompt if player is holding an object
			_fade_label(interact_label, 0.0)

func _hide_interaction_prompt():
	_fade_label(interact_label, 0.0)

func _apply_alignment(angle: float):
	if not light_node:
		return
	var rotation_basis = Basis(rotation_axis_vector, angle)
	var offset = initial_transform.origin - hinge_global
	var rotated_offset = rotation_basis * offset
	var new_origin = hinge_global + rotated_offset
	var new_basis = rotation_basis * initial_transform.basis
	light_node.global_transform = Transform3D(new_basis, new_origin)

func _target_angle() -> float:
	return deg_to_rad(on_rotation_degrees) if is_on else 0.0

func _resolve_rotation_axis(source_transform: Transform3D, axis_index: int) -> Vector3:
	match axis_index:
		0:
			return source_transform.basis.x.normalized()
		1:
			return source_transform.basis.y.normalized()
		2:
			return source_transform.basis.z.normalized()
		_:
			return Vector3.UP

func _cache_light_defaults():
	_light_default_energy.clear()
	for light in _controlled_lights:
		if is_instance_valid(light):
			_light_default_energy[light.get_instance_id()] = light.light_energy

func _resolve_controlled_lights():
	_controlled_lights.clear()
	var unique_ids := {}

	# Add from explicit NodePaths
	for path in controlled_light_paths:
		var node = get_node_or_null(path)
		if node and node is Light3D:
			if not unique_ids.has(node.get_instance_id()):
				unique_ids[node.get_instance_id()] = true
				_controlled_lights.append(node)

	# Add from group if provided
	if light_group != "":
		var group_lights = get_tree().get_nodes_in_group(light_group)
		for light in group_lights:
			if light is Light3D and not unique_ids.has(light.get_instance_id()):
				unique_ids[light.get_instance_id()] = true
				_controlled_lights.append(light)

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

func _is_player_holding_object() -> bool:
	## Check if the player is currently holding a grabbed object
	if protagonist and protagonist.has_meta("is_holding_object"):
		return protagonist.is_holding_object
	# Fallback: check if protagonist has grabbed_object
	if protagonist and protagonist.has_method("get_grabbed_object"):
		return protagonist.grabbed_object != null
	# Direct property check
	if protagonist and "is_holding_object" in protagonist:
		return protagonist.is_holding_object
	return false

func _is_bulb_placed() -> bool:
	## Check if a GrabbableObject (bulb) is placed at the light's position
	if not light_node:
		return false
	
	# Search the scene for any GrabbableObject that is placed correctly near this light
	var scene_root = get_tree().root
	var all_grabbables = scene_root.find_children("*", "GrabbableObject", true, false)
	
	for grabbable in all_grabbables:
		if grabbable is GrabbableObject and grabbable.is_placed_correctly:
			var distance = grabbable.global_position.distance_to(light_node.global_position)
			
			if distance <= bulb_detection_radius:
				return true
	
	return false

extends RigidBody3D
class_name GrabbableObject

## Script for objects that can be grabbed and placed by the player
## Attach this to any RigidBody3D object you want to make grabbable

# Placement Settings
@export_category("Placement")
@export var has_placement_spot: bool = false  # Does this object have a specific placement location?
@export var placement_spot_path: NodePath = NodePath()  # Path to the placement spot marker
@export var placement_distance_threshold: float = 1.0  # How close to snap to placement spot
@export var placement_y_offset: float = 0.0  # Y-axis offset when snapping (positive = higher)
@export var align_to_light: bool = false  # Align bulb to OmniLight3D position instead of placement spot?
@export var light_node_path: NodePath = NodePath()  # Path to the OmniLight3D node to align with

# Grab Settings
@export_category("Grab Settings")
@export var grab_distance: float = 2.5  # Maximum distance to grab from
@export var hold_distance: float = 1.5  # Distance from camera when held
@export var rotation_speed: float = 2.0  # Speed of rotation when held
@export var smooth_follow_speed: float = 15.0  # How smoothly object follows grab target

# Container Settings (for objects like BulbBox that hold other objects)
@export_category("Container")
@export var is_container: bool = false  # Is this a container with extractable items?
@export var extractable_child_names: Array[String] = []  # Names of child objects to extract (e.g., ["Bulb1", "Bulb2", "Bulb3", "Bulb4"])

# Visual Feedback
@export_category("Visual Feedback")
@export var highlight_color: Color = Color(1.0, 1.0, 0.5, 0.3)  # Color when hoverable
@export var placed_color: Color = Color(0.5, 1.0, 0.5, 0.5)  # Color when correctly placed
@export var apply_emission_on_place: bool = false # Should this object glow when placed?
@export var emission_energy: float = 16.0
@export var emission_color: Color = Color(1.0, 1.0, 0.8) # Warm white glow

# State
var is_grabbed: bool = false
var is_placed_correctly: bool = false:
	set(value):
		is_placed_correctly = value
		if is_placed_correctly and apply_emission_on_place:
			_update_emission(true)
		elif not is_placed_correctly and apply_emission_on_place:
			_update_emission(false)

var original_collision_layer: int = 0
var original_collision_mask: int = 0
var placement_spot: Node3D = null
var light_node: Light3D = null  # Light node to align with
var is_locked_in_container: bool = false  # Locked inside a container until extracted

# Interaction Mode (for water dispenser after sleep paralysis)
@export_category("Interaction Mode")
@export var has_interaction_mode: bool = false  # Enable interaction mode (e.g., "E to Drink")
@export var interaction_label_text: String = "E to Interact"  # Label to show when looking at object
var is_in_interaction_mode: bool = false  # Currently in interaction mode (not grabbable)
var interaction_callback: Callable = Callable()  # Callback when player interacts

# Visual
var outline_material: StandardMaterial3D = null
var material_cache: Dictionary = {} # mesh_path -> Array[Material]

func _ready():
	# Add to group for consistent lookup by managers
	add_to_group("grabbable_objects")

	# Store original collision settings
	original_collision_layer = collision_layer
	original_collision_mask = collision_mask

	# Find placement spot if specified
	if has_placement_spot and not placement_spot_path.is_empty():
		if has_node(placement_spot_path):
			placement_spot = get_node(placement_spot_path)
		else:
			# Try to find in scene root
			var root = get_tree().root
			if root.has_node(placement_spot_path):
				placement_spot = root.get_node(placement_spot_path)

	# Find light node if alignment is enabled
	if align_to_light and not light_node_path.is_empty():
		if has_node(light_node_path):
			light_node = get_node(light_node_path)
		else:
			# Try to find in scene root
			var root = get_tree().root
			if root.has_node(light_node_path):
				light_node = root.get_node(light_node_path)

	# Lock and hide extractable children until container is placed
	if is_container and extractable_child_names.size() > 0:
		for child_name in extractable_child_names:
			var child = find_child(child_name, true, false)
			if child and child is GrabbableObject:
				child.visible = false
				child.is_locked_in_container = true

	# Set up physics
	contact_monitor = true
	max_contacts_reported = 4

	# Cache materials for emission
	_cache_materials()

	# Enable emission by default for bulbs (objects that align to lights)
	if align_to_light:
		apply_emission_on_place = true
		if is_placed_correctly:
			_update_emission(true)

func can_be_grabbed() -> bool:
	return not is_grabbed and not is_placed_correctly and not is_locked_in_container and not is_in_interaction_mode

func grab() -> void:
	if not can_be_grabbed():
		return

	is_grabbed = true

	# Disable physics while grabbed
	freeze = true

	# Disable collision with player
	collision_layer = 0
	collision_mask = 0

	# Disable collision on all extractable children if this is a container
	if is_container and extractable_child_names.size() > 0:
		for child_name in extractable_child_names:
			var child = find_child(child_name, true, false)
			if child and child is RigidBody3D:
				child.collision_layer = 0
				child.collision_mask = 0

	# Show placement spot highlight
	if placement_spot and placement_spot is PlacementSpot:
		placement_spot.show_highlight()

func release(final_position: Vector3, final_rotation: Quaternion) -> void:
	if not is_grabbed:
		return

	is_grabbed = false

	# Hide placement spot highlight
	if placement_spot and placement_spot is PlacementSpot:
		placement_spot.hide_highlight()

	# Check if near placement spot or light node
	var placement_target_pos: Vector3 = Vector3.ZERO
	var should_place: bool = false

	# Determine placement target (light node takes priority if enabled)
	if align_to_light and light_node:
		placement_target_pos = light_node.global_position
		should_place = global_position.distance_to(placement_target_pos) <= placement_distance_threshold
	elif placement_spot and has_placement_spot:
		placement_target_pos = placement_spot.global_position
		should_place = global_position.distance_to(placement_target_pos) <= placement_distance_threshold

	if should_place:
			# Store original scale
			var original_scale = scale

			# Snap to exact placement position and rotation (preserve scale)
			if align_to_light and light_node:
				# Align to light position
				global_position = light_node.global_position
				# Keep current rotation when aligning to light
			else:
				# Align to placement spot
				global_position = placement_spot.global_position
				global_rotation = placement_spot.global_rotation

			# Restore original scale
			scale = original_scale

			# Apply Y-axis offset only if set
			if placement_y_offset != 0.0:
				global_position.y += placement_y_offset

			# Mark as correctly placed (makes it non-grabbable)
			# This triggers emission via the setter if apply_emission_on_place is true
			is_placed_correctly = true

			# Freeze the object completely
			freeze = true
			freeze_mode = RigidBody3D.FREEZE_MODE_STATIC

			# Restore collision so it acts like a static object
			collision_layer = original_collision_layer
			collision_mask = original_collision_mask

			show_placed_feedback()
			return

	# Re-enable physics
	freeze = false

	# Restore collision
	collision_layer = original_collision_layer
	collision_mask = original_collision_mask

	# Restore collision on all extractable children if this is a container
	if is_container and extractable_child_names.size() > 0:
		for child_name in extractable_child_names:
			var child = find_child(child_name, true, false)
			if child and child is RigidBody3D:
				child.collision_layer = original_collision_layer
				child.collision_mask = original_collision_mask

	# Apply final transform
	global_position = final_position
	quaternion = final_rotation

func _cache_materials():
	material_cache.clear()
	var meshes = find_children("*", "MeshInstance3D", true, false)

	for mesh in meshes:
		if not mesh.mesh:
			continue
		var mats = []
		for i in range(mesh.mesh.get_surface_count()):
			var mat = mesh.get_surface_override_material(i)
			if not mat:
				mat = mesh.mesh.surface_get_material(i)

			if mat:
				# Duplicate material so we don't affect other instances
				var new_mat = mat.duplicate()
				mesh.set_surface_override_material(i, new_mat)
				mats.append(new_mat)

		material_cache[get_path_to(mesh)] = mats

func _update_emission(active: bool):
	if align_to_light or apply_emission_on_place:
		if material_cache.is_empty():
			_cache_materials()
	for mesh_path in material_cache:
		var mats = material_cache[mesh_path]
		for mat in mats:
			if mat is BaseMaterial3D:
				mat.emission_enabled = active
				if active:
					mat.emission = emission_color
					mat.emission_energy_multiplier = emission_energy
					mat.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
					# Force unshaded mode so the bulb mesh is bright regardless of shadows/ambient light
					mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				else:
					mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			elif mat is ShaderMaterial:
				if active:
					mat.set_shader_parameter("emission_enabled", true)
					mat.set_shader_parameter("emission_color", emission_color)
					mat.set_shader_parameter("emission_energy", emission_energy)
				else:
					mat.set_shader_parameter("emission_enabled", false)

func show_highlight() -> void:
	# Visual feedback when object can be grabbed
	pass  # Implement with shader or outline if needed

func hide_highlight() -> void:
	# Remove visual feedback
	pass

func show_placed_feedback() -> void:
	# Visual feedback when correctly placed
	# Show and unlock extractable children if this is a container
	if is_container and extractable_child_names.size() > 0:
		for child_name in extractable_child_names:
			var child = find_child(child_name, true, false)
			if child and child is GrabbableObject:
				child.visible = true

				# Check if child should be unlocked
				# On Day 2, all bulbs/items are automatically unlocked
				# On Day 1, bulbs remain locked until Task 2 is active
				var dp = get_node_or_null("/root/DayProgression")
				var should_unlock = not child.align_to_light or (dp and dp.current_day > 1)

				if not should_unlock:
					# Check TaskManager if on Day 1
					var tm = get_tree().current_scene.get_node_or_null("TaskManager")
					if tm and tm.current_task_index >= 2:
						should_unlock = true

				if should_unlock:
					child.is_locked_in_container = false

func get_placement_distance() -> float:
	if placement_spot:
		return global_position.distance_to(placement_spot.global_position)
	return INF

func is_near_placement_spot() -> bool:
	if not placement_spot or not has_placement_spot:
		return false
	return get_placement_distance() <= placement_distance_threshold

func get_extractable_child() -> GrabbableObject:
	## Returns the first extractable child object that can be grabbed
	if not is_container or not is_placed_correctly or extractable_child_names.size() == 0:
		return null

	for child_name in extractable_child_names:
		var child = find_child(child_name, true, false)
		if child and child is GrabbableObject and child.can_be_grabbed():
			return child

	return null

func enable_interaction_mode(callback: Callable = Callable()) -> void:
	"""Enable interaction mode (e.g., 'E to Drink' for water dispenser)"""
	if not has_interaction_mode:
		return

	is_in_interaction_mode = true
	interaction_callback = callback


func disable_interaction_mode() -> void:
	"""Disable interaction mode, return to normal grabbable state"""
	is_in_interaction_mode = false
	interaction_callback = Callable()


func trigger_interaction() -> void:
	"""Called when player presses E while looking at object in interaction mode"""
	if not is_in_interaction_mode:
		return

	# Call the registered callback
	if interaction_callback.is_valid():
		interaction_callback.call()
	else:
		pass

# ============================================
# SAVE/LOAD SYSTEM
# ============================================

func get_save_data() -> Dictionary:
	"""Get comprehensive save data for this grabbable object"""
	var data = {
		"position": global_position,
		"rotation": global_rotation,
		"scale": scale,
		"is_grabbed": is_grabbed,
		"is_placed_correctly": is_placed_correctly,
		"is_locked_in_container": is_locked_in_container,
		"is_in_interaction_mode": is_in_interaction_mode,
		"visible": visible,
		"freeze": freeze,
		"collision_layer": collision_layer,
		"collision_mask": collision_mask
	}

	# Save extractable children state if this is a container
	if is_container and extractable_child_names.size() > 0:
		var children_data = {}
		for child_name in extractable_child_names:
			var child = find_child(child_name, true, false)
			if child and child is GrabbableObject:
				children_data[child_name] = child.get_save_data()
		data["extractable_children"] = children_data

	return data

func load_save_data(data: Dictionary) -> void:
	"""Load comprehensive save data for this grabbable object"""
	# Load state flags FIRST before properties that rely on them
	if data.has("is_placed_correctly"):
		is_placed_correctly = data["is_placed_correctly"]

	# Load position and rotation
	if data.has("position"):
		global_position = data["position"]
	if data.has("rotation"):
		global_rotation = data["rotation"]
	if data.has("scale"):
		scale = data["scale"]

	# Load other state flags
	if data.has("is_grabbed"):
		is_grabbed = data["is_grabbed"]
	if data.has("is_locked_in_container"):
		is_locked_in_container = data["is_locked_in_container"]
	if data.has("is_in_interaction_mode"):
		is_in_interaction_mode = data["is_in_interaction_mode"]
	if data.has("visible"):
		visible = data["visible"]

	# Load physics state
	if data.has("freeze"):
		freeze = data["freeze"]
	if data.has("collision_layer"):
		collision_layer = data["collision_layer"]
	if data.has("collision_mask"):
		collision_mask = data["collision_mask"]

	# If placed correctly, ensure proper freeze state and visuals
	if is_placed_correctly:
		freeze = true
		freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		# Emission is already handled by the is_placed_correctly setter

		# Ensure children are shown/unlocked if container is placed
		if is_container:
			show_placed_feedback()

	# Load extractable children state if this is a container
	if is_container and data.has("extractable_children"):
		var children_data = data["extractable_children"]
		for child_name in children_data.keys():
			var child = find_child(child_name, true, false)
			if child and child is GrabbableObject:
				child.load_save_data(children_data[child_name])

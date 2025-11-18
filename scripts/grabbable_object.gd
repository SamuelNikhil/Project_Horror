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

# State
var is_grabbed: bool = false
var is_placed_correctly: bool = false
var original_collision_layer: int = 0
var original_collision_mask: int = 0
var placement_spot: Node3D = null
var light_node: Light3D = null  # Light node to align with
var is_locked_in_container: bool = false  # Locked inside a container until extracted

# Visual
var outline_material: StandardMaterial3D = null
var original_materials: Array = []

func _ready():
	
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

func can_be_grabbed() -> bool:
	return not is_grabbed and not is_placed_correctly and not is_locked_in_container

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
				# Only unlock bulb objects when task 3 is active
				if not child.align_to_light:
					child.is_locked_in_container = false  # Unlock non-bulb items immediately
				# Bulb objects remain locked until task manager unlocks them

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

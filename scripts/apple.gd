extends RigidBody3D
class_name Apple

@export var sliced_apple_path: NodePath

@onready var sliced_apple = get_node(sliced_apple_path) if sliced_apple_path else null
@onready var protagonist = get_tree().root.get_node_or_null("GameScene/Protagonist")
@onready var ray_target = protagonist.get_node("Camera3D/RayTarget") if protagonist else null
@onready var interact_label = get_tree().root.get_node_or_null("GameScene/Control/Interact")

var player_in_area = false

func _physics_process(_delta: float) -> void:
	if ray_target:
		_update_apple_detection()

	# Handle interact input
	if player_in_area and _is_player_holding_knife():
		if Input.is_action_just_pressed("interact") or (protagonist and protagonist.mobile_interact_requested):
			_interact()
			if protagonist:
				protagonist.mobile_interact_requested = false

func _update_apple_detection() -> void:
	if not ray_target.is_colliding():
		if player_in_area:
			player_in_area = false
			_hide_interact_prompt()
		return

	var collider = ray_target.get_collider()
	if collider == self:
		if not player_in_area:
			player_in_area = true
			if _is_player_holding_knife():
				_show_interact_prompt()
	else:
		if player_in_area:
			player_in_area = false
			_hide_interact_prompt()

func _is_player_holding_knife() -> bool:
	if protagonist and protagonist.is_holding_object and protagonist.grabbed_object:
		return protagonist.grabbed_object.name == "Knife"
	return false

func _show_interact_prompt() -> void:
	if interact_label:
		interact_label.text = "Slice Apple"
		interact_label.visible = true

func _hide_interact_prompt() -> void:
	if interact_label:
		interact_label.visible = false

func _interact() -> void:
	if player_in_area and _is_player_holding_knife():
		# Hide apple, show sliced apple
		visible = false
		if sliced_apple:
			sliced_apple.visible = true
		
		# Check if both apples are sliced
		var sliced1 = get_node_or_null("../Plate/slicedApple")
		var sliced2 = get_node_or_null("../Plate/slicedApple2")
		if sliced1 and sliced2 and sliced1.visible and sliced2.visible:
			# Enable knife placement
			if protagonist and protagonist.grabbed_object:
				protagonist.grabbed_object.has_placement_spot = true
				var spot = get_tree().root.get_node_or_null("GameScene/ObjectPlace/KnifePlacement")
				if spot:
					protagonist.grabbed_object.placement_spot = spot
					spot.show_highlight()
		
		_hide_interact_prompt()

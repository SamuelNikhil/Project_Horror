extends RigidBody3D
class_name Apple

@export var sliced_apple_path: NodePath
@export var slice_sound: AudioStreamPlayer3D  # Sound to play when apple is sliced

@onready var sliced_apple = get_node(sliced_apple_path) if sliced_apple_path else null
@onready var protagonist = owner.get_node_or_null("Protagonist")

@onready var ray_target = protagonist.get_node("Camera3D/RayTarget") if protagonist else null
@onready var interact_label = owner.get_node_or_null("Control/Interact")

var player_in_area = false

func _physics_process(_delta: float) -> void:
	if ray_target:
		_update_apple_detection()

	# Handle interact input
	if player_in_area and _is_player_holding_knife():
		if Input.is_action_just_pressed("interact"):
			_interact()
			_hide_interact_prompt()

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

func _show_black_screen() -> void:
	# Create black screen overlay
	var black_screen = ColorRect.new()
	black_screen.name = "AppleSliceBlackScreen"
	black_screen.color = Color(0, 0, 0, 1)  # Fully black
	black_screen.size = get_viewport().get_visible_rect().size
	black_screen.position = Vector2.ZERO

	# Add to Control node in GameScene
	var control = owner.get_node_or_null("Control")
	if control:
		control.add_child(black_screen)

			# Fade out after 0.5 seconds
		var tween = create_tween()
		tween.set_trans(Tween.TRANS_SINE)
		tween.set_ease(Tween.EASE_IN)
		tween.tween_property(black_screen, "modulate:a", 0.0, 0.5)
		tween.finished.connect(func():
			if black_screen:
				black_screen.queue_free()
			# RE-ENABLE INPUTS after black screen fades
			if protagonist:
				protagonist.inputs_disabled = false
		)
	else:
		push_error("Could not find GameScene/Control node for black screen")

func _interact() -> void:
	if player_in_area and _is_player_holding_knife():
		# DISABLE INPUTS during apple slice sequence
		if protagonist:
			protagonist.inputs_disabled = true

		# Hide apple, show sliced apple
		visible = false
		if sliced_apple:
			sliced_apple.visible = true

		# IMMEDIATELY SHOW BLACK SCREEN
		_show_black_screen()

		# PLAY SLICE SOUND
		if slice_sound:
			slice_sound.play()

		# Check if both apples are sliced
		var sliced1 = get_node_or_null("../Plate/slicedApple")
		var sliced2 = get_node_or_null("../Plate/slicedApple2")
		if sliced1 and sliced2 and sliced1.visible and sliced2.visible:
			# Enable knife placement
			if protagonist and protagonist.grabbed_object:
				protagonist.grabbed_object.has_placement_spot = true
				var spot = owner.get_node_or_null("ObjectPlace/KnifePlacement")
				if spot:
					protagonist.grabbed_object.placement_spot = spot
					spot.show_highlight()

		_hide_interact_prompt()

# ============================================
# SAVE/LOAD SYSTEM
# ============================================

func get_save_data() -> Dictionary:
	"""Get save data for apple state"""
	var data = {
		"visible": visible,
		"position": global_position,
		"rotation": global_rotation,
		"collision_layer": collision_layer,
		"collision_mask": collision_mask,
		"player_in_area": player_in_area
	}

	# Save sliced apple visibility
	if sliced_apple:
		data["sliced_apple_visible"] = sliced_apple.visible

	return data

func load_save_data(data: Dictionary) -> void:
	"""Load save data for apple state"""
	if data.has("visible"):
		visible = data["visible"]
	if data.has("position"):
		global_position = data["position"]
	if data.has("rotation"):
		global_rotation = data["rotation"]
	if data.has("collision_layer"):
		collision_layer = data["collision_layer"]
	if data.has("collision_mask"):
		collision_mask = data["collision_mask"]
	if data.has("player_in_area"):
		player_in_area = data["player_in_area"]

	# Load sliced apple visibility
	if sliced_apple and data.has("sliced_apple_visible"):
		sliced_apple.visible = data["sliced_apple_visible"]

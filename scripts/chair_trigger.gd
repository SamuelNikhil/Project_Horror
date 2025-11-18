extends Area3D
class_name ChairTrigger

@onready var protagonist = get_tree().root.get_node_or_null("GameScene/Protagonist")
@onready var ray_target = protagonist.get_node("Camera3D/RayTarget") if protagonist else null
@onready var interact_label = get_tree().root.get_node_or_null("GameScene/Control/Interact")

var player_in_area = false

func _ready():
	pass

func _physics_process(_delta: float) -> void:
	if ray_target:
		_update_chair_detection()
	
	# Handle interact input
	if player_in_area:
		var interact_pressed = Input.is_action_just_pressed("interact")
		var mobile_requested = protagonist and protagonist.mobile_interact_requested
		if interact_pressed or mobile_requested:
			_interact()
			if protagonist:
				protagonist.mobile_interact_requested = false

func _update_chair_detection() -> void:
	if not ray_target.is_colliding():
		if player_in_area:
			player_in_area = false
			_hide_interact_prompt()
		return

	var collider = ray_target.get_collider()
	if collider == self:
		if not player_in_area:
			player_in_area = true
			_show_interact_prompt()
	else:
		if player_in_area:
			player_in_area = false
			_hide_interact_prompt()

func _show_interact_prompt() -> void:
	if interact_label:
		interact_label.text = "Sit on Chair"
		interact_label.visible = true

func _hide_interact_prompt() -> void:
	if interact_label:
		interact_label.visible = false

func _interact() -> void:
	if protagonist:
		protagonist.sit_on_chair(global_position, global_rotation)
	_hide_interact_prompt()

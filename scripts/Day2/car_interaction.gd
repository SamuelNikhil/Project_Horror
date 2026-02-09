extends GrabbableObject

## Car Interaction Script for Day 2
## Handles car interaction to drive to supermarket
## Teleports player to spawn-sm2 in SuperMarketMap

# References
@onready var day2_task_manager: Node = get_node_or_null("../Day2TaskManager")
@onready var protagonist: CharacterBody3D = get_node_or_null("../Protagonist")
@onready var spawn_point: Node3D = get_node_or_null("../SuperMarketMap/spawn-sm2")
@onready var black_screen: ColorRect = get_node_or_null("../Control/BlackScreen")

# Teleport settings
@export var teleport_delay: float = 1.0
@export var fade_duration: float = 1.0

var is_teleporting: bool = false

func _ready() -> void:
	super._ready() # Initialize GrabbableObject base
	print("CarInteraction: Initializing car interaction...")
	
	# Set up interaction mode for the car
	is_in_interaction_mode = true
	interaction_label_text = "E to Drive"
	interaction_callback = Callable(self, "interact")

	# Ensure black screen is transparent and black at start
	if black_screen:
		black_screen.color = Color.BLACK
		black_screen.color.a = 0.0
		black_screen.visible = true

	# Validate required nodes
	if not day2_task_manager:
		push_error("CarInteraction: Day2TaskManager not found at ../Day2TaskManager")

	if not protagonist:
		push_error("CarInteraction: Protagonist not found at ../Protagonist")

	if not spawn_point:
		push_error("CarInteraction: Spawn point not found at ../SuperMarketMap/spawn-sm2")
		
	if not black_screen:
		push_warning("CarInteraction: BlackScreen not found at ../Control/BlackScreen")

func interact() -> void:
	"""Called when player interacts with the car"""
	if is_teleporting:
		push_warning("CarInteraction: Already teleporting, ignoring interaction")
		return

	# Validate all required nodes before proceeding
	if not _validate_nodes():
		return

	is_teleporting = true

	# Mark car interaction as complete in task manager
	if day2_task_manager and day2_task_manager.has_method("mark_car_interaction_complete"):
		day2_task_manager.mark_car_interaction_complete()
		print("CarInteraction: Marked car interaction as complete")

	# Start teleport sequence with cutscene
	_start_cutscene()

func _validate_nodes() -> bool:
	"""Validate that all required nodes are available"""
	var is_valid: bool = true

	if not day2_task_manager:
		push_error("CarInteraction: Cannot teleport - Day2TaskManager not found")
		is_valid = false

	if not protagonist:
		push_error("CarInteraction: Cannot teleport - Protagonist not found")
		is_valid = false

	if not spawn_point:
		push_error("CarInteraction: Cannot teleport - Spawn point not found")
		is_valid = false

	return is_valid

func _start_cutscene() -> void:
	"""Handles the fade out, teleport, and fade in"""
	print("CarInteraction: Starting cutscene...")
	
	# Disable player controls
	if protagonist and "inputs_disabled" in protagonist:
		protagonist.inputs_disabled = true
	
	# Fade to black
	if black_screen:
		var tween = create_tween()
		tween.tween_property(black_screen, "color:a", 1.0, fade_duration)
		await tween.finished
	
	# Teleport player
	_teleport_to_supermarket()
	
	# Wait at destination (black screen still active)
	await get_tree().create_timer(teleport_delay).timeout
	
	# Fade back in
	if black_screen:
		var tween = create_tween()
		tween.tween_property(black_screen, "color:a", 0.0, fade_duration)
		await tween.finished
		
	# Re-enable player controls
	if protagonist and "inputs_disabled" in protagonist:
		protagonist.inputs_disabled = false
		
	is_teleporting = false
	print("CarInteraction: Cutscene and teleport complete")

func _teleport_to_supermarket() -> void:
	"""Teleport player to supermarket spawn point"""
	if protagonist and spawn_point:
		var spawn_transform: Transform3D = spawn_point.global_transform

		# Reset player velocity
		protagonist.velocity = Vector3.ZERO

		# Set player position and rotation
		protagonist.global_position = spawn_transform.origin
		protagonist.global_rotation = spawn_transform.basis.get_euler()

		# Reset camera rotation if available
		if "camera_rotation_y" in protagonist:
			protagonist.camera_rotation_y = spawn_transform.basis.get_euler().y
		if "camera_rotation_x" in protagonist:
			protagonist.camera_rotation_x = 0.0

		print("CarInteraction: Teleported player to: ", spawn_point.global_position)

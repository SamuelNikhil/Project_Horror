extends GrabbableObject
class_name PlateObject

# Cutscene variables
var cutscene_timer: Timer = null
var cutscene_triggered: bool = false
var was_sitting: bool = false
var owl_cutscene_played: bool = false

# Knife grab timer
var knife_grab_timer: Timer = null
var knife_grabbed: bool = false

# Original position tracking
var original_position: Vector3 = Vector3.ZERO
var original_rotation: Vector3 = Vector3.ZERO

# References
@onready var protagonist: CharacterBody3D = get_tree().root.get_node_or_null("GameScene/Protagonist")
@onready var cine_cams: Node = get_tree().root.get_node_or_null("GameScene/Cine_Cams")
@onready var task_manager: Node = get_tree().root.get_node_or_null("GameScene/TaskManager")

func _ready():
	super._ready()  # Call parent _ready
	
	# Store original position and rotation
	original_position = global_position
	original_rotation = global_rotation
	
	# Create cutscene timer
	cutscene_timer = Timer.new()
	cutscene_timer.one_shot = true
	cutscene_timer.timeout.connect(_on_cutscene_timer_timeout)
	add_child(cutscene_timer)
	
	# Create knife grab timer (4 seconds)
	knife_grab_timer = Timer.new()
	knife_grab_timer.wait_time = 4.0
	knife_grab_timer.one_shot = true
	knife_grab_timer.timeout.connect(_on_knife_grab_timer_timeout)
	add_child(knife_grab_timer)

func _physics_process(_delta: float) -> void:
	# Check if knife was just grabbed
	if protagonist and protagonist.is_holding_object and protagonist.grabbed_object and protagonist.grabbed_object.name == "Knife" and not knife_grabbed:
		knife_grabbed = true
		knife_grab_timer.start()
		print("Knife grabbed - starting 4-second plate grab delay timer")
	
	var is_sitting = _is_player_sitting()
	
	# Check if player just started sitting (transition from not sitting to sitting)
	if is_sitting and not was_sitting and not cutscene_triggered and not owl_cutscene_played:
		cutscene_triggered = true
		cutscene_timer.start(3.0)  # 3 second delay
		print("Player just sat down - starting 3-second timer for cutscene")
	elif not is_sitting and was_sitting:
		# Reset when player stands up
		cutscene_triggered = false
		if cutscene_timer and not cutscene_timer.is_stopped():
			cutscene_timer.stop()
			print("Player stood up - cutscene timer stopped")
	
	was_sitting = is_sitting

func _on_cutscene_timer_timeout() -> void:
	if cine_cams and cine_cams.has_method("start_cutscene_sequence"):
		cine_cams.start_cutscene_sequence()
		print("Cutscene timer expired - triggering cutscene sequence")

func _on_knife_grab_timer_timeout() -> void:
	print("4-second plate grab delay timer completed - plate is now grabbable")

func mark_owl_cutscene_played():
	owl_cutscene_played = true
	print("Owl cutscene marked as played - will not trigger again")
	
	# Reset plate to original position after owl cutscene (Time to Sleep task completion)
	reset_plate_position()

func _is_player_sitting() -> bool:
	# Find all StaticBody3D nodes that have the sit_system script
	var all_nodes = get_tree().root.get_children()
	for node in all_nodes:
		var chairs = _find_chairs_recursive(node)
		for chair in chairs:
			if "player_sitting" in chair and chair.player_sitting:
				return true
	return false

func _find_chairs_recursive(node: Node) -> Array:
	var chairs = []
	if node.get_script() != null:
		var script_path = node.get_script().resource_path
		if "sit_system.gd" in script_path:
			chairs.append(node)
	
	for child in node.get_children():
		chairs.append_array(_find_chairs_recursive(child))
	
	return chairs

func reset_knife_state() -> void:
	# Reset knife grab state (useful for scene resets or task changes)
	knife_grabbed = false
	if knife_grab_timer and knife_grab_timer.time_left > 0:
		knife_grab_timer.stop()

func reset_plate_position() -> void:
	# Reset plate to original position and make it grabbable again
	global_position = original_position
	global_rotation = original_rotation
	
	# Reset placement state
	is_placed_correctly = false
	
	# Reset knife grab state
	reset_knife_state()
	
	# Make plate grabbable again
	if collision_layer == 0:
		collision_layer = 1
		collision_mask = 1
	
	print("Plate reset to original position after Time to Sleep task completion")

func _exit_tree() -> void:
	# Clean up timers when node is destroyed
	if cutscene_timer:
		cutscene_timer.queue_free()
	if knife_grab_timer:
		knife_grab_timer.queue_free()

func can_be_grabbed() -> bool:
	# Only allow grabbing during Task 5 (Prepare Your Dinner - Apple)
	if task_manager and "current_task_index" in task_manager and task_manager.current_task_index == 5:
		# Don't allow grabbing if plate is already placed correctly
		if is_placed_correctly:
			return false
		# Don't allow grabbing during the 4-second delay after knife is grabbed
		if knife_grab_timer and knife_grab_timer.time_left > 0:
			return false
		return true
	return false

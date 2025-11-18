extends GrabbableObject
class_name PlateObject

# Cutscene variables
var cutscene_timer: Timer = null
var cutscene_triggered: bool = false
var was_sitting: bool = false

# References
@onready var protagonist: CharacterBody3D = get_tree().root.get_node_or_null("GameScene/Protagonist")
@onready var cine_cams: Node = get_tree().root.get_node_or_null("GameScene/Cine_Cams")

func _ready():
	super._ready()  # Call parent _ready
	
	# Create cutscene timer
	cutscene_timer = Timer.new()
	cutscene_timer.one_shot = true
	cutscene_timer.timeout.connect(_on_cutscene_timer_timeout)
	add_child(cutscene_timer)

func _physics_process(_delta: float) -> void:
	var is_sitting = _is_player_sitting()
	
	# Check if player just started sitting (transition from not sitting to sitting)
	if is_sitting and not was_sitting and not cutscene_triggered:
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

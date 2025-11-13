extends Node3D

## Environment Cycle Script
## Manages day-to-night transitions for WorldEnvironment
## Triggered after the black screen effect completes (after task 3)

# References
@onready var world_environment: WorldEnvironment = get_node_or_null("../Map/WorldEnvironment")
@onready var directional_light: DirectionalLight3D = get_node_or_null("../DirectionalLight3D")
@onready var task_manager: Node = get_node_or_null("../TaskManager")
@onready var black_screen: ColorRect = get_node_or_null("../Control/BlackScreen")
@onready var map: Node3D = get_node_or_null("../Map")

# Environment states
var day_environment: Environment
var night_environment: Environment
var is_transitioning: bool = false
var transition_progress: float = 0.0
var night_transition_completed: bool = false  # Prevent restarting transition

# Transition settings
@export var transition_duration: float = 10.0  # 10 seconds to complete during black screen
@export var night_sky_color: Color = Color(0.05, 0.05, 0.15, 1.0)  # Deep blue-black
@export var night_ambient_light: Color = Color(0.2, 0.2, 0.3, 1.0)  # Dim blue ambient
@export var night_ambient_energy: float = 0.3
@export var day_ambient_energy: float = 1.0

func _ready():
	if not world_environment:
		push_error("EnvironmentCycle: WorldEnvironment not found at ../Map/WorldEnvironment")
		return
	
	if not directional_light:
		push_error("EnvironmentCycle: DirectionalLight3D not found at ../DirectionalLight3D")
		return
	
	# Store the current day environment
	day_environment = world_environment.environment.duplicate()
	
	# Try to find an existing Night environment in the Map scene
	if map:
		night_environment = _find_night_environment_in_map()
	
	# If no night environment found, create one from day environment
	if not night_environment:
		night_environment = world_environment.environment.duplicate()
		_setup_night_environment()
	else:
		print("EnvironmentCycle: Using existing night environment from Map scene")

func _find_night_environment_in_map() -> Environment:
	"""Search for the Night WorldEnvironment in the Map scene"""
	if not map:
		return null
	
	# Look for the specific "Night" WorldEnvironment node
	var night_node = map.get_node_or_null("Night")
	if night_node and night_node is WorldEnvironment and night_node.environment:
		print("EnvironmentCycle: Using Night WorldEnvironment from Map scene")
		return night_node.environment.duplicate()
	
	return null

func _process(_delta):
	# Don't start transition if already completed
	if night_transition_completed:
		return
		
	# Check if we should start the night transition (after task 3 completion)
	if not is_transitioning and task_manager:
		if task_manager.current_task_index >= 3:  # Start after task 3 (phone task)
			_start_night_transition()
	# Check if we should complete the transition immediately (when black screen becomes visible during 10-sec period)
	elif is_transitioning and task_manager:
		if task_manager.current_task_index > 3 and _is_black_screen_visible():
			_immediately_complete_night_transition()

func _setup_night_environment():
	"""Configure the night environment settings"""
	if not night_environment:
		return
	
	# Set night sky to dark blue
	night_environment.background_mode = Environment.BG_COLOR
	night_environment.background_color = night_sky_color
	
	# Reduce ambient light for night
	night_environment.ambient_light_energy = night_ambient_energy

func _is_black_screen_faded_out() -> bool:
	"""Check if black screen has faded out (alpha near 0)"""
	if not black_screen:
		return false
	return black_screen.color.a < 0.1

func _is_black_screen_visible() -> bool:
	"""Check if black screen is currently visible during the 10-second period"""
	if not black_screen:
		return false
	return black_screen.color.a > 0.5  # Consider it visible when alpha is high enough

func _start_night_transition():
	"""Begin the day-to-night transition"""
	is_transitioning = true
	transition_progress = 0.0
	print("EnvironmentCycle: Starting night transition")

func _immediately_complete_night_transition():
	"""Immediately complete the night transition when black screen becomes visible during 10-second period"""
	print("EnvironmentCycle: Immediately completing night transition")
	_finalize_night_environment()

func _update_transition(delta: float):
	"""Update the transition progress"""
	if not is_transitioning:
		return
	
	transition_progress += delta / transition_duration
	
	if transition_progress >= 1.0:
		_finalize_night_environment()
		return
	
	# Interpolate between day and night
	_interpolate_environment(transition_progress)
	_interpolate_directional_light(transition_progress)

func _interpolate_environment(progress: float):
	"""Smoothly interpolate environment properties"""
	if not world_environment or not day_environment or not night_environment:
		return
	
	var current_env = world_environment.environment
	
	# Interpolate background color
	var day_color = day_environment.background_color
	var night_color = night_environment.background_color
	current_env.background_color = day_color.lerp(night_color, progress)
	
	# Interpolate ambient light
	var day_ambient = day_environment.ambient_light_energy
	var night_ambient = night_environment.ambient_light_energy
	current_env.ambient_light_energy = lerp(day_ambient, night_ambient, progress)

func _interpolate_directional_light(progress: float):
	"""Fade out directional light during night transition"""
	if not directional_light:
		return
	
	# Reduce directional light energy
	var day_energy = 1.018  # Original energy from game_scene.tscn
	var night_energy = 0.1  # Match the final night value for consistent lighting
	directional_light.light_energy = lerp(day_energy, night_energy, progress)
	
	# Slightly change light color to cooler tone
	var day_color = Color(0.51718444, 0.5171845, 0.51718444, 1.0)
	var night_color = Color(0.3, 0.3, 0.5, 1.0)  # Cooler, bluer tone
	directional_light.light_color = day_color.lerp(night_color, progress)

func _finalize_night_environment():
	"""Complete the transition and switch to night environment"""
	is_transitioning = false
	transition_progress = 1.0
	night_transition_completed = true  # Mark as completed to prevent restarts
	
	if world_environment:
		world_environment.environment = night_environment
	
	if directional_light:
		directional_light.light_energy = 0.1
		directional_light.light_color = Color(0.3, 0.3, 0.5, 1.0)
	
	print("EnvironmentCycle: Night transition complete")

func _physics_process(delta: float):
	"""Update transition each frame"""
	if is_transitioning:
		_update_transition(delta)

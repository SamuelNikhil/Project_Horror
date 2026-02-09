extends Node3D

## Environment Cycle Script
## Manages day-to-night transitions for WorldEnvironment
## Now integrates with SunMoonCycle for realistic time-based lighting
## Triggered after the black screen effect completes (after task 3)

# References
@onready var world_environment: WorldEnvironment = get_node_or_null("../WorldEnvironment")
@onready var directional_light: DirectionalLight3D = get_node_or_null("../DirectionalLight3D")
@onready var task_manager: Node = get_node_or_null("../TaskManager")
@onready var black_screen: ColorRect = get_node_or_null("../Control/BlackScreen")
@onready var map: Node3D = get_node_or_null("../Map")

# Sun/Moon Cycle reference (new system)
var sun_moon_cycle: Node = null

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

## Use new SunMoonCycle system instead of legacy transitions
@export var use_sun_moon_cycle: bool = true

func _ready():
	print("EnvironmentCycle: Initializing on node: ", get_path())
	# Defer initialization to ensure all nodes are in the tree
	call_deferred("_initialize_environment")

func _initialize_environment():
	# Try to find or create SunMoonCycle
	if use_sun_moon_cycle:
		_setup_sun_moon_cycle()

	# Robust search for WorldEnvironment
	if not is_instance_valid(world_environment):
		world_environment = get_node_or_null("../WorldEnvironment")
	if not is_instance_valid(world_environment):
		# Search in parent's siblings (for cases like SuperMarketMap in Day2)
		var parent = get_parent()
		if parent:
			world_environment = parent.get_node_or_null("../Map/WorldEnvironment")
	if not is_instance_valid(world_environment):
		# Search within the current scene root
		var tree = get_tree()
		if tree:
			var scene_root = tree.current_scene
			if scene_root:
				world_environment = scene_root.find_child("WorldEnvironment", true, false)

	if not is_instance_valid(world_environment):
		push_error("EnvironmentCycle: WorldEnvironment not found in scene!")
		return

	# Robust search for DirectionalLight3D
	if not is_instance_valid(directional_light):
		directional_light = get_node_or_null("../DirectionalLight3D")
	if not is_instance_valid(directional_light):
		var tree = get_tree()
		if tree:
			var scene_root = tree.current_scene
			if scene_root:
				directional_light = scene_root.find_child("DirectionalLight3D", true, false)

	if not is_instance_valid(directional_light):
		push_warning("EnvironmentCycle: DirectionalLight3D not found in scene!")
		# We can continue without light, but environment won't look right

	# Store the current day environment
	if world_environment and world_environment.environment:
		day_environment = world_environment.environment.duplicate()

	# Robust search for Map node
	if not map:
		map = get_node_or_null("../Map")
	if not map:
		map = get_node_or_null("../SuperMarketMap")
	if not map:
		# Search for any node that might be the map
		var root = get_tree().root
		map = root.find_child("Map", true, false)
		if not map:
			map = root.find_child("SuperMarketMap", true, false)

	# Try to find an existing Night environment in the Map scene
	if map:
		night_environment = _find_night_environment_in_map()

	# If no night environment found, create one from day environment
	if not night_environment and day_environment:
		night_environment = day_environment.duplicate()
		_setup_night_environment()


func _setup_sun_moon_cycle():
	"""Find or create the SunMoonCycle node"""

	# 1. Check if it exists as a child (scene setup)
	sun_moon_cycle = get_node_or_null("SunMoonCycle")
	
	# 2. Check as a sibling
	if not sun_moon_cycle:
		sun_moon_cycle = get_node_or_null("../SunMoonCycle")
		
	# 3. Search globally to keep it "common"
	if not sun_moon_cycle:
		sun_moon_cycle = get_tree().root.find_child("SunMoonCycle", true, false)

	if not sun_moon_cycle:
		# Create new SunMoonCycle node
		print("EnvironmentCycle: No SunMoonCycle found, creating new one...")

		var sun_moon_script = load("res://scripts/sun_moon_cycle.gd")
		if sun_moon_script:
			sun_moon_cycle = Node3D.new()
			sun_moon_cycle.set_script(sun_moon_script)
			sun_moon_cycle.name = "SunMoonCycle"
			get_parent().add_child(sun_moon_cycle)  # Add immediately, not deferred
		else:
			push_warning("EnvironmentCycle: Could not load sun_moon_cycle.gd")
	else:
		pass

func _find_night_environment_in_map() -> Environment:
	"""Search for the Night WorldEnvironment in the Map scene"""
	if not map:
		return null

	# Look for the specific "Night" WorldEnvironment node
	var night_node = map.get_node_or_null("Night")
	if night_node and night_node is WorldEnvironment and night_node.environment:
		return night_node.environment.duplicate()

	return null

func _process(_delta):
	# Don't start transition if already completed
	if night_transition_completed:
		return

	# Night transition is now handled directly by task_manager after black screen
	# No automatic triggering needed here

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

func _immediately_complete_night_transition():
	"""Immediately complete the night transition when black screen becomes visible during 10-second period"""

	# If using SunMoonCycle, delegate to it
	if use_sun_moon_cycle and sun_moon_cycle and sun_moon_cycle.has_method("_immediately_complete_night_transition"):
		sun_moon_cycle._immediately_complete_night_transition()
		night_transition_completed = true
		return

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

func _physics_process(delta: float):
	"""Update transition each frame"""
	if is_transitioning:
		_update_transition(delta)

# =============================================================================
# SUN/MOON CYCLE API (Delegates to SunMoonCycle if enabled)
# =============================================================================

func start_natural_transition(duration: float):
	"""Start a natural day/night transition over the specified duration"""
	if use_sun_moon_cycle and sun_moon_cycle and sun_moon_cycle.has_method("start_natural_transition"):
		sun_moon_cycle.start_natural_transition(duration)
		return

	# Legacy fallback
	_start_night_transition()

func transition_to_time(hour: float, duration: float):
	"""Smoothly transition to target time (hour) over duration seconds"""
	# Always try to find SunMoonCycle if not already set
	if not sun_moon_cycle:
		sun_moon_cycle = get_node_or_null("SunMoonCycle")
		if not sun_moon_cycle:
			sun_moon_cycle = get_node_or_null("../SunMoonCycle")

	if sun_moon_cycle and sun_moon_cycle.has_method("transition_to_time"):
		sun_moon_cycle.transition_to_time(hour, duration)
	else:
		push_warning("EnvironmentCycle: Cannot transition time - SunMoonCycle not available")

func set_time(hour: float, minute: float = 0.0):
	"""Set the current time (24-hour format)"""
	# Always try to find SunMoonCycle if not already set
	if not sun_moon_cycle:
		sun_moon_cycle = get_node_or_null("SunMoonCycle")
		if not sun_moon_cycle:
			sun_moon_cycle = get_node_or_null("../SunMoonCycle")

	if sun_moon_cycle and sun_moon_cycle.has_method("set_time"):

		sun_moon_cycle.set_time(hour, minute)
	else:
		push_warning("EnvironmentCycle: Cannot set time - SunMoonCycle not available")

func get_time_string() -> String:
	"""Get current time as formatted string"""
	if use_sun_moon_cycle and sun_moon_cycle and sun_moon_cycle.has_method("get_time_string"):
		return sun_moon_cycle.get_time_string()
	return "12:00 PM"

func pause_time():
	"""Pause time progression"""
	if use_sun_moon_cycle and sun_moon_cycle and sun_moon_cycle.has_method("pause_time"):
		sun_moon_cycle.pause_time()

func resume_time():
	"""Resume time progression"""
	if use_sun_moon_cycle and sun_moon_cycle and sun_moon_cycle.has_method("resume_time"):
		sun_moon_cycle.resume_time()

func set_time_speed(speed: float):
	"""Set time speed multiplier"""
	# Always try to find SunMoonCycle if not already set
	if not sun_moon_cycle:
		sun_moon_cycle = get_node_or_null("SunMoonCycle")
		if not sun_moon_cycle:
			sun_moon_cycle = get_node_or_null("../SunMoonCycle")

	if sun_moon_cycle and sun_moon_cycle.has_method("set_time_speed"):
		sun_moon_cycle.set_time_speed(speed)
	else:
		push_warning("EnvironmentCycle: Cannot set time speed - SunMoonCycle not available")

func is_daytime() -> bool:
	"""Check if it's currently daytime"""
	if use_sun_moon_cycle and sun_moon_cycle and sun_moon_cycle.has_method("is_daytime"):
		return sun_moon_cycle.is_daytime()
	return not night_transition_completed

func is_nighttime() -> bool:
	"""Check if it's currently nighttime"""
	if use_sun_moon_cycle and sun_moon_cycle and sun_moon_cycle.has_method("is_nighttime"):
		return sun_moon_cycle.is_nighttime()
	return night_transition_completed

func get_sun_moon_cycle() -> Node:
	"""Get direct reference to SunMoonCycle node for advanced control"""
	return sun_moon_cycle

func get_save_data() -> Dictionary:
	"""Get data for saving"""
	if use_sun_moon_cycle and sun_moon_cycle and sun_moon_cycle.has_method("get_save_data"):
		var data = sun_moon_cycle.get_save_data()
		data["night_transition_completed"] = night_transition_completed
		return data
	return {
		"night_transition_completed": night_transition_completed,
		"transition_progress": transition_progress
	}

func load_save_data(data: Dictionary):
	"""Load saved data"""
	if data.has("night_transition_completed"):
		night_transition_completed = data.night_transition_completed
	if use_sun_moon_cycle and sun_moon_cycle and sun_moon_cycle.has_method("load_save_data"):
		sun_moon_cycle.load_save_data(data)

extends Node3D

## Sun/Moon Cycle System
## Realistic time-based day/night cycle with Sun and Moon spheres
## Sun/Moon rise from East and set in West with natural color transitions

# =============================================================================
# TIME SETTINGS (Inspector Adjustable)
# =============================================================================
@export_group("Time Settings")
## Start time of the game (will override current_time on start)
@export_range(0.0, 24.0, 0.01) var start_time: float = 12.0

## Current time in 24-hour format (0.0 = midnight, 12.0 = noon, 18.5 = 6:30 PM)
@export_range(0.0, 24.0, 0.01) var current_time: float = 12.0:
	set(value):
		current_time = fmod(value, 24.0)
		if current_time < 0:
			current_time += 24.0
		_update_cycle()

## Speed multiplier for time passage (1.0 = real-time, 60.0 = 1 min = 1 hour, 0.0 = paused)
@export_range(0.0, 3600.0, 0.1) var time_speed: float = 60.0

## Pause time progression
@export var time_paused: bool = false

## Show time UI on screen (for debugging)
@export var show_time_ui: bool = true

## Time UI position (top-left, top-right, bottom-left, bottom-right)
@export_enum("Top Left", "Top Right", "Bottom Left", "Bottom Right") var time_ui_position: int = 1

# =============================================================================
# SUN SETTINGS (Inspector Adjustable)
# =============================================================================
@export_group("Sun Settings")
## Sun sphere radius
@export_range(1.0, 100.0, 0.5) var sun_radius: float = 20.0

## Distance from center (orbit radius)
@export_range(100.0, 2000.0, 10.0) var sun_orbit_radius: float = 500.0

## Sun base emission strength
@export_range(0.0, 50.0, 0.5) var sun_emission_strength: float = 16.0

## Sun peak glow multiplier (at noon)
@export_range(1.0, 10.0, 0.1) var sun_peak_glow_multiplier: float = 4.0

# Sun colors at different times
@export_subgroup("Sun Colors")
## Dawn color (sunrise)
@export var sun_dawn_color: Color = Color(1.0, 0.5, 0.2, 1.0)  # Orange-red
## Morning color
@export var sun_morning_color: Color = Color(1.0, 0.85, 0.5, 1.0)  # Warm yellow
## Noon color (peak brightness)
@export var sun_noon_color: Color = Color(1.0, 1.0, 0.9, 1.0)  # Bright white-yellow
## Afternoon color
@export var sun_afternoon_color: Color = Color(1.0, 0.9, 0.6, 1.0)  # Golden
## Dusk color (sunset)
@export var sun_dusk_color: Color = Color(1.0, 0.4, 0.1, 1.0)  # Deep orange-red

# =============================================================================
# MOON SETTINGS (Inspector Adjustable)
# =============================================================================
@export_group("Moon Settings")
## Moon sphere radius
@export_range(1.0, 50.0, 0.5) var moon_radius: float = 15.0

## Distance from center (orbit radius)
@export_range(100.0, 2000.0, 10.0) var moon_orbit_radius: float = 450.0

## Moon base emission strength
@export_range(0.0, 30.0, 0.5) var moon_emission_strength: float = 10.0

## Moon peak glow multiplier (at midnight)
@export_range(1.0, 10.0, 0.1) var moon_peak_glow_multiplier: float = 3.5

## Moon color
@export var moon_color: Color = Color(0.8, 0.85, 1.0, 1.0)  # Pale blue-white

# =============================================================================
# DIRECTIONAL LIGHT SETTINGS (Inspector Adjustable)
# =============================================================================
@export_group("Directional Light Settings")
## Maximum sun light energy (at noon)
@export_range(0.0, 3.0, 0.01) var sun_light_max_energy: float = 1.2

## Minimum sun light energy (at horizon)
@export_range(0.0, 1.0, 0.01) var sun_light_min_energy: float = 0.1

## Moon light energy
@export_range(0.0, 1.0, 0.01) var moon_light_energy: float = 0.15

## Sun light color at noon
@export var sun_light_noon_color: Color = Color(1.0, 0.98, 0.95, 1.0)

## Sun light color at dawn/dusk
@export var sun_light_horizon_color: Color = Color(1.0, 0.6, 0.3, 1.0)

## Moon light color
@export var moon_light_color: Color = Color(0.4, 0.45, 0.6, 1.0)

# =============================================================================
# ENVIRONMENT SETTINGS (Inspector Adjustable)
# =============================================================================
@export_group("Environment Settings")
## Day sky color
@export var day_sky_color: Color = Color(0.4, 0.6, 0.9, 1.0)

## Sunset sky color
@export var sunset_sky_color: Color = Color(0.9, 0.5, 0.3, 1.0)

## Night sky color
@export var night_sky_color: Color = Color(0.01, 0.01, 0.05, 1.0)

## Day ambient energy
@export_range(0.0, 2.0, 0.01) var day_ambient_energy: float = 1.0

## Night ambient energy
@export_range(0.0, 1.0, 0.01) var night_ambient_energy: float = 0.1

# =============================================================================
# ORIENTATION SETTINGS (Inspector Adjustable)
# =============================================================================
@export_group("Orientation")
## East direction in degrees (0 = +X, 90 = +Z, 180 = -X, 270 = -Z)
@export_range(0.0, 360.0, 1.0) var east_direction_degrees: float = 90.0

## Orbit tilt angle (how high the sun/moon arc goes)
@export_range(0.0, 90.0, 1.0) var orbit_tilt: float = 23.5

# =============================================================================
# INTERNAL REFERENCES
# =============================================================================
var sun_mesh: MeshInstance3D
var moon_mesh: MeshInstance3D
var sun_material: StandardMaterial3D
var moon_material: StandardMaterial3D
var directional_light: DirectionalLight3D
var world_environment: WorldEnvironment

# Time UI elements
var time_ui_label: Label
var time_ui_container: CanvasLayer

# Cached values
var _east_direction_rad: float = 0.0
var _orbit_tilt_rad: float = 0.0

# Time constants
const SUNRISE_START: float = 5.0   # 5:00 AM
const SUNRISE_END: float = 7.0     # 7:00 AM
const SUNSET_START: float = 17.0   # 5:00 PM
const SUNSET_END: float = 19.0     # 7:00 PM
const NOON: float = 12.0
const MIDNIGHT: float = 0.0

# =============================================================================
# SIGNALS
# =============================================================================
signal time_changed(hour: float, is_am: bool)
signal day_started()
signal night_started()

# State tracking
var _is_day: bool = true
var _previous_is_day: bool = true

func _ready():
	# Sync with global time if available and initialized
	var dp = get_node_or_null("/root/DayProgression")
	if dp and "current_time" in dp and dp.current_time >= 0.0:
		current_time = dp.current_time
	else:
		# Use inspector start_time if no global time is set
		current_time = start_time
		# Initialize global time for other systems
		if dp and "current_time" in dp:
			dp.current_time = current_time

	_setup_sun_moon()
	_setup_time_ui()
	_find_references()

	# Validate scene structure
	if not _validate_scene_structure():
		push_warning("SunMoonCycle: Scene validation incomplete. Some features may not work.")

	_update_cached_values()
	_update_cycle()

func _process(delta: float):
	if not time_paused and time_speed > 0:
		# Advance time (time_speed of 1.0 = real-time, 60.0 = 1 game minute = 1 real second)
		current_time += (delta * time_speed) / 3600.0
		if current_time >= 24.0:
			current_time = fmod(current_time, 24.0)
		
		# Sync back to global time
		var dp = get_node_or_null("/root/DayProgression")
		if dp and "current_time" in dp:
			dp.current_time = current_time
			
		_update_cycle()

		# Emit time changed signal
		var is_am = current_time < 12.0
		time_changed.emit(current_time, is_am)
	else:
		# If paused, still sync FROM global time in case another instance is running
		var dp = get_node_or_null("/root/DayProgression")
		if dp and "current_time" in dp and abs(dp.current_time - current_time) > 0.01:
			current_time = dp.current_time
			_update_cycle()

	# Update time UI
	_update_time_ui()

func _setup_sun_moon():
	"""Create Sun and Moon mesh instances with glowing materials"""
	# Create Sun
	sun_mesh = MeshInstance3D.new()
	sun_mesh.name = "Sun"
	var sun_sphere = SphereMesh.new()
	sun_sphere.radius = sun_radius
	sun_sphere.height = sun_radius * 2
	sun_sphere.radial_segments = 32
	sun_sphere.rings = 16
	sun_mesh.mesh = sun_sphere

	# Sun material with emission (glow)
	sun_material = StandardMaterial3D.new()
	sun_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sun_material.emission_enabled = true
	sun_material.emission = sun_noon_color
	sun_material.emission_energy_multiplier = sun_emission_strength
	sun_material.albedo_color = sun_noon_color
	sun_mesh.material_override = sun_material

	add_child(sun_mesh)

	# Create Moon
	moon_mesh = MeshInstance3D.new()
	moon_mesh.name = "Moon"
	var moon_sphere = SphereMesh.new()
	moon_sphere.radius = moon_radius
	moon_sphere.height = moon_radius * 2
	moon_sphere.radial_segments = 32
	moon_sphere.rings = 16
	moon_mesh.mesh = moon_sphere

	# Moon material with emission (glow)
	moon_material = StandardMaterial3D.new()
	moon_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	moon_material.emission_enabled = true
	moon_material.emission = moon_color
	moon_material.emission_energy_multiplier = moon_emission_strength
	moon_material.albedo_color = moon_color
	moon_mesh.material_override = moon_material

	add_child(moon_mesh)

func hide_directional_light():
	"""Hide the DirectionalLight3D to use only sun/moon spheres"""
	if directional_light:
		directional_light.visible = false

func show_directional_light():
	"""Show the DirectionalLight3D"""
	if directional_light:
		directional_light.visible = true

func _setup_time_ui():
	"""Create the time display UI"""
	if not show_time_ui:
		return

	# Create CanvasLayer for UI (renders on top of everything)
	time_ui_container = CanvasLayer.new()
	time_ui_container.name = "TimeUILayer"
	time_ui_container.layer = 100  # High layer to be on top
	add_child(time_ui_container)

	# Create a panel for background
	var panel = PanelContainer.new()
	panel.name = "TimePanel"

	# Create StyleBox for panel background
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.6)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.content_margin_left = 15
	style.content_margin_right = 15
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)

	time_ui_container.add_child(panel)

	# Create VBoxContainer for layout
	var vbox = VBoxContainer.new()
	vbox.name = "VBox"
	panel.add_child(vbox)

	# Create time label
	time_ui_label = Label.new()
	time_ui_label.name = "TimeLabel"
	time_ui_label.text = "12:00 PM"
	time_ui_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_ui_label.add_theme_font_size_override("font_size", 24)
	time_ui_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	vbox.add_child(time_ui_label)

	# Create day/night indicator
	var period_label = Label.new()
	period_label.name = "PeriodLabel"
	period_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	period_label.add_theme_font_size_override("font_size", 14)
	period_label.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8, 0.8))
	vbox.add_child(period_label)

	# Position the panel based on setting
	_position_time_ui(panel)

func _position_time_ui(panel: PanelContainer):
	"""Position the time UI based on time_ui_position setting"""
	# We need to wait a frame for the panel to get its size
	await get_tree().process_frame

	var margin = 20
	var viewport_size = get_viewport().get_visible_rect().size

	match time_ui_position:
		0:  # Top Left
			panel.position = Vector2(margin, margin)
		1:  # Top Right
			panel.position = Vector2(viewport_size.x - panel.size.x - margin, margin)
		2:  # Bottom Left
			panel.position = Vector2(margin, viewport_size.y - panel.size.y - margin)
		3:  # Bottom Right
			panel.position = Vector2(viewport_size.x - panel.size.x - margin, viewport_size.y - panel.size.y - margin)

func _update_time_ui():
	"""Update the time display"""
	if not time_ui_label or not show_time_ui:
		return

	# Update time text
	time_ui_label.text = get_time_string()

	# Update period label and color based on time of day
	var period_label = time_ui_label.get_parent().get_node_or_null("PeriodLabel")
	if period_label:
		var period_text = ""
		var label_color = Color.WHITE

		if is_sunrise():
			period_text = "☀️ Sunrise"
			label_color = Color(1.0, 0.7, 0.3)  # Orange
		elif is_sunset():
			period_text = "🌅 Sunset"
			label_color = Color(1.0, 0.5, 0.2)  # Deep orange
		elif is_daytime():
			period_text = "☀️ Day"
			label_color = Color(1.0, 1.0, 0.8)  # Warm white
		elif is_nighttime():
			period_text = "🌙 Night"
			label_color = Color(0.6, 0.7, 1.0)  # Cool blue
		else:
			# Twilight
			period_text = "🌆 Twilight"
			label_color = Color(0.8, 0.6, 0.9)  # Purple

		period_label.text = period_text
		time_ui_label.add_theme_color_override("font_color", label_color)

func toggle_time_ui():
	"""Toggle time UI visibility"""
	show_time_ui = not show_time_ui
	if time_ui_container:
		time_ui_container.visible = show_time_ui
	elif show_time_ui:
		_setup_time_ui()

func _find_references():
	"""Find DirectionalLight3D and WorldEnvironment in the scene"""
	# 1. Try to find DirectionalLight3D
	if not is_instance_valid(directional_light):
		directional_light = get_node_or_null("../DirectionalLight3D")
	if not is_instance_valid(directional_light):
		directional_light = get_node_or_null("../../DirectionalLight3D")
	if not is_instance_valid(directional_light):
		# Search within the current scene root instead of the whole tree root
		# to avoid finding nodes from previous scenes that are being freed
		var tree = get_tree()
		if tree:
			var scene_root = tree.current_scene
			if scene_root:
				directional_light = scene_root.find_child("DirectionalLight3D", true, false)

	if is_instance_valid(directional_light):
		directional_light.visible = true # Ensure it's visible to start
	else:
		push_warning("SunMoonCycle: DirectionalLight3D not found! Sun won't cast light.")

	# 2. Try to find WorldEnvironment
	if not is_instance_valid(world_environment):
		world_environment = get_node_or_null("../WorldEnvironment")
	if not is_instance_valid(world_environment):
		world_environment = get_node_or_null("../../WorldEnvironment")
	
	if not is_instance_valid(world_environment):
		# Check in Map node (usual location)
		var env_cycle = get_parent()
		if env_cycle and env_cycle.get_parent():
			var map_node = env_cycle.get_parent().get_node_or_null("Map")
			if map_node:
				world_environment = map_node.get_node_or_null("WorldEnvironment")
				if not world_environment:
					# Search children of map
					for child in map_node.get_children():
						if child is WorldEnvironment:
							world_environment = child
							break
	
	if not is_instance_valid(world_environment):
		# Search within the current scene root
		var tree = get_tree()
		if tree:
			var scene_root = tree.current_scene
			if scene_root:
				world_environment = scene_root.find_child("WorldEnvironment", true, false)

	if is_instance_valid(world_environment):
		_disable_procedural_sky_sun()
	else:
		push_warning("SunMoonCycle: WorldEnvironment not found! Sky colors won't update.")

func _disable_procedural_sky_sun():
	"""Try to disable the sun disk in procedural sky material to avoid double suns"""
	if not world_environment or not world_environment.environment:
		return

	var env = world_environment.environment
	if env.sky and env.sky.sky_material:
		var mat = env.sky.sky_material
		if mat is ProceduralSkyMaterial:
			# Disable sun disk by setting max angle to 0 or adjusting curve
			mat.sun_angle_max = 0.0
			mat.sun_curve = 1e5 # Very high value effectively hides it
		elif mat is PhysicalSkyMaterial:
			# For physical sky, we can't easily hide just the sun without custom shaders
			# But we can try to minimize it
			pass

func _validate_scene_structure() -> bool:
	"""Validate that all required nodes are present in the scene"""
	var validation_errors: Array[String] = []
	var is_valid: bool = true

	# Check required nodes
	if not sun_mesh:
		validation_errors.append("Sun mesh is required but not found")
		is_valid = false

	if not moon_mesh:
		validation_errors.append("Moon mesh is required but not found")
		is_valid = false

	if not sun_material:
		validation_errors.append("Sun material is required but not found")
		is_valid = false

	if not moon_material:
		validation_errors.append("Moon material is required but not found")
		is_valid = false

	# Check optional nodes with warnings
	if not directional_light:
		push_warning("SunMoonCycle: DirectionalLight3D not found. Sun won't cast light.")

	if not world_environment:
		push_warning("SunMoonCycle: WorldEnvironment not found. Sky colors won't update.")

	if show_time_ui and not time_ui_label:
		push_warning("SunMoonCycle: Time UI label not found. Time display won't work.")

	# Log validation results
	if not is_valid:
		push_error("SunMoonCycle: Scene validation failed:")
		for error in validation_errors:
			push_error("  - %s" % error)
	else:
		print("SunMoonCycle: Scene validation passed")

	return is_valid

func _update_cached_values():
	"""Update cached calculation values"""
	_east_direction_rad = deg_to_rad(east_direction_degrees)
	_orbit_tilt_rad = deg_to_rad(orbit_tilt)

func _update_cycle():
	"""Main update function - positions sun/moon and updates lighting"""
	if not is_inside_tree():
		return
		
	_update_cached_values()
	_update_sun_position()
	_update_moon_position()
	_update_sun_appearance()
	_update_moon_appearance()
	_update_directional_light()
	_update_environment()
	_check_day_night_transitions()

func _get_celestial_position(time_offset: float, orbit_radius: float) -> Vector3:
	"""Calculate position on the celestial sphere based on time
	   Time 0 = midnight (below horizon), Time 12 = noon (highest point)
	   Rises from East, sets in West"""

	# Convert time to angle (0-24 hours = 0-360 degrees)
	# At midnight (0), sun is at bottom (-90 degrees from horizon)
	# At 6 AM, sun is at East horizon (0 degrees)
	# At noon (12), sun is at top (90 degrees)
	# At 6 PM, sun is at West horizon (180 degrees)

	var time_normalized = fmod(time_offset, 24.0) / 24.0  # 0.0 to 1.0
	var angle = time_normalized * TAU - PI / 2  # Start from bottom, go full circle

	# Calculate position on the orbit circle
	# The orbit is tilted and rotated to align with East-West
	var height = sin(angle) * orbit_radius
	var horizontal_dist = cos(angle) * orbit_radius

	# Apply East-West orientation
	# East direction determines where the sun rises
	var east_x = cos(_east_direction_rad)
	var east_z = sin(_east_direction_rad)

	# Position along East-West axis
	var pos_x = -horizontal_dist * east_x
	var pos_z = -horizontal_dist * east_z
	var pos_y = height

	# Apply orbit tilt (seasonal variation)
	var tilt_offset = sin(_orbit_tilt_rad) * horizontal_dist * 0.3
	pos_y += tilt_offset * sin(angle)

	return Vector3(pos_x, pos_y, pos_z)

func _update_sun_position():
	"""Update sun mesh position based on current time"""
	if not sun_mesh:
		return

	var sun_pos = _get_celestial_position(current_time, sun_orbit_radius)
	sun_mesh.global_position = global_position + sun_pos

	# Hide sun when below horizon
	sun_mesh.visible = sun_pos.y > -sun_radius

func _update_moon_position():
	"""Update moon mesh position (opposite to sun, 12 hours offset)"""
	if not moon_mesh:
		return

	# Moon is 12 hours offset from sun
	var moon_time = fmod(current_time + 12.0, 24.0)
	var moon_pos = _get_celestial_position(moon_time, moon_orbit_radius)
	moon_mesh.global_position = global_position + moon_pos

	# Hide moon when below horizon
	moon_mesh.visible = moon_pos.y > -moon_radius

func _get_sun_color_for_time() -> Color:
	"""Get the appropriate sun color based on current time"""
	if current_time >= SUNRISE_START and current_time < SUNRISE_END:
		# Dawn transition
		var t = (current_time - SUNRISE_START) / (SUNRISE_END - SUNRISE_START)
		return sun_dawn_color.lerp(sun_morning_color, t)
	elif current_time >= SUNRISE_END and current_time < NOON:
		# Morning to noon
		var t = (current_time - SUNRISE_END) / (NOON - SUNRISE_END)
		return sun_morning_color.lerp(sun_noon_color, t)
	elif current_time >= NOON and current_time < 14.0:
		# Noon peak
		return sun_noon_color
	elif current_time >= 14.0 and current_time < SUNSET_START:
		# Afternoon
		var t = (current_time - 14.0) / (SUNSET_START - 14.0)
		return sun_noon_color.lerp(sun_afternoon_color, t)
	elif current_time >= SUNSET_START and current_time < SUNSET_END:
		# Dusk transition
		var t = (current_time - SUNSET_START) / (SUNSET_END - SUNSET_START)
		return sun_afternoon_color.lerp(sun_dusk_color, t)
	else:
		# Night (sun below horizon)
		return sun_dusk_color

func _smooth_step(t: float) -> float:
	"""Smooth easing function for natural transitions"""
	return t * t * (3.0 - 2.0 * t)

func _get_sun_glow_multiplier() -> float:
	"""Get glow intensity with smooth realistic gradual peaks at sunrise, noon, and sunset"""
	# Peak times: 6 AM (sunrise glow), 11 AM - 2 PM (noon peak), 5 PM (sunset glow)

	# 5 AM - 6 AM: Sunrise buildup (0.3 → 1.5)
	if current_time >= 5.0 and current_time < 6.0:
		var t = _smooth_step((current_time - 5.0) / 1.0)
		return lerp(0.3, 1.5, t)

	# 6 AM - 7 AM: Sunrise peak glow (1.5 → 1.0) - golden hour
	elif current_time >= 6.0 and current_time < 7.0:
		var t = _smooth_step((current_time - 6.0) / 1.0)
		return lerp(1.5, 1.0, t)

	# 7 AM - 11 AM: Morning (1.0 → 2.0) - gradual increase to noon
	elif current_time >= 7.0 and current_time < 11.0:
		var t = _smooth_step((current_time - 7.0) / 4.0)
		return lerp(1.0, 2.0, t)

	# 11 AM - 2 PM: Noon peak (2.0 → peak → 2.0) - brightest, smooth bell curve
	elif current_time >= 11.0 and current_time < 14.0:
		var mid = 12.5  # Peak at 12:30 PM
		var distance_from_peak = abs(current_time - mid)
		var max_distance = 1.5
		var t = 1.0 - (distance_from_peak / max_distance)
		t = _smooth_step(t)  # Smooth the peak curve
		return lerp(2.0, sun_peak_glow_multiplier, t)

	# 2 PM - 5 PM: Afternoon (2.0 → 1.0) - gradual decrease
	elif current_time >= 14.0 and current_time < 17.0:
		var t = _smooth_step((current_time - 14.0) / 3.0)
		return lerp(2.0, 1.0, t)

	# 5 PM - 6 PM: Sunset peak glow (1.0 → 1.8) - golden hour
	elif current_time >= 17.0 and current_time < 18.0:
		var t = _smooth_step((current_time - 17.0) / 1.0)
		return lerp(1.0, 1.8, t)

	# 6 PM - 7 PM: Sunset fade (1.8 → 0.5)
	elif current_time >= 18.0 and current_time < 19.0:
		var t = _smooth_step((current_time - 18.0) / 1.0)
		return lerp(1.8, 0.5, t)

	# Night: Minimal glow
	else:
		return 0.2

func _update_sun_appearance():
	"""Update sun color and glow based on time"""
	if not sun_material:
		push_warning("SunMoonCycle: Cannot update sun appearance - sun_material not found")
		return

	var sun_color = _get_sun_color_for_time()
	var glow_mult = _get_sun_glow_multiplier()

	sun_material.emission = sun_color
	sun_material.albedo_color = sun_color
	sun_material.emission_energy_multiplier = sun_emission_strength * glow_mult

func _get_moon_glow_multiplier() -> float:
	"""Get moon glow intensity with smooth realistic gradual peaks (mirrors sun pattern)"""
	# Peak times: 8 PM (moonrise glow), 11 PM - 2 AM (midnight peak), 4-5 AM (moonset glow)

	# 7 PM - 8 PM: Moonrise buildup (0.3 → 1.3)
	if current_time >= 19.0 and current_time < 20.0:
		var t = _smooth_step((current_time - 19.0) / 1.0)
		return lerp(0.3, 1.3, t)

	# 8 PM - 9 PM: Moonrise peak glow (1.3 → 1.0) - silver hour
	elif current_time >= 20.0 and current_time < 21.0:
		var t = _smooth_step((current_time - 20.0) / 1.0)
		return lerp(1.3, 1.0, t)

	# 9 PM - 11 PM: Evening (1.0 → 1.5) - gradual increase to midnight
	elif current_time >= 21.0 and current_time < 23.0:
		var t = _smooth_step((current_time - 21.0) / 2.0)
		return lerp(1.0, 1.5, t)

	# 11 PM - 2 AM: Midnight peak (1.5 → peak → 1.5) - brightest, smooth bell curve
	elif current_time >= 23.0 or current_time < 2.0:
		var mid = 0.5  # Peak at 12:30 AM
		var time_normalized = current_time if current_time < 12.0 else current_time - 24.0
		var distance_from_peak = abs(time_normalized - mid)
		var max_distance = 1.5
		var t = 1.0 - min(distance_from_peak / max_distance, 1.0)
		t = _smooth_step(t)  # Smooth the peak curve
		return lerp(1.5, moon_peak_glow_multiplier, t)

	# 2 AM - 4 AM: Late night (1.5 → 1.0) - gradual decrease
	elif current_time >= 2.0 and current_time < 4.0:
		var t = _smooth_step((current_time - 2.0) / 2.0)
		return lerp(1.5, 1.0, t)

	# 4 AM - 5 AM: Moonset peak glow (1.0 → 1.3) - silver hour
	elif current_time >= 4.0 and current_time < 5.0:
		var t = _smooth_step((current_time - 4.0) / 1.0)
		return lerp(1.0, 1.3, t)

	# 5 AM - 6 AM: Moonset fade (1.3 → 0.3)
	elif current_time >= 5.0 and current_time < 6.0:
		var t = _smooth_step((current_time - 5.0) / 1.0)
		return lerp(1.3, 0.3, t)

	# Daytime: Minimal glow (moon barely visible)
	else:
		return 0.15

func _update_moon_appearance():
	"""Update moon glow based on position"""
	if not moon_material:
		push_warning("SunMoonCycle: Cannot update moon appearance - moon_material not found")
		return

	var glow_mult = _get_moon_glow_multiplier()
	moon_material.emission_energy_multiplier = moon_emission_strength * glow_mult

func _update_directional_light():
	"""Update directional light to match sun/moon position and color"""
	if not is_instance_valid(directional_light):
		_find_references()
		if not is_instance_valid(directional_light):
			return

	var is_sun_active = current_time >= SUNRISE_START and current_time < SUNSET_END

	if is_sun_active and sun_mesh and sun_mesh.visible:
		# Move DirectionalLight3D to sun position and point toward world center
		directional_light.global_position = sun_mesh.global_position

		# Look at the world center (where the light should shine)
		var target = global_position  # Center of the cycle (player area)
		directional_light.look_at(target, Vector3.UP)

		# Calculate light energy based on sun height
		var sun_height_factor = _get_sun_height_factor()
		directional_light.light_energy = lerp(sun_light_min_energy, sun_light_max_energy, sun_height_factor)

		# Interpolate light color based on time
		var light_color = _get_directional_light_color()
		directional_light.light_color = light_color
		directional_light.visible = true

	elif moon_mesh and moon_mesh.visible:
		# Move DirectionalLight3D to moon position and point toward world center
		directional_light.global_position = moon_mesh.global_position

		var target = global_position
		directional_light.look_at(target, Vector3.UP)

		directional_light.light_energy = moon_light_energy
		directional_light.light_color = moon_light_color
		directional_light.visible = true
	else:
		# Transition period - dim light
		directional_light.light_energy = sun_light_min_energy * 0.5
		directional_light.visible = false

func _get_sun_height_factor() -> float:
	"""Get a 0-1 factor based on how high the sun is"""
	if current_time >= SUNRISE_END and current_time <= SUNSET_START:
		var distance_from_noon = abs(current_time - NOON)
		var max_distance = NOON - SUNRISE_END
		return 1.0 - (distance_from_noon / max_distance)
	elif current_time >= SUNRISE_START and current_time < SUNRISE_END:
		return (current_time - SUNRISE_START) / (SUNRISE_END - SUNRISE_START) * 0.3
	elif current_time >= SUNSET_START and current_time < SUNSET_END:
		return (1.0 - (current_time - SUNSET_START) / (SUNSET_END - SUNSET_START)) * 0.3
	return 0.0

func _get_directional_light_color() -> Color:
	"""Get directional light color based on time"""
	if current_time >= SUNRISE_START and current_time < SUNRISE_END:
		var t = (current_time - SUNRISE_START) / (SUNRISE_END - SUNRISE_START)
		return sun_light_horizon_color.lerp(sun_light_noon_color, t)
	elif current_time >= SUNRISE_END and current_time < SUNSET_START:
		# Daytime - mostly noon color with slight variation
		var distance_from_noon = abs(current_time - NOON)
		var max_distance = NOON - SUNRISE_END
		var t = distance_from_noon / max_distance
		return sun_light_noon_color.lerp(sun_light_horizon_color, t * 0.3)
	elif current_time >= SUNSET_START and current_time < SUNSET_END:
		var t = (current_time - SUNSET_START) / (SUNSET_END - SUNSET_START)
		return sun_light_noon_color.lerp(sun_light_horizon_color, t)
	return moon_light_color

func _update_environment():
	"""Update sky color and ambient lighting"""
	if not is_instance_valid(world_environment):
		_find_references()
		if not is_instance_valid(world_environment):
			return

	if not world_environment.environment:
		push_warning("SunMoonCycle: Cannot update environment - world_environment.environment not found")
		return

	var env = world_environment.environment

	# Calculate sky color based on time
	var sky_color = _get_sky_color()

	# Update sky color based on background mode and sky material
	var _old_color = env.background_color
	if env.background_mode == Environment.BG_COLOR:
		# Simple color background - update background color
		env.background_color = sky_color
		# print("🎨 Updated background_color mode: ", old_color, " → ", sky_color)
	elif env.background_mode == Environment.BG_SKY and env.sky and env.sky.sky_material:
		# Sky material mode - update the sky material
		var mat = env.sky.sky_material
		if mat is ProceduralSkyMaterial:
			mat.sky_top_color = sky_color
			mat.sky_horizon_color = sky_color.darkened(0.3)
			mat.ground_bottom_color = sky_color.darkened(0.5)
			mat.ground_horizon_color = sky_color.darkened(0.4)
			# print("☁️ Updated ProceduralSkyMaterial: ", sky_color)
		elif mat is PhysicalSkyMaterial:
			# Physical sky is more complex, try to adjust ground color
			mat.ground_color = sky_color
			# print("🌌 Updated PhysicalSkyMaterial ground: ", sky_color)
		else:
			# Fallback - try to set background color anyway
			env.background_color = sky_color
			# print("⚠️ Unknown sky material, set background_color: ", sky_color)
	else:
		# Fallback for other background modes
		env.background_color = sky_color
		# print("🔄 Fallback: Updated background_color: ", sky_color)

	# Update ambient energy
	var ambient_energy = _get_ambient_energy()
	env.ambient_light_energy = ambient_energy

	# Debug: Print current settings (only when time changes significantly)
	# if int(current_time) % 2 == 0 and fmod(current_time, 1.0) < 0.016:  # Print every 2 hours
	#	print("🌈 Sky color updated: ", old_color, " → ", sky_color, " | Ambient: ", ambient_energy, " | Time: ", get_time_string())

func _get_sky_color() -> Color:
	"""Get sky color based on current time with smooth night variations"""
	if current_time >= SUNRISE_START and current_time < SUNRISE_END:
		# Dawn - night to sunrise colors
		var t = _smooth_step((current_time - SUNRISE_START) / (SUNRISE_END - SUNRISE_START))
		return night_sky_color.lerp(sunset_sky_color, t)
	elif current_time >= SUNRISE_END and current_time < 9.0:
		# Morning - sunrise to day
		var t = _smooth_step((current_time - SUNRISE_END) / (9.0 - SUNRISE_END))
		return sunset_sky_color.lerp(day_sky_color, t)
	elif current_time >= 9.0 and current_time < 16.0:
		# Daytime
		return day_sky_color
	elif current_time >= 16.0 and current_time < SUNSET_START:
		# Late afternoon
		var t = _smooth_step((current_time - 16.0) / (SUNSET_START - 16.0))
		return day_sky_color.lerp(sunset_sky_color, t * 0.5)
	elif current_time >= SUNSET_START and current_time < SUNSET_END:
		# Sunset
		var t = _smooth_step((current_time - SUNSET_START) / (SUNSET_END - SUNSET_START))
		return sunset_sky_color.lerp(night_sky_color, t)
	else:
		# Night (after 7 PM or before 5 AM) - gradual changes through the night
		return _get_night_sky_color()

func _get_night_sky_color() -> Color:
	"""Get night sky color with gradual variations - darkest at midnight, lighter near dusk/dawn"""
	# Define night color variations
	var dusk_night_color = Color(0.03, 0.02, 0.08, 1.0)  # Slightly purple after sunset
	var midnight_color = Color(0.005, 0.005, 0.02, 1.0)  # Deepest dark blue-black
	var pre_dawn_color = Color(0.02, 0.02, 0.06, 1.0)    # Slightly lighter before dawn

	# 7 PM - 9 PM: Dusk to early night (dusk_night → darker)
	if current_time >= 19.0 and current_time < 21.0:
		var t = _smooth_step((current_time - 19.0) / 2.0)
		return dusk_night_color.lerp(night_sky_color, t)

	# 9 PM - 12 AM: Early night to midnight (night → midnight)
	elif current_time >= 21.0 and current_time < 24.0:
		var t = _smooth_step((current_time - 21.0) / 3.0)
		return night_sky_color.lerp(midnight_color, t)

	# 12 AM - 3 AM: Midnight peak (darkest)
	elif current_time >= 0.0 and current_time < 3.0:
		# Slight variation around midnight - darkest at 1:30 AM
		var mid = 1.5
		var distance = abs(current_time - mid)
		var t = _smooth_step(1.0 - (distance / 1.5))
		return night_sky_color.lerp(midnight_color, t)

	# 3 AM - 5 AM: Late night to pre-dawn (midnight → pre_dawn)
	elif current_time >= 3.0 and current_time < 5.0:
		var t = _smooth_step((current_time - 3.0) / 2.0)
		return midnight_color.lerp(pre_dawn_color, t)

	# Fallback
	return night_sky_color

func _get_ambient_energy() -> float:
	"""Get ambient light energy based on time"""
	if current_time >= SUNRISE_END and current_time <= SUNSET_START:
		return day_ambient_energy
	elif current_time >= SUNRISE_START and current_time < SUNRISE_END:
		var t = (current_time - SUNRISE_START) / (SUNRISE_END - SUNRISE_START)
		return lerp(night_ambient_energy, day_ambient_energy, t)
	elif current_time >= SUNSET_START and current_time < SUNSET_END:
		var t = (current_time - SUNSET_START) / (SUNSET_END - SUNSET_START)
		return lerp(day_ambient_energy, night_ambient_energy, t)
	return night_ambient_energy

func _check_day_night_transitions():
	"""Check and emit signals for day/night transitions"""
	_is_day = current_time >= SUNRISE_END and current_time < SUNSET_START

	if _is_day != _previous_is_day:
		if _is_day:
			day_started.emit()
		else:
			night_started.emit()
		_previous_is_day = _is_day

# =============================================================================
# PUBLIC API
# =============================================================================

func set_time(hour: float, minute: float = 0.0):
	"""Set the current time (24-hour format) and immediately update visuals"""
	current_time = hour + (minute / 60.0)
	# Immediately update all visuals to reflect the new time
	_update_cycle()


func set_time_12h(hour: int, minute: int, is_pm: bool):
	"""Set time using 12-hour format"""
	var h = hour
	if is_pm and hour != 12:
		h += 12
	elif not is_pm and hour == 12:
		h = 0
	current_time = float(h) + (float(minute) / 60.0)

func get_time_string() -> String:
	"""Get current time as formatted string (12-hour format with AM/PM)"""
	var hours = int(current_time)
	var minutes = int((current_time - hours) * 60)
	var is_pm = hours >= 12
	var display_hour = hours % 12
	if display_hour == 0:
		display_hour = 12
	var period = "PM" if is_pm else "AM"
	return "%d:%02d %s" % [display_hour, minutes, period]

func get_time_24h_string() -> String:
	"""Get current time as 24-hour format string"""
	var hours = int(current_time)
	var minutes = int((current_time - hours) * 60)
	return "%02d:%02d" % [hours, minutes]

func is_daytime() -> bool:
	"""Check if it's currently daytime"""
	return current_time >= SUNRISE_END and current_time < SUNSET_START

func is_nighttime() -> bool:
	"""Check if it's currently nighttime"""
	return current_time < SUNRISE_START or current_time >= SUNSET_END

func is_sunrise() -> bool:
	"""Check if it's currently sunrise"""
	return current_time >= SUNRISE_START and current_time < SUNRISE_END

func is_sunset() -> bool:
	"""Check if it's currently sunset"""
	return current_time >= SUNSET_START and current_time < SUNSET_END

func pause_time():
	"""Pause time progression"""
	time_paused = true

func resume_time():
	"""Resume time progression"""
	time_paused = false

func set_time_speed(speed: float):
	"""Set time speed multiplier"""
	time_speed = max(0.0, speed)

# =============================================================================
# COMPATIBILITY WITH EXISTING SYSTEM
# =============================================================================

func _immediately_complete_night_transition():
	"""Compatibility function - immediately set to night"""
	current_time = 20.0  # 8 PM
	time_paused = true
	_update_cycle()

func start_natural_transition(duration: float):
	"""Compatibility function - start a natural transition over duration"""
	transition_to_time(current_time + 12.0, duration)

func transition_to_time(target_time: float, duration: float):
	"""Smoothly transition to target time over duration seconds"""

	# Determine start and end values, handling day wrapping
	var start_val = current_time
	var end_val = target_time

	# If target is earlier than current, assume it's the next day
	if end_val < start_val:
		end_val += 24.0

	# If the difference is huge (e.g. > 24 hours), modulo might be needed,
	# but for simple timeskips this is sufficient.

	# Use a tween to animate the time
	var tween = create_tween()
	time_paused = true # Pause automatic progression during transition

	# Tween a dummy value and update current_time setter
	# (We can't tween current_time property directly if it handles wrapping in setter,
	# but my setter just modulates 24. So distinct start/end values > 24 work fine)
	tween.tween_method(func(val): current_time = val, start_val, end_val, duration)

	tween.finished.connect(func():
		time_paused = false
		# current_time is already set to end_val (modulo 24 handled by setter)
	)

func get_save_data() -> Dictionary:
	"""Get data for saving"""
	return {
		"current_time": current_time,
		"time_speed": time_speed,
		"time_paused": time_paused
	}

func load_save_data(data: Dictionary):
	"""Load saved data"""
	if data.has("current_time"):
		current_time = data.current_time
	if data.has("time_speed"):
		time_speed = data.time_speed
	if data.has("time_paused"):
		time_paused = data.time_paused
	_update_cycle()

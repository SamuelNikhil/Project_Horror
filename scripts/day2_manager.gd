extends Node

## Day 2 Manager
## Handles the setup and logic for Day 2 of the game.
## Attach this script to a node named "TaskManager" in your Day 2 scene to preserve references.

# References
@onready var protagonist: Node3D = get_node_or_null("../Protagonist")
@onready var environment_cycle: Node3D = get_node_or_null("../EnvironmentCycle")
@onready var task_label: Label = get_node_or_null("../Control/Task")

# Task Data (Required by DebugMenu)
var current_task_index: int = 0
var tasks = [
	{
		"description": "Day 2: Afternoon has arrived",
		"check_function": "_check_day2_start"
	}
]

func _ready():
	var dp = get_node_or_null("/root/DayProgression")
	if dp:
		dp.set_day(Constants.GameDay.DAY_2)

	# Defer environment setup to ensure SunMoonCycle is fully initialized
	call_deferred("_setup_environment")

	# 2. Place objects in their "Completed" positions from Day 1
	_setup_placed_objects()

	# 3. Setup basic UI
	if task_label:
		task_label.text = "Day 2"
		task_label.visible = true

	# 4. Enable Protagonist Interaction
	if protagonist:
		protagonist.can_grab = true
		# Ensure input is enabled
		protagonist.inputs_disabled = false

	# 5. Play transition cutscene on Day2 startup
	call_deferred("_play_day2_transition_cutscene")

func _setup_environment():
	# Set time to 4:00 PM (16:00 in 24-hour format)
	# Need to find SunMoonCycle directly for reliable time setting

	var sun_moon: Node3D = null

	# Try to find SunMoonCycle in various locations
	sun_moon = get_node_or_null("../SunMoonCycle")
	if not sun_moon:
		sun_moon = get_node_or_null("../EnvironmentCycle/SunMoonCycle")
	if not sun_moon:
		# Search the entire scene tree
		sun_moon = get_tree().root.find_child("SunMoonCycle", true, false)

	if sun_moon:
		# Directly set both start_time and current_time to prevent reset
		if "start_time" in sun_moon:
			sun_moon.start_time = 16.0  # 4:00 PM as float
		if "current_time" in sun_moon:
			sun_moon.current_time = 16.0  # 4:00 PM as float
		
		# Sync to global time as well
		var dp = get_node_or_null("/root/DayProgression")
		if dp and "current_time" in dp:
			dp.current_time = 16.0
			
		# Also call set_time if available to trigger visual update
		if sun_moon.has_method("set_time"):
			sun_moon.set_time(16, 0)
	else:
		# Fallback to EnvironmentCycle
		if environment_cycle and environment_cycle.has_method("set_time"):
			environment_cycle.set_time(16, 0)
		else:
			push_error("Day2Manager: Could not find any time system to set time!")

func _setup_placed_objects():
	# Find all grabbable objects
	var all_grabbables = get_tree().get_nodes_in_group("grabbable_objects")
	if all_grabbables.is_empty():
		all_grabbables = get_tree().root.find_children("*", "GrabbableObject", true, false)

	for obj in all_grabbables:
		# Place the BulbBox and Water_dispenser as if Day 1 tasks are done
		if obj.name == "BulbBox" or obj.name == "Water_dispenser":
			_force_place_object(obj)

		# Handle Chairs - if they have placement spots, place them
		if obj.name.begins_with("Chair") and obj.has_placement_spot:
			_force_place_object(obj)

		# Handle Bulbs - place them at their light positions
		if obj.name.begins_with("Bulb") or "bulb" in obj.name.to_lower():
			_place_bulb_at_light(obj)

		# Handle Hotdog - disable on Day 2 to prevent interaction
		if "Hotdog" in obj.name:
			obj.visible = false
			obj.collision_layer = 0
			obj.collision_mask = 0

func _force_place_object(obj: GrabbableObject):
	if not obj.has_placement_spot or obj.placement_spot_path.is_empty():
		return

	# Find the placement spot node
	var spot = obj.placement_spot
	if not spot and obj.has_node(obj.placement_spot_path):
		spot = obj.get_node(obj.placement_spot_path)
	elif not spot:
		spot = get_tree().root.get_node_or_null(obj.placement_spot_path)

	if spot:
		# Teleport and Lock
		obj.global_position = spot.global_position
		obj.global_rotation = spot.global_rotation

		# Apply offset if needed
		if obj.placement_y_offset != 0.0:
			obj.global_position.y += obj.placement_y_offset

		obj.is_placed_correctly = true
		obj.freeze = true
		obj.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC

		# Show visual feedback (spawns children like bulbs if it's a box)
		obj.show_placed_feedback()

func _place_bulb_at_light(obj: GrabbableObject):
	"""Place a bulb object at its designated light position"""

	# Unlock the bulb first (it might be locked in container)
	obj.is_locked_in_container = false
	obj.visible = true

	# Check if this bulb aligns to a light
	if not obj.align_to_light:
		return

	# Find the light node
	var light_node: Light3D = null

	# Try to get light from the object's light_node_path
	if obj.light_node_path != NodePath():
		if obj.has_node(obj.light_node_path):
			light_node = obj.get_node(obj.light_node_path)
		else:
			light_node = get_tree().root.get_node_or_null(obj.light_node_path)

	# Also check the cached light_node property
	if not light_node and obj.light_node:
		light_node = obj.light_node

	if light_node:
		# Position bulb at light location
		obj.global_position = light_node.global_position

		# Mark as correctly placed
		obj.is_placed_correctly = true
		obj.freeze = true
		obj.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC

		# Restore collision
		obj.collision_layer = obj.original_collision_layer
		obj.collision_mask = obj.original_collision_mask

func _play_day2_transition_cutscene() -> void:
	"""Play transition cutscene when Day2 starts"""
	var cine_cams = get_node_or_null("../Cine_Cams")
	var control = get_node_or_null("../Control")
	var black_screen = control.get_node_or_null("BlackScreen") if control else null

	if not cine_cams or not cine_cams.has_node("AnimationPlayer"):
		return

	var anim_player = cine_cams.get_node("AnimationPlayer")
	if not anim_player.has_animation("Transition_Cutscene"):
		return

	# Disable protagonist camera
	if protagonist:
		var protagonist_camera = protagonist.get_node_or_null("Camera3D")
		if protagonist_camera and protagonist_camera is Camera3D:
			protagonist_camera.current = false

	# Enable Cine_Cams camera
	var cam1 = cine_cams.get_node_or_null("Cam1")
	if cam1 and cam1 is Camera3D:
		cam1.current = true

	# Disable player controls
	if protagonist:
		protagonist.inputs_disabled = true

	# Show cinematic black bars
	_show_cinematic_bars()

	# Play transition cutscene with timelapse (10 seconds)
	anim_player.play("Transition_Cutscene")

	# Start time transition from 1:11 AM to 8 PM (20:00) during cutscene
	_start_time_transition_during_cutscene()

	# Wait 5 seconds then show "Day 2" label
	await get_tree().create_timer(5.0).timeout
	_show_day2_label()

	# Wait for rest of transition (5 more seconds)
	await get_tree().create_timer(5.0).timeout

	# Hide cinematic bars and re-enable crosshair
	_hide_cinematic_bars()

	# Re-enable raycast
	if protagonist:
		var ray_target = protagonist.get_node_or_null("Camera3D/RayTarget")
		if ray_target:
			ray_target.enabled = true

	# Fade to black screen
	if black_screen:
		black_screen.visible = true
		var tween = create_tween()
		tween.tween_property(black_screen, "color:a", 1.0, 1.0)
		await tween.finished

		# Show Evening label after blackscreen fades in
		_show_evening_label()

		# Wait 2 seconds after Evening label fades out
		await get_tree().create_timer(2.0).timeout

		# Fade out black screen
		tween = create_tween()
		tween.tween_property(black_screen, "color:a", 0.0, 1.0)
		await tween.finished
		black_screen.visible = false

		# Re-enable protagonist camera
		if protagonist:
			var protagonist_camera = protagonist.get_node_or_null("Camera3D")
			if protagonist_camera and protagonist_camera is Camera3D:
				protagonist_camera.current = true

		# Re-enable player controls
		if protagonist:
			protagonist.inputs_disabled = false
			protagonist.can_grab = true
	else:
		pass

func _start_time_transition_during_cutscene() -> void:
	"""Transition time from 1:11 AM to 4 PM during 10-second cutscene"""
	var sun_moon: Node3D = null

	# Find SunMoonCycle
	sun_moon = get_node_or_null("../SunMoonCycle")
	if not sun_moon:
		sun_moon = get_node_or_null("../EnvironmentCycle/SunMoonCycle")
	if not sun_moon:
		sun_moon = get_tree().root.find_child("SunMoonCycle", true, false)

	if not sun_moon:
		return

	# Start time: 1:11 AM (1.183 in decimal)
	var start_time = 1.183
	# End time: 4 PM (16.0 in 24-hour format)
	var end_time = 16.0

	# Transition duration: 10 seconds
	var duration = 10.0

	# Use tween to smoothly transition time
	var tween = create_tween()
	tween.set_trans(Tween.TRANS_LINEAR)
	tween.set_ease(Tween.EASE_IN_OUT)

	# Tween the time value
	tween.tween_method(func(time_value: float):
		if sun_moon and "current_time" in sun_moon:
			sun_moon.current_time = time_value
		# Also update via set_time if available
		if sun_moon and sun_moon.has_method("set_time"):
			var hours = int(time_value)
			var minutes = int((time_value - hours) * 60)
			sun_moon.set_time(hours, minutes)
	, start_time, end_time, duration)

func _show_cinematic_bars() -> void:
	"""Show cinematic black bars at top and bottom"""
	var control = get_node_or_null("../Control")
	if not control:
		return

	# Create top black bar
	var top_bar = ColorRect.new()
	top_bar.name = "CinematicBarTop"
	top_bar.color = Color.BLACK
	top_bar.anchor_left = 0.0
	top_bar.anchor_top = 0.0
	top_bar.anchor_right = 1.0
	top_bar.anchor_bottom = 0.0
	top_bar.offset_top = 0
	top_bar.offset_bottom = 80
	control.add_child(top_bar)

	# Create bottom black bar
	var bottom_bar = ColorRect.new()
	bottom_bar.name = "CinematicBarBottom"
	bottom_bar.color = Color.BLACK
	bottom_bar.anchor_left = 0.0
	bottom_bar.anchor_top = 1.0
	bottom_bar.anchor_right = 1.0
	bottom_bar.anchor_bottom = 1.0
	bottom_bar.offset_top = -80
	bottom_bar.offset_bottom = 0
	control.add_child(bottom_bar)

func _hide_cinematic_bars() -> void:
	"""Hide cinematic black bars after cutscene"""
	var control = get_node_or_null("../Control")
	if not control:
		return

	var top_bar = control.get_node_or_null("CinematicBarTop")
	var bottom_bar = control.get_node_or_null("CinematicBarBottom")

	if top_bar:
		top_bar.queue_free()
	if bottom_bar:
		bottom_bar.queue_free()

func _show_day2_label() -> void:
	"""Show Day 2 label during transition cutscene"""
	var control = get_node_or_null("../Control")
	if not control:
		return

	var label = Label.new()
	label.name = "Day2Label"
	label.text = "Day 2"
	label.add_theme_font_size_override("font_size", 48)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.modulate = Color.WHITE
	label.anchor_left = 0.5
	label.anchor_top = 0.5
	label.anchor_right = 0.5
	label.anchor_bottom = 0.5
	label.offset_left = -100
	label.offset_top = -30
	label.offset_right = 100
	label.offset_bottom = 30

	control.add_child(label)

	label.modulate.a = 0.0
	var tween = create_tween()
	tween.tween_property(label, "modulate:a", 1.0, 1.0)

	await get_tree().create_timer(2.0).timeout

	tween = create_tween()
	tween.tween_property(label, "modulate:a", 0.0, 1.0)
	await tween.finished

	label.queue_free()

func _show_evening_label() -> void:
	"""Show Evening label after blackscreen fades in"""
	var control = get_node_or_null("../Control")
	if not control:
		return

	var label = Label.new()
	label.name = "EveningLabel"
	label.text = "Evening"
	label.add_theme_font_size_override("font_size", 32)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.modulate = Color.WHITE
	label.anchor_left = 0.5
	label.anchor_top = 0.5
	label.anchor_right = 0.5
	label.anchor_bottom = 0.5
	label.offset_left = -80
	label.offset_top = -20
	label.offset_right = 80
	label.offset_bottom = 20

	control.add_child(label)

	label.modulate.a = 0.0
	var tween = create_tween()
	tween.tween_property(label, "modulate:a", 1.0, 1.0)

	await get_tree().create_timer(2.0).timeout

	tween = create_tween()
	tween.tween_property(label, "modulate:a", 0.0, 1.0)
	await tween.finished

	label.queue_free()

# ============================================
# SAVE/LOAD SYSTEM
# ============================================

func get_save_data() -> Dictionary:
	"""Get save data for Day 2 manager"""
	return {
		"current_task_index": current_task_index,
		"day2_initialized": true
	}

func load_save_data(data: Dictionary) -> void:
	"""Load save data for Day 2 manager"""
	if data.has("current_task_index"):
		current_task_index = data["current_task_index"]

	# Update task display if available
	if task_label:
		if current_task_index < tasks.size():
			task_label.text = tasks[current_task_index]["description"]
		else:
			task_label.text = "Day 2 Complete"
		task_label.visible = true

# Task Check Functions
func _check_day2_start() -> bool:
	return true

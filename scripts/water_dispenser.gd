extends Node3D

## Water Dispenser Interaction Script
## Handles interaction for water dispenser after sleep paralysis
## Works with GrabbableObject's interaction mode

# Preload Cade scene
const CADE_SCENE = preload("res://scenes/cade.tscn")

# References
var water_dispenser: GrabbableObject = null
var cine_cams: Node = null
var protagonist: CharacterBody3D = null
var creepy_cade: Node3D = null  # Spawned creepy Cade instance
var scary_audio: AudioStreamPlayer3D = null  # Scary audio during cutscene
var creepy_fig: Node3D = null  # CreepyFig child node

func _ready():
	# Get the parent GrabbableObject (water dispenser)
	water_dispenser = get_parent() as GrabbableObject
	if not water_dispenser:
		push_error("Water dispenser script must be attached to a GrabbableObject!")
		return

	# Get global references
	cine_cams = owner.get_node_or_null("Cine_Cams")
	protagonist = owner.get_node_or_null("Protagonist")

	# Find CreepyFig and Scary audio as children of water dispenser
	creepy_fig = water_dispenser.get_node_or_null("CreepyFig") as Node3D
	scary_audio = water_dispenser.get_node_or_null("Scary") as AudioStreamPlayer3D

	# Hide CreepyFig at start
	if creepy_fig:
		creepy_fig.visible = false

func enable_interaction():
	"""Called after sleep paralysis to enable 'E to Drink' interaction"""
	if not water_dispenser:
		return

	# Enable interaction mode on the GrabbableObject
	water_dispenser.enable_interaction_mode(Callable(self, "_on_drink_interaction"))

func disable_interaction():
	"""Disable interaction mode"""
	if not water_dispenser:
		return

	water_dispenser.disable_interaction_mode()

func _on_drink_interaction():
	"""Called when player presses E to drink"""

	# Disable interaction to prevent multiple triggers
	disable_interaction()

	# Play PostSleepParalysis_Cutscene from cine_cams
	if not cine_cams or not cine_cams.has_node("AnimationPlayer"):
		return

	var anim_player = cine_cams.get_node("AnimationPlayer")
	if not anim_player.has_animation("PostSleepParalysis_Cutscene"):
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
		# Disable raycast to hide interactive labels
		var ray_target = protagonist.get_node_or_null("Camera3D/RayTarget")
		if ray_target:
			ray_target.enabled = false
		# Set player to CrouchIdle animation during cutscene
		var player_anim = protagonist.get_node_or_null("AnimationPlayer")
		if player_anim and player_anim.has_animation("CrouchIdle"):
			player_anim.play("CrouchIdle")

	# Disable crosshair
	_disable_crosshair()

	# Show cinematic black bars
	_show_cinematic_bars()

	# Play scary audio immediately
	if scary_audio:
		scary_audio.play()

	# Play cutscene first
	anim_player.play("PostSleepParalysis_Cutscene")

	# Wait a moment for cutscene to start, then show CreepyFig
	await get_tree().create_timer(0.5).timeout

	# Fade in CreepyFig
	if creepy_fig:
		_fade_in_creepy_fig()

	# Wait for cutscene to finish
	await anim_player.animation_finished

	# Stop scary audio when cutscene ends
	if scary_audio and scary_audio.playing:
		scary_audio.stop()

	# Fade out CreepyFig
	if creepy_fig:
		_fade_out_creepy_fig()

	# Fade to black screen
	var black_screen = owner.get_node_or_null("Control/BlackScreen")
	if black_screen:
		# Fade in black screen
		black_screen.visible = true
		var tween = create_tween()
		tween.tween_property(black_screen, "color:a", 1.0, 1.0)  # Fade to black over 1 second
		await tween.finished

		# Keep black screen for 2 seconds
		await get_tree().create_timer(2.0).timeout

		# Switch to Day2 scene immediately while black screen is visible
		# Use call_deferred to ensure scene change happens after all pending operations
		call_deferred("_change_to_day2_scene")
	else:
		push_error("WaterDispenser: BlackScreen not found, cannot transition to Day2")
		# Fallback: try to change scene anyway
		call_deferred("_change_to_day2_scene")

func _show_day2_label() -> void:
	"""Show Day 2 label during transition cutscene (5 seconds after start)"""
	var control = owner.get_node_or_null("Control")
	if not control:
		return

	# Create label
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

	# Fade in label
	label.modulate.a = 0.0
	var tween = create_tween()
	tween.tween_property(label, "modulate:a", 1.0, 1.0)

	# Hold for 2 seconds
	await get_tree().create_timer(2.0).timeout

	# Fade out label
	tween = create_tween()
	tween.tween_property(label, "modulate:a", 0.0, 1.0)
	await tween.finished

	label.queue_free()

func _show_evening_label() -> void:
	"""Show Evening label after blackscreen fades in"""
	var control = owner.get_node_or_null("Control")
	if not control:
		return

	# Create label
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

	# Fade in label
	label.modulate.a = 0.0
	var tween = create_tween()
	tween.tween_property(label, "modulate:a", 1.0, 1.0)

	# Hold for 2 seconds
	await get_tree().create_timer(2.0).timeout

	# Fade out label
	tween = create_tween()
	tween.tween_property(label, "modulate:a", 0.0, 1.0)
	await tween.finished

	label.queue_free()

func _disable_crosshair() -> void:
	"""Disable crosshair during cutscene"""
	var crosshair = owner.get_node_or_null("Control/Crosshair")
	if crosshair:
		crosshair.visible = false

func _enable_crosshair() -> void:
	"""Re-enable crosshair after cutscene"""
	var crosshair = owner.get_node_or_null("Control/Crosshair")
	if crosshair:
		crosshair.visible = true

func _show_cinematic_bars() -> void:
	"""Show cinematic black bars at top and bottom"""
	var control = owner.get_node_or_null("Control")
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
	top_bar.offset_bottom = 80  # 80 pixels height
	control.add_child(top_bar)

	# Create bottom black bar
	var bottom_bar = ColorRect.new()
	bottom_bar.name = "CinematicBarBottom"
	bottom_bar.color = Color.BLACK
	bottom_bar.anchor_left = 0.0
	bottom_bar.anchor_top = 1.0
	bottom_bar.anchor_right = 1.0
	bottom_bar.anchor_bottom = 1.0
	bottom_bar.offset_top = -80  # 80 pixels height from bottom
	bottom_bar.offset_bottom = 0
	control.add_child(bottom_bar)

func _hide_cinematic_bars() -> void:
	"""Hide cinematic black bars after cutscene"""
	var control = owner.get_node_or_null("Control")
	if not control:
		return

	var top_bar = control.get_node_or_null("CinematicBarTop")
	var bottom_bar = control.get_node_or_null("CinematicBarBottom")

	if top_bar:
		top_bar.queue_free()
	if bottom_bar:
		bottom_bar.queue_free()

func _fade_in_creepy_fig() -> void:
	"""Show CreepyFig"""
	if not creepy_fig:
		return
	creepy_fig.visible = true

func _fade_out_creepy_fig() -> void:
	"""Hide CreepyFig"""
	if not creepy_fig:
		return
	creepy_fig.visible = false

func _spawn_creepy_cade() -> void:
	"""Spawn Cade with black texture and fume shader at a fixed position"""
	# Spawn at a fixed position in front of the water dispenser
	var spawn_position = global_position + Vector3(2.0, 0.0, 0.0)  # 2 units in front
	var spawn_rotation = Vector3(0, PI, 0)  # Face the player

	# Instance Cade
	creepy_cade = CADE_SCENE.instantiate()
	if not creepy_cade:
		return

	# Add to scene
	get_tree().current_scene.add_child(creepy_cade)

	# Position at spawn point
	creepy_cade.global_position = spawn_position
	creepy_cade.global_rotation = spawn_rotation

	# Apply black fumes shader to all mesh instances
	_apply_black_fumes_shader(creepy_cade)

	# Add fume particles
	_add_fume_particles(creepy_cade)

func _apply_black_fumes_shader(node: Node) -> void:
	"""Recursively apply black fumes shader to all MeshInstance3D nodes"""
	if node is MeshInstance3D:
		var mesh_instance = node as MeshInstance3D
		var mesh = mesh_instance.mesh
		if mesh:
			# Create shader material
			var shader = load("res://shaders/black_fumes.gdshader")
			if shader:
				var shader_material = ShaderMaterial.new()
				shader_material.shader = shader

				# Set shader parameters
				shader_material.set_shader_parameter("base_color", Color(0.0, 0.0, 0.0, 1.0))
				shader_material.set_shader_parameter("fume_intensity", 1.2)
				shader_material.set_shader_parameter("fume_speed", 1.5)
				shader_material.set_shader_parameter("fume_scale", 3.0)
				shader_material.set_shader_parameter("fume_height", 0.6)
				shader_material.set_shader_parameter("emission_strength", 0.4)

				# Apply to all surfaces
				for i in range(mesh.get_surface_count()):
					mesh_instance.set_surface_override_material(i, shader_material)

	# Recursively process children
	for child in node.get_children():
		_apply_black_fumes_shader(child)

func _add_fume_particles(target: Node3D) -> void:
	"""Add GPUParticles3D for black fume effect around the character"""
	var particles = GPUParticles3D.new()
	particles.name = "BlackFumeParticles"

	# Basic particle settings
	particles.amount = 50
	particles.lifetime = 2.0
	particles.explosiveness = 0.0
	particles.randomness = 0.5
	particles.fixed_fps = 30

	# Create particle material
	var particle_material = ParticleProcessMaterial.new()
	particle_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	particle_material.emission_sphere_radius = 0.8

	# Direction and velocity
	particle_material.direction = Vector3(0, 1, 0)
	particle_material.spread = 30.0
	particle_material.initial_velocity_min = 0.3
	particle_material.initial_velocity_max = 0.8

	# Gravity (negative for rising)
	particle_material.gravity = Vector3(0, -0.5, 0)

	# Scale
	particle_material.scale_min = 0.1
	particle_material.scale_max = 0.25

	# Color (black with fade)
	var gradient = Gradient.new()
	gradient.set_color(0, Color(0.0, 0.0, 0.0, 0.8))
	gradient.add_point(0.5, Color(0.05, 0.0, 0.08, 0.5))
	gradient.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	var gradient_texture = GradientTexture1D.new()
	gradient_texture.gradient = gradient
	particle_material.color_ramp = gradient_texture

	particles.process_material = particle_material

	# Create mesh for particles (small spheres)
	var sphere_mesh = SphereMesh.new()
	sphere_mesh.radius = 0.1
	sphere_mesh.height = 0.2
	sphere_mesh.radial_segments = 8
	sphere_mesh.rings = 4

	# Black material for particles
	var black_material = StandardMaterial3D.new()
	black_material.albedo_color = Color(0.0, 0.0, 0.0, 1.0)
	black_material.emission_enabled = true
	black_material.emission = Color(0.02, 0.0, 0.05)
	black_material.emission_energy_multiplier = 0.5
	black_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sphere_mesh.material = black_material

	particles.draw_pass_1 = sphere_mesh

	# Position particles at character center
	particles.position = Vector3(0, 1.0, 0)  # Roughly at torso height

	# Add to creepy Cade
	target.add_child(particles)
	particles.emitting = true

func _play_scary_audio() -> void:
	"""Play scary audio during PostSleepParalysis cutscene"""
	if scary_audio and scary_audio is AudioStreamPlayer3D:
		scary_audio.play()

func _stop_scary_audio() -> void:
	"""Stop scary audio when cutscene ends"""
	if scary_audio and scary_audio.playing:
		scary_audio.stop()
	scary_audio = null

# ============================================
# TIME TRANSITION
# ============================================

func _start_time_transition_during_cutscene() -> void:
	"""Transition time from 1:11 AM to 8 AM during 10-second cutscene"""
	var sun_moon: Node3D = null

	# Find SunMoonCycle
	sun_moon = owner.get_node_or_null("SunMoonCycle")
	if not sun_moon:
		sun_moon = owner.get_node_or_null("EnvironmentCycle/SunMoonCycle")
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

# ============================================
func _change_to_day2_scene() -> void:
	"""Safely change to Day2 scene"""
	print("WaterDispenser: Changing to Day2 scene...")
	var error = get_tree().change_scene_to_file("res://scenes/Day2.tscn")
	if error != OK:
		push_error("WaterDispenser: Failed to change to Day2 scene. Error code: %d" % error)

# SAVE/LOAD SYSTEM
# ============================================

func get_save_data() -> Dictionary:
	"""Get save data for water dispenser state"""
	var data = {
		"is_interaction_enabled": water_dispenser.is_in_interaction_mode if water_dispenser else false,
		"creepy_fig_visible": creepy_fig.visible if creepy_fig else false
	}
	return data

func load_save_data(data: Dictionary) -> void:
	"""Load save data for water dispenser state"""
	# Restore interaction mode
	if data.has("is_interaction_enabled") and data["is_interaction_enabled"]:
		enable_interaction()

	# Restore CreepyFig visibility
	if creepy_fig and data.has("creepy_fig_visible"):
		creepy_fig.visible = data["creepy_fig_visible"]

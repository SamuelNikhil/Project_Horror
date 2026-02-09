extends Node3D

# Node path to the goat scene (node-dependent)
@export var goat_scene_path: NodePath

# Individual intervals between goat spawns (in seconds)
@export var spawn_intervals: Array[float] = []

# Position nodes for each goat spawn
@export var spawn_positions: Array[NodePath] = []

# Number of goats to spawn
@export var goat_count: int = 3

# Default interval if individual interval is not set
@export var default_interval: float = 3.0

# Initial delay before first spawn (in seconds)
@export var initial_spawn_delay: float = 0.0

# Node path to the goat sound (relative to goat scene)
@export var goat_sound_path: NodePath = "GoatSound"

# Node path to the Effects2 audio player for jumpscare sound
@export var jumpscare_sound_path: NodePath

# Node path to the protagonist node
@export var protagonist_path: NodePath = "../../protagonist"

# Node path to the black screen ColorRect
@export var black_screen_path: NodePath = "../../Control/BlackScreen"

# Node path to the sleep paralysis manager
@export var sleep_paralysis_manager_path: NodePath = ".."

# Node path to the sleep system
@export var sleep_system_path: NodePath = "../../Bed"

var current_goat_index: int = 0
var current_position_index: int = 0
var is_spawning: bool = false
var spawned_goats: Array[Node3D] = []

signal goat_spawn_sequence_started
signal goat_spawn_sequence_completed
signal goat_spawned(index: int, goat: Node3D)

func _ready() -> void:
	pass

func start_goat_spawn_sequence() -> void:
	"""Start spawning goats in sequence"""
	if goat_scene_path.is_empty():
		return

	if spawn_positions.is_empty():
		return

	is_spawning = true
	current_goat_index = 0
	current_position_index = 0
	goat_spawn_sequence_started.emit()

	# Wait for initial delay before first spawn
	if initial_spawn_delay > 0:
		await get_tree().create_timer(initial_spawn_delay).timeout

	_spawn_current_goat()

func stop_goat_spawn_sequence() -> void:
	"""Stop spawning and despawn all goats"""
	is_spawning = false
	current_goat_index = 0
	current_position_index = 0
	_despawn_all_goats()

func _spawn_current_goat() -> void:
	"""Spawn the current goat in the sequence"""
	if not is_spawning or current_goat_index >= goat_count:
		if current_goat_index >= goat_count:
			_on_sequence_complete()
		return

	# Get the goat scene from node path
	var goat_scene = get_node_or_null(goat_scene_path) as Node3D
	if not goat_scene:
		_next_goat()
		return

	# Get spawn position (cycle through positions)
	var spawn_position = _get_spawn_position(current_position_index)
	var spawn_rotation = _get_spawn_rotation(current_position_index)

	# Duplicate the goat scene
	var goat = goat_scene.duplicate() as Node3D
	if not goat:
		_next_goat()
		return

	# Add to scene tree first (as child of GoatSpawns)
	add_child(goat)

	# Now set position and rotation (safe after adding to tree)
	goat.global_position = spawn_position
	goat.global_rotation = spawn_rotation

	# Make goat visible immediately
	goat.visible = true

	# Track spawned goat
	spawned_goats.append(goat)
	goat_spawned.emit(current_goat_index, goat)

	# Check if this is the final goat
	var is_final_goat = (current_goat_index == goat_count - 1)

	# Play goat sound
	var goat_sound = null

	# Try to find the sound by path first
	if not goat_sound_path.is_empty():
		goat_sound = goat.get_node_or_null(goat_sound_path) as AudioStreamPlayer3D

	# If not found by path, try to find it by searching children
	if not goat_sound:
		for child in goat.get_children():
			if child is AudioStreamPlayer3D:
				goat_sound = child as AudioStreamPlayer3D
				break

	if goat_sound:
		# Add reverb effect to the goat sound
		var reverb = AudioEffectReverb.new()
		reverb.wet = 0.5  # Mix of dry/wet signal (0.0 = dry, 1.0 = fully wet)
		reverb.room_size = 0.8  # Large room size for more echo
		reverb.damping = 0.5  # High frequency damping
		reverb.spread = 1.0  # Stereo spread
		reverb.predelay_msec = 50  # 50ms predelay
		reverb.predelay_feedback = 0.5

		# Create a temporary bus for this goat's sound
		var bus_name = "Goat_" + str(goat.get_instance_id())
		AudioServer.add_bus(AudioServer.bus_count)
		var bus_index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus_index, bus_name)
		AudioServer.add_bus_effect(bus_index, reverb)

		# Route the goat sound to this bus
		goat_sound.bus = bus_name

		# Play the sound with reverb
		goat_sound.play()

		# Clean up the bus after a delay (don't await, let it play in background)
		_cleanup_bus_after_delay(bus_index, goat_sound.stream.get_length() + 2.0)

	# If this is the final goat, trigger jumpscare
	if is_final_goat:
		_trigger_jumpscare()

	# Wait 5 seconds while visible
	await get_tree().create_timer(5.0).timeout

	# Despawn the goat
	if goat and is_instance_valid(goat):
		goat.queue_free()
		spawned_goats.erase(goat)

	# If this was the final goat, finish the jumpscare sequence
	if is_final_goat:
		_finish_jumpscare_sequence()
		return

	# Move to next position for next spawn
	current_position_index = (current_position_index + 1) % spawn_positions.size()

	# Wait for interval before next spawn
	var interval = default_interval
	if current_goat_index < spawn_intervals.size():
		interval = spawn_intervals[current_goat_index]

	await get_tree().create_timer(interval).timeout
	_next_goat()

func _trigger_jumpscare() -> void:
	"""Trigger the jumpscare animation and sound with full sequence"""
	# Get required nodes
	var protagonist = get_node_or_null(protagonist_path)
	var black_screen = get_node_or_null(black_screen_path) as ColorRect
	var sleep_paralysis_manager = get_node_or_null(sleep_paralysis_manager_path)
	var sleep_system = get_node_or_null(sleep_system_path)

	# Quick eye blink effect (black screen flash)
	if black_screen:
		black_screen.visible = true
		black_screen.color = Color(0, 0, 0, 1)
		await get_tree().create_timer(0.1).timeout
		black_screen.color = Color(0, 0, 0, 0)
		black_screen.visible = false

	# Play jumpscare sound if configured
	if not jumpscare_sound_path.is_empty():
		var jumpscare_sound = get_node_or_null(jumpscare_sound_path) as AudioStreamPlayer3D
		if jumpscare_sound:
			jumpscare_sound.play()

	# Play jumpscare animation from Protagonist's PlayerCam
	var anim_player: AnimationPlayer = null
	if protagonist:
		anim_player = protagonist.get_node_or_null("PlayerCam") as AnimationPlayer
		if anim_player:
			anim_player.play("sleep_jumpscare")

	# Wait for animation to finish (1 second) then freeze for 2 seconds
	await get_tree().create_timer(1.0).timeout

	# Freeze at final position for 2 seconds
	if anim_player:
		anim_player.pause()
	await get_tree().create_timer(2.0).timeout

	# Show black screen immediately
	if black_screen:
		black_screen.visible = true
		black_screen.color = Color(0, 0, 0, 1)

	# Wait for goat to despawn (handled by main spawn function)
	# The black screen will fade out after goat despawns

	# Store reference for fade out after despawn
	_pending_black_screen = black_screen
	_pending_protagonist = protagonist
	_pending_sleep_manager = sleep_paralysis_manager
	_pending_anim_player = anim_player
	_pending_sleep_system = sleep_system

var _pending_black_screen: ColorRect = null
var _pending_protagonist: Node = null
var _pending_sleep_manager: Node = null
var _pending_anim_player: AnimationPlayer = null
var _pending_sleep_system: Node = null

func _finish_jumpscare_sequence() -> void:
	"""Called after final goat despawns to complete the jumpscare sequence"""
	# Fade out black screen
	if _pending_black_screen:
		var tween = create_tween()
		tween.tween_property(_pending_black_screen, "color:a", 0.0, 1.0)
		await tween.finished
		_pending_black_screen.visible = false

	# Reset animation player
	if _pending_anim_player:
		_pending_anim_player.stop()

	# Re-enable wake-up interactions after sleep paralysis completes
	if _pending_sleep_system:
		_pending_sleep_system.disable_wake_up = false

	# Emit completion signal so manager knows sequence is done
	goat_spawn_sequence_completed.emit()

	# Clear references
	_pending_black_screen = null
	_pending_protagonist = null
	_pending_sleep_manager = null
	_pending_anim_player = null
	_pending_sleep_system = null

func _create_eye_blink_effect() -> void:
	"""Create a quick eye blink effect"""
	# Now handled in _trigger_jumpscare
	pass

func _cleanup_bus_after_delay(bus_index: int, delay: float) -> void:
	"""Clean up audio bus after specified delay"""
	await get_tree().create_timer(delay).timeout
	if AudioServer.get_bus_count() > bus_index:
		AudioServer.remove_bus(bus_index)

func _get_spawn_position(index: int) -> Vector3:
	"""Get the spawn position for the current goat"""
	if index < spawn_positions.size() and not spawn_positions[index].is_empty():
		var position_node = get_node_or_null(spawn_positions[index])
		if position_node and position_node.is_inside_tree():
			return position_node.global_position

	# Use default position (current position of GoatSpawns)
	if is_inside_tree():
		return global_position
	return Vector3.ZERO

func _get_spawn_rotation(index: int) -> Vector3:
	"""Get the spawn rotation for the current goat"""
	if index < spawn_positions.size() and not spawn_positions[index].is_empty():
		var position_node = get_node_or_null(spawn_positions[index])
		if position_node and position_node.is_inside_tree():
			return position_node.global_rotation

	# Use default rotation (current rotation of GoatSpawns)
	if is_inside_tree():
		return global_rotation
	return Vector3.ZERO

func _next_goat() -> void:
	"""Move to the next goat in the sequence"""
	current_goat_index += 1

	if current_goat_index >= goat_count:
		_on_sequence_complete()
	else:
		_spawn_current_goat()

func _on_sequence_complete() -> void:
	"""Called when all goats have been spawned"""
	is_spawning = false
	goat_spawn_sequence_completed.emit()

func _despawn_all_goats() -> void:
	"""Remove all spawned goats from the scene"""
	for goat in spawned_goats:
		if goat and is_instance_valid(goat):
			goat.queue_free()
	spawned_goats.clear()

func despawn_goat(goat: Node3D) -> void:
	"""Remove a specific goat"""
	if goat in spawned_goats:
		spawned_goats.erase(goat)
		if is_instance_valid(goat):
			goat.queue_free()

func clear_sequence() -> void:
	"""Clear all goats from the sequence"""
	stop_goat_spawn_sequence()
	spawn_intervals.clear()

func get_spawned_goats() -> Array[Node3D]:
	"""Get array of all currently spawned goats"""
	return spawned_goats.duplicate()

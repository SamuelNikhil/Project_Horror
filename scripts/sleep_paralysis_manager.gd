extends Node

# Sleep Paralysis Horror System
# Manages ambient sounds and jumpscares during sleep paralysis

@onready var protagonist: CharacterBody3D = get_tree().root.get_node_or_null("GameScene/Protagonist")
@onready var cine_cams = get_tree().root.get_node_or_null("GameScene/Cine_Cams")

# Audio players (3D spatial)
@onready var ambient_audio: AudioStreamPlayer3D = $AmbientAudio
@onready var jumpscare_audio: AudioStreamPlayer3D = $JumpscareAudio
@onready var heartbeat_audio: AudioStreamPlayer3D = $HeartbeatAudio

# Visual Elements
@onready var sleep_paralysis_canvas: CanvasLayer = $SleepParalysisCanvas
@onready var sleep_paralysis_overlay: ColorRect = $SleepParalysisCanvas/SleepParalysisOverlay
@onready var creepy_figure: Node3D = $CreepyFigure2

# Shader and Effects
var sleep_paralysis_material: ShaderMaterial
var vignette_timer: Timer
var jumpscare_timer: Timer
var ambient_timer: Timer
var creepy_figure_timer: Timer  # Dedicated timer for automatic CreepyFigure spawning

# State
var is_active: bool = false
var start_time: float = 0.0  # Game time in seconds when paralysis started
var current_intensity: float = 0.0  # 0.0 to 1.0
var forced_end_timer: Timer  # Failsafe timer to guarantee sleep paralysis ends

# Sound cooldown system to prevent spamming
var last_sound_time: float = 0.0
var sound_cooldown: float = 2.0  # Minimum 2 seconds between ambient sounds (FIXED from 10.0)
var recently_played_sounds: Dictionary = {}  # Track when each sound was last played

# JumpscareAudio flag system
var jumpscare_audio_last_played: float = 0.0
var jumpscare_audio_cooldown: float = 5.0  # 5 seconds between jumpscare audio
var jumpscare_audio_flagged: bool = false

# Continuous ambient audio system
var continuous_ambient_playing: bool = false

# Goat spawn system for sleep paralysis finale
@onready var goat_spawn_pos2: Node3D = get_tree().root.get_node_or_null("GameScene/Goat Positions/Pos2")  # Corrected path to Pos2 under Goat Positions
@onready var goat_despawn_pos2: Node3D = get_tree().root.get_node_or_null("GameScene/Goat Despawn Points/DePos2")  # Corrected path to DePos2 under Goat Despawn Points
@onready var goat: Node3D = get_tree().root.get_node_or_null("GameScene/goat")  # Goat model (fixed case)
@onready var door_trigger: Node3D = get_tree().root.get_node_or_null("GameScene/DoorTrigger")  # DoorTrigger for opening door
@onready var jumpscare_farmer: Node3D = get_tree().root.get_node_or_null("GameScene/Goat Despawn Points/JumpscareFarmer")  # Farmer for footstep sounds
@onready var creepy_figure_pos: Node3D = $CreepyFigurePos  # Creepy figure spawn position
@onready var creepy_figure_pos2: Node3D = $CreepyFigurePos2  # Second creepy figure spawn position
var goat_spawned: bool = false
var goat_charging: bool = false
var goat_charge_speed: float = 8.0
var door_opened_for_goat: bool = false
var goat_spawn_timer: Timer  # Timer for 10-second delay after door opens
var jumpscare_trigger_timer: Timer  # SEPARATE timer for triggering jumpscare
var goat_reverb_bus: int = -1  # Temporary audio bus for goat reverb effect
var farmer_footstep_timer: Timer  # Timer for farmer footstep sounds and movement
var farmer_sequence_played: bool = false  # Flag to prevent footstep sequence from playing again

# CreepyFigure dual spawn system
var creepy_figure_timer2: Timer  # Timer for second CreepyFigure spawn (50s after first)
var creepy_figure_scene1_completed: bool = false  # Track first scene completion
var creepy_figure_scene2_completed: bool = false  # Track second scene completion
var creepy_figure_pos1_used: bool = false  # Prevent respawning at CreepyFigurePos
var creepy_figure_pos2_used: bool = false  # Prevent respawning at CreepyFigurePos2
var final_sequence_timer: Timer  # 30-second timer after both scenes complete
var is_ending: bool = false  # Flag to prevent new jumpscares during shutdown

# Jumpscare types
enum JumpscareType {
	VISUAL_SHADOW,
	AUDIO_SCREAM,
	AUDIO_WHISPER,
	SCREEN_SHAKE,
	CHROMATIC_SPIKE
}

func _ready():
	# Create timers
	vignette_timer = Timer.new()
	vignette_timer.one_shot = false
	vignette_timer.wait_time = 0.1
	vignette_timer.timeout.connect(_update_vignette)
	add_child(vignette_timer)

	jumpscare_timer = Timer.new()
	jumpscare_timer.one_shot = true
	jumpscare_timer.timeout.connect(_trigger_random_jumpscare)
	add_child(jumpscare_timer)

	ambient_timer = Timer.new()
	ambient_timer.one_shot = false
	ambient_timer.wait_time = 1.0
	ambient_timer.timeout.connect(_update_ambient_sounds)
	add_child(ambient_timer)

	# Create forced end timer as failsafe
	forced_end_timer = Timer.new()
	forced_end_timer.one_shot = true
	forced_end_timer.wait_time = 180.0  # 3 minutes guaranteed end (INCREASED from 120.0)
	forced_end_timer.timeout.connect(_forced_end_sleep_paralysis)
	add_child(forced_end_timer)

	# Create dedicated timer for automatic CreepyFigure spawning
	creepy_figure_timer = Timer.new()
	creepy_figure_timer.one_shot = true
	creepy_figure_timer.wait_time = 30.0  # Spawn at 30 seconds into sleep paralysis
	creepy_figure_timer.timeout.connect(_spawn_creepy_figure_automatically)
	add_child(creepy_figure_timer)

	# Create second timer for CreepyFigurePos2 (60 seconds from start)
	creepy_figure_timer2 = Timer.new()
	creepy_figure_timer2.one_shot = true
	creepy_figure_timer2.wait_time = 60.0  # Spawn at 60 seconds from start
	creepy_figure_timer2.timeout.connect(_spawn_creepy_figure_pos2)
	add_child(creepy_figure_timer2)

	# Create final sequence timer for 30-second wait after both scenes complete
	final_sequence_timer = Timer.new()
	final_sequence_timer.one_shot = true
	final_sequence_timer.wait_time = 30.0  # 30 seconds of tension with jumpscare audio
	final_sequence_timer.timeout.connect(_start_final_goat_sequence)
	add_child(final_sequence_timer)

	# Create goat spawn timer for 10-second delay after door opens
	goat_spawn_timer = Timer.new()
	goat_spawn_timer.one_shot = true
	goat_spawn_timer.wait_time = 10.0  # 10 seconds of silence after door opens
	goat_spawn_timer.timeout.connect(_spawn_goat_after_door)
	add_child(goat_spawn_timer)

	# Create SEPARATE jumpscare timer for triggering jumpscare independently
	jumpscare_trigger_timer = Timer.new()
	jumpscare_trigger_timer.one_shot = true
	jumpscare_trigger_timer.wait_time = 3.0  # 3 seconds for jumpscare timing
	jumpscare_trigger_timer.timeout.connect(_trigger_jumpscare_timer_callback)
	add_child(jumpscare_trigger_timer)
	print("Created separate jumpscare timer")

	# Setup sleep paralysis shader
	if sleep_paralysis_overlay:
		sleep_paralysis_material = ShaderMaterial.new()
		sleep_paralysis_material.shader = load("res://scripts/dream_shader.gdshader")
		sleep_paralysis_overlay.material = sleep_paralysis_material

	# Hide elements initially
	if sleep_paralysis_canvas:
		sleep_paralysis_canvas.visible = false
	if creepy_figure:
		creepy_figure.visible = false

	# DEBUG: Check all node references
	print("\n=== SLEEP PARALYSIS NODE CHECK ===")
	print("✓ protagonist:", protagonist != null)
	print("✓ cine_cams:", cine_cams != null)
	print("✓ sleep_paralysis_canvas:", sleep_paralysis_canvas != null)
	print("✓ creepy_figure:", creepy_figure != null)
	print("✓ goat_spawn_pos2:", goat_spawn_pos2 != null)
	print("✓ goat_despawn_pos2:", goat_despawn_pos2 != null)
	print("✓ goat:", goat != null)
	print("✓ door_trigger:", door_trigger != null)
	print("✓ creepy_figure_pos:", creepy_figure_pos != null)

	# DETAILED GOAT DEBUG
	print("\n--- GOAT SYSTEM DEBUG ---")
	if goat_spawn_pos2:
		print("🐐 goat_spawn_pos2 FOUND at:", goat_spawn_pos2.global_position, "Path: GameScene/Goat Positions/Pos2")
	else:
		print("❌ goat_spawn_pos2 NOT FOUND - Expected path: GameScene/Goat Positions/Pos2")

	if goat_despawn_pos2:
		print("🐐 goat_despawn_pos2 FOUND at:", goat_despawn_pos2.global_position, "Path: GameScene/Goat Despawn Points/DePos2")
	else:
		print("❌ goat_despawn_pos2 NOT FOUND - Expected path: GameScene/Goat Despawn Points/DePos2")

	if goat:
		print("🐐 goat FOUND - Model ready for spawning")
		print("🐐 goat current position:", goat.global_position, "visible:", goat.visible)
	else:
		print("❌ goat NOT FOUND - Expected path: GameScene/goat")

	if door_trigger:
		print("🚪 door_trigger FOUND - Door opening system ready")
	else:
		print("❌ door_trigger NOT FOUND - Expected path: GameScene/DoorTrigger")
	print("--- END GOAT DEBUG ---\n")

	print("==================================\n")

# Removed _process function - no longer needed for camera-facing checks

func start_sleep_paralysis():
	if is_active:
		return

	is_active = true
	is_ending = false  # Reset ending flag for new session
	start_time = Time.get_ticks_msec() / 1000.0  # Convert to seconds
	current_intensity = 0.0

	print("Starting sleep paralysis horror sequence")

	# Show overlay
	if sleep_paralysis_canvas:
		sleep_paralysis_canvas.visible = true

	# Start ambient systems
	vignette_timer.start()
	ambient_timer.start()

	# Start continuous ambient audio
	_start_continuous_ambient_audio()

	# Start automatic CreepyFigure timers
	creepy_figure_timer.start()
	creepy_figure_timer2.start()
	print("Started CreepyFigure timers - First spawn at 30s, Second spawn at 60s")

	# Start forced end timer as failsafe
	forced_end_timer.start()
	print("Started 3-minute forced end timer as failsafe")

	# Start heartbeat (slow at first)
	if heartbeat_audio:
		_position_heartbeat()  # Position near player's chest
		heartbeat_audio.volume_db = -20
		heartbeat_audio.play()

	# Schedule first jumpscare (random 15-35 seconds initially)
	print("Scheduling first jumpscare...")
	_schedule_next_jumpscare()

func end_sleep_paralysis():
	if not is_active:
		return

	is_active = false
	is_ending = true  # Prevent any new jumpscares from being scheduled
	print("Ending sleep paralysis horror sequence")

	# Reset goat state
	goat_spawned = false
	goat_charging = false
	door_opened_for_goat = false  # Reset door state
	if goat:
		goat.visible = false

	# Stop all timers IMMEDIATELY to prevent any new events
	vignette_timer.stop()
	jumpscare_timer.stop()  # CRITICAL: Stop jumpscare timer immediately
	ambient_timer.stop()
	
	# Reset continuous ambient flag
	continuous_ambient_playing = false
	creepy_figure_timer.stop()
	creepy_figure_timer2.stop()
	
	# Reset scene completion flags
	creepy_figure_scene1_completed = false
	creepy_figure_scene2_completed = false
	creepy_figure_pos1_used = false
	creepy_figure_pos2_used = false
	forced_end_timer.stop()
	goat_spawn_timer.stop()  # Stop goat spawn timer too

	# CRITICAL FIX: Also notify CineCams when ending normally
	if cine_cams:
		print("Notifying CineCams to reset sleep_paralysis_active flag (normal end)...")
		if "sleep_paralysis_active" in cine_cams:
			cine_cams.sleep_paralysis_active = false
			print("✅ CineCams.sleep_paralysis_active set to false (normal end)")
		
		# Re-enable player controls through CineCams
		if cine_cams.has_method("_on_sleep_paralysis_end"):
			cine_cams._on_sleep_paralysis_end()
			print("✅ Called CineCams._on_sleep_paralysis_end() (normal end)")

	# IMMEDIATELY STOP ALL AUDIO - no fades, just silence everything
	if heartbeat_audio and heartbeat_audio.playing:
		heartbeat_audio.stop()
		print("💔 Heartbeat audio stopped immediately")
	if ambient_audio and ambient_audio.playing:
		ambient_audio.stop()
		print("🔇 Ambient audio stopped immediately")
	if jumpscare_audio and jumpscare_audio.playing:
		jumpscare_audio.stop()
		print("🎵 Jumpscare audio stopped immediately - no lingering sounds after sleep paralysis!")

	# Stop all timers including final sequence timer
	final_sequence_timer.stop()  # Stop final sequence timer

	# Hide overlay
	if sleep_paralysis_canvas:
		sleep_paralysis_canvas.visible = false

	if creepy_figure:
		creepy_figure.visible = false

	# Clear ending flag after cleanup
	is_ending = false

func _update_vignette():
	if not is_active or not sleep_paralysis_material:
		return

	# Calculate elapsed time and intensity
	var elapsed = _get_elapsed_time()
	var target_intensity = clamp(elapsed / 180.0, 0.0, 1.0)  # Max at 3 minutes (INCREASED from 150.0)

	# Smooth intensity changes
	current_intensity = lerp(current_intensity, target_intensity, 0.02)

	# Update dream shader parameters based on intensity
	# aberration_strength: subtle RGB separation, increases with intensity
	sleep_paralysis_material.set_shader_parameter("aberration_strength", lerp(0.002, 0.008, current_intensity))
	
	# vignette_strength: pulsing vignette effect strength
	sleep_paralysis_material.set_shader_parameter("vignette_strength", lerp(0.1, 0.6, current_intensity))
	
	# vignette_pulse_speed: how fast the vignette pulses
	sleep_paralysis_material.set_shader_parameter("vignette_pulse_speed", lerp(0.5, 2.0, current_intensity))
	
	# freeze_chance: chance of random frame freeze, increases with intensity
	sleep_paralysis_material.set_shader_parameter("freeze_chance", lerp(0.005, 0.05, current_intensity))
	
	# freeze_duration: how long freezes last
	sleep_paralysis_material.set_shader_parameter("freeze_duration", lerp(0.1, 0.4, current_intensity))
	
	# time parameter for animation
	sleep_paralysis_material.set_shader_parameter("time", Time.get_ticks_msec() / 1000.0)

	# Keep heartbeat positioned near player
	_position_heartbeat()

	# Check for final sequence - both scenes completed triggers 30-second timer
	if creepy_figure_scene1_completed and creepy_figure_scene2_completed and final_sequence_timer.is_stopped():
		_check_and_trigger_final_sequence()

	# Update goat behavior if spawned
	if goat_spawned:
		_update_goat_behavior()

func _update_ambient_sounds():
	if not is_active:
		return

	var _elapsed = _get_elapsed_time()

	# Increase heartbeat speed over time and switch sounds
	if heartbeat_audio:
		var base_bpm = 60.0  # Starting BPM
		var max_bpm = 120.0  # Max BPM at end
		var current_bpm = lerp(base_bpm, max_bpm, current_intensity)

		# Switch between normal and fast heartbeat sounds based on intensity
		var new_stream_path = ""
		if current_intensity < 0.6:
			new_stream_path = "res://music/Sounds/heart-beating-sound-effect.ogg"
		else:
			new_stream_path = "res://music/Sounds/heartbeat_fast.ogg"

		# Only change stream if it's different to avoid audio glitches
		if heartbeat_audio.stream != null and heartbeat_audio.stream.resource_path != new_stream_path:
			var new_stream = load(new_stream_path)
			if new_stream:
				heartbeat_audio.stream = new_stream
				print("Switched heartbeat sound to: ", new_stream_path.split("/")[-1])

		# Adjust playback speed (1.0 = normal speed)
		heartbeat_audio.pitch_scale = current_bpm / base_bpm

		# Increase volume over time
		var target_volume = lerp(-20, -5, current_intensity)
		heartbeat_audio.volume_db = lerp(heartbeat_audio.volume_db, target_volume, 0.1)

	# Random ambient sounds with creepy timing
	var base_chance = 0.05 + (current_intensity * 0.15)  # 5% to 20% chance per second
	var random_multiplier = randf_range(0.5, 2.0)  # Add randomness to timing
	var creepy_chance = base_chance * random_multiplier * (1.0 + current_intensity)  # More frequent as intensity increases

	if randf() < creepy_chance:
		_play_random_ambient_sound()


func _schedule_next_jumpscare():
	if not is_active or is_ending:
		print("🔇 Not scheduling jumpscare - system inactive or ending")
		return

	# Random delay: 15-35 seconds at start, 8-20 seconds at peak intensity
	# Add creepy randomization - sometimes much sooner, sometimes much later
	var min_delay = lerp(15.0, 8.0, current_intensity)
	var max_delay = lerp(35.0, 20.0, current_intensity)

	# Creepy factor: 30% chance of much sooner jumpscare for maximum terror
	if randf() < 0.3 * current_intensity:
		min_delay = max(min_delay * 0.3, 3.0)  # Much sooner minimum
		max_delay = max(max_delay * 0.6, 5.0)  # Much sooner maximum

	var delay = randf_range(min_delay, max_delay)

	jumpscare_timer.wait_time = delay
	jumpscare_timer.start()

	print("Next jumpscare scheduled in ", delay, " seconds (intensity: ", current_intensity, ")")

func _trigger_random_jumpscare():
	if not is_active or is_ending:
		print("🔇 Jumpscare triggered but system inactive or ending")
		return

	print("TRIGGERING RANDOM JUMPSCARE - intensity:", current_intensity)

	# Select random jumpscare type (weighted by intensity)
	# NOTE: VISUAL_FIGURE removed - now spawns automatically at specific time
	var jumpscare_weights = {
		JumpscareType.AUDIO_WHISPER: 0.3,
		JumpscareType.SCREEN_SHAKE: 0.25,
		JumpscareType.CHROMATIC_SPIKE: 0.2,
		JumpscareType.VISUAL_SHADOW: 0.15,
		JumpscareType.AUDIO_SCREAM: 0.1
		# VISUAL_FIGURE removed - automatic spawning at 1 minute
	}

	var total_weight = 0.0
	for weight in jumpscare_weights.values():
		total_weight += weight

	var random_value = randf() * total_weight
	var cumulative_weight = 0.0

	var selected_type = JumpscareType.AUDIO_WHISPER  # Default
	for type_key in jumpscare_weights.keys():
		cumulative_weight += jumpscare_weights[type_key]
		if random_value <= cumulative_weight:
			selected_type = type_key
			break

	print("Selected jumpscare type:", selected_type, "random_value:", random_value, "total_weight:", total_weight)

	# Execute jumpscare
	_execute_jumpscare(selected_type)

	# Schedule next one ONLY if system is still active and not ending
	if is_active and not is_ending:
		_schedule_next_jumpscare()

func _execute_jumpscare(type: JumpscareType):
	print("Executing jumpscare type: ", type)

	match type:
		JumpscareType.VISUAL_SHADOW:
			_show_shadow_jumpscare()
		JumpscareType.AUDIO_SCREAM:
			_play_scream_jumpscare()
		JumpscareType.AUDIO_WHISPER:
			_play_whisper_jumpscare()
		JumpscareType.SCREEN_SHAKE:
			_screen_shake_jumpscare()
		JumpscareType.CHROMATIC_SPIKE:
			_chromatic_spike_jumpscare()

# Removed _is_camera_facing_figure function - no longer needed

func _spawn_creepy_figure_pos2():
	"""Spawn CreepyFigure at CreepyFigurePos2 with Peak animation"""
	print("⏰ CREEPYFIGURE TIMER 2 FIRED - 50 seconds after first spawn!")
	
	if not is_active:
		print("Sleep paralysis not active - skipping second CreepyFigure spawn")
		return
	
	if not creepy_figure:
		print("ERROR: CreepyFigure not found - cannot spawn at Pos2")
		return
	
	# Check if this position has already been used
	if creepy_figure_pos2_used:
		print("👻 CreepyFigurePos2 already used this session - skipping")
		return
	
	# Position and rotate figure using CreepyFigurePos2 transform
	var spawn_position: Vector3
	var spawn_rotation: Vector3
	if creepy_figure_pos2:
		creepy_figure.global_transform = creepy_figure_pos2.global_transform
		spawn_position = creepy_figure_pos2.global_position
		spawn_rotation = creepy_figure_pos2.global_rotation_degrees
		print("👻 SECOND SPAWN: Positioning and rotating at CreepyFigurePos2:", spawn_position, "rotation:", spawn_rotation)
	else:
		spawn_position = Vector3(0, 1.5, 5.0)  # Fallback position in front
		creepy_figure.global_position = spawn_position
		print("👻 SECOND SPAWN: CreepyFigurePos2 not found, using fallback position")
	
	# Remove the look_at player code since we want to use the spawn position's rotation
	
	creepy_figure.visible = true
	print("👻 SECOND CREEPYFIGURE SPAWNED at:", spawn_position)
	
	# Mark this position as used
	creepy_figure_pos2_used = true
	
	# Wait 3 seconds then play Peak animation automatically
	print("⏰ Waiting 3 seconds before playing Peak animation...")
	await get_tree().create_timer(3.0).timeout
	
	print("🎭 Playing Peak animation automatically!")
	_trigger_creepy_figure_animation("Peak")

func _trigger_creepy_figure_animation(animation_name: String):
	"""Trigger specific animation on CreepyFigure if player is facing it"""
	if not creepy_figure:
		return
	
	# Check if figure has AnimationPlayer under CreepyFig child
	var animation_player = creepy_figure.get_node_or_null("CreepyFig/AnimationPlayer") as AnimationPlayer
	if not animation_player:
		print("❌ No AnimationPlayer found under CreepyFig child node")
		return
	
	# Check if animation exists
	if not animation_player.has_animation(animation_name):
		print("❌ Animation '", animation_name, "' not found on CreepyFigure")
		return
	
	# Play the animation
	animation_player.play(animation_name)
	print("🎭 Playing CreepyFigure animation:", animation_name)
	
	# Wait for animation to complete
	await animation_player.animation_finished
	
	# HIDE FIGURE IMMEDIATELY AFTER ANIMATION COMPLETES
	if creepy_figure and creepy_figure.visible:
		creepy_figure.visible = false
		print("👻 CreepyFigure hidden immediately after", animation_name, "animation completed!")
	
	if animation_name == "HeadTurn":
		creepy_figure_scene1_completed = true
		print("✅ First CreepyFigure scene completed (HeadTurn)!")
	elif animation_name == "Peak":
		creepy_figure_scene2_completed = true
		print("✅ Second CreepyFigure scene completed (Peak)!")
	
	# Check if both scenes are done
	_check_and_trigger_final_sequence()

func _check_and_trigger_final_sequence():
	"""Check if both CreepyFigure scenes are completed, then start final timer"""
	if creepy_figure_scene1_completed and creepy_figure_scene2_completed:
		if not final_sequence_timer.is_stopped():
			return  # Already started
			
		print("🎯 BOTH CREEPYFIGURE SCENES COMPLETED - STARTING 30-SECOND FINAL TIMER WITH JUMPSCARE AUDIO!")
		
		# Start playing jumpscare audio during the 30-second wait
		_play_final_jumpscare_audio()
		
		final_sequence_timer.start()

func _play_final_jumpscare_audio():
	"""Play intense jumpscare audio during the final 30-second wait"""
	if not jumpscare_audio:
		print("❌ Jumpscare audio node not found")
		return
		
	# Play loud, intense jumpscare audio
	if protagonist:
		var angle = randf() * TAU
		var distance = randf_range(3.0, 8.0)
		var height_offset = randf_range(0.0, 2.0)
		var offset = Vector3(cos(angle) * distance, height_offset, sin(angle) * distance)
		jumpscare_audio.global_position = protagonist.global_position + offset
		
	jumpscare_audio.volume_db = randf_range(-5, 0)  # Very loud
	jumpscare_audio.play()
	print("🎵 PLAYING INTENSE JUMPSCARE AUDIO FOR FINAL 30 SECONDS!")

func _start_final_goat_sequence():
	"""Called after 30-second wait with jumpscare audio - trigger goat sequence"""
	print("🎯 FINAL 30-SECOND WAIT COMPLETE - STARTING GOAT SEQUENCE!")
	_open_door_and_start_timer()

func _spawn_creepy_figure_automatically():
	"""Spawn CreepyFigure at CreepyFigurePos with HeadTurn animation"""
	print("⏰ AUTOMATIC CREEPYFIGURE TIMER FIRED - 1 minute elapsed!")
	
	if not is_active:
		print("Sleep paralysis not active - skipping automatic CreepyFigure spawn")
		return
	
	if not creepy_figure:
		print("ERROR: CreepyFigure not found - cannot spawn automatically")
		return
	
	# Check if this position has already been used
	if creepy_figure_pos1_used:
		print("👻 CreepyFigurePos already used this session - skipping")
		return
	
	# Position and rotate figure using CreepyFigurePos transform
	var spawn_position: Vector3
	var spawn_rotation: Vector3
	if creepy_figure_pos:
		creepy_figure.global_transform = creepy_figure_pos.global_transform
		spawn_position = creepy_figure_pos.global_position
		spawn_rotation = creepy_figure_pos.global_rotation_degrees
		print("👻 FIRST SPAWN: Positioning and rotating at CreepyFigurePos:", spawn_position, "rotation:", spawn_rotation)
	else:
		spawn_position = Vector3(0, 1.5, 0)
		creepy_figure.global_position = spawn_position
		print("👻 FIRST SPAWN: CreepyFigurePos not found, using fallback position")
	
	# Remove the look_at player code since we want to use the spawn position's rotation
	
	creepy_figure.visible = true
	print("👻 FIRST CREEPYFIGURE SPAWNED at:", spawn_position)
	
	# Mark this position as used
	creepy_figure_pos1_used = true
	
	# Wait 3 seconds then play HeadTurn animation automatically
	print("⏰ Waiting 3 seconds before playing HeadTurn animation...")
	await get_tree().create_timer(3.0).timeout
	
	print("🎭 Playing HeadTurn animation automatically!")
	_trigger_creepy_figure_animation("HeadTurn")

func _show_shadow_jumpscare():
	print("Shadow flash jumpscare activated")
	# Quick intense vignette and freeze effect using dream shader
	if sleep_paralysis_material:
		# Temporarily spike vignette strength and freeze chance for shadow-like effect
		var original_vignette = sleep_paralysis_material.get_shader_parameter("vignette_strength")
		var original_freeze = sleep_paralysis_material.get_shader_parameter("freeze_chance")
		sleep_paralysis_material.set_shader_parameter("vignette_strength", 1.0)  # Max vignette
		sleep_paralysis_material.set_shader_parameter("freeze_chance", 0.5)  # High freeze chance
		print("Shadow flash effect: vignette_strength=1.0, freeze_chance=0.5")

		# Reset after 0.5 seconds
		await get_tree().create_timer(0.5).timeout
		sleep_paralysis_material.set_shader_parameter("vignette_strength", original_vignette)
		sleep_paralysis_material.set_shader_parameter("freeze_chance", original_freeze)
		print("Shadow flash jumpscare ended")
	else:
		print("No sleep paralysis material found for shadow flash")

func _play_scream_jumpscare():
	print("Playing scream jumpscare")
	if jumpscare_audio and protagonist:
		# Position scream very close to player for maximum impact
		var angle = randf() * TAU
		var distance = randf_range(1.0, 3.0)  # Closer (was 3.0-8.0)
		var height_offset = randf_range(0.0, 1.5) # Near head level
		var offset = Vector3(cos(angle) * distance, height_offset, sin(angle) * distance)
		jumpscare_audio.global_position = protagonist.global_position + offset

		jumpscare_audio.volume_db = randf_range(-2, 0)  # Very loud!
		jumpscare_audio.play()

func _play_whisper_jumpscare():
	print("Playing whisper jumpscare")
	if jumpscare_audio and protagonist:
		# Position whisper very close to player (ear level) for intimacy
		var angle = randf() * TAU
		var distance = randf_range(0.5, 2.0)  # Very close for whispers
		var height_offset = randf_range(0.0, 1.5)  # Ear level
		var offset = Vector3(cos(angle) * distance, height_offset, sin(angle) * distance)
		jumpscare_audio.global_position = protagonist.global_position + offset

		jumpscare_audio.volume_db = randf_range(-18, -12)  # Quiet but creepy, right by ear
		jumpscare_audio.play()

func _screen_shake_jumpscare():
	print("Screen shake jumpscare activated")
	# Rapid alternation of high aberration and freeze effects
	if sleep_paralysis_material:
		var original_aberration = sleep_paralysis_material.get_shader_parameter("aberration_strength")
		var original_freeze = sleep_paralysis_material.get_shader_parameter("freeze_chance")
		
		# Rapid shake effect - alternate between high aberration and freeze
		for i in range(5):  # 5 rapid shakes
			if i % 2 == 0:
				sleep_paralysis_material.set_shader_parameter("aberration_strength", 0.01)  # High aberration
				sleep_paralysis_material.set_shader_parameter("freeze_chance", original_freeze)
			else:
				sleep_paralysis_material.set_shader_parameter("aberration_strength", original_aberration)
				sleep_paralysis_material.set_shader_parameter("freeze_chance", 0.3)  # High freeze
			
			await get_tree().create_timer(0.1).timeout  # 0.1 second intervals
		
		# Reset to original values
		sleep_paralysis_material.set_shader_parameter("aberration_strength", original_aberration)
		sleep_paralysis_material.set_shader_parameter("freeze_chance", original_freeze)
		print("Screen shake jumpscare ended")
	else:
		print("No sleep paralysis material found for screen shake")

func _chromatic_spike_jumpscare():
	print("Chromatic spike jumpscare activated")
	# Intense chromatic aberration spike
	if sleep_paralysis_material:
		var original_aberration = sleep_paralysis_material.get_shader_parameter("aberration_strength")
		sleep_paralysis_material.set_shader_parameter("aberration_strength", 0.01)  # Much higher

		await get_tree().create_timer(0.8).timeout
		sleep_paralysis_material.set_shader_parameter("aberration_strength", original_aberration)
		print("Chromatic spike jumpscare ended")

func _start_continuous_ambient_audio():
	"""Start continuous ambient audio that plays throughout sleep paralysis"""
	if not ambient_audio:
		print("❌ Ambient audio node not found for continuous playback!")
		return
	
	# Choose a continuous ambient sound based on intensity
	var continuous_sound_path = ""
	if current_intensity < 0.4:
		continuous_sound_path = "res://music/Sounds/scary-owl-sound-effect.ogg"  # Atmospheric background
	elif current_intensity < 0.7:
		continuous_sound_path = "res://music/Sounds/suspenseful-violin-sound-effect.ogg"  # Building tension
	else:
		continuous_sound_path = "res://music/Sounds/horror-ghost-ahh-voice-sound-effect.ogg"  # Intense climax
	
	var sound_resource = load(continuous_sound_path)
	if sound_resource:
		ambient_audio.stream = sound_resource
		ambient_audio.volume_db = -25.0  # Background level but audible
		if protagonist:
			# Position for atmospheric effect - sometimes behind, sometimes around
			var angle = randf() * TAU
			var distance = randf_range(8.0, 15.0)
			var height_offset = randf_range(-2.0, 3.0)
			var offset = Vector3(cos(angle) * distance, height_offset, sin(angle) * distance)
			ambient_audio.global_position = protagonist.global_position + offset
		
		ambient_audio.play()
		continuous_ambient_playing = true
		print("🔊 Started continuous ambient audio:", continuous_sound_path.get_file().get_basename(), "at volume:", ambient_audio.volume_db)
	else:
		print("❌ Could not load continuous ambient sound:", continuous_sound_path)

func _play_random_ambient_sound():
	if not ambient_audio:
		print("❌ Ambient audio node not found!")
		return

	# If continuous ambient is playing and we're not forcing a change, skip
	if continuous_ambient_playing and randf() < 0.8:  # 80% chance to keep current sound
		return
		
	if jumpscare_audio and jumpscare_audio.playing:
		return

	var current_time = Time.get_ticks_msec() / 1000.0

	# Check global sound cooldown (no sounds for at least 2 seconds)
	if current_time - last_sound_time < sound_cooldown:
		return

	var _elapsed = _get_elapsed_time()
	

	# Different ambient sounds based on intensity level with strategic placement
	var ambient_sounds = []

	if current_intensity < 0.3:
		# Early stage: subtle sounds - focus on outside house behind player
		ambient_sounds = [
			{"path": "res://music/Sounds/bush-rustling-sound-effect.ogg", "position": "behind_outside", "creepy_factor": 7},
			{"path": "res://music/Sounds/snake-hiss-sound-effect.ogg", "position": "behind_outside", "creepy_factor": 8},
			{"path": "res://music/Sounds/scary-owl-sound-effect.ogg", "position": "random", "creepy_factor": 6},
			{"path": "res://music/Sounds/horror-crow-sound.ogg", "position": "random", "creepy_factor": 5}
		]
	elif current_intensity < 0.7:
		# Middle stage: building tension - mix outside and inside sounds
		ambient_sounds = [
			{"path": "res://music/Sounds/bush-rustling-sound-effect.ogg", "position": "behind_outside", "creepy_factor": 9},
			{"path": "res://music/Sounds/snake-hiss-sound-effect.ogg", "position": "behind_outside", "creepy_factor": 9},
			{"path": "res://music/Sounds/creepy-evil-laughter-sound-effect.ogg", "position": "random", "creepy_factor": 8},
			{"path": "res://music/Sounds/horror-ghost-ahh-voice-sound-effect.ogg", "position": "random", "creepy_factor": 7},
			{"path": "res://music/Sounds/suspenseful-violin-sound-effect.ogg", "position": "random", "creepy_factor": 6},
			{"path": "res://music/Sounds/scary-owl-sound-effect.ogg", "position": "random", "creepy_factor": 6}
		]
	else:
		# Late stage: intense and frequent - maximum terror
		ambient_sounds = [
			{"path": "res://music/Sounds/bush-rustling-sound-effect.ogg", "position": "behind_outside", "creepy_factor": 10},
			{"path": "res://music/Sounds/snake-hiss-sound-effect.ogg", "position": "behind_outside", "creepy_factor": 10},
			{"path": "res://music/Sounds/creepy-evil-laughter-sound-effect.ogg", "position": "random", "creepy_factor": 9},
			{"path": "res://music/Sounds/horror-ghost-ahh-voice-sound-effect.ogg", "position": "random", "creepy_factor": 9},
			{"path": "res://music/Sounds/suspenseful-violin-sound-effect.ogg", "position": "random", "creepy_factor": 7}
		]

	# Filter out recently played sounds (each sound can only play once per 10 seconds)
	var available_sounds = []
	for sound in ambient_sounds:
		var sound_name = sound["path"].get_file().get_basename()
		if not recently_played_sounds.has(sound_name) or (current_time - recently_played_sounds[sound_name]) > 10.0:
			available_sounds.append(sound)

	# If no sounds available, wait longer
	if available_sounds.is_empty():
		return

	# Select sound based on creepy factor (higher chance for creepier sounds)
	var total_creepy_factor = 0
	for sound in available_sounds:
		total_creepy_factor += sound["creepy_factor"]

	var random_value = randf() * total_creepy_factor
	var cumulative_factor = 0.0
	var selected_sound = available_sounds[0]

	for sound in available_sounds:
		cumulative_factor += sound["creepy_factor"]
		if random_value <= cumulative_factor:
			selected_sound = sound
			break

	var sound_path = selected_sound["path"]
	var position_type = selected_sound["position"]
	var selected_sound_name = sound_path.get_file().get_basename()

	# Try to load the sound
	var sound_resource = load(sound_path)
	if sound_resource and protagonist:
		ambient_audio.stream = sound_resource

		# Position based on type
		if selected_sound_name.contains("evil-laughter"):
			# Evil laughter should be closer and ominous
			var angle = randf() * TAU
			var distance = randf_range(2.0, 5.0)  # Close but not whispering
			var height_offset = randf_range(0.0, 2.0)
			var offset = Vector3(cos(angle) * distance, height_offset, sin(angle) * distance)
			ambient_audio.global_position = protagonist.global_position + offset
		elif position_type == "behind_outside":
			# Behind player, outside house (farther back)
			var behind_direction = -protagonist.global_transform.basis.z
			var distance = randf_range(8.0, 15.0)  # Far behind
			var height_offset = randf_range(-1.0, 2.0)
			var side_offset = protagonist.global_transform.basis.x * randf_range(-3.0, 3.0)  # Some side variation
			var offset = (behind_direction * distance) + Vector3(0, height_offset, 0) + side_offset
			ambient_audio.global_position = protagonist.global_position + offset
		else:  # random
			# Random 360° placement around player
			var angle = randf() * TAU
			var distance = randf_range(3.0, 12.0)  # Medium to far distance
			var height_offset = randf_range(-2.0, 4.0)  # From floor to above head
			var offset = Vector3(cos(angle) * distance, height_offset, sin(angle) * distance)
			ambient_audio.global_position = protagonist.global_position + offset

		# Volume based on intensity, position type, and creepy factor
		var base_volume = randf_range(-25, -15)
		var intensity_boost = current_intensity * 8  # Up to +8dB at max intensity
		var creepy_boost = (selected_sound["creepy_factor"] - 5) * 2  # Extra volume for creepier sounds
		var position_attenuation = 2.0 if position_type == "behind_outside" else 0.0  # Quieter for outside sounds
		
		if selected_sound_name.contains("evil-laughter"):
			base_volume += 5.0 # Make laughter louder since it's closer

		ambient_audio.volume_db = base_volume + intensity_boost + creepy_boost - position_attenuation
		ambient_audio.play()

		# Update cooldowns
		last_sound_time = current_time
		recently_played_sounds[selected_sound_name] = current_time

func _fade_out_audio(audio_player: AudioStreamPlayer3D, duration: float):
	if not audio_player or not audio_player.playing:
		return

	var tween = create_tween()
	tween.tween_property(audio_player, "volume_db", -40, duration)
	tween.finished.connect(func(): audio_player.stop())

func _position_heartbeat():
	"""Position heartbeat audio near player's chest"""
	if heartbeat_audio and protagonist:
		# Position heartbeat slightly in front of player at chest level
		var forward_offset = protagonist.global_transform.basis.z * 0.5  # 0.5 units in front
		var height_offset = Vector3(0, 1.0, 0)  # Chest level
		heartbeat_audio.global_position = protagonist.global_position + forward_offset + height_offset

func _open_door_and_start_timer():
	"""Open door using DoorTrigger and start 10-second silence timer"""
	if door_opened_for_goat:
		return

	door_opened_for_goat = true
	print("DOOR OPENING via DoorTrigger! 10 seconds of silence before goat spawn...")

	# Try to open door using DoorTrigger
	if door_trigger:
		# Try different DoorTrigger methods
		if "open_door" in door_trigger:
			door_trigger.open_door()
		elif "interact" in door_trigger:
			door_trigger.interact()
		elif "toggle" in door_trigger:
			door_trigger.toggle()
		elif "_interact" in door_trigger:
			door_trigger._interact()
	else:
		print("WARNING: DoorTrigger not found at 'GameScene/DoorTrigger'")
		print("This might prevent the goat sequence from working")

	# Start the goat spawn timer (10 seconds)
	goat_spawn_timer.start()
	print("🕐 Goat spawn timer started - 10 seconds until goat appears!")
	
	# START FARMER FOOTSTEP SEQUENCE - 2 seconds after door opens, play for 5 seconds
	_start_farmer_footstep_sequence()
	print("🚶 FARMER FOOTSTEP SEQUENCE STARTED - 2 seconds after door opens!")

func _start_farmer_footstep_sequence():
	"""Start farmer footstep sequence immediately after door opens, play for 4 seconds total with fade out"""
	if not jumpscare_farmer:
		print("WARNING: JumpscareFarmer not found!")
		return
	
	# CHECK FLAG - don't play again if already played
	if farmer_sequence_played:
		print("🚶 Farmer footstep sequence already played - skipping!")
		return
	
	farmer_sequence_played = true  # Set flag so it won't play again
	print("🚶 Starting farmer footsteps immediately after door opened")
	
	# Store starting position
	var start_pos = jumpscare_farmer.global_position
	
	# Create movement tween - move along X axis for 4 seconds
	var movement_tween = create_tween()
	var target_pos = start_pos + Vector3(4.0, 0, 0)  # Move 4 units along X axis over 4 seconds
	movement_tween.tween_property(jumpscare_farmer, "global_position", target_pos, 4.0)
	
	# Start playing footstep sounds every 0.4 seconds (walking pace)
	farmer_footstep_timer = Timer.new()
	farmer_footstep_timer.wait_time = 0.4
	farmer_footstep_timer.one_shot = false
	farmer_footstep_timer.timeout.connect(_play_farmer_footstep)
	add_child(farmer_footstep_timer)
	farmer_footstep_timer.start()
	
	print("🚶 Farmer footstep sounds started - will play for 4 seconds total")
	
	# Wait for 2 seconds (start fade out early)
	await get_tree().create_timer(2.0).timeout
	print("🚶 Farmer footsteps fading out (2 seconds left)")
	
	# FADE OUT OVER 2 SECONDS
	if jumpscare_farmer and jumpscare_farmer.get_node_or_null("FarmerSound"):
		var farmer_sound = jumpscare_farmer.get_node("FarmerSound")
		var fade_tween = create_tween()
		fade_tween.tween_property(farmer_sound, "volume_db", -40.0, 2.0)  # Fade to very quiet over 2 seconds
	
	# Stop sequence after 2 more seconds (total 4 seconds)
	await get_tree().create_timer(2.0).timeout
	_stop_farmer_footstep_sequence()
	print("🚶 Farmer footstep sequence ended within 4 seconds!")

func _can_play_jumpscare_audio() -> bool:
	"""Check if jumpscare audio can be played (not flagged/cooldown active)"""
	var current_time = Time.get_time_dict_from_system()
	var current_seconds = current_time["hour"] * 3600 + current_time["minute"] * 60 + current_time["second"]
	
	if jumpscare_audio_flagged and (current_seconds - jumpscare_audio_last_played) < jumpscare_audio_cooldown:
		return false
	
	return true

func _flag_jumpscare_audio():
	"""Flag jumpscare audio for 5 seconds to prevent rapid playing"""
	var current_time = Time.get_time_dict_from_system()
	jumpscare_audio_last_played = current_time["hour"] * 3600 + current_time["minute"] * 60 + current_time["second"]
	jumpscare_audio_flagged = true
	
	# Clear flag after 5 seconds
	await get_tree().create_timer(5.0).timeout
	jumpscare_audio_flagged = false

func _play_jumpscare_audio(audio_path: String = "res://music/Sounds/fnaf-jumpscare-sound.ogg"):
	"""Play jumpscare audio with flag system"""
	if not _can_play_jumpscare_audio():
		return false  # Can't play yet
	
	if jumpscare_audio:
		var jumpscare_sound = load(audio_path)
		if jumpscare_sound:
			jumpscare_audio.stream = jumpscare_sound
			jumpscare_audio.volume_db = 5.0  # LOUD!
			if protagonist:
				jumpscare_audio.global_position = protagonist.global_position + Vector3(0, 1.5, 0)
			jumpscare_audio.play()
			
			# Flag the audio for 5 seconds
			_flag_jumpscare_audio()
			return true
		else:
			return false
	else:
		return false

func _play_farmer_footstep():
	"""Play a single footstep sound from JumpscareFarmer"""
	if jumpscare_farmer and jumpscare_farmer.get_node_or_null("FarmerSound"):
		var farmer_sound = jumpscare_farmer.get_node("FarmerSound")
		
		# Load and play footsteps-sound-effect
		var footstep_sound = load("res://music/player/footsteps-sound-effect.ogg")
		if footstep_sound:
			farmer_sound.stream = footstep_sound
			farmer_sound.volume_db = 0.0  # INCREASED VOLUME - full volume for louder footsteps
			farmer_sound.play()

func _stop_farmer_footstep_sequence():
	"""Stop farmer footstep sounds and reset volume"""
	if farmer_footstep_timer:
		farmer_footstep_timer.stop()
		farmer_footstep_timer.queue_free()
		farmer_footstep_timer = null
	
	# Reset volume to normal for next use
	if jumpscare_farmer and jumpscare_farmer.get_node_or_null("FarmerSound"):
		var farmer_sound = jumpscare_farmer.get_node("FarmerSound")
		farmer_sound.volume_db = 0.0  # Reset to full volume

func _spawn_goat_after_door():
	"""Spawn goat after 10 seconds of door being open"""
	print("🔥🔥🔥 GOAT SPAWN TIMER FIRED! 10 SECONDS PASSED! 🔥🔥🔥")

	# Stop farmer footstep sequence if still running
	_stop_farmer_footstep_sequence()

	# Check if this is being called multiple times
	if goat_spawned:
		print("WARNING: Goat already spawned! Skipping duplicate spawn...")
		return

	goat_spawned = true
	
	# DEBUG: Check nodes right before use
	if not goat: print("❌ ERROR: Goat model not found at GameScene/goat!")
	if not goat_spawn_pos2: print("❌ ERROR: Pos2 not found at GameScene/Goat Positions/Pos2!")
	if not goat_despawn_pos2: print("❌ ERROR: DePos2 not found at GameScene/Goat Despawn Points/DePos2!")

	if goat and goat_spawn_pos2 and goat_despawn_pos2:
		print("🐐 STARTING GOAT DASH JUMPSCARE SEQUENCE")
		
		# 1. Setup Position
		goat.global_position = goat_spawn_pos2.global_position
		goat.look_at(goat_despawn_pos2.global_position, Vector3.UP)
		goat.visible = true
		
		print("🐐 Goat Spawned at:", goat.global_position)
		print("🐐 Dashing to:", goat_despawn_pos2.global_position)

		# 2. Play Goat Sound Immediately with FAST REVERB
		if goat.get_node_or_null("GoatSound"):
			var goat_sound = goat.get_node("GoatSound")
			
			# Add fast reverb effect for this scene
			var reverb_effect = AudioEffectReverb.new()
			reverb_effect.room_size = 0.1  # Very small room for fast, tight reverb
			reverb_effect.damping = 0.05  # Very low damping for sharp metallic decay
			reverb_effect.spread = 0.8    # Good spread
			reverb_effect.hipass = 0.05   # Very low hipass for deep bass reverb
			reverb_effect.dry = 0.3       # Some dry signal to hear original goat sound
			reverb_effect.wet = 0.5       # Moderate wet signal for echo effect
			reverb_effect.predelay_msec = 0.0  # Immediate reverb
			
			# Create temporary audio bus for goat sound with reverb
			var goat_bus_idx = AudioServer.bus_count
			AudioServer.add_bus()
			AudioServer.set_bus_name(goat_bus_idx, "GoatReverb")
			AudioServer.add_bus_effect(goat_bus_idx, reverb_effect)
			
			# Set the bus BEFORE playing
			goat_sound.bus = "GoatReverb"
			goat_sound.play()
			
			print("🐐 GOAT SOUND WITH FAST REVERB PLAYED - BAHHH!")
			print("🐐 Audio bus:", goat_sound.bus, "Playing:", goat_sound.playing)
			
			# Store reference to clean up later
			goat_reverb_bus = goat_bus_idx
			
			# STOP REVERB AFTER 0.8 SECONDS - switch to normal audio
			await get_tree().create_timer(0.8).timeout
			goat_sound.bus = "Master"  # Switch back to default bus (no reverb)
			print("🐐 GOAT SOUND SWITCHED TO NORMAL AUDIO (no reverb) after 0.8 seconds")
			
			# Clean up the temporary reverb bus since we're done with it
			if goat_reverb_bus >= 0 and goat_reverb_bus < AudioServer.bus_count:
				AudioServer.remove_bus(goat_reverb_bus)
				print("🐐 TEMPORARY GOAT REVERB BUS CLEANED UP after 0.8 seconds")
				goat_reverb_bus = -1

		# 3. Create Dash Tween - IMMEDIATE BLACK SCREEN ON FINISH
		var tween = create_tween()
		# Fast dash - 0.4 seconds (very aggressive)
		tween.tween_property(goat, "global_position", goat_despawn_pos2.global_position, 0.4).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		
		# 4. IMMEDIATE BLACK SCREEN WHEN GOAT REACHES DePos2
		tween.tween_callback(func():
			print("🐐 Goat reached DePos2 - CALLING CINE_CAMS BLACK SCREEN!")
			goat.visible = false
			
			# Call cine_cams to trigger immediate black screen
			if cine_cams and cine_cams.has_method("trigger_goat_black_screen"):
				cine_cams.trigger_goat_black_screen()
		)
	else:
		print("❌ CANNOT SPAWN GOAT - MISSING NODES")
		# Fallback to simple jumpscare if goat fails
		_trigger_simple_jumpscare()

func _trigger_jumpscare_timer_callback():
	"""Callback for the separate jumpscare timer - NO LONGER USED FOR GOAT"""
	print("🎯 JUMPSCARE TIMER FIRED! Triggering jumpscare now...")
	_trigger_simple_jumpscare()

func _trigger_simple_jumpscare():
	"""Simple jumpscare - just show creepy figure and sound, then black screen"""
	print("👻 SIMPLE JUMPSCARE TRIGGERED! 👻")
	
	# 1. Make sure canvas is visible
	if sleep_paralysis_canvas:
		sleep_paralysis_canvas.visible = true
		print("Canvas made visible")
	
	# 2. Show creepy figure immediately
	if creepy_figure:
		print("Showing creepy figure...")
		
		# Position at CreepyFigurePos if available, otherwise in front of player
		var spawn_position: Vector3
		if creepy_figure_pos:
			spawn_position = creepy_figure_pos.global_position
			print("👻 Using CreepyFigurePos:", spawn_position)
		else:
			if protagonist:
				var forward = protagonist.global_transform.basis.z
				spawn_position = protagonist.global_position + (forward * 2.0) + Vector3(0, 0, 0)
				print("👻 CreepyFigurePos not found, using front position:", spawn_position)
			else:
				spawn_position = Vector3(0, 1.5, 0)
				print("👻 No protagonist, using default position")
		
		creepy_figure.global_position = spawn_position
		creepy_figure.visible = true
		print("👻 CREEPY FIGURE VISIBLE AT:", spawn_position)
		
		# Play jumpscare sound
		if jumpscare_audio:
			print("🔊 Playing jumpscare sound...")
			var jumpscare_sound = load("res://music/Sounds/fnaf-jumpscare-sound.ogg")
			if jumpscare_sound:
				jumpscare_audio.stream = jumpscare_sound
				jumpscare_audio.volume_db = 5.0  # LOUD!
				if protagonist:
					jumpscare_audio.global_position = protagonist.global_position + Vector3(0, 1.5, 0)
				jumpscare_audio.play()
				print("🔊 JUMPSCARE SOUND PLAYED!")
			else:
				print("ERROR: Could not load jumpscare sound")
		else:
			print("ERROR: jumpscare_audio is null!")
		
		# Keep figure visible for 2 seconds
		await get_tree().create_timer(2.0).timeout
		
		# Hide figure
		creepy_figure.visible = false
		print("👻 Creepy figure hidden")
		
		# End sleep paralysis with black screen
		print("Ending sleep paralysis with black screen...")
		_break_sleep_paralysis()
	else:
		print("ERROR: creepy_figure is null!")
		print("Available nodes:")
		print("  creepy_figure:", creepy_figure)
		print("  protagonist:", protagonist)
		
		# Just end sleep paralysis if figure is missing
		_break_sleep_paralysis()

func _spawn_goat_immediately():
	"""Spawn goat immediately at pos2 with jumpscare and start charging"""
	if not goat_spawn_pos2 or not goat_despawn_pos2 or not goat or not protagonist:
		print("Goat spawn system missing required nodes - forcing end")
		_break_sleep_paralysis()
		return
	
	# TRIGGER DRAMATIC JUMPSCARE EFFECTS
	_trigger_goat_jumpscare()
	
	# Spawn goat at pos2
	goat.global_position = goat_spawn_pos2.global_position
	goat.visible = true
	goat_spawned = true
	print("GOAT JUMPSCARE SPAWNED at 'Goat Positions Pos2'! Position:", goat_spawn_pos2.global_position)
	
	# Immediately lock camera to right side (90 degrees) and start charging
	_lock_camera_right_and_charge()

func _trigger_goat_jumpscare():
	"""Trigger dramatic jumpscare effects when goat spawns"""
	print("TRIGGERING GOAT JUMPSCARE EFFECTS!")
	
	# 1. Flash effect with shader - ensure shader is active
	if sleep_paralysis_material and sleep_paralysis_canvas:
		print("Applying jumpscare shader effects...")
		
		# Make sure canvas is visible
		sleep_paralysis_canvas.visible = true
		print("Made sleep paralysis canvas visible for jumpscare")
		
		# Intense white flash
		sleep_paralysis_material.set_shader_parameter("intensity", 1.0)
		sleep_paralysis_material.set_shader_parameter("shadow_flash", 1.0)
		sleep_paralysis_material.set_shader_parameter("screen_shake", 1.0)
		print("Jumpscare shader effects activated! intensity=1.0, shadow_flash=1.0, screen_shake=1.0")
		
		# Reset flash after 0.3 seconds but keep intensity high
		await get_tree().create_timer(0.3).timeout
		sleep_paralysis_material.set_shader_parameter("shadow_flash", 0.0)
		sleep_paralysis_material.set_shader_parameter("screen_shake", 0.0)
		print("Reset shadow_flash and screen_shake, keeping intensity high")
	else:
		print("ERROR: sleep_paralysis_material or canvas is null!")
		print("  sleep_paralysis_material:", sleep_paralysis_material)
		print("  sleep_paralysis_canvas:", sleep_paralysis_canvas)
	
	# 2. Play loud jumpscare sound
	if jumpscare_audio:
		print("Loading jumpscare sound...")
		var jumpscare_sound = load("res://music/Sounds/fnaf-jumpscare-sound.ogg")
		if jumpscare_sound:
			jumpscare_audio.stream = jumpscare_sound
			jumpscare_audio.volume_db = 0.0  # Maximum volume!
			jumpscare_audio.global_position = protagonist.global_position + Vector3(0, 1.5, 0)  # Near player's head
			jumpscare_audio.play()
			print("Playing loud jumpscare sound at volume 0dB!")
		else:
			print("ERROR: Could not load fnaf-jumpscare-sound.ogg")
	else:
		print("ERROR: jumpscare_audio is null!")
	
	# 3. Show creepy figure briefly for extra terror
	if creepy_figure and protagonist:
		print("Activating creepy figure jumpscare...")
		
		# Spawn at CreepyFigurePos if available, otherwise in front of player
		var spawn_position: Vector3
		if creepy_figure_pos:
			spawn_position = creepy_figure_pos.global_position
			print("Using CreepyFigurePos:", spawn_position)
		else:
			var forward = protagonist.global_transform.basis.z
			spawn_position = protagonist.global_position + (forward * 2.0) + Vector3(0, 0, 0)
			print("CreepyFigurePos not found, using front position:", spawn_position)
		
		creepy_figure.global_position = spawn_position
		creepy_figure.look_at(protagonist.global_position, Vector3.UP)
		creepy_figure.visible = true
		print("Creepy figure jumpscare activated! Position:", spawn_position)
		
		# Hide figure after 0.5 seconds
		await get_tree().create_timer(0.5).timeout
		creepy_figure.visible = false
		print("Creepy figure hidden")
	else:
		print("ERROR: creepy_figure or protagonist is null!")
		print("  creepy_figure:", creepy_figure)
		print("  protagonist:", protagonist)
		print("  creepy_figure_pos:", creepy_figure_pos)
	
	print("JUMPSCARE COMPLETE - Goat now visible!")

func _lock_camera_right_and_charge():
	"""Lock camera to right side (90deg) and immediately charge goat"""
	if not protagonist or not goat:
		return
	
	print("LOCKING camera to right side (90 degrees) and starting immediate charge!")
	
	# Lock camera Y axis to right side (90 degrees)
	if "camera_rotation_y" in protagonist:
		protagonist.camera_rotation_y = deg_to_rad(90.0)  # Lock to right side
		print("Camera Y locked to 90 degrees (right side)")
	
	# Start immediate charging sequence
	goat_charging = true
	print("GOAT IMMEDIATELY CHARGING to despawn position!")
	
	# Goat charges immediately toward despawn position
	var tween = create_tween()
	tween.tween_property(goat, "global_position", goat_despawn_pos2.global_position, 2.0)
	tween.tween_callback(func():
		goat.visible = false
		print("Goat reached despawn position and vanished! Triggering FINAL JUMPSCARE!")
		_trigger_final_jumpscare()
	)

func _try_spawn_goat(force_spawn: bool = false):
	"""Try to spawn goat off-camera at the end of sleep paralysis"""
	print("Attempting to spawn goat - Force:", force_spawn)
	
	# Check if required nodes exist
	if not goat_spawn_pos2:
		print("WARNING: goat_spawn_pos2 node not found at 'GameScene/Goat Positions Pos2'")
	if not goat_despawn_pos2:
		print("WARNING: goat_despawn_pos2 node not found at 'GameScene/Goat despawn Depos2'")
	if not goat:
		print("WARNING: goat node not found at 'GameScene/Goat'")
	if not protagonist:
		print("WARNING: protagonist node not found")
	
	# If any nodes are missing, try to break sleep paralysis directly after 2 minutes
	if not goat_spawn_pos2 or not goat_despawn_pos2 or not goat or not protagonist:
		print("Some goat nodes missing - forcing sleep paralysis to end after 2 minutes")
		if force_spawn:
			print("FORCE TRIGGER: Ending sleep paralysis immediately")
			_break_sleep_paralysis()
		return

	# Check if player is looking at spawn position (don't spawn if they are)
	var direction_to_spawn = (goat_spawn_pos2.global_position - protagonist.global_position).normalized()
	var player_forward = protagonist.global_transform.basis.z.normalized()
	var dot_product = player_forward.dot(direction_to_spawn)

	# If dot product > 0.3, player is looking roughly toward spawn position
	# Unless forced, wait for player to look away
	if dot_product > 0.3 and not force_spawn:
		print("Player is looking toward spawn position, delaying goat spawn")
		return

	# Player is not looking or spawn is forced
	goat.global_position = goat_spawn_pos2.global_position
	goat.visible = true
	goat_spawned = true
	print("GOAT SPAWNED at 'Goat Positions Pos2'! Position:", goat_spawn_pos2.global_position, " Force:", force_spawn)

	# Start monitoring for when player spots the goat
	_update_goat_behavior()

func _update_goat_behavior():
	"""Update goat behavior - charge when spotted, break sleep paralysis"""
	if not goat_spawned or not goat or not protagonist:
		return

	var direction_to_goat = (goat.global_position - protagonist.global_position).normalized()
	var player_forward = protagonist.global_transform.basis.z.normalized()
	var dot_product = player_forward.dot(direction_to_goat)

	# Check if player is looking at the goat (within ~90 degree cone - more lenient)
	if dot_product > 0.3 and not goat_charging:
		# Player spotted the goat! Start charging sequence
		goat_charging = true
		print("PLAYER SPOTTED GOAT! Goat charging to despawn position")

		# Rotate camera towards the goat for maximum impact
		_rotate_camera_towards_goat()

		# Goat charges toward despawn position
		var tween = create_tween()
		tween.tween_property(goat, "global_position", goat_despawn_pos2.global_position, 2.0)
		tween.tween_callback(func():
			goat.visible = false
			print("Goat reached despawn position and vanished automatically!")
			_break_sleep_paralysis()
		)

func _rotate_camera_towards_goat():
	"""Immediately rotate camera towards the goat for maximum horror impact"""
	if not protagonist or not goat:
		return

	# Calculate direction from player to goat
	var direction_to_goat = (goat.global_position - protagonist.global_position).normalized()

	# Calculate target yaw angle (horizontal rotation) relative to player body
	var target_yaw = atan2(direction_to_goat.x, direction_to_goat.z)

	# Calculate target pitch angle (vertical rotation) - look at goat level
	var horizontal_distance = Vector2(direction_to_goat.x, direction_to_goat.z).length()
	var target_pitch = atan2(-direction_to_goat.y, horizontal_distance)

	print("Rotating camera towards goat - Target yaw: ", rad_to_deg(target_yaw), " Target pitch: ", rad_to_deg(target_pitch))

	# Immediately set camera rotation (overrides any current camera control)
	if "camera_rotation_y" in protagonist:
		protagonist.camera_rotation_y = target_yaw
	if "camera_rotation_x" in protagonist:
		protagonist.camera_rotation_x = clamp(target_pitch, deg_to_rad(-85), deg_to_rad(85))  # Respect pitch limits

	print("Camera immediately rotated towards charging goat!")

func _forced_end_sleep_paralysis():
	"""Failsafe function to guarantee sleep paralysis ends after 2 minutes"""
	if not is_active:
		return
	
	print("FAILSAFE TRIGGERED: Forcing sleep paralysis to end after 2 minutes!")
	print("This should never happen - goat system failed to end it normally")
	
	is_ending = true  # Prevent any new jumpscares during forced end
	
	# CRITICAL FIX: Also notify CineCams during forced end
	if cine_cams:
		print("Notifying CineCams to reset sleep_paralysis_active flag (forced end)...")
		if "sleep_paralysis_active" in cine_cams:
			cine_cams.sleep_paralysis_active = false
			print("✅ CineCams.sleep_paralysis_active set to false (forced end)")
		
		# Re-enable player controls through CineCams
		if cine_cams.has_method("_on_sleep_paralysis_end"):
			cine_cams._on_sleep_paralysis_end()
			print("✅ Called CineCams._on_sleep_paralysis_end() (forced end)")
	
	# Force end the sleep paralysis with dramatic effect
	_break_sleep_paralysis()

func _trigger_black_screen_ending():
	"""Trigger black screen ending - close door silently and end sleep paralysis"""
	print("⚫ TRIGGERING BLACK SCREEN ENDING - Closing door silently...")
	
	# 1. Close door silently without sound
	if door_trigger:
		print("Closing door silently...")
		
		# Try different door closing methods without sound
		if "close_door" in door_trigger:
			door_trigger.close_door()
			print("Called door_trigger.close_door() silently")
		elif "close" in door_trigger:
			door_trigger.close()
			print("Called door_trigger.close() silently")
		elif "toggle" in door_trigger:
			door_trigger.toggle()  # Toggle back to closed
			print("Called door_trigger.toggle() to close silently")
		else:
			print("WARNING: Could not close door - no known methods")
	else:
		print("WARNING: DoorTrigger not found - cannot close door")
	
	# 2. IMMEDIATE BLACK SCREEN - no flashing, no colors
	if sleep_paralysis_material and sleep_paralysis_canvas:
		print("Going to complete black screen...")
		
		# Make canvas visible
		sleep_paralysis_canvas.visible = true
		
		# IMMEDIATE BLACK - no effects, no flashing
		sleep_paralysis_material.set_shader_parameter("intensity", 0.0)  # No vignette
		sleep_paralysis_material.set_shader_parameter("shadow_flash", 0.0)  # No flash
		sleep_paralysis_material.set_shader_parameter("screen_shake", 0.0)  # No shake
		
		# Set overlay to pure black
		var overlay = sleep_paralysis_canvas.get_node_or_null("SleepParalysisOverlay")
		if overlay:
			overlay.color = Color.BLACK
			print("Set overlay to pure black")
		
		# Hold black screen for 2 seconds
		await get_tree().create_timer(2.0).timeout
		print("Black screen held for 2 seconds")
	
	# 3. End sleep paralysis completely
	print("Ending sleep paralysis after black screen...")
	_break_sleep_paralysis()

func _trigger_final_jumpscare():
	"""Trigger goat jumpscare followed by black screen ending"""
	print("🔥 TRIGGERING GOAT JUMPSCARE + BLACK SCREEN ENDING! 🔥")
	
	# 1. INTENSE GOAT JUMPSCARE
	if sleep_paralysis_material and sleep_paralysis_canvas:
		print("Activating goat jumpscare effects...")
		
		# Make canvas visible for jumpscare
		sleep_paralysis_canvas.visible = true
		
		# Quick red flash for jumpscare
		sleep_paralysis_material.set_shader_parameter("intensity", 1.0)
		sleep_paralysis_material.set_shader_parameter("shadow_flash", 1.0)
		sleep_paralysis_material.set_shader_parameter("screen_shake", 1.0)
		print("🔴 GOAT JUMPSCARE FLASH!")
		await get_tree().create_timer(0.3).timeout
		
		# Reset effects
		sleep_paralysis_material.set_shader_parameter("shadow_flash", 0.0)
		sleep_paralysis_material.set_shader_parameter("screen_shake", 0.0)
	
	# 2. GOAT JUMPSCARE SOUND
	if jumpscare_audio:
		print("🔊 Playing goat jumpscare sound...")
		var jumpscare_sound = load("res://music/Sounds/fnaf-jumpscare-sound.ogg")
		if jumpscare_sound:
			jumpscare_audio.stream = jumpscare_sound
			jumpscare_audio.volume_db = 5.0  # LOUD!
			jumpscare_audio.global_position = protagonist.global_position + Vector3(0, 1.5, 0)
			jumpscare_audio.play()
			print("🔊 GOAT JUMPSCARE SOUND PLAYED!")
	
	# 3. CREEPY FIGURE APPEARS BRIEFLY
	if creepy_figure and protagonist:
		print("👻 CREEPY FIGURE JUMPSCARE!")
		
		# Spawn at CreepyFigurePos if available, otherwise in front of player
		var spawn_position: Vector3
		if creepy_figure_pos:
			spawn_position = creepy_figure_pos.global_position
			print("👻 Using CreepyFigurePos:", spawn_position)
		else:
			var forward = protagonist.global_transform.basis.z
			spawn_position = protagonist.global_position + (forward * 2.0) + Vector3(0, 0, 0)
			print("👻 CreepyFigurePos not found, using front position:", spawn_position)
		
		creepy_figure.global_position = spawn_position
		creepy_figure.look_at(protagonist.global_position, Vector3.UP)
		creepy_figure.visible = true
		print("👻 Creepy figure appeared at position:", spawn_position)
		
		# Quick disappear
		await get_tree().create_timer(0.5).timeout
		creepy_figure.visible = false
		print("👻 Creepy figure vanished!")
	
	# 4. SHORT PAUSE THEN IMMEDIATE BLACK SCREEN
	await get_tree().create_timer(0.5).timeout
	print("⚫ JUMPSCARE COMPLETE - GOING TO BLACK SCREEN!")
	
	# IMMEDIATE BLACK SCREEN
	if sleep_paralysis_material and sleep_paralysis_canvas:
		# Set to pure black
		sleep_paralysis_material.set_shader_parameter("intensity", 0.0)
		var overlay = sleep_paralysis_canvas.get_node_or_null("SleepParalysisOverlay")
		if overlay:
			overlay.color = Color.BLACK
			print("⚫ IMMEDIATE BLACK SCREEN!")
		
		# Hold black screen for 2 seconds
		await get_tree().create_timer(2.0).timeout
		print("Black screen held for 2 seconds")
	
	# Close door silently and end sleep paralysis
	print("Closing door silently and ending sleep paralysis...")
	if door_trigger:
		if "close_door" in door_trigger:
			door_trigger.close_door()
		elif "close" in door_trigger:
			door_trigger.close()
		elif "toggle" in door_trigger:
			door_trigger.toggle()
	
	# End sleep paralysis
	_break_sleep_paralysis()

func _break_sleep_paralysis():
	"""Break sleep paralysis with immediate black screen"""
	print("SLEEP PARALYSIS BROKEN! Going to immediate black screen...")

	# IMMEDIATE BLACK SCREEN - no blinking, just pure black
	if sleep_paralysis_material and sleep_paralysis_canvas:
		print("Setting immediate black screen...")
		
		# Make sure canvas is visible
		sleep_paralysis_canvas.visible = true
		
		# Set to pure black immediately
		sleep_paralysis_material.set_shader_parameter("intensity", 0.0)
		sleep_paralysis_material.set_shader_parameter("shadow_flash", 0.0)
		sleep_paralysis_material.set_shader_parameter("screen_shake", 0.0)
		
		# Set overlay to pure black
		var overlay = sleep_paralysis_canvas.get_node_or_null("SleepParalysisOverlay")
		if overlay:
			overlay.color = Color.BLACK
			print("⚫ IMMEDIATE BLACK SCREEN SET!")
		
		# CLOSE DOOR SILENTLY DURING BLACK SCREEN
		_close_door_silently()
		
		# Hold black screen for 2 seconds
		await get_tree().create_timer(2.0).timeout
		print("Black screen held for 2 seconds")
	else:
		print("ERROR: sleep_paralysis_material or canvas is null during break!")

	# CRITICAL: Keep canvas visible while ending sleep paralysis
	print("ENDING SLEEP PARALYSIS FIRST...")
	is_active = false  # Force end sleep paralysis immediately
	print("is_active set to false - sleep paralysis should be ended now")
	
	# Stop all timers to prevent re-activation
	vignette_timer.stop()
	jumpscare_timer.stop()
	ambient_timer.stop()
	forced_end_timer.stop()
	goat_spawn_timer.stop()
	jumpscare_trigger_timer.stop()
	creepy_figure_timer.stop()  # Stop automatic spawning timer
	print("All timers stopped - preventing re-activation")
	
	# IMPORTANT: Keep canvas visible during black screen hold
	if sleep_paralysis_canvas:
		sleep_paralysis_canvas.visible = true
		print("Canvas kept visible for black screen")
	
	# Reset goat state
	goat_spawned = false
	goat_charging = false
	door_opened_for_goat = false
	creepy_figure_scene1_completed = false
	creepy_figure_scene2_completed = false
	creepy_figure_pos1_used = false
	creepy_figure_pos2_used = false
	if goat:
		goat.visible = false
	if cine_cams:
		print("Notifying CineCams to reset sleep_paralysis_active flag...")
		if "sleep_paralysis_active" in cine_cams:
			cine_cams.sleep_paralysis_active = false
			print("✅ CineCams.sleep_paralysis_active set to false - player can now wake up!")
		else:
			print("WARNING: CineCams doesn't have sleep_paralysis_active property")
		
		# Re-enable player controls through CineCams
		if cine_cams.has_method("_on_sleep_paralysis_end"):
			cine_cams._on_sleep_paralysis_end()
			print("✅ Called CineCams._on_sleep_paralysis_end() to re-enable player controls")
		else:
			print("WARNING: CineCams doesn't have _on_sleep_paralysis_end() method")
	else:
		print("WARNING: CineCams not found - player may not be able to wake up")
	
	# Wait a moment to ensure everything is properly ended
	await get_tree().create_timer(0.3).timeout
	
	# NOW hide the canvas after everything is set up
	if sleep_paralysis_canvas:
		sleep_paralysis_canvas.visible = false
		print("Canvas hidden - player can now see the game world")
	
	print("🎉 Sleep paralysis fully ended with black screen - player should be able to wake up now!")

# Debug function to test jumpscares manually
func test_jumpscare(type: int = -1):
	print("Manually testing jumpscare...")
	if type == -1:
		# Test random jumpscare
		_trigger_random_jumpscare()
	else:
		# Test specific jumpscare type
		_execute_jumpscare(type)
	print("Test jumpscare completed")

# Debug function to check sleep paralysis state
func debug_sleep_paralysis_state():
	print("=== SLEEP PARALYSIS DEBUG STATE ===")
	print("is_active:", is_active)
	print("is_ending:", is_ending)  # NEW: Show ending flag
	print("goat_spawned:", goat_spawned)
	print("goat_charging:", goat_charging)
	print("door_opened_for_goat:", door_opened_for_goat)
	print("creepy_figure_scene1_completed:", creepy_figure_scene1_completed)
	print("creepy_figure_scene2_completed:", creepy_figure_scene2_completed)
	print("creepy_figure_pos1_used:", creepy_figure_pos1_used)
	print("creepy_figure_pos2_used:", creepy_figure_pos2_used)
	print("vignette_timer.time_left:", vignette_timer.time_left)
	print("forced_end_timer.time_left:", forced_end_timer.time_left)
	print("goat_spawn_timer.time_left:", goat_spawn_timer.time_left)
	print("jumpscare_trigger_timer.time_left:", str(jumpscare_trigger_timer.time_left) if jumpscare_trigger_timer else "null")
	print("creepy_figure_timer.time_left:", str(creepy_figure_timer.time_left) if creepy_figure_timer else "null")
	print("sleep_paralysis_canvas.visible:", str(sleep_paralysis_canvas.visible) if sleep_paralysis_canvas else "null")
	print("cine_cams found:", cine_cams != null)
	if cine_cams:
		print("cine_cams.sleep_paralysis_active:", cine_cams.sleep_paralysis_active if "sleep_paralysis_active" in cine_cams else "property not found")
	print("======================================")

# Force end sleep paralysis function for debugging
func force_end_sleep_paralysis():
	print("FORCE ENDING SLEEP PARALYSIS!")
	is_active = false
	is_ending = true  # Prevent any new jumpscares from being scheduled
	goat_spawned = false
	goat_charging = false
	door_opened_for_goat = false
	creepy_figure_scene1_completed = false
	creepy_figure_scene2_completed = false
	creepy_figure_pos1_used = false
	creepy_figure_pos2_used = false
	
	# Stop all timers
	vignette_timer.stop()
	jumpscare_timer.stop()
	ambient_timer.stop()
	forced_end_timer.stop()
	goat_spawn_timer.stop()
	jumpscare_trigger_timer.stop()  # Stop the separate jumpscare timer too
	creepy_figure_timer.stop()  # Stop automatic spawning timer
	
	# Hide everything
	if sleep_paralysis_canvas:
		sleep_paralysis_canvas.visible = false
	if goat:
		goat.visible = false
	if creepy_figure:
		creepy_figure.visible = false
	
	# CRITICAL FIX: Also notify CineCams during force end
	if cine_cams:
		print("Notifying CineCams to reset sleep_paralysis_active flag (force end)...")
		if "sleep_paralysis_active" in cine_cams:
			cine_cams.sleep_paralysis_active = false
			print("✅ CineCams.sleep_paralysis_active set to false (force end)")
		
		# Re-enable player controls through CineCams
		if cine_cams.has_method("_on_sleep_paralysis_end"):
			cine_cams._on_sleep_paralysis_end()
			print("✅ Called CineCams._on_sleep_paralysis_end() (force end)")
	
	print("🎉 Sleep paralysis force ended - player should be able to wake up!")

# Debug function to test complete goat jumpscare sequence
func test_goat_jumpscare():
	print("MANUAL TEST: Triggering complete goat jumpscare sequence...")
	
	# Ensure sleep paralysis is active
	if not is_active:
		print("Starting sleep paralysis for test...")
		start_sleep_paralysis()
		await get_tree().create_timer(1.0).timeout
	
	# Trigger the jumpscare
	_trigger_goat_jumpscare()
	
	# Spawn goat
	if goat and goat_spawn_pos2:
		goat.global_position = goat_spawn_pos2.global_position
		goat.visible = true
		goat_spawned = true
		print("Test goat spawned!")
		
		# Charge after 2 seconds
		await get_tree().create_timer(2.0).timeout
		_lock_camera_right_and_charge()
	else:
		print("ERROR: Cannot test - goat or spawn position missing")
	
	print("Goat jumpscare test completed!")

# NEW: Test separate jumpscare timer
func test_separate_jumpscare_timer():
	print("MANUAL TEST: Testing separate jumpscare timer...")
	print("Current state:")
	print("  jumpscare_trigger_timer:", jumpscare_trigger_timer)
	print("  is_active:", is_active)
	
	if not is_active:
		print("Starting sleep paralysis for timer test...")
		start_sleep_paralysis()
		await get_tree().create_timer(0.5).timeout
	
	print("Starting separate jumpscare timer (3 seconds)...")
	jumpscare_trigger_timer.start()
	print("Timer started! Wait 3 seconds for jumpscare...")
	
	print("Separate jumpscare timer test completed!")

# NEW: Force simple jumpscare immediately
func force_simple_jumpscare():
	print("MANUAL FORCE: Triggering simple jumpscare immediately...")
	if not is_active:
		print("Starting sleep paralysis for simple jumpscare test...")
		start_sleep_paralysis()
		await get_tree().create_timer(0.5).timeout
	
	_trigger_simple_jumpscare()
	print("Force simple jumpscare completed!")

# NEW: Manual door opening test
func test_door_opening():
	print("MANUAL TEST: Testing door opening sequence...")
	print("Current state:")
	print("  door_opened_for_goat:", door_opened_for_goat)
	print("  goat_spawned:", goat_spawned)
	print("  is_active:", is_active)
	
	if not is_active:
		print("Starting sleep paralysis for door test...")
		start_sleep_paralysis()
		await get_tree().create_timer(0.5).timeout
	
	print("Manually triggering door opening...")
	_open_door_and_start_timer()
	
	print("Door opening test completed! Wait 10 seconds for simple jumpscare...")

# NEW: Force goat jumpscare + black screen immediately
func force_goat_jumpscare_black_screen():
	print("MANUAL FORCE: Triggering goat jumpscare + black screen immediately...")
	door_opened_for_goat = true  # Skip door sequence
	_spawn_goat_after_door()
	print("Force goat jumpscare + black screen completed!")

func _close_door_silently():
	"""Close the door silently during black screen"""
	if door_trigger:
		print("🔇 Closing door silently during black screen...")
		
		# Try different door closing methods without sound
		if "close_door" in door_trigger:
			door_trigger.close_door()
			print("Called door_trigger.close_door() silently")
		elif "close" in door_trigger:
			door_trigger.close()
			print("Called door_trigger.close() silently")
		elif "toggle" in door_trigger:
			door_trigger.toggle()  # Toggle back to closed
			print("Called door_trigger.toggle() to close silently")
		else:
			print("WARNING: Could not close door - no known methods")
	else:
		print("WARNING: DoorTrigger not found - cannot close door")

func stop_all_audio_and_timers():
	"""Stop all sleep paralysis audio and timers immediately for black screen"""
	print("🛑 STOPPING ALL SLEEP PARALYSIS AUDIO AND TIMERS FOR BLACK SCREEN!")
	
	# Stop all timers
	vignette_timer.stop()
	jumpscare_timer.stop()
	ambient_timer.stop()
	forced_end_timer.stop()
	goat_spawn_timer.stop()
	jumpscare_trigger_timer.stop()
	creepy_figure_timer.stop()
	creepy_figure_timer2.stop()
	final_sequence_timer.stop()
	
	# Stop farmer footstep timer if running
	if farmer_footstep_timer:
		farmer_footstep_timer.stop()
	
	print("✅ All sleep paralysis timers stopped")
	
	# Stop all audio immediately
	if heartbeat_audio and heartbeat_audio.playing:
		heartbeat_audio.stop()
		print("💔 Heartbeat audio stopped immediately")
	if ambient_audio and ambient_audio.playing:
		ambient_audio.stop()
		print("🔇 Ambient audio stopped immediately")
	if jumpscare_audio and jumpscare_audio.playing:
		jumpscare_audio.stop()
		print("🎵 Jumpscare audio stopped immediately")
	
	# Stop continuous ambient flag
	continuous_ambient_playing = false
	print("🔇 Continuous ambient playing set to false")

func _get_elapsed_time() -> float:
	return (Time.get_ticks_msec() / 1000.0) - start_time

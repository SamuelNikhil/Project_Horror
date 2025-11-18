extends Node

@onready var cam_1: Camera3D = $Cam1
@onready var owl: Node3D = $owl
@onready var owl_anim: AnimationPlayer = $owl/AnimationPlayer
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var protagonist: CharacterBody3D = get_tree().root.get_node_or_null("GameScene/Protagonist")
@onready var black_screen: ColorRect = get_tree().root.get_node_or_null("GameScene/Control/BlackScreen")
@onready var sliced_apple: Node3D = $"../Kitchen/Plate/slicedApple"
@onready var sliced_apple_2: Node3D = $"../Kitchen/Plate/slicedApple2"

var fade_state: int = 0  # 0 = idle, 1 = fading in, 2 = fading out
var owl_anim_timer: Timer = null
var end_cutscene_timer: Timer = null
var black_hold_timer: Timer = null

func _ready() -> void:
	cam_1.current = false
	owl.visible = false
	
	# Create timer for owl animation delay
	owl_anim_timer = Timer.new()
	owl_anim_timer.one_shot = true
	owl_anim_timer.timeout.connect(_on_owl_anim_timer_timeout)
	add_child(owl_anim_timer)
	
	# Create timer for end of cutscene (1 second after cutscene ends)
	end_cutscene_timer = Timer.new()
	end_cutscene_timer.one_shot = true
	end_cutscene_timer.timeout.connect(_on_end_cutscene_timer_timeout)
	add_child(end_cutscene_timer)
	
	# Create timer for black screen hold (2 seconds)
	black_hold_timer = Timer.new()
	black_hold_timer.one_shot = true
	black_hold_timer.timeout.connect(_on_black_hold_timer_timeout)
	add_child(black_hold_timer)

func _physics_process(_delta: float) -> void:
	# Cutscene is now triggered externally by plate.gd
	pass

func _start_fade_sequence() -> void:
	if not black_screen:
		print("WARNING: BlackScreen not found, playing cutscene directly")
		_play_cutscene()
		return
	
	print("Starting immediate fade in to black")
	fade_state = 1  # Start fading in
	
	# Ensure black screen is set up correctly
	black_screen.visible = true
	black_screen.color = Color(0, 0, 0, 0)  # Start fully transparent
	
	var tween = create_tween()
	tween.tween_property(black_screen, "color:a", 1.0, 0.5)  # Fade to fully black over 0.5 seconds
	tween.finished.connect(_on_fade_in_complete)
	print("Black screen fade started - alpha: ", black_screen.color.a)
	

func _on_fade_in_complete() -> void:
	print("Fade to black complete - holding for 3 seconds")
	
	# Hide sliced apples immediately when fade starts
	sliced_apple.visible = false
	sliced_apple_2.visible = false
	# Start 3-second timer
	var hold_timer = Timer.new()
	hold_timer.wait_time = 3.0
	hold_timer.one_shot = true
	hold_timer.timeout.connect(_on_hold_timer_timeout)
	add_child(hold_timer)
	hold_timer.start()
	print("Started 3-second hold timer")

func _on_hold_timer_timeout() -> void:
	print("3-second hold complete - now fading out and starting cutscene")
	fade_state = 2  # Start fading out
	var tween = create_tween()
	tween.tween_property(black_screen, "color:a", 0.0, 0.5)  # Fade out over 0.5 seconds
	tween.finished.connect(_on_fade_out_complete)
	
	# Start cutscene when fade out begins
	_play_cutscene()

func _on_fade_out_complete() -> void:
	print("Fade from black complete - cutscene is already playing")
	fade_state = 0  # Fade complete
	black_screen.visible = false
	# Cutscene is already playing, no need to start it again

func start_cutscene_sequence() -> void:
	_start_fade_sequence()

func _play_cutscene() -> void:
	# Disable player controls
	if protagonist:
		protagonist.inputs_disabled = true
		print("Disabled player controls during cutscene")
	
	# Disable protagonist camera first
	if protagonist:
		var protagonist_camera = protagonist.get_node_or_null("Camera3D")
		if protagonist_camera and protagonist_camera is Camera3D:
			protagonist_camera.current = false
			print("Disabled protagonist camera")
	
	# Switch to cutscene camera
	if cam_1:
		cam_1.current = true
		print("Switched to cutscene camera (Cam1 is now current)")
		print("Cam1 position: ", cam_1.global_position)
	else:
		print("ERROR: Cam1 not found!")
	
	# Make owl visible
	if owl:
		owl.visible = true
		print("Made owl visible at position: ", owl.global_position)
	else:
		print("ERROR: Owl not found!")
	
	# Play the cutscene animation
	var cutscene_length: float = 0.0
	if animation_player:
		animation_player.play("Owl_Cutscene")
		print("Playing Owl_Cutscene animation")
		if animation_player.has_animation("Owl_Cutscene"):
			cutscene_length = animation_player.get_animation("Owl_Cutscene").length
			print("Animation length: ", cutscene_length)
		else:
			print("Animation not found in AnimationPlayer")
	else:
		print("ERROR: AnimationPlayer not found!")
	
	# Start 11-second timer for owl animation
	if owl_anim_timer:
		owl_anim_timer.start(11.0)
		print("Started 11-second timer for owl animation")
	
	# Start timer for end of cutscene (animation length + 1 second)
	if end_cutscene_timer and cutscene_length > 0:
		end_cutscene_timer.start(cutscene_length + 1.0)
		print("Started end-of-cutscene timer for ", cutscene_length + 1.0, " seconds")
	
	print("=== Cutscene setup complete! ===")

func _on_owl_anim_timer_timeout() -> void:
	if owl_anim:
		owl_anim.play("OwlAnim")
		print("Playing owl animation (OwlAnim) after 11 seconds")
	else:
		print("ERROR: Owl AnimationPlayer not found!")

func _on_end_cutscene_timer_timeout() -> void:
	print("Cutscene ended - showing instant black screen")
	
	if not black_screen:
		print("ERROR: BlackScreen not found for end sequence")
		_switch_back_to_player()
		return
	
	# Instant black screen (no fade)
	black_screen.visible = true
	black_screen.color = Color(0, 0, 0, 1)  # Instantly black
	print("Black screen now visible (instant)")
	
	# Start 2-second hold timer
	if black_hold_timer:
		black_hold_timer.start(2.0)
		print("Started 2-second black screen hold timer")

func _on_black_hold_timer_timeout() -> void:
	print("2-second hold complete - fading out black screen and switching to player camera")
	
	# Switch back to player camera
	_switch_back_to_player()
	
	# Fade out black screen
	if black_screen:
		var tween = create_tween()
		tween.tween_property(black_screen, "color:a", 0.0, 1.0)  # Fade to transparent over 1 second
		tween.finished.connect(_on_final_fade_complete)

func _on_final_fade_complete() -> void:
	print("Final fade complete - hiding black screen")
	if black_screen:
		black_screen.visible = false
	
	# Disable sliced apples (make them non-interactable)
	_disable_sliced_apples()
	
	print("=== Cutscene sequence fully complete! ===")

func _disable_sliced_apples() -> void:
	# Find and disable both sliced apples (already hidden, just disable collision)
	var sliced_apple1 = get_tree().root.get_node_or_null("GameScene/Kitchen/Plate/slicedApple")
	var sliced_apple2 = get_tree().root.get_node_or_null("GameScene/Kitchen/Plate/slicedApple2")
	
	if sliced_apple1 and sliced_apple1 is RigidBody3D:
		sliced_apple1.collision_layer = 0
		sliced_apple1.collision_mask = 0
		print("Disabled sliced apple 1 collision")
	
	if sliced_apple2 and sliced_apple2 is RigidBody3D:
		sliced_apple2.collision_layer = 0
		sliced_apple2.collision_mask = 0
		print("Disabled sliced apple 2 collision")

func _switch_back_to_player() -> void:
	# Disable cutscene camera
	if cam_1:
		cam_1.current = false
		print("Disabled cutscene camera")
	
	# Enable protagonist camera
	if protagonist:
		var protagonist_camera = protagonist.get_node_or_null("Camera3D")
		if protagonist_camera and protagonist_camera is Camera3D:
			protagonist_camera.current = true
			print("Switched back to protagonist camera")
	
	# Re-enable player controls
	if protagonist:
		protagonist.inputs_disabled = false
		print("Re-enabled player controls")
	
	# Hide owl
	if owl:
		owl.visible = false
		print("Hidden owl")

func _is_player_sitting() -> bool:
	if not protagonist:
		return false
	if "player_sitting" in protagonist:
		return protagonist.player_sitting
	return false

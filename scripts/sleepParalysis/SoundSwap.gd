extends Node3D

# Array of audio resources to play in sequence
@export var audio_sequence: Array[AudioStream] = []

# Individual intervals for each audio play (in seconds)
@export var audio_intervals: Array[float] = []

# Individual volume for each audio (in dB, 0 = normal, negative = quieter)
@export var audio_volumes: Array[float] = []

# Position nodes for each audio (optional - if empty, uses current position)
@export var audio_positions: Array[NodePath] = []

# Default interval if individual interval is not set
@export var default_interval: float = 2.0

# Default volume if individual volume is not set (in dB)
@export var default_volume: float = 0.0

# Reference to the AudioStreamPlayer3D in the scene
@onready var audio_player: AudioStreamPlayer3D = $Effects

var current_audio_index: int = 0
var is_playing: bool = false

signal audio_sequence_started
signal audio_sequence_completed
signal audio_played(index: int, audio: AudioStream)

func _ready() -> void:
	# Connect the finished signal to automatically play next audio
	if audio_player:
		audio_player.finished.connect(_on_audio_finished)

func start_audio_sequence() -> void:
	"""Start playing the audio sequence from the beginning"""
	if audio_sequence.is_empty():
		return
	
	is_playing = true
	current_audio_index = 0
	audio_sequence_started.emit()
	_play_current_audio()

func stop_audio_sequence() -> void:
	"""Stop the audio sequence and reset"""
	if audio_player and audio_player.playing:
		audio_player.stop()
	
	is_playing = false
	current_audio_index = 0

func _play_current_audio() -> void:
	"""Play the current audio in the sequence"""
	if not is_playing or current_audio_index >= audio_sequence.size():
		if current_audio_index >= audio_sequence.size():
			_on_sequence_complete()
		return
	
	var current_audio = audio_sequence[current_audio_index]
	if not current_audio:
		_next_audio()
		return
	
	# Set position for current audio
	_set_audio_position(current_audio_index)
	
	# Set volume for current audio
	_set_audio_volume(current_audio_index)
	
	audio_player.stream = current_audio
	audio_player.play()
	audio_played.emit(current_audio_index, current_audio)

func _set_audio_position(index: int) -> void:
	"""Set the position of the audio player based on the current audio index"""
	if index < audio_positions.size() and not audio_positions[index].is_empty():
		var position_node = get_node_or_null(audio_positions[index])
		if position_node:
			audio_player.global_position = position_node.global_position
		else:
			# Use default position (current position of SoundsPos)
			audio_player.global_position = global_position
	else:
		# Use default position (current position of SoundsPos)
		audio_player.global_position = global_position

func _set_audio_volume(index: int) -> void:
	"""Set the volume for the current audio"""
	var volume = default_volume
	if index < audio_volumes.size():
		volume = audio_volumes[index]
	
	audio_player.volume_db = volume

func _on_audio_finished() -> void:
	"""Called when an audio finishes playing"""
	if not is_playing:
		return
	
	# Get the interval for current audio or use default
	var interval = default_interval
	if current_audio_index < audio_intervals.size():
		interval = audio_intervals[current_audio_index]
	
	# Wait for the interval before playing next audio
	await get_tree().create_timer(interval).timeout
	_next_audio()

func _next_audio() -> void:
	"""Move to the next audio in the sequence"""
	current_audio_index += 1
	
	if current_audio_index >= audio_sequence.size():
		_on_sequence_complete()
	else:
		_play_current_audio()

func _on_sequence_complete() -> void:
	"""Called when the entire audio sequence is complete"""
	is_playing = false
	audio_sequence_completed.emit()

func set_audio_sequence(new_sequence: Array[AudioStream]) -> void:
	"""Set a new audio sequence"""
	stop_audio_sequence()
	audio_sequence = new_sequence

func add_audio_to_sequence(audio: AudioStream, interval: float = default_interval, 
						  position: NodePath = NodePath(), volume: float = default_volume) -> void:
	"""Add a single audio to the sequence with optional interval, position, and volume"""
	audio_sequence.append(audio)
	audio_intervals.append(interval)
	audio_positions.append(position)
	audio_volumes.append(volume)

func clear_sequence() -> void:
	"""Clear all audio from the sequence"""
	stop_audio_sequence()
	audio_sequence.clear()
	audio_intervals.clear()
	audio_positions.clear()
	audio_volumes.clear()

extends Area3D
class_name CheckpointNode

## Checkpoint Node - Place in scene to create save points
## When player enters this area, the game auto-saves at this checkpoint
##
## Usage:
## 1. Create an Area3D node in your scene
## 2. Attach this script
## 3. Set the checkpoint_id to a unique identifier
## 4. Add a CollisionShape3D child with your desired trigger area
## 5. Player entering the area will trigger an auto-save

@export var checkpoint_id: String = "checkpoint_1"
@export var save_on_enter: bool = true
@export var one_time_only: bool = false  # If true, only saves once per game session
@export var show_notification: bool = true  # Show "Checkpoint Saved" notification

# Internal state
var _has_been_triggered: bool = false
var save_manager: SaveManager = null

# Signal for external systems to listen to
signal checkpoint_saved(checkpoint_id: String)

func _ready():
	# Connect body entered signal
	body_entered.connect(_on_body_entered)

	# Find SaveManager
	var root = get_tree().root
	if root:
		save_manager = root.find_child("SaveManager", true, false)

	if not save_manager:
		push_error("CheckpointNode: SaveManager not found in scene tree")

func _on_body_entered(body: Node3D) -> void:
	# Only trigger for protagonist
	if body.name != "Protagonist":
		return

	# Check if already triggered (for one-time checkpoints)
	if one_time_only and _has_been_triggered:
		return

	# Check if save_on_enter is enabled
	if not save_on_enter:
		return

	# Trigger the checkpoint save
	trigger_checkpoint()

func trigger_checkpoint() -> void:
	"""Manually trigger the checkpoint save (can be called from other scripts)"""
	if not save_manager:
		push_error("CheckpointNode: Cannot save - SaveManager not found")
		return



	# Save the checkpoint
	if save_manager.save_from_checkpoint_node(checkpoint_id):
		_has_been_triggered = true
		checkpoint_saved.emit(checkpoint_id)

		if show_notification:
			_show_save_notification()


	else:
		push_error("CheckpointNode: Failed to save checkpoint '%s'" % checkpoint_id)

func _show_save_notification() -> void:
	"""Show a brief 'Checkpoint Saved' notification"""
	# Find or create notification label
	var game_scene = get_tree().root.find_child("GameScene", true, false)
	if not game_scene:
		return

	var control = game_scene.get_node_or_null("Control")
	if not control:
		return

	# Create notification label
	var notification = Label.new()
	notification.text = "Checkpoint Saved"
	notification.add_theme_font_size_override("font_size", 24)
	notification.modulate = Color(1, 1, 1, 0)  # Start transparent
	notification.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notification.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	control.add_child(notification)

	# Position at bottom center
	notification.anchor_left = 0.5
	notification.anchor_right = 0.5
	notification.anchor_top = 0.85
	notification.anchor_bottom = 0.85
	notification.position = Vector2(-100, 0)
	notification.custom_minimum_size = Vector2(200, 40)

	# Animate: fade in, hold, fade out
	var tween = create_tween()
	tween.tween_property(notification, "modulate:a", 1.0, 0.3)  # Fade in
	tween.tween_interval(1.5)  # Hold
	tween.tween_property(notification, "modulate:a", 0.0, 0.5)  # Fade out
	tween.finished.connect(func(): notification.queue_free())

func reset_checkpoint() -> void:
	"""Reset the checkpoint so it can be triggered again"""
	_has_been_triggered = false

func has_been_triggered() -> bool:
	"""Check if this checkpoint has been triggered"""
	return _has_been_triggered

## Get save data for this checkpoint node (for saving checkpoint state)
func get_save_data() -> Dictionary:
	return {
		"checkpoint_id": checkpoint_id,
		"has_been_triggered": _has_been_triggered
	}

## Load save data for this checkpoint node
func load_save_data(data: Dictionary) -> void:
	if "has_been_triggered" in data:
		_has_been_triggered = data["has_been_triggered"]

extends Node
class_name SaveManager

const SAVE_DIR = "user://saves/"
const CHECKPOINT_START = "checkpoint_start.tres"
const CHECKPOINT_BLACKSCREEN = "checkpoint_blackscreen.tres"
const AUTO_SAVE_PREFIX = "auto_task_"
const CHECKPOINT_NODE_PREFIX = "checkpoint_"

# Signal for checkpoint nodes to connect to
signal checkpoint_triggered(checkpoint_name: String)
signal auto_save_completed(save_name: String)
signal save_wiped

# Track last auto-save to prevent spam
var _last_auto_save_time: int = 0
const AUTO_SAVE_COOLDOWN_MS: int = 1000  # 1 second cooldown

func _ready():
	# Ensure save directory exists
	var dir = DirAccess.open("user://")
	if not dir.dir_exists("saves"):
		dir.make_dir("saves")

func save_checkpoint(checkpoint_name: String) -> bool:
	var game_scene = get_parent()
	if not game_scene:
		push_error("SaveManager: No parent game scene found")
		return false

	var save_data = SaveData.new()
	save_data.save_from_scene(game_scene)

	var save_path = SAVE_DIR + checkpoint_name
	var error = ResourceSaver.save(save_data, save_path)
	if error != OK:
		push_error("SaveManager: Failed to save checkpoint ", checkpoint_name, " - Error: ", error)
		return false

	return true

func load_checkpoint(checkpoint_name: String) -> bool:
	var save_path = SAVE_DIR + checkpoint_name
	if not ResourceLoader.exists(save_path):
		push_error("SaveManager: Checkpoint file not found: ", save_path)
		return false

	var save_data = ResourceLoader.load(save_path) as SaveData
	if not save_data:
		push_error("SaveManager: Failed to load save data from ", save_path)
		return false

	var game_scene = get_parent()
	if not game_scene:
		push_error("SaveManager: No parent game scene found")
		return false

	# For auto-saves, override the task index from the filename
	# This fixes old saves where the stored task index was wrong
	if checkpoint_name.begins_with(AUTO_SAVE_PREFIX):
		var task_from_filename = get_task_index_from_auto_save(checkpoint_name)
		if task_from_filename >= 0:
			save_data.current_task_index = task_from_filename

	save_data.load_to_scene(game_scene)

	return true

func checkpoint_start_game():
	save_checkpoint(CHECKPOINT_START)

func checkpoint_black_screen():
	save_checkpoint(CHECKPOINT_BLACKSCREEN)

func load_start_game() -> bool:
	return load_checkpoint(CHECKPOINT_START)

func load_black_screen() -> bool:
	return load_checkpoint(CHECKPOINT_BLACKSCREEN)

## Debug helper: Get all available checkpoints
func get_all_checkpoints() -> Array:
	var checkpoints = []
	var dir = DirAccess.open(SAVE_DIR)

	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()

		while file_name != "":
			if file_name.ends_with(".tres"):
				checkpoints.append(file_name)
			file_name = dir.get_next()

	return checkpoints

# ============================================
# AUTO-SAVE SYSTEM
# ============================================

## Auto-save when a task is completed
## task_index should be the NEXT task to start when loading this save
func auto_save_task_completed(task_index: int) -> bool:
	# Check cooldown to prevent spam saves
	var current_time = Time.get_ticks_msec()
	if current_time - _last_auto_save_time < AUTO_SAVE_COOLDOWN_MS:
		return false

	_last_auto_save_time = current_time

	var game_scene = get_parent()
	if not game_scene:
		push_error("SaveManager: No parent game scene found")
		return false

	# Temporarily set task index to the target task for saving
	var task_manager = game_scene.get_node_or_null("TaskManager")
	var original_task_index = -1
	if task_manager:
		original_task_index = task_manager.current_task_index
		task_manager.current_task_index = task_index

	var save_name = AUTO_SAVE_PREFIX + str(task_index) + ".tres"
	var success = save_checkpoint(save_name)

	# Restore original task index
	if task_manager and original_task_index >= 0:
		task_manager.current_task_index = original_task_index

	if success:
		auto_save_completed.emit(save_name)

	return success

## Get all auto-save checkpoints
func get_auto_save_checkpoints() -> Array:
	var auto_saves = []
	var all_checkpoints = get_all_checkpoints()

	for checkpoint in all_checkpoints:
		if checkpoint.begins_with(AUTO_SAVE_PREFIX):
			auto_saves.append(checkpoint)

	auto_saves.sort()
	return auto_saves

## Get task index from auto-save filename
func get_task_index_from_auto_save(save_name: String) -> int:
	if not save_name.begins_with(AUTO_SAVE_PREFIX):
		return -1

	var task_str = save_name.trim_prefix(AUTO_SAVE_PREFIX).trim_suffix(".tres")
	if task_str.is_valid_int():
		return int(task_str)

	return -1

## Load the most recent auto-save
func load_latest_auto_save() -> bool:
	var auto_saves = get_auto_save_checkpoints()

	if auto_saves.is_empty():
		push_error("SaveManager: No auto-saves found")
		return false

	# Get the highest task index (most recent progress)
	var latest_save = auto_saves[-1]  # Already sorted
	return load_checkpoint(latest_save)

## Delete all auto-saves (for new game)
func clear_auto_saves() -> void:
	var auto_saves = get_auto_save_checkpoints()
	var dir = DirAccess.open(SAVE_DIR)

	if dir:
		for save_name in auto_saves:
			dir.remove(save_name)

# ============================================
# CHECKPOINT NODE SYSTEM (for future use)
# ============================================

## Save checkpoint from a checkpoint node (Area3D trigger)
func save_from_checkpoint_node(checkpoint_id: String) -> bool:
	var save_name = CHECKPOINT_NODE_PREFIX + checkpoint_id + ".tres"
	var success = save_checkpoint(save_name)

	if success:
		checkpoint_triggered.emit(checkpoint_id)

	return success

## Load checkpoint from a checkpoint node
func load_from_checkpoint_node(checkpoint_id: String) -> bool:
	var save_name = CHECKPOINT_NODE_PREFIX + checkpoint_id + ".tres"
	return load_checkpoint(save_name)

## Get all checkpoint node saves
func get_checkpoint_node_saves() -> Array:
	var checkpoint_saves = []
	var all_checkpoints = get_all_checkpoints()

	for checkpoint in all_checkpoints:
		if checkpoint.begins_with(CHECKPOINT_NODE_PREFIX):
			checkpoint_saves.append(checkpoint)

	checkpoint_saves.sort()
	return checkpoint_saves

## Check if a checkpoint node save exists
func has_checkpoint_node_save(checkpoint_id: String) -> bool:
	var save_name = CHECKPOINT_NODE_PREFIX + checkpoint_id + ".tres"
	var save_path = SAVE_DIR + save_name
	return ResourceLoader.exists(save_path)

## Get checkpoint ID from save filename
func get_checkpoint_id_from_save(save_name: String) -> String:
	if not save_name.begins_with(CHECKPOINT_NODE_PREFIX):
		return ""

	return save_name.trim_prefix(CHECKPOINT_NODE_PREFIX).trim_suffix(".tres")

## Wipes every single save file in the directory
func delete_all_save_data() -> void:
	var dir = DirAccess.open(SAVE_DIR)
	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		while file_name != "":
			if !dir.current_is_dir():
				dir.remove(file_name)
			file_name = dir.get_next()

		save_wiped.emit()

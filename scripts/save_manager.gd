extends Node
class_name SaveManager

const SAVE_DIR = "user://saves/"
const CHECKPOINT_START = "checkpoint_start.tres"
const CHECKPOINT_BLACKSCREEN = "checkpoint_blackscreen.tres"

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

	print("SaveManager: Checkpoint saved successfully: ", checkpoint_name)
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

	save_data.load_to_scene(game_scene)

	print("SaveManager: Checkpoint loaded successfully: ", checkpoint_name)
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

extends Node

# Game Layers (Collision Layers and Masks)
enum CollisionLayer {
	PLAYER = 1,
	INTERACTABLE = 2,
	ENVIRONMENT = 4,
	# ... add more as needed
}

# Progression enums
enum GameDay {
	DAY_1 = 1,
	DAY_2 = 2,
	BASEMENT = 3
}

# Task related constants and enums
enum TaskID {
	TASK_EXPLORE_HOUSE,
	TASK_ARRANGE_ITEMS,
	TASK_BULB_PLACEMENT,
	TASK_PHONE,
	TASK_DINNER,
	TASK_APPLE,
	TASK_SLEEP,
	TASK_GET_GROCERIES,
	TASK_SHOP_GROCERIES,
	TASK_RETURN_HOME
}

# Day time constants for the day/night cycle
enum TimeOfDay {
	DAWN,    # 05:00 - 06:00
	MORNING,  # 06:00 - 12:00
	AFTERNOON, # 12:00 - 18:00
	EVENING,   # 18:00 - 22:00
	NIGHT,     # 22:00 - 01:00
	LATE_NIGHT # 01:00 - 05:00
}

# Input Actions
const INPUT_INTERACT := "interact"
const INPUT_GRAB := "grab"
const INPUT_SPRINT := "sprint"
const INPUT_CROUCH := "crouch"
const INPUT_JUMP := "jump"

# Interaction distances and ranges
const MAX_INTERACTION_DISTANCE = 2.0
const GRAB_MAX_DISTANCE = 3.0
const PLACEMENT_SNAP_DISTANCE = 1.0
const PLACEMENT_THRESHOLD = 0.8

# Task and progression constants
const TASK_COUNT = 7 # Number of main tasks

# Node paths and paths as constants
const NODE_PATHS := {
	"UI_TASK_LABEL": ^"/root/MainScene/Control/TaskLabel",
	"UI_INTERACT_LABEL": ^"/root/MainScene/Control/InteractLabel",
	# Additional paths can be added here
}

# Animation names and states
enum AnimationState {
	IDLE,
	WALKING,
	RUNNING,
	JUMPING,
	SITTING
}

# Day times for time-of-day based events
const TIME_DAWN := 5.0
const TIME_MORNING := 8.0
const TIME_MIDDAY := 12.0
const TIME_EVENING := 20.0
const TIME_MIDNIGHT := 0.0
const TIME_EARLY_MORNING := 3.0

# File and path constants for resources and save data
const SAVE_FILE_EXTENSION = ".save"
const USER_DATA_FOLDER = "user://savegames/"
const DEFAULT_USER_DATA_PATH = "user://user_data.cfg"
const CONFIG_PATH = "user://settings.cfg"

# Sound and audio constants
enum SoundChannel {
	SFX = 1,
	MUSIC = 2,
	AMBIENT = 4,
	UI = 8
}

# UI Theme constants (for consistent styling)
enum UIThemeColor {
	PRIMARY = 0,
	SECONDARY = 1,
	WARNING = 2,
	ERROR = 3,
	SUCCESS = 4
}

# Physics
const GRAVITY_DEFAULT := 9.8
const JUMP_FORCE := 7.0
const GROUND_FRICTION := 0.2
const AIR_DRAG := 0.1

# Notification constants (for in-game messages, notifications)
const NOTIFICATION_DURATION = 3.0
const NOTIFICATION_FADE_TIME = 0.5

# Helper functions for converting between data types
static func layer_to_name(layer: CollisionLayer) -> String:
	match layer:
		CollisionLayer.PLAYER:
			return "Player"
		CollisionLayer.INTERACTABLE:
			return "Interactable"
		CollisionLayer.ENVIRONMENT:
			return "Environment"
	return "Unknown"

# Additional constants for game-specific logic
const MAX_HEALTH = 100
const STAMINA_MAX = 100.0
const STAMINA_RECOVERY_RATE = 10.0 # per second
const STAMINA_COST_PER_SPRINT = 15.0
const STAMINA_JUMP_COST = 20.0

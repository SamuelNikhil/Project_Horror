extends Node
class_name DayManagerClass

## DayManager
## Manages the progression of days and provides global state for day-specific logic.
## Simplified to use raw integers (1=Day 1, 2=Day 2, 3=Basement) to avoid initialization order issues.

# The current active day in the game
var current_day: int = 1

# The current time of day (0.0 to 24.0)
# This allows time to persist between scene changes
# Default to -1.0 to indicate it hasn't been set by a scene yet
var current_time: float = -1.0

## Checks if a specific task or event is allowed on the current day
func is_task_allowed(allowed_day: int) -> bool:
	return current_day == allowed_day

## Advances the game to the next day/stage
func advance_day() -> void:
	if current_day == 1: # DAY_1
		current_day = 2 # DAY_2
	elif current_day == 2: # DAY_2
		current_day = 3 # BASEMENT

## Sets the current day (useful for loading saves)
func set_day(day_value: int) -> void:
	if day_value >= 1 and day_value <= 3:
		current_day = day_value
	else:
		push_error("DayManager: Invalid day value provided: ", day_value)

## Returns the current day as an integer for saving/UI purposes
func get_current_day_int() -> int:
	return current_day

## Helper to check if it's currently Day 1
func is_day_1() -> bool:
	return current_day == 1

## Helper to check if it's currently Day 2
func is_day_2() -> bool:
	return current_day == 2

## Helper to check if it's currently the Basement stage
func is_basement() -> bool:
	return current_day == 3

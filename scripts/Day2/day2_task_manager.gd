extends Node

## Day 2 Task Manager
## Manages the task progression for Day 2
## Attach this to a node named "Day2TaskManager" in the Day2 scene

# References
@onready var protagonist: Node3D = get_node_or_null("../Protagonist")
@onready var task_label: Label = get_node_or_null("../Control/Task")
@onready var car_interaction: Node3D = get_node_or_null("../Car-coll")

# Task Data
var current_task_index: int = 0
var tasks = [
	{
		"id": Constants.TaskID.TASK_GET_GROCERIES,
		"description": "Get Groceries from Supermarket",
		"check_function": "_check_get_groceries"
	},
	{
		"id": Constants.TaskID.TASK_SHOP_GROCERIES,
		"description": "Collect your groceries",
		"check_function": "_check_shop_groceries"
	},
	{
		"id": Constants.TaskID.TASK_RETURN_HOME,
		"description": "Return home with groceries",
		"check_function": "_check_return_home"
	}
]

# Task state flags
var car_interaction_completed: bool = false
var groceries_collected: bool = false
var returned_home: bool = false

# Animation
var tween: Tween
var original_label_position: Vector2
const SLIDE_DISTANCE: float = 200.0
const ANIMATION_DURATION: float = 0.5

func _ready():
	# Store original position for animations
	if task_label:
		original_label_position = task_label.position
		_update_task_display()
		_animate_task_fade_in()

func _process(_delta):
	# Check for task completion
	if not _is_transitioning() and current_task_index < tasks.size():
		if _is_current_task_completed():
			_start_task_transition()

func _is_transitioning() -> bool:
	return false  # Day 2 tasks don't have complex transitions like Day 1

func _is_current_task_completed() -> bool:
	if current_task_index >= tasks.size():
		return false

	var current_task = tasks[current_task_index]
	var check_func_name = current_task["check_function"]

	if has_method(check_func_name):
		return call(check_func_name)
	else:
		push_error("Day2TaskManager: Check function not found: ", check_func_name)
		return false

func _start_task_transition():
	_animate_task_fade_out()

	# Wait for animation then advance
	await get_tree().create_timer(ANIMATION_DURATION + 0.1).timeout
	_advance_to_next_task()
	_animate_task_fade_in()

func _advance_to_next_task():
	current_task_index += 1
	_update_task_display()

func _update_task_display():
	if not task_label:
		return

	if current_task_index < tasks.size():
		var current_task = tasks[current_task_index]
		task_label.text = current_task["description"]
	else:
		task_label.text = "Day 2 Complete"
	task_label.visible = true

# Animation functions
func _animate_task_fade_in():
	if not task_label:
		return

	if tween and tween.is_running():
		tween.kill()

	task_label.visible = true
	task_label.position.x = original_label_position.x - SLIDE_DISTANCE
	task_label.modulate.a = 0.0

	tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(task_label, "position:x", original_label_position.x, ANIMATION_DURATION)
	tween.parallel().tween_property(task_label, "modulate:a", 1.0, ANIMATION_DURATION)

func _animate_task_fade_out():
	if not task_label:
		return

	if tween and tween.is_running():
		tween.kill()

	tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_property(task_label, "position:x", original_label_position.x + SLIDE_DISTANCE, ANIMATION_DURATION)
	tween.parallel().tween_property(task_label, "modulate:a", 0.0, ANIMATION_DURATION)
	tween.finished.connect(func(): task_label.visible = false)

# Task Check Functions
func _check_get_groceries() -> bool:
	"""Task 1: Drive to supermarket - completed when car interaction triggers"""
	return car_interaction_completed

func _check_shop_groceries() -> bool:
	"""Task 2: Collect groceries in supermarket"""
	return groceries_collected

func _check_return_home() -> bool:
	"""Task 3: Return home with groceries"""
	return returned_home

# Public methods for external systems to mark task progress
func mark_car_interaction_complete():
	"""Called by car_interaction.gd when player drives to supermarket"""
	car_interaction_completed = true

func mark_groceries_collected():
	"""Called by supermarket system when player collects all groceries"""
	groceries_collected = true

func mark_returned_home():
	"""Called when player drives back home from supermarket"""
	returned_home = true

# Save/Load integration
func get_save_data() -> Dictionary:
	return {
		"current_task_index": current_task_index,
		"car_interaction_completed": car_interaction_completed,
		"groceries_collected": groceries_collected,
		"returned_home": returned_home
	}

func load_save_data(data: Dictionary) -> void:
	if data.has("current_task_index"):
		current_task_index = data["current_task_index"]
	if data.has("car_interaction_completed"):
		car_interaction_completed = data["car_interaction_completed"]
	if data.has("groceries_collected"):
		groceries_collected = data["groceries_collected"]
	if data.has("returned_home"):
		returned_home = data["returned_home"]
	_update_task_display()

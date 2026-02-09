extends Node

## Supermarket Manager Script for Day 2
## Manages grocery collection in the supermarket scene
## Attach this to the SuperMarketMap node

# Grocery items that need to be collected
var grocery_items: Array[Node3D] = []
var collected_items: Array[Node3D] = []

# Required number of groceries to collect
const REQUIRED_GROCERIES: int = 5

# References
var day2_task_manager: Node = null
var protagonist: Node3D = null

# UI
var grocery_label: Label = null

func _ready():
	# Add to group for easy finding by grocery items
	add_to_group("supermarket_manager")

	# Find the Day2TaskManager (in parent scene)
	day2_task_manager = get_node_or_null("../../Day2TaskManager")
	if not day2_task_manager:
		push_warning("SupermarketManager: Day2TaskManager not found")

	# Find protagonist
	protagonist = get_node_or_null("../../Protagonist")
	if not protagonist:
		push_warning("SupermarketManager: Protagonist not found")

	# Find all grocery items in the scene
	_find_grocery_items()

	# Setup UI
	_setup_grocery_ui()

	print("SupermarketManager: Initialized with %d grocery items" % grocery_items.size())

func _find_grocery_items():
	"""Find all grocery items in the scene"""
	grocery_items.clear()

	# Look for nodes with "Grocery" or "Food" in their name
	var all_nodes = get_tree().get_nodes_in_group("grocery")
	for node in all_nodes:
		if node is Node3D:
			grocery_items.append(node)

	# Also check children of Store node
	var store = get_node_or_null("Store")
	if store:
		for child in store.get_children(true):
			if child.name.to_lower().contains("grocery") or \
			   child.name.to_lower().contains("food") or \
			   child.name.to_lower().contains("item"):
				if child not in grocery_items:
					grocery_items.append(child)

	print("SupermarketManager: Found %d grocery items" % grocery_items.size())

func _setup_grocery_ui():
	"""Setup grocery collection UI"""
	# Create or find grocery label
	var control = get_node_or_null("../../Control")
	if not control:
		return

	grocery_label = control.get_node_or_null("GroceryLabel")
	if not grocery_label:
		grocery_label = Label.new()
		grocery_label.name = "GroceryLabel"
		grocery_label.text = "Groceries: 0/%d" % REQUIRED_GROCERIES
		grocery_label.add_theme_font_size_override("font_size", 20)
		grocery_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grocery_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		grocery_label.modulate = Color.WHITE
		grocery_label.anchor_left = 0.5
		grocery_label.anchor_top = 0.1
		grocery_label.anchor_right = 0.5
		grocery_label.anchor_bottom = 0.1
		grocery_label.offset_left = -100
		grocery_label.offset_top = 0
		grocery_label.offset_right = 100
		grocery_label.offset_bottom = 30
		control.add_child(grocery_label)

	_update_grocery_ui()

func collect_grocery(item: Node3D):
	"""Called when player collects a grocery item"""
	if item in collected_items:
		return  # Already collected

	if item in grocery_items:
		collected_items.append(item)
		print("SupermarketManager: Collected grocery item: %s" % item.name)
		print("SupermarketManager: Progress: %d/%d" % [collected_items.size(), REQUIRED_GROCERIES])

		# Hide the collected item
		item.visible = false

		# Update UI
		_update_grocery_ui()

		# Check if all groceries collected
		if collected_items.size() >= REQUIRED_GROCERIES:
			_on_all_groceries_collected()

func _update_grocery_ui():
	"""Update the grocery collection UI"""
	if grocery_label:
		grocery_label.text = "Groceries: %d/%d" % [collected_items.size(), REQUIRED_GROCERIES]

		# Change color when complete
		if collected_items.size() >= REQUIRED_GROCERIES:
			grocery_label.modulate = Color.GREEN
		else:
			grocery_label.modulate = Color.WHITE

func _on_all_groceries_collected():
	"""Called when all required groceries are collected"""
	print("SupermarketManager: All groceries collected!")

	# Notify task manager
	if day2_task_manager and day2_task_manager.has_method("mark_groceries_collected"):
		day2_task_manager.mark_groceries_collected()

	# Show completion message
	_show_completion_message()

func _show_completion_message():
	"""Show a message when groceries are collected"""
	if not grocery_label:
		return

	var tween = create_tween()
	tween.tween_property(grocery_label, "modulate:a", 0.0, 0.5)
	await tween.finished

	grocery_label.text = "Groceries Collected! Return to your car."
	grocery_label.modulate = Color.GREEN

	tween = create_tween()
	tween.tween_property(grocery_label, "modulate:a", 1.0, 0.5)

# Public API for external systems
func get_collected_count() -> int:
	"""Get the number of collected groceries"""
	return collected_items.size()

func get_required_count() -> int:
	"""Get the required number of groceries"""
	return REQUIRED_GROCERIES

func is_complete() -> bool:
	"""Check if all groceries are collected"""
	return collected_items.size() >= REQUIRED_GROCERIES

func reset_groceries():
	"""Reset all groceries (for testing or replay)"""
	collected_items.clear()
	for item in grocery_items:
		item.visible = true
	_update_grocery_ui()
	print("SupermarketManager: Groceries reset")

# SAVE/LOAD SYSTEM
func get_save_data() -> Dictionary:
	"""Get save data for supermarket state"""
	var collected_item_names = []
	for item in collected_items:
		collected_item_names.append(item.name)

	return {
		"collected_items": collected_item_names,
		"collected_count": collected_items.size()
	}

func load_save_data(data: Dictionary) -> void:
	"""Load save data for supermarket state"""
	collected_items.clear()

	if data.has("collected_items"):
		var collected_names = data["collected_items"]
		for item_name in collected_names:
			for item in grocery_items:
				if item.name == item_name:
					collected_items.append(item)
					item.visible = false

	_update_grocery_ui()
	print("SupermarketManager: Loaded save data with %d collected items" % collected_items.size())

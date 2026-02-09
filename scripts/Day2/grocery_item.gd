extends GrabbableObject

## Grocery Item Script
## Handles interaction for collecting groceries in Day 2
## Calls SupermarketManager to track progress

# Reference to the SupermarketManager
var supermarket_manager: Node = null

func _ready() -> void:
	super._ready()
	
	# Set up interaction mode
	is_in_interaction_mode = true
	interaction_label_text = "E to Collect %s" % name
	interaction_callback = Callable(self, "_on_collected")
	
	# Add to grocery group for detection
	add_to_group("grocery")
	
	# Find SupermarketManager
	_find_manager()

func _find_manager():
	# Try to find it in the scene tree
	supermarket_manager = get_tree().root.find_child("SuperMarketMap", true, false)
	if not supermarket_manager:
		# Fallback: search for any node with the script
		var managers = get_tree().get_nodes_in_group("supermarket_manager")
		if managers.size() > 0:
			supermarket_manager = managers[0]

func _on_collected():
	print("GroceryItem: Collected %s" % name)
	
	# Find manager if not already found
	if not supermarket_manager:
		_find_manager()
		
	if supermarket_manager and supermarket_manager.has_method("collect_grocery"):
		supermarket_manager.collect_grocery(self)
	else:
		push_warning("GroceryItem: SupermarketManager not found or missing collect_grocery method")
		# Fallback: just hide it
		visible = false

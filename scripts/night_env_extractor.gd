extends Node3D

## Temporary script to extract Night Environment settings from Map scene
## Run this in the editor to print the night environment properties

func _ready():
	var map = get_node_or_null("../Map")
	if not map:
		print("Map not found")
		return
	
	# Try to find WorldEnvironment and any night-related nodes
	var world_env = map.get_node_or_null("WorldEnvironment")
	if world_env:
		print("=== WorldEnvironment Found ===")
		print("Current Environment: ", world_env.environment)
		if world_env.environment:
			var env = world_env.environment
			print("Background Mode: ", env.background_mode)
			print("Background Color: ", env.background_color)
			print("Ambient Light Energy: ", env.ambient_light_energy)
			print("Ambient Light Color: ", env.ambient_light_color if "ambient_light_color" in env else "N/A")
			print("Sky: ", env.sky if "sky" in env else "N/A")
	
	# Look for any nodes with "night" in the name
	var all_children = map.find_children("*", "", true, false)
	for child in all_children:
		if "night" in child.name.to_lower():
			print("Found night-related node: ", child.name, " (", child.get_class(), ")")
			if child is Environment:
				print("  - Background Color: ", child.background_color)
				print("  - Ambient Light Energy: ", child.ambient_light_energy)

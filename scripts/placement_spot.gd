extends Node3D
class_name PlacementSpot

## Marker for where a specific object should be placed
## Add this to your scene where you want objects to snap to
## Uses StaticBody3D so it can have collision and act as the final position

@export var object_name: String = ""  # Name of the object that belongs here
@export var highlight_color: Color = Color(0.2, 1.0, 0.2, 0.6)  # Green glow color
@export var highlight_radius: float = 1.0  # Size of the highlight circle

var highlight_mesh: MeshInstance3D = null
var is_highlighting: bool = false

func _ready():
	# Create highlight mesh
	create_highlight_mesh()
	hide_highlight()

func create_highlight_mesh() -> void:
	# Create a visual indicator for the placement spot
	highlight_mesh = MeshInstance3D.new()
	add_child(highlight_mesh)
	
	# Create a cylinder mesh for the highlight (flat disc)
	var cylinder = CylinderMesh.new()
	cylinder.top_radius = highlight_radius
	cylinder.bottom_radius = highlight_radius
	cylinder.height = 0.05  # Very thin, like a disc
	cylinder.radial_segments = 32
	
	highlight_mesh.mesh = cylinder
	
	# Create subtle glowing material
	var material = StandardMaterial3D.new()
	material.albedo_color = Color(highlight_color.r, highlight_color.g, highlight_color.b, 0.3)  # More transparent
	material.emission_enabled = true
	material.emission = highlight_color
	material.emission_energy_multiplier = 1.2  # Subtle glow
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_MIX  # Softer blending
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	
	highlight_mesh.material_override = material
	
	# Position slightly above ground
	highlight_mesh.position.y = 0.02  # Closer to ground
	
	# Make it more subtle
	highlight_mesh.scale = Vector3(0.9, 1.0, 0.9)  # Slightly smaller

func show_highlight() -> void:
	if highlight_mesh:
		highlight_mesh.visible = true
		is_highlighting = true

func hide_highlight() -> void:
	if highlight_mesh:
		highlight_mesh.visible = false
		is_highlighting = false

func _process(_delta: float) -> void:
	# Subtle pulse effect when highlighting
	if is_highlighting and highlight_mesh:
		var pulse = (sin(Time.get_ticks_msec() * 0.002) + 1.0) * 0.5  # Slower pulse
		var scale_factor = 1.0 + pulse * 0.08  # Very subtle scale change
		highlight_mesh.scale = Vector3(scale_factor * 0.9, 1.0, scale_factor * 0.9)
		
		# Subtle emission intensity change
		var mat = highlight_mesh.material_override as StandardMaterial3D
		if mat:
			mat.emission_energy_multiplier = 1.0 + pulse * 0.3  # Gentle glow

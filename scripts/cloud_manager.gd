extends Node3D

## Cloud Manager - Creates clustered, varied cloud formations using MultiMesh

@export_group("Cloud Formation Settings")
## Number of cloud clusters (each cluster = one cloud)
@export var cluster_count: int = 30
## Number of puffs per cloud cluster
@export var puffs_per_cluster: int = 80
## Size of the area where clouds spawn
@export var spawn_area_size: Vector2 = Vector2(1500, 1500)
## Height range for cloud layer
@export var height_range: Vector2 = Vector2(80, 120)

@export_group("Cloud Shape Settings")
## Minimum puff size
@export var puff_scale_min: float = 8.0
## Maximum puff size
@export var puff_scale_max: float = 40.0
## Horizontal spread of each cloud cluster
@export var cluster_spread: Vector2 = Vector2(60, 40)
## Vertical spread (thickness) of each cloud
@export var cluster_height_spread: float = 15.0

@export_group("Noise Settings")
## Noise for cluster distribution
@export var distribution_noise: FastNoiseLite

@export_group("Wind Settings")
## Wind movement speed
@export var wind_speed: Vector3 = Vector3(5.0, 0.0, 2.0)

# References
@onready var multimesh_instance: MultiMeshInstance3D = $MultiMeshInstance3D

func _ready():
	if not distribution_noise:
		_create_default_noise()

	_generate_clouds()

func _create_default_noise():
	distribution_noise = FastNoiseLite.new()
	distribution_noise.seed = randi()
	distribution_noise.frequency = 0.003
	distribution_noise.fractal_octaves = 2

func _generate_clouds():
	if not multimesh_instance:
		push_error("CloudManager: MultiMeshInstance3D not found!")
		return

	var total_puffs = cluster_count * puffs_per_cluster

	# Create MultiMesh
	var multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.instance_count = total_puffs

	# Create the quad mesh for particles
	var quad = QuadMesh.new()
	quad.size = Vector2(1, 1)
	multimesh.mesh = quad

	var puff_index = 0

	# Generate cloud clusters
	for cluster_i in range(cluster_count):
		# Random cluster center position
		var cluster_x = randf_range(-spawn_area_size.x / 2, spawn_area_size.x / 2)
		var cluster_z = randf_range(-spawn_area_size.y / 2, spawn_area_size.y / 2)
		var cluster_y = randf_range(height_range.x, height_range.y)

		# Check noise - skip if area is too "empty" (creates gaps in cloud cover)
		var noise_val = distribution_noise.get_noise_2d(cluster_x, cluster_z)
		if noise_val < -0.3:
			# Still need to fill the transforms, just hide them
			for p in range(puffs_per_cluster):
				if puff_index < total_puffs:
					var t = Transform3D()
					t.origin = Vector3(0, -5000, 0)  # Hide below ground
					multimesh.set_instance_transform(puff_index, t)
					puff_index += 1
			continue

		var cluster_center = Vector3(cluster_x, cluster_y, cluster_z)

		# Generate puffs within this cluster
		for puff_i in range(puffs_per_cluster):
			if puff_index >= total_puffs:
				break

			# Position within cluster - use gaussian-like distribution for natural look
			var offset_x = _gaussian_random() * cluster_spread.x
			var offset_z = _gaussian_random() * cluster_spread.y
			var offset_y = _gaussian_random() * cluster_height_spread

			# Puffs near center should be higher (dome shape)
			var dist_from_center = Vector2(offset_x, offset_z).length()
			var dome_offset = (1.0 - clamp(dist_from_center / cluster_spread.x, 0.0, 1.0)) * cluster_height_spread * 0.5
			offset_y += dome_offset

			var puff_pos = cluster_center + Vector3(offset_x, offset_y, offset_z)

			# Scale varies - bigger in center, smaller at edges
			var center_factor = 1.0 - clamp(dist_from_center / cluster_spread.x, 0.0, 0.8)
			var base_scale = randf_range(puff_scale_min, puff_scale_max)
			var final_scale = base_scale * (0.5 + center_factor * 0.8)

			# Add some random scale variation
			final_scale *= randf_range(0.7, 1.3)

			# Create transform
			var puff_basis = Basis()
			puff_basis = puff_basis.scaled(Vector3(final_scale, final_scale, final_scale))

			var puff_transform = Transform3D(puff_basis, puff_pos)
			multimesh.set_instance_transform(puff_index, puff_transform)
			puff_index += 1

	# Fill any remaining slots (shouldn't happen normally)
	while puff_index < total_puffs:
		var t = Transform3D()
		t.origin = Vector3(0, -5000, 0)
		multimesh.set_instance_transform(puff_index, t)
		puff_index += 1

	multimesh_instance.multimesh = multimesh

func _gaussian_random() -> float:
	## Returns a random number with gaussian/normal distribution (mean 0, mostly between -1 and 1)
	var u1 = randf()
	var u2 = randf()
	# Box-Muller transform
	var z = sqrt(-2.0 * log(max(u1, 0.0001))) * cos(TAU * u2)
	return clamp(z * 0.33, -1.0, 1.0)  # Scale down and clamp

func _process(delta):
	# Move clouds with wind
	global_position += wind_speed * delta

	# Wrap around when clouds move too far
	if global_position.x > spawn_area_size.x / 2:
		global_position.x -= spawn_area_size.x
	elif global_position.x < -spawn_area_size.x / 2:
		global_position.x += spawn_area_size.x

	if global_position.z > spawn_area_size.y / 2:
		global_position.z -= spawn_area_size.y
	elif global_position.z < -spawn_area_size.y / 2:
		global_position.z += spawn_area_size.y

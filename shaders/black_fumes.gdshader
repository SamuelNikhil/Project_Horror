shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Black fumes/smoke effect shader for creepy figure

uniform vec4 base_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float fume_intensity : hint_range(0.0, 2.0) = 1.0;
uniform float fume_speed : hint_range(0.1, 5.0) = 1.5;
uniform float fume_scale : hint_range(0.5, 10.0) = 3.0;
uniform float fume_height : hint_range(0.0, 2.0) = 0.5;
uniform float emission_strength : hint_range(0.0, 2.0) = 0.3;

// Noise functions for fume effect
float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	
	return mix(
		mix(
			mix(hash(i + vec3(0, 0, 0)), hash(i + vec3(1, 0, 0)), f.x),
			mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x),
			f.y
		),
		mix(
			mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
			mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x),
			f.y
		),
		f.z
	);
}

float fbm(vec3 p) {
	float value = 0.0;
	float amplitude = 0.5;
	float frequency = 1.0;
	
	for (int i = 0; i < 4; i++) {
		value += amplitude * noise(p * frequency);
		amplitude *= 0.5;
		frequency *= 2.0;
	}
	
	return value;
}

void vertex() {
	// Add subtle vertex displacement for fume effect
	float time_offset = TIME * fume_speed;
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	
	// Only displace upper parts of the model (fumes rise)
	float height_factor = clamp(VERTEX.y * fume_height, 0.0, 1.0);
	
	// Create swirling fume displacement
	float displacement = fbm(world_pos * fume_scale + vec3(time_offset * 0.5, time_offset, time_offset * 0.3));
	displacement = (displacement - 0.5) * 2.0 * fume_intensity * height_factor;
	
	// Apply displacement to normals direction with some randomness
	VERTEX += NORMAL * displacement * 0.1;
	VERTEX.x += sin(time_offset + world_pos.y * 2.0) * displacement * 0.05;
	VERTEX.z += cos(time_offset * 0.7 + world_pos.y * 2.0) * displacement * 0.05;
}

void fragment() {
	// Pure black base color
	ALBEDO = base_color.rgb;
	
	// Add subtle dark emission for eerie glow
	float time_offset = TIME * fume_speed;
	vec3 world_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	
	// Animated dark emission
	float emission_noise = fbm(world_pos * fume_scale * 0.5 + vec3(time_offset * 0.3));
	EMISSION = vec3(0.02, 0.0, 0.05) * emission_noise * emission_strength;
	
	// Make it slightly rough and non-metallic for matte black look
	ROUGHNESS = 0.9;
	METALLIC = 0.0;
	
	// Subtle rim lighting effect (dark purple/blue tint)
	float fresnel = pow(1.0 - dot(NORMAL, VIEW), 3.0);
	EMISSION += vec3(0.05, 0.0, 0.1) * fresnel * emission_strength;
}

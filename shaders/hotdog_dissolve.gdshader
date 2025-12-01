shader_type spatial;
render_mode cull_back;

uniform float dissolve_amount = 0.0;
uniform vec3 burn_color_start = vec3(1.0, 0.8, 0.0);
uniform vec3 burn_color_end = vec3(0.2, 0.0, 0.0);
uniform float burn_edge_width = 0.1;
uniform sampler2D albedo_texture : source_color;

void fragment() {
	// Generate procedural noise based on UV
	float noise_value = fract(sin(dot(UV, vec2(12.9898, 78.233))) * 43758.5453);
	noise_value = mix(noise_value, fract(sin(dot(UV * 2.0, vec2(12.9898, 78.233))) * 43758.5453), 0.5);
	
	// Create dissolve threshold based on uniform
	float threshold = dissolve_amount;
	
	// Calculate edge glow (burned ash effect)
	float edge_distance = abs(noise_value - threshold);
	float edge_glow = smoothstep(burn_edge_width, 0.0, edge_distance);
	
	// Discard pixels that have dissolved
	if (noise_value < threshold) {
		discard;
	}
	
	// Sample albedo texture
	vec3 base_color = texture(albedo_texture, UV).rgb;
	if (length(base_color) < 0.01) {
		base_color = vec3(0.8, 0.6, 0.4);  // Hotdog brown fallback if texture is black/empty
	}
	
	// Interpolate between burn colors based on edge proximity
	vec3 burn_color = mix(burn_color_end, burn_color_start, edge_glow);
	
	// Apply burn effect at edges
	vec3 final_color = mix(base_color, burn_color, edge_glow * 0.8);
	
	ALBEDO = final_color;
	ALPHA = 1.0 - (edge_glow * 0.3);
}

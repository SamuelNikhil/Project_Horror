shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Glow settings
uniform vec4 glow_color : source_color = vec4(1.0, 0.9, 0.7, 1.0);
uniform float glow_intensity : hint_range(0.0, 10.0) = 4.0; // Increased max intensity
uniform float glow_falloff : hint_range(0.5, 5.0) = 3.0; // Sharper falloff for punchier glow
uniform float inner_radius : hint_range(0.0, 0.5) = 0.12;  // Hole size to match sphere

void vertex() {
	// Billboard: Always face the camera
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0],
		INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]
	);
	// Preserve scale
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
}

void fragment() {
	// Calculate distance from center
	vec2 center = UV - 0.5;
	float dist = length(center) * 2.0; // 0 at center, 1 at edge
	
	// Create soft radial gradient with falloff
	float outer_fade = 1.0 - pow(dist, glow_falloff);
	outer_fade = max(0.0, outer_fade);
	
	// Basic glow
	float glow = outer_fade;
	
	// Super bright center
	// Create a bright core that fades out
	float core = 1.0 - smoothstep(0.0, 0.3, dist); 
	glow += core * 2.0;
	
	// Apply intensity and color
	vec3 final_color = glow_color.rgb * glow * glow_intensity;
	
	// Additive blending - brighter areas add more light
	ALBEDO = final_color;
	ALPHA = glow * glow_color.a;
	
	// Discard fully transparent pixels
	if (ALPHA < 0.01) {
		discard;
	}
}

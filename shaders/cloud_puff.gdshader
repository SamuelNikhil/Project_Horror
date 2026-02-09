shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

// Uniforms
uniform sampler2D noise_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D DEPTH_TEXTURE : hint_depth_texture, filter_linear_mipmap;
uniform vec4 cloud_color : source_color = vec4(1.0, 1.0, 1.0, 0.9);
uniform float density : hint_range(0.1, 3.0) = 1.5;
uniform float softness : hint_range(0.1, 10.0) = 2.0;
uniform float edge_softness : hint_range(0.0, 0.5) = 0.2;
uniform float ambient_light : hint_range(0.0, 1.0) = 0.3;

// Varyings to pass data from vertex to fragment
varying vec3 world_normal;
varying vec3 world_position;

void vertex() {
	// Billboard mode: Make the quad always face the camera
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0],
		INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]
	);
	// Preserve scaling from MODEL_MATRIX
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
	
	// Pass world position for lighting
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Billboard normal points toward camera
	world_normal = normalize(CAMERA_POSITION_WORLD - world_position);
}

void fragment() {
	// Sample noise texture for cloud shape variation
	vec4 noise = texture(noise_texture, UV * 2.0);
	
	// Create a soft circular shape (radial gradient)
	vec2 center = UV - 0.5;
	float dist = length(center);
	
	// Soft circular falloff - this creates the "puff" shape
	float circle = 1.0 - smoothstep(0.2, 0.5 - edge_softness, dist);
	
	// Combine the circle with noise for organic cloud edges
	float cloud_shape = circle * (0.5 + noise.r * 0.5);
	
	// Final alpha with density control
	float alpha = cloud_shape * density * cloud_color.a;
	
	// Discard nearly invisible pixels for performance
	if (alpha < 0.01) {
		discard;
	}
	
	// Base brightness (will be modified by lighting)
	float base_brightness = 1.0 + (1.0 - dist) * 0.1;
	
	// Set base color - actual lighting handled in light() function
	ALBEDO = cloud_color.rgb * base_brightness;
	ALPHA = clamp(alpha, 0.0, 1.0);
	
	// Set normal for lighting (pointing outward like a sphere)
	vec3 fake_normal = normalize(vec3(center.x, center.y, 0.5));
	NORMAL = fake_normal;
	
	// Depth Fade (Proximity Fade) to blend softly with geometry
	float depth_tex = texture(DEPTH_TEXTURE, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_tex);
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view.xyz /= view.w;
	float linear_depth = -view.z;
	float soft_fade = clamp((linear_depth - VERTEX.z) / softness, 0.0, 1.0);
	
	ALPHA *= soft_fade;
}

void light() {
	// Only respond to directional lights (sun/moon)
	// LIGHT_IS_DIRECTIONAL is true for DirectionalLight3D
	
	// Calculate diffuse lighting
	float NdotL = dot(NORMAL, LIGHT);
	
	// Soft wrap lighting for clouds (light wraps around edges)
	float wrap = 0.5;
	float diffuse = max(0.0, (NdotL + wrap) / (1.0 + wrap));
	
	// Subsurface scattering approximation - clouds glow when backlit
	float scatter = max(0.0, -NdotL) * 0.3;
	
	// Combine diffuse and scatter
	float lighting = diffuse + scatter;
	
	// Apply light color and attenuation
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * lighting * ATTENUATION;
}

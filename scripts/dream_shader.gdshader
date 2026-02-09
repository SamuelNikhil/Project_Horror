shader_type canvas_item;

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform float time;
uniform float aberration_strength : hint_range(0.0, 0.01) = 0.005;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.3;
uniform float vignette_pulse_speed : hint_range(0.1, 5.0) = 1.0;
uniform float freeze_chance : hint_range(0.0, 0.1) = 0.02;
uniform float freeze_duration : hint_range(0.1, 1.0) = 0.2;

void fragment() {
    vec2 uv = UV;
    vec4 color = textureLod(SCREEN_TEXTURE, SCREEN_UV, 0.0);
    
    // Calculate radial distance from center (0 at center, 1 at corners)
    float center_distance = length(uv - 0.5) * sqrt(2.0); // sqrt(2) to make corners = 1.0
    
    // Radial gradient mask: 0% at center, increases more aggressively towards edges
    // Using power function to make the effect more visible on edges
    float radial_mask = pow(center_distance, 1.5); // More aggressive than linear
    radial_mask = smoothstep(0.0, 0.8, radial_mask); // Earlier transition for more edge visibility
    
    // Chromatic aberration (subtle RGB separation) - modulated by radial mask
    vec2 aberration_offset = vec2(aberration_strength, 0.0) * radial_mask * 2.0; // Amplified
    color.r = textureLod(SCREEN_TEXTURE, SCREEN_UV - aberration_offset, 0.0).r;
    color.b = textureLod(SCREEN_TEXTURE, SCREEN_UV + aberration_offset, 0.0).b;
    
    // Pulsing vignette - modulated by radial mask
    float vignette_pulse = sin(time * vignette_pulse_speed) * 0.1 + 0.9;
    float vignette = 1.0 - length(uv - 0.5) * vignette_strength * vignette_pulse;
    vignette = clamp(vignette, 0.7, 1.0);
    // Blend original color with vignette effect based on amplified radial mask
    color.rgb = mix(color.rgb, color.rgb * vignette, radial_mask * 1.5);
    
    // Random frame freeze effect - modulated by amplified radial mask
    float noise = fract(sin(dot(uv + time, vec2(12.9898, 78.233))) * 43758.5453);
    if (noise < freeze_chance * radial_mask * 2.0) {
        // Create freeze by sampling from a slightly earlier time
        vec4 frozen_color = textureLod(SCREEN_TEXTURE, SCREEN_UV, 0.0);
        color = mix(color, frozen_color, freeze_duration * radial_mask * 1.5);
    }
    
    COLOR = color;
}

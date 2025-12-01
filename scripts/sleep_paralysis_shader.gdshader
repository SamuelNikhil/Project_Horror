shader_type canvas_item;

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform float time;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float shadow_flash : hint_range(0.0, 1.0) = 0.0;
uniform float screen_shake : hint_range(0.0, 1.0) = 0.0;
uniform float aberration_strength : hint_range(0.0, 0.02) = 0.005;

void fragment() {
    vec2 uv = SCREEN_UV;
    vec4 color = textureLod(SCREEN_TEXTURE, uv, 0.0);

    // Screen shake effect
    if (screen_shake > 0.0) {
        float shake_amount = screen_shake * 0.01;
        vec2 shake_offset = vec2(
            sin(time * 50.0) * shake_amount,
            cos(time * 47.0) * shake_amount
        );
        uv += shake_offset;
        color = textureLod(SCREEN_TEXTURE, uv, 0.0);
    }

    // Chromatic aberration (increases with intensity)
    float current_aberration = aberration_strength * (1.0 + intensity * 2.0);
    vec2 aberration_offset = vec2(current_aberration, 0.0);
    color.r = textureLod(SCREEN_TEXTURE, uv - aberration_offset, 0.0).r;
    color.b = textureLod(SCREEN_TEXTURE, uv + aberration_offset, 0.0).b;

    // Shadow flash effect
    if (shadow_flash > 0.0) {
        float shadow_noise = sin(uv.x * 100.0 + time * 20.0) * sin(uv.y * 100.0 + time * 15.0);
        shadow_noise = (shadow_noise + 1.0) * 0.5; // 0 to 1
        color.rgb = mix(color.rgb, vec3(0.0), shadow_flash * shadow_noise * 0.7);
    }

    // Breathing vignette effect
    float breath_speed = 0.5 + intensity * 0.5; // Faster breathing as intensity increases
    float breath = sin(time * breath_speed) * 0.1 + 0.9;
    float vignette = 1.0 - length(uv - 0.5) * (0.3 + intensity * 0.4) * breath;
    vignette = clamp(vignette, 0.5, 1.0);
    color.rgb *= vignette;

    // Subtle color distortion
    if (intensity > 0.3) {
        float distortion = sin(uv.y * 10.0 + time * 2.0) * 0.02 * intensity;
        color.g += distortion;
        color.b -= distortion * 0.5;
    }

    // Random static effect (increases with intensity)
    float static_noise = fract(sin(dot(uv + time * 0.1, vec2(12.9898, 78.233))) * 43758.5453);
    if (static_noise < intensity * 0.05) {
        color.rgb += vec3(0.1) * intensity;
    }

    COLOR = color;
}

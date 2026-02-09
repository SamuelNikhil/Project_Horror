shader_type canvas_item;

uniform float strength : hint_range(0.0, 1.0) = 0.5;
uniform float radius : hint_range(0.0, 1.0) = 0.8;
uniform float rgb_intensity : hint_range(0.0, 1.0) = 0.3;

void fragment() {
    vec2 uv = UV;
    vec2 center_offset = uv - vec2(0.5);
    float dist = length(center_offset);
    
    // Vignette falloff: center is transparent (0), edges are opaque
    float vignette = 1.0 - smoothstep(radius, 1.0, dist);
    vignette = pow(vignette, 2.0);
    
    // Calculate alpha: center is 0% (fully transparent), edges are 40%
    float alpha = vignette * strength * 0.4;
    
    // RGB chromatic aberration effect only at edges (where vignette is strong)
    float edge_factor = vignette;  // Strong at edges, weak at center
    
    // Sample RGB channels with slight offset for chromatic effect
    vec2 uv_r = uv + center_offset * 0.02 * edge_factor * rgb_intensity;
    vec2 uv_g = uv;
    vec2 uv_b = uv - center_offset * 0.02 * edge_factor * rgb_intensity;
    
    float r = texture(TEXTURE, uv_r).r;
    float g = texture(TEXTURE, uv_g).g;
    float b = texture(TEXTURE, uv_b).b;
    
    // Blend original color with RGB effect at edges
    vec3 rgb_effect = mix(vec3(0.0), vec3(r, g, b), edge_factor * rgb_intensity);
    
    COLOR = vec4(rgb_effect, alpha);
}

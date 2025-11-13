shader_type canvas_item;

uniform float strength : hint_range(0.0, 1.0) = 0.5;
uniform float radius : hint_range(0.0, 1.0) = 0.8;

void fragment() {
    vec2 uv = UV;
    float dist = distance(uv, vec2(0.5));
    float vignette = 1.0 - smoothstep(radius, 1.0, dist);
    vignette = pow(vignette, 2.0);
    COLOR = vec4(0.0, 0.0, 0.0, vignette * strength);
}

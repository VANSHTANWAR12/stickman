shader_type canvas_item;
render_mode unshaded;

uniform float strength : hint_range(0.0, 1.0) = 0.23;

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * vec2(1.25, 0.9);
	float rim = smoothstep(0.26, 0.72, length(centered));
	COLOR = vec4(0.035, 0.025, 0.085, strength * rim);
}

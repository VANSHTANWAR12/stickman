shader_type canvas_item;
render_mode unshaded;

uniform bool animate_scene = true;

float hash_cell(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 center = (UV - vec2(0.5, 0.42)) * vec2(1.15, 0.82);
	float vignette = smoothstep(0.13, 0.67, length(center));
	float horizon = exp(-pow((UV.y - 0.39) * 3.6, 2.0));
	float bottom = smoothstep(0.52, 1.0, UV.y);
	vec3 navy = mix(vec3(0.06, 0.10, 0.18), vec3(0.025, 0.037, 0.075), vignette);
	float shade = clamp(0.37 - horizon * 0.13 + vignette * 0.40 + bottom * 0.18, 0.0, 0.92);
	vec2 shifted = UV * vec2(39.0, 23.0) + vec2(0.0, animate_scene ? TIME * 0.18 : 0.0);
	vec2 cell = floor(shifted);
	float seed = hash_cell(cell);
	vec2 dot_at = vec2(seed, hash_cell(cell + vec2(9.0, 17.0))) * 0.7 + 0.15;
	float speck = 1.0 - smoothstep(0.021, 0.077, distance(fract(shifted), dot_at));
	float spark = speck * step(0.86, seed) * 0.29;
	COLOR = vec4(mix(navy, vec3(0.97, 0.74, 0.43), spark), shade + spark * 0.25);
}

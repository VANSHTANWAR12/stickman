shader_type canvas_item;
render_mode unshaded;

uniform bool animate_scene = true;
varying vec2 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	float height = clamp((local_position.y - 13.0) / 83.0, 0.0, 1.0);
	vec3 metal = mix(vec3(1.0, 0.91, 0.66), vec3(0.55, 0.30, 0.12), height);
	metal += vec3(0.24, 0.18, 0.09) * exp(-pow((height - 0.48) * 27.0, 2.0));
	if (animate_scene) {
		float pass_x = mod(TIME * 0.32, 1.7) - 0.3;
		float gleam = exp(-pow((local_position.x / 165.0 - height * 0.29 - pass_x) * 22.0, 2.0));
		metal += vec3(0.26, 0.23, 0.18) * gleam;
	}
	COLOR.rgb *= metal;
}

shader_type canvas_item;
render_mode unshaded;

uniform vec4 fighter_tint : source_color = vec4(0.47, 0.96, 0.83, 1.0);
uniform float impact_light : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 pixel = texture(TEXTURE, UV);
	float lightness = dot(pixel.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 ink = mix(pixel.rgb, fighter_tint.rgb * (0.28 + 0.76 * lightness), 0.67);
	vec3 accent = mix(ink, vec3(1.0), 0.76 * impact_light);
	COLOR = vec4(accent, pixel.a);
}

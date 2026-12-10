shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec4 shadow_color : source_color = vec4(0.025, 0.035, 0.03, 0.30);

void fragment() {
	vec2 centered_uv = UV * 2.0 - vec2(1.0);
	float edge_fade = 1.0 - smoothstep(0.52, 1.0, length(centered_uv));
	ALBEDO = shadow_color.rgb;
	ALPHA = shadow_color.a * edge_fade;
}

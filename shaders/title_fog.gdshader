shader_type canvas_item;
// Low drifting formalin haze over the title background: two scrolling layers of
// seamless noise, weighted toward the bottom of the screen.

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 fog_color : source_color = vec4(0.55, 0.68, 0.56, 1.0);
uniform float density = 0.32;
uniform vec2 speed_a = vec2(0.012, 0.002);
uniform vec2 speed_b = vec2(-0.007, 0.001);
uniform float horizon = 0.48;

void fragment() {
	vec2 uv = UV * vec2(1.6, 0.9);
	float n1 = texture(noise, uv + TIME * speed_a).r;
	float n2 = texture(noise, uv * 1.7 + vec2(0.37, 0.11) + TIME * speed_b).r;
	float n = smoothstep(0.32, 0.86, n1 * 0.62 + n2 * 0.48);
	float mask = smoothstep(horizon, 1.0, UV.y);
	COLOR = vec4(fog_color.rgb, n * mask * density);
}

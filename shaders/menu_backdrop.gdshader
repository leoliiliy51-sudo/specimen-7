shader_type canvas_item;
// Blurred, darkened copy of the screen behind full-screen menus.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform float radius = 3.2;
uniform vec4 tint : source_color = vec4(0.012, 0.024, 0.022, 0.6);

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * radius * amount;
	vec3 acc = vec3(0.0);
	float wsum = 0.0;
	for (int x = -3; x <= 3; x++) {
		for (int y = -3; y <= 3; y++) {
			float w = exp(-float(x * x + y * y) / 7.0);
			acc += textureLod(screen_tex, SCREEN_UV + vec2(float(x), float(y)) * px, 1.5 * amount).rgb * w;
			wsum += w;
		}
	}
	vec3 c = acc / wsum;
	// slight vignette so the panel reads as lit from the desk lamp
	float vig = smoothstep(1.15, 0.35, length(SCREEN_UV - vec2(0.5)) * 1.4);
	c = mix(c, tint.rgb, tint.a * amount);
	c *= mix(1.0, 0.65 + 0.35 * vig, amount);
	COLOR = vec4(c, amount);
}

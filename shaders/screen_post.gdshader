shader_type canvas_item;
// Full-screen post effect for Hotel Amour.
// Driven by ScreenFX from GameState: Wonderland tint, encroachment (vignette,
// chromatic aberration, grain, desaturation) and the 05:30 heartbeat pulse.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float vignette = 0.22;
uniform float vignette_softness = 0.5;
uniform vec4 vignette_color : source_color = vec4(0.03, 0.0, 0.05, 1.0);
uniform float aberration = 0.0;      // in pixels at the screen edge
uniform float grain = 0.025;
uniform vec4 tint : source_color = vec4(0.62, 0.42, 1.0, 1.0);
uniform float tint_amount = 0.0;
uniform float saturation = 1.0;
uniform float pulse = 0.0;           // 0..1 crimson heartbeat at the edges
uniform float glitch = 0.0;          // 0..1 horizontal slice jitter
// mood of the current speaker's expression (ScreenFX.set_mood)
uniform vec4 mood_tint : source_color = vec4(1.0);
uniform float mood_amount = 0.0;
uniform vec4 mood_vignette_color : source_color = vec4(0.03, 0.0, 0.05, 1.0);
uniform float mood_vignette = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;

	if (glitch > 0.001) {
		float band = floor(uv.y * 48.0);
		float t = floor(TIME * 24.0);
		float r = hash(vec2(band, t));
		if (r < glitch * 0.35) {
			uv.x += (hash(vec2(t, band)) - 0.5) * 0.06 * glitch;
		}
	}

	vec2 dir = uv - vec2(0.5);
	float dist = length(dir * vec2(1.0, 0.78));

	vec3 col;
	float ab = aberration + glitch * 6.0;
	if (ab > 0.01) {
		vec2 off = normalize(dir + 1e-5) * ab * px * smoothstep(0.1, 0.75, dist) * 1.6;
		col.r = texture(screen_tex, uv + off).r;
		col.g = texture(screen_tex, uv).g;
		col.b = texture(screen_tex, uv - off).b;
	} else {
		col = texture(screen_tex, uv).rgb;
	}

	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, saturation);
	col = mix(col, col * tint.rgb * 1.45, tint_amount);
	// mood: a colour cast that leaves the brightest parts (text, highlights) almost alone
	col = mix(col, col * mood_tint.rgb * 1.25, mood_amount * (1.0 - smoothstep(0.55, 0.95, lum)));

	float v = smoothstep(0.78 - vignette_softness, 0.92, dist) * vignette;
	float mv = smoothstep(0.78 - vignette_softness, 0.95, dist) * mood_vignette;
	vec3 vcol = mix(mix(vignette_color.rgb, mood_vignette_color.rgb, clamp(mood_vignette * 4.0, 0.0, 1.0)), vec3(0.42, 0.0, 0.06), pulse);
	float edge = clamp(v + mv + pulse * smoothstep(0.3, 0.9, dist) * 0.55, 0.0, 1.0);
	col = mix(col, vcol, edge);

	col += (hash(uv * 977.0 + fract(TIME * 13.0)) - 0.5) * grain;
	COLOR = vec4(col, 1.0);
}

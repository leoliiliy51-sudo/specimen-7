shader_type canvas_item;
// Location change for dialogue scenes: the old place drifts away (slow push-in,
// dims) while the new one settles in (pull-back), joined by an organic ink-like
// dissolve with a faint gold rim, and a short dip toward midnight violet.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D previous_background : source_color, hint_default_transparent;
uniform sampler2D next_background : source_color, hint_default_transparent;
uniform float feather = 0.3;
uniform vec4 dip_color : source_color = vec4(0.07, 0.04, 0.13, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.82, 0.48, 1.0);
uniform vec2 origin = vec2(0.5, 0.55);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; }
	return v;
}

void fragment() {
	float p = progress;
	float e = p * p * (3.0 - 2.0 * p);                       // smoothstep easing
	vec2 aspect = vec2(16.0 / 9.0, 1.0);
	// camera drift: old pushes in, new settles from slightly closer
	vec2 uv_old = origin + (UV - origin) / (1.0 + 0.06 * e);
	vec2 uv_new = origin + (UV - origin) / (1.06 - 0.06 * e);
	vec4 old_c = texture(previous_background, uv_old);
	vec4 new_c = texture(next_background, uv_new);
	// organic reveal: soft noise field biased so it spreads outward from the origin
	// spread the field over 0..1 so the reveal takes the whole fade
	float n = clamp((fbm(UV * aspect * 3.2) - 0.5) * 1.8 + 0.5, 0.0, 1.0);
	float d = clamp(length((UV - origin) * aspect) / 0.95, 0.0, 1.0);
	float field = n * 0.5 + d * 0.5;
	// reveal runs on near-linear time so the dissolve is spread over the whole fade
	float r = mix(p, e, 0.35);
	float t = r * (1.0 + 2.0 * feather) - feather;
	float blend = smoothstep(field - feather, field + feather, t);
	vec4 col = mix(old_c, new_c, blend);
	// a thin warm glow riding the dissolve edge
	float rim = smoothstep(feather, 0.0, abs(t - field)) * (1.0 - abs(2.0 * r - 1.0));
	col.rgb += rim_color.rgb * rim * 0.18;
	// brief dip toward midnight violet at mid-transition
	float dip = sin(3.14159 * e) * 0.3;
	col.rgb = mix(col.rgb, dip_color.rgb, dip);
	COLOR = col;
}

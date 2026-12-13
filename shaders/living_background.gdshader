shader_type canvas_item;
// A background that is a place, not a photo: the untouched picture drifts like
// a held camera, leans a little towards whoever speaks, and the room's own light
// sources glow, flicker or move over it (additive light only, the art underneath
// is never repainted). After "web-visual-novel / living-stage" (kosj/sklls).

uniform float zoom = 1.045;            // headroom for the drift
uniform vec2 drift = vec2(0.0);        // in UV, set from the script
uniform vec2 focus = vec2(0.0);        // in UV, leaning towards the speaker

// up to two glowing lights (centre and radius in UV, x scaled by aspect)
uniform vec2 glow_a_pos = vec2(0.5);
uniform float glow_a_r = 0.0;
uniform vec4 glow_a_col : source_color = vec4(1.0);
uniform float glow_a_amount = 0.0;
uniform vec2 glow_b_pos = vec2(0.5);
uniform float glow_b_r = 0.0;
uniform vec4 glow_b_col : source_color = vec4(1.0);
uniform float glow_b_amount = 0.0;

// a cone of light from above (night ward); x positions at top and bottom
uniform vec4 cone = vec4(0.48, 0.0, 0.15, 0.83);   // top_x, top_w, bottom_left, bottom_right
uniform vec4 cone_col : source_color = vec4(0.85, 0.95, 1.0, 1.0);
uniform float cone_amount = 0.0;

// slow light shafts (study / lab), angle in radians, strength 0..1
uniform float rays_amount = 0.0;
uniform float rays_angle = 0.5;
uniform vec4 rays_col : source_color = vec4(1.0, 0.98, 0.92, 1.0);
uniform vec2 rays_from = vec2(1.0, 0.0);

uniform float vignette = 0.0;

// time of day (evening / night / dawn), applied to the picture before the room's lights:
// the whole picture is darkened and tinted, and the window glass is darkened further
uniform vec4 grade : source_color = vec4(1.0);     // multiply
uniform float grade_amount = 0.0;
uniform vec4 window_rect = vec4(0.0);              // x0, y0, x1, y1 in UV (glass only)
uniform vec4 window_col : source_color = vec4(0.05, 0.08, 0.18, 1.0);
uniform float window_amount = 0.0;

float hash(float n) { return fract(sin(n) * 43758.5453); }
float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void fragment() {
	vec2 uv = (UV - 0.5) / zoom + 0.5 + drift + focus;
	vec3 col = texture(TEXTURE, uv).rgb;
	float aspect = 16.0 / 9.0;
	if (window_amount > 0.0) {
		float wx = smoothstep(window_rect.x - 0.004, window_rect.x + 0.004, uv.x) * (1.0 - smoothstep(window_rect.z - 0.004, window_rect.z + 0.004, uv.x));
		float wy = smoothstep(window_rect.y - 0.004, window_rect.y + 0.004, uv.y) * (1.0 - smoothstep(window_rect.w - 0.004, window_rect.w + 0.004, uv.y));
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		// only the sky in the glass, not the frame or the pots on the sill
		float sky = smoothstep(0.03, 0.15, col.b - col.r);
		col = mix(col, window_col.rgb * (0.6 + 0.8 * lum), wx * wy * sky * window_amount);
	}
	col = mix(col, col * grade.rgb, grade_amount);

	vec2 da = (UV - glow_a_pos) * vec2(aspect, 1.0);
	col += glow_a_col.rgb * glow_a_amount * exp(-dot(da, da) / max(glow_a_r * glow_a_r, 1e-5));
	vec2 db = (UV - glow_b_pos) * vec2(aspect, 1.0);
	col += glow_b_col.rgb * glow_b_amount * exp(-dot(db, db) / max(glow_b_r * glow_b_r, 1e-5));

	if (cone_amount > 0.0) {
		float y = UV.y;
		float l = mix(cone.x - cone.y * 0.5, cone.z, y);
		float r = mix(cone.x + cone.y * 0.5, cone.w, y);
		float inside = smoothstep(l - 0.02, l + 0.03, UV.x) * (1.0 - smoothstep(r - 0.03, r + 0.02, UV.x));
		col += cone_col.rgb * cone_amount * inside * (0.55 + 0.45 * (1.0 - y));
	}

	if (rays_amount > 0.0) {
		vec2 d = UV - rays_from;
		float along = dot(d, vec2(cos(rays_angle), sin(rays_angle)));
		float across = dot(d, vec2(-sin(rays_angle), cos(rays_angle)));
		float bands = noise1(across * 22.0 + TIME * 0.07) * noise1(across * 7.0 - TIME * 0.04 + 3.0);
		float fade = exp(-max(along, 0.0) * 1.6) * smoothstep(0.0, 0.15, along);
		col += rays_col.rgb * rays_amount * bands * fade;
	}

	if (vignette > 0.0) {
		vec2 v = (UV - 0.5) * vec2(1.0, 0.8);
		col *= 1.0 - vignette * smoothstep(0.35, 0.85, length(v) * 1.4);
	}
	COLOR = vec4(col, 1.0);
}

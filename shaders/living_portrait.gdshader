shader_type canvas_item;
// Makes a single, untouched character illustration breathe and move its head.
//
// No pixels are painted or replaced: every output pixel samples the original
// sprite a few pixels away (an inverse warp), so the art itself is unchanged.
// After "web-visual-novel / living-stage" (kosj/sklls): breathing lifts only the
// shoulders and chest (the waist stays put), the head turns about the neck and
// lags behind its own target, and a rim of scene light runs along the outline.
//
// All positions are in sprite pixels. Motion values come from amour_portrait.gd.

uniform vec2 neck = vec2(576.0, 470.0);     // pivot of the head
uniform float shoulder_y = 560.0;            // breathing is strongest here ...
uniform float waist_y = 1150.0;              // ... and zero here
uniform float head_r = 170.0;                // head radius (for the small sideways turn)

uniform float breath = 0.0;                  // px the shoulders are lifted (+ = up)
uniform float head_roll = 0.0;               // radians
uniform vec2 head_shift = vec2(0.0);         // px; x: turning, y: nodding (+ = down)

uniform vec4 light_tint : source_color = vec4(1.0);
uniform float light_tint_amount = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0);
uniform float rim_amount = 0.0;
uniform vec2 rim_dir = vec2(-0.7, -0.7);     // towards the light
uniform float rim_width = 7.0;               // px

varying vec4 modulate;

void vertex() {
	modulate = COLOR;
}

vec2 warp(vec2 p) {
	// where the pixel shown at p comes from
	vec2 src = p;
	// head: rotate and shift everything above the neck, fading out below it
	float hw = 1.0 - smoothstep(neck.y - 70.0, neck.y + 50.0, p.y);
	if (hw > 0.0) {
		vec2 d = p - neck;
		float a = -head_roll * hw;
		vec2 r = vec2(d.x * cos(a) - d.y * sin(a), d.x * sin(a) + d.y * cos(a));
		src = neck + r;
		// turning: the face moves more than the back of the head
		float face = exp(-dot(p - (neck - vec2(0.0, head_r * 1.1)), p - (neck - vec2(0.0, head_r * 1.1))) / (head_r * head_r * 1.6));
		src -= vec2(head_shift.x * (0.5 + 0.5 * face), head_shift.y) * hw;
	}
	// breathing: lift shoulders + everything above, fading to nothing at the waist
	float bw = 1.0 - smoothstep(shoulder_y, waist_y, p.y);
	src.y += breath * bw;
	return src;
}

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 p = UV * size;
	vec2 s = warp(p);
	vec2 suv = s / size;
	vec4 c = vec4(0.0);
	if (suv.x >= 0.0 && suv.y >= 0.0 && suv.x <= 1.0 && suv.y <= 1.0) {
		c = texture(TEXTURE, suv);
	}
	// scene light: tint the figure towards the room's light, keep skin readable
	c.rgb = mix(c.rgb, c.rgb * light_tint.rgb, light_tint_amount);
	// rim light: bright where the figure ends on the light's side
	if (rim_amount > 0.0 && c.a > 0.0) {
		vec2 o = normalize(rim_dir) * rim_width / size;
		float out_a = texture(TEXTURE, suv + o).a;
		float out_b = texture(TEXTURE, suv + o * 2.0).a;
		float rim = c.a * (1.0 - min(out_a, out_b));
		c.rgb += rim_color.rgb * rim * rim_amount;
	}
	COLOR = c * modulate;
}

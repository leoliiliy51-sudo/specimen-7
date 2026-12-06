shader_type canvas_item;
// Clock-hand wipe: the frozen old frame is swept away clockwise from 12 o'clock,
// with a glowing gold hand at the sweep edge. progress 0 = old frame fully
// visible, 1 = fully revealed.

uniform sampler2D old_frame : source_color, filter_linear;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float feather = 0.025;
uniform vec2 center = vec2(0.5, 0.5);
uniform float aspect = 1.7777778;
uniform vec4 hand_color : source_color = vec4(1.0, 0.83, 0.48, 1.0);

void fragment() {
	vec2 d = (UV - center) * vec2(aspect, 1.0);
	// angle measured clockwise from 12 o'clock, normalised to 0..1
	float a = atan(d.x, -d.y) / 6.2831853;
	if (a < 0.0) {
		a += 1.0;
	}
	float keep = smoothstep(progress - feather, progress, a);
	vec4 old = texture(old_frame, UV);

	float active = step(0.0005, progress) * step(progress, 0.9995);
	float hand = (1.0 - smoothstep(0.0, feather * 0.8, abs(a - progress))) * active;
	// the hand fades toward the centre and is brightest at mid radius
	float r = length(d);
	hand *= smoothstep(0.0, 0.08, r);

	vec3 col = mix(old.rgb, hand_color.rgb, hand * 0.85);
	COLOR = vec4(col, clamp(max(keep, hand * 0.95), 0.0, 1.0));
}

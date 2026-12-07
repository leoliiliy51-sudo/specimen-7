shader_type canvas_item;
// Logo text reveal + cold light sweep, applied per Label.
// `width`/`height` are the label size in local pixels (set from script).
// reveal: 0 = hidden, 1 = fully shown (soft left→right wipe with a rising edge)
// sweep:  position of the diagonal light band in 0..1 across the label (<0 or >1 = off)
// gradient: vertical cold-white gradient fill amount (0 = keep font colour)

uniform float width = 800.0;
uniform float height = 120.0;
uniform float reveal = 1.0;
uniform float softness = 0.18;
uniform float sweep = -1.0;
uniform float sweep_width = 0.09;
uniform float gradient = 0.0;
uniform vec4 top_color : source_color = vec4(0.97, 1.0, 1.0, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.55, 0.80, 0.88, 1.0);

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec4 c = COLOR;
	float u = local_pos.x / max(width, 1.0);
	float v = clamp(local_pos.y / max(height, 1.0), 0.0, 1.0);
	// soft wipe; the edge is slightly slanted so the reveal feels like light, not a mask
	float edge = reveal * (1.0 + softness) - softness;
	float shown = smoothstep(edge + softness, edge, u + (v - 0.5) * 0.06);
	if (gradient > 0.0) {
		vec3 g = mix(top_color.rgb, bottom_color.rgb, smoothstep(0.15, 0.95, v));
		c.rgb = mix(c.rgb, g * max(c.r, max(c.g, c.b)), gradient);
	}
	// fresh edge glows briefly while revealing
	float rim = smoothstep(softness, 0.0, abs(u - edge - softness * 0.5)) * step(reveal, 0.999);
	c.rgb += vec3(0.55, 0.95, 1.0) * rim * 0.6;
	// diagonal sweep of light
	float d = abs(u - sweep + (v - 0.5) * 0.12);
	float band = smoothstep(sweep_width, 0.0, d);
	c.rgb += vec3(0.85, 0.97, 1.0) * band * 0.85;
	c.a *= shown;
	COLOR = c;
}

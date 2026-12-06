shader_type canvas_item;
// Frosted, darkened copy of the game behind an overlay menu.
// `amount` 0..1 animates blur, darkening and the cold formalin tint together.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float radius = 7.0;
uniform vec3 tint : source_color = vec3(0.24, 0.30, 0.27);
uniform float darken = 0.5;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * radius * amount;
	float lod = 2.2 * amount;
	vec3 c = textureLod(screen_tex, SCREEN_UV, lod).rgb * 0.2;
	c += textureLod(screen_tex, SCREEN_UV + vec2( px.x, 0.0), lod).rgb * 0.1;
	c += textureLod(screen_tex, SCREEN_UV + vec2(-px.x, 0.0), lod).rgb * 0.1;
	c += textureLod(screen_tex, SCREEN_UV + vec2(0.0,  px.y), lod).rgb * 0.1;
	c += textureLod(screen_tex, SCREEN_UV + vec2(0.0, -px.y), lod).rgb * 0.1;
	c += textureLod(screen_tex, SCREEN_UV + px * 1.6, lod).rgb * 0.1;
	c += textureLod(screen_tex, SCREEN_UV - px * 1.6, lod).rgb * 0.1;
	c += textureLod(screen_tex, SCREEN_UV + vec2(px.x, -px.y) * 1.6, lod).rgb * 0.1;
	c += textureLod(screen_tex, SCREEN_UV + vec2(-px.x, px.y) * 1.6, lod).rgb * 0.1;
	float luma = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 graded = mix(c, vec3(luma) * tint * 2.2, 0.45);
	graded *= mix(1.0, 1.0 - darken, amount);
	// soft vignette so the menu sits in a pool of light
	float v = smoothstep(0.95, 0.25, distance(UV, vec2(0.5, 0.48)));
	graded *= mix(1.0, mix(0.55, 1.0, v), amount);
	COLOR = vec4(mix(c, graded, amount), 1.0);
}

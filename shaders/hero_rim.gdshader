shader_type canvas_item;
// Hero emphasis: warm rim outline + saturation/brightness lift so the hero
// pops against the busy temple background. Extra saturation on orange (scarf).

uniform vec4 outline_color : source_color = vec4(1.0, 0.82, 0.5, 0.95);
uniform float outline_width = 1.0;
uniform float saturation_boost = 1.3;
uniform float brightness_boost = 1.14;

void fragment() {
	vec4 col = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE * outline_width;
	float a = 0.0;
	a = max(a, texture(TEXTURE, UV + vec2(px.x, 0.0)).a);
	a = max(a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a);
	a = max(a, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
	a = max(a, texture(TEXTURE, UV - vec2(0.0, px.y)).a);
	a = max(a, texture(TEXTURE, UV + px).a);
	a = max(a, texture(TEXTURE, UV - px).a);
	a = max(a, texture(TEXTURE, UV + vec2(px.x, -px.y)).a);
	a = max(a, texture(TEXTURE, UV + vec2(-px.x, px.y)).a);

	float lum = dot(col.rgb, vec3(0.299, 0.587, 0.114));
	vec3 sat = mix(vec3(lum), col.rgb, saturation_boost);
	// Orange scarf: strong red, mid green, low blue -> push saturation harder
	float orange = smoothstep(0.35, 0.6, col.r) * smoothstep(0.55, 0.25, col.g) * smoothstep(0.45, 0.15, col.b);
	sat = mix(sat, mix(vec3(lum), col.rgb, 1.85), orange * 0.65);
	col.rgb = sat * brightness_boost;

	if (col.a < 0.5 && a > 0.5) {
		COLOR = outline_color;
	} else {
		COLOR = col;
	}
}

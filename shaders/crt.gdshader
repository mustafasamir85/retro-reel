shader_type canvas_item;
// CRT overlay: scanlines + vignette + VHS glitch (uniform driven by TimeSys.glitch)
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform float glitch : hint_range(0.0, 1.0) = 0.0;
uniform float scanline_strength : hint_range(0.0, 1.0) = 0.22;

float hash(float n) { return fract(sin(n) * 43758.5453); }

void fragment() {
	vec2 uv = UV;
	// VHS tracking glitch: horizontal band shift + noise, scaled by glitch
	float band = step(0.92, hash(floor(uv.y * 24.0) + floor(TIME * 18.0)));
	uv.x += band * glitch * 0.03 * (hash(floor(TIME * 24.0)) - 0.5) * 2.0;
	uv.x += sin(uv.y * 90.0 + TIME * 30.0) * 0.0015 * glitch;
	// Chromatic aberration grows with glitch
	float ca = 0.0012 + glitch * 0.004;
	vec3 col;
	col.r = texture(screen_tex, uv + vec2(ca, 0.0)).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - vec2(ca, 0.0)).b;
	// Scanlines
	float scan = sin(uv.y * 720.0) * 0.5 + 0.5;
	col *= 1.0 - scanline_strength * scan;
	// Rolling tracking bar during rewind
	float bar = smoothstep(0.06, 0.0, abs(fract(uv.y + TIME * 0.35) - 0.5) - 0.44);
	col += vec3(0.10, 0.16, 0.16) * bar * glitch;
	// Vignette
	vec2 d = uv - 0.5;
	col *= 1.0 - dot(d, d) * 0.55;
	COLOR = vec4(col, 1.0);
}

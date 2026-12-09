shader_type spatial;
render_mode specular_disabled;
uniform vec4 clay : source_color = vec4(0.58, 0.28, 0.17, 1.0);
varying vec2 slope;
void vertex() {
	slope = VERTEX.xz;
}
void fragment() {
	float row = floor(slope.y / 0.30);
	float tile = slope.x / 0.22 + mod(row, 2.0) * 0.5;
	float fade = 1.0 - smoothstep(0.10, 0.48, max(fwidth(tile), fwidth(slope.y / 0.30)));
	float groove = smoothstep(0.00, 0.13, fract(tile));
	float lip = smoothstep(0.01, 0.13, fract(slope.y / 0.30));
	float variation = fract(sin(dot(vec2(floor(tile), row), vec2(12.9898, 78.233))) * 43758.54);
	ALBEDO = clay.rgb * mix(0.94, 0.67 + 0.12 * groove + 0.13 * lip + 0.15 * variation, fade);
	ROUGHNESS = 0.94;
}

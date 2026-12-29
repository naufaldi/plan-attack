shader_type canvas_item;
render_mode unshaded;

// A nine-pixel aperture. Vertex red carries the tick-quantized charge.
// Keep the corners clear so the steel lip remains visible at full heat.
void fragment() {
	vec2 p = abs(floor(UV * 9.0) - 4.0);
	float ring = max(p.x, p.y) + 0.5 * min(p.x, p.y);
	float heat = COLOR.r;
	float mask = step(ring, 2.0 + heat * 2.5);
	float core = step(ring, heat * 3.0);
	vec3 ember = mix(vec3(1.0, 0.24, 0.10), vec3(1.0, 0.67, 0.37), heat);
	COLOR = vec4(mix(ember, vec3(1.0, 0.99, 0.90), core), mask);
}

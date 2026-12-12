shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec3 base_color : source_color = vec3(0.08, 0.18, 0.08);
uniform vec3 tip_color : source_color = vec3(0.22, 0.34, 0.12);
uniform float wind_strength = 0.10;

varying float blade_t;

void vertex() {
	blade_t = UV.y;
	float phase = COLOR.r * 6.2831853;
	float speed = 1.6 + COLOR.g * 0.5;
	float wave = sin(TIME * speed + phase) + 0.35 * sin(TIME * speed * 2.1 + phase * 1.7);
	float bend = wave * wind_strength * UV.y * UV.y;
	VERTEX.x += bend;
	VERTEX.z += bend * 0.55;
}

void fragment() {
	float t = smoothstep(0.0, 1.0, blade_t);
	ALBEDO = mix(base_color, tip_color, t);
	ALBEDO *= 0.90 + COLOR.b * 0.18;
	ROUGHNESS = 0.92;
	SPECULAR = 0.05;
}

shader_type spatial;
render_mode diffuse_burley;

// 松树专用：下部树干棕色，上部针叶绿色。避免白模材质在远处看起来像雪树。
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float trunk = smoothstep(0.8, 3.2, VERTEX.y);
	vec3 bark = vec3(0.16, 0.095, 0.045);
	vec3 needles = vec3(0.07, 0.25, 0.12);
	float variation = 0.88 + 0.12 * sin(world_pos.x * 0.7 + world_pos.z * 0.9);
	ALBEDO = mix(bark, needles * variation, trunk);
	ROUGHNESS = 0.95;
	SPECULAR = 0.08;
}

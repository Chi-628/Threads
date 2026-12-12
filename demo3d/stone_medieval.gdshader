shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// 中世纪石砌建筑：暖灰石灰岩、低对比错缝石块、底部苔藓。
uniform vec4 stone_light : source_color = vec4(0.58, 0.56, 0.49, 1.0);
uniform vec4 stone_dark : source_color = vec4(0.43, 0.43, 0.38, 1.0);
uniform vec4 mortar : source_color = vec4(0.34, 0.34, 0.30, 1.0);
uniform vec4 moss : source_color = vec4(0.20, 0.34, 0.22, 1.0);

varying vec3 world_pos;
varying vec3 world_normal;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// 三平面映射，避免圆柱塔身上的石缝被拉成斜条纹。
	vec3 n = abs(normalize(world_normal));
	vec2 uv;
	if (n.y > max(n.x, n.z)) {
		uv = world_pos.xz;
	} else if (n.x > n.z) {
		uv = world_pos.zy;
	} else {
		uv = world_pos.xy;
	}
	uv *= 3.0;

	vec2 cell = floor(uv);
	vec2 f = fract(uv);
	float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float mortar_mask = smoothstep(0.012, 0.045, edge);

	float block_noise = hash21(cell);
	vec3 stone = mix(stone_dark.rgb, stone_light.rgb, block_noise);
	stone *= 0.94 + value_noise(uv * 5.0) * 0.10;
	vec3 color = mix(mortar.rgb, stone, mortar_mask);
	color *= 0.93 + value_noise(vec2(uv.x * 3.0, uv.y * 0.7)) * 0.12;

	// 底部和朝上的石台长苔藓
	float low = 1.0 - smoothstep(12.0, 24.0, world_pos.y);
	float moss_mask = low * smoothstep(0.32, 0.75, value_noise(world_pos.xz * 0.7));
	moss_mask *= 0.30 + 0.70 * clamp(world_normal.y, 0.0, 1.0);
	color = mix(color, moss.rgb, moss_mask * 0.7);

	ALBEDO = color;
	ROUGHNESS = 0.94;
	SPECULAR = 0.10;
}

shader_type sky;
render_mode use_debanding;

// 塞尔达式天空：柔和青蓝渐变、暖色太阳、缓慢流动的云层。
uniform vec3 zenith_color : source_color = vec3(0.12, 0.37, 0.64);
uniform vec3 horizon_color : source_color = vec3(0.74, 0.85, 0.89);
uniform vec3 ground_color : source_color = vec3(0.34, 0.42, 0.37);
uniform vec3 sun_color : source_color = vec3(1.0, 0.78, 0.46);
uniform vec3 cloud_light : source_color = vec3(1.0, 0.97, 0.91);
uniform vec3 cloud_shadow : source_color = vec3(0.55, 0.64, 0.72);
uniform vec3 sun_dir = vec3(-0.35, 0.62, 0.25);
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.44;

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

float fbm(vec2 p) {
	float value = 0.0;
	float amplitude = 0.5;
	for (int i = 0; i < 5; i++) {
		value += amplitude * value_noise(p);
		p = p * 2.03 + vec2(13.7, 7.1);
		amplitude *= 0.5;
	}
	return value;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float height = dir.y;
	vec3 color = mix(horizon_color, zenith_color, pow(clamp(height, 0.0, 1.0), 0.55));

	if (height < 0.0) {
		color = mix(horizon_color, ground_color, clamp(-height * 4.0, 0.0, 1.0));
	}

	vec3 sun = normalize(sun_dir);
	float sun_dot = max(dot(dir, sun), 0.0);
	color += sun_color * (pow(sun_dot, 900.0) * 4.0 + pow(sun_dot, 8.0) * 0.10);

	// 云层：把视线投影到一个虚拟云平面；地平线附近淡出，避免拉丝。
	if (height > 0.0) {
		vec2 cloud_uv = dir.xz / (height + 0.14) * 0.52;
		cloud_uv += vec2(TIME * 0.0025, TIME * 0.0008);
		float n = fbm(cloud_uv * 1.6);
		float cover = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.20, n);
		float fade = smoothstep(0.0, 0.16, height);
		float lit = smoothstep(0.25, 0.85, n);
		vec3 cloud = mix(cloud_shadow, cloud_light, lit);
		color = mix(color, cloud, cover * fade * 0.60);
	}

	COLOR = color;
}

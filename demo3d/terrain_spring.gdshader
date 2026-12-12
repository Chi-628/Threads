shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

// 春天草地：低处嫩绿、坡面岩石、高处残雪，并沿出生点→高塔画一条土路。
uniform vec4 grass_dark : source_color = vec4(0.07, 0.17, 0.09, 1.0);
uniform vec4 grass_light : source_color = vec4(0.24, 0.39, 0.17, 1.0);
uniform vec4 grass_sun : source_color = vec4(0.44, 0.47, 0.22, 1.0);
uniform vec4 dirt : source_color = vec4(0.34, 0.27, 0.18, 1.0);
uniform vec4 rock : source_color = vec4(0.37, 0.37, 0.33, 1.0);
uniform vec4 snow : source_color = vec4(0.82, 0.88, 0.94, 1.0);
uniform vec4 flower_pink : source_color = vec4(0.98, 0.58, 0.72, 1.0);
uniform vec4 flower_gold : source_color = vec4(1.0, 0.82, 0.30, 1.0);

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

float distance_to_path(vec2 p) {
	vec2 a = vec2(40.0, 112.0);
	vec2 b = vec2(95.0, 70.0);
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return length(p - (a + ab * t));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = world_pos.xz;
	float n = value_noise(p * 0.16) * 0.6
		+ value_noise(p * 0.55) * 0.3
		+ value_noise(p * 1.7) * 0.1;

	vec3 color = mix(grass_dark.rgb, grass_light.rgb, smoothstep(0.28, 0.78, n));
	color = mix(color, grass_sun.rgb, smoothstep(0.72, 0.95, n) * 0.35);

	float slope = 1.0 - clamp(world_normal.y, 0.0, 1.0);
	color = mix(color, rock.rgb, smoothstep(0.28, 0.58, slope) * 0.9);
	color = mix(color, snow.rgb, smoothstep(92.0, 150.0, world_pos.y) * 0.9);

	// 细碎的草色变化，避免大块纯色
	float blades = value_noise(p * 8.0);
	color *= 0.90 + blades * 0.18;
	float fine = value_noise(p * 17.0);
	color *= 0.95 + fine * 0.10;

	// 出生点通往高塔的土路
	float path = distance_to_path(p) + (value_noise(p * 2.1) - 0.5) * 0.35;
	color = mix(color, dirt.rgb, smoothstep(1.5, 0.55, path) * 0.82);

	// 塞尔达式空气透视：远山慢慢偏蓝灰
	float distance_fade = distance(world_pos, CAMERA_POSITION_WORLD);
	color = mix(color, vec3(0.50, 0.62, 0.68), smoothstep(180.0, 900.0, distance_fade) * 0.50);

	// 被拉伸/翻转的三角面：法线朝下时按岩石色处理，并且不反光，避免出现死白色块
	if (world_normal.y < 0.05) {
		color = mix(rock.rgb * 0.75, grass_dark.rgb, 0.35);
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

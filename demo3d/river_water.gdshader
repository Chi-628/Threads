shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// 塞尔达式卡通河流：中间深、岸边浅、岸边白泡沫、顺流亮纹、轻微起伏。
//
// 这个项目跑的是 GL Compatibility（OpenGL），拿不到屏幕深度纹理，
// 所以水深不用 depth_texture：river_carve.gd 把水面网格建在真实水线上，
// UV.x 横跨河面（0 = 左岸水线，1 = 右岸水线），岸边就是 UV.x 接近 0/1 的地方。

uniform vec4 shallow_color : source_color = vec4(0.52, 0.88, 0.93, 0.70);
uniform vec4 deep_color    : source_color = vec4(0.05, 0.34, 0.62, 0.92);
uniform vec4 foam_color    : source_color = vec4(0.95, 0.99, 1.0, 1.0);
uniform vec4 sky_tint      : source_color = vec4(0.64, 0.84, 0.97, 1.0);
uniform float foam_band = 0.16;      // 岸边泡沫带（占河宽比例）
uniform float flow_speed = 0.9;
uniform float ripple_scale = 2.8;
uniform float wave_height = 0.04;
uniform float wave_length = 1.9;
uniform float fresnel_amount = 0.34;

varying vec3 world_pos;
varying float cross_t;

float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x),
	           mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cross_t = UV.x;
	float w = 6.2831853 / wave_length;
	VERTEX.y += sin(world_pos.x * w + TIME * flow_speed) * wave_height
	          + cos(world_pos.z * w * 1.3 + TIME * flow_speed * 1.15) * wave_height;
}

void fragment() {
	// 0 = 河心，1 = 岸边
	float edge = abs(cross_t * 2.0 - 1.0);

	// 深浅：河心深蓝，近岸变浅
	float df = smoothstep(0.05, 0.62, 1.0 - edge);
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, df);

	// 顺流卡通亮纹
	vec2 flow = vec2(world_pos.x, world_pos.z - TIME * flow_speed * 1.7);
	float n1 = vnoise(flow * ripple_scale * 0.42);
	float n2 = vnoise(flow * ripple_scale * 1.1 + vec2(3.7, 1.3));
	float rip = smoothstep(0.66, 0.90, n1 * 0.6 + n2 * 0.4);
	col = mix(col, col * 1.35 + vec3(0.10, 0.12, 0.12), rip * 0.55);

	// 岸边泡沫
	float foam = smoothstep(1.0 - foam_band, 1.0, edge);
	float fn = vnoise(world_pos.xz * 3.2 + vec2(TIME * 0.7, TIME * 0.45));
	foam = clamp(foam * (0.55 + 0.6 * fn), 0.0, 1.0);
	col = mix(col, foam_color.rgb, foam);

	// 掠射角提亮，像天空倒影
	vec3 view = normalize(CAMERA_POSITION_WORLD - world_pos);
	float fres = pow(1.0 - clamp(view.y, 0.0, 1.0), 3.0);
	col = mix(col, sky_tint.rgb, fres * fresnel_amount);

	ALBEDO = col;
	ALPHA = clamp(mix(shallow_color.a, deep_color.a, df) + foam * 0.3, 0.0, 1.0);
}

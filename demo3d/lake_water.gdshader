shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// 中心湖的卡通水面：和河流是同一套配色/波纹/岸边泡沫，
// 区别是水深不靠顶点 UV，而是采样 world_3d.gd 用高度图烘出来的 depth_map。
// （GL Compatibility 下拿不到屏幕深度纹理，所以只能自己烘一张。）

uniform sampler2D depth_map : filter_linear, repeat_disable;
uniform vec2 map_min = vec2(-160.0, -160.0);
uniform vec2 map_size = vec2(320.0, 320.0);
uniform float depth_scale = 14.0;      // depth_map 的 1.0 代表多少米

uniform vec4 shallow_color : source_color = vec4(0.52, 0.88, 0.93, 0.70);
uniform vec4 deep_color    : source_color = vec4(0.05, 0.34, 0.62, 0.92);
uniform vec4 foam_color    : source_color = vec4(0.95, 0.99, 1.0, 1.0);
uniform vec4 sky_tint      : source_color = vec4(0.64, 0.84, 0.97, 1.0);
uniform float foam_depth = 0.60;
uniform float foam_width = 0.60;
uniform float flow_speed = 0.35;
uniform float ripple_scale = 2.2;
uniform float wave_height = 0.025;
uniform float wave_length = 3.2;
uniform float fresnel_amount = 0.38;

varying vec3 world_pos;
varying float depth_m;

float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x),
	           mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p_uv = (world_pos.xz - map_min) / map_size;
	depth_m = texture(depth_map, p_uv).r * depth_scale;
	float w = 6.2831853 / wave_length;
	VERTEX.y += sin(world_pos.x * w + TIME * flow_speed) * wave_height
	          + cos(world_pos.z * w * 1.3 + TIME * flow_speed * 1.15) * wave_height;
}

void fragment() {
	float df = clamp(depth_m / 3.2, 0.0, 1.0);
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, df);

	// 缓流的卡通亮纹
	vec2 flow = vec2(world_pos.x, world_pos.z - TIME * flow_speed * 1.2);
	float n1 = vnoise(flow * ripple_scale * 0.35);
	float n2 = vnoise(flow * ripple_scale * 0.9 + vec2(3.7, 1.3));
	float rip = smoothstep(0.68, 0.90, n1 * 0.6 + n2 * 0.4);
	col = mix(col, col * 1.35 + vec3(0.10, 0.12, 0.12), rip * 0.45);

	// 岸边泡沫：水浅的地方
	float foam = 1.0 - smoothstep(foam_depth, foam_depth + foam_width, depth_m);
	float fn = vnoise(world_pos.xz * 2.6 + vec2(TIME * 0.5, TIME * 0.35));
	foam = clamp(foam * (0.55 + 0.55 * fn), 0.0, 1.0);
	col = mix(col, foam_color.rgb, foam);

	// 掠射角提亮
	vec3 view = normalize(CAMERA_POSITION_WORLD - world_pos);
	float fres = pow(1.0 - clamp(view.y, 0.0, 1.0), 3.0);
	col = mix(col, sky_tint.rgb, fres * fresnel_amount);

	ALBEDO = col;
	ALPHA = clamp(mix(shallow_color.a, deep_color.a, df) + foam * 0.25, 0.0, 1.0);
}

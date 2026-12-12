shader_type canvas_item;

// 一张程序化的黄昏海拉鲁远景，仅用于 Demo 背景。
uniform vec4 sky_top : source_color = vec4(0.055, 0.10, 0.15, 1.0);
uniform vec4 sky_mid : source_color = vec4(0.16, 0.36, 0.38, 1.0);
uniform vec4 sky_low : source_color = vec4(0.94, 0.70, 0.42, 1.0);
uniform vec4 sun_color : source_color = vec4(1.0, 0.88, 0.65, 1.0);

float hill(float x, float base, float amp, float freq, float phase) {
	return base + sin(x * freq + phase) * amp
		+ sin(x * freq * 2.7 + phase * 1.9) * amp * 0.35
		+ sin(x * freq * 6.1 + phase * 0.7) * amp * 0.12;
}

void fragment() {
	vec2 uv = UV;
	float horizon = 0.66;

	// 天空渐变
	vec3 col = mix(sky_top.rgb, sky_mid.rgb, smoothstep(0.0, 0.45, uv.y));
	col = mix(col, sky_low.rgb, smoothstep(0.38, horizon, uv.y) * 0.85);

	// 夕阳光晕
	vec2 sun_pos = vec2(0.74, 0.47);
	vec2 d = vec2((uv.x - sun_pos.x) * 1.7778, uv.y - sun_pos.y);
	float dist = length(d);
	col += sun_color.rgb * (exp(-dist * 7.0) * 0.32 + exp(-dist * 26.0) * 0.55);

	// 远山 / 中景 / 近景三层剪影
	float far_h = hill(uv.x, 0.60, 0.025, 5.0, 0.4);
	col = mix(col, vec3(0.20, 0.34, 0.33), smoothstep(far_h - 0.002, far_h + 0.002, uv.y) * 0.85);

	float mid_h = hill(uv.x, 0.70, 0.03, 3.2, 2.1);
	col = mix(col, vec3(0.10, 0.23, 0.23), smoothstep(mid_h - 0.002, mid_h + 0.002, uv.y));

	float near_h = hill(uv.x, 0.82, 0.025, 7.0, 4.3);
	col = mix(col, vec3(0.035, 0.10, 0.11), smoothstep(near_h - 0.002, near_h + 0.002, uv.y));

	// 地平线薄雾
	float haze = smoothstep(0.44, 0.70, uv.y) * (1.0 - smoothstep(0.72, 0.92, uv.y));
	col = mix(col, vec3(0.85, 0.72, 0.55), haze * 0.10);

	// 暗角
	vec2 v = uv - 0.5;
	col *= 1.0 - dot(v, v) * 0.55;

	COLOR = vec4(col, 1.0);
}

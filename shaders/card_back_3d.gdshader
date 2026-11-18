shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

// 卡片背面：不能复用侧边材质。
// 侧边是「很窄的一条金属」，靠纵向条纹和高菲涅尔就够；
// 背面是一整块大面，用侧边材质会变成一张塑料板。
// 这里照 holo-cards 的 BACK_FRAG：环境带 + 缓慢扫光 + 卡缘高光。

uniform float exposure = 1.0;
uniform vec3 tint_back : source_color = vec3(0.055, 0.065, 0.09);

void fragment() {
	vec3 N = normalize(NORMAL);
	float fres = pow(1.0 - clamp(dot(N, VIEW), 0.0, 1.0), 3.0);
	vec3 R = reflect(-VIEW, N);

	// 竖向环境带：卡片翻面时这条亮带会扫过去
	vec3 env = mix(vec3(0.12, 0.16, 0.26), vec3(0.60, 0.70, 0.90), smoothstep(-0.5, 0.8, R.y));

	// 缓慢的斜向扫光，给静止的背面一点"箔"的味道
	float sweep = pow(0.5 + 0.5 * sin(UV.x * 4.2 + UV.y * 2.1 + N.x * 4.0 + TIME * 0.16), 18.0);

	// 卡缘：只有最外一圈亮，中间保持深色
	vec2 p = (UV - 0.5) * vec2(63.0, 88.0);
	vec2 q = abs(p) - vec2(31.4, 43.9) + 5.04;
	float sd = min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - 5.04;
	// 背面也得是圆角：不然翻到背面时四角会探出一块方角，
	// 看起来像「卡面和卡身不是一个东西」
	if (sd > 0.0) {
		discard;
	}
	float rim = 1.0 - smoothstep(0.0, 1.4, abs(sd));

	vec3 col = tint_back;
	col += env * (0.05 + 0.10 * fres) * exposure;
	col += vec3(0.42, 0.5, 0.78) * sweep * 0.03 * exposure;
	col += vec3(0.64, 0.72, 0.98) * rim * (0.16 + 0.22 * fres);

	ALBEDO = clamp(col, 0.0, 1.0);
	METALLIC = 0.55;
	ROUGHNESS = 0.26;
	SPECULAR = 0.6;
}

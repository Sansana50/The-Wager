shader_type canvas_item;
render_mode unshaded;

// ============================================================
//  卡面镭射（箔面 + 衍射 + 星点）
//
//  和上一版最大的区别：这里会往颜色里写**大于 1.0** 的值，
//  配合 Forward+ 的 hdr_2d + WorldEnvironment glow 做真光晕。
//  Compatibility 渲染器下那些 >1 的值会被直接削平 —— 只剩硬边色带。
//
//  光向按「卡片自己的 uv」算，所以每张卡各自入射角不同，鼠标扫过整排
//  时是卡与卡之间依次反光，而不是整排朝一个方向亮。
// ============================================================

uniform vec4 tint : source_color = vec4(0.84, 0.33, 0.24, 1.0);
uniform vec2 card_size = vec2(200.0, 279.0);
uniform float corner = 12.0;
uniform vec2 light_uv = vec2(0.5, 0.5);
uniform float strength : hint_range(0.0, 3.0) = 1.0;
// source_color 会把 sRGB 归一值转成线性，而底色公式是在 sRGB 空间里定的（和烘贴图那版一致）。
// 不转回去的话卡面会整体发黑 —— 实测：烘贴图 (46,78,106) vs 直接用 (17,48,74)。
uniform float tint_gamma : hint_range(0.3, 2.0) = 1.0;
// 箔层之间的视差：真卡是多层压出来的，层与层之间会差开一点点
uniform float parallax : hint_range(0.0, 0.08) = 0.018;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec3 hue2rgb(float h) {
	vec3 rgb = clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
	return rgb * rgb * (3.0 - 2.0 * rgb);
}

void fragment() {
	vec2 px = UV * card_size;
	vec2 half_size = card_size * 0.5;

	// ---- 圆角遮罩（SDF，比烘图省一个缓存）----
	vec2 q = abs(px - half_size) - (half_size - corner);
	float sd = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner;
	float rounded = smoothstep(1.0, -1.0, sd);

	// ---- 底色：系数和原来的烘贴图一致，改了整个游戏的观感就变了 ----
	vec3 t_rgb = pow(tint.rgb, vec3(tint_gamma));
	vec3 c_top = t_rgb * 0.50 + vec3(0.04, 0.06, 0.05);
	vec3 c_mid = t_rgb * 0.26 + vec3(0.03, 0.04, 0.03);
	vec3 c_bot = t_rgb * 0.13 + vec3(0.02, 0.025, 0.02);
	vec3 col = UV.y < 0.45
		? mix(c_top, c_mid, UV.y / 0.45)
		: mix(c_mid, c_bot, (UV.y - 0.45) / 0.55);

	// ---- 光带：沿「左上→右下」的对角线 ----
	float t = UV.x * 0.55 + UV.y * 0.45;
	float lt = light_uv.x * 0.55 + light_uv.y * 0.45;
	float d = t - lt;
	float band = exp(-pow(d * 8.0, 2.0));   // 主光带
	// 细纹：沿光带垂直方向的密集纹路，读起来像箔面而不是一团光
	band *= 0.93 + 0.07 * sin(d * 120.0);
	float wash = exp(-pow(d * 3.0, 2.0));   // 大范围柔光，给 glow 垫底

	// ---- 三层箔：角度/频率都不同，叠起来才不像一条彩虹带 ----
	vec2 par = (light_uv - vec2(0.5)) * parallax * card_size;
	float g1 = sin(dot(px + par, vec2(0.075, 0.042)) + TIME * 0.55 + tint.r * 6.0);
	float g2 = sin(dot(px + par * 1.8, vec2(-0.050, 0.093)) - TIME * 0.37);
	float g3 = sin(dot(px + par * 0.6, vec2(0.120, -0.030)) + TIME * 0.22 + 1.7);
	float gg = (g1 + g2 * 0.75 + g3 * 0.5) / 2.25;

	vec3 foil_a = hue2rgb(fract(0.55 + gg * 0.16 + d * 0.50));
	vec3 foil_b = hue2rgb(fract(0.10 + gg * 0.20 - d * 0.35));

	// ---- 星点：小网格、稀疏、只在光带里 ----
	vec2 cell = floor(px / 2.5);
	float h = hash21(cell);
	float sparkle = step(0.985, h) * (0.4 + 0.6 * hash21(cell + 7.0));
	// 硬 step 出来的是方块，用细格子里的圆形落带把它摸圆
	vec2 spd = fract(px / 2.5) - 0.5;
	float dot_mask = smoothstep(0.5, 0.05, length(spd));

	// ---- 合成 ----
	// 关键：用「通道调制」而不是直接加彩虹。
	// 直接加会把流派色盖掉（上一版就是这么死的）；
	// 调制是「光被箔面反射回来」，底色还在。
	col *= 1.0 + (foil_a - vec3(0.5)) * band * 0.90 * strength;
	col *= 1.0 + (foil_b - vec3(0.5)) * wash * 0.03 * strength;
	// 高光芯：写到 1.0 以上，交给 glow 晕开
	col += vec3(1.0, 0.99, 0.95) * pow(band, 8.0) * 0.40 * strength;
	col += vec3(1.0) * sparkle * dot_mask * pow(band, 3.0) * 0.95 * strength;

	// ---- 边缘压暗，卡面不至于贴边 ----
	float edge = smoothstep(0.0, 0.045, min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y)));
	col *= mix(0.72, 1.0, edge);

	COLOR = vec4(col, rounded);
}

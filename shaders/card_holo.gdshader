// 卡面镭射材质（全息箔面 + 双光栅衍射 + 星点）
//
// 移植自 holo-cards 的 WebGL2 管线，但砍掉了需要 HDR/Glow 的部分：
// 本项目用 gl_compatibility（OpenGL 3.3），没有 Bloom、没有 HDR，
// 所以网页版那种「星光滑开一片」的柔光在这里做不了，只能做点状高光，
// 亮部会在 1.0 处硬切 —— 参数调到这里时别再往上堆，堆了也不会更亮，只会糊。
//
// 卡面本身（底色渐变 + 圆角）也在这算：以前是 GDScript 逐像素烘一张图，
// 现在用 SDF 出圆角，省掉每张卡一次 CPU 逐像素循环，也顺手消掉了锯齿。
shader_type canvas_item;
render_mode blend_mix;

// 流派底色（由 card_view 按 tag 传进来）
uniform vec4 tint : source_color = vec4(0.62, 0.28, 0.28, 1.0);
// 卡面像素尺寸：星点大小和光栅密度要按像素算，否则缩放后密度会变
uniform vec2 card_size = vec2(200.0, 279.0);
uniform float corner = 12.0;
// 光在卡面局部坐标里的位置（0..1，允许超出一点，鼠标在卡外也该照到）
uniform vec2 light = vec2(0.5, 0.5);
// 强度：0 = 完全关掉（设置里的「关」），1 = 默认
uniform float holo = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// 便宜的 HSV→RGB（只用来出彩虹，不需要精确）
vec3 hue2rgb(float h) {
	vec3 k = fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0));
	return clamp(abs(k * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

void fragment() {
	vec2 uv = UV;
	vec2 px = uv * card_size;
	vec2 hs = card_size * 0.5;

	// ---- 圆角（SDF）：1px 抗锯齿，比烘像素图干净 ----
	vec2 q = abs(px - hs) - hs + corner;
	float sd = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner;
	float alpha = smoothstep(1.0, -1.0, sd);

	// ---- 底色：三段竖向渐变，和原来那张烘出来的图一致 ----
	vec3 c_top = tint.rgb * 0.50 + vec3(0.04, 0.06, 0.05);
	vec3 c_mid = tint.rgb * 0.26 + vec3(0.03, 0.04, 0.03);
	vec3 c_bot = tint.rgb * 0.13 + vec3(0.02, 0.025, 0.02);
	vec3 col = uv.y < 0.45
		? mix(c_top, c_mid, smoothstep(0.0, 0.45, uv.y))
		: mix(c_mid, c_bot, smoothstep(0.45, 1.0, uv.y));

	// ---- 光：斜向坐标上的高斯带，鼠标（光点）移到哪，带就扫到哪 ----
	float t = uv.x * 0.55 + uv.y * 0.45;
	float lt = light.x * 0.55 + light.y * 0.45;
	float dist = abs(t - lt);
	float sheen = exp(-pow(dist * 13.0, 2.0));
	// 离光点越近越亮：一圈同心高光，像箔面把光聚成一点
	float core = exp(-pow(distance(uv, light) * 3.4, 2.0));

	// ---- 双光栅衍射：两个不同方向的正弦叠加，再映射到色环 ----
	float g1 = sin(dot(uv, vec2(11.0, 7.0)) + TIME * 0.35);
	float g2 = sin(dot(uv, vec2(-6.0, 13.0)) + 1.7 + TIME * 0.22);
	float phase = g1 * 0.5 + g2 * 0.5;
	float hue = fract(0.52 + phase * 0.17 + (t - lt) * 0.62);
	vec3 rainbow = hue2rgb(hue);

	// ---- 星点：7px 网格里随机一颗，只在光带附近可见 ----
	vec2 cell = floor(px / 7.0);
	float h = hash21(cell);
	vec2 cp = (vec2(hash21(cell + 1.3), hash21(cell + 7.7)) * 0.7 + 0.15) * 7.0;
	float sd2 = length(mod(px, 7.0) - cp);
	float sparkle = smoothstep(0.9, 0.0, sd2) * step(0.955, h);
	sparkle *= sheen * 1.3;

	// ---- 压暗边缘：没有 Glow 就靠这个把卡面「收」回卡里 ----
	float edge = smoothstep(0.0, 0.055, min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y)));
	col *= mix(0.70, 1.0, edge);

	// 镭射只叠在光带上，不整面染彩虹 —— 整面染会吃掉流派色，
	// 六列红卡全变成紫绿，卡就认不出是哪一类了。
	// 带子要窄：宽了就是「整张卡糊了一层彩」，窄了才像箔面上扫过的一条。
	col *= 1.0 + 0.05 * sheen * holo;
	col += vec3(1.0, 0.99, 0.95) * pow(sheen, 3.0) * 0.07 * holo;
	col += rainbow * sheen * 0.28 * holo;
	// 第二层光栅：往光带外侧错开半格，色相翻半圈 —— 真镭射卡是两层叠出来的，
	// 只有一层时看起来像一条抹开的荧光笔。
	float sheen2 = exp(-pow((dist - 0.30) * 8.0, 2.0)) * 0.5;
	col += hue2rgb(fract(hue + 0.42)) * sheen2 * 0.14 * holo;
	col += vec3(0.62, 0.60, 0.68) * core * 0.10 * holo;
	col += vec3(1.0, 0.97, 0.88) * sparkle * 0.85 * holo;

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), alpha);
}

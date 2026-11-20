shader_type canvas_item;
render_mode blend_add, unshaded;

// 卡面全息镭射（2D）
//
// 学 Balatro 的做法：不在 3D 里做，直接在卡面上叠一层加色（blend_add）的
// 色带 —— 卡图、文字都还是原来的 2D 控件，镭射只是"多画一层光"。
// 这样手感最好、性能最省，也不会像 3D 那样把字挤花。
//
// 参数：
//   strength  总强度（设置里的 关/低/中/高 → 0 / 0.30 / 0.55 / 0.85）
//   corner    圆角半径（和 CardView 的 _corner_px 一致，默认 16px @200 宽）
//   card_size 卡面尺寸（用于把 UV 换成像素、算圆角）

uniform vec2 card_size = vec2(200.0, 279.0);
uniform float corner = 16.0;
uniform float strength : hint_range(0.0, 1.5) = 0.55;
uniform float band_speed = 0.10;      // 光带扫过的速度
uniform float band_freq = 1.7;        // 一条垂直方向上重复几次
uniform float hue_seed = 0.0;         // 每张卡错开一点色相，避免整排同色

vec3 hue2rgb(float h) {
	vec3 k = vec3(1.0, 2.0 / 3.0, 1.0 / 3.0);
	vec3 p = abs(fract(vec3(h) + k) * 6.0 - 3.0);
	return clamp(p - 1.0, 0.0, 1.0);
}

void fragment() {
	vec2 px = UV * card_size;
	vec2 h = card_size * 0.5;
	vec2 q = abs(px - h) - (h - vec2(corner));
	float sd = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner;
	float inside = 1.0 - smoothstep(-1.2, 0.6, sd);

	// 斜向光带：沿 (0.62, 0.48) 方向扫过
	float t = UV.x * 0.62 + UV.y * 0.48;
	float phase = TIME * band_speed;
	float wave = 0.5 + 0.5 * sin((t - phase) * 6.28318 * band_freq + hue_seed * 6.28318);

	// 主色带：三次方让亮带窄、暗带宽（Balatro 那个味道）
	float band = pow(wave, 8.0);
	// 色相沿卡片斜向渐变 + 随时间缓慢流动
	float hue = fract(hue_seed + t * 0.55 + phase * 0.35);
	// 以银色为底、掺一部分彩虹：参考站那种镭射主要是「白亮」，不是纯色。
	vec3 rainbow = mix(vec3(1.0, 0.98, 0.95), hue2rgb(hue), 0.55);

	// 细纹：贴在手感上的"箔面褶皱"，只在亮带里明显
	float lines = 0.5 + 0.5 * sin(t * 260.0 + TIME * 0.7);
	vec3 col = rainbow * (band * 0.75 + lines * band * 0.10);

	// 左上到右下的整体提亮，让镭射有方向感
	col *= 0.85 + 0.30 * (UV.x * 0.5 + (1.0 - UV.y) * 0.5);

	COLOR = vec4(col * strength, inside);
}

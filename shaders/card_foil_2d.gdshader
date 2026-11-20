shader_type canvas_item;
render_mode blend_add, unshaded;

// 卡面全息镭射（2D，多风格）
//
// 学 Balatro 的做法：不在 3D 里做，直接在卡面上叠一层加色（blend_add）的光。
// 卡图、文字都还是原来的 2D 控件，镭射只是"多画一层光"。
//
// style 决定用哪一种效果，每个分支都包在 if 里 —— 上一版的教训：
// 关掉的分支如果照样参与计算，sqrt/除法的非法值会算出 NaN，
// NaN * 0 还是 NaN，整张卡会变黑。
//
//   0 平滑箔面   1 棱镜条带   2 十字光栅   3 雨幕
//   4 星屑       5 冰霜       6 水波       7 猫眼

uniform vec2 card_size = vec2(200.0, 279.0);
uniform float corner = 16.0;
uniform float strength : hint_range(0.0, 1.5) = 0.55;
uniform float band_speed : hint_range(0.0, 1.0) = 0.10;
uniform float band_freq : hint_range(0.2, 8.0) = 1.7;
uniform float hue_seed = 0.0;
uniform int style = 0;

const int STYLE_COUNT = 8;

vec3 hue2rgb(float h) {
	vec3 k = vec3(1.0, 2.0 / 3.0, 1.0 / 3.0);
	vec3 p = abs(fract(vec3(h) + k) * 6.0 - 3.0);
	return clamp(p - 1.0, 0.0, 1.0);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// 平滑箔面：一条斜扫的亮带（原本的观感）
vec3 style_smooth(vec2 px, vec2 h, float phase) {
	float t = px.x / card_size.x * 0.62 + px.y / card_size.y * 0.48;
	float wave = 0.5 + 0.5 * sin((t - phase) * 6.28318 * band_freq + hue_seed * 6.28318);
	float band = pow(wave, 8.0);
	float hue = fract(hue_seed + t * 0.55 + phase * 0.35);
	vec3 rainbow = mix(vec3(1.0, 0.98, 0.95), hue2rgb(hue), 0.55);
	float lines = 0.5 + 0.5 * sin(t * 260.0 + TIME * 0.7);
	vec3 col = rainbow * (band * 0.75 + lines * band * 0.10);
	return col * (0.85 + 0.30 * (px.x / card_size.x * 0.5 + (1.0 - px.y / card_size.y) * 0.5));
}

// 棱镜条带：边界很硬的几条彩虹块，像贴在卡上的棱镜片
vec3 style_prism(vec2 px, vec2 h, float phase) {
	float t = px.x / card_size.x * 0.85 + px.y / card_size.y * 0.35;
	float u = fract(t * 3.0 - phase * 0.8 + hue_seed);
	float slab = smoothstep(0.02, 0.06, u) * (1.0 - smoothstep(0.94, 0.98, u));
	float hue = fract(hue_seed + floor(t * 3.0 - phase * 0.8) * 0.17);
	vec3 col = mix(vec3(1.0, 0.98, 0.95), hue2rgb(hue), 0.6) * slab * 0.55;
	// 每个条带内部再压一道细亮线，做出棱镜边缘
	float edge = pow(0.5 + 0.5 * cos(u * 6.28318), 24.0);
	col += vec3(1.0) * edge * slab * 0.30;
	return col;
}

// 十字光栅：两组斜线交叉成网格
vec3 style_cross(vec2 px, vec2 h, float phase) {
	float k = 0.055 * band_freq;
	float a = px.x * k + px.y * k * 0.55 + phase * 26.0;
	float b = -px.x * k * 0.62 + px.y * k + phase * 19.0 + hue_seed * 40.0;
	float g1 = pow(0.5 + 0.5 * sin(a), 20.0);
	float g2 = pow(0.5 + 0.5 * sin(b), 20.0);
	float grid = clamp(g1 + g2, 0.0, 1.0);
	float hue = fract(hue_seed + px.x / card_size.x * 0.5 + phase * 0.3);
	vec3 tint = mix(vec3(0.92, 0.96, 1.0), hue2rgb(hue), 0.75);
	return tint * grid;
}

// 雨幕：细密竖线，线上有纵向流动的亮点
vec3 style_rain(vec2 px, vec2 h, float phase) {
	float col_x = px.x * 0.75 * band_freq + sin(px.y * 0.04 + TIME * 0.8) * 2.0;
	float line = pow(0.5 + 0.5 * sin(col_x), 15.0);
	float drip = 0.5 + 0.5 * sin(px.y * 0.35 - TIME * 3.0 + hash21(vec2(floor(col_x), 1.0)) * 6.28);
	float hue = fract(hue_seed + px.y / card_size.y * 0.6 + phase * 0.4);
	vec3 tint = mix(vec3(0.85, 0.95, 1.0), hue2rgb(hue), 0.65);
	return tint * line * (0.35 + 0.65 * drip) * 0.95;
}

// 星屑：散点闪烁，像撒了金粉
vec3 style_glitter(vec2 px, vec2 h, float phase) {
	vec2 cell = floor(px / 2.0);
	float rnd = hash21(cell + hue_seed * 97.0);
	float twinkle = pow(0.5 + 0.5 * sin(TIME * 2.4 + rnd * 40.0), 6.0);
	// 圆点而不是方点：格子里再套一个径向衰减
	vec2 sub = fract(px / 2.0) - 0.5;
	float round_mask = smoothstep(0.5, 0.1, length(sub));
	float dot_ = step(0.986, rnd) * twinkle * round_mask;
	// 零星几颗大的
	vec2 cell2 = floor(px / 16.0);
	vec2 sub2 = fract(px / 16.0) - 0.5;
	float round2 = smoothstep(0.5, 0.05, length(sub2));
	float big = step(0.985, hash21(cell2 + 31.0)) * pow(0.5 + 0.5 * sin(TIME * 1.3 + hash21(cell2) * 20.0), 3.0) * round2;
	float hue = fract(hue_seed + rnd * 0.8 + phase * 0.2);
	vec3 tint = mix(vec3(1.0, 0.96, 0.86), hue2rgb(hue), 0.45);
	return tint * (dot_ * 1.1 + big * 1.6);
}

// 冰霜：不规则的碎块折射，块与块之间留一道冷色缝
vec3 style_ice(vec2 px, vec2 h, float phase) {
	vec2 cell = floor(px / 5.5);
	float rnd = hash21(cell + 7.0);
	vec2 centre = (cell + vec2(hash21(cell + 1.0), hash21(cell + 2.0))) * 5.5;
	float d = length(px - centre) / 5.5;
	float facet = smoothstep(0.95, 0.15, d) * (0.35 + 0.65 * rnd);
	float seam = pow(1.0 - smoothstep(0.0, 0.12, abs(d - 0.55)), 3.0);
	float hue = fract(hue_seed + rnd * 0.7 + phase * 0.15);
	vec3 tint = mix(vec3(0.82, 0.93, 1.0), hue2rgb(hue), 0.5);
	return tint * (facet * 0.42 + seam * 0.30);
}

// 水波：同心圆从卡心往外扩散
vec3 style_ripple(vec2 px, vec2 h, float phase) {
	float d = length(px - h) / max(h.x, 1.0);
	float wave = 0.5 + 0.5 * sin(d * 14.0 * band_freq - TIME * 1.6 + hue_seed * 6.28);
	float ring = pow(wave, 10.0);
	float hue = fract(hue_seed + d * 0.9 + phase * 0.3);
	vec3 tint = mix(vec3(0.9, 0.97, 1.0), hue2rgb(hue), 0.6);
	return tint * ring * (0.55 + 0.45 * smoothstep(1.2, 0.2, d));
}

// 猫眼：一条竖直光缝，像宝石里的那条亮带
vec3 style_cateye(vec2 px, vec2 h, float phase) {
	float x = px.x / card_size.x;
	float cx = 0.5 + sin(phase * 1.4 + hue_seed * 6.28) * 0.42;
	float slit = exp(-pow((x - cx) * 16.0, 2.0));
	float core = exp(-pow((x - cx) * 60.0, 2.0));
	float hue = fract(hue_seed + px.y / card_size.y * 0.55 + phase * 0.25);
	vec3 tint = mix(vec3(0.95, 0.97, 1.0), hue2rgb(hue), 0.7);
	return tint * (slit * 0.55 + core * 0.9) * (0.6 + 0.4 * sin(px.y * 0.02 + TIME));
}

void fragment() {
	vec2 px = UV * card_size;
	vec2 h = card_size * 0.5;
	vec2 q = abs(px - h) - (h - vec2(corner));
	float sd = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner;
	float inside = 1.0 - smoothstep(-1.2, 0.6, sd);

	float phase = TIME * band_speed;
	vec3 col = vec3(0.0);

	if (style == 0) {
		col = style_smooth(px, h, phase);
	} else if (style == 1) {
		col = style_prism(px, h, phase);
	} else if (style == 2) {
		col = style_cross(px, h, phase);
	} else if (style == 3) {
		col = style_rain(px, h, phase);
	} else if (style == 4) {
		col = style_glitter(px, h, phase);
	} else if (style == 5) {
		col = style_ice(px, h, phase);
	} else if (style == 6) {
		col = style_ripple(px, h, phase);
	} else {
		col = style_cateye(px, h, phase);
	}

	COLOR = vec4(col * strength, inside);
}

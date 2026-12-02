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
//   0 平滑箔面   1 棱镜条带   2 光谱扫     3 雨幕
//   4 星屑       5 星云       6 雨滴涟漪   7 猫眼
//   8 赛博扫描   9 熔岩裂缝   10 极光      11 星座连线
//  12 数据瀑布  13 脉冲

uniform vec2 card_size = vec2(200.0, 279.0);
uniform float corner = 16.0;
uniform float strength : hint_range(0.0, 1.5) = 0.55;
uniform float band_speed : hint_range(0.0, 1.0) = 0.10;
uniform float band_freq : hint_range(0.2, 8.0) = 1.7;
uniform float hue_seed = 0.0;
uniform int style = 0;

const int STYLE_COUNT = 14;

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

// 棱镜条带：边界很硬的几条亮带，像贴在卡上的棱镜片（无彩色，纯银白）
vec3 style_prism(vec2 px, vec2 h, float phase) {
	float t = px.x / card_size.x * 0.85 + px.y / card_size.y * 0.35;
	float u = fract(t * 3.0 - phase * 0.8 + hue_seed);
	float slab = smoothstep(0.02, 0.06, u) * (1.0 - smoothstep(0.94, 0.98, u));
	vec3 col = vec3(1.0, 0.99, 0.97) * slab * 0.55;
	// 每个条带内部再压一道细亮线，做出棱镜边缘
	float edge = pow(0.5 + 0.5 * cos(u * 6.28318), 24.0);
	col += vec3(1.0) * edge * slab * 0.30;
	return col;
}

// 光谱扫：一道宽彩虹光带沿对角线缓慢扫过卡面（经典全息）
// s 用 fract 折叠：光带永远在卡面内，主带 + 半周期回音带，色相沿带宽渐变
vec3 style_spectrum(vec2 px, vec2 h, float phase) {
	float t = px.x / card_size.x * 0.55 + px.y / card_size.y * 0.55;
	float s = fract(t - phase * 1.4 + hue_seed * 1.7);
	float w = 3.4 + band_freq * 0.35;
	float b1 = exp(-pow(s * w, 2.0));
	float b2 = exp(-pow((s - 0.5) * w, 2.0)) * 0.45;
	float band = b1 + b2;
	float hue = fract(hue_seed + s * 0.85 + phase * 0.25);
	vec3 rainbow = mix(vec3(1.0, 0.98, 0.95), hue2rgb(hue), 0.8);
	vec3 col = rainbow * band * 0.62;
	// 带内再压一道细亮线，像光带的芯
	float core = exp(-pow((s - 0.02) * w * 2.0, 2.0));
	col += vec3(1.0) * core * 0.28;
	// 微弱底光：整卡轻微泛光，带没扫到的地方也不是全黑
	col += rainbow * 0.05;
	return col * (0.9 + 0.2 * (1.0 - px.y / card_size.y));
}

// 雨幕：细密的光雨斜落，线上有亮点顺流而下
// 修法：去掉原来让线左右摆的噪声（看着像划痕），线距 3~5px 能看清，雨滴亮点更明显
vec3 style_rain(vec2 px, vec2 h, float phase) {
	float dens = 0.22 + band_freq * 0.03;
	float col_x = px.x * dens + px.y * 0.15;
	float f = abs(fract(col_x) - 0.5);
	float line = smoothstep(0.5, 0.36, f);
	// 亮点沿线下落：每根线一个随机相位，亮点周期性流过
	float streak = fract(px.y * 0.018 - TIME * 0.9 - hash21(vec2(floor(col_x), 3.0)) * 1.3);
	float drop = pow(0.5 + 0.5 * cos(streak * 6.28318), 8.0);
	float hue = fract(hue_seed + px.y / card_size.y * 0.6 + phase * 0.4);
	vec3 tint = mix(vec3(0.88, 0.96, 1.0), hue2rgb(hue), 0.6);
	return tint * (line * 0.55 + line * drop * 0.8);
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

// 2D 值噪声（角点哈希 + 平滑插值），给星云做 fbm 用
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// 星云：几团柔和的彩色光斑缓慢漂动、互相渗透
// 3 层 fbm（频率逐层 ×2.1）再抬起来裁：云团边缘柔、内部有明暗，不是平顶色块
vec3 style_nebula(vec2 px, vec2 h, float phase) {
	vec2 p = px / card_size * (1.3 + band_freq * 0.12);
	float f = 0.0;
	float amp = 0.55;
	vec2 q = p + vec2(phase * 0.9, phase * 0.55);
	for (int i = 0; i < 3; i++) {
		f += amp * vnoise(q);
		q = q * 2.1 + vec2(13.7, 8.3);
		amp *= 0.55;
	}
	float cloud = smoothstep(0.42, 0.78, f) * (0.35 + 0.65 * f);
	float hue = fract(hue_seed + f * 0.5 + phase * 0.12);
	vec3 rainbow = mix(vec3(1.0, 0.98, 0.95), hue2rgb(hue), 0.45);
	return rainbow * cloud * 0.55;
}

// 雨滴涟漪：水滴砸在卡面上，涟漪扩散、消散、归于平静
// 3 个独立雨滴计时器周期错开，同屏最多 3 圈、经常只有 1~2 圈甚至全静
vec3 style_droplet(vec2 px, vec2 h, float phase) {
	float aspect = card_size.x / card_size.y;
	float speed = 1.0 + band_speed * 2.5; // 流速滑块：圈扩散快慢 + 下一滴来得快慢
	vec3 col = vec3(0.0);
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float off = fi * 0.371 + 0.13;
		float period = 3.1 + fi * 0.9; // 3.1s / 4.0s / 4.9s，错开
		float cyc = fract(TIME * speed / period + off + hue_seed * 0.7);
		float t = cyc / 0.55; // 只在前 55% 周期有涟漪，其余时间水面平静
		if (t >= 0.0 && t <= 1.0) {
			float rx = hash21(vec2(fi * 13.7 + 5.3, 2.1));
			float ry = hash21(vec2(fi * 13.7 + 9.9, 7.7));
			vec2 pos = vec2(20.0 + rx * (card_size.x - 40.0), 20.0 + ry * (card_size.y - 40.0));
			vec2 dv = px - pos;
			dv.y *= aspect; // 修正成正圆
			float d = length(dv);
			float rmax = (0.32 + 0.28 * hash21(vec2(fi, 17.0))) * min(card_size.x, card_size.y);
			float r = t * rmax;
			float fade_in = smoothstep(0.0, 0.08, t);
			float fade_out = 1.0 - smoothstep(0.55, 1.0, t);
			float ring_w = 0.7 + r * 0.045; // 细圈，越扩越宽
			float ring = exp(-pow((d - r) / ring_w, 2.0)) * fade_in * fade_out;
			// 主圈后面跟着一圈更淡更细的副圈，像真实水面的第二道波纹
			float ring2 = exp(-pow((d - r * 0.72) / (ring_w * 1.15), 2.0)) * fade_in * fade_out * 0.35;
			// 水滴本人：砸落瞬间中心一个亮点
			float core = exp(-pow(d / 1.4, 2.0)) * (1.0 - smoothstep(0.0, 0.18, t));
			vec3 tint = vec3(0.62, 0.80, 1.0); // 蓝白
			col += tint * (ring * 0.9 + ring2 * 0.4 + core * 0.8);
		}
	}
	return col;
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

// 赛博扫描：横向扫描线 + 一道竖直亮扫，带一点冷色偏（赛博朋克诊断屏）
vec3 style_cyber(vec2 px, vec2 h, float phase) {
	float y = px.y / card_size.y;
	// 粗扫描线：约 15px 一条，缓慢上移
	float scan = smoothstep(0.35, 0.65, 0.5 + 0.5 * sin(px.y * 0.42 - TIME * 4.0));
	// 竖直亮扫：一道 7 倍频宽的冷光带
	float sweep_x = fract(phase * 0.9 + hue_seed);
	float sweep = exp(-pow((px.x / card_size.x - sweep_x) * 7.0, 2.0));
	float hue = fract(hue_seed + 0.45 + y * 0.15);
	vec3 tint = mix(vec3(0.35, 0.85, 1.00), hue2rgb(hue), 0.30);
	vec3 col = tint * (scan * 0.05 + sweep * 0.55);
	col += vec3(1.0, 0.95, 0.72) * pow(sweep, 5.0) * 0.25;
	return col;
}

// 熔岩裂缝：暗底上橙红裂纹在缓慢脉动，像卡面裂开露出岩浆
float ridged(float x) {
	return 1.0 - abs(2.0 * x - 1.0);
}

vec3 style_lava(vec2 px, vec2 h, float phase) {
	vec2 p = px / card_size * (2.2 + band_freq * 0.3);
	float n = ridged(vnoise(p + vec2(phase * 0.6, phase * 0.4)));
	float n2 = ridged(vnoise(p * 2.0 + vec2(-phase * 0.5, phase * 0.3)));
	float crack = smoothstep(0.72, 0.98, n) + smoothstep(0.80, 1.0, n2) * 0.60;
	float glow = smoothstep(0.55, 0.95, n) * 0.35;
	float pulse = 0.85 + 0.15 * sin(TIME * 1.6 + phase * 4.0);
	vec3 hot = mix(vec3(1.0, 0.42, 0.08), vec3(1.0, 0.85, 0.35), pow(n, 3.0));
	return (vec3(0.25, 0.04, 0.02) * glow + hot * crack) * pulse;
}

// 极光：两条宽彩带在卡面上下缓慢摆动、互相渗透
vec3 style_aurora(vec2 px, vec2 h, float phase) {
	vec2 uv = px / card_size;
	vec3 col = vec3(0.0);
	for (int i = 0; i < 2; i++) {
		float fi = float(i);
		float base = 0.30 + fi * 0.32;
		float sway = sin(uv.x * (2.4 + band_freq * 0.3) + phase * 2.0 + fi * 2.1) * 0.16;
		float d = abs(uv.y - (base + sway));
		float band = exp(-pow(d / 0.18, 2.0));
		float hue = fract(hue_seed + 0.35 + fi * 0.22 + uv.x * 0.25 + phase * 0.2);
		vec3 tint = hue2rgb(hue);
		col += tint * band * (0.55 + 0.25 * sin(uv.x * 8.0 + TIME * 1.5));
	}
	return col * 0.80;
}

// 星座连线：稀疏星点 + 相邻星点之间的连线，一起闪烁
vec3 style_constellation(vec2 px, vec2 h, float phase) {
	vec2 g = px / 26.0;
	vec2 cell = floor(g);
	vec2 sub = fract(g) - 0.5;
	float rnd = hash21(cell + hue_seed * 31.0);
	vec2 off = vec2(hash21(cell + 3.7), hash21(cell + 9.1)) - 0.5;
	float star = step(0.82, rnd) * exp(-pow(length(sub - off * 0.8) / 0.12, 2.0));
	vec2 nb = cell + vec2(1.0, 0.0);
	float rnd2 = hash21(nb + hue_seed * 31.0);
	float link = 0.0;
	if (rnd > 0.82 && rnd2 > 0.82) {
		vec2 a = off * 0.8;
		vec2 b = vec2(hash21(nb + 3.7), hash21(nb + 9.1)) - 0.5 + vec2(1.0, 0.0);
		vec2 pa = sub - a;
		vec2 ba = b - a;
		float t = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
		float d = length(pa - ba * t);
		link = 1.0 - smoothstep(0.03, 0.10, d);
	}
	float tw = 0.7 + 0.3 * sin(TIME * 2.0 + rnd * 30.0);
	vec3 tint = mix(vec3(0.75, 0.85, 1.0), hue2rgb(fract(hue_seed + rnd * 0.7)), 0.5);
	return tint * (star * 1.4 + link * 0.5) * tw;
}

// 数据瀑布：一列列竖着下落的数据流，头部高亮
vec3 style_matrix(vec2 px, vec2 h, float phase) {
	float colw = 18.0 + band_freq * 4.0;
	float col = floor(px.x / colw);
	float rnd = hash21(vec2(col, 1.0));
	float speed = 0.35 + rnd * 0.90;
	float y = fract(px.y / card_size.y - TIME * speed * (0.5 + band_speed) + rnd);
	float trail = smoothstep(0.0, 0.35, y) * (1.0 - smoothstep(0.55, 0.95, y));
	float glyph = step(0.60, hash21(vec2(col, floor(px.y / 7.0)) + floor(TIME * 6.0 + rnd * 10.0)));
	vec3 tint = mix(vec3(0.35, 1.0, 0.55), hue2rgb(fract(hue_seed + col * 0.10 + 0.25)), 0.40);
	float head = pow(0.5 + 0.5 * cos(y * 6.28318), 20.0);
	return tint * (trail * 0.35 * glyph + head * 0.70);
}

// 脉冲：从中心向外扩散的呼吸圆环 + 中间的心形微光
vec3 style_pulse(vec2 px, vec2 h, float phase) {
	vec2 dv = (px - h) / min(card_size.x, card_size.y);
	float d = length(dv);
	float beat = fract(TIME * (0.5 + band_speed * 1.5) + hue_seed);
	float ring = exp(-pow((d - beat * 0.45) / 0.028, 2.0)) * (1.0 - beat);
	float ring2 = exp(-pow((d - beat * 0.45 + 0.07) / 0.016, 2.0)) * (1.0 - beat) * 0.40;
	float glow = exp(-pow(d / 0.16, 2.0)) * (0.35 + 0.25 * sin(TIME * 3.0));
	float hue = fract(hue_seed + 0.55 + beat * 0.3);
	vec3 tint = mix(vec3(1.0, 0.50, 0.70), hue2rgb(hue), 0.60);
	return tint * (ring * 0.90 + ring2 * 0.35 + glow * 0.35);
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
		col = style_spectrum(px, h, phase);
	} else if (style == 3) {
		col = style_rain(px, h, phase);
	} else if (style == 4) {
		col = style_glitter(px, h, phase);
	} else if (style == 5) {
		col = style_nebula(px, h, phase);
	} else if (style == 6) {
		col = style_droplet(px, h, phase);
	} else if (style == 7) {
		col = style_cateye(px, h, phase);
	} else if (style == 8) {
		col = style_cyber(px, h, phase);
	} else if (style == 9) {
		col = style_lava(px, h, phase);
	} else if (style == 10) {
		col = style_aurora(px, h, phase);
	} else if (style == 11) {
		col = style_constellation(px, h, phase);
	} else if (style == 12) {
		col = style_matrix(px, h, phase);
	} else {
		col = style_pulse(px, h, phase);
	}

	COLOR = vec4(col * strength, inside);
}

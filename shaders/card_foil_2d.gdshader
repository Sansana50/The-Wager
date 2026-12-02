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
//   8 赛博扫描   9 熔岩裂缝   10 彩虹箔带  11 金箔
//  12 光变油墨  13 镭射格

uniform vec2 card_size = vec2(200.0, 279.0);
uniform float corner = 16.0;
uniform float strength : hint_range(0.0, 1.5) = 0.55;
uniform float band_speed : hint_range(0.0, 1.0) = 0.10;
uniform float band_freq : hint_range(0.2, 8.0) = 1.7;
uniform float hue_seed = 0.0;
uniform int style = 0;

const int STYLE_COUNT = 15;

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

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(443.897, 441.423, 437.195));
	p3 += dot(p3, p3.yzx + 19.19);
	return fract((p3.xx + p3.yz) * p3.zy);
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

// 碎冰镭射：满卡细碎冰晶面（7px 一片），每片朝不同方向反光，像真实碎冰箔
vec3 style_crushed_ice(vec2 px, vec2 h, float phase) {
	// 碎冰：Voronoi 晶块 —— 每块是不同形状的多边形，各自朝一个随机方向反光
	vec2 uv = px / card_size;
	vec2 guv = uv * vec2(15.0, 21.0);
	vec2 g = floor(guv);
	vec2 f = fract(guv);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 best_rand = vec2(0.5);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 n = vec2(float(x), float(y));
			vec2 rnd = hash22(g + n + hue_seed * 53.0);
			vec2 pt = n + 0.5 + (rnd - 0.5) * 0.92;
			float d = length(pt - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				best_rand = rnd;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float seam = smoothstep(0.015, 0.055, d2 - d1);
	vec2 nrm = normalize(best_rand * 2.0 - 1.0 + vec2(0.001));
	float face = 0.45 + 0.55 * abs(dot(nrm, vec2(0.55, 0.83)));
	float lit = pow(0.5 + 0.5 * sin(dot(px, vec2(0.02, 0.05)) + best_rand.x * 20.0 + TIME * 1.2), 4.0);
	float hue = fract(hue_seed + 0.45 + best_rand.y * 0.28 + phase * 0.10);
	vec3 tint = hue2rgb(hue);
	return (tint * face * lit * 0.55 + vec3(1.0) * face * pow(lit, 3.0) * 0.22 + vec3(0.04) * face * lit) * seam;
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
float vnoise_tile(vec2 p, vec2 period) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(mod(i, period));
	float b = hash21(mod(i + vec2(1.0, 0.0), period));
	float c = hash21(mod(i + vec2(0.0, 1.0), period));
	float d = hash21(mod(i + vec2(1.0, 1.0), period));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float ridged(float x) {
	return 1.0 - abs(2.0 * x - 1.0);
}

vec3 style_lava(vec2 px, vec2 h, float phase) {
	vec2 uv = px / card_size;
	// 可平铺周期噪声：整张卡是 4×5 个平铺单元，卡边与对边取值完全一致，
	// 纹路在边界处自然接上（不是镜像对称、也不是直线切断）
	vec2 period = vec2(4.0, 5.0);
	vec2 p = uv * period + vec2(phase * 0.6, phase * 0.4);
	float n = ridged(vnoise_tile(p, period));
	float n2 = ridged(vnoise_tile(p * 2.0 + vec2(-phase * 0.5, phase * 0.3), period * 2.0));
	// 细裂纹：只留噪声脊线本身（不做大块面），纹理一直画到卡边
	float crack = smoothstep(0.88, 0.99, n) + smoothstep(0.92, 1.0, n2) * 0.55;
	float glow = smoothstep(0.60, 0.95, n) * 0.22;
	float pulse = 0.85 + 0.15 * sin(TIME * 1.6 + phase * 4.0);
	vec3 hot = mix(vec3(1.0, 0.42, 0.08), vec3(1.0, 0.85, 0.35), pow(n, 3.0));
	return (vec3(0.25, 0.04, 0.02) * glow + hot * crack) * pulse;
}

// 彩虹箔带：横向细密镭射条 + 三道宽彩虹反光，模拟真实全息卡的箔面
vec3 style_holo_band(vec2 px, vec2 h, float phase) {
	float t = px.x / card_size.x * 0.70 + px.y / card_size.y * 0.40;
	float stripes = smoothstep(0.30, 0.46, abs(fract(t * 26.0 + phase * 2.0) - 0.5));
	float hue = fract(hue_seed + t * 0.60 + phase * 0.20);
	vec3 rainbow = hue2rgb(hue);
	float band = pow(0.5 + 0.5 * sin(t * 6.28318 * 1.4 - phase * 3.0), 3.0);
	return rainbow * (stripes * 0.20 + band * 0.38) + vec3(1.0) * stripes * band * 0.22;
}

// 金箔：深金到亮金的横向金属渐变 + 细砂纹 + 一道扫光（烫金工艺）
vec3 style_gold(vec2 px, vec2 h, float phase) {
	vec2 uv = px / card_size;
	float shade = 0.55 + 0.45 * sin(uv.x * 2.4 + uv.y * 1.2 + phase * 2.0);
	// 更金一些：暖金底 + 极小的金扫光（白色扫光会把整卡刷成银白）
	vec3 gold = mix(vec3(0.42, 0.23, 0.04), vec3(1.0, 0.86, 0.42), shade);
	// 砂纹用低频 vnoise（平滑插值），逐像素 hash 会变成雪花屏
	float grain = vnoise(px * 0.35 + vec2(phase * 3.0, 0.0)) * 0.6 + vnoise(px * 0.80 + vec2(0.0, phase * 2.0)) * 0.4;
	float sweep = exp(-pow((uv.x + uv.y - fract(phase * 0.8 + hue_seed)) * 6.0, 2.0));
	vec3 sweep_tint = gold * 1.35;
	return gold * (0.95 + grain * 0.15) + sweep_tint * sweep * 0.30;
}

// 光变油墨：青绿↔紫随卡面位置缓慢切换，带细密油墨颗粒（真实光变油墨工艺）
vec3 style_color_shift(vec2 px, vec2 h, float phase) {
	vec2 uv = px / card_size;
	float k = uv.x * 0.6 + uv.y * 0.4 + phase * 0.35;
	vec3 c1 = vec3(0.10, 0.85, 0.55);
	vec3 c2 = vec3(0.55, 0.25, 0.95);
	vec3 col = mix(c1, c2, 0.5 + 0.5 * sin(k * 6.28318));
	// 油墨颗粒用低频噪声（逐像素 hash 会像雪花屏）
	float grain = vnoise(px * 0.30 + vec2(phase * 2.0, 0.0));
	col *= 0.38 + 0.16 * grain;
	float sweep = exp(-pow((uv.x - fract(phase * 0.7 + 0.3)) * 5.0, 2.0));
	return col + vec3(0.25) * sweep;
}

// 镭射格：菱形网点格，每格随角度反光（镭射膜上最常见的细格纹）
vec3 style_enchant(vec2 px, vec2 h, float phase) {
	// Minecraft 附魔光效：紫/品红的斜向流光 + 一层细碎的附魔星点
	vec2 uv = px / card_size;
	float t = uv.x * 0.72 + uv.y * 0.50;
	float w1 = vnoise(vec2(t * 2.6 - TIME * 0.22 - phase * 0.7, uv.y * 1.5 + TIME * 0.10));
	float w2 = vnoise(vec2(t * 4.8 + TIME * 0.16 + phase * 1.1, uv.x * 2.0 - TIME * 0.07));
	float streak = pow(0.5 + 0.5 * sin(t * 6.28318 * 1.8 - TIME * 1.2 + phase * 2.5), 4.0);
	float streak2 = pow(0.5 + 0.5 * sin(t * 6.28318 * 3.4 + TIME * 0.9 - phase * 1.6), 6.0);
	vec3 violet = vec3(0.42, 0.22, 0.92);
	vec3 magenta = vec3(0.95, 0.32, 0.85);
	vec3 aqua = vec3(0.30, 0.85, 1.0);
	vec3 col = mix(violet, magenta, w1 * 0.75) * (0.30 + 0.55 * w2);
	col += aqua * streak * w2 * 0.55;
	col += magenta * streak2 * w2 * 0.35;
	// 附魔闪光：细密星点，各自闪
	vec2 g = px / 15.0;
	vec2 cell = floor(g);
	vec2 sub = fract(g) - 0.5;
	float rnd = hash21(cell + hue_seed * 71.0 + phase * 5.0);
	float star_spot = smoothstep(0.20, 0.0, length(sub)) * step(0.82, rnd);
	float bl = pow(0.5 + 0.5 * sin(TIME * 3.2 + rnd * 45.0), 10.0);
	col += vec3(1.0, 0.88, 1.0) * star_spot * bl * 0.68;
	return col;
}

vec3 style_holo_grid(vec2 px, vec2 h, float phase) {
	vec2 g = px / 11.0;
	vec2 cell = floor(g);
	vec2 sub = fract(g) - 0.5;
	float d = abs(sub.x) + abs(sub.y);
	float line = smoothstep(0.42, 0.50, d) * 0.38;
	float rnd = hash21(cell + hue_seed * 17.0);
	float lit = pow(0.5 + 0.5 * sin(rnd * 40.0 + TIME * 1.5 + phase * 2.0), 3.0);
	float hue = fract(hue_seed + 0.45 + rnd * 0.25);
	vec3 tint = hue2rgb(hue);
	return tint * (line * 0.35 + lit * (1.0 - d) * 0.22);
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
		col = style_crushed_ice(px, h, phase);
	} else if (style == 6) {
		col = style_droplet(px, h, phase);
	} else if (style == 7) {
		col = style_cateye(px, h, phase);
	} else if (style == 8) {
		col = style_cyber(px, h, phase);
	} else if (style == 9) {
		col = style_lava(px, h, phase);
	} else if (style == 10) {
		col = style_holo_band(px, h, phase);
	} else if (style == 11) {
		col = style_gold(px, h, phase);
	} else if (style == 12) {
		col = style_color_shift(px, h, phase);
	} else if (style == 13) {
		col = style_holo_grid(px, h, phase);
	} else {
		col = style_enchant(px, h, phase);
	}

	COLOR = vec4(col * strength, inside);
}

shader_type canvas_item;
render_mode blend_add, unshaded;

// 卡面全息镭射（2D，12 款高定实体珍藏卡工艺）
//
// 设计原则：
//   1. 拒绝廉价 100% 饱和 RGB 彩虹条，所有光效混入香槟金/珍珠白基调；
//   2. 每款均由「微细金属工艺底纹 + 窄高光折射扫光 + 四周烫金镜面」组成；
//   3. 下半部文字阅读舱压低内部杂光，保留四周 8px 烫金边，保证文字永远锐利清晰。
//
//   0 鎏金拉丝   1 星盘金蚀   2 金箔撒砂   3 碎钻冰晶
//   4 极光丝绒   5 猫眼宝石   6 珍珠棱镜   7 流金星屑
//   8 绯红樱吹   9 熔岩裂金  10 秘银蚀刻  11 紫晶幻彩

uniform vec2 card_size = vec2(200.0, 279.0);
uniform float corner = 16.0;
uniform float strength : hint_range(0.0, 1.5) = 0.55;
uniform float band_speed : hint_range(0.0, 1.0) = 0.30;
uniform float band_freq : hint_range(0.2, 8.0) = 6.0;
uniform float hue_seed = 0.0;
uniform int style = 0;

const int STYLE_COUNT = 12;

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

// 00 鎏金拉丝：细腻香槟金拉丝斜纹 + 珍珠光泽斜扫
vec3 style_brushed_gold(vec2 px, vec2 h, float phase) {
	float t = px.x / card_size.x * 0.64 + px.y / card_size.y * 0.44;
	float s = fract(t - phase * 1.15 + hue_seed);
	float sweep = exp(-pow((s - 0.5) * 4.5, 2.0));
	float core = exp(-pow((s - 0.5) * 14.0, 2.0));
	float brush = 0.5 + 0.5 * sin((px.x * 0.65 + px.y * 0.35) * 1.45);
	vec3 champagne = vec3(0.96, 0.86, 0.62);
	vec3 pearl = vec3(1.0, 0.97, 0.90);
	return champagne * (sweep * (0.34 + brush * 0.22)) + pearl * core * 0.38;
}

// 01 星盘金蚀：以卡面上半区徽章为圆心的同心星盘刻度 + 16 道太阳放射金丝
vec3 style_astrolabe_etch(vec2 px, vec2 h, float phase) {
	vec2 center = vec2(card_size.x * 0.5, card_size.y * 0.34);
	vec2 p = px - center;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float rays = pow(0.5 + 0.5 * cos(ang * 16.0 + hue_seed * 6.28), 18.0);
	float ring1 = exp(-pow((r - min(h.x, h.y) * 0.66) * 0.12, 2.0));
	float ring2 = exp(-pow((r - min(h.x, h.y) * 0.40) * 0.16, 2.0));
	float ticks = pow(0.5 + 0.5 * cos(ang * 12.0 + phase * 2.5), 12.0);
	float t = px.x / card_size.x * 0.60 + px.y / card_size.y * 0.45;
	float sweep = exp(-pow((fract(t - phase * 1.1 + hue_seed) - 0.5) * 4.4, 2.0));
	vec3 gold_deep = vec3(0.90, 0.72, 0.36);
	vec3 gold_hi = vec3(1.0, 0.93, 0.72);
	vec3 col = gold_deep * (rays * 0.35 + (ring1 + ring2 * 0.65) * (0.40 + 0.60 * ticks)) * (0.45 + sweep * 1.0);
	col += gold_hi * sweep * 0.32;
	return col;
}

// 02 金箔撒砂：和风「撒金箔」工艺，错落碎金箔片随角度闪烁
vec3 style_gold_leaf(vec2 px, vec2 h, float phase) {
	vec2 uv = px / card_size;
	vec2 guv = uv * vec2(11.0, 15.0);
	vec2 g = floor(guv);
	vec2 f = fract(guv);
	float d1 = 8.0;
	vec2 best_rnd = vec2(0.5);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 n = vec2(float(x), float(y));
			vec2 rnd = hash22(g + n + hue_seed * 41.0);
			vec2 pt = n + 0.5 + (rnd - 0.5) * 0.85;
			float d = length(pt - f);
			if (d < d1) {
				d1 = d;
				best_rnd = rnd;
			}
		}
	}
	float flake = step(0.62, best_rnd.x) * smoothstep(0.42, 0.16, d1);
	float glint = pow(0.5 + 0.5 * sin(uv.x * 4.0 + uv.y * 3.0 + best_rnd.y * 18.0 - phase * 5.0), 3.0);
	float sweep = exp(-pow((fract(uv.x * 0.6 + uv.y * 0.4 - phase * 0.9 + hue_seed) - 0.5) * 5.0, 2.0));
	vec3 gold = mix(vec3(0.86, 0.62, 0.22), vec3(1.0, 0.90, 0.56), glint);
	return gold * (flake * (0.28 + glint * 0.55) + sweep * 0.18);
}

// 03 碎钻冰晶：高精度 Voronoi 宝石多面体切面，克制冷银/香槟折射
vec3 style_diamond_ice(vec2 px, vec2 h, float phase) {
	vec2 uv = px / card_size;
	vec2 guv = uv * vec2(14.0, 20.0);
	vec2 g = floor(guv);
	vec2 f = fract(guv);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 best_rand = vec2(0.5);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 n = vec2(float(x), float(y));
			vec2 rnd = hash22(g + n + hue_seed * 53.0);
			vec2 pt = n + 0.5 + (rnd - 0.5) * 0.90;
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
	float seam = smoothstep(0.012, 0.05, d2 - d1);
	vec2 nrm = normalize(best_rand * 2.0 - 1.0 + vec2(0.001));
	float face = 0.42 + 0.58 * abs(dot(nrm, vec2(0.55, 0.83)));
	float lit = pow(0.5 + 0.5 * sin(dot(px, vec2(0.02, 0.045)) + best_rand.x * 20.0 + TIME * 1.1), 4.0);
	float hue = fract(hue_seed + 0.52 + best_rand.y * 0.22 + phase * 0.10);
	vec3 tint = mix(vec3(0.92, 0.96, 1.0), hue2rgb(hue), 0.38);
	return (tint * face * lit * 0.52 + vec3(1.0, 0.98, 0.92) * face * pow(lit, 3.0) * 0.28) * seam;
}

// 04 极光丝绒：低饱和翡翠与琥珀金交织的丝绸光浪
vec3 style_aurora_velvet(vec2 px, vec2 h, float phase) {
	vec2 uv = px / card_size;
	float w1 = sin(uv.x * 4.2 + uv.y * 2.6 + phase * 3.8 + hue_seed * 6.28);
	float w2 = cos(uv.y * 4.8 - uv.x * 2.0 - phase * 2.8);
	float ribbon = pow(0.5 + 0.5 * sin((w1 + w2) * 1.45), 6.0);
	vec3 emerald = vec3(0.32, 0.92, 0.72);
	vec3 amber = vec3(1.0, 0.86, 0.50);
	vec3 mix_col = mix(emerald, amber, 0.5 + 0.5 * w1);
	return mix_col * ribbon * 0.78;
}

// 05 猫眼宝石：竖直锐利光柱随相位左右游走
vec3 style_cateye(vec2 px, vec2 h, float phase) {
	float x = px.x / card_size.x;
	float cx = 0.5 + sin(phase * 1.8 + hue_seed * 6.28) * 0.40;
	float slit = exp(-pow((x - cx) * 14.0, 2.0));
	float core = exp(-pow((x - cx) * 52.0, 2.0));
	float hue = fract(hue_seed + px.y / card_size.y * 0.35 + phase * 0.2);
	vec3 tint = mix(vec3(1.0, 0.96, 0.86), hue2rgb(hue), 0.32);
	return tint * (slit * 0.48 + core * 0.78) * (0.68 + 0.32 * sin(px.y * 0.02 + TIME));
}

// 06 珍珠棱镜：克制饱和度的珍珠母贝宽棱镜斜扫（白金芯 + 边缘微弱虹彩）
vec3 style_pearl_prism(vec2 px, vec2 h, float phase) {
	float t = px.x / card_size.x * 0.58 + px.y / card_size.y * 0.52;
	float s = fract(t - phase * 1.25 + hue_seed * 1.4);
	float band = exp(-pow((s - 0.5) * 4.2, 2.0));
	float band2 = exp(-pow((fract(s + 0.5) - 0.5) * 5.0, 2.0)) * 0.35;
	float hue = fract(hue_seed + s * 0.75 + phase * 0.22);
	vec3 pearl_rainbow = mix(vec3(0.98, 0.96, 0.92), hue2rgb(hue), 0.42);
	float core = exp(-pow((s - 0.5) * 12.0, 2.0));
	return pearl_rainbow * (band + band2) * 0.55 + vec3(1.0, 0.98, 0.94) * core * 0.35;
}

// 07 流金星屑：暗场微光金粉与十字星芒（4-point star sparkle）
vec3 style_starlight_dust(vec2 px, vec2 h, float phase) {
	vec2 g = px / 18.0;
	vec2 cell = floor(g);
	vec2 sub = fract(g) - 0.5;
	float rnd = hash21(cell + hue_seed * 73.0);
	float tw = pow(0.5 + 0.5 * sin(TIME * 2.2 + rnd * 36.0 + phase * 3.0), 5.0);
	float cross_x = exp(-abs(sub.y) * 18.0) * exp(-abs(sub.x) * 4.5);
	float cross_y = exp(-abs(sub.x) * 18.0) * exp(-abs(sub.y) * 4.5);
	float star = (cross_x + cross_y) * step(0.76, rnd) * tw;
	vec2 cell2 = floor(px / 4.0);
	float rnd2 = hash21(cell2 + 17.0);
	float fine = step(0.965, rnd2) * pow(0.5 + 0.5 * sin(TIME * 3.0 + rnd2 * 40.0), 4.0);
	vec3 gold = mix(vec3(1.0, 0.92, 0.68), vec3(0.96, 0.98, 1.0), rnd);
	return gold * (star * 0.95 + fine * 0.65);
}

// 08 绯红樱吹：暗朱红与暖金斜向流沙光带，带樱瓣微光
vec3 style_sakura_crimson(vec2 px, vec2 h, float phase) {
	vec2 uv = px / card_size;
	float t = uv.x * 0.62 + uv.y * 0.48;
	float wave = pow(0.5 + 0.5 * sin((t - phase * 1.3) * 6.28318 * 1.4 + hue_seed * 6.28), 5.0);
	vec3 crimson = vec3(0.96, 0.38, 0.34);
	vec3 sakura_gold = vec3(1.0, 0.84, 0.62);
	vec3 col = mix(crimson, sakura_gold, wave) * (0.18 + wave * 0.58);
	vec2 g = px / 22.0;
	vec2 cell = floor(g);
	vec2 sub = fract(g) - 0.5;
	float rnd = hash21(cell + hue_seed * 29.0);
	float petal = smoothstep(0.28, 0.05, length(sub * vec2(1.0, 1.6))) * step(0.78, rnd);
	float bl = pow(0.5 + 0.5 * sin(TIME * 2.0 + rnd * 30.0), 4.0);
	col += vec3(1.0, 0.72, 0.76) * petal * bl * 0.55;
	return col;
}

// 09 熔岩裂金：黑曜石底上熔融黄金与赤焰细裂纹（彩蛋「底牌」专属）
vec3 style_molten_gold(vec2 px, vec2 h, float phase) {
	vec2 uv = px / card_size;
	vec2 period = vec2(4.0, 5.0);
	vec2 p = uv * period + vec2(phase * 0.6, phase * 0.4);
	float n = ridged(vnoise_tile(p, period));
	float n2 = ridged(vnoise_tile(p * 2.0 + vec2(-phase * 0.5, phase * 0.3), period * 2.0));
	float crack = smoothstep(0.88, 0.99, n) + smoothstep(0.92, 1.0, n2) * 0.55;
	float glow = smoothstep(0.60, 0.95, n) * 0.20;
	float pulse = 0.85 + 0.15 * sin(TIME * 1.6 + phase * 4.0);
	vec3 hot = mix(vec3(1.0, 0.45, 0.10), vec3(1.0, 0.88, 0.42), pow(n, 3.0));
	return (vec3(0.25, 0.04, 0.02) * glow + hot * crack) * pulse;
}

// 10 秘银蚀刻：钞票防伪级交叉 Guilloché 细纹 + 银金扫光
vec3 style_silver_guilloche(vec2 px, vec2 h, float phase) {
	vec2 uv = px / card_size;
	float g1 = 0.5 + 0.5 * sin((px.x * 0.55 + px.y * 0.55) * 0.9);
	float g2 = 0.5 + 0.5 * sin((px.x * 0.55 - px.y * 0.55) * 0.9);
	float mesh = pow(g1 * g2, 2.2);
	float t = uv.x * 0.68 + uv.y * 0.38;
	float sweep = exp(-pow((fract(t - phase * 1.2 + hue_seed) - 0.5) * 4.6, 2.0));
	vec3 silver = vec3(0.86, 0.92, 0.98);
	vec3 gold = vec3(1.0, 0.90, 0.66);
	return mix(silver, gold, sweep) * (mesh * 0.28 + sweep * 0.45);
}

// 11 紫晶幻彩：哥特星盘深邃紫晶与星蓝低饱和流光
vec3 style_amethyst(vec2 px, vec2 h, float phase) {
	vec2 uv = px / card_size;
	float t = uv.x * 0.55 + uv.y * 0.55;
	float w = pow(0.5 + 0.5 * sin((t - phase * 1.25) * 6.28318 * 1.5 + hue_seed * 6.28), 5.0);
	vec3 violet = vec3(0.68, 0.48, 0.96);
	vec3 astral = vec3(0.45, 0.78, 1.0);
	vec3 col = mix(violet, astral, 0.5 + 0.5 * sin(uv.y * 4.0 + phase * 3.0));
	vec2 d = abs(px - h) / h;
	float rim = smoothstep(0.62, 0.98, max(d.x, d.y));
	return col * (w * 0.58 + rim * 0.32) + vec3(0.98, 0.92, 0.78) * pow(w, 3.0) * 0.24;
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
		col = style_brushed_gold(px, h, phase);
	} else if (style == 1) {
		col = style_astrolabe_etch(px, h, phase);
	} else if (style == 2) {
		col = style_gold_leaf(px, h, phase);
	} else if (style == 3) {
		col = style_diamond_ice(px, h, phase);
	} else if (style == 4) {
		col = style_aurora_velvet(px, h, phase);
	} else if (style == 5) {
		col = style_cateye(px, h, phase);
	} else if (style == 6) {
		col = style_pearl_prism(px, h, phase);
	} else if (style == 7) {
		col = style_starlight_dust(px, h, phase);
	} else if (style == 8) {
		col = style_sakura_crimson(px, h, phase);
	} else if (style == 9) {
		col = style_molten_gold(px, h, phase);
	} else if (style == 10) {
		col = style_silver_guilloche(px, h, phase);
	} else {
		col = style_amethyst(px, h, phase);
	}

	// 去雾提纯：保持暗部纯粹通透
	col = max(col - vec3(0.02), vec3(0.0)) * 1.10;

	// 实体闪卡分区遮罩：下半部文字阅读舱压低内部杂光，保留四周 8px 烫金镜面流光
	float rim_mask = smoothstep(-8.5, -1.2, sd);
	float text_safe = 1.0 - smoothstep(0.54, 0.63, UV.y) * 0.84;
	float zone_mask = max(text_safe, rim_mask);

	// 边框微流金高光：让闪卡边缘与卡框浑然一体
	float rim_glint = rim_mask * pow(0.5 + 0.5 * sin((UV.x + UV.y) * 6.28318 - phase * 4.5 + hue_seed * 6.28), 6.0);
	col = col * zone_mask + vec3(1.0, 0.90, 0.65) * rim_glint * 0.34;

	COLOR = vec4(col * strength, inside);
}

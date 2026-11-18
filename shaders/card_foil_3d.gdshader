// 逐行移植自 holo-cards/shaders.js 的 FRONT_FRAG（棱光档案的箔面）。
//
// 关键决定：**不用 PBR 光照**。参考实现是「贴图 + 屏幕混合叠加层」，最后
// clamp 到 LDR；搬进 Godot 的 spatial 管线后被 ALBEDO/METALLIC/光照重新
// 着色，必然发灰发脏。所以这里 ALBEDO=0、METALLIC=0、ROUGHNESS=1，全部
// 颜色走 EMISSION —— 几何（厚度/边缘）来自 3D，着色完全由本文件算，和
// 参考实现一一对应。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D card_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform vec3 cam_pos;
uniform vec3 light_pos;

uniform float uTime = 0.0;
uniform float exposure : hint_range(0.0, 2.0) = 0.78;
uniform float intensity : hint_range(0.0, 1.0) = 0.72;
uniform float scale : hint_range(0.0, 1.0) = 0.54;
uniform float emboss : hint_range(0.0, 1.0) = 0.34;
uniform float star_intensity : hint_range(0.0, 2.0) = 0.62;
uniform float star_density : hint_range(0.0, 1.0) = 0.58;
uniform float glitter_density : hint_range(0.0, 1.0) = 0.42;
uniform float spacing1 : hint_range(0.0, 1.0) = 0.44;
uniform float spacing2 : hint_range(0.0, 1.0) = 0.66;
uniform float dir1 = 28.0;
uniform float dir2 = -54.0;
uniform float grating2 : hint_range(0.0, 1.0) = 0.48;
uniform float angle_spread : hint_range(0.0, 1.0) = 0.56;
// 光栅锐度。参考站的 mix(64,14) 是给大尺寸 3D 展示调的；到卡片尺寸上
// 就是一堆细线，只剩两条线交叉的地方看得见（"只有一部分有彩虹"的直接原因）。
uniform float grating_k : hint_range(2.0, 64.0) = 12.0;
uniform float mask_feather : hint_range(0.0, 1.0) = 0.30;
uniform vec4 art_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float scope = 0.0;
// 诊断用：0=正常 1=两组光栅+gate 2=spectral 3=foil
uniform int dbg = 0;
uniform float dark_floor : hint_range(0.0, 1.0) = 0.55;   // 0 = 整张卡，1 = 只在插画区，2 = 只在插画外

uniform float fx_smooth : hint_range(0.0, 1.0) = 1.0;
uniform float fx_brush : hint_range(0.0, 1.0) = 0.0;
uniform float fx_cylinder : hint_range(0.0, 1.0) = 0.0;
uniform float fx_cross : hint_range(0.0, 1.0) = 0.0;
uniform float fx_ice : hint_range(0.0, 1.0) = 0.0;
uniform float fx_glitter : hint_range(0.0, 1.0) = 1.0;
uniform float fx_water : hint_range(0.0, 1.0) = 0.0;
uniform float fx_cateye : hint_range(0.0, 1.0) = 0.0;

const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	float n = hash21(p);
	return vec2(n, hash21(p + 19.19));
}

vec2 rot(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	// Godot 的 mat2 必须用列向量构造
	return mat2(vec2(c, -s), vec2(s, c)) * p;
}

float sdRoundBox(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

vec3 spectrum(float t) {
	vec3 c = 0.5 + 0.5 * cos(TAU * (t + vec3(0.0, 0.333, 0.667)));
	return c * c * (3.0 - 2.0 * c);
}

vec3 grating(vec2 p, float angle, float freq, float shift) {
	vec2 g = vec2(cos(angle), sin(angle));
	float base = dot(p, g) * freq + shift;
	float spread = 0.03 + angle_spread * 0.11;
	vec3 phase = base + vec3(-spread, 0.0, spread);
	float k = grating_k;
	vec3 wave = 0.5 + 0.5 * cos(TAU * phase);
	return pow(wave, vec3(k)) * 1.1;
}

void fragment() {
	vec2 uv = UV;
	vec4 tex = texture(card_tex, uv);
	vec3 base = tex.rgb;
	vec2 texel = 1.0 / vec2(textureSize(card_tex, 0));

	// 卡面圆角：用贴图 alpha 当作形状（外面 discard 掉，露出 3D 侧墙）
	if (tex.a < 0.5) {
		discard;
	}

	// 插画区遮罩（对齐的镭射范围）
	vec2 art_center = art_rect.xy + art_rect.zw * 0.5;
	vec2 art_p = (uv - art_center) * vec2(63.0, 88.0);
	vec2 art_half = art_rect.zw * 0.5 * vec2(63.0, 88.0);
	float art_sd = sdRoundBox(art_p, art_half, 1.35);
	float feather = 0.03 + mask_feather * 0.95;
	float art_mask = 1.0 - smoothstep(-feather, feather, art_sd);
	float scope_mask = 1.0;
	if (scope > 0.5 && scope < 1.5) {
		scope_mask = art_mask;
	} else if (scope > 1.5) {
		scope_mask = 1.0 - art_mask;
	}
	float mask = scope_mask;

	// 卡面局部物理坐标（高度 = 1）
	vec2 p = (uv - 0.5) * vec2(0.715909, 1.0);
	vec2 card_p = (uv - 0.5) * vec2(63.0, 88.0);
	float edge_sd = sdRoundBox(card_p, vec2(31.4, 43.9), 5.04);
	float rim = 1.0 - smoothstep(0.0, 1.4, abs(edge_sd));

	vec3 N = normalize(NORMAL);
	vec3 V = normalize(cam_pos - VERTEX);
	vec3 L = normalize(light_pos - VERTEX);
	vec3 H = normalize(L + V);
	float ndv = clamp(dot(N, V), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 3.0);

	// 印刷墨迹的浮雕法线（箔面被底下的字顶起来）
	float l_c = dot(base, LUMA);
	float l_x = dot(texture(card_tex, uv + vec2(texel.x * 1.6, 0.0)).rgb, LUMA);
	float l_y = dot(texture(card_tex, uv + vec2(0.0, texel.y * 1.6)).rgb, LUMA);
	vec2 ink_grad = vec2(l_x - l_c, l_y - l_c);
	// 卡面是 XY 平面上的 quad，切线就是 +X / +Y（world space）
	N = normalize(N - vec3(1.0, 0.0, 0.0) * ink_grad.x * emboss * 3.4
		- vec3(0.0, 1.0, 0.0) * ink_grad.y * emboss * 3.4);
	float relief = clamp(length(ink_grad) * 6.5, 0.0, 1.0) * emboss;

	vec3 R = reflect(-V, N);
	float spec = pow(max(dot(N, H), 0.0), 140.0);
	float env_band = exp(-pow((R.y - 0.015) * 5.2, 2.0));
	vec3 silver = vec3(0.035, 0.04, 0.055) + vec3(0.82, 0.88, 0.99) * env_band * 0.92;
	silver += vec3(0.95, 0.86, 0.7) * exp(-pow((R.x + 0.18) * 5.0, 2.0)) * 0.07;
	silver += vec3(1.0) * spec * 1.15;

	// 两组交叉光栅：随视角/光照移动的衍射
	float tilt = N.x * 1.25 + N.y * 0.85;
	float light_influence = (L.x * 0.72 + L.y * 0.44);
	float shift1 = tilt * (0.55 + angle_spread * 2.4) + light_influence * (0.75 + angle_spread * 1.25) + uTime * 0.018;
	float shift2 = shift1 * 1.31 + 0.41 + light_influence * 0.33;
	float freq1 = mix(7.8, 2.2, clamp(spacing1, 0.0, 1.0));
	float freq2 = mix(9.8, 2.9, clamp(spacing2, 0.0, 1.0));
	vec3 diff1 = grating(p, radians(dir1), freq1, shift1);
	vec3 diff2 = grating(p, radians(dir2), freq2, shift2);

	float tex_scale = mix(0.55, 2.3, scale);
	vec3 fx = vec3(0.0);

	// 01 — 平滑箔面
	if (fx_smooth > 0.0001) {
		float silk = 0.5 + 0.5 * sin((p.x * 1.6 - p.y * 2.1) * 4.2 + shift1 * 0.85);
		float satin = pow(silk, 5.0);
		vec3 smooth_foil = spectrum(0.16 + p.x * 0.2 + p.y * 0.12 + shift1 * 0.055);
		vec3 layer = smooth_foil * (0.035 + 0.2 * satin) + vec3(0.012 * satin);
		fx += layer * fx_smooth;
	}

	// 02 — 拉丝纤维
	if (fx_brush > 0.0001) {
		vec2 bp = rot(p, 0.62);
		float bristle = 0.5 + 0.5 * sin(bp.y * (245.0 * tex_scale) + sin(bp.x * 24.0) * 1.8 + shift1 * 0.6);
		bristle = pow(bristle, 3.0);
		float drag = exp(-pow((bp.y + 0.13 * sin(bp.x * 2.8 + uTime * 0.15 + shift1 * 0.35)) * 16.0, 2.0));
		float stretch = 0.5 + 0.5 * sin(bp.x * (17.0 * tex_scale) - uTime * 0.3 + shift1 * 0.5);
		float fibre_band = pow(0.5 + 0.5 * sin(bp.x * 2.6 + bp.y * 1.4 + shift1 * 0.5), 12.0);
		vec3 brushed = vec3(0.78, 0.86, 1.0) * (bristle * 0.28 + drag * (stretch * 0.62 + fibre_band * 1.05));
		brushed += spectrum(bp.x * 0.32 + 0.12) * drag * (0.16 + fibre_band * 0.42);
		fx += brushed * fx_brush;
	}

	// 03 — 柱状光带
	if (fx_cylinder > 0.0001) {
		float cyl = 0.5 + 0.5 * cos(p.x * (11.5 * tex_scale) + shift1 * 1.45);
		float cyl_core = pow(cyl, 5.0);
		float cyl_edge = pow(cyl, 30.0);
		vec3 cyl_col = spectrum(p.x * 0.42 + shift1 * 0.07 + 0.1);
		fx += fx_cylinder * (cyl_col * cyl_core * 0.34 + vec3(0.8, 0.86, 1.0) * cyl_edge * 0.62);
	}

	// 04 — 交叉网纹（交点亮）
	if (fx_cross > 0.0001) {
		vec2 cp = rot(p, 0.82);
		float hatch1 = pow(0.5 + 0.5 * sin(cp.x * (92.0 * tex_scale) + shift1 * 0.8), 10.0);
		float hatch2 = pow(0.5 + 0.5 * sin(cp.y * (92.0 * tex_scale) - shift1 * 0.7), 10.0);
		float inter = hatch1 * hatch2;
		vec3 cross_col = spectrum(cp.x * 0.3 + shift1 * 0.04 + 0.3);
		fx += fx_cross * (vec3(0.7, 0.8, 1.0) * (hatch1 + hatch2) * 0.16
			+ vec3(1.2, 1.04, 0.84) * inter * 2.4 + cross_col * inter * 0.32);
	}

	// 05 — 碎冰（voronoi 面片）
	if (fx_ice > 0.0001) {
		vec2 vp = rot(p, 0.31) * (6.0 + tex_scale * 7.0);
		vec2 v_cell = floor(vp);
		vec2 v_frac = fract(vp);
		float min_dist = 9.0;
		float edge_dist = 9.0;
		float cell_id = 0.0;
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec2 g = vec2(float(i), float(j));
				vec2 off = hash22(v_cell + g);
				vec2 rv = g + off - v_frac;
				float d = dot(rv, rv);
				if (d < min_dist) {
					edge_dist = min_dist;
					min_dist = d;
					cell_id = hash21(v_cell + g);
				} else if (d < edge_dist) {
					edge_dist = d;
				}
			}
		}
		float shard_edge = sqrt(edge_dist) - sqrt(min_dist);
		float facet = smoothstep(0.012, 0.2, shard_edge);
		float shard_rim = 1.0 - smoothstep(0.0, 0.07, shard_edge);
		vec3 ice_col = spectrum(cell_id * 0.73 + p.x * 0.17 + p.y * 0.11 + shift1 * 0.055);
		fx += fx_ice * (ice_col * (0.06 + 0.24 * facet) + ice_col * shard_rim * 0.82
			+ vec3(0.82, 0.9, 1.0) * shard_rim * 0.22);
	}

	// 06 — 散落闪粉
	if (fx_glitter > 0.0001) {
		vec2 gp = uv * (60.0 + glitter_density * 120.0) * (0.7 + tex_scale * 0.5);
		vec2 g_cell = floor(gp);
		vec2 gf = fract(gp) - 0.5;
		vec2 g_off = (hash22(g_cell) - 0.5) * 0.66;
		vec2 g_delta = gf - g_off;
		float g_on = step(1.0 - (0.08 + glitter_density * 0.6), hash21(g_cell + 7.1));
		float g_size = 0.06 + 0.13 * hash21(g_cell + 3.3);
		float g_point = 1.0 - smoothstep(0.0, g_size, length(g_delta));
		g_point = pow(g_point, 1.2);
		float g_flare_h = exp(-abs(g_delta.x) * 16.0) * exp(-abs(g_delta.y) * 4.0);
		float g_flare_v = exp(-abs(g_delta.y) * 16.0) * exp(-abs(g_delta.x) * 4.0);
		float g_twinkle = 0.5 + 0.5 * sin(uTime * (2.0 + 5.0 * hash21(g_cell + 1.7)) + hash21(g_cell + 4.9) * TAU);
		vec3 g_color = spectrum(hash21(g_cell + 9.2) + uTime * 0.015 + shift1 * 0.04);
		fx += fx_glitter * (g_point * g_on * g_twinkle * g_color * 2.5
			+ g_point * g_on * vec3(0.9, 0.94, 1.0) * 0.32
			+ (g_flare_h + g_flare_v) * g_on * g_twinkle * g_color * 0.24);
	}

	// 07 — 水波纹 / 焦散
	if (fx_water > 0.0001) {
		float wr = length(p * vec2(1.0, 0.9) - vec2(0.18 * sin(uTime * 0.22), 0.1 * cos(uTime * 0.17)));
		float wave = sin(wr * (44.0 + tex_scale * 36.0) - uTime * 2.2 + 1.0);
		float caustic = pow(0.5 + 0.5 * wave, 7.0);
		float ripple = pow(0.5 + 0.5 * sin(wr * (25.0 * tex_scale) - uTime * 1.7 + shift1 * 0.35), 10.0);
		vec3 water_col = spectrum(wr * 0.36 + shift1 * 0.06 + 0.2);
		float ripple_edge = pow(0.5 + 0.5 * sin(wr * (25.0 * tex_scale) - uTime * 1.7 + shift1 * 0.35 + 1.2), 26.0);
		fx += fx_water * (water_col * ripple * 0.46 + vec3(0.55, 0.76, 1.0) * caustic * 0.44
			+ water_col * ripple_edge * 0.62);
	}

	// 08 — 猫眼
	if (fx_cateye > 0.0001) {
		vec2 eye_p = rot(p, 1.12);
		float eye_center = 0.16 * sin(uTime * 0.45 + 0.35) + shift1 * 0.018;
		float lens = exp(-pow((eye_p.y - eye_center) / 0.05, 2.0)) * exp(-pow(eye_p.x / 0.4, 6.0));
		float lens_edge = exp(-pow((eye_p.y - eye_center + 0.06 * sin(eye_p.x * 8.0 + uTime * 0.7)) / 0.014, 2.0))
			* exp(-pow(eye_p.x / 0.47, 4.0));
		vec3 lens_col = vec3(0.9, 0.95, 1.0) * lens * 0.95
			+ spectrum(eye_p.y * 2.0 + eye_p.x * 0.3 + shift1 * 0.08 + 0.4) * lens_edge * 1.0;
		fx += fx_cateye * lens_col;
	}

	// 四芒星闪点
	float star_grid = 11.0 + star_density * 19.0;
	vec2 sp = uv * vec2(star_grid * 0.78, star_grid) * (0.72 + scale * 0.42);
	vec2 s_cell = floor(sp);
	vec2 sf = fract(sp) - 0.5;
	vec2 s_off = (hash22(s_cell) - 0.5) * 0.56;
	vec2 s_delta = sf - s_off;
	float s_angle = hash21(s_cell + 4.4) * TAU;
	s_delta = rot(s_delta, s_angle);
	vec2 ad = abs(s_delta);
	float s_core = exp(-dot(s_delta, s_delta) * 620.0);
	float s_h = exp(-ad.x * 11.0) * exp(-ad.y * 3.6);
	float s_v = exp(-ad.y * 11.0) * exp(-ad.x * 3.6);
	vec2 sd = rot(s_delta, 0.785398) * 1.35;
	vec2 add = abs(sd);
	float s_d = exp(-add.x * 15.0) * exp(-add.y * 5.0) + exp(-add.y * 15.0) * exp(-add.x * 5.0);
	float s_glow = exp(-dot(s_delta, s_delta) * 26.0) * 0.3;
	float star_shape = min(3.0, s_core * 2.0 + (s_h + s_v) * 0.72 + s_d * 0.18 + s_glow);
	float star_on = step(1.0 - (0.025 + star_density * 0.15), hash21(s_cell + 1.9));
	float star_twinkle = 0.38 + 0.62 * sin(uTime * (1.5 + hash21(s_cell + 6.3) * 3.8) + hash21(s_cell + 2.2) * TAU);
	star_twinkle = 0.2 + 0.8 * star_twinkle * star_twinkle;
	vec3 star_col = mix(vec3(1.0), spectrum(hash21(s_cell + 8.8) * 0.9 + uTime * 0.018 + shift1 * 0.05 + 0.2), 0.82);
	float star_amount = star_shape * star_on * star_twinkle * star_intensity;
	star_amount *= smoothstep(0.03, 0.34, hash21(s_cell + 11.3));

	// 合成：集中的谱带，绝不整面刷一层彩色
	float lum = dot(base, LUMA);
	float ink = smoothstep(0.018, 0.3, lum);
	float dark_guard = mix(dark_floor, 1.0, ink);
	// beam 决定「箔落在哪」：参考站是 0.48+0.52*pow(...,2)，铺得比较满；
	// 我们的卡面本身信息多（中文描述），铺满会把字压掉，所以收窄成一条斜带。
	float beam = 0.14 + 0.86 * pow(0.5 + 0.5 * cos((p.x * 0.85 - p.y * 1.15) * 2.3 + shift1 * 0.2), 6.0);
	vec3 diff = (diff1 + diff2 * grating2 * 0.8) * beam;
	float diff_lum = dot(diff, LUMA);
	float band_gate = smoothstep(0.02, 0.28, diff_lum);
	vec3 spectral = diff / max(diff_lum, 0.02);
	spectral = mix(vec3(0.97, 0.98, 1.0), spectral, 0.9);
	float foil_strength = 0.4 + 0.48 * intensity;
	vec3 foil = (spectral * band_gate * exposure * dark_guard * mask) * 0.58 * foil_strength;
	foil += (fx * exposure * dark_guard * mask) * 0.82 * foil_strength;
	// 只在一条斜带上显色：参考站整面铺满是因为它的卡面是插画，
	// 我们这张卡下半截是中文描述，铺满会把字糊掉。
	float foil_band = pow(0.5 + 0.5 * cos((p.x * 0.85 - p.y * 1.15) * 2.0 + shift1 * 0.18), 3.0);
	foil *= 0.22 + 0.78 * foil_band;

	vec3 col = base;
	// 不再用"屏幕混合"：我们的卡面是上亮下暗的渐变，screen 在亮的地方被压平，
	// 于是只有下半张出现彩虹（"只有一半"的真正原因）。改成按底色亮度归一的加色：
	// 亮底少加一点、暗底多加一点，整张卡都均匀有箔。
	float base_lum = dot(base, LUMA);
	float add_gate = mix(1.0, 0.45, smoothstep(0.05, 0.45, base_lum));
	col += clamp(foil, vec3(0.0), vec3(1.0)) * add_gate;

	// 墨迹底下的金属反射
	// 银色反射只给「有墨/有边缘」的地方：这张卡的底是暗渐变，参考站那种
	// 整面铺银会把卡洗成一块灰塑料（这是"质感差"的第二个来源）。
	col += silver * mask * exposure * mix(0.35, 1.0, ink) * (0.22 * ink + 0.26 * fres) * (0.45 + 0.55 * intensity);
	col += vec3(1.0, 0.94, 0.8) * relief * mask * 0.14;

	// 闪点压最上面
	col += star_col * star_amount * mask * (0.42 + 0.58 * ink) * 1.45;
	// 卡缘高光去掉了：远看像相框。只留一丝（0.02）保证圆角处不会出现硬切。
	col += vec3(0.66, 0.74, 0.92) * rim * mask * (0.02 + 0.03 * fres);

	// 极轻微的暖色调
	col = mix(col, col * vec3(1.0, 0.985, 0.96), 0.12);

	if (dbg == 1) {
		ALBEDO = vec3(clamp(diff1.r * 2.0, 0.0, 1.0), clamp(diff2.r * 2.0, 0.0, 1.0), band_gate);
	} else if (dbg == 2) {
		ALBEDO = clamp(spectral, vec3(0.0), vec3(1.0));
	} else if (dbg == 3) {
		ALBEDO = clamp(foil * 3.0, vec3(0.0), vec3(1.0));
	} else if (dbg == 4) {
		ALBEDO = vec3(clamp(dark_guard, 0.0, 1.0), clamp(mask, 0.0, 1.0), clamp(band_gate, 0.0, 1.0));
	} else if (dbg == 6) {
		ALBEDO = vec3(clamp(foil.r * 30.0, 0.0, 1.0));
	} else if (dbg == 7) {
		ALBEDO = vec3(clamp(diff_lum * 4.0, 0.0, 1.0), clamp(spectral.r * 0.35, 0.0, 1.0), 0.0);
	} else if (dbg == 5) {
		ALBEDO = vec3(clamp(exposure, 0.0, 1.0), clamp(foil_strength * 0.5, 0.0, 1.0), clamp(ink, 0.0, 1.0));
	} else {
		ALBEDO = col;
	}
	ALPHA = 1.0;
}

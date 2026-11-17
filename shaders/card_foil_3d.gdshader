shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// ============================================================
//  3D 卡面箔面（从 holo-cards/shaders.js 的 FRONT_FRAG 移植）
//
//  用途：只给单卡展示用的 3D 卡。战斗手牌仍然是 2D 的
//  shaders/card_foil.gdshader，两者互不影响。
//
//  文字不进这里：card_tex 就是 CardView 摊好的整张卡面
//  （底色 + 卡名 + 描述 + 词条），本 shader 只在它上面叠箔面，
//  所以中文永远清晰，布局也不用跟着 3D 改。
//
//  关键约定（与 2D 版一致）：
//  1. light_uv 是「卡面局部 UV」，不是屏幕坐标 —— 整排卡扫过时依次反光。
//  2. 箔面走「通道调制」而不是整张盖彩虹，否则流派色会被洗掉。
//  3. 第一阶段只做：平滑箔面 + 双层交叉光栅 + 四芒星。
//     8 种效果的函数都在，uniform 默认 0，逐个打开即可。
// ============================================================

uniform sampler2D card_tex : source_color, filter_linear, hint_default_white;

uniform float exposure = 1.0;
uniform float intensity = 1.0;

// 视角/光向（由 holo_card3d.gd 每帧写入）
uniform vec2 light_uv = vec2(0.5, 0.5);
uniform vec2 tilt = vec2(0.0, 0.0);      // 鼠标相对卡心，-1..1
uniform float hdr_boost = 1.6;           // >1.0 的部分交给 3D 的 glow 晕开

// 双层交叉光栅
uniform float dir1 = 38.0;
uniform float dir2 = -64.0;
uniform float spacing1 : hint_range(0.0, 1.0) = 0.62;
uniform float spacing2 : hint_range(0.0, 1.0) = 0.48;
uniform float grating2 : hint_range(0.0, 1.0) = 0.08;
uniform float angle_spread : hint_range(0.0, 1.0) = 0.42;
// 光栅线的锐度。参考站用 64..14（很锐，适合没有文字的 3D 展示）；
// 这张卡上有中文，太锐就成了一张彩虹方格纸，所以默认压到 9。
uniform float grating_k : hint_range(2.0, 64.0) = 30.0;

// 星点
uniform float star_intensity : hint_range(0.0, 3.0) = 0.55;
uniform float star_density : hint_range(0.0, 1.0) = 0.30;

// 8 种表面效果（第 1 阶段只开 smooth）
uniform float fx_smooth : hint_range(0.0, 2.0) = 0.70;
uniform float fx_brush : hint_range(0.0, 2.0) = 0.0;
uniform float fx_cylinder : hint_range(0.0, 2.0) = 0.0;
uniform float fx_cross : hint_range(0.0, 2.0) = 0.0;
uniform float fx_ice : hint_range(0.0, 2.0) = 0.0;
uniform float fx_glitter : hint_range(0.0, 2.0) = 0.0;
uniform float fx_water : hint_range(0.0, 2.0) = 0.0;
uniform float fx_cateye : hint_range(0.0, 2.0) = 0.0;

// Godot 的 spatial shader 内建了 PI / TAU / E，重复声明会编译失败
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
	// Godot 的 mat2 必须用列向量构造，mat2(a,b,c,d) 会报 Invalid arguments
	return mat2(vec2(c, -s), vec2(s, c)) * p;
}

// 平滑光谱：比 2D 版的 hue2rgb 更容易做出「金属反射」的连续色带
vec3 spectrum(float t) {
	vec3 c = 0.5 + 0.5 * cos(TAU * (t + vec3(0.0, 0.333, 0.667)));
	c = c * c * (3.0 - 2.0 * c);
	// 拉对比=提饱和。不拉的话光谱中段是 (0.5,0.5,0.5) 的灰，
	// 叠到深色卡面上就是一层脏绿。
	return clamp((c - 0.5) * 1.85 + 0.5, 0.0, 1.0);
}

// 一层衍射光栅：窄带 + 光谱分离。k 越小条纹越宽（angle_spread 控制）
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

	// 圆角：贴图自带圆角 alpha，直接拿来裁，边不会发糊
	if (tex.a < 0.35) {
		discard;
	}

	// 卡面局部物理坐标（高 = 1），和参考实现一致
	vec2 p = (uv - 0.5) * vec2(0.715909, 1.0);

	// 光向 → 光栅相位。tilt 参与进来，鼠标一动整片光谱就滑
	float light_influence = light_uv.x * 0.72 + light_uv.y * 0.44;
	float tilt_amt = tilt.x * 1.25 + tilt.y * 0.85;
	float shift1 = tilt_amt * (0.55 + angle_spread * 2.4)
		+ light_influence * (0.75 + angle_spread * 1.25) + TIME * 0.018;
	float shift2 = shift1 * 1.31 + 0.41 + light_influence * 0.33;

	float freq1 = mix(7.8, 2.2, clamp(spacing1, 0.0, 1.0));
	float freq2 = mix(9.8, 2.9, clamp(spacing2, 0.0, 1.0));
	vec3 diff1 = grating(p, radians(dir1), freq1, shift1);
	vec3 diff2 = grating(p, radians(dir2), freq2, shift2);

	// ---- 01 平滑箔面：一层斜向"丝绸"底光 ----
	float silk = 0.5 + 0.5 * sin((p.x * 1.6 - p.y * 2.1) * 4.2 + shift1 * 0.85);
	float satin = pow(silk, 5.0);
	vec3 smooth_foil = spectrum(0.16 + p.x * 0.2 + p.y * 0.12 + shift1 * 0.055);
	vec3 fx = smooth_foil * (0.035 + 0.2 * satin) + vec3(0.012 * satin);
	fx *= fx_smooth;

	// ---- 02 拉丝（预留，第 2 阶段） ----
	if (fx_brush > 0.001) {
		vec2 bp = rot(p, 0.62);
		float bristle = 0.5 + 0.5 * sin(bp.y * 245.0 + sin(bp.x * 24.0) * 1.8 + shift1 * 0.6);
		bristle = pow(bristle, 3.0);
		float drag = exp(-pow((bp.y + 0.13 * sin(bp.x * 2.8 + TIME * 0.15 + shift1 * 0.35)) * 16.0, 2.0));
		fx += vec3(0.78, 0.86, 1.0) * (bristle * 0.28 + drag * 0.6) * fx_brush;
	}

	// ---- 03 柱状光束（预留） ----
	if (fx_cylinder > 0.001) {
		float cyl = 0.5 + 0.5 * cos(p.x * 11.5 + shift1 * 1.45);
		fx += spectrum(p.x * 0.42 + shift1 * 0.07 + 0.1) * pow(cyl, 5.0) * 0.34 * fx_cylinder;
	}

	// ---- 04 交叉网纹（预留） ----
	if (fx_cross > 0.001) {
		vec2 cp = rot(p, 0.82);
		float h1 = pow(0.5 + 0.5 * sin(cp.x * 92.0 + shift1 * 0.8), 10.0);
		float h2 = pow(0.5 + 0.5 * sin(cp.y * 92.0 - shift1 * 0.7), 10.0);
		fx += vec3(1.2, 1.04, 0.84) * h1 * h2 * 2.4 * fx_cross;
	}

	// ---- 05 碎冰（预留，9 次 hash，弱机再降） ----
	if (fx_ice > 0.001) {
		vec2 vp = rot(p, 0.31) * 9.0;
		vec2 vCell = floor(vp);
		vec2 vFrac = fract(vp);
		float best = 9.0;
		float second = 9.0;
		float cell_id = 0.0;
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec2 g = vec2(float(i), float(j));
				vec2 off = hash22(vCell + g);
				vec2 rv = g + off - vFrac;
				float d = dot(rv, rv);
				if (d < best) {
					second = best;
					best = d;
					cell_id = hash21(vCell + g);
				} else if (d < second) {
					second = d;
				}
			}
		}
		float ed = sqrt(second) - sqrt(best);
		float rim = 1.0 - smoothstep(0.0, 0.07, ed);
		fx += spectrum(cell_id * 0.73 + shift1 * 0.055) * rim * 0.82 * fx_ice;
	}

	// ---- 06 闪粉（预留） ----
	if (fx_glitter > 0.001) {
		vec2 gp = uv * 120.0;
		vec2 g_cell = floor(gp);
		vec2 g_delta = fract(gp) - 0.5 - (hash22(g_cell) - 0.5) * 0.66;
		float gOn = step(1.0 - 0.15, hash21(g_cell + 7.1));
		float gPoint = 1.0 - smoothstep(0.0, 0.1, length(g_delta));
		fx += spectrum(hash21(g_cell + 9.2) + TIME * 0.015) * gPoint * gOn * 2.5 * fx_glitter;
	}

	// ---- 07 水波（预留） ----
	if (fx_water > 0.001) {
		float wr = length(p * vec2(1.0, 0.9));
		float wave = sin(wr * 44.0 - TIME * 2.2 + 1.0);
		fx += spectrum(wr * 0.36 + shift1 * 0.06 + 0.2) * pow(0.5 + 0.5 * wave, 7.0) * 0.44 * fx_water;
	}

	// ---- 08 猫眼（预留） ----
	if (fx_cateye > 0.001) {
		vec2 eye_p = rot(p, 1.12);
		float center_y = 0.16 * sin(TIME * 0.45 + 0.35) + shift1 * 0.018;
		float lens = exp(-pow((eye_p.y - center_y) / 0.05, 2.0)) * exp(-pow(eye_p.x / 0.4, 6.0));
		fx += vec3(0.9, 0.95, 1.0) * lens * 0.95 * fx_cateye;
	}

	// ---- 四芒星：网格 hash + 十字光晕 + 斜向小瓣 ----
	float star_grid = 11.0 + star_density * 19.0;
	vec2 sp = uv * vec2(star_grid * 0.78, star_grid);
	vec2 sCell = floor(sp);
	vec2 sf = fract(sp) - 0.5;
	vec2 sDelta = sf - (hash22(sCell) - 0.5) * 0.56;
	sDelta = rot(sDelta, hash21(sCell + 4.4) * TAU);
	vec2 ad = abs(sDelta);
	float sCore = exp(-dot(sDelta, sDelta) * 620.0);
	float sH = exp(-ad.x * 11.0) * exp(-ad.y * 3.6);
	float sV = exp(-ad.y * 11.0) * exp(-ad.x * 3.6);
	vec2 sd = rot(sDelta, 0.785398) * 1.35;
	vec2 add = abs(sd);
	float sD = exp(-add.x * 15.0) * exp(-add.y * 5.0) + exp(-add.y * 15.0) * exp(-add.x * 5.0);
	float sGlow = exp(-dot(sDelta, sDelta) * 26.0) * 0.3;
	float star_shape = min(3.0, sCore * 2.0 + (sH + sV) * 0.72 + sD * 0.18 + sGlow);
	float star_on = step(1.0 - (0.025 + star_density * 0.15), hash21(sCell + 1.9));
	float twinkle = 0.38 + 0.62 * sin(TIME * (1.5 + hash21(sCell + 6.3) * 3.8) + hash21(sCell + 2.2) * TAU);
	twinkle = 0.2 + 0.8 * twinkle * twinkle;
	vec3 star_col = mix(vec3(1.0), spectrum(hash21(sCell + 8.8) * 0.9 + TIME * 0.018 + shift1 * 0.05 + 0.2), 0.82);
	float star_amount = star_shape * star_on * twinkle * star_intensity;
	star_amount *= smoothstep(0.03, 0.34, hash21(sCell + 11.3));

	// ---- 合成：先算谱带亮度当门（只在箔带里显色），再通道调制保住流派色 ----
	float beam = 0.48 + 0.52 * pow(0.5 + 0.5 * cos((p.x * 0.85 - p.y * 1.15) * 2.3 + shift1 * 0.2), 2.0);
	vec3 diff = (diff1 + diff2 * grating2 * 0.8) * beam;
	float diff_lum = dot(diff, LUMA);
	// ????? light_uv ????????????????????
	// ??????????????????????
	float t_axis = uv.x * 0.55 + uv.y * 0.45;
	float lt_axis = light_uv.x * 0.55 + light_uv.y * 0.45;
	float band_mask = exp(-pow((t_axis - lt_axis) * 5.6, 2.0));
	// ????????????????????????????
	float band_narrow = exp(-pow((t_axis - lt_axis) * 6.5, 2.0));
	// 带内的细纹：读起来是箔面的褶皱，不是一条抹开的光
	band_mask *= 0.90 + 0.10 * sin((t_axis - lt_axis) * 300.0);
	// 整条光带都显色（宽谱），光栅线只在带里做细节 —— 只靠光栅线会变成
	// 一张长条形的彩虹划痕网，不像箔面。
	vec3 band_col = spectrum(fract(0.55 + t_axis * 0.55 + shift1 * 0.06));
	float lineGate = smoothstep(0.045, 0.55, diff_lum);
	vec3 spectral = diff / max(diff_lum, 0.02);
	spectral = mix(vec3(0.97, 0.98, 1.0), spectral, 0.9);

	float lum = dot(base, LUMA);
	float ink = smoothstep(0.018, 0.3, lum);
	float dark_guard = mix(0.06, 1.0, ink);
	float foil_strength = 0.4 + 0.48 * intensity;

	// 文字保护：卡名/描述是亮的，箔面在亮字上要收住，否则字就被光谱糊掉了
	float text_guard = 1.0 - smoothstep(0.42, 0.72, lum);

	// 通道调制：底色（流派色 + 文字）整体保住，只被光谱"反射"轻推
	vec3 col = base;
	col += band_col * band_mask * 0.40 * foil_strength * text_guard;
	col += spectral * lineGate * band_narrow * band_narrow * 0.26 * foil_strength * text_guard;
	// 光栅线只做点缀：权重高了就是一张彩虹方格纸

	col += fx * exposure * dark_guard * text_guard * 0.55 * foil_strength;
	col = clamp(col, 0.0, 1.0);

	// ????????????????????????????????
	// ??? EMISSION ??? 1.0 ??? + 3D ? glow??? METALLIC?
	ALBEDO = col;
	METALLIC = 0.18;
	ROUGHNESS = 0.30;
	SPECULAR = 0.55;

	// 星点与箔带高光写进 EMISSION 并推到 1.0 以上，交给 3D 的 glow 晕开
	vec3 sparkle = star_col * star_amount * (0.42 + 0.58 * ink) * 0.85 * text_guard;
	vec3 foil_glow = (band_col * 0.45 + spectral * 0.55) * band_mask * dark_guard * text_guard * 0.26 * foil_strength;
	// ?????????????????????????????????
	EMISSION = (sparkle + foil_glow) * hdr_boost * exposure + base * 0.38;
}

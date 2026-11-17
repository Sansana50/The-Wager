shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

// 卡片侧边（银色卡缘）。3D 感有一大半来自这圈金属侧面：
// 只有正面没有侧面时，倾斜看起来还是"一张纸在转"。
// 参数照抄 holo-cards/shaders.js 的 SIDE_FRAG。

uniform float exposure = 1.0;
uniform vec3 tint_edge : source_color = vec3(0.76, 0.82, 0.93);

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float ridge = 0.5 + 0.5 * sin((UV.x + UV.y) * 44.0 + TIME * 0.12);
	vec3 silver = mix(vec3(0.10, 0.12, 0.17), tint_edge, 0.32 + 0.62 * fres);
	silver += vec3(0.95, 0.76, 0.44) * ridge * 0.08;

	ALBEDO = clamp(silver, 0.0, 1.0);
	METALLIC = 0.92;
	ROUGHNESS = 0.18;
	SPECULAR = 0.7;
	EMISSION = silver * 0.06 * exposure;
}

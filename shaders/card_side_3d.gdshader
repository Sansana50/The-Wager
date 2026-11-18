shader_type spatial;
// 不透明：卡缘若走 blend_mix 会进透明队列、不写深度，
// 后画的卡缘就可能压到前面那张卡的卡面上。
render_mode depth_draw_opaque, cull_back, specular_schlick_ggx;

// 卡片侧边：只负责"厚度"，不负责"发光"。
//
// 之前这里是一圈银色高光（照 holo-cards 的 SIDE_FRAG），远看像给卡套了个相框，
// 而参考站那种卡根本没有金属边 —— 它的边只是画本身。所以现在侧墙压成一条
// 比卡面暗一档的深色窄边：侧看能看出厚度，正视几乎看不见。

uniform float exposure = 1.0;
uniform vec3 tint_edge : source_color = vec3(0.76, 0.82, 0.93);

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	// 侧墙取卡面颜色的压暗版：只比卡面暗一点点，不引入新的亮色
	vec3 edge = tint_edge * 0.22;
	edge *= 0.85 + 0.3 * fres;

	ALBEDO = clamp(edge, vec3(0.0), vec3(1.0));
	METALLIC = 0.25;
	ROUGHNESS = 0.55;
	SPECULAR = 0.3;
	EMISSION = vec3(0.0);
}

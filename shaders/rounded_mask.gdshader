shader_type canvas_item;
// ============================================================
//  圆角蒙版：铺在任何 TextureRect 上，把四个角切成圆的。
//
//  为什么不直接给 PNG 做透明圆角：立绘以后要换成真美术，玩家/美术
//  不会记得先切角 —— 蒙版在渲染时切，换什么图都是圆的。
//
//  box 由脚本写入控件尺寸（像素），radius 是圆角半径。
//  用 SDF 算到圆角矩形的距离，边缘 1px 做个 smoothstep 抗锯齿。
//
//  ⚠ 别把采样写成 texture(TEXTURE, UV) * COLOR：在 2D 的 fragment 里，
//  COLOR 输入已经是 texture * modulate 的结果（实测 COLOR@中心 = 立绘上的
//  那个颜色），再乘一次纹理等于把它平方 —— 暗部直接归零、亮部只剩 12%，
//  整张立绘被压成接近黑。这个错误很安静：几何对、圆角对、alpha 对，
//  只有颜色悄悄变暗，很容易被当成「美术本来就偏暗」。
// ============================================================

uniform vec2 box = vec2(120.0, 160.0);
uniform float radius = 14.0;
uniform vec4 edge_color : source_color = vec4(0.06, 0.11, 0.09, 1.0);

void fragment() {
	vec2 half_box = box * 0.5;
	vec2 d = abs(UV * box - half_box) - (half_box - vec2(radius));
	float dist = length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - radius;

	float alpha = 1.0 - smoothstep(-1.0, 0.0, dist);
	vec4 tex = texture(TEXTURE, UV);
	// 边缘 2px 的暗边：亮色立绘贴在深绿桌面上也不会糊出边界。
	// dist 在形状内部为负、边缘为 0，所以「只在边缘」= smoothstep 正向。
	float edge = smoothstep(-2.5, -0.5, dist);
	tex.rgb = mix(tex.rgb, edge_color.rgb, edge * 0.45);
	tex.a *= alpha;
	COLOR = tex;
}

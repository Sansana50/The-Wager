shader_type canvas_item;
// ============================================================
//  圆角蒙版：铺在任何 TextureRect 上，把四个角切成圆的。
//
//  为什么不直接给 PNG 做透明圆角：立绘以后要换成真美术，玩家/美术
//  不会记得先切角 —— 蒙版在渲染时切，换什么图都是圆的。
//
//  box 由脚本写入控件尺寸（像素），radius 是圆角半径。
//  用 SDF 算到圆角矩形的距离，边缘 1px 做个 smoothstep 抗锯齿。
// ============================================================

uniform vec2 box = vec2(120.0, 160.0);
uniform float radius = 14.0;
uniform vec4 edge_color : source_color = vec4(0.06, 0.11, 0.09, 1.0);

void fragment() {
	vec2 half_box = box * 0.5;
	vec2 d = abs(UV * box - half_box) - (half_box - vec2(radius));
	float dist = length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - radius;

	float alpha = 1.0 - smoothstep(-1.0, 0.0, dist);
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	// 右/下 2px 的暗边：亮色立绘贴在深绿桌面上也不会糊出边界
	float edge = 1.0 - smoothstep(-2.5, -0.5, dist);
	tex.rgb = mix(tex.rgb, edge_color.rgb, edge * 0.45);
	tex.a *= alpha;
	COLOR = tex;
}

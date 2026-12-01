extends RefCounted
## 战斗日志：完整记录（隐藏 RichTextLabel，测试与结算用）+ 单行 ticker。
##
## 演出期间先憋住（set_hold(true)），骰子落定后 flush —— 顺序反了就是剧透：
##「你押 3 → 爆了」不能先于骰子出现在日志里。
##
## 2026-12-01 从 main.gd 抽出（main 2628 行）。autoload 由 main 注入：
## 无头 --script 模式下运行时 load 的脚本看不到全局 autoload 名。

const UiTheme = preload("res://scripts/ui_theme.gd")

var box: RichTextLabel
var line: Label
var settings: Object
var hold := false
var buffer: Array[String] = []


func setup(box_: RichTextLabel, line_: Label, settings_: Object) -> void:
	box = box_
	line = line_
	settings = settings_


# 一场新战斗：清空完整日志、丢掉憋住的话
func clear() -> void:
	if box != null:
		box.clear()
	hold = false
	buffer.clear()


func set_hold(on: bool) -> void:
	hold = on


func message(text: String) -> void:
	if box == null:
		return
	if not bool(settings.log_allows(text)):
		return
	if hold:
		buffer.append(text)
		return
	box.append_text(text + "\n")
	_ticker(text)


func flush() -> void:
	if box == null:
		buffer.clear()
		return
	var last := ""
	for ln in buffer:
		box.append_text(str(ln) + "\n")
		last = str(ln)
	buffer.clear()
	if last != "":
		_ticker(last)


# 单行 ticker：只显示最新一条。关键事件（爆牌 / 收手 / 腐蚀 / 破产）换成醒目色，
# 平铺直叙的小事保持暗灰 —— 不然每一行都在喊，等于没人喊。
func _ticker(text: String) -> void:
	if line == null:
		return
	# 「—— 第 N 回合 ——」这种分隔行只在完整日志里有意义，ticker 上留给事件
	if text.begins_with("——"):
		return
	line.text = text
	var col := UiTheme.C_TEXT_DIM
	for key in ["爆", "收手", "腐蚀", "破产", "赢下", "撤离"]:
		if text.contains(key):
			col = Color(0.92, 0.80, 0.56) if key != "爆" else Color(0.92, 0.48, 0.42)
			break
	line.add_theme_color_override("font_color", col)

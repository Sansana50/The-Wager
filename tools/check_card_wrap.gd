extends SceneTree
## 量卡面描述的实际折行：哪些卡会在最后一行只剩一个标点（「。」单独一行）。
##
##   godot --headless --path . --script res://tools/check_card_wrap.gd
##
## 只读：不改任何数据。判据与 card_view.gd 的 _fit_font_size 一致
##（≤22 字走快路不缩字号，否则按高度退字号）。

const GameData = preload("res://scripts/game_data.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")

const CARD_W := 200.0
const CARD_PAD := 10.0
const DESC_H := 58.0
const PUNCT := "。，；、：？！）」』…"

var font: Font


func _initialize() -> void:
	font = UiTheme.make_font()
	var sizes := {"pawn": 0.45, "shop": 0.65, "deck": 0.65, "hand": 0.85, "big": 1.0}
	for key in sizes:
		_report(str(key), float(sizes[key]))
	quit(0)


func _wrap(text: String, size: int, width: float) -> Array:
	var rows: Array = []
	var w := 0.0
	var cur := ""
	for ch in text:
		if ch == "\n":
			rows.append(cur)
			cur = ""
			w = 0.0
			continue
		var cw: float = font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		if w + cw > width and w > 0.0:
			rows.append(cur)
			cur = ch
			w = cw
		else:
			cur += ch
			w += cw
	if cur != "":
		rows.append(cur)
	return rows


func _report(tag: String, sc: float) -> void:
	var w := int(round(CARD_W * sc))
	var pad := maxi(4, int(round(CARD_PAD * sc)))
	var inner_w := float(w - pad * 2)
	var f_desc := maxi(7, int(round(13 * sc)))
	var room := maxi(1, int(floor(DESC_H * sc / (float(f_desc) * 1.4))))
	var bad := 0
	var total := 0
	var lines: Array[String] = []
	var ids: Array = GameData.CARDS.keys()
	for cid in ids:
		for lv in [1, 2, 3]:
			var text := GameData.card_desc_by_id(str(cid), lv)
			if text == "":
				continue
			total += 1
			var rows := _wrap(text, f_desc, inner_w)
			if rows.size() > room:
				bad += 1
				lines.append("%s Lv%d 溢出 %d 行>%d 行｜%s" % [
					GameData.card_name(GameData.make_card(str(cid), lv, "")), lv,
					rows.size(), room, text])
				continue
			var last: String = str(rows[rows.size() - 1]) if rows.size() > 0 else ""
			if rows.size() > 1 and last.length() <= 2 and last.strip_edges() != "" \
					and PUNCT.contains(last.substr(0, 1)):
				bad += 1
				lines.append("%s Lv%d 末行只剩「%s」｜%s" % [
					GameData.card_name(GameData.make_card(str(cid), lv, "")), lv, last, text])
	print("=== %s sc=%.2f 宽%d 内宽%d 字号%d 可容%d行：%d/%d 有问题 ===" % [
		tag, sc, w, int(inner_w), f_desc, room, bad, total])
	for s in lines.slice(0, 14):
		print("  ", s)

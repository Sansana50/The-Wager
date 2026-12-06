extends SceneTree

# 用 Godot 4.7 原生 ThorVG SVG 光栅化器生成 15 张高精度暗金 Noir 立绘（300x400 PNG）
# 相比简易几何绘图，完整保留径向聚光灯晕、暗金线性金属渐变、半透明高光与立体阴影。

const OUT_DIR := "res://assets/enemies/"


func _svg_wrap(bg_center: String, bg_mid: String, bg_edge: String, ring_col: String, inner_body: String) -> String:
	return """<svg xmlns="http://www.w3.org/2000/svg" width="300" height="400" viewBox="0 0 156 208">
  <defs>
    <radialGradient id="bgGrad" cx="50%" cy="35%" r="68%">
      <stop offset="0%" stop-color="{BG_C}"/>
      <stop offset="56%" stop-color="{BG_M}"/>
      <stop offset="100%" stop-color="{BG_E}"/>
    </radialGradient>
    <linearGradient id="goldMat" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#F6E6B4"/>
      <stop offset="48%" stop-color="#C9A25B"/>
      <stop offset="100%" stop-color="#6B4D22"/>
    </linearGradient>
    <linearGradient id="goldVert" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#F2DFA9"/>
      <stop offset="60%" stop-color="#C9A25B"/>
      <stop offset="100%" stop-color="#5E431D"/>
    </linearGradient>
    <linearGradient id="darkCloth" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#14221C"/>
      <stop offset="100%" stop-color="#050907"/>
    </linearGradient>
    <radialGradient id="goldGlow" cx="50%" cy="50%" r="50%">
      <stop offset="0%" stop-color="#FFE8A6" stop-opacity="0.9"/>
      <stop offset="60%" stop-color="#C9A25B" stop-opacity="0.25"/>
      <stop offset="100%" stop-color="#C9A25B" stop-opacity="0"/>
    </radialGradient>
    <radialGradient id="redGlow" cx="50%" cy="50%" r="50%">
      <stop offset="0%" stop-color="#FF8274" stop-opacity="0.9"/>
      <stop offset="65%" stop-color="#C2463A" stop-opacity="0.25"/>
      <stop offset="100%" stop-color="#C2463A" stop-opacity="0"/>
    </radialGradient>
  </defs>
  <rect width="156" height="208" fill="url(#bgGrad)"/>
  <circle cx="78" cy="84" r="58" fill="none" stroke="{RING}" stroke-opacity="0.24" stroke-width="1.2" stroke-dasharray="4 4"/>
  <circle cx="78" cy="84" r="47" fill="none" stroke="#E3C98F" stroke-opacity="0.16" stroke-width="1"/>
  {BODY}
  <rect x="0" y="188" width="156" height="20" fill="#050A08" fill-opacity="0.82"/>
  <line x1="14" y1="188" x2="142" y2="188" stroke="url(#goldMat)" stroke-width="1.2"/>
  <polygon points="78,184 82,188 78,192 74,188" fill="#E3C98F"/>
</svg>""".format({
		"BG_C": bg_center,
		"BG_M": bg_mid,
		"BG_E": bg_edge,
		"RING": ring_col,
		"BODY": inner_body,
	})


func _enemies_svg() -> Dictionary:
	return {
		"boss": _svg_wrap("#284A3A", "#0E1D17", "#050B09", "#C9A25B", """
  <path d="M16,208 L26,150 Q42,132 78,132 Q114,132 130,150 L140,208 Z" fill="url(#darkCloth)" stroke="url(#goldMat)" stroke-opacity="0.55" stroke-width="1.1"/>
  <polygon points="55,134 78,176 67,134" fill="url(#goldMat)" opacity="0.9"/>
  <polygon points="101,134 78,176 89,134" fill="url(#goldMat)" opacity="0.9"/>
  <polygon points="67,142 78,148 67,154" fill="#B84539"/>
  <polygon points="89,142 78,148 89,154" fill="#B84539"/>
  <circle cx="78" cy="148" r="3.2" fill="#F2DFA9"/>
  <ellipse cx="78" cy="96" rx="25" ry="30" fill="#080D0B" stroke="#C9A25B" stroke-opacity="0.22" stroke-width="0.8"/>
  <path d="M47,75 L54,39 Q78,33 102,39 L109,75 Z" fill="url(#darkCloth)" stroke="url(#goldMat)" stroke-width="1.2"/>
  <rect x="49" y="68" width="58" height="5.5" fill="url(#goldMat)"/>
  <ellipse cx="78" cy="75" rx="45" ry="8.5" fill="#090F0D" stroke="url(#goldMat)" stroke-width="1.4"/>
  <ellipse cx="67" cy="94" rx="10" ry="6" fill="url(#goldGlow)"/>
  <ellipse cx="89" cy="94" rx="10" ry="6" fill="url(#goldGlow)"/>
  <ellipse cx="67" cy="94" rx="5.2" ry="2.3" fill="#FFF0BD"/>
  <ellipse cx="89" cy="94" rx="5.2" ry="2.3" fill="#FFF0BD"/>
  <g transform="translate(103, 144) rotate(14)">
    <rect x="0" y="0" width="28" height="39" rx="3.5" fill="#152820" stroke="url(#goldMat)" stroke-width="1.6"/>
    <polygon points="14,10 20,19.5 14,29 8,19.5" fill="url(#goldMat)"/>
  </g>
"""),
		"croupier": _svg_wrap("#1E3E33", "#0B1914", "#050A08", "#C9A25B", """
  <path d="M20,126 Q78,48 138,104" fill="none" stroke="#E3C98F" stroke-opacity="0.28" stroke-width="1.2" stroke-dasharray="3 3"/>
  <path d="M22,208 L32,146 Q78,134 124,146 L134,208 Z" fill="url(#darkCloth)" stroke="url(#goldMat)" stroke-opacity="0.5" stroke-width="1"/>
  <polygon points="63,140 78,180 93,140" fill="#DDD4BF" opacity="0.92"/>
  <polygon points="73,142 83,142 80,175 76,175" fill="#16211D"/>
  <ellipse cx="78" cy="98" rx="22" ry="27" fill="#09110E"/>
  <path d="M53,82 Q78,64 103,82 L109,92 Q78,86 47,92 Z" fill="#2A805C" fill-opacity="0.86" stroke="url(#goldMat)" stroke-width="1.3"/>
  <path d="M56,80 Q78,70 100,80" fill="none" stroke="#9EE6C4" stroke-opacity="0.45" stroke-width="1.2"/>
  <circle cx="88" cy="99" r="6.8" fill="#172A22" fill-opacity="0.6" stroke="url(#goldMat)" stroke-width="1.3"/>
  <line x1="84" y1="95" x2="91" y2="103" stroke="#FFF4D2" stroke-width="1.2" opacity="0.8"/>
  <g transform="translate(26, 126) rotate(-18)">
    <rect width="21" height="30" rx="2.5" fill="#240D0B" stroke="#D2685A" stroke-width="1.3"/>
  </g>
  <g transform="translate(109, 112) rotate(22)">
    <rect width="21" height="30" rx="2.5" fill="#173046" stroke="#5B9BD5" stroke-width="1.3"/>
  </g>
"""),
		"abacus": _svg_wrap("#322719", "#121613", "#060908", "#C9A25B", """
  <rect x="33" y="38" width="90" height="122" rx="7" fill="url(#darkCloth)" stroke="url(#goldMat)" stroke-width="2.6"/>
  <rect x="38" y="43" width="80" height="112" rx="4" fill="none" stroke="#E3C98F" stroke-opacity="0.22" stroke-width="0.9"/>
  <line x1="33" y1="72" x2="123" y2="72" stroke="url(#goldMat)" stroke-width="2.2"/>
  <line x1="56" y1="40" x2="56" y2="158" stroke="#7A5A2E" stroke-width="2"/>
  <line x1="78" y1="40" x2="78" y2="158" stroke="#7A5A2E" stroke-width="2"/>
  <line x1="100" y1="40" x2="100" y2="158" stroke="#7A5A2E" stroke-width="2"/>
  <ellipse cx="56" cy="56" rx="14" ry="9" fill="url(#redGlow)"/>
  <ellipse cx="100" cy="56" rx="14" ry="9" fill="url(#redGlow)"/>
  <ellipse cx="56" cy="56" rx="9.5" ry="5.2" fill="#D2685A" stroke="url(#goldMat)" stroke-width="1.1"/>
  <ellipse cx="78" cy="56" rx="9.5" ry="5.2" fill="url(#goldMat)"/>
  <ellipse cx="100" cy="56" rx="9.5" ry="5.2" fill="#D2685A" stroke="url(#goldMat)" stroke-width="1.1"/>
  <ellipse cx="56" cy="96" rx="9.5" ry="5.2" fill="url(#goldMat)"/>
  <ellipse cx="56" cy="110" rx="9.5" ry="5.2" fill="#8C6B3B"/>
  <ellipse cx="78" cy="103" rx="9.5" ry="5.2" fill="#F2DFA9"/>
  <ellipse cx="78" cy="118" rx="9.5" ry="5.2" fill="url(#goldMat)"/>
  <ellipse cx="100" cy="128" rx="9.5" ry="5.2" fill="url(#goldMat)"/>
  <ellipse cx="100" cy="142" rx="9.5" ry="5.2" fill="#8C6B3B"/>
"""),
		"novice": _svg_wrap("#214335", "#0C1C16", "#050B09", "#7FA08C", """
  <path d="M24,208 L38,144 Q78,134 118,144 L132,208 Z" fill="url(#darkCloth)" stroke="#7FA08C" stroke-opacity="0.55" stroke-width="1.1"/>
  <ellipse cx="78" cy="96" rx="22" ry="26" fill="#09110E"/>
  <path d="M52,82 Q78,56 104,82 Z" fill="#162821" stroke="url(#goldMat)" stroke-width="1.2"/>
  <polygon points="74,80 116,86 76,88" fill="url(#goldMat)"/>
  <g transform="translate(56, 152) rotate(-16)">
    <rect x="-12" y="-17" width="24" height="34" rx="3" fill="#13231D" stroke="#7FA08C" stroke-width="1.3"/>
  </g>
  <g transform="translate(78, 146)">
    <rect x="-12" y="-17" width="24" height="34" rx="3" fill="#1A2E26" stroke="url(#goldMat)" stroke-width="1.4"/>
    <polygon points="0,-6 5,0 0,6 -5,0" fill="#E3C98F"/>
  </g>
  <g transform="translate(100, 152) rotate(16)">
    <rect x="-12" y="-17" width="24" height="34" rx="3" fill="#13231D" stroke="#7FA08C" stroke-width="1.3"/>
  </g>
"""),
		"imp": _svg_wrap("#2E233A", "#120E19", "#060509", "#D2685A", """
  <path d="M28,208 L42,146 Q78,136 114,146 L128,208 Z" fill="url(#darkCloth)" stroke="url(#goldMat)" stroke-opacity="0.45" stroke-width="1"/>
  <path d="M58,82 L42,42 L68,74 Z" fill="#14101A" stroke="url(#goldMat)" stroke-width="1.2"/>
  <path d="M98,82 L114,42 L88,74 Z" fill="#14101A" stroke="url(#goldMat)" stroke-width="1.2"/>
  <ellipse cx="78" cy="96" rx="22" ry="25" fill="#0B0910"/>
  <ellipse cx="68" cy="92" rx="9" ry="5" fill="url(#goldGlow)"/>
  <ellipse cx="88" cy="92" rx="9" ry="5" fill="url(#goldGlow)"/>
  <path d="M62,92 Q68,87 74,92 Q68,96 62,92 Z" fill="#FFE6A3"/>
  <path d="M82,92 Q88,87 94,92 Q88,96 82,92 Z" fill="#FFE6A3"/>
  <g transform="translate(78, 154) rotate(8)">
    <rect x="-12" y="-17" width="24" height="34" rx="3" fill="#2A1210" stroke="#D2685A" stroke-width="1.4"/>
    <polygon points="0,-6 5,0 0,6 -5,0" fill="#D2685A"/>
  </g>
"""),
		"cheater": _svg_wrap("#321D1B", "#140B0B", "#070404", "#D2685A", """
  <path d="M18,208 L36,118 L78,134 L120,118 L138,208 Z" fill="url(#darkCloth)" stroke="url(#goldMat)" stroke-opacity="0.55" stroke-width="1.2"/>
  <ellipse cx="78" cy="88" rx="22" ry="26" fill="#090D0B"/>
  <rect x="59" y="80" width="16" height="8" rx="2" fill="#182420" stroke="url(#goldMat)" stroke-width="1.1"/>
  <rect x="81" y="80" width="16" height="8" rx="2" fill="#182420" stroke="url(#goldMat)" stroke-width="1.1"/>
  <line x1="75" y1="83" x2="81" y2="83" stroke="url(#goldMat)" stroke-width="1.1"/>
  <line x1="62" y1="82" x2="70" y2="86" stroke="#FFF2CC" stroke-opacity="0.5" stroke-width="1"/>
  <g transform="translate(44, 152) rotate(-22)">
    <rect x="-11" y="-16" width="22" height="32" rx="3" fill="#240D0B" stroke="url(#goldMat)" stroke-width="1.3"/>
  </g>
  <g transform="translate(112, 152) rotate(22)">
    <rect x="-11" y="-16" width="22" height="32" rx="3" fill="#240D0B" stroke="url(#goldMat)" stroke-width="1.3"/>
  </g>
"""),
		"taxman": _svg_wrap("#1D3242", "#0B141C", "#05080B", "#5B9BD5", """
  <path d="M22,208 L36,144 Q78,132 120,144 L134,208 Z" fill="url(#darkCloth)" stroke="url(#goldMat)" stroke-opacity="0.5" stroke-width="1.1"/>
  <ellipse cx="78" cy="94" rx="21" ry="25" fill="#091016"/>
  <circle cx="88" cy="90" r="6" fill="none" stroke="url(#goldMat)" stroke-width="1.2"/>
  <line x1="78" y1="126" x2="78" y2="176" stroke="url(#goldMat)" stroke-width="1.8"/>
  <line x1="44" y1="140" x2="112" y2="132" stroke="url(#goldMat)" stroke-width="1.8"/>
  <line x1="44" y1="140" x2="44" y2="158" stroke="#E3C98F" stroke-width="1"/>
  <line x1="112" y1="132" x2="112" y2="150" stroke="#E3C98F" stroke-width="1"/>
  <ellipse cx="44" cy="160" rx="10" ry="3.5" fill="url(#goldMat)"/>
  <ellipse cx="112" cy="152" rx="10" ry="3.5" fill="url(#goldMat)"/>
"""),
		"rake": _svg_wrap("#1C3839", "#0A1617", "#04090A", "#5FC08A", """
  <circle cx="78" cy="86" r="38" fill="url(#darkCloth)" stroke="url(#goldMat)" stroke-width="1.8"/>
  <circle cx="78" cy="86" r="24" fill="none" stroke="url(#goldMat)" stroke-width="1.4"/>
  <line x1="40" y1="86" x2="116" y2="86" stroke="#C9A25B" stroke-opacity="0.65" stroke-width="1.5"/>
  <line x1="78" y1="48" x2="78" y2="124" stroke="#C9A25B" stroke-opacity="0.65" stroke-width="1.5"/>
  <line x1="51" y1="59" x2="105" y2="113" stroke="#C9A25B" stroke-opacity="0.65" stroke-width="1.5"/>
  <line x1="105" y1="59" x2="51" y2="113" stroke="#C9A25B" stroke-opacity="0.65" stroke-width="1.5"/>
  <circle cx="78" cy="86" r="11" fill="url(#goldGlow)"/>
  <circle cx="78" cy="86" r="6" fill="#F2DFA9"/>
  <polygon points="50,124 106,124 88,168 68,168" fill="url(#darkCloth)" stroke="url(#goldMat)" stroke-width="1.5"/>
"""),
		"doubleshift": _svg_wrap("#1B2D40", "#0A121C", "#05080D", "#5B9BD5", """
  <polygon points="44,50 112,50 78,100" fill="url(#darkCloth)" stroke="url(#goldMat)" stroke-width="1.6"/>
  <polygon points="44,150 112,150 78,100" fill="url(#darkCloth)" stroke="url(#goldMat)" stroke-width="1.6"/>
  <polygon points="64,145 92,145 78,128" fill="url(#goldMat)" opacity="0.85"/>
  <g transform="translate(42, 118) rotate(-14)">
    <rect x="-10" y="-14" width="20" height="28" rx="2.5" fill="#152B40" stroke="#5B9BD5" stroke-width="1.3"/>
  </g>
  <g transform="translate(114, 118) rotate(14)">
    <rect x="-10" y="-14" width="20" height="28" rx="2.5" fill="#152B40" stroke="#5B9BD5" stroke-width="1.3"/>
  </g>
"""),
		"jinx": _svg_wrap("#311D42", "#140B1D", "#06040A", "#B07CE8", """
  <polygon points="78,34 118,96 78,158 38,96" fill="url(#darkCloth)" stroke="#B07CE8" stroke-width="1.8"/>
  <line x1="78" y1="34" x2="70" y2="98" stroke="#B07CE8" stroke-opacity="0.7" stroke-width="1.2"/>
  <line x1="70" y1="98" x2="112" y2="108" stroke="#B07CE8" stroke-opacity="0.7" stroke-width="1.2"/>
  <g transform="translate(58, 82) rotate(-16)">
    <rect x="-11" y="-11" width="22" height="22" rx="4" fill="#EDE4CF" stroke="#B07CE8" stroke-width="1.3"/>
    <circle cx="-4" cy="-4" r="2" fill="#351C4B"/>
    <circle cx="4" cy="4" r="2" fill="#351C4B"/>
  </g>
  <g transform="translate(96, 76) rotate(22)">
    <rect x="-11" y="-11" width="22" height="22" rx="4" fill="#EDE4CF" stroke="#B07CE8" stroke-width="1.3"/>
    <circle cx="0" cy="0" r="2.2" fill="#351C4B"/>
  </g>
  <g transform="translate(78, 116) rotate(6)">
    <rect x="-12" y="-12" width="24" height="24" rx="4" fill="#EDE4CF" stroke="#D2685A" stroke-width="1.4"/>
    <circle cx="0" cy="0" r="2.8" fill="#B83B2E"/>
  </g>
"""),
		"bookkeeper": _svg_wrap("#1B302C", "#091311", "#040807", "#5B9BD5", """
  <rect x="40" y="48" width="76" height="106" rx="4" fill="url(#darkCloth)" stroke="url(#goldMat)" stroke-width="1.8"/>
  <line x1="53" y1="48" x2="53" y2="154" stroke="url(#goldMat)" stroke-width="1.4"/>
  <rect x="63" y="68" width="40" height="26" rx="2" fill="#11221D" stroke="url(#goldMat)" stroke-width="1.1"/>
  <line x1="40" y1="102" x2="116" y2="128" stroke="url(#goldMat)" stroke-width="1.8"/>
  <line x1="116" y1="102" x2="40" y2="128" stroke="url(#goldMat)" stroke-width="1.8"/>
  <circle cx="78" cy="115" r="9" fill="url(#goldGlow)"/>
  <circle cx="78" cy="115" r="5" fill="#F2DFA9"/>
"""),
		"madman": _svg_wrap("#441B1B", "#1A0909", "#080303", "#D2685A", """
  <ellipse cx="78" cy="90" rx="29" ry="37" fill="url(#darkCloth)" stroke="url(#goldMat)" stroke-width="1.6"/>
  <circle cx="66" cy="80" r="9" fill="url(#redGlow)"/>
  <circle cx="91" cy="78" r="11" fill="url(#redGlow)"/>
  <circle cx="66" cy="80" r="4.5" fill="#FF6B5A"/>
  <circle cx="91" cy="78" r="6" fill="#FF6B5A"/>
  <path d="M58,98 Q78,120 98,96" fill="none" stroke="url(#goldMat)" stroke-width="2"/>
  <g transform="translate(34, 134) rotate(-28)">
    <rect x="-10" y="-14" width="20" height="28" rx="2.5" fill="#2A0D0C" stroke="#D2685A" stroke-width="1.3"/>
  </g>
  <g transform="translate(122, 128) rotate(32)">
    <rect x="-10" y="-14" width="20" height="28" rx="2.5" fill="#2A0D0C" stroke="url(#goldMat)" stroke-width="1.3"/>
  </g>
"""),
		"mirror": _svg_wrap("#1E3142", "#091017", "#04070A", "#89C4F4", """
  <polygon points="78,34 120,96 78,158 36,96" fill="url(#darkCloth)" stroke="url(#goldMat)" stroke-width="1.8"/>
  <polygon points="78,44 110,96 78,148 46,96" fill="none" stroke="#89C4F4" stroke-opacity="0.4" stroke-width="1"/>
  <line x1="78" y1="34" x2="78" y2="158" stroke="#89C4F4" stroke-width="1.4"/>
  <ellipse cx="65" cy="90" rx="8" ry="4" fill="url(#goldGlow)"/>
  <ellipse cx="91" cy="90" rx="8" ry="4" fill="url(#goldGlow)"/>
  <ellipse cx="65" cy="90" rx="4.5" ry="2" fill="#FFF0BD"/>
  <ellipse cx="91" cy="90" rx="4.5" ry="2" fill="#FFF0BD"/>
"""),
		"duo": _svg_wrap("#2E251B", "#120E0A", "#060504", "#C9A25B", """
  <ellipse cx="60" cy="84" rx="19" ry="23" fill="#0B0F0D" stroke="url(#goldMat)" stroke-width="1.2"/>
  <path d="M18,208 L32,134 Q60,124 88,134 L94,208 Z" fill="url(#darkCloth)" stroke="url(#goldMat)" stroke-opacity="0.5" stroke-width="1"/>
  <ellipse cx="98" cy="96" rx="19" ry="23" fill="#0E1210" stroke="url(#goldMat)" stroke-width="1.2"/>
  <path d="M64,208 L72,142 Q98,132 126,142 L138,208 Z" fill="url(#darkCloth)" stroke="url(#goldMat)" stroke-opacity="0.6" stroke-width="1"/>
  <ellipse cx="58" cy="84" rx="4" ry="2.2" fill="#F2DFA9"/>
  <ellipse cx="96" cy="96" rx="4" ry="2.2" fill="#F2DFA9"/>
"""),
		"corroder": _svg_wrap("#1A3D24", "#09160D", "#040905", "#63D471", """
  <ellipse cx="78" cy="88" rx="28" ry="34" fill="url(#darkCloth)" stroke="#63D471" stroke-width="1.6"/>
  <circle cx="67" cy="84" r="5" fill="#63D471"/>
  <circle cx="89" cy="84" r="5" fill="#63D471"/>
  <ellipse cx="56" cy="134" rx="3.5" ry="6" fill="#63D471" fill-opacity="0.85"/>
  <ellipse cx="98" cy="140" rx="4" ry="7" fill="#63D471" fill-opacity="0.85"/>
  <g transform="translate(78, 148) rotate(-10)">
    <rect x="-12" y="-16" width="24" height="32" rx="3" fill="#0F2415" stroke="#63D471" stroke-width="1.4"/>
  </g>
"""),
	}


func _initialize() -> void:
	var roster := _enemies_svg()
	var ok_count := 0
	for id: String in roster.keys():
		var svg: String = roster[id]
		var img := Image.new()
		var err := img.load_svg_from_string(svg, 1.0)
		if err != OK:
			push_error("SVG load failed for %s: %d" % [id, err])
			continue
		var out_path := OUT_DIR + id + ".png"
		var save_err := img.save_png(out_path)
		if save_err != OK:
			push_error("PNG save failed for %s: %d" % [id, save_err])
			continue
		ok_count += 1
		print("  ok  %s -> %dx%d" % [id, img.get_width(), img.get_height()])
	print("DONE: %d / %d portraits generated." % [ok_count, roster.size()])
	quit(0 if ok_count == roster.size() else 1)

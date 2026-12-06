Add-Type -AssemblyName System.Drawing

$ErrorActionPreference = "Stop"
$OutDir = Join-Path (Split-Path -Parent $PSScriptRoot) "assets\enemies"
if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Path $OutDir | Out-Null }

$W = 300
$H = 400

function New-Color($hex, $alpha = 255) {
    $c = [System.Drawing.ColorTranslator]::FromHtml($hex)
    return [System.Drawing.Color]::FromArgb($alpha, $c.R, $c.G, $c.B)
}

function Draw-CardRect($g, $x, $y, $w, $h, $deg, $fillHex, $strokeHex) {
    $state = $g.Save()
    $g.TranslateTransform($x, $y)
    $g.RotateTransform($deg)
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $r = 6
    $path.AddArc(-$w/2, -$h/2, $r*2, $r*2, 180, 90)
    $path.AddArc($w/2 - $r*2, -$h/2, $r*2, $r*2, 270, 90)
    $path.AddArc($w/2 - $r*2, $h/2 - $r*2, $r*2, $r*2, 0, 90)
    $path.AddArc(-$w/2, $h/2 - $r*2, $r*2, $r*2, 90, 90)
    $path.CloseFigure()
    $b = New-Object System.Drawing.SolidBrush (New-Color $fillHex)
    $p = New-Object System.Drawing.Pen (New-Color $strokeHex), 2.5
    $g.FillPath($b, $path)
    $g.DrawPath($p, $path)
    $b.Dispose(); $p.Dispose(); $path.Dispose()
    $g.Restore($state)
}

function Draw-Portrait($id, $name, $tier, $bgCenter, $bgEdge, $drawAction) {
    $bmp = New-Object System.Drawing.Bitmap $W, $H, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality

    # 1. 放射状暗场背景
    $bgPath = New-Object System.Drawing.Drawing2D.GraphicsPath
    $bgPath.AddEllipse(-60, -40, $W + 120, $H + 40)
    $pgb = New-Object System.Drawing.Drawing2D.PathGradientBrush $bgPath
    $pgb.CenterPoint = New-Object System.Drawing.PointF ($W * 0.5), ($H * 0.36)
    $pgb.CenterColor = New-Color $bgCenter
    $pgb.SurroundColors = @((New-Color $bgEdge))
    $g.FillRectangle((New-Object System.Drawing.SolidBrush (New-Color $bgEdge)), 0, 0, $W, $H)
    $g.FillPath($pgb, $bgPath)
    $pgb.Dispose(); $bgPath.Dispose()

    # 2. 暗金光环底纹
    $ringPen = New-Object System.Drawing.Pen (New-Color "#C9A25B" 48), 1.6
    $ringPen.DashStyle = [System.Drawing.Drawing2D.DashStyle]::Dash
    $g.DrawEllipse($ringPen, 42, 42, 216, 216)
    $ringPen.DashStyle = [System.Drawing.Drawing2D.DashStyle]::Solid
    $ringPen.Color = New-Color "#E3C98F" 32
    $g.DrawEllipse($ringPen, 62, 62, 176, 176)
    $ringPen.Dispose()

    # 3. 角色专属绘制
    & $drawAction $g

    # 4. 底部暗金名牌条（清晰易读，适配圆角蒙版）
    $barBrush = New-Object System.Drawing.SolidBrush (New-Color "#070D0B" 230)
    $g.FillRectangle($barBrush, 0, $H - 56, $W, 56)
    $barBrush.Dispose()

    $tierColors = @("#7FA08C", "#5B9BD5", "#E0B453")
    $tHex = $tierColors[$tier - 1]
    $linePen = New-Object System.Drawing.Pen (New-Color $tHex 210), 2.2
    $g.DrawLine($linePen, 20, $H - 56, $W - 20, $H - 56)
    $linePen.Dispose()

    # 外框微光细线
    $edgePen = New-Object System.Drawing.Pen (New-Color $tHex 160), 3.0
    $g.DrawRectangle($edgePen, 2, 2, $W - 4, $H - 4)
    $edgePen.Dispose()

    $font = New-Object System.Drawing.Font("Microsoft YaHei", 19, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $sf = New-Object System.Drawing.StringFormat
    $sf.Alignment = [System.Drawing.StringAlignment]::Center
    $sf.LineAlignment = [System.Drawing.StringAlignment]::Center
    $txtBrush = New-Object System.Drawing.SolidBrush (New-Color "#EDE4CF")
    $g.DrawString($name, $font, $txtBrush, [System.Drawing.RectangleF]::new(0, $H - 54, $W, 52), $sf)
    $txtBrush.Dispose(); $font.Dispose(); $sf.Dispose()

    $g.Dispose()
    $outPath = Join-Path $OutDir "$id.png"
    $bmp.Save($outPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}

# 公共画笔工厂
$goldBrush = { New-Object System.Drawing.SolidBrush (New-Color "#C9A25B") }
$goldHiBrush = { New-Object System.Drawing.SolidBrush (New-Color "#E3C98F") }
$darkBodyBrush = { New-Object System.Drawing.SolidBrush (New-Color "#09100D") }
$goldPen = { param($w=2.0) New-Object System.Drawing.Pen (New-Color "#C9A25B" 200), $w }

# 1. boss: 庄家·本尊
Draw-Portrait "boss" "庄家·本尊" 3 "#2B4D3D" "#050B09" { param($g)
    $bDark = & $darkBodyBrush; $bGold = & $goldBrush; $bHi = & $goldHiBrush; $pGold = & $goldPen 2.2
    # 披风大衣
    $coat = [System.Drawing.PointF[]]@(
        [System.Drawing.PointF]::new(34, 344), [System.Drawing.PointF]::new(52, 248),
        [System.Drawing.PointF]::new(150, 232), [System.Drawing.PointF]::new(248, 248),
        [System.Drawing.PointF]::new(266, 344)
    )
    $g.FillPolygon($bDark, $coat); $g.DrawPolygon($pGold, $coat)
    # 暗金翻领 & 红领结
    $g.FillPolygon($bGold, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(108,236), [System.Drawing.PointF]::new(150,308), [System.Drawing.PointF]::new(130,236)))
    $g.FillPolygon($bGold, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(192,236), [System.Drawing.PointF]::new(150,308), [System.Drawing.PointF]::new(170,236)))
    $bRed = New-Object System.Drawing.SolidBrush (New-Color "#C2463A")
    $g.FillPolygon($bRed, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(130,248), [System.Drawing.PointF]::new(150,258), [System.Drawing.PointF]::new(130,268)))
    $g.FillPolygon($bRed, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(170,248), [System.Drawing.PointF]::new(150,258), [System.Drawing.PointF]::new(170,268)))
    $g.FillEllipse($bHi, 144, 252, 12, 12)
    # 头与高礼帽
    $g.FillEllipse($bDark, 102, 134, 96, 112)
    $g.FillPolygon($bDark, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(92,144), [System.Drawing.PointF]::new(104,74), [System.Drawing.PointF]::new(196,74), [System.Drawing.PointF]::new(208,144)))
    $g.DrawPolygon($pGold, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(92,144), [System.Drawing.PointF]::new(104,74), [System.Drawing.PointF]::new(196,74), [System.Drawing.PointF]::new(208,144)))
    $g.FillRectangle($bGold, 95, 130, 110, 10)
    $g.FillEllipse($bDark, 68, 138, 164, 24); $g.DrawEllipse($pGold, 68, 138, 164, 24)
    # 金色双眸
    $g.FillEllipse($bHi, 118, 178, 22, 9)
    $g.FillEllipse($bHi, 160, 178, 22, 9)
    # 指间发光底牌
    Draw-CardRect $g 226 286 48 68 14 "#182A22" "#E3C98F"
    $g.FillPolygon($bHi, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(226,272), [System.Drawing.PointF]::new(236,286), [System.Drawing.PointF]::new(226,300), [System.Drawing.PointF]::new(216,286)))
    $bRed.Dispose(); $bDark.Dispose(); $bGold.Dispose(); $bHi.Dispose(); $pGold.Dispose()
}

# 2. croupier: 荷官
Draw-Portrait "croupier" "荷官" 3 "#1F4236" "#050A08" { param($g)
    $bDark = & $darkBodyBrush; $bGold = & $goldBrush; $bHi = & $goldHiBrush; $pGold = & $goldPen 2.0
    # 马甲与衬衫
    $vest = [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(44,344), [System.Drawing.PointF]::new(64,242), [System.Drawing.PointF]::new(150,228), [System.Drawing.PointF]::new(236,242), [System.Drawing.PointF]::new(256,344))
    $g.FillPolygon($bDark, $vest); $g.DrawPolygon($pGold, $vest)
    $bShirt = New-Object System.Drawing.SolidBrush (New-Color "#D8CFBA" 220)
    $g.FillPolygon($bShirt, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(122,234), [System.Drawing.PointF]::new(150,308), [System.Drawing.PointF]::new(178,234)))
    $g.FillPolygon($bDark, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(142,236), [System.Drawing.PointF]::new(158,236), [System.Drawing.PointF]::new(154,296), [System.Drawing.PointF]::new(146,296)))
    # 头与半透明墨绿遮阳帽檐
    $g.FillEllipse($bDark, 108, 138, 84, 102)
    $bVisor = New-Object System.Drawing.SolidBrush (New-Color "#2A7A58" 210)
    $visor = [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(94,158), [System.Drawing.PointF]::new(150,126), [System.Drawing.PointF]::new(206,158), [System.Drawing.PointF]::new(216,174), [System.Drawing.PointF]::new(150,162), [System.Drawing.PointF]::new(84,174))
    $g.FillPolygon($bVisor, $visor); $g.DrawPolygon($pGold, $visor)
    # 单边眼镜
    $g.DrawEllipse($pGold, 156, 174, 24, 24)
    $g.DrawLine((New-Object System.Drawing.Pen (New-Color "#FFF2CC" 180), 2), 160, 178, 174, 192)
    # 飞出的扑克牌
    Draw-CardRect $g 64 256 38 54 -18 "#240D0B" "#D2685A"
    Draw-CardRect $g 234 236 38 54 22 "#173046" "#5B9BD5"
    $bShirt.Dispose(); $bVisor.Dispose(); $bDark.Dispose(); $bGold.Dispose(); $bHi.Dispose(); $pGold.Dispose()
}

# 3. abacus: 铁算盘
Draw-Portrait "abacus" "铁算盘" 1 "#2F261A" "#060A08" { param($g)
    $bDark = & $darkBodyBrush; $bGold = & $goldBrush; $bHi = & $goldHiBrush; $pGold = & $goldPen 4.0
    $g.FillRectangle($bDark, 64, 72, 172, 224)
    $g.DrawRectangle($pGold, 64, 72, 172, 224)
    $g.DrawLine($pGold, 64, 134, 236, 134)
    $pBeam = & $goldPen 3.0
    foreach ($x in @(106, 150, 194)) { $g.DrawLine($pBeam, $x, 74, $x, 294) }
    $bRed = New-Object System.Drawing.SolidBrush (New-Color "#D2685A")
    # 眼部红珠
    $g.FillEllipse($bRed, 86, 94, 40, 22); $g.DrawEllipse($pBeam, 86, 94, 40, 22)
    $g.FillEllipse($bGold, 130, 94, 40, 22)
    $g.FillEllipse($bRed, 174, 94, 40, 22); $g.DrawEllipse($pBeam, 174, 94, 40, 22)
    # 下层算珠
    $g.FillEllipse($bGold, 86, 176, 40, 22)
    $g.FillEllipse($bGold, 86, 204, 40, 22)
    $g.FillEllipse($bHi, 130, 192, 40, 22)
    $g.FillEllipse($bGold, 130, 220, 40, 22)
    $g.FillEllipse($bGold, 174, 232, 40, 22)
    $g.FillEllipse($bGold, 174, 260, 40, 22)
    $bRed.Dispose(); $pBeam.Dispose(); $bDark.Dispose(); $bGold.Dispose(); $bHi.Dispose(); $pGold.Dispose()
}

# 4. novice: 新手庄家
Draw-Portrait "novice" "新手庄家" 1 "#1F3F32" "#060D0A" { param($g)
    $bDark = & $darkBodyBrush; $bGold = & $goldBrush; $bHi = & $goldHiBrush; $pGold = & $goldPen 2.0
    $g.FillPolygon($bDark, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(48,344), [System.Drawing.PointF]::new(76,246), [System.Drawing.PointF]::new(224,246), [System.Drawing.PointF]::new(252,344)))
    $g.FillEllipse($bDark, 108, 134, 84, 98)
    # 歪戴鸭舌帽
    $g.FillPie($bDark, 96, 108, 108, 66, 180, 180)
    $g.DrawArc($pGold, 96, 108, 108, 66, 180, 180)
    $g.FillPolygon($bGold, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(140,142), [System.Drawing.PointF]::new(222,150), [System.Drawing.PointF]::new(146,154)))
    # 扇形三张牌
    Draw-CardRect $g 118 274 44 64 -16 "#152620" "#7FA08C"
    Draw-CardRect $g 150 266 44 64 0 "#152620" "#C9A25B"
    Draw-CardRect $g 182 274 44 64 16 "#152620" "#7FA08C"
    $bDark.Dispose(); $bGold.Dispose(); $bHi.Dispose(); $pGold.Dispose()
}

# 5. imp: 庄家·小鬼
Draw-Portrait "imp" "庄家·小鬼" 1 "#2B2436" "#07090D" { param($g)
    $bDark = & $darkBodyBrush; $bGold = & $goldBrush; $bHi = & $goldHiBrush; $pGold = & $goldPen 2.0
    $g.FillPolygon($bDark, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(56,344), [System.Drawing.PointF]::new(86,248), [System.Drawing.PointF]::new(214,248), [System.Drawing.PointF]::new(244,344)))
    # 尖耳与弯角
    $g.FillEllipse($bDark, 106, 138, 88, 96)
    $g.FillPolygon($bDark, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(112,150), [System.Drawing.PointF]::new(82,82), [System.Drawing.PointF]::new(132,138)))
    $g.FillPolygon($bDark, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(188,150), [System.Drawing.PointF]::new(218,82), [System.Drawing.PointF]::new(168,138)))
    $g.DrawPolygon($pGold, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(112,150), [System.Drawing.PointF]::new(82,82), [System.Drawing.PointF]::new(132,138)))
    $g.DrawPolygon($pGold, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(188,150), [System.Drawing.PointF]::new(218,82), [System.Drawing.PointF]::new(168,138)))
    # 弯月金瞳
    $g.FillEllipse($bHi, 120, 174, 20, 12); $g.FillEllipse($bHi, 160, 174, 20, 12)
    Draw-CardRect $g 150 282 44 60 8 "#2A1210" "#D2685A"
    $bDark.Dispose(); $bGold.Dispose(); $bHi.Dispose(); $pGold.Dispose()
}

# 6. cheater: 老千
Draw-Portrait "cheater" "老千" 1 "#2E1C1A" "#070908" { param($g)
    $bDark = & $darkBodyBrush; $bGold = & $goldBrush; $bHi = & $goldHiBrush; $pGold = & $goldPen 2.0
    # 高领风衣遮半脸
    $coat = [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(36,344), [System.Drawing.PointF]::new(66,204), [System.Drawing.PointF]::new(150,224), [System.Drawing.PointF]::new(234,204), [System.Drawing.PointF]::new(264,344))
    $g.FillPolygon($bDark, $coat); $g.DrawPolygon($pGold, $coat)
    $g.FillEllipse($bDark, 108, 122, 84, 98)
    # 墨镜反光
    $bShade = New-Object System.Drawing.SolidBrush (New-Color "#162420")
    $g.FillRectangle($bShade, 114, 158, 32, 16); $g.DrawRectangle($pGold, 114, 158, 32, 16)
    $g.FillRectangle($bShade, 154, 158, 32, 16); $g.DrawRectangle($pGold, 154, 158, 32, 16)
    $g.DrawLine($pGold, 146, 164, 154, 164)
    # 袖口藏牌
    Draw-CardRect $g 86 286 42 58 -24 "#240D0B" "#E3C98F"
    Draw-CardRect $g 214 286 42 58 24 "#240D0B" "#E3C98F"
    $bShade.Dispose(); $bDark.Dispose(); $bGold.Dispose(); $bHi.Dispose(); $pGold.Dispose()
}

# 7. taxman: 收税人
Draw-Portrait "taxman" "收税人" 2 "#1B2E3D" "#060B0E" { param($g)
    $bDark = & $darkBodyBrush; $bGold = & $goldBrush; $bHi = & $goldHiBrush; $pGold = & $goldPen 2.2
    $g.FillPolygon($bDark, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(44,344), [System.Drawing.PointF]::new(70,242), [System.Drawing.PointF]::new(230,242), [System.Drawing.PointF]::new(256,344)))
    $g.FillEllipse($bDark, 110, 134, 80, 94)
    $g.DrawEllipse($pGold, 156, 166, 22, 22)
    # 天平
    $g.DrawLine($pGold, 150, 232, 150, 318)
    $g.DrawLine($pGold, 84, 258, 216, 246)
    $g.FillEllipse($bGold, 68, 286, 32, 12); $g.FillEllipse($bGold, 200, 274, 32, 12)
    $g.DrawLine($pGold, 84, 258, 84, 286); $g.DrawLine($pGold, 216, 246, 216, 274)
    $bDark.Dispose(); $bGold.Dispose(); $bHi.Dispose(); $pGold.Dispose()
}

# 8. rake: 抽水机
Draw-Portrait "rake" "抽水机" 2 "#1C3536" "#050A0B" { param($g)
    $bDark = & $darkBodyBrush; $bGold = & $goldBrush; $bHi = & $goldHiBrush; $pGold = & $goldPen 2.4
    # 机械齿轮漏斗
    $g.FillEllipse($bDark, 80, 90, 140, 140); $g.DrawEllipse($pGold, 80, 90, 140, 140)
    $g.DrawEllipse($pGold, 108, 118, 84, 84)
    for ($i = 0; $i -lt 8; $i++) {
        $ang = $i * [Math]::PI / 4.0
        $x1 = 150 + [Math]::Cos($ang) * 42; $y1 = 160 + [Math]::Sin($ang) * 42
        $x2 = 150 + [Math]::Cos($ang) * 78; $y2 = 160 + [Math]::Sin($ang) * 78
        $g.DrawLine($pGold, [float]$x1, [float]$y1, [float]$x2, [float]$y2)
    }
    $g.FillPolygon($bDark, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(96,232), [System.Drawing.PointF]::new(204,232), [System.Drawing.PointF]::new(168,312), [System.Drawing.PointF]::new(132,312)))
    $g.DrawPolygon($pGold, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(96,232), [System.Drawing.PointF]::new(204,232), [System.Drawing.PointF]::new(168,312), [System.Drawing.PointF]::new(132,312)))
    $g.FillEllipse($bHi, 138, 148, 24, 24)
    $bDark.Dispose(); $bGold.Dispose(); $bHi.Dispose(); $pGold.Dispose()
}

# 9. doubleshift: 双薪
Draw-Portrait "doubleshift" "双薪" 2 "#1B2B3C" "#06090E" { param($g)
    $bDark = & $darkBodyBrush; $bGold = & $goldBrush; $bHi = & $goldHiBrush; $pGold = & $goldPen 2.2
    # 交错双沙漏与双牌
    $g.FillPolygon($bDark, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(86,98), [System.Drawing.PointF]::new(214,98), [System.Drawing.PointF]::new(150,190)))
    $g.FillPolygon($bDark, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(86,282), [System.Drawing.PointF]::new(214,282), [System.Drawing.PointF]::new(150,190)))
    $g.DrawPolygon($pGold, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(86,98), [System.Drawing.PointF]::new(214,98), [System.Drawing.PointF]::new(150,190)))
    $g.DrawPolygon($pGold, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(86,282), [System.Drawing.PointF]::new(214,282), [System.Drawing.PointF]::new(150,190)))
    $g.FillEllipse($bHi, 136, 250, 28, 16)
    Draw-CardRect $g 82 220 36 52 -15 "#173046" "#5B9BD5"
    Draw-CardRect $g 218 220 36 52 15 "#173046" "#5B9BD5"
    $bDark.Dispose(); $bGold.Dispose(); $bHi.Dispose(); $pGold.Dispose()
}

# 10. jinx: 霉运
Draw-Portrait "jinx" "霉运" 2 "#2D1C3D" "#08060C" { param($g)
    $bDark = & $darkBodyBrush; $bGold = & $goldBrush; $bHi = & $goldHiBrush; $pGold = & $goldPen 2.2
    $pPurp = New-Object System.Drawing.Pen (New-Color "#B07CE8" 210), 2.5
    # 破碎镜面与三颗厄运骨骰
    $g.DrawPolygon($pPurp, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(150,68), [System.Drawing.PointF]::new(224,180), [System.Drawing.PointF]::new(150,296), [System.Drawing.PointF]::new(76,180)))
    $g.DrawLine($pPurp, 150, 68, 134, 184); $g.DrawLine($pPurp, 134, 184, 210, 200)
    Draw-CardRect $g 114 156 38 38 -18 "#EDE4CF" "#B07CE8"
    Draw-CardRect $g 182 146 38 38 22 "#EDE4CF" "#B07CE8"
    Draw-CardRect $g 150 218 42 42 6 "#EDE4CF" "#D2685A"
    $pPurp.Dispose(); $bDark.Dispose(); $bGold.Dispose(); $bHi.Dispose(); $pGold.Dispose()
}

# 11. bookkeeper: 账房
Draw-Portrait "bookkeeper" "账房" 2 "#1C2E2B" "#050A09" { param($g)
    $bDark = & $darkBodyBrush; $bGold = & $goldBrush; $bHi = & $goldHiBrush; $pGold = & $goldPen 2.4
    # 厚重铁皮账本 + 金锁链
    $g.FillRectangle($bDark, 78, 94, 144, 198); $g.DrawRectangle($pGold, 78, 94, 144, 198)
    $g.DrawLine($pGold, 102, 94, 102, 292)
    $g.DrawRectangle($pGold, 122, 132, 76, 48)
    $g.DrawLine($pGold, 78, 194, 222, 240); $g.DrawLine($pGold, 222, 194, 78, 240)
    $g.FillEllipse($bHi, 140, 206, 20, 20)
    $bDark.Dispose(); $bGold.Dispose(); $bHi.Dispose(); $pGold.Dispose()
}

# 12. madman: 疯子
Draw-Portrait "madman" "疯子" 3 "#421B1B" "#0B0505" { param($g)
    $bDark = & $darkBodyBrush; $bGold = & $goldBrush; $bHi = & $goldHiBrush; $pGold = & $goldPen 2.2
    $bRed = New-Object System.Drawing.SolidBrush (New-Color "#E05246")
    # 倾斜狂笑面具 + 飞牌
    $g.FillEllipse($bDark, 96, 106, 108, 136); $g.DrawEllipse($pGold, 96, 106, 108, 136)
    $g.FillEllipse($bRed, 118, 148, 22, 16); $g.FillEllipse($bRed, 164, 142, 22, 22)
    $g.DrawArc((New-Object System.Drawing.Pen (New-Color "#E3C98F"), 3), 114, 166, 74, 52, 15, 150)
    Draw-CardRect $g 68 250 40 56 -32 "#2B0D0C" "#D2685A"
    Draw-CardRect $g 232 238 40 56 34 "#2B0D0C" "#E3C98F"
    $bRed.Dispose(); $bDark.Dispose(); $bGold.Dispose(); $bHi.Dispose(); $pGold.Dispose()
}

# 13. mirror: 镜像·你
Draw-Portrait "mirror" "镜像·你" 3 "#1F303D" "#05080B" { param($g)
    $bDark = & $darkBodyBrush; $bGold = & $goldBrush; $bHi = & $goldHiBrush; $pGold = & $goldPen 2.2
    $pIce = New-Object System.Drawing.Pen (New-Color "#89C4F4" 200), 2.2
    # 对称菱形魔镜 + 兜帽倒影
    $diamond = [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(150,62), [System.Drawing.PointF]::new(230,184), [System.Drawing.PointF]::new(150,308), [System.Drawing.PointF]::new(70,184))
    $g.FillPolygon($bDark, $diamond); $g.DrawPolygon($pGold, $diamond)
    $g.DrawLine($pIce, 150, 62, 150, 308)
    $g.FillEllipse($bHi, 126, 168, 16, 8); $g.FillEllipse($bHi, 158, 168, 16, 8)
    $pIce.Dispose(); $bDark.Dispose(); $bGold.Dispose(); $bHi.Dispose(); $pGold.Dispose()
}

# 14. duo: 双簧
Draw-Portrait "duo" "双簧" 3 "#2D251C" "#070605" { param($g)
    $bDark = & $darkBodyBrush; $bGold = & $goldBrush; $bHi = & $goldHiBrush; $pGold = & $goldPen 2.0
    # 前后双人剪影
    $g.FillEllipse($bDark, 78, 124, 72, 86); $g.DrawEllipse($pGold, 78, 124, 72, 86)
    $g.FillPolygon($bDark, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(38,344), [System.Drawing.PointF]::new(64,220), [System.Drawing.PointF]::new(164,220), [System.Drawing.PointF]::new(178,344)))
    $g.FillEllipse($bDark, 152, 146, 72, 86); $g.DrawEllipse($pGold, 152, 146, 72, 86)
    $g.FillPolygon($bDark, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(124,344), [System.Drawing.PointF]::new(140,236), [System.Drawing.PointF]::new(236,236), [System.Drawing.PointF]::new(262,344)))
    $g.FillEllipse($bHi, 102, 162, 12, 8); $g.FillEllipse($bHi, 182, 184, 12, 8)
    $bDark.Dispose(); $bGold.Dispose(); $bHi.Dispose(); $pGold.Dispose()
}

# 15. corroder: 腐蚀者
Draw-Portrait "corroder" "腐蚀者" 3 "#1B3B24" "#040A06" { param($g)
    $bDark = & $darkBodyBrush; $bGold = & $goldBrush; $bHi = & $goldHiBrush; $pGold = & $goldPen 2.0
    $bAcid = New-Object System.Drawing.SolidBrush (New-Color "#63D471" 200)
    $pAcid = New-Object System.Drawing.Pen (New-Color "#63D471" 220), 2.2
    $g.FillEllipse($bDark, 96, 108, 108, 132); $g.DrawEllipse($pAcid, 96, 108, 108, 132)
    $g.FillEllipse($bAcid, 118, 156, 20, 14); $g.FillEllipse($bAcid, 162, 156, 20, 14)
    # 腐蚀液滴与残牌
    $g.FillEllipse($bAcid, 104, 246, 12, 20); $g.FillEllipse($bAcid, 182, 258, 14, 24)
    Draw-CardRect $g 150 280 46 62 -10 "#102415" "#63D471"
    $bAcid.Dispose(); $pAcid.Dispose(); $bDark.Dispose(); $bGold.Dispose(); $bHi.Dispose(); $pGold.Dispose()
}

Write-Host "OK: Generated 15 Noir enemy portraits in $OutDir"

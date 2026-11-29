"""海边黄昏酒吧街角 · 微缩场景 —— 主体构建"""
import bpy, math, os
from mathutils import Vector

exec(open(r"C:\Users\Administrator\Documents\deepseek-harness\default-workspace\godot-m0\tools\scene_lib.py", encoding="utf-8").read())

for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob, do_unlink=True)
SCN = bpy.context.scene
SCN.render.engine = 'BLENDER_EEVEE'
SCN.eevee.taa_render_samples = 32
SCN.view_settings.view_transform = 'Standard'

# ================= 调色板 =================
C_BASE   = toon("M-base",   (0.30, 0.26, 0.27))
C_ROAD   = toon("M-road",   (0.30, 0.33, 0.39))
C_WALK   = toon("M-walk",   (0.78, 0.76, 0.72))
C_SAND   = toon("M-sand",   (0.96, 0.86, 0.66))
C_SEA    = toon("M-sea",    (0.24, 0.68, 0.74))
C_LAWN   = toon("M-lawn",   (0.56, 0.72, 0.50))
C_CREAM  = toon("M-cream",  (0.97, 0.93, 0.84))
C_WOOD   = toon("M-wood",   (0.48, 0.32, 0.23))
C_DWOOD  = toon("M-dwood",  (0.32, 0.20, 0.16))
C_GREEN  = toon("M-green",  (0.17, 0.34, 0.29))
C_MINT   = toon("M-mint",   (0.62, 0.80, 0.70))
C_BLUE   = toon("M-blue",   (0.42, 0.62, 0.74))
C_ROOF   = toon("M-roof",   (0.34, 0.30, 0.32))
C_METAL  = toon("M-metal",  (0.62, 0.64, 0.68))
C_WHITE  = toon("M-white",  (0.95, 0.95, 0.93))
C_DARK   = toon("M-dark",   (0.16, 0.16, 0.19))
C_RED    = toon("M-red",    (0.82, 0.26, 0.24))
C_ORANGE = toon("M-orange", (0.96, 0.58, 0.32))
C_GLOW   = selflit("M-glow",   (1.00, 0.86, 0.62), 1.9)
C_GLOW2  = selflit("M-glow2",  (1.00, 0.94, 0.82), 2.4)
C_LAMP   = selflit("M-lamp",   (1.00, 0.80, 0.48), 3.0)
C_NEON   = selflit("M-neon",   (0.62, 0.92, 0.96), 2.2)
C_STORE  = graded("M-store", (0.92, 0.97, 1.00), (0.70, 0.86, 0.95), 1.6)
C_FLOOR  = checker("M-checker", (0.90, 0.88, 0.83), (0.30, 0.26, 0.26), 5)
C_BARGRAIN = woodgrain("M-bargrain", (0.52, 0.34, 0.24), 0.62, 9.0)

TZ = -0.5   # 底座顶面

# ================= 地形 =================
box("BASE", -28,28, -28,28, -2.6, TZ, C_BASE)
# 底座侧壁一圈浅色（模型切片感）
box("BASE_RIM", -28,28, -28,28, -2.6, -2.45, toon("M-rim", (0.80, 0.76, 0.68)))
# 海
quad("SEA", (-28,-28,-0.30),(28,-28,-0.30),(28,-19,-0.30),(-28,-19,-0.30), C_SEA)
# 沙滩
quad("SAND", (-28,-19,-0.34),(28,-19,-0.34),(28,-6,0.00),(-28,-6,0.00), C_SAND)
# 街区地面
quad("PLATE", (-28,-6,0.00),(28,-6,0.00),(28,28,0.00),(-28,28,0.00), C_WALK)
# 道路
quad("ROAD_A", (-28,6,0.04),(28,6,0.04),(28,14,0.04),(-28,14,0.04), C_ROAD)
quad("ROAD_B", (8,-6,0.045),(16,-6,0.045),(16,6,0.045),(8,6,0.045), C_ROAD)
# 后院草地
quad("LAWN", (-28,26,0.03),(-2,26,0.03),(-2,28,0.03),(-28,28,0.03), C_LAWN)
# 斑马线
for i in range(6):
    x0 = 8.6 + i*1.3
    quad(f"ZEBRA_{i}", (x0,14.2,0.05),(x0+0.7,14.2,0.05),(x0+0.7,15.6,0.05),(x0,15.6,0.05), C_WHITE)
# 停车位白线
for i,xx in enumerate([-9.6, -5.2, -0.8]):
    quad(f"PARK_{i}", (xx,2.2,0.05),(xx+0.16,2.2,0.05),(xx+0.16,6.0,0.05),(xx,6.0,0.05), C_WHITE)

# ================= 天空穹顶 =================
bpy.ops.mesh.primitive_uv_sphere_add(radius=340, segments=48, ring_count=24)
dome = bpy.context.object; dome.name = "SKY"
SKY_MAT = graded("M-sky", (0.10, 0.14, 0.34), (0.99, 0.52, 0.30), 1.0)
nt = SKY_MAT.node_tree; rp = [n for n in nt.nodes if n.bl_idname=="ShaderNodeValToRGB"][0]
cr = rp.color_ramp; cr.interpolation='EASE'
cr.elements[0].position=0.0;  cr.elements[0].color=(0.99,0.52,0.30,1)
cr.elements[1].position=0.10; cr.elements[1].color=(0.99,0.66,0.50,1)
e=cr.elements.new(0.22); e.color=(0.99,0.80,0.66,1)
e=cr.elements.new(0.40); e.color=(0.60,0.74,0.88,1)
e=cr.elements.new(0.60); e.color=(0.32,0.42,0.68,1)
e=cr.elements.new(0.82); e.color=(0.14,0.19,0.40,1)
dome.data.materials.append(SKY_MAT)
for p in dome.data.polygons: p.use_smooth = True
dome.scale = (1,1,1)

# 太阳圆盘（低多边形 emisive 球）
bpy.ops.mesh.primitive_uv_sphere_add(radius=7.0, segments=24, ring_count=12)
sunball = bpy.context.object; sunball.name = "SUNBALL"
sunball.data.materials.append(selflit("M-sun", (1.0, 0.72, 0.42), 3.2))
for p in sunball.data.polygons: p.use_smooth = True
sunball.location = (-150, -230, 26)

# ================= 酒吧 =================
BX0, BX1 = -16.0, -2.0
BY0, BY1 = 16.0, 26.0
H1 = 4.3; H2 = 8.6

def wall_x(name, x, y0, y1, z0, z1, mat, thick=0.24):
    box(name, x-thick/2, x+thick/2, y0, y1, z0, z1, mat)
def wall_y(name, y, x0, x1, z0, z1, mat, thick=0.24):
    box(name, x0, x1, y-thick/2, y+thick/2, z0, z1, mat)

# --- 一层外墙（正面 y=16 留窗洞与门洞） ---
openings = [(-12.6,-10.4), (-9.6,-8.2), (-7.0,-4.6)]   # 窗
door = (-9.9, -9.4)
wall_y("W_S_0", 16.0, BX0, -12.6, 0, H1, C_CREAM)
wall_y("W_S_1", 16.0, -10.4, -9.9, 0, H1, C_CREAM)
wall_y("W_S_2", 16.0, -9.4, -7.0, 0, H1, C_CREAM)
wall_y("W_S_3", 16.0, -4.6, BX1, 0, H1, C_CREAM)
# 窗下墙 & 窗上墙
for i,(a,b) in enumerate(openings):
    wall_y(f"W_S_{i}_low", 16.0, a, b, 0, 1.05, C_WOOD)
    wall_y(f"W_S_{i}_up",  16.0, a, b, 3.35, H1, C_CREAM)
    quad(f"GLASS_{i}", (a,15.9,1.05),(b,15.9,1.05),(b,15.9,3.35),(a,15.9,3.35), _glass())
# 门洞上墙
wall_y("W_S_door_up", 16.0, -9.9, -9.4, 2.35, H1, C_CREAM)
quad("GLASS_DOOR", (-9.9,15.88,0.1),(-9.4,15.88,0.1),(-9.4,15.88,2.35),(-9.9,15.88,2.35), _glass())

# 西墙 / 东墙（东墙朝小巷，留两窗）
wall_x("W_W", BX0, BY0, BY1, 0, H1, C_CREAM)
wall_x("W_E_0", BX1, BY0, 17.6, 0, H1, C_CREAM)
wall_x("W_E_1", BX1, 19.4, 21.0, 0, H1, C_CREAM)
wall_x("W_E_2", BX1, 22.8, BY1, 0, H1, C_CREAM)
for a,b in [(17.6,19.4),(21.0,22.8)]:
    wall_x(f"W_E_low_{a}", BX1, a, b, 0, 1.05, C_WOOD)
    wall_x(f"W_E_up_{a}",  BX1, a, b, 3.35, H1, C_CREAM)
    quad(f"EGLASS_{a}", (BX1, a, 1.05),(BX1, b, 1.05),(BX1, b, 3.35),(BX1, a, 3.35), _glass())
# 北墙
wall_y("W_N", BY1, BX0, BX1, 0, H1, C_CREAM)

# --- 一层地板（棋盘格）---
quad("FLOOR_BAR", (BX0+0.2, BY0+0.2, 0.10),(BX1-0.2, BY0+0.2, 0.10),(BX1-0.2, BY1-0.2, 0.10),(BX0+0.2, BY1-0.2, 0.10), C_FLOOR)

# --- 二层 ---
box("F2_BODY", BX0, BX1, BY0, BY1, H1, H2, C_CREAM)
# 二层窗 3 个（正面）
for i,a in enumerate([-13.6, -9.8, -6.0]):
    box(f"F2_WIN_{i}", a, a+1.9, 15.9, 16.06, H1+1.2, H1+2.9, C_GLOW)
    box(f"F2_WINF_{i}", a-0.12, a+2.02, 15.84, 16.02, H1+1.08, H1+3.02, C_WHITE)
# 东侧两窗
for i,a in enumerate([18.0, 21.4]):
    box(f"F2_EWIN_{i}", BX1-0.06, BX1+0.06, a, a+1.7, H1+1.2, H1+2.9, C_GLOW)
# 屋顶
box("ROOF", BX0-0.35, BX1+0.35, BY0-0.35, BY1+0.35, H2, H2+0.35, C_ROOF)
# 女儿墙
box("PARAPET_S", BX0-0.35, BX1+0.35, BY0-0.35, BY0-0.05, H2+0.35, H2+0.95, C_DWOOD)
box("PARAPET_N", BX0-0.35, BX1+0.35, BY1+0.05, BY1+0.35, H2+0.35, H2+0.95, C_DWOOD)
# 屋顶水箱
cyl("TANK", -6.5, 22.0, H2+0.35, H2+1.9, 0.85, C_METAL, 16)
box("TANK_BASE", -7.4,-5.6, 21.1,22.9, H2+0.35, H2+0.6, C_METAL)

# --- 檐口 / 腰线 ---
box("COR_S", BX0-0.3, BX1+0.3, BY0-0.42, BY0, H1-0.18, H1+0.12, C_GREEN)
box("COR_N", BX0-0.3, BX1+0.3, BY1, BY1+0.42, H1-0.18, H1+0.12, C_GREEN)
box("COR_E", BX1, BX1+0.42, BY0, BY1, H1-0.18, H1+0.12, C_GREEN)
box("COR_W", BX0-0.42, BX0, BY0, BY1, H1-0.18, H1+0.12, C_GREEN)

# --- 雨棚 ---
AWN_Z0, AWN_Z1 = 3.55, 3.62
quad("AWN_TOP", (-10.6,14.2,AWN_Z1),(-8.2,14.2,AWN_Z1),(-8.2,16.0,AWN_Z1),(-10.6,16.0,AWN_Z1), C_WHITE)
for i in range(6):
    x0 = -10.6 + i*(2.4/6)
    box(f"AWN_STR_{i}", x0, x0+0.2, 14.2, 16.0, AWN_Z0, AWN_Z1, C_RED)
tube("AWN_ARM_L", (-10.6,14.2,AWN_Z1), (-10.6,16.0,AWN_Z1+0.55), 0.05, C_METAL)
tube("AWN_ARM_R", (-8.2,14.2,AWN_Z1), (-8.2,16.0,AWN_Z1+0.55), 0.05, C_METAL)

# --- 招牌（竖向灯箱）---
box("SIGN_BOX", -11.6,-10.7, 15.6,16.0, 4.6, 7.4, C_DARK)
box("SIGN_FACE", -11.5,-10.8, 15.4,15.62, 4.75, 7.25, C_GLOW)
text3d("SIGN_TXT", "BAR", -11.15, 15.36, 5.95, 0.9, C_RED, rotz=-math.pi/2, extrude=0.02)

# --- 门口地垫 ---
quad("MAT_DOOR", (-10.2,14.6,0.055),(-9.1,14.6,0.055),(-9.1,15.8,0.055),(-10.2,15.8,0.055), C_DWOOD)

# ================= 酒吧内部 =================
# 吧台（沿西墙）
BOX_H = 1.12
box("BAR_COUNTER", -15.3,-13.9, 18.6, 24.8, 0.10, BOX_H, C_BARGRAIN)
box("BAR_TOP", -15.45,-13.75, 18.5, 24.9, BOX_H, BOX_H+0.09, C_WHITE)
box("BAR_FRONT", -13.9,-13.78, 18.6, 24.8, 0.10, BOX_H-0.06, C_DWOOD)
# 吧台后酒柜
box("BACKBAR", -15.9,-15.3, 18.6, 24.8, 0.10, 3.6, C_DWOOD)
for r in range(3):
    z = 1.35 + r*0.75
    box(f"SHELF_{r}", -15.85,-15.4, 18.7, 24.7, z, z+0.06, C_WOOD)
    for i in range(11):
        yy = 18.9 + i*0.52
        col = [C_GLOW, C_MINT, C_ORANGE, C_GLOW2][i%4]
        cyl(f"BOTTLE_{r}_{i}", -15.62, yy, z+0.06, z+0.40+0.06*(i%3), 0.055, col, 8)
# 酒柜灯带
box("BAR_LIGHT", -15.42,-15.36, 18.7, 24.7, 3.30, 3.42, C_LAMP)
# 高脚椅
for i in range(3):
    yy = 19.5 + i*1.8
    cyl(f"STOOL_S_{i}", -13.35, yy, 0.10, 0.16, 0.24, C_DWOOD, 12)
    cyl(f"STOOL_P_{i}", -13.35, yy, 0.16, 0.92, 0.07, C_DWOOD, 10)
    cyl(f"STOOL_T_{i}", -13.35, yy, 0.92, 1.02, 0.26, C_RED, 14)

# 靠窗长桌（战斗场景用的那张）
TX, TY = -5.4, 17.6
box("TABLE_TOP", TX-1.05, TX+1.05, TY-0.45, TY+0.45, 0.78, 0.86, C_WOOD)
for dx,dy in [(-0.9,-0.32),(0.9,-0.32),(-0.9,0.32),(0.9,0.32)]:
    box("TABLE_LEG", TX+dx-0.06, TX+dx+0.06, TY+dy-0.06, TY+dy+0.06, 0.10, 0.78, C_DWOOD)
# 椅子
for i,(cx,cy,rz) in enumerate([(-6.9,17.6,0),(-3.9,17.6,math.pi),(-5.4,16.6,0)]):
    box(f"CH_SEAT_{i}", cx-0.24,cx+0.24, cy-0.24,cy+0.24, 0.44, 0.52, C_WOOD)
    box(f"CH_BACK_{i}", cx-0.24,cx+0.24, cy+0.16,cy+0.24, 0.52, 1.00, C_WOOD)
    for dx,dy in [(-0.2,-0.2),(0.2,-0.2),(-0.2,0.2),(0.2,0.2)]:
        box(f"CH_LEG_{i}", cx+dx-0.03, cx+dx+0.03, cy+dy-0.03, cy+dy+0.03, 0.10, 0.44, C_DWOOD)
# 吊灯
for i,(cx,cy) in enumerate([(-12.0,21.5),(-5.4,19.6)]):
    cyl(f"PEND_CORD_{i}", cx, cy, 3.1, H1-0.1, 0.02, C_DARK, 6)
    cyl(f"PEND_SH_{i}", cx, cy, 2.78, 3.10, 0.42, C_GREEN, 16, r2=0.16)
    cyl(f"PEND_BULB_{i}", cx, cy, 2.70, 2.80, 0.10, C_LAMP, 8)
# 室内隔墙（把吧台区和窗边区隔开一点）
box("PART", -9.6,-9.4, 21.0, 25.6, 0.10, 2.6, C_WOOD)

# ================= 便利店 =================
SX0, SX1, SY0, SY1 = 17.2, 26.8, 16.2, 24.6
SH = 4.4
box("STORE_BODY", SX0, SX1, SY0, SY1, 0.0, SH, C_CREAM)
# 正面玻璃
box("STORE_GLASS", SX0+0.4, SX1-0.4, SY0-0.06, SY0+0.06, 0.35, 3.3, C_STORE)
for i in range(4):
    xx = SX0+0.4 + i*(SX1-SX0-0.8)/4
    box(f"STORE_MUL_{i}", xx, xx+0.10, SY0-0.10, SY0-0.02, 0.35, 3.3, C_WHITE)
# 招牌带
box("STORE_BAND", SX0-0.1, SX1+0.1, SY0-0.14, SY0+0.02, 3.42, 4.20, C_MINT)
box("STORE_BAND2", SX0-0.1, SX1+0.1, SY0-0.14, SY0+0.02, 3.42, 3.56, C_BLUE)
text3d("STORE_TXT", "MART", (SX0+SX1)/2, SY0-0.20, 3.85, 0.52, C_DARK, extrude=0.02)
# 自动贩卖机
box("VEND", SX1-1.0, SX1-0.2, 13.9, 14.75, 0.0, 1.95, C_RED)
box("VEND_FACE", SX1-0.95, SX1-0.25, 13.84, 13.92, 0.55, 1.75, C_GLOW2)
# 屋顶设备
box("STORE_AC", SX0+3.0, SX0+4.6, SY0+2.0, SY0+3.4, SH, SH+0.55, C_METAL)

# ================= 背景楼 =================
def bg_building(name, x0,x1,y0,y1, h, floors, wall, win, roof):
    box(name+"_B", x0,x1, y0,y1, 0.0, h, wall)
    box(name+"_R", x0-0.25,x1+0.25, y0-0.25,y1+0.25, h, h+0.3, roof)
    for f in range(floors):
        z = 1.1 + f*(h-1.4)/floors
        box(f"{name}_W{f}", x0+0.5, x1-0.5, y0-0.06, y0+0.06, z, z+1.25, win)

bg_building("BLD_A", -27.6,-17.6, 16.4, 27.4, 10.5, 3, C_CREAM, C_GLOW, C_ROOF)
bg_building("BLD_B", 2.4, 14.0, 19.0, 27.4, 7.2, 2, toon("M-bluewall",(0.72,0.80,0.88)), C_GLOW2, C_ROOF)
# 楼间窄巷（暗示）
box("ALLEY_SHADOW", -17.6,-16.0, 16.4, 27.4, 0.0, 6.0, toon("M-alleyshadow",(0.22,0.22,0.28)))

# ================= 街景道具（第一轮） =================
# 电线杆
for i,(px,py) in enumerate([(-1.0, 7.2), (17.6, 7.2), (-17.5, 15.2)]):
    cyl(f"POLE_{i}", px, py, 0.0, 8.6, 0.16, C_DWOOD, 12)
    box(f"POLE_ARM_{i}", px-1.0, px+1.0, py-0.08, py+0.08, 7.9, 8.0, C_DWOOD)
    box(f"POLE_ARM2_{i}", px-0.7, px+0.7, py-0.07, py+0.07, 7.0, 7.09, C_DWOOD)
# 电线
cable("CAB_0", (-1.0,7.2,8.0), (17.6,7.2,8.0), 0.75, 0.028, C_DARK)
cable("CAB_1", (-17.5,15.2,7.9), (-1.0,7.2,7.9), 0.85, 0.028, C_DARK)
cable("CAB_2", (-1.0,7.2,7.05), (17.6,7.2,7.05), 0.60, 0.024, C_DARK)
cable("CAB_3", (-1.0,7.2,8.0), (-1.0,-2.0,7.6), 0.55, 0.026, C_DARK)

# 路灯
for i,(lx,ly) in enumerate([(-13.0, 8.2), (3.0, 8.2), (19.0, 15.4)]):
    cyl(f"LAMP_P_{i}", lx, ly, 0.0, 5.2, 0.11, C_METAL, 10)
    tube(f"LAMP_A_{i}", (lx,ly,5.1), (lx,ly-0.9,5.28), 0.07, C_METAL)
    cyl(f"LAMP_H_{i}", lx, ly-0.9, 5.14, 5.36, 0.26, C_METAL, 12, r2=0.18)
    cyl(f"LAMP_B_{i}", lx, ly-0.9, 5.06, 5.15, 0.19, C_LAMP, 10)

# 停车位里的浅蓝小车
CX, CY = -7.4, 4.0
CAR = toon("M-car", (0.66, 0.82, 0.92))
CAR_D = toon("M-carglass", (0.30, 0.42, 0.52))
box("CAR_BODY", CX-0.88, CX+0.88, CY-2.1, CY+2.1, 0.30, 0.86, CAR)
box("CAR_CABIN", CX-0.80, CX+0.80, CY-1.15, CY+0.95, 0.86, 1.42, CAR)
box("CAR_GLASS_S", CX-0.82, CX+0.82, CY-1.20, CY-1.10, 0.92, 1.36, CAR_D)
box("CAR_GLASS_E", CX+0.74, CX+0.82, CY-1.1, CY+0.9, 0.92, 1.36, CAR_D)
box("CAR_GLASS_W", CX-0.82, CX-0.74, CY-1.1, CY+0.9, 0.92, 1.36, CAR_D)
for dx in (-0.80, 0.80):
    for dy in (-1.35, 1.35):
        cyl("WHEEL", CX+dx, CY+dy, 0.10, 0.30, 0.30, C_DARK, 12, smooth=False)
box("CAR_LIGHT_L", CX-0.86, CX-0.62, CY-2.14, CY-2.06, 0.62, 0.78, C_LAMP)
box("CAR_LIGHT_R", CX+0.62, CX+0.86, CY-2.14, CY-2.06, 0.62, 0.78, C_LAMP)

# 自行车（酒吧门口，带藤篮）
BKX, BKY = -11.6, 15.0
for dy in (-0.55, 0.55):
    cyl("BIKE_W", BKX, BKY+dy, 0.02, 0.72, 0.34, C_DARK, 14, smooth=False)
    cyl("BIKE_RIM", BKX, BKY+dy, 0.02, 0.72, 0.30, C_METAL, 14, smooth=False)
tube("BIKE_F1", (BKX,BKY-0.55,0.36), (BKX,BKY+0.10,0.62), 0.03, C_RED)
tube("BIKE_F2", (BKX,BKY+0.10,0.62), (BKX,BKY+0.55,0.36), 0.03, C_RED)
tube("BIKE_F3", (BKX,BKY+0.10,0.62), (BKX,BKY-0.10,0.62), 0.03, C_RED)
box("BIKE_BASKET", BKX-0.16, BKX+0.16, BKY-0.72, BKY-0.40, 0.62, 0.86, C_WOOD)
box("BIKE_SEAT", BKX-0.08, BKX+0.08, BKY+0.20, BKY+0.42, 0.64, 0.70, C_DARK)

# 分类垃圾桶
for i,(cx,cy) in enumerate([(-14.6,15.0), (-14.6,14.2)]):
    cyl(f"BIN_{i}", cx, cy, 0.0, 0.85, 0.30, C_GREEN if i==0 else C_BLUE, 12)
    cyl(f"BIN_LID_{i}", cx, cy, 0.85, 0.90, 0.32, C_DARK, 12)

# 公告栏
box("BOARD", -16.0,-15.6, 13.0, 15.4, 0.9, 2.5, C_WOOD)
box("BOARD_FACE", -15.62,-15.56, 13.1, 15.3, 1.0, 2.4, toon("M-poster",(0.98,0.86,0.55)))
for i in range(4):
    yy = 13.2 + i*0.5
    box(f"POSTER_{i}", -15.55,-15.54, yy, yy+0.36, 1.05 + (i%2)*0.55, 1.45 + (i%2)*0.55, [C_ORANGE, C_MINT, C_RED, C_BLUE][i])

# 街角护栏
for i in range(4):
    xx = 14.2 + i*1.0
    cyl(f"RAIL_P_{i}", xx, 9.4, 0.0, 0.9, 0.06, C_METAL, 8)
box("RAIL_TOP", 14.0, 17.4, 9.34, 9.46, 0.82, 0.90, C_METAL)

# 排水沟 + 水洼
for i,(px,py,r) in enumerate([(-11.0, 6.6, 0.55), (2.0, 6.4, 0.75), (-4.0, 13.4, 0.5), (18.5, 6.8, 0.45)]):
    cyl(f"PUDDLE_{i}", px, py, 0.055, 0.062, r, toon(f"M-pudding{i}",(0.62,0.74,0.84)), 20, smooth=False)

# 路牌
cyl("SIGN_POLE", 17.9, 8.6, 0.0, 2.6, 0.05, C_METAL, 8)
box("SIGN_PLATE", 17.5, 18.5, 8.5, 8.58, 2.2, 2.62, C_BLUE)

print("STAGE1 objects:", len(bpy.data.objects))
bpy.ops.wm.save_as_mainfile(filepath=r"C:\Users\Administrator\Documents\deepseek-harness\default-workspace\godot-m0\assets\models\_scene_stage1.blend")
print("SAVED")

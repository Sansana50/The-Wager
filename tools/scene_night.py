# -*- coding: utf-8 -*-
# 夜景内容层：窗灯 + 霓虹 + 门头光（贴现有建筑立面，加法式，不动旧几何）
import bpy, math
from mathutils import Vector

M = bpy.data.materials
C = bpy.context

# ---- 清理上次运行的本层物体/材质（幂等重跑）----
KILL_PREF = ("WIN_", "WFR_", "BARDOOR", "NEON_", "ALLY_LANTERN", "AWN_STRIP",
             "SGN_CONV_FACE", "CONVDOOR", "LGT_BAR_DOOR", "LGT_CONV_FRONT", "LGT_ALLY")
for ob in [o for o in bpy.data.objects if o.name.startswith(KILL_PREF)]:
    bpy.data.objects.remove(ob, do_unlink=True)
for m in [m for m in M if m.name.startswith(("M-win", "M-neon", "M-lantern2", "M-awn_strip", "M-sgn_conv2", "M-frame"))]:
    M.remove(m)

def mat_emit(name, color, strength):
    m = M.get(name)
    if m is None:
        m = M.new(name)
        m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs[0].default_value = (*color, 1.0)
    em.inputs[1].default_value = strength
    nt.links.new(em.outputs[0], out.inputs[0])
    return m

def mat_plain(name, color):
    m = M.get(name)
    if m is None:
        m = M.new(name)
        m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bs = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bs.inputs[0].default_value = (*color, 1.0)
    bs.inputs[7].default_value = 0.9  # roughness
    nt.links.new(bs.outputs[0], out.inputs[0])
    return m

def add_quad(name, center, sx, sz, mat, outward='-Y'):
    """贴南立面（-Y 法线）或西立面（-X 法线）的薄板；Blender 5.x primitive size=1 → 边长 1"""
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, 0))
    ob = bpy.context.object
    ob.name = name
    ob.data.materials.append(mat)
    if outward == '-Y':
        ob.rotation_euler = (math.radians(90), 0, 0)  # 法线 -Y
        ob.scale = (sx, sz, 1)
        ob.location = (center[0], center[1] - 0.03, center[2])
    else:  # -X
        ob.rotation_euler = (0, math.radians(-90), 0)
        ob.scale = (sz, sx, 1)
        ob.location = (center[0] - 0.03, center[1], center[2])
    return ob

def add_box(name, center, size, mat):
    bpy.ops.mesh.primitive_cube_add(size=1, location=center)
    ob = bpy.context.object
    ob.name = name
    ob.scale = size
    ob.data.materials.append(mat)
    return ob

def add_win(prefix, x, y, z0, z1, w, color, strength=2.2, i=0):
    """窗 = 发光面 + 深色框（南立面，y 为墙外表面）"""
    h = z1 - z0
    zm = (z0 + z1) / 2
    gl = mat_emit("M-win_%s%d" % (prefix, i), color, strength)
    fr = mat_plain("M-frame", (0.16, 0.12, 0.10))
    add_quad("WIN_%s_%d" % (prefix, i), (x, y, zm), w, h, gl)
    # 框：上下横条 + 左右竖条
    add_box("WFR_%s_%d_t" % (prefix, i), (x, y - 0.06, z1), (w + 0.14, 0.06, 0.10), fr)
    add_box("WFR_%s_%d_b" % (prefix, i), (x, y - 0.06, z0), (w + 0.14, 0.06, 0.10), fr)
    add_box("WFR_%s_%d_l" % (prefix, i), (x - w/2 - 0.02, y - 0.06, zm), (0.10, 0.06, h), fr)
    add_box("WFR_%s_%d_r" % (prefix, i), (x + w/2 + 0.02, y - 0.06, zm), (0.10, 0.06, h), fr)

# ============ 1. 酒吧南立面（y=16.4, x -27.6~-17.6）============
# 一楼大窗（酒馆暖光，微偏橙）
add_win("BARW1", -24.9, 16.4, 1.05, 2.95, 3.3, (1.0, 0.75, 0.45), 2.6, 0)
add_win("BARW1", -21.0, 16.4, 1.05, 2.95, 3.3, (1.0, 0.75, 0.45), 2.6, 1)
# 门（中间，更亮）
gl_door = mat_emit("M-win_door", (1.0, 0.82, 0.55), 3.0)
add_quad("BARDOOR", (-23.0, 16.4, 1.55), 1.5, 3.1, gl_door)
add_box("BARDOOR_F", (-23.0, 16.4 - 0.08, 1.55), (1.7, 0.06, 3.3), mat_plain("M-frame", (0.16, 0.12, 0.10)))
# 二楼三窗（暖光小窗）
for k, x in enumerate((-26.0, -23.0, -20.0)):
    add_win("BARW2", x, 16.4, 4.25, 5.55, 1.7, (1.0, 0.8, 0.5), 1.8, k)
# 三楼两窗
for k, x in enumerate((-25.0, -20.8)):
    add_win("BARW3", x, 16.4, 7.25, 8.55, 1.5, (0.95, 0.85, 0.6), 1.4, k)
# 屋顶霓虹檐线（暖橙）
neon_roof = mat_emit("M-neon_roof", (1.0, 0.55, 0.2), 3.0)
add_box("NEON_ROOF_A", (-22.6, 16.35, 10.55), (10.4, 0.05, 0.10), neon_roof)
# 门头横向霓虹招牌「BAR」：红霓虹管模拟（3 段横管 + 竖管勾勒）
neon_bar = mat_emit("M-neon_bar", (1.0, 0.22, 0.18), 4.0)
for seg in ((-26.5, -24.3), (-24.0, -21.8), (-21.5, -19.2)):
    x0, x1 = seg
    add_box("NEON_BAR_h%d" % int(-x0), ((x0 + x1) / 2, 16.32, 3.45), (x1 - x0, 0.04, 0.07), neon_bar)
add_box("NEON_BAR_v1", (-27.05, 16.32, 3.45), (0.07, 0.04, 0.9), neon_bar)
add_box("NEON_BAR_v2", (-18.55, 16.32, 3.45), (0.07, 0.04, 0.9), neon_bar)

# ============ 2. 便利店南立面（y=19, x 2.4~14, z 0~7.2）============
# 玻璃幕墙（冷白光，竖框分格）
for k in range(6):
    x = 4.3 + k * 1.5
    add_win("CONV1", x, 19.0, 0.95, 3.05, 1.3, (0.75, 0.86, 1.0), 2.4, k)
# 自动门
gl_auto = mat_emit("M-win_auto", (0.9, 0.95, 1.0), 3.0)
add_quad("CONVDOOR", (6.6, 19.0, 1.5), 1.8, 3.0, gl_auto)
# 招牌（亮白蓝底）
sgn_conv = mat_emit("M-sgn_conv2", (0.45, 0.65, 1.0), 2.8)
add_quad("SGN_CONV_FACE", (8.2, 19.0, 3.75), 8.6, 1.15, sgn_conv)
# 屋顶霓虹檐线（冷白）
neon_cool = mat_emit("M-neon_cool", (0.55, 0.75, 1.0), 3.0)
add_box("NEON_ROOF_B", (8.2, 18.95, 7.25), (12.0, 0.05, 0.10), neon_cool)

# ============ 3. 巷子（x -14~-3 雨棚区）：提灯 + 灯带 ============
lan = mat_emit("M-lantern2", (1.0, 0.55, 0.25), 3.2)
for k, x in enumerate((-12.0, -9.0, -6.0)):
    add_box("ALLY_LANTERN_%d" % k, (x, 15.35, 2.05), (0.32, 0.32, 0.45), lan)
# 雨棚边缘灯带（暖）
strip = mat_emit("M-awn_strip", (1.0, 0.6, 0.3), 2.5)
add_box("AWN_STRIP", (-8.8, 15.05, 2.28), (10.8, 0.06, 0.08), strip)

# ============ 4. 点光（照亮门头与街面）============
def add_point(name, loc, color, energy, radius=6.0):
    d = bpy.data.lights.new(name, 'POINT')
    d.color = color
    d.energy = energy
    d.shadow_soft_size = 1.5
    d.cutoff_distance = radius * 2.5
    ob = bpy.data.objects.new(name, d)
    ob.location = loc
    C.scene.collection.objects.link(ob)
    return ob
add_point("LGT_BAR_DOOR", (-23.0, 14.6, 2.4), (1.0, 0.78, 0.5), 60, 7.0)
add_point("LGT_CONV_FRONT", (8.2, 17.0, 2.6), (0.8, 0.9, 1.0), 50, 8.0)
add_point("LGT_ALLY", (-9.0, 13.5, 2.6), (1.0, 0.6, 0.35), 40, 6.5)

print("NIGHT_LAYER_DONE objects:", len(bpy.data.objects))

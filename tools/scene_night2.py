# -*- coding: utf-8 -*-
# 便利店二层窗 + 巷子内侧窗 + 酒吧东墙立面窗（夜景内容层第 2 批）
import bpy, math

M = bpy.data.materials
C = bpy.context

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
    bs.inputs[7].default_value = 0.9
    nt.links.new(bs.outputs[0], out.inputs[0])
    return m

def add_quad(name, center, sx, sz, mat, outward='-Y'):
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, 0))
    ob = bpy.context.object
    ob.name = name
    ob.data.materials.append(mat)
    if outward == '-Y':
        ob.rotation_euler = (math.radians(90), 0, 0)
        ob.scale = (sx, sz, 1)
        ob.location = (center[0], center[1] - 0.03, center[2])
    else:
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

KILL_PREF = ("WIN2_", "WFR2_", "NEON2_", "POSTER2_")
for ob in [o for o in bpy.data.objects if o.name.startswith(KILL_PREF)]:
    bpy.data.objects.remove(ob, do_unlink=True)
for m in [m for m in M if m.name.startswith("M-win2") or m.name.startswith("M-neon2") or m.name.startswith("M-poster2") or m.name == "M-frame2"]:
    M.remove(m)

fr = mat_plain("M-frame2", (0.16, 0.12, 0.10))

def add_win(prefix, x, y, z0, z1, w, color, strength, i, outward='-Y'):
    h = z1 - z0
    zm = (z0 + z1) / 2
    gl = mat_emit("M-win2_%s%d" % (prefix, i), color, strength)
    add_quad("WIN2_%s_%d" % (prefix, i), (x, y, zm), w, h, gl, outward)
    add_box("WFR2_%s_%d_t" % (prefix, i), (x, y - 0.06, z1), (w + 0.14, 0.06, 0.10), fr)
    add_box("WFR2_%s_%d_b" % (prefix, i), (x, y - 0.06, z0), (w + 0.14, 0.06, 0.10), fr)
    add_box("WFR2_%s_%d_l" % (prefix, i), (x - w/2 - 0.02, y - 0.06, zm), (0.10, 0.06, h), fr)
    add_box("WFR2_%s_%d_r" % (prefix, i), (x + w/2 + 0.02, y - 0.06, zm), (0.10, 0.06, h), fr)

# 便利店二层窗（南立面 y=19.0，z 4.6~6.4，冷白偏暖混合）
for k, x in enumerate((5.0, 7.6, 10.2, 12.4)):
    warm = (1.0, 0.88, 0.62) if k % 3 == 2 else (0.85, 0.92, 1.0)
    add_win("CONV2", x, 19.0, 4.55, 6.35, 1.35, warm, 1.6, k)

# 便利店招牌上方：竖排霓虹小牌（「酒」字位置——用横牌）
neon_purple = mat_emit("M-neon2_purple", (0.72, 0.32, 1.0), 3.5)
add_box("NEON2_CONV_TOP", (8.2, 18.93, 5.1), (3.6, 0.05, 0.42), neon_purple)

# 酒吧东墙（x=-17.6 侧，面向巷子）竖窗：法线 +X（outward='-X' 给西墙；东墙要 +X 方向）
# 东墙 y 16.4~27.4，x=-17.6。加 4 个竖窗（面向巷子，暖光）
def add_quad_east(name, center, sy, sz, mat):
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, 0))
    ob = bpy.context.object
    ob.name = name
    ob.data.materials.append(mat)
    ob.rotation_euler = (0, math.radians(90), 0)  # 法线 +X
    ob.scale = (sz, sy, 1)
    ob.location = (center[0] + 0.03, center[1], center[2])
    return ob

for k, yc in enumerate((18.2, 21.2, 24.2, 26.2)):
    gl = mat_emit("M-win2_EBAR%d" % k, (1.0, 0.76, 0.45), 1.7)
    add_quad_east("WIN2_EBAR_%d" % k, (-17.6, yc, 2.6), 1.0, 1.6, gl)
    add_box("WFR2_EBAR_%d" % k, (-17.57, yc, 2.6), (0.08, 1.16, 1.76), fr)

# 巷子两侧（便利店西墙 x=2.4 与酒吧东墙 x=-17.6 之间的建筑）：
# 便利店西墙（x=2.4，法线 -X）竖窗 2 个（暖）
for k, yc in enumerate((21.0, 24.5)):
    gl = mat_emit("M-win2_WCONV%d" % k, (0.85, 0.92, 1.0), 1.5)
    add_quad("WIN2_WCONV_%d" % k, (2.4, yc, 2.6), 1.1, 1.7, gl, outward='-X')
    add_box("WFR2_WCONV_%d" % k, (2.37, yc, 2.6), (0.08, 1.26, 1.86), fr)

print("NIGHT2_DONE objects:", len(bpy.data.objects))

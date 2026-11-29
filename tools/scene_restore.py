# -*- coding: utf-8 -*-
# 恢复 m15104-15185 段丢失的 4 项修改（worker 会话重启导致未保存修改丢失）
# 1. MOON 月亮  2. GLITTER 海面波光 14 条  3. SGNTXT 招牌字放大  4. ROOFAD 广告牌修正
# 跑完后立即 save_mainfile 保存 blend
import bpy, math, random
from mathutils import Vector

random.seed(7)
BLEND = r"C:\\Users\\Administrator\\Documents\\deepseek-harness\\default-workspace\\godot-m0\\assets\\models\\seaside_dusk.blend"

def mat_emit(name, color, strength):
    m = bpy.data.materials.get(name)
    if not m:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
    out = m.node_tree.nodes.get("Emission")
    if not out:
        out = m.node_tree.nodes.new("ShaderNodeEmission")
        m.node_tree.links.new(out.outputs[0], m.node_tree.nodes["Material Output"].inputs[0])
    out.inputs["Color"].default_value = (*color, 1.0)
    out.inputs["Strength"].default_value = strength
    return m

# 1. MOON：直径 13 的半球，位置 (-36,2,21)，淡黄 emission 1.8
if not bpy.data.objects.get("MOON"):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=6.5, location=(-36, 2, 21))
    mo = bpy.context.active_object
    mo.name = "MOON"
    mo.scale = (1.0, 1.0, 0.5)
    mo.data.materials.append(mat_emit("M-moon", (0.82, 0.76, 0.55), 1.8))
    print("MOON created")

# 2. GLITTER 海面波光：10 细条 + 4 粗块，y[-5,5] x[-26,24]
mat_gl = mat_emit("M-glitter", (0.88, 0.75, 0.50), 0.30)
made = 0
if not any(o.name.startswith("GLITTER") for o in bpy.data.objects):
    # 细条：延视线方向（绕 X 90° 朝上），长 0.3-1.4 宽 0.05，0.5° 随机摆
    for i in range(10):
        x = random.uniform(-26, 24)
        y = random.uniform(-5, 5)
        ln = random.uniform(0.3, 1.4)
        bpy.ops.mesh.primitive_plane_add(size=1, location=(x, y, 0.03 + i * 0.001))
        o = bpy.context.active_object
        o.name = f"GLITTER_S{i}"
        o.rotation_euler = (math.pi / 2, 0, random.uniform(-0.0087, 0.0087))
        o.scale = (ln, 0.05, 1)
        o.data.materials.append(mat_gl)
        made += 1
    # 粗块：横布，长 1.2-3.4 宽 0.4-1.0，0.6° 摆
    for i in range(4):
        x = random.uniform(-26, 24)
        y = random.uniform(-5, 5)
        ln = random.uniform(1.2, 3.4)
        bpy.ops.mesh.primitive_plane_add(size=1, location=(x, y, 0.03 + (10 + i) * 0.001))
        o = bpy.context.active_object
        o.name = f"GLITTER_B{i}"
        o.rotation_euler = (math.pi / 2, 0, random.uniform(-0.0105, 0.0105))
        o.scale = (ln, random.uniform(0.4, 1.0), 1)
        o.data.materials.append(mat_gl)
        made += 1
    print("GLITTER created:", made)

# 3. SGNTXT 招牌字放大：scale 0.85、字距 0.12、y 19.02
sgn = bpy.data.objects.get("SGNTXT")
if sgn:
    sgn.scale = (0.85, 0.85, 0.05)
    sgn.location = (8.2, 19.02, 3.95)
    txt = sgn.data
    txt.space_character = 0.12
    txt.align_x = 'CENTER'
    print("SGNTXT scaled to", list(sgn.scale))

# 4. ROOFAD 广告牌：位置 (8.2,19.55,8.0)、scale (3.6,0.5,0.8)
ro = bpy.data.objects.get("ROOFAD")
if ro:
    ro.location = (8.2, 19.55, 8.0)
    ro.scale = (3.6, 0.5, 0.8)
    print("ROOFAD fixed")

# 立即保存
bpy.ops.wm.save_mainfile(filepath=BLEND)
print("RESTORE_SAVED", len(bpy.data.objects))

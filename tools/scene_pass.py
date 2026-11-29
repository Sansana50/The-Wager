# -*- coding: utf-8 -*-
# 海边场景双 pass 渲染：Color 层 + OUTLINE 黑剪影层（供 sobel_compose.py 合成描边）
# 在 blender_rt_worker 会话内 exec 本文件；BLEND 路径与相机参数可改
import bpy, math, os
from mathutils import Vector

BLEND = r"C:\Users\Administrator\Documents\deepseek-harness\default-workspace\godot-m0\assets\models\seaside_dusk.blend"
OUT = r"C:\Users\Administrator\Documents\deepseek-harness\default-workspace\godot-m0\assets\models"

# 相机：低角度街角（可覆写）
CAM_LOC = (8.2, 8.6, 2.6)
CAM_TGT = (8.2, 20.6, 4.6)
LENS = 35
RES = (1600, 1067)
SAMPLES = 128
TAG = "final"

if len(bpy.data.objects) < 400 or not bpy.data.objects.get("SGN_CONV_BG"):
    bpy.ops.wm.open_mainfile(filepath=BLEND)
sc = bpy.context.scene
cam = bpy.data.objects["CAM"]
cam.location = CAM_LOC
cam.data.lens = LENS
cam.rotation_euler = (Vector(CAM_TGT) - Vector(CAM_LOC)).to_track_quat('-Z', 'Y').to_euler()
sc.render.resolution_x, sc.render.resolution_y = RES
sc.eevee.taa_render_samples = SAMPLES
sc.render.use_compositing = False

# 主 Color 层
col = sc.view_layers["ViewLayer"]
outl = sc.view_layers.get("OUTLINE")
col.use = True
if outl: outl.use = False
sc.render.filepath = os.path.join(OUT, f"_pass_{TAG}_color.png")
bpy.ops.render.render(write_still=True)

# OUTLINE 黑剪影层
if outl:
    col.use = False
    outl.use = True
    sc.render.filepath = os.path.join(OUT, f"_pass_{TAG}_outline.png")
    bpy.ops.render.render(write_still=True)
    outl.use = False
col.use = True
print("PASS_DONE", TAG)

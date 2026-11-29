# scene_night3.py - night content pass 3: shelving silhouettes, sign letters,
# awning, crosswalk, curb, street props (vending machine/bicycle/postbox/planter),
# rooftop billboard. Idempotent. Run inside Blender with seaside_dusk.blend open.
import bpy, math

C = bpy.context

# ---- cleanup previous runs of this script ----
KILL_PREF = ("SHELF", "GOODS", "SGNTXT", "AWN2", "AWNARM2", "XING", "CURB2",
             "VENDOR_A", "CYCLE_A", "POSTBOX_A", "PLANT_A", "ROOFAD", "ROOFSUP")
for ob in list(bpy.data.objects):
    if any(ob.name.startswith(p) for p in KILL_PREF):
        bpy.data.objects.remove(ob, do_unlink=True)
for m in list(bpy.data.materials):
    if any(m.name.startswith(p) for p in ("M-shelf", "M-goods", "M-sgntxt", "M-awn2",
                                          "M-awnstrip2", "M-xing", "M-curb2", "M-vendor",
                                          "M-cycle", "M-postbox", "M-plant", "M-roofad")):
        bpy.data.materials.remove(m, do_unlink=True)


def mat_plain(name, color):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.9
    return m


def mat_emit(name, color, strength):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
    bsdf.inputs["Emission Strength"].default_value = strength
    return m


def add_box(name, center, size, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=center)
    ob = bpy.context.object
    ob.name = name
    ob.rotation_euler = rot
    ob.scale = size
    ob.data.materials.append(mat)
    return ob


def add_quad(name, center, sx, sz, mat, outward='-Y', tilt=0.0):
    bpy.ops.mesh.primitive_plane_add(size=1, location=center)
    ob = bpy.context.object
    ob.name = name
    if outward == '-Y':
        ob.rotation_euler = (math.pi / 2 + tilt, 0, 0)
    elif outward == '+Y':
        ob.rotation_euler = (-math.pi / 2 + tilt, 0, 0)
    elif outward == '-X':
        ob.rotation_euler = (math.pi / 2, 0, math.pi / 2)
    else:
        ob.rotation_euler = (math.pi / 2, 0, -math.pi / 2)
    ob.scale = (sx, sz, 1)
    ob.data.materials.append(mat)
    return ob


# ============ 1. shelf silhouettes behind storefront glass ============
# glass surface at y=18.97; shelves at y=17.2 (behind glass, seen as dark cutouts)
shelf_m = mat_plain("M-shelf", (0.10, 0.09, 0.12))
goods_cols = [(0.9, 0.35, 0.3), (0.35, 0.6, 0.9), (0.9, 0.7, 0.3), (0.5, 0.8, 0.45),
              (0.75, 0.45, 0.8), (0.95, 0.55, 0.4)]
gi = 0
for k in range(6):
    x = 4.3 + k * 1.5
    if abs(x - 6.6) < 0.8:
        continue  # door gap
    # two shelf boards
    for z in (0.9, 1.9):
        add_box("SHELF_%d_%d" % (k, int(z * 10)), (x, 17.2, z), (1.35, 0.5, 0.10), shelf_m)
    # goods blocks on each board (dimly emissive)
    for z in (1.05, 2.05):
        for dx in (-0.42, 0.0, 0.42):
            gm = mat_emit("M-goods_%d" % gi, goods_cols[gi % len(goods_cols)], 0.32)
            add_box("GOODS_%d" % gi, (x + dx, 17.2, z), (0.30, 0.30, 0.24), gm)
            gi += 1
# tall end-cap shelf near east edge
add_box("SHELF_E", (12.3, 17.2, 1.5), (1.1, 0.5, 2.4), shelf_m)
for z in (0.7, 1.4, 2.1):
    gm = mat_emit("M-goods_%d" % gi, goods_cols[gi % len(goods_cols)], 0.32)
    add_box("GOODS_%d" % gi, (12.3, 17.2, z), (0.30, 0.30, 0.24), gm)
    gi += 1

# ============ 2. sign letters "コンビニ" on the storefront sign ============
# sign face SGN_CONV_FACE at (8.2, 19.0, 3.75) size 8.6 x 1.15, outward -Y
txt_m = mat_plain("M-sgntxt", (0.05, 0.08, 0.15))
bpy.ops.object.text_add()
tob = bpy.context.object
tob.name = "SGNTXT"
tob.data.body = "コンビニ"
tob.data.font = bpy.data.fonts.load(r"C:\Windows\Fonts\msgothic.ttc")
tob.data.align_x = 'CENTER'
tob.rotation_euler = (math.pi / 2, 0, 0)  # XY plane -> XZ, faces -Y
tob.scale = (0.62, 0.62, 0.05)
tob.location = (8.2, 18.93, 3.46)
tob.data.materials.append(txt_m)
tob.data.extrude = 0.02
tob.data.bevel_depth = 0.004

# ============ 3. awning over the convenience-store door ============
awn2_m = mat_plain("M-awn2", (0.72, 0.24, 0.20))
strip2_m = mat_emit("M-awnstrip2", (1.0, 0.6, 0.3), 1.1)
add_quad("AWN2", (6.6, 17.95, 2.86), 3.0, 1.15, awn2_m, outward='-Y', tilt=0.14)
# red stripes on the awning face
for dx in (-0.75, 0.0, 0.75):
    add_quad("AWN2_S%d" % int((dx + 2) * 10), (6.6 + dx, 17.98, 2.86), 0.30, 1.15,
             mat_plain("M-awn2", (0.95, 0.90, 0.85)), outward='-Y', tilt=0.14)
add_box("AWNSTRIP2", (6.6, 17.40, 2.60), (3.0, 0.06, 0.06), strip2_m)
# support arms to the wall
for dx in (-1.2, 1.2):
    add_box("AWNARM2_%d" % int(dx * 10), (6.6 + dx, 18.3, 2.9), (0.05, 0.75, 0.05),
            mat_plain("M-awn2", (0.25, 0.2, 0.2)))

# ============ 4. crosswalk + curb ============
xing_m = mat_plain("M-xing", (0.40, 0.41, 0.46))
for k in range(7):
    y = 12.5 + k * 0.9
    add_box("XING_%d" % k, (8.0, y, 0.015), (6.4, 0.45, 0.03), xing_m)
curb_m = mat_plain("M-curb2", (0.52, 0.53, 0.58))
add_box("CURB2", (8.0, 18.55, 0.10), (15.0, 0.5, 0.20), curb_m)

# ============ 5. street props ============
# vending machine right of door
vend_m = mat_plain("M-vendor", (0.16, 0.26, 0.48))
vend_glow = mat_emit("M-vendor_glow", (0.55, 0.75, 1.0), 0.85)
add_box("VENDOR_A", (8.15, 18.05, 0.95), (0.95, 0.75, 1.9), vend_m)
add_quad("VENDOR_A_FACE", (8.15, 17.64, 1.15), 0.82, 1.1, vend_glow, outward='-Y')
add_box("VENDOR_A_SLOT", (8.15, 17.64, 0.62), (0.70, 0.06, 0.16), mat_plain("M-vendor", (0.08, 0.1, 0.16)))
# bicycle leaning on wall left of door
cyc_m = mat_plain("M-cycle", (0.16, 0.17, 0.2))
for dx in (0.0, 0.62):
    add_box("CYCLE_A_W%d" % int(dx * 100), (5.1 + dx, 18.25, 0.33), (0.05, 0.05, 0.66), cyc_m, rot=(0, 0, math.pi / 2))
add_box("CYCLE_A_FR", (5.41, 18.25, 0.95), (0.05, 0.65, 0.05), cyc_m, rot=(0.55, 0, 0))
add_box("CYCLE_A_HB", (5.30, 18.25, 1.05), (0.30, 0.04, 0.04), cyc_m)
# postbox on the sidewalk
post_m = mat_plain("M-postbox", (0.62, 0.16, 0.14))
bpy.ops.mesh.primitive_cylinder_add(radius=0.22, depth=1.2, location=(9.6, 16.8, 0.6))
pb = bpy.context.object
pb.name = "POSTBOX_A"
pb.data.materials.append(post_m)
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.22, location=(9.6, 16.8, 1.25))
pb2 = bpy.context.object
pb2.name = "POSTBOX_A_TOP"
pb2.data.materials.append(post_m)
add_box("POSTBOX_A_BAND", (9.6, 16.6, 0.75), (0.44, 0.06, 0.22), mat_plain("M-postbox", (0.95, 0.92, 0.85)))
# planter at the west corner
add_box("PLANT_A_POT", (3.3, 18.35, 0.25), (0.42, 0.42, 0.5), mat_plain("M-plant", (0.30, 0.22, 0.18)))
bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.42, location=(3.3, 18.35, 1.15))
pt = bpy.context.object
pt.name = "PLANT_A_TOP"
pt.data.materials.append(mat_plain("M-plant", (0.16, 0.35, 0.22)))

# ============ 6. rooftop billboard ============
roofad_m = mat_plain("M-roofad", (0.10, 0.11, 0.15))
neon_red = mat_emit("M-roofad_neon", (1.0, 0.25, 0.2), 1.4)
add_box("ROOFAD", (8.2, 19.6, 8.05), (6.0, 0.18, 1.6), roofad_m)
for z in (7.5, 8.35):
    add_box("ROOFAD_N%d" % int(z * 10), (8.2, 19.44, z), (4.6, 0.04, 0.10), neon_red)
for x in (6.0, 10.4):
    add_box("ROOFSUP_%d" % int(x * 10), (x, 19.6, 7.45), (0.10, 0.15, 0.7), roofad_m)

print("NIGHT3_DONE objects:", len(bpy.data.objects))

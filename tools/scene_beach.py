"""海边黄昏酒吧街角 · 第二批：海边 / 绿化 / 招牌 / 沙滩内容 / 描边 / 相机

用法（worker 会话内，须先 exec scene_seaside.py）:
    exec(open(r"...\scene_beach.py", encoding="utf-8").read())
"""
import bpy, math, random
from mathutils import Vector

sc = bpy.context.scene
M = bpy.data.materials
sc.render.engine = 'BLENDER_EEVEE'
sc.view_settings.view_transform = 'Standard'
sc.view_settings.exposure = 0.0
sc.eevee.use_shadows = True
try:
    sc.eevee.use_raytracing = True
except Exception:
    pass

# ---------------- 灯光 / 相机（scene_seaside.py 不建这两样） ----------------
if not any(o.type == 'LIGHT' for o in bpy.data.objects):
    ld = bpy.data.lights.new("SUN", 'SUN')
    ld.energy = 1.15
    ld.color = (1.0, 0.86, 0.70)
    ld.angle = math.radians(2.5)
    so = bpy.data.objects.new("SUN", ld)
    bpy.context.collection.objects.link(so)
    so.location = (-16.0, -24.0, 32.0)
    so.rotation_euler = (Vector((0.0, 4.0, 0.0)) - so.location).to_track_quat('-Z', 'Y').to_euler()

    def _area(name, loc, energy, size, color, look=(0.0, 4.0, 0.0)):
        d = bpy.data.lights.new(name, 'AREA')
        d.energy = energy
        d.size = size
        d.color = color
        o = bpy.data.objects.new(name, d)
        bpy.context.collection.objects.link(o)
        o.location = loc
        o.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
        return o

    _area("LGT_SKY", (4.0, -6.0, 27.0), 260.0, 26.0, (0.92, 0.95, 1.0))
    _area("LGT_FILL", (27.0, -26.0, 13.0), 110.0, 14.0, (1.0, 0.90, 0.82))

if bpy.data.objects.get("CAM") is None:
    cd = bpy.data.cameras.new("CAM")
    cd.lens = 31
    co = bpy.data.objects.new("CAM", cd)
    bpy.context.collection.objects.link(co)
if sc.camera is None:
    sc.camera = bpy.data.objects["CAM"]

# ---------------- 天空：地平线在 Generated Z = 0.5 ----------------
_sky = M.get("M-sky")
if _sky:
    _rp = next((n for n in _sky.node_tree.nodes if n.bl_idname == "ShaderNodeValToRGB"), None)
    if _rp:
        _cr = _rp.color_ramp
        _cr.interpolation = 'EASE'
        while len(_cr.elements) > 2:
            _cr.elements.remove(_cr.elements[-1])
        _cr.elements[0].position = 0.44
        _cr.elements[0].color = (0.99, 0.55, 0.33, 1)
        _cr.elements[1].position = 0.51
        _cr.elements[1].color = (0.99, 0.76, 0.62, 1)
        for _p, _c in [(0.57, (0.94, 0.86, 0.80)), (0.64, (0.62, 0.74, 0.90)),
                       (0.72, (0.36, 0.48, 0.74)), (0.85, (0.16, 0.21, 0.44)), (1.0, (0.10, 0.13, 0.30))]:
            _e = _cr.elements.new(_p)
            _e.color = (*_c, 1)

# ---------------- 色板 ----------------
C_CONC  = toon("M-concrete", (0.80, 0.78, 0.73))
C_FOAM  = selflit("M-foam", (1.0, 0.99, 0.96), 1.05)
C_SEA2  = toon("M-sea2", (0.34, 0.76, 0.80))
C_LHR   = toon("M-lhred", (0.86, 0.30, 0.26))
C_LHW   = toon("M-lhwhite", (0.97, 0.95, 0.92))
C_WOOD2 = toon("M-wood2", (0.62, 0.45, 0.32))
C_UMBS  = toon("M-umb", (0.98, 0.72, 0.36))
C_TRUNK = toon("M-trunk", (0.42, 0.31, 0.24))
C_LEAF1 = toon("M-leaf1", (0.34, 0.66, 0.36))
C_LEAF2 = toon("M-leaf2", (0.26, 0.55, 0.31))
C_SIGNB = toon("M-signbar", (0.95, 0.62, 0.26))
C_SIGNW = selflit("M-signwarm", (1.0, 0.86, 0.62), 1.0)
C_AWN   = toon("M-awn", (0.28, 0.52, 0.62))
C_SHOPL = selflit("M-shoplight", (0.95, 0.97, 1.0), 0.98)
C_DECK  = toon("M-deck", (0.72, 0.55, 0.38))
C_UM1   = toon("M-umb1", (0.96, 0.50, 0.38))
C_UM2   = toon("M-umb2", (0.42, 0.66, 0.88))
C_UM3   = toon("M-umb3", (0.98, 0.80, 0.36))
C_CHR   = toon("M-chair", (0.90, 0.88, 0.82))
C_TW    = toon("M-towel", (0.95, 0.62, 0.55))
C_LAMP  = M.get("M-lamp") or selflit("M-lamp", (1.0, 0.88, 0.60), 1.05)
OUT     = selflit("M-outline", (0.10, 0.09, 0.13), 1.0)
OUT.use_backface_culling = True


def add_outline(ob, t=0.028):
    """inverted hull：外扩 + 翻法线 + 黑材质，靠 backface culling 只留轮廓。"""
    if ob.type != 'MESH' or len(ob.data.materials) == 0:
        return False
    if any(mod.type == 'SOLIDIFY' for mod in ob.modifiers):
        return False
    ob.data.materials.append(OUT)
    mod = ob.modifiers.new("OUT", 'SOLIDIFY')
    mod.thickness = t
    mod.offset = 1.0
    mod.use_flip_normals = True
    mod.material_offset = len(ob.data.materials) - 1
    mod.use_rim = False
    return True


def face_z(y):
    """沙滩：y=-6 时 z=0，y=-19 时 z=-0.34，线性斜降。"""
    return 0.0 - (min(abs(y + 6.0), 13.0) / 13.0) * 0.34


# ---------------- 天空 / 太阳 ----------------
for nm in ("SKY", "SUNBALL"):
    ob = bpy.data.objects.get(nm)
    if ob:
        ob.visible_shadow = ob.visible_diffuse = ob.visible_glossy = False

SUNP = Vector((52.0, -300.0, 21.0))
for i, (r, col, em) in enumerate([(30.0, (1.0, 0.80, 0.62), 0.85),
                                  (50.0, (1.0, 0.74, 0.56), 0.62),
                                  (76.0, (1.0, 0.68, 0.54), 0.48)]):
    cyl(f"SUN_{i}", SUNP.x, SUNP.y, SUNP.z - 0.4, SUNP.z + 0.4, r, selflit(f"M-sund{i}", col, em), 32)
    ob = bpy.data.objects[f"SUN_{i}"]
    ob.visible_shadow = False
    d = SUNP - Vector((31.0, -43.0, 26.0))
    ob.rotation_euler = d.to_track_quat('Z', 'Y').to_euler()

# ---------------- 海边：防波堤 / 消波块 / 灯塔 ----------------
for name, x0, x1 in [("BRK_A", -28, 9.6), ("BRK_B", 15.4, 28)]:
    box(name, x0, x1, -20.2, -19.4, -0.34, 0.40, C_CONC)
    box(name + "_C", x0, x1, -20.28, -19.32, 0.40, 0.50, C_CONC)

random.seed(7)
for i in range(9):
    x = -24 + i * 5.6 + random.uniform(-1.2, 1.2)
    if 9.0 < x < 16.0:
        continue
    me = bpy.data.meshes.new(f"TETRA_{i}")
    s = random.uniform(0.95, 1.5)
    verts = [(0, 0, s * 1.05), (s * 0.92, 0, -s * 0.30), (-s * 0.46, s * 0.80, -s * 0.30), (-s * 0.46, -s * 0.80, -s * 0.30)]
    me.from_pydata(verts, [], [(0, 2, 1), (0, 1, 3), (0, 3, 2), (1, 2, 3)])
    me.update()
    me.materials.append(C_CONC)
    ob = bpy.data.objects.new(f"TETRA_{i}", me)
    bpy.context.collection.objects.link(ob)
    ob.location = (x, -21.6 + random.uniform(-0.8, 0.8), -0.30 + random.uniform(0, 0.15))
    ob.rotation_euler = (random.uniform(-0.3, 0.3), random.uniform(-0.3, 0.3), random.uniform(0, 3.14))

LX, LY = 24.0, -22.0
cyl("LH_BASE", LX, LY, -0.30, 0.22, 1.15, C_CONC, 20)
cyl("LH_TOWER", LX, LY, 0.22, 4.90, 0.78, C_LHW, 20, r2=0.50)
for i in range(2):
    z0 = 0.95 + i * 1.45
    cyl(f"LH_STRIPE_{i}", LX, LY, z0, z0 + 0.72, 0.74 - i * 0.09, C_LHR, 20, r2=0.68 - i * 0.09)
cyl("LH_GALLERY", LX, LY, 4.86, 5.02, 0.70, C_CONC, 20)
cyl("LH_LANTERN", LX, LY, 5.02, 5.85, 0.52, C_LAMP, 16)
cyl("LH_CAP", LX, LY, 5.85, 6.20, 0.58, C_LHR, 16, r2=0.16)

# ---------------- 沙滩：木阶梯 / 收起遮阳伞 / 救生圈 / 贝壳 / 泡沫 ----------------
for i in range(5):
    zz = -i * 0.062
    yy = -6.4 - i * 0.58
    box(f"STAIR_{i}", 10.6, 15.4, yy - 0.28, yy, zz - 0.07, zz, C_WOOD2)
box("STAIR_RAIL_L", 10.5, 10.7, -9.3, -6.2, 0.05, 1.00, C_WOOD2)
box("STAIR_RAIL_R", 15.3, 15.5, -9.3, -6.2, 0.05, 1.00, C_WOOD2)

tube("UMB_POLE", (-5.0, -11.0, face_z(-11.0) - 0.08), (-4.60, -10.5, face_z(-11.0) + 1.70), 0.05, C_WOOD2)
tube("UMB_BODY", (-4.60, -10.5, face_z(-11.0) + 1.70), (-5.15, -11.35, face_z(-11.0) + 0.30), 0.20, C_UMBS)

cyl("RING_POLE", -1.5, -9.5, face_z(-9.5) - 0.10, face_z(-9.5) + 2.05, 0.05, C_WOOD2, 8)
bpy.ops.mesh.primitive_torus_add(location=(-1.5, -9.42, face_z(-9.5) + 1.72), major_radius=0.32, minor_radius=0.09,
                                 major_segments=20, minor_segments=8)
ring = bpy.context.object
ring.name = "LIFE_RING"
ring.rotation_euler = (math.pi / 2, 0, 0)
ring.data.materials.append(toon("M-ring", (0.95, 0.40, 0.30)))

for i in range(26):
    x = random.uniform(-26, 26)
    y = random.uniform(-18.4, -6.6)
    r = random.uniform(0.06, 0.16)
    zz = face_z(y)
    cyl(f"PEBBLE_{i}", x, y, zz, zz + 0.035, r, random.choice([C_CONC, C_WOOD2, C_FOAM]), 7)

for i, (yy, w) in enumerate([(-19.15, 0.55), (-18.6, 0.38), (-18.1, 0.22)]):
    zz = -0.298 + i * 0.002
    quad(f"FOAM_{i}", (-28, yy, zz), (28, yy, zz), (28, yy + w, zz), (-28, yy + w, zz), C_FOAM)
quad("SHALLOW", (-28, -21.4, -0.292), (28, -21.4, -0.292), (28, -19.2, -0.292), (-28, -19.2, -0.292), C_SEA2)

# ---------------- 沙滩内容：木栈道 / 遮阳伞 / 躺椅 / 排球网 / 救生塔 ----------------
for i in range(19):
    yy = -6.4 - i * 0.48
    zz = face_z(yy) + 0.05
    box(f"DECK_{i}", 5.9, 8.5, yy - 0.44, yy - 0.04, zz - 0.06, zz, C_DECK)
box("DECK_RAIL_L", 5.85, 6.0, -15.6, -6.3, -0.10, 0.50, C_DECK)
box("DECK_RAIL_R", 8.4, 8.55, -15.6, -6.3, -0.10, 0.50, C_DECK)


def umbrella(name, x, y, mat, r=1.05, h=2.15):
    z0 = face_z(y)
    cyl(name + "_P", x, y, z0, z0 + h, 0.045, toon("M-upole", (0.55, 0.52, 0.48)), 8)
    vb = [(x, y, z0 + h * 0.94)]
    vb += [(x + math.cos(i / 8 * math.tau) * r, y + math.sin(i / 8 * math.tau) * r, z0 + h * 0.66) for i in range(8)]
    me = bpy.data.meshes.new(name + "_C")
    me.from_pydata(vb, [], [(0, 1 + i, 1 + (i + 1) % 8) for i in range(8)])
    me.update()
    me.materials.append(mat)
    ob = bpy.data.objects.new(name + "_C", me)
    bpy.context.collection.objects.link(ob)
    for i in range(8):
        a = (i + 0.5) / 8 * math.tau
        add_outline  # noqa
    return ob


umbrella("UMB1", -1.8, -10.2, C_UM1)
umbrella("UMB2", 1.6, -12.8, C_UM2)
umbrella("UMB3", -9.2, -9.0, C_UM3)


def chair(name, x, y):
    z0 = face_z(y)
    for k, dz in enumerate([0.0, 0.30]):
        box(f"{name}_S{k}", x - 0.34, x + 0.34, y - 0.55 + k * 0.48, y - 0.10 + k * 0.48, z0 + 0.28 + dz, z0 + 0.34 + dz, C_CHR)
    box(name + "_L", x - 0.30, x + 0.30, y - 0.55, y + 0.42, z0 - 0.02, z0 + 0.28, C_CHR)
    box(name + "_TW", x - 0.28, x + 0.28, y - 0.50, y + 0.36, z0 + 0.34, z0 + 0.36, C_TW)


for i, (x, y) in enumerate([(-1.8, -11.6), (1.6, -14.2), (-9.2, -10.4), (3.9, -9.4)]):
    chair(f"SEAT{i}", x, y)

for nm, xx, yy in [("NET_P1", -13.5, -14.5), ("NET_P2", -8.5, -14.5)]:
    z0 = face_z(yy)
    cyl(nm, xx, yy, z0, z0 + 2.2, 0.075, toon("M-netpole", (0.85, 0.83, 0.78)), 8)
C_NET = toon("M-net", (0.93, 0.93, 0.90))
for i in range(13):
    x = -13.4 + i * 0.4
    box(f"NET_H{i}", x, x + 0.028, -14.55, -14.45, 1.30, 2.10, C_NET)
for i in range(4):
    z = 1.35 + i * 0.22
    box(f"NET_V{i}", -13.45, -8.55, -14.55, -14.45, z, z + 0.024, C_NET)

C_TOWER = toon("M-tower", (0.96, 0.94, 0.90))
C_TOWERR = toon("M-towerroof", (0.90, 0.42, 0.36))
box("TOWER_BASE", 20.5, 24.0, -13.4, -10.6, -0.22, 0.26, C_DECK)
box("TOWER_CAB", 20.8, 23.7, -13.2, -10.9, 0.26, 1.75, C_TOWER)
box("TOWER_ROOF", 20.4, 24.1, -13.5, -10.5, 1.75, 1.95, C_TOWERR)
box("TOWER_RAIL", 20.6, 23.9, -13.4, -13.2, 0.95, 1.25, C_TOWERR)

# ---------------- 绿化 ----------------
def tree(name, x, y, z, h=2.4, s=1.0):
    cyl(name + "_T", x, y, z, z + h, 0.16, C_TRUNK, 8)
    random.seed(int(x * 13 + y * 7))
    for i in range(3):
        rr = (0.72 + i * 0.15) * s
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=rr,
                                              location=(x + random.uniform(-0.20, 0.20), y + random.uniform(-0.20, 0.20), z + h + i * 0.40 * s))
        ob = bpy.context.object
        ob.name = f"{name}_C{i}"
        ob.data.materials.append(C_LEAF1 if i % 2 == 0 else C_LEAF2)
        add_outline(ob, 0.026)


for i, x in enumerate([-26.5, -21.0, -15.5, 2.6, 17.0, 23.5]):
    tree(f"TREE_A{i}", x, 15.4, 0.0, h=2.1 + (i % 3) * 0.25, s=0.95)
for i, (x, y) in enumerate([(-20.0, 25.2), (-1.0, 25.0), (5.0, 20.0)]):
    tree(f"TREE_B{i}", x, y, 0.0, h=2.3, s=1.1)

for i in range(14):
    x = -27 + i * 3.9
    if 9.5 < x < 16.0:
        continue
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.42, location=(x, -6.9, 0.20))
    ob = bpy.context.object
    ob.name = f"BUSH_{i}"
    ob.scale = (1.0, 0.75, 0.60)
    ob.data.materials.append(C_LEAF2)
    add_outline(ob, 0.022)

# ---------------- 招牌 / 雨棚 ----------------
box("SGN_BAR_BOX", -2.35, -1.55, 17.2, 17.9, 2.9, 5.1, C_SIGNW)
box("SGN_BAR_EDGE", -2.45, -1.45, 17.15, 17.95, 5.1, 5.28, C_SIGNB)
for i in range(3):
    box(f"SGN_BAR_GLYPH{i}", -2.20, -1.70, 17.14, 17.22, 4.52 - i * 0.62, 4.88 - i * 0.62, C_SIGNB)
for i in range(6):
    t = i / 5.0
    box(f"AWN_BAR_{i}", -14.2, -3.4, 16.0 - t * 1.55, 16.55 - t * 1.55, 2.60 - t * 0.30, 2.68 - t * 0.30, C_AWN)

C_SST = toon("M-signstore", (0.30, 0.66, 0.56))
box("SGN_STORE", 17.0, 26.4, 15.9, 16.35, 3.35, 4.05, C_SHOPL)
box("SGN_STORE_E", 16.9, 26.5, 15.85, 16.40, 4.05, 4.18, C_SST)
for i in range(3):
    box(f"SGN_STORE_GL{i}", 19.0 + i * 2.4, 20.6 + i * 2.4, 15.84, 15.92, 3.52, 3.90, C_SST)

# ---------------- 描边：所有尺寸 > 0.55m 的实体 ----------------
SKIP_PRE = ("SKY", "SUNBALL", "SUN_", "FOAM_", "SHALLOW", "SEA", "SAND", "PLATE", "ROAD", "WALK", "GRASS", "BG_", "FG_")
n_out = 0
for ob in list(bpy.data.objects):
    if any(ob.name.startswith(s) for s in SKIP_PRE):
        continue
    d = ob.dimensions
    mx = max(d.x, d.y, d.z)
    if mx < 0.55:
        continue
    if add_outline(ob, min(0.030, mx * 0.020)):
        n_out += 1

# ---------------- 相机 / 渲染 ----------------
cam = bpy.data.objects["CAM"]
cam.location = (31.0, -43.0, 26.0)
cam.data.lens = 34
cam.rotation_euler = (Vector((-2.0, 5.0, 4.0)) - cam.location).to_track_quat('-Z', 'Y').to_euler()

sc.render.resolution_x = 1080
sc.render.resolution_y = 1080
sc.render.resolution_percentage = 100
sc.eevee.taa_render_samples = 64
print("STAGE2 objects:", len(bpy.data.objects), "outlined:", n_out)

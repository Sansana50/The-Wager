"""海边黄昏酒吧街角 · 微缩场景 —— 工具库（Blender 5.3 / EEVEE 三渲二）"""
import bpy, math
from mathutils import Vector, Matrix

SCN = bpy.context.scene

# ---------------- 材质 ----------------
def _lerp3(a, b, t):
    return (a[0]+(b[0]-a[0])*t, a[1]+(b[1]-a[1])*t, a[2]+(b[2]-a[2])*t)


def toon(name, rgb, sh=0.50, mi=0.82, emit=0.0, warm=(1.0, 0.93, 0.80), cool=(0.34, 0.36, 0.58), ct=0.45, wt=0.32):
    """三渲二：Diffuse -> ShaderToRGB -> CONSTANT ColorRamp -> Emission

    三档不是"同一颜色的深浅"，而是黄昏光的三段色相：
      阴影档 = 基色向冷紫 lerp(cool, ct)；中间档 = 基色；受光档 = 基色向暖白 lerp(warm, wt)。
    只改亮度不偏色，画面会像塑料；偏色才是动画片的黄昏。
    """
    m = bpy.data.materials.new(name); m.use_nodes = True
    m["base_rgb"] = list(rgb)
    nt = m.node_tree; nt.nodes.clear()
    o = nt.nodes.new("ShaderNodeOutputMaterial"); em = nt.nodes.new("ShaderNodeEmission")
    rp = nt.nodes.new("ShaderNodeValToRGB"); sg = nt.nodes.new("ShaderNodeShaderToRGB")
    df = nt.nodes.new("ShaderNodeBsdfDiffuse"); bw = nt.nodes.new("ShaderNodeRGBToBW")
    nt.links.new(df.outputs[0], sg.inputs[0]); nt.links.new(sg.outputs["Color"], bw.inputs[0])
    nt.links.new(bw.outputs["Val"], rp.inputs["Fac"])
    cr = rp.color_ramp; cr.interpolation = 'CONSTANT'
    lo = _lerp3(rgb, cool, ct)
    hi = _lerp3(rgb, warm, wt)
    cr.elements[0].position = 0.0;  cr.elements[0].color = (lo[0], lo[1], lo[2], 1)
    cr.elements[1].position = 0.40; cr.elements[1].color = (rgb[0]*mi, rgb[1]*mi, rgb[2]*mi, 1)
    e = cr.elements.new(0.76); e.color = (min(1,hi[0]), min(1,hi[1]), min(1,hi[2]), 1)
    nt.links.new(rp.outputs["Color"], em.inputs["Color"])
    em.inputs["Strength"].default_value = 1.0 + emit
    nt.links.new(em.outputs[0], o.inputs["Surface"])
    return m

def selflit(name, rgb, strength=1.0):
    """自发光平涂（灯箱、窗内光、招牌）"""
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    o = nt.nodes.new("ShaderNodeOutputMaterial"); em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (rgb[0], rgb[1], rgb[2], 1)
    em.inputs["Strength"].default_value = strength
    nt.links.new(em.outputs[0], o.inputs["Surface"])
    return m

def graded(name, rgb_top, rgb_bot, strength=1.0):
    """竖向渐变自发光（窗户透光、天空）"""
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    o = nt.nodes.new("ShaderNodeOutputMaterial"); em = nt.nodes.new("ShaderNodeEmission")
    tc = nt.nodes.new("ShaderNodeTexCoord"); sp = nt.nodes.new("ShaderNodeSeparateXYZ")
    rp = nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(tc.outputs["Generated"], sp.inputs[0])
    nt.links.new(sp.outputs["Z"], rp.inputs["Fac"])
    cr = rp.color_ramp; cr.interpolation = 'EASE'
    cr.elements[0].position = 0.0; cr.elements[0].color = (*rgb_bot, 1)
    cr.elements[1].position = 1.0; cr.elements[1].color = (*rgb_top, 1)
    nt.links.new(rp.outputs["Color"], em.inputs["Color"])
    em.inputs["Strength"].default_value = strength
    nt.links.new(em.outputs[0], o.inputs["Surface"])
    return m

def checker(name, c1, c2, n=8):
    """棋盘格（酒吧地板）"""
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    o = nt.nodes.new("ShaderNodeOutputMaterial"); em = nt.nodes.new("ShaderNodeEmission")
    ck = nt.nodes.new("ShaderNodeTexChecker"); ck.inputs["Scale"].default_value = float(n)
    ck.inputs["Color1"].default_value = (*c1, 1); ck.inputs["Color2"].default_value = (*c2, 1)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    nt.links.new(tc.outputs["Object"], ck.inputs["Vector"])
    nt.links.new(ck.outputs["Color"], em.inputs["Color"])
    nt.links.new(em.outputs[0], o.inputs["Surface"])
    return m

def woodgrain(name, rgb, dark=0.72, scale=14.0):
    """木纹：噪波调制的两色"""
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    o = nt.nodes.new("ShaderNodeOutputMaterial"); em = nt.nodes.new("ShaderNodeEmission")
    nz = nt.nodes.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = scale
    nz.inputs["Detail"].default_value = 6.0
    mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1.0, 12.0, 1.0)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    rp = nt.nodes.new("ShaderNodeValToRGB")
    cr = rp.color_ramp; cr.interpolation = 'CONSTANT'
    cr.elements[0].position = 0.42; cr.elements[0].color = (rgb[0]*dark, rgb[1]*dark, rgb[2]*dark, 1)
    cr.elements[1].position = 0.52; cr.elements[1].color = (*rgb, 1)
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    nt.links.new(mp.outputs["Vector"], nz.inputs["Vector"])
    nt.links.new(nz.outputs["Fac"], rp.inputs["Fac"])
    nt.links.new(rp.outputs["Color"], em.inputs["Color"])
    nt.links.new(em.outputs[0], o.inputs["Surface"])
    return m

def glass(name, rgb, alpha=0.28, strength=1.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    m.blend_method = 'BLEND'
    nt = m.node_tree; nt.nodes.clear()
    o = nt.nodes.new("ShaderNodeOutputMaterial"); em = nt.nodes.new("ShaderNodeEmission")
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    mx = nt.nodes.new("ShaderNodeMixShader"); mx.inputs["Fac"].default_value = alpha
    em.inputs["Color"].default_value = (*rgb, 1); em.inputs["Strength"].default_value = strength
    nt.links.new(em.outputs[0], mx.inputs[1]); nt.links.new(tr.outputs[0], mx.inputs[2])
    nt.links.new(mx.outputs[0], o.inputs["Surface"])
    return m

GLASS_PANE = None
def _glass():
    global GLASS_PANE
    if GLASS_PANE is None:
        GLASS_PANE = glass("M-glass", (0.72, 0.86, 0.94), 0.30, 1.1)
    return GLASS_PANE

# ---------------- 几何 ----------------
def obj_from(name, verts, faces, mat, smooth=False):
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
    if mat: me.materials.append(mat)
    if smooth:
        for p in me.polygons: p.use_smooth = True
    return ob

BOX_F = [(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
def box(name, x0,x1, y0,y1, z0,z1, mat):
    v=[(x0,y0,z0),(x1,y0,z0),(x1,y1,z0),(x0,y1,z0),(x0,y0,z1),(x1,y0,z1),(x1,y1,z1),(x0,y1,z1)]
    return obj_from(name, v, BOX_F, mat)

def boxc(name, cx,cy,cz, sx,sy,sz, mat, rotz=0.0):
    """中心 + 尺寸 + 绕 Z 旋转"""
    ob = box(name, -sx/2,sx/2, -sy/2,sy/2, -sz/2,sz/2, mat)
    ob.location = (cx, cy, cz); ob.rotation_euler.z = rotz
    return ob

def quad(name, p0,p1,p2,p3, mat):
    return obj_from(name, [p0,p1,p2,p3], [(0,1,2,3)], mat)

def cyl(name, cx,cy,z0,z1, r, mat, seg=24, r2=None, smooth=True):
    r2 = r if r2 is None else r2
    v=[]
    for i in range(seg):
        a = 2*math.pi*i/seg
        v.append((cx+r*math.cos(a), cy+r*math.sin(a), z0))
    for i in range(seg):
        a = 2*math.pi*i/seg
        v.append((cx+r2*math.cos(a), cy+r2*math.sin(a), z1))
    f=[]
    for i in range(seg):
        j=(i+1)%seg
        f.append((i,j,seg+j,seg+i))
    f.append(tuple(range(seg-1,-1,-1)))
    f.append(tuple(range(seg, 2*seg)))
    return obj_from(name, v, f, mat, smooth)

def prism(name, pts, z0, z1, mat, caps=True):
    """2D 多边形沿 z 挤出"""
    n=len(pts); v=[(p[0],p[1],z0) for p in pts]+[(p[0],p[1],z1) for p in pts]
    f=[]
    for i in range(n):
        j=(i+1)%n
        f.append((i,j,n+j,n+i))
    if caps:
        f.append(tuple(range(n-1,-1,-1)))
        f.append(tuple(range(n,2*n)))
    return obj_from(name, v, f, mat)

def tube(name, p0, p1, r, mat, seg=8):
    """两点之间的圆柱（电线杆斜撑、栏杆）"""
    p0 = Vector(p0); p1 = Vector(p1)
    d = p1 - p0; L = d.length
    if L < 1e-6: return None
    q = d.normalized().to_track_quat('Z','Y')
    v=[]; 
    for i in range(seg):
        a = 2*math.pi*i/seg
        v.append((r*math.cos(a), r*math.sin(a), 0.0))
    for i in range(seg):
        a = 2*math.pi*i/seg
        v.append((r*math.cos(a), r*math.sin(a), L))
    f=[]
    for i in range(seg):
        j=(i+1)%seg
        f.append((i,j,seg+j,seg+i))
    f.append(tuple(range(seg-1,-1,-1))); f.append(tuple(range(seg,2*seg)))
    ob = obj_from(name, v, f, mat, True)
    ob.rotation_euler = q.to_euler()
    ob.location = p0
    return ob

def cable(name, p0, p1, sag, r, mat, seg=10, steps=12):
    """带下垂的电线：分段 tube"""
    p0 = Vector(p0); p1 = Vector(p1)
    for s in range(steps):
        t0 = s/steps; t1 = (s+1)/steps
        a = p0.lerp(p1, t0); b = p0.lerp(p1, t1)
        a.z -= sag * math.sin(math.pi*t0); b.z -= sag * math.sin(math.pi*t1)
        tube(f"{name}_{s}", a, b, r, mat, 6)

def text3d(name, txt, cx, cy, z, size, mat, rotz=0.0, extrude=0.01):
    cu = bpy.data.curves.new(name, 'FONT'); cu.body = txt
    cu.size = size; cu.extrude = extrude; cu.align_x = 'CENTER'; cu.align_y = 'CENTER'
    ob = bpy.data.objects.new(name, cu); bpy.context.collection.objects.link(ob)
    ob.location = (cx, cy, z); ob.rotation_euler = (math.pi/2, 0, rotz)
    if mat: ob.data.materials.append(mat)
    return ob

# ---------------- 描边 ----------------
OUTLINE_MAT = None
def _outline_mat():
    global OUTLINE_MAT
    if OUTLINE_MAT is None:
        OUTLINE_MAT = selflit("M-outline", (0.12, 0.10, 0.13), 1.0)
    return OUTLINE_MAT

def outline(ob, t=0.03):
    """Inverted hull 描边"""
    if ob is None: return
    ob.data.materials.append(_outline_mat())
    md = ob.modifiers.new("outline", 'SOLIDIFY')
    md.thickness = t
    md.offset = 0.0
    md.use_flip_normals = True
    md.use_rim = False
    md.material_offset = max(0, len(ob.data.materials) - 1)

def outline_all(t=0.03, skip_prefixes=("M-",)):
    for ob in bpy.data.objects:
        if ob.type == 'MESH' and not ob.name.startswith("SKIP"):
            outline(ob, t)

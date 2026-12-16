import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix, Euler

OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "models")
os.makedirs(OUT_DIR, exist_ok=True)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, roughness=0.42, metallic=0.0, emission=None, emission_strength=0.0, alpha=1.0, clearcoat=0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Coat Weight" in bsdf.inputs and clearcoat > 0.0:
        bsdf.inputs["Coat Weight"].default_value = clearcoat
    if emission is not None and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (emission[0], emission[1], emission[2], 1.0)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    if alpha < 0.999:
        bsdf.inputs["Alpha"].default_value = alpha
        if hasattr(mat, "blend_method"):
            mat.blend_method = "BLEND"
    return mat


def smooth_obj(obj):
    if obj.type != "MESH":
        return
    for p in obj.data.polygons:
        p.use_smooth = True


def assign_mat(obj, mat):
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)


def add_subsurf(obj, levels=1):
    mod = obj.modifiers.new("Subsurf", "SUBSURF")
    mod.levels = levels
    mod.render_levels = levels


def add_bevel(obj, width=0.02, segments=2):
    mod = obj.modifiers.new("Bevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"


def create_empty(name, loc=(0, 0, 0), rot=(0, 0, 0), parent=None):
    emp = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(emp)
    emp.location = loc
    emp.rotation_euler = rot
    if parent:
        emp.parent = parent
    return emp


def create_uv_sphere(name, radius=1.0, loc=(0, 0, 0), scale=(1, 1, 1), rot=(0, 0, 0), segs=20, rings=14, mat=None, parent=None):
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=radius)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.scale = scale
    obj.rotation_euler = rot
    smooth_obj(obj)
    if mat:
        assign_mat(obj, mat)
    if parent:
        obj.parent = parent
    return obj


def create_box(name, size=(1, 1, 1), loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.02, mat=None, parent=None):
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= size[0]
        v.co.y *= size[1]
        v.co.z *= size[2]
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = rot
    if bevel > 0.0:
        add_bevel(obj, bevel, 2)
    smooth_obj(obj)
    if mat:
        assign_mat(obj, mat)
    if parent:
        obj.parent = parent
    return obj


def create_cylinder(name, r1=0.5, r2=0.5, depth=1.0, loc=(0, 0, 0), rot=(0, 0, 0), segs=20, bevel=0.0, mat=None, parent=None):
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = rot
    if bevel > 0.0:
        add_bevel(obj, bevel, 2)
    smooth_obj(obj)
    if mat:
        assign_mat(obj, mat)
    if parent:
        obj.parent = parent
    return obj


def create_capsule(name, radius=0.15, height=0.5, loc=(0, 0, 0), rot=(0, 0, 0), segs=16, mat=None, parent=None):
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=12, radius=radius)
    half_cyl = max(0.0, height * 0.5 - radius)
    for v in bm.verts:
        if v.co.z > 0.0001:
            v.co.z += half_cyl
        elif v.co.z < -0.0001:
            v.co.z -= half_cyl
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = rot
    smooth_obj(obj)
    if mat:
        assign_mat(obj, mat)
    if parent:
        obj.parent = parent
    return obj


def create_torus(name, major_r=0.5, minor_r=0.1, maj_segs=28, min_segs=12, loc=(0, 0, 0), rot=(0, 0, 0), mat=None, parent=None):
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    rings = []
    for i in range(maj_segs):
        theta = (i / maj_segs) * math.tau
        ct, st = math.cos(theta), math.sin(theta)
        ring = []
        for j in range(min_segs):
            phi = (j / min_segs) * math.tau
            r = major_r + minor_r * math.cos(phi)
            x = r * ct
            y = r * st
            z = minor_r * math.sin(phi)
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)
    for i in range(maj_segs):
        r0 = rings[i]
        r1 = rings[(i + 1) % maj_segs]
        for j in range(min_segs):
            jn = (j + 1) % min_segs
            bm.faces.new((r0[j], r1[j], r1[jn], r0[jn]))
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = rot
    smooth_obj(obj)
    if mat:
        assign_mat(obj, mat)
    if parent:
        obj.parent = parent
    return obj


def create_loft_tube(name, sections, sides=6, close_tip=True, mat=None, parent=None, map_uv_height=False):
    """
    sections: list of (center_vec3, rx, ry, twist_rad, v_height)
    Creates a smooth sculpted lofted shape with optional clean UV height mapping.
    """
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    rings = []
    for idx, (center, rx, ry, twist, vh) in enumerate(sections):
        if close_tip and idx == len(sections) - 1:
            tip_v = bm.verts.new(center)
            rings.append((tip_v, vh))
            continue
        ring = []
        for k in range(sides):
            ang = (k / sides) * math.tau + twist
            # Subtle sculpted ribbon-crescent cross-section for organic hair lock silhouette
            ca, sa = math.cos(ang), math.sin(ang)
            flute = 1.0 + 0.14 * math.cos(ang * 2.0)
            px = center.x + ca * rx * flute
            py = center.y + sa * ry * flute
            pz = center.z
            ring.append(bm.verts.new((px, py, pz)))
        rings.append((ring, vh))

    num_r = len(rings)
    for s in range(num_r - 1):
        r0, v0 = rings[s]
        r1, v1 = rings[s + 1]
        if isinstance(r1, list):
            for k in range(sides):
                kn = (k + 1) % sides
                f = bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
                if map_uv_height:
                    u0 = k / sides
                    u1 = (k + 1) / sides
                    # Blender UV v -> glTF (1 - v), so set v = 1 - height so glTF UV.y == height!
                    for loop, uv in zip(f.loops, [(u0, 1.0 - v0), (u1, 1.0 - v0), (u1, 1.0 - v1), (u0, 1.0 - v1)]):
                        loop[uv_layer].uv = uv
        else:
            for k in range(sides):
                kn = (k + 1) % sides
                f = bm.faces.new((r0[k], r0[kn], r1))
                if map_uv_height:
                    u0 = k / sides
                    u1 = (k + 1) / sides
                    for loop, uv in zip(f.loops, [(u0, 1.0 - v0), (u1, 1.0 - v0), ((u0 + u1) * 0.5, 1.0 - v1)]):
                        loop[uv_layer].uv = uv

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    smooth_obj(obj)
    if mat:
        assign_mat(obj, mat)
    if parent:
        obj.parent = parent
    return obj


def export_glb(filename):
    bpy.ops.object.select_all(action="SELECT")
    out_path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
    )
    print(f"[BLENDER] Exported {out_path}")


# =========================================================================
# 1. Sculpted Stylized Hair Lock (MultiMesh hero - 6-sided organic S-ribbon!)
# =========================================================================
def build_hair_strand():
    reset_scene()
    hair_mat = make_mat("HairLockMat", (0.12, 0.10, 0.13), roughness=0.34, metallic=0.08)
    # 6-sided contoured organic hair lock, 5 rings + pointed tip = 60 smooth tris!
    # Graceful 3D S-wave + natural twist + ribbon thickness so angel-ring light catches beautifully
    sections = [
        (Vector((0.00, 0.00, 0.00)), 0.128, 0.105, 0.00, 0.00),
        (Vector((0.03, 0.05, 0.68)), 0.124, 0.094, 0.18, 0.20),
        (Vector((0.07, 0.16, 1.42)), 0.108, 0.076, 0.42, 0.42),
        (Vector((0.02, 0.34, 2.18)), 0.082, 0.054, 0.68, 0.64),
        (Vector((-0.04, 0.56, 2.88)), 0.044, 0.030, 0.92, 0.85),
        (Vector((-0.07, 0.82, 3.45)), 0.003, 0.003, 1.10, 1.00),
    ]
    create_loft_tube("HairStrand", sections, sides=6, close_tip=True, mat=hair_mat, map_uv_height=True)
    export_glb("hair_strand.glb")


# =========================================================================
# 2. Plucked Hair Root Bulb (Chunky Pearly Root Sheath + Follicle Collar)
# =========================================================================
def build_hair_root_bulb():
    reset_scene()
    bulb_mat = make_mat("RootBulbMat", (1.0, 0.985, 0.95), roughness=0.16, clearcoat=0.6, emission=(1.0, 0.98, 0.92), emission_strength=0.18)
    collar_mat = make_mat("RootCollarMat", (0.96, 0.88, 0.82), roughness=0.28)
    # Sculpted teardrop pearly root bulb
    sections = [
        (Vector((0, 0, -0.34)), 0.02, 0.02, 0.0, 0.0),
        (Vector((0, 0, -0.26)), 0.16, 0.16, 0.0, 0.25),
        (Vector((0, 0, -0.14)), 0.20, 0.20, 0.0, 0.50),
        (Vector((0, 0, -0.02)), 0.15, 0.15, 0.0, 0.78),
        (Vector((0, 0, 0.12)), 0.10, 0.10, 0.0, 1.0),
    ]
    b = create_loft_tube("RootBulb", sections, sides=12, close_tip=False, mat=bulb_mat)
    add_subsurf(b, 1)
    create_torus("RootCollar", major_r=0.115, minor_r=0.035, maj_segs=18, min_segs=10, loc=(0, 0, 0.04), mat=collar_mat)
    export_glb("hair_root_bulb.glb")


# =========================================================================
# 3. Nintendo/Pixar Chibi Worker Avatar (player_worker.glb)
#    Faces +Y in Blender (-> -Z forward in Godot), stands on Z=0
# =========================================================================
def build_player_worker():
    reset_scene()
    # Warm sun-kissed Nintendo/Pixar matte-porcelain palette (zero chalky overexposed white!)
    skin = make_mat("Skin", (0.86, 0.61, 0.46), roughness=0.62)
    blush = make_mat("Blush", (0.88, 0.42, 0.40), roughness=0.65)
    hair_m = make_mat("ChibiHair", (0.06, 0.045, 0.04), roughness=0.52)
    denim = make_mat("DenimOveralls", (0.14, 0.34, 0.64), roughness=0.78)
    denim_dk = make_mat("DenimPocket", (0.10, 0.25, 0.50), roughness=0.82)
    shirt = make_mat("WorkShirt", (0.84, 0.79, 0.70), roughness=0.80)
    helmet = make_mat("YellowHelmet", (0.90, 0.62, 0.07), roughness=0.34, clearcoat=0.35)
    helmet_trim = make_mat("HelmetTrim", (0.76, 0.46, 0.05), roughness=0.40)
    chrome = make_mat("Chrome", (0.68, 0.72, 0.78), roughness=0.26, metallic=0.84)
    lamp_glow = make_mat("LampGlow", (1.0, 0.93, 0.72), roughness=0.14, emission=(1.0, 0.90, 0.62), emission_strength=0.9)
    brass = make_mat("Brass", (0.86, 0.64, 0.16), roughness=0.28, metallic=0.78)
    boot = make_mat("WorkBoot", (0.28, 0.16, 0.10), roughness=0.62)
    sole = make_mat("BootSole", (0.12, 0.10, 0.09), roughness=0.78)
    pack_mat = make_mat("PackCanvas", (0.62, 0.40, 0.18), roughness=0.76)
    strap_mat = make_mat("PackStrap", (0.34, 0.21, 0.11), roughness=0.72)
    eye_m = make_mat("EyeDark", (0.05, 0.06, 0.10), roughness=0.12, clearcoat=0.8)
    eye_hi = make_mat("EyeWhite", (0.94, 0.94, 0.92), roughness=0.10, emission=(0.94, 0.94, 0.92), emission_strength=0.25)
    glove = make_mat("Glove", (0.80, 0.74, 0.64), roughness=0.72)

    root = create_empty("WorkerRoot")

    # Plump pear-shaped denim torso + white shirt upper chest
    torso = create_uv_sphere("Torso", radius=0.30, loc=(0, 0, 0.62), scale=(0.98, 0.88, 1.15), mat=denim, parent=root)
    create_uv_sphere("ChestShirt", radius=0.25, loc=(0, 0.01, 0.82), scale=(1.02, 0.90, 0.72), mat=shirt, parent=root)
    # Front bib + pocket + brass overall buttons
    create_box("Bib", size=(0.30, 0.08, 0.24), loc=(0, 0.23, 0.74), bevel=0.025, mat=denim, parent=root)
    create_box("Pocket", size=(0.18, 0.04, 0.13), loc=(0, 0.265, 0.68), bevel=0.018, mat=denim_dk, parent=root)
    for sx in (-0.11, 0.11):
        create_cylinder(f"Strap_{sx}", r1=0.036, r2=0.036, depth=0.24, loc=(sx, 0.12, 0.88), rot=(0.42, 0, 0), mat=denim, parent=root)
        create_cylinder(f"Btn_{sx}", r1=0.036, r2=0.036, depth=0.03, loc=(sx, 0.275, 0.81), rot=(math.pi * 0.5, 0, 0), mat=brass, parent=root)

    # Rounded explorer backpack on back (-Y) + dynamic BagHairPile showing collected hair fill!
    pack = create_box("Backpack", size=(0.38, 0.22, 0.36), loc=(0, -0.28, 0.68), bevel=0.06, mat=pack_mat, parent=root)
    create_box("PackFlap", size=(0.39, 0.23, 0.12), loc=(0, -0.285, 0.82), bevel=0.045, mat=helmet_trim, parent=root)
    create_box("PackBuckle", size=(0.08, 0.05, 0.08), loc=(0, -0.40, 0.76), bevel=0.012, mat=brass, parent=root)
    create_cylinder("PackRoll", r1=0.065, r2=0.065, depth=0.38, loc=(0, -0.28, 0.91), rot=(0, math.pi * 0.5, 0), mat=shirt, parent=root)
    for sx in (-0.13, 0.13):
        create_box(f"PackStrap_{sx}", size=(0.05, 0.04, 0.30), loc=(sx, -0.39, 0.66), bevel=0.01, mat=strap_mat, parent=root)
    pile_piv = create_empty("BagHairPile", loc=(0, -0.28, 0.94), parent=root)
    for px, py, pz, r in [(-0.08, -0.02, 0.08, 0.13), (0.08, -0.02, 0.08, 0.13), (0.0, -0.04, 0.15, 0.15)]:
        create_uv_sphere(f"PileTuft_{px}_{pz}", radius=r, loc=(px, py, pz), scale=(1.1, 0.9, 1.2), mat=hair_m, parent=pile_piv)

    # Adorable Chibi Head
    head = create_uv_sphere("Head", radius=0.36, loc=(0, 0.01, 1.24), scale=(1.04, 0.98, 0.95), segs=26, rings=18, mat=skin, parent=root)
    # Cute little ears
    for sx in (-1, 1):
        create_uv_sphere(f"Ear_{sx}", radius=0.085, loc=(sx * 0.35, -0.02, 1.22), scale=(0.65, 0.85, 1.0), mat=skin, parent=root)
    # Cute round nose
    create_uv_sphere("Nose", radius=0.045, loc=(0, 0.36, 1.20), scale=(1.1, 0.9, 0.85), mat=skin, parent=root)
    # Shiny big cartoon eyes + specular catchlights + rosy cheeks + smile
    for sx in (-1, 1):
        create_uv_sphere(f"Eye_{sx}", radius=0.062, loc=(sx * 0.135, 0.32, 1.24), scale=(0.88, 0.65, 1.12), mat=eye_m, parent=root)
        create_uv_sphere(f"EyeHi_{sx}", radius=0.022, loc=(sx * 0.135 - 0.018, 0.36, 1.265), mat=eye_hi, parent=root)
        create_uv_sphere(f"Blush_{sx}", radius=0.065, loc=(sx * 0.21, 0.29, 1.15), scale=(1.15, 0.45, 0.72), mat=blush, parent=root)
        create_capsule(f"Brow_{sx}", radius=0.018, height=0.09, loc=(sx * 0.14, 0.33, 1.34), rot=(0, math.pi * 0.5 - sx * 0.15, 0), mat=hair_m, parent=root)
    # Peeking side hair tufts
    for sx in (-1, 1):
        create_uv_sphere(f"HairTuft_{sx}", radius=0.11, loc=(sx * 0.27, 0.08, 1.35), scale=(0.75, 1.1, 0.95), mat=hair_m, parent=root)
    create_uv_sphere("HairBack", radius=0.28, loc=(0, -0.14, 1.26), scale=(1.1, 0.85, 0.85), mat=hair_m, parent=root)

    # Sculpted Yellow Safety Helmet (High-craft dome + flared front visor + top ribs + headlamp)
    dome = create_uv_sphere("HelmetDome", radius=0.415, loc=(0, -0.01, 1.39), scale=(1.02, 1.04, 0.86), segs=28, rings=18, mat=helmet, parent=root)
    # Smooth visor brim
    brim = create_cylinder("HelmetBrim", r1=0.455, r2=0.425, depth=0.055, loc=(0, 0.02, 1.36), segs=28, bevel=0.015, mat=helmet, parent=root)
    visor = create_uv_sphere("HelmetVisor", radius=0.34, loc=(0, 0.24, 1.355), scale=(1.08, 0.72, 0.12), segs=24, rings=12, mat=helmet, parent=root)
    # Sculpted central & side reinforcement ribs on top of helmet
    create_capsule("HelmetRibCenter", radius=0.058, height=0.56, loc=(0, -0.01, 1.72), rot=(math.pi * 0.5, 0, 0), mat=helmet_trim, parent=root)
    for sx in (-0.16, 0.16):
        create_capsule(f"HelmetRib_{sx}", radius=0.032, height=0.40, loc=(sx, -0.02, 1.67), rot=(math.pi * 0.5, 0, sx * 0.4), mat=helmet_trim, parent=root)
    # Chrome-rimmed LED headlamp
    create_cylinder("LampHousing", r1=0.105, r2=0.095, depth=0.10, loc=(0, 0.41, 1.50), rot=(math.pi * 0.5 - 0.15, 0, 0), bevel=0.012, mat=chrome, parent=root)
    create_cylinder("LampLens", r1=0.082, r2=0.082, depth=0.04, loc=(0, 0.455, 1.505), rot=(math.pi * 0.5 - 0.15, 0, 0), mat=lamp_glow, parent=root)

    # Animated Limb Pivots (LegL, LegR, ArmL, ArmR)
    for name, sx in [("LegL", -0.14), ("LegR", 0.14)]:
        piv = create_empty(name, loc=(sx, 0.0, 0.36), parent=root)
        create_capsule(name + "_Pant", radius=0.105, height=0.28, loc=(0, 0, -0.11), mat=denim, parent=piv)
        # Chunky rounded work boot with rubber sole
        create_uv_sphere(name + "_Boot", radius=0.115, loc=(0, 0.05, -0.27), scale=(0.95, 1.35, 0.82), mat=boot, parent=piv)
        create_cylinder(name + "_Sole", r1=0.115, r2=0.115, depth=0.05, loc=(0, 0.05, -0.34), mat=sole, parent=piv)

    arm_l = create_empty("ArmL", loc=(-0.33, 0.02, 0.80), parent=root)
    create_capsule("ArmL_Sleeve", radius=0.09, height=0.22, loc=(-0.03, 0, -0.08), rot=(0, 0.25, 0), mat=shirt, parent=arm_l)
    create_capsule("ArmL_Fore", radius=0.072, height=0.22, loc=(-0.06, 0.04, -0.21), rot=(-0.25, 0.20, 0), mat=skin, parent=arm_l)
    create_uv_sphere("ArmL_Glove", radius=0.095, loc=(-0.08, 0.08, -0.32), scale=(1.0, 1.1, 0.95), mat=glove, parent=arm_l)

    arm_r = create_empty("ArmR", loc=(0.33, 0.02, 0.80), parent=root)
    create_capsule("ArmR_Sleeve", radius=0.09, height=0.22, loc=(0.03, 0.03, -0.07), rot=(-0.35, -0.22, 0), mat=shirt, parent=arm_r)
    create_capsule("ArmR_Fore", radius=0.072, height=0.22, loc=(0.05, 0.12, -0.17), rot=(-0.85, -0.18, 0), mat=skin, parent=arm_r)
    create_uv_sphere("ArmR_Glove", radius=0.095, loc=(0.06, 0.22, -0.23), scale=(1.0, 1.1, 0.95), mat=glove, parent=arm_r)

    export_glb("player_worker.glb")


# =========================================================================
# 4. Cute Chibi Shopkeeper NPC (shopkeeper_npc.glb)
#    Faces -Y in Blender (-> +Z in Godot, facing customer in front of booth!)
# =========================================================================
def build_shopkeeper_npc():
    reset_scene()
    skin = make_mat("ShopSkin", (0.87, 0.63, 0.49), roughness=0.60)
    blush = make_mat("ShopBlush", (0.88, 0.44, 0.42), roughness=0.64)
    apron = make_mat("ShopApron", (0.15, 0.42, 0.76), roughness=0.72)
    white = make_mat("ShopLinen", (0.88, 0.85, 0.78), roughness=0.74)
    gold = make_mat("ShopGold", (0.88, 0.66, 0.14), roughness=0.28, metallic=0.70)
    eye_m = make_mat("ShopEye", (0.06, 0.08, 0.12), roughness=0.12, clearcoat=0.8)
    eye_hi = make_mat("ShopEyeHi", (0.94, 0.94, 0.92), roughness=0.10, emission=(0.94, 0.94, 0.92), emission_strength=0.25)

    root = create_empty("ShopkeeperRoot")
    create_uv_sphere("SK_Body", radius=0.27, loc=(0, 0, 0.34), scale=(1.0, 0.88, 1.25), mat=white, parent=root)
    create_box("SK_Apron", size=(0.34, 0.12, 0.40), loc=(0, -0.20, 0.32), bevel=0.04, mat=apron, parent=root)
    create_box("SK_Badge", size=(0.10, 0.03, 0.06), loc=(0.08, -0.265, 0.42), bevel=0.01, mat=gold, parent=root)

    create_uv_sphere("SK_Head", radius=0.31, loc=(0, 0, 0.82), scale=(1.04, 0.98, 0.96), segs=24, rings=16, mat=skin, parent=root)
    for sx in (-1, 1):
        create_uv_sphere(f"SK_Eye_{sx}", radius=0.052, loc=(sx * 0.115, -0.275, 0.83), scale=(0.9, 0.65, 1.1), mat=eye_m, parent=root)
        create_uv_sphere(f"SK_EyeHi_{sx}", radius=0.019, loc=(sx * 0.115 + 0.015, -0.31, 0.85), mat=eye_hi, parent=root)
        create_uv_sphere(f"SK_Blush_{sx}", radius=0.056, loc=(sx * 0.185, -0.245, 0.76), scale=(1.15, 0.45, 0.7), mat=blush, parent=root)

    # Puffy pleated white merchant cap
    create_cylinder("SK_CapBand", r1=0.31, r2=0.32, depth=0.14, loc=(0, 0.01, 1.04), segs=24, bevel=0.02, mat=apron, parent=root)
    create_uv_sphere("SK_CapPuff", radius=0.34, loc=(0, 0.02, 1.18), scale=(1.05, 1.02, 0.65), segs=24, rings=14, mat=white, parent=root)
    for k in range(5):
        ang = (k / 5.0) * math.tau
        create_uv_sphere(f"SK_CapLobe_{k}", radius=0.16, loc=(math.cos(ang) * 0.18, 0.02 + math.sin(ang) * 0.16, 1.24), mat=white, parent=root)

    # Resting left arm
    create_capsule("SK_ArmL", radius=0.072, height=0.30, loc=(-0.31, -0.05, 0.44), rot=(0.25, -0.25, 0), mat=white, parent=root)

    # Waving right arm pivot (named WaveArm)
    wave_piv = create_empty("WaveArm", loc=(0.30, -0.05, 0.52), parent=root)
    create_capsule("SK_ArmR", radius=0.072, height=0.34, loc=(0.08, -0.02, 0.12), rot=(0.0, -0.45, 0), mat=white, parent=wave_piv)
    create_uv_sphere("SK_HandR", radius=0.082, loc=(0.16, -0.04, 0.27), mat=skin, parent=wave_piv)

    export_glb("shopkeeper_npc.glb")


# =========================================================================
# 5. Cozy Stylized Supply Shop Booth (shop_booth.glb)
#    Faces -Y in Blender (-> +Z in Godot, matching BaseShopBooth!)
# =========================================================================
def build_shop_booth():
    reset_scene()
    oak = make_mat("OakWood", (0.56, 0.38, 0.21), roughness=0.64)
    oak_dk = make_mat("OakDark", (0.38, 0.24, 0.13), roughness=0.70)
    cream = make_mat("CreamPanel", (0.89, 0.85, 0.78), roughness=0.62)
    blue = make_mat("AwningBlue", (0.15, 0.42, 0.78), roughness=0.66)
    white = make_mat("AwningWhite", (0.90, 0.88, 0.83), roughness=0.68)
    gold = make_mat("ShopBrass", (0.88, 0.66, 0.16), roughness=0.26, metallic=0.76)
    glass = make_mat("JarGlass", (0.80, 0.92, 0.96), roughness=0.10, clearcoat=0.8, alpha=0.45)
    pot_m = make_mat("Terracotta", (0.72, 0.36, 0.22), roughness=0.72)
    leaf_m = make_mat("PlantMint", (0.18, 0.58, 0.34), roughness=0.62)
    lantern_m = make_mat("WarmLantern", (1.0, 0.88, 0.58), roughness=0.24, emission=(1.0, 0.84, 0.48), emission_strength=1.1)

    root = create_empty("ShopBoothRoot")

    # Plinth & paneled wooden counter
    create_box("Plinth", size=(3.20, 1.64, 0.18), loc=(0, 0, 0.09), bevel=0.025, mat=blue, parent=root)
    create_box("CounterCore", size=(2.98, 1.44, 0.86), loc=(0, 0, 0.54), bevel=0.03, mat=cream, parent=root)

    # Decorative front wooden framing panels + brass corner plates
    for sx in (-0.95, 0.0, 0.95):
        create_box(f"FrontPanel_{sx}", size=(0.76, 0.06, 0.56), loc=(sx, -0.73, 0.55), bevel=0.018, mat=white, parent=root)
    for sx in (-1.46, 1.46):
        create_box(f"CornerTrim_{sx}", size=(0.14, 1.50, 0.88), loc=(sx, 0, 0.54), bevel=0.02, mat=oak, parent=root)
        create_box(f"BrassBracket_{sx}", size=(0.17, 0.17, 0.14), loc=(sx, -0.70, 0.92), bevel=0.015, mat=gold, parent=root)

    # Thick beveled oak countertop with front lip
    create_box("CounterTop", size=(3.28, 1.72, 0.14), loc=(0, -0.02, 1.03), bevel=0.035, mat=oak, parent=root)
    create_box("CounterEdge", size=(3.32, 0.09, 0.08), loc=(0, -0.87, 1.03), bevel=0.02, mat=oak_dk, parent=root)

    # Sturdy timber canopy posts with angled wooden corner braces
    for sx in (-1.38, 1.38):
        for sy in (0.54, -0.58):
            h = 1.62 if sy < 0 else 1.80
            z = 1.06 + h * 0.5
            create_cylinder(f"Post_{sx}_{sy}", r1=0.085, r2=0.075, depth=h, loc=(sx, sy, z), segs=16, bevel=0.01, mat=oak, parent=root)
            create_cylinder(f"PostCollar_{sx}_{sy}", r1=0.115, r2=0.115, depth=0.09, loc=(sx, sy, 1.12), mat=gold, parent=root)
        # Diagonal wooden brace
        create_box(f"Brace_{sx}", size=(0.09, 0.62, 0.09), loc=(sx, 0.0, 2.52), rot=(0.24, 0, 0), bevel=0.012, mat=oak_dk, parent=root)

    # Curved striped blue & white scalloped market awning (8 soft stripes!)
    num_s = 8
    sw = 3.44 / num_s
    for i in range(num_s):
        sx = -1.72 + (i + 0.5) * sw
        mat_s = blue if (i % 2 == 0) else white
        # Sloped roof strip with rounded bevel
        create_box(f"AwningStrip_{i}", size=(sw + 0.01, 2.08, 0.13), loc=(sx, -0.06, 2.74), rot=(-0.22, 0, 0), bevel=0.04, mat=mat_s, parent=root)
        # Draped scalloped front valances
        create_uv_sphere(f"Scallop_{i}", radius=sw * 0.52, loc=(sx, -1.04, 2.46), scale=(1.0, 0.42, 0.95), segs=16, rings=10, mat=mat_s, parent=root)

    # Wooden framed top signboard + brass mounts
    create_box("SignFrame", size=(2.68, 0.18, 0.64), loc=(0, -0.26, 3.22), bevel=0.03, mat=oak, parent=root)
    create_box("SignFace", size=(2.48, 0.10, 0.48), loc=(0, -0.32, 3.22), bevel=0.018, mat=cream, parent=root)
    for sx in (-0.95, 0.95):
        create_cylinder(f"SignPost_{sx}", r1=0.04, r2=0.04, depth=0.35, loc=(sx, -0.26, 2.86), mat=gold, parent=root)

    # Cozy hanging glowing lanterns on left & right awning corners
    for sx in (-1.42, 1.42):
        create_cylinder(f"LanternChain_{sx}", r1=0.016, r2=0.016, depth=0.22, loc=(sx, -0.88, 2.38), mat=gold, parent=root)
        create_uv_sphere(f"LanternGlass_{sx}", radius=0.13, loc=(sx, -0.88, 2.18), scale=(0.88, 0.88, 1.15), mat=lantern_m, parent=root)
        create_cylinder(f"LanternCap_{sx}", r1=0.14, r2=0.06, depth=0.09, loc=(sx, -0.88, 2.32), mat=oak_dk, parent=root)

    # Tabletop Props: Golden Hair Display Jar, Potted Succulent, Mini Crate
    create_cylinder("JarBase", r1=0.17, r2=0.15, depth=0.05, loc=(-1.05, -0.36, 1.12), mat=oak_dk, parent=root)
    create_cylinder("JarGlass", r1=0.16, r2=0.15, depth=0.34, loc=(-1.05, -0.36, 1.31), mat=glass, parent=root)
    create_cylinder("JarLid", r1=0.14, r2=0.13, depth=0.07, loc=(-1.05, -0.36, 1.50), mat=gold, parent=root)
    # Curled golden hair relic inside the jar
    create_torus("GoldRelic", major_r=0.07, minor_r=0.028, loc=(-1.05, -0.36, 1.30), rot=(0.6, 0.4, 0), mat=gold, parent=root)

    # Potted cute succulent plant on right corner
    create_cylinder("Pot", r1=0.12, r2=0.17, depth=0.24, loc=(1.10, -0.36, 1.22), bevel=0.015, mat=pot_m, parent=root)
    for k in range(5):
        ang = (k / 5.0) * math.tau
        create_uv_sphere(f"Leaf_{k}", radius=0.11, loc=(1.10 + math.cos(ang) * 0.08, -0.36 + math.sin(ang) * 0.08, 1.40), scale=(0.8, 1.2, 1.3), rot=(0.35, 0, ang), mat=leaf_m, parent=root)
    create_uv_sphere("LeafTop", radius=0.11, loc=(1.10, -0.36, 1.47), scale=(0.85, 0.85, 1.25), mat=leaf_m, parent=root)

    # Cozy supply crate beside booth (left side)
    create_box("Crate", size=(0.52, 0.48, 0.42), loc=(-1.88, -0.25, 0.21), rot=(0, 0, 0.22), bevel=0.025, mat=oak, parent=root)
    create_box("CrateBand", size=(0.54, 0.50, 0.08), loc=(-1.88, -0.25, 0.34), rot=(0, 0, 0.22), bevel=0.01, mat=oak_dk, parent=root)

    export_glb("shop_booth.glb")


# =========================================================================
# 6. Adorable Stylized Mini Flea Helper (flea_helper.glb)
#    Faces +Y in Blender (-> -Z forward in Godot)
# =========================================================================
def build_flea_helper():
    reset_scene()
    caramel = make_mat("FleaBody", (0.74, 0.32, 0.11), roughness=0.36, clearcoat=0.35)
    belly = make_mat("FleaBelly", (0.86, 0.58, 0.28), roughness=0.56)
    goggle_band = make_mat("FleaBand", (0.88, 0.66, 0.12), roughness=0.42)
    chrome = make_mat("FleaRim", (0.70, 0.74, 0.80), roughness=0.24, metallic=0.84)
    eye_w = make_mat("FleaEyeW", (0.92, 0.91, 0.88), roughness=0.16, clearcoat=0.6)
    eye_b = make_mat("FleaPupil", (0.06, 0.08, 0.12), roughness=0.10, clearcoat=0.9)
    eye_hi = make_mat("FleaHi", (0.95, 0.95, 0.95), roughness=0.08, emission=(0.95, 0.95, 0.95), emission_strength=0.35)

    root = create_empty("FleaRoot")
    # Plump segmented teardrop body
    create_uv_sphere("FleaAbdomen", radius=0.28, loc=(0, -0.06, 0.30), scale=(0.92, 1.28, 0.98), segs=22, rings=16, mat=caramel, parent=root)
    create_uv_sphere("FleaBellyMesh", radius=0.22, loc=(0, -0.02, 0.21), scale=(0.86, 1.15, 0.65), mat=belly, parent=root)
    # Cute back shell ridges
    for sy, sz in [(-0.02, 0.44), (-0.16, 0.40), (-0.28, 0.32)]:
        create_torus(f"ShellRidge_{sy}", major_r=0.22, minor_r=0.032, loc=(0, sy, sz), rot=(0.45, 0, 0), mat=goggle_band, parent=root)

    # Big cute cartoon eyes with explorer goggle rims!
    for sx in (-1, 1):
        create_torus(f"GoggleRim_{sx}", major_r=0.105, minor_r=0.022, loc=(sx * 0.125, 0.25, 0.34), rot=(math.pi * 0.5, 0, -sx * 0.18), mat=chrome, parent=root)
        create_uv_sphere(f"FleaEye_{sx}", radius=0.095, loc=(sx * 0.125, 0.24, 0.34), mat=eye_w, parent=root)
        create_uv_sphere(f"FleaPupil_{sx}", radius=0.052, loc=(sx * 0.125, 0.32, 0.34), mat=eye_b, parent=root)
        create_uv_sphere(f"FleaHi_{sx}", radius=0.022, loc=(sx * 0.125 - 0.02, 0.365, 0.365), mat=eye_hi, parent=root)
        # Cute little curved antennae
        create_capsule(f"Ant_{sx}", radius=0.020, height=0.18, loc=(sx * 0.09, 0.24, 0.52), rot=(-0.45, sx * 0.35, 0), mat=caramel, parent=root)
        create_uv_sphere(f"AntTip_{sx}", radius=0.032, loc=(sx * 0.13, 0.29, 0.60), mat=goggle_band, parent=root)

        # Springy bent hind jumping legs + tiny front paws
        create_capsule(f"HindThigh_{sx}", radius=0.055, height=0.26, loc=(sx * 0.24, -0.14, 0.24), rot=(-0.75, -sx * 0.25, 0), mat=caramel, parent=root)
        create_capsule(f"HindShin_{sx}", radius=0.038, height=0.28, loc=(sx * 0.27, -0.22, 0.12), rot=(0.55, -sx * 0.15, 0), mat=goggle_band, parent=root)
        create_capsule(f"FrontPaw_{sx}", radius=0.036, height=0.16, loc=(sx * 0.16, 0.18, 0.12), rot=(-0.35, 0, 0), mat=caramel, parent=root)

    export_glb("flea_helper.glb")


# =========================================================================
# 7. Sleek Pixar/Nintendo Orbiting Pluck Drone (drone_helper.glb)
#    Includes 4 separate Rotor_0..3 pivots for spinning!
# =========================================================================
def build_drone_helper():
    reset_scene()
    ceramic = make_mat("DroneWhite", (0.84, 0.86, 0.88), roughness=0.30, clearcoat=0.45)
    sky = make_mat("DroneBlue", (0.16, 0.46, 0.82), roughness=0.36, clearcoat=0.35)
    gold = make_mat("DroneGold", (0.88, 0.66, 0.14), roughness=0.26, metallic=0.76)
    chrome = make_mat("DroneChrome", (0.68, 0.73, 0.79), roughness=0.24, metallic=0.86)
    visor = make_mat("DroneVisor", (0.10, 0.16, 0.26), roughness=0.12, clearcoat=0.8)
    eye_glow = make_mat("DroneEyeGlow", (0.36, 0.86, 0.96), roughness=0.12, emission=(0.36, 0.86, 0.96), emission_strength=1.2)

    root = create_empty("DroneRoot")
    # Smooth rounded ceramic hull + sky-blue bumper collar
    create_uv_sphere("DroneHull", radius=0.54, loc=(0, 0, 0.04), scale=(1.0, 1.0, 0.74), segs=28, rings=18, mat=ceramic, parent=root)
    create_torus("DroneRing", major_r=0.56, minor_r=0.075, maj_segs=32, min_segs=14, loc=(0, 0, 0.0), mat=sky, parent=root)
    create_uv_sphere("DroneTopCap", radius=0.26, loc=(0, 0, 0.38), scale=(1.0, 1.0, 0.45), mat=gold, parent=root)

    # Cute smiling visor on front (+Y)
    create_uv_sphere("VisorPanel", radius=0.24, loc=(0, 0.40, 0.08), scale=(1.15, 0.55, 0.65), mat=visor, parent=root)
    for sx in (-0.09, 0.09):
        create_uv_sphere(f"VisorEye_{sx}", radius=0.042, loc=(sx, 0.52, 0.10), scale=(1.0, 0.5, 1.25), mat=eye_glow, parent=root)

    # Brass bottom extractor nozzle & focus crystal
    create_cylinder("NozzleUpper", r1=0.28, r2=0.20, depth=0.22, loc=(0, 0, -0.36), bevel=0.02, mat=chrome, parent=root)
    create_torus("NozzleRing", major_r=0.23, minor_r=0.036, loc=(0, 0, -0.46), mat=gold, parent=root)
    create_uv_sphere("NozzleLens", radius=0.15, loc=(0, 0, -0.48), scale=(1.0, 1.0, 0.55), mat=eye_glow, parent=root)

    # 4 tapered rotor arms with ducted rings + named Rotor_0..3 blades
    for k in range(4):
        ang = k * (math.pi * 0.5) + math.pi * 0.25
        ca, sa = math.cos(ang), math.sin(ang)
        create_capsule(f"Arm_{k}", radius=0.052, height=0.58, loc=(ca * 0.66, sa * 0.66, 0.08), rot=(0, math.pi * 0.5, ang), mat=ceramic, parent=root)
        create_torus(f"Shroud_{k}", major_r=0.28, minor_r=0.035, maj_segs=24, min_segs=10, loc=(ca * 0.94, sa * 0.94, 0.14), mat=sky, parent=root)
        create_cylinder(f"Hub_{k}", r1=0.06, r2=0.05, depth=0.12, loc=(ca * 0.94, sa * 0.94, 0.12), mat=chrome, parent=root)

        rotor_piv = create_empty(f"Rotor_{k}", loc=(ca * 0.94, sa * 0.94, 0.17), parent=root)
        create_box(f"BladeA_{k}", size=(0.48, 0.075, 0.022), loc=(0, 0, 0), bevel=0.008, mat=gold, parent=rotor_piv)
        create_box(f"BladeB_{k}", size=(0.075, 0.48, 0.022), loc=(0, 0, 0), bevel=0.008, mat=gold, parent=rotor_piv)

    export_glb("drone_helper.glb")


# =========================================================================
# 8. 6 High-Craft Blender FPS Tools (tool_0 .. tool_5)
#    Pointing along +Y in Blender (-> -Z forward in Godot FPS camera!)
# =========================================================================
def build_tools():
    # Tool 0: Precision Tweezers (眉镊)
    reset_scene()
    blue = make_mat("ToolBlue", (0.22, 0.56, 0.96), roughness=0.30, clearcoat=0.4)
    steel = make_mat("ToolSteel", (0.88, 0.91, 0.95), roughness=0.18, metallic=0.86)
    grip = make_mat("ToolGrip", (0.14, 0.40, 0.78), roughness=0.55)
    root = create_empty("TweezersRoot")
    create_box("Handle", size=(0.062, 0.17, 0.036), loc=(0, -0.10, 0), bevel=0.014, mat=blue, parent=root)
    for gy in (-0.14, -0.10, -0.06):
        create_torus(f"Grip_{gy}", major_r=0.030, minor_r=0.006, loc=(0, gy, 0), rot=(math.pi * 0.5, 0, 0), mat=grip, parent=root)
    for name, sx, ang in [("ProngL", -0.024, -0.07), ("ProngR", 0.024, 0.07)]:
        piv = create_empty(name, loc=(sx, -0.02, 0), parent=root)
        sections = [
            (Vector((0.0, 0.00, 0.0)), 0.011, 0.014, 0, 0),
            (Vector((sx * 0.45, 0.16, 0.0)), 0.009, 0.012, 0, 0.5),
            (Vector((sx * 0.10, 0.34, -0.012)), 0.005, 0.008, 0, 1.0),
        ]
        # Build tapered beveled prong bar
        p = create_box(name + "_Bar", size=(0.014, 0.35, 0.022), loc=(sx * 0.4, 0.16, 0), rot=(0, 0, ang), bevel=0.005, mat=steel, parent=piv)
        create_box(name + "_Tip", size=(0.010, 0.05, 0.020), loc=(sx * 0.12, 0.34, -0.006), rot=(-0.18, 0, -ang * 1.4), bevel=0.003, mat=steel, parent=piv)
    export_glb("tool_0_tweezers.glb")

    # Tool 1: Wide Hair Clamp (宽头夹)
    reset_scene()
    teal = make_mat("ClampTeal", (0.12, 0.70, 0.62), roughness=0.30, clearcoat=0.4)
    steel = make_mat("ClampSteel", (0.88, 0.91, 0.95), roughness=0.18, metallic=0.86)
    brass = make_mat("ClampBolt", (0.96, 0.76, 0.22), roughness=0.22, metallic=0.80)
    root = create_empty("ClampRoot")
    create_box("Body", size=(0.12, 0.24, 0.068), loc=(0, -0.04, 0), bevel=0.022, mat=teal, parent=root)
    create_cylinder("PivotBolt", r1=0.032, r2=0.032, depth=0.14, loc=(0, 0.07, 0), rot=(0, math.pi * 0.5, 0), mat=brass, parent=root)
    for sz in (-0.038, 0.038):
        create_box(f"Jaw_{sz}", size=(0.20, 0.16, 0.022), loc=(0, 0.16, sz), bevel=0.007, mat=steel, parent=root)
        for tx in (-0.07, -0.035, 0.0, 0.035, 0.07):
            create_box(f"Tooth_{sz}_{tx}", size=(0.018, 0.024, 0.014), loc=(tx, 0.23, sz * 0.72), bevel=0.003, mat=steel, parent=root)
    export_glb("tool_1_clamp.glb")

    # Tool 2: Super Tape Roller (强力胶带)
    reset_scene()
    white = make_mat("TapeWhite", (0.98, 0.99, 1.0), roughness=0.28, clearcoat=0.4)
    amber = make_mat("TapeAmber", (1.0, 0.76, 0.14), roughness=0.16, clearcoat=0.9)
    steel = make_mat("TapeSteel", (0.84, 0.88, 0.93), roughness=0.20, metallic=0.85)
    root = create_empty("TapeRoot")
    create_capsule("Grip", radius=0.038, height=0.24, loc=(0, -0.08, -0.05), rot=(1.25, 0, 0), mat=white, parent=root)
    for sx in (-0.135, 0.135):
        create_capsule(f"Fork_{sx}", radius=0.014, height=0.18, loc=(sx * 0.75, 0.06, 0.0), rot=(1.57, 0, sx * 2.2), mat=steel, parent=root)
    create_cylinder("RollOuter", r1=0.090, r2=0.090, depth=0.25, loc=(0, 0.15, 0.01), rot=(0, math.pi * 0.5, 0), bevel=0.014, mat=amber, parent=root)
    create_cylinder("RollCore", r1=0.048, r2=0.048, depth=0.27, loc=(0, 0.15, 0.01), rot=(0, math.pi * 0.5, 0), mat=white, parent=root)
    export_glb("tool_2_tape.glb")

    # Tool 3: Electric Clippers (电动推子)
    reset_scene()
    white = make_mat("ClipWhite", (0.98, 0.99, 1.0), roughness=0.22, clearcoat=0.6)
    mint = make_mat("ClipMint", (0.18, 0.76, 0.50), roughness=0.28, clearcoat=0.4)
    steel = make_mat("ClipSteel", (0.88, 0.91, 0.95), roughness=0.16, metallic=0.90)
    led = make_mat("ClipLED", (0.30, 0.96, 0.58), roughness=0.10, emission=(0.30, 0.96, 0.58), emission_strength=1.8)
    root = create_empty("ClipperRoot")
    create_capsule("Shell", radius=0.070, height=0.34, loc=(0, 0.0, 0.0), rot=(math.pi * 0.5, 0, 0), mat=white, parent=root)
    create_box("MintTop", size=(0.096, 0.21, 0.032), loc=(0, -0.01, 0.058), bevel=0.012, mat=mint, parent=root)
    create_uv_sphere("PowerLED", radius=0.014, loc=(0, 0.07, 0.075), mat=led, parent=root)
    create_box("BladeBase", size=(0.185, 0.08, 0.026), loc=(0, 0.19, -0.008), bevel=0.006, mat=steel, parent=root)
    for i in range(9):
        tx = -0.08 + i * 0.02
        create_box(f"Tooth_{i}", size=(0.010, 0.048, 0.014), loc=(tx, 0.245, -0.010), bevel=0.002, mat=steel, parent=root)
    export_glb("tool_3_clipper.glb")

    # Tool 4: Industrial Vacuum (工业吸尘器)
    reset_scene()
    coral = make_mat("VacCoral", (0.95, 0.40, 0.24), roughness=0.26, clearcoat=0.5)
    cream = make_mat("VacCream", (0.99, 0.97, 0.93), roughness=0.28, clearcoat=0.4)
    chrome = make_mat("VacChrome", (0.86, 0.90, 0.95), roughness=0.16, metallic=0.88)
    swirl = make_mat("VacSwirl", (0.68, 0.92, 1.0), roughness=0.12, emission=(0.68, 0.92, 1.0), emission_strength=1.4)
    root = create_empty("VacuumRoot")
    create_cylinder("Canister", r1=0.082, r2=0.068, depth=0.34, loc=(0, -0.02, 0), rot=(math.pi * 0.5, 0, 0), bevel=0.016, mat=coral, parent=root)
    create_torus("Band", major_r=0.078, minor_r=0.012, loc=(0, 0.06, 0), rot=(math.pi * 0.5, 0, 0), mat=chrome, parent=root)
    create_cylinder("Nozzle", r1=0.072, r2=0.138, depth=0.18, loc=(0, 0.23, 0), rot=(math.pi * 0.5, 0, 0), bevel=0.012, mat=cream, parent=root)
    create_torus("NozzleRim", major_r=0.138, minor_r=0.014, loc=(0, 0.32, 0), rot=(math.pi * 0.5, 0, 0), mat=chrome, parent=root)
    swirl_piv = create_empty("SwirlRing", loc=(0, 0.36, 0), parent=root)
    create_torus("SwirlTorus", major_r=0.105, minor_r=0.016, loc=(0, 0, 0), rot=(math.pi * 0.5, 0, 0), mat=swirl, parent=swirl_piv)
    export_glb("tool_4_vacuum.glb")

    # Tool 5: Black Hole Laser Depilator (黑洞激光脱毛仪 - sunny Nintendo/Portal clean!)
    reset_scene()
    pearl = make_mat("LaserPearl", (0.99, 0.99, 1.0), roughness=0.16, clearcoat=0.9)
    gold = make_mat("LaserGold", (1.0, 0.78, 0.18), roughness=0.18, metallic=0.80, emission=(1.0, 0.80, 0.22), emission_strength=0.35)
    crystal = make_mat("LaserCrystal", (0.58, 0.36, 0.98), roughness=0.10, clearcoat=1.0, emission=(0.68, 0.46, 1.0), emission_strength=1.6)
    root = create_empty("LaserRoot")
    create_capsule("Hull", radius=0.084, height=0.34, loc=(0, -0.02, 0), rot=(math.pi * 0.5, 0, 0), mat=pearl, parent=root)
    create_cylinder("EmitterBarrel", r1=0.068, r2=0.048, depth=0.14, loc=(0, 0.16, 0), rot=(math.pi * 0.5, 0, 0), bevel=0.010, mat=pearl, parent=root)
    ring_piv = create_empty("GoldRing", loc=(0, 0.20, 0), parent=root)
    create_torus("GimbalA", major_r=0.115, minor_r=0.015, loc=(0, 0, 0), rot=(math.pi * 0.5, 0, 0), mat=gold, parent=ring_piv)
    create_torus("GimbalB", major_r=0.095, minor_r=0.011, loc=(0, 0.03, 0), rot=(math.pi * 0.5, 0.45, 0), mat=gold, parent=ring_piv)
    create_uv_sphere("CoreOrb", radius=0.064, loc=(0, 0.26, 0), mat=crystal, parent=root)
    export_glb("tool_5_laser.glb")


# =========================================================================
# 9. Sculpted Sleeping Giant Nose & Ear (giant_nose.glb, giant_ear.glb)
# =========================================================================
def build_giant_face_parts():
    # Sculpted rounded stylized nose (grows out along +Z in Blender -> +Y surface normal in Godot)
    reset_scene()
    skin = make_mat("GiantSkin", (0.91, 0.70, 0.56), roughness=0.64)
    root = create_empty("NoseRoot")
    # Smooth bridge + plump button nose tip + soft nostrils
    create_uv_sphere("NoseTip", radius=1.0, loc=(0, 0.15, 0.55), scale=(1.15, 1.05, 0.85), segs=28, rings=18, mat=skin, parent=root)
    create_capsule("NoseBridge", radius=0.58, height=2.2, loc=(0, -0.65, 0.35), rot=(1.32, 0, 0), segs=22, mat=skin, parent=root)
    for sx in (-0.82, 0.82):
        create_uv_sphere(f"NostrilWing_{sx}", radius=0.52, loc=(sx, 0.38, 0.25), scale=(0.95, 0.85, 0.75), mat=skin, parent=root)
    export_glb("giant_nose.glb")

    # Sculpted stylized ear with outer helix + warm rosy inner concha
    reset_scene()
    skin = make_mat("GiantEarSkin", (0.91, 0.70, 0.56), roughness=0.64)
    inner = make_mat("GiantEarInner", (0.86, 0.56, 0.49), roughness=0.68)
    root = create_empty("EarRoot")
    create_uv_sphere("EarBase", radius=1.0, loc=(0, 0, 0.2), scale=(1.05, 1.38, 0.42), segs=26, rings=16, mat=skin, parent=root)
    create_torus("EarHelix", major_r=0.92, minor_r=0.22, maj_segs=28, min_segs=14, loc=(0, 0.05, 0.32), rot=(0, 0, 0), mat=skin, parent=root)
    create_uv_sphere("EarConcha", radius=0.68, loc=(0, 0.05, 0.34), scale=(0.92, 1.18, 0.28), segs=22, rings=14, mat=inner, parent=root)
    export_glb("giant_ear.glb")


# =========================================================================
# 10. Cozy Mint-Cream Hair Recycling Station (recycle_station.glb)
#     Faces -Y in Blender (-> +Z in Godot, matching BaseShopBooth!)
#     Includes named spinning ChuteFan pivot inside brass hopper mouth!
# =========================================================================
def build_recycle_station():
    reset_scene()
    mint = make_mat("RecycleMint", (0.14, 0.66, 0.48), roughness=0.40, clearcoat=0.35)
    mint_dk = make_mat("RecycleMintDk", (0.09, 0.46, 0.34), roughness=0.50)
    cream = make_mat("RecycleCream", (0.93, 0.90, 0.84), roughness=0.48)
    oak = make_mat("RecycleOak", (0.56, 0.38, 0.21), roughness=0.64)
    brass = make_mat("RecycleBrass", (0.90, 0.68, 0.16), roughness=0.24, metallic=0.80)
    chrome = make_mat("RecycleChrome", (0.74, 0.78, 0.84), roughness=0.22, metallic=0.86)
    glow_m = make_mat("RecycleGlow", (0.45, 0.96, 0.72), roughness=0.14, emission=(0.40, 0.94, 0.68), emission_strength=1.15)
    coin_m = make_mat("RecycleCoin", (1.0, 0.80, 0.18), roughness=0.18, metallic=0.78, emission=(1.0, 0.80, 0.20), emission_strength=0.45)

    root = create_empty("RecycleStationRoot")

    # Sturdy oak & mint base plinth
    create_box("RecPlinth", size=(2.20, 1.80, 0.20), loc=(0, 0, 0.10), bevel=0.03, mat=oak, parent=root)
    create_box("RecPlinthTrim", size=(2.02, 1.62, 0.12), loc=(0, 0, 0.24), bevel=0.02, mat=mint_dk, parent=root)

    # Rounded cream-mint main recycler body cylinder + side braces
    create_cylinder("RecBody", r1=0.76, r2=0.70, depth=1.22, loc=(0, 0.05, 0.88), segs=28, bevel=0.04, mat=cream, parent=root)
    create_torus("RecBandLow", major_r=0.74, minor_r=0.055, maj_segs=32, min_segs=12, loc=(0, 0.05, 0.48), mat=mint, parent=root)
    create_torus("RecBandMid", major_r=0.72, minor_r=0.055, maj_segs=32, min_segs=12, loc=(0, 0.05, 1.24), mat=mint, parent=root)

    # Wide flared brass & mint intake funnel hopper on top
    create_cylinder("HopperNeck", r1=0.58, r2=0.92, depth=0.52, loc=(0, 0.05, 1.72), segs=28, bevel=0.03, mat=mint, parent=root)
    create_torus("HopperRim", major_r=0.92, minor_r=0.075, maj_segs=32, min_segs=14, loc=(0, 0.05, 1.98), mat=brass, parent=root)
    create_cylinder("HopperCoreGlow", r1=0.56, r2=0.56, depth=0.08, loc=(0, 0.05, 1.54), segs=24, mat=glow_m, parent=root)

    # Spinning intake fan inside hopper (named ChuteFan)
    fan_piv = create_empty("ChuteFan", loc=(0, 0.05, 1.64), parent=root)
    create_cylinder("FanHub", r1=0.14, r2=0.11, depth=0.12, loc=(0, 0, 0), mat=brass, parent=fan_piv)
    for k in range(4):
        ang = k * (math.pi * 0.5)
        create_box(f"FanBlade_{k}", size=(0.56, 0.14, 0.03), loc=(math.cos(ang) * 0.28, math.sin(ang) * 0.28, 0.0), rot=(0.28, 0, ang), bevel=0.008, mat=chrome, parent=fan_piv)

    # Front coin dispenser slot + glowing status window (-Y faces player!)
    create_box("FrontConsole", size=(0.74, 0.26, 0.72), loc=(0, -0.66, 0.84), bevel=0.03, mat=mint, parent=root)
    create_box("MeterScreen", size=(0.52, 0.06, 0.24), loc=(0, -0.78, 1.00), bevel=0.015, mat=glow_m, parent=root)
    create_box("CoinTray", size=(0.48, 0.24, 0.16), loc=(0, -0.82, 0.58), bevel=0.02, mat=chrome, parent=root)
    for cx, cy in [(-0.10, -0.86), (0.02, -0.84), (0.11, -0.87)]:
        create_cylinder(f"TrayCoin_{cx}", r1=0.068, r2=0.068, depth=0.026, loc=(cx, cy, 0.67), rot=(0.15, 0.1, 0), mat=coin_m, parent=root)

    # Side coin-chute pipe + decorative collection barrel
    create_cylinder("SidePipe", r1=0.11, r2=0.11, depth=0.68, loc=(0.82, -0.05, 0.85), rot=(0, 0.35, 0), mat=chrome, parent=root)
    create_uv_sphere("PipeJoint", radius=0.14, loc=(0.72, -0.05, 1.14), mat=brass, parent=root)
    create_cylinder("CoinBarrel", r1=0.28, r2=0.31, depth=0.56, loc=(0.94, -0.10, 0.48), segs=18, bevel=0.02, mat=oak, parent=root)
    create_cylinder("BarrelCoins", r1=0.25, r2=0.22, depth=0.10, loc=(0.94, -0.10, 0.78), segs=18, mat=coin_m, parent=root)

    export_glb("recycle_station.glb")


# =========================================================================
# 11. Tactile Dropped Hair Bundle (hair_drop.glb)
#     Curled raven-black tuft + pearly root bulb + warm champagne highlight tie
# =========================================================================
def build_hair_drop():
    reset_scene()
    black_hi = make_mat("DropHairBlack", (0.045, 0.042, 0.058), roughness=0.22, clearcoat=0.65)
    root_pearl = make_mat("DropRootPearl", (0.98, 0.95, 0.88), roughness=0.18, emission=(0.98, 0.94, 0.84), emission_strength=0.45)
    tie_glow = make_mat("DropChampagneGlow", (1.0, 0.91, 0.62), roughness=0.20, emission=(1.0, 0.90, 0.56), emission_strength=0.85)

    root = create_empty("HairDropRoot")
    # 3 gracefully arched hair strands bound together in a cute collectible bundle
    for idx, (ox, oy, rot_z, lean) in enumerate([
        (0.0, 0.0, 0.0, 0.22),
        (-0.07, 0.04, 2.1, 0.34),
        (0.07, 0.03, -2.1, 0.32),
    ]):
        sections = [
            (Vector((ox, oy, 0.04)), 0.048, 0.045, 0.0, 0.0),
            (Vector((ox + math.sin(rot_z) * 0.06, oy + lean * 0.25, 0.24)), 0.055, 0.050, 0.0, 0.35),
            (Vector((ox + math.sin(rot_z) * 0.14, oy + lean * 0.62, 0.48)), 0.042, 0.038, 0.0, 0.70),
            (Vector((ox + math.sin(rot_z) * 0.22, oy + lean * 0.95, 0.66)), 0.012, 0.012, 0.0, 1.0),
        ]
        create_loft_tube(f"DropStrand_{idx}", sections, sides=6, mat=black_hi, parent=root)

    # Chunky pearly hair root bulb at bottom + warm champagne highlight tie collar
    create_uv_sphere("DropBulb", radius=0.095, loc=(0, 0, 0.09), scale=(1.05, 1.05, 1.25), segs=14, rings=10, mat=root_pearl, parent=root)
    create_torus("DropTie", major_r=0.105, minor_r=0.026, maj_segs=20, min_segs=10, loc=(0, 0.05, 0.22), rot=(0.25, 0, 0), mat=tie_glow, parent=root)

    export_glb("hair_drop.glb")


# =========================================================================
# 12. Hair-Forest Treasure Chest (treasure_chest.glb)
#     Warm mahogany planks + beveled gold straps + hinged ChestLid pivot!
#     Faces -Y in Blender (-> +Z in Godot)
# =========================================================================
def build_treasure_chest():
    reset_scene()
    wood = make_mat("ChestWood", (0.50, 0.28, 0.14), roughness=0.58)
    wood_dk = make_mat("ChestWoodDk", (0.34, 0.18, 0.09), roughness=0.64)
    gold = make_mat("ChestGold", (0.96, 0.74, 0.16), roughness=0.22, metallic=0.84)
    gem_glow = make_mat("ChestGemGlow", (1.0, 0.90, 0.42), roughness=0.14, emission=(1.0, 0.86, 0.30), emission_strength=1.45)
    loot_gold = make_mat("ChestLootGold", (1.0, 0.82, 0.22), roughness=0.18, metallic=0.78, emission=(1.0, 0.78, 0.18), emission_strength=0.65)

    root = create_empty("TreasureChestRoot")

    # Lower chest body + dark base trim + corner gold straps
    create_box("ChestBasePlinth", size=(1.32, 0.92, 0.12), loc=(0, 0, 0.06), bevel=0.02, mat=wood_dk, parent=root)
    create_box("ChestBody", size=(1.22, 0.84, 0.56), loc=(0, 0, 0.38), bevel=0.025, mat=wood, parent=root)
    for sx in (-0.54, 0.54):
        create_box(f"BodyStrap_{sx}", size=(0.14, 0.88, 0.58), loc=(sx, 0, 0.38), bevel=0.015, mat=gold, parent=root)
    create_box("BodyBelt", size=(1.26, 0.88, 0.10), loc=(0, 0, 0.62), bevel=0.015, mat=gold, parent=root)

    # Front ornate lockplate + glowing amber keyhole jewel (-Y faces player)
    create_box("LockPlate", size=(0.24, 0.08, 0.26), loc=(0, -0.44, 0.58), bevel=0.02, mat=gold, parent=root)
    create_uv_sphere("LockGem", radius=0.065, loc=(0, -0.48, 0.60), scale=(1.0, 0.65, 1.15), mat=gem_glow, parent=root)

    # Glowing gold coin mound nestled inside the chest (revealed when ChestLid flips open!)
    create_uv_sphere("ChestLootGlow", radius=0.46, loc=(0, 0, 0.56), scale=(1.15, 0.76, 0.48), segs=18, rings=12, mat=loot_gold, parent=root)
    for cx, cy, cz in [(-0.28, -0.10, 0.72), (0.0, 0.04, 0.76), (0.26, -0.06, 0.73), (-0.12, 0.14, 0.74), (0.15, 0.12, 0.72)]:
        create_cylinder(f"LootCoin_{cx}_{cy}", r1=0.09, r2=0.09, depth=0.03, loc=(cx, cy, cz), rot=(0.22, -0.18, 0.4), mat=gem_glow, parent=root)

    # Hinged curved dome lid pivoted cleanly at back top edge (+Y = +0.42 in Blender -> -Z in Godot)
    lid_piv = create_empty("ChestLid", loc=(0, 0.42, 0.66), parent=root)
    # In Godot, rotating ChestLid around X by -1.85 rad swings the front (+Z) UP and BACK!
    create_cylinder("LidDome", r1=0.42, r2=0.42, depth=1.22, loc=(0, -0.42, 0.0), rot=(0, math.pi * 0.5, 0), segs=22, bevel=0.02, mat=wood, parent=lid_piv)
    create_box("LidRim", size=(1.26, 0.88, 0.10), loc=(0, -0.42, 0.02), bevel=0.015, mat=gold, parent=lid_piv)
    for sx in (-0.54, 0.0, 0.54):
        w = 0.10 if sx == 0.0 else 0.14
        create_cylinder(f"LidBand_{sx}", r1=0.445, r2=0.445, depth=w, loc=(sx, -0.42, 0.0), rot=(0, math.pi * 0.5, 0), segs=22, mat=gold, parent=lid_piv)
    create_box("LidLatch", size=(0.16, 0.09, 0.14), loc=(0, -0.86, 0.02), bevel=0.015, mat=gold, parent=lid_piv)

    export_glb("treasure_chest.glb")


if __name__ == "__main__":
    build_hair_strand()
    build_hair_root_bulb()
    build_player_worker()
    build_shopkeeper_npc()
    build_shop_booth()
    build_flea_helper()
    build_drone_helper()
    build_tools()
    build_giant_face_parts()
    build_recycle_station()
    build_hair_drop()
    build_treasure_chest()
    print("[BLENDER] ALL 18 STYLIZED ASSETS EXPORTED SUCCESSFULLY!")

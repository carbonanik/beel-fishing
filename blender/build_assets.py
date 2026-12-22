#!/usr/bin/env python3
"""Build all 3D assets for Beel Fishing in Blender 5.3 and export individual GLBs."""
import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

TEX_DIR = "/home/carbonanik/code/game/fishing/blender/assets/textures"
GLB_DIR = "/home/carbonanik/code/game/fishing/godot/assets/models"
os.makedirs(GLB_DIR, exist_ok=True)


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_smooth(obj, smooth=True):
    if obj.type != "MESH" or not obj.data.polygons:
        return
    obj.data.polygons.foreach_set("use_smooth", [smooth] * len(obj.data.polygons))
    obj.data.update()


def make_collection(name):
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def link_to_collection(obj, col):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    col.objects.link(obj)


def make_mat_color(name, color, roughness=0.65, metallic=0.0, spec=0.4, emission=None, emission_strength=0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = spec
    if emission is not None:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def make_mat_tex(name, tex_filename, roughness=0.72, metallic=0.0, spec=0.35, alpha_clip=False):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex_path = os.path.join(TEX_DIR, tex_filename)
    img = bpy.data.images.load(tex_path, check_existing=True)
    img.pack()
    tex_node = nt.nodes.new("ShaderNodeTexImage")
    tex_node.image = img
    tex_node.location = (-360, 260)
    nt.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
    if alpha_clip:
        nt.links.new(tex_node.outputs["Alpha"], bsdf.inputs["Alpha"])
        mat.blend_method = "CLIP" if hasattr(mat, "blend_method") else "OPAQUE"
        mat.use_backface_culling = False
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = spec
    return mat


def assign_mat(obj, mat):
    obj.data.materials.clear()
    obj.data.materials.append(mat)


def make_mesh_obj(name, bm, mat=None, col=None, smooth=True):
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    if col:
        col.objects.link(obj)
    else:
        bpy.context.scene.collection.objects.link(obj)
    if mat:
        assign_mat(obj, mat)
    set_smooth(obj, smooth)
    return obj


def auto_box_uv(bm, scale=1.0):
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                loop[uv_layer].uv = (co.x * scale, co.y * scale)
            elif ax >= ay:
                loop[uv_layer].uv = (co.y * scale, co.z * scale)
            else:
                loop[uv_layer].uv = (co.x * scale, co.z * scale)


def join_objects(objs, name, col=None):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    res = bpy.context.view_layer.objects.active
    res.name = name
    if col:
        link_to_collection(res, col)
    return res


def export_collection_glb(col_name, filename, export_animations=False):
    col = bpy.data.collections.get(col_name)
    if not col:
        return
    bpy.ops.object.select_all(action="DESELECT")
    for obj in col.all_objects:
        obj.select_set(True)
    out_path = os.path.join(GLB_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        use_selection=True,
        export_format="GLB",
        export_yup=True,
        export_apply=False,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_animations=export_animations,
        export_skins=True,
    )
    print(f"Exported {out_path}")


# ---------------------------------------------------------------------------
# 1. NOUKA (Bangladeshi Wooden Dingi Boat)
# ---------------------------------------------------------------------------
def build_nouka():
    col = make_collection("Asset_Nouka")
    mat_hull = make_mat_tex("NoukaHullDark", "wood_hull_dark.png", roughness=0.78, spec=0.25)
    mat_inner = make_mat_tex("NoukaWoodInner", "wood_inner.png", roughness=0.76, spec=0.22)
    mat_trim = make_mat_color("NoukaTrim", (0.20, 0.14, 0.095), roughness=0.80)
    mat_rope = make_mat_color("HempRope", (0.62, 0.50, 0.34), roughness=0.92, spec=0.1)

    length = 5.2
    half_len = length * 0.5
    max_beam = 0.72  # half width = 0.72 -> full width 1.44m

    def hull_profile(t_norm, s_norm):
        """
        t_norm in [-1, 1] along length (-1 stern, +1 bow)
        s_norm in [-1, 1] across section (-1 port gunwale, 0 keel, +1 starboard gunwale)
        Returns (x, y, z) on outer hull surface.
        Waterline sits around z = 0.0.
        """
        y = t_norm * half_len
        # Classic pointed double-ended Bangladeshi dingi silhouette
        width_env = max(0.0, (1.0 - abs(t_norm) ** 2.15)) ** 0.80
        # Slight upward rocker curving stern and bow cleanly out of the water
        keel_z = -0.20 + 0.58 * (abs(t_norm) ** 2.35)
        sheer_z = 0.28 + 0.36 * (abs(t_norm) ** 2.10)
        # Cross section: flat bottom rounding up to gently flared sides
        sa = abs(s_norm)
        x_frac = (sa ** 0.76) * (0.86 + 0.14 * (sa ** 2))
        z_frac = sa ** 2.15
        x = math.copysign(x_frac * max_beam * width_env, s_norm)
        z = keel_z + (sheer_z - keel_z) * z_frac
        return Vector((x, y, z))

    # Build thick planked hull (outer + inner + top gunwale rim)
    nu = 36  # length segments
    nv = 14  # cross-section segments
    thickness = 0.045

    bm_out = bmesh.new()
    uv_out = bm_out.loops.layers.uv.verify()
    grid_out = []
    grid_in = []

    for i in range(nu + 1):
        t = -1.0 + 2.0 * (i / nu)
        row_o = []
        row_i = []
        for j in range(nv + 1):
            s = -1.0 + 2.0 * (j / nv)
            p = hull_profile(t, s)
            v_o = bm_out.verts.new(p)
            row_o.append(v_o)
            # Inward offset along approximate normal
            eps = 0.015
            ps = hull_profile(t, min(1.0, max(-1.0, s + eps))) - hull_profile(t, min(1.0, max(-1.0, s - eps)))
            pt = hull_profile(min(1.0, max(-1.0, t + eps)), s) - hull_profile(min(1.0, max(-1.0, t - eps)), s)
            n = ps.cross(pt)
            if n.length > 1e-6:
                n.normalize()
                if n.z < 0 and abs(s) < 0.75:
                    n = -n
            else:
                n = Vector((0, 0, 1))
            # Keep bow/stern pinched nicely
            pinch = min(1.0, (1.0 - abs(t)) * 4.5)
            p_in = p + n * (thickness * (0.25 + 0.75 * pinch))
            # Clamp x sign not to flip
            if abs(p.x) > 0.005 and p_in.x * p.x < 0:
                p_in.x = 0.0
            v_i = bm_out.verts.new(p_in)
            row_i.append(v_i)
        grid_out.append(row_o)
        grid_in.append(row_i)

    # Create outer & inner faces (mat 0 = outer dark hull, mat 1 = inner lighter planks)
    for i in range(nu):
        for j in range(nv):
            u0, u1 = (i / nu) * 2.2, ((i + 1) / nu) * 2.2
            v0, v1 = j / nv, (j + 1) / nv
            fo = bm_out.faces.new([grid_out[i][j], grid_out[i + 1][j], grid_out[i + 1][j + 1], grid_out[i][j + 1]])
            fo.material_index = 0
            for lp, uv in zip(fo.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                lp[uv_out].uv = uv
            fi = bm_out.faces.new([grid_in[i][j], grid_in[i][j + 1], grid_in[i + 1][j + 1], grid_in[i + 1][j]])
            fi.material_index = 1
            for lp, uv in zip(fi.loops, [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]):
                lp[uv_out].uv = uv

    # Connect gunwale rim edges along port (j=0) and starboard (j=nv)
    for i in range(nu):
        f_p = bm_out.faces.new([grid_out[i][0], grid_in[i][0], grid_in[i + 1][0], grid_out[i + 1][0]])
        f_p.material_index = 2
        f_s = bm_out.faces.new([grid_out[i][nv], grid_out[i + 1][nv], grid_in[i + 1][nv], grid_in[i][nv]])
        f_s.material_index = 2

    # Ensure outer normals point outward cleanly
    bmesh.ops.recalc_face_normals(bm_out, faces=bm_out.faces)
    hull_obj = make_mesh_obj("Nouka_Hull", bm_out, col=col, smooth=True)
    hull_obj.data.materials.append(mat_hull)
    hull_obj.data.materials.append(mat_inner)
    hull_obj.data.materials.append(mat_trim)

    # Raised wooden gunwale trim rails (port & starboard)
    parts = [hull_obj]
    for side in (-1.0, 1.0):
        curve_data = bpy.data.curves.new(f"Gunwale_{side}", "CURVE")
        curve_data.dimensions = "3D"
        curve_data.bevel_depth = 0.032
        curve_data.bevel_resolution = 2
        sp = curve_data.splines.new("POLY")
        n_pts = 29
        sp.points.add(n_pts - 1)
        for idx in range(n_pts):
            t = -0.99 + 1.98 * (idx / (n_pts - 1))
            p = hull_profile(t, side)
            sp.points[idx].co = (p.x, p.y, p.z + 0.018, 1.0)
        obj_g = bpy.data.objects.new(f"Gunwale_{side}", curve_data)
        col.objects.link(obj_g)
        bpy.ops.object.select_all(action="DESELECT")
        obj_g.select_set(True)
        bpy.context.view_layer.objects.active = obj_g
        bpy.ops.object.convert(target="MESH")
        assign_mat(obj_g, mat_trim)
        set_smooth(obj_g, True)
        parts.append(obj_g)

    # Bow and stern nose caps (pointed sculpted upturned wooden tips like ref 2)
    for end_sign in (-1.0, 1.0):
        bm_tip = bmesh.new()
        bmesh.ops.create_cube(bm_tip, size=1.0)
        for v in bm_tip.verts:
            tip_t = (v.co.y + 0.5)
            v.co.x *= 0.095 * (1.0 - 0.35 * tip_t)
            v.co.y = end_sign * (half_len - 0.08 + tip_t * 0.22)
            v.co.z = 0.56 + tip_t * 0.14 + v.co.z * 0.09
        auto_box_uv(bm_tip, scale=1.5)
        parts.append(make_mesh_obj(f"Nouka_Tip_{int(end_sign)}", bm_tip, mat_trim, col, smooth=False))

    # Interior curved wooden ribs (gura)
    for t_rib in [-0.70, -0.50, -0.30, -0.10, 0.10, 0.30, 0.50, 0.70]:
        bm_rib = bmesh.new()
        pts_l = []
        n_s = 12
        for j in range(n_s + 1):
            s = -0.92 + 1.84 * (j / n_s)
            p = hull_profile(t_rib, s)
            p.x *= 0.91
            p.z += 0.042
            pts_l.append(p)
        hw = 0.028
        hh = 0.042
        rings = []
        for p in pts_l:
            v0 = bm_rib.verts.new((p.x, p.y - hw, p.z))
            v1 = bm_rib.verts.new((p.x, p.y + hw, p.z))
            v2 = bm_rib.verts.new((p.x * 0.96, p.y + hw, p.z + hh))
            v3 = bm_rib.verts.new((p.x * 0.96, p.y - hw, p.z + hh))
            rings.append((v0, v1, v2, v3))
        for k in range(len(rings) - 1):
            a, b = rings[k], rings[k + 1]
            for c0, c1 in [(0, 1), (1, 2), (2, 3), (3, 0)]:
                bm_rib.faces.new([a[c0], a[c1], b[c1], b[c0]])
        bmesh.ops.recalc_face_normals(bm_rib, faces=bm_rib.faces)
        auto_box_uv(bm_rib, scale=1.4)
        parts.append(make_mesh_obj(f"Nouka_Rib_{t_rib:.2f}", bm_rib, mat_trim, col, smooth=False))

    # Flat removable floorboards (chhali)
    for plank_i in range(-2, 3):
        bm_f = bmesh.new()
        px = plank_i * 0.145
        p_len = 2.95 - abs(plank_i) * 0.42
        bmesh.ops.create_cube(bm_f, size=1.0)
        bmesh.ops.scale(bm_f, vec=(0.132, p_len, 0.032), verts=bm_f.verts)
        bmesh.ops.translate(bm_f, vec=(px, 0.0, -0.09), verts=bm_f.verts)
        auto_box_uv(bm_f, scale=0.8)
        parts.append(make_mesh_obj(f"Nouka_Floor_{plank_i}", bm_f, mat_inner, col, smooth=False))

    # 3 Crosswise bench seats (gali) + small fore/aft deck platforms
    for t_seat, depth in [(-0.56, 0.34), (-0.12, 0.24), (0.30, 0.26)]:
        bm_s = bmesh.new()
        p_edge = hull_profile(t_seat, 0.85)
        w_seat = abs(p_edge.x) * 1.92
        z_seat = p_edge.z - 0.02
        bmesh.ops.create_cube(bm_s, size=1.0)
        bmesh.ops.scale(bm_s, vec=(w_seat, depth, 0.038), verts=bm_s.verts)
        bmesh.ops.translate(bm_s, vec=(0.0, t_seat * half_len, z_seat), verts=bm_s.verts)
        auto_box_uv(bm_s, scale=1.0)
        parts.append(make_mesh_obj(f"Nouka_Seat_{t_seat:.2f}", bm_s, mat_inner, col, smooth=False))

    # Fore triangular platform where fisherman stands / steps
    for end_s in (-1.0, 1.0):
        bm_d = bmesh.new()
        t0, t1 = (0.58 * end_s, 0.86 * end_s)
        if t0 > t1:
            t0, t1 = t1, t0
        p0l, p0r = hull_profile(t0, -0.82), hull_profile(t0, 0.82)
        p1l, p1r = hull_profile(t1, -0.82), hull_profile(t1, 0.82)
        z0 = p0l.z - 0.03
        z1 = p1l.z - 0.04
        vs_top = [
            bm_d.verts.new((p0l.x, p0l.y, z0)),
            bm_d.verts.new((p0r.x, p0r.y, z0)),
            bm_d.verts.new((p1r.x, p1r.y, z1)),
            bm_d.verts.new((p1l.x, p1l.y, z1)),
        ]
        vs_bot = [bm_d.verts.new((v.co.x, v.co.y, v.co.z - 0.035)) for v in vs_top]
        bm_d.faces.new(vs_top)
        bm_d.faces.new(list(reversed(vs_bot)))
        for k in range(4):
            nk = (k + 1) % 4
            bm_d.faces.new([vs_top[k], vs_bot[k], vs_bot[nk], vs_top[nk]])
        bmesh.ops.recalc_face_normals(bm_d, faces=bm_d.faces)
        auto_box_uv(bm_d, scale=1.0)
        parts.append(make_mesh_obj(f"Nouka_Deck_{int(end_s)}", bm_d, mat_inner, col, smooth=False))

    # Coiled mooring rope draped at the bow
    rope_curve = bpy.data.curves.new("MooringRope", "CURVE")
    rope_curve.dimensions = "3D"
    rope_curve.bevel_depth = 0.017
    rope_curve.bevel_resolution = 3
    sp = rope_curve.splines.new("POLY")
    rope_pts = []
    for k in range(28):
        ang = k * 0.65
        rad = 0.06 + 0.008 * k
        rope_pts.append((0.12 + math.cos(ang) * rad, 1.98 + math.sin(ang) * rad * 0.72, 0.36 + (k * 0.0015)))
    # Hanging loop down the bow side
    for k in range(12):
        u = k / 11.0
        rope_pts.append((
            0.22 + math.sin(u * math.pi) * 0.14,
            2.12 + u * 0.25,
            0.40 - math.sin(u * math.pi) * 0.28,
        ))
    sp.points.add(len(rope_pts) - 1)
    for idx, pt in enumerate(rope_pts):
        sp.points[idx].co = (*pt, 1.0)
    rope_obj = bpy.data.objects.new("Nouka_Rope", rope_curve)
    col.objects.link(rope_obj)
    bpy.ops.object.select_all(action="DESELECT")
    rope_obj.select_set(True)
    bpy.context.view_layer.objects.active = rope_obj
    bpy.ops.object.convert(target="MESH")
    assign_mat(rope_obj, mat_rope)
    set_smooth(rope_obj, True)
    parts.append(rope_obj)

    join_objects(parts, "Nouka", col)
    export_collection_glb("Asset_Nouka", "nouka.glb")
    return col


# ---------------------------------------------------------------------------
# 2. FISHERMAN CHARACTER (Rigged Bangladeshi Youth in Plaid Lungi)
# ---------------------------------------------------------------------------
def build_fisherman():
    col = make_collection("Asset_Fisherman")
    mat_skin = make_mat_color("SkinBrown", (0.58, 0.30, 0.17), roughness=0.58, spec=0.35)
    mat_hair = make_mat_color("HairDark", (0.055, 0.036, 0.025), roughness=0.72, spec=0.25)
    mat_lungi = make_mat_tex("LungiPlaid", "lungi_plaid.png", roughness=0.88, spec=0.12)
    mat_eye_w = make_mat_color("EyeWhite", (0.94, 0.92, 0.89), roughness=0.2)
    mat_eye_p = make_mat_color("EyePupil", (0.05, 0.04, 0.03), roughness=0.1)

    def add_loft_tube(bm, sections, mat_idx=0, cap_start=True, cap_end=True, uv_layer=None):
        """sections: list of (center Vector, rx, ry, rot_x_deg)."""
        n_seg = 14
        rings = []
        for s_idx, (ctr, rx, ry) in enumerate(sections):
            ring = []
            for j in range(n_seg):
                a = (j / n_seg) * math.tau
                v = bm.verts.new((ctr.x + math.cos(a) * rx, ctr.y + math.sin(a) * ry, ctr.z))
                ring.append(v)
            rings.append(ring)
        faces = []
        for i in range(len(rings) - 1):
            r0, r1 = rings[i], rings[i + 1]
            v0 = i / max(1, len(rings) - 1)
            v1 = (i + 1) / max(1, len(rings) - 1)
            for j in range(n_seg):
                nj = (j + 1) % n_seg
                f = bm.faces.new([r0[j], r0[nj], r1[nj], r1[j]])
                f.material_index = mat_idx
                faces.append(f)
                if uv_layer is not None:
                    u0, u1 = j / n_seg, (j + 1) / n_seg
                    for lp, uv in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                        lp[uv_layer].uv = uv
        if cap_start:
            f = bm.faces.new(list(reversed(rings[0])))
            f.material_index = mat_idx
            faces.append(f)
        if cap_end:
            f = bm.faces.new(rings[-1])
            f.material_index = mat_idx
            faces.append(f)
        return faces

    def add_limb(bm, p0, p1, r0, r1, mat_idx=0, n_mid=2, segs=12):
        rings = []
        axis = (p1 - p0).normalized()
        up = Vector((0, 0, 1)) if abs(axis.z) < 0.9 else Vector((0, 1, 0))
        u_dir = axis.cross(up).normalized()
        v_dir = axis.cross(u_dir).normalized()
        for i in range(n_mid + 2):
            t = i / (n_mid + 1)
            ctr = p0.lerp(p1, t)
            # Subtle muscular bulge mid-limb
            bulge = 1.0 + 0.14 * math.sin(t * math.pi)
            r = (r0 + (r1 - r0) * t) * bulge
            ring = []
            for j in range(segs):
                a = (j / segs) * math.tau
                ring.append(bm.verts.new(ctr + u_dir * (math.cos(a) * r) + v_dir * (math.sin(a) * r)))
            rings.append(ring)
        for i in range(len(rings) - 1):
            r_a, r_b = rings[i], rings[i + 1]
            for j in range(segs):
                nj = (j + 1) % segs
                f = bm.faces.new([r_a[j], r_a[nj], r_b[nj], r_b[j]])
                f.material_index = mat_idx
        f0 = bm.faces.new(list(reversed(rings[0])))
        f0.material_index = mat_idx
        f1 = bm.faces.new(rings[-1])
        f1.material_index = mat_idx

    # --- Build Armature first ---
    arm_data = bpy.data.armatures.new("Fisherman_Armature")
    arm_obj = bpy.data.objects.new("Fisherman_Rig", arm_data)
    col.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    def make_bone(name, head, tail, parent=None):
        b = eb.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        if parent:
            b.parent = eb[parent]
        return b

    make_bone("Root", (0, 0, 0), (0, 0, 0.25))
    make_bone("Hips", (0, 0, 0.90), (0, 0, 1.04), "Root")
    make_bone("Spine", (0, 0, 1.04), (0, 0, 1.24), "Hips")
    make_bone("Chest", (0, 0, 1.24), (0, 0, 1.44), "Spine")
    make_bone("Neck", (0, 0, 1.44), (0, 0, 1.53), "Chest")
    make_bone("Head", (0, 0, 1.53), (0, 0, 1.76), "Neck")

    for side, sx in [("L", -1.0), ("R", 1.0)]:
        make_bone(f"UpperArm.{side}", (sx * 0.20, 0.0, 1.40), (sx * 0.44, 0.0, 1.32), "Chest")
        make_bone(f"Forearm.{side}", (sx * 0.44, 0.0, 1.32), (sx * 0.68, 0.05, 1.26), f"UpperArm.{side}")
        make_bone(f"Hand.{side}", (sx * 0.68, 0.05, 1.26), (sx * 0.78, 0.07, 1.24), f"Forearm.{side}")

        make_bone(f"Thigh.{side}", (sx * 0.115, 0.0, 0.88), (sx * 0.135, 0.01, 0.48), "Hips")
        make_bone(f"Shin.{side}", (sx * 0.135, 0.01, 0.48), (sx * 0.145, -0.01, 0.08), f"Thigh.{side}")
        make_bone(f"Foot.{side}", (sx * 0.145, -0.01, 0.08), (sx * 0.145, 0.19, 0.02), f"Shin.{side}")

    bpy.ops.object.mode_set(mode="OBJECT")

    # --- Build Body Mesh (Separate clean sub-meshes per bone or single weighted mesh) ---
    # We'll create a clean body mesh with material indices:
    # 0=skin, 1=lungi, 2=hair, 3=eye_white, 4=eye_pupil
    def make_part_obj(name, bm, mat, group_name):
        obj = make_mesh_obj(name, bm, mat, col, smooth=True)
        vg = obj.vertex_groups.new(name=group_name)
        vg.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
        return obj

    body_parts = []

    # Torso (weighted smoothly across Hips, Spine, Chest)
    bm_torso = bmesh.new()
    torso_sections = [
        (Vector((0, 0.0, 0.88)), 0.145, 0.108),  # hips
        (Vector((0, 0.0, 0.99)), 0.138, 0.102),  # waist
        (Vector((0, 0.01, 1.12)), 0.150, 0.108), # lower ribs
        (Vector((0, 0.01, 1.26)), 0.175, 0.118), # mid chest
        (Vector((0, 0.0, 1.38)), 0.205, 0.116),  # broad shoulders
        (Vector((0, 0.0, 1.445)), 0.125, 0.092), # trapezius
        (Vector((0, 0.0, 1.50)), 0.068, 0.066),  # neck base
        (Vector((0, 0.01, 1.555)), 0.062, 0.062),# neck top
    ]
    add_loft_tube(bm_torso, torso_sections, mat_idx=0)
    torso_obj = make_mesh_obj("Fisherman_Torso", bm_torso, mat_skin, col, smooth=True)
    for bname in ("Hips", "Spine", "Chest", "Neck"):
        torso_obj.vertex_groups.new(name=bname)
    for v in torso_obj.data.vertices:
        z = v.co.z
        if z < 1.02:
            torso_obj.vertex_groups["Hips"].add([v.index], 1.0, "REPLACE")
        elif z < 1.21:
            t = (z - 1.02) / 0.19
            torso_obj.vertex_groups["Hips"].add([v.index], 1.0 - t, "REPLACE")
            torso_obj.vertex_groups["Spine"].add([v.index], t, "REPLACE")
        elif z < 1.42:
            t = (z - 1.21) / 0.21
            torso_obj.vertex_groups["Spine"].add([v.index], 1.0 - t, "REPLACE")
            torso_obj.vertex_groups["Chest"].add([v.index], t, "REPLACE")
        elif z < 1.48:
            t = (z - 1.42) / 0.06
            torso_obj.vertex_groups["Chest"].add([v.index], 1.0 - t, "REPLACE")
            torso_obj.vertex_groups["Neck"].add([v.index], t, "REPLACE")
        else:
            torso_obj.vertex_groups["Neck"].add([v.index], 1.0, "REPLACE")
    body_parts.append(torso_obj)

    # Head + Ears + Nose
    bm_head = bmesh.new()
    bmesh.ops.create_uvsphere(bm_head, u_segments=20, v_segments=16, radius=1.0)
    for v in bm_head.verts:
        # Humanoid cranium & tapered jawline facing +Y
        x, y, z = v.co.x, v.co.y, v.co.z
        rx = 0.092 * (0.86 + 0.14 * max(0.0, z))
        ry = 0.106
        rz = 0.122
        jaw = 1.0 - 0.16 * max(0.0, -z) if y > 0 else 1.0 - 0.24 * max(0.0, -z)
        v.co = Vector((x * rx * jaw, y * ry + 0.012, z * rz + 1.648))
    # Nose bridge
    bm_nose = bmesh.new()
    bmesh.ops.create_cone(bm_nose, cap_ends=True, segments=8, radius1=0.019, radius2=0.010, depth=0.045)
    bmesh.ops.rotate(bm_nose, matrix=Matrix.Rotation(math.radians(-68), 3, "X"), verts=bm_nose.verts)
    bmesh.ops.translate(bm_nose, vec=(0.0, 0.118, 1.638), verts=bm_nose.verts)
    for f in bm_nose.faces:
        vs = [bm_head.verts.new(v.co) for v in f.verts]
        bm_head.faces.new(vs)
    bm_nose.free()
    # Ears
    for sx in (-1.0, 1.0):
        bm_e = bmesh.new()
        bmesh.ops.create_uvsphere(bm_e, u_segments=10, v_segments=8, radius=1.0)
        bmesh.ops.scale(bm_e, vec=(0.014, 0.022, 0.032), verts=bm_e.verts)
        bmesh.ops.translate(bm_e, vec=(sx * 0.092, 0.004, 1.642), verts=bm_e.verts)
        for f in bm_e.faces:
            vs = [bm_head.verts.new(v.co) for v in f.verts]
            bm_head.faces.new(vs)
        bm_e.free()
    body_parts.append(make_part_obj("Fisherman_Head", bm_head, mat_skin, "Head"))

    # Eyes
    for sx in (-1.0, 1.0):
        bm_ew = bmesh.new()
        bmesh.ops.create_uvsphere(bm_ew, u_segments=10, v_segments=8, radius=0.015)
        bmesh.ops.translate(bm_ew, vec=(sx * 0.034, 0.098, 1.658), verts=bm_ew.verts)
        body_parts.append(make_part_obj(f"Fisherman_EyeW_{int(sx)}", bm_ew, mat_eye_w, "Head"))

        bm_ep = bmesh.new()
        bmesh.ops.create_uvsphere(bm_ep, u_segments=8, v_segments=8, radius=0.0085)
        bmesh.ops.translate(bm_ep, vec=(sx * 0.034, 0.110, 1.658), verts=bm_ep.verts)
        body_parts.append(make_part_obj(f"Fisherman_EyeP_{int(sx)}", bm_ep, mat_eye_p, "Head"))

    # Short tousled dark hair (matching image 1's warm village-youth silhouette)
    bm_hair = bmesh.new()
    bmesh.ops.create_uvsphere(bm_hair, u_segments=18, v_segments=12, radius=1.0)
    for v in bm_hair.verts:
        x, y, z = v.co.x, v.co.y, v.co.z
        # Trim lower front face area
        if y > 0.25 and z < 0.26:
            z = 0.26
        # Keep back/sides slightly fuller
        bump = 1.0 + 0.07 * math.sin(x * 9.0 + y * 7.0) * max(0.0, z + 0.2)
        v.co = Vector((x * 0.100 * bump, y * 0.114 * bump + 0.004, z * 0.118 * bump + 1.678))
    # Add short bangs / messy hair tufts
    tufts = [
        (0.0, 0.088, 1.725, 0.035, 0.055, 0.028, 32),
        (-0.045, 0.078, 1.720, 0.032, 0.050, 0.026, 28),
        (0.048, 0.076, 1.722, 0.030, 0.048, 0.026, 26),
        (0.0, -0.102, 1.665, 0.048, 0.032, 0.065, -20),
        (-0.052, -0.088, 1.652, 0.038, 0.032, 0.058, -18),
        (0.052, -0.088, 1.652, 0.038, 0.032, 0.058, -18),
    ]
    for tx, ty, tz, sx, sy, sz, rx_deg in tufts:
        bt = bmesh.new()
        bmesh.ops.create_cone(bt, cap_ends=True, segments=8, radius1=1.0, radius2=0.18, depth=2.0)
        bmesh.ops.scale(bt, vec=(sx, sy, sz), verts=bt.verts)
        bmesh.ops.rotate(bt, matrix=Matrix.Rotation(math.radians(rx_deg), 3, "X"), verts=bt.verts)
        bmesh.ops.translate(bt, vec=(tx, ty, tz), verts=bt.verts)
        for f in bt.faces:
            bm_hair.faces.new([bm_hair.verts.new(v.co) for v in f.verts])
        bt.free()
    body_parts.append(make_part_obj("Fisherman_Hair", bm_hair, mat_hair, "Head"))

    # Traditional Folded Plaid Lungi (wider pleated wrap skirt with crisp UV plaid & waist knot)
    bm_lungi = bmesh.new()
    uv_l = bm_lungi.loops.layers.uv.new("UVMap")
    n_seg_l = 36
    lungi_levels = [
        (0.955, 0.162, 0.126, 0.000),  # rolled waist rim
        (0.915, 0.178, 0.138, 0.004),
        (0.820, 0.206, 0.158, 0.009),  # hip flare
        (0.690, 0.236, 0.178, 0.015),  # wide mid skirt (covers thighs cleanly!)
        (0.550, 0.258, 0.194, 0.020),  # lower hem (just above knees)
        (0.505, 0.264, 0.198, 0.022),  # bottom hem lip
    ]
    rings = []
    for li, (z, rx, ry, fold_amp) in enumerate(lungi_levels):
        ring = []
        for j in range(n_seg_l):
            a = (j / n_seg_l) * math.tau
            pleat = fold_amp * (math.sin(a * 7.0 + 0.3) * 0.65 + math.sin(a * 13.0) * 0.35)
            wrap = 0.016 * max(0.0, math.cos(a - 0.55)) * (1.0 - li * 0.08)
            r_x = rx + pleat + wrap
            r_y = ry + pleat * 0.8 + wrap
            ring.append(bm_lungi.verts.new((math.cos(a) * r_x, math.sin(a) * r_y, z)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        v0 = 0.12 + (i / (len(rings) - 1)) * 0.72
        v1 = 0.12 + ((i + 1) / (len(rings) - 1)) * 0.72
        for j in range(n_seg_l):
            nj = (j + 1) % n_seg_l
            f = bm_lungi.faces.new([rings[i][j], rings[i][nj], rings[i + 1][nj], rings[i + 1][j]])
            u0 = (j / n_seg_l) * 2.0
            u1 = ((j + 1) / n_seg_l) * 2.0
            for lp, uv in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                lp[uv_l].uv = uv
    # Waist knot on right-front side
    bm_knot = bmesh.new()
    bmesh.ops.create_uvsphere(bm_knot, u_segments=10, v_segments=8, radius=1.0)
    bmesh.ops.scale(bm_knot, vec=(0.052, 0.044, 0.040), verts=bm_knot.verts)
    bmesh.ops.translate(bm_knot, vec=(0.095, 0.120, 0.942), verts=bm_knot.verts)
    for f in bm_knot.faces:
        nf = bm_lungi.faces.new([bm_lungi.verts.new(v.co) for v in f.verts])
        for lp in nf.loops:
            lp[uv_l].uv = (lp.vert.co.x * 3.5 + 0.5, lp.vert.co.z * 3.5)
    bm_knot.free()
    bmesh.ops.recalc_face_normals(bm_lungi, faces=bm_lungi.faces)
    lungi_obj = make_mesh_obj("Fisherman_Lungi", bm_lungi, mat_lungi, col, smooth=True)
    # Soft skirt weighting across Hips + Thigh.L/R so stance never clips through!
    for bn in ("Hips", "Thigh.L", "Thigh.R"):
        lungi_obj.vertex_groups.new(name=bn)
    for v in lungi_obj.data.vertices:
        t_low = max(0.0, min(1.0, (0.86 - v.co.z) / 0.36))
        if t_low < 0.05:
            lungi_obj.vertex_groups["Hips"].add([v.index], 1.0, "REPLACE")
        else:
            side_t = max(0.0, min(1.0, (v.co.x + 0.08) / 0.16))
            lungi_obj.vertex_groups["Hips"].add([v.index], 1.0 - t_low * 0.72, "REPLACE")
            if side_t < 0.5:
                lungi_obj.vertex_groups["Thigh.L"].add([v.index], t_low * 0.72 * (1.0 - side_t), "REPLACE")
            else:
                lungi_obj.vertex_groups["Thigh.R"].add([v.index], t_low * 0.72 * side_t, "REPLACE")
    body_parts.append(lungi_obj)

    # Arms & Hands (tucked slightly deeper into torso with soft shoulder blend so no gaps!)
    for side, sx in [("L", -1.0), ("R", 1.0)]:
        bm_ua = bmesh.new()
        add_limb(bm_ua, Vector((sx * 0.155, 0.0, 1.385)), Vector((sx * 0.44, 0.0, 1.32)), 0.062, 0.048, n_mid=4)
        ua_obj = make_mesh_obj(f"Fisherman_UpperArm_{side}", bm_ua, mat_skin, col, smooth=True)
        ua_obj.vertex_groups.new(name=f"UpperArm.{side}")
        ua_obj.vertex_groups.new(name="Chest")
        for v in ua_obj.data.vertices:
            d = abs(v.co.x)
            if d < 0.22:
                blend = max(0.0, min(1.0, (d - 0.15) / 0.07))
                ua_obj.vertex_groups["Chest"].add([v.index], 1.0 - blend, "REPLACE")
                ua_obj.vertex_groups[f"UpperArm.{side}"].add([v.index], blend, "REPLACE")
            else:
                ua_obj.vertex_groups[f"UpperArm.{side}"].add([v.index], 1.0, "REPLACE")
        body_parts.append(ua_obj)

        bm_fa = bmesh.new()
        add_limb(bm_fa, Vector((sx * 0.425, 0.0, 1.32)), Vector((sx * 0.68, 0.05, 1.26)), 0.047, 0.034, n_mid=3)
        fa_obj = make_mesh_obj(f"Fisherman_Forearm_{side}", bm_fa, mat_skin, col, smooth=True)
        fa_obj.vertex_groups.new(name=f"Forearm.{side}")
        fa_obj.vertex_groups.new(name=f"UpperArm.{side}")
        for v in fa_obj.data.vertices:
            d = abs(v.co.x)
            if d < 0.46:
                t = max(0.0, min(1.0, (d - 0.42) / 0.04))
                fa_obj.vertex_groups[f"UpperArm.{side}"].add([v.index], 1.0 - t, "REPLACE")
                fa_obj.vertex_groups[f"Forearm.{side}"].add([v.index], t, "REPLACE")
            else:
                fa_obj.vertex_groups[f"Forearm.{side}"].add([v.index], 1.0, "REPLACE")
        body_parts.append(fa_obj)

        bm_ha = bmesh.new()
        bmesh.ops.create_cube(bm_ha, size=1.0)
        bmesh.ops.subdivide_edges(bm_ha, edges=bm_ha.edges, cuts=1, use_grid_fill=True)
        bmesh.ops.scale(bm_ha, vec=(0.095, 0.068, 0.036), verts=bm_ha.verts)
        bmesh.ops.translate(bm_ha, vec=(sx * 0.725, 0.06, 1.25), verts=bm_ha.verts)
        body_parts.append(make_part_obj(f"Fisherman_Hand_{side}", bm_ha, mat_skin, f"Hand.{side}"))

    # Legs & Bare Feet
    for side, sx in [("L", -1.0), ("R", 1.0)]:
        bm_th = bmesh.new()
        add_limb(bm_th, Vector((sx * 0.115, 0.0, 0.78)), Vector((sx * 0.135, 0.01, 0.48)), 0.072, 0.055, n_mid=3)
        body_parts.append(make_part_obj(f"Fisherman_Thigh_{side}", bm_th, mat_skin, f"Thigh.{side}"))

        bm_sh = bmesh.new()
        add_limb(bm_sh, Vector((sx * 0.135, 0.01, 0.48)), Vector((sx * 0.145, -0.01, 0.075)), 0.054, 0.036, n_mid=3)
        body_parts.append(make_part_obj(f"Fisherman_Shin_{side}", bm_sh, mat_skin, f"Shin.{side}"))

        bm_ft = bmesh.new()
        bmesh.ops.create_cube(bm_ft, size=1.0)
        bmesh.ops.subdivide_edges(bm_ft, edges=bm_ft.edges, cuts=1, use_grid_fill=True)
        for v in bm_ft.verts:
            # Flat sole, rounded toes forward (+Y)
            v.co.x *= 0.082 * (1.0 + 0.18 * max(0.0, v.co.y))
            v.co.y *= 0.23
            v.co.z = 0.0 if v.co.z < 0 else (0.072 * (1.0 - 0.55 * max(0.0, v.co.y)))
            v.co.x += sx * 0.145
            v.co.y += 0.072
        body_parts.append(make_part_obj(f"Fisherman_Foot_{side}", bm_ft, mat_skin, f"Foot.{side}"))

    # Join all body parts into one skinned mesh & ensure Lungi cylindrical plaid UVs are crisp!
    body_obj = join_objects(body_parts, "Fisherman_Body", col)
    # Explicitly re-apply clean cylindrical UV mapping on Lungi polygons after join
    mesh = body_obj.data
    uv_layer = mesh.uv_layers.active or mesh.uv_layers.new(name="UVMap")
    uv_layer.name = "UVMap"
    lungi_idx = [i for i, m in enumerate(mesh.materials) if "Lungi" in m.name][0]
    for p in mesh.polygons:
        if p.material_index == lungi_idx:
            for li in p.loop_indices:
                vco = mesh.vertices[mesh.loops[li].vertex_index].co
                ang = math.atan2(vco.y, vco.x)
                u = ((ang + math.pi) / math.tau) * 2.0
                v_c = 0.10 + ((vco.z - 0.50) / 0.46) * 0.78
                uv_layer.data[li].uv = (u, v_c)
    body_obj.parent = arm_obj
    mod = body_obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj

    export_collection_glb("Asset_Fisherman", "fisherman.glb", export_animations=False)
    return col


# ---------------------------------------------------------------------------
# 3. TOOLS: Koch, Teta, Boitha, Logi, Khalui
# ---------------------------------------------------------------------------
def build_tools():
    mat_bamboo = make_mat_tex("BambooMat", "bamboo.png", roughness=0.58, spec=0.35)
    mat_wood = make_mat_tex("PaddleWood", "wood_inner.png", roughness=0.68, spec=0.25)
    mat_rope = make_mat_color("ToolRope", (0.58, 0.45, 0.29), roughness=0.92, spec=0.1)
    mat_iron = make_mat_color("ForgedIron", (0.20, 0.22, 0.25), roughness=0.38, metallic=0.88, spec=0.6)
    mat_khalui = make_mat_tex("KhaluiWeave", "khalui_weave.png", roughness=0.86, spec=0.12)
    mat_dark_in = make_mat_color("KhaluiInterior", (0.14, 0.09, 0.05), roughness=0.95)

    def make_cyl(name, r1, r2, depth, loc, rot=(0, 0, 0), segs=12, mat=None, col=None):
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r1, radius2=r2, depth=depth)
        bmesh.ops.rotate(bm, matrix=Euler(rot).to_matrix(), verts=bm.verts)
        bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
        auto_box_uv(bm, scale=0.8)
        return make_mesh_obj(name, bm, mat, col, smooth=True)

    # --- KOCH (Multi-prong fanned split-bamboo fishing spear with iron spikes) ---
    # Oriented along +Y (grip at y=0, spear tips at y=+2.45)
    col_k = make_collection("Asset_Koch")
    parts_k = []
    parts_k.append(make_cyl("Koch_Shaft", 0.020, 0.018, 2.0, (0, 0.90, 0), (math.radians(-90), 0, 0), 12, mat_bamboo, col_k))
    # Rope lashing wraps around prong bundle
    for k in range(5):
        parts_k.append(make_cyl(f"Koch_Wrap_{k}", 0.036 + k * 0.002, 0.036 + k * 0.002, 0.026,
                                (0, 1.84 + k * 0.028, 0), (math.radians(-90), 0, 0), 14, mat_rope, col_k))
    # 9 fanned split-bamboo prongs in a gentle cone + sharp dark iron spike tips
    prong_angles = [
        (0.0, 0.0),
        (0.11, 0.0), (-0.11, 0.0), (0.0, 0.11), (0.0, -0.11),
        (0.08, 0.08), (-0.08, 0.08), (0.08, -0.08), (-0.08, -0.08),
    ]
    for i, (ax, az) in enumerate(prong_angles):
        p_len = 0.56
        # Direction from base (0, 1.85, 0) fanning outward toward +Y
        dir_v = Vector((math.sin(ax), math.cos(ax) * math.cos(az), math.sin(az))).normalized()
        mid = Vector((0, 1.86, 0)) + dir_v * (p_len * 0.5)
        tip_mid = Vector((0, 1.86, 0)) + dir_v * (p_len + 0.065)
        quat = Vector((0, 0, 1)).rotation_difference(dir_v)
        # Bamboo prong
        bm_p = bmesh.new()
        bmesh.ops.create_cone(bm_p, cap_ends=True, segments=6, radius1=0.0085, radius2=0.005, depth=p_len)
        bmesh.ops.rotate(bm_p, matrix=quat.to_matrix(), verts=bm_p.verts)
        bmesh.ops.translate(bm_p, vec=mid, verts=bm_p.verts)
        parts_k.append(make_mesh_obj(f"Koch_Prong_{i}", bm_p, mat_bamboo, col_k, smooth=False))
        # Iron spike tip
        bm_s = bmesh.new()
        bmesh.ops.create_cone(bm_s, cap_ends=True, segments=6, radius1=0.0075, radius2=0.001, depth=0.14)
        bmesh.ops.rotate(bm_s, matrix=quat.to_matrix(), verts=bm_s.verts)
        bmesh.ops.translate(bm_s, vec=tip_mid, verts=bm_s.verts)
        parts_k.append(make_mesh_obj(f"Koch_Spike_{i}", bm_s, mat_iron, col_k, smooth=False))
    join_objects(parts_k, "Koch", col_k)
    export_collection_glb("Asset_Koch", "koch.glb")

    # --- TETA (3-Pronged Forged Iron Barbed Trident on Bamboo Shaft) ---
    col_t = make_collection("Asset_Teta")
    parts_t = []
    parts_t.append(make_cyl("Teta_Shaft", 0.022, 0.020, 2.05, (0, 0.90, 0), (math.radians(-90), 0, 0), 12, mat_bamboo, col_t))
    # Coiled lashing + socket
    for k in range(4):
        parts_t.append(make_cyl(f"Teta_Wrap_{k}", 0.032, 0.032, 0.026,
                                (0, 1.88 + k * 0.028, 0), (math.radians(-90), 0, 0), 12, mat_rope, col_t))
    parts_t.append(make_cyl("Teta_Socket", 0.024, 0.017, 0.14, (0, 2.04, 0), (math.radians(-90), 0, 0), 10, mat_iron, col_t))
    # Crossbar & 3 barbed prongs
    parts_t.append(make_cyl("Teta_Bar", 0.012, 0.012, 0.22, (0, 2.11, 0), (0, math.radians(90), 0), 8, mat_iron, col_t))
    for px, p_len, s_ang in [(0.0, 0.34, 0.0), (-0.105, 0.28, -0.08), (0.105, 0.28, 0.08)]:
        bm_pr = bmesh.new()
        bmesh.ops.create_cone(bm_pr, cap_ends=True, segments=8, radius1=0.011, radius2=0.002, depth=p_len)
        bmesh.ops.rotate(bm_pr, matrix=Euler((math.radians(-90), 0, s_ang)).to_matrix(), verts=bm_pr.verts)
        bmesh.ops.translate(bm_pr, vec=(px, 2.11 + p_len * 0.5, 0), verts=bm_pr.verts)
        parts_t.append(make_mesh_obj(f"Teta_Prong_{px:.2f}", bm_pr, mat_iron, col_t, smooth=False))
        # Barbs flaring backward from near tip
        for b_sign in (-1.0, 1.0):
            bm_b = bmesh.new()
            bmesh.ops.create_cone(bm_b, cap_ends=True, segments=5, radius1=0.007, radius2=0.001, depth=0.075)
            bmesh.ops.rotate(bm_b, matrix=Euler((math.radians(90), 0, b_sign * 0.52)).to_matrix(), verts=bm_b.verts)
            bmesh.ops.translate(bm_b, vec=(px + b_sign * 0.022, 2.11 + p_len - 0.072, 0), verts=bm_b.verts)
            parts_t.append(make_mesh_obj(f"Teta_Barb_{px:.2f}_{b_sign}", bm_b, mat_iron, col_t, smooth=False))
    join_objects(parts_t, "Teta", col_t)
    export_collection_glb("Asset_Teta", "teta.glb")

    # --- BOITHA (Wooden Paddle) ---
    col_b = make_collection("Asset_Boitha")
    parts_b = []
    parts_b.append(make_cyl("Boitha_Shaft", 0.020, 0.022, 1.38, (0, 0, 0.0), (0, 0, 0), 10, mat_wood, col_b))
    # T-grip handle at top
    parts_b.append(make_cyl("Boitha_Grip", 0.021, 0.021, 0.16, (0, 0, 0.70), (0, math.radians(90), 0), 10, mat_wood, col_b))
    # Sculpted rounded teardrop blade at bottom
    bm_bl = bmesh.new()
    bmesh.ops.create_uvsphere(bm_bl, u_segments=14, v_segments=12, radius=1.0)
    for v in bm_bl.verts:
        x, y, z = v.co.x, v.co.y, v.co.z
        w_taper = 0.115 * (0.72 + 0.36 * max(0.0, -z))
        v.co = Vector((x * w_taper, y * 0.018, z * 0.29 - 0.86))
    auto_box_uv(bm_bl, scale=1.5)
    parts_b.append(make_mesh_obj("Boitha_Blade", bm_bl, mat_wood, col_b, smooth=True))
    join_objects(parts_b, "Boitha", col_b)
    export_collection_glb("Asset_Boitha", "boitha.glb")

    # --- LOGI (Long Bamboo Punting Pole) ---
    col_l = make_collection("Asset_Logi")
    logi = make_cyl("Logi", 0.026, 0.020, 4.2, (0, 0, 0), (math.radians(-90), 0, 0), 12, mat_bamboo, col_l)
    export_collection_glb("Asset_Logi", "logi.glb")

    # --- KHALUI (Woven Bamboo Fish Basket) ---
    col_kh = make_collection("Asset_Khalui")
    bm_kh = bmesh.new()
    uv_kh = bm_kh.loops.layers.uv.verify()
    profile = [
        (0.00, 0.000), (0.00, 0.145), (0.03, 0.172), (0.11, 0.205),
        (0.20, 0.202), (0.29, 0.165), (0.36, 0.118), (0.41, 0.115),
        (0.47, 0.142), (0.48, 0.130), (0.42, 0.102), (0.33, 0.108), (0.05, 0.135)
    ]
    segs = 24
    rings = []
    for z, r in profile:
        if r == 0.0:
            rings.append([bm_kh.verts.new((0, 0, z))])
        else:
            ring = []
            for j in range(segs):
                a = (j / segs) * math.tau
                # Slight square-rounded traditional khalui base bulge
                sq = 1.0 + 0.09 * math.cos(4.0 * a) * max(0.0, 1.0 - z * 4.2)
                ring.append(bm_kh.verts.new((math.cos(a) * r * sq, math.sin(a) * r * sq, z)))
            rings.append(ring)
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        is_inner = i >= 9
        for j in range(segs):
            nj = (j + 1) % segs
            if len(r0) == 1:
                f = bm_kh.faces.new([r0[0], r1[nj], r1[j]])
            else:
                f = bm_kh.faces.new([r0[j], r0[nj], r1[nj], r1[j]])
            f.material_index = 1 if is_inner else 0
            u0, u1 = (j / segs) * 2.0, ((j + 1) / segs) * 2.0
            v0, v1 = (i / len(rings)) * 2.0, ((i + 1) / len(rings)) * 2.0
            for lp in f.loops:
                lp[uv_kh].uv = (u0 if lp.vert in (r0[j] if len(r0) > 1 else r0[0], r1[j]) else u1,
                                v0 if lp.vert in r0 else v1)
    bmesh.ops.recalc_face_normals(bm_kh, faces=bm_kh.faces)
    kh_obj = make_mesh_obj("Khalui_Body", bm_kh, col=col_kh, smooth=True)
    kh_obj.data.materials.append(mat_khalui)
    kh_obj.data.materials.append(mat_dark_in)

    # Rope carrying handle looping from side to side
    crv = bpy.data.curves.new("KhaluiRope", "CURVE")
    crv.dimensions = "3D"
    crv.bevel_depth = 0.011
    crv.bevel_resolution = 2
    sp = crv.splines.new("POLY")
    pts = []
    for k in range(19):
        t = k / 18.0
        a = math.pi * t
        pts.append((math.cos(a) * 0.165, math.sin(a) * 0.16, 0.34 - math.sin(a) * 0.08))
    sp.points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        sp.points[i].co = (*p, 1.0)
    r_obj = bpy.data.objects.new("Khalui_Handle", crv)
    col_kh.objects.link(r_obj)
    bpy.ops.object.select_all(action="DESELECT")
    r_obj.select_set(True)
    bpy.context.view_layer.objects.active = r_obj
    bpy.ops.object.convert(target="MESH")
    assign_mat(r_obj, mat_rope)
    set_smooth(r_obj, True)
    join_objects([kh_obj, r_obj], "Khalui", col_kh)
    export_collection_glb("Asset_Khalui", "khalui.glb")


# ---------------------------------------------------------------------------
# 4. FOUR BANGLADESHI BEEL FISH SPECIES
# ---------------------------------------------------------------------------
def build_fish_species(col_name, filename, tex_file, length, height, width, fin_color, style):
    col = make_collection(col_name)
    mat_body = make_mat_tex(f"FishMat_{style}", tex_file, roughness=0.28, spec=0.65)
    mat_fin = make_mat_color(f"FishFin_{style}", fin_color, roughness=0.45, spec=0.35)
    mat_eye = make_mat_color(f"FishEye_{style}", (0.04, 0.04, 0.03), roughness=0.08, spec=0.9)

    parts = []
    bm = bmesh.new()
    uv_l = bm.loops.layers.uv.verify()
    nu, nv = 22, 14
    rings = []
    for i in range(nu + 1):
        u = i / nu  # 0 = nose (+Y), 1 = tail base (-Y)
        y = (0.5 - u) * length
        # Species-specific cross-section envelopes
        if style in ("shol", "taki"):
            # Snakehead: blunt broad head, thick muscular long body
            h_env = math.sin(min(1.0, u ** 0.72) * math.pi) * (0.85 + 0.25 * (1.0 - u))
            h_env = max(0.18, h_env) if u < 0.9 else max(0.16, h_env)
            w_env = math.sin(min(1.0, u ** 0.65) * math.pi) * (0.95 - 0.35 * u)
            w_env = max(0.20, w_env) if u < 0.25 else max(0.12, w_env)
        elif style == "boal":
            # Catfish: wide flat head tapering into sleek long ribbon tail
            h_env = (1.0 - u) ** 0.55 * (0.45 + 0.55 * math.sin(min(1.0, u * 1.6) * math.pi * 0.5))
            h_env = max(0.12, h_env)
            w_env = (1.0 - u) ** 0.72 * (0.95 if u < 0.22 else 1.0)
            w_env = max(0.08, w_env)
        else:  # punti
            # Plump oval carp
            h_env = math.sin(u * math.pi) ** 0.78
            w_env = math.sin(u * math.pi) ** 0.85

        rx = max(0.004, width * 0.5 * w_env)
        rz = max(0.006, height * 0.5 * h_env)
        ring = []
        for j in range(nv):
            a = (j / nv) * math.tau
            ring.append(bm.verts.new((math.sin(a) * rx, y, math.cos(a) * rz)))
        rings.append(ring)

    for i in range(nu):
        u0, u1 = i / nu, (i + 1) / nu
        for j in range(nv):
            nj = (j + 1) % nv
            f = bm.faces.new([rings[i][j], rings[i + 1][j], rings[i + 1][nj], rings[i][nj]])
            # v=0 top (dorsal, cos=1), v=1 bottom (belly, cos=-1)
            for lp in f.loops:
                idx = j if lp.vert in (rings[i][j], rings[i + 1][j]) else nj
                ang = (idx / nv) * math.tau
                v_coord = 1.0 - (0.5 + 0.5 * math.cos(ang))
                u_coord = u0 if lp.vert in rings[i] else u1
                lp[uv_l].uv = (u_coord, v_coord)
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    parts.append(make_mesh_obj(f"FishBody_{style}", bm, mat_body, col, smooth=True))

    def add_fin(name, verts_2d, thickness=0.006, side_x=0.0, rot_y=0.0, rot_z=0.0):
        bf = bmesh.new()
        vs_a = [bf.verts.new((side_x + thickness * 0.5, vy, vz)) for vy, vz in verts_2d]
        vs_b = [bf.verts.new((side_x - thickness * 0.5, vy, vz)) for vy, vz in verts_2d]
        bf.faces.new(vs_a)
        bf.faces.new(list(reversed(vs_b)))
        n = len(verts_2d)
        for k in range(n):
            nk = (k + 1) % n
            bf.faces.new([vs_a[k], vs_b[k], vs_b[nk], vs_a[nk]])
        if rot_y or rot_z:
            bmesh.ops.rotate(bf, matrix=Euler((0, rot_y, rot_z)).to_matrix(), verts=bf.verts)
        bmesh.ops.recalc_face_normals(bf, faces=bf.faces)
        parts.append(make_mesh_obj(name, bf, mat_fin, col, smooth=False))

    hl = length * 0.5
    hh = height * 0.5
    # Tail fin (rounded for snakehead, forked for boal/punti)
    if style in ("shol", "taki"):
        add_fin("Tail", [(-hl + 0.02, -hh * 0.25), (-hl - length * 0.17, -hh * 0.55),
                         (-hl - length * 0.22, 0.0), (-hl - length * 0.17, hh * 0.55), (-hl + 0.02, hh * 0.25)])
        # Long continuous dorsal & anal fins
        add_fin("Dorsal", [(hl * 0.35, hh * 0.72), (-hl * 0.85, hh * 0.42), (-hl * 0.92, hh * 0.86),
                           (-hl * 0.35, hh * 1.18), (hl * 0.22, hh * 1.10)])
        add_fin("Anal", [(-hl * 0.10, -hh * 0.65), (-hl * 0.86, -hh * 0.36), (-hl * 0.90, -hh * 0.78),
                         (-hl * 0.35, -hh * 0.95)])
    elif style == "boal":
        add_fin("Tail", [(-hl + 0.02, -hh * 0.18), (-hl - length * 0.18, -hh * 0.68),
                         (-hl - length * 0.08, 0.0), (-hl - length * 0.18, hh * 0.68), (-hl + 0.02, hh * 0.18)])
        add_fin("Dorsal", [(hl * 0.42, hh * 0.78), (hl * 0.28, hh * 0.72), (hl * 0.34, hh * 1.38)])
        add_fin("Anal", [(hl * 0.05, -hh * 0.62), (-hl * 0.92, -hh * 0.24), (-hl * 0.94, -hh * 0.65),
                         (-hl * 0.15, -hh * 0.95)])
        # Signature long catfish barbels (whiskers)!
        for sx in (-1.0, 1.0):
            crv = bpy.data.curves.new(f"Whisker_{sx}", "CURVE")
            crv.dimensions = "3D"
            crv.bevel_depth = 0.0045
            sp = crv.splines.new("POLY")
            w_pts = [
                (sx * width * 0.35, hl * 0.86, -hh * 0.08),
                (sx * width * 0.85, hl * 0.62, -hh * 0.22),
                (sx * width * 1.12, hl * 0.20, -hh * 0.34),
                (sx * width * 0.92, -hl * 0.16, -hh * 0.30),
            ]
            sp.points.add(len(w_pts) - 1)
            for idx, p in enumerate(w_pts):
                sp.points[idx].co = (*p, 1.0)
            wo = bpy.data.objects.new(f"Whisker_{sx}", crv)
            col.objects.link(wo)
            bpy.ops.object.select_all(action="DESELECT")
            wo.select_set(True)
            bpy.context.view_layer.objects.active = wo
            bpy.ops.object.convert(target="MESH")
            assign_mat(wo, mat_fin)
            parts.append(wo)
    else:  # punti
        add_fin("Tail", [(-hl + 0.02, -hh * 0.24), (-hl - length * 0.22, -hh * 0.78),
                         (-hl - length * 0.10, 0.0), (-hl - length * 0.22, hh * 0.78), (-hl + 0.02, hh * 0.24)])
        add_fin("Dorsal", [(hl * 0.18, hh * 0.88), (-hl * 0.24, hh * 0.74), (-hl * 0.30, hh * 1.32), (hl * 0.06, hh * 1.44)])
        add_fin("Anal", [(-hl * 0.20, -hh * 0.72), (-hl * 0.56, -hh * 0.52), (-hl * 0.52, -hh * 1.04)])

    # Side pectoral fins
    for sx in (-1.0, 1.0):
        add_fin(f"Pectoral_{int(sx)}",
                [(hl * 0.42, -hh * 0.16), (hl * 0.05, -hh * 0.42), (hl * 0.16, -hh * 0.08)],
                thickness=0.005, side_x=sx * width * 0.45, rot_z=sx * -0.45)
        # Eyes
        be = bmesh.new()
        bmesh.ops.create_uvsphere(be, u_segments=8, v_segments=8, radius=height * 0.085)
        bmesh.ops.translate(be, vec=(sx * width * 0.36, hl * 0.74, hh * 0.24), verts=be.verts)
        parts.append(make_mesh_obj(f"Eye_{style}_{int(sx)}", be, mat_eye, col, smooth=True))

    join_objects(parts, f"Fish_{style}", col)
    export_collection_glb(col_name, filename)


# ---------------------------------------------------------------------------
# 5. BEEL FLORA & ENVIRONMENT (Kochuripana, Shapla, Palms, Bamboo, Trees, Hut)
# ---------------------------------------------------------------------------
def build_flora_and_env():
    mat_hyacinth_leaf = make_mat_color("HyacinthLeaf", (0.20, 0.44, 0.15), roughness=0.35, spec=0.45)
    mat_hyacinth_stem = make_mat_color("HyacinthStem", (0.26, 0.48, 0.18), roughness=0.52, spec=0.3)
    mat_hyacinth_petal = make_mat_color("HyacinthPetal", (0.66, 0.50, 0.86), roughness=0.45, spec=0.3)
    mat_hyacinth_eye = make_mat_color("HyacinthEye", (0.95, 0.82, 0.24), roughness=0.5)

    mat_lilypad = make_mat_tex("LilyPadMat", "lilypad.png", roughness=0.42, spec=0.35, alpha_clip=True)
    mat_shapla_white = make_mat_color("ShaplaWhite", (0.96, 0.94, 0.88), roughness=0.38, spec=0.3)
    mat_shapla_center = make_mat_color("ShaplaGold", (0.94, 0.76, 0.22), roughness=0.55)

    mat_bark = make_mat_color("TreeBark", (0.28, 0.20, 0.14), roughness=0.90)
    mat_palm_leaf = make_mat_color("PalmLeaf", (0.22, 0.44, 0.16), roughness=0.62)
    mat_bamboo_stalk = make_mat_color("BambooStalk", (0.42, 0.54, 0.22), roughness=0.55)
    mat_tree_leaf_a = make_mat_color("TreeFoliageA", (0.21, 0.42, 0.17), roughness=0.72)
    mat_tree_leaf_b = make_mat_color("TreeFoliageB", (0.29, 0.52, 0.20), roughness=0.72)
    mat_grass = make_mat_color("MarshGrass", (0.34, 0.50, 0.20), roughness=0.78)
    mat_hut_wall = make_mat_color("HutMudWall", (0.62, 0.50, 0.36), roughness=0.92)
    mat_hut_roof = make_mat_color("HutTinRoof", (0.44, 0.48, 0.50), roughness=0.48, metallic=0.45)

    rng = random.Random(101)

    # --- KOCHURIPANA CLUSTER (Lush low broad floating Water Hyacinth mound) ---
    col_kp = make_collection("Asset_Kochuripana")
    parts_kp = []
    for i in range(28):
        ang = rng.uniform(0, math.tau)
        dist = rng.uniform(0.05, 0.96)
        cx, cy = math.cos(ang) * dist, math.sin(ang) * dist
        h_leaf = rng.uniform(0.08, 0.24)
        tilt = rng.uniform(0.22, 0.65)
        # Compact swollen green float bulb nestled right at waterline
        bs = bmesh.new()
        bmesh.ops.create_uvsphere(bs, u_segments=7, v_segments=6, radius=1.0)
        bmesh.ops.scale(bs, vec=(0.075, 0.075, 0.068), verts=bs.verts)
        bmesh.ops.translate(bs, vec=(cx, cy, 0.025), verts=bs.verts)
        parts_kp.append(make_mesh_obj(f"KP_Stem_{i}", bs, mat_hyacinth_stem, col_kp, smooth=True))
        # Glossy wide spoon-rounded leaf blade rising densely right above water
        bl = bmesh.new()
        bmesh.ops.create_uvsphere(bl, u_segments=9, v_segments=6, radius=1.0)
        rad = rng.uniform(0.16, 0.24)
        bmesh.ops.scale(bl, vec=(rad, rad * 1.15, 0.032), verts=bl.verts)
        bmesh.ops.rotate(bl, matrix=Euler((tilt * 0.65, rng.uniform(-0.22, 0.22), ang)).to_matrix(), verts=bl.verts)
        bmesh.ops.translate(bl, vec=(cx + math.cos(ang) * 0.09, cy + math.sin(ang) * 0.09, h_leaf), verts=bl.verts)
        parts_kp.append(make_mesh_obj(f"KP_Leaf_{i}", bl, mat_hyacinth_leaf, col_kp, smooth=True))

    # 5 Blooming lavender-purple flower spikes rising gracefully from the dense leaf bed
    for fi in range(5):
        fa = fi * (math.tau / 5.0) + rng.uniform(-0.25, 0.25)
        fd = rng.uniform(0.14, 0.58)
        fx, fy = math.cos(fa) * fd, math.sin(fa) * fd
        fh = rng.uniform(0.32, 0.46)
        bf_s = bmesh.new()
        bmesh.ops.create_cone(bf_s, cap_ends=True, segments=6, radius1=0.020, radius2=0.012, depth=fh)
        bmesh.ops.translate(bf_s, vec=(fx, fy, fh * 0.5), verts=bf_s.verts)
        parts_kp.append(make_mesh_obj(f"KP_FlowerStem_{fi}", bf_s, mat_hyacinth_stem, col_kp, smooth=True))
        for pi in range(6):
            pa = pi * (math.tau / 6.0)
            pz = fh - 0.13 + pi * 0.028
            px = fx + math.cos(pa) * 0.056
            py = fy + math.sin(pa) * 0.056
            bp = bmesh.new()
            bmesh.ops.create_uvsphere(bp, u_segments=7, v_segments=6, radius=1.0)
            bmesh.ops.scale(bp, vec=(0.062, 0.052, 0.036), verts=bp.verts)
            bmesh.ops.translate(bp, vec=(px, py, pz), verts=bp.verts)
            parts_kp.append(make_mesh_obj(f"KP_Petal_{fi}_{pi}", bp, mat_hyacinth_petal, col_kp, smooth=True))
        be = bmesh.new()
        bmesh.ops.create_uvsphere(be, u_segments=6, v_segments=5, radius=0.024)
        bmesh.ops.translate(be, vec=(fx, fy, fh + 0.01), verts=be.verts)
        parts_kp.append(make_mesh_obj(f"KP_Eye_{fi}", be, mat_hyacinth_eye, col_kp, smooth=True))

    join_objects(parts_kp, "Kochuripana", col_kp)
    export_collection_glb("Asset_Kochuripana", "kochuripana_cluster.glb")

    # --- SHAPLA CLUSTER (White Water Lily + Notched Lily Pads) ---
    col_sh = make_collection("Asset_Shapla")
    parts_sh = []
    pad_defs = [(0.0, 0.0, 0.42, 0.4), (0.68, 0.34, 0.36, 1.8), (-0.58, 0.42, 0.34, 3.6), (0.28, -0.62, 0.30, 5.1)]
    for idx, (px, py, rad, rot_z) in enumerate(pad_defs):
        bp = bmesh.new()
        uvp = bp.loops.layers.uv.verify()
        v0 = bp.verts.new((-rad, -rad, 0.012 + idx * 0.002))
        v1 = bp.verts.new((rad, -rad, 0.012 + idx * 0.002))
        v2 = bp.verts.new((rad, rad, 0.012 + idx * 0.002))
        v3 = bp.verts.new((-rad, rad, 0.012 + idx * 0.002))
        f = bp.faces.new([v0, v1, v2, v3])
        for lp, uv in zip(f.loops, [(0, 0), (1, 0), (1, 1), (0, 1)]):
            lp[uvp].uv = uv
        bmesh.ops.rotate(bp, matrix=Matrix.Rotation(rot_z, 3, "Z"), verts=bp.verts)
        bmesh.ops.translate(bp, vec=(px, py, 0.0), verts=bp.verts)
        parts_sh.append(make_mesh_obj(f"Shapla_Pad_{idx}", bp, mat_lilypad, col_sh, smooth=False))

    # Two blooming white Shapla flowers
    for fi, (fx, fy, sc) in enumerate([(0.34, -0.14, 1.0), (-0.28, 0.18, 0.85)]):
        # Stem rising out of water
        bs = bmesh.new()
        bmesh.ops.create_cone(bs, cap_ends=True, segments=7, radius1=0.016, radius2=0.012, depth=0.22 * sc)
        bmesh.ops.translate(bs, vec=(fx, fy, 0.10 * sc), verts=bs.verts)
        parts_sh.append(make_mesh_obj(f"Shapla_Stem_{fi}", bs, mat_hyacinth_stem, col_sh, smooth=True))
        # Outer & inner rings of pointed white petals
        for ring_i, (n_pet, tilt_d, p_len, p_w, z_off) in enumerate([
            (9, 52, 0.17 * sc, 0.044 * sc, 0.21 * sc),
            (7, 28, 0.13 * sc, 0.036 * sc, 0.225 * sc),
        ]):
            for pi in range(n_pet):
                pa = (pi / n_pet) * math.tau + ring_i * 0.35
                bp = bmesh.new()
                bmesh.ops.create_uvsphere(bp, u_segments=6, v_segments=5, radius=1.0)
                bmesh.ops.scale(bp, vec=(p_w, p_len, 0.012 * sc), verts=bp.verts)
                bmesh.ops.translate(bp, vec=(0, p_len * 0.85, 0), verts=bp.verts)
                bmesh.ops.rotate(bp, matrix=Euler((math.radians(90 - tilt_d), 0, pa)).to_matrix(), verts=bp.verts)
                bmesh.ops.translate(bp, vec=(fx, fy, z_off), verts=bp.verts)
                parts_sh.append(make_mesh_obj(f"Shapla_Petal_{fi}_{ring_i}_{pi}", bp, mat_shapla_white, col_sh, smooth=True))
        bc = bmesh.new()
        bmesh.ops.create_uvsphere(bc, u_segments=8, v_segments=6, radius=0.052 * sc)
        bmesh.ops.scale(bc, vec=(1.0, 1.0, 0.65), verts=bc.verts)
        bmesh.ops.translate(bc, vec=(fx, fy, 0.22 * sc), verts=bc.verts)
        parts_sh.append(make_mesh_obj(f"Shapla_Core_{fi}", bc, mat_shapla_center, col_sh, smooth=True))

    join_objects(parts_sh, "Shapla", col_sh)
    export_collection_glb("Asset_Shapla", "shapla_cluster.glb")

    # --- COCONUT PALM TREE ---
    col_p = make_collection("Asset_Palm")
    parts_p = []
    # Curved ringed trunk
    n_seg = 12
    trunk_pts = []
    for i in range(n_seg + 1):
        t = i / n_seg
        x = math.sin(t * math.pi * 0.72) * 1.15
        z = t * 9.2
        r = 0.28 * (1.0 - 0.52 * t)
        trunk_pts.append((Vector((x, 0.0, z)), r))
    bm_tr = bmesh.new()
    rings = []
    for ctr, r in trunk_pts:
        ring = []
        for j in range(9):
            a = (j / 9) * math.tau
            ring.append(bm_tr.verts.new((ctr.x + math.cos(a) * r, ctr.y + math.sin(a) * r, ctr.z)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for j in range(9):
            nj = (j + 1) % 9
            bm_tr.faces.new([rings[i][j], rings[i][nj], rings[i + 1][nj], rings[i + 1][j]])
    bm_tr.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm_tr, faces=bm_tr.faces)
    parts_p.append(make_mesh_obj("Palm_Trunk", bm_tr, mat_bark, col_p, smooth=True))

    top = trunk_pts[-1][0]
    for fi in range(9):
        fa = (fi / 9.0) * math.tau
        pitch = 0.12 if fi % 2 == 0 else -0.18
        bm_fr = bmesh.new()
        seg_f = 6
        prev_l = prev_r = None
        for s in range(seg_f + 1):
            u = s / seg_f
            dist = u * 3.8
            droop = -1.65 * (u ** 1.9) + pitch * dist * 0.45
            fw = 0.58 * math.sin(max(0.08, u) * math.pi)
            p_c = top + Vector((math.cos(fa) * dist, math.sin(fa) * dist, droop))
            perp = Vector((-math.sin(fa), math.cos(fa), 0))
            vl = bm_fr.verts.new(p_c - perp * fw + Vector((0, 0, -0.08 * fw)))
            vr = bm_fr.verts.new(p_c + perp * fw + Vector((0, 0, -0.08 * fw)))
            if prev_l is not None:
                bm_fr.faces.new([prev_l, prev_r, vr, vl])
            prev_l, prev_r = vl, vr
        bmesh.ops.recalc_face_normals(bm_fr, faces=bm_fr.faces)
        parts_p.append(make_mesh_obj(f"Palm_Frond_{fi}", bm_fr, mat_palm_leaf, col_p, smooth=True))

    join_objects(parts_p, "PalmTree", col_p)
    export_collection_glb("Asset_Palm", "palm_tree.glb")

    # --- BAMBOO CLUMP ---
    col_bm = make_collection("Asset_Bamboo")
    parts_bm = []
    for i in range(8):
        ang = (i / 8.0) * math.tau + rng.uniform(-0.2, 0.2)
        bx, by = math.cos(ang) * rng.uniform(0.15, 0.65), math.sin(ang) * rng.uniform(0.15, 0.65)
        h = rng.uniform(6.2, 8.8)
        lean = rng.uniform(0.12, 0.28)
        bc = bmesh.new()
        bmesh.ops.create_cone(bc, cap_ends=True, segments=6, radius1=0.075, radius2=0.032, depth=h)
        bmesh.ops.translate(bc, vec=(0, 0, h * 0.5), verts=bc.verts)
        bmesh.ops.rotate(bc, matrix=Euler((math.sin(ang) * lean, -math.cos(ang) * lean, 0)).to_matrix(), verts=bc.verts)
        bmesh.ops.translate(bc, vec=(bx, by, 0), verts=bc.verts)
        parts_bm.append(make_mesh_obj(f"Bamboo_Stalk_{i}", bc, mat_bamboo_stalk, col_bm, smooth=True))
        # Feathery canopy puffs at upper half
        for ci in range(3):
            ct = 0.58 + ci * 0.19
            px = bx + math.cos(ang) * math.sin(lean) * h * ct
            py = by + math.sin(ang) * math.sin(lean) * h * ct
            pz = math.cos(lean) * h * ct
            bf = bmesh.new()
            bmesh.ops.create_icosphere(bf, subdivisions=1, radius=rng.uniform(0.95, 1.45))
            bmesh.ops.scale(bf, vec=(1.2, 1.1, 0.72), verts=bf.verts)
            bmesh.ops.translate(bf, vec=(px, py, pz), verts=bf.verts)
            parts_bm.append(make_mesh_obj(f"Bamboo_Leaf_{i}_{ci}", bf, mat_tree_leaf_b if ci % 2 else mat_tree_leaf_a, col_bm, smooth=False))
    join_objects(parts_bm, "BambooClump", col_bm)
    export_collection_glb("Asset_Bamboo", "bamboo_clump.glb")

    # --- VILLAGE TREE (Rounded tropical mango/rain tree) ---
    col_tr = make_collection("Asset_Tree")
    parts_tr = []
    bt = bmesh.new()
    bmesh.ops.create_cone(bt, cap_ends=True, segments=8, radius1=0.45, radius2=0.26, depth=3.6)
    bmesh.ops.translate(bt, vec=(0, 0, 1.8), verts=bt.verts)
    parts_tr.append(make_mesh_obj("Tree_Trunk", bt, mat_bark, col_tr, smooth=True))
    puffs = [
        (0.0, 0.0, 5.2, 2.7, 2.4, 1.9, mat_tree_leaf_a),
        (-1.6, 0.7, 4.4, 1.9, 1.7, 1.4, mat_tree_leaf_b),
        (1.7, -0.6, 4.5, 2.0, 1.8, 1.5, mat_tree_leaf_a),
        (0.4, 1.6, 4.6, 1.8, 1.6, 1.4, mat_tree_leaf_b),
        (-0.5, -1.5, 4.3, 1.7, 1.5, 1.3, mat_tree_leaf_a),
    ]
    for pi, (x, y, z, sx, sy, sz, m) in enumerate(puffs):
        bf = bmesh.new()
        bmesh.ops.create_icosphere(bf, subdivisions=2, radius=1.0)
        bmesh.ops.scale(bf, vec=(sx, sy, sz), verts=bf.verts)
        bmesh.ops.translate(bf, vec=(x, y, z), verts=bf.verts)
        parts_tr.append(make_mesh_obj(f"Tree_Canopy_{pi}", bf, m, col_tr, smooth=False))
    join_objects(parts_tr, "VillageTree", col_tr)
    export_collection_glb("Asset_Tree", "village_tree.glb")

    # --- MARSH GRASS ---
    col_gr = make_collection("Asset_Grass")
    parts_gr = []
    for i in range(14):
        ang = rng.uniform(0, math.tau)
        dist = rng.uniform(0.0, 0.55)
        gx, gy = math.cos(ang) * dist, math.sin(ang) * dist
        gh = rng.uniform(0.65, 1.35)
        bg = bmesh.new()
        bmesh.ops.create_cone(bg, cap_ends=False, segments=4, radius1=0.055, radius2=0.008, depth=gh)
        bmesh.ops.translate(bg, vec=(0, 0, gh * 0.5), verts=bg.verts)
        bmesh.ops.rotate(bg, matrix=Euler((rng.uniform(-0.32, 0.32), rng.uniform(-0.32, 0.32), ang)).to_matrix(), verts=bg.verts)
        bmesh.ops.translate(bg, vec=(gx, gy, 0.0), verts=bg.verts)
        parts_gr.append(make_mesh_obj(f"Grass_{i}", bg, mat_grass, col_gr, smooth=False))
    join_objects(parts_gr, "MarshGrass", col_gr)
    export_collection_glb("Asset_Grass", "marsh_grass.glb")

    # --- DISTANT VILLAGE HUT (Tin-roofed rural Bangla house) ---
    col_h = make_collection("Asset_Hut")
    parts_h = []
    bw = bmesh.new()
    bmesh.ops.create_cube(bw, size=1.0)
    bmesh.ops.scale(bw, vec=(5.4, 3.6, 2.5), verts=bw.verts)
    bmesh.ops.translate(bw, vec=(0, 0, 1.25), verts=bw.verts)
    parts_h.append(make_mesh_obj("Hut_Walls", bw, mat_hut_wall, col_h, smooth=False))
    # Pitched tin roof (chala)
    br = bmesh.new()
    vs = [
        br.verts.new((-3.2, -2.3, 2.35)),
        br.verts.new((3.2, -2.3, 2.35)),
        br.verts.new((3.2, 2.3, 2.35)),
        br.verts.new((-3.2, 2.3, 2.35)),
        br.verts.new((-3.2, 0.0, 4.05)),
        br.verts.new((3.2, 0.0, 4.05)),
    ]
    br.faces.new([vs[0], vs[1], vs[5], vs[4]])
    br.faces.new([vs[2], vs[3], vs[4], vs[5]])
    br.faces.new([vs[0], vs[4], vs[3]])
    br.faces.new([vs[1], vs[2], vs[5]])
    br.faces.new([vs[0], vs[3], vs[2], vs[1]])
    bmesh.ops.recalc_face_normals(br, faces=br.faces)
    parts_h.append(make_mesh_obj("Hut_Roof", br, mat_hut_roof, col_h, smooth=False))
    join_objects(parts_h, "VillageHut", col_h)
    export_collection_glb("Asset_Hut", "village_hut.glb")


def main():
    clear_scene()
    build_nouka()
    build_fisherman()
    build_tools()
    build_fish_species("Asset_Fish_Shol", "fish_shol.glb", "fish_shol.png", 0.72, 0.16, 0.125, (0.28, 0.30, 0.22), "shol")
    build_fish_species("Asset_Fish_Taki", "fish_taki.glb", "fish_taki.png", 0.48, 0.125, 0.10, (0.31, 0.35, 0.22), "taki")
    build_fish_species("Asset_Fish_Boal", "fish_boal.glb", "fish_boal.png", 0.84, 0.175, 0.135, (0.36, 0.43, 0.50), "boal")
    build_fish_species("Asset_Fish_Punti", "fish_punti.glb", "fish_punti.png", 0.38, 0.155, 0.082, (0.76, 0.32, 0.24), "punti")
    build_flora_and_env()
    # Save master asset library blend file too
    bpy.ops.wm.save_as_mainfile(filepath="/home/carbonanik/code/game/fishing/blender/beel_assets.blend")
    print("All assets built and exported cleanly!")


if __name__ == "__main__":
    main()

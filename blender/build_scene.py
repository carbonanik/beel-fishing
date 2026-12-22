#!/usr/bin/env python3
"""Assemble the full Bangladeshi Beel master scene in Blender 5.3 and render previews."""
import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Euler

ASSETS_BLEND = "/home/carbonanik/code/game/fishing/blender/beel_assets.blend"
SCENE_BLEND = "/home/carbonanik/code/game/fishing/blender/beel_fishing_scene.blend"
RENDER_DIR = "/home/carbonanik/code/game/fishing/blender/renders"
os.makedirs(RENDER_DIR, exist_ok=True)


def duplicate_collection_to_scene(col_name, new_name, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    src = bpy.data.collections.get(col_name)
    if not src:
        return None
    target_col = bpy.data.collections.get("Beel_World")
    if not target_col:
        target_col = bpy.data.collections.new("Beel_World")
        bpy.context.scene.collection.children.link(target_col)
    created = []
    for obj in src.objects:
        if obj.type == "MESH":
            dup = obj.copy()
            dup.data = obj.data
            dup.name = new_name
            dup.location = Vector(loc)
            dup.rotation_euler = Euler(rot)
            dup.scale = Vector(scale)
            target_col.objects.link(dup)
            created.append(dup)
    return created[0] if created else None


def make_beel_water_and_bed():
    col = bpy.data.collections.new("Beel_Water")
    bpy.context.scene.collection.children.link(col)

    # Sandy-muddy riverbed beneath shallow clear water with caustic pattern
    bm_bed = bmesh.new()
    bmesh.ops.create_grid(bm_bed, x_segments=32, y_segments=32, size=140.0)
    for v in bm_bed.verts:
        d = v.co.length
        v.co.z = -0.85 - min(1.0, d / 90.0) * 0.45 + 0.08 * math.sin(v.co.x * 0.15) * math.cos(v.co.y * 0.15)
    mesh_bed = bpy.data.meshes.new("Beel_Riverbed")
    bm_bed.to_mesh(mesh_bed)
    bm_bed.free()
    bed_obj = bpy.data.objects.new("Beel_Riverbed", mesh_bed)
    col.objects.link(bed_obj)
    mat_bed = bpy.data.materials.new("RiverbedCaustics")
    mat_bed.use_nodes = True
    nt = mat_bed.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    coord = nt.nodes.new("ShaderNodeTexCoord")
    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.feature = "DISTANCE_TO_EDGE"
    vor.inputs["Scale"].default_value = 0.85
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (0.42, 0.72, 0.56, 1.0)
    ramp.color_ramp.elements[1].position = 0.18
    ramp.color_ramp.elements[1].color = (0.11, 0.25, 0.22, 1.0)
    nt.links.new(coord.outputs["Object"], vor.inputs["Vector"])
    nt.links.new(vor.outputs["Distance"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.92
    bed_obj.data.materials.append(mat_bed)

    # Clear stylized turquoise-green Beel water plane
    bm_w = bmesh.new()
    bmesh.ops.create_grid(bm_w, x_segments=64, y_segments=64, size=140.0)
    for v in bm_w.verts:
        v.co.z = 0.025 * math.sin(v.co.x * 0.45 + v.co.y * 0.25) + 0.015 * math.cos(v.co.y * 0.7)
    mesh_w = bpy.data.meshes.new("Beel_WaterPlane")
    bm_w.to_mesh(mesh_w)
    bm_w.free()
    w_obj = bpy.data.objects.new("Beel_WaterPlane", mesh_w)
    w_obj.data.polygons.foreach_set("use_smooth", [True] * len(w_obj.data.polygons))
    col.objects.link(w_obj)
    mat_w = bpy.data.materials.new("BeelWater")
    mat_w.use_nodes = True
    nt = mat_w.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.16, 0.52, 0.49, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.12
    bsdf.inputs["IOR"].default_value = 1.33
    if "Transmission Weight" in bsdf.inputs:
        bsdf.inputs["Transmission Weight"].default_value = 0.58
    if "Alpha" in bsdf.inputs:
        bsdf.inputs["Alpha"].default_value = 0.68
    # Subtle wave bump
    coord = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 3.2
    noise.inputs["Detail"].default_value = 5.0
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.08
    bump.inputs["Distance"].default_value = 0.05
    nt.links.new(coord.outputs["Object"], noise.inputs["Vector"])
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    w_obj.data.materials.append(mat_w)


def make_distant_embankment():
    col = bpy.data.collections.new("Beel_Banks")
    bpy.context.scene.collection.children.link(col)
    mat_bank = bpy.data.materials.new("BeelBankGrass")
    mat_bank.use_nodes = True
    bsdf = mat_bank.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.27, 0.46, 0.17, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.88

    bm = bmesh.new()
    segs = 72
    r_inner = 56.0
    r_outer = 115.0
    rng = random.Random(7)
    ring_in = []
    ring_mid = []
    ring_out = []
    for i in range(segs):
        a = (i / segs) * math.tau
        # Natural meandering Beel shoreline opening wider straight ahead (+Y)
        open_channel = 22.0 * math.exp(-((math.sin(a) - 1.0) ** 2) * 3.5) if math.sin(a) > 0.2 else 0.0
        wobble = 6.0 * math.sin(a * 5.0) + 4.0 * math.cos(a * 3.0)
        ri = r_inner + wobble + open_channel
        rm = ri + 10.0
        ro = r_outer + open_channel * 0.5
        ring_in.append(bm.verts.new((math.cos(a) * ri, math.sin(a) * ri, -0.35)))
        ring_mid.append(bm.verts.new((math.cos(a) * rm, math.sin(a) * rm, 1.2 + rng.uniform(0.0, 0.7))))
        ring_out.append(bm.verts.new((math.cos(a) * ro, math.sin(a) * ro, 2.1 + rng.uniform(0.0, 1.0))))
    for i in range(segs):
        ni = (i + 1) % segs
        bm.faces.new([ring_in[i], ring_in[ni], ring_mid[ni], ring_mid[i]])
        bm.faces.new([ring_mid[i], ring_mid[ni], ring_out[ni], ring_out[i]])
    ring_mid_pts = [v.co.copy() for v in ring_mid]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Beel_Embankment")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("Beel_Embankment", mesh)
    obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))
    obj.data.materials.append(mat_bank)
    col.objects.link(obj)
    return ring_mid_pts


def make_puffy_clouds():
    col = bpy.data.collections.new("Beel_Clouds")
    bpy.context.scene.collection.children.link(col)
    mat_cloud = bpy.data.materials.new("StylizedCloud")
    mat_cloud.use_nodes = True
    bsdf = mat_cloud.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.96, 0.98, 1.0, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.92
    bsdf.inputs["Emission Color"].default_value = (0.86, 0.92, 0.98, 1.0)
    bsdf.inputs["Emission Strength"].default_value = 0.35

    cloud_banks = [
        (-48, 128, 22, 1.3),
        (-16, 138, 19, 1.05),
        (28, 132, 26, 1.55),
        (68, 118, 20, 1.15),
    ]
    for ci, (cx, cy, cz, sc) in enumerate(cloud_banks):
        for pi, (dx, dy, dz, rx, ry, rz) in enumerate([
            (-9, 0, -1, 7.5, 4.5, 4.2),
            (-3.5, 1, 2.5, 8.2, 5.0, 6.2),
            (3.0, -1, 4.2, 9.5, 5.5, 7.4),
            (9.5, 1, 0.5, 6.8, 4.2, 4.5),
            (-1.0, -2, -2.2, 11.5, 5.2, 3.2),
        ]):
            bm = bmesh.new()
            bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
            bmesh.ops.scale(bm, vec=(rx * sc, ry * sc, rz * sc), verts=bm.verts)
            bmesh.ops.translate(bm, vec=(cx + dx * sc, cy + dy * sc, cz + dz * sc), verts=bm.verts)
            mesh = bpy.data.meshes.new(f"Cloud_{ci}_{pi}")
            bm.to_mesh(mesh)
            bm.free()
            obj = bpy.data.objects.new(f"Cloud_{ci}_{pi}", mesh)
            obj.data.polygons.foreach_set("use_smooth", [False] * len(obj.data.polygons))
            obj.data.materials.append(mat_cloud)
            col.objects.link(obj)


def setup_world_and_lighting():
    scene = bpy.context.scene
    world = bpy.data.worlds.new("BeelSkyWorld")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Strength"].default_value = 1.25
    coord = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (0.76, 0.90, 0.98, 1.0)  # bright misty horizon
    e_mid = ramp.color_ramp.elements.new(0.18)
    e_mid.color = (0.42, 0.72, 0.96, 1.0)
    ramp.color_ramp.elements[2].position = 0.65
    ramp.color_ramp.elements[2].color = (0.19, 0.48, 0.86, 1.0)  # crisp azure zenith
    nt.links.new(coord.outputs["Generated"], sep.inputs["Vector"])
    nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    # Warm sunlit directional sun
    sun_data = bpy.data.lights.new("Sun_Main", type="SUN")
    sun_data.energy = 3.8
    sun_data.color = (1.0, 0.96, 0.88)
    sun_data.angle = math.radians(2.2)
    sun_obj = bpy.data.objects.new("Sun_Main", sun_data)
    sun_obj.rotation_euler = Euler((math.radians(48), math.radians(-18), math.radians(32)))
    scene.collection.objects.link(sun_obj)


def pose_hero_fisherman():
    """Pose fisherman inside the nouka aiming the Koch downward at a Shol fish (matching ref image 1)."""
    rig = bpy.data.objects.get("Fisherman_Rig")
    body = bpy.data.objects.get("Fisherman_Body")
    if not rig:
        return
    # Place fisherman standing forward in the dry lifted nouka facing slightly right toward target fish
    rig.location = Vector((-0.05, 0.25, 0.06))
    rig.rotation_euler = Euler((0, 0, math.radians(-18)))
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="POSE")
    pb = rig.pose.bones

    def rot_b(name, x=0, y=0, z=0):
        if name in pb:
            pb[name].rotation_mode = "XYZ"
            pb[name].rotation_euler = Euler((math.radians(x), math.radians(y), math.radians(z)))

    # Dynamic slight crouch leaning forward over the right gunwale
    rot_b("Hips", 6, 0, -8)
    rot_b("Spine", 10, 0, 6)
    rot_b("Chest", 8, 0, 10)
    rot_b("Head", -14, 0, -14)
    # Arms raised cleanly out to his right side holding the Koch over the bow
    rot_b("UpperArm.L", -48, 0, -24)
    rot_b("Forearm.L", -35, 22, -48)
    rot_b("UpperArm.R", -26, 0, 22)
    rot_b("Forearm.R", -52, -16, 26)
    # Natural barefoot stance on floorboards
    rot_b("Thigh.L", -6, 0, 8)
    rot_b("Shin.L", 8, 0, 0)
    rot_b("Thigh.R", 8, 0, -9)
    rot_b("Shin.R", 6, 0, 0)

    bpy.ops.object.mode_set(mode="OBJECT")

    # Position the Koch spear cleanly out to his right side aiming down toward the Shol fish
    koch_col = bpy.data.collections.get("Asset_Koch")
    if koch_col:
        for o in koch_col.objects:
            o.location = Vector((0.36, 0.15, 1.92))
            o.rotation_euler = Euler((math.radians(-42), math.radians(8), math.radians(-30)))


def build_hero_scene():
    bpy.ops.wm.open_mainfile(filepath=ASSETS_BLEND)
    scene = bpy.context.scene

    # Hide unused asset-only props far behind/inside or move neatly into boat
    def place_col(col_name, loc, rot=(0, 0, 0), scale=(1, 1, 1)):
        c = bpy.data.collections.get(col_name)
        if not c:
            return
        for o in c.objects:
            if o.parent is None:
                o.location = Vector(loc)
                o.rotation_euler = Euler(rot)
                o.scale = Vector(scale)

    # Boat sits cleanly in water (keel submerged, floorboards DRY above waterline!)
    place_col("Asset_Nouka", (0, 0, 0.15))
    # Inside boat props: Khalui basket behind, Boitha resting across rear bench, Logi along port gunwale
    place_col("Asset_Khalui", (0.14, -1.35, 0.08), (0, 0, 0.5))
    place_col("Asset_Boitha", (-0.28, -0.65, 0.38), (math.radians(78), 0, math.radians(-22)))
    place_col("Asset_Logi", (-0.42, 0.10, 0.48), (0, 0, math.radians(-3)))
    place_col("Asset_Teta", (0.38, -0.35, 0.42), (math.radians(7), 0, math.radians(8)))

    # Hero fish swimming clearly visible just off the starboard bow!
    place_col("Asset_Fish_Shol", (1.65, 3.15, -0.06), (0, 0, math.radians(122)), (1.55, 1.55, 1.55))
    place_col("Asset_Fish_Taki", (-1.9, 4.8, -0.18), (0, 0, math.radians(-42)), (1.15, 1.15, 1.15))
    place_col("Asset_Fish_Boal", (4.2, 6.2, -0.22), (0, 0, math.radians(145)), (1.2, 1.2, 1.2))
    place_col("Asset_Fish_Punti", (2.5, 4.4, -0.15), (0, 0, math.radians(85)), (1.2, 1.2, 1.2))

    # Hide template flora at origin by moving first copies into scenic foreground framing
    place_col("Asset_Kochuripana", (-2.6, 3.1, 0.0), (0, 0, 0.4), (1.35, 1.35, 1.35))
    place_col("Asset_Shapla", (3.25, 2.75, 0.0), (0, 0, 0.8), (1.25, 1.25, 1.25))
    place_col("Asset_Palm", (-32, 58, 0.8), (0, 0, 0.5), (1.2, 1.2, 1.2))
    place_col("Asset_Bamboo", (-24, 54, 0.7), (0, 0, 0.2), (1.15, 1.15, 1.15))
    place_col("Asset_Tree", (-42, 62, 0.8), (0, 0, 0.8), (1.3, 1.3, 1.3))
    place_col("Asset_Grass", (-16, 48, 0.1), (0, 0, 0.3), (1.4, 1.4, 1.4))
    place_col("Asset_Hut", (44, 68, 1.0), (0, 0, -0.6), (1.15, 1.15, 1.15))

    pose_hero_fisherman()
    make_beel_water_and_bed()
    ring_mid = make_distant_embankment()
    make_puffy_clouds()
    setup_world_and_lighting()

    # Populate lush Kochuripana & Shapla floating patches framing the channel
    kp_spots = [
        (-3.6, 5.2, 1.45), (-2.1, 6.4, 1.25), (-5.2, 7.8, 1.6), (-4.0, 2.0, 1.1),
        (5.4, 5.4, 1.5), (4.6, 7.8, 1.35), (6.8, 9.2, 1.6), (-6.8, 11.5, 1.75),
        (8.6, 13.0, 1.8), (-11.0, 16.5, 1.9), (12.0, 18.0, 1.9),
    ]
    for i, (x, y, s) in enumerate(kp_spots):
        duplicate_collection_to_scene("Asset_Kochuripana", f"KP_{i}", (x, y, 0.0), (0, 0, i * 1.1), (s, s, s))

    sh_spots = [
        (3.8, 3.8, 1.15), (4.7, 2.3, 1.0), (-3.1, 4.1, 1.1), (2.2, 7.4, 1.05),
        (-4.8, 9.4, 1.2), (6.1, 6.9, 1.1),
    ]
    for i, (x, y, s) in enumerate(sh_spots):
        duplicate_collection_to_scene("Asset_Shapla", f"Shapla_{i}", (x, y, 0.0), (0, 0, i * 1.7), (s, s, s))

    # Populate distant treeline ringing the Beel horizon
    rng = random.Random(2026)
    for idx, co in enumerate(ring_mid):
        if co.y < -18:
            continue
        ang = math.atan2(co.y, co.x)
        r_jitter = rng.uniform(0.95, 1.15)
        tx, ty, tz = co.x * r_jitter, co.y * r_jitter, co.z - 0.15
        roll = rng.random()
        if roll < 0.25:
            duplicate_collection_to_scene("Asset_Palm", f"Palm_{idx}", (tx, ty, tz), (0, 0, ang + rng.uniform(-0.8, 0.8)),
                                          (rng.uniform(0.95, 1.35),) * 3)
        elif roll < 0.48:
            duplicate_collection_to_scene("Asset_Bamboo", f"Bamboo_{idx}", (tx, ty, tz), (0, 0, rng.uniform(0, math.tau)),
                                          (rng.uniform(0.95, 1.4),) * 3)
        else:
            duplicate_collection_to_scene("Asset_Tree", f"Tree_{idx}", (tx, ty, tz), (0, 0, rng.uniform(0, math.tau)),
                                          (rng.uniform(1.0, 1.65),) * 3)
        # Reeds along shoreline edge
        if idx % 2 == 0:
            duplicate_collection_to_scene("Asset_Grass", f"Grass_{idx}", (co.x * 0.90, co.y * 0.90, 0.05),
                                          (0, 0, rng.uniform(0, math.tau)), (1.5, 1.5, 1.4))

    # Configure render engine (EEVEE Next or Cycles CPU fast preview)
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = False
    scene.render.resolution_x = 960
    scene.render.resolution_y = 540
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0.0

    # Hero over-the-shoulder gameplay camera (matching ref image 1!)
    cam_data = bpy.data.cameras.new("Cam_Hero")
    cam_data.lens = 28
    cam_obj = bpy.data.objects.new("Cam_Hero", cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    def aim_cam(cam, pos, target):
        cam.location = Vector(pos)
        direction = Vector(target) - Vector(pos)
        cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    aim_cam(cam_obj, (-0.75, -2.55, 1.92), (0.62, 2.35, 0.65))
    bpy.ops.wm.save_as_mainfile(filepath=SCENE_BLEND)

    # Render Hero Gameplay Scene
    scene.render.filepath = os.path.join(RENDER_DIR, "hero_scene.png")
    bpy.ops.render.render(write_still=True)

    # Render Boat & Character 3/4 Showcase Angle
    aim_cam(cam_obj, (3.4, 2.6, 1.65), (0.0, 0.2, 0.65))
    scene.render.resolution_x = 800
    scene.render.resolution_y = 480
    scene.render.filepath = os.path.join(RENDER_DIR, "nouka_3quarter.png")
    bpy.ops.render.render(write_still=True)

    print("Saved master scene and rendered previews successfully!")


if __name__ == "__main__":
    build_hero_scene()

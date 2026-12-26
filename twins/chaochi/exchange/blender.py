"""Build editable Blender 5.2 scenes from the offline exchange. Run in background only."""

import argparse
from hashlib import sha256
import json
import math
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector


def curves():
    for action in bpy.data.actions:
        for layer in action.layers:
            for strip in layer.strips:
                for channels in strip.channelbags:
                    yield from channels.fcurves


def reading_track(material, archives, snapshot):
    """Select one exact atlas row per edition, accounting for Blender's inverted V axis."""
    graph = material.node_tree
    uv = graph.nodes.new('ShaderNodeTexCoord')
    shift = graph.nodes.new('ShaderNodeVectorMath')
    shift.operation = 'ADD'
    shift.name = 'Archive'
    shift.label = 'Archive • HKT'
    uv.location, shift.location = (-1550, 0), (-1330, 0)
    graph.links.new(uv.outputs['UV'], shift.inputs[0])
    for node in graph.nodes:
        if node.type == 'TEX_IMAGE':
            graph.links.new(shift.outputs[0], node.inputs['Vector'])
    value = shift.inputs[1]
    for edition in archives:
        frame = edition['frame']
        value.default_value[1] = (snapshot - frame)/len(archives)
        value.keyframe_insert(data_path='default_value', index=1, frame=frame)


def station_track(station, history):
    key = station['stationId']
    editions = history['archives']
    missing = station['status'] == 'missing'
    level = bpy.data.objects.get('Level_' + key)
    if missing != (level is None):
        raise ValueError(f'{key}: level group disagrees with the source')
    # The GLB carries one snapshot. Avoid showing stale timestamps as current
    # in Blender's properties editor when inspecting a different edition.
    for field in ('archiveAt', 'archiveCsv', 'observedAt', 'raw', 'sourceLine'):
        station['snapshot_' + field] = station[field]
        del station[field]
    for edition in editions:
        row = edition['observations'][key]
        frame = edition['frame']
        if (row['heightM'] is None) != missing:
            raise ValueError(f'{key}: changed availability in archive window')
        station['observedHHMM'] = int(row['observedAt'][11:16].replace(':', ''))
        station.keyframe_insert(data_path='["observedHHMM"]', frame=frame)
        if level is not None:
            level.location.z = row['heightM']
            level.keyframe_insert(data_path='location', index=2, frame=frame)
            station['heightM'] = row['heightM']
            station.keyframe_insert(data_path='["heightM"]', frame=frame)
    reading_track(bpy.data.materials['Reading_' + key], editions, history['snapshotFrame'])


def landscape(material):
    """Fine-scale variation and aerial perspective for the simplified regional mesh."""
    graph = material.node_tree

    def node(kind, x, y):
        n = graph.nodes.new('ShaderNode' + kind)
        n.location = (x, y)
        return n

    shader = next(n for n in graph.nodes if n.type == 'BSDF_PRINCIPLED')
    point = node('NewGeometry', -1520, -430)
    view = node('CameraData', -860, 390)
    if material.name == 'Terrain':
        grain = node('TexNoise', -1100, -450)
        grain.inputs['Scale'].default_value = .095
        grain.inputs['Detail'].default_value = 7
        grain.inputs['Roughness'].default_value = .70
        graph.links.new(point.outputs['Position'], grain.inputs['Vector'])
        pigment = node('ValToRGB', -840, -450)
        low, high = pigment.color_ramp.elements
        low.position, low.color = .31, (.16, .34, .46, 1)
        high.position, high.color = .69, (1.54, 1.52, .62, 1)
        graph.links.new(grain.outputs['Fac'], pigment.inputs[0])
        tint = node('MixRGB', -510, -100)
        tint.blend_type = 'MULTIPLY'
        tint.inputs[0].default_value = 1
        color = shader.inputs['Base Color']
        graph.links.new(color.links[0].from_socket, tint.inputs[1])
        graph.links.new(pigment.outputs[0], tint.inputs[2])
        graph.links.new(tint.outputs[0], color)
        relief = node('Bump', -490, -510)
        relief.inputs['Strength'].default_value = .68
        relief.inputs['Distance'].default_value = 3.1
        graph.links.new(grain.outputs['Fac'], relief.inputs['Height'])
        graph.links.new(relief.outputs['Normal'], shader.inputs['Normal'])
    else:
        # Faint, illustrative facade rhythm. Project along each wall instead of
        # using a single world axis. Roofs land on the neutral stripe at U=0.
        tangent = node('VectorMath', -1310, -720)
        tangent.operation = 'CROSS_PRODUCT'
        graph.links.new(point.outputs['Position'], tangent.inputs[0])
        graph.links.new(point.outputs['Normal'], tangent.inputs[1])
        along = node('SeparateXYZ', -1110, -690)
        elevation = node('SeparateXYZ', -1310, -410)
        graph.links.new(tangent.outputs[0], along.inputs[0])
        graph.links.new(point.outputs['Position'], elevation.inputs[0])
        vertical = node('Math', -1110, -400)
        vertical.operation = 'MULTIPLY'
        vertical.inputs[1].default_value = .43
        graph.links.new(elevation.outputs['Z'], vertical.inputs[0])
        uv = node('CombineXYZ', -910, -500)
        graph.links.new(along.outputs['Z'], uv.inputs['X'])
        graph.links.new(vertical.outputs[0], uv.inputs['Y'])
        panes = node('TexBrick', -710, -470)
        panes.offset = 0
        panes.inputs[1].default_value = (.36, .47, .54, 1)
        panes.inputs[2].default_value = (.63, .73, .79, 1)
        panes.inputs[3].default_value = (1, 1, 1, 1)
        panes.inputs['Scale'].default_value = 1
        panes.inputs['Mortar Size'].default_value = .245
        panes.inputs['Brick Width'].default_value = 1.94
        panes.inputs['Row Height'].default_value = 1.39
        graph.links.new(uv.outputs[0], panes.inputs[0])
        fade = node('MapRange', -680, -60)
        fade.inputs['From Min'].default_value = 200
        fade.inputs['From Max'].default_value = 1250
        fade.inputs['To Min'].default_value = .84
        fade.inputs['To Max'].default_value = 0
        graph.links.new(view.outputs['View Distance'], fade.inputs[0])
        tint = node('MixRGB', -350, -200)
        tint.blend_type = 'MULTIPLY'
        color = shader.inputs['Base Color']
        graph.links.new(fade.outputs[0], tint.inputs[0])
        graph.links.new(color.links[0].from_socket, tint.inputs[1])
        graph.links.new(panes.outputs[0], tint.inputs[2])
        graph.links.new(tint.outputs[0], color)

    # Fade with distance at ground level only. Leave the regional overview clear.
    camera = node('VectorTransform', -1080, 720)
    camera.vector_type = 'POINT'
    camera.convert_from, camera.convert_to = 'CAMERA', 'WORLD'
    coords = node('SeparateXYZ', -860, 720)
    graph.links.new(camera.outputs[0], coords.inputs[0])
    height = node('MapRange', -620, 760)
    height.inputs['From Max'].default_value = 2000
    height.inputs['To Min'].default_value = 1
    height.inputs['To Max'].default_value = 0
    graph.links.new(coords.outputs['Z'], height.inputs[0])
    distance = node('MapRange', -620, 380)
    distance.inputs['From Min'].default_value = 120
    distance.inputs['From Max'].default_value = 2850
    distance.inputs['To Max'].default_value = .57
    graph.links.new(view.outputs['View Distance'], distance.inputs[0])
    mask = node('Math', -390, 650)
    mask.operation = 'MULTIPLY'
    graph.links.new(height.outputs[0], mask.inputs[0])
    graph.links.new(distance.outputs[0], mask.inputs[1])
    mist = node('Emission', -150, 380)
    mist.inputs['Color'].default_value = (.38, .63, .89, 1)
    mix = node('MixShader', 200, 340)
    graph.links.new(mask.outputs[0], mix.inputs[0])
    graph.links.new(shader.outputs[0], mix.inputs[1])
    graph.links.new(mist.outputs[0], mix.inputs[2])
    output = next(n for n in graph.nodes if n.type == 'OUTPUT_MATERIAL')
    output.location = (430, 320)
    graph.links.new(mix.outputs[0], output.inputs['Surface'])


def horizon(material):
    """Roll off the finite survey footprint into a common marine haze."""
    graph = material.node_tree
    surface = next(n for n in graph.nodes if n.type == 'OUTPUT_MATERIAL')
    base = surface.inputs['Surface'].links[0].from_socket
    camera = graph.nodes.new('ShaderNodeCameraData')
    fade = graph.nodes.new('ShaderNodeMapRange')
    mist = graph.nodes.new('ShaderNodeEmission')
    mix = graph.nodes.new('ShaderNodeMixShader')
    camera.location, fade.location = (130, 930), (350, 920)
    mist.location, mix.location = (350, 540), (590, 390)
    surface.location = (810, 370)
    fade.interpolation_type = 'SMOOTHSTEP'
    fade.inputs['From Min'].default_value = 50500
    fade.inputs['From Max'].default_value = 81700
    graph.links.new(camera.outputs['View Z Depth'], fade.inputs[0])

    # Identical viewing directions on the city, water and relief must meet
    # the same cloud bank at infinity, even when the camera is moved.
    def sky(kind, x, y):
        n = graph.nodes.new('ShaderNode' + kind)
        n.location = (x, y)
        return n

    incoming = sky('NewGeometry', -1230, 1550).outputs['Incoming']
    direction = sky('SeparateXYZ', -970, 1390)
    graph.links.new(incoming, direction.inputs[0])
    ramp = sky('ValToRGB', -670, 1250)
    blue, pearl = ramp.color_ramp.elements
    blue.position, blue.color = .052, (.18, .36, .59, 1)
    pearl.position, pearl.color = .296, (.77, 1, 1.16, 1)
    graph.links.new(direction.outputs['Z'], ramp.inputs[0])
    cloud = sky('TexNoise', -970, 1880)
    cloud.inputs['Scale'].default_value = 5.3
    cloud.inputs['Detail'].default_value = 6
    cloud.inputs['Roughness'].default_value = .64
    graph.links.new(incoming, cloud.inputs['Vector'])
    cover = sky('MapRange', -650, 1790)
    cover.inputs['From Min'].default_value = .502
    cover.inputs['From Max'].default_value = .692
    cover.inputs['To Max'].default_value = .60
    graph.links.new(cloud.outputs['Fac'], cover.inputs[0])
    tint = sky('MixRGB', -300, 1230)
    tint.inputs[2].default_value = (1.14, 1.36, 1.5, 1)
    graph.links.new(cover.outputs[0], tint.inputs[0])
    graph.links.new(ramp.outputs[0], tint.inputs[1])
    graph.links.new(tint.outputs[0], mist.inputs['Color'])
    graph.links.new(fade.outputs[0], mix.inputs[0])
    graph.links.new(base, mix.inputs[1])
    graph.links.new(mist.outputs[0], mix.inputs[2])
    graph.links.new(mix.outputs[0], surface.inputs['Surface'])


def daylight(scene):
    # Static gradients and high clouds, independent of the observation track.
    scene.world = bpy.data.worlds.new('Pearl sky')
    world = scene.world.node_tree
    coord = world.nodes.new('ShaderNodeTexCoord')
    xyz = world.nodes.new('ShaderNodeSeparateXYZ')
    ramp = world.nodes.new('ShaderNodeValToRGB')
    coord.location, xyz.location, ramp.location = (-950, 0), (-720, 0), (-500, 0)
    colors = ramp.color_ramp.elements
    colors[0].color = (.75, .95, 1.14, 1)
    colors[1].position = .35
    colors[1].color = (.11, .35, .81, 1)
    world.links.new(coord.outputs['Generated'], xyz.inputs[0])
    world.links.new(xyz.outputs['Z'], ramp.inputs[0])
    cloud = world.nodes.new('ShaderNodeTexNoise')
    cloud.location = (-720, 430)
    cloud.inputs['Scale'].default_value = 3.4
    cloud.inputs['Detail'].default_value = 6
    cloud.inputs['Roughness'].default_value = .67
    world.links.new(coord.outputs['Generated'], cloud.inputs['Vector'])
    cover = world.nodes.new('ShaderNodeMapRange')
    cover.location = (-500, 430)
    cover.inputs['From Min'].default_value = .50
    cover.inputs['From Max'].default_value = .72
    cover.inputs['To Max'].default_value = .87
    world.links.new(cloud.outputs['Fac'], cover.inputs[0])
    sky = world.nodes.new('ShaderNodeMixRGB')
    sky.location = (-220, 285)
    sky.inputs[2].default_value = (1.48, 1.56, 1.61, 1)
    world.links.new(cover.outputs[0], sky.inputs[0])
    world.links.new(ramp.outputs[0], sky.inputs[1])
    world.links.new(sky.outputs[0], world.nodes['Background'].inputs['Color'])
    scene.view_settings.look = 'AgX - Medium High Contrast'
    scene.view_settings.exposure = .33
    light = bpy.data.lights.new('Daylight', 'SUN')
    light.energy, light.angle = 4.7, math.radians(3.5)
    light.color = (1, .87, .66)
    sun = bpy.data.objects.new('Daylight', light)
    scene.collection.objects.link(sun)
    sun.rotation_euler = (math.radians(34), math.radians(-35),
                          math.radians(-12) - scene.get('toRegionYawRad', 0))


def surface_detail(material):
    """Bump normals and paint variation only, never move the gauge or measured surface."""
    graph = material.node_tree
    shader = next(node for node in graph.nodes if node.type == 'BSDF_PRINCIPLED')
    if material.name == 'Light':
        shader.inputs['Emission Color'].default_value = (1, .63, .24, 1)
        shader.inputs['Emission Strength'].default_value = 2.7
        return
    if material.name == 'Staff':
        # A soft fill that respects the original ink and enamel, including shaded piers.
        color = shader.inputs['Base Color'].links[0].from_socket
        graph.links.new(color, shader.inputs['Emission Color'])
        shader.inputs['Emission Strength'].default_value = .25
        return
    point = graph.nodes.new('ShaderNodeTexCoord')
    point.location = (-1480, -530)

    def relief(frequency, strength, distance, y, base=None):
        scale = graph.nodes.new('ShaderNodeVectorMath')
        scale.operation = 'MULTIPLY'
        scale.inputs[1].default_value = frequency
        noise = graph.nodes.new('ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value = 1
        noise.inputs['Detail'].default_value = 3
        bump = graph.nodes.new('ShaderNodeBump')
        bump.inputs['Strength'].default_value = strength
        bump.inputs['Distance'].default_value = distance
        for i, node in enumerate([scale, noise, bump]):
            node.location = (-1240 + i*260, y)
        graph.links.new(point.outputs['Object'], scale.inputs[0])
        graph.links.new(scale.outputs[0], noise.inputs['Vector'])
        graph.links.new(noise.outputs['Fac'], bump.inputs['Height'])
        if base:
            graph.links.new(base, bump.inputs['Normal'])
        graph.links.new(bump.outputs['Normal'], shader.inputs['Normal'])
        return noise.outputs['Fac'], bump.outputs['Normal']

    if material.name == 'Water':
        shader.inputs['IOR'].default_value = 1.335
        shader.inputs['Roughness'].default_value = .078
        shader.inputs['Coat Weight'].default_value = .19
        shader.inputs['Coat Roughness'].default_value = .095
        noise, waves = relief((.86, 3.7, 0), .49, .058, -520)
        relief((2.1, 12.3, 0), .30, .014, -950, waves)
        dark, light = (.23, .36, .54, 1), (.65, .84, 1, 1)
    else:
        settings = dict(Wood=((21, 2, 9), .004), Concrete=((42, 42, 42), .003),
                        Metal=((46, 6, 3), .0005), Paint=((23, 23, 23), .001))
        frequency, depth = settings[material.name]
        noise, _ = relief(frequency, .44, depth, -540)
        dark, light = (.50, .52, .56, 1), (1.27, 1.21, 1.09, 1)
    pigment = graph.nodes.new('ShaderNodeValToRGB')
    pigment.location = (-700, -100)
    low, high = pigment.color_ramp.elements
    low.position, low.color = .25, dark
    high.position, high.color = .75, light
    graph.links.new(noise, pigment.inputs[0])
    shade = graph.nodes.new('ShaderNodeMixRGB')
    shade.location, shade.blend_type = (-340, -80), 'MULTIPLY'
    shade.inputs[0].default_value = {'Wood': .63, 'Water': 1}.get(material.name, .24)
    color = shader.inputs['Base Color']
    graph.links.new(color.links[0].from_socket, shade.inputs[1])
    graph.links.new(pigment.outputs[0], shade.inputs[2])
    graph.links.new(shade.outputs[0], color)


def build(root, stem, history, target):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    source = root / (stem + '.glb')
    if 'FINISHED' not in bpy.ops.import_scene.gltf(filepath=str(source), import_pack_images=True):
        raise RuntimeError(f'{source}: import failed')
    scene.unit_settings.system = 'METRIC'
    scene['up'] = '+Z'
    if stem == 'chaochi':
        scene['north'] = '+Y'
    scene['glbSHA256'] = sha256(source.read_bytes()).hexdigest()
    scene.render.resolution_x, scene.render.resolution_y = 1920, 1080
    scene.render.resolution_percentage = 100
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 16
    scene.cycles.max_bounces = 4
    scene.cycles.use_denoising = True
    scene.render.fps = 1
    scene.frame_start, scene.frame_end = 1, len(history['archives'])
    for edition in history['archives']:
        label = edition['version'][11:16]
        frame = edition['frame']
        scene.timeline_markers.new(label + ' HKT', frame=frame)
        scene['archiveHHMM'] = int(label.replace(':', ''))
        scene.keyframe_insert(data_path='["archiveHHMM"]', frame=frame)
    scene['archiveDate'] = '2025-09-24 HKT (UTC+08:00)'
    for obj in scene.objects:
        if 'stationId' in obj:
            station_track(obj, history)
    # Python's keyframe_insert does not honor the editor's insertion preference.
    # Identity, time, label UV and water position must all switch on the same frame.
    for curve in curves():
        for point in curve.keyframe_points:
            point.interpolation = 'CONSTANT'
        curve.update()
    scene.frame_set(history['snapshotFrame'])
    for path in ('README.md', 'history.json', 'manifest.json', 'geo/sources.json'):
        if (root / path).exists():
            bpy.data.texts.new(path).write((root / path).read_text('utf8'))
    daylight(scene)
    for material in bpy.data.materials:
        if material.name in ('Terrain', 'City'):
            landscape(material)
        elif material.name in ('Water', 'Wood', 'Metal', 'Paint', 'Concrete', 'Light', 'Staff'):
            surface_detail(material)
        if stem == 'chaochi' and material.name in ('Terrain', 'City', 'Water'):
            horizon(material)
    bpy.ops.object.select_all(action='DESELECT')
    camera = bpy.data.objects['Overview' if stem == 'chaochi' else 'Walk_' + stem]
    scene.camera = camera
    bpy.context.view_layer.objects.active = camera
    for area in bpy.context.screen.areas:
        if area.type != 'VIEW_3D':
            continue
        view = area.spaces.active
        view.clip_start = .035 if stem != 'chaochi' else 5
        view.clip_end = 600000 if stem == 'chaochi' else 65000
        view.region_3d.view_distance = 40 if stem != 'chaochi' else 60000
        view.region_3d.view_perspective = 'CAMERA'
        view.shading.type = 'MATERIAL'
        view.shading.use_scene_lights = True
        view.shading.use_scene_world = True
        view.shading.studiolight_background_alpha = 1
        view.overlay.show_overlays = False
    if 'FINISHED' not in bpy.ops.wm.save_as_mainfile(filepath=str(target), compress=True):
        raise RuntimeError(f'{target}: save failed')


def check(root, stem, history, target):
    """Reopen the portable file and sample fractional frames, including the 10:40 cut."""
    bpy.ops.wm.open_mainfile(filepath=str(target))
    scene = bpy.context.scene
    objects = bpy.data.objects
    keys = [s['id'] for s in history['stations']] if stem == 'chaochi' else [stem]
    if (scene['glbSHA256'] != sha256((root / (stem + '.glb')).read_bytes()).hexdigest()
            or len(bpy.data.cameras) != 4*len(keys) + int(stem == 'chaochi')
            or scene.frame_current != history['snapshotFrame']
            or any(not i.packed_file for i in bpy.data.images if i.source == 'FILE')
            or any(p.interpolation != 'CONSTANT' for c in curves() for p in c.keyframe_points)):
        raise ValueError(f'{stem}: broken camera, snapshot, image or step track')
    for edition in history['archives']:
        frame = edition['frame']
        scene.frame_set(frame, subframe=.5)
        if scene['archiveHHMM'] != int(edition['file'][:4]):
            raise ValueError(f'{stem}: wrong edition at frame {frame}')
        for key in keys:
            row = edition['observations'][key]
            station = objects['Station_' + key]
            level = objects.get('Level_' + key)
            meter = row['heightM']
            reading = objects['Reading_' + key]
            shift = reading.active_material.node_tree.nodes['Archive'].inputs[1].default_value[1]
            if (station['observedHHMM'] != int(row['observedAt'][11:16].replace(':', ''))
                    or abs(shift - (history['snapshotFrame'] - frame)/len(history['archives'])) > 1e-5):
                raise ValueError(f'{key}: incorrect timestamp or atlas row at frame {frame}')
            if meter is None:
                if level or 'Staff_' + key in objects or station.get('heightM') is not None:
                    raise ValueError(f'{key}: spurious measurement')
            elif (abs(level.location.z-meter) > 1e-5 or abs(station['heightM']-meter) > 1e-5
                  or reading.parent != level or objects['Indicator_' + key].parent != level):
                raise ValueError(f'{key}: incorrect waterline at frame {frame}')
            camera = objects['Close_' + key]
            for corner in reading.bound_box:
                world = reading.matrix_world @ Vector(corner)
                u, v, depth = world_to_camera_view(scene, camera, world)
                if not (0 < u < 1 and 0 < v < 1 and depth > 0):
                    raise ValueError(f'{key}: reading outside close camera')
    print(f'{stem}: packed assets, cameras and all seven stepped editions verified')


def main():
    if not bpy.app.background:
        raise RuntimeError('Use a separate background process to protect open scenes')
    parser = argparse.ArgumentParser()
    parser.add_argument('--check-only', action='store_true')
    parser.add_argument('folder', type=Path)
    parser.add_argument('scenes', nargs='*')
    args = parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    root = args.folder.resolve()
    history = json.loads((root / 'history.json').read_bytes())
    names = ['chaochi'] + [s['id'] for s in history['stations']]
    for stem in args.scenes or names:
        if stem not in names or not stem.replace('_', '').isalnum():
            raise ValueError(f'Unknown scene {stem}')
        target = root / (stem + '.blend')
        if args.check_only:
            check(root, stem, history, target)
            continue
        with TemporaryDirectory(dir=root) as folder:
            staged = Path(folder) / target.name
            build(root, stem, history, staged)
            check(root, stem, history, staged)
            staged.replace(target)


if __name__ == '__main__':
    main()

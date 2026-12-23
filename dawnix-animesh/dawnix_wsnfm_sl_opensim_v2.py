import bpy, math, os
from mathutils import Vector

# DAWNIX WSNFM v2 - Second Life / OpenSimulator Animesh production seed
# Builds real mesh objects, a compatible mBone-named skeleton, rigid skin weights,
# an idle animation, and saves a .blend. It attempts .dae export when Blender's
# COLLADA exporter is available.

OUT_DIR = os.path.dirname(os.path.abspath(__file__)) if '__file__' in globals() else bpy.path.abspath('//')
BLEND_OUT = os.path.join(OUT_DIR, 'Dawnix_WSNFM_SL_OpenSim_v2.blend')
DAE_OUT = os.path.join(OUT_DIR, 'Dawnix_WSNFM_SL_OpenSim_v2.dae')

# ---------- clean scene ----------
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)

# ---------- materials ----------
def material(name, rgb, metallic=0.0, rough=0.3, glow=None, strength=0.0):
    m=bpy.data.materials.new(name); m.use_nodes=True
    b=m.node_tree.nodes.get('Principled BSDF')
    b.inputs['Base Color'].default_value=(*rgb,1)
    b.inputs['Metallic'].default_value=metallic
    b.inputs['Roughness'].default_value=rough
    if glow:
        b.inputs['Emission Color'].default_value=(*glow,1)
        b.inputs['Emission Strength'].default_value=strength
    return m
WHITE=material('MAT_PearlWhite',(0.78,0.82,0.90),0.35,0.22)
SCREEN=material('MAT_ScreenGlass',(0.003,0.006,0.02),0.35,0.08)
JOINT=material('MAT_JointBlack',(0.01,0.015,0.035),0.65,0.20)
BLUE=material('MAT_ElectricBlue',(0.01,0.16,0.95),0.45,0.18,(0.01,0.12,1.0),3.0)
VIOLET=material('MAT_VioletGlow',(0.55,0.02,0.95),0.1,0.16,(0.75,0.03,1.0),6.0)
PINK=material('MAT_HeartGlow',(1.0,0.08,0.55),0.1,0.16,(1.0,0.03,0.55),7.0)

# ---------- geometry helpers ----------
def finish(obj, name, mat):
    obj.name=name
    for poly in obj.data.polygons: poly.use_smooth=True
    obj.data.materials.append(mat)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return obj

def uv(name, loc, scale, mat, seg=32, rings=20):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, location=loc)
    o=bpy.context.object; o.scale=scale
    return finish(o,name,mat)

def cube(name, loc, scale, mat, bevel=.12):
    bpy.ops.mesh.primitive_cube_add(location=loc)
    o=bpy.context.object; o.scale=scale
    finish(o,name,mat)
    mod=o.modifiers.new('Bevel','BEVEL'); mod.width=bevel; mod.segments=3
    bpy.context.view_layer.objects.active=o; bpy.ops.object.modifier_apply(modifier=mod.name)
    return o

def torus(name, loc, major, minor, mat, rot=(0,0,0), scale=(1,1,1)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=32, minor_segments=12, location=loc, rotation=rot)
    o=bpy.context.object; o.scale=scale
    return finish(o,name,mat)

def heart_mesh(name, loc, size, depth, mat):
    verts=[]; faces=[]; n=48
    for z in (-depth/2,depth/2):
        for i in range(n):
            t=2*math.pi*i/n
            x=(16*math.sin(t)**3)/16*size
            y=(13*math.cos(t)-5*math.cos(2*t)-2*math.cos(3*t)-math.cos(4*t))/16*size
            verts.append((x,z,y))
    for i in range(n):
        j=(i+1)%n; faces.append((i,j,n+j,n+i))
    faces.append(tuple(range(n-1,-1,-1))); faces.append(tuple(range(n,2*n)))
    me=bpy.data.meshes.new(name+'Mesh'); me.from_pydata(verts,[],faces); me.update()
    o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o); o.location=loc; me.materials.append(mat)
    for poly in me.polygons: poly.use_smooth=True
    return o

def smile_mesh(name, loc, mat):
    curve=bpy.data.curves.new(name+'Curve','CURVE'); curve.dimensions='3D'; curve.bevel_depth=.035; curve.bevel_resolution=3
    sp=curve.splines.new('BEZIER'); sp.bezier_points.add(2)
    pts=[(-.25,-.02,.10),(0,-.04,0),(.25,-.02,.10)]
    for bp,co in zip(sp.bezier_points,pts): bp.co=co; bp.handle_left_type='AUTO'; bp.handle_right_type='AUTO'
    o=bpy.data.objects.new(name,curve); bpy.context.collection.objects.link(o); o.location=loc; curve.materials.append(mat)
    bpy.context.view_layer.objects.active=o; o.select_set(True); bpy.ops.object.convert(target='MESH'); o.select_set(False)
    return o

parts=[]
def add(obj,bone): parts.append((obj,bone)); return obj

# Model faces -Y in Blender. Entire export root rotates +90 degrees so SL faces +X.
add(uv('BodyShell',(0,0,2.75),(1.05,.72,1.15),WHITE),'mTorso')
add(uv('PelvisShell',(0,0,1.72),(.70,.53,.50),WHITE),'mPelvis')
add(uv('NeckJoint',(0,0,3.88),(.27,.27,.22),JOINT),'mNeck')
add(uv('HeadShell',(0,0,4.85),(1.46,.98,1.10),WHITE),'mHead')
add(uv('FaceScreen',(0,-.83,4.82),(1.20,.15,.76),SCREEN),'mHead')
add(cube('CrownAccent',(0,-.05,5.86),(.50,.32,.075),BLUE,.10),'mHead')
for sx in (-1,1):
    side='Left' if sx<0 else 'Right'
    add(torus('EarRing'+side,(sx*1.38,-.02,4.86),.29,.09,BLUE,(math.radians(90),0,0),(1,1,.72)),'mHead')
    add(uv('EarCore'+side,(sx*1.39,-.08,4.86),(.18,.10,.18),VIOLET,24,14),'mHead')
    add(uv('Eye'+side,(sx*.43,-.98,5.02),(.23,.04,.19),VIOLET,24,14),'mHead')
add(smile_mesh('Smile',(0,-1.00,4.61),VIOLET),'mHead')
add(heart_mesh('HeartCore',(0,-.74,2.80),.43,.10,PINK),'mChest')

for sx,label in ((-1,'Left'),(1,'Right')):
    add(uv(label+'Shoulder',(sx*1.08,0,3.28),(.38,.39,.39),WHITE),'mCollar'+label)
    add(uv(label+'UpperArm',(sx*1.34,0,2.82),(.31,.32,.54),WHITE),'mShoulder'+label)
    add(uv(label+'Elbow',(sx*1.39,0,2.34),(.23,.24,.24),JOINT),'mElbow'+label)
    add(uv(label+'ForeArm',(sx*1.43,0,1.96),(.31,.32,.46),WHITE),'mWrist'+label)
    add(uv(label+'Hand',(sx*1.45,-.02,1.57),(.28,.28,.31),JOINT),'mWrist'+label)
    add(uv(label+'Hip',(sx*.55,0,1.56),(.28,.29,.29),JOINT),'mHip'+label)
    add(uv(label+'Thigh',(sx*.59,0,1.08),(.42,.43,.55),WHITE),'mKnee'+label)
    add(uv(label+'Knee',(sx*.60,-.06,.62),(.26,.27,.27),JOINT),'mKnee'+label)
    add(uv(label+'Shin',(sx*.61,0,.28),(.41,.44,.45),WHITE),'mAnkle'+label)
    add(uv(label+'Foot',(sx*.62,-.18,-.10),(.52,.67,.32),WHITE),'mFoot'+label)
    add(cube(label+'ToeGlow',(sx*.62,-.73,-.10),(.33,.06,.06),BLUE,.05),'mFoot'+label)

# ---------- SL/OpenSim mBone armature ----------
bpy.ops.object.armature_add(enter_editmode=True, location=(0,0,0))
rig=bpy.context.object; rig.name='Dawnix_SL_Armature'; arm=rig.data; arm.name='Dawnix_SL_Skeleton'
def eb(name,h,t,parent=None):
    b=arm.edit_bones.get(name) or arm.edit_bones.new(name); b.head=h; b.tail=t
    if parent: b.parent=arm.edit_bones.get(parent)
    return b
base=arm.edit_bones[0]; base.name='mPelvis'; base.head=(0,0,1.25); base.tail=(0,0,1.85)
eb('mTorso',(0,0,1.65),(0,0,2.75),'mPelvis')
eb('mChest',(0,0,2.65),(0,0,3.55),'mTorso')
eb('mNeck',(0,0,3.50),(0,0,4.15),'mChest')
eb('mHead',(0,0,4.05),(0,0,5.45),'mNeck')
for sx,label in ((-1,'Left'),(1,'Right')):
    eb('mCollar'+label,(0,0,3.40),(sx*.72,0,3.42),'mChest')
    eb('mShoulder'+label,(sx*.72,0,3.42),(sx*1.36,0,2.65),'mCollar'+label)
    eb('mElbow'+label,(sx*1.36,0,2.65),(sx*1.43,0,1.95),'mShoulder'+label)
    eb('mWrist'+label,(sx*1.43,0,1.95),(sx*1.46,0,1.48),'mElbow'+label)
    eb('mHip'+label,(sx*.30,0,1.48),(sx*.59,0,.90),'mPelvis')
    eb('mKnee'+label,(sx*.59,0,.90),(sx*.61,0,.35),'mHip'+label)
    eb('mAnkle'+label,(sx*.61,0,.35),(sx*.62,0,-.08),'mKnee'+label)
    eb('mFoot'+label,(sx*.62,0,-.08),(sx*.62,-.72,-.08),'mAnkle'+label)
bpy.ops.object.mode_set(mode='OBJECT')
rig.show_in_front=True
rig.rotation_euler[2]=math.radians(90)  # Blender -Y front -> SL +X front
bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

# ---------- rigid skinning and armature modifiers ----------
# Each mechanical part is fully weighted to one SL-compatible mBone.
for obj,bone in parts:
    vg=obj.vertex_groups.new(name=bone)
    if obj.type=='MESH': vg.add(list(range(len(obj.data.vertices))),1.0,'REPLACE')
    mod=obj.modifiers.new('SL_Armature','ARMATURE'); mod.object=rig; mod.use_deform_preserve_volume=False
    obj.parent=rig
    obj.matrix_parent_inverse=rig.matrix_world.inverted()

# ---------- compact idle animation ----------
scene=bpy.context.scene; scene.frame_start=1; scene.frame_end=60; scene.render.fps=30
bpy.context.view_layer.objects.active=rig; rig.select_set(True); bpy.ops.object.mode_set(mode='POSE')
for f,zrot in ((1,0.0),(30,math.radians(2.5)),(60,0.0)):
    rig.pose.bones['mChest'].rotation_mode='XYZ'; rig.pose.bones['mChest'].rotation_euler[1]=zrot
    rig.pose.bones['mChest'].keyframe_insert('rotation_euler',frame=f)
for f,rot in ((1,0.0),(30,math.radians(-3.0)),(60,0.0)):
    rig.pose.bones['mHead'].rotation_mode='XYZ'; rig.pose.bones['mHead'].rotation_euler[2]=rot
    rig.pose.bones['mHead'].keyframe_insert('rotation_euler',frame=f)
bpy.ops.object.mode_set(mode='OBJECT')
if rig.animation_data and rig.animation_data.action:
    rig.animation_data.action.name='Dawnix_Idle_2s'

# ---------- validation metadata ----------
rig['target']='Second Life Animesh and OpenSimulator Animesh'
rig['export_format']='COLLADA DAE rigged mesh; animations uploaded separately'
rig['orientation']='SL forward +X after applied armature rotation'
rig['weighting']='Rigid mechanical weighting, one bone influence per part'
rig['note']='Final upload must be tested in the target viewer/grid. Platform support and limits vary.'

# ---------- preview ----------
bpy.ops.mesh.primitive_plane_add(size=20, location=(0,0,-.43)); ground=bpy.context.object; ground.name='PREVIEW_ONLY_Ground'; ground.data.materials.append(JOINT); ground.hide_render=True
bpy.ops.object.camera_add(location=(8,-13,5.5)); cam=bpy.context.object; cam.name='PREVIEW_ONLY_Camera'; scene.camera=cam
cam.rotation_euler=(Vector((0,0,2.6))-cam.location).to_track_quat('-Z','Y').to_euler()
for loc,color,power,size in [((4,-5,8),(1,.55,.35),900,5),((-4,-2,5),(.25,.05,1),700,4),((0,3,6),(.02,.2,1),800,3)]:
    bpy.ops.object.light_add(type='AREA',location=loc); l=bpy.context.object; l.name='PREVIEW_ONLY_Light'; l.data.energy=power; l.data.color=color; l.data.shape='DISK'; l.data.size=size
scene.render.engine='BLENDER_EEVEE_NEXT'; scene.render.resolution_x=1024; scene.render.resolution_y=1024; scene.render.film_transparent=True

# ---------- save and DAE export attempt ----------
bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
# Exclude preview-only objects and select rig + skinned meshes.
bpy.ops.object.select_all(action='DESELECT'); rig.select_set(True)
for obj,_ in parts: obj.select_set(True)
bpy.context.view_layer.objects.active=rig
try:
    bpy.ops.wm.collada_export(filepath=DAE_OUT, selected=True, apply_modifiers=True, export_mesh_type_selection='view', include_armatures=True, include_children=True)
    print('DAE exported:',DAE_OUT)
except Exception as exc:
    print('DAE exporter unavailable or options differ:',exc)
    print('Use File > Export > Collada and the Second Life Rigged preset if available.')
print('BLEND saved:',BLEND_OUT)

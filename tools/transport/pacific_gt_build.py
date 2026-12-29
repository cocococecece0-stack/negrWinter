import bpy, sys
from pathlib import Path
from collections import defaultdict
from hashlib import sha256
from mathutils import Matrix, Vector
src,out=map(Path,sys.argv[sys.argv.index('--')+1:][:2]);out.mkdir(parents=True,exist_ok=True)
assert sha256(src.read_bytes()).hexdigest()=='c272098089d78c5cd9fd9f24ff50ee8acf8d932c55f2d55fc10adb6c8998966b'
Y=2.63/2.799
F=Matrix(((-.925,0,0,0),(0,-Y,0,1.35-1.485*Y),(0,0,1.14,.445-.384*1.14),(0,0,0,1)))
W={'WheelFrontL':('WheelLF',(-.905,1.35,.445)),'WheelRearL':('WheelLR',(-.905,-1.28,.445)),'WheelFrontR':('WheelRF',(.905,1.35,.445)),'WheelRearR':('WheelRR',(.905,-1.28,.445))}
D={'BodyDoorLColor1':'DoorL','BodyDoorRColor1':'DoorR'}
N={'Material_2':'Pacific Rubber Trim','Glass':'Pacific Glazing','Paint 1 Carmine':'Pacific Paint','Paint 2 Carmine':'Pacific Lower Paint','Brakelight':'Pacific Brake Light','Headlight':'Pacific Headlight','Dashboard':'Pacific Instruments','Interior 3 Carmine':'Pacific Saddle Leather','License':'Pacific Plate'}
def set_input(m,k,v):
 s=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED').inputs[k]
 for link in list(s.links): m.node_tree.links.remove(link)
 s.default_value=v
def materials(tier):
 for m in bpy.data.materials:
  k=m.name;m.name=N.get(k,k)
  if k in {'Material_2','Hardware','Mirror','Brake','Rim1','Rim2'}:
   set_input(m,'Emission Color',(0,0,0,1));set_input(m,'Emission Strength',0)
  vals={'License':{'Base Color':(.52,.51,.49,1)},'Tireside':{'Base Color':(.018,.019,.020,1),'Roughness':.81},
  'Paint 1 Carmine':{'Base Color':(.042,.182,.20,1),'Metallic':.66,'Roughness':.26,'Coat Weight':.45,'Coat Roughness':.19},
  'Paint 2 Carmine':{'Base Color':(.068,.075,.084,1),'Metallic':.43,'Roughness':.34},
  'Interior 1':{'Base Color':(.073,.062,.055,1),'Roughness':.62},'Interior 2':{'Base Color':(.068,.057,.048,1),'Roughness':.69},
  'Interior 3 Carmine':{'Base Color':(.27,.101,.056,1),'Roughness':.57},'Dashboard':{'Emission Strength':.55},
  'Headlight':{'Base Color':(.20,.24,.29,1),'Emission Strength':.8},'Brakelight':{'Base Color':(.28,.025,.035,1),'Emission Strength':1.4},
  'Glass':{'Transmission Weight':0.,'Base Color':(.44,.53,.60,1),'Alpha':.16,'Roughness':.108}}.get(k,{})
  for key,value in vals.items():set_input(m,key,value)
  if tier=='far':
   for node in list(m.node_tree.nodes):
    if node.type=='TEX_IMAGE':m.node_tree.nodes.remove(node)
 if tier=='mobile':
  for im in bpy.data.images:
   if im.has_data and max(im.size)>1024:
    sc=1024/max(im.size);im.scale(round(im.size[0]*sc),round(im.size[1]*sc));im.pack()
def target(name,count,tier):
 if tier=='far':return min(count,max(20,int(.031*count))) if 'Rim' not in name else 370
 if tier=='pc':
  if 'Wipers' in name:return 800
  if 'Rim' in name:return 3500
  if 'BrakePad' in name:return 450
  return max(80,int((.35 if name in {'BodyHood','BodyRearPanelsColor1','BodyPanelsColor2','BodyPillars'} else .68)*count))
 if 'Wipers' in name:return 365
 if 'Rim' in name:return 900
 if 'BrakePad' in name:return 115
 if 'BrakeDisc' in name:return 96
 if 'Window' in name or 'Windshield' in name:return 290
 if name in {'BodyHood','BodyRearPanelsColor1','BodyPanelsColor2','BodyPillars'}:return int(.106*count)
 return max(52,int(.18*count))
def build(tier):
 bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(src.resolve()),import_pack_images=True);bpy.context.view_layer.update()
 original=list(bpy.context.scene.objects); by={o.name:o.matrix_world.copy() for o in original}; materials(tier)
 p={key:Vector(at) for key,at in W.values()}
 for a,key in D.items():p[key]=F@by[a].translation
 p['Steering']=F@Vector((0,-.9285,.642));p['Steering'].x=-.35
 p['Wiper']=F@by['BodyWindshieldWipers'].translation
 for key,obj in [('BrakePedal','InteriorPedalBrakeArm'),('ThrottlePedal','InteriorPedalAccelArm')]:
  p[key]=F@by[obj].translation;p[key].x-=.35
 roots={}; grouped=defaultdict(list)
 for name,at in p.items():
  a=bpy.data.objects.new(name,None);bpy.context.scene.collection.objects.link(a);a.location=at;roots[name]=a
 for o in original:
  name=o.name
  if o.type!='MESH' or name in {'InteriorSteeringEmblem','Engine','Axles','BodyHoodInterior01','BodyHoodInterior02'}:continue
  if tier=='far' and ((name.startswith('Interior') and not name.startswith('InteriorDoor')) or 'BrakePad' in name or name=='BodyWindshieldWipers'):continue
  group='SculptedBody';hub=None;a=o
  while a:
   if a.name in W:group=W[a.name][0];hub=by[a.name].translation;break
   if a.name in D:group=D[a.name];break
   if a.name=='InteriorSteeringCylinder':group='Steering';break
   a=a.parent
  if name=='BodyWindshieldWipers':group='Wiper'
  if name.startswith('InteriorPedal'):group='BrakePedal' if 'Brake' in name else 'ThrottlePedal'
  data=o.data.copy();part=bpy.data.objects.new('Imported_'+name,data);bpy.context.scene.collection.objects.link(part);data.transform(by[name])
  normal=(Matrix.Diagonal((-.925,-.438/.384,.438/.384)) if hub is not None else F.to_3x3()).inverted().transposed()
  ns=[(normal@n.vector).normalized() for n in data.corner_normals]
  for v in data.vertices:
   if hub is not None:
    delta=v.co-hub;v.co=(-.925*delta.x,-(.438/.384)*delta.y,(.438/.384)*delta.z)
   else:
    z=F@v.co
    if z.y< -1.54:
     t=min(1.,(-z.y-1.54)/.37);z.y-=.29*t*t*(3.-2.*t)
    if name.startswith(('InteriorSteering','InteriorPedal')):z.x-=.35
    v.co=z-p.get(group,Vector((0,0,0)))
  data.normals_split_custom_set(ns)
  cap=target(name,len(data.polygons),tier)
  if len(data.polygons)>cap:
   bpy.context.view_layer.objects.active=part;dec=part.modifiers.new('LOD','DECIMATE');dec.ratio=cap/len(data.polygons);dec.use_collapse_triangulate=True;bpy.ops.object.modifier_apply(modifier=dec.name)
  grouped[group].append(part)
 for o in original:bpy.data.objects.remove(o,do_unlink=True)
 for label,parts in grouped.items():
  bpy.ops.object.select_all(action='DESELECT')
  for o in parts:o.select_set(True)
  bpy.context.view_layer.objects.active=parts[0]
  if len(parts)>1:bpy.ops.object.join()
  o=parts[0];o.name=label+'Mesh' if label in roots else label
  if label in roots:o.parent=roots[label]
 for o in roots.values():
  if not o.children:bpy.data.objects.remove(o,do_unlink=True)
 triangles=sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type=='MESH')
 print('GT_ASSET',tier,triangles,flush=True);assert triangles<{'mobile':26000,'pc':100000,'far':10000}[tier]
 bpy.ops.export_scene.gltf(filepath=str(out/(tier+'.glb')),export_format='GLB',export_texcoords=True,export_normals=True,export_tangents=True,export_yup=True,export_animations=False,export_keep_originals=False)
for tier in ('mobile','far','pc'):build(tier)


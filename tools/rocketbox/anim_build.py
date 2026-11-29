# Rocketbox animasyon seti üretimi (Blender 5.3 bpy). Kullanım: python3 anim_build.py kadin|erkek
import bpy, sys, math, json, pickle
from mathutils import Vector, Matrix, Quaternion
R='/home/claude/microsoft/microsoft-rocketbox/Assets/Animations/all_animations_max_motextr_'
G=sys.argv[1]; g='f' if G=='kadin' else 'm'
SRC={'idle':f'static/{g}_idle_neutral_01','walk':f'xy/{g}_walk_neutral_01','crouch':f'static/{g}_crouch_idle',
     'phone':(f'xyz/f_cell_phone_talk_01' if g=='f' else 'static/m_cell_phone_talk_01')}
KEEP=None
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene; sc.render.fps=30

def imp(name):
    before=set(bpy.data.objects)
    p=SRC[name]; d,f=p.split('/')
    bpy.ops.import_scene.fbx(filepath=f'{R}{d}/{f}.max.fbx')
    new=[o for o in bpy.data.objects if o not in before]
    arm=[o for o in new if o.type=='ARMATURE'][0]
    for o in new:
        if o is not arm: bpy.data.objects.remove(o)
    return arm

# --- P: temiz iskelet (animasyonsuz, dönüşümler uygulanmış, metre) ---
P=imp('idle'); P.animation_data_clear(); P.name='RB_'+G
bpy.context.view_layer.objects.active=P; P.select_set(True)
sc.frame_set(1)
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
for pb in P.pose.bones: pb.rotation_mode='QUATERNION'; pb.matrix_basis=Matrix.Identity(4)
AV=set(json.load(open('/home/claude/work/rb/avatar_bones.json')))
BONES=[b.name for b in P.data.bones if b.name in AV]
order=[b.name for b in P.data.bones]  # hiyerarşi sırası (ebeveyn önce)

def empty(n):
    e=bpy.data.objects.new(n,None); sc.collection.objects.link(e); return e
tL=empty('tL'); tR=empty('tR'); pL=empty('pL'); pR=empty('pR'); tH=empty('tH'); tS=empty('tS')
def add_ik(side,t,pole,pa):
    pb=P.pose.bones[f'Bip01 {side} Hand']
    c=pb.constraints.new('IK'); c.target=t; c.pole_target=pole; c.pole_angle=math.radians(pa); c.chain_count=3; c.use_tail=False; c.name='IK'
    return c

def subtree(name):
    out=[]; st=[P.data.bones[name]]
    while st:
        b=st.pop(); out.append(b.name); st.extend(b.children)
    return out
SUB={}
def two_bone_ik(mats,side,T,pole,inf):
    up,fo,ha=f'Bip01 {side} UpperArm',f'Bip01 {side} Forearm',f'Bip01 {side} Hand'
    if up not in SUB: SUB[up]=subtree(up); SUB[fo]=subtree(fo)
    S=mats[up].to_translation(); E=mats[fo].to_translation(); Wr=mats[ha].to_translation()
    T=Wr.lerp(T,inf)
    a=(E-S).length; b=(Wr-E).length
    d=min((T-S).length, a+b-1e-4); d=max(d,abs(a-b)+1e-4)
    u=(T-S).normalized()
    v=(pole-S); v=v-u*v.dot(u)
    if v.length<1e-6: v=Vector((0,0,-1))
    v.normalize()
    cosA=(a*a+d*d-b*b)/(2*a*d); cosA=max(-1,min(1,cosA)); sinA=math.sqrt(1-cosA*cosA)
    E2=S+u*a*cosA+v*a*sinA
    q1=(E-S).normalized().rotation_difference((E2-S).normalized())
    def about(p,q):
        return Matrix.Translation(p)@q.to_matrix().to_4x4()@Matrix.Translation(-p)
    T1=about(S,q1)
    for n in SUB[up]: mats[n]=T1@mats[n]
    Wr1=mats[ha].to_translation(); E1=mats[fo].to_translation()
    T2pos=S+u*d
    q2=(Wr1-E1).normalized().rotation_difference((T2pos-E1).normalized())
    T2=about(E1,q2)
    for n in SUB[fo]: mats[n]=T2@mats[n]

def sm(x): x=max(0,min(1,x)); return x*x*(3-2*x)
def track(t,keys,ease=True):
    # keys: [(time, value)], value tuple/float; returns interpolated
    if t<=keys[0][0]: return keys[0][1]
    for (t0,v0),(t1,v1) in zip(keys,keys[1:]):
        if t<=t1:
            u=(t-t0)/(t1-t0); u=sm(u) if ease else u
            if isinstance(v0,(int,float)): return v0+(v1-v0)*u
            return tuple(a+(b-a)*u for a,b in zip(v0,v1))
    return keys[-1][1]

def bake(name, base, length=None, step=1, L=None, Rr=None, look=None, lean=None, drift=False, pole=(-90,-90)):
    """base: kaynak animasyon. L/Rr: el hedefi fonksiyonu t->(inf,(x,y,z) karakter uzayında ya da 'grip')
    look/lean: t->(inf,(x,y,z))."""
    S=imp(base)
    a=S.animation_data.action; f0,f1=int(a.frame_range[0]),int(a.frame_range[1])
    if length: f1=min(f1,f0+int(length*30))
    for pb in P.pose.bones:
        for cc in list(pb.constraints): pb.constraints.remove(cc)
        c=pb.constraints.new('COPY_ROTATION'); c.target=S; c.subtarget=pb.name
        if pb.parent is None:
            c=pb.constraints.new('COPY_LOCATION'); c.target=S; c.subtarget=pb.name
    cH=cN=cS=None
    if look:
        cH=P.pose.bones['Bip01 Head'].constraints.new('DAMPED_TRACK'); cH.target=tH
        cN=P.pose.bones['Bip01 Neck'].constraints.new('DAMPED_TRACK'); cN.target=tH; cN.track_axis='TRACK_X'
    if lean:
        cS=P.pose.bones['Bip01 Spine2'].constraints.new('DAMPED_TRACK'); cS.target=tS; cS.track_axis='TRACK_X'
    cL=L; cR=Rr
    # başlangıç ve bitiş pelvis xy (sürüklenmeyi çıkarmak için)
    def pel(f):
        sc.frame_set(f); bpy.context.view_layer.update()
        return (S.matrix_world@S.pose.bones[order[0]].head).copy()
    p0=pel(f0); p1=pel(f1)
    frames=list(range(f0,f1+1,step))
    if frames[-1]!=f1: frames.append(f1)
    data={b:[] for b in BONES}; ploc=[]
    for f in frames:
        t=(f-f0)/30.0
        sc.frame_set(f)
        bpy.context.view_layer.update()
        pw=(S.matrix_world@S.pose.bones[order[0]].head).copy()
        org=Vector((pw.x,pw.y,0))
        def W(off):  # karakter uzayı -> dünya (ileri -Y, sol +X)
            return org+Vector(off)
        if look:
            inf,pos=look(t,pw); cH.influence=inf; cN.influence=inf*0.35; tH.location=W(pos)
        if lean:
            inf,pos=lean(t,pw); cS.influence=inf; tS.location=W(pos)
        bpy.context.view_layer.update()
        mats={pb.name:pb.matrix.copy() for pb in P.pose.bones}
        for fn,side,sx in ((L,'L',1),(Rr,'R',-1)):
            if not fn: continue
            inf,pos=fn(t,pw)
            if inf<=0: continue
            two_bone_ik(mats,side,W(pos),W((sx*0.6,0.25,pw.z-0.05)),inf)
        for b in BONES:
            pb=P.pose.bones[b]; bone=pb.bone
            if bone.parent:
                parent=mats[bone.parent.name]@bone.parent.matrix_local.inverted()@bone.matrix_local
            else:
                parent=bone.matrix_local
            basis=parent.inverted()@mats[b]
            data[b].append((f-f0, tuple(basis.to_quaternion())))
            if bone.parent is None:
                loc=basis.to_translation()
                if drift:
                    u=(f-f0)/max(1,(f1-f0)); d=(p1-p0)*u
                    # sürüklenme dünya uzayında; kök kemiğin dinlenme uzayına çevir
                    d=bone.matrix_local.to_3x3().inverted()@Vector((d.x,d.y,0))
                    loc=loc-d
                ploc.append((f-f0,tuple(loc)))
    for c in (cH,cN,cS,cL,cR):
        pass
    for pb in P.pose.bones:
        for cc in list(pb.constraints): pb.constraints.remove(cc)
    bpy.data.objects.remove(S)
    return {'name':name,'len':(f1-f0)/30.0,'rot':data,'loc':ploc,'root':order[0]}

# --- karakter uzayı yardımcıları ---
# Sepet (sol) vücuttan uzakta tutulur ki bacağa/gövdeye girmesin; poşet (sağ) da biraz açıkta.
GRIP={'L':(0.36,-0.02,-0.04),'R':(-0.30,-0.02,-0.05)}
def grip_pos(side,pw):
    x,y,dz=GRIP[side]; return (x,y,pw.z+dz)
def grip(side):  # sepet/poşet tutuşu, pelvise göre
    return lambda t,pw:(1.0,grip_pos(side,pw))
def mix_grip(side,keys):
    sx=1 if side=='L' else -1
    def fn(t,pw):
        inf=track(t,[(k[0],k[1]) for k in keys])
        pts=[(k[0], grip_pos(side,pw) if k[2]=='grip' else k[2]) for k in keys]
        return inf, track(t,pts)
    return fn
const=lambda inf,pos:(lambda t,pw:(inf,pos))

A=[]
A.append(bake('idle','idle',step=3))
A.append(bake('walk','walk',drift=True))
A.append(bake('idle_sepet','idle',step=3,L=grip('L')))
A.append(bake('walk_sepet','walk',drift=True,L=grip('L')))
A.append(bake('idle_poset','idle',step=3,Rr=grip('R')))
A.append(bake('walk_poset','walk',drift=True,Rr=grip('R')))
A.append(bake('telefon','phone',step=3,drift=True))
for suf,Lf in (('_sepet',grip('L')),('',None)):
    A.append(bake('bak_ust'+suf,'idle',step=3,L=Lf,look=const(0.45,(0,-0.9,1.85))))
    A.append(bake('bak_orta'+suf,'idle',step=3,L=Lf,look=const(0.7,(0,-0.9,1.15)),lean=const(0.12,(0,-0.8,0.6))))
    A.append(bake('bak_alt'+suf,'crouch',step=3,L=Lf,look=const(0.6,(0,-0.75,0.30))))
# raftan alma (sağ el), sol elde sepet
B=(0.06,-0.12,None)
def reach(T,lean_amt):
    def Rfn(t,pw):
        basket=(0.30,-0.12,pw.z-0.08)
        keys=[(0,0.0,None),(0.30,1.0,T),(0.70,1.0,T),(1.10,1.0,basket),(1.30,1.0,basket),(1.65,0.0,basket)]
        inf=track(t,[(k[0],k[1]) for k in keys])
        pos=track(t,[(0,T),(0.45,T),(0.70,T),(1.10,basket),(1.65,basket)])
        return inf,pos
    def look(t,pw):
        basket=(0.10,-0.3,pw.z-0.2)
        return 0.6, track(t,[(0,T),(0.75,T),(1.05,basket),(1.65,basket)])
    def lean(t,pw):
        return lean_amt*track(t,[(0,0.0),(0.4,1.0),(0.8,1.0),(1.4,0.0)]), (T[0],T[1]-0.2,T[2]-0.4)
    return Rfn,look,lean
for nm,base,T,ln in (('al_yuksek','idle',(-0.10,-0.48,1.60),0.0),('al_orta','idle',(-0.10,-0.50,1.05),0.25),('al_alcak','crouch',(-0.10,-0.48,0.30),0.25)):
    Rfn,lk,le=reach(T,ln)
    A.append(bake(nm,base,length=1.7,L=grip('L'),Rr=Rfn,look=lk,lean=le if ln>0 else None))
# sepeti stanttan alma (sol el)
ST=(0.12,-0.52,0.89)
A.append(bake('sepet_al','idle',length=1.3,L=mix_grip('L',[(0,0.0,ST),(0.5,1.0,ST),(0.7,1.0,ST),(1.3,1.0,'grip')]),look=const(0.5,(0.1,-0.6,0.5)),lean=lambda t,pw:(0.3*track(t,[(0,0.0),(0.5,1.0),(0.8,1.0),(1.3,0.0)]),(0.1,-0.6,0.2))))
# sepeti kasaya bırakma
C=(0.12,-0.60,1.25)
A.append(bake('sepet_birak','idle',length=1.5,L=mix_grip('L',[(0,1.0,'grip'),(0.55,1.0,C),(0.95,1.0,C),(1.5,0.0,C)]),look=const(0.45,(0.1,-0.7,0.95)),lean=lambda t,pw:(0.18*track(t,[(0,0.0),(0.5,1.0),(0.9,1.0),(1.4,0.0)]),(0.1,-0.7,0.6))))
# poşeti kasadan alma (sağ el)
CR=(-0.08,-0.60,1.235)
A.append(bake('poset_al','idle',length=1.4,Rr=mix_grip('R',[(0,0.0,CR),(0.55,1.0,CR),(0.85,1.0,CR),(1.4,1.0,'grip')]),look=const(0.45,(-0.05,-0.7,0.95))))
ML=lambda m:[list(r) for r in m]
pickle.dump({'P_rest':{b.name:(ML(b.matrix_local), ML((b.parent.matrix_local.inverted()@b.matrix_local) if b.parent else b.matrix_local), b.parent.name if b.parent else None) for b in P.data.bones if b.name in AV},'anims':A},open(f'/home/claude/work/rb/anim_{G}.pkl','wb'))
bpy.ops.wm.save_as_mainfile(filepath=f'/home/claude/work/rb/P_{G}.blend')
print('DONE',[(a['name'],round(a['len'],2)) for a in A])

"""天下舆图的地表：把画好的地貌做成无缝贴图，并按 shared/map.json 烘出地貌分布、光影底图、官道，以及全图草木山石田庄的画件清单与合图。地图或原画变动后重跑，再跑 import.sh。加 --only 则不重做无缝贴图。"""
import json,math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as blur, map_coordinates as sample
from scipy.spatial import cKDTree
R=Path(__file__).parent; C=R.parent/'client/art/terrain'; C.mkdir(parents=True,exist_ok=True)
def tile(name,s=1024,pad=150):
    """四边交叠成无缝；先抹平大面积明暗，免得平铺后看出格子。"""
    im=Image.open(R/'scenes'/f'g_{name}.png').convert('RGB').resize((s+pad,s+pad),Image.LANCZOS)
    c=np.asarray(im).astype(float); low=np.dstack([blur(c[...,k],150,mode='reflect') for k in range(3)]); c=c-(low-low.mean((0,1)))*.85
    r=np.linspace(0,1,pad)[:,None,None]; r=r*r*(3-2*r)
    o=c[:s].copy(); o[:pad]=c[s:]*(1-r)+c[:pad]*r
    r=r.transpose(1,0,2); e=o[:,:s].copy(); e[:,:pad]=o[:,s:]*(1-r)+o[:,:pad]*r
    Image.fromarray(e.clip(0,255).astype('uint8')).resize((768,768),Image.LANCZOS).save(C/f'{name}.jpg',quality=88)
import sys
if '--only' not in sys.argv:
  for n in ('meadow','steppe','wood','rock','sand','water','field'): tile(n)

# 世界坐标与 world.gd 一致：S 为六角半径，外扩 PAD 皆为群山
S,PAD,STEP=74.0,1600.0,14.0
M=json.load(open(R.parent/'shared/map.json')); N=M['width']; T=M['tiles']
W,H=S*3**.5*(N+.5)+PAD*2,S*1.5*N+PAD*2; w,h=int(W/STEP),int(H/STEP)
rng=np.random.default_rng(7)
def noise(scale):
    g=rng.random((int(H/scale)+4,int(W/scale)+4)); y,x=np.mgrid[0:h,0:w]*STEP/scale
    return sample(g,[y+1,x+1],order=3,mode='nearest')
def fbm(scale): return (noise(scale)*.55+noise(scale/2.1)*.3+noise(scale/4.3)*.15)
y,x=np.mgrid[0:h,0:w]*STEP-PAD
# 边界揉皱，六角格不再是六角
def lookup(amp,scale):
    X=x+(fbm(scale)-.5)*amp; Y=y+(fbm(scale)-.5)*amp
    q=(3**.5/3*X-Y/3)/S; r=(2/3*Y)/S; a,c=np.round(q),np.round(r); b=np.round(-q-r)
    da,db,dc=abs(a-q),abs(b+q+r),abs(c-r)
    a=np.where((da>db)&(da>dc),-b-c,a); c=np.where((da<=db)|(da<=dc),np.where(dc>=db,-a-b,c),c)
    a,c=a.astype(int),c.astype(int); col=a+c//2
    out=(col<0)|(col>=N)|(c<0)|(c>=N); return np.where(out,-1,c.clip(0,N-1)*N+col.clip(0,N-1))
at=lookup(150,170)
def mask(f,default=0.):
    v=np.array([float(f(t)) for t in T]+[default]); return v[at]
# ── 官道：折线去棱角，再随地势微微蜿蜒；过江处取直架桥 ──
K3=S*3**.5
def pos(q,r): return K3*(q+r/2),S*1.5*r
def sm(p):
    for _ in range(3): p=np.vstack([p[:1],np.stack([p[:-1]*.75+p[1:]*.25,p[:-1]*.25+p[1:]*.75],1).reshape(-1,2),p[-1:]])
    return p
def pick(img,X,Y): return sample(img,[(np.asarray(Y)+PAD)/STEP-.5,(np.asarray(X)+PAD)/STEP-.5],order=1,mode='nearest')
wood=blur(mask(lambda t:t['terrain']=='forest'),2.2)
def lone(t):
    """孤山脚下仍是草地，只有连绵的大山才露岩。"""
    c,r=t['q']+t['r']//2,t['r']; return sum(1 for a,b in near(c,r) if not(0<=a<N and 0<=b<N) or T[b*N+a]['terrain']=='mountain')<2
near=lambda c,r:[(c+a,r+b) for a,b in ((1,0),(-1,0),(0,1),(0,-1),(1 if r&1 else -1,1),(1 if r&1 else -1,-1))]
rock=blur(mask(lambda t:0 if t['terrain']!='mountain' else .42 if lone(t) else 1.,1.),2.6)
river=blur(mask(lambda t:t['terrain']=='river'),4.6)*1.12
bendx,bendy=blur(fbm(420),2),blur(fbm(420),2)
roads,bridges=[],[]
for line in M['roads']:
    p=sm(np.array([pos(*c) for c in line])); d=np.r_[0,np.cumsum(np.hypot(*np.diff(p,axis=0).T))]
    t=np.linspace(0,d[-1],max(2,int(d[-1]/7))); p=np.stack([np.interp(t,d,p[:,k]) for k in (0,1)],1)
    ease=np.clip(np.minimum(t,d[-1]-t)/160,0,1)[:,None]
    p=p+(np.stack([pick(bendx,*p.T),pick(bendy,*p.T)],1)-.5)*150*ease
    wet=pick(river,*p.T)>.3; k=0
    while k<len(p):
        if wet[k]:
            e=k
            while e+1<len(p) and wet[e+1]: e+=1
            a,b=max(0,k-3),min(len(p)-1,e+3); u=np.linspace(0,1,b-a+1)[:,None]; p[a:b+1]=p[a]*(1-u)+p[b]*u
            if e-k>3: bridges.append([*((p[a]+p[b])/2),math.atan2(*(p[b]-p[a])[::-1]),float(np.hypot(*(p[b]-p[a])))])
            k=e+1
        else: k+=1
    roads.append(p)
way=cKDTree(np.vstack(roads))
dist=way.query(np.stack([x.ravel()+STEP/2,y.ravel()+STEP/2],1),distance_upper_bound=128)[0].reshape(h,w).clip(0,127.5)

# ── 物产与地貌的分布 ──
def plain(k,lo,hi,base): return lambda t:base+(1-base)*np.clip((t['level']-lo)/(hi-lo),0,1) if t['terrain']=='plain' and t['resource']==k else 0
rough=.42+1.16*fbm(210)
field=blur(mask(lambda t:1. if t.get('suburb') else plain('food',1,4,.42)(t)),1.9)*rough
stone=blur(mask(plain('stone',1,6,.4)),2.1)*rough
iron=blur(mask(plain('iron',1,6,.45)),2.1)*rough
# 伐木之地：林下土色隐约可见
wood=np.maximum(wood,blur(mask(plain('wood',1,6,.3)),2.4)*.46*rough)
north=blur(mask(lambda t:t['region']==3),20); ragged=np.clip(wood+(fbm(170)-.5)*.95*np.clip(1-abs(wood-.5)*2,0,1),0,1); wood=np.where(wood<.02,wood,ragged) # 林缘犬牙
snow=np.clip(north*(1.0+(fbm(330)-.5)*1.7),0,1)
# 干湿随州而变
dry={1:.1,2:.42,3:.62,4:.12,5:.62,6:.3,7:1.0,8:.28,9:.0}
steppe=np.clip(blur(mask(lambda t:dry[t['region']],.4),22)+(fbm(900)-.5)*.8,0,1)

# ── 画件：每州一套草木山石，成片、错落、近大远小；格上只留必要的几件 ──
from collections import Counter
A=R.parent/'client/art/map'; art={}; order=[]
def keyed(name,n,ids):
    """洋红底网格图抠件，以连通块归格。"""
    from scipy.ndimage import label
    im=np.asarray(Image.open(R/'scenes'/f'{name}.png').convert('RGB')).astype(float); H_,W_=im.shape[0]/n,im.shape[1]/n
    m=np.minimum(im[...,0],im[...,2])-im[...,1]; al=np.clip(1-(m-34)/80,0,1); spill=np.maximum(m,0)*(al>0); im[...,0]-=spill*.95; im[...,2]-=spill*.95
    lab,k=label(al>.25); ys,xs=np.nonzero(lab); mass=np.maximum(np.bincount(lab.ravel(),minlength=k+1),1)
    cy=np.bincount(lab[ys,xs],ys,minlength=k+1)/mass; cx=np.bincount(lab[ys,xs],xs,minlength=k+1)/mass
    own=np.where(mass>30,(cy//H_).astype(int)*n+(cx//W_).astype(int),-1); own[0]=-1; cell=own[lab]
    for i,id_ in enumerate(ids):
        o=Image.fromarray(np.dstack([im.clip(0,255),np.where(cell==i,al,0)*255]).astype('uint8'),'RGBA'); art[id_]=o.crop(o.getchannel('A').point(lambda v:255*(v>40)).getbbox())
keyed('w_range',3,['snowrange','snowhill','mesa','loess','pineridge','greenrange','autumnrange','karst','knoll'])
keyed('w_low',4,['crops','millet','stumps','saplings','pebbles','slab','redstones','redledge','shrubs','young','scrub','lonepine','snowfir','snowshrub','goldwood','southwood'])
RES=['food','wood','stone','iron']
keyed('w_tier1',4,[f'{k}L{i}' for k in RES for i in (1,2,3,4)])
keyed('w_tier2',4,[f'{k}L{i}' for i in (5,6) for k in RES]+[f'coinL{i}' for i in range(1,9)])
keyed('w_tier3',3,['foodL7','woodL7','stoneL7','foodL8','woodL8','stoneL8','ironL7','ironL8','raft'])
def snowy(im):
    """云岫州的草叶覆上薄雪。"""
    v=np.asarray(im).astype(float); r_,g_,b_=[v[...,k] for k in range(3)]; lum=(v[...,:3]@(.33,.45,.22))/255
    f=(np.clip((g_-b_)/40,0,1)*np.clip(1-(r_-g_-4)/22,0,1)*.86)[...,None]; v[...,:3]=v[...,:3]*(1-f)+np.array((226,234,244))*(.5+.75*lum[...,None]).clip(0,1.05)*f
    return Image.fromarray(v.clip(0,255).astype('uint8'),'RGBA')
def get(n):
    if n[:2]=='s_' and n not in art: art[n]=snowy(art[n[2:]])
    if n not in art: art[n]=Image.open(A/f'{n}.png').convert('RGBA')
    if n not in order: order.append(n)
    return order.index(n)
#      林木（成林）              林缘                     大山                              小山                    野景
BIO={1:(['deco2','deco8','young'],['shrubs','young'],['greenrange','peak5','peak2'],['knoll','peak9','peak3'],['deco9','deco16','deco10']),
 2:(['deco1','deco5','forest0'],['lonepine','shrubs'],['pineridge','mountain1','mountain0'],['mountain2','knoll'],['deco10','deco12','lonepine']),
 3:(['snowfir','snowfir','deco5'],['snowshrub','lonepine'],['snowrange','snowrange','peak1'],['snowhill'],['snowshrub','deco10','snowhill']),
 4:(['deco4','forest3','deco2'],['shrubs','young'],['peak6','greenrange','peak4'],['peak9','peak3','knoll'],['deco9','deco11','deco10']),
 5:(['goldwood','goldwood','forest1'],['scrub','young'],['autumnrange','autumnrange','peak4'],['knoll','mountain2'],['deco12','deco14','deco10']),
 6:(['deco2','forest1','deco6'],['shrubs','deco12'],['greenrange','peak2','peak5'],['peak9','peak3'],['deco11','deco12','deco16']),
 7:(['deco6','forest2','forest1'],['scrub','young'],['mesa','mesa','loess'],['loess'],['scrub','deco10','deco14']),
 8:(['deco8','deco2','forest1'],['shrubs','young'],['peak5','pineridge','greenrange'],['peak3','peak9','knoll'],['deco11','deco9','deco13']),
 9:(['southwood','southwood','deco4'],['shrubs','young'],['karst','karst','peak7'],['peak9','knoll'],['deco9','deco11','deco10'])}
# 色调表：各州草木与山色各偏一分；0 为本色
TONE=[(255,255,255),(238,250,232),(222,232,230),(232,240,252),(236,250,240),(252,240,222),(242,250,240),(252,232,208),(240,244,236),(226,246,226),(206,214,226),(188,198,214)]
def T_(c,r): return T[r*N+c] if 0<=c<N and 0<=r<N else None
def mid(c,r): return K3*(c+(r&1)/2),S*1.5*r
stand=[fbm(620),fbm(300)]; pieces=[]; DETAIL,FAR=1,2
def put(name,X,Y,wide,c,r,tone=0,lod=0,dodge=0,shape=0,at=None):
    """X、Y 为脚下位置。dodge 为须避开官道与江水的半宽。"""
    if dodge:
        for _ in range(3):
            d,i=way.query((X,Y-wide*.12)); need=dodge+17
            if d>=need: break
            v=np.array((X,Y-wide*.12))-way.data[i]; v=v/d if d>1 else np.array((1.,0.)); X+=v[0]*(need-d+1); Y+=v[1]*(need-d+1)
        else:
            if way.query((X,Y-wide*.12))[0]<need*.8: return
        ax,ay=mid(c,r)
        if not shape and math.hypot(X-ax,Y-ay)>S*1.25 or pick(river,[X],[Y-wide*.1])[0]>.2: return
    pieces.append((Y,X,get(name),wide,tone,lod,c,r,shape,*(at or (c,r)))); return True
# 物产画件：一级一图，越高越大。相邻三格或两格同类同级的，合成一座大庄；其中一格另作他用时退回各自的小样
WIDE=[0,.6,.72,.88,.98,1.08,1.16,1.24,1.34]; TRI=[0,.95,1.1,1.35,1.55,1.75,2.0,2.3,2.62]; DUO=[0,.78,.92,1.12,1.28,1.45,1.6,1.8,2.02]
MERGED,ALONE=4,8
def kind(t): return (t['resource'],t['level']) if t and t['terrain'] in('plain','forest') and not t.get('suburb') and t['level'] and not t['cityId'] else None
def flank(c,r): d=1 if r&1 else 0; return (c+1,r),(c+d,r+1),(c+d-1,r+1) # 东、东南、西南
def shapes(c,r):
    e,se,sw=flank(c,r); return {1:[(c,r),e,se],2:[(c,r),se,sw],3:[(c,r),e],4:[(c,r),se],5:[(c,r),sw]}
hood=rng.random(N*N); joined={}
for want in ((1,2),(3,4,5)):
    for i in np.argsort(hood):
        c,r=int(i%N),int(i//N); k=kind(T[i])
        if not k or (k[1]<3 and T[i]['terrain']=='forest') or (c,r) in joined: continue
        for sh in sorted(want,key=lambda v:(hood[i]*97+v*7)%5):
            cells=shapes(c,r)[sh]
            if any(q in joined or T_(*q) is None or kind(T_(*q))!=k for q in cells): continue
            X,Y=np.mean([mid(*q) for q in cells],0); w_=(TRI if sh<3 else DUO)[k[1]]*S
            if way.query((X,Y))[0]<w_*.44+14 or pick(river,[X],[Y+30])[0]>.12: continue
            for q in cells: joined[q]=(sh,(c,r))
            break
print('合庄',Counter(v[0] for v in joined.values()))
def yard(c,r,t,g):
    """一格物产：是否归入大庄，抑或自成一处；同类相邻的彼此靠拢，留出空地。"""
    k,L=t['resource'],t['level']; X,Y=mid(c,r); tag=('s_' if t['region']==3 and L<5 else '')+f'{k}L{L}'; faint=DETAIL if L<3 else 0; own_=joined.get((c,r))
    if own_:
        sh,at=own_
        if at==(c,r):
            x_,y_=np.mean([mid(*q) for q in shapes(c,r)[sh]],0); w_=(TRI if sh<3 else DUO)[L]*S*(.95+g.random()*.1); put(tag,x_+(g.random()-.5)*26,y_+w_*.34+(g.random()-.5)*16,w_,c,r,0,MERGED|faint,0,sh,at)
        put(tag,X,Y+34,S*WIDE[L]*.9,c,r,0,ALONE|faint,0,*own_); return
    kin=[mid(*n) for n in near(c,r) if (q:=T_(*n)) and kind(q) and q['resource']==k and n not in joined]
    if kin:
        v=np.array(kin[int(g.random()*len(kin))])-(X,Y); f=(.04 if L>2 else .1)+g.random()*(.2 if L>2 else .26); X+=v[0]*f; Y+=v[1]*f
    size=S*WIDE[L]*((.86+g.random()*.3) if L>2 else (.66+g.random()*.72)); spread=42 if L<3 else 36 if L<5 else 22
    for _ in range(3): # 躲路躲水之后仍须有它，否则此地便认不出
        if put(tag,X+(g.random()-.5)*2*spread,Y+size*.3+(g.random()-.5)*1.3*spread,size,c,r,0,faint,min(30,size*.36)): return
        size*=.86
    put(tag,X,Y+20,size,c,r,0,faint)
EXT=22 # 天下之外，群山绵延
for r in range(-EXT,N+EXT):
    for c in range(-EXT,N+EXT):
        g=np.random.default_rng((r+99)*1009+c+99); X,Y=mid(c,r); t=T_(c,r); a,b=g.random(),g.random(); jx,jy=(a-.5),(b-.5)
        if t is None:
            e=T[min(max(r,0),N-1)*N+min(max(c,0),N-1)]['region']; deep=max(-c,c-N+1,-r,r-N+1)
            if g.random()<.62: put(BIO[e][2][int(g.random()*3)],X+jx*50,Y+40+jy*40,S*(3.1+g.random()*1.1),255,255,10 if deep<3 else 11)
            continue
        if t['cityId']: continue
        reg=t['region']; B=BIO[reg]; nb=[T_(*n) for n in near(c,r)]; L=t['level']
        if t['terrain']=='river' and L and hood[r*N+c]<.16: put('raft',X+jx*60,Y+26+jy*40,S*(.7+.06*L),c,r)
        if t['terrain']=='forest' and L>2: yard(c,r,t,g)
        if t['terrain']=='mountain':
            chain=sum(1 for n in nb if n is None or n['terrain']=='mountain')
            if chain>=2:
                put(B[2][int(g.random()*len(B[2]))],X+jx*34,Y+40+jy*26,S*(3.0+g.random()*.9),c,r,reg)
                if g.random()<.4: put(B[3][int(g.random()*len(B[3]))],X+(b-.5)*110,Y+62,S*(1.25+g.random()*.4),c,r,reg,DETAIL)
            else: put(B[3 if g.random()<.62 else 2][int(g.random()*len(B[3]))%2 if len(B[3])>1 else 0],X+jx*24,Y+38,S*(2.0+g.random()*.5),c,r,reg)
        elif t['terrain']=='forest':
            wildn=[n for n,q in zip(near(c,r),nb) if q and q['terrain'] not in('forest','mountain')]
            u=pick(stand[0],[X],[Y])[0]+(g.random()-.5)*.16; sp=B[0][0 if u<.47 else 1 if u<.56 else 2]
            if not wildn:
                put(sp,X-28+jx*52,Y+6+jy*40,S*(1.15+g.random()*.6),c,r,reg,0,24)
                put(B[0][int(g.random()*3)] if g.random()<.22 else sp,X+30+jy*48,Y+46+(g.random()-.5)*38,S*(.95+g.random()*.75),c,r,reg,0,24)
            else:
                ox,oy=np.mean([mid(*n) for n in wildn],0)-(X,Y); l=math.hypot(ox,oy) or 1; ox,oy=ox/l,oy/l
                put(sp,X-ox*24+jx*30,Y+26-oy*22+jy*20,S*(1.1+g.random()*.45),c,r,reg,0,24)
                if g.random()<.75: put(sp,X-oy*42+jx*20,Y+34+ox*30*(1 if jx>0 else -1),S*(.72+g.random()*.35),c,r,reg,0,20)
                for n in wildn:
                    if g.random()<.55:
                        nx,ny=mid(*n); f=.42+g.random()*.3; put(B[1][int(g.random()*len(B[1]))],X+(nx-X)*f+(g.random()-.5)*46,Y+22+(ny-Y)*f+(g.random()-.5)*30,S*(.5+g.random()*.42),c,r,reg,DETAIL,18)
        elif t['terrain']=='plain':
            if t.get('suburb'): put(f'coinL{L}',X+jx*36,Y+32+jy*24,S*WIDE[L]*(.95+b*.15),c,r,0,0,30); continue
            yard(c,r,t,g)
            # 野景：零星散树、乱石、水草；近林处多几株散木
            wild=sum(1 for n in nb if n and n['terrain']=='forest')
            if L<5 and g.random()<.07+.07*wild:
                put(B[1][int(g.random()*len(B[1]))] if wild or g.random()<.5 else B[4][int(g.random()*len(B[4]))],X+(g.random()-.5)*104,Y-14+(g.random()-.5)*40,S*(.55+g.random()*.35),c,r,reg,DETAIL,20)

# 大件压着的草木让开
big=[p for p in pieces if order[p[2]][-2] == 'L' and p[3]>S*.9 and not p[5]&ALONE]; tree=cKDTree([(p[1],p[0]-p[3]*.3) for p in big])
def clear(p):
    n=order[p[2]]
    if n[-2]=='L' or n in HILLS or n=='raft' or p[6]==255: return True
    for i in tree.query_ball_point((p[1],p[0]-10),S*1.6):
        q=big[i]
        if ((p[1]-q[1])/(q[3]*.5))**2+((p[0]-10-(q[0]-q[3]*.3))/(q[3]*.36))**2<1 or 0<p[0]-q[0]<p[3]*.55 and abs(p[1]-q[1])<q[3]*.4: return False
    return True
HILLS={n for b in BIO.values() for n in b[2]+b[3]}
pieces=[p for p in pieces if clear(p)]

# ── 光影：丘陵明暗、群山与林木投下的影子，外加各州的底色 ──
def cast(sel,sig,dx,dy):
    o=np.zeros((h,w))
    for Y,X,i,wide,tone,lod,*_ in pieces:
        if sel(order[i],wide) and not lod&ALONE:
            j,k=int((Y-wide*.1+wide*dy+PAD)/STEP),int((X+wide*dx+PAD)/STEP)
            if 0<=j<h and 0<=k<w: o[j,k]+=(wide/STEP)**2*(.4 if lod==DETAIL else 1)
    return np.clip(blur(o,sig)*.62,0,1)
shade=1-(1-.42*cast(lambda n,v:n in HILLS and v>120,5,.3,-.04))*(1-.4*cast(lambda n,v:n not in HILLS and v>60,2.1,.16,-.02))
ridge=1-abs(fbm(700)*2-1)*2.2; roll=fbm(640)*1.3+fbm(230)*.34+blur(ridge,2)*.62+rock*.8-river*.3; roll=blur(roll,1.6); gy,gx=np.gradient(roll)
light=.52+.19*np.tanh(-(gx+gy*.8)*5.0)+.05*(fbm(1900)-.5)
light=light*(1-shade)
#      霁原 春青   苍陂 松碧     云岫 雪白      临川 竹翠    星野 秋金      鹤浦 水绿    青崖 赭土       镜泽 湖绿    南陵 浓绿
tint={1:(.99,1.06,.90),2:(.92,.98,.98),3:(1.0,1.02,1.06),4:(.90,1.04,.92),5:(1.12,1.0,.80),6:(.98,1.04,1.0),7:(1.08,.98,.86),8:(.94,1.02,.95),9:(.84,1.0,.84)}
hue=np.dstack([blur(mask(lambda t:tint[t['region']][k],1.),24) for k in range(3)])
rgb=light[...,None]*hue
def img(ch,name,mode): Image.fromarray((np.dstack(ch).clip(0,1)*255).round().astype('uint8'),mode).save(C/name,optimize=True)
img([wood,rock,river,field],'splat.png','RGBA'); img([rgb,steppe],'relief.png','RGBA'); img([dist/127.5,stone,iron,snow],'trace.png','RGBA')
# 云影：一张无缝的小灰图
f=np.fft.fftfreq(128)*128; fy,fx=np.meshgrid(f,f); amp=1/np.maximum(np.hypot(fx,fy),1)**1.9; amp[np.hypot(fx,fy)>30]=0; amp[0,0]=0
c=np.fft.ifft2(np.fft.fft2(np.random.default_rng(4).standard_normal((128,128)))*amp).real; c=(c-c.min())/(c.max()-c.min()); Image.fromarray((c*255).astype('uint8'),'L').save(C/'cloud.png')

# ── 合图与清单 ──
def deck(L=192,B=72):
    """木桥俯视：横板、立栏与两侧的影。"""
    g=np.random.default_rng(9); o=np.zeros((B,L,4)); yy,xx=np.mgrid[0:B,0:L]; plank=(xx//8).astype(int); tone=(.78+.34*g.random(L//8+1))[plank]*(1-.45*((xx%8)==0))
    grain=.92+.16*blur(g.random((B,L)),(3,.6)); col=np.array((150,112,72.))*(tone*grain)[...,None]; o[...,:3]=col; o[...,3]=255*((yy>=9)&(yy<B-13))
    for y0 in (6,B-18):
        o[y0:y0+7,:,:3]=np.array((104,70,42.))*(np.array([1.5,1.3,1.1,1,.9,.7,.5])[:,None,None]); o[y0:y0+7,:,3]=255
        for k in range(4,L-8,42): o[max(0,y0-4):y0+9,k:k+8,:3]=(132,92,56); o[max(0,y0-4),k:k+8,:3]=(196,152,100); o[max(0,y0-4):y0+9,k:k+8,3]=255; o[y0+8,k:k+8,:3]=(60,40,26)
    o[B-11:B-2,:,3]=np.linspace(120,0,9)[:,None]; o[B-11:B-2,:,:3]=(16,18,20); return Image.fromarray(o.clip(0,255).astype('uint8'),'RGBA')
SAT={'greenrange':.55,'pineridge':.7,'ironL1':.65,'ironL2':.65,'ironL3':.75,'foodL1':.8,'goldwood':.95,'forest3':.85,'karst':.75,'mesa':.8}; WARM={'goldwood':(1.02,1.0,.66),'greenrange':(1.12,1.02,.8),'ironL1':(.88,.88,.8),'ironL2':(.88,.88,.8)}
SOFT=HILLS|{'shrubs','scrub','snowshrub','young','lonepine','deco9','deco10','deco11','deco12','deco14','deco16'}|{p_+f'{k}L{i}' for p_ in('','s_') for k in RES+['coin'] for i in range(1,9)}
def settle(n,im):
    """统一调色；底缘羽化，叫它长在地里而不是摆在地上。"""
    v=np.asarray(im).astype(float); g=(v[...,:3]@(.33,.45,.22))[...,None]; v[...,:3]=(g+(v[...,:3]-g)*SAT.get(n.removeprefix('s_'),.86))*WARM.get(n.removeprefix('s_'),(1,.985,.95))
    if n in SOFT:
        yard_=n[-2]=='L'; w_=im.width; a=np.pad(v[...,3]/255,w_//8); inner=np.clip(blur(a,w_*(.055 if yard_ else .035))*2-1,0,1)**.8; inner=inner[w_//8:-(w_//8),w_//8:-(w_//8)]
        low=np.clip((np.linspace(0,1,im.height)-(.34 if yard_ else .42))/(.24 if yard_ else .3),0,1)[:,None]; v[...,3]*=1-low*(1-inner)
    return Image.fromarray(v.clip(0,255).astype('uint8'),'RGBA')
used={n:max(p[3] for p in pieces if p[2]==i) for i,n in enumerate(order)}; pics={}
for n in order:
    im=settle(n,art[n]); W_=min(im.width,int(used[n]*1.5)); pics[n]=im.resize((W_,max(1,round(im.height*W_/im.width))),Image.LANCZOS)
pics['bridge']=deck(); GAP=8; x0=y0=GAP; row=0; box={}
for n in sorted(pics,key=lambda n:-pics[n].height):
    im=pics[n]
    if x0+im.width+GAP>2048: x0,y0,row=GAP,y0+row+GAP,0
    box[n]=[x0,y0,im.width,im.height]; x0+=im.width+GAP; row=max(row,im.height)
sheet=Image.new('RGBA',(2048,(y0+row+GAP+3)//4*4))
for n,(a,b,*_) in box.items(): sheet.paste(pics[n],(a,b))
# 透明处填上邻近的颜色，缩小显示时边上不发黑
v=np.asarray(sheet).astype(float); al=v[...,3:]/255; fill=np.zeros_like(v[...,:3]); seen=al[...,0]>.5
for sig in (12,4,1.5):
    m=blur(seen.astype(float),sig); near_=np.dstack([blur(v[...,k]*seen,sig) for k in range(3)])/np.maximum(m,1e-6)[...,None]; fill=np.where((m>1e-4)[...,None],near_,fill)
Image.fromarray(np.dstack([np.where(seen[...,None],v[...,:3],fill),v[...,3]]).clip(0,255).astype('uint8'),'RGBA').save(C/'land.png',optimize=True)
# 分条分段：每条高 37，每段宽 1200；条内自远而近，段间次序无碍
OFF,ROW,COL=3200.0,37.0,1200.0
nr,nc=int((H-2*PAD+2*OFF)/ROW)+1,int((W-2*PAD+2*OFF)/COL)+1; bins=[[] for _ in range(nr*nc)]
for p in sorted(pieces):
    j,k=int((p[0]+OFF)/ROW),int((p[1]+OFF)/COL)
    if 0<=j<nr and 0<=k<nc: bins[j*nc+k].append(p)
rec=np.dtype([('x','<u2'),('y','<u2'),('art','u1'),('wide','u1'),('tone','u1'),('lod','u1'),('c','u1'),('r','u1'),('shape','u1'),('gc','u1'),('gr','u1'),('spare','u1')]); flat=[p for q in bins for p in q]
data=np.array([(p[1]+OFF,p[0]+OFF,p[2],min(255,p[3]/2),p[4],p[5],p[6],p[7],p[8],min(255,p[9]),min(255,p[10]),0) for p in flat],rec); start=np.r_[0,np.cumsum([len(q) for q in bins])].astype('<u4')
(C/'land.bin').write_bytes(start.tobytes()+data.tobytes())
json.dump({'rows':nr,'cols':nc,'art':[box[n] for n in order],'yards':{n:order.index(n) for n in order if n[-2]=='L' and n[:2]!='s_'},'bridge':box['bridge'],'tone':TONE,'bridges':[[round(v,3) for v in b] for b in bridges]},open(C/'land.json','w'),separators=(',',':'))
print(w,h,W,H,'画件',len(flat),'合图',sheet.size,'桥',len(bridges),Counter(order[p[2]] for p in flat).most_common(12))

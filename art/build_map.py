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
rock=blur(mask(lambda t:t['terrain']=='mountain',1.),2.6)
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
            a,b=max(0,k-5),min(len(p)-1,e+5); u=np.linspace(0,1,b-a+1)[:,None]; p[a:b+1]=p[a]*(1-u)+p[b]*u
            if e-k>3: bridges.append([*((p[a]+p[b])/2),math.atan2(*(p[b]-p[a])[::-1]),float(np.hypot(*(p[b]-p[a])))])
            k=e+1
        else: k+=1
    roads.append(p)
way=cKDTree(np.vstack(roads))
dist=way.query(np.stack([x.ravel()+STEP/2,y.ravel()+STEP/2],1),distance_upper_bound=128)[0].reshape(h,w).clip(0,127.5)

# ── 物产与地貌的分布 ──
def plain(k,lo,hi,base): return lambda t:base+(1-base)*np.clip((t['level']-lo)/(hi-lo),0,1) if t['terrain']=='plain' and t['resource']==k else 0
rough=.62+.76*fbm(230)
field=blur(mask(lambda t:1. if t.get('suburb') else plain('food',1,4,.42)(t)),1.9)*rough
stone=blur(mask(plain('stone',1,6,.4)),2.1)*rough
iron=blur(mask(plain('iron',1,6,.45)),2.1)*rough
# 伐木之地：林下土色隐约可见
wood=np.maximum(wood,blur(mask(plain('wood',1,6,.3)),2.4)*.46*rough)
snow=np.clip(blur(mask(lambda t:t['region']==3),20)*1.12+(fbm(520)-.5)*.75-.03,0,1)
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
def get(n):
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
 7:(['deco6','forest2','deco6'],['scrub','scrub'],['mesa','mesa','loess'],['loess'],['scrub','deco10','deco14']),
 8:(['deco8','deco2','forest1'],['shrubs','young'],['peak5','pineridge','greenrange'],['peak3','peak9','knoll'],['deco11','deco9','deco13']),
 9:(['southwood','southwood','deco4'],['shrubs','young'],['karst','karst','peak7'],['peak9','knoll'],['deco9','deco11','deco10'])}
LOW={'food':['crops','millet'],'wood':['stumps','saplings'],'stone':['pebbles','slab'],'iron':['redstones','redledge']}
# 色调表：各州草木与山色各偏一分；0 为本色
TONE=[(255,255,255),(238,250,232),(222,232,230),(232,240,252),(236,250,240),(252,240,222),(242,250,240),(252,232,208),(240,244,236),(226,246,226),(206,214,226),(188,198,214)]
near=lambda c,r:[(c+a,r+b) for a,b in ((1,0),(-1,0),(0,1),(0,-1),(1 if r&1 else -1,1),(1 if r&1 else -1,-1))]
def T_(c,r): return T[r*N+c] if 0<=c<N and 0<=r<N else None
def mid(c,r): return K3*(c+(r&1)/2),S*1.5*r
stand=[fbm(620),fbm(300)]; pieces=[]; DETAIL,FAR=1,2
def put(name,X,Y,wide,c,r,tone=0,lod=0,dodge=0):
    """X、Y 为脚下位置。dodge 为须避开官道与江水的半宽。"""
    if dodge:
        for _ in range(3):
            d,i=way.query((X,Y-wide*.12)); need=dodge+17
            if d>=need: break
            v=np.array((X,Y-wide*.12))-way.data[i]; v=v/d if d>1 else np.array((1.,0.)); X+=v[0]*(need-d+1); Y+=v[1]*(need-d+1)
        else:
            if way.query((X,Y-wide*.12))[0]<need*.8: return
        ax,ay=mid(c,r)
        if math.hypot(X-ax,Y-ay)>S*1.25 or pick(river,[X],[Y-wide*.1])[0]>.2: return
    pieces.append((Y,X,get(name),wide,tone,lod,c,r))
hood=rng.random(N*N)
def kind(t): return t['resource'] if t and t['terrain']=='plain' and not t.get('suburb') and t['level'] else None
EXT=22 # 天下之外，群山绵延
for r in range(-EXT,N+EXT):
    for c in range(-EXT,N+EXT):
        g=np.random.default_rng((r+99)*1009+c+99); X,Y=mid(c,r); t=T_(c,r); a,b=g.random(),g.random(); jx,jy=(a-.5),(b-.5)
        if t is None:
            e=T[min(max(r,0),N-1)*N+min(max(c,0),N-1)]['region']; deep=max(-c,c-N+1,-r,r-N+1)
            if g.random()<.62: put(BIO[e][2][int(g.random()*3)],X+jx*50,Y+40+jy*40,S*(2.7+g.random()*1.1),255,255,10 if deep<3 else 11)
            continue
        if t['cityId']: continue
        reg=t['region']; B=BIO[reg]; nb=[T_(*n) for n in near(c,r)]; L=t['level']
        if t['terrain']=='mountain':
            chain=sum(1 for n in nb if n is None or n['terrain']=='mountain')
            if chain>=2:
                put(B[2][int(g.random()*len(B[2]))],X+jx*34,Y+40+jy*26,S*(2.55+g.random()*.75),c,r,reg)
                if g.random()<.4: put(B[3][int(g.random()*len(B[3]))],X+(b-.5)*110,Y+62,S*(1.25+g.random()*.4),c,r,reg,DETAIL)
            else: put(B[3 if g.random()<.62 else 2][int(g.random()*len(B[3]))%2 if len(B[3])>1 else 0],X+jx*24,Y+38,S*(2.0+g.random()*.5),c,r,reg)
        elif t['terrain']=='forest':
            wildn=[n for n,q in zip(near(c,r),nb) if q and q['terrain'] not in('forest','mountain')]
            u=pick(stand[0],[X],[Y])[0]+(g.random()-.5)*.16; sp=B[0][0 if u<.47 else 1 if u<.56 else 2]
            if not wildn:
                put(sp,X-30+jx*26,Y+6+jy*22,S*(1.3+g.random()*.4),c,r,reg,0,24)
                put(B[0][int(g.random()*3)] if g.random()<.22 else sp,X+32+jy*26,Y+46+jx*20,S*(1.15+g.random()*.5),c,r,reg,0,24)
            else:
                ox,oy=np.mean([mid(*n) for n in wildn],0)-(X,Y); l=math.hypot(ox,oy) or 1; ox,oy=ox/l,oy/l
                put(sp,X-ox*24+jx*30,Y+26-oy*22+jy*20,S*(1.1+g.random()*.45),c,r,reg,0,24)
                if g.random()<.75: put(sp,X-oy*42+jx*20,Y+34+ox*30*(1 if jx>0 else -1),S*(.72+g.random()*.35),c,r,reg,0,20)
                for n in wildn:
                    if g.random()<.55:
                        nx,ny=mid(*n); f=.42+g.random()*.3; put(B[1][int(g.random()*len(B[1]))],X+(nx-X)*f+(g.random()-.5)*46,Y+22+(ny-Y)*f+(g.random()-.5)*30,S*(.5+g.random()*.42),c,r,reg,DETAIL,18)
        elif t['terrain']=='plain':
            if t.get('suburb'):
                put(['food2','millet','crops'][int(a*2.99)],X+jx*30,Y+30+jy*20,S*(.95+b*.3),c,r,reg if reg!=3 else 0,0,34); continue
            k=t['resource']; me=hood[r*N+c]+L*.02
            kin=[hood[n[1]*N+n[0]]+q['level']*.02 for n,q in zip(near(c,r),nb) if kind(q)==k]
            head=all(me>v for v in kin) or (L>=5 and sum(v>me for v in kin)==1 and a<.4)
            tier=(L+1)//2; low=LOW[k]; lo=lambda:low[int(g.random()*2)]
            if tier==1:
                n=1+(g.random()<.25) if g.random()<(.62 if L==1 else .8) else 0
                for _ in range(n): put(lo(),X+(g.random()-.5)*78,Y+16+(g.random()-.5)*62,S*(.62+g.random()*.38),c,r,0,DETAIL,20)
            elif head: put(f'{k}{tier}',X+jx*26,Y+34+jy*16,S*{2:1.32,3:1.72,4:2.1}[tier],c,r,0,0,34)
            else:
                if tier>2 and g.random()<.3: put(f'{k}{tier-1}',X+jx*40,Y+28+jy*26,S*(1.0+.12*tier),c,r,0,0,30)
                else:
                    for i in range(1+(g.random()<.45)): put(f'{k}1' if k!='food' and g.random()<.3 else lo(),X+(g.random()-.5)*70,Y+20+(g.random()-.5)*54,S*(.74+g.random()*.36),c,r,0,DETAIL if i or tier<3 else 0,24)
            # 野景：零星散树、乱石、水草；近林处多几株散木
            wild=sum(1 for n in nb if n and n['terrain']=='forest')
            if L<5 and g.random()<.07+.07*wild:
                put(B[1][int(g.random()*len(B[1]))] if wild or g.random()<.5 else B[4][int(g.random()*len(B[4]))],X+(g.random()-.5)*104,Y-14+(g.random()-.5)*40,S*(.55+g.random()*.35),c,r,reg,DETAIL,20)

# ── 光影：丘陵明暗、群山与林木投下的影子，外加各州的底色 ──
def cast(sel,sig,dx,dy):
    o=np.zeros((h,w))
    for Y,X,i,wide,*_ in pieces:
        if sel(order[i],wide):
            j,k=int((Y-wide*.1+wide*dy+PAD)/STEP),int((X+wide*dx+PAD)/STEP)
            if 0<=j<h and 0<=k<w: o[j,k]+=(wide/STEP)**2
    return np.clip(blur(o,sig)*.62,0,1)
HILLS={n for b in BIO.values() for n in b[2]+b[3]}
shade=1-(1-.52*cast(lambda n,v:n in HILLS and v>120,5,.3,-.04))*(1-.4*cast(lambda n,v:n not in HILLS and v>60,2.1,.16,-.02))
roll=fbm(640)*1.5+fbm(250)*.42+rock*.8-river*.3; roll=blur(roll,1.6); gy,gx=np.gradient(roll)
light=.5+.15*np.tanh(-(gx+gy*.8)*5.2)+.05*(fbm(1900)-.5)
light=light*(1-shade)
#      霁原 春青   苍陂 松碧     云岫 雪白      临川 竹翠    星野 秋金      鹤浦 水绿    青崖 赭土       镜泽 湖绿    南陵 浓绿
tint={1:(.99,1.06,.90),2:(.92,.98,.98),3:(1.0,1.02,1.06),4:(.90,1.04,.92),5:(1.12,1.0,.80),6:(.98,1.04,1.0),7:(1.16,.92,.74),8:(.94,1.02,.95),9:(.84,1.0,.84)}
hue=np.dstack([blur(mask(lambda t:tint[t['region']][k],1.),24) for k in range(3)])
rgb=light[...,None]*hue
def img(ch,name,mode): Image.fromarray((np.dstack(ch).clip(0,1)*255).round().astype('uint8'),mode).save(C/name,optimize=True)
img([wood,rock,river,field],'splat.png','RGBA'); img([rgb,steppe],'relief.png','RGBA'); img([dist/127.5,stone,iron,snow],'trace.png','RGBA')
# 云影：一张无缝的小灰图
f=np.fft.fftfreq(128)*128; fy,fx=np.meshgrid(f,f); amp=1/np.maximum(np.hypot(fx,fy),1)**1.9; amp[np.hypot(fx,fy)>30]=0; amp[0,0]=0
c=np.fft.ifft2(np.fft.fft2(np.random.default_rng(4).standard_normal((128,128)))*amp).real; c=(c-c.min())/(c.max()-c.min()); Image.fromarray((c*255).astype('uint8'),'L').save(C/'cloud.png')

# ── 合图与清单 ──
def deck(L=256,B=72):
    """木桥俯视：横板、立栏与两侧的影。"""
    g=np.random.default_rng(9); o=np.zeros((B,L,4)); yy,xx=np.mgrid[0:B,0:L]; plank=(xx//8).astype(int); tone=(.78+.34*g.random(L//8+1))[plank]*(1-.45*((xx%8)==0))
    grain=.92+.16*blur(g.random((B,L)),(3,.6)); col=np.array((150,112,72.))*(tone*grain)[...,None]; o[...,:3]=col; o[...,3]=255*((yy>=9)&(yy<B-13))
    for y0 in (6,B-18):
        o[y0:y0+7,:,:3]=np.array((104,70,42.))*(np.array([1.5,1.3,1.1,1,.9,.7,.5])[:,None,None]); o[y0:y0+7,:,3]=255
        for k in range(4,L-8,42): o[max(0,y0-4):y0+9,k:k+8,:3]=(132,92,56); o[max(0,y0-4),k:k+8,:3]=(196,152,100); o[max(0,y0-4):y0+9,k:k+8,3]=255; o[y0+8,k:k+8,:3]=(60,40,26)
    o[B-11:B-2,:,3]=np.linspace(120,0,9)[:,None]; o[B-11:B-2,:,:3]=(16,18,20); return Image.fromarray(o.clip(0,255).astype('uint8'),'RGBA')
used={n:max(p[3] for p in pieces if p[2]==i) for i,n in enumerate(order)}; pics={}
for n in order:
    im=art[n]; W_=min(im.width,int(used[n]*1.32)); pics[n]=im.resize((W_,max(1,round(im.height*W_/im.width))),Image.LANCZOS)
pics['bridge']=deck(); GAP=8; x0=y0=GAP; row=0; box={}
for n in sorted(pics,key=lambda n:-pics[n].height):
    im=pics[n]
    if x0+im.width+GAP>2048: x0,y0,row=GAP,y0+row+GAP,0
    box[n]=[x0,y0,im.width,im.height]; x0+=im.width+GAP; row=max(row,im.height)
sheet=Image.new('RGBA',(2048,(y0+row+GAP+3)//4*4))
for n,(a,b,*_) in box.items(): sheet.paste(pics[n],(a,b))
sheet.save(C/'land.png',optimize=True)
# 分条分段：每条高 37，每段宽 1200；条内自远而近，段间次序无碍
OFF,ROW,COL=3200.0,37.0,1200.0
nr,nc=int((H-2*PAD+2*OFF)/ROW)+1,int((W-2*PAD+2*OFF)/COL)+1; bins=[[] for _ in range(nr*nc)]
for p in sorted(pieces):
    j,k=int((p[0]+OFF)/ROW),int((p[1]+OFF)/COL)
    if 0<=j<nr and 0<=k<nc: bins[j*nc+k].append(p)
rec=np.dtype([('x','<u2'),('y','<u2'),('art','u1'),('wide','u1'),('tone','u1'),('lod','u1'),('c','u1'),('r','u1')]); flat=[p for q in bins for p in q]
data=np.array([(p[1]+OFF,p[0]+OFF,p[2],min(255,p[3]/2),p[4],p[5],p[6],p[7]) for p in flat],rec); start=np.r_[0,np.cumsum([len(q) for q in bins])].astype('<u4')
(C/'land.bin').write_bytes(start.tobytes()+data.tobytes())
json.dump({'rows':nr,'cols':nc,'art':[box[n] for n in order],'bridge':box['bridge'],'tone':TONE,'bridges':[[round(v,3) for v in b] for b in bridges]},open(C/'land.json','w'),separators=(',',':'))
print(w,h,W,H,'画件',len(flat),'合图',sheet.size,'桥',len(bridges),Counter(order[p[2]] for p in flat).most_common(12))

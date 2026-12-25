"""把战场单兵、倒卒、旗帜与尘土拼成一张图集：client/art/battle/army.png，并写出 client/scripts/battle/army_sheet.gd。"""
from pathlib import Path
from collections import deque
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from crest_kit import trim,back
R=Path(__file__).parent.parent; C=R/'client/art'; B=R/'art/battle'
W=2048; PAD=8
TROOPS=['shield','spear','bow','horse']; POSES=['stand','run1','run2','wind','strike','cheer']
MAN,RIDER=112,150 # 场上身高（未计远近）
cells={} # 名: (图, 画在场上每像素的大小, 落脚横位, 落脚纵位)

def key(im):
    v=np.asarray(im.convert('RGB')).astype(float); over=v[...,1]-np.maximum(v[...,0],v[...,2])
    a=np.clip(1-(over-14)/90,0,1); v[...,1]=np.minimum(v[...,1],np.maximum(v[...,0],v[...,2])+4)
    return Image.fromarray(np.dstack([v,a*255]).astype('uint8'),'RGBA')
def blobs(a):
    """连通块：在四分之一大小上找，矛尖越格也归原主。"""
    s=np.asarray(Image.fromarray((a>60).astype('uint8')*255).resize((a.shape[1]//4,a.shape[0]//4),Image.BOX))>20
    lab=np.zeros(s.shape,int); n=0
    for y,x in zip(*np.nonzero(s)):
        if lab[y,x]: continue
        n+=1; lab[y,x]=n; q=deque([(y,x)])
        while q:
            b,c=q.popleft()
            for i in (-1,0,1):
                for j in (-1,0,1):
                    p,r=b+i,c+j
                    if 0<=p<s.shape[0] and 0<=r<s.shape[1] and s[p,r] and not lab[p,r]: lab[p,r]=n; q.append((p,r))
    return lab,n
def feet(im):
    a=np.asarray(im.getchannel('A'))>90; ys=np.nonzero(a.any(1))[0]; y=ys[-1]; h=y-ys[0]
    xs=np.nonzero(a[int(y-h*.16):y+1].any(0))[0]; return (xs[0]+xs[-1])/2,y,xs[-1]-xs[0]
def ground(im,wide=1.25):
    """垫一片软影，落脚处约在足底略上。"""
    x,y,w=feet(im); m=34; w=min(max(w*wide,60),104 if im.height<190 else 130)
    o=Image.new('RGBA',(im.width+2*m,im.height+m+8)); d=Image.new('L',o.size); ImageDraw.Draw(d).ellipse((x+m-w*.5,y-w*.17,x+m+w*.62,y+w*.17),fill=140)
    o.putalpha(d.filter(ImageFilter.GaussianBlur(6))); o.alpha_composite(im,(m,0)); return o,(x+m)/o.width,(y-4)/o.height
def tan(im,top):
    """黄马灰马一律染作栗色，免得一骑跑动时毛色忽变。"""
    v=np.asarray(im).astype(float); c=v[...,:3]; r,g,b=c[...,0],c[...,1],c[...,2]; l=c.mean(2); hi=np.maximum(c.max(2),1)
    m=np.clip((g/hi-.6)*9,0,1)*np.clip((l-46)/40,0,1); m[:int(im.height*top)]=0
    c+=(l[...,None]*np.array([1.32,.86,.52])-c)*m[...,None]*.92; return Image.fromarray(v.clip(0,255).astype('uint8'),'RGBA')
def blue(im):
    v=np.asarray(im).astype(float); r,g,b=v[...,0],v[...,1],v[...,2]; m=np.clip((r-np.maximum(g,b)*1.45)/26,0,1)[...,None]
    l=(r*.6+g*.3+b*.1)[...,None]; v[...,:3]+=(l*np.array([.42,.78,1.5])-v[...,:3])*m; return Image.fromarray(v.clip(0,255).astype('uint8'),'RGBA')
def bright(im,k=1.22,g=.9):
    v=np.asarray(im).astype(float); l=v[...,:3].mean(2,keepdims=True); dull=np.clip((1.34-v[...,:1]/np.maximum(v[...,1:2],1))*6,0,1)*(v[...,2:3]<l) # 铁甲去黄
    v[...,:3]=((l+(v[...,:3]-l)*(.84-.42*dull))*[1.02,.95,.98]).clip(0,255); v[...,:3]=255*(v[...,:3]/255)**g*k; return Image.fromarray(v.clip(0,255).astype('uint8'),'RGBA')

for side,name in (('mine','army_back'),('foe','army_front')):
    im=key(Image.open(B/f'{name}.png').resize((1536,1024),Image.LANCZOS)); a=np.asarray(im)[...,3]; lab,n=blobs(a); own={}
    for i in range(1,n+1):
        ys,xs=np.nonzero(lab==i)
        if len(ys)<6: continue
        own.setdefault((int(ys.mean()*4//256),int(xs.mean()*4//256)),[]).append(i)
    assert len(own)==24,(name,len(own))
    full=np.kron(lab,np.ones((4,4),int))
    for r,t in enumerate(TROOPS):
        ks=[]
        for c in range(6):
            m=np.isin(full,own[r,c]); g=Image.fromarray((m*255).astype('uint8')).filter(ImageFilter.MaxFilter(5)); one=im.copy(); one.putalpha(Image.fromarray(np.minimum(a,np.asarray(g)))); one=one.crop(one.getchannel('A').point(lambda v:255*(v>30)).getbbox())
            if side=='foe': one=one.resize((round(one.width*.78),round(one.height*.78)),Image.LANCZOS) # 正面一张画得大些
            ks.append(one)
        k=MAN/166 if t!='horse' else RIDER/196 if side=='mine' else RIDER/182
        for c,(p,one) in enumerate(zip(POSES,ks)):
            if t=='horse' and side=='mine': one=tan(one,.34)
            o,x,y=ground(bright(one),1.25 if t!='horse' else 1.0); cells[f'{side}_{t}_{p}']=(o,k,x,y)
    for t in TROOPS:
        tag='_foe' if side=='foe' else ''; tall=MAN if t!='horse' else RIDER
        for p,f in (('flee',f'{t}_run_back_foe' if side=='foe' else f'{t}_run_front'),('fall',f'{t}_fall{tag}'),('down',f'{t}_down{tag}')):
            one=bright(Image.open(B/f'{f}.png').convert('RGBA'),1.12)
            if p=='flee': o,x,y=ground(one); k=tall/190
            elif p=='fall': o,x,y=one,.45,.92; k=tall/178
            else: o,x,y=ground(one,.7); y=.72; x=.5; k=tall/(205 if t=='horse' else 190)
            cells[f'{side}_{t}_{p}']=(o,k,x,y)
# 弩兵、骑射手：姿势同上，逃、倒、卧借弓兵与骑兵；战车只有停与发两式
KIN={'crossbow':'bow','horsebow':'horse'}
for side,name in (('mine','more_back.png'),('foe','more_front.jpg')):
    src=Image.open(B/name).convert('RGB'); im=key(src); a=np.asarray(im)[...,3]; lab,n=blobs(a); own={}; ch,cw=a.shape[0]/2,a.shape[1]/6
    for i in range(1,n+1):
        ys,xs=np.nonzero(lab==i)
        if len(ys)>=6: own.setdefault((int(ys.mean()*4//ch),int(xs.mean()*4//cw)),[]).append(i)
    assert len(own)==12,(name,len(own)); full=np.kron(lab,np.ones((4,4),int)); full=np.pad(full,((0,a.shape[0]-full.shape[0]),(0,a.shape[1]-full.shape[1])))
    for r,t in enumerate(KIN):
        k=None
        for c,p in enumerate(POSES):
            m=np.isin(full,own[r,c]); g=Image.fromarray((m*255).astype('uint8')).filter(ImageFilter.MaxFilter(5)); one=im.copy(); one.putalpha(Image.fromarray(np.minimum(a,np.asarray(g)))); one=one.crop(one.getchannel('A').point(lambda v:255*(v>30)).getbbox())
            tall=MAN if r==0 else RIDER; k=k or tall/one.height; z=min(1,150/one.height/1.0) if side=='foe' else 1
            if z<1: one=one.resize((round(one.width*z),round(one.height*z)),Image.LANCZOS)
            o,x,y=ground(bright(one),1.25 if r==0 else 1.0); cells[f'{side}_{t}_{p}']=(o,k/z,x,y)
        for p in ('flee','fall','down'): cells[f'{side}_{t}_{p}']=f'{side}_{KIN[t]}_{p}'
for side,name in (('mine','engine_back'),('foe','engine_front')):
    im=key(Image.open(B/f'{name}.jpg')); a=np.asarray(im)[...,3]; lab,n=blobs(a); w,h=im.size; own={}
    for i in range(1,n+1):
        ys,xs=np.nonzero(lab==i)
        if len(ys)>=20: own.setdefault((int(ys.mean()*8//h),int(xs.mean()*12//w)),[]).append(i)
    full=np.kron(lab,np.ones((4,4),int))
    for c,t in enumerate(('cart','ram','catapult')):
        k=None
        for r,p in enumerate(('stand','strike')):
            m=np.isin(full,own[r,c]); g=Image.fromarray((m*255).astype('uint8')).filter(ImageFilter.MaxFilter(5)); one=im.copy(); one.putalpha(Image.fromarray(np.minimum(a,np.asarray(g)))); one=one.crop(one.getchannel('A').point(lambda v:255*(v>30)).getbbox())
            one=one.resize((round(one.width*.66),round(one.height*.66)),Image.LANCZOS); k=k or {'cart':215,'ram':215,'catapult':205}[t]/one.width; cells[f'{side}_{t}_{p}']=(bright(one,1.12),k,.5,.93)
        for p,q in (('run1','stand'),('run2','stand'),('wind','stand'),('cheer','stand'),('flee','stand'),('fall','stand')): cells[f'{side}_{t}_{p}']=f'{side}_{t}_{q}'
        cells[f'{side}_{t}_down']='wreck'
def prop(n,path,tall,x,y,size,f=lambda i:i):
    im=f(Image.open(C/path).convert('RGBA')); im=im.crop(im.getchannel('A').point(lambda v:255*(v>30)).getbbox()); im.thumbnail((size,size),Image.LANCZOS); cells[n]=(im,tall/im.height,x,y)
prop('flag_mine','fx/banner_red.png',206,.03,.97,330,lambda i:bright(i,1.25)); prop('flag_foe','fx/banner_red.png',206,.03,.97,330,lambda i:bright(blue(i),1.25))
# 品阶：二档三档的军旗与背旗
for t in (2,3): prop(f'flag_mine{t}','fx/banner_red.png',206,.03,.97,260,lambda i:bright(trim(i,t),1.25)); prop(f'flag_foe{t}','fx/banner_red.png',206,.03,.97,260,lambda i:bright(blue(trim(i,t)),1.25))
for n,ax in (('back_a',.88),('back_b',.97)):
    for t,side in ((t,s) for t in ('','3') for s in ('mine','foe')): im=trim(back(n),3,.42) if t else back(n); im=blue(im) if side=='foe' else im; im.thumbnail((150,150),Image.LANCZOS); cells[f'{n}{t}_{side}']=(im,92/im.height,ax,.99)
prop('broken','map/broken.png',50,.5,.7,150); prop('wreck','map/broken.png',96,.5,.7,240); prop('splash','fx/spray.png',46,.5,.95,120)
def soft(w,h,power=1.6):
    y,x=np.mgrid[-1:1:h*1j,-1:1:w*1j]; return np.clip(1-np.hypot(x,y),0,1)**power
rng=np.random.default_rng(4); noise=np.asarray(Image.fromarray((rng.random((9,9))*255).astype('uint8')).resize((112,112),Image.BICUBIC),float)/255
puff=soft(112,112,.8)*(.45+.75*noise); cells['puff']=(Image.fromarray(np.dstack([np.full((112,112,3),255.)*(.82+.18*noise[...,None]),puff.clip(0,1)*255]).astype('uint8'),'RGBA'),80/112,.5,.6)
sand=soft(300,40,1.2); cells['sand']=(Image.fromarray(np.dstack([np.full((40,300,3),255.),sand*255]).astype('uint8'),'RGBA'),1.5,.5,.5)
def tiny(n,draw,k,size=48,blur=0):
    im=Image.new('RGBA',(size*4,size*4)); draw(ImageDraw.Draw(im)); im=im.resize((size,size),Image.LANCZOS)
    cells[n]=(im.filter(ImageFilter.GaussianBlur(blur)) if blur else im,k,.5,.5)
tiny('leaf',lambda d:(d.polygon([(20,100),(60,56),(110,44),(172,92),(118,132),(62,136)],fill=(206,112,38,255)),d.line([(20,100),(172,92)],fill=(120,52,20,255),width=7)),.62)
tiny('grass',lambda d:(d.polygon([(20,120),(96,74),(176,60),(100,96)],fill=(176,184,96,255)),),.5)
tiny('chip',lambda d:d.ellipse((52,52,140,140),fill=(244,248,255,235)),.3,blur=1)
tiny('drop',lambda d:d.ellipse((66,40,122,150),fill=(206,236,246,220)),.34,blur=1)
tiny('ember',lambda d:(d.ellipse((30,30,162,162),fill=(255,110,30,70)),d.ellipse((74,74,118,118),fill=(255,210,120,255))),.6,blur=1)
def arrow(d): d.line([(96,20),(96,180)],fill=(146,110,66,255),width=11); d.polygon([(72,14),(120,14),(110,66),(96,78),(82,66)],fill=(170,52,38,255))
tiny('stuck',arrow,.86)
# 借用他格者只记名，不重复入图
alias={n:v for n,v in cells.items() if isinstance(v,str)}; cells={n:v for n,v in cells.items() if not isinstance(v,str)}
# 高者在前，逐层码放
sheet=Image.new('RGBA',(W,W*2)); x=y=PAD; shelf=0; spot={}
for n,(im,*_) in sorted(cells.items(),key=lambda e:-e[1][0].height):
    if x+im.width+PAD>W: x=PAD; y+=shelf+PAD; shelf=0
    sheet.paste(im,(x,y)); spot[n]=(x,y); x+=im.width+PAD; shelf=max(shelf,im.height)
H=(y+shelf+PAD+3)//4*4; assert H<=3072,H; sheet=sheet.crop((0,0,W,H)); sheet.save(C/'battle/army.png')
with open(R/'client/scripts/battle/army_sheet.gd','w') as f:
    f.write('class_name ArmySheet\n## 由 art/army_atlas.py 生成，勿手改。每格：图集中的左、上、宽、高（占比），场上宽、高，落脚处的横、纵（占比）。\n\nconst CELLS := {\n')
    for n in [*cells,*alias]:
        im,k,ax,ay=cells[alias.get(n,n)]; a,b=spot[alias.get(n,n)]; f.write('\t"%s": [%s],\n'%(n,', '.join('%.5f'%v for v in (a/W,b/H,im.width/W,im.height/H,im.width*k,im.height*k,ax,ay))))
    f.write('}\n')
print(len(cells),W,H,(C/'battle/army.png').stat().st_size)

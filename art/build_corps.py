"""兵种品阶：由 art/corps/<系>.png（绿底 3×2）切出 24 张画像到 client/art/corps/，再备好沙场上的小件 art/corps/bits/（供 army_atlas、build_host 拼入图集）。"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter as F
from collections import deque
R=Path(__file__).parent; S=R/'corps'; O=R.parent/'client/art/corps'; B=S/'bits'; O.mkdir(parents=True,exist_ok=True); B.mkdir(exist_ok=True)
RANKS=['1','3','5a','5b','8a','8b']; TALL=392; WIDE=364
STEP=[(i,j) for i in (-1,0,1) for j in (-1,0,1) if i or j]
def key(im):
    v=np.asarray(im.convert('RGB')).astype(float); top=np.maximum(v[...,0],v[...,2]); over=v[...,1]-top
    a=np.clip(1-(over-24)/120,0,1); a=np.asarray(Image.fromarray((a*255).astype('uint8')).filter(F.GaussianBlur(.6)),float)/255; a=np.clip((a-.22)/.7,0,1)
    # 边上半透明处不可信，颜色由近旁实处一圈圈晕出
    v[...,1]=np.minimum(v[...,1],top+3); w=((a>.96)&(over<16)).astype(float); solid=w[...,None]; c=v*solid; done=w>0; near=v.copy()
    for _ in range(5):
        k=sum(np.roll(w,d,(0,1)) for d in STEP); m=sum(np.roll(c,d,(0,1)) for d in STEP); new=~done&(k>0)
        near[new]=(m[new]/k[new][:,None]); c[new]=near[new]; w[new]=1; done|=new
    v=np.where((a<.96)[...,None],near,v)
    # 须发、马鬃、箭羽细处仍透着绿，贴边数像素内再压一道
    rim=np.asarray(Image.fromarray(((a>.5)*255).astype('uint8')).filter(F.MinFilter(9)))<128; lim=np.maximum(v[...,0]*.86,v[...,2]); v[...,1]=np.where(rim,np.minimum(v[...,1],lim),v[...,1])
    return v,a
def label(s):
    """连通块。"""
    lab=np.zeros(s.shape,int); n=0
    for y,x in zip(*np.nonzero(s)):
        if lab[y,x]: continue
        n+=1; lab[y,x]=n; q=deque([(y,x)])
        while q:
            b,c=q.popleft()
            for i,j in STEP:
                p,r=b+i,c+j
                if 0<=p<s.shape[0] and 0<=r<s.shape[1] and s[p,r] and not lab[p,r]: lab[p,r]=n; q.append((p,r))
    return lab,n
def cells(im,cols=3,rows=2):
    v,a=key(im); h,w=a.shape; q=np.asarray(Image.fromarray(((a>.2)*255).astype('uint8')).resize((w//4,h//4),Image.BOX))>8; lab,n=label(q); lab=np.kron(lab,np.ones((4,4),int))*(a>0); ys,xs=np.nonzero(lab); own=lab[ys,xs]; m=np.bincount(own,minlength=n+1)
    cy=np.bincount(own,ys,minlength=n+1)/np.maximum(m,1); cx=np.bincount(own,xs,minlength=n+1)/np.maximum(m,1)
    at=np.where(m>120,(cy*rows//h).astype(int)*cols+(cx*cols//w).astype(int),-1); at[0]=-1; cell=at[lab]
    assert all((m[at==i]>4000).any() for i in range(cols*rows))
    for i in range(cols*rows):
        o=Image.fromarray(np.dstack([v.clip(0,255),np.where(cell==i,a,0)*255]).astype('uint8'),'RGBA'); yield o.crop(o.getchannel('A').point(lambda q:255*(q>40)).getbbox())
def bright(im,g=.8,k=1.06):
    """界面底子多为暗色，暗部略提。"""
    v=np.asarray(im).astype(float); v[...,:3]=255*(v[...,:3]/255)**g*k; v[v[...,3]<3]=0; return Image.fromarray(v.clip(0,255).astype('uint8'),'RGBA')
def hat(im):
    """游骑的毡帽：帽顶的朱红与雪白改作褐毡灰裘。"""
    v=np.asarray(im).astype(float); n=int(im.height*.115); q=v[:n,:,:3]; l=q.mean(2,keepdims=True); r=np.clip((q[...,:1]-q[...,1:2]*1.7)/20,0,1); w=np.clip((l-95)/60,0,1)*np.clip(1-(np.arange(n)[:,None,None]-n*.8)/(n*.2),0,1)
    q=q+(l*np.array([.95,.68,.46])-q)*r; v[:n,:,:3]=q+(l*np.array([.72,.6,.47])-q)*w; return Image.fromarray(v.clip(0,255).astype('uint8'),'RGBA')
def piece(n,t,box,outline,pole):
    """自画像上取一面背旗，旗杆照原斜度接长，可插在小卒背后。"""
    x,y,X,Y=box; c=Image.open(S/f'{t}.png').crop(box); v,a=key(c); m=Image.new('L',(c.width,c.height)); ImageDraw.Draw(m).polygon(outline,fill=255); a=a*(np.asarray(m)/255)
    o=Image.new('RGBA',(c.width+40,c.height+90)); d=ImageDraw.Draw(o); (px,py),(qx,qy)=pole; d.line((px,py,qx,qy),fill=(46,32,24,255),width=8); d.line((px-1,py,qx-1,qy),fill=(120,84,54,255),width=3)
    o.alpha_composite(Image.fromarray(np.dstack([v.clip(0,255),a*255]).astype('uint8'),'RGBA')); bright(o.crop(o.getbbox())).save(B/f'{n}.png')
piece('back_a','bow',(540,505,620,740),[(0,30),(66,0),(79,0),(79,186),(66,186),(30,205),(0,205)],((75,170),(75,300)))
piece('back_b','horse',(500,505,672,680),[(0,40),(140,0),(168,0),(168,128),(100,130),(40,175),(0,175)],((160,112),(174,240)))
def put(name,o):
    k=min(TALL/o.height,WIDE/o.width,1); o=bright(o.resize((round(o.width*k),round(o.height*k)),Image.LANCZOS)); o.save(O/f'{name}.png',optimize=True); print(name,o.size)
# 弩兵、骑射手与三种战车：units.jpg、engines_*.jpg 皆绿底一行三格；战车初样取自大地图
for f,ns in (('units',('crossbow_1','horsebow_1','horsebow_4')),('engines_mid',('cart_4','ram_4','catapult_4')),('engines_top',('cart_8','ram_8','catapult_8'))):
    for n,o in zip(ns,cells(Image.open(S/f'{f}.jpg'),3,1)): put(n,o)
for n in ('cart','ram','catapult'): put(f'{n}_1',Image.open(O.parent/f'map/{n}.png').convert('RGBA'))
total=0
for t in ('shield','spear','bow','horse'):
    if not (S/f'{t}.png').exists(): print('缺',t); continue
    for r,o in zip(RANKS,cells(Image.open(S/f'{t}.png'))):
        k=min(TALL/o.height,WIDE/o.width,1); o=bright(o.resize((round(o.width*k),round(o.height*k)),Image.LANCZOS)); o=hat(o) if (t,r)==('horse','5b') else o; p=O/f'{t}_{r}.png'; o.save(p,optimize=True); total+=p.stat().st_size; print(t,r,o.size,p.stat().st_size//1024)
print('画像共',round(total/1048576,2),'MB')

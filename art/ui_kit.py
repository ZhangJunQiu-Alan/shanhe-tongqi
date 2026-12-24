"""「军帐案头」控件材质：漆木、朱漆、旧铜、绢帛、竹简。输出九宫格贴图到 client/art/ui。"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
OUT=Path(__file__).parent.parent/'client/art/ui'; OUT.mkdir(parents=True,exist_ok=True)
R=np.random.default_rng(7); SS=3
def noise(w,h,sx,sy,seed):
    r=np.random.default_rng(seed); a=r.random((max(2,h//sy+2),max(2,w//sx+2)))
    return np.asarray(Image.fromarray((a*255).astype('uint8')).resize((w,h),Image.BICUBIC),float)/255
def grain(w,h,seed,vertical=False):
    """髹漆木面：长丝木纹、拂刷痕与大片明暗，无方格。"""
    if vertical: return grain(h,w,seed).T
    yy=np.arange(h)[:,None]+18*(noise(w,h,w//2,h//2,seed+7)-.5)  # 木纹随势微曲
    line=np.random.default_rng(seed).random(h*2+80); line=np.convolve(line,[.25,.5,.25],'same')
    fib=line[np.clip(yy+20,0,h*2).astype(int)]
    return .3*fib+.28*noise(w,h,w//2,5,seed+1)+.14*noise(w,h,40,3,seed+2)+.28*noise(w,h,w//2,h//2,seed+3)
def fill(color,g,amp,light=.10):
    h,w=g.shape; y=np.linspace(1,-1,h)[:,None]
    v=1+(g-.5)*amp+y*light
    return np.clip(np.array(color)[None,None]*v[...,None],0,255)
MAT=Path(__file__).parent/'scenes/materials.png'
def painted(kind,w,h,color,amount=.85,light=.1):
    """用画好的漆木、朱漆、绢帛、旧铜（materials 四格）作底，统一到界面色调；未画则返回 None。"""
    if not MAT.exists(): return None
    im=Image.open(MAT).convert('RGB'); k=im.width//2; m=k//16; x,y=(kind%2)*k,(kind//2)*k
    im=im.crop((x+m,y+m,x+k-m,y+k-m)); r=max(w/im.width,h/im.height,.5); im=im.resize((max(w,int(im.width*r)),max(h,int(im.height*r))),Image.LANCZOS).crop((0,0,w,h))
    t=np.asarray(im,float); broad=np.asarray(im.filter(ImageFilter.GaussianBlur(60)),float); t=t/np.maximum(broad,8)  # 去掉大块明暗，只留笔触
    v=1+(np.clip(t,.4,1.9)-1)*amount; y=np.linspace(1,-1,h)[:,None,None]
    return np.clip(np.array(color)[None,None]*v*(1+y*light),0,255)
def shape(w,h,cut,inset):
    """四角削肩的漆匣轮廓：斜切而不圆，不做锯齿阶。"""
    m=Image.new('L',(w*SS,h*SS)); d=ImageDraw.Draw(m); i=inset*SS; c=max(0,int((cut-inset*.42)*SS)); W,H=w*SS-1-i,h*SS-1-i
    d.polygon([(i+c,i),(W-c,i),(W,i+c),(W,H-c),(W-c,H),(i+c,H),(i,H-c),(i,i+c)],fill=255)
    return np.asarray(m.resize((w,h),Image.LANCZOS),float)/255
def blur(a,r): return np.asarray(Image.fromarray((a*255).astype('uint8')).filter(ImageFilter.GaussianBlur(r)),float)/255
def plate(name,w,h,face,edge,seed,cut=14,rim=4,amp=.55,line=True,shadow=True,vertical=False,light=.10,boss=False):
    pad=8 if shadow else 0
    a=shape(w,h,cut,pad); b=shape(w,h,cut,pad+rim); c=shape(w,h,cut,pad+rim+6); d=shape(w,h,cut,pad+rim+8)
    # 铜边受左上光：上左亮、下右暗，带磨损
    y,x=np.mgrid[1:-1:h*1j,1:-1:w*1j]; lit=1+.42*np.clip((np.where(np.abs(y)>np.abs(x),y,x*.7)),-1,1)
    metal=np.array(edge)[None,None]*(lit*(.72+.56*noise(w,h,11,11,seed+9)))[...,None]
    kind=1 if name.startswith('red') or name=='tab_on' else 2 if name=='silk' else 0
    body=painted(kind,w,h,face,.4 if kind==2 else .5,light)
    if body is None: body=fill(face,grain(w,h,seed,vertical),amp,light)
    old=painted(3,w,h,edge,.7,0)
    if old is not None: metal=old*lit[...,None]
    inner=np.clip(1-blur(b,11),0,1); body*=1-.8*inner[...,None]
    rgb=metal*(1-b[...,None])+body*b[...,None]
    if line:
        k=((c-d)*.55)[...,None]*(.35+.65*noise(w,h,23,23,seed+4))[...,None]; rgb=rgb*(1-k)+np.array(edge)*1.1*k
    if boss:  # 四角铜钉
        n=pad+rim+15
        for cx,cy in ((n+cut//2,n+cut//2),(w-n-cut//2,n+cut//2),(n+cut//2,h-n-cut//2),(w-n-cut//2,h-n-cut//2)):
            yy,xx=np.mgrid[:h,:w]; r=np.hypot(xx-cx,yy-cy); m=np.clip(7.5-r,0,1)[...,None]; sh=np.clip(1-(r-6)/5,0,1)[...,None]*.6
            rgb=rgb*(1-sh); g=np.array(edge)*(1.25-.1*((xx-cx)+(yy-cy))[...,None]*.8); rgb=rgb*(1-m)+g*m
    sh=blur(a,5)*.55 if shadow else a*0
    alpha=np.maximum(a,np.roll(sh,3,0) if shadow else 0); rgb=rgb*a[...,None]
    Image.fromarray(np.dstack([np.clip(rgb,0,255),alpha*255]).astype('uint8'),'RGBA').save(OUT/f'{name}.png')
BRONZE=(150,116,68); OLD=(96,76,48)
plate('panel',720,900,(40,28,21),BRONZE,11,cut=0,rim=5,amp=.42)
ORN=Path(__file__).parent/'scenes/ornaments.png'
if ORN.exists():  # 弹窗四角压铜角花
    o=np.asarray(Image.open(ORN).convert('RGB').crop((0,0,Image.open(ORN).width//4,Image.open(ORN).height//4)),float)
    a=np.clip(1-(o[...,1]-np.maximum(o[...,0],o[...,2])-18)/70,0,1); o[...,1]=np.minimum(o[...,1],np.maximum(o[...,0],o[...,2])+6)
    c=Image.fromarray(np.dstack([o*.86,a*255]).astype('uint8'),'RGBA'); c=c.crop(c.getchannel('A').point(lambda v:255*(v>40)).getbbox()).resize((92,92),Image.LANCZOS)
    f=OUT/'panel.png'; im=Image.open(f)
    for x,y,t in ((4,4,None),(im.width-96,4,Image.FLIP_LEFT_RIGHT),(4,im.height-96,Image.FLIP_TOP_BOTTOM),(im.width-96,im.height-96,Image.ROTATE_180)): im.alpha_composite(c.transpose(t) if t is not None else c,(x,y))
    im.save(f)
plate('slab',640,240,(48,35,26),OLD,21,cut=16,rim=2,amp=.42)
plate('slab_hot',640,240,(64,42,28),(196,152,88),22,cut=16,rim=3,amp=.4)
plate('btn',360,132,(70,51,35),BRONZE,31,cut=15,rim=3,light=.2,amp=.4)
plate('btn_down',360,132,(42,30,22),OLD,31,cut=15,rim=3,light=-.2,amp=.4)
plate('btn_off',360,132,(38,34,30),(70,63,54),33,cut=15,rim=2,light=.02,amp=.3)
plate('red',360,132,(146,39,28),(204,160,94),41,cut=15,rim=3,light=.24,amp=.36)
plate('red_down',360,132,(92,24,19),BRONZE,41,cut=15,rim=3,light=-.2,amp=.36)
plate('silk',720,420,(214,196,160),(128,98,60),51,cut=20,rim=2,amp=.12,light=.03)
plate('slip',96,256,(150,118,74),(92,68,40),61,cut=6,rim=2,amp=.4,vertical=True,line=False)
plate('tab',360,112,(44,32,24),OLD,71,cut=12,rim=2,line=False,amp=.4)
plate('tab_on',360,112,(120,34,26),(198,154,88),72,cut=12,rim=2,light=.2,amp=.4)
plate('bar',96,40,(18,13,10),OLD,81,cut=6,rim=2,line=False,shadow=False)
for n,c in {'fill_gold':(176,128,58),'fill_red':(150,46,34),'fill_green':(108,128,66),'fill_blue':(74,104,118)}.items():
    g=grain(256,24,90); Image.fromarray(fill(c,g,.4,.35).astype('uint8')).save(OUT/f'{n}.png')
for q,c in {'liang':(108,126,134),'you':(120,80,132),'jue':(196,142,64),'tian':(206,84,58),'shen':(226,220,204)}.items():
    plate(f'card_{q}',288,400,(26,20,16),c,100+len(q),cut=16,rim=5)
# 朱砂印泥
def seal(n):
    s=128; e=noise(s,s,5,5,120); m=shape(s,s,4,6); m*=np.clip((noise(s,s,3,3,121)-.05)*9,0,1)*.25+.75; m*=(e>.03)
    Image.fromarray(np.dstack([fill((168,40,30),e,.3,0),m*255]).clip(0,255).astype('uint8'),'RGBA').filter(ImageFilter.SMOOTH).save(OUT/f'{n}.png')
seal('seal')
def chip(n):
    s=96; m=shape(s,s,14,4); b=shape(s,s,14,9); g=fill((232,226,214),grain(s,s,140),.3,.25)*b[...,None]+fill((150,140,126),grain(s,s,141),.4,.2)*(1-b[...,None])
    Image.fromarray(np.dstack([g,m*255]).clip(0,255).astype('uint8'),'RGBA').save(OUT/f'{n}.png')
chip('chip')
# 墨迹横幅：大标题的底
w,h=1024,256; x=np.linspace(0,1,w)[None]; y=np.abs(np.linspace(-1,1,h))[:,None]
e=.62+.25*(noise(w,h,60,h,130)-.5)-.5*np.clip((x-.62)/.38,0,1)**2; fib=noise(w,h,160,2,131)
a=np.clip((e-y)*7,0,1)*np.clip((fib-.75*np.clip((x-.45)/.55,0,1))*5,0,1)*np.clip(x*14,0,1)
Image.fromarray(np.dstack([np.full((h,w,3),(14,10,8)),a*225]).astype('uint8'),'RGBA').save(OUT/'ink.png')
# 光、尘、烬
s=128; yy,xx=np.mgrid[-1:1:s*1j,-1:1:s*1j]; r=np.hypot(xx,yy)
Image.fromarray(np.dstack([np.full((s,s,3),255),np.clip(1-r,0,1)**2.2*255]).astype('uint8'),'RGBA').save(OUT/'glow.png')
s=512; yy,xx=np.mgrid[-1:1:s*1j,-1:1:s*1j]; r=np.hypot(xx,yy); t=np.arctan2(yy,xx)
ray=(.5+.5*np.sin(t*9+np.sin(t*4)*1.7))**3*.7+(.5+.5*np.sin(t*23+1))**4*.4
Image.fromarray(np.dstack([np.full((s,s,3),255),np.clip(ray*np.clip(1-r,0,1)**1.4,0,1)*255]).astype('uint8'),'RGBA').save(OUT/'rays.png')

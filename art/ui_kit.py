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
    f=(lambda x,y,s:noise(w,h,y,x,s)) if vertical else (lambda x,y,s:noise(w,h,x,y,s))
    return .5*f(90,3,seed)+.3*f(40,2,seed+1)+.2*noise(w,h,14,14,seed+2)
def fill(color,g,amp,light=.10):
    h,w=g.shape; y=np.linspace(1,-1,h)[:,None]
    v=1+(g-.5)*amp+y*light
    return np.clip(np.array(color)[None,None]*v[...,None],0,255)
def shape(w,h,cut,inset):
    """四角内凹的铜包角轮廓，不用圆角矩形。"""
    m=Image.new('L',(w*SS,h*SS)); d=ImageDraw.Draw(m); i=inset*SS; c=cut*SS; W,H=w*SS-1-i,h*SS-1-i
    d.polygon([(i+c,i),(W-c,i),(W-c,i+c//2),(W-c//2,i+c//2),(W-c//2,i+c),(W,i+c),(W,H-c),(W-c//2,H-c),(W-c//2,H-c//2),(W-c,H-c//2),(W-c,H),(i+c,H),(i+c,H-c//2),(i+c//2,H-c//2),(i+c//2,H-c),(i,H-c),(i,i+c),(i+c//2,i+c),(i+c//2,i+c//2),(i+c,i+c//2)],fill=255)
    return np.asarray(m.resize((w,h),Image.LANCZOS),float)/255
def plate(name,w,h,face,edge,seed,cut=14,rim=4,amp=.55,line=True,shadow=True,vertical=False,light=.10):
    pad=8 if shadow else 0
    a=shape(w,h,cut,pad); b=shape(w,h,cut,pad+rim); c=shape(w,h,cut,pad+rim+5); d=shape(w,h,cut,pad+rim+7)
    metal=fill(edge,grain(w,h,seed+9),.75,.28); body=fill(face,grain(w,h,seed,vertical),amp,light)
    inner=np.clip(1-np.asarray(Image.fromarray((b*255).astype('uint8')).filter(ImageFilter.GaussianBlur(9)),float)/255,0,1)
    body*=1-.75*inner[...,None]
    rgb=metal*(1-b[...,None])+body*b[...,None]
    if line:
        k=((c-d)*.5)[...,None]*(.4+.6*noise(w,h,9,9,seed+4))[...,None]; rgb=rgb*(1-k)+np.array(edge)*1.15*k
    worn=(noise(w,h,5,5,seed+5)>.86)*(a-b); rgb*=1-.45*worn[...,None]
    sh=np.asarray(Image.fromarray((a*255).astype('uint8')).filter(ImageFilter.GaussianBlur(5)),float)/255*.55 if shadow else a*0
    alpha=np.maximum(a,np.roll(sh,3,0) if shadow else 0); rgb=rgb*a[...,None]
    Image.fromarray(np.dstack([np.clip(rgb,0,255),alpha*255]).astype('uint8'),'RGBA').save(OUT/f'{name}.png')
BRONZE=(150,116,68); OLD=(96,76,48)
plate('panel',256,256,(38,27,20),BRONZE,11,cut=26,rim=5)
plate('slab',192,192,(46,33,24),OLD,21,cut=14,rim=3)
plate('slab_hot',192,192,(58,38,26),(190,146,82),22,cut=14,rim=4)
plate('btn',192,112,(66,48,33),BRONZE,31,cut=14,rim=4,light=.2)
plate('btn_down',192,112,(40,29,21),OLD,31,cut=14,rim=4,light=-.2)
plate('btn_off',192,112,(38,34,30),(70,63,54),33,cut=14,rim=3,light=.02)
plate('red',192,112,(142,38,28),(198,154,88),41,cut=14,rim=4,light=.24)
plate('red_down',192,112,(92,24,19),BRONZE,41,cut=14,rim=4,light=-.2)
plate('silk',256,256,(214,196,160),(128,98,60),51,cut=20,rim=3,amp=.16,light=.03)
plate('slip',96,256,(150,118,74),(92,68,40),61,cut=6,rim=2,amp=.4,vertical=True,line=False)
plate('tab',192,96,(44,32,24),OLD,71,cut=10,rim=2,line=False)
plate('tab_on',192,96,(120,34,26),(198,154,88),72,cut=10,rim=3,light=.2)
plate('bar',96,40,(18,13,10),OLD,81,cut=6,rim=2,line=False,shadow=False)
for n,c in {'fill_gold':(176,128,58),'fill_red':(150,46,34),'fill_green':(108,128,66),'fill_blue':(74,104,118)}.items():
    g=grain(64,24,90); Image.fromarray(fill(c,g,.5,.35).astype('uint8')).save(OUT/f'{n}.png')
for q,c in {'liang':(108,126,134),'you':(108,74,118),'jue':(188,136,62)}.items():
    plate(f'card_{q}',192,256,(26,20,16),c,100+len(q),cut=16,rim=6)
# 朱砂印泥
def seal(n):
    s=128; e=noise(s,s,5,5,120); m=shape(s,s,4,6); m*=np.clip((noise(s,s,3,3,121)-.05)*9,0,1)*.25+.75; m*=(e>.03)
    Image.fromarray(np.dstack([fill((168,40,30),e,.3,0),m*255]).clip(0,255).astype('uint8'),'RGBA').filter(ImageFilter.SMOOTH).save(OUT/f'{n}.png')
seal('seal')
def chip(n):
    s=96; m=shape(s,s,14,4); b=shape(s,s,14,9); g=fill((232,226,214),grain(s,s,140),.3,.25)*b[...,None]+fill((150,140,126),grain(s,s,141),.4,.2)*(1-b[...,None])
    Image.fromarray(np.dstack([g,m*255]).clip(0,255).astype('uint8'),'RGBA').save(OUT/f'{n}.png')
chip('chip')
def ground(n,c1,c2,seed):
    s=512; pad=128
    def layer(k,sx,sy): return noise(s+pad,s+pad,sx,sy,seed+k)
    v=.45*layer(0,120,90)+.3*layer(1,34,12)+.25*layer(2,9,5); im=np.array(c1)[None,None]*(1-v[...,None])+np.array(c2)[None,None]*v[...,None]
    im*=.9+.22*(layer(3,18,3)[...,None])
    r=np.linspace(0,1,pad)[:,None,None]; o=im[:s,:s].copy(); o[:pad]=im[s:s+pad,:s]*(1-r)+o[:pad]*r
    r=r.transpose(1,0,2); e=im[:s,s:s+pad].copy(); o[:,:pad]=e*(1-r)+o[:,:pad]*r
    Image.fromarray(o.clip(0,255).astype('uint8')).save(OUT/f'{n}.png')
ground('ground',(74,66,40),(122,104,62),200); ground('ground_wood',(40,48,28),(74,78,44),210); ground('ground_rock',(58,54,48),(104,96,84),220); ground('ground_water',(34,50,56),(66,88,92),230)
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

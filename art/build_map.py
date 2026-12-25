"""天下舆图的地表：把画好的地貌做成无缝贴图，并按 shared/map.json 烘出地貌分布与光影底图。地图或原画变动后重跑。"""
import json
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as blur, map_coordinates as sample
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
wood=blur(mask(lambda t:t['terrain']=='forest'),2.2)
rock=blur(mask(lambda t:t['terrain']=='mountain',1.),2.6)
river=blur(mask(lambda t:t['terrain']=='river'),4.6)*1.12
field=blur(mask(lambda t:t['terrain']=='plain' and ((t['resource']=='food' and t['level']>=3) or t.get('suburb') is not None)),1.8)*np.clip(.55+fbm(260),0,1.2)
# 干湿随州而变：东北、西南偏旱，西北、东南青翠；中原半黄半绿
dry={1:.12,2:.35,3:.8,4:.3,5:.5,6:.4,7:.72,8:.3,9:.15}
steppe=np.clip(blur(mask(lambda t:dry[t['region']],.4),26)+(fbm(900)-.5)*1.1,0,1)
Image.fromarray((np.dstack([wood,rock,river,np.clip(field,0,1)]).clip(0,1)*255).astype('uint8'),'RGBA').save(C/'splat.png',optimize=True)
# 光影：起伏的丘陵与群山投下的明暗，外加各州的底色
relief=fbm(520)*.9+rock*1.1+wood*.18-river*.35; relief=blur(relief,1.5); gy,gx=np.gradient(relief)
light=.5+.13*np.tanh(-(gx+gy)*3.4)-.05*blur(rock,6)
tint={1:(1.0,1.03,.98),2:(1.02,1.0,.95),3:(1.06,1.0,.9),4:(.97,1.02,1.0),5:(1.06,1.02,.88),6:(1.0,1.02,1.0),7:(1.07,.97,.88),8:(1.0,1.0,.98),9:(.95,1.03,1.02)}
hue=np.dstack([blur(mask(lambda t:tint[t['region']][k],1.),30) for k in range(3)])
rgb=light[...,None]*hue*(.93+.14*fbm(1500))[...,None]
Image.fromarray((np.dstack([rgb,steppe]).clip(0,1)*255).astype('uint8'),'RGBA').save(C/'relief.png',optimize=True)
print(w,h,W,H)

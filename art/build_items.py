"""把 paint_items.py 的两张画抠成道具图标，并拼出护城与迁城用的合图 client/art/fx/aura.png。"""
from pathlib import Path
import numpy as np
from PIL import Image,ImageFilter
from scipy import ndimage as nd
from paint_items import IDS
R=Path(__file__).parent; C=R.parent/'client/art'
def unmix(im,soft=0):
    """洋红底按混色还原：半透的纱与烟也得真色与真透明度。soft 为整件半透者的本色偏黄几何。"""
    c=np.asarray(im.convert('RGB')).astype(float); m=np.minimum(c[...,0],c[...,2])-c[...,1]; top=np.percentile(m,90)-12
    a=np.clip((top-m)/(top+soft if soft else top-14),0,1); key=np.median(c[m>220],axis=0)
    rgb=(c-(1-a[...,None])*key)/np.maximum(a,.08)[...,None]; r,g,b=[rgb[...,i] for i in range(3)]
    k=(m>-6)|(soft>20)|((soft>0)&(b>.8*g)); rgb[...,0]=np.where(k,np.minimum(r,g*(1+(soft/220 if soft else .22))+(3 if soft else 22)),r); rgb[...,2]=np.where(k,np.minimum(b,g*(1-soft/260)+(3 if soft else 1)),b)
    return np.dstack([rgb.clip(0,255),a*255]).astype('uint8')
def pieces(name):
    """按连通块归入各格，越界的也完整取出。"""
    src=Image.open(R/f'scenes/{name}.png'); v=unmix(src); h,w=v.shape[:2]; lab,n=nd.label(v[...,3]>30); size=nd.sum_labels(np.ones_like(lab),lab,range(1,n+1)); mid=nd.center_of_mass(np.ones_like(lab),lab,range(1,n+1))
    own=np.full(n+1,-1); near=nd.distance_transform_edt(lab==0,return_distances=False,return_indices=True)
    for i,(s,(y,x)) in enumerate(zip(size,mid)):
        if s>60: own[i+1]=int(y/h*4)*3+int(x/w*3)
    cell=own[lab[tuple(near)]]
    for i,k in enumerate(IDS[name]):
        if not k: continue
        a=(unmix(src,{'veil':8,'=dust':38}[k]) if k in ('veil','=dust') else v).copy(); a[...,3]=np.where(cell==i,a[...,3],0); im=Image.fromarray(a,'RGBA'); yield k,im.crop(im.getchannel('A').point(lambda x:255*(x>10)).getbbox())
def fit(im,w,h):
    k=min(w/im.width,h/im.height); q=im.convert('RGBa').resize((max(1,round(im.width*k)),max(1,round(im.height*k))),Image.LANCZOS); return q.convert('RGBA')
P={}
for n in IDS:
    for k,im in pieces(n):
        if k[0]=='=': P[k[1:]]=im; continue
        o=Image.new('RGBA',(256,256)); s=fit(im,240,240); o.alpha_composite(s,((256-s.width)//2,(256-s.height)//2)); (C/'items').mkdir(exist_ok=True); o.save(C/f'items/{k}.png')
# 合图：上半为绕城云带，左右相接；下半为旌旗、车马、云团、尘烟
def mild(im):
    """石青泥金之云，淡作大地图上的烟岚：青绿收成霁色，金线留着。"""
    v=np.asarray(im.convert('RGBA')).astype(float); r,g,b,a=[v[...,i] for i in range(4)]; gold=np.clip((r-b-8)/60,0,1)[...,None]; l=(.3*r+.55*g+.15*b)/255
    t=np.clip((l-.2)/.55,0,1)[...,None]; mist=np.array([84,142,150])*(1-t)+np.array([238,240,226])*t; line=np.array([236,196,104])*(.62+.5*np.clip(l,0,1))[...,None]
    return Image.fromarray(np.dstack([(mist*(1-gold)+line*gold).clip(0,255),a]).astype('uint8'),'RGBA')
cloud={i:mild(Image.open(C/f'dragon/cloud{i}.png')) for i in (1,2,3,4)}
A=Image.new('RGBA',(1024,768)); strip=Image.new('RGBA',(1024,256))
for i,x,y,w in ((1,40,150,330),(3,560,120,300),(1,860,170,300),(4,330,86,170),(2,770,62,170),(3,120,40,190),(1,520,30,200)):
    c=fit(cloud[i],w,999)
    for dx in (0,-1024): 
        if x+dx+c.width>0 and x+dx<1024: strip.paste(Image.alpha_composite(strip.crop((x+dx,y,x+dx+c.width,y+c.height)),c),(x+dx,y))
A.paste(strip,(0,0))
def put(im,x,y,w,h): s=fit(im,w-12,h-12); A.paste(s,(x+(w-s.width)//2,y+h-6-s.height)); print((x+(w-s.width)//2,y+h-6-s.height,*s.size))
from PIL import ImageOps
put(P['ward'],0,256,128,512); put(ImageOps.mirror(P['trek']),128,256,448,320); put(P['dust'],576,256,448,240)
put(cloud[1],128,600,300,160); put(cloud[4],440,520,280,248); put(cloud[2],740,520,280,248)
A.save(C/'fx/aura.png')

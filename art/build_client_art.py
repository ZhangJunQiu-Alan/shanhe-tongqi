"""把 art/ 原图压缩、裁切成客户端贴图。可反复运行，缺图自动跳过。"""
from pathlib import Path
from PIL import Image
R=Path(__file__).parent; C=R.parent/'client/art'
def save(im,p,q=88): p.parent.mkdir(parents=True,exist_ok=True); im.convert('RGB').save(p,quality=q)
def grid(name,cols,rows,ids,out,size,crop):
    f=R/'scenes'/f'{name}.png'
    if not f.exists(): return
    im=Image.open(f); w,h=im.width/cols,im.height/rows
    for i,n in enumerate(ids):
        x,y=i%cols*w,i//cols*h
        save(im.crop((int(x+w*crop),int(y+h*crop),int(x+w*(1-crop)),int(y+h*(1-crop)))).resize((size,size),Image.LANCZOS),C/out/f'{n}.jpg')
for f in (R/'scenes').glob('*.png'):
    if f.stem not in('terrain','buildings','icons','mapobj','appicon'):
        im=Image.open(f); im.thumbnail((1080,1620)); save(im,C/'scenes'/f'{f.stem}.jpg')
for f in (R/'heroes').glob('*.png'):
    im=Image.open(f); im.thumbnail((768,1152)); save(im,C/'heroes'/f'{f.stem}.jpg')
grid('terrain',3,2,['plain','forest','mountain','river','farm','quarry'],'terrain',512,.06)
grid('buildings',4,4,['keep','farm','forest','quarry','mine','store','houses','barracks','drill','hall','academy','forge','clinic','wall','embassy','tower'],'buildings',320,.04)

def keyed(name,ids,out,size):
    """绿幕素材抠图：去绿、去溢色、按内容裁边。"""
    import numpy as np
    f=R/'scenes'/f'{name}.png'
    if not f.exists(): return
    im=np.asarray(Image.open(f).convert('RGB')).astype(float); h,w=im.shape[0]/4,im.shape[1]/4
    for i,n in enumerate(ids):
        x,y=int(i%4*w),int(i//4*h); c=im[y+6:int(y+h)-6,x+6:int(x+w)-6].copy()
        g=c[...,1]-np.maximum(c[...,0],c[...,2]); a=np.clip(1-(g-18)/70,0,1)
        c[...,1]=np.minimum(c[...,1],np.maximum(c[...,0],c[...,2])+6)
        o=Image.fromarray(np.dstack([c,a*255]).astype('uint8'),'RGBA'); b=o.getchannel('A').point(lambda v:255*(v>40)).getbbox()
        if not b: continue
        o=o.crop(b); o.thumbnail((size,size),Image.LANCZOS); p=C/out/f'{n}.png'; p.parent.mkdir(parents=True,exist_ok=True); o.save(p)
keyed('icons',['food','wood','stone','iron','coin','tokens','shards','manual','xp','ore','elixir','speedups','spear','shield','bow','horse'],'icons',128)
keyed('mapobj',['mountain0','mountain1','mountain2','mountain3','forest0','forest1','forest2','forest3','city1','city2','city3','pass','food','wood','stone','iron'],'map',300)
f=R/'scenes/appicon.png'
if f.exists(): (C/'icon').mkdir(exist_ok=True); Image.open(f).convert('RGB').resize((192,192),Image.LANCZOS).save(C/'icon/192.png')

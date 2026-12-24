"""把 art/ 原图压缩、裁切成客户端贴图。可反复运行，缺图自动跳过。"""
from pathlib import Path
from PIL import Image
R=Path(__file__).parent; C=R.parent/'client/art'
def done(f,p): return p.exists() and p.stat().st_mtime>f.stat().st_mtime  # 原图没变就不重做
def save(im,p,q=88): p.parent.mkdir(parents=True,exist_ok=True); im.convert('RGB').save(p,quality=q)
for f in (R/'scenes').glob('*.png'):
    if f.stem not in('terrain','buildings','icons','mapobj','appicon','troops','battle_units','materials','ornaments','equip','tech1','tech2','gear_a','gear_b','gear_c','mapwar','icons2') and not done(f,C/'scenes'/f'{f.stem}.jpg'):
        im=Image.open(f); im.thumbnail((1080,1620)); save(im,C/'scenes'/f'{f.stem}.jpg')
for f in (R/'heroes').glob('*.png'):
    if done(f,C/'heroes'/f'{f.stem}.jpg'): continue
    im=Image.open(f); im.thumbnail((768,1152)); save(im,C/'heroes'/f'{f.stem}.jpg')
def seamless(name,ids,s=384,pad=96):
    """3×2 地貌图切块并四边交叠成无缝贴图。"""
    import numpy as np
    f=R/'scenes'/f'{name}.png'
    if not f.exists(): return
    im=Image.open(f).convert('RGB'); w,h=im.width/3,im.height/2
    for i,n in enumerate(ids):
        x,y=i%3*w,i//3*h
        c=np.asarray(im.crop((int(x+14),int(y+14),int(x+w-14),int(y+14+w-28))).resize((s+pad,s+pad),Image.LANCZOS)).astype(float)
        r=np.linspace(0,1,pad)[:,None,None]
        o=c[:s].copy(); o[:pad]=c[s:]*(1-r)+c[:pad]*r
        r=r.transpose(1,0,2); e=o[:,:s].copy(); e[:,:pad]=o[:,s:]*(1-r)+o[:,:pad]*r
        save(Image.fromarray(e.clip(0,255).astype('uint8')),C/'terrain'/f'{n}.jpg',90)
seamless('terrain',['plain','forest','mountain','river','farm','quarry'])

def city_looks():
    """城池旧貌/盛貌；专画的图未就绪时由现有城池画调色代替。"""
    from PIL import ImageEnhance as E
    base=Image.open(R/'scenes/city.png').convert('RGB')
    for n,sat,lum in (('city_low',.42,.66),('city_high',1.3,1.2)):
        if not (R/'scenes'/f'{n}.png').exists():
            im=E.Brightness(E.Color(base).enhance(sat)).enhance(lum); im.thumbnail((1080,1620)); save(im,C/'scenes'/f'{n}.jpg')
city_looks()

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
keyed('troops',['foot','cavalry','archers','rider','tower','ram','catapult','cart','camp','post','scaffold','works','smoke','fire','flag','broken'],'map',300)
f=R/'scenes/appicon.png'
if f.exists(): (C/'icon').mkdir(exist_ok=True); Image.open(f).convert('RGB').resize((192,192),Image.LANCZOS).save(C/'icon/192.png')
def boot():
    """启动画面：引擎加载阶段显示的品牌字标。"""
    from PIL import ImageDraw,ImageFont
    im=Image.new('RGB',(1080,1920),(18,14,11)); d=ImageDraw.Draw(im)
    f=ImageFont.truetype(str(R.parent/'client/fonts/title.otf'),150)
    d.text((540,900),'山河同契',font=f,fill=(228,212,178),anchor='mm')
    d.rectangle((470,1030,610,1034),fill=(150,46,34)); (C/'icon').mkdir(parents=True,exist_ok=True); im.save(C/'icon/boot.png')
boot()
exec(open(R/'from_paintings.py').read(),{'__file__':str(R/'from_paintings.py')})

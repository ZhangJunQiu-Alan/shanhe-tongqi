"""把 art/ 原图压缩、裁切成客户端贴图。可反复运行，缺图自动跳过。"""
from pathlib import Path
from PIL import Image
R=Path(__file__).parent; C=R.parent/'client/art'
def done(f,p): return p.exists() and p.stat().st_mtime>f.stat().st_mtime  # 原图没变就不重做
def save(im,p,q=88): p.parent.mkdir(parents=True,exist_ok=True); im.convert('RGB').save(p,quality=q)
for f in (R/'scenes').glob('*.png'):
    if f.stem not in('terrain','buildings','icons','mapobj','appicon','troops','battle_units','materials','ornaments','equip','tech1','tech2','gear_a','gear_b','gear_c','mapwar','icons2') and f.stem[:2] not in ('g_','w_','i_') and not done(f,C/'scenes'/f'{f.stem}.jpg'):
        im=Image.open(f); im.thumbnail((1080,1620)); save(im,C/'scenes'/f'{f.stem}.jpg')
for f in (R/'heroes').glob('*.png'):
    if done(f,C/'heroes'/f'{f.stem}.jpg'): continue
    im=Image.open(f); im.thumbnail((768,1152)); save(im,C/'heroes'/f'{f.stem}.jpg')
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
def grid(name,n,ids,out,size):
    """洋红底的物件图：n×n 格，抠底去溢色，按内容裁边。"""
    import numpy as np
    from scipy.ndimage import label
    f=R/'scenes'/f'{name}.png'
    if not f.exists() or done(f,C/out/f'{ids[-1]}.png'): return
    im=np.asarray(Image.open(f).convert('RGB')).astype(float); w=im.shape[1]/n; h=im.shape[0]/n
    m=np.minimum(im[...,0],im[...,2])-im[...,1]; al=np.clip(1-(m-40)/90,0,1)
    spill=np.maximum(m,0)*(al>0); im[...,0]-=spill*.9; im[...,2]-=spill*.9
    # 以连通块归格，画出格线外的一角也不丢
    lab,k=label(al>.25); ys,xs=np.nonzero(lab); own=np.zeros(k+1,int); mass=np.bincount(lab.ravel(),minlength=k+1); mass[0]=0
    cy=np.bincount(lab[ys,xs],ys,minlength=k+1)/np.maximum(mass,1); cx=np.bincount(lab[ys,xs],xs,minlength=k+1)/np.maximum(mass,1)
    own=np.where(mass>30,(cy//h).astype(int)*n+(cx//w).astype(int),-1); cell=own[lab]
    for i,id_ in enumerate(ids):
        a=np.where(cell==i,al,0); o=Image.fromarray(np.dstack([im.clip(0,255),a*255]).astype('uint8'),'RGBA')
        b=o.getchannel('A').point(lambda v:255*(v>40)).getbbox()
        if not b: print('缺',name,id_); continue
        o=o.crop(b); o.thumbnail((size,size),Image.LANCZOS); p=C/out/f'{id_}.png'; p.parent.mkdir(parents=True,exist_ok=True); o.save(p)
grid('w_home',2,[f'home{i}' for i in range(1,5)],'map',560)
grid('w_town',2,[f'town{i}' for i in range(1,5)],'map',620)
grid('w_peak',3,[f'peak{i}' for i in range(1,10)],'map',420)
grid('w_deco',4,[f'deco{i}' for i in range(1,17)],'map',300)
grid('w_res',4,[f'{r}{i}' for r in('food','wood','stone','iron') for i in range(1,5)],'map',310)
grid('w_folk',4,[f'folk{i}' for i in range(1,17)],'map',120)
grid('w_down',4,[f'{t}_{k}' for k in('fall','down','run_front','run_back') for t in('spear','shield','bow','horse')],'battle',190)
grid('i_nav',4,'city heroes recruit campaign world daily alliance reports mail chat ranks more compass find atlas trend'.split(),'nav',160)
grid('i_act',4,'occupy garrison farm drill sweep scout raise move abandon order share build hour speedups writ1 writ8'.split(),'nav',160)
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

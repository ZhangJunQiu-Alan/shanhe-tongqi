"""把 art/ 原图压缩、裁切成客户端贴图。可反复运行，缺图自动跳过。"""
from pathlib import Path
from PIL import Image
R=Path(__file__).parent; C=R.parent/'client/art'
def done(f,p): return p.exists() and p.stat().st_mtime>f.stat().st_mtime  # 原图没变就不重做
def save(im,p,q=88): p.parent.mkdir(parents=True,exist_ok=True); im.convert('RGB').save(p,quality=q)
for f in (R/'scenes').glob('*.png'):
    if f.stem not in('terrain','buildings','icons','mapobj','appicon','troops','battle_units','materials','ornaments','equip','tech1','tech2','gear_a','gear_b','gear_c','mapwar','icons2') and f.stem[:2] not in ('g_','w_','i_','x_','d_') and not done(f,C/'scenes'/f'{f.stem}.jpg'):
        im=Image.open(f); im.thumbnail((1080,1620)); save(im,C/'scenes'/f'{f.stem}.jpg')
for f in (R/'heroes').glob('*.png'):
    if done(f,C/'heroes'/f'{f.stem}.jpg'): continue
    im=Image.open(f); im.thumbnail((768,1152)); save(im,C/'heroes'/f'{f.stem}.jpg')
    im.thumbnail((384,576),Image.LANCZOS); save(im,C/'heroes_s'/f'{f.stem}.jpg')  # 卡片与头像用
def fields():
    """五处战场调到与武将画同一口气：压饱和、压亮，借旧战场画的土石起伏破掉平板的地面，四角收暗。"""
    import numpy as np
    from PIL import ImageEnhance as E,ImageFilter as F
    g=Image.open(R/'scenes/battle.png').convert('L').resize((1080,1620)); g=np.asarray(g).astype(float); far=np.asarray(Image.fromarray(g.astype('uint8')).filter(F.GaussianBlur(120))).astype(float)
    rough=np.clip(g/np.maximum(far,8),.45,1.9)[...,None]; yy,xx=np.mgrid[-1:1:1620j,-1:1:1080j]; edge=(1-.42*np.clip((xx**2*.8+yy**2)-.35,0,1))[...,None]
    for n,src,sat,lum,cast in (('plain','plain',.5,.62,(1.06,.98,.86)),('steppe','plain',.34,.72,(1.3,.98,.66)),('wood','wood',.72,.72,(1.03,.98,.92)),('rock','rock',.8,.66,(.95,.99,1.06)),('river','river',.6,.64,(1.04,.99,.92)),('wall','wall',.72,.76,(1.05,.97,.9))):
        f=R/'scenes'/f'f_{src}.png'
        if not f.exists(): continue
        im=np.asarray(E.Color(Image.open(f).convert('RGB').resize((1080,1620))).enhance(sat)).astype(float)
        # 远景一线不加土石纹
        k=np.clip((yy+.78)/.16,0,1)[...,None]
        save(Image.fromarray((im*lum*np.array(cast)*(1+(rough-1)*.62*k)*edge).clip(0,255).astype('uint8')),C/'scenes'/f'f_{n}.jpg')
fields()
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
def foes():
    """敌军衣甲同色：把倒地与奔逃者的赤衣换作青衣，肤色与马色不动。"""
    import numpy as np
    for t in('spear','shield','bow','horse'):
        for k in('fall','down','run_back'):
            f=C/'battle'/f'{t}_{k}.png'; o=C/'battle'/f'{t}_{k}_foe.png'
            if not f.exists() or done(f,o): continue
            im=np.asarray(Image.open(f).convert('RGBA')).astype(float); r,g,b=im[...,0],im[...,1],im[...,2]; top=np.maximum(im[...,:3].max(2),1)
            red=np.clip(((r-np.maximum(g,b))/top-.36)/.16,0,1)*np.clip((.2-np.abs(g-b)/top)/.1,0,1)
            v=im.copy(); v[...,0]=r*.36; v[...,1]=r*.5; v[...,2]=r*.68
            im[...,:3]+=(v-im)[...,:3]*red[...,None]; Image.fromarray(im.clip(0,255).astype('uint8'),'RGBA').save(o)
foes()
grid('i_nav',4,'city heroes recruit campaign world daily alliance reports mail chat ranks more compass find atlas trend'.split(),'nav',160)
grid('i_act',4,'occupy garrison farm drill sweep scout raise move abandon order share build hour speedups writ1 writ8'.split(),'nav',160)
grid('x_ship',2,['turtle','turtle_fire','skiff_back','skiff_front'],'fx',620)
grid('x_gate',2,['gate_shut','gate_open','oasis','silkmap'],'fx',620)
grid('x_arms',3,['halberd','die','stele1','stele2','stele3','banner_red','banner_lily','banner_torn','cannon'],'fx',420)
grid('x_misc',3,['raven','bridge','chain','candle','wave1','wave2','dune','camp','camp_fire'],'fx',420)
def glow(name,ids,out):
    """黑底光效：亮度即不透明度，画的时候叠亮。"""
    import numpy as np
    f=R/'scenes'/f'{name}.png'
    if not f.exists() or done(f,C/out/f'{ids[-1]}.png'): return
    im=np.asarray(Image.open(f).convert('RGB')).astype(float); w=im.shape[1]/3; h=im.shape[0]/3
    for i,id_ in enumerate(ids):
        c=im[int(i//3*h)+4:int((i//3+1)*h)-4,int(i%3*w)+4:int((i%3+1)*w)-4]; a=np.clip((c.max(2)-10)/235,0,1)
        # 近格边处渐隐，免得露出方框
        H,W_=a.shape; yy,xx=np.mgrid[0:H,0:W_]; a=a*np.clip(np.minimum.reduce([yy,xx,H-1-yy,W_-1-xx])/(H*.06),0,1)
        rgb=np.clip(c/np.maximum(c.max(2)/255,.04)[...,None],0,255)
        o=Image.fromarray(np.dstack([rgb,a*255]).astype('uint8'),'RGBA'); p=C/out/f'{id_}.png'; p.parent.mkdir(parents=True,exist_ok=True); o.save(p)
glow('x_glow',['slash','boom','muzzle','spray','dustring','eyes','thrust','burst','bolt'],'fx')
grid('d_cloud',2,['cloud1','cloud2','cloud3','cloud4'],'dragon',760)
grid('d_peak',2,['peak1','peak2','peak3','peak4'],'dragon',760)
grid('d_crane',2,['crane1','crane2','crane3','arrow'],'dragon',620)
grid('d_bow',1,['bow'],'dragon',1080)
grid('d_face',1,['face'],'dragon',1400)
def neck():
    """侧面龙首的颈根淡去，好与身躯相接。"""
    import numpy as np
    f=R/'scenes/d_side.png'; o=C/'dragon/head.png'
    if not f.exists() or done(f,o): return
    grid('d_side',2,['head','head2','claw','tail'],'dragon',760)
    a=np.asarray(Image.open(o)).astype(float); h,w=a.shape[:2]; y,x=np.mgrid[0:h,0:w]; x=x/w; y=y/h; S=lambda v:np.clip(v,0,1)**2*(3-2*np.clip(v,0,1))
    a[...,3]*=(1-S((y-.62)/.16)*S((x-.66)/.05))*(1-S((x-.86)/.13)*S((y-.42)/.1)); Image.fromarray(a.astype('uint8'),'RGBA').save(o)
neck()
def body():
    """龙身：抠洋红、裁上下，两端交叠淡化使左右无缝。"""
    import numpy as np
    f=R/'scenes/d_body.png'; o=C/'dragon/body.png'
    if not f.exists() or done(f,o): return
    im=np.asarray(Image.open(f).convert('RGB')).astype(float); m=np.minimum(im[...,0],im[...,2])-im[...,1]; al=np.clip(1-(m-40)/90,0,1)
    sp=np.maximum(m,0)*(al>0); im[...,0]-=sp*.9; im[...,2]-=sp*.9
    px=np.dstack([im.clip(0,255),al*255]); ys=np.nonzero(al.mean(1)>.04)[0]; px=px[ys[0]:ys[-1]+1,8:-8]; w=px.shape[1]; k=w//8
    t=np.linspace(0,1,k)[None,:,None]; px[:,:k]=px[:,:k]*t+px[:,w-k:]*(1-t); px=px[:,:w-k]
    Image.fromarray(px.astype('uint8'),'RGBA').resize((1024,round(1024*px.shape[0]/px.shape[1])),Image.LANCZOS).save(o)
body()
f=R/'scenes/d_sky.png'
if f.exists(): save(Image.open(f).convert('RGB').resize((1080,1620),Image.LANCZOS),C/'dragon/sky.jpg')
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

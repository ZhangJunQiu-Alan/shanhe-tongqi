"""从已有原画取局部，做装备、科技、兵种、战阵与屋舍图。专画的图表（battle_units/equip/tech1/tech2/ornaments）到位后自动改用。"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance
R=Path(__file__).parent; S=R/'scenes'; C=R.parent/'client/art'
def out(im,p): p=C/p; p.parent.mkdir(parents=True,exist_ok=True); im.save(p)
def cut(name,ids,folder,size=300):
    """绿幕 4×4 图表抠图。"""
    f=S/f'{name}.png'
    if not f.exists(): return False
    im=np.asarray(Image.open(f).convert('RGB')).astype(float); h,w=im.shape[0]/4,im.shape[1]/4
    for i,n in enumerate(ids):
        if not n: continue
        x,y=int(i%4*w),int(i//4*h); c=im[y+6:int(y+h)-6,x+6:int(x+w)-6].copy()
        a=np.clip(1-(c[...,1]-np.maximum(c[...,0],c[...,2])-18)/70,0,1); c[...,1]=np.minimum(c[...,1],np.maximum(c[...,0],c[...,2])+6)
        o=Image.fromarray(np.dstack([c,a*255]).astype('uint8'),'RGBA'); b=o.getchannel('A').point(lambda v:255*(v>40)).getbbox()
        if b: o=o.crop(b); o.thumbnail((size,size),Image.LANCZOS); out(o,f'{folder}/{n}.png')
    return True
def ground(n=300):
    """暗褐画底，中央略亮。"""
    y,x=np.mgrid[-1:1:n*1j,-1:1:n*1j]; v=np.clip(1.25-np.hypot(x,y)*.7,.4,1.3); r=np.random.default_rng(3)
    g=np.asarray(Image.fromarray((r.random((40,20))*255).astype('uint8')).resize((n,n),Image.BICUBIC),float)/255
    return Image.fromarray(np.clip(np.array((44,34,26))[None,None]*(v*(.85+.3*g))[...,None],0,255).astype('uint8'))
def soft(im,n=300):
    """四角压暗，边缘柔化成椭方，像器物小品。"""
    im=im.convert('RGB').resize((n,n),Image.LANCZOS); im=ImageEnhance.Brightness(im).enhance(1.22)
    y,x=np.mgrid[-1:1:n*1j,-1:1:n*1j]; m=np.clip((1-(np.abs(x)**5+np.abs(y)**5)**.2)*7,0,1)
    return Image.fromarray(np.dstack([np.asarray(im),(m*255).astype('uint8')]),'RGBA')
def hero(i,x,y,r):
    im=Image.open(R/f'heroes/h{i}.png'); k=im.width/220; x=min(max(x,r),220-r); y=min(max(y,r),330-r)
    return soft(im.crop([int(v*k) for v in (x-r,y-r,x+r,y+r)]))
def scene(n,x,y,r):
    im=Image.open(S/f'{n}.png'); w=im.width; h=im.height; r*=w; x=min(max(x*w,r),w-r); y=min(max(y*h,r),h-r)
    return soft(im.crop([int(v) for v in (x-r,y-r,x+r,y+r)]))
def house(i,pad=8):
    im=Image.open(S/'buildings.png'); k=im.width/4; x,y=i%4*k,i//4*k
    return im.crop([int(v) for v in (x+pad,y+pad,x+k-pad,y+k-pad)])
def on(path):
    b=ground(); o=Image.open(C/path).convert('RGBA'); o=o.crop(o.getbbox()); o=o.resize((o.width*2,o.height*2),Image.LANCZOS); o.thumbnail((262,262),Image.LANCZOS)
    b.paste(o,((300-o.width)//2,(300-o.height)//2),o); return soft(b)
gear=[f'gear{i+1}' for i in range(16)]
if not cut('equip',gear,'gear'):
    for n,im in zip(gear,[hero(14,195,72,42),hero(7,130,262,50),hero(15,92,170,55),hero(17,72,242,36),hero(22,125,280,50),hero(33,184,166,36),
        hero(6,78,165,44),hero(12,132,200,38),hero(20,198,46,42),hero(11,160,172,42),hero(5,95,170,50),on('icons/horse.png'),hero(4,36,60,36),hero(8,152,235,50),hero(32,112,205,46),on('map/rider.png')]): out(im,f'gear/{n}.png')
t=[f'tech{i+1}' for i in range(24)]
a=cut('tech1',t[:16],'techs'); b=cut('tech2',t[16:]+['shield','spear','bow','horse','ev1','ev2','ev3','letter'],'techs')
H=lambda i:soft(house(i))
own=[H(1),on('map/forest0.png'),H(3),scene('buildings',.945,.62,.055),scene('city',.2,.585,.11),H(5),H(8),on('icons/manual.png'),on('icons/shield.png'),on('map/rider.png'),scene('city_high',.6,.86,.13),H(2),
  scene('campaign',.87,.76,.13),scene('city',.85,.41,.1),on('map/cart.png'),scene('city',.77,.262,.1),on('icons/spear.png'),hero(33,96,190,42),hero(36,172,186,42),scene('login',.42,.5,.24),on('icons/food.png'),on('map/forest2.png'),on('icons/wood.png'),H(4)]
for i,(n,im) in enumerate(zip(t,own)):
    if not (a if i<16 else b): out(im,f'techs/{n}.png')
for n,im in {'shield':on('icons/shield.png'),'spear':on('icons/spear.png'),'bow':on('icons/bow.png'),'horse':on('icons/horse.png')}.items():
    p=C/f'techs/{n}.png'; out(Image.open(p) if b and p.exists() else im,f'troops/{n}.png')
# 战阵：专画优先；否则由行军兵阵改出，敌军翻面并换青灰军服
T=['shield','spear','bow','horse']
if not cut('battle_units',[f'{k}_back' for k in T]+[f'{k}_back_act' for k in T]+[f'{k}_front' for k in T]+[f'{k}_front_act' for k in T],'battle'):
    def blue(im):
        v=np.asarray(im).astype(float); r,g,b,al=[v[...,i] for i in range(4)]; red=np.clip(((r-g)/np.maximum(r,1)-.46)*7,0,1)
        l=.5*r+.3*g+.2*b; tone=np.dstack([l*.62,l*.86,l*1.12]); rgb=v[...,:3]*(1-red[...,None])+tone*red[...,None]
        return Image.fromarray(np.dstack([rgb.clip(0,255),al]).astype('uint8'),'RGBA')
    def bright(im,k=1.18):
        v=np.asarray(im).astype(float); v[...,:3]=np.clip(v[...,:3]*k,0,255); return Image.fromarray(v.astype('uint8'),'RGBA')
    unit={k:Image.open(C/f'map/{f}.png').convert('RGBA') for k,f in {'spear':'foot','bow':'archers','horse':'cavalry','shield':'foot'}.items()}
    sh=Image.open(C/'icons/shield.png').convert('RGBA'); sh=sh.resize((62,int(62*sh.height/sh.width)),Image.LANCZOS); u=unit['shield'].copy()
    # 盾兵：裁去长旗，前排与后排各持大盾
    d=ImageDraw.Draw(u); 
    for x,y in ((58,104),(120,96),(180,100),(34,150),(98,156),(160,154),(214,146)): u.alpha_composite(sh.rotate(-6,expand=True,resample=Image.BICUBIC),(int(x*u.width/300),int(y*u.height/285)))
    unit['shield']=u
    for k,im in unit.items():
        im=bright(im); w=int(im.width+.16*im.height); lean=im.transform((w,im.height),Image.AFFINE,(1,.16,-.16*im.height,0,1,0),Image.BICUBIC)
        out(im,f'battle/{k}_back.png'); out(lean,f'battle/{k}_back_act.png')
        for n,x in ((f'{k}_front',im),(f'{k}_front_act',lean)): out(blue(x).transpose(Image.FLIP_LEFT_RIGHT),f'battle/{n}.png')
# 器用小件
if not cut('ornaments',['corner','cap','rule','boss','chest1','chest2','chest3','chest4','chest5','chest_open','lock','star','star_off','banner_win','banner_loss','drum'],'orn'):
    n=384; im=Image.new('RGBA',(n,n)); d=ImageDraw.Draw(im)
    d.arc((112,30,272,250),180,360,fill=(150,122,78,255),width=30); d.rounded_rectangle((70,150,314,340),26,fill=(150,116,66,255)); d.rounded_rectangle((86,166,298,324),18,fill=(112,84,46,255))
    d.ellipse((168,206,216,254),fill=(26,18,12,255)); d.polygon([(184,240),(200,240),(210,296),(174,296)],fill=(26,18,12,255))
    v=np.asarray(im).astype(float); r=np.random.default_rng(5); g=np.asarray(Image.fromarray((r.random((60,60))*255).astype('uint8')).resize((n,n),Image.BICUBIC),float)/255; v[...,:3]*=(np.linspace(1.35,.75,n)[:,None]*(.75+.5*g))[...,None]
    out(Image.fromarray(v.clip(0,255).astype('uint8'),'RGBA').filter(ImageFilter.SMOOTH).resize((96,96),Image.LANCZOS),'orn/lock.png')
    for n,f in {'star':'icons/xp.png','banner_win':'map/flag.png','banner_loss':'map/broken.png'}.items(): out(Image.open(C/f),f'orn/{n}.png')
# 第二批：坐骑信物、八组套装、战争工事与新道具
for name,a in (('gear_a',17),('gear_b',33),('gear_c',49)): cut(name,[f'gear{a+i}' for i in range(16)],'gear')
cut('mapwar',['b_fort','b_keep','b_works','b_depot','b_beacon','b_alarm','b_barricade','b_drum','b_banner','b_ruin','b_convoy','c_bandit','c_caravan','c_shrine','c_ruins','b_watch'],'map',360)
cut('icons2',['steel','whet','honor','plan','war','pact','book','token','laurel','key','chart','box','hourglass','arrows','ring','cup'],'icons',160)

# 招贤海报：神话水墨、天命大场面
for f in sorted((A/'posters').glob('h*.png')) if (A/'posters').exists() else []:
    o=C/f'posters/{f.stem}.jpg'; o.parent.mkdir(exist_ok=True)
    if not o.exists() or o.stat().st_mtime<f.stat().st_mtime: Image.open(f).convert('RGB').resize((1080,1620),Image.LANCZOS).save(o,quality=90)

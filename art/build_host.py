"""把大地图上会动的一切（兵马、旌旗、器械、营帐、烟火、尘土、箭石、路标）拼成一张图，一次绘制即可画完。
产出 client/art/map/host.png 与 client/host.json：名 → [x, y, 宽, 高, 落脚点 x, 落脚点 y]，皆为像素。"""
from pathlib import Path
import json
import numpy as np
from PIL import Image,ImageFilter as F
from scipy.ndimage import label
from crest_kit import trim,back
R=Path(__file__).parent; C=R.parent/'client/art'; W=2048; rng=np.random.default_rng(5)
parts={}
def keyed(name,cols,rows):
    """洋红底图表：抠底去溢色，以连通块归格，返回各格裁边后的图。"""
    im=np.asarray(Image.open(R/'scenes'/f'{name}.png').convert('RGB')).astype(float); w=im.shape[1]/cols; h=im.shape[0]/rows
    m=np.minimum(im[...,0],im[...,2])-im[...,1]; al=np.clip(1-(m-40)/90,0,1)
    spill=np.maximum(m,0)*(al>0); im[...,0]-=spill*.9; im[...,2]-=spill*.9
    lab,k=label(al>.25); ys,xs=np.nonzero(lab); mass=np.bincount(lab.ravel(),minlength=k+1); mass[0]=0
    cy=np.bincount(lab[ys,xs],ys,minlength=k+1)/np.maximum(mass,1); cx=np.bincount(lab[ys,xs],xs,minlength=k+1)/np.maximum(mass,1)
    own=np.where(mass>30,(cy//h).astype(int)*cols+(cx//w).astype(int),-1); cell=own[lab]; out=[]
    for i in range(cols*rows):
        a=np.where(cell==i,al,0); o=Image.fromarray(np.dstack([im.clip(0,255),a*255]).astype('uint8'),'RGBA')
        out.append(o.crop(o.getchannel('A').point(lambda v:255*(v>40)).getbbox()))
    return out,w
def shade(o,wide=.8,dark=120):
    """脚下垫一片投影，光从左上来，影向右偏。返回图与落脚点。"""
    a=np.asarray(o)[...,3].astype(float); col=a.sum(0); ax=int((col*np.arange(len(col))).sum()/col.sum())
    foot=a[int(a.shape[0]*.8):].sum(0)>200; xs=np.nonzero(foot)[0]; half=max(10,int((xs[-1]-xs[0])*.5*wide)) if len(xs) else o.width//3; mid=int((xs[0]+xs[-1])/2) if len(xs) else ax
    p=half//2+8; im=Image.new('RGBA',(o.width+2*p,o.height+p),(0,0,0,0)); base=o.height-2
    s=Image.new('L',im.size,0); y,x=np.mgrid[0:im.height,0:im.width]; d=np.hypot((x-p-mid-half*.3)/(half*1.25),(y-base+half*.1)/(half*.42))
    s=Image.fromarray((np.clip((1.15-d)/.5,0,1)*dark).astype('uint8')); im.putalpha(s); im.alpha_composite(o,(p,0))
    return im,(p+ax,base-int(half*.12))
def gather(o):
    """步卒第二步：画里两步相差太小，把小腿收拢，一开一合才见迈步。"""
    a=np.asarray(o).astype(float); h,w=a.shape[:2]; col=a[int(h*.5):int(h*.7),:,3].sum(0); cx=(col*np.arange(w)).sum()/col.sum(); out=a.copy()
    for y in range(int(h*.74),h):
        k=1-.62*min(1,(y-h*.74)/(h*.16)); src=(np.arange(w)-cx)/k+cx; i=np.clip(src.round().astype(int),0,w-1); out[y]=np.where(((src>=0)&(src<w))[:,None],a[y][i],0)
    return Image.fromarray(out.clip(0,255).astype('uint8'),'RGBA')
def add(name,o,anchor=None): parts[name]=(o,anchor or (o.width//2,o.height//2))
def fit(o,size): o=o.copy(); o.thumbnail((size,size),Image.LANCZOS); return o
T=['spear','shield','bow','horse']
for sheet,kind in (('x_walk','w'),('x_fray','f')):
    cells,w=keyed(sheet,6,4)
    for i,o in enumerate(cells):
        t,d,k=T[i//6],'esn'[i%6//2],i%2; q=116/w
        if kind=='w' and k and t!='horse': o=gather(o)
        add(f'{t}_{kind}{d}{k}',*shade(o.resize((max(1,round(o.width*q)),max(1,round(o.height*q))),Image.LANCZOS)))
names='tent tent_big campfire rack hoe0 hoe1 porter sentry ladder mantlet cat0 cat1 banner palisade stone wreck'.split()
cells,w=keyed('x_camp',4,4)
for n,o in zip(names,cells):
    if n in('banner','stone'): o=fit(o,190 if n=='banner' else 40); add(n,o,(3,o.height-2) if n=='banner' else None)
    elif n in('hoe0','hoe1','porter','sentry'): add(n,*shade(fit(o,110)))
    else: add(n,*shade(fit(o,190),.95,100))
# 品阶：军旗二档三档的金缘，小卒的背旗（落脚点在杆底）
o,a=parts['banner']; add('banner2',trim(o,2),a); add('banner3',trim(o,3),a)
for n in ('back_a','back_b'):
  for t in ('','3'): o=back(n); o=fit(trim(o,3,.42) if t else o,110); add(n+t,o,(int(o.width*(.88 if n=='back_a' else .97)),o.height-2))
M=lambda n,s:fit(Image.open(C/f'map/{n}.png').convert('RGBA'),s)
for n,s in (('ram',190),('tower',190),('cart',170),('post',170),('b_drum',150),('b_banner',200)): add(n,*shade(M(n,s),.95,100))
for n,s in (('fire',170),('smoke',200)): o=M(n,s); add(n,o,(o.width//2,o.height-4))
for t in T: o=fit(Image.open(R/f'battle/{t}_down.png').convert('RGBA'),104 if t!='horse' else 130); add(f'{t}_down',o,(o.width//2,int(o.height*.6)))
for n,s in (('boom',230),('dustring',230)): add(n,fit(Image.open(C/f'fx/{n}.png').convert('RGBA'),s))
# 其余小件直接算出来
def soft(n,f,rgb=255):
    y,x=np.mgrid[-1:1:n*1j,-1:1:n*1j]; a=np.clip(f(x,y),0,1); c=np.broadcast_to(np.array(rgb),(n,n,3)); return Image.fromarray(np.dstack([c,a*255]).astype('uint8'),'RGBA')
def cloudy(x,y):
    """一团尘烟：几层粗细不同的噪声把圆边咬成絮状。"""
    n=sum(np.asarray(Image.fromarray((rng.random((k,k))*255).astype('uint8')).resize(x.shape[::-1],Image.BICUBIC),float)/255*w for k,w in((4,.45),(9,.33),(19,.22)))
    return np.clip((1-np.hypot(x,y))*1.5+(n-.5)*1.5-.12,0,1)*np.clip((1-np.hypot(x,y))*3.5,0,1)*.85
add('puff',soft(112,cloudy)); add('glow',soft(72,lambda x,y:np.clip(1-np.hypot(x,y),0,1)**2.2)); add('dark',soft(96,lambda x,y:np.clip(1.1-np.hypot(x,y),0,1)**1.2,(16,11,8)))
add('ring',soft(160,lambda x,y:np.clip(1-np.abs(np.hypot(x,y)-.86)/.06,0,1)*.95+(np.hypot(x,y)<.86)*(.1+.22*np.hypot(x,y)**3)))
add('chev',soft(40,lambda x,y:np.clip((.2-np.abs(x+np.abs(y)*.8-.35))/.08,0,1)*(np.abs(y)<.8)))
add('dart',Image.fromarray(np.dstack([np.full((8,64,3),(58,40,24)),np.zeros((8,64))]).astype('uint8'),'RGBA'))
d=np.asarray(parts['dart'][0]).copy(); d[3:5,2:62]=(74,52,30,255); d[2:6,56:62]=(200,200,205,255); d[1:7,2:9]=(214,204,186,255); parts['dart']=(Image.fromarray(d,'RGBA'),(32,4))
add('spark',soft(48,lambda x,y:np.clip(1-np.abs(y)*9-np.abs(x)**2*.9,0,1)+np.clip(1-np.hypot(x,y)*3,0,1)))
# 由高到矮逐行排放，四周留空，缩小时不串色
x=y=line=0; at={}; G=6
for n,(o,a) in sorted(parts.items(),key=lambda i:-i[1][0].height):
    if x+o.width+G>W: x=0; y+=line; line=0
    at[n]=(x+G//2,y+G//2); x+=o.width+G; line=max(line,o.height+G)
H=(y+line+3)//4*4; sheet=Image.new('RGBA',(W,H),(0,0,0,0)); table={'size':[W,H]}
for n,(o,a) in parts.items(): sheet.paste(o,at[n]); table[n]=[*at[n],o.width,o.height,*[int(v) for v in a]]
sheet.save(C/'map/host.png'); (R.parent/'client/host.json').write_text(json.dumps(table,separators=(',',':'))); print(W,H,len(parts))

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
    if f.stem not in('terrain','buildings'):
        im=Image.open(f); im.thumbnail((1080,1620)); save(im,C/'scenes'/f'{f.stem}.jpg')
for f in (R/'heroes').glob('*.png'):
    im=Image.open(f); im.thumbnail((768,1152)); save(im,C/'heroes'/f'{f.stem}.jpg')
grid('terrain',3,2,['plain','forest','mountain','river','farm','quarry'],'terrain',512,.06)
grid('buildings',4,4,['keep','farm','forest','quarry','mine','store','houses','barracks','drill','hall','academy','forge','clinic','wall','embassy','tower'],'buildings',320,.04)

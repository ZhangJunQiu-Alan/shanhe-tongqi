"""品阶小件：给军旗加金缘、取背旗。army_atlas.py 与 build_host.py 共用。"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter as F
R=Path(__file__).parent
def trim(im,tier):
    """二档细金缘；三档阔金缘，内里再压一道细线。旗面仍是原来的红，照旧可换作敌我之色。"""
    v=np.asarray(im.convert('RGBA')).astype(float); r,g,b,a=[v[...,i] for i in range(4)]; k=im.width/300
    cloth=((r>np.maximum(g,b)*1.7)&(a>120)); cloth[:,:int(im.width*.07)]=False; ys=np.nonzero(cloth.any(1))[0]
    m=Image.fromarray((cloth*255).astype('uint8')).filter(F.MaxFilter(5)).filter(F.MinFilter(5))
    def inner(px): return np.asarray(m.filter(F.MinFilter(int(px*k)//2*2+1)).filter(F.GaussianBlur(.7*k)),float)/255
    # 缘用牙白泥金，内侧压一道玄线：旗面染作金黄时也看得出
    full=np.asarray(m,float)/255; n=11 if tier==2 else 21; band=np.clip(full-inner(n),0,1); line=np.clip(inner(n)-inner(n+9),0,1)
    if tier==3: band=np.maximum(band,np.clip(inner(47)-inner(59),0,1))
    l=((r*.75+g*.15+b*.1)/255)[...,None]
    for w,c in ((line,(l*[70,40,26])),(band,l*[330,300,215]+[62,52,30])): v[...,:3]+=(c.clip(0,255)-v[...,:3])*(w*.94)[...,None]
    return Image.fromarray(v.clip(0,255).astype('uint8'),'RGBA')
def back(n):
    """背旗；红布提纯，图上换敌我之色时才认得出。"""
    v=np.asarray(Image.open(R/f'corps/bits/{n}.png').convert('RGBA')).astype(float); r,g,b=v[...,0],v[...,1],v[...,2]; m=np.clip((r/np.maximum(np.maximum(g,b),1)-1.45)/.35,0,1); m[:,int(v.shape[1]*.8):]*=n=='back_b'
    v[...,0]*=1+.25*m; k=(g+b)/2*.5; v[...,1]+=(k-g)*m; v[...,2]+=(k-b)*m; return Image.fromarray(v.clip(0,255).astype('uint8'),'RGBA')

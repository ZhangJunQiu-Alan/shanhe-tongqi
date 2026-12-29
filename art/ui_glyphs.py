"""补几枚与 g_lock、g_pin 同式的金线图标：关闭、分享、开锁、显隐。直接画出，不经生图。"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
OUT=Path(__file__).resolve().parents[1]/'client/art/guild'; K=8; N=96*K
def pen(f):
    m=Image.new('L',(N,N)); d=ImageDraw.Draw(m)
    def line(*p,w=6.5):
        q=[(x*K,y*K) for x,y in p]; d.line(q,255,int(w*K),joint='curve')
        for x,y in q: r=w*K/2; d.ellipse((x-r,y-r,x+r,y+r),255)
    def arc(x,y,r,a,b,w=6.5): line(*[(x+r*np.cos(np.radians(t)),y+r*np.sin(np.radians(t))) for t in np.linspace(a,b,40)],w=w)
    f(line,arc); return m
def save(name,f):
    m=pen(f); a=np.asarray(m)/255.; b=np.asarray(m.filter(ImageFilter.GaussianBlur(1.6*K)))/255.
    gy,gx=np.gradient(b); lit=np.clip(.5-(gx*.5+gy)*K*3.2,0,1)[...,None]
    c=np.array((96,68,14.))*(1-lit)+np.array((226,184,84.))*lit
    rim=np.asarray(m.filter(ImageFilter.MaxFilter(9)))/255.
    v=np.dstack([c*a[...,None]+np.array((38,26,8.))*(1-a[...,None]),np.maximum(a,rim*.8)*255])
    Image.fromarray(v.clip(0,255).astype('uint8'),'RGBA').resize((96,96),Image.LANCZOS).save(OUT/f'{name}.png',optimize=True)
save('g_close',lambda l,a:(l((24,24),(72,72),w=8),l((72,24),(24,72),w=8)))
save('g_share',lambda l,a:(l((36,42),(20,42),(20,82),(76,82),(76,42),(60,42)),l((48,62),(48,14)),l((32,29),(48,13),(64,29))))
save('g_unlock',lambda l,a:(l((20,46),(76,46),(76,82),(20,82),(20,46)),l((66,46),(66,30)),a(48,30,18,180,360),l((48,58),(48,69)),l((30,30),(30,32))))
eye=lambda l,a:(a(48,72,42,215,325),a(48,24,42,35,145),a(48,48,9,0,360))
save('g_eye',eye); save('g_eye_off',lambda l,a:(eye(l,a),l((20,20),(76,76))))

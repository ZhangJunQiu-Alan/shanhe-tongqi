"""战场音效：CC0 实录金铁、马蹄、人声（audio_src）叠合成的低频与混响，立体声输出到 client/audio。"""
import subprocess
from pathlib import Path
import numpy as np
from scipy.signal import butter,sosfilt,fftconvolve
from scipy.io import wavfile
SR=44100; H=Path(__file__).parent; SRC=H/'audio_src'; OUT=H.parent/'client/audio'; R=np.random.default_rng(11); U=R.uniform
T=lambda d:np.arange(int(d*SR))/SR
def filt(x,f,k='low',o=2): return sosfilt(butter(o,np.array(f)/(SR/2),k,output='sos'),x,axis=0)
_c={}
def rec(n,pitch=1.,trim=True):
    """取一段实录：去掉起音前的空白，按 pitch 变速变调。"""
    if n not in _c:
        f=next(SRC.glob(n+'.*')); y=np.frombuffer(subprocess.run(['ffmpeg','-v','error','-i',f,'-f','f32le','-ac','1','-ar',str(SR),'-'],capture_output=True,check=True).stdout,'f4').astype(float); _c[n]=y/np.abs(y).max()
    y=_c[n]
    if trim: i=int(np.argmax(np.abs(y)>.12)); y=y[max(0,i-150):].copy(); y[:100]*=np.linspace(0,1,100)
    return np.interp(np.arange(0,len(y)-1,pitch),np.arange(len(y)),y)
class Mix:
    def __init__(s,d): s.y=np.zeros((int(d*SR),2))
    def add(s,at,x,g=1.,pan=0.):
        i=int(at*SR); m=min(len(x),len(s.y)-i)
        if m>0:
            a=(pan+1)*np.pi/4; s.y[i:i+m,0]+=x[:m]*g*np.cos(a)*1.414; s.y[i:i+m,1]+=x[:m]*g*np.sin(a)*1.414
        return s
def boom(f=48,d=1.1,drop=2.4,q=4.2):
    """大鼓与胸腔的低频：起音带下滑，叠二次谐波，手机喇叭也听得见。"""
    t=T(d); ph=2*np.pi*(f*t+f*drop*(1-np.exp(-t*30))/30); y=np.sin(ph)*np.exp(-t*q)+.45*np.sin(2*ph)*np.exp(-t*q*1.7)+.22*np.sin(3.02*ph)*np.exp(-t*q*2.6)
    return np.tanh(1.8*(y+.6*filt(R.normal(size=len(t)),1400)*np.exp(-t*45)))
def thud(f=95,d=.32): return boom(f,d,2.8,13)
def body(): return filt(R.normal(size=int(.14*SR)),[160,900],'band')*np.exp(-T(.14)*34)*2.2
def rush(d,a,b,peak=.6):
    """破风：带通噪声扫频，力道在 peak 处。"""
    n=int(d*SR); k=np.linspace(0,1,n); x=R.normal(size=n); lo=filt(x,[a,a*2.2],'band'); hi=filt(x,[b*.45,b],'band'); e=np.where(k<peak,(k/peak)**2.2,np.exp(-(k-peak)*9)); y=(lo*(1-k)*1.3+hi*k)*e; return y/np.abs(y).max()
def ring(f,d=1.6,amp=1.):
    t=T(d); return amp*sum(a*np.sin(2*np.pi*f*k*t+k)*np.exp(-t*q) for k,a,q in[(1,.7,2.6),(1.006,.5,2.9),(2.32,.5,4),(3.87,.35,6),(5.9,.22,9)])
def crowd(at,d,pitch=.85,layers=5,shape=None):
    """数人的喊声错开、变调叠成一军。"""
    y=np.zeros(int(d*SR))
    for i in range(layers):
        x=rec('crowd',pitch*U(.86,1.14),False); s=int((at+U(0,14))*SR)%(len(x)-len(y)); y+=x[s:s+len(y)]
    y=filt(filt(y,170,'high'),3600); k=np.linspace(0,1,len(y)); y*=np.interp(k,*shape) if shape else np.sin(np.pi*k)**.6
    return y/np.abs(y).max()
def _ir(d,q,cut): return np.stack([filt(R.normal(size=int(d*SR))*np.exp(-T(d)*q),cut) for _ in 'LR'],1)
IR=_ir(1.5,4.2,4200); IR/=np.sqrt((IR**2).sum(0)); 
def save(n,m,rms,wet=.16,drive=1.5,loop=False,low=.5,air=2.2,mid=1.6):
    """统一出厂：混响、削去听不见的极低频、软限幅提密度、按 rms 定响度。"""
    y=m.y; y=y+wet*np.stack([fftconvolve(y[:,c],IR[:,c])[:len(y)] for c in(0,1)],1); y=filt(y,45,'high')
    y=y-(1-low)*filt(y,130)+air*filt(y,1300,'high')+mid*filt(y,[220,1000],'band')   # 手机喇叭放不出极低频，让位给中频的力道与金铁的亮
    y=np.tanh(y/np.abs(y).max()*drive*1.6)
    if not loop: k=int(.05*SR); y[-k:]*=np.linspace(1,0,k)[:,None]
    e=np.sqrt(np.convolve((y**2).mean(1),np.ones(8820)/8820,'valid').max())   # 最响 0.2 秒
    y*=min(rms/e,.93/np.abs(y).max()); wavfile.write(OUT/f'{n}.wav',SR,(y*32767).astype('int16'))
def clash(m,at,p,g,pan=0.):
    m.add(at,rec(f'clash_{R.integers(1,11)}',p),g,pan); m.add(at,filt(rec(f'clash_{R.integers(1,11)}',p*.55),5200),g*.8,pan*.5)
def melee(kind,v):
    m=Mix(1.25)
    if kind=='spear':      # 枪林相接：密集金铁，一声闷响
        for i in range(6): clash(m,.0+i*U(.05,.085),U(.62,.95),.75 if i==0 else U(.25,.5),U(-.8,.8))
        m.add(0,thud(88),1.1).add(.01,body(),.6).add(.13,body(),.4,.4).add(0,rec('chain_03',.7),.2,-.4)
    if kind=='shield':     # 推盾：木革之声厚重，金铁在后
        for i,a in enumerate([0,.09,.2]): m.add(a,rec('wood_03',U(.42,.6)),1.1-.25*i,U(-.6,.6)); m.add(a,thud(72+i*9),1.2-.3*i,U(-.3,.3)); m.add(a,rec('metal_01',U(.5,.7)),.5,U(-.7,.7))
        clash(m,.05,.6,.4,.5); m.add(0,rec('armor',.7),.35)
    if kind=='horse':      # 铁骑撞阵：重蹄、撞击、断木
        m.add(0,boom(58,.8,2.6,6),1.3)
        for i in range(7): m.add(.02+i*U(.05,.075),thud(U(70,120),.2),U(.35,.7),U(-.9,.9))
        for i in range(3): clash(m,i*.07,U(.55,.8),.6,U(-.7,.7))
        m.add(.02,rec('stones_03',.6),.45,.3).add(.05,rec('wood_05',.5),.7,-.4)
    if kind=='bow':        # 箭落：一片钉入盾牌与泥土的闷响
        for i in range(16): a=abs(R.normal(0,.13)); p=U(-1,1); m.add(a,rec('wood_02',U(.6,1.3)),U(.3,.7),p); m.add(a,thud(U(120,190),.12),U(.2,.45),p)
        m.add(0,thud(90),.8)
        for i in range(3): m.add(U(0,.25),rec(f'clash_{R.integers(1,11)}',U(.9,1.2)),.16,U(-1,1))
    m.add(.02,crowd(3+v*5,.9,.86,6,([0,.08,.5,1],[0,1,.5,0])),.3); save(f'hit_{kind}_{v}',m,.27,.14,1.1,air={'spear':3.4,'shield':5,'horse':5.5,'bow':5}[kind])
for k in 'spear','shield','horse','bow':
    for v in 1,2,3: melee(k,v)
# 出手
for v in 1,2:
    m=Mix(1.); m.add(0,crowd(2+v*7,.95,.84,8,([0,.45,.8,1],[.2,1,.7,0])),.75)
    for i in range(22): m.add(U(0,.75),rec(f'stones_0{R.choice([1,3,4])}',U(.35,.6))[:4000]*np.linspace(1,0,4000)**2,U(.1,.28),U(-1,1)); m.add(U(0,.75),thud(U(80,140),.12),U(.1,.22),U(-1,1))
    for i in range(4): m.add(i*.17,rec('chain_01',U(.6,.8)),.16,U(-.8,.8))
    save(f'charge_foot_{v}',m,.15)
    m=Mix(1.); g=np.linspace(.55,1,int(1*SR))
    for i in range(7):
        x=rec(R.choice(['horse_grass','horse_ground']),U(.8,1.15),False); s=R.integers(0,max(1,len(x)-SR)); x=x[s:s+SR]; m.add(U(0,.03),x*g[:len(x)],.5,U(-.9,.9))
    t=T(1.); m.add(0,filt(R.normal(size=SR),[45,130],'band')*np.linspace(.4,1,SR)*2.6,.8); m.add(0,crowd(4+v*6,.95,.82,6,([0,.4,.8,1],[.1,1,.8,0])),.4); save(f'charge_horse_{v}',m,.19)
    m=Mix(.85)
    for i in range(12): a=U(0,.13); p=U(-1,1); m.add(a,thud(U(150,230),.09),.4,p); m.add(a+.02,rush(U(.3,.5),900,U(4200,7500),.25),U(.12,.3),p)
    save(f'loose_{v}',m,.14)
# 战法落下
m=Mix(1.9); m.add(0,rush(.22,350,5200,.8),.8).add(.12,boom(46,1.5),1.7).add(.12,rec('sword_10',.6),.6,-.5).add(.13,ring(392,1.5),.13)
for i in range(7): clash(m,.12+i*.055,U(.45,.8),.9*.82**i,U(-.9,.9))
for i in range(5): m.add(.2+i*.06,rec('stones_03',U(.4,.65)),.4*.85**i,U(-1,1))
m.add(.15,crowd(8,1.4,.8,8,([0,.1,.5,1],[0,1,.5,0])),.42); save('skill_force',m,.33,.24,low=.35,air=1.7,mid=2.6)
m=Mix(2.2); m.add(0,rush(.3,250,3000,.75),.8).add(.16,boom(42,1.7,2,3.4),1.6)
for i,n in enumerate(['spell_fire_06','spell_fire_03','spell_fire_04','spell_fire_03']): m.add(.12+i*.12,filt(rec(n,U(.45,.7)),5200),1.1,[-.6,.5,0,-.3][i])
n=int(1.9*SR); k=T(1.9); m.add(.16,filt(R.normal(size=n),[70,420],'band')*np.exp(-k*2.2)*(1+.5*filt(R.normal(size=n),9)*22)*1.6,.8)
for i in range(16): m.add(U(.2,1.3),rec('wood_02',U(1.2,2.2)),U(.06,.22),U(-1,1))
save('skill_mind',m,.3,.22,low=.35,air=1.2,mid=2.8)
m=Mix(2.4); m.add(0,boom(66,1.1,1.2,4.5),.8)
for i,f in enumerate([293.7,440,587.3,740,880]): m.add(.05+i*.075,ring(f,2.1),.3*.9**i,[-.6,.6,-.3,.4,0][i])
m.add(.0,rush(1.2,500,2600,.45),.16).add(.1,crowd(12,1.8,.8,8,([0,.3,.6,1],[0,.8,.6,0])),.2).add(.0,rec('armor',.8),.25); save('skill_heal',m,.22,.4,low=.3)
# 特写：剪影撞入、刀光揭面、题字落印
m=Mix(1.5); m.add(0,boom(40,1.4,3.2,3.4),1.8).add(0,boom(80,.5,2,9),.7).add(0,rush(.35,200,2400,.2),.5).add(.02,rec('unsheathe',.72),.5,.4).add(.02,rec('armor',.55),.4,-.5); save('cut_in',m,.3,.3,low=.35,air=5,mid=2.6)
m=Mix(1.5); m.add(0,rush(.16,600,7500,.75),1.).add(.06,rec('sword_8',.75),.8,.5).add(.06,rec('sword_10',.5),.7,-.5).add(.07,ring(1180,1.3),.14,.3).add(.07,ring(787,1.4),.12,-.3).add(.07,boom(60,.8),.9); clash(m,.07,.7,.6); save('cut_slash',m,.29,.3,low=.3,air=1.9,mid=2.2)
m=Mix(.5); m.add(0,thud(70,.4),1.4).add(0,rec('wood_03',.5),.7); save('stamp',m,.24,.12,air=5)
# 灼烧、溃散
m=Mix(1.3)
for i in range(3): m.add(i*.13,filt(rec('spell_fire_04',U(.6,.8)),4800),.9,U(-.6,.6))
for i in range(10): m.add(U(0,.9),rec('wood_02',U(1.3,2.2)),U(.1,.25),U(-1,1))
save('burn',m,.18)
m=Mix(1.8); m.add(0,crowd(16,1.7,.7,8,([0,.12,.4,1],[0,1,.7,0])),.9).add(0,boom(50,1.),.9)
for i in range(9): m.add(U(.05,.8),rec(R.choice(['metal_01','metal_02','metal_03','wood_05']),U(.5,.85)),U(.2,.5),U(-1,1))
save('rout',m,.24,.22,low=.3)
m=Mix(2.6)
for i in range(3): m.add(i*.62,crowd(5+i*3,.7,.84,12,([0,.12,.55,1],[0,1,.75,0])),1.); m.add(i*.62,boom(56,.7,2,6),.9)
save('cheer',m,.2,.24,low=.25)
# 远处厮杀，铺在配乐下；首尾叠合成环
d=14; tail=2; m=Mix(d+tail); m.add(0,crowd(0,d+tail,.82,10,([0,1],[1,1])),.7)
for i in range(46): m.add(U(0,d),filt(rec(f'clash_{R.integers(1,11)}',U(.5,.9)),2600),U(.1,.42),U(-1,1))
for i in range(40): m.add(U(0,d),thud(U(60,110),.25),U(.1,.3),U(-1,1))
n=int(d*SR); f=int(tail*SR); k=np.linspace(0,1,f)[:,None]; y=m.y; y[:f]=y[:f]*np.sqrt(k)+y[n:n+f]*np.sqrt(1-k); m.y=np.concatenate([y[:n]]*2); 
save('amb_battle',m,.1,.2,1.,True); r,y=wavfile.read(OUT/'amb_battle.wav'); wavfile.write(OUT/'amb_battle.wav',r,y[n:])

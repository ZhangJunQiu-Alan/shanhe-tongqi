"""界面音效与配乐：全部合成。战场音效见 audio_battle.py。输出到 client/audio。"""
from pathlib import Path
import numpy as np
from scipy.signal import butter,lfilter,fftconvolve
from scipy.io import wavfile
SR=44100; OUT=Path(__file__).parent.parent/'client/audio'; OUT.mkdir(parents=True,exist_ok=True); R=np.random.default_rng(3)
T=lambda d:np.arange(int(d*SR))/SR
def filt(x,f,k='low',o=2): return lfilter(*butter(o,np.array(f)/(SR/2),k),x)
def pluck(f,d=2.2,bright=.5,amp=1.):
    """拨弦：分数延迟的 Karplus-Strong，近似古琴。"""
    n=int(d*SR); p=int(SR/f); x=np.zeros(n); x[:p]=filt(R.uniform(-1,1,p),500+5500*bright)
    frac=SR/f-p-.5; a=np.zeros(p+3); a[0]=1; g=.9965
    c=(1-frac)/2 if 0<=frac<=1 else .5
    a[p]=-g*(.5+.0); a[p+1]=-g*.5
    y=lfilter([1],a,x); y*=np.minimum(1,T(d)*400)*np.exp(-T(d)*1.1)
    return amp*y/np.abs(y).max()
def drum(f=62,d=.9,amp=1.): 
    t=T(d); y=np.sin(2*np.pi*(f*t+f*.55*(1-np.exp(-t*28))/28*3))*np.exp(-t*6)+.25*filt(R.normal(size=len(t)),900)*np.exp(-t*38); return amp*y/np.abs(y).max()
def wood(f=820,d=.13,amp=1.): 
    t=T(d); y=(np.sin(2*np.pi*f*t)+.5*np.sin(2*np.pi*f*2.71*t))*np.exp(-t*55); return amp*y/np.abs(y).max()
def bell(f,d=2.4,amp=1.):
    t=T(d); y=sum(a*np.sin(2*np.pi*f*k*t)*np.exp(-t*q) for k,a,q in[(1,1,1.6),(2.01,.5,2.6),(2.74,.4,3.4),(4.1,.22,5),(5.4,.12,7)]); return amp*y/np.abs(y).max()
def swish(d=.4,a=500,b=3800,amp=1.):
    n=int(d*SR); x=R.normal(size=n); e=np.sin(np.pi*np.linspace(0,1,n))**2; lo=filt(x,[a,a*3],'band'); hi=filt(x,[b*.4,b],'band'); k=np.linspace(0,1,n); y=(lo*(1-k)+hi*k)*e; return amp*y/np.abs(y).max()
def mix(d,*ev):
    y=np.zeros(int(d*SR))
    for at,x in ev:
        i=int(at*SR); m=min(len(x),len(y)-i)
        if m>0: y[i:i+m]+=x[:m]
    return y
IR=R.normal(size=int(1.8*SR))*np.exp(-T(1.8)*3.6); IR=filt(IR,3200); IR/=np.sqrt((IR**2).sum())
def room(x,w=.25): return x+w*fftconvolve(x,IR)[:len(x)]
def save(n,y,peak=.8,loop=False):
    y=np.tanh(y/np.abs(y).max()*1.1); y=y/np.abs(y).max()*peak
    if not loop: k=int(.01*SR); y[-k:]*=np.linspace(1,0,k)
    rate=SR
    if loop: rate=SR//2; y=np.roll(filt(np.tile(y,2),9500,o=4)[len(y):],0)[::2]
    wavfile.write(OUT/f'{n}.wav',rate,(y*32767).astype('int16'))
P=[146.83,164.81,196.0,220.0,246.94]; N=lambda i:P[i%5]*2**(i//5)
save('tap',wood(760,.09),.4); save('back',mix(.16,(0,wood(520,.1)),(.05,wood(400,.1,.6))),.4)
save('open',mix(.5,(0,swish(.32,500,3200,.7)),(.12,wood(640,.12,.5))),.4); save('tab',wood(980,.07),.35)
save('deny',mix(.3,(0,wood(260,.14)),(.1,wood(220,.14,.8))),.45); save('page',swish(.55,300,2600),.35)
save('build',room(mix(1.1,(0,wood(420,.16)),(.17,wood(460,.16,.9)),(.34,drum(90,.6,.9)),(.36,bell(660,.7,.2)))),.7)
save('level',room(mix(1.9,*[(i*.085,pluck(N(5+k),1.6,.8,.8)) for i,k in enumerate([0,2,3,5])],(.34,bell(880,1.5,.35)),(.34,drum(70,.7,.6)))),.75)
save('coin',mix(.6,*[(i*.055,bell(1500+R.integers(0,900),.35,.6)) for i in range(5)]),.45)
save('reward',room(mix(1.9,(0,drum(80,.6,.5)),*[(.05+i*.07,pluck(N(7+k),1.4,.9,.6)) for i,k in enumerate([0,1,3,5])],(.33,bell(1174,1.4,.3)))),.65)
save('draw',room(mix(1.5,(0,swish(1.1,200,4200,.8)),(.0,drum(48,1.2,.6)),(1.05,drum(72,.45,1)))),.7)
save('reveal',room(mix(1.2,(0,drum(66,.8)),(.02,pluck(N(5),1.1,.7,.7)))),.65)
save('legend',room(mix(3.4,(0,drum(46,1.6)),(.0,bell(196,3.2,.8)),(.25,drum(58,1,.7)),*[(.3+i*.09,pluck(N(5+k),2.4,.9,.5)) for i,k in enumerate([0,2,3,5,7])],(.8,bell(784,2.4,.35)))),.85)
# 招贤：引弓、天象、海报、升星、墨
def creak(d): t=T(d); return filt(R.normal(size=len(t))*(R.random(len(t))>.992),[300,1500],'band')*np.linspace(.3,1,len(t))
def riser(d,a,b): t=T(d); f=a*(b/a)**(t/d); return np.sin(2*np.pi*np.cumsum(f)/SR)*(t/d)**2
save('nock',room(mix(1.0,(0,creak(.85)/.4),(0,swish(.8,120,700,.35)))),.4)
save('omen',room(mix(2.6,(0,swish(1.0,300,5200,.8)),(.0,riser(1.0,55,165)*.5),(1.0,drum(42,1.5,1)),(1.0,bell(147,1.6,.6)),(1.02,swish(.8,3800,500,.5)))),.8)
save('poster',room(mix(1.8,(0,swish(.34,400,4200,.8)),(.2,drum(60,.9,.9)),(.24,pluck(N(5),1.5,.8,.6)),(.33,pluck(N(8),1.4,.8,.5)))),.65)
save('fate',room(mix(4.6,(0,riser(1.25,48,196)*.6),(0,filt(R.normal(size=int(1.25*SR)),[200,900],'band')*np.linspace(0,1,int(1.25*SR))**2*1.6),(1.25,drum(40,1.9,1.1)),(1.25,bell(110,3.2,.9)),(1.3,drum(55,1.2,.7)),*[(1.4+i*.1,pluck(N(5+k),2.6,.9,.5)) for i,k in enumerate([0,2,3,5,7,8])],(2.05,bell(880,2.4,.4)),(2.2,bell(1174,2.2,.25))),.35),.88)
def drop(f): t=T(.5); return np.sin(2*np.pi*f*(t+.9*np.exp(-t*30)/30))*np.exp(-t*16)
save('inkfall',room(mix(5.4,(0,drop(520)*.8),(.06,drum(38,2,.9)),(.7,filt(R.normal(size=int(1.4*SR)),[250,2200],'band')*np.sin(np.pi*np.linspace(0,1,int(1.4*SR)))**2*.8),*[(at,pluck(f,3.2,.35,a)) for at,f,a in ((.9,73.4,.9),(1.5,110,.7),(2.0,146.8,.7),(2.35,196,.6),(2.6,220,.6))],(2.75,drum(44,1.8,1)),(2.75,bell(98,2.6,.6)),(3.2,pluck(293.7,2.2,.5,.5)),(3.6,pluck(220,1.8,.4,.4))),.45),.85)
save('star',room(mix(1.7,(0,swish(.22,900,5200,.5)),(.2,drum(84,.5,.8)),(.2,bell(988,1.4,.6)),(.27,bell(1480,1.2,.35)),(.24,pluck(N(10),1.2,.9,.5)))),.65)
save('march',room(mix(1.4,(0,drum(80,.5)),(.28,drum(80,.5,.7)),(.42,drum(80,.5,.7)),(.7,drum(64,.7)))),.7)
save('win',room(mix(3.2,*[(i*.16,drum(70+i*4,.6,.8)) for i in range(4)],(.66,bell(294,2.4,.7)),*[(.66+i*.1,pluck(N(5+k),2.2,.9,.6)) for i,k in enumerate([0,3,5,7])])),.8)
save('lose',room(mix(2.8,(0,drum(48,1.5)),(.1,pluck(N(3),2.4,.3)),(.7,pluck(N(1),2.2,.3,.9)),(1.3,pluck(N(0)/2,1.5,.2)))),.7)
def track(bars,bpm,notes,drums,wind,seed):
    r=np.random.default_rng(seed); b=60/bpm; d=bars*4*b; tail=3.5; y=np.zeros(int((d+tail)*SR))
    def put(at,x):
        i=int(at*SR); m=min(len(x),len(y)-i); y[i:i+m]+=x[:m]
    motif=[[5,None,7,8],[7,None,5,None],[3,5,None,7],[5,None,None,None],[8,None,10,8],[7,8,None,5],[3,None,2,3],[0,None,None,None]]
    for k in range(bars):
        m=motif[k%8]; put(k*4*b,pluck([N(0),N(3)/2,N(2),N(0)][k%4]/ (1 if k%4!=2 else 2),3.4,.2,.5*notes))
        for j,x in enumerate(m):
            if x is not None and r.random()<.93: put((k*4+j)*b+r.uniform(0,.03),pluck(N(x),3,.45+r.uniform(0,.2),(.42+r.uniform(0,.15))*notes))
        if drums:
            for j,v in [(0,1),(1.5,.5),(2,.8),(3,.55),(3.5,.45)]: put((k*4+j)*b,drum(58 if j in(0,2) else 84,.8,v*drums))
            if k%2: put((k*4+3.75)*b,wood(620,.12,.35*drums))
    t=np.arange(len(y))/SR; pad=sum(np.sin(2*np.pi*f*t+p) for f,p in[(73.4,0),(110,.7),(146.8,1.9)])*(.5+.5*np.sin(2*np.pi*t/(d/4)))
    y+=pad*.028; w=filt(r.normal(size=len(y)),[180,700],'band'); y+=w/np.abs(w).max()*wind*(.6+.4*np.sin(2*np.pi*t/(d/3)))
    y=room(y,.3); n=int(d*SR); y[:len(y)-n]+=y[n:]; return y[:n]   # 尾音叠回开头，无缝循环
save('bgm_city',track(16,66,1,0,.05,5),.5,True); save('bgm_world',track(16,76,.8,.35,.07,6),.5,True); save('bgm_battle',track(16,112,.55,.85,.03,8),.6,True)

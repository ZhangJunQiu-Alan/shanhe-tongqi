"""把 OpenAI Sound 生成的原始 WAV 处理成游戏用音频：配乐找相似处首尾相接，短音去头、收尾、对齐响度。
用法：build/tts/venv/bin/python art/audio_gen.py 原始目录 输出目录
原始目录下 music/{city,world,battle}.wav 与 sfx/*.wav；响度以 client/audio 已提交的旧版为准，须先于替换运行。"""
import re,subprocess,sys
from pathlib import Path
import numpy as np
from scipy.io import wavfile
from scipy.signal import resample_poly,stft
SR=44100; SRC,OUT=Path(sys.argv[1]),Path(sys.argv[2]); OLD=Path(__file__).parent.parent/'client/audio'; OUT.mkdir(parents=True,exist_ok=True)
def read(f):
    sr,y=wavfile.read(f); y=y.astype(float)/32768; y=y if y.ndim==2 else np.stack([y,y],1)
    return resample_poly(y,147,160,axis=0) if sr==48000 else y
def lufs(f):
    t=subprocess.run(['ffmpeg','-hide_banner','-i',str(f),'-af','ebur128','-f','null','-'],capture_output=True,text=True).stderr
    return float(re.findall(r' I:\s+(-?[\d.]+) LUFS',t)[-1])
def limit(y,top):
    """峰值过顶处按包络压下，不削波。"""
    need=np.minimum(1,top/np.maximum(np.abs(y).max(1),1e-9)); k=SR//200
    from scipy.ndimage import minimum_filter1d,uniform_filter1d
    return y*uniform_filter1d(minimum_filter1d(need,2*k+1),k)[:,None]
def loop(y,fade=1.2):
    """找一对听感最接近的起止点，尾段叠上起点之前的那一段，跳回时便是原曲的自然延续。"""
    hop=1024; f,_,z=stft(y.mean(1),SR,nperseg=4096,noverlap=4096-hop); m=np.abs(z)[:, :]
    edge=np.geomspace(60,9000,49); m=np.stack([m[(f>=a)&(f<max(b,a+11))].sum(0) for a,b in zip(edge,edge[1:])],1); m=np.log1p(m*200)
    m=np.hstack([m,2*np.maximum(0,np.diff(m,axis=0,prepend=m[:1]))]); m=m-m.mean(0); w=int(3*SR/hop); half=w//2
    fr=SR/hop; n=len(m); best=(-2,0,0)
    ends=np.arange(int(n*.62),int(n-1.8*fr)); win=lambda c:(lambda v:v/np.linalg.norm(v))(m[c-half:c+half].ravel())
    E=np.stack([win(e) for e in ends if e+half<n]); ends=ends[:len(E)]
    for s in range(int(max(fade*fr+2,half)),int(n*.45)):   # 前段常有起势，容许整段跳过；循环不短于五十秒
        c=E@win(s)-.15*np.maximum(0,1-(ends-s)/fr/90); c[ends-s<50*fr]=-2; i=int(c.argmax())
        if c[i]>best[0]: best=(float(c[i]),s*hop,int(ends[i])*hop)
    score,s,e=best; mono=y.mean(1); L=SR//2; a=mono[s-L:s+L]   # 波形对齐到样点
    r=[float(a@mono[e+d-L:e+d+L]) for d in range(-hop,hop,4) if e+d+L<=len(mono)]; e+=-hop+4*int(np.argmax(r))
    k=int(fade*SR); t=np.linspace(0,np.pi/2,k)[:,None]; o=y[s:e].copy(); o[-k:]=o[-k:]*np.cos(t)+y[s-k:s]*np.sin(t)
    return o,score,s/SR,e/SR
def tail(y,fade,gap):
    """通篇有起有落的曲子不硬接：末段渐弱，稍歇，再从头起。"""
    k=int(fade*SR); y=y.copy(); y[-k:]*=np.cos(np.linspace(0,np.pi/2,k))[:,None]**2
    return np.vstack([y,np.zeros((int(gap*SR),2))])
REST={'world':(6,1.2),'battle':(2.5,0)}   # 其余曲子走 loop
def save(y,name,ref,top,ogg):
    w=OUT/(name+'.wav'); put=lambda:wavfile.write(w,SR,(np.clip(y,-1,1)*32767).astype('int16'))
    y=y/np.abs(y).max()*.5
    for _ in range(3): put(); y=limit(y*10**((ref-lufs(w))/20),top)
    put(); got=lufs(w)
    if ogg: subprocess.run(['oggenc','-Q','-q','5','-o',str(OUT/(name+'.ogg')),str(w)],check=True); w.unlink()
    return got
if __name__=='__main__':
    for f in sorted(SRC.glob('music/*.wav')):
        y=read(f); n='bgm_'+f.stem; ref=lufs(OLD/(n+'.ogg'))
        if f.stem in REST: y=tail(y,*REST[f.stem]); how='渐弱后重起'
        else: y,q,b,e=loop(y); how=f'取 {b:.2f}–{e:.2f}s 相似度 {q:.2f}'
        print(f'{n} {how} 长 {len(y)/SR:.1f}s 响度 {save(y,n,ref,.85,True):.1f}（旧 {ref}）')
    for f in sorted(SRC.glob('sfx/*.wav')):
        y=read(f); a=np.abs(y).max(1)
        if a.max()<.02: print(f'{f.stem} 几乎无声，弃用，须重新生成'); continue
        on=np.flatnonzero(a>a.max()*.03)[0]; y=y[max(0,on-SR//200):]
        k=min(len(y)//4,SR//3); y[-k:]*=np.cos(np.linspace(0,np.pi/2,k))[:,None]**2; h=SR//500; y[:h]*=np.linspace(0,1,h)[:,None]
        ref=lufs(OLD/(f.stem+'.wav')); g=save(y,f.stem,ref,.85,False)
        print(f'{f.stem} 去头 {on/SR:.2f}s 长 {len(y)/SR:.2f}s 响度 {g:.1f}（旧 {ref}）')

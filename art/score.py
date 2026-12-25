"""三首配乐：曲谱写在此处，以 MuseScore_General 音色库（MIT 许可）演奏。用法：score.py <MuseScore_General.sf3>
需 fluidsynth 与 vorbis-tools。输出 client/audio/bgm_*.ogg，首尾相接可循环。"""
import struct,subprocess,sys,tempfile
from pathlib import Path
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter,sosfilt
OUT=Path(__file__).parent.parent/'client/audio'; SF=sys.argv[1]; Q=480; R=np.random.default_rng(11)
KEY={'C':0,'D':2,'E':4,'F':5,'G':7,'A':9,'B':11}
def pitch(s):
    n=KEY[s[0]]; i=1
    while s[i] in '#b': n+=1 if s[i]=='#' else -1; i+=1
    return n+12*(int(s[i:])+1)
class Song:
    def __init__(s,bpm,bars): s.bpm,s.beats,s.tr=bpm,bars*4,{}
    def part(s,ch,prog,vol,pan,rev): s.tr[ch]=dict(prog=prog,vol=vol,pan=pan,rev=rev,ev=[])
    def note(s,ch,at,p,d,v,loose=.012):
        """at、d 以拍计；略有先后轻重，免得死板。"""
        at=max(0,at+R.normal()*loose); v=int(np.clip(v+R.normal()*4,8,127)); s.tr[ch]['ev'].append((at,p,d,v))
    def line(s,ch,at,text,v=80,legato=.95,up=0):
        """旋律：'D5:2 F5:1 -:1'，- 为休止，~ 起首为滑入。"""
        for w in text.split():
            if w=='|': continue
            n,d=w.split(':'); d=float(d)
            if n!='-':
                if n[0]=='~': s.note(ch,at-.12,pitch(n[1:])+up-2,.14,v*.6); n=n[1:]
                s.note(ch,at,pitch(n)+up,d*legato,v)
            at+=d
        return at
    def swell(s,ch,at,d,a,b,n=12):
        for i in range(n+1): s.tr[ch]['ev'].append((at+d*i/n,'cc',11,int(a+(b-a)*np.sin(np.pi*i/n))))
    def midi(s,reps):
        def var(n):
            o=[n&127]; n>>=7
            while n: o.append(n&127|128); n>>=7
            return bytes(o[::-1])
        chunks=[]
        def chunk(ev):
            ev.sort(key=lambda e:(e[0],e[1][0]&0xf0==0x90)); o=b''; last=0
            for t,m in ev: o+=var(t-last)+m; last=t
            o+=b'\0\xff\x2f\0'; chunks.append(b'MTrk'+struct.pack('>I',len(o))+o)
        chunk([(0,b'\xff\x51\x03'+int(6e7/s.bpm).to_bytes(3,'big'))])
        for ch,t in s.tr.items():
            ev=[(0,bytes([0xc0|ch,t['prog']]))]+[(0,bytes([0xb0|ch,c,v])) for c,v in((7,t['vol']),(10,t['pan']),(91,t['rev']),(93,8))]
            for k in range(reps):
                o=k*s.beats
                for e in t['ev']:
                    if e[1]=='cc': ev.append((round((o+e[0])*Q),bytes([0xb0|ch,e[2],e[3]]))); continue
                    a=round((o+e[0])*Q); ev+=[(a,bytes([0x90|ch,e[1],e[3]])),(a+max(20,round(e[2]*Q)),bytes([0x80|ch,e[1],0]))]
            chunk(ev)
        return b'MThd'+struct.pack('>IHHH',6,1,len(chunks),Q)+b''.join(chunks)
    def render(s,name,peak=.82,gain=.7):
        with tempfile.TemporaryDirectory() as d:
            m,w=f'{d}/a.mid',f'{d}/a.wav'; open(m,'wb').write(s.midi(3))
            subprocess.run(['fluidsynth','-ni','-q','-g',str(gain),'-r','44100','-o','synth.reverb.room-size=0.78','-o','synth.reverb.level=0.6','-o','synth.reverb.damp=0.35','-o','synth.reverb.width=0.7','-F',w,SF,m],check=True)
            sr,y=wavfile.read(w); y=y.astype(float)/32768; n=round(s.beats*60/s.bpm*sr)
            y=sosfilt(butter(2,32/(sr/2),'high',output='sos'),y,axis=0)
            k=sr//25; r=np.linspace(0,1,k)[:,None]; y[2*n-k:2*n]=y[2*n-k:2*n]*(1-r)+y[n-k:n]*r; y=y[n:2*n]   # 尾接首，不留痕
            y+=.7*sosfilt(butter(1,2600/(sr/2),'high',output='sos'),y,axis=0)   # 提一点亮
            y=np.tanh(y/np.percentile(np.abs(y),99.8)*.8); y=y/np.abs(y).max()*peak*LEVEL
            wavfile.write(w,sr,(y*32767).astype('int16'))
            subprocess.run(['oggenc','-Q','-q','5','-o',str(OUT/f'{name}.ogg'),w],check=True)
            print(name,round(n/sr,1),'s','rms',round(float(np.sqrt((y**2).mean())),3))
LEVEL=.62   # 让位于音效
KOTO,SHAMI,FLUTE,FIDDLE,STR,TREM,CELLO,HORN,TIMP,TAIKO,HARP,TROM=107,106,77,110,48,44,42,60,47,116,46,57
C={'Dm':'D3 A3 D4 F4 A4','C':'C3 G3 C4 E4 G4','Bb':'Bb2 F3 Bb3 D4 F4','F':'F3 C4 F4 A4 C5','Gm':'G2 D3 G3 Bb3 D4','Am':'A2 E3 A3 C4 E4','D':'D3 A3 D4 G4 A4'}
ch=lambda c:[pitch(x) for x in C[c].split()]

# 城中：炊烟、檐雨。拨弦为底，箫起，胡琴承，末段合。
def city():
    s=Song(69,32); s.part(0,KOTO,92,52,70); s.part(1,FLUTE,92,76,90); s.part(2,FIDDLE,66,46,95); s.part(3,STR,58,64,85); s.part(4,CELLO,62,40,70); s.part(5,HARP,60,88,85); s.part(6,TAIKO,50,64,80)
    prog='Dm C Bb F Gm Dm Bb Am Dm C Bb F Gm Am Dm D Bb F Gm Dm Bb C Am Dm Bb F Gm Dm Bb Am D D'.split()
    pat=[(0,0,72),(1,1,54),(1.5,2,58),(2,3,66),(2.5,4,52),(3,2,56),(3.5,3,50)]
    for i,c in enumerate(prog):
        b=i*4; n=ch(c)
        for t,k,v in pat[:7 if i%8 else 4]: s.note(0,b+t,n[k]+(12 if n[0]<46 else 0),2.6,v)
        if i%4==3: [s.note(5,b+2+j*.25,x+12,2,44+j*3) for j,x in enumerate(n)]
        if i>=8:
            for x in n[1:4]: s.note(3,b,x,3.9,50)
        if i>=4: s.note(4,b,n[0] if n[0]>=43 else n[0]+12,3.8,56)
        if i>=16 and i%2==0: s.note(6,b,48,1,50); 
    for i in range(0,32,2): s.swell(3,i*4,8,62,104); s.swell(4,i*4,8,70,108)
    s.line(1,16,'Bb4:3 ~C5:1 | D5:2 C5:1 A4:1 | G4:1.5 A4:.5 F4:2 | E4:3 -:1',78)
    s.line(1,32,'~D5:3 F5:1 | E5:1.5 D5:.5 C5:2 | D5:1 F5:1 G5:1 F5:1 | A5:3 G5:1 | F5:1.5 G5:.5 D5:2 | E5:1 C5:1 A4:2 | D5:4 | -:4',82)
    s.line(2,64,'~F4:2 G4:1 Bb4:1 | A4:3 F4:1 | G4:1.5 A4:.5 Bb4:1 G4:1 | A4:4 | ~D5:2 C5:1 Bb4:1 | G4:2 C5:2 | A4:1.5 G4:.5 E4:2 | D4:4',78,1.0,12)
    s.line(1,96,'~F5:2 G5:1 F5:1 | C5:3 A4:1 | Bb4:1 D5:1 G5:1.5 F5:.5 | A5:4 | ~F5:1.5 D5:.5 F5:2 | E5:2 C5:1 E5:1 | D5:6 -:2',80)
    s.line(2,96,'D4:4 | F4:4 | G4:3 Bb4:1 | A4:4 | F4:4 | E4:3 C4:1 | D4:6 -:2',62,1.0,12)
    for i in range(64,128,4): s.swell(2,i,4,78,120)
    s.render('bgm_city')

# 天下：长路、大川。圆号与弦乐为主，鼓点如行军。
def world():
    s=Song(88,40); s.part(0,KOTO,78,40,60); s.part(1,HORN,88,72,90); s.part(2,STR,84,58,85); s.part(3,CELLO,74,44,70); s.part(4,TAIKO,96,64,75); s.part(5,FLUTE,86,84,90); s.part(6,TIMP,70,60,70); s.part(7,HARP,56,92,80)
    prog='Dm Dm Bb C Dm Dm Gm Am Dm C Bb F Gm Dm Bb C Dm C Bb F Gm Am Dm Dm Bb C Am Dm Bb Gm C C Dm F Gm Dm Bb C D D'.split()
    for i,c in enumerate(prog):
        b=i*4; n=ch(c); full=i>=16
        for j in range(8): s.note(0,b+j*.5,n[[0,2,3,2,4,3,2,3][j]]+(12 if n[0]<46 else 0),1.2,60 if j%4==0 else 46)
        for t,v in ((0,82),(1.5,50),(2,64),(3,52),(3.5,58)): 
            if i>=4 or t in(0,2): s.note(4,b+t,45 if t in(0,2) else 52,1,v+(10 if full else -6))
        s.note(3,b,n[0]+(12 if n[0]<43 else 0),1.9,70); s.note(3,b+2,n[1],1.9,62)
        if i>=8:
            for x in n[1:5]: s.note(2,b,x,3.95,58 if not full else 68)
        if i%8==7: [s.note(6,b+2+j*.25,38,.3,44+j*7) for j in range(8)]; [s.note(7,b+j*.25,ch('Dm')[j%5]+12*(j//5),2,40+j*2) for j in range(10)]
    for i in range(0,40,2): s.swell(2,i*4,8,70,112)
    s.line(5,16,'~A5:3 G5:.5 A5:.5 | D5:4 | ~Bb4:1 D5:1 G5:1.5 F5:.5 | E5:4',78)
    s.line(1,32,'D4:3 A4:1 | G4:3 E4:1 | F4:2 D4:1 F4:1 | A4:4 | Bb4:3 A4:1 | F4:2 D4:2 | F4:1.5 G4:.5 A4:1 F4:1 | G4:4',84)
    s.line(1,64,'A4:3 D5:1 | C5:2 G4:2 | Bb4:1.5 C5:.5 D5:2 | C5:3 A4:1 | Bb4:2 D5:2 | C5:1.5 B4:.5 A4:2 | D5:7 -:1',94)
    s.line(2,64,'A5:3 D6:1 | C6:2 G5:2 | Bb5:1.5 C6:.5 D6:2 | C6:3 A5:1 | Bb5:2 D6:2 | E6:2 C6:2 | D6:7 -:1',72)
    s.line(5,96,'~D5:2 F5:2 | E5:1.5 G5:.5 C5:2 | ~C5:1 E5:1 A5:2 | F5:3 D5:1 | F5:2 D5:1 F5:1 | G5:3 Bb5:1 | G5:8',84)
    s.line(1,128,'D5:3 A4:1 | C5:2 A4:2 | Bb4:1.5 A4:.5 G4:2 | A4:4 | F4:2 Bb4:2 | G4:2 C5:2 | D5:6 -:2',90)
    s.render('bgm_world')

# 战：鼓为骨，低弦为筋，三味急拨，铜管压阵。
def battle():
    s=Song(138,48); s.part(0,SHAMI,84,48,45); s.part(1,TAIKO,112,64,55); s.part(2,TIMP,84,60,60); s.part(3,CELLO,92,44,45); s.part(4,TREM,66,72,75); s.part(5,TROM,84,76,70); s.part(6,HORN,82,56,75); s.part(7,STR,78,60,70); s.part(8,FIDDLE,66,84,80)
    prog='Dm Dm Bb C Dm Dm Bb Am Dm Dm Bb C Gm Gm Am Am Dm C Bb Am Dm C Gm Am Bb C Dm Dm Bb C Am Am Dm Dm Dm Dm Bb C Dm Dm Gm Bb C Am Bb C D D'.split()
    beat=[(0,45,118),(.75,52,76),(1,50,92),(1.5,52,74),(2,45,108),(2.5,52,70),(2.75,52,78),(3,48,100),(3.5,52,88)]
    for i,c in enumerate(prog):
        b=i*4; n=ch(c); r=n[0]-(12 if n[0]>=50 else 0); calm=32<=i<36
        for t,p,v in beat:
            if not calm or t in(0,.75,2): s.note(1,b+t,p,.6,v-(24 if calm else 0),.006)
        if i%4==3: [s.note(1,b+3+j*.25,45+j,.4,92+j*8,.004) for j in range(4)]; [s.note(2,b+2+j*.25,38 if j%2==0 else 45,.3,60+j*7,.004) for j in range(8)]
        else: s.note(2,b,38 if c!='C' else 36,1,92)
        for j in range(8): s.note(3,b+j*.5,r+12+[0,0,12,0,7,0,10 if c in('Dm','Gm','Am') else 12,7][j],.36,92 if j%4==0 else 72,.006)
        if i>=4 and not calm:
            for x in n[2:5]: s.note(4,b,x+12,3.95,60)
        if i%2==0 and not calm:
            for t,k in((0,2),(.5,3),(.75,4),(1,3),(1.5,2),(2,4),(2.5,3),(3,2),(3.25,3),(3.5,4)): s.note(0,b+t,n[k]+12,.5,84 if t==int(t) else 68,.006)
    s.line(6,32,'D4:1.5 D4:.5 A4:2 | G4:1 F4:1 D4:2 | F4:1.5 G4:.5 Bb4:2 | G4:4 | Bb4:1.5 A4:.5 G4:2 | D5:2 Bb4:2 | A4:3 C5:1 | E4:4',100)
    s.line(5,64,'D4:2 F4:1 A4:1 | G4:3 E4:1 | F4:2 D4:1 F4:1 | E4:4 | A4:2 D4:1 A4:1 | C5:3 G4:1 | Bb4:2 G4:2 | A4:4',98)
    s.line(7,64,'A5:3 D6:1 | C6:3 G5:1 | F5:1 G5:1 Bb5:2 | A5:4 | D6:3 A5:1 | G5:2 E6:2 | D6:2 Bb5:2 | C6:2 A5:2',80)
    s.line(7,96,'D6:2 F6:2 | E6:3 C6:1 | D6:1 A5:1 F5:1 A5:1 | D6:4 | F6:2 D6:2 | E6:1.5 D6:.5 C6:2 | A5:8',86)
    s.line(8,128,'~D5:3 F5:1 | A5:3 G5:1 | ~F5:1.5 E5:.5 D5:2 | A4:4',92,1.0)
    s.line(5,144,'F4:2 Bb4:2 | G4:2 C5:2 | D5:3 A4:1 | F4:4 | G4:2 Bb4:1 D5:1 | D5:3 Bb4:1 | C5:2 E5:2 | A4:4 | Bb4:2 D5:2 | C5:2 E5:2 | D5:7 -:1',104)
    s.line(7,144,'D6:2 F6:2 | E6:2 G6:2 | F6:3 D6:1 | A5:4 | Bb5:2 D6:2 | F6:3 D6:1 | E6:2 G6:2 | E6:4 | F6:2 D6:2 | G6:2 E6:2 | D6:7 -:1',84)
    s.render('bgm_battle',.86)
if __name__=='__main__':
    from multiprocessing import Process
    for f in (city,world,battle): Process(target=f).start()

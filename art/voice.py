"""名将语音：按人设与当下心境逐句合成，再听写核对，不合格者换种子重来。用法：build/tts/venv/bin/python art/voice.py [speak|check|pack] [武将…]
模型 Qwen3-TTS（Apache 2.0），全部为虚构声线，不模仿任何真人。"""
import json,os,re,sys,subprocess,difflib
import numpy as np, soundfile as sf
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); W=f'{R}/build/tts/wav'; OUT=f'{R}/client/audio/voice'; os.makedirs(W,exist_ok=True)
CAST={
'h1':'中年男性，嗓音低沉厚实、略带沙哑，语气果断威严，有枭雄的从容与压迫感，咬字清楚，发号施令',
'h4':'中年男性，嗓音极其浑厚低沉、胸腔共鸣强，语速稳重，傲然而克制，一字一顿，凛然有威',
'h6':'青年男性，嗓音清亮有力、干净挺拔，语气坚定昂扬，临阵不乱，英气勃勃',
'h7':'中年男性，嗓音温润清朗、音调中等，语气从容睿智，不疾不徐，含一丝笑意与笃定',
'h8':'青年男性，嗓音明亮华丽、富有磁性，语气自信潇洒，带音乐般的起伏与锋芒',
'h14':'壮年男性，嗓音低沉粗犷、胸腔共鸣极强，压着嗓子怒吼而不尖利，语气桀骜凶悍，目中无人',
'h25':'中年男性，嗓音冷硬锐利、略哑，语气冷酷果决，带着讥诮和不容置疑的狂气',
'h26':'青年男性，嗓音热烈高昂、充满激情，语气无畏奔放，像在阵前振臂高呼',
'h27':'中年男性，嗓音沉稳圆熟，像元老院里的演说家，语气自信优雅，抑扬有度',
'h28':'中年男性，嗓音紧实干练、中高音，语速偏快，语气专断自信，命令简短有力',
'h30':'中年男性，嗓音沉哑坚韧、带风霜感，语气冷静坚决，像久经行军的老将',
'h37':'老年男性，嗓音阴沉苍老、气息绵长，语速很慢，语气隐忍深沉，暗藏杀机',
'h73':'壮年男性，嗓音雄浑辽阔、厚重粗粝，语气豪迈威猛，像在草原上对万骑呼喊'}
H={x['id']:x for x in json.load(open(f'{R}/shared/heroes.json'))}
def en():
    d=json.load(open(f'{R}/client/lang.json')); return d.get('en',d)
def lines():
    s=open(f'{R}/client/scripts/voice.gd').read(); E=en(); out=[]
    for h,b in re.findall(r'"(h\d+)": \{(.+?)\}',s):
        t={'meet':H[h]['line'],**dict(re.findall(r'"(\w+)": "([^"]+)"',b))}
        for k,z in t.items():
            out.append((h,k,'zh',z))
            if z in E: out.append((h,k,'en',E[z]))
            else: print('缺英文',z)
    return out
MOOD={'meet':'此刻初次与人相见，平静自报心志，语气有分量，语速从容','cast':'此刻正在战场上发动绝招，声音拔高，全力喝出，充满爆发力','again':'此刻激战正酣，短促有力地喝令','win':'此刻战事已了，得胜之后松一口气，语气放缓'}
CALM={'h7','h37'}  # 谋定后动之人，临阵也不吼
def pick(a): return [h for h in CAST if not a or h in a]
def audio(it):
    r=list(it); return np.concatenate([np.array(x.audio,dtype=np.float32) for x in r]),r[0].sample_rate
def trim(x,sr):
    f=sr//100; e=np.array([np.sqrt((x[i:i+f]**2).mean()) for i in range(0,len(x)-f,f)]); k=np.where(e>max(e.max()*0.02,1e-4))[0]
    return x[max(0,k[0]*f-f*3):min(len(x),k[-1]*f+f*12)]
def pitch(x,sr):
    f=[]; n=int(sr*.04)
    for i in range(0,len(x)-2*n,n//2):
        w=x[i:i+2*n]
        if np.sqrt((w**2).mean())<.03: continue
        w=w-w.mean(); a=np.correlate(w,w,'full')[len(w)-1:]; lo,hi=int(sr/450),int(sr/65); k=lo+a[lo:hi].argmax()
        if a[k]>.45*a[0]: f.append(sr/k)
    return float(np.median(f)) if f else 0
def norm(t): return re.sub(r'[\W_]+','',t.lower())
BAD=f'{W}/bad.json'
if __name__=='__main__':
    what=sys.argv[1]; who=pick(sys.argv[2:]); bad=json.load(open(BAD)) if os.path.exists(BAD) else {}
    import mlx.core as mx
    if what=='speak':
        from mlx_audio.tts.utils import load
        m=load(f'{R}/build/tts/design')
        for h,k,l,t in lines():
            n=f'{h}_{k}_{l}'; p=f'{W}/{n}.wav'
            if h not in who or (os.path.exists(p) and n not in bad): continue
            mood=MOOD[k] if h not in CALM or k!='cast' else '此刻计谋已成，胸有成竹，压低声音，一字一句地说'
            mx.random.seed(int(h[1:])+1000*bad.pop(n,0))
            x,sr=audio(m.generate_voice_design(text=t,language={'zh':'Chinese','en':'English'}[l],instruct=CAST[h]+'。'+mood+'。')); x=trim(x,sr)
            sf.write(p,x,sr); print(n,round(len(x)/sr,1),flush=True)
        json.dump(bad,open(BAD,'w'))
    if what=='check':  # 听写核对：字对得上、长短合宜，才算过关
        from mlx_audio.stt.utils import load
        m=load(f'{R}/build/tts/asr'); tries=json.load(open(f'{W}/tries.json')) if os.path.exists(f'{W}/tries.json') else {}; bad={}
        for h,k,l,t in lines():
            n=f'{h}_{k}_{l}'; p=f'{W}/{n}.wav'
            if h not in who or not os.path.exists(p) or tries.get(n,{}).get('at')==os.path.getmtime(p): 
                if n in tries and tries[n]['score']<.8: bad[n]=tries[n]['n']
                continue
            g=m.generate(p,language=l).text; x,sr=sf.read(p); d=len(x)/sr; u=len(norm(t)) if l=='zh' else len(t.split())*1.6
            s=difflib.SequenceMatcher(None,norm(t),norm(g)).ratio(); rate=u/d
            if not 1.6<rate<9: s*=.5
            f0=pitch(x,sr); top=250 if k in('cast','again') else 205  # 皆是男将，音高过此便失了声口
            if f0>top: s*=.7
            c=tries.get(n,{'n':0}); tries[n]={'score':round(s,2),'n':c['n']+1,'at':os.path.getmtime(p),'heard':g,'rate':round(rate,1),'f0':round(f0)}
            if s<.8: bad[n]=tries[n]['n']; print('×',n,round(s,2),round(rate,1),round(f0),t,'→',g,flush=True)
        json.dump(tries,open(f'{W}/tries.json','w'),ensure_ascii=False,indent=1); json.dump(bad,open(BAD,'w')); print('不合格',len(bad))
    if what=='pack':  # 齐响度，压成 ogg
        for h,k,l,t in lines():
            p=f'{W}/{h}_{k}_{l}.wav'; o=f'{OUT}/{l}/{h}_{k}.ogg'; os.makedirs(os.path.dirname(o),exist_ok=True)
            x,sr=sf.read(p); f=sr//20; e=np.array([np.sqrt((x[i:i+f]**2).mean()) for i in range(0,len(x)-f,f)]); loud=np.sqrt((e[e>e.max()*.25]**2).mean())
            x=np.tanh(x*(.16/loud)*1.1)/1.1; n=int(sr*.02); x[:n]*=np.linspace(0,1,n); x[-n*3:]*=np.linspace(1,0,n*3)
            sf.write(f'{W}/_t.wav',x,sr); subprocess.run(['oggenc','-Q','-q','4','-o',o,f'{W}/_t.wav'],check=True)

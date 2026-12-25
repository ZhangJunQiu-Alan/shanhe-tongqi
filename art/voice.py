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
'h73':'壮年男性，嗓音雄浑辽阔、厚重粗粝，语气豪迈威猛，像在草原上对万骑呼喊',
'h2':'中年男性，嗓音温厚宽和、中音略带鼻音，语气恳切沉着，像长者护着众人，急切处仍不失仁厚',
'h5':'壮年男性，嗓音极低沉浑厚、粗声粗气带沙，胸腔共鸣极强，音调很低，语气爽直豪迈，像地底一声闷雷',
'h12':'青年男性，嗓音冷峻干烈、略带沙哑，语气骄傲凌厉，底下压着一层孤愤',
'h15':'青年男性，嗓音清瘦轻缓、气息稍弱，中音，语气慵懒通透，像病中饮酒的才子，胸有成算',
'h17':'壮年男性，嗓音低沉坚实、利落，语气沉着果敢，短促有劲，像身先士卒的骑将',
'h18':'青年男性，嗓音斯文平稳、清润内敛，语气隐忍克制，冷静中透出锋芒',
'h29':'十八九岁的年轻女性，嗓音清澈明亮、真挚坚定，带乡间少女的朴实，语气勇敢热切，不娇不媚',
'h31':'中年男性，嗓音醇厚低缓、富有磁性，语气高贵宽仁，从容而有威仪',
'h32':'中年男性，嗓音沉郁坚毅、略带海风般的粗粝，语气克制凝重，军令如山',
'h38':'青年男性，嗓音爽朗浑厚、中音带笑意，语气意气风发，像少年将军招呼同伴',
'h80':'中年男性，嗓音宽广庄重、共鸣饱满，语气雍容开阔，像君王当众颁布恩令'}
OP={'n':'中年男性说书人，嗓音低沉醇厚、胸腔共鸣饱满，咬字清楚，语速舒缓，语气沉郁庄重，像历史纪录片的旁白',
'h10':'壮年男性将领，嗓音低沉坚实、略带沙哑，语气恭敬而沉重，刚打完一夜恶战，疲惫却仍刚毅',
'h11':'中年男性谋士，嗓音温润清朗、中音，语气恳切沉稳，不疾不徐，像长者向主君从容进言'}  # 序章与指引：旁白、曹仁、荀彧
CAST.update(OP)
H={x['id']:x for x in json.load(open(f'{R}/shared/heroes.json'))}
def en():
    d=json.load(open(f'{R}/client/lang.json')); return d.get('en',d)
def lines():
    s=open(f'{R}/client/scripts/battle/voice.gd').read(); E=en(); out=[]
    for h,b in re.findall(r'"(h\d+)": \{(.+?)\}',s):
        t={'meet':H[h]['line'],**dict(re.findall(r'"(\w+)": "([^"]+)"',b))}
        for k,z in t.items():
            out.append((h,k,'zh',z))
            if z in E: out.append((h,k,'en',E[z]))
            else: print('缺英文',z)
    for k,h,z in re.findall(r'"([\w-]+)": \["(\w+)", "([^"]+)"\]',open(f'{R}/client/scripts/opening/lines.gd').read()):
        out+=[(h,'op_'+k,'zh',z),(h,'op_'+k,'en',E[z])]
    return out
MOOD={'meet':'此刻初次与人相见，平静自报心志，语气有分量，语速从容','cast':'此刻正在战场上发动绝招，以低沉浑厚的胸声大喝一声，力量十足而不尖利','again':'此刻激战正酣，以低沉的胸声短促有力地喝令','win':'此刻战事已了，得胜之后松一口气，语气放缓'}
CALM={'h7','h15','h18','h31','h37'}  # 谋定后动之人，临阵也不吼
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
def norm(t):
    t=re.sub(r'[\W_]+','',t.lower())
    if not re.search('[一-鿿]',t): return t
    from pypinyin import lazy_pinyin  # 听写的同音字不算错
    return ' '.join(lazy_pinyin(t))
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
            mood='此刻正对着眼前的人说话，自然连贯' if k.startswith('op_') else MOOD[k] if h not in CALM or k!='cast' else '此刻计谋已成，胸有成竹，压低声音，一字一句地说'
            mx.random.seed(int(h[1:] or 0)+1000*bad.pop(n,0))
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
            g=m.generate(p,language=l).text; x,sr=sf.read(p); d=len(x)/sr; u=len(re.sub(r'\W','',t)) if l=='zh' else len(t.split())*1.6
            s=difflib.SequenceMatcher(None,norm(t),norm(g)).ratio(); rate=u/d
            if not 1.6<rate<9: s*=.5
            f0=pitch(x,sr); top=(300 if h in('h6','h8','h26') else 270) if k in('cast','again') else (240 if h in('h6','h8','h26') else 215)  # 男将音高过此便失了声口，贞德是女声，不受此限
            if f0>top and h!='h29': s*=.7
            c=tries.get(n,{'n':0}); tries[n]={'score':round(s,2),'n':c['n']+1,'at':os.path.getmtime(p),'heard':g,'rate':round(rate,1),'f0':round(f0)}
            if s<.8: bad[n]=tries[n]['n']; print('×',n,round(s,2),round(rate,1),round(f0),t,'→',g,flush=True)
        json.dump(tries,open(f'{W}/tries.json','w'),ensure_ascii=False,indent=1); json.dump(bad,open(BAD,'w')); print('不合格',len(bad))
    if what=='pack':  # 齐响度，压成 ogg
        for h,k,l,t in lines():
            p=f'{W}/{h}_{k}_{l}.wav'; o=f'{OUT}/{l}/{k if k.startswith("op_") else h+"_"+k}.ogg'; os.makedirs(os.path.dirname(o),exist_ok=True)
            x,sr=sf.read(p); f=sr//20; e=np.array([np.sqrt((x[i:i+f]**2).mean()) for i in range(0,len(x)-f,f)]); loud=np.sqrt((e[e>e.max()*.25]**2).mean())
            x=np.tanh(x*(.16/loud)*1.1)/1.1; n=int(sr*.02); x[:n]*=np.linspace(0,1,n); x[-n*3:]*=np.linspace(1,0,n*3)
            sf.write(f'{W}/_t.wav',x,sr); subprocess.run(['oggenc','-Q','-q','4','-o',o,f'{W}/_t.wav'],check=True)

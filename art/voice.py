"""名将语音：先按人设造声，再以该声说完全部台词，最后听写核对。用法：build/tts/venv/bin/python art/voice.py [design|speak|check] [武将…]
模型 Qwen3-TTS（Apache 2.0），全部为虚构声线，不模仿任何真人。"""
import json,os,re,sys,subprocess,difflib
import numpy as np, soundfile as sf
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); W=f'{R}/build/tts/wav'; OUT=f'{R}/client/audio/voice'; os.makedirs(W,exist_ok=True)
M='mlx-community/Qwen3-TTS-12Hz-1.7B-%s-8bit'
CAST={
'h1':'中年男性，嗓音低沉厚实、略带沙哑，语气果断威严，有枭雄的从容与压迫感，咬字清楚，发号施令',
'h4':'中年男性，嗓音极其浑厚低沉、胸腔共鸣强，语速稳重，傲然而克制，一字一顿，凛然有威',
'h6':'青年男性，嗓音清亮有力、干净挺拔，语气坚定昂扬，临阵不乱，英气勃勃',
'h7':'中年男性，嗓音温润清朗、音调中等，语气从容睿智，不疾不徐，含一丝笑意与笃定',
'h8':'青年男性，嗓音明亮华丽、富有磁性，语气自信潇洒，带音乐般的起伏与锋芒',
'h14':'壮年男性，嗓音粗犷狂放、爆发力极强，语气桀骜凶悍，近乎咆哮，目中无人',
'h25':'中年男性，嗓音冷硬锐利、略哑，语气冷酷果决，带着讥诮和不容置疑的狂气',
'h26':'青年男性，嗓音热烈高昂、充满激情，语气无畏奔放，像在阵前振臂高呼',
'h27':'中年男性，嗓音沉稳圆熟，像元老院里的演说家，语气自信优雅，抑扬有度',
'h28':'中年男性，嗓音紧实干练、中高音，语速偏快，语气专断自信，命令简短有力',
'h30':'中年男性，嗓音沉哑坚韧、带风霜感，语气冷静坚决，像久经行军的老将',
'h37':'老年男性，嗓音阴沉苍老、气息绵长，语速很慢，语气隐忍深沉，暗藏杀机',
'h73':'壮年男性，嗓音雄浑辽阔、厚重粗粝，语气豪迈威猛，像在草原上对万骑呼喊'}
REF='传我军令，全军列阵！今日这一战，胜负就在此地。诸位随我向前，谁也不要回头！'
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
def pick(a): return [h for h in CAST if not a or h in a]
def audio(it):
    r=list(it); return np.concatenate([np.array(x.audio,dtype=np.float32) for x in r]),r[0].sample_rate
def trim(x,sr):
    f=sr//100; e=np.array([np.sqrt((x[i:i+f]**2).mean()) for i in range(0,len(x)-f,f)]); k=np.where(e>max(e.max()*0.02,1e-4))[0]
    return x[max(0,k[0]*f-f*3):min(len(x),k[-1]*f+f*12)]
if __name__=='__main__':
    what=sys.argv[1]; who=pick(sys.argv[2:])
    import mlx.core as mx
    if what=='design':
        from mlx_audio.tts.utils import load
        m=load(M%'VoiceDesign')
        for h in who:
            p=f'{W}/{h}_ref.wav'
            if os.path.exists(p): continue
            mx.random.seed(int(h[1:])); x,sr=audio(m.generate_voice_design(text=REF,language='Chinese',instruct=CAST[h])); sf.write(p,trim(x,sr),sr); print(h,round(len(x)/sr,1),flush=True)
    if what=='speak':
        from mlx_audio.tts.utils import load
        m=load(M%'Base'); bad=json.load(open(f'{W}/bad.json')) if os.path.exists(f'{W}/bad.json') else {}
        for h,k,l,t in lines():
            p=f'{W}/{h}_{k}_{l}.wav'
            if h not in who or (os.path.exists(p) and f'{h}_{k}_{l}' not in bad): continue
            mx.random.seed(int(h[1:])+100*bad.get(f'{h}_{k}_{l}',0))
            x,sr=audio(m.generate(text=t,ref_audio=f'{W}/{h}_ref.wav',ref_text=REF,lang_code={'zh':'chinese','en':'english'}[l],verbose=False))
            sf.write(p,trim(x,sr),sr); print(h,k,l,round(len(x)/sr,1),flush=True)

"""城池第二步：以三维底稿定构图、透视与受光，经生图上画细节，再去底、量边、存入 client/art/map2。
用法：paint.py paint [名…]（已有的跳过） / paint.py cut [名…]"""
import subprocess,sys,concurrent.futures as cf
from pathlib import Path
import numpy as np
from PIL import Image
R=Path(__file__).resolve().parents[2]; B=R/'build/city3d'; P=B/'painted'; P.mkdir(parents=True,exist_ok=True); C=R/'client/art/map2'
WHAT=dict(town1='a small county town: grey brick wall, one gate, a modest hall, a dozen grey-tiled houses and market awnings',
 town2='a prefecture city: grey brick walls, corner towers with red flags, a two-storey main hall on a stone terrace, drum tower and bell tower',
 town3='a mighty fortress on a low rocky mound: double walls, two-storey corner towers, inner citadel with a three-storey keep; the rocky mound edge breaks irregularly into boulders, scree and grass tufts instead of a cliff-cut slab',
 town4='a rich provincial capital: moat with marble bank and bridge, grey outer walls, crimson inner walls, a triple-eaved great hall, blue-grey tiles with gold ridges',
 town5='the one imperial capital, the most magnificent city of the whole map: moat, crimson walls, gold glazed roofs, three-tiered white marble terrace with a triple-eaved palace, three-arched gate flanked by tall watchtowers',
 **{'pass':'a frontier mountain pass: a tall fortress gate with a triple-eaved gate tower between two craggy cliffs with pines, a dirt road through the gate; the ground edge breaks irregularly into boulders, scree and grass tufts instead of a cliff-cut slab'})
def paint(n):
    out=P/f'{n}.png'
    if out.exists(): return n,'已有'
    im=Image.open(B/f'{n}.png').convert('RGBA'); k=1200/max(im.size); im=im.resize((round(im.width*k),round(im.height*k)),Image.LANCZOS); bg=Image.new('RGBA',(1312,1312),(255,0,255,255)); bg.alpha_composite(im,((1312-im.width)//2,(1312-im.height)//2)); ref=B/f'{n}_ref.png'; bg.convert('RGB').save(ref)
    pr=f"""Use your built-in image generation tool to edit the FIRST attached image and produce exactly ONE square image at the highest quality. Do not draw it with code.
The first image is a 3D block-out render of {WHAT[n]}. Paint over it as a finished strategy-game map asset in exactly the painting style, material richness and finish of the SECOND attached image (same game, already shipped).
Keep strictly from the first image: camera angle and orthographic isometric perspective, outer silhouette, position, size and number of walls, towers, gates, halls and terraces, and the lighting (warm sun from the upper left, right-hand faces in cool shade).
Add from painting: weathered individual bricks with subtle moss near the foot, crisp grey or gold glazed tile rows, carved ridge ends, bracket sets under the eaves, lattice doors, lanterns, worn stone paving, varied broadleaf trees and shrubs, small carts, jars and tiny details in the courtyards, soft contact shadows and ambient occlusion where parts meet. Rich but natural colour, not plastic, not dark, no bloom. Han dynasty Chinese architecture. No people, no text, no letters, no logo, no watermark.
The background stays one flat uniform pure magenta #FF00FF everywhere outside the object, with no shadow, glow or ground on it and a clear margin on all sides; nothing in the object is magenta or pink.
Then copy the final image to {out} , verify it exists, and create no other files."""
    log=P/f'{n}.log'
    try: subprocess.run(['codex','exec','-m','gpt-6.2-sol','-c','model_reasoning_effort="medium"','--skip-git-repo-check','-C',str(P),'-s','workspace-write','-i',str(ref),'-i',str(C/'home5.png'),'-o',str(P/f'{n}.md'),'--',pr],stdin=subprocess.DEVNULL,stdout=open(log,'w'),stderr=subprocess.STDOUT,timeout=600)
    except subprocess.TimeoutExpired: pass
    return n,'成' if out.exists() else '额度' if 'usage limit' in log.read_text()[-800:] else '败'
def cut(n):
    """去洋红底、收溢色，紧裁到 720 宽。"""
    v=np.asarray(Image.open(P/f'{n}.png').convert('RGB')).astype(float); m=np.minimum(v[...,0],v[...,2])-v[...,1]; a=np.clip(1-(m-34)/90,0,1); sp=np.maximum(m,0)*(m>12); v[...,0]-=sp*.95; v[...,2]-=sp*.95
    a[a<.08]=0
    im=Image.fromarray(np.dstack([v.clip(0,255),a*255]).astype('uint8'),'RGBA'); im=im.crop(im.getchannel('A').point(lambda x:255*(x>60)).getbbox()); im=im.resize((720,round(im.height*720/im.width)),Image.LANCZOS); im.save(C/f'{n}.png',optimize=True); return n,im.size
if __name__=='__main__':
    names=sys.argv[2:] or list(WHAT)
    if sys.argv[1]=='paint':
        with cf.ThreadPoolExecutor(2) as ex:
            for r in ex.map(paint,names): print(*r,flush=True)
    else:
        for n in names: print(*cut(n))

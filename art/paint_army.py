"""战场单兵：四个兵种、六种姿态，我方背面与敌方正面各一张绿幕网格。画好即跳过；随后 army_atlas.py 拼成一张。"""
import subprocess,os,concurrent.futures as cf
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); W=f'{R}/build/paint'; os.makedirs(W,exist_ok=True)
B=f'{R}/client/art/battle'
P="""Use your image generation tool to paint ONE landscape 3:2 image (1536x1024) and save it as {out}. Do not write code to draw it.
A strict grid of 6 columns x 4 rows = 24 isolated single soldiers for a premium mobile strategy game's battlefield, one figure per equal cell, each centred, fully inside its cell with a clear empty margin on every side (weapons must not cross into neighbouring cells), all feet on the same line near the bottom of the cell, all infantry the same height (about 80% of the cell), one flat uniform pure green #00FF00 background, no ground, no shadows, no dividers, no green on the figures.
Match the attached reference soldiers: ancient East Asian (Han dynasty) lamellar armour, realistic refined thick-painted digital art, crisp silhouette readable at 120 pixels tall, bright clear daylight from the upper left with a light rim, not dark, not muddy.
{view}
Rows: row 1 heavy infantry with a big rectangular shield and a short straight sword; row 2 spearman with a long spear and no shield; row 3 archer in light armour with bow and quiver; row 4 armoured cavalryman on a galloping-type war horse with a lance (horse and rider both fully visible, chestnut, bay or grey horses).
Columns, the same in every row: 1 standing at the ready, relaxed weight on one leg (horse standing); 2 running forward, left leg leading (horse in gallop, legs gathered); 3 running forward, right leg leading (horse in gallop, legs stretched out); 4 winding up an attack, weapon drawn back (archer: bow fully drawn, arrow aimed steeply up at 45 degrees; horse rearing slightly, lance back); 5 the full strike, body lunging, weapon thrust or slashed forward (archer: the instant after release, bow arm out, string hand flung back; horse lunging, lance levelled); 6 cheering in victory, weapon raised high, head up, mouth open.
Every figure keeps the same uniform within its row. No text, letters, logos, frames or watermark. Original design; do not imitate any existing game."""
V={'army_back':"View: seen from BEHIND and slightly above, three-quarter back view, every figure facing AWAY from the viewer toward the upper right; faces not visible. Uniform: dark iron lamellar with strong vermilion-red cloth, red plumes and red tassels.",
'army_front':"View: seen from the FRONT and slightly above, three-quarter front view, every figure facing the viewer toward the lower left; fierce faces visible. Uniform: dark iron lamellar with strong blue cloth, blue plumes and blue tassels."}
def one(k):
    out=f'{R}/art/battle/{k}.png'
    if os.path.exists(out): return
    s='back' if 'back' in k else 'front'; refs=[]
    for t in ('shield','spear','bow','horse'): refs+=['-i',f'{B}/{t}_{s}.png']
    with open(f'{W}/{k}.log','w') as log: subprocess.run(['codex','exec','-m','gpt-6.2-sol','-c','model_reasoning_effort="medium"','--skip-git-repo-check','-C',f'{R}/art/battle','-s','workspace-write',*refs,'-o',f'{W}/{k}.md','--',P.format(out=out,view=V[k])],stdin=subprocess.DEVNULL,stdout=log,stderr=log)
    print(k,os.path.exists(out))
if __name__=='__main__':
    with cf.ThreadPoolExecutor(2) as x: list(x.map(one,V))

"""兵种品阶画像：四系各一张 3×2 网格，画到 art/corps/<troop>.png。已有的跳过。用法：paint_corps.py [系…]"""
import subprocess,os,sys,concurrent.futures as cf
from paint_batch_style import STYLE
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); D=f'{R}/art/corps'; W=f'{R}/build/paint'; os.makedirs(D,exist_ok=True); os.makedirs(W,exist_ok=True)
REF=f'{R}/art/style-test/1-写实厚涂.png'
HEAD="""Landscape 3:2 image: a strict grid of 3 columns by 2 rows, six isolated full-length soldiers of the SAME branch of an ancient Chinese army (Han to Tang dynasties), each centred in its own equal cell, entirely inside it from the top of the weapon or banner to the soles, with a clear empty margin on every side; nothing crosses into a neighbouring cell. Background: one flat uniform pure green #00FF00, no dividers, no ground, no cast shadow, no dust, no smoke. Nothing on the figures is green.
All six at the same scale, seen at eye level in a three-quarter view turned slightly to the RIGHT, warm light from the upper left, bright enough to read on a dark page. They are common soldiers, not heroes or officers: six different men with weathered, asymmetric, ordinary faces, stubble, sunburn, tired eyes, natural proportions about seven heads tall. Real leather, iron, lacquer, hemp and silk with wear, dents, stitching and dirt. The equipment is archaeologically plausible: lamellar and scale armour, iron helmets with lamellar neck guards, no fantasy shoulder spikes, no horns, no glowing parts, no giant weapons. Cloth is deep crimson. Rank must read at a glance as steadily richer: hemp and leather, then iron, then lacquered steel with bronze, then finest polished armour with gilt edges, silk and a banner.
Reading order left to right, top to bottom:
"""
S={'shield':"""1 raw recruit shield bearer: headcloth, hemp jacket, no armour, plain wooden plank shield, short iron knife.
2 regular shield bearer: simple iron helmet, dark leather lamellar vest, hide-covered rectangular shield with iron boss, ring-pommel sword.
3 heavy guard: heavy iron lamellar to the knee with shoulder guards, a tall body-high rectangular iron-faced tower shield planted firmly before him with both hands, only a short sword at the hip.
4 sword-and-target raider: light mail and leather, bareheaded with a tied topknot and red headband, small round rattan-and-leather shield raised, broad curved single-edged sabre drawn back mid-stride.
5 supreme heavy guard: full black lacquered steel armour with gilt edging, closed neck guard, tall red horsehair plume, magnificent tower shield with a bronze beast-mask boss, crimson silk cape, a narrow plain crimson back banner on a pole.
6 supreme raider: bright polished steel scale cuirass with round breast mirrors, tiger-skin shoulder wrap, helmet with two pheasant feathers, round bronze-faced shield with a beast mask, long broad sabre held high, lunging pose.""",
'spear':"""1 raw recruit spearman: headcloth, hemp jacket, straw sandals, plain long wooden spear with small iron head.
2 regular spearman: simple iron helmet, dark leather lamellar vest, long spear with red tassel.
3 halberdier for breaking armour: iron lamellar with arm guards, a long ji halberd with central point and crescent side blade held diagonally, attacking stance.
4 pikeman of the anti-cavalry line: kneeling on one knee, broad iron hat, iron lamellar, a very long thick pike braced against the ground and slanting up to the right, one sharpened wooden cheval-de-frise stake frame at his feet.
5 supreme halberdier: black lacquered steel armour with gilt edging, tall red plume, crimson silk cape, large ornate double-crescent halberd with long red tassel, striding forward.
6 supreme pikeman: kneeling, bright polished steel scale armour with round breast mirrors, broad gilt-rimmed helmet, very long pike braced and slanting up to the right, iron-shod spiked barrier frame before him, a narrow plain crimson back banner.
Keep every long weapon short enough or slanted enough to stay fully inside its cell.""",
'bow':"""1 raw recruit archer: headcloth, hemp jacket, plain self bow, cloth quiver at the hip.
2 regular archer: soft cap, dark leather vest, recurved horn bow, leather quiver of arrows.
3 heavy crossbowman: iron helmet and iron lamellar, holding a big heavy trigger crossbow levelled to the right, bolt case at the belt.
4 light skirmish archer: no helmet, tied topknot with red headband, short leather vest, running lightly, short recurved bow half drawn, three arrows held in the bow hand's fingers, quiver on the back.
5 supreme crossbowman: black lacquered steel armour with gilt edging, tall red plume, kneeling, an enormous bronze-fitted siege-weight crossbow with a double bow aimed to the right, a narrow plain crimson back banner.
6 supreme skirmisher: fine polished scale vest, fur collar, cap with two pheasant feathers, crimson silk scarf flying, elegant lacquered recurved bow at full draw with several arrows nocked, two full quivers.""",
'horse':"""each soldier is mounted, the whole horse visible, horse and rider facing to the right in three-quarter view:
1 raw recruit rider: headcloth, hemp jacket, small shaggy pony with a rope bridle and blanket, short spear.
2 regular cavalryman: simple iron helmet, dark leather lamellar vest, brown horse with proper saddle, long lance with red tassel.
3 cataphract: rider in iron lamellar, horse in full iron lamellar barding with an iron face guard, long heavy lance lowered, solid walking pace.
4 light horseman: no helmet, fur-trimmed hat, leather coat, lean fast unarmoured horse at full gallop, curved sabre in hand, bow case at the saddle.
5 supreme cataphract: black lacquered steel armour with gilt edging on both rider and horse, gilt horse face guard, tall red plumes on helmet and horse crupper, crimson silk cape, long two-handed lance, a narrow plain crimson back banner.
6 supreme light horseman: polished scale vest, wolf fur collar, two pheasant feathers, superb pale dapple-grey horse galloping with gilt harness and red tassels, drawing a recurved bow from the saddle, sabre at the hip."""}
def go(n):
    out=f'{D}/{n}.png'
    if os.path.exists(out): return n,'exists'
    pr=f"Use your built-in image generation tool to generate exactly ONE image at the highest quality, landscape 1536x1024, using the attached image only as the reference for painting quality, not for its people or its darkness. Do not draw it with code.\n{HEAD}{S[n]}\n{STYLE}\n(The flat green background replaces the umber background of the reference.)\nThen copy the final image to ./{n}.png in the current directory, verify it exists, and create no other files."
    try: subprocess.run(['codex','exec','-m','gpt-6.2-sol','-c','model_reasoning_effort="medium"','--skip-git-repo-check','-C',D,'-s','workspace-write','-i',REF,'-o',f'{W}/{n}.md','--',pr],stdin=subprocess.DEVNULL,stdout=open(f'{W}/{n}.log','w'),stderr=subprocess.STDOUT,timeout=900)
    except subprocess.TimeoutExpired: pass
    return n,'ok' if os.path.exists(out) else 'FAILED'
if __name__=='__main__':
    with cf.ThreadPoolExecutor(4) as ex:
        for r in ex.map(go,sys.argv[1:] or S): print(*r,flush=True)

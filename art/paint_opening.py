"""序章与残城：用 Codex 画景与前景分件，再裁成客户端用图。用法：python3 art/paint_opening.py [paint|pack] [名…]"""
import subprocess,os,sys,concurrent.futures as cf
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); W=f'{R}/build/paint'; D=f'{R}/art/opening'; OUT=f'{R}/client/art/opening'
for x in (W,D,OUT): os.makedirs(x,exist_ok=True)
STYLE="""STYLE (match the attached reference painting exactly in rendering, not in its subject): realistic painterly digital oil, thick visible impasto strokes, matte materials, palette of ink black, deep crimson, ochre, aged bronze. Avoid the generic AI look: no waxy skin, no particle clutter, no meaningless ornament, no perfect symmetry. Han-dynasty period, historically grounded armour and rammed-earth, timber and tile buildings. Not anime. No text, letters, seals, logos, frames or watermark. Do not imitate any existing game's or film's design or any actor's likeness."""
P="Portrait 2:3 image, 1024x1536, full bleed. "
C="Portrait 2:3 image, 1024x1536. CUT-OUT LAYER: the subject stands on one flat uniform pure green #00FF00 background, with no shadow or glow on the green and nothing in the subject green; the subject touches the bottom edge and both side edges so it can slide in front of another painting. "
L=f'{R}/client/art/scenes/login.jpg'; K=f'{R}/client/art/scenes/city2_low.jpg'
J={
'host':(L,P+"Night. High view from a city wall looking out over a dark river valley: an enemy army of thousands fording the river and marching toward us, seen as endless winding columns of small torches reflected in the black water, a few siege towers and banners silhouetted among them, far ridge line, low smoky clouds faintly lit from below. The lower fifth is dark empty slope. No large figures"),
'wall':(L,C+"Only in the lower 38% of the image: the rampart walk of an earthen city wall at night seen from behind the defenders: a crenellated parapet running the full width, five or six soldiers from behind in dark lamellar armour, spears and one crimson banner rising unevenly, one burning torch at the left. Warm torch rim light. Everything above them is pure green"),
'siege':(L,P+"Night assault inside a burning walled city, eye level from the main street looking up toward the great timber hall on its stone terrace at the centre top: the hall's roof is on fire and one wing is collapsing, thatched houses either side burn, the smashed city gate debris lies on the street, thick smoke lit orange, small distant fighting figures. The lower quarter is dark street"),
'fight':(L,C+"Only in the lower 45% of the image: near-black backlit figures of Han soldiers in close combat, shields locked on the left, attackers with spears and halberds surging from the right, one torn crimson banner, orange rim light on edges, dynamic uneven outline. No gore. Everything above them is pure green"),
'ruin':(L,P+"Cold early dawn after the battle: the ruined city seen from inside the broken gate: the great hall on its terrace half collapsed with charred beams, roofless scorched houses, thin columns of grey smoke, a pale band of first light on the horizon behind the hall, a handful of small survivors carrying timber and water. Quiet and sober. No bodies"),
'gate':(L,C+"A dark foreground frame: the charred broken timbers of a city gateway, splintered door leaf hanging on the left edge, a fallen beam and rubble across the bottom, a torn banner on a leaning pole at the right edge, cool dawn light. The centre and upper middle of the image are open pure green"),
'seal':(L,P+"Close view: a square ancient bronze official seal with a crouching tiger knob, resting on a folded crimson silk cloth held up toward the viewer by two armoured hands, blurred ruined hall and dawn light behind. The seal is centred at 45% height. The lower third fades into calm darkness. The seal's sides are plain without characters"),
'hand':(L,"Square 1:1 image: one single right hand seen from the back, index finger extended and pointing to the UPPER LEFT as if about to tap a screen, other fingers relaxed and curled, a short crimson sleeve cuff with a bronze edge at the lower right, crisp readable silhouette, warm light, isolated and centred with margin on flat uniform pure green #00FF00, no shadow on the green"),
'city_ruin':(K,"EDIT THE ATTACHED PAINTING. Keep exactly the same camera, canvas size 1024x1536, composition, sky line, hills, river, roads, walls and the position, footprint and size of every building, tree and field, so the two images can be cross-faded with no shift. Change only the condition: the city was burned and sacked last night. The great hall at the top centre has its thatched roof half collapsed with charred beams showing; most other thatched roofs have scorched holes and missing sections; the four round granaries at right are blackened, one is broken open; fences and the palisade are broken in places, the gate leaf hangs open and smashed; the fields in the foreground are trampled, burnt and brown; the log pile at lower left is scattered and scorched; trees near houses are singed and bare; debris and ash on the paving; a few thin columns of grey smoke; duller overcast light but still clearly readable daylight, not dark. No people, no flames, no text"),
}
def go(n):
    ref,desc=J[n]; out=f'{D}/{n}.png'
    if os.path.exists(out): return n,'exists'
    pr=f"Use your built-in image generation tool to generate exactly ONE image at the highest quality, "+("editing the attached image" if n=='city_ruin' else "using the attached image only as the reference for painting style")+f". Do not draw it with code.\n{desc}.\n"+('' if n=='city_ruin' else STYLE)+f"\nThen copy the final image to ./{n}.png in the current directory, verify it exists, and create no other files."
    for t in range(2):
        try: subprocess.run(['codex','exec','-m','gpt-6.2-sol','-c','model_reasoning_effort="medium"','--skip-git-repo-check','-C',D,'-s','workspace-write','-i',ref,'-o',f'{W}/op_{n}.md','--',pr],stdin=subprocess.DEVNULL,stdout=open(f'{W}/op_{n}.log','w'),stderr=subprocess.STDOUT,timeout=700)
        except subprocess.TimeoutExpired: pass
        if os.path.exists(out): return n,'ok'
        if 'usage limit' in open(f'{W}/op_{n}.log').read()[-600:]: return n,'LIMIT'
    return n,'FAILED'
def pack(n):
    import numpy as np
    from PIL import Image,ImageFilter
    im=Image.open(f'{D}/{n}.png').convert('RGB')
    if n in('wall','fight','gate','hand'):
        a=np.asarray(im).astype(float); r,g,b=a[...,0],a[...,1],a[...,2]
        k=np.clip((g-np.maximum(r,b)-12)/90,0,1)            # 绿底的成分
        a[...,1]=np.minimum(g,np.maximum(r,b)+4)            # 去边上绿光
        o=Image.fromarray(np.dstack([a,(1-k)*255]).clip(0,255).astype('uint8'),'RGBA')
        o.putalpha(o.getchannel('A').filter(ImageFilter.GaussianBlur(.6)))
        if n=='hand': o=o.crop(o.getchannel('A').point(lambda v:255*(v>40)).getbbox()); o.thumbnail((240,240),Image.LANCZOS)
        o.save(f'{OUT}/{n}.png')
    else: im.resize((1024,1536),Image.LANCZOS).save(f'{OUT}/{n}.jpg',quality=90)
if __name__=='__main__':
    who=sys.argv[2:] or list(J)
    if sys.argv[1]=='paint':
        with cf.ThreadPoolExecutor(9) as ex:
            for r in ex.map(go,who): print(*r,flush=True)
    else:
        for n in who: pack(n)

"""第三批画作：天下舆图的地表与物件、战场、各页背景、图标与外传插画。已有的跳过，可反复运行。用法：paint_world.py [并发数]"""
import subprocess,os,sys,concurrent.futures as cf
from paint_batch_style import STYLE
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); W=f'{R}/build/paint'; os.makedirs(W,exist_ok=True)
D=f'{R}/art/scenes'
REF=f'{R}/art/style-test/1-写实厚涂.png'
NO="No text, letters, seals, logos, frames or watermark. Do not imitate any existing game's art or design."
# 地表：高空俯视，尺度须远小于城池，不许出现可辨的单片草叶
GROUND="Square 1:1 seamless tileable ground texture for the world map of a premium strategy game, painted as if seen straight down from about 600 metres up, so that single plants are tiny specks; even overall brightness with NO vignette, no focal point, no horizon, no buildings, no roads, no figures; soft low contrast so that map objects placed on top stay readable; refined realistic digital painting with crisp fine detail, clear daylight, natural colour, not dark, not muddy. "+NO+" Surface: "
S=[('g_meadow',GROUND+"rolling spring meadow, fresh muted green with subtle patches of lighter grass, small bare earth spots and tiny scattered shrubs"),
('g_steppe',GROUND+"dry golden-tan steppe grassland with faint wind patterns, pale soil showing through, a few tiny grey-green scrubs"),
('g_wood',GROUND+"dense temperate forest canopy from high above, thousands of small rounded tree crowns, deep green with slight olive and bluish variation"),
('g_rock',GROUND+"grey-brown rocky mountain ground, eroded ridges and scree with sparse moss, light from the upper left"),
('g_sand',GROUND+"pale river sand and gravel bank with soft wet ripples and a few tiny pebbles"),
('g_water',GROUND+"clear deep teal river water with gentle fine ripples and soft reflections of the sky, no foam, no shore"),
('g_field',GROUND+"patchwork of small farm fields in several earthy greens and ripe golds, thin dirt paths and ditches between them")]
KEY="on one flat uniform pure %s background with no dividers, no ground shadow on the background; the same three-quarter bird's-eye view, the same scale and the same warm afternoon light from the upper left for all. Premium strategy-game map asset quality: realistic refined digital painting, crisp silhouettes that read at thumbnail size, rich but natural colour, bright enough to stand out on a green map, bases that fade irregularly into grass or rock instead of a hard cut plate. Ancient East Asian (Han dynasty) architecture where there are buildings. "+NO+" Reading order left to right, top to bottom: "
def grid(n,color): return f"Square 1:1 image: a strict {n}x{n} grid of {n*n} isolated objects, each centred in its equal cell with clear margin and fully inside it, "+KEY%color
M='magenta #FF00FF'
S+=[('w_res',grid(4,M)+"Row 1, farmland growing richer: 1 a tiny vegetable plot with a scarecrow; 2 a small wheat field with a thatched hut; 3 broad golden wheat fields with two farmhouses and a watermill; 4 a great terraced grain estate with several granaries and ox carts. Row 2, timber: 5 a few felled logs beside two stumps; 6 a small woodcutters' lean-to with stacked logs; 7 a busy lumber camp with saw frames and big log piles; 8 a large timber works with crane, sheds and enormous piles of beams. Row 3, stone: 9 a few pale cut boulders; 10 a small open quarry with one ladder; 11 a stepped quarry with wooden crane and stone blocks; 12 a huge terraced quarry with two cranes and carts of marble. Row 4, iron: 13 a rust-red ore outcrop; 14 a small mine mouth with timber props; 15 a mine with a smoking furnace and ore carts; 16 a great ironworks with three furnaces, glowing mouths and chimneys."),
('w_home',grid(2,M)+"the walled home city of one lord at four stages: 1 a humble settlement, wooden palisade, a few thatched halls and one watch post; 2 a small walled town with rammed-earth walls, gate tower and tiled houses; 3 a strong stone-walled city with double gate, corner towers, a two-storey hall and red banners; 4 a magnificent great city with inner and outer walls, moat, tall multi-eaved palace with dark gold roofs and many banners."),
('w_town',grid(2,M)+"neutral cities to be conquered: 1 a county town with grey brick wall and one gate; 2 a prefecture city with square plan, four corner towers and drum tower; 3 a fortress city on a rock base with massive triple walls; 4 the imperial capital, vast square plan with a towering palace on a high terrace, dark gold and vermilion roofs, broad steps."),
('w_peak',grid(3,M)+"nine different mountain pieces: 1 a tall sharp peak with snow cap; 2 a broad twin peak; 3 a long low ridge; 4 a steep cliff with pines; 5 a rounded green mountain; 6 a ridge with a thin waterfall; 7 a cluster of karst pillars; 8 a dark craggy massif with mist at its foot; 9 a small rocky hill."),
('w_deco',grid(4,M)+"1 a dense clump of pines; 2 a dense clump of broadleaf trees; 3 a mixed autumn grove; 4 a bamboo thicket; 5 a wide grove of dark cypress; 6 three slender poplars; 7 a flowering peach grove; 8 a lone great old tree; 9 a patch of low bushes; 10 a scatter of mossy boulders; 11 reeds beside a small pond; 12 a patch of tall pale grass; 13 a tiny abandoned shrine; 14 a broken stone stele in grass; 15 a small wooden bridge; 16 a small flock of grazing sheep.")]
ICON=f"Square 1:1 image: a strict 4x4 grid of sixteen isolated game interface icons, each centred in its equal cell with clear margin and fully inside it, on one flat uniform pure {M} background with no dividers and no shadows on the background. One consistent family: small sculpted objects in aged bronze, dark lacquer, ivory and a little crimson, simple bold silhouettes readable at 48 pixels, front view, soft light from the upper left, bright rim. Nothing is magenta or pink. "+NO+" Reading order left to right, top to bottom: "
S+=[('i_nav',ICON+"1 a city gate tower; 2 a general's helmet with red plume; 3 a rolled scroll of invitation with a red tassel; 4 a drawn sword crossed over a war banner; 5 a folded map with a mountain; 6 a sundial; 7 two clasped hands on a round shield; 8 a battle report on bamboo slips; 9 a sealed letter; 10 two overlapping blank speech bubbles; 11 a laurel trophy cup; 12 three stacked bronze discs in a triangle; 13 a round compass; 14 a magnifying lens; 15 a rolled atlas; 16 a burning beacon tower."),
('i_act',ICON+"1 a planted war banner; 2 a round shield with spear; 3 a plough and wheat; 4 crossed practice swords on a drum; 5 a galloping horse; 6 a spyglass-free scout hawk; 7 a hammer over a wooden palisade; 8 a house on a cart; 9 a torn banner; 10 a command arrow token; 11 a messenger horn; 12 a watchtower under construction; 13 an hourglass; 14 a small bronze hourglass token with one ring; 15 a silver hourglass token with two rings; 16 a golden hourglass token with three rings.")]
BG="Portrait 2:3 full-bleed painted background for a game menu page: calm composition, main interest in the upper third, the lower two thirds simple and even in tone so interface panels stay readable, no people in the foreground. Clear, inviting light, each place with its own colour mood. Scene: "
S+=[('p_guild',BG+"an alliance oath hall at golden hour, long table, many banners of different plain colours hanging from beams, open doors to a courtyard"),
('p_rank',BG+"a stone terrace with tall steles and bronze cauldrons under a clear pale blue sky, distant mountains"),
('p_letter',BG+"a scholar's writing corner by a round window, morning light on paper, ink stone, a potted pine, green garden outside"),
('p_trend',BG+"a huge map of rivers and mountains spread across the floor of a tall war hall, candles, cool blue dusk outside"),
('p_event',BG+"a lantern market street at early night in an ancient walled city, warm red and gold lanterns, rooftops, festive but uncluttered"),
('p_armory',BG+"a bright forge workshop with racks of polished weapons, glowing hearth on one side, daylight from high windows"),
('p_academy',BG+"an ancient library pavilion full of bamboo scrolls, sunbeams, dust, warm wood, green view outside")]
FIELD="Portrait 2:3 battlefield background for a strategy battle where one army stands in the upper half facing down and the other in the lower half facing up: camera high, looking down at about 50 degrees on open ground that fills the lower 85 percent; scenery only along the top edge and a little at the far left and right sides; the ground is flat, evenly lit and calm so that soldiers and numbers on top stay readable; no people, no animals, no flags; clear readable daylight, refined realistic digital painting, rich natural colour, not dark. "+NO+" Place: "
S+=[('f_plain',FIELD+"wide spring grassland with low hills on the far edge, light clouds"),('f_wood',FIELD+"a clearing between dense autumn woods, fallen leaves, slanted light"),
('f_rock',FIELD+"a high mountain pass of pale stone and scree with patches of snow, cold clear air"),('f_river',FIELD+"a sandy river shallows with a broad shining river along the far edge, reeds"),
('f_wall',FIELD+"trampled ground before the enormous grey stone wall and gate of an ancient Chinese city that spans the whole far edge, evening light")]
TALE="Portrait 2:3 full-bleed key illustration for a story event, cinematic, the main subject inside the middle third of the height, darker and simpler towards the bottom, clear light, strong single idea, a few small or medium figures at most, faces natural. Scene: "
S+=[('t_1',TALE+"a night ferry in heavy snow, an old boatman holding a lantern, a wounded courier on board clutching a letter tube, dark far bank"),
('t_2',TALE+"a mountain tea house on a cliff road, two rival generals out of armour sharing one pot of tea while their soldiers wait at opposite ends of the bridge"),
('t_3',TALE+"an old blacksmith and a young woman pulling a glowing blade from the forge during a thunderstorm, the river flooding outside the door"),
('t_4',TALE+"a caravan of camels and ox carts crossing a red desert toward a ruined beacon tower with a freshly lit fire"),
('t_5',TALE+"an empty city with its gates wide open at dusk, one old man sweeping the steps, an entire army halted in the distance")]
def go(j):
    n,d=j; out=f'{D}/{n}.png'
    if os.path.exists(out): return n,'exists'
    own=n[0] in 'gwi'
    pr="Use your built-in image generation tool to generate exactly ONE image at the highest quality"+(". " if own else ", using the attached image only as the reference for painting quality, not for its people or its darkness. ")+f"Do not draw it with code.\n{d}\n{'' if own or n[0]=='f' else STYLE}\nThen copy the final image to ./{n}.png in the current directory, verify it exists, and create no other files."
    for _ in range(2):
        try: subprocess.run(['codex','exec','--skip-git-repo-check','-C',D,'-s','workspace-write',*([] if own else ['-i',REF]),'-o',f'{W}/{n}.md','--',pr],stdin=subprocess.DEVNULL,stdout=open(f'{W}/{n}.log','w'),stderr=subprocess.STDOUT,timeout=700)
        except subprocess.TimeoutExpired: pass
        if os.path.exists(out): return n,'ok'
        if 'usage limit' in open(f'{W}/{n}.log').read()[-600:]: return n,'LIMIT'
    return n,'FAILED'
if __name__=='__main__':
    with cf.ThreadPoolExecutor(int(sys.argv[1]) if len(sys.argv)>1 else 9) as ex:
        for r in ex.map(go,S): print(*r,flush=True)

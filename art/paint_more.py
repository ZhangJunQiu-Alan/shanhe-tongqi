"""第二批画作：六十四名新武将、装备图表、战争建筑、物件与章节插画。已有的跳过，可反复运行。用法：paint_more.py [并发数]"""
import subprocess,os,sys,concurrent.futures as cf
from paint_batch_style import STYLE,GRID as G
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); W=f'{R}/build/paint'; os.makedirs(W,exist_ok=True)
H="""h37|Sima Yi, about 60, gaunt, long grey beard, head turned back over his shoulder like a wolf, hooded patient eyes; ash-grey and black Wei robe over dark lamellar; one hand hidden in sleeve
h38|Sun Ce, about 26, broad-shouldered, bright daring grin, short stubble; bronze-red lamellar, tiger-striped sash; spear held in one hand, reins in the other
h39|Pang Tong, about 35, plain homely face, thick brows, flat nose, unkempt beard; coarse dark brown Daoist robe; linked iron rings and a wine gourd at belt; sardonic
h40|Fa Zheng, about 42, sharp thin face, thin moustache, cold grudge in his eyes; dark teal official robe; tapping a map scroll with a brush
h41|Lü Meng, about 40, strong soldier's face with new scholarly calm, trimmed beard; white merchant's cloak thrown over navy armour; holding a book in one hand, sword at hip
h42|Lu Su, about 42, big open generous face, full short beard; warm grey-brown robe; hand extended in offer, a sealed treaty scroll in the other
h43|Zhang He, about 48, alert elegant veteran, thin beard; blue-black lamellar with neat fittings; long spear at rest, reading the ground with lowered eyes
h44|Xiahou Yuan, about 45, windburnt, restless, half-open mouth calling an order; light cavalry armour, dust on cloak; bow in hand leaning forward
h45|Xu Chu, about 40, enormous thick torso and neck, small calm eyes, sparse beard; rough open-collared hemp under heavy iron plates, fully covered; massive broad sabre held low
h46|Deng Ai, about 60, weathered farmer-general, stubborn jaw, frost in beard; felt climbing cloak over iron armour, rope coiled at shoulder; mountain staff
h47|Wei Yan, about 44, dark red face, hard cheekbones, defiant glare; black-red armour; long broad-bladed sabre on the shoulder
h48|Lu Kang, about 40, composed, faintly ill, fine beard; muted sea-green cloak over lamellar; hand on a rampart stone, looking out
h49|Sun Jian, about 36, fierce proud lord, red cloth headscarf, short beard; worn bronze lamellar; ancient straight sword drawn point down
h50|Dong Zhuo, about 52, corpulent, heavy jowls, small greedy eyes, thick beard; rich black and gold fur-collared robe over armour; ringed hand on a sword
h51|Zhang Jue, about 48, burning-eyed healer-prophet, long loose hair, plain yellow headcloth; patched ochre robe; nine-knotted bamboo staff
h52|Hua Tuo, about 70, thin white beard, clear gentle eyes; simple blue-grey hemp robe, medicine satchel; holding a bronze needle to the light
h53|Diaochan, woman about 22, intelligent guarded face; modest layered dark rose and ink Han court robe with high collar, fully covered; holding a closed round fan, looking aside at something off frame
h54|Cai Yan, woman about 32, grave refined poet; layered deep blue Han robe with a steppe wool shawl, fully covered; resting hands on a seven-string qin
h55|Yu Jin, about 48, severe disciplinarian, deep frown lines, grey-streaked beard; plain correct iron lamellar; holding a command baton
h56|Yue Jin, about 38, short, wiry, scarred cheek, eager; battered light armour; scaling-ladder hook and short sabre
h57|Xun You, about 46, mild unremarkable face hiding depth; grey-green scholar robe; arranging small wooden counters on a board
h58|Cheng Yu, about 60, very tall and lean, magnificent long beard, ruthless calm; dark brown robe; sword worn over scholar dress
h59|Pang De, about 40, frontier warrior, white headband, grim resolve; pale steel armour, white horse tail plume; long glaive
h60|Huang Yueying, woman about 27, tanned intelligent face, light brown hair loosely tied; practical ochre work robe with rolled canvas apron, fully covered; holding a wooden gear mechanism and a small mallet
h61|Yan Yan, about 66, white-haired, unbending neck, thick brows; old bronze armour, bare-headed; heavy sabre planted before him
h62|Wang Ping, about 42, plain Banxun frontier face, short beard, few words; mountain infantry armour, leaf-woven cloak; short spear and round shield
h63|Meng Huo, about 40, powerful southern chief, thick curly beard, bronze ear rings; rhinoceros-hide armour, tooth necklace, woven textile cloak; big bronze-headed axe; good-humoured stubbornness
h64|Lady Zhurong, woman about 34, southern warrior queen, strong tanned face, plaited dark hair with bronze pins; layered red-brown woven tunic and hide armour, fully covered; throwing knives at belt, long spear
h65|Zhou Tai, about 40, face and neck covered with old scars, quiet loyal stare; dark navy armour; plain sabre, shield edge notched
h66|Huang Gai, about 58, grizzled river officer, leathery skin, grey beard; brown armour, wet cloak; holding an iron whip-mace and an unlit torch
h67|Cheng Pu, about 60, senior veteran, dignified long grey beard; deep red-brown armour; iron-ridged snake spear
h68|Yan Liang, about 38, big handsome confident northern champion, full beard; gold-brown heavy armour; long sabre raised to the shoulder
h69|Gao Shun, about 40, austere, clean, sober, clipped beard; dark matte heavy lamellar immaculate; tower shield and straight spear
h70|Gongsun Zan, about 42, handsome commanding border lord, sharp moustache; white cloak and silver-grey cavalry armour; double-ended lance
h71|Chen Gong, about 44, upright bitter strategist, thin beard, unblinking; dark maroon robe slightly torn; hands clasped behind him
h72|Yuan Shao, about 48, noble imposing features, immaculate long beard; sumptuous yellow-ochre and black lord's robe over gilt armour; irresolute eyes
h73|Genghis Khan, about 50, broad Mongol steppe face, light eyes, grey-red braided hair and thin beard; dark felt and fur-trimmed deel over leather lamellar; composite bow; vast calm authority
h74|Tokugawa Ieyasu, about 58, round heavy patient face, topknot; dark blue-black Japanese armour with fern-shaped crest worn low, surcoat; closed war fan
h75|Takeda Shingen, about 50, thick neck, fierce moustache, red-brown lacquer armour, white yak hair on helmet; seated on a camp stool holding an iron signalling fan
h76|Uesugi Kenshin, about 44, austere warrior-monk, white silk cowl over the head; dark blue-green Japanese armour; long uchigatana held vertically
h77|Toyotomi Hideyoshi, about 48, small wiry monkey-like lively face, thin beard; gold-brown surcoat over simple armour; bright calculating smile, hand open
h78|Sanada Yukimura, about 47, lean, calm before a last fight; full matte red Japanese armour, deer-antler helmet; cross-bladed jumonji spear
h79|Tomoe Gozen, woman about 28, late Heian warrior, long black hair tied back, white headband; heavy o-yoroi armour laced in dark red, fully covered; long naginata
h80|Cyrus the Great, about 45, noble Achaemenid Persian, full curled dark beard, felt tiara; long pleated robe in deep blue and saffron, scale armour beneath; hand open in clemency, spear in other
h81|Cleopatra VII, woman about 32, Ptolemaic Greek features, strong nose, hair in melon coiffure with royal diadem; dark blue Hellenistic mantle and tunic, fully covered; papyrus letter in hand; quick wit
h82|Ramesses II, about 35, New Kingdom pharaoh, aquiline nose, blue khepresh war crown; bronze scale armour over white linen, fully covered; khopesh sword and reins
h83|Scipio Africanus, about 34, clean-shaven young Roman commander, calm steady eyes; bronze muscled cuirass, dark crimson cloak; gladius Hispaniensis at hip, helmet under arm
h84|Spartacus, about 34, Thracian, shaggy brown hair, broken-nosed, chain scars on wrists; captured Roman mail over rough tunic; curved sica and dented shield
h85|Boudica, woman about 40, tall Iceni queen, long tawny-red hair, harsh grief-stricken face; checked wool cloak, twisted bronze torc, leather armour, fully covered; spear
h86|Vercingetorix, about 30, Gallic chief, long fair moustache and swept hair; bronze-studded mail, checked cloak; long Celtic sword, oval shield
h87|Charlemagne, about 55, tall, round-headed, long moustache, grey hair; Frankish mail, dark blue cloak pinned at shoulder, plain gold circlet; broad sword
h88|Richard the Lionheart, about 38, red-gold beard, sun-cracked skin; 12th-century mail with plain dark-red surcoat without symbols, open helmet; heavy sword and danish axe
h89|El Cid, about 48, long braided beard tied with cord, scarred Castilian; 11th-century mail and ochre cloak; one gauntlet on a white horse's neck; sword at hip
h90|Frederick the Great, about 55, thin, hunched, large pale blue eyes, worn dark blue Prussian coat with snuff stains, tricorne; walking stick; exhausted irony
h91|Alexander Suvorov, about 65, tiny, wiry, wild white tuft of hair; plain white shirt sleeves under open dark green Russian coat; raised finger, mocking lively eyes; Alpine grey light
h92|Horatio Nelson, about 46, slight, empty right sleeve pinned across the chest, clouded right eye; dark blue naval coat with dull braid, bicorne; short telescope in left hand
h93|Duke of Wellington, about 45, high hooked nose, cold composed face; plain dark blue frock coat and cape, low bicorne; pocket watch open in hand, rain
h94|Gustavus Adolphus, about 37, big, blond-red pointed beard, heavy; buff leather coat, broad linen collar, dark sash; rapier in hand
h95|Attila the Hun, about 45, short, broad chest, flat nose, thin grey beard, deep-set eyes; plain dark hide and fur, undecorated; composite bow and long sword; still menace
h96|Timur, about 60, tall, lame, broad forehead, long reddish-grey beard; Central Asian mirror armour, dark green robe, conical helmet with mail; leaning on a sheathed sabre; chess piece in hand
h97|Tran Hung Dao, about 58, Vietnamese Tran-dynasty prince-general, long grey beard, calm fatherly severity; dark brocade robe over lamellar; iron-tipped wooden stake beside him, river mist
h98|Zenobia, woman about 33, Palmyrene queen, dark eyes, braided hair under a bronze helmet; draped deep violet robe, scale cuirass, fully covered; javelin; proud
h99|Eulji Mundeok, about 50, Goguryeo general, long thin moustache; Goguryeo lamellar with high collar, feathered cap; writing brush and bow; ironic politeness
h100|Queen Nzinga of Ndongo, woman about 45, Mbundu ruler, dignified strong face, beaded coronet, layered rich woven cloth and shoulder wrap, fully covered; hand on a battle axe; unyielding diplomat's gaze
npc_t|a fictional young Han-dynasty town clerk, about 26, thin honest face, ink on fingers, patched grey-brown robe; hugging a stack of bamboo ledgers; earnest, a little rumpled
npc_s|a fictional old river ferryman, about 66, sun-browned, white stubble, broad straw hat pushed back, coarse hemp jacket; both hands on a long boat pole; wry smile
npc_y|a fictional young woman scout, about 22, short windblown dark hair, freckled weathered face, practical brown leather and felt travelling clothes, fully covered; short bow on back, squinting into distance
npc_h|a fictional veteran captain of a fallen dynasty, about 52, deep-lined square face, grey at the temples, old repaired iron lamellar with a faded crimson scarf; hand resting on a plain sabre; quiet dignity
npc_k|a fictional ancient keeper of records, about 80, very thin, long white hair, ink-stained hands, plain black robe; seated behind an enormous open ledger with one lamp; sorrowful, exact"""
P="Portrait 2:3 image, one single character, three-quarter length, face large and clear in the upper third with a little headroom, simple dark background. Character: "
C="Portrait 2:3 (tall phone background) painted narrative scene, strong single focal event in the upper half, lower 40% falls into calm dark tone so text can sit over it, tiny or distant anonymous figures only, no recognisable face. "
D=f'{R}/art/scenes'; I=f'{D}/icons.png'; M=f'{D}/mapobj.png'; B=f'{D}/campaign.png'
S=[
('gear_a',I,G+"plain bluish-grey horse with simple bridle, side view; small sturdy pack horse with panniers; golden-yellow lean horse; draught horse with leather barding; black northern warhorse; single-humped camel with saddle; pure white racing horse; armoured war elephant with tower; carved wooden tally stick; turtle shell with burn cracks; cast iron army tag on cord; small bronze water clock; bronze belt plaque inlaid with gold; miniature bronze armillary sphere; broken halberd head mounted on a baton; square jade cong tube"),
('gear_b',I,G+"huge crescent halberd with beast-mask socket; dark red beast-face iron cuirass; fierce red-brown stallion with crimson tack; heavy gold arm ring; crane feather fan with carved handle; white feather-trimmed scholar's cloak; wooden ox-shaped transport cart; seven-flame bronze lamp; crossbow with fire arrows and oil pot; short riverman's armour of lacquered hide with rope belt; model of an ancient covered warship; bronze wind vane shaped as a bird; tower shield with iron boss; full heavy black lamellar suit; fully barded cavalry horse; big leather war drum with sticks"),
('gear_c',I,G+"curved Iberian falcata sword; wolf-fur mantle over mail; war elephant wrapped in blankets with snow; coiled bronze battle horn; Roman gladius in scabbard; Roman bronze muscled cuirass; four-wheeled Roman supply wagon; bronze eagle standard finial on short pole; Mongol composite bow with quiver; layered hide steppe armour; shaggy steppe horse with iron stirrups; horsehair spirit banner with trident; roll of bronze acupuncture needles; plain hemp physician's robe folded; donkey loaded with herb baskets; opened old medical scroll with herb sprig"),
('mapwar',M,G+"small timber palisade fort with gate; larger stone and rammed-earth fortress with corner towers; military siege camp of tents behind sharpened stakes; supply depot with grain stacks and wagons; tall earthen beacon tower unlit; the same beacon tower with fire and smoke; row of crossed wooden barricades; raised wooden platform with a great war drum; tall flag tower with crimson banner; burnt ruined fort; ox-drawn supply convoy; bandit hideout with rough huts and skull pole; merchants' caravan camp with camels; small mountain shrine; broken ancient stone ruins with columns; timber watchtower"),
('icons2',I,G+"lump of dark meteoric iron with metallic flecks; grey whetstone with water drops; round bronze merit medal with ribbon; rolled siege-engine blueprint; sealed crimson war declaration scroll; pair of bronze treaty tallies fitted together; stack of old story bamboo books; carved ivory trial token; old silver season coin; black iron key; folded campaign map; small locked bronze box; hourglass of wood and glass; bundle of signal arrows; jade ring; cup of wine in bronze vessel"),
]
for n,t in enumerate("""refugees and carts leaving a burning river ferry at night, one lit gate waiting for them
a northern mountain pass in snow with watch fires and a silent hidden army among pines
a rain-soaked besieged city seen from its own wall, ladders and torches far below
warships crossing a black river by moonlight with muffled oars
wild geese over a frontier fortress at dusk, a long column of cavalry leaving
a huge fleet aflame on a wide river, red wind bending sails, seen from a cliff
two armies facing across a fortified river line, a granary burning far behind the enemy camp
a narrow plank road along a cliff in fog, soldiers in single file above clouds
elephants and infantry crossing a high alpine snow pass, one path along an abyss
three hundred shields closing a coastal pass between cliff and sea at sunrise
a vast plain with an encircled Roman style army seen from high above, dust closing the ring
an imperial capital at dawn after the last battle, gates open, banners lowered, a single rider entering""".splitlines()):
    S.append((f'story{n+1}',B,C+t))
J=sorted([('heroes',*l.split('|')) for l in H.splitlines()],key=lambda j:j[1][:3]!='npc')
J=[('scenes',n,ref,d) for n,ref,d in S]+[('heroes',n,f'{R}/art/style-test/1-写实厚涂.png',P+d+'. Correct anatomy, five-fingered hands, historically grounded costume of that person\'s own culture') for _,n,d in J]
# 招贤海报：神话五人为水墨，天命八人为油画大场面。以既有立绘定相貌
INK='''STYLE: masterful Chinese ink-wash painting (shuimo, xieyi) on plain warm off-white xuan paper: black ink only in five tones, wet pooled washes, dry flying-white brush strokes, splashed ink, large deliberate areas of empty paper; one single restrained accent of cinnabar red. Real brush and paper texture. Not anime, not digital airbrush, no outlines of uniform width. No text, letters, seals, signature, frame or watermark. Keep the person's face, age, beard, costume silhouette and weapon from the attached painting, but a completely new full-figure composition. Do not imitate any existing game's or film's design.'''
INKS='''h1|Cao Cao on horseback on a bare cliff, seen from slightly below, spear laid across the saddle, cloak torn sideways by wind into long dry brush strokes, a whole army as splashed ink dots far below
h4|Guan Yu mid-stride swinging the long crescent glaive in one enormous sweeping arc that is itself a single brush stroke across the page, long beard flying, green-robe rendered only in ink, a small red accent in the face
h7|Zhuge Liang standing small and still with feather fan raised on a high altar, an immense vortex of wind and ink clouds turning around him, robe streaming
h14|Lü Bu on a leaping red-accented horse, great halberd thrust toward the viewer, long pheasant plumes whipping, ink exploding outward behind him
h26|Alexander the Great charging on a rearing black horse, xyston lance levelled, short cloak and helmet crest breaking into splashed ink, Macedonian spears as thin dry strokes behind'''
FATES='''h6|Zhao Yun on a white horse bursting out of a wall of enemy spears at dusk, silver spear in full thrust, a bundled infant tied under his chest armour, dust and torn banners
h28|Napoleon Bonaparte on a grey horse on a snow ridge above a smoking battlefield at sunrise, pointing forward, greatcoat blowing, columns of infantry far below
h8|Zhou Yu on the prow of a warship, sword drawn, turning back over his shoulder, an entire fleet burning across the river behind him
h25|Oda Nobunaga standing before a burning temple hall at night, black Japanese armour and western cloak, sword lowered, embers and smoke, matchlock gunners as silhouettes
h37|Sima Yi emerging from heavy fog in an empty city gate, turning his head like a wolf, hooded cloak, a long line of dim black riders behind him
h27|Julius Caesar wading his horse across a dark river at dawn at the head of legion standards, crimson cloak trailing in water, resolute
h73|Genghis Khan on a steppe horse at the crest of a hill, bow in hand, ten thousand riders and dust filling the plain behind under a huge storm sky
h30|Hannibal on the edge of an alpine snow pass, one eye scarred, one arm pointing down to Italy, war elephants struggling through blowing snow behind him'''
POSTER="Portrait 2:3 full-bleed cinematic key-art poster, one hero in extreme dynamic pose with strong foreshortening, large, face clear in the upper half, hands and weapon anatomically correct; lower quarter falls into dark simple tone. Scene: "
def ref(n): f=f'{R}/art/heroes/{n}.png'; return f if os.path.exists(f) else f'{R}/art/style-test/1-写实厚涂.png'
def posters():
    for l in INKS.splitlines(): n,d=l.split('|'); yield 'posters',n,ref(n),'Portrait 2:3 image. '+d+'. '+INK
    for l in FATES.splitlines(): n,d=l.split('|'); yield 'posters',n,ref(n),POSTER+d+'. Keep the face, age, beard and costume identity of the attached painting'
J=list(posters())+J
def go(j):
    d,n,ref,desc=j; out=f'{R}/art/{d}/{n}.png'
    if os.path.exists(out): return n,'exists'
    style='' if INK in desc else STYLE; key=f'{d}_{n}' if d=='posters' else n
    pr=f"Use your built-in image generation tool to generate exactly ONE image at the highest quality, {"using the attached painting only as the reference for the person" if style=="" else "using the attached image only as the reference for painting style, palette and light"}{" and the person" if d=="posters" and style else ""}. Do not draw it with code.\n{desc}.\n{style}\nThen copy the final image to ./{n}.png in the current directory, verify it exists, and create no other files."
    for t in range(2):
        try: subprocess.run(['codex','exec','-m','gpt-6.2-sol','-c','model_reasoning_effort="medium"','--skip-git-repo-check','-C',f'{R}/art/{d}','-s','workspace-write','-i',ref,'-o',f'{W}/{key}.md','--',pr],stdin=subprocess.DEVNULL,stdout=open(f'{W}/{key}.log','w'),stderr=subprocess.STDOUT,timeout=700)
        except subprocess.TimeoutExpired: pass
        if os.path.exists(out): return n,'ok'
        if 'usage limit' in open(f'{W}/{key}.log').read()[-600:]: return n,'LIMIT'
    return n,'FAILED'
with cf.ThreadPoolExecutor(int(sys.argv[1]) if len(sys.argv)>1 else 11) as ex:
    for r in ex.map(go,J): print(*r,flush=True)

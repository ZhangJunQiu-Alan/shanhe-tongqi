// 战役：十二章九十六关。@ 起头是关名；其后每行“说话人|中文|英文”，行首 > 表示战后。
// 说话人：n 旁白，t 陶生（书吏），s 沈九（老艄公），y 阿鸢（斥候），h 霍宁（旧将），b 本关首位守将
import {pair,t} from './lang.ts'
export const cast={t:pair('陶生=Tao Sheng'),s:pair('沈九=Old Shen'),y:pair('阿鸢=Yuan'),h:pair('霍宁=Huo Ning')}
const chapters=`# 渡口初烽=Fire at the Ferry|战火烧到渡口，难民堵在江边。城中只剩一名书吏、一条破船，和半枚刻字的铜契。=War has reached the ferry and refugees crowd the bank. What is left to you: one clerk, one leaking boat, and half a bronze tally with words cut into it.
@查探前哨=The Outpost
n|天没亮，渡口就烧了起来。陶生抱着账册跑上城头，鞋丢了一只。|The ferry was burning before dawn. Tao Sheng ran up the wall hugging his ledgers, one shoe missing.
t|大人，对岸有人扎营，不像路过的。灶挖了四十口。|My lord, someone has made camp across the water. They are not passing through. I counted forty cooking pits.
s|船还能浮。去看看，总比坐着猜强。|The boat still floats. Better to look than to sit and guess.
>t|前哨空了。他们留下半枚铜契，和咱们城里供着的那半枚，断口对得上。|The outpost is empty. They left half a bronze tally. The break matches the half we keep in our own shrine.
@护送辎重=The Supply Train
t|铜契上刻着一个名字，刻痕是新的，铜却锈了几百年。|There is a name on the tally. The cut is fresh, yet the bronze has been rusting for centuries.
s|老辈人讲，立过大誓的人，名字会留在山河里。有人念，便有人应。|The old folk say that those who swore great oaths left their names in the land itself. Call them, and they answer.
n|城外传来车轴声。粮队到了，追兵也到了。|Axles creaked outside the gate. The grain had come, and so had the men chasing it.
>s|粮进仓了。那个替我们挡箭的，说他叫曹仁。|The grain is in. The man who stopped the arrows for us says his name is Cao Ren.
@抢占高坡=The High Slope
y|别射！自己人。我从北边一路跟着他们下来的。|Hold your arrows! I am a friend. I have trailed them all the way from the north.
y|他们要的不是渡口，是铜契。坡上那队人在等信号。|They do not want the ferry. They want the tally. The party on the slope is waiting for a signal.
>y|我叫阿鸢，做斥候的。你们管饭的话，我就留下。|I am Yuan, a scout. Feed me and I will stay.
@清剿游骑=Stray Horsemen
t|城里多了三百张嘴，都是从江边接回来的。|We have three hundred more mouths in the city, all brought in from the riverbank.
y|游骑专挑落单的人下手。今晚我放火堆，你们别睡。|The raiders pick off stragglers. I will light the fires tonight. The rest of you, stay awake.
>n|马蹄声远了。有个孩子问陶生，明天还会不会来。陶生说，来了也不怕。|The hoofbeats faded. A child asked Tao Sheng whether they would be back tomorrow. Let them come, he said.
@截断粮道=Cut the Line
y|他们的粮走江边，三天一趟，押队的爱喝酒。|Their grain comes along the river every third day. The escort likes its wine.
s|江边我熟。芦苇荡里能藏二十条船，藏一百个人。|I know that stretch. The reeds will hide twenty boats and a hundred men.
>t|缴了七十石。账上写的是“借”，大人看行不行？|Seventy measures taken. I have entered it as a loan. Is that acceptable, my lord?
@解救友军=A Friend in the Ring
n|北岸有一面破旗，三天三夜没有倒。旗下只剩四十来人。|On the north bank a torn flag had stood for three days and nights. Some forty men were left beneath it.
h|城里来的？告诉你们大人，不必救我，替我把这些弟兄带走。|From the city? Tell your lord not to bother with me. Just take these men home.
>h|霍宁，前朝都尉。朝廷没了，人还在。|Huo Ning, once a captain of the old dynasty. The court is gone. I am not.
@夹击中军=Between Two Fires
h|他们前营精，后营乱。我正面敲鼓，你从水上来。|Their front camp is good, their rear is a mess. I will beat the drum in front. You come by water.
s|今夜没有月亮，正合适。|No moon tonight. Perfect.
>y|中军帐里有张图，把咱们这一带的城都画上了，每座旁边点一个红点。|There was a map in the command tent. Every city in these parts is on it, and beside each one a red dot.
@拔除主寨=The Main Camp
b|半枚铜契，换你满城性命。这价钱还算公道。|Half a tally for the lives of your whole city. I call that a fair price.
t|城里人问过了。他们说，不换。|We asked the city. They say no.
b|风向变了。那就烧给你看。|The wind has turned. Watch it burn, then.
>b|……我也是应誓而来的人，只是念我名字的，是另一边。告诉你们大人，两半铜契合拢之前，别信任何人的好话。|...I too came because an oath was called. Only it was the other side who spoke my name. Tell your lord: until the halves are joined, trust no one's kind words.
# 北麓疑兵=Shadows on the North Slope|铜契的另一半在北方。山里有人点火，却没有人影。=The other half of the tally is in the north. There are fires in the hills, but nobody beside them.
@雪线火光=Lights Above the Snow
y|山腰十七处火，走近了，每处只有一口锅、一件挂着的袍子。|Seventeen fires on the slope. I got close. Each has one pot and one coat on a pole.
h|疑兵。真人不在火边，在火照不到的地方。|Decoys. The real men are where the light does not reach.
>y|找到了。他们趴在雪里等了两天，冻得拉不开弓。|Found them. They have lain in the snow for two days, too cold to draw a bow.
@猎户小道=The Hunters' Path
t|山里的猎户说，要过路得先帮他们一件事。|The hunters say that if we want to pass, there is something we must do for them first.
y|山那头的兵抢了他们过冬的皮子。|The soldiers beyond the ridge took their winter furs.
>n|猎户不说谢，只在路口的树上削了一刀。此后每个岔口，都有一道新刻的刀痕。|The hunters gave no thanks. They cut a notch in the tree at the turn, and after that there was a fresh notch at every fork.
@枯井军书=Letters in the Dry Well
t|井里捞出一箱军书，写信的人每封都落同一个款：天下。|We pulled a chest of dispatches from the well. Every one is signed the same way: The Realm.
h|口气不小。从前敢这样落款的，只有一个人。|Bold. I know of only one man who would have signed like that.
>t|信里说，铜契共九枚，散在九州。集齐的人，可以改写一个誓言。|The letters say there are nine tallies, one for each province. Whoever gathers them may rewrite one oath.
@断崖吊桥=The Hanging Bridge
s|这桥我不敢走。我宁可游过去。|I will not set foot on that bridge. I would rather swim.
y|下面没有水，九叔。|There is no water down there, Uncle Shen.
>s|过来了，过来了。谁也别提回去走哪条路。|I am across, I am across. No one is to mention how we get back.
@伏虎坪=Tiger Flat
h|对面排得很紧，盾靠着盾。这种阵不能硬撞。|They are packed tight, shield on shield. You do not run into that head on.
y|那就让他们自己走开。猎户借了我一群羊。|Then we make them move. The hunters have lent me a flock of sheep.
>h|打了二十年仗，头一回靠羊赢的。这事别往外传。|Twenty years of war, and the first battle I ever won with sheep. This does not leave the valley.
@寒营夜话=Cold Camp
n|两军只隔一条冻住的溪。对面有人唱家乡的曲子，这边有人跟着哼。|A frozen stream was all that lay between the armies. Someone over there sang a song from home, and on this side someone hummed along.
h|让他们唱完。天亮再打。|Let them finish. We fight at dawn.
>t|俘虏里有个唱歌的。他说，念他们名字的人，自己从没露过面。|The singer was among the prisoners. He says that the one who called their names has never shown his face.
@鹰嘴隘=Eagle's Beak
y|隘口有人把守，旗上没有字，是空白的。|The pass is held. There is nothing written on their flag. It is blank.
t|应了誓，却不知道为谁打仗的人，才举白旗。|Men who answered an oath without knowing whom they serve. That is who carries a blank flag.
>y|他们自己把旗放下了，问咱们这边缺不缺人。|They lowered it themselves. They want to know if we could use a few more hands.
@碣石问鼎=Before the Stone Tablet
b|你走这么远，是为了半块破铜？|You have come all this way for half a piece of old bronze?
h|为了让它不落在你手里。|To keep it out of yours.
b|好。能说出这句话的人不多。能赢了我再说的，更少。|Good. Few men can say that. Fewer can beat me and say it again.
>b|拿去。契上写的是“宁我负人”。后面还有半句，他们从来不写。|Take it. The tally reads: Better I wrong the world. There was a second half to that sentence. They never write it down.
# 危城听雨=Rain on the Wall|梅雨下了四十天，护城河漫过吊桥。城外的军队带来一种没人见过的兵器。=Forty days of rain, and the moat is over the drawbridge. The army outside has brought a weapon nobody here has seen before.
@雨中鼓声=Drums in the Rain
s|河比城高了。我撑了一辈子船，没想过往屋顶上撑。|The river is higher than the town. I have poled boats all my life. Never thought I would pole one over a roof.
h|敌人也泡在水里。谁先找到干柴，谁赢。|The enemy is standing in water too. Whoever finds dry wood first will win.
>s|柴在庙里。菩萨身后藏着两百捆，也不知是谁放的。|The wood was in the temple. Two hundred bundles behind the statue. No idea who put them there.
@水门抢修=Mending the Water Gate
t|水门裂了，城里木匠不够。|The water gate has split and we are short of carpenters.
y|城外有。敌营里我数了，二十一个。|There are some outside. I counted twenty-one in the enemy camp.
>t|请来了十九个。有一个听说管饭，自己又带来两个。|We persuaded nineteen. One of them heard there was food and fetched two more.
@雷声不对=The Wrong Thunder
n|晴了半个时辰，雷却响了。雷声落处，城楼缺了一角。|The sky cleared for half an hour, and still it thundered. Where the thunder fell, a corner of the gate tower was gone.
h|不是雷。是铁管子里喷出来的火。|That is not thunder. That is fire out of an iron tube.
>y|捡回来一根。沉得很，火绳要一直护着，淋湿了就是根棍子。|I brought one back. Heavy thing. The cord must be kept dry. Wet, it is only a club.
@药铺之争=The Apothecary
t|城里闹起热病，药在城外镇上，镇子在他们手里。|There is fever in the city. The medicine is in the town outside, and they hold the town.
h|药我去取，不带旗。|I will get it. No banners.
>n|守镇的军官看了药方，放他们搬。他说自己营里也有人病着，让陶生多抄一份。|The officer holding the town read the prescription and let them load. His own camp was sick too, he said, and asked Tao Sheng to copy it out twice.
@木栅长列=The Long Fence
y|他们立了三道木栅，铁管子藏在后头，轮着放。|They have set up three lines of fence. The tubes are behind it, firing by turns.
h|轮着放就有空当。数他们的鼓，三下一停。|If they take turns there is a gap. Count their drum. Three beats and a rest.
>h|第四下，冲。就这么简单，也就这么难。|Charge on the fourth. It is that simple, and that hard.
@檐下来客=A Guest Under the Eaves
n|一个披红斗篷的人独自来避雨，坐下就问，你们为什么还不逃。|A man in a red cape came in alone out of the rain, sat down and asked why they had not run away.
t|逃过。逃到这里，就不想再逃了。|We did run. We ran as far as here, and then we did not want to any more.
>n|那人留下一把伞。伞柄上刻着一朵花，是对面主将的家纹。|He left his umbrella behind. A flower was carved on the handle: the crest of the enemy commander.
@开渠泄水=Open the Sluices
s|水堵不住，就给它指条路。往低处走，低处正好是他们大营。|You cannot stop water. You can show it where to go. Downhill, and downhill happens to be their camp.
h|九叔，你应该早点投军。|You should have joined the army years ago, Uncle Shen.
>s|我投过。他们嫌我话多。|I did. They said I talked too much.
@雨霁=After the Rain
b|人生五十年，如梦亦如幻。你们守了四十天，值吗？|A man has fifty years, and they pass like a dream. You held this wall for forty days. Was it worth it?
t|城里添了六个孩子。值的。|Six children were born here in that time. Yes.
b|答得好。那就看这一场雨，替谁洗地。|Well said. Let us see whose ground this rain washes clean.
>b|铜契归你。念我名字的人说，要一个没有旧规矩的天下。我听了很动心。你最好也听听，再决定信不信。|The tally is yours. The one who called me promised a world without old rules. I was tempted. Hear him out yourself before you decide not to believe it.
# 江心夜渡=Night Crossing|第三枚铜契沉在江心。月亮升起前，两岸都有人下水。=The third tally lies in the middle of the river. Before moonrise, men on both banks are already in the water.
@裹桨=Muffled Oars
s|桨用布裹三层，咳嗽的留在岸上。|Three layers of cloth on every oar. Anyone with a cough stays ashore.
y|我有点想咳。|I think I may be about to cough.
>s|过了第一道哨。你憋得脸都紫了，回去给你加个蛋。|We are past the first picket. You have gone purple. There is an extra egg in it for you.
@芦洲=Reed Island
n|芦洲上住着几十户打鱼人，两边的兵来，他们都说没看见。|A few dozen fishing families live on Reed Island. Whichever army asks, they have seen nothing.
t|这次也别为难他们。|We will not press them either.
>n|临走，船底多了一筐鱼，鱼肚里塞着一张水道图。|When they cast off there was a basket of fish in the boat. Inside one of the fish was a chart of the channels.
@锁江铁链=Chains Across the River
s|水面下三尺有铁链，图上标着。得有人下去烧断它。|There are chains three feet down. The chart shows them. Someone must go under and burn through.
h|用火炬，灌麻油，架在筏子上。史书里有人这么干过。|Torches soaked in sesame oil, mounted on rafts. Someone in the histories did it that way.
>t|断了。我去查过，那本史书还没写到呢。|They have parted. I looked it up. That history has not been written yet.
@八阵石=The Eight Stones
y|江滩上有石头堆，我进去绕了半个时辰，回到了原地。|There are heaps of stones on the shoals. I walked in, went round for half an hour and came out where I started.
h|跟着水鸟走。它们不认阵。|Follow the waterbirds. They do not believe in formations.
>y|石头堆中间有张草席、一壶凉了的茶，摆了两个杯子。他知道我们会来。|In the middle there was a mat and a pot of cold tea, with two cups. He knew we were coming.
@借箭=Borrowed Arrows
t|箭库只剩九百支。|We are down to nine hundred arrows.
s|草人扎好了。雾也备好了，这个不归我管，老天爷给的。|The straw men are ready. So is the fog, though that part was none of my doing.
>t|数了一夜，四万一千三百支。草人掉了个脑袋，我记作阵亡。|I counted all night. Forty-one thousand three hundred. One straw man lost his head. I have entered him as killed in action.
@双城灯火=Two Cities, One Light
n|两岸的城隔江相望，从前是一家。逢年过节，对着放河灯。|The two cities face each other across the water. They were one family once, and floated lanterns to each other on feast days.
h|打完这仗，还让他们放。|When this is over, they should do it again.
>n|那夜有人先放了一盏。不多久，对岸也亮起一点。|That night someone set one lantern on the water. Before long a light answered from the far side.
@江心沙=The Sandbar
y|铜契就在沙洲底下，退潮能露半个时辰。对面也算准了时辰。|The tally is under the sandbar. It shows for half an hour at low water. They have done the same sum.
s|半个时辰，够挖一个坑，也够埋一个人。|Half an hour. Long enough to dig a hole, long enough to fill one.
>s|挖到了！下头还压着一块船板，是我爹那条船的。……没事，风大。|Got it! And there is a plank underneath. From my father's boat... I am fine. It is the wind.
@草庐问答=Questions at the Hut
b|诸位走到这里，比我算的早了两天。|You are here two days sooner than I reckoned.
t|先生既然能算，何必还打？|If you can reckon it all, sir, why fight?
b|有些事算得出，也要有人去做。请。|Some things can be foreseen, and must still be done. If you please.
>b|铜契九枚，原本是一只鼎。鼎上刻的，不是谁得天下，是谁也不许独占天下。有人想把后半句磨掉。|The nine tallies were once a single cauldron. The words on it did not say who should have the realm. They said that no one should have it alone. Someone wishes to grind that part away.
# 雁塞长歌=Song of Wild Goose Pass|北雁南飞，边塞空虚。念名字的人终于派来使者，请你去谈一谈。=The geese are flying south and the frontier lies bare. At last the one who calls the names has sent an envoy, and asks you to talk.
@塞上来使=The Envoy
n|使者带来一张空白文书，请你自己填。要城，要兵，要官，都行。|The envoy brought a blank charter and asked you to fill it in yourself. Cities, soldiers, titles. Anything.
t|大人在纸上写了一个字：粮。|My lord wrote one word on it: grain.
>t|他真给了三百车。车底下藏着刀手。粮我收了，刀手送回去了。|He did send three hundred carts. There were swordsmen hidden beneath. I kept the grain and returned the swordsmen.
@烽台旧识=Old Friends at the Beacon
h|这座烽台我守过六年。墙上还有我刻的正字。|I held this beacon for six years. My tally marks are still on the wall.
y|刻了多少天？|How many days?
h|两千一百九十。后来换防的人没来。|Two thousand one hundred and ninety. The relief never came.
>h|墙上多了一行字：对不住，路上耽搁了。……是他们。他们来过。|There is a new line on the wall: Sorry. We were held up on the road... It was them. They did come.
@草海=The Sea of Grass
y|草比马高。风一停，就知道哪里有人。|The grass is taller than a horse. When the wind drops you can tell where the men are.
h|那就等风停。|Then we wait for the wind to drop.
>y|他们也在等。两边等了一整天，最后是一只兔子先跑的。|They were waiting too. We all waited a whole day. In the end it was a rabbit that ran first.
@盐井=The Salt Wells
t|边民没有盐，牛羊都瘦。盐井让一队炮手占了。|The border folk have no salt and their herds are wasting. A battery of gunners holds the wells.
h|炮打得远，近了就没用。夜里走。|Guns reach far and are useless up close. We go at night.
>t|盐按人头分，对面俘虏也有份。阿鸢说我记账的样子像个好人。|Salt is shared by the head, prisoners included. Yuan says that when I do accounts I look like a good man.
@断后=Rearguard
n|百姓要南迁，走得慢。得有人在关外多留三天。|The villagers are moving south, and slowly. Someone must stay outside the wall for three more days.
h|我来。这次换防的人会准时。|I will do it. This time the relief will be punctual.
>h|第三天日落，你们的旗出现在坡上。一个时辰都没差。|Sunset on the third day, and your flag on the ridge. Not an hour late.
@冻河炮阵=Guns on the Ice
y|他们把炮拖到冰上了。|They have dragged their guns onto the ice.
s|三月的冰，我都不敢站。|March ice. I would not stand on it myself.
>s|听见没？那声响。河开了。|Hear that sound? The river is opening.
@信使=The Courier
t|截到一封信，是写给我们的。信上说，后日午时，我将从左边进攻。|We intercepted a letter. It is addressed to us. It says: the day after tomorrow at noon I shall attack on your left.
h|他要我们疑心右边。那么，就是左边。|He wants us to suspect the right. So it is the left.
>h|是中间。……算了，赢了就行。|It was the centre... Never mind. We won.
@高地=The Heights
b|诸位占了高地，视野很好。请告诉我，你们看见了什么？|You hold the high ground, and a fine view. Tell me, what do you see?
y|你的右翼很薄。|Your right wing is thin.
b|正是。请来攻它。|Quite so. Do come and attack it.
>b|没有上当。那么我们可以谈谈了。请我来的那位，自称“守鼎人”。他说战乱因誓言太多而起，只留一个就够了。|You did not take the bait. Then we can talk. The one who invited me calls himself the Keeper. He says there is war because there are too many oaths, and that one would be enough.
# 赤流焚舟=The Burning River|守鼎人的船队塞满大江。东南风一年只刮几天。=The Keeper's fleet fills the great river. The south-east wind blows only a few days in the year.
@望楼=The Lookout
y|船头接着船尾，从这岸能走到那岸。|Bow to stern, bow to stern. You could walk across.
s|连成一片才稳，北方人不晕船。连成一片也才好烧。|Lashed together they ride steady, and northerners do not get sick. Lashed together they also burn.
>y|望楼拿下了。他们的水军都督在练兵，练得不错，可惜。|The lookout is ours. Their admiral was drilling his men, and drilling them well. A pity.
@苦肉=A Beating for Show
h|得有人去诈降。打我一顿，打真的。|Someone must pretend to desert. Beat me. Make it real.
t|我下不了手。|I cannot do it.
h|想想我上个月弄丢你那本账。|Think of that ledger of yours I lost last month.
>t|那边信了。霍将军说我手劲不小。那本账其实我找着了，没敢告诉他。|They believed it. General Huo says I have a strong arm. I did find the ledger, in fact. I have not dared to tell him.
@连环=Links
n|对岸来了一个相貌平平的先生，献计把船用铁环相扣。守鼎人的人很高兴。|A plain-looking gentleman arrived on the far bank and proposed joining the ships with iron rings. The Keeper's men were delighted.
y|那人走的时候朝咱们这边看了一眼，还笑。|He glanced over at us as he left. He was smiling.
>t|他留了一只酒葫芦，里头是一张船队的布置图。画得真丑，和人一样实在。|He left a wine gourd. Inside is a plan of the fleet. The drawing is ugly, and as honest as he is.
@祭风台=The Altar of the Wind
s|风这事不归人管。不过今晚蚂蚁搬家，水鸟往北飞。|No man commands the wind. But the ants are moving house tonight, and the waterbirds are going north.
t|所以，是会刮？|So it will blow?
s|所以，把旗子拴紧。|So tie your flags down.
>s|来了！东南风！我就说嘛。……其实我心里也没底。|There! South-east! What did I tell you... To be honest, I had no idea.
@小舟十艘=Ten Small Boats
h|十条船，柴草浇油，盖上布。船尾各拖一条小艇，点了火就跳。|Ten boats. Brushwood, oil, canvas over the top. Each tows a skiff. Light it and jump.
n|领头的船上插着降旗。对岸的人纷纷出舱来看。|The lead boat flew a flag of surrender. Across the water men came on deck to watch.
>n|火从江心烧到岸上营寨，把夜照得像傍晚。沈九摘下斗笠，朝江里鞠了一躬。|The fire ran from midstream to the camps ashore and turned the night to evening. Old Shen took off his hat and bowed to the river.
@华容泥=The Mud Road
y|他们往小路撤了，路上全是泥，人踩着草捆走。|They are retreating by the back road. It is all mud. They are walking on bundles of straw.
h|穷寇莫追。不过，前头那个骑白马的，得追。|Never press a beaten foe. Though the one on the white horse, him we chase.
>h|追上了，又放了。他欠我一次，我从前也欠过别人一次。|I caught him and let him go. He owes me one. I owed someone once myself.
@江陵北门=The North Gate of Jiangling
t|北门守将带几十个人就敢冲出来救人，救完一次又回来一次。|The commander at the north gate rode out with a few dozen men to rescue someone. Then he came back out and did it again.
h|这种人，打赢他也不光彩。|There is no glory in beating a man like that.
>t|他开了城门，条件是城里百姓不许动。咱们本来也不动。|He opened the gate on condition that the townsfolk were left alone. We were going to leave them alone anyway.
@赤壁题字=Words on the Cliff
b|又见面了。上回我替他打仗，这回我想看看你配不配这场风。|We meet again. Last time I fought for him. This time I want to see whether you deserve this wind.
t|都督，曲子弹错了一个音。|Admiral, there was a wrong note in that tune.
b|故意的。就想知道有没有人听得出来。|It was deliberate. I wondered whether anyone would notice.
>b|第五枚铜契，压在我琴底下很久了。守鼎人不懂音律，坐在上面听了一夜也没发觉。|The fifth tally has been under my zither for some time. The Keeper has no ear. He sat and listened all night and never noticed.
# 官渡残灯=The Last Lamp at Guandu|两军隔河相持半年，粮快尽了。谋士们吵了三天，灯油也快尽了。=Half a year on opposite banks, and the grain is nearly gone. The advisers have argued for three days, and the lamp oil is nearly gone too.
@白马津=White Horse Ford
y|对面主将坐在伞盖底下，生怕别人看不见他。|Their general sits under a great parasol. He seems afraid someone might not see him.
h|那就去看看他。|Then let us go and see him.
>y|伞盖倒了。没人敢再打伞。今天下雨，他们全淋着。|The parasol is down and no one dares raise another. It is raining, and they are all getting wet.
@霹雳车=Thunder Carts
t|对面堆土山往下射箭，营里走路都得顶着盾。|They have piled up earth mounds and shoot down on us. We carry shields to the privy.
h|把投石车推上来，照着土山的影子打。|Bring up the stone-throwers and aim at the shadow of the mound.
>t|土山塌了一半。陶某今天第一次不顶盾去打水。|Half the mound is gone. Today, for the first time, I fetched water without a shield.
@地道听瓮=Jars in the Ground
n|夜里，营中埋下的空瓮嗡嗡作响。有人在地下挖。|At night the empty jars buried in the camp began to hum. Someone was digging below.
s|水往低处走。他们挖他们的，我引我的。|Water runs downhill. Let them dig their tunnel. I will dig my ditch.
>s|地道成了水渠。明年能浇二十亩地。|The tunnel is a canal now. It will water twenty acres next year.
@半封回信=Half a Letter
t|粮只够七天。大人写信回城问，要不要撤。|We have grain for seven days. My lord has written home to ask whether we should withdraw.
n|回信只有一行：城中每户省下一碗，今日已在路上。|The answer was one line long: every house has saved a bowl, and it is already on the road.
>t|运到的粮里混着黄豆、红薯、半块月饼。我一样一样记的账。|There were beans in it, and yams, and half a mooncake. I entered every item.
@夜奔来客=The Man Who Came Barefoot
n|有个谋士深夜来投，大人没穿鞋就跑出去迎。|An adviser came over from the enemy in the dead of night, and my lord ran out to meet him with no shoes on.
t|他问我们还有多少粮。大人说够一年。他笑。说够半年，他又笑。|He asked how much grain we had. A year, said my lord. He laughed. Half a year. He laughed again.
>t|最后说了实话。他就告诉我们，对面的粮，全在乌巢。|So we told him the truth. And he told us where theirs is. All of it is at Wuchao.
@乌巢=Wuchao
h|五千人，打他们的旗号，每人背一捆柴。有人问，就说是增援。|Five thousand men under their flags, each with a bundle of wood. If anyone asks, we are reinforcements.
y|守粮的将军喝醉了，鼾声隔着栅栏都听得见。|The officer guarding the grain is drunk. I can hear him snoring through the fence.
>h|烧了一夜。我站在火边，想的是这能养活多少人。|It burned all night. I stood beside it and thought how many people it would have fed.
@焚信=Burning the Letters
t|缴获一箱信，是咱们自己人写给对面的。要拆吗？|We have captured a chest of letters. Our own people wrote them, to the other side. Shall I open them?
h|当着大伙的面，烧。|Burn them. In front of everyone.
>n|火盆前站了很多人，没有人说话。第二天，操练来得比往常都早。|Many men stood around the brazier, and nobody spoke. Next morning they were at drill earlier than ever before.
@河北来降=The Lords of Hebei
b|我有四州之地、四世之名，怎么会输？|I had four provinces, and four generations of a great name. How did I lose?
t|您每条计策都听了。|You listened to every plan, my lord.
b|听了，也错了？|I listened, and that was the mistake?
t|都听，就是都没听。|To heed them all is to heed none.
>b|这枚铜契是家传的，供了四代，没人想过它是做什么用的。你拿去，兴许能想明白。|This tally has been in my family for four generations. We burned incense to it, and none of us ever asked what it was for. Take it. You may work it out.
# 栈道云深=The Road in the Clouds|往西的路挂在悬崖上。第七枚铜契在云后面，粮草一次只能背一袋。=The road west hangs from a cliff. The seventh tally is behind the clouds, and grain goes up one sack at a time.
@五丈栈=Fifty Feet of Planks
s|底下有水，听得见，看不见。我这辈子最讨厌这种水。|There is water down there. I can hear it and I cannot see it. My least favourite kind.
y|九叔，抓紧我的腰带。|Hold on to my belt, Uncle.
>s|过了。我决定这辈子就住在山这边。|Done. I have decided to live on this side of the mountains for good.
@木牛=The Wooden Ox
n|栈道上迎面来了一头不吃草的牛，肚里装着粮，拧一下舌头就不走。|Something came towards them on the planks: an ox that ate no grass, had a belly full of grain and stopped when you twisted its tongue.
t|我想买一头。|I should like to buy one.
>t|图样要来了。画图的是位夫人，在边上批了一句：别拧反了。|I have the plans. A lady drew them. In the margin she has written: do not twist it the wrong way.
@街亭水源=Water at Jieting
y|他们把营扎在山顶上，说居高临下。|They have camped on the hilltop. They say it commands the ground.
h|山上有水吗？|Is there water up there?
y|没有。|No.
h|那就不用打了。坐下，等。|Then there is no need to fight. Sit down. Wait.
>h|三天。其实第二天夜里就有人下来讨水喝了。给了。|Three days. In truth, men were coming down to beg for water by the second night. We gave it to them.
@空城琴声=Music from an Open Gate
n|城门大开，一个老兵在扫地。楼上有人弹琴，一个音都没有错。|The gates stood open. An old soldier was sweeping. Someone was playing in the tower and did not miss a note.
h|有埋伏。……还是没有？|It is a trap... Or is it?
t|将军，扫地那位的手在抖。|General, the sweeper's hands are shaking.
>h|进去了，真是空的。琴边留着字条：能走进来的，请喝茶。|We walked in. It really was empty. There was a note beside the zither: to whoever comes through the gate, the tea is for you.
@阴平小道=The Yinping Track
y|没有路了。底下是断崖，毡子还有三十张。|There is no more road. Only a drop. We have thirty felt blankets.
h|裹上，我先滚。|Wrap up. I will roll first.
>y|三十个人滚下去，三十个人站起来。霍将军吐了一会儿，说地面真好。|Thirty rolled down and thirty got up. General Huo was sick for a while, and then said that the ground was a fine thing.
@七盏灯=Seven Lamps
n|五丈原的帐中点着七盏灯。一位先生在灯下改屯田的册子，改到第三遍。|Seven lamps burned in a tent on the plain. A gentleman sat beneath them correcting the farm registers for the third time.
t|先生，歇一歇吧。|Rest a little, sir.
n|他说，还差两户。|Two households still to go, he said.
>n|风进来，灯灭了一盏，他起身点上，接着写。陶生回来后，把自己的账也重新核了一遍。|The wind came in and put out a lamp. He got up, lit it again and went on writing. When Tao Sheng returned he went through his own accounts once more.
@绵竹关=Mianzhu Pass
y|守关的是个少年，他父亲守过，祖父也守过。|A boy holds the pass. His father held it, and his grandfather.
h|劝他。|Talk to him.
y|劝过了。他说谢谢，然后关了门。|I did. He said thank you and shut the gate.
>h|把他抬下来的时候，他还攥着关门的钥匙。治好他，把钥匙还给他。|He still had the key in his fist when we carried him down. Heal him, and give it back.
@云开=The Clouds Part
b|你们走了我走不通的路。我该恨你们。|You have come by the road I never could. I ought to hate you.
h|你可以一起走。|You could come with us.
b|我等的那封信还没到。等到了，再说。|I am still waiting for a letter. When it comes, ask me again.
>b|这封信我替你带。守鼎人就在雪山后头。他从前也是个书吏，和你们那位一样，爱记账。|I will carry this letter for you. The Keeper is beyond the snow mountains. He was a clerk once, like yours, and fond of keeping accounts.
# 雪岭孤军=The Lone Army|要绕到守鼎人背后，只有翻雪山。向导是一位独眼将军和三十七头战象。=The only way behind the Keeper is over the snow. Your guide is a one-eyed general with thirty-seven elephants.
@山口驿=The Last Inn
n|驿站的老板数了数人，又数了数象，把价钱改了三次。|The innkeeper counted the men, counted the elephants, and changed his price three times.
t|按象脚算钱，这我没见过。|Charging by the elephant's foot. That is new to me.
>t|讲到了五折。象把他家的草顶吃了，又补了三成。|I got him down to half. Then an elephant ate his thatch, and we paid a third more.
@滚石坡=The Slope of Stones
y|上头有人往下推石头。山民，不是兵。|People are rolling rocks on us. Hillmen, not soldiers.
h|告诉他们，我们只是过路。|Tell them we are only passing through.
y|他们说，上一批人也这么讲。|They say that is what the last lot told them.
>y|东西分了他们一半，他们派了四个人给我们带路。早该这么办。|We gave them half our goods and they gave us four guides. We should have started there.
@冰壁=The Ice Wall
n|路被巨石堵死。有人架柴烧石，泼上酸酒，石头裂开的声音像咳嗽。|A boulder closed the road. They heaped wood on it, fired it and threw on sour wine, and the rock cracked with a sound like a cough.
s|好好的酒。|That was perfectly good wine.
>s|不过，能过大象了。算它值。|Still, an elephant can get through. Call it well spent.
@失散=Separated
t|大雪里点了三遍名，少了十一个。|We called the roll three times in the blizzard. Eleven are missing.
h|再点一遍。点到齐为止。|Call it again. Call it until they are all here.
>t|第七遍，齐了。最后一个是跟着点名声爬回来的。|All present on the seventh. The last one crawled back towards the sound of his own name.
@下山路=The Way Down
y|上山是拼力气，下山是拼命。前面一段全是冰。|Going up takes strength. Going down takes luck. It is all ice ahead.
s|这个我会，跟冬天靠岸一个道理：别急，侧着走。|I know this one. It is like landing in winter. No hurry, and go sideways.
>s|看见没有？底下绿的，那是草。活的草。|See that? The green down there. That is grass. Live grass.
@湖雾=Mist on the Lake
n|湖边的路只容三人并行，雾厚得看不见自己的靴子。对面的队伍正往里走。|The lakeside road was three men wide, and the mist so thick you could not see your own boots. The enemy column was marching in.
h|等他们全进来。谁也别出声，象也别出声。|Wait until they are all inside. Not a sound from anyone. Not from the elephants either.
>h|打完了，雾还没散。这样也好，有些事不必看得太清楚。|It was over before the mist lifted. Just as well. Some things need not be seen clearly.
@独眼人=The One-Eyed Man
n|向导在火边把一只铜环转来转去。他说小时候在祭坛前发过誓，一辈子只恨一个地方。|The guide sat by the fire turning a bronze ring. As a boy, he said, he had sworn at an altar to hate one city all his life.
t|后悔吗？|Do you regret it?
n|他想了很久，说，那时候我才九岁。|He thought for a long time. I was nine, he said.
>t|他把铜环放在我手里就去睡了。我第一次觉得，守鼎人的话也许有一点道理。|He put the ring in my hand and went to sleep. For the first time I thought there might be something in what the Keeper says.
@雪岭之誓=The Oath on the Ridge
b|路带到了。接下来，我得站到对面去。这是我应过的誓。|I have shown you the road. Now I must stand on the other side. It is what I swore.
h|你可以不守。|You could break it.
b|若能不守，山河里就不会有我的名字了。|If I could, there would be no name of mine in the land for anyone to call.
>b|输了，也就了了。第八枚铜契给你。原来卸下来，是这么轻。|I have lost, and so it is finished. Take the eighth tally. I had no idea it would feel so light to put down.
# 一夫当关=The Narrow Pass|守鼎人的大军沿海而来。通往内陆的路最窄处只容一车。=The Keeper's great army is marching along the coast. At its narrowest, the road inland is one cart wide.
@海边石墙=The Old Wall by the Sea
h|墙是旧的，补一补能用。他们来多少人？|The wall is old. Mended, it will serve. How many of them are there?
y|他们喝水的那条河，干了。|The river they drank from has run dry.
>h|那就把墙再补高一尺。|Then add another foot to the wall.
@使者与井=The Envoys and the Well
n|使者来要水和土，意思是要臣服。|Envoys came asking for earth and water, by which they meant submission.
t|井在那边，水和土都有，请自取。|The well is over there, sirs. Plenty of both. Help yourselves.
>t|我是认真指路的。他们自己没站稳。……已经捞上来了，换了干衣裳。|I was only giving directions. They lost their footing... We have fished them out and found them dry clothes.
@第一日=The First Day
n|第一日，来的是穿锦袍的。|On the first day came men in embroidered coats.
h|盾靠紧。左边的人护着你，你护着右边的人。就这一条。|Shields together. The man on your left covers you, and you cover the man on your right. That is all there is to it.
>h|都在。喝水，睡觉。|Everyone is here. Drink. Sleep.
@第二日=The Second Day
n|第二日，来的是自称不死的。|On the second day came men who called themselves Immortals.
y|少一个，他们马上补一个，所以人数总是一万。|When one falls another takes his place, so there are always ten thousand.
h|会补，就说明会少。|If they have to fill the gaps, there are gaps.
>y|数过了。今晚，他们没有补齐。|I have counted. Tonight they did not make up the number.
@牧羊小径=The Goat Path
t|有个本地人，傍晚往敌营去了。|One of the locals went over to their camp this evening.
y|山后有条放羊的路。我去堵。|There is a goat path behind the mountain. I will block it.
h|带上你能带的人。带不动的，留给我。|Take whoever can move. Leave the rest to me.
>y|堵住了一半。另一半人已经过去了。快回关口！|I stopped half of them. The other half are through. Back to the pass, quickly!
@遣散=Sent Home
n|霍宁让有孩子的先走，没有人动。他又说，这是军令，这才走了一批。|Huo Ning told the men with children to leave. Nobody moved. He said it was an order, and then some of them went.
s|我没孩子，就一条船。我留下。|I have no children. Only a boat. I will stay.
>s|我把船托给陶生了。他说只替我保管，不许我真给他。|I left the boat to Tao Sheng. He says he is only minding it, and that I am not allowed to mean it.
@第三日=The Third Day
n|第三日清早，大家把头发梳整齐，吃了一顿好的。|On the third morning they combed their hair and ate well.
h|今天不守墙，到前面开阔处去。让后头的人走得更远些。|Today we leave the wall and go forward into the open. It will buy the others a little more road.
>n|日头偏西，关口还在。山道上忽然响起鼓声，是先走的那批人，又都回来了。|The sun went down the sky, and the pass still held. Then there were drums on the mountain road. The men who had been sent home had all come back.
@过客=Go, Stranger
b|我的人和你的人，守过同样的地方，用过同样的办法。现在要面对面站着，真怪。|Your people and mine have held the same ground in the same way. It is strange to stand face to face.
h|你守的是什么？|What were you holding it for?
b|一条路。给后头的人。你呢？|A road. For those behind. And you?
h|一样。|The same.
>b|那么不必再打了。告诉后来的人，我们照约定待在这里。第九枚铜契就在墙基底下。它一直在守关。|Then there is no need to go on. Tell whoever comes after that we stayed where we promised. The ninth tally is under the footing of the wall. It has been holding the pass all along.
# 平原落日=Sunset on the Plain|九枚已得八枚半，守鼎人倾巢而出。平原上无险可守，只能比谁更信得过身边的人。=You hold eight tallies and a half. The Keeper has brought everything he has. There is no cover on the plain. All that counts is whether you trust the man beside you.
@会师=The Meeting
n|旧日的对手从各路赶来。先到的周郎，后到的是一把红伞。|Old enemies came in by every road. Zhou Yu was first. After him came a red umbrella.
t|诸位都是来帮忙的？|Have you all come to help?
n|有人说来看热闹，有人说来还人情。没有一个肯说是。|One was there to watch, he said. Another had a debt to settle. Not one of them would admit it.
>t|我准备了三十副碗筷，用掉了七十二副。|I laid thirty places. Seventy-two were used.
@诱骑=Bait
y|他们的骑兵比我们多两倍，马也好。|They have twice our horse, and better mounts.
h|所以要让他们追。追远了，马就不好了。|So let them chase us. A long chase spoils any horse.
>y|跑了四十里。他们的马躺了一地，我的也想躺。|Forty li. Their horses are lying down all over the plain. Mine would like to join them.
@退后的中军=The Yielding Centre
n|中军一步一步往后退，两翼一动不动。|The centre gave ground step by step. The wings did not stir.
t|霍将军，再退就退到我记账的桌子了。|General Huo, another step back and you will be at my desk.
h|还差三步。|Three more.
>h|好，关门。……陶先生，你的桌子立了大功。|Now. Close it up... Your desk has distinguished itself, Master Tao.
@草原来客=Riders from the North
n|北边起了烟尘。来的人不打旗，只带了一束箭，箭杆用麻绳捆在一起。|Dust rose in the north. The riders flew no flag. They carried a sheaf of arrows bound with hemp cord.
y|是帮谁的？|Whose side are they on?
h|帮这束箭的。|The side of that sheaf.
>y|他们打完就走，水也不喝。领头的说，这片草不错，归你们了。|They fought and left without so much as a drink of water. Good grass here, their leader said. Keep it.
@红日与鼓=The Drummer
n|鼓手中了箭，鼓声没有停。接手的是一个从没打过鼓的孩子。|The drummer was hit, and the drumming did not stop. A child who had never held a stick had taken over.
s|打错了也不要紧，响着就行。|It does not matter if you get it wrong. Just keep it going.
>s|他就是渡口问你明天还来不来的那个。长高了一截。|That is the lad from the ferry who asked if they would be back tomorrow. He has grown.
@陶生的账=Tao Sheng's Ledger
t|我算了一夜。照名册，我们已经输了。可是人数对不上，多出来四千。|I have been adding all night. By the rolls, we have already lost. But the figures do not agree. There are four thousand too many.
h|哪来的？|From where?
t|城里来的。种田的、打铁的、卖豆腐的。他们没告诉我。|From the city. Farmers, smiths, the man who sells bean curd. They never told me.
>t|名册改好了。以后不写“兵”和“民”两栏，合成一栏。|I have corrected the roll. There used to be a column for soldiers and one for townsfolk. Now there is one.
@缺口=The Gap
y|他们的阵裂了一道口子，只有一会儿。|There is a gap in their line. It will not last.
n|没有人下令。所有人都看见了，所有人一起冲了过去。|No one gave the order. Everyone had seen it, and everyone went.
>h|这一仗没有人指挥。回去别写进兵书，没人会信。|Nobody commanded that. Leave it out of the manuals. No one would believe it.
@落日=Sundown
b|我替守鼎人守最后一道门。不是信他，是不信你们。人一旦得了天下，誓言就只剩一张纸。|I keep the Keeper's last gate. Not because I believe him. Because I do not believe you. Once a man has the realm, his oath is only paper.
t|所以我们不打算得天下。|That is why we do not mean to have it.
b|那你们打到这里，是为了什么？|Then why have you fought your way here?
t|送一样东西回去。|To put something back.
>b|河已经过了，骰子也落了地。去吧。他在鼎边等你们，等得比我久。|The river is crossed, and the die has landed. Go. He is waiting by the cauldron. He has waited longer than I have.
# 山河同契=The Covenant|九契将合。守鼎人就在王畿空城中，桌上摊着一本写了四百年的账。=The nine are about to be made one. The Keeper sits in the empty capital, before a ledger four hundred years long.
@空都=The Empty Capital
n|城门没有关。街上很干净，每扇门前都放着一双鞋，却没有人。|The gates were not shut. The streets were clean. There was a pair of shoes outside every door, and nobody at all.
y|这里从前住着人。灰是新扫的。|People lived here once. Someone has swept up the dust, and lately.
>t|鞋底写着名字。每一双都写着。|There are names on the soles. On every pair.
@名字之墙=The Wall of Names
n|宫墙上从头到脚刻满名字，是历次战乱里死去的人。新刻的那一片还没有上漆。|The palace wall was cut with names from top to bottom, the dead of every war. The newest part had not yet been painted.
h|……这里有我的兵。一个都没漏。|...My men are here. He has not missed a single one.
>h|能把每个人都记住的人，怎么会做错事呢。我想不通。|How does a man who remembers every one of them come to do wrong? I cannot make it out.
@旧誓军=The Army of Old Oaths
n|宫道上列着从铜契里唤来的军队，每一支都忠于一个早已作废的誓言。|Down the palace road stood an army called out of the bronze. Every company was loyal to an oath long void.
y|他们看着好累。|They look so tired.
>y|打散一队，就有一队坐下来。他们不是输了，是终于可以歇了。|Each company we broke sat down where it was. They were not beaten. They were allowed to rest at last.
@守夜人=The Night Watch
s|这里头有条船，画在墙上，跟我爹那条一模一样。|There is a boat painted on this wall. It is the image of my father's.
t|他把每个人的东西都画下来了。|He has drawn everybody's things.
>s|船尾还有个撑篙的小人。……是我。我那年六岁。|There is a little fellow with a pole at the stern... That is me. I was six.
@九阶=Nine Steps
h|最后九级台阶，一级一个守将。都是老相识了。|The last nine steps, and a champion on each. We know them all by now.
n|他们一个接一个让开，只问同一句话：想好了吗？|One after another they stood aside, and each asked the same question: have you decided?
>t|我说想好了。其实是走到第七级才想好的。|I said yes. The truth is that I only decided on the seventh step.
@账本=The Ledger
n|守鼎人很老了，手上有墨。他把账本转过来，让陶生看。|The Keeper was very old, and there was ink on his hands. He turned the ledger round for Tao Sheng to see.
t|四百年，每一次结盟，每一次背弃，都在这里。……账没有错。|Four hundred years. Every alliance, every betrayal, all of it is here... The sums are right.
n|他说，既然没有错，你就该知道，誓言救不了人。|If the sums are right, he said, then you know that oaths save no one.
>t|账没有错，可是少记了一栏。守住了的，你一条也没写。|The sums are right, but there is a column missing. You never wrote down the ones that were kept.
@合契=The Joining
n|九枚铜契拼在一起，缺口正好是大人手里那半枚的形状。|The nine pieces came together, and the hole left in them was the shape of the half in your hand.
h|合上它，所有被唤来的人就都自由了。去留随他们自己。|Close it, and everyone who was called is free. They may go or stay as they like.
>n|铜契合拢，没有光，也没有声响，只是很轻地“嗒”了一声，像关上一扇门。|There was no light when it closed, and no thunder. Only a small click, like a door being shut.
@此后=Ever After
b|我也是他唤来的。现在自由了，倒想再打一场，为我自己。|He called me too. Now that I am free, I find I should like one more fight. For myself.
h|打完呢？|And after that?
b|听说你们城里管饭。|I hear your city feeds people.
>n|鼎搬回了渡口，放在集市中央，平时用来煮粥。鼎腹上的字还看得清：山河在此，与诸君共守之。|They took the cauldron back to the ferry and set it in the middle of the market, where it is used for cooking porridge. The words on its belly can still be read: Here are the mountains and rivers. Let us keep them together.`
export type Line={who:string,text:string}
const parsed=chapters.split(/^# /m).slice(1).map((block,c)=>{
  const [head,...rest]=block.trim().split('\n'),[name,intro]=head.split('|')
  const stages:{name:string,before:Line[],after:Line[]}[]=[]
  for(const l of rest){
    if(l[0]==='@'){stages.push({name:pair(l.slice(1)),before:[],after:[]});continue}
    const after=l[0]==='>',[who,zh,eng]=(after?l.slice(1):l).split('|')
    if(!eng)throw new Error('剧情格式有误 '+l)
    stages.at(-1)![after?'after':'before'].push({who,text:t(zh,eng)})
  }
  if(stages.length!==8)throw new Error('第'+(c+1)+'章关数有误')
  return {id:c+1,name:pair(name),intro:pair(intro),stages}
})
export {parsed as chapters}

// 时令：外传（六日一篇）、演武（按日轮换的取材关）、极境（十日一位名将的长梯），以及在线礼。
import {pair,t} from './lang.ts'
import {id as named} from './content.ts'
import type {Line} from './story.ts'
const id=(name:string)=>named(name)[0]
type Amounts=Record<string,number>
const range=<T>(n:number,f:(i:number)=>T)=>Array.from({length:n},(_,i)=>f(i+1))
const amounts=(s:string)=>Object.fromEntries(s.split(' ').map(x=>{const [k,n]=x.split(':');return [k,+n]})) as Amounts

// # 篇名|信物|简介中|英|可换武将   @ 关名|守将三人|阵   其后每行同战役剧本
const text=`# 雪夜渡=The Ferry in the Snow|冻僵的蜡丸=Frozen Wax Pill|腊月江上，沈九接了一单不该接的生意：渡一个半死的信使，和一只不许打开的竹筒。|Midwinter on the river. Old Shen takes a fare he should have refused: a courier half dead, and a bamboo tube no one may open.|吕蒙
@第四更=The Fourth Watch|周泰 黄盖 程普|square
s|我撑了四十年船，没见过谁在这种天过江。他身上三个箭眼，血都冻住了。|Forty years I have poled this boat and never seen a man cross on a night like this. Three arrow holes in him, and the blood frozen.
n|信使把竹筒塞进沈九怀里，只说了两个字：别开。|The courier pushed the tube into Old Shen's coat and said two words. Don't open.
y|后头有火把。六十个人，都是会水的。|Torches behind us. Sixty men, and all of them can swim.
>s|人还活着，气跟灯芯似的。先靠岸。|He is alive, just about, like the end of a wick. Get us to the bank.
@冰上人=The Man on the Ice|甘宁 周泰 吕蒙|wing
b|船家，把竹筒留下，我保你渡口太平十年。|Boatman, leave me the tube and I promise your ferry ten years of peace.
s|十年？我要是能信这种话，早就不撑船了。|Ten years? If I could believe that sort of thing I would have given up the river long ago.
>n|冰面裂开一道黑线。那人往后退了三步，朝船上拱了拱手。|A black line ran across the ice. The man stepped back three paces and saluted the boat.
@空筒=An Empty Tube|鲁肃 程普 黄盖|line
t|大人，我犯了错。我把筒打开了。里面是空的。|My lord, I have done wrong. I opened it. There is nothing inside.
h|空的才对。他要引开的，是盯着真信的那双眼睛。|Then it did its work. It was meant to draw the eyes that were watching for the real letter.
s|那这孩子，知不知道自己送的是空信？|And the lad. Did he know that he was carrying nothing?
>n|没有人回答。信使在里屋咳了一声。|No one answered. In the back room the courier coughed.
@天亮=First Light|吕蒙 甘宁 鲁肃|wedge
b|真信昨夜已经过了江。你们守着一只空筒打了一整夜，值吗？|The real letter crossed last night. You have fought till morning for an empty tube. Was it worth it?
s|筒是空的，人不是。|The tube is empty. The man is not.
>s|他问我船钱多少。我说等你能自己走上船，再来给。|He asked what he owed me. I told him to pay when he can walk aboard on his own feet.
# 一壶茶=One Pot of Tea|半块茶饼=Half a Tea Brick|两军隔桥对峙三月，桥头茶铺的老板娘宣布：再打烂她一张桌子，谁也别想喝热的。|Two armies have faced each other across a bridge for three months. The woman who runs the tea house announces that if they break one more of her tables, nobody gets a hot drink.|陆抗
@赊账=On Credit|严颜 王平 庞德|square
t|老板娘拿出账本，两边将士一共赊了四百一十二碗。|The lady has shown me her book. Between them the two armies owe her for four hundred and twelve bowls.
y|对面今天换防，新来的不认识她，把她的旗杆砍了。|They changed the guard over there today. The new men do not know her, and they have chopped down her flagpole.
>n|旗杆重新立了起来，比原来高一截。|The flagpole went up again, a little taller than before.
@隔桥送药=Medicine Across the Bridge|张郃 庞德 王平|wing
n|对岸主将病了。陆抗派人送去一包药，对方的部下劝他别喝。|The general opposite had fallen ill. Lu Kang sent him a packet of medicine, and his officers begged him not to touch it.
b|他若想毒死我，三个月前就不会替我修桥。|If he wanted me poisoned he would not have mended my bridge three months ago.
>t|他当着众人喝完了，还说有点苦，问下次能不能放糖。|He drank it in front of everyone, said that it was bitter, and asked whether there might be sugar next time.
@催战=The Order to Attack|夏侯渊 张郃 乐进|line
h|两边的朝廷都来人催了，问为什么还不打。|Both courts have sent men to ask why there has been no battle.
y|那就打一场给他们看。她说桌子她先搬走。|Then we had better give them one to look at. She says she will move the tables first.
>h|伤了十七个，没有死人。来催的人满意地走了。|Seventeen hurt, none dead. The gentlemen from court went home content.
@茶凉之前=Before It Goes Cold|陆抗 张郃 严颜|square
b|明年今日我们大概会真打。今天先把这壶喝完。|This time next year I suppose we shall do it in earnest. Today let us finish the pot.
n|两个人把刀解下来放在一边，谁也没有先伸手去拿。|They unbuckled their swords and laid them aside, and neither was the first to reach for his again.
>t|账结清了。两边各付一半，多出一文，她不肯收。|The bill is paid, half from each side. There was one coin over. She would not take it.
# 雨夜炉=The Forge in the Rain|回火的铁片=Tempered Scrap|河水涨到了铁匠铺门口。老铁匠说这一炉不能停，停了，就没有第二炉了。|The river is at the smithy door. The old smith says that this fire must not go out. If it does there will not be another.|德川家康
@第一锤=First Hammer|高顺 于禁 乐进|wedge
n|徒弟是个姑娘，叫阿镰。她拉风箱，老铁匠抡锤，门外的水已经没过脚面。|The apprentice was a girl called Sickle. She worked the bellows, the old man swung the hammer, and the water outside was over their ankles.
y|有人在上游扒堤。不是天灾。|Someone is cutting the dyke upstream. This is no act of heaven.
>y|堤口堵上了。扒堤的说，他们只是要让炉子灭。|The breach is closed. The men who cut it say that they only wanted the fire put out.
@买刀的人=The Man Who Came for a Sword|颜良 高顺 孟获|line
b|我出三百金，买这把没打完的刀。|Three hundred in gold for that sword, unfinished as it is.
t|她说不卖。她说这不是刀。|She says it is not for sale. She says it is not a sword.
>n|买刀的人看清了模子的形状，愣了很久，把钱留下，走了。|He saw the shape of the mould at last. He stood there a long time, then left the money and went away.
@犁=The Plough|武田信玄 上杉谦信 巴御前|wing
h|是犁头。他用一辈子攒下的好钢，打一架犁。|It is a ploughshare. All the good steel he has saved in his life, and he is making a plough.
y|那为什么有人要来抢？|Then why does anyone want to steal it?
h|因为那批钢里，有四十七把刀。每一把都有主人，他们想要回去。|Because there were forty-seven swords in that steel. Each had an owner, and they want them back.
>t|四十七个人，来了三十九个。看了一会儿，帮着扛沙袋去了。|Of the forty-seven, thirty-nine came. They watched for a while, and then went to help carry sandbags.
@淬火=Quenching|德川家康 武田信玄 颜良|square
b|刀化成犁，天下就太平了？|Beat swords into ploughs, and there is peace on earth?
n|老铁匠摇头。他说，不会。可是地总得有人种。|The old smith shook his head. No, he said. But someone has to till the ground.
>n|雨停了。阿镰把犁头浸进门外的河水里，白汽升起来，很高。|The rain stopped. Sickle plunged the share into the river at the door, and the steam went up, very high.
# 孤烽=The Lone Beacon|半截狼烟=A Handful of Wolf Smoke|沙漠尽头那座烽燧废了四十年。昨夜，它亮了。|The beacon at the end of the desert has been dead for forty years. Last night it was lit.|帖木儿
@四十年=Forty Years|庞德 公孙瓒 袁绍|line
h|那座烽燧是我撤的防。最后一个守卒没有出来，我们以为他死了。|I gave the order to abandon that tower. The last man never came out. We took him for dead.
y|可是火是昨夜点的，柴是新劈的。|But the fire was lit last night, and the wood was fresh cut.
>h|我得去看看。这笔账是我欠的。|I must go and see. That debt is mine.
@商队=The Caravan|阿提拉 芝诺比娅 居鲁士|wing
n|赶骆驼的人说，这条路他们走了三代，夜里都朝着那座塔拜一拜。|The camel drivers said that their families had used this road for three generations, and that they all bowed to the tower at night.
b|塔里有鬼。有鬼的地方，最好发财。|There is a ghost in that tower. Where there are ghosts there is money.
>y|强盗跑了，丢下一车灯油。正好，塔上用得着。|The robbers have run and left a cartload of lamp oil. Good. The tower can use it.
@塔下=Under the Tower|帖木儿 阿提拉 拉美西斯二世|wedge
t|塔下有一片菜地。沙漠里，一片菜地！四十年，他在这里种菜。|There is a vegetable patch below the tower. In the desert! He has been growing vegetables here for forty years.
h|他等的不是援军，是换防的人。没有人来说，你可以走了。|He was not waiting for help. He was waiting to be relieved. No one ever came to tell him he could go.
>n|塔门没有闩。|The door of the tower was not barred.
@换防=The Relief|成吉思汗 帖木儿 庞德|square
n|很远的地方有烟尘，是真的敌人。老卒看见的就是这个，他点了火。|Far off there was dust, and this time it was a real enemy. That was what the old soldier had seen. He had lit his fire.
h|我是霍宁。奉命接防。你可以回家了。|I am Huo Ning. I have orders to relieve you. You can go home now.
>h|他把钥匙交给我，数了三遍柴，才下的楼。他八十一岁。|He gave me the key. He counted the firewood three times before he would go down. He is eighty-one.
# 扫阶人=The Man Who Swept the Steps|旧竹帚=Old Bamboo Broom|大军压境，满城人都走了，只剩一个扫地的老头。他说，落叶又不看是谁的天下。|An army is coming and the whole city has gone, all but one old man with a broom. The leaves, he says, do not care whose empire it is.|蔡琰
@开门=Open Gates|荀攸 程昱 于禁|square
y|城门大开，一个兵也没有。先锋不敢进，已经在外头站了两个时辰。|The gates are wide open and there is not a soldier in sight. Their vanguard dare not come in. They have been standing there for four hours.
t|又是空城计？|The empty city trick again?
y|不是计。是真空。|It is no trick. It really is empty.
>n|老头扫到城门口，对先锋说：劳驾，抬一下脚。|The old man swept his way to the gate and said to the vanguard: lift your feet, if you would.
@问路=Asking the Way|司马懿 程昱 荀攸|wing
b|老人家，城里的人往哪里去了？|Where have the people gone, old man?
n|他指了指北边，又指了指南边，然后继续扫。|He pointed to the north, then he pointed to the south, and then he went on sweeping.
>t|他没有撒谎。真的是一半往北，一半往南。|He told no lie. Half of them did go north, and half of them south.
@琴声=The Sound of Strings|蔡琰 貂蝉 鲁肃|line
n|夜里城楼上有人弹琴。围城的兵都听着，没有人说话。|At night someone played the qin on the gate tower. The soldiers around the city listened, and nobody spoke.
h|是首童谣。北边来的、南边来的，小时候都会唱。|It is a nursery song. Whether they come from the north or the south, they all sang it as children.
>y|今晚逃了三百个兵。都是朝家的方向。|Three hundred men deserted tonight. All of them toward home.
@第一场雪=First Snow|司马懿 蔡琰 夏侯渊|wedge
b|我进了城，却觉得什么也没有得到。|I have entered the city, and I feel that I have gained nothing.
n|老头把扫帚递给他。雪正落下来，台阶又该扫了。|The old man handed him the broom. It had begun to snow, and the steps wanted sweeping again.
>t|后来城里的人回来了。台阶是干净的。|In time the people came back. The steps were clean.`
const shares=[.7,.85,1,1.08],drops=[6,8,10,14]
const tales=text.split(/^# /m).slice(1).map((block,i)=>{
  const [head,...rest]=block.trim().split('\n'),[name,relic,zh,eng,gift]=head.split('|')
  const stages:{name:string,heroIds:string[],formation:string,share:number,drop:number,before:Line[],after:Line[]}[]=[]
  for(const l of rest){
    if(l[0]==='@'){
      const [n,foes,formation]=l.slice(1).split('|'),k=stages.length
      stages.push({name:pair(n),heroIds:foes.split(' ').map(id),formation,share:shares[k],drop:drops[k],before:[],after:[]});continue
    }
    const after=l[0]==='>',[who,a,b]=(after?l.slice(1):l).split('|')
    if(!b)throw new Error('外传格式有误 '+l)
    stages.at(-1)![after?'after':'before'].push({who,text:t(a,b)})
  }
  if(stages.length!==4)throw new Error('外传关数有误 '+name)
  return {id:'tale'+(i+1),name:pair(name),relic:pair(relic),intro:t(zh,eng),hero:id(gift),stages}
})
export const fest={
  unlock:5,
  // 敌军兵力占己方单将带兵之比；极境按阶数算出的兵力另乘 press
  press:.9,trialPress:1.25,
  tale:{days:6,stamina:6,first:amounts('tokens:1 writ1:1 shards:8'),list:tales,
    wares:[...`writ8:1|100|3
writ1:1|18|10
tokens:1|40|8
shards:10|30|6
steel:2|40|5
manual:8|20|6`.split('\n').map((l,i)=>{const [gives,cost,limit]=l.split('|');return {id:'relic'+(i+1),gives:amounts(gives),hero:false,cost:+cost,limit:+limit}}),
      {id:'relic7',gives:{} as Amounts,hero:true,cost:260,limit:1}]},
  // 演武：每日一材，三档任选；所得随主城等级增长
  drill:{entries:3,shares:[.7,.92,1.08],times:[1,1.5,2.2],list:`读史=Reading the Annals|xp:60|荀彧 荀攸 陈宫|square|今日所得以阅历为主。=Today's stage gives Experience.
抄经=Copying Old Texts|manual:.4|庞统 法正 贾诩|wing|今日所得以兵书残页为主。=Today's stage gives War Manual Pages.
叩石=Striking Stone|ore:.6 steel:.1|于禁 高顺 颜良|wedge|今日所得以锻钢与玄铁为主。=Today's stage gives Forged Steel and Meteoric Iron.
访魂=Calling the Names|shards:.6|张角 华佗 貂蝉|line|今日所得以将魂为主。=Today's stage gives Hero Souls.
督工=The Overseer|speedups:.25 writ1:.06|黄月英 阿基米德 鲁肃|square|今日所得以加速令为主。=Today's stage gives Speed Writs.
砺心=Tempering the Heart|elixir:1|姜维 夏侯惇 典韦|wedge|今日所得以砺心丹为主。=Today's stage gives Tempering Pills.
点金=Counting the Coin|coin:170 whet:.1|孙权 克娄巴特拉 特米斯托克利|wing|今日所得以铜钱与砥石为主。=Today's stage gives Coin and Whetstones.`.split('\n').map((l,i)=>{
    const [name,gives,foes,formation,note]=l.split('|')
    return {id:'drill'+(i+1),name:pair(name),gives:amounts(gives),heroIds:foes.split(' ').map(id),formation,note:pair(note)}})},
  // 极境：一位名将守三十阶，兵势逐阶加重；十五、三十阶得其相助
  trial:{days:10,rungs:30,stamina:2,base:12,step:2.3,gift:[15,30],
    reward:range(30,i=>(i%5===0?{tokens:2,writ1:i>=20?2:1,steel:2}:{xp:150+i*40,shards:2+Math.floor(i/6)}) as Amounts),
    list:`张辽|乐进 于禁|wedge|八百人也敢开城门。=He would open the gates with eight hundred.
贞德|理查一世 莱昂尼达|square|旗不倒，人就不退。=While the banner stands no one falls back.
马超|庞德 公孙瓒|wedge|西凉铁骑，来去如风。=The iron horse of Xiliang come and go like wind.
李舜臣|特米斯托克利 恩津加|wing|十三条船，也能守住一道海峡。=Thirteen ships can hold a strait.
陆逊|吕蒙 陆抗|line|他在等，等你先急。=He is waiting for you to lose patience first.
萨拉丁|芝诺比娅 帖木儿|square|他会先请你喝水，再与你交手。=He will offer you water first, and fight you after.`.split('\n').map((l,i)=>{
      const [boss,escort,formation,note]=l.split('|')
      return {id:'trial'+(i+1),hero:id(boss),heroIds:[boss,...escort.split(' ')].map(id),formation,note:pair(note)}})}
}
// 在线礼：按当日在线时长（分钟）依次领取
export const online=[[3,'speedups:2'],[10,'speedups:3'],[25,'speedups:5'],[45,'writ1:1'],[75,'writ1:1 elixir:5'],[120,'writ1:2 tokens:1']].map(([minutes,gift],i)=>({id:'online'+(i+1),minutes:+minutes,rewards:amounts(String(gift))}))

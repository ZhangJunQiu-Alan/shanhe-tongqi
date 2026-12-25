import { readFileSync, writeFileSync } from 'node:fs'
import { N, point } from '../src/core/hex.ts'
import { chart, birth, gates, gateTiers } from './terrain.ts'
import { en, pair, t } from './lang.ts'
import { heroes, tactics, bonds, starters, talents, id as named } from './content.ts'
import { affixes, equipment, gearRules, sets, slots } from './gear.ts'
import { cast, chapters } from './story.ts'
import { legends } from './legends.ts'
import { achievements, arena, events, grounds, labels, pass, shops, tower, trends, wares, war, weekly } from './extras.ts'
import { affinity, camps, engineers, floorRank, guardRank, troops } from './corps.ts'
import { fest, online } from './fest.ts'
import { items } from './items.ts'
import { logistics } from './logistics.ts'
import {gacha,pools as recruitPools} from './pools.ts'
import {mall,skins} from './mall.ts'
import {pickHeroes} from '../src/heroes/lineup.ts'
import './phrases.ts'

const range = <T>(n:number,f:(i:number)=>T)=>Array.from({length:n},(_,i)=>f(i+1))
const words=(s:string)=>s.split(' ')
const names=(s:string)=>s.split('|').map(pair)
const ids=words('keep farm forest quarry mine store houses barracks drill hall academy forge clinic wall embassy stable range workshop levy')
const resources=words('food wood stone iron coin')
const titles=names("主城=Keep|农田=Farm|伐木场=Lumber Camp|石矿=Quarry|铁矿=Iron|仓库=Storehouse|民居=Houses|步兵营=Infantry Camp|校场=Drill Ground|招贤馆=Hall of Worthies|太史院=Academy|铁匠铺=Smithy|伤兵营=Infirmary|城墙=City Wall|鸿胪寺=Embassy|骑兵营=Cavalry Camp|弓兵营=Archer Camp|战车工坊=Siege Workshop|征兵处=Levy Office")
const effect=(id:string,n:number)=>{
  const output:Record<string,number>={}
  const resource=resources[[1,2,3,4,6].indexOf(ids.indexOf(id))]
  if(resource) output[resource]=240+180*n
  else Object.assign(output,({
    keep:{unitCap:280+100*n},store:{capacity:6000+2400*n*n},
    barracks:{batch:40*n},stable:{batch:40*n},range:{batch:40*n},workshop:{batch:40*n},levy:{batch:100*n,haste:3*n,reserveCap:6000+n*2000},drill:{teams:1+Math.floor(n/4),command:12+n},
    hall:{drawXp:5*n},academy:{researchBonus:3*n},forge:{forgeBonus:2*n},
    clinic:{healRate:4+n,beds:2000+1500*n},wall:{defense:3*n},embassy:{members:15+2*n}
  } as Record<string,object>)[id])
  return output
}
// 主城工期（秒）：前六级一气呵成，十三级起按天计。其余建筑约为其一两成
const works=[12,20,75,240,600,1500,3600,7200,14400,25200,39600,57600,79200,108000,151200,201600,259200,324000,396000,475200]
// 主城各级的前置：城墙须紧随其后，另有一座建筑轮番跟上
const alongside:Record<number,string>={4:'forest',5:'farm',6:'store',7:'range',8:'academy',9:'barracks',10:'store',11:'clinic',12:'drill',13:'levy',14:'barracks',15:'forge',16:'quarry',17:'mine',18:'store',19:'academy',20:'barracks'}
const ahead=(n:number):{id:string,level:number}[]=>n<3?[]:[{id:'wall',level:n-1},...alongside[n]?[{id:alongside[n],level:n-1}]:[]]
const buildings=ids.map((id,i)=>({id,name:titles[i],unlock:[1,1,1,1,1,1,2,4,4,1,4,5,4,2,7,5,4,10,4][i],
  levels:range(20,n=>{
    const base=Math.round((i===0?114:52)*n**2.2)
    const seconds=works[n-1]
    return {level:n,cost:{wood:base,stone:Math.ceil(base*.83),food:Math.ceil(base*.51),iron:Math.ceil(base*.32)},
      seconds:i===0?seconds:Math.ceil(seconds*(.13+i*.009)),effect:effect(id,n),needs:i===0?ahead(n):[] as {id:string,level:number}[]}
  })}))
const formations=words('wedge square wing line').map((id,i)=>({id,name:names('锋矢=Arrowhead|方圆=Square|鹤翼=Crane Wing|雁行=Wild Geese')[i],stat:words('force guard mind speed')[i],bonus:[15,14,17,30][i]}))
const early=names("深沟引水=Deep Ditches|林班轮采=Rotated Felling|岩层勘验=Reading the Strata|炉火控温=Furnace Control|廊市通商=Covered Markets|夹仓防潮=Dry Granaries|分队合练=Squad Drill|行军算筹=Counting Rods|方盾并列=Locked Shields|疾行换马=Spare Mounts|坡田蓄雨=Terraced Ponds|水碓解木=Water Saws|索桥运石=Rope Bridges|双炉鼓风=Twin Bellows|盐道互市=The Salt Road|分廪转运=Relay Granaries|短兵对练=Close Combat|星图定位=Star Bearings|牛皮覆盾=Hide-Faced Shields|驿道传骑=Post Riders|秋耕留种=Seed Corn|林苗套植=Interplanting|滚木移山=Log Rollers|淘砂选矿=Ore Washing")
// 后二十四项为军略一系，沿用同类图标
const later=`三班营造=Three-Shift Building|build|24
军医随营=Surgeons in Camp|clinic|13
轻装疾行=Light Packs|march|20
撞木包铁=Iron-Shod Rams|siege|23
募兵乡册=Village Muster Rolls|train|7
采集效率=Gathering Efficiency|gather|16
重甲锻接=Welded Plate|guard|19
长兵短用=Half-Pike Drill|force|17
沙盘推演=Sand-Table Study|mind|18
马蹄加铁=Iron Horseshoes|speed|10
官道驿亭=Way Stations|march|13
木作标准=Standard Timbers|build|12
配重抛石=Counterweights|siege|13
金疮新方=New Wound Salve|clinic|21
千仓万箱=Countless Bins|capacity|16
城内增产=City Production|harvest|11
新兵速成=Quick Recruits|train|7
高效采集=Efficient Gathering|gather|18
连环锁甲=Linked Mail|guard|9
破阵枪诀=Breaker Spear|force|17
奇正相生=Regular and Surprise|mind|8
昼夜兼程=Day and Night March|march|20
地道攻城=Sapping|siege|3
万石之储=Reserve of the State|harvest|6`.split('\n').map(l=>{const [name,stat,icon]=l.split('|');return {name:pair(name),stat,icon:'tech'+icon}})
// 研习之树：枝、横位（0–3，可在两列之间）、行、前置。行自上而下，前置等级不高于所启
const tree=new Map(`farm|1|1.5|0|
farm|5|0|.8|1
farm|6|3|.8|1
farm|11|1.5|1.6|1
farm|15|0|2.4|5
farm|16|3|2.4|6
farm|21|1.5|3.2|11 16
farm|30|0|4|15 17
farm|39|3|4|16
farm|40|1.5|4.8|21 29
farm|42|0|5.6|30
farm|48|1.5|6|40 39
works|2|1.5|0|
works|3|0|1|2
works|4|3|1|2
works|12|1.5|1.4|2
works|13|0|2.4|3
works|14|3|2.4|4
works|22|1.5|2.8|12
works|23|0|3.8|13
works|24|3|3.8|14
works|25|.75|4.8|22 23
works|36|2.25|5.8|25 24
arts|7|1.5|0|
arts|8|0|.8|7
arts|9|3|.8|7
arts|17|1.5|1.6|7
arts|18|0|2.4|8 17
arts|19|3|2.4|9
arts|32|1.5|3.2|17
arts|33|0|3.8|18
arts|31|3|3.8|19 14
arts|45|0|5|33
arts|43|3|5|31
arts|44|1.5|5.8|32 43
field|10|1.5|0|
field|20|1.5|1.1|10
field|29|0|2.2|20
field|26|1|2.2|20
field|27|2|2.2|20
field|28|3|2.2|20 23
field|35|2|3.5|27 13
field|41|0|4.6|29
field|38|1|4.6|26
field|34|2|4.6|35
field|37|3|4.6|28
field|46|1.5|5.8|38 34
field|47|3|5.8|37`.split('\n').map(l=>{const [branch,n,x,y,needs]=l.split('|');return ['tech'+n,{branch,at:[+x,+y],needs:needs.split(' ').filter(Boolean).map(k=>'tech'+k)}]}))
const techs=[...early.map((name,i)=>({
  id:'tech'+(i+1),name,stat:[...resources,'capacity','force','mind','guard','speed'][i%10],bonus:6+i%3,level:1+Math.floor(i/2),icon:'tech'+(i+1),
  seconds:60+i*i*34,cost:{coin:180+110*i,wood:215+130*i,iron:95+i*100}
})),...later.map((x,k)=>({id:'tech'+(k+25),name:x.name,stat:x.stat,bonus:x.stat==='siege'||x.stat==='train'||x.stat==='clinic'?12:x.stat==='build'||x.stat==='march'||x.stat==='gather'?10:7,level:12+Math.floor(k/3),icon:x.icon,
  seconds:21600+k*6*3600,cost:{coin:3600+520*k,wood:5200+760*k,iron:4300+640*k}}))].map(x=>({...x,...tree.get(x.id)!}))
// 练兵一枝：训练的速度、数量、花费，以及高级兵的工期
const drills=`基础练兵=Basic Drill|train|10|4|7|1.5|0|
征兵扩容=Wider Levy|batch|10|5|16|0|1|49
高效征募=Thrifty Muster|thrift|5|7|15|3|1|49
精锐训练=Elite Training|elite|10|10|17|0|2.4|50
军事组织=Military Order|muster|6|11|19|1.5|2.4|50 51
基础练兵·二=Basic Drill II|train|12|13|7|3|2.4|51
征兵扩容·二=Wider Levy II|batch|12|14|16|0|4|52 53
高效征募·二=Thrifty Muster II|thrift|7|15|15|3|4|54 53
精锐训练·二=Elite Training II|elite|15|17|17|.75|5.4|55
军事组织·二=Military Order II|muster|10|18|19|2.25|5.4|55 56`.split('\n').map((l,i)=>{const [name,stat,bonus,level,icon,x,y,needs]=l.split('|'),n=+level
  return {id:'tech'+(49+i),name:pair(name),stat,bonus:+bonus,level:n,icon:'tech'+icon,seconds:Math.round(300*n**2.1),cost:{coin:60*n**2,wood:80*n**2,iron:66*n**2},branch:'drill',at:[+x,+y],needs:needs.split(' ').filter(Boolean).map(k=>'tech'+k)}})
techs.push(...drills)
const learnable=tactics.filter(x=>!x.exclusive&&x.grade!=='良'&&+x.id.slice(5)<=165)
function enemy(level:number,i:number,heroIds=range(3,j=>heroes[(i*7+j*5)%36].id),strength=1){
  const extra=level>=80?2:level>=40?1:0
  const n=24+Math.min(level,72)*17+Math.max(0,level-72)*13
  return {heroIds,formation:formations[i%4].id,level,rank:1,troops:range(3,j=>Math.round((n+j*2)*strength)),
    ...(extra?{skills:range(3,j=>range(extra,k=>learnable[(i*5+j*11+k*17)%learnable.length].id))}:{})}
}
const pools=['特米斯托克利 黄盖 甘宁 孙尚香|周瑜','徐晃 曹仁 夏侯惇 张辽 典韦|曹操','李舜臣 阿基米德 贞德 贝利撒留|织田信长','黄忠 陆逊 姜维 马超|诸葛亮','莱昂尼达 萨拉丁 汉尼拔 凯撒 亚历山大|拿破仑',
  '黄盖 甘宁 程普 庞统 吕蒙|周瑜','颜良 公孙瓒 张郃 高顺 陈宫|袁绍','王平 魏延 严颜 黄月英 法正|姜维','维钦托利 芝诺比娅 斯巴达克斯 布狄卡 西庇阿|汉尼拔','特米斯托克利 拉美西斯二世 阿提拉 帖木儿 居鲁士|莱昂尼达',
  '西庇阿 查理大帝 理查一世 古斯塔夫 威灵顿|凯撒','司马懿 孙策 成吉思汗 亚历山大 居鲁士|吕布'].map(s=>s.split('|').map(named))
// 每章有自己的守将，末关由名将坐镇
function stageHeroes(chapter:number,stage:number){
  const [pool,boss]=pools[chapter-1]
  const pick=[0,1,2].map(j=>pool[(stage+j)%pool.length])
  return stage===8?[boss[0],...pick.slice(0,2)]:pick
}
const campaign=range(96,i=>{
  const chapter=Math.ceil(i/8),stage=(i-1)%8+1,c=chapters[chapter-1],s=c.stages[stage-1]
  const level=i<=40?Math.ceil(i*1.7):28+i
  return {id:'stage'+i,chapter,stage,chapterName:c.name,name:s.name,unlock:[1,4,5,6,8,9,11,12,14,15,17,18][chapter-1],
    enemy:{...enemy(level,i,stageHeroes(chapter,stage),i===64?1.004:1),rank:guardRank([1,4,5,6,8,9,11,12,14,15,17,18][chapter-1]+1)},stamina:4,
    rewards:{xp:125+i*21,shards:2+i%3,ore:1+i%2,food:100+i*12,coin:50+i*7,...(i%4===0?{speedups:1}:{}),...(i>40?{whet:i%2,steel:i%4===0?1:0}:{})} as Record<string,number>,
    first:{tokens:stage===8?4:1,manual:3,...(stage===8?{writ1:2}:{speedups:2}),wood:170+i*35,stone:160+i*35,...(i>40?{steel:2}:{})} as Record<string,number>}
}).map(s=>({...s,rewards:Object.fromEntries(Object.entries(s.rewards).filter(([,n])=>n))}))
const story=chapters.map(c=>({id:c.id,name:c.name,intro:c.intro,stages:c.stages.map(s=>({before:s.before,after:s.after}))}))

const questLines=`重建城池=Rebuild the City|敌军已退，城池残破。先恢复生产，再扩建主城，为收复渡口做准备。=The enemy has pulled back and the city is in ruins. Restore production, then expand the Keep, and prepare to retake the ferry.
修复主城=Repair the Keep|fixKeep|1|city
恢复农田生产=Restore the Farm|farmIn|1|city
恢复伐木生产=Restore the Lumber Camp|forestIn|1|city
查看城池资源=Check your resources|lookStock|1|city
检查仓库储备=Inspect the Storehouse|lookStore|1|city
将主城升至二级=Raise the Keep to level 2|keep|2|city
领取重建奖励=Claim the rebuilding reward|keep|2|city
# 初次出征=First Campaign|城池已经重建。招募武将，编成队伍，去渡口打第一仗。=The city stands again. Recruit a hero, form a team and fight your first battle at the ferry.
在招贤馆招募一次=Recruit once in the Hall of Worthies|draw|1|recruit
编成第一支队伍=Form your first team|team|1|team
通过渡口第一关=Clear the first ferry stage|stage|1|campaign
通过渡口第二关=Clear the second ferry stage|stage|2|campaign
# 出城=Into the World|进入地图，派队伍击败一只野怪。=Enter the map and send a team to defeat a monster.
进入大地图=Enter the world map|enter|1|map
击败一只野怪=Defeat one monster|camp|1|map
为武将提升等级=Level up a hero|level|1|hero
修筑二级城墙=Build the City Wall to level 2|wall|2|city
将主城升至三级=Raise the Keep to level 3|keep|3|city
# 采集物资=Gather resources|派队伍采集物资，回城后入库。=Send a team to gather supplies and bring them home.
完成一次采集=Complete one gathering trip|gather|1|map
通过渡口第三关=Clear the third ferry stage|stage|3|campaign
扩建伐木场至三级=Expand the Lumber Camp to level 3|forest|3|city
修筑三级城墙=Build the City Wall to level 3|wall|3|city
将主城升至四级=Raise the Keep to level 4|keep|4|city
# 加入同盟=Join an Alliance|加入同盟后可以和盟友互助、集结攻城。=Join an alliance to help allies and rally against cities.
加入或创建同盟=Join or found an alliance|join|1|alliance
扩建步兵营至二级=Upgrade the Infantry Camp to level 2|barracks|2|city
完成一次训练=Train soldiers once|train|1|troop
在太史院完成一项研究=Finish one study in the Academy|research|1|tech
将主城升至五级=Raise the Keep to level 5|keep|5|city
# 整军出关=Ready to March|兵书摊满长案。练兵、治学、整队，做完这些，便可走得更远。=Books of war cover the long table. Drill the men, light the academy, order the ranks. Then you may go further.
派出斥候=Send out a scout|scout|1|map
为同盟捐献一次=Donate once to your alliance|donate|1|alliance
锻造一件装备=Forge a piece of gear|forgeCount|1|equip
修筑五级城墙=Build the City Wall to level 5|wall|5|city
通过渡口第五关=Clear the fifth ferry stage|stage|5|campaign
将主城升至六级=Raise the Keep to level 6|keep|6|city
# 备粮修垒=Grain and Walls|四邻皆在观望。高墙未必能退敌，却能让城中百姓睡得安稳。=The neighbours are watching. A high wall may not turn an enemy away, but it lets people sleep.
扩建四级校场=Build the Drill Ground to level 4|drill|4|city
累计完成五次采集=Complete 5 gathering trips|gather|5|map
通过渡口第八关=Clear the eighth ferry stage|stage|8|campaign
将主城升至七级=Raise the Keep to level 7|keep|7|city
将主城升至八级=Raise the Keep to level 8|keep|8|city
# 驻守与进阶=Garrison and Promote|派队驻守盟友主城，并把低级士兵晋升为高级士兵。=Garrison an ally’s Keep and promote low-tier soldiers.
驻守盟友主城或己方城寨=Garrison an ally’s Keep or your stronghold|garrison|1|map
完成一次士兵晋升=Promote soldiers once|corps|1|troop
提升一次战法等级=Improve a tactic once|skill|1|tactic
通过北麓第四关=Clear North Slope stage 4|stage|12|campaign
将主城升至九级=Raise the Keep to level 9|keep|9|city
# 城下会师=Meeting Below the Walls|一城坚固，非一人可破。鼓声起时，看谁与你并肩。=A strong city does not fall to one man. When the drums begin, see who stands beside you.
参与一次集结=Take part in a rally|rally|1|alliance
累计捐献五次=Donate 5 times in total|donate|5|alliance
累计锻造三件装备=Forge 3 pieces of gear in total|forgeCount|3|equip
通过北麓第八关=Clear North Slope stage 8|stage|16|campaign
将主城升至十级=Raise the Keep to level 10|keep|10|city
# 百战砺兵=Tempered by War|旌旗已连成片。能走多远，要看麾下之人磨砺到了几分。=The banners stand in rows now. How far they go depends on how well the people under them have been tempered.
累计完成八次采集=Complete 8 gathering trips|gather|8|map
完成一次武将修为提升=Cultivate a hero once|cultivate|1|hero
累计完成六项研究=Finish 6 studies in total|research|6|tech
通过危城第八关=Clear Rain on the Wall stage 8|stage|24|campaign
将主城升至十二级=Raise the Keep to level 12|keep|12|city
# 万里同风=One Wind, Ten Thousand Li|十年灯火，尽在此役。山河如何落笔，由你来定。=Ten years of lamplight come down to this. How the land is written is for you to decide.
累计完成六次士兵晋升=Promote soldiers 6 times in total|corps|6|troop
累计招募三十次=Recruit 30 times in total|draw|30|recruit
通过江心第八关=Clear Night Crossing stage 8|stage|32|campaign
将主城升至十五级=Raise the Keep to level 15|keep|15|city
通过雁塞第八关=Clear Wild Goose Pass stage 8|stage|40|campaign
# 旧史新火=Old History, New Fire|书吏翻出一箱旧战报。纸上写的都是输赢，字缝里写的是人。=The clerk has found a chest of old battle reports. The lines record who won. Between the lines are people.
重演一场名战=Refight one legendary battle|legend|1|legend
登上百战台五层=Reach floor 5 of the Terrace|tower|5|tower
强化装备三次=Enhance gear 3 times|enhance|3|equip
击败三只野怪=Defeat 3 monsters|camp|3|map
通过赤流第八关=Clear Burning River stage 8|stage|48|campaign
# 擂上知交=Friends Made in the Ring|不打不相识。擂台上的对手，往往比酒桌上的朋友更记得你。=You never know a man until you have fought him. An opponent in the ring remembers you better than a friend at table.
打擂三场=Fight 3 arena bouts|arena|3|arena
升级天赋三次=Upgrade talents 3 times|talent|3|hero
重演五场名战=Refight 5 legendary battles|legend|5|legend
通过官渡第八关=Clear Last Lamp stage 8|stage|56|campaign
将主城升至十六级=Raise the Keep to level 16|keep|16|city
# 军令如山=Orders Like Mountains|盟里的旗越来越多，听令的人也越来越多。令要下得清楚，也要听得明白。=There are more banners in the alliance every day, and more people listening for orders. Give them clearly. Hear them clearly.
响应三次军令=Answer 3 alliance orders|heed|3|alliance
累计参与五次集结=Take part in 5 rallies in total|rally|5|alliance
登上百战台二十层=Reach floor 20 of the Terrace|tower|20|tower
通过栈道第八关=Clear Road in the Clouds stage 8|stage|64|campaign
将主城升至十七级=Raise the Keep to level 17|keep|17|city
# 雪岭回望=Looking Back from the Snow|翻过雪山的人才知道，来路并不比去路平坦。=Only those who have crossed the mountains know that the way back is no easier than the way on.
累计完成二十项研究=Finish 20 studies in total|research|20|tech
强化装备三十次=Enhance gear 30 times|enhance|30|equip
重演十二场名战=Refight 12 legendary battles|legend|12|legend
通过雪岭第八关=Clear The Lone Army stage 8|stage|72|campaign
将主城升至十八级=Raise the Keep to level 18|keep|18|city
# 众志成城=A Wall of People|城墙是石头砌的，守城靠的不是石头。=Walls are made of stone. It is not the stone that holds them.
击败三十只野怪=Defeat 30 monsters|camp|30|map
登上百战台四十层=Reach floor 40 of the Terrace|tower|40|tower
通过关口第八关=Clear The Narrow Pass stage 8|stage|80|campaign
通过平原第八关=Clear Sunset on the Plain stage 8|stage|88|campaign
将主城升至十九级=Raise the Keep to level 19|keep|19|city
# 与诸君共=Together With You All|鼎还在集市中央煮着粥。你走过去，有人递来一只碗。=The cauldron is still in the middle of the market, full of porridge. You walk over, and someone hands you a bowl.
重演二十场名战=Refight 20 legendary battles|legend|20|legend
登上百战台六十层=Reach floor 60 of the Terrace|tower|60|tower
将主城升至二十级=Raise the Keep to level 20|keep|20|city
走完山河同契=Finish The Covenant|stage|96|campaign
累计招募一百次=Recruit 100 times in total|draw|100|recruit`.split('\n# ').map(b=>b.split('\n'))
const questChapters=questLines.map(([head],i)=>{const [name,intro]=head.split('|');return {id:i+1,name:pair(name),intro:pair(intro)}})
// 主线奖励随事而异：营造给物资与加速令，征战给将魂阅历，招募给求贤令，各有所盼；章末另加求贤令
const bounty=(metric:string,amount:number,c:number):Record<string,number>=>{
  const goods={wood:amount,food:amount,iron:amount,stone:amount},haste:Record<string,number>=c<5?{speedups:2+c}:c<10?{writ1:1}:{writ1:3}
  if(ids.includes(metric)){ // 前置建筑也要用料，营造章节多给些
    const n=Math.round(amount*(c<6?1.5:1.2));return {wood:n,food:n,iron:n,stone:n,coin:220+c*100,...haste}
  }
  if(/stage|legend|tower|arena/.test(metric))return {shards:10+c*3,xp:400+c*300,...haste}
  if(/draw|team/.test(metric))return {tokens:2,xp:300+c*150}
  if(/level|cultivate|skill|talent/.test(metric))return {manual:5+c,elixir:4+c*2}
  if(/forge|enhance/.test(metric))return {ore:8+c*3,steel:1+Math.floor(c/3)}
  if(/research|train|corps/.test(metric))return {coin:900+c*500,...haste}
  return {...goods,coin:220+c*100,tokens:1}
}
const rebuild:Record<string,number>[]=[{xp:100},{food:200},{wood:200},{coin:200},{stone:200,iron:200},{xp:200},{wood:3600,food:3600,stone:3600,iron:3600,coin:2600,tokens:2,speedups:2}]
const quests=questLines.flatMap(([,...tasks],c)=>tasks.map((task,i)=>{
  // 编号沿用旧存档：重建一章为 q0，其后各章仍从 q1 数起；旧 q1-1 已并入重建
  const [name,metric,target,goto]=task.split('|'),old=Math.max(1,c),amount=400+old**2*135
  if(!c)return {id:`q0-${i+1}`,chapter:1,chapterName:questChapters[0].name,name:pair(name),metric,target:Number(target),goto,rewards:rebuild[i]}
  return {id:`q${c}-${i+(c===1?2:1)}`,chapter:c+1,chapterName:questChapters[c].name,name:pair(name),metric,target:Number(target),goto,
    rewards:{...bounty(metric,amount,c-1),...(i===tasks.length-1?{tokens:c>6?2:1}:{})}}
}))
const daily={
  online,tasks:names('收取物资=Collect goods|招募武将=Recruit a hero|完成征兵=Train soldiers|升级建筑=Upgrade a building|挑战战役=Fight a battle|提升武将=Level up a hero|研究科技=Finish a study|锻造装备=Forge gear|捐献物资=Donate to the alliance|采集物资=Gather resources|击败野怪=Defeat a monster|登百战台=Climb the Terrace|擂台切磋=Fight in the arena|强化装备=Enhance gear').map((name,i)=>({
    id:'d'+(i+1),name,metric:words('collect draw train build fight level research forgeCount donate gather camp tower arena enhance')[i],target:1,points:20,rewards:{coin:180,elixir:2,manual:2}})),
  chests:range(5,i=>({id:'chest'+i,points:20*i,rewards:[{speedups:3,elixir:4,chest_food:1},{tokens:1,speedups:3},{speedups:5,elixir:8,vigor:1},{tokens:1,writ1:1,haste:1},{tokens:2,writ1:1,elixir:12,stamina:1}][i-1] as Record<string,number>})),
  sign:range(7,i=>({id:'day'+i,rewards:[{tokens:1,speedups:4},{shards:15,elixir:10,chest_stone:1},{tokens:2,writ1:1,yield:1},{manual:12,ore:8,drill:1},{writ1:2,elixir:15,mortar:1},{shards:30,steel:3,recall:1},{tokens:5,writ8:1,truce8:1}][i-1] as Record<string,number>}))
}
const season={days:60,phases:[1,8,31,56].map((day,i)=>({day,name:names('开荒=Settlement|争州=War for the Provinces|逐鹿=Chase for the Throne|结算=Reckoning')[i]})),
  starBase:2,cultivationBase:10,meritPerToken:100,tokensPerCity:3,allianceTechs:names('仓廪有余=Full Granaries|连营互保=Linked Camps|合刃齐攻=Blades Together|轻车熟路=Well-Known Roads|百工攻城=Siegecraft').map((name,i)=>({id:words('harvest guard force march siege')[i],name,bonus:4,maxLevel:10})),cityBonus:3,
  places:[[1,60],[2,45],[3,35],[10,20],[1000,8]].map(([rank,tokens])=>({rank,tokens}))}
const regions=names('霁原=Clearsky|苍陂=Greenbank|云岫=Cloudpeak|临川=Riverside|星野=Starfield|鹤浦=Cranewater|青崖=Bluecliff|镜泽=Mirrormere|南陵=Southmound').map((name,i)=>({id:i+1,name,kind:birth.includes(i+1)?'birth':i===4?'heart':'middle'}))
const perks=words('food:8 wood:8 force:3 guard:3 stone:8 iron:8 mind:3 speed:3 march:8 train:15 siege:15 clinic:15 build:8 gather:15 coin:8 capacity:10 harvest:5')
const cityNames=names('白榆=White Elm|砚城=Inkstone|千帆=Thousand Sails|铜梁=Copperbeam|风鸣=Windsong|东沚=East Isle|石渠=Stonewater|凌霄=Skyreach|晴滩=Sunny Shoals|临渚=Isletside|明阙=Bright Gate|柳汀=Willowbank|惊涛=Breakers|远岑=Farpeak|谷雨=Spring Rain|长亭=Long Pavilion|月潭=Moonpool|落霞=Afterglow|海棠=Crabapple|听松=Listening Pines|沉璧=Sunken Jade|白鹭=Egret|青崧=Green Summit|丹枫=Red Maple|玉衡=Jade Sight|平芜=Level Green|归雁=Homing Geese|寒汀=Cold Shore|流萤=Fireflies|乌衣=Black Robes|栖梧=Phoenix Tree|双溪=Twin Brooks|北斗=Northern Dipper|南薰=South Wind|承露=Dew Terrace|永宁=Lasting Peace|天衡=Tianheng')
const gateNames=names('鸣沙关=Singing Sands Gate|断云关=Broken Cloud Gate|虎跳关=Tiger Leap Gate|雁回关=Returning Geese Gate|金锁关=Golden Lock Gate|石门关=Stone Door Gate|落星关=Fallen Star Gate|玄岭关=Dark Ridge Gate|苍龙关=Azure Dragon Gate|白马关=White Horse Gate|铁瓮关=Iron Urn Gate|青泥关=Blue Mud Gate|伏牛关=Crouching Ox Gate|剪江关=River Shears Gate|烟萝关=Misty Vine Gate|赤壤关=Red Earth Gate|双阙关=Twin Tower Gate|飞狐关=Flying Fox Gate|冷泉关=Cold Spring Gate|望乡关=Homeward Gate|鹰愁关=Eagle Sorrow Gate|百丈关=Hundred Fathom Gate|风陵关=Wind Tomb Gate|月牙关=Crescent Gate')
// 城防与守军随档次加重，守军品阶与届时城主相当；逐支击破守军，方能动摇城防
const wallOf=[0,1600,6000,16000,34000,64000]
const garrison=(tier:number,i:number)=>range(tier,k=>({...enemy(tier*13+(k-1)*2,i+k-1),rank:[2,4,6,8,10][tier-1]}))
// 每州四城，越近中原档次越高；王畿四辅拱卫天衡
const sites=range(9,id=>{
  const x0=(id-1)%3*50,y0=Math.floor((id-1)/3)*50,kind=birth.includes(id)?[1,1,1,2]:id===5?[4,4,4,4]:[2,3,3,4]
  const spots=[[12,13],[37,11],[13,38],[38,37]].map(([x,y],j)=>[x0+x+(id*3+j)%3-1,y0+y+(id*5+j*2)%3-1])
  const far=([x,y]:number[])=>Math.hypot(x-N/2,y-N/2)
  return spots.sort((a,b)=>far(b)-far(a)).map(([x,y],j)=>({x,y,tier:kind[j]}))
}).flat().concat({x:N/2,y:N/2,tier:5})
const cities=sites.map(({x,y,tier},i)=>{
  const [stat,value]=perks[i%perks.length].split(':'),waves=garrison(tier,i)
  return {id:'c'+(i+1),kind:'city',name:cityNames[i],...point(y*N+x),tier,enemy:waves[0],waves,hp:wallOf[tier],perk:{stat,value:Math.round(+value*(tier>3?1.5:1))}}
})
const terrain=words('plain forest mountain river pass')
for(const [i,g] of gates.entries()){
  const tier=gateTiers[i],waves=garrison(tier,i+7),id='g'+(i+1)
  cities.push({id,kind:'gate',name:gateNames[i],...point(g),tier,enemy:waves[0],waves,hp:Math.round(wallOf[tier]*.7),perk:{stat:'',value:0}})
}
const tiles=chart(731563,cities)
// 同级守军强度沿用旧配置。
const mapFoe=(level:number,k:number)=>{
  const e=enemy([2,8,16,25,35,46,57,68][level-1],level*6+k,range(3,j=>heroes.filter(h=>level>5||h.quality==='良'||h.quality==='优')[(level*17+k*23+j*31)%60].id))
  const troops=e.troops.map(n=>Math.round(n*(1+level*.04)))
  return {...e,rank:[1,1,1,1,2,4,6,8][level-1],troops}
}
const map={width:N,height:N,seed:731563,regions,terrain:names('平原=Plain|森林=Forest|山岭=Mountains|河流=River|关隘=Pass').map((name,i)=>({id:terrain[i],name})),cities,tiles,
  guards:range(8,i=>({level:i,enemy:mapFoe(i,0),foes:range(6,k=>mapFoe(i,k))})),secondsPerStep:15,protectionHours:48,rallySeconds:120,rallyWaits:[120,600,1800,3600],realmCap:200,gateSpeed:{each:5,max:25},garrisonBonus:15,birth}
// 百战台：层数越高越强，逢十为名将镇层
const floors=range(tower.floors,i=>({floor:i,enemy:{...enemy(8+Math.round(i*1.35),i+3,pickHeroes(heroes.slice(0,100),range(3,j=>i*13+j*29)),i===70?.982:1),rank:floorRank(i)},
  rewards:(i%10===0?{tokens:3,steel:4,shards:25,writ1:1}:i%5===0?{shards:12,whet:3,speedups:3}:{xp:200+i*30,coin:120+i*12,ore:1+i%3}) as Record<string,number>}))
const legendList=legends.map((x,i)=>({...x,stamina:8,unlock:Math.min(20,6+Math.floor(i/2)),enemy:{...enemy(x.level,i,x.heroIds,i===11?1.005:1),rank:guardRank(Math.min(20,6+Math.floor(i/2))),formation:x.formation},
  rewards:{xp:900+i*90,shards:6,coin:300+i*40} as Record<string,number>,first:{tokens:2,writ1:1,shards:20,steel:3,manual:8} as Record<string,number>}))
export const catalog={buildings,heroes,tactics,bonds,formations,troops,camps,equipment,techs,campaign,story:{cast,chapters:story},legends:legendList,quests,questChapters,daily,achievements,events,fest,weekly,pass,trends,
  gacha,pools:recruitPools,map,season,war,items,grounds,logistics,mall,skins,tower:{...tower,floors},arena,shops:{list:shops,wares:[...wares,...tactics.filter(x=>x.source==='shop'||x.source==='arena').map(x=>({id:'book'+x.id,shop:x.source==='shop'?'guild':'arena',gives:{} as Record<string,number>,tactic:x.id,
    cost:(x.source==='shop'?{honor:x.grade==='绝'?1800:1000}:{laurel:1500}) as Record<string,number>,limit:1,period:'week'}))]},talents,gear:{slots,sets,affixes,rules:gearRules},labels:{...labels,coupon:'点券'} as Record<string,string>,
  rules:{starters,affinity,engineers:engineers.map(named),training:{batch:200,tierHeal:.25,elite:7},gate:{map:2,quest:2,alliance:4},ruin:{stock:{food:300,wood:300,stone:600,iron:400,coin:800},harvest:600},militiaFloor:240,levelXp:65,starShards:30,cultivationElixir:3,learnManual:5,upgradeManual:3,upgradeCoin:75,allianceCost:500,donationLimit:10,allianceResearch:600,staminaCap:120,staminaSeconds:300,queues:2,heat:[1.3,.26],writs:[{id:'speedups',seconds:300},{id:'writ1',seconds:3600},{id:'writ8',seconds:28800}],freeSeconds:300,helpShare:.01,healFood:1,levelCap:60,starCap:5,cultivationCap:100,donation:300,helpSeconds:60,helpLimit:10,
    station:{buildings:[{id:'farm',resource:'food',stat:'train'},{id:'forest',resource:'wood',stat:'build'},{id:'quarry',resource:'stone',stat:'wall'},{id:'mine',resource:'iron',stat:'forge'},{id:'houses',resource:'coin',stat:'clinic'}],camps:camps.map(c=>c.id),camp:{match:8,batch:.5},
      output:{base:5,max:40,qualityStep:3,levelsPerPoint:4,starStep:2},city:{base:2,max:10},
      civic:{names:{food:'务农',wood:'伐木',stone:'采石',iron:'采矿',coin:'理财',all:'治政'},single:[15,18,20,23,25],all:[8,9,10,12,13],starStep:1},
      bubble:{realSeconds:20,gameSeconds:1200,nearFull:.85,collectAll:3}},
    vigor:{cap:100,seconds:150,cost:20,rookie:10},chainBonus:15,breakAt:75,breakLoss:15,talentEvery:5},
  lang:{en}}
t('山河同契','The Covenant')
if(import.meta.main) writeFileSync(new URL('../../client/lang.json',import.meta.url),JSON.stringify({en}))
if(import.meta.main) for(const [id,value] of Object.entries(catalog)){
  writeFileSync(new URL('../../shared/'+id+'.json',import.meta.url),JSON.stringify(value,null,id==='map'||id==='lang'?0:2)+'\n')
}

// 新战法暂借相近战法的系数。待重新拟合；已拟合的数值不覆盖。
if(import.meta.main){
  const file=new URL('../../shared/power.json',import.meta.url)
  const model=JSON.parse(readFileSync(file,'utf8'))
  const estimates={skill208:'skill69',skill209:'skill71',skill210:'skill13',skill211:'skill77',skill212:'skill115',skill213:'skill99'}
  for(const [key,near] of Object.entries(estimates))model.tactics[key]??=model.tactics[near]
  writeFileSync(file,JSON.stringify(model,null,1)+'\n')
}

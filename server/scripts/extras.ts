// 日常、活动、成就、商店、同盟建筑与赛季册。
import {pair,t} from './lang.ts'
import {buffCap,hurry,parting,relocate,truce} from './items.ts'
const range=<T>(n:number,f:(i:number)=>T)=>Array.from({length:n},(_,i)=>f(i+1))
type Amounts=Record<string,number>

export const labels=Object.fromEntries(`food|粮食=Grain
wood|木材=Timber
stone|石料=Stone
iron|铁矿=Iron
coin|铜钱=Coin
tokens|求贤令=Recruit Writ
shards|通用将魂=Hero Soul
manual|兵书残页=War Manual Page
xp|阅历=Experience
elixir|砺心丹=Tempering Pill
ore|锻钢=Forged Steel
speedups|加速令·五分=Speed Writ (5m)
writ1|加速令·一时=Speed Writ (1h)
writ8|加速令·八时=Speed Writ (8h)
steel|玄铁=Meteoric Iron
whet|砥石=Whetstone
honor|盟勋=Alliance Honour
laurel|擂勋=Arena Laurel
force|武力=Might
mind|谋略=Wit
guard|统率=Command
speed|速度=Speed
normal|普攻伤害=Normal attack
skill|战法伤害=Tactic damage
first|首回合伤害=First-round damage
reduce|受伤减免=Damage reduction
burn|持续伤害=Damage over time
heal|治疗与护盾=Healing and shields
shield|护盾=Shields
leech|攻击回复=Attack recovery
thorns|反弹伤害=Reflected damage
morale|初始战意=Opening Morale
siege|攻城值=Siege power
march|行军速度=March speed
train|征兵速度=Training speed
clinic|疗伤速度=Treatment speed
build|营建速度=Building speed
gather|据点所得=Camp spoils
harvest|资源产出=Resource output
capacity|仓储上限=Storage cap
leader|盟主=Leader
deputy|副盟主=Deputy
officer|官员=Officer
member|成员=Member`.split('\n').map(l=>{const [k,v]=l.split('|');return [k,pair(v)]}))

// 限时活动：三日一轮，三档目标
export const events=`鼓角连营=Drums Over the Camps|fight|4 10 20
匠心筑城=Builders' Days|build|3 6 10
访贤山野=Search for Talent|draw|2 6 12
炉火照天=Furnace Nights|enhance|2 6 12
群盗如毛=Bandit Season|camp|2 5 9
书声彻夜=Lamps in the Academy|research|1 2 4
沙场点兵=Muster on the Plain|trainCount|1000 4000 10000
百战登台=Climb the Terrace|tower|2 5 10
以武会友=Friends by the Sword|arena|3 8 14
旧史重温=Old Battles Again|legend|1 3 5`.split('\n').map((l,i)=>{
  const [name,metric,goals]=l.split('|')
  return {id:'event'+(i+1),name:pair(name),metric,days:3,tiers:goals.split(' ').map((n,k)=>({target:+n,rewards:[
    {speedups:6,manual:10,chest_wood:1},{tokens:2,writ1:2,shards:15,haste:1},{tokens:4,writ8:1,shards:30,honor:60,vigor:1}][k] as Amounts}))}
})
export const weekly=`登城巡视七次=Collect goods 7 times|collect|7|yield:1
出战二十五次=Fight 25 battles|fight|25|vigor:2
征兵两千人=Train 2,000 soldiers|trainCount|2000|drill:1
清剿据点十处=Clear 10 camps|camp|10|haste:2
捐献二十次=Donate 20 times|donate|20|chest_coin:1
领命十次=Answer 10 alliance orders|heed|10|recall:1
打擂十二场=Fight 12 arena bouts|arena|12|stamina:1
强化装备八次=Enhance gear 8 times|enhance|8|chest_iron:1
屯田十次=Farm the land 10 times|farm|10|chest_food:2
练兵八次=Drill 8 times|drill|8|veil:1`.split('\n').map((l,i)=>{
  const [name,metric,target,gift]=l.split('|'),[g,n]=gift.split(':')
  return {id:'w'+(i+1),name:pair(name),metric,target:+target,points:60,rewards:{writ1:1,coin:1200,shards:12,steel:2,[g]:+n} as Amounts}
})
// 岁功册：全部免费，活跃即得
export const pass={step:100,levels:range(50,i=>({level:i,rewards:(i%10===0?{tokens:8,writ8:1,steel:6,shards:40,move_any:1}:i%5===0?{tokens:3,writ1:3,shards:20,truce24:1}:
  [{speedups:4},{manual:6},{ore:8},{elixir:12}][i%4]) as Amounts}))}

const tiers=(name:string,metric:string,goals:number[])=>({name,metric,goals})
const numerals=['一','二','三','四','五'],roman=['I','II','III','IV','V']
const legacy=`初营新筑=First Foundations|build|5
百堵皆兴=A Hundred Walls|build|60
千门万户=Ten Thousand Doors|build|180
初访贤士=First Visitor|draw|10
群英荟萃=Gathering of Heroes|draw|100
天下归心=The Realm Comes to You|draw|300
初试锋芒=First Blood|stage|8
帷幄之间=Behind the Curtain Walls|stage|20
尽阅关山=Every Pass and Peak|stage|40
初辟田土=First Field|occupy|3
开疆之志=Eyes on the Horizon|occupy|20
阡陌相连=Field Beside Field|occupy|60
炉火初燃=First Sparks|forgeCount|1
锻火不息=The Forge Never Cools|forgeCount|12
将星初升=A Star Rises|star|1
群星在野=Stars Over the Plain|star|20
砺心如磨=Heart on the Whetstone|cultivate|30
通晓百家=Master of the Hundred Schools|research|24
兵临城下=At the Gates|rally|1
同舟共济=In the Same Boat|donate|50`
const more=[
  tiers('旧史新读=History Reread','legend',[1,6,12,18,24]),tiers('高台百尺=The High Terrace','tower',[5,20,45,70,100]),tiers('擂上春秋=Seasons in the Arena','arena',[5,30,100,250,500]),
  tiers('荡寇=Bane of Bandits','camp',[5,30,100,250,600]),tiers('千锤=A Thousand Hammers','enhance',[5,30,100,250,500]),tiers('易筋=New Edge','reforge',[1,10,30,80,200]),
  tiers('令行禁止=As Ordered','heed',[3,20,60,150,400]),tiers('破城=Breaker of Cities','capture',[1,5,15,40,80]),tiers('守土=Hold the Line','defend',[1,10,30,80,200]),
  tiers('夺地=Contested Ground','seize',[1,10,40,100,250]),tiers('筑垒=Rampart Builder','raise',[1,5,15,30,60]),tiers('拔寨=Down Come the Stakes','raze',[1,5,15,40,80]),
  tiers('百战=A Hundred Fights','fight',[20,100,300,800,2000]),tiers('斩获=The Tally of the Field','kills',[1e4,1e5,5e5,2e6,1e7].map(Number)),tiers('山河同契=The Covenant','stage',[48,60,72,84,96]),
  tiers('将路=The General\'s Road','talent',[1,10,30,60,120]),tiers('岁功=Work of the Year','passLevel',[5,20,50,100,200]),
  tiers('躬耕=Hands in the Soil','farm',[3,20,60,150,400]),tiers('演兵=Drill Without Rest','drill',[3,20,60,150,400]),tiers('武勋=Marks of Valour','valor',[500,5000,20000,60000,200000]),
  tiers('叩关=Knocking at the Gate','batter',[1,5,20,60,150]),tiers('义师=Friends at the Wall','relieve',[1,3,8,20,50])
]
// 部分成就另赠道具：初成者一份，久功者一份
const feats:Record<string,Amounts[]>={build:[{mortar:1},{mortar:3}],occupy:[{haste:1},{move_wild:1}],defend:[{truce8:1},{truce24:1}],batter:[{vigor:1},{recall:2}],camp:[{haste:1},{stamina:2}],rally:[{haste:2},{haste:3}],relieve:[{move_ally:1},{truce24:1}]}
export const achievements=[
  ...legacy.split('\n').map(l=>{const [name,metric,target]=l.split('|');return {name:pair(name),metric,target:+target}}),
  ...more.flatMap(x=>{const [a,b]=x.name.split('=');return x.goals.map((target,i)=>({name:t(`${a}·${numerals[i]}`,`${b} ${roman[i]}`),metric:x.metric,target}))})
].map((a,i)=>({id:'a'+(i+1),...a,rewards:{tokens:1+i%3,shards:15+i%3*15,...feats[a.metric]?.[+a.target<10?0:1]} as Amounts}))

// 商店：货币、限购周期。mystery 类由客户端直接显示所得
const goods=(shop:string,text:string)=>text.split('\n').map((l,i)=>{
  const [gives,cost,limit,period]=l.split('|')
  const amounts=(s:string)=>Object.fromEntries(s.split(' ').map(x=>{const [k,n]=x.split(':');return [k,+n]})) as Amounts
  return {id:shop+(i+1),shop,gives:amounts(gives),tactic:'',cost:amounts(cost),limit:+limit,period}
})
export const shops=[{id:'guild',name:pair('同盟军需=Alliance Stores'),currency:'honor'},{id:'arena',name:pair('擂台兑换=Arena Exchange'),currency:'laurel'},{id:'market',name:pair('行商=Travelling Merchant'),currency:'coin'}]
export const wares=[
  ...goods('guild',`shards:10|honor:120|5|week
tokens:1|honor:150|5|week
manual:10|honor:80|5|week
steel:3|honor:180|4|week
whet:3|honor:120|5|week
elixir:10|honor:60|7|week
writ1:1|honor:90|7|week
writ8:1|honor:480|2|week
truce8:1|honor:300|1|week
truce24:1|honor:750|1|week
move_wild:1|honor:200|1|week
move_ally:1|honor:350|1|week
move_any:1|honor:800|1|week
haste:1|honor:60|5|week
recall:1|honor:90|3|week
yield:1|honor:80|3|week
mortar:1|honor:70|4|week
veil:1|honor:90|2|week`),
  ...goods('arena',`shards:10|laurel:80|6|week
tokens:1|laurel:100|6|week
steel:3|laurel:120|5|week
whet:4|laurel:90|5|week
xp:2000|laurel:40|10|week
elixir:15|laurel:60|7|week
vigor:1|laurel:60|5|week
stamina:1|laurel:80|3|week
drill:1|laurel:80|3|week`),
  ...goods('market',`wood:1500|coin:300|3|day
iron:1500|coin:300|3|day
food:1500|coin:300|3|day
stone:1500|coin:300|3|day
ore:6|coin:900|3|day
manual:4|coin:700|2|day
speedups:3|coin:900|2|day
whet:1|coin:1200|1|day
rename:1|coin:6000|1|week`)
]

// 同盟建筑。range 为作用半径，limit 为全盟数量上限
export const structures=`fort|要塞=Fortress|9000|1800|3600|12|4|盟友可由此出兵，近处作战不受断粮之苦。=Allies may march from here, and fight nearby without supply trouble.
depot|粮台=Supply Depot|5000|1200|2000|14|6|把粮道向前延伸。粮台一失，前方诸军战力大减。=Carries the supply line forward. Lose it and every army beyond it weakens.
beacon|烽燧=Beacon|2500|600|1200|9|8|敌军逼近时点火示警，全盟皆知。=Lights when hostile armies draw near. The whole alliance is warned.
barricade|拒马=Barricade|1500|300|1500|2|12|敌军经过时步履维艰，行军大为迟缓。=Hostile armies passing close by are slowed to a crawl.
works|器械营=Siege Works|7000|1500|2400|10|3|附近的攻城战，攻城值提高四成。=Raises siege power by 40% in battles nearby.`.split('\n').map(l=>{
  const [id,name,cost,seconds,hp,radius,limit,note]=l.split('|')
  return {id,name:pair(name),cost:+cost,seconds:+seconds,hp:+hp,range:+radius,limit:+limit,note:pair(note)}
})
export const engines=`none|轻装=Light Order|0||不带器械，说走就走。=No engines. Quick to leave.
ram|冲车=Battering Ram|900|siege:60|攻城值+60%。=Siege power +60%.
ladder|云梯=Scaling Ladders|700|first:25,morale:10|首回合伤害+25%，初始战意+10。=First-round damage +25%, opening Morale +10.
catapult|投石车=Catapults|1200|crack:18|守军统率-18%。=Defenders' Command -18%.`.split('\n').map(l=>{
  const [id,name,cost,mods,note]=l.split('|')
  return {id,name:pair(name),cost:+cost,mods:Object.fromEntries(mods.split(',').filter(Boolean).map(x=>{const [k,v]=x.split(':');return [k,+v]})) as Amounts,note:pair(note)}
})
export const orders=`attack|进攻=Attack|contest siege raze
defend|驻防=Defend|garrison relieve
gather|会合=Assemble|garrison occupy farm drill
clear|清剿=Clear Out|raid sweep
scout|侦察=Scout|scout`.split('\n').map(l=>{const [id,name,actions]=l.split('|');return {id,name:pair(name),actions:actions.split(' ')}})
export const camps=`bandit|山寨=Bandit Hideout|xp:160 steel:.25 ore:1 haste:.02 chest_iron:.03|占山为王的溃兵，抢来的东西堆了半山。=Deserters who made themselves kings of a hill. Half of it is stolen goods.
caravan|遇劫商队=Robbed Caravan|coin:220 tokens:.18 whet:.2 vigor:.02 chest_coin:.03|替他们赶走强人，掌柜自有重谢。=Drive off the robbers and the merchants will be generous.
ruins|残碑旧垒=Broken Stones|manual:.8 shards:.9 elixir:1 mortar:.02 veil:.015|前朝的营垒，地下还埋着没来得及带走的东西。=A camp of the old dynasty. Things were buried here in a hurry.`.split('\n').map(l=>{
  const [id,name,loot,note]=l.split('|')
  return {id,name:pair(name),loot:Object.fromEntries(loot.split(' ').map(x=>{const [k,v]=x.split(':');return [k,+v]})) as Amounts,note:pair(note)}
})
// 私人营建：分城可练兵屯粮、扩充领地；营寨是前线落脚处
export const holds=[
  {id:'branch',name:pair('分城=Branch City'),keep:[10,15],level:3,maxLevel:5,cost:{wood:9000,stone:9000,iron:6000,coin:3000} as Amounts,seconds:7200,hp:4000,range:12,land:5,coin:300,guard:6,
    note:pair('第二座家。可驻兵补员，每级领地上限+5、每时铜钱+300，并多带一支队伍。=A second home. Teams can station and refill here. Each level adds 5 to the land limit and 300 coins an hour, and the city lets you field one more team.')},
  {id:'stockade',name:pair('营寨=Stockade'),keep:[7,9,12,16],level:1,maxLevel:1,cost:{wood:1800,stone:1500,iron:900} as Amounts,seconds:900,hp:1800,range:8,land:0,coin:0,guard:4,
    note:pair('前线落脚处。队伍可在此驻扎、补员、再出发，八格之内不愁粮草。=A foothold at the front. Teams can camp here, refill and march again. Supplies reach eight tiles around it.')}
]
// 天下大势：全区同心推进，依次揭开；期限内达成则人人有赏，部分大势可提前开放高档城池
export const trends=`开荒拓土=Breaking New Ground|lands|3|40|4|0|荒野初辟，处处要人。让炊烟连成一片。=The wild is newly opened and needs hands everywhere. Let the cooking smoke join up.|tokens:3 manual:10
群寇荡平=The Bandits Scattered|camps|2|30|7|2|道路不靖，商旅不行。先把强人赶出山林。=The roads are unsafe and no merchant will travel. Drive the robbers from the woods first.|tokens:3 steel:3
百城易帜=New Flags on Old Walls|cities|.08|4|14|0|城头换了旗，城里的人还要过日子。=The flags change above the walls. The people inside still have to live.|tokens:4 shards:20
雄关在握=Hands on the Gates|gates|0|8|20|3|得一关，便得半州的来去。=Hold one gate and you hold half a province's coming and going.|tokens:4 steel:5
烽火连天=Beacons to the Sky|kills|1500|60000|27|0|这一年，家家都有人没能回来。=That year, every house had someone who did not come home.|tokens:5 shards:30 truce72:1
膏腴之地=The Fat of the Land|rich|.8|30|33|4|好地不会自己等人，守得住才算数。=Good land waits for no one. It is yours when you can hold it.|tokens:5 steel:6
四辅归心=The Four Pillars|great|0|3|44|5|王畿四辅，是最后一道门槛。=The four cities of the heartland are the last threshold.|tokens:6 shards:40
问鼎天衡=The Question at Tianheng|throne|0|1|56|0|鼎有多重，要亲手去量。=How heavy is the cauldron? You must weigh it with your own hands.|tokens:10 shards:60 steel:10`.split('\n').map((l,i)=>{
  const [name,metric,per,least,day,opens,intro,gift]=l.split('|')
  return {id:'w'+(i+1),name:pair(name),metric,per:+per,least:+least,day:+day,opens:+opens,intro:pair(intro),
    rewards:Object.fromEntries(gift.split(' ').map(x=>{const [k,v]=x.split(':');return [k,+v]})) as Amounts}
})
// 地利：回放是什么景，便按什么规则。只作用于开局，势均力敌时约值一成胜率（scripts/grounds.ts 可验）。side 0 攻 1 守，troop 为兵种，皆缺则人人有份；step 为行军用时倍数
export const grounds={step:{forest:1.3,river:1.6} as Amounts,
  list:`plain|平野=Open Fields|一马平川，两军各凭本事。=Flat ground. Neither side has an edge.|
steppe|旱原=Dry Plains|天高地阔，正好纵马。=Wide open country, made for horses.|gallop,,horse,first:12,骑兵首回合伤害+12%=Cavalry first-round damage +12%
wood|林间=Woodland|林深树密，利于伏击，马队难以展开。=Thick woods favour an ambush and break up cavalry.|ambush,1,,first:8,守方首回合伤害+8%=Defender first-round damage +8%;tangle,,horse,first:-8,骑兵首回合伤害-8%=Cavalry first-round damage -8%
rock|山前=Foothills|居高临下，箭矢及远。=Arrows fly further from high ground.|height,,bow,first:12,弓兵首回合伤害+12%=Archer first-round damage +12%
river|水畔=Riverside|涉水仰攻，立足不稳。=Attackers must wade in and fight for a footing.|ford,0,,first:-8,攻方首回合伤害-8%=Attacker first-round damage -8%
wall|城下=Under the Walls|背城而战，守者心安。=Defenders fight with their walls behind them.|rampart,1,,morale:10,守方初始战意+10=Defender opening Morale +10`.split('\n').map(l=>{
    const [id,name,note,rules]=l.split('|')
    return {id,name:pair(name),note:pair(note),rules:rules.split(';').filter(Boolean).map(x=>{
      const [id,side,troop,mods,text]=x.split(',')
      return {id,...(side?{side:+side}:{}),...(troop?{troop}:{}),mods:Object.fromEntries(mods.split(' ').map(m=>{const [k,v]=m.split(':');return [k,+v]})) as Amounts,text:pair(text)} as {id:string,side?:number,troop?:string,mods:Amounts,text:string}
    })}
  })}
export const war={
  structures,engines,orders,camps,campCount:200,campHours:8,campStamina:5,
  groups:5,maxOrders:12,orderHours:12,orderHonor:40,
  warCost:3000,warPrepHours:1,warHours:48,breakHours:12,maxPacts:3,maxWars:3,
  supplyRange:12,cityRange:12,supplyStep:2,supplyMax:30,slow:3,
  tributeHour:[0,40,120,240,400,900],pointsHour:[0,1,3,7,14,36],grandEvery:3,
  score:{win:3,tile:5,raze:40,city:200},honor:{donate:20,win:6,rally:30,capture:80},rallyCap:30,
  // 攻城：须先占城郊几块地才算叩开城门；守军与城防多久复原
  suburbs:[0,1,2,3,3,4],waveMinutes:30,cityRegen:8,
  // 主城城防、臣服与坚守
  home:{base:4000,perLevel:600,regen:6,loot:10,vassalHours:24,calmHours:8,levy:10,tribute:500,ransom:1500,relieveLevel:5},
  brace:{prepMinutes:30,hours:4,restHours:20},
  truce,relocate,hurry,buffCap,parting,
  move:{coin:300,hours:24},wander:{days:7,relief:800},
  holds,
  work:{farm:{seconds:1800,hours:3},drill:{seconds:1200,xp:150},maxTimes:5},
  // 铺路：至多几格；守军每级平方折算几格路；所余兵力不足起程时几成便止步；预演次数
  pave:{max:12,guard:.1,least:.35,trials:16},
  maxDelayHours:12,routes:{limit:8,points:12,hours:24},
  // 武勋：与人交战即得，胜败皆计，按周领赏
  valor:[[100,{tokens:1,elixir:5}],[400,{tokens:2,shards:15,vigor:2}],[1200,{tokens:3,steel:3,shards:20,haste:3}],[3000,{tokens:4,steel:5,shards:30,recall:2}],[8000,{tokens:6,steel:8,shards:50,move_any:1}]].map(([need,rewards])=>({need:need as number,rewards:rewards as Amounts}))
}
export const tower={floors:100,stamina:2}
export const arena={attempts:5,reach:12,floorSize:60,
  daily:[[1,200],[3,170],[10,140],[30,110],[60,80],[100,60],[1e6,40]].map(([rank,laurel])=>({rank,laurel}))}

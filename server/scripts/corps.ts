// 兵种进阶：四系各八阶，五阶起分两支。名号与来历皆自拟；画件见 client/art/corps。
import {t} from './lang.ts'
const both=(s:string)=>{const [a,b]=s.split('=');return t(a,b)}
const cards=(s:string)=>s.trim().split('\n').map(l=>{const [name,note]=l.split('|');return {name:both(name),note:both(note)}})
type Mods=Record<string,number>
const branch=(id:string,head:string,trait:string,mods:Mods,list:string,march=0)=>({id,name:both(head),trait:both(trait),mods,march,ranks:cards(list)})
// 进阶门槛与花费。techs 为各系三、五、七阶所需的科技
const KEEP=[1,5,7,9,11,13,15,17],SECONDS=[0,600,3600,10800,28800,57600,108000,172800],IRON=[0,1500,4500,9500,17000,27000,40000,56000],ORE=[0,4,8,14,22,32,44,60],STEEL=[0,0,0,3,6,10,15,22]
const line=(id:string,aid:string,techs:string[],list:string,branches:ReturnType<typeof branch>[])=>({id,ranks:cards(list),branches,
 steps:KEEP.map((keep,i)=>({rank:i+1,keep,barracks:Math.max(1,keep-2),tech:i%2||i<2?null:techs[i/2-1],seconds:SECONDS[i],
  cost:(i?{iron:IRON[i],[aid]:Math.round(IRON[i]*.7),coin:Math.round(IRON[i]*.4),ore:ORE[i],...(STEEL[i]?{steel:STEEL[i]}:{})}:{}) as Record<string,number>}))})
export const corps={
 // 每进一阶，武、谋、统各增此百分比（与科技等相乘）；split 起分支，另开一支按此折价
 step:2.5,split:5,second:.5,
 lines:[
 line('shield','stone',['tech9','tech19','tech31'],`
团牌手=Round Shields|门板锯下半扇，钉两道藤条，便是乡里的第一面盾。=Half a door and two loops of vine: the village's first shield.
蒙皮盾=Hide Shields|生牛皮浸过桐油，箭头扎上去只留一个白点。=Rawhide soaked in tung oil. Arrows leave only a pale dot.
铁沿盾=Iron-Rim Shields|盾沿包铁，既挡刀，也砸人。=Rimmed with iron, it stops a blade and breaks a nose.
方楯营=Tower Shields|楯高及肩，立起来便是一堵会走的墙。=Shoulder-high boards. Stood upright, they are a wall that walks.`,[
  branch('a','坚壁=Bulwark','受到的伤害 -5%=Damage taken -5%',{reduce:5},`
叠楯营=Stacked Shields|前排蹲，后排立，两层楯叠作鱼鳞。=Front rank kneels, rear rank stands, shields lapped like scales.
负土营=Earth Bearers|人人背一袋土，走到哪里，哪里就有营垒。=Every man carries a sack of earth. Where they halt, there is a rampart.
重楯卫=Heavy Pavises|楯重四十斤，持楯者三年不许退一步。=Forty pounds of shield, and three years' vow never to step back.
镇岳卫=Mountain Wardens|敌将说，那不是一支军，是山脚挪到了阵前。=“That was no army,” said the enemy, “the mountain had moved.”`),
  branch('b','回锋=Riposte','所受伤害的 6% 反还来敌=Returns 6% of damage taken',{thorns:6},`
藏锋盾=Hidden Edges|盾后藏短刀，等你砍完这一下。=A short blade waits behind the shield until your swing is spent.
钩镶手=Hook Bucklers|上下两钩锁住来刃，中间一尺刺直取面门。=Two hooks lock the blade; the spike between them does the rest.
断刃卫=Blade Breakers|营门口挂着一排断刀，都是来客留下的。=A row of broken swords hangs at their gate, left by visitors.
回澜卫=Backwash Guard|浪头打得越急，退回去时卷走的越多。=The harder the wave strikes, the more it drags away.`)]),
 line('spear','wood',['tech7','tech17','tech32'],`
竹枪手=Bamboo Spears|后山砍竹，火上烤硬，天亮前人手一杆。=Cut on the back hill, hardened over fire, one each by dawn.
铁锥枪=Iron Points|枪头三棱，拔出来比扎进去还疼。=A three-edged point that hurts more coming out.
长槊手=Long Lances|一丈八尺，先学会走路不绊着自己。=Eighteen feet long. Lesson one: do not trip over it.
列枪营=Ranked Spears|百枪齐放，只听得见一声。=A hundred spears drop, and you hear a single sound.`,[
  branch('a','登垒=Stormers','首回合伤害 +10%，攻城值 +10%=First-round damage +10%, siege +10%',{first:10,siege:10},`
攀堞手=Wall Climbers|短枪衔在口中，两手留给城墙。=A short spear in the teeth leaves both hands for the wall.
夺门营=Gate Takers|城门开一道缝，他们便算进去了。=If the gate opens a crack, consider them inside.
破垒营=Rampart Breakers|每人腰间一枚旧城砖，是上一座城的。=Each wears a brick at the belt, from the last city.
开城锐士=City Openers|鼓未三通，城头已换了旗。=Before the third drumroll, the flag above had changed.`),
  branch('b','拒骑=Horsebane','对骑兵的克制伤害再 +10%，普攻伤害 +3%=Bonus vs cavalry +10%, basic attack damage +3%',{counter:10,normal:3},`
拒马枪=Braced Spears|枪尾抵进土里，剩下的交给来马。=Butt in the ground; let the horse do the rest.
绊索营=Tripline Camp|枪林之前三十步，草里埋着绳。=Thirty paces before the spears, there is rope in the grass.
断蹄营=Hoof Breakers|营中不许养马，怕夜里听了心软。=No horses in this camp. Hearing them at night softens the heart.
枪林卫=Forest of Spears|骑将勒马回望：那片林子，昨日还没有。=The rider reined in. That forest was not there yesterday.`)]),
 line('bow','wood',['tech8','tech18','tech33'],`
猎弓手=Hunting Bows|昨日射兔的弓，今日对准了人。=Yesterday the bow was for rabbits.
角弓手=Horn Bows|牛角贴里，筋胶缠背，三年方成一张。=Horn within, sinew without. Three years to make one.
长梢弓=Long-Tip Bows|弓梢加长半尺，箭便多飞四十步。=Half a foot more at the tips, forty paces more in flight.
伏弦营=Silent Strings|弦上裹布，听见响时箭已经到了。=Cloth on the string. When you hear it, it has arrived.`,[
  branch('a','蹶张=Crossbows','普攻伤害 +6%=Basic attack damage +6%',{normal:6},`
蹶张手=Foot Crossbows|坐地蹬弩，腰腿并用，一箭透两层皮甲。=Seated, drawing with legs and back. One bolt, two coats of hide.
踏弩营=Treadle Bows|三人一架，踏者、装者、射者，日夜换位。=Three to a bow: one treads, one loads, one shoots, all day.
连机弩=Linked Bolts|匣中十矢，扣一下，落一支。=Ten bolts in the box. Pull once, one falls.
穿云弩=Cloud Piercers|试弩那天，箭没有落下来，至今还在找。=On the day of the trial the bolt never came down.`),
  branch('b','火羽=Fire Arrows','战法与灼烧伤害 +10%，初始战意 +5=Tactic and burn damage +10%, starting morale +5',{skill:10,burn:10,morale:5},`
裹油手=Oilcloth Archers|麻布浸油裹住箭头，火折子系在左腕。=Oiled hemp on the arrowhead, tinder tied to the left wrist.
火羽营=Flame Feathers|他们等的不是号令，是风。=They wait not for orders but for wind.
燎原手=Prairie Fires|一人点火，十人放箭，百步之内无青草。=One lights, ten loose, and no green is left for a hundred paces.
流火军=Falling Embers|守军以为星落，抬头看了一眼。=The garrison took them for falling stars and looked up.`)]),
 line('horse','food',['tech10','tech20','tech34'],`
驮马兵=Packhorse Riders|昨日还在驮粮，今日先学会不摔下来。=It carried grain yesterday. Today, learn not to fall off.
轻鞍骑=Light Saddles|去了一半鞍具，马跑起来像松了口气。=Half the harness gone, the horse seems to sigh with relief.
束甲骑=Laced Mail Riders|甲片用皮绳一片片束紧，奔起来不响。=Every plate laced tight, silent at the gallop.
镫骑营=Stirrup Riders|脚下多了两只铁环，双手从此都归刀枪。=Two iron rings underfoot, and both hands belong to the weapon.`,[
  branch('a','铁流=Iron Tide','首回合伤害 +10%，普攻伤害 +2%=First-round damage +10%, basic attack damage +2%',{first:10,normal:2},`
披甲骑=Armoured Riders|人甲三十斤，马甲六十斤，只冲一次。=Thirty pounds on the man, sixty on the horse, one charge.
具装骑=Barded Cavalry|只露出马眼，那双眼睛也不看你。=Only the horse's eyes show, and they do not look at you.
铁流骑=Iron Current|远看是一条河，近了才听见铁声。=From afar a river. Up close, you hear the iron.
裂阵骑=Line Splitters|敌阵中间忽然多了一条路，路上没有人。=A road opened through the enemy line, and no one was on it.`),
  branch('b','绝尘=Outriders','速度 +8%，闪避 +3%；每将使全队行军快 4%=Speed +8%, dodge +3%; each such hero speeds the march by 4%',{speed:8,dodge:3},`
斥候骑=Scout Riders|看见他们时，他们已经数完了你的灶。=By the time you see them, they have counted your cook fires.
衔枚骑=Gagged Riders|人衔枚，马裹蹄，一夜走完三日的路。=Wood between the teeth, cloth on the hooves, three days' road in a night.
追风骑=Wind Chasers|每人两匹马，马歇人不歇。=Two horses each. The horses rest; the riders do not.
绝尘骑=Dust Leavers|等尘土落定，地上只有蹄印和一封战书。=When the dust settled there were hoofprints, and a letter of challenge.`,4)])
 ]
}
// 关卡守军的品阶，按届时主城等级（keep）配：五阶以前低城主一阶，此后同阶；守军不带分支特性，城主便始终占着特性的便宜
const FOES=[1,7,9,11,12,14,15,17]
export const guardRank=(keep:number)=>FOES.filter(k=>k<=keep).length
// 百战台以层计：第几层起为几阶
const FLOORS=[1,12,24,36,42,49,62,84]
export const floorRank=(floor:number)=>FLOORS.filter(n=>n<=floor).length

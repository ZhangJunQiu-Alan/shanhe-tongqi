// 兵种：四营九种，各分十级（T1—T10）。属性、克制、技能、花费、工期与解锁条件都在此处改。
import {t} from './lang.ts'
const both=(s:string)=>{const [a,b]=s.split('=');return t(a,b)}
const range=<T>(n:number,f:(i:number)=>T)=>Array.from({length:n},(_,i)=>f(i))
export const TIERS=10
// 兵营几级解锁几级兵
const LEVELS=[1,3,5,7,9,11,13,15,17,19]
// T4、T7、T10 另需太史院的军事科技（战车只有后两档）
const camp=(id:string,name:string,arm:string,troops:string[],counter:string[],techs:(string|null)[])=>({id,name:both(name),arm:both(arm),troops,counter,
 gates:LEVELS.map((level,i)=>({tier:i+1,level,tech:i%3||!i?null:techs[i/3-1]}))})
// counter 为所克之营，bonus 为克制伤害加成 %
export const camps=[
 camp('barracks','步兵营=Infantry Camp','步兵=Infantry',['shield','spear'],['stable'],['tech9','tech19','tech31']),
 camp('stable','骑兵营=Cavalry Camp','骑兵=Cavalry',['horse','horsebow'],['range','workshop'],['tech10','tech20','tech34']),
 camp('range','弓兵营=Archer Camp','弓兵系=Missile troops',['bow','crossbow'],['barracks'],['tech8','tech18','tech33']),
 camp('workshop','战车工坊=Siege Workshop','战车=War engines',['cart','ram','catapult'],[],[null,'tech28','tech37'])]
// 每人花费与工时，随级递增
const COST=[1,1.4,1.9,2.6,3.5,4.6,6,7.8,10,13],SECONDS=[1,1.5,2.2,3.2,4.5,6.5,9,13,18,25]
type Mods=Record<string,number[]>
// mods 四档：T1、T4、T7、T10 起；guard 为守城时另加
const skill=(name:string,text:string,mods:Mods,guard:Mods={})=>({name:both(name),text:both(text),mods,guard})
const unit=(id:string,name:string,row:'front'|'back',siege:number,[atk,def,hp,speed,load,reach]:number[],cost:Record<string,number>,seconds:number,role:string,sk:ReturnType<typeof skill>)=>({id,name:both(name),camp:camps.find(c=>c.troops.includes(id))!.id,row,siege,bonus:15,role:both(role),skill:sk,
 tiers:range(TIERS,i=>({tier:i+1,atk:Math.round(atk*1.06**i),def:Math.round(def*1.03**i),hp:Math.round(hp*1.05**i),speed:speed+i,load:Math.round(load*(1+i*.1)),range:reach,
  seconds:Math.round(seconds*SECONDS[i]*100)/100,cost:Object.fromEntries(Object.entries({...cost,...(i>3?{coin:.6}:{})}).map(([k,n])=>[k,Math.round(n*COST[i]*100)/100])) as Record<string,number>}))})
// 攻、防、血、行军、负重、攻击距离。同级各兵种的总战力相近
export const troops=[
 unit('shield','盾兵=Shields','front',1.25,[79,128,115,100,100,1],{food:2,iron:2,wood:1},2,'前排承伤，掩护后排=Front line: takes hits and covers the rear',skill('坚壁=Bulwark','受到的伤害降低=Damage taken reduced',{reduce:[3,5,7,10]})),
 unit('spear','枪兵=Spears','front',1.1,[105,100,102,100,100,1],{food:2,iron:1,wood:1},2,'前排近战，专克骑兵=Front line melee, strong against cavalry',skill('克骑=Anti-Cavalry','克制骑兵的伤害提升=Counter damage against cavalry increased',{counter:[5,10,15,20]})),
 unit('horse','近战骑=Lancers','front',.6,[107,95,98,125,80,1],{food:3,iron:1,wood:1},2.4,'高速突击，优先攻击后排=Fast shock troops that strike the rear first',skill('冲锋=Charge','首回合伤害提升=First-round damage increased',{first:[8,12,16,20]})),
 unit('horsebow','骑射手=Horse Archers','back',.6,[111,92,103,130,80,5],{food:3,iron:1,wood:2},2.4,'远程骑兵，机动闪避=Mobile missile cavalry that is hard to hit',skill('游射=Skirmish','闪避率提升=Dodge increased',{dodge:[3,4,5,7]})),
 unit('bow','弓兵=Archers','back',.85,[112,90,103,100,90,7],{food:2,iron:1,wood:2},2,'后排远程，持续输出=Rear line with steady missile damage',skill('连射=Volley','普攻伤害提升=Normal attack damage increased',{normal:[4,6,9,12]})),
 unit('crossbow','弩兵=Crossbows','back',.95,[121,88,99,95,90,8],{food:2,iron:2,wood:1},2.2,'后排高伤，守城更强=Rear line with heavy bolts, stronger on defence',skill('强弩=Heavy Bolt','战法伤害提升，守城时普攻伤害同样提升=Tactic damage increased; on city defence normal attacks too',{skill:[4,6,9,12]},{normal:[4,6,9,12]})),
 unit('cart','运粮车=Supply Wagons','back',.6,[62,115,128,80,450,1],{food:2,wood:4},3,'随队采集与运输，负重极高=Hauls resources with a very high load',skill('辎重=Baggage','野怪战利品增加=More loot from monsters',{loot:[10,20,30,50]})),
 unit('ram','攻城车=Siege Rams','front',3,[62,140,142,75,240,1],{wood:4,iron:2},3.4,'装甲厚重，承伤并破城=Heavily armoured: absorbs damage and breaks walls',skill('破城=Breach','攻城值提升，受到的伤害降低=Siege power up and damage taken reduced',{siege:[10,20,30,45],reduce:[3,4,5,6]})),
 unit('catapult','投石车=Catapults','back',4,[128,74,84,70,120,12],{wood:4,stone:3,iron:1},3.8,'射程最远，每两回合齐射一次，单次伤害高=Longest range; one heavy volley every two rounds',skill('投石=Bombard','攻城值与首回合伤害提升=Siege power and first-round damage increased',{siege:[15,25,35,50],first:[6,9,12,16]}))]
// 武将带兵加成：所带兵种属本营时，攻击与生命按品质提升 %，每星再加 star
export const affinity={quality:{良:4,优:6,绝:8,天:10,神:12} as Record<string,number>,star:1}
// 善造器械者，带战车得加成
export const engineers=['阿基米德','黄月英','诸葛亮']
// 敌军的兵种级数，按届时主城等级（keep）配：比城主能练出的略晚
const FOES=[1,7,9,11,12,14,15,17,19,20]
export const guardRank=(keep:number)=>FOES.filter(k=>k<=keep).length
// 百战台以层计：第几层起为几级兵
const FLOORS=[1,12,22,31,39,46,53,60,68,84]
export const floorRank=(floor:number)=>FLOORS.filter(n=>n<=floor).length

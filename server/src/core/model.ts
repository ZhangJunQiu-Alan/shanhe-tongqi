import { randomUUID } from 'node:crypto'
import {key,index,type Point} from './hex.ts'
import {byId,cfg,DAY,values,type Amounts} from './config.ts'
import type {ScoutReport} from '../world/scout.ts'
import {best,campOf,fresh,key as kind,native,put} from '../city/corps.ts'
export const uid=()=>randomUUID()
// power 眼下战力，ready 补员之后，full 满编
export type Team={teamId:string,heroIds:string[],troops:number[],formation:string,arms:string[],mix:Amounts[],power?:number,ready?:number,full?:number}
export type Hero={level:number,stars:number,cultivation:number,skills:string[],equipment:(string|null)[],talents:Amounts,rest?:number}
export type Gear={id:string,recipeId:string,level:number,affixes:{id:string,value:number}[],locked?:boolean}
export const newHero=():Hero=>({level:1,stars:0,cultivation:0,skills:[],equipment:[null,null,null,null],talents:{}})
export type Job={id:string,kind:'build'|'train'|'heal'|'research'|'corps',camp?:string,from?:string,units?:Amounts,target:string,count:number,cost:Amounts,start:number,end:number,helpers:string[]}
export type MailKind='war'|'scout'|'system'
export type AllianceInvite={allianceId:string,until:number}
export type Mail={invite?:AllianceInvite,id:string,title:string,text:string,rewards:Amounts,read:boolean,claimed:boolean,at:number,attached?:boolean,kind?:MailKind,payload?:ScoutReport}
export type Player={
 id:string,name:string,realmId:string,createdAt:number,season:number,updatedAt:number,
 resources:Amounts,fractions:Amounts,pending:Amounts,stations:Record<string,string>,items:Amounts,buildings:Amounts,queues:Job[],techs:string[],
 city?:{rates:Amounts,rateUntil:number,candidates:Record<string,Record<string,{output:number,civic:number,city:number}>>,bonuses:Amounts,wallMax:number,camps:Record<string,{batch:number,haste:number,elite:number,thrift:number}>},
 troops:Amounts,wounded:Amounts,heroes:Record<string,Hero>,tactics:Amounts,equipment:Gear[],
 teams:Record<string,Team>,pity:Amounts,poolPity:Record<string,Amounts>,stamina:number,staminaAt:number,stages:Amounts,
 ruined:string[],quests:string[],stats:Amounts,lifetime:Amounts,achievements:string[],cosmetics:string[],
 coupon:number,skins:string[],skin:string,mallDailyDay:number,mallBought:Record<string,{at:number,n:number}>,
 day:number,daily:Amounts,claimed:string[],signDays:number,lastSign:number,freeUsed:boolean,
 eventIndex:number,eventStats:Amounts,eventClaimed:number,
 library:string[],tower:number,legends:Amounts,week:number,weekly:Amounts,weekClaimed:string[],pass:{points:number,claimed:number},bought:Record<string,{at:number,n:number}>,
 home:Point|null,protectedUntil:number,mobLevel:number,allianceId:string|null,merit:number,
 blocked?:string[],mutedUntil?:number,inviteQuota?:{day:number,count:number},
 wall:{hp:number,at:number},calm:number,vassal:Vassal|null,brace:{from:number,until:number}|null,moved:number,wandered:number,
 muster:string[],aims:Record<string,string>,alerts:Alert[],bag:Amounts,buffs:Partial<Record<'yield'|'drill'|'veil',number>>,shield:{from:number,until:number}|null,truceAt:number,peers:Record<string,{at:number,unread:number}>,friends:string[],valorClaimed:number,fest:Fest,seen:number,away?:string[],caps?:{teams:number,store:number},book?:number,power?:{total:number,parts:Amounts,heroes:Amounts},trends:string[],
 mail:Mail[],mailReserve:Amounts,supplyDay:number,reports:{id:string,title:string,at:number,result:string,won:string,lost:number,killed:number,foe:string|null,arms?:string[]}[]
}
// 时令进度：外传已过几关、信物与兑换；极境已登几阶；演武各材已胜的最高档
export type Fest={taleAt:number,tale:number,relics:number,bought:Amounts,trialAt:number,trial:number,drill:Amounts}
export const newFest=(day:number):Fest=>({taleAt:Math.floor((day-1)/cfg.fest.tale.days),tale:0,relics:0,bought:{},trialAt:Math.floor((day-1)/cfg.fest.trial.days),trial:0,drill:{}})
// 臣服：主城失守后的一段时日，期满自解
export type Vassal={by:string,allianceId:string|null,name:string,until:number}
export type Alert={at:number,text:string,args:(string|number)[]}
export type March={id:string,playerId:string,teamId:string,action:string,rank?:number,from:Point,to:Point,start:number,end:number,status:'outbound'|'returning'|'waiting'|'stationed'|'working',rallyId?:string,base?:Point,stay?:boolean,hurry?:number,hush?:boolean,path?:[number,number][],size?:number,troops?:string[],load?:number,cargo?:{kind:string,level:number},siteLost?:boolean}
// 图上交锋：fell 为城寨工事就此失守
export type Clash=Point&{kind:'node'|'city'|'home'|'hold'|'camp',marchId:string,playerId:string,win:boolean,fell:boolean,bouts:number,troops:string[],foe:string[],foeRank?:number}
export type Rally={id:string,leader:string,allianceId:string,target:Point,depart:number,end:number,marchIds:string[],at:number,engine?:string,passed?:string[],kind?:'city'|'home'|'hold'}
export type Link={kind:'pos',q:number,r:number}|{kind:'report',id:string,title:string,won:string}|{kind:'scout',id:string,title:string}
export type Message={id:string,channel:string,playerId:string,name:string,text:string,at:number,link?:Link,keep?:number,alliance?:string|null,role?:string|null,hero?:string|null}
export type Alliance={id:string,name:string,roles:Record<string,string>,applications:string[],funds:number,techs:Amounts,cities:string[],marks:(Point&{text:string})[],capacity:number,
 groups:{id:string,name:string,leader:string|null,members:string[]}[],orders:Order[],points:number,pointsAt:number,notice:string,routes:Route[],open?:boolean}
export type Route={id:string,by:string,name:string,text:string,color:number,points:Point[],at:number,until:number}
export type Hold=Point&{id:string,kind:string,playerId:string,name:string,level:number,start:number,end:number,hp:number,at:number,calm:number}
export type Order=Point&{strike?:number,id:string,type:string,group:string|null,text:string,by:string,at:number,until:number,heeded:string[],done:string[]}
export type Build=Point&{id:string,kind:string,allianceId:string,by:string,start:number,end:number,hp:number}
export type Pact={id:string,a:string,b:string,state:'offer'|'active'|'ending',by:string,at:number,end:number}
export type War={id:string,a:string,b:string,by:string,start:number,end:number,score:Amounts}
export type ResourceNode={kind:string,level:number,left:number,total:number}
export type Camp={kind:string,level:number,mob:true}
// 城池：hp 为 at 时刻的城防，broken 为已击破的守军支数
export type Town={allianceId:string|null,hp:number,at:number,broken:number,brokenAt:number}
export type Realm={
 id:string,start:number,season:number,scale:number,phase:number,roster:Record<string,{name:string,merit:number,allianceId:string|null,shield?:number,power?:number,seen?:number,keep?:number,skin?:string}>,
 alliances:Record<string,Alliance>,invites?:Record<string,AllianceInvite&{from:string,to:string}>,homes:Record<string,string>,
 marches:Record<string,March>,rallies:Record<string,Rally>,chat:Record<string,Message[]>,cities:Record<string,Town>,
 builds:Record<string,Build>,pacts:Pact[],wars:War[],camps:Record<string,Camp>,nodes:Record<string,ResourceNode>,sitesAt:number,arena:string[],chronicle:{at:number,text:string}[],
 atlas:string,holds:Record<string,Hold>,trend:{i:number,done:Record<string,{at:number,ok:boolean}>},tally:Amounts
}
export const ATLAS=`${cfg.map.width}:${cfg.map.seed}:3`
export const freshTowns=()=>Object.fromEntries(cfg.map.cities.map(c=>[c.id,{allianceId:null,hp:c.hp,at:0,broken:0,brokenAt:0} as Town]))
export function newRealm(start:number,scale:number):Realm{
 return {id:uid(),start,scale,season:1,phase:0,roster:{},alliances:{},homes:{},marches:{},rallies:{},chat:{},
 cities:freshTowns(),
 builds:{},pacts:[],wars:[],camps:{},nodes:{},sitesAt:start,arena:[],chronicle:[],
 atlas:ATLAS,holds:{},trend:{i:0,done:{}},tally:{}}
}
export const newAlliance=(id:string,name:string,capacity:number,t:number):Alliance=>({id,name,roles:{},applications:[],funds:0,techs:Object.fromEntries(cfg.season.allianceTechs.map(x=>[x.id,0])),cities:[],marks:[],capacity,
 groups:[],orders:[],points:0,pointsAt:t,notice:'',routes:[]})
export const openTactics=()=>cfg.tactics.filter(t=>t.source==='start').map(t=>t.id)
export const weekOf=(w:Realm,t:number)=>Math.floor((dayOf(w,t)-1)/7)
const passed=(p:Player,source:string)=>{
 const n=+source.slice(1)
 return source[0]==='s'&&n>0?!!p.stages['stage'+n]:source[0]==='t'?p.tower>=n:source[0]==='l'?!!p.legends?.['legend'+n]:source==='start'
}
// 旧制四系整系同阶，改为分级入册：各系士卒折成相当的级，新营随旧兵营补齐，在办的进阶作罢退料
type Old={corps?:Record<string,{rank:number,branch?:string}>}
export function regroup(p:Player){
 const old=p as Player&Old,B=p.buildings
 for(const id of ['stable','range','levy'])B[id]??=B.barracks
 B.workshop??=B.keep>=byId(cfg.buildings,'workshop').unlock?B.barracks:1
 if('shield' in p.troops||old.corps){
  const tier=(t:string)=>Math.min(best(p,t),1+Math.round(((old.corps?.[t]?.rank??1)-1)*9/7)),name=(t:string)=>t==='bow'&&old.corps?.bow?.branch==='a'?'crossbow':t
  const at=(t:string)=>kind(name(t),tier(t)),list=(x:Amounts)=>Object.fromEntries(Object.entries(x).filter(([,n])=>n>0).map(([t,n])=>[/\d$/.test(t)?t:at(t),n]))
  for(const t of values(p.teams)){
   t.arms=t.heroIds.map(h=>name(native(h)))
   put(t,t.troops.map((n,i)=>n>0?{[tier(native(t.heroIds[i]))]:n}:{}));delete (t as {branches?:unknown}).branches
  }
  for(const j of [...p.queues]){
   if(j.kind==='corps'){for(const [k,n] of Object.entries(j.cost)){const pool=k in p.resources?p.resources:p.items;pool[k]=(pool[k]??0)+n}p.queues.splice(p.queues.indexOf(j),1)}
   else if(j.kind==='train'){j.camp=campOf(j.target).id;j.target=at(j.target)}
   else if(j.kind==='heal'&&!j.units){j.units={[at(j.target)]:j.count};j.target='heal'}
  }
  p.troops=list(p.troops);p.wounded=list(p.wounded);delete old.corps
 }
}
// 旧存档补齐新字段
export function refit(p:Player,w:Realm){
 const old=p as Partial<Player>
 // 重建一章是后加的：已在城中的人视同做过；主城尚为一级的，留着升主城那一步
 if(!old.ruined){
  p.ruined=[]
  if(old.quests)p.quests=p.buildings.keep<2?rebuilt():cfg.quests.filter(q=>q.chapter===1||old.quests!.includes(q.id)).map(q=>q.id)
 }
 // 旧制将印折成星级，余数化为将魂
 for(const h of values(p.heroes) as (Hero&{copies?:number})[]){
  const rise=Math.min(h.copies??0,cfg.rules.starCap-h.stars)
  h.stars+=rise;p.items.shards+=((h.copies??0)-rise)*cfg.rules.starShards;delete h.copies
 }
 p.pity??={};p.pity.神??=0;p.poolPity??={}
 regroup(p)
 p.fest??=newFest(dayOf(w,p.updatedAt));p.seen??=p.updatedAt;p.items.writ1??=0;p.items.writ8??=0
 p.wall??={hp:-1,at:0};p.calm??=0;p.vassal??=null;p.brace??=null;p.moved??=0;p.wandered??=0;p.muster??=[];p.aims??={};p.alerts??=[];p.peers??={};p.friends??=[];p.inviteQuota??={day:-1,count:0};p.valorClaimed??=0;p.trends??=[]
 p.mail??=[];p.mailReserve??={};p.supplyDay??=-1
 p.coupon??=0;p.skins??=[];p.skin??='';p.mallDailyDay??=-1;p.mallBought??={}
 // 老城主补一份见面礼；更名帖抵往后的改名
 p.bag??={...cfg.war.parting,rename:1};p.buffs??={};p.shield??=null;p.truceAt??=0
 if(!p.pending){
  p.pending={}
  for(const {id,resource} of cfg.rules.station.buildings)if(p.fractions[resource])p.pending[id]=p.fractions[resource]
  p.fractions={}
 }
 p.stations??={}
 const stationed=new Set(values(p.teams).flatMap(team=>team.heroIds))
 for(const [id,hero] of Object.entries(p.stations)){
  if(!cfg.rules.station.buildings.some(b=>b.id===id)&&!cfg.rules.station.camps.includes(id)||!Object.hasOwn(p.heroes,hero)||stationed.has(hero))delete p.stations[id]
  else stationed.add(hero)
 }
 delete (p as Player&{lands?:Point[]}).lands
 p.mobLevel??=0
 if(p.home&&w.homes[key(p.home)]!==p.id)p.home=null
 // 新添的战法，补发给早已过关的人
 if(old.library&&p.book!==cfg.tactics.length){
  p.book=cfg.tactics.length
  for(const x of cfg.tactics)if(!p.library.includes(x.id)&&passed(p,x.source))p.library.push(x.id)
 }
 for(const h of values(p.heroes))h.talents??={}
 if(old.library&&typeof p.eventClaimed==='number')return p
 p.library=[...new Set([...openTactics(),...values(p.heroes).flatMap(h=>h.skills)])]
 p.tower??=0;p.legends??={};p.week??=weekOf(w,p.updatedAt);p.weekly??={};p.weekClaimed??=[];p.pass??={points:0,claimed:0};p.bought??={}
 p.eventClaimed=p.eventClaimed?3:0
 for(const id of ['steel','whet','honor','laurel'])p.items[id]??=0
 for(const h of values(p.heroes))while(h.equipment.length<4)h.equipment.push(null)
 for(const g of p.equipment){g.level??=0;g.affixes??=[]}
 // 早先通过的关卡，其战法一并补发
 for(const x of cfg.tactics)if(/^s\d/.test(x.source)&&p.stages['stage'+x.source.slice(1)]&&!p.library.includes(x.id))p.library.push(x.id)
 return p
}
export function refitRealm(w:Realm,now=w.start){
 const old=w as Realm&{owners?:unknown,truce?:unknown,campsAt?:number}
 w.invites??={};w.holds??={};w.trend??={i:0,done:{}};w.tally??={}
 for(const a of values(w.alliances))a.routes??=[]
 if(w.atlas!==ATLAS){
  // 队伍兵力一直在角色档，只解除过时的出征状态。
  for(const [id,m] of Object.entries(w.marches)){
   const k=key(m.to),city=cfg.map.tiles[index(m.to)]?.cityId
   if(['occupy','contest','sweep','farm','drill','raid'].includes(m.action)||
    m.status==='working'||m.action==='garrison'&&!m.rallyId&&!w.homes[k]&&!w.holds[k]&&!w.builds?.[k]&&!city)delete w.marches[id]
  }
  w.atlas=ATLAS;w.camps={};w.nodes={};w.sitesAt=now
 }
 w.nodes??={};w.camps??={};w.sitesAt??=now
 delete old.owners;delete old.truce;delete old.campsAt
 if(w.builds)return w
 Object.assign(w,{builds:{},pacts:[],wars:[],arena:[],chronicle:[]})
 for(const a of values(w.alliances)){
  const fresh=newAlliance(a.id,a.name,a.capacity,w.start)
  Object.assign(a,{...fresh,...a,techs:{...fresh.techs,...a.techs}})
 }
 return w
}
export const ms=(w:Realm,seconds:number)=>Math.ceil(seconds*1000/w.scale)
export const dayOf=(w:Realm,t:number)=>Math.floor((t-w.start)*w.scale/DAY)+1
export function seasonInfo(w:Realm,t:number){
 return {number:w.season,start:w.start,end:w.start+ms(w,86400*cfg.season.days),day:dayOf(w,t),phase:cfg.season.phases[w.phase].name,
 starCap:Math.min(cfg.rules.starCap,cfg.season.starBase+w.season-1),cultivationCap:Math.min(cfg.rules.cultivationCap,cfg.season.cultivationBase*w.season),timeScale:w.scale}
}
// 首章里修城的五件事；不从残城起步者（新赛季）由升主城接着做
const rebuilt=()=>cfg.quests.slice(0,5).map(q=>q.id)
// 新主公接手的是一座残城：主城、农田、伐木场须先修复，库中也所剩无几
export const MEND=['keep','farm','forest']
export function raze(p:Player){
 p.ruined=[...MEND,'store','city'];p.quests=[];Object.assign(p.resources,cfg.rules.ruin.stock)
}
export function newPlayer(w:Realm,t:number):Player{
 const id=uid()
 return {id,name:'城主'+id.slice(0,6),realmId:w.id,season:w.season,createdAt:t,updatedAt:t,
 resources:{wood:3100,food:3100,iron:3100,stone:3100,coin:3100},fractions:{},pending:{},stations:{},
 items:{tokens:10,manual:12,shards:0,xp:300,ore:4,elixir:0,speedups:6,writ1:0,writ8:0,steel:0,whet:0,honor:0,laurel:0},
 buildings:Object.fromEntries(cfg.buildings.map(b=>[b.id,1])),queues:[],techs:[],
 troops:fresh(1250),wounded:{},
 heroes:Object.fromEntries(cfg.rules.starters.map(id=>[id,newHero()])),tactics:{},equipment:[],teams:{},pity:{优:9,绝:0,神:0},poolPity:{},
 stamina:cfg.rules.staminaCap,staminaAt:t,stages:{},ruined:[],quests:rebuilt(),stats:{},lifetime:{},achievements:[],cosmetics:[],
 coupon:0,skins:[],skin:'',mallDailyDay:-1,mallBought:{},
 day:dayOf(w,t),daily:{},claimed:[],signDays:0,lastSign:0,freeUsed:false,eventIndex:Math.floor((dayOf(w,t)-1)/3),eventStats:{},eventClaimed:0,
 library:openTactics(),tower:0,legends:{},week:weekOf(w,t),weekly:{},weekClaimed:[],pass:{points:0,claimed:0},bought:{},
 bag:{},buffs:{},shield:null,truceAt:0,home:null,protectedUntil:t+ms(w,cfg.map.protectionHours*3600),mobLevel:0,allianceId:null,merit:0,mail:[],mailReserve:{},supplyDay:-1,reports:[],
 wall:{hp:-1,at:0},calm:0,vassal:null,brace:null,moved:0,wandered:0,muster:[],aims:{},alerts:[],peers:{},friends:[],valorClaimed:0,trends:[],fest:newFest(dayOf(w,t)),seen:t}
}

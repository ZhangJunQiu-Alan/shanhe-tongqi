import { randomUUID } from 'node:crypto'
import {key,index,type Point} from './hex.ts'
import {byId,cfg,DAY,values,type Amounts} from './config.ts'
import type {ScoutReport} from '../world/scout.ts'
import type {Flow,Fray} from '../alliance/ledger.ts'
import {blankBoss,blankHunt,type BossCycle,type HuntBatch} from '../world/clock.ts'
import {log,type Book,type Entry} from '../alliance/log.ts'
import {best,campOf,fresh,key as kind,native,put} from '../city/corps.ts'
export const uid=()=>randomUUID()
// power 眼下战力，ready 补员之后，full 满编
export type Team={teamId:string,heroIds:string[],troops:number[],formation:string,arms:string[],mix:Amounts[],power?:number,ready?:number,full?:number}
export type Hero={level:number,stars:number,cultivation:number,skills:string[],equipment:(string|null)[],talents:Amounts,rest?:number,peak?:number}
export type Gear={id:string,recipeId:string,level:number,affixes:{id:string,value:number}[],locked?:boolean}
export const newHero=():Hero=>({level:1,stars:0,cultivation:0,skills:[],equipment:[null,null,null,null],talents:{}})
export const canHelp=(j:Job)=>j.kind==='build'||j.kind==='corps'||j.kind==='research'
// 须本人求助，盟友才看得到；旧档的队列没有 asked，视作已求助
export const helpJobs=(p:Player)=>p.queues.filter(j=>canHelp(j)&&j.asked!==false).map(({id,kind,target,end,helpers})=>({queueId:id,kind,target,end,helpers,cap:byId(cfg.buildings,'embassy').levels[p.buildings.embassy-1].effect.helps}))
export type Job={id:string,kind:'build'|'train'|'heal'|'research'|'corps',camp?:string,from?:string,fresh?:boolean,units?:Amounts,target:string,count:number,cost:Amounts,start:number,end:number,helpers:string[],asked?:boolean}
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
 coupon:number,skins:string[],skin:string,titles:Record<string,number>,frames:Record<string,number>,title:string,frame:string,mallDailyDay:number,mallBought:Record<string,{at:number,n:number}>,
 day:number,daily:Amounts,claimed:string[],signDays:number,lastSign:number,freeUsed:boolean,
 eventIndex:number,eventStats:Amounts,eventClaimed:number,
 library:string[],tower:number,legends:Amounts,week:number,weekly:Amounts,weekClaimed:string[],pass:{points:number,claimed:number},bought:Record<string,{at:number,n:number}>,
 home:Point|null,protectedUntil:number,mobLevel:number,allianceId:string|null,merit:number,
 blocked?:string[],mutedUntil?:number,inviteQuota?:{day:number,count:number},
 wall:{hp:number,at:number},calm:number,vassal:Vassal|null,brace:{from:number,until:number}|null,moved:number,wandered:number,
 muster:string[],aims:Record<string,string>,alerts:Alert[],bag:Amounts,buffs:Partial<Record<'yield'|'drill'|'veil',number>>,shield:{from:number,until:number}|null,truceAt:number,peers:Record<string,{at:number,unread:number}>,friends:string[],valorClaimed:number,fest:Fest,seen:number,quitAt?:number,away?:string[],caps?:{teams:number,store:number},book?:number,power?:{total:number,parts:Amounts,heroes:Amounts},trends:string[],leagues?:{n:number,alliance:string,place:number,season:number,valor:number}[],leagueClaims?:{id:string,got:string[]},boss?:{cycle:string,used:number},
 mail:Mail[],mailReserve:Amounts,supplyDay:number,reports:{id:string,title:string,at:number,result:string,won:string,lost:number,killed:number,foe:string|null,arms?:string[],sim?:boolean}[]
}
// 时令进度：外传已过几关、信物与兑换；极境已登几阶；演武各材已胜的最高档
export type Fest={taleAt:number,tale:number,relics:number,bought:Amounts,trialAt:number,trial:number,drill:Amounts}
export const newFest=(day:number):Fest=>({taleAt:Math.floor((day-1)/cfg.fest.tale.days),tale:0,relics:0,bought:{},trialAt:Math.floor((day-1)/cfg.fest.trial.days),trial:0,drill:{}})
// 臣服：主城失守后的一段时日，期满自解
export type Vassal={by:string,allianceId:string|null,name:string,until:number}
export type Alert={at:number,text:string,args:(string|number)[]}
// goods 为援助途中的物资，出自本人库存
export type March={goods?:Amounts,mateId?:string,id:string,playerId:string,teamId:string,action:string,rank?:number,from:Point,to:Point,start:number,end:number,status:'outbound'|'returning'|'waiting'|'stationed'|'working',rallyId?:string,base?:Point,stay?:boolean,hurry?:number,hush?:boolean,path?:[number,number][],size?:number,troops?:string[],load?:number,cargo?:{kind:string,level:number},siteLost?:boolean}
// 图上交锋：fell 为城寨工事就此失守
export type Clash=Point&{kind:'node'|'city'|'home'|'hold'|'camp',marchId:string,playerId:string,win:boolean,fell:boolean,bouts:number,troops:string[],foe:string[],foeRank?:number}
export type Rally={id:string,leader:string,allianceId:string,target:Point,depart:number,end:number,marchIds:string[],at:number,engine?:string,passed?:string[],kind?:'city'|'home'|'hold'|'hunt',huntId?:string}
export type Link={kind:'pos',q:number,r:number}|{kind:'report',id:string,title:string,won:string}|{kind:'scout',id:string,title:string}|{kind:'player'|'city'|'rally',id:string,name:string}|{kind:'build'|'boss'|'hunt',id:string,q:number,r:number,name:string}
// 同盟公告与战争通知：scope 为 staff 者只给可看管理公告的人；read 为已读者
export type Notice={id:string,kind:'notice'|'war',scope:'all'|'staff',text:string,pin:boolean,by:string,at:number,read:string[],pos?:Point,ref?:string}
export type Recruit={mode:'open'|'direct'|'review',power:number,keep:number}
export type Message={id:string,channel:string,playerId:string,name:string,text:string,at:number,link?:Link,keep?:number,title?:string,frame?:string,titleUntil?:number,frameUntil?:number,alliance?:string|null,role?:string|null,hero?:string|null,system?:boolean}
export type Alliance={id:string,name:string,roles:Record<string,string>,applications:string[],funds:number,techs:Amounts,cities:string[],marks:(Point&{text:string})[],capacity:number,
 // 长期：换季不动
 tag:string,badge:{form:number,color:number},intro:string,created:number,level:number,exp:number,stores:Amounts,// research 为正在研究的各项科技，可多项并行；study 为各科技已捐之物，料齐即开工。advice 为盟主所荐
 research:Record<string,{start:number,end:number}>,study:Record<string,Amounts>,advice:string[],
 // feats 为战功累计，now 为本季；stewards 为盟主指定可分配资源的官员
 ledger:Record<string,{total:number,season:number,balance:number,feats?:Amounts,now?:Amounts,drawn?:Amounts}>,stewards:string[],honors:{n:number,place:number,points:number,cities:number}[],battles:Fray[],asked:Record<string,{at:number,note:string}>,
 // 赛季：各项积分与全盟所成。crop 为尚不足一的产出零头
 score:Amounts,deeds:Amounts,crop:Amounts,
 // 全盟本日、本周所成，供全盟共享任务；day、week 为所计之日与周
 shared:{day:number,week:number,daily:Amounts,weekly:Amounts},
 groups:{id:string,name:string,leader:string|null,members:string[]}[],orders:Order[],points:number,pointsAt:number,routes:Route[],recruit:Recruit,mailed?:{day:number,n:number}}
export type Route={id:string,by:string,name:string,text:string,color:number,points:Point[],at:number,until:number}
export type Hold=Point&{id:string,kind:string,playerId:string,name:string,level:number,start:number,end:number,hp:number,at:number,calm:number}
export type Order=Point&{to?:string[],strike?:number,id:string,type:string,group:string|null,text:string,by:string,at:number,until:number,heeded:string[],done:string[]}
// city、level 只用于同盟农田；level 为 0 即初建未成
export type Build=Point&{id:string,kind:string,allianceId:string,by:string,start:number,end:number,hp:number,city?:string,level?:number}
export type Pact={id:string,a:string,b:string,state:'offer'|'active'|'ending',by:string,at:number,end:number}
export type War={id:string,a:string,b:string,by:string,start:number,end:number,score:Amounts,lost?:number,fought?:Record<string,string[]>}
export type ResourceNode={kind:string,level:number,left:number,total:number}
export type Camp={kind:string,level:number,mob:true}
// 城池：hp 为 at 时刻的城防，broken 为已击破的守军支数
// level 起为同盟经营所得，换季复原；since 为占领时刻，safe 为保护期止
// idle 为欠缴维护而停产；held 为本季占过此处的同盟，taken 为已得首次占领积分者，turned 为上次在两盟间易手之时
export type Project={target:string,need:Amounts,have:Amounts,start:number,end:number}
export type Town={allianceId:string|null,hp:number,at:number,broken:number,brokenAt:number,level:number,works:Amounts,project:Project|null,since:number,safe:number,idle:boolean,held:string[],taken:string[],turned:number}
// 同盟赛季与大区赛季同起同止：day 为已结到的区服日；span 为所依的周期天数；due 为旧档换制时已逾期、延到的日界
export type League={id:string,n:number,start:number,end:number,day:number,past:number[],span:number|null,due?:number}
export type Realm={
 id:string,start:number,season:number,scale:number,phase:number,roster:Record<string,{name:string,merit:number,allianceId:string|null,shield?:number,power?:number,seen?:number,keep?:number,skin?:string,hero?:string,title?:string,frame?:string,titleUntil?:number,frameUntil?:number,cosmeticAt?:number,help?:ReturnType<typeof helpJobs>}>,cosmeticDue:{at:number,id:string}[],
 alliances:Record<string,Alliance>,notices?:Record<string,Notice[]>,invites?:Record<string,AllianceInvite&{from:string,to:string}>,homes:Record<string,string>,
 marches:Record<string,March>,rallies:Record<string,Rally>,chat:Record<string,Message[]>,cities:Record<string,Town>,
 builds:Record<string,Build>,pacts:Pact[],wars:War[],camps:Record<string,Camp>,nodes:Record<string,ResourceNode>,sitesAt:number,arena:string[],chronicle:{at:number,text:string}[],
 atlas:string,holds:Record<string,Hold>,trend:{i:number,done:Record<string,{at:number,ok:boolean}>},tally:Amounts,league:League,upkeepAt:number,
 // 赛季存档版本，见 SEASON_SCHEMA；缺者为旧档
 seasonSchema?:number,
 // 待落盘的同盟流水，随每次存档清空
 logs?:Record<string,Record<Book,Entry[]>>,
 // 待落盘的个人贡献流水
 purses?:Record<string,Flow[]>,
 // 世界BOSS本轮与同盟狩猎本批，按北京时间的现实时刻轮换
 boss:BossCycle,hunt:HuntBatch
}
export const ATLAS=`${cfg.map.width}:${cfg.map.seed}:3`
export const freshTowns=()=>Object.fromEntries(cfg.map.cities.map(c=>[c.id,{allianceId:null,hp:c.hp,at:0,broken:0,brokenAt:0,level:1,works:{},project:null,since:0,safe:0,idle:false,held:[],taken:[],turned:0} as Town]))
// 全区只有一种赛季：起于 w.start，满 season.days 而终；旧档换制时已逾期者延到下一日界
export const seasonEnd=(w:Pick<Realm,'start'|'scale'|'league'>)=>Math.max(w.start+ms(w,86400*cfg.season.days),w.league?.due??0)
export function newLeague(w:Pick<Realm,'id'|'start'|'scale'>,start:number,n=1,past:number[]=[]):League{
 const days=cfg.season.days
 return {id:`${w.id}:${n}`,n,start,end:start+ms(w,days*86400),day:dayOf(w,start),past,span:days}
}
// 2：V1.2 起全区一种三十天赛季。旧档不论旧同盟周期是否已是三十天，都凭此号迁一次，不看 span
export const SEASON_SCHEMA=2
export function fixLeague(w:Realm,now:number){
 if(w.seasonSchema===SEASON_SCHEMA)return
 const days=cfg.season.days,l=w.league
 w.seasonSchema=SEASON_SCHEMA;l.span=days
 // 当季仍按 w.start 起算；旧同盟周期开在季中的留其实际起点，免得与已归档的前一季重叠
 if(!(l.start>=w.start&&l.start<=now))l.start=w.start
 // 已逾期的到迁移后的下一日界结算，结算时刻不早于迁移
 if(now>=w.start+ms(w,days*86400))l.due=w.start+ms(w,dayOf(w,now)*86400)
 l.end=seasonEnd(w)
}
export function newRealm(start:number,scale:number):Realm{
 const id=uid()
 return {id,start,scale,league:newLeague({id,start,scale},start),season:1,phase:0,cosmeticDue:[],roster:{},alliances:{},homes:{},marches:{},rallies:{},chat:{},
 cities:freshTowns(),
 builds:{},pacts:[],wars:[],camps:{},nodes:{},sitesAt:start,arena:[],chronicle:[],
 atlas:ATLAS,holds:{},trend:{i:0,done:{}},tally:{},upkeepAt:0,seasonSchema:SEASON_SCHEMA,boss:blankBoss(start),hunt:blankHunt(start)}
}
export const newAlliance=(id:string,name:string,t:number,level=1):Alliance=>({id,name,roles:{},applications:[],funds:0,techs:Object.fromEntries(cfg.alliance.techs.map(x=>[x.id,0])),cities:[],marks:[],capacity:cfg.alliance.levels[level-1].members,
 tag:[...name].slice(0,2).join(''),badge:{form:0,color:0},intro:'',created:t,level,exp:0,stores:{food:0,wood:0,stone:0,iron:0},research:{},study:{},advice:[],ledger:{},stewards:[],honors:[],battles:[],asked:{},score:{},deeds:{},crop:{},shared:{day:0,week:0,daily:{},weekly:{}},
 groups:[],orders:[],points:0,pointsAt:t,routes:[],recruit:{mode:'review',power:0,keep:0}})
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
 // 早先编号可带前导零，另成一册而无法编队，并回本级
 const plain=(k:string)=>k.replace(/^([a-z]+)0+(?=\d)/,'$1'),units=(x:Amounts)=>{for(const k of Object.keys(x))if(plain(k)!==k){x[plain(k)]=(x[plain(k)]??0)+x[k];delete x[k]}}
 units(p.troops);units(p.wounded)
 for(const j of p.queues){j.target=plain(String(j.target));if(j.from)j.from=plain(String(j.from));if(j.units)units(j.units)}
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
 // 名战与百战台跨季保留而季内计数清零，按已通关者补回，免得主线无从完成
 for(const [k,n] of [['legend',Object.keys(p.legends??{}).length],['tower',p.tower??0]] as const)if(n>(p.stats[k]??0))p.stats[k]=n
 regroup(p)
 p.fest??=newFest(dayOf(w,p.updatedAt));p.seen??=p.updatedAt;p.items.writ1??=0;p.items.writ8??=0
 p.wall??={hp:-1,at:0};p.calm??=0;p.vassal??=null;p.brace??=null;p.moved??=0;p.wandered??=0;p.muster??=[];p.aims??={};p.alerts??=[];p.peers??={};p.friends??=[];p.inviteQuota??={day:-1,count:0};p.valorClaimed??=0;p.trends??=[]
 p.mail??=[];p.mailReserve??={};p.supplyDay??=-1
 p.coupon??=0;p.skins??=[];p.skin??='';p.titles??={};p.frames??={};p.title??='';p.frame??='';p.mallDailyDay??=-1;p.mallBought??={}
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
 for(const id of ['steel','whet','laurel'])p.items[id]??=0
 for(const h of values(p.heroes))while(h.equipment.length<4)h.equipment.push(null)
 for(const g of p.equipment){g.level??=0;g.affixes??=[]}
 // 早先通过的关卡，其战法一并补发
 for(const x of cfg.tactics)if(/^s\d/.test(x.source)&&p.stages['stage'+x.source.slice(1)]&&!p.library.includes(x.id))p.library.push(x.id)
 return p
}
export function refitRealm(w:Realm,now=w.start){
 const old=w as Realm&{owners?:unknown,truce?:unknown,campsAt?:number}
 w.cosmeticDue??=[];w.invites??={};w.holds??={};w.trend??={i:0,done:{}};w.tally??={}
 for(const a of values(w.alliances)){
  a.routes??=[]
  a.shared??={day:0,week:0,daily:{},weekly:{}}
  // V1.2：科技并行，只记正在研究者；招募分三式；申请带留言；旧公告改作一条置顶公告
  const old=a as Alliance&{open?:boolean,notice?:string},r=a.research as unknown as {id?:string,start:number,end:number}|null|undefined
  if(!r||typeof r.id==='string')a.research=r?.end?{[r.id!]:{start:r.start,end:r.end}}:{}
  a.recruit??={mode:old.open?'open':'review',power:0,keep:0};delete old.open
  for(const [id,x] of Object.entries(a.asked??{}))if(typeof x==='number')a.asked[id]={at:x,note:''}
  if(old.notice!==undefined){
   const leader=Object.keys(a.roles).find(id=>a.roles[id]==='leader')??''
   if(old.notice)((w.notices??={})[a.id]??=[]).unshift({id:uid(),kind:'notice',scope:'all',text:old.notice,pin:true,by:leader,at:now,read:[]})
   delete old.notice
  }
  for(const x of values(a.ledger??{}))x.balance??=0
  // 旧盟人数上限随鸿胪寺而来，折成不低于原上限的等级；积分并入占领一项
  if(!a.ledger){
   const size=Math.max(a.capacity,Object.keys(a.roles).length),i=cfg.alliance.levels.findIndex(x=>x.members>=size)
   const {techs,...fresh}=newAlliance(a.id,a.name,w.start,i<0?cfg.alliance.levels.length:i+1)
   Object.assign(a,{...fresh,...a,capacity:Math.max(fresh.capacity,size),level:fresh.level,techs:{...techs,...a.techs},score:a.points?{hold:a.points}:{}})
  }
  // V1.1：占领积分拆作首次与持续，旧分并入持续；城池收益不再分红，未领与未结的都归同盟仓库
  if(!a.study){
   const old=a as Alliance&{dues?:Record<string,Amounts>,spare?:number},{study,advice,stewards,honors,deeds}=newAlliance(a.id,a.name,w.start),{occupy=0,...score}=a.score
   if(occupy)score.hold=(score.hold??0)+occupy
   const rest:Amounts=old.spare?{coin:old.spare}:{},kept:Amounts={}
   for(const goods of [...values(old.dues??{}),a.crop])for(const [k,n] of Object.entries(goods))rest[k]=(rest[k]??0)+n
   for(const [k,n] of Object.entries(rest)){
    const x=Math.floor(n+1e-6);rest[k]=n-x
    if(x){kept[k]=x;if(k==='coin')a.funds+=x;else a.stores[k]=(a.stores[k]??0)+x}
   }
   Object.assign(a,{study,advice,stewards,honors,deeds,score,crop:rest})
   if(Object.keys(kept).length)log({w,now},a,'stock',{kind:'opening',goods:kept})
   delete old.dues;delete old.spare
  }
 }
 for(const x of values(w.cities))if(!x.works)Object.assign(x,{level:1,works:{},project:null,since:x.at,safe:0})
 for(const x of values(w.cities))if(!x.held){const own=x.allianceId?[x.allianceId]:[];Object.assign(x,{idle:false,held:own,taken:[...own],turned:0})}
 w.upkeepAt??=0
 // 无同盟赛季者必是旧档，须按赛季换制迁移
 if(!w.league){w.league={...newLeague(w,w.start),day:dayOf(w,now),span:-1};delete w.seasonSchema}
 fixLeague(w,now)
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
 w.boss??=blankBoss(now);w.hunt??=blankHunt(now)
 delete old.owners;delete old.truce;delete old.campsAt
 if(w.builds)return w
 Object.assign(w,{builds:{},pacts:[],wars:[],arena:[],chronicle:[]})
 for(const a of values(w.alliances)){
  const fresh=newAlliance(a.id,a.name,w.start)
  Object.assign(a,{...fresh,...a,techs:{...fresh.techs,...a.techs}})
 }
 return w
}
export const ms=(w:Pick<Realm,'scale'>,seconds:number)=>Math.ceil(seconds*1000/w.scale)
export const dayOf=(w:Pick<Realm,'start'|'scale'>,t:number)=>Math.floor((t-w.start)*w.scale/DAY+1e-9)+1 // 倍率除不尽时，日界上的零头不致少算一日
export function seasonInfo(w:Realm,t:number){
 return {number:w.season,start:w.start,end:seasonEnd(w),day:dayOf(w,t),phase:cfg.season.phases[w.phase].name,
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
 items:{tokens:10,manual:12,shards:0,xp:300,ore:4,elixir:0,speedups:6,writ1:0,writ8:0,steel:0,whet:0,laurel:0},
 buildings:Object.fromEntries(cfg.buildings.map(b=>[b.id,1])),queues:[],techs:[],
 troops:fresh(1250),wounded:{},
 heroes:Object.fromEntries(cfg.rules.starters.map(id=>[id,newHero()])),tactics:{},equipment:[],teams:{},pity:{优:9,绝:0,神:0},poolPity:{},
  stamina:cfg.rules.staminaCap,staminaAt:t,stages:{},ruined:[],quests:rebuilt(),stats:{},lifetime:{},achievements:[],cosmetics:[],
 coupon:0,skins:[],skin:'',titles:{},frames:{},title:'',frame:'',mallDailyDay:-1,mallBought:{},
 day:dayOf(w,t),daily:{},claimed:[],signDays:0,lastSign:0,freeUsed:false,eventIndex:Math.floor((dayOf(w,t)-1)/3),eventStats:{},eventClaimed:0,
 library:openTactics(),tower:0,legends:{},week:weekOf(w,t),weekly:{},weekClaimed:[],pass:{points:0,claimed:0},bought:{},
 bag:{},buffs:{},shield:null,truceAt:0,home:null,protectedUntil:t+ms(w,cfg.map.protectionHours*3600),mobLevel:0,allianceId:null,merit:0,mail:[],mailReserve:{},supplyDay:-1,reports:[],
 wall:{hp:-1,at:0},calm:0,vassal:null,brace:null,moved:0,wandered:0,muster:[],aims:{},alerts:[],peers:{},friends:[],valorClaimed:0,trends:[],fest:newFest(dayOf(w,t)),seen:t}
}

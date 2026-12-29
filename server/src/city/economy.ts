import {type Amounts,type Data,byId,cfg,check,integer,object,own,resources,str,sum,values} from '../core/config.ts'
import {type Job,type Player,type Realm,MEND,dayOf,ms,uid,weekOf} from '../core/model.ts'
import {shared} from '../alliance/perks.ts'
import {add,affinity,barred,campOf,parse,spare,spec,trim} from './corps.ts'

export function need(p:Player,n:number){
 check(p.buildings.keep>=n,`主城达到${n}级后开放`,'LOCKED')
}
export const effect=(p:Player,id:string)=>byId(cfg.buildings,id).levels[p.buildings[id]-1].effect
const S=cfg.rules.station
const stationByStat=new Map(S.buildings.map(b=>[b.stat,b.id]))
const qualities=new Map(cfg.gacha.ranks.map((r,i)=>[r.id,i]))
const heroQuality=new Map(cfg.heroes.map(h=>[h.id,qualities.get(h.quality)??0]))
const heroCivic=new Map(cfg.heroes.map(h=>[h.id,h.civic]))
// 委任到兵营：训练提速与单次加量，本职相符者更多。训练开始时即锁定
export function postScore(p:Player,camp:string,id:string){
 const speed=stationScore(p,id).output+(affinity(id,byId(cfg.camps,camp).troops[0])?S.camp.match:0)
 return {speed,batch:Math.round(speed*S.camp.batch)}
}
// 某营眼下的单次上限、提速、减耗；elite 只及高级兵
export function training(p:Player,w:Realm,camp:string){
 const hero=p.stations[camp],post=hero?postScore(p,camp,hero):{speed:0,batch:0},muster=bonus(p,w,'muster'),levy=effect(p,'levy')
 return {batch:Math.floor((cfg.rules.training.batch+levy.batch+effect(p,camp).batch)*(100+bonus(p,w,'batch')+muster+post.batch)/100),
  haste:bonus(p,w,'train')+muster+levy.haste+post.speed+boost(p,'drill',p.updatedAt),elite:bonus(p,w,'elite'),thrift:bonus(p,w,'thrift')}
}
// 营中人马总数：在册、伤兵与在练在治的
export const garrisonSize=(p:Player)=>sum(values(p.troops))+sum(values(p.wounded))+sum(p.queues.filter(j=>['train','heal','corps'].includes(j.kind)).map(j=>j.count))
const wound=(id:string)=>1+(parse(id).tier-1)*cfg.rules.training.tierHeal
function stationScore(p:Player,id:string,resource?:string){
 const h=p.heroes[id],o=S.output,c=S.city
 const quality=heroQuality.get(id)??0
 const base=Math.min(o.max,o.base+quality*o.qualityStep+Math.floor((h.level-1)/o.levelsPerPoint)+h.stars*o.starStep)
 const specialty=heroCivic.get(id)
 const civic=resource&&specialty&&(specialty===resource||specialty==='all')?S.civic[specialty==='all'?'all':'single'][quality]+h.stars*S.civic.starStep:0
 return {output:base+civic,civic,city:c.base+Math.floor((base-o.base)*(c.max-c.base)/(o.max-o.base))}
}
export function stationBonus(p:Player,stat:string){
 const b=stationByStat.get(stat),id=b&&p.stations[b]
 return id?stationScore(p,id).city:0
}
export function bonus(p:Player,w:Realm,stat:string){
 const a=p.allianceId?w.alliances[p.allianceId]:null
 const local=stationBonus(p,stat)+sum(p.techs.map(id=>byId(cfg.techs,id)).filter(t=>t.stat===stat).map(t=>t.bonus))
 if(!a)return local
 return local+shared(w,a,stat)+(stat==='harvest'?a.cities.length*cfg.season.cityBonus:0)+(stat==='march'?Math.min(cfg.map.gateSpeed.max,a.cities.filter(id=>id.startsWith('g')).length*cfg.map.gateSpeed.each):0)
}
// 分城收税，并多带一支队伍
const branches=(p:Player,w:Realm)=>values(w.holds).filter(h=>h.playerId===p.id&&h.kind==='branch'&&!h.end)
const branch=byId(cfg.war.holds,'branch')
export const teamCap=(p:Player,w:Realm)=>effect(p,'drill').teams+branches(p,w).length
export const capacity=(p:Player,w:Realm)=>Math.floor(effect(p,'store').capacity*(1+bonus(p,w,'capacity')/100))
const home=cfg.war.home
// 仓库庇护的数量：主城失守时，每种物资先扣去这一份再计掠夺
export const shelter=(p:Player,w:Realm)=>Math.floor(capacity(p,w)*home.shelter/100)
export const plunder=(p:Player,w:Realm)=>Object.fromEntries(Object.entries(p.resources).map(([id,n])=>[id,Math.floor(Math.max(0,n-shelter(p,w))*home.loot/100)]))
export const regrow=(w:Realm,hp:number,at:number,max:number,percent:number,now:number)=>Math.min(max,hp+Math.floor((now-at)*w.scale/3600000*max*percent/100))
export const wallMax=(p:Player)=>Math.floor((home.base+p.buildings.wall*home.perLevel)*(100+stationBonus(p,'wall'))/100)
export const wallNow=(w:Realm,p:Player,now:number)=>p.wall.hp<0?wallMax(p):regrow(w,p.wall.hp,p.wall.at,wallMax(p),home.regen,now)
// over：奖励、退料与买来的照数发给，不因仓满作废
export function earn(p:Player,w:Realm,rewards:Amounts,over=false){
 const cap=capacity(p,w)
 for(const [id,n] of Object.entries(rewards)){
  if(resources.includes(id))p.resources[id]=over?p.resources[id]+n:Math.max(p.resources[id],Math.min(cap,p.resources[id]+n))
  else if(cfg.items.some(x=>x.id===id))p.bag[id]=(p.bag[id]??0)+n
  else p.items[id]=(p.items[id]??0)+n
 }
}
export function pay(p:Player,cost:Amounts){
 for(const [id,n] of Object.entries(cost)){
  const pool=resources.includes(id)?p.resources:p.items
  check(pool[id]>=n,'物资不足，请先补给','COST')
  pool[id]-=n
 }
}
// 通过某处关卡后，悟得与之相连的战法
export function enlighten(p:Player,source:string){
 const x=cfg.tactics.find(t=>t.source===source)
 if(!x||p.library.includes(x.id))return null
 p.library.push(x.id)
 return x.id
}
export function record(p:Player,id:string,n=1){
 for(const d of [p.stats,p.lifetime,p.daily,p.eventStats,p.weekly])d[id]=(d[id]??0)+n
}
// 前置建筑中头一座未达标的
export const lacking=(p:Player,next:{needs:{id:string,level:number}[]})=>next.needs.find(x=>p.buildings[x.id]<x.level)
// 援助贡献：日界时按当日净送出折算，记入新一日的 aidDue，由 Context 取角色时入账（旧档已即时发过的 aidPaid 先扣）
const owing=({daily:D}:Player)=>(D.aidDue??0)+Math.max(0,Math.floor(((D.aidOut??0)-(D.aidIn??0)-(D.aidPaid??0))/cfg.alliance.contribution.aidPer))
export function calendar(p:Player,w:Realm,t:number){
 const f=p.fest,at=Math.floor((dayOf(w,t)-1)/cfg.fest.tale.days),run=Math.floor((dayOf(w,t)-1)/cfg.fest.trial.days)
 if(f.taleAt!==at)Object.assign(f,{taleAt:at,tale:0,relics:0,bought:{}})
 if(f.trialAt!==run)Object.assign(f,{trialAt:run,trial:0})
 const day=dayOf(w,t),event=Math.floor((day-1)/cfg.events[0].days)
 if(p.day!==day){const due=owing(p);p.day=day;p.daily=due?{aidDue:due}:{};p.freeUsed=false;p.claimed=[]}
 if(p.eventIndex!==event){p.eventIndex=event;p.eventStats={};p.eventClaimed=0}
 const week=weekOf(w,t)
 if(p.week!==week){p.week=week;p.weekly={};p.weekClaimed=[];p.valorClaimed=0}
}
// 道具增益，某一时刻是否在效
const boost=(p:Player,id:'yield'|'drill',t:number)=>(p.buffs[id]??0)>t?byId(cfg.items,id).percent!:0
export function production(p:Player,w:Realm){
 const pending:Amounts={},direct:Amounts={},levy=p.vassal&&p.vassal.until>p.updatedAt?1-cfg.war.home.levy/100:1
 const harvest=bonus(p,w,'harvest')+boost(p,'yield',p.updatedAt)
 for(const {id,resource} of S.buildings){
  const hero=p.stations[id],base=p.ruined.includes(id)?0:effect(p,id)[resource]*(1+(hero?stationScore(p,hero,resource).output:0)/100)
  const income=resource==='coin'?sum(branches(p,w).map(h=>h.level*branch.coin)):0
  const factor=levy*(1+(bonus(p,w,resource)+harvest)/100)
  direct[resource]=Math.floor(income*factor)
  pending[id]=Math.floor((base+income)*factor)-direct[resource]
 }
 return {pending,direct}
}
function rateUntil(p:Player){
 const times=[p.buffs.yield??0,p.vassal?.until??0,...p.queues.filter(j=>j.kind==='build'||j.kind==='research').map(j=>j.end)]
 return Math.min(...times.filter(t=>t>p.updatedAt),Infinity)
}
export function cityView(p:Player,w:Realm){
 const used=new Set(values(p.teams).flatMap(team=>team.heroIds))
 const eligible=Object.keys(p.heroes).filter(id=>!used.has(id))
 const until=rateUntil(p)
 return {rates:production(p,w).pending,rateUntil:Number.isFinite(until)?until:0,
  camps:Object.fromEntries(S.camps.map(id=>[id,training(p,w,id)])),
  candidates:Object.fromEntries([...S.buildings.map(b=>[b.id,Object.fromEntries(eligible.map(id=>[id,stationScore(p,id,b.resource)]))]),
   ...S.camps.map(camp=>[camp,Object.fromEntries(eligible.map(id=>[id,postScore(p,camp,id)]))])]),
  bonuses:{train:bonus(p,w,'train'),build:bonus(p,w,'build'),clinic:bonus(p,w,'clinic'),wall:stationBonus(p,'wall'),forge:stationBonus(p,'forge')},
  wallMax:wallMax(p)}
}
function accrue(p:Player,w:Realm,t:number){
 if(t<=p.updatedAt)return
 const ends=Math.max(...[p.buffs.yield??0,p.vassal?.until??0].filter(at=>at>p.updatedAt&&at<t),-Infinity)
 if(ends>p.updatedAt)accrue(p,w,ends)
 calendar(p,w,t)
 const cap=capacity(p,w),hours=(t-p.updatedAt)*w.scale/3600000
 const rates=production(p,w)
 for(const [id,rate] of Object.entries(rates.direct)){
  const gain=hours*rate+(p.fractions[id]??0)
  p.resources[id]=Math.max(p.resources[id],Math.min(cap,p.resources[id]+Math.floor(gain)))
  p.fractions[id]=p.resources[id]>=cap?0:gain-Math.floor(gain)
 }
 for(const [id,rate] of Object.entries(rates.pending))p.pending[id]=Math.min(cap,(p.pending[id]??0)+hours*rate)
 p.updatedAt=t
}
export function finish(p:Player,j:Job){
 p.queues.splice(p.queues.indexOf(j),1)
 if(j.kind==='build'){
  p.buildings[j.target]++
  if(j.target==='keep')p.ruined=[]
 }else if(j.kind==='research')p.techs.push(j.target)
 else if(j.kind==='heal')for(const [id,n] of Object.entries(j.units!))add(p.troops,id,n)
 else add(p.troops,j.target,j.count)
 record(p,j.kind)
 // 办成才算征兵，取消的不算；旧队列开工时已计过，故只认带记号的
 if(j.fresh)record(p,'trainCount',j.count)
}
export function settle(p:Player,w:Realm,t:number){
 if(p.shield&&p.shield.until<=t){p.truceAt=Math.max(p.truceAt,p.shield.until+ms(w,cfg.war.truce.rest*3600));p.shield=null}
 const step=ms(w,cfg.rules.staminaSeconds),ticks=Math.floor((t-p.staminaAt)/step)
 p.stamina=Math.min(cfg.rules.staminaCap,p.stamina+ticks)
 p.staminaAt=p.stamina===cfg.rules.staminaCap?t:p.staminaAt+ticks*step
 for(const j of [...p.queues].sort((a,b)=>a.end-b.end)){
  if(j.end>t)break
  accrue(p,w,j.end)
  finish(p,j)
 }
 accrue(p,w,t)
}
export function accelerate(p:Player,w:Realm,j:Job,t:number,seconds:number){
 j.end=Math.max(t,j.end-ms(w,seconds))
 if(j.end===t)finish(p,j)
}
export function city(p:Player,w:Realm,t:number,type:string,d:Data){
 function queue(kind:Job['kind'],target:string,count:number,cost:Amounts,seconds:number,more:Partial<Job>={},haste=0){
  if(kind==='build')haste=bonus(p,w,'build')
  if(kind==='heal')haste=bonus(p,w,'clinic')
  seconds=Math.ceil(seconds*100/(100+haste))
  const jobs=p.queues.filter(j=>more.camp?j.camp===more.camp:j.kind===kind)
  check(jobs.length<(kind==='build'?cfg.rules.queues:1)&&!jobs.some(j=>j.target===target),'队列正在使用')
  pay(p,cost)
  p.queues.push({id:uid(),kind,target,count,cost,start:t,end:t+ms(w,seconds),helpers:[],asked:false,...more})
 }
 switch(type){
 case 'city.collect':{
  const all=d.building===undefined,buildings=all?S.buildings:[byId(S.buildings,d.building)]
  const cap=capacity(p,w),collected:Amounts={}
  for(const {id,resource} of buildings){
   const pending=p.pending[id]??0,n=Math.min(Math.floor(pending+1e-9),Math.max(0,cap-p.resources[resource]))
   if(n){p.resources[resource]+=n;p.pending[id]=Math.max(0,pending-n);collected[id]=n}
  }
  let drafted=0
  if(all&&p.buildings.keep<4){
   let room=effect(p,'levy').reserveCap-garrisonSize(p)
   for(const id of ['shield1','spear1','bow1','horse1']){
    const recruits=Math.max(0,Math.min(room,cfg.rules.militiaFloor-(p.troops[id]??0)))
    add(p.troops,id,recruits);room-=recruits;drafted+=recruits
   }
  }
  if(drafted||Object.keys(collected).length)record(p,'collect')
  for(const id of ['farm','forest'])if(collected[id])record(p,id+'In')
  return {player:p,collected}
 }
 case 'city.station':{
  const b=S.camps.includes(str(d.building))?{id:str(d.building),stat:'camp'}:byId(S.buildings,d.building)
  need(p,byId(cfg.buildings,b.id).unlock)
  const id=d.heroId===null?null:str(d.heroId)
  if(id!==null){
   own(p.heroes,id)
   check(!values(p.teams).some(team=>team.heroIds.includes(id)),'请先将该武将移出编队')
   check(!Object.entries(p.stations).some(([at,hero])=>at!==b.id&&hero===id),'请先撤下该武将的原驻守')
  }
  if((p.stations[b.id]??null)===id)break
  const hp=b.stat==='wall'&&p.wall.hp>=0?wallNow(w,p,t):null,max=hp===null?0:wallMax(p)
  if(id===null)delete p.stations[b.id]
  else p.stations[b.id]=id
  if(hp!==null)p.wall={hp:Math.floor(hp*wallMax(p)/max),at:t}
  break
 }
 // 战后修复不费物资；田地与林场一修好便有头一批收成
 case 'city.repair':{
  const id=str(d.building)
  check(MEND.includes(id)&&p.ruined.includes(id),'这里无须修复')
  p.ruined=p.ruined.filter(x=>x!==id)
  if(id!=='keep')p.pending[id]=(p.pending[id]??0)+cfg.rules.ruin.harvest
  record(p,id==='keep'?'fixKeep':'fix')
  break
 }
 case 'city.upgrade':{
  const b=byId(cfg.buildings,d.building),next=b.levels[p.buildings[b.id]]
  check(!p.ruined.includes(b.id),'请先修复');need(p,b.unlock);check(next,'已达最高等级')
  if(b.id!=='keep')need(p,next.level)
  const lack=lacking(p,next)
  if(lack)check(false,`须先将${byId(cfg.buildings,lack.id).name}升至 ${lack.level} 级`)
  queue('build',b.id,1,next.cost,next.seconds)
  break
 }
 case 'city.cancel':{
  const j=byId(p.queues,d.queueId)
  check(['build','train','corps'].includes(j.kind),'该队列无法取消')
  p.queues.splice(p.queues.indexOf(j),1)
  if(j.from)add(p.troops,j.from,j.count)
  earn(p,w,j.cost,true)
  break
 }
 // 加速令通用于营造、训练、疗伤与研究；所余不足五分钟者可径直完工
 case 'queue.finish':{
  const j=byId(p.queues,d.queueId)
  check(j.end-t<=ms(w,cfg.rules.freeSeconds),'剩余建造时间较长')
  finish(p,j);break
 }
 case 'queue.speed':{
  const j=byId(p.queues,d.queueId)
  object(d.items)
  const spent=cfg.rules.writs.map(x=>({...x,n:integer((d.items as Data)[x.id]??0,0,9999)}))
  check(sum(spent.map(x=>x.n))>0&&Object.keys(d.items).every(k=>spent.some(x=>x.id===k)))
  pay(p,Object.fromEntries(spent.map(x=>[x.id,x.n])))
  accelerate(p,w,j,t,sum(spent.map(x=>x.n*x.seconds)));break
 }
 // 训练与晋升共用本营队列，四营互不相扰。提速、加量在开始时锁定
 case 'troop.train':case 'troop.promote':{
  need(p,4)
  const {troop,tier}=parse(d.unit),camp=campOf(troop).id,n=integer(d.count,1,1e6),lack=barred(p,camp,tier),e=training(p,w,camp),up=type==='troop.promote'
  check(!lack,lack)
  check(n<=e.batch,`单次最多${e.batch}人`)
  const to=spec(d.unit as string),from=up?parse(d.from):null
  if(from){
   check(from.troop===troop&&from.tier<tier,'只能晋升为同兵种的更高等级')
   const away=values(p.teams).filter(x=>values(w.marches).some(m=>m.playerId===p.id&&m.teamId===x.teamId))
   check((spare(p,away)[d.from as string]??0)>=n,'可用兵力不足')
  }else check(garrisonSize(p)+n<=effect(p,'levy').reserveCap,'兵员已达上限，请升级征兵处')
  const old=from?spec(d.from as string):null,cost:Amounts={}
  for(const [k,x] of Object.entries(to.cost)){const c=Math.ceil((x-(old?.cost[k]??0))*n*(100-e.thrift)/100);if(c>0)cost[k]=c}
  queue(up?'corps':'train',d.unit as string,n,cost,(to.seconds-(old?.seconds??0))*n,{camp,...(from?{from:d.from as string}:{fresh:true})},e.haste+(tier>=cfg.rules.training.elite?e.elite:0))
  if(from){add(p.troops,d.from as string,-n);trim(p,w)}
  break
 }
 case 'troop.heal':{
  need(p,4)
  const units:Amounts={}
  if(d.units===undefined)Object.assign(units,p.wounded)
  else{object(d.units);for(const [id,n] of Object.entries(d.units))units[id]=integer(n,1,p.wounded[id]??0)}
  const rows=Object.entries(units),n=sum(rows.map(x=>x[1])),load=sum(rows.map(([id,n])=>n*wound(id)))
  check(n>0,'暂无伤兵')
  queue('heal','heal',n,{food:Math.ceil(load*cfg.rules.healFood)},Math.ceil(load/effect(p,'clinic').healRate),{units})
  for(const [id,x] of rows)add(p.wounded,id,-x)
  break
 }
 case 'tech.research':{
  need(p,4)
  const tech=byId(cfg.techs,d.techId)
  check(!p.techs.includes(tech.id)&&p.buildings.academy>=tech.level,'请检查太史院等级与研究进度')
  const lack=tech.needs.filter(id=>!p.techs.includes(id)).map(id=>`「${byId(cfg.techs,id).name}」`)
  check(!lack.length,`需先研究${lack.join('、')}`)
  queue('research',tech.id,1,tech.cost,Math.ceil(tech.seconds*100/(100+effect(p,'academy').researchBonus+bonus(p,w,'study'))))
  break
 }
 }
 return {player:p}
}

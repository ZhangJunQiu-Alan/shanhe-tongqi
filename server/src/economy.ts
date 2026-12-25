import {cfg,check,byId,resources,values,integer,object,sum,type Amounts,type Data} from './config.ts'
import {ms,dayOf,weekOf,uid,type Player,type Realm,type Job} from './model.ts'
import {index} from './hex.ts'
import {promoted,promotion,settled} from './corps.ts'

export function need(p:Player,n:number){
 check(p.buildings.keep>=n,`主城达到${n}级后开放`,'LOCKED')
}
export const effect=(p:Player,id:string)=>byId(cfg.buildings,id).levels[p.buildings[id]-1].effect
export function bonus(p:Player,w:Realm,stat:string){
 const a=p.allianceId?w.alliances[p.allianceId]:null
 const local=sum(p.techs.map(id=>byId(cfg.techs,id)).filter(t=>t.stat===stat).map(t=>t.bonus))
 if(!a)return local
 const shared=cfg.season.allianceTechs.find(t=>t.id===stat)
 return local+(shared?(a.techs[stat]??0)*shared.bonus:0)+(stat==='harvest'?a.cities.length*cfg.season.cityBonus:0)+sum(a.cities.map(id=>byId(cfg.map.cities,id).perk).filter(x=>x.stat===stat).map(x=>x.value))
}
// 分城扩充领地、收税，并多带一支队伍
const branches=(p:Player,w:Realm)=>values(w.holds).filter(h=>h.playerId===p.id&&h.kind==='branch'&&!h.end)
const branch=byId(cfg.war.holds,'branch')
export const landCap=(p:Player,w:Realm)=>effect(p,'keep').landCap+sum(branches(p,w).map(h=>h.level*branch.land))
export const teamCap=(p:Player,w:Realm)=>effect(p,'drill').teams+branches(p,w).length
export const capacity=(p:Player,w:Realm)=>Math.floor(effect(p,'store').capacity*(1+bonus(p,w,'capacity')/100))
export function earn(p:Player,w:Realm,rewards:Amounts){
 const cap=capacity(p,w)
 for(const [id,n] of Object.entries(rewards)){
  if(resources.includes(id))p.resources[id]=Math.max(p.resources[id],Math.min(cap,p.resources[id]+n))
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
function calendar(p:Player,w:Realm,t:number){
 const f=p.fest,at=Math.floor((dayOf(w,t)-1)/cfg.fest.tale.days),run=Math.floor((dayOf(w,t)-1)/cfg.fest.trial.days)
 if(f.taleAt!==at)Object.assign(f,{taleAt:at,tale:0,relics:0,bought:{}})
 if(f.trialAt!==run)Object.assign(f,{trialAt:run,trial:0})
 const day=dayOf(w,t),event=Math.floor((day-1)/cfg.events[0].days)
 if(p.day!==day){p.day=day;p.daily={};p.freeUsed=false;p.claimed=[]}
 if(p.eventIndex!==event){p.eventIndex=event;p.eventStats={};p.eventClaimed=0}
 const week=weekOf(w,t)
 if(p.week!==week){p.week=week;p.weekly={};p.weekClaimed=[];p.valorClaimed=0}
}
// 道具增益，某一时刻是否在效
const boost=(p:Player,id:'yield'|'drill',t:number)=>(p.buffs[id]??0)>t?byId(cfg.items,id).percent!:0
export function production(p:Player,w:Realm){
 const rates:Amounts={},levy=p.vassal&&p.vassal.until>p.updatedAt?1-cfg.war.home.levy/100:1
 for(const id of resources){
  const base=sum(cfg.buildings.map(b=>effect(p,b.id)[id]??0))
  const land=sum(p.lands.map(pt=>cfg.map.tiles[index(pt)]).map(t=>t.resource===id?cfg.map.guards[t.level-1].hourly:0))
  rates[id]=Math.floor((base+land+(id==='coin'?sum(branches(p,w).map(h=>h.level*branch.coin)):0))*levy*(1+(bonus(p,w,id)+bonus(p,w,'harvest')+boost(p,'yield',p.updatedAt))/100))
 }
 return rates
}
function accrue(p:Player,w:Realm,t:number){
 if(t<=p.updatedAt)return
 // 增产若在途中到期，分两段计
 const ends=p.buffs.yield??0
 if(ends>p.updatedAt&&ends<t)accrue(p,w,ends)
 calendar(p,w,t)
 const cap=capacity(p,w),hours=(t-p.updatedAt)*w.scale/3600000
 for(const [id,rate] of Object.entries(production(p,w))){
  const gain=hours*rate+(p.fractions[id]??0)
  p.resources[id]=Math.max(p.resources[id],Math.min(cap,p.resources[id]+Math.floor(gain)))
  p.fractions[id]=p.resources[id]>=cap?0:gain-Math.floor(gain)
 }
 p.updatedAt=t
}
export function finish(p:Player,w:Realm,j:Job){
 p.queues.splice(p.queues.indexOf(j),1)
 if(j.kind==='build'){
  p.buildings[j.target]++
  const a=p.allianceId?w.alliances[p.allianceId]:null
  if(a?.roles[p.id]==='leader')a.capacity=effect(p,'embassy').members
 }else if(j.kind==='research')p.techs.push(j.target)
 else if(j.kind==='corps')promoted(p,j.target,j.count,j.branch)
 else p.troops[j.target]+=j.count
 record(p,j.kind)
}
export function settle(p:Player,w:Realm,t:number){
 if(p.shield&&p.shield.until<=t){p.truceAt=Math.max(p.truceAt,p.shield.until+ms(w,cfg.war.truce.rest*3600));p.shield=null}
 const step=ms(w,cfg.rules.staminaSeconds),ticks=Math.floor((t-p.staminaAt)/step)
 p.stamina=Math.min(cfg.rules.staminaCap,p.stamina+ticks)
 p.staminaAt=p.stamina===cfg.rules.staminaCap?t:p.staminaAt+ticks*step
 for(const j of [...p.queues].sort((a,b)=>a.end-b.end)){
  if(j.end>t)break
  accrue(p,w,j.end)
  finish(p,w,j)
 }
 accrue(p,w,t)
}
export function accelerate(p:Player,w:Realm,j:Job,t:number,seconds:number){
 j.end=Math.max(t,j.end-ms(w,seconds))
 if(j.end===t)finish(p,w,j)
}
export function city(p:Player,w:Realm,t:number,type:string,d:Data){
 function queue(kind:Job['kind'],target:string,count:number,cost:Amounts,seconds:number,branch?:string){
  const haste=bonus(p,w,{build:'build',train:'train',heal:'clinic',research:'',corps:'train'}[kind])+(kind==='train'?boost(p,'drill',t):0)
  seconds=Math.ceil(seconds*100/(100+haste))
  const jobs=p.queues.filter(j=>j.kind===kind)
  check(jobs.length<(kind==='build'?cfg.rules.queues:kind==='heal'?4:1)&&!jobs.some(j=>j.target===target),'队列正在使用')
  pay(p,cost)
  p.queues.push({id:uid(),kind,target,count,cost,start:t,end:t+ms(w,seconds),helpers:[],...(branch?{branch}:{})})
 }
 switch(type){
 case 'city.collect':{
  if(p.buildings.keep<4){
   let room=effect(p,'barracks').reserveCap-sum(values(p.troops))-sum(values(p.wounded))
   for(const id of Object.keys(p.troops)){
    const recruits=Math.min(room,Math.max(0,cfg.rules.militiaFloor-p.troops[id]))
    p.troops[id]+=recruits;room-=recruits
   }
  }
  record(p,'collect');break
 }
 case 'city.upgrade':{
  const b=byId(cfg.buildings,d.building),next=b.levels[p.buildings[b.id]]
  need(p,b.unlock);check(next,'已达最高等级')
  if(b.id!=='keep')need(p,next.level)
  else check(next.level<cfg.rules.wallFrom||p.buildings.wall>=next.level-1,'须先加固城墙')
  queue('build',b.id,1,next.cost,next.seconds)
  break
 }
 case 'city.cancel':{
  const j=byId(p.queues,d.queueId)
  check(j.kind==='build','请选择建造队列')
  p.queues.splice(p.queues.indexOf(j),1)
  earn(p,w,j.cost)
  break
 }
 // 加速令通用于营造、征兵、疗伤与研究；所余不足五分钟者可径直完工
 case 'queue.finish':{
  const j=byId(p.queues,d.queueId)
  check(j.end-t<=ms(w,cfg.rules.freeSeconds),'所余工期尚长')
  finish(p,w,j);break
 }
 case 'queue.speed':{
  const j=byId(p.queues,d.queueId)
  object(d.items)
  const spent=cfg.rules.writs.map(x=>({...x,n:integer((d.items as Data)[x.id]??0,0,9999)}))
  check(sum(spent.map(x=>x.n))>0&&Object.keys(d.items).every(k=>spent.some(x=>x.id===k)))
  pay(p,Object.fromEntries(spent.map(x=>[x.id,x.n])))
  accelerate(p,w,j,t,sum(spent.map(x=>x.n*x.seconds)));break
 }
 case 'troop.train':{
  need(p,4)
  const troop=byId(cfg.troops,d.troop),count=integer(d.count,1,50000),b=effect(p,'barracks')
  check(sum(values(p.troops))+sum(values(p.wounded))+sum(p.queues.filter(j=>['train','heal'].includes(j.kind)).map(j=>j.count))+count<=b.reserveCap,'兵营已满')
  record(p,'trainCount',count)
  queue('train',troop.id,count,Object.fromEntries(Object.entries(troop.cost).map(([k,n])=>[k,n*count])),Math.ceil(count/b.trainRate))
  break
 }
 case 'troop.heal':{
  need(p,4)
  check(sum(values(p.wounded))>0,'暂无伤兵')
  for(const [id,n] of Object.entries(p.wounded))if(n){
   queue('heal',id,n,{food:n*cfg.rules.healFood},Math.ceil(n/effect(p,'clinic').healRate))
   p.wounded[id]=0
  }
  break
 }
 // 进阶：升一阶，或在分支之后另开一支；成后该系现有士卒一并换装
 case 'corps.promote':{
  need(p,4)
  if(settled(p,d.troop,d.branch))break
  const x=promotion(p,d.troop,d.branch)
  queue('corps',x.troop,x.rank,x.cost,x.seconds,x.branch)
  break
 }
 case 'tech.research':{
  need(p,4)
  const tech=byId(cfg.techs,d.techId)
  check(!p.techs.includes(tech.id)&&p.buildings.academy>=tech.level,'请检查书院等级与研究进度')
  const lack=tech.needs.filter(id=>!p.techs.includes(id)).map(id=>`「${byId(cfg.techs,id).name}」`)
  check(!lack.length,`须先通晓${lack.join('、')}`)
  queue('research',tech.id,1,tech.cost,Math.ceil(tech.seconds*100/(100+effect(p,'academy').researchBonus)))
  break
 }
 }
 return {player:p}
}
export function claim(p:Player,w:Realm,type:string,d:Data){
 let rewards:Amounts
 if(type==='quest.claim'){
  const q=cfg.quests[p.quests.length]
  check(q&&q.id===(d.questId??d.id),'请依次领取主线奖励')
  check((p.buildings[q.metric]??p.stats[q.metric]??0)>=q.target,'任务尚未完成')
  p.quests.push(q.id);rewards=q.rewards
 }else if(type==='achv.claim'){
  const a=byId(cfg.achievements,d.achievementId??d.achvId??d.id)
  check(!p.achievements.includes(a.id)&&p.lifetime[a.metric]>=a.target,'成就未达成或已领取')
  p.achievements.push(a.id);rewards=a.rewards
 }else if(type==='sign.claim'){
  const day=cfg.daily.sign[p.signDays%7]
  check(p.lastSign!==p.day&&(d.id??d.signId??day.id)===day.id,'签到日期有误或已领取')
  p.signDays++;p.lastSign=p.day;rewards=day.rewards
 }else if(type==='event.claim'){
  const event=cfg.events[p.eventIndex%cfg.events.length],tier=event.tiers[p.eventClaimed]
  check(event.id===(d.eventId??d.id)&&tier&&p.eventStats[event.metric]>=tier.target,'活动未达成或已结束')
  rewards=tier.rewards;p.eventClaimed++
 }else if(type==='online.claim'){
  const x=cfg.daily.online[p.daily.gifts??0]
  check(x&&(p.daily.online??0)>=x.minutes*60,'在线时长未足或已领完')
  p.daily.gifts=(p.daily.gifts??0)+1;rewards=x.rewards
 }else if(type==='week.claim'){
  need(p,4)
  const task=byId(cfg.weekly,d.id)
  check(!p.weekClaimed.includes(task.id)&&p.weekly[task.metric]>=task.target,'本周任务未达成或已领取')
  p.weekClaimed.push(task.id);p.pass.points+=task.points;rewards=task.rewards
 }else if(type==='valor.claim'){
  const x=cfg.war.valor[p.valorClaimed]
  check(x&&(p.weekly.valor??0)>=x.need,'武勋未足或已领完')
  p.valorClaimed++;rewards=x.rewards
 }else if(type==='pass.claim'){
  const next=cfg.pass.levels[p.pass.claimed]
  check(next&&p.pass.points>=next.level*cfg.pass.step,'岁功未满')
  p.pass.claimed++;record(p,'passLevel');rewards=next.rewards
 }else if(type==='shop.buy'){
  need(p,5)
  const x=byId(cfg.shops.wares,d.wareId),at=x.period==='day'?p.day:p.week,had=p.bought[x.id]
  const n=had?.at===at?had.n:0
  check(n<x.limit,'本期限购已满')
  check(!x.tactic||!p.library.includes(x.tactic),'已习得此战法')
  pay(p,x.cost);p.bought[x.id]={at,n:n+1};rewards=x.gives
  if(x.tactic)p.library.push(x.tactic)
 }else{
  need(p,4)
  if(type==='daily.claim'){
   const task=byId(cfg.daily.tasks,d.dailyId??d.id)
   check(!p.claimed.includes(task.id)&&p.daily[task.metric]>=task.target,'今日任务未达成或已领取')
   p.claimed.push(task.id);p.daily.points=(p.daily.points??0)+task.points;p.pass.points+=task.points;rewards=task.rewards
  }else{
   const chest=byId(cfg.daily.chests,d.chestId??d.id)
   check(!p.claimed.includes(chest.id)&&p.daily.points>=chest.points,'活跃不足或已领取')
   p.claimed.push(chest.id);rewards=chest.rewards
  }
 }
 earn(p,w,rewards)
 return {player:p,rewards}
}

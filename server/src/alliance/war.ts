// 同盟战争：任务、宣战、军令、分组、军事建筑、断粮与州郡积分。
import {byId,cfg,check,integer,object,own,str,sum,values,type Amounts,type Data} from '../core/config.ts'
import {disc,distance,key,type Point} from '../core/hex.ts'
import {dayOf,ms,uid,type Alliance,type Build,type Order,type March,type Player,type Realm,type War} from '../core/model.ts'
import {need,record} from '../city/economy.ts'
import {clean} from '../core/moderation.ts'
import {coordinate} from '../social/social.ts'
import {guild,rank} from './alliance.ts'
import {allow,award,can,chronicle as note,credit,deed,deposit,feat,gain,levelOf,spend,total} from './ledger.ts'
import {log} from './log.ts'
import {farmDaily} from './farm.ts'
import {areas,borders,ownerAt} from './land.ts'
import {daily} from './perks.ts'
import {clearing,crowded,emptySite} from '../world/nodes.ts'
import type {Context} from '../core/context.ts'

const W=cfg.war,A=cfg.alliance
const HOUR=3600000
const SUPPLY=['hq','flag','fort','depot']
// 正式友盟眼下停用，旧盟约留档而不生效
export const pactOf=(w:Realm,a:string|null|undefined,b:string|null|undefined)=>A.diplomacy&&a&&b?w.pacts.find(x=>x.state!=='offer'&&(x.a===a&&x.b===b||x.a===b&&x.b===a)):undefined
export const warOf=(w:Realm,a:string|null|undefined,b:string|null|undefined,t:number)=>a&&b?w.wars.find(x=>x.start<=t&&x.end>t&&(x.a===a&&x.b===b||x.a===b&&x.b===a)):undefined
const allianceOf=(w:Realm,id:string)=>w.roster[id]?.allianceId??null
export function allied(w:Realm,p:Player,id:string|undefined|null){
 if(!id)return false
 const other=allianceOf(w,id)
 return id===p.id||!!p.allianceId&&(other===p.allianceId||!!pactOf(w,p.allianceId,other))
}
export const grand=(w:Realm,t:number)=>w.phase===2&&dayOf(w,t)%W.grandEvery===0
export const kindOf=(b:Build)=>byId(W.structures,b.kind)
// ---- 持续占领积分与城池、农田的产出：随时长累积，整数入账，零头留待下回 ----
export function tally(w:Realm,a:Alliance,t:number){
 if(t<a.pointsAt)return
 const hours=(t-a.pointsAt)*w.scale/HOUR,tier=(id:string)=>byId(cfg.map.cities,id).tier
 a.pointsAt=t
 gain(a,'hold',hours*sum(a.cities.map(id=>W.pointsHour[tier(id)])))
 if(A.season.points.territoryHour)gain(a,'territory',hours*(areas(w)[a.id]??0)*A.season.points.territoryHour)
 const made=Object.entries(daily(w,a)).map(([k,n])=>[k,n/24])
 made.push(['coin',sum(a.cities.filter(id=>!w.cities[id].idle).map(id=>W.tributeHour[tier(id)]))],['farm',farmDaily(w,a)/24])
 const crop:Amounts={},c={w,now:t}
 for(const [k,n] of made as [string,number][]){
  const all=(a.crop[k]??0)+hours*n,whole=Math.floor(all+1e-6)
  a.crop[k]=all-whole
  if(whole)crop[k]=whole
 }
 const {farm,...rest}=crop
 deposit(c,a,rest,'crop',{merge:true})
 if(farm)deposit(c,a,{food:farm},'farmed',{merge:true})
 total(a)
}
// 领土将变之前，各盟先按旧界结清领土积分
export function survey(c:{w:Realm,now:number}){if(A.season.points.territoryHour)for(const a of values(c.w.alliances))tally(c.w,a,c.now)}
// ---- 断粮：离最近的粮源越远，战力越低 ----
export function hunger(w:Realm,p:Player,pt:Point){
 const sources:[Point,number][]=p.home?[[p.home,W.supplyRange]]:[]
 if(p.allianceId){
  for(const b of values(w.builds))if(b.allianceId===p.allianceId&&!b.end&&SUPPLY.includes(b.kind))sources.push([b,kindOf(b).range])
  for(const id of w.alliances[p.allianceId].cities)sources.push([byId(cfg.map.cities,id),W.cityRange])
 }
 for(const h of values(w.holds))if(!h.end&&(h.playerId===p.id||!!p.allianceId&&allianceOf(w,h.playerId)===p.allianceId))sources.push([h,byId(W.holds,h.kind).range])
 const far=Math.min(...sources.map(([s,n])=>Math.max(0,distance(s,pt)-n)))
 return Math.min(W.supplyMax,far*W.supplyStep)
}
export const starved=(n:number):Amounts=>n?{force:-n,mind:-n,guard:-n,speed:-n}:{}
export const near=(w:Realm,allianceId:string|null,kind:string,pt:Point)=>values(w.builds).find(b=>b.allianceId===allianceId&&b.kind===kind&&!b.end&&distance(b,pt)<=byId(W.structures,kind).range)
// 敌方拒马左近诸格：每一格多耗几步
export function snares(w:Realm,p:Player){
 return new Set(values(w.builds).filter(b=>b.kind==='barricade'&&!b.end&&b.allianceId!==p.allianceId&&!pactOf(w,p.allianceId,b.allianceId)).flatMap(b=>disc(b,byId(W.structures,'barricade').range)))
}
// 烽燧示警
export function beacons(c:Context,m:March){
 const p=c.player(m.playerId)
 if(!['siege','raze'].includes(m.action)&&!m.rallyId)return
 for(const a of values(c.w.alliances)){
  if(a.id===p.allianceId||pactOf(c.w,a.id,p.allianceId))continue
  if(near(c.w,a.id,'beacon',m.to))c.push('beacon',{march:m,name:p.name,alliance:p.allianceId?c.w.alliances[p.allianceId].name:null},Object.keys(a.roles))
 }
}
// ---- 战果：杀敌、拔寨、破城都记入同盟战争 ----
export function score(c:Context,p:Player,foe:string|null|undefined,n:number){
 const war=warOf(c.w,p.allianceId,foe,c.now)
 if(war&&p.allianceId){war.score[p.allianceId]=(war.score[p.allianceId]??0)+Math.round(n);if(n>0)fought(war,p)}
 return !!war
}
// 本场实际交战者，按所在同盟分记；盟战贡献只发给他们
export function fought(war:War,p:Player){const x=(war.fought??={})[p.allianceId!]??=[];if(!x.includes(p.id))x.push(p.id)}
// 同一目标的同类军令，每日只算领命一次
function heed(p:Player,o:Order){const k=`heed:${o.type}:${key(o)}`;if(!p.daily[k]){p.daily[k]=1;record(p,'heed')}}
// 按军令行事者记功
export function fulfil(c:Context,p:Player,m:March){
 const a=p.allianceId?c.w.alliances[p.allianceId]:null
 for(const o of a?.orders??[]){
  if(o.until<c.now||o.done.includes(p.id)||o.to&&!o.to.includes(p.id)||!o.heeded.includes(p.id)||distance(o,m.to)>1||!byId(W.orders,o.type).actions.includes(m.action))continue
  if(o.group&&!a!.groups.find(g=>g.id===o.group)?.members.includes(p.id))continue
  // 一次出征只算一条；同一目标同类军令每日只奖一次，撤了重发也不再给
  const once=`order:${o.type}:${key(o)}`
  o.done.push(p.id)
  if(p.daily[once])break
  p.daily[once]=1;p.merit+=5
  credit(c,a,p.id,A.contribution.mission,'mission',{id:o.id});award(a,'mission','mission')
  c.mail(p,'任务已完成',`你已完成同盟任务，获得同盟贡献${A.contribution.mission}。`)
  break
 }
}
export function razed(c:Context,b:Build,by:Player|null){
 const owner=c.w.alliances[b.allianceId]
 if(b.kind==='farm'&&owner)tally(c.w,owner,c.now)
 if(A.territory.reach[b.kind])survey(c)
 delete c.w.builds[key(b)]
 if(A.territory.reach[b.kind])c.push('land',{})
 c.local('map.update',{q:b.q,r:b.r,build:null},[b],Object.keys(c.w.alliances[b.allianceId]?.roles??{}))
 if(!by)return
 const a=c.w.alliances[b.allianceId],mine=by.allianceId?c.w.alliances[by.allianceId]:null
 const x={at:c.now,kind:'build' as const,name:kindOf(b).name,fell:true,q:b.q,r:b.r}
 note(a,{...x,side:'defend',foe:mine?.name??by.name});note(mine,{...x,side:'attack',foe:a.name});feat(mine,by.id,'raze')
 log(c,a,'event',{kind:'razed',id:b.kind,foe:mine?.name??by.name});if(mine)log(c,mine,'event',{kind:'raze',id:b.kind,foe:a.name,by:by.id})
 c.chronicle(`${by.allianceId?c.w.alliances[by.allianceId].name:by.name}拆除了${a.name}的${kindOf(b).name}。`)
}
function endWar(c:Context,x:typeof c.w.wars[number]){
 const w=c.w,a=w.alliances[x.a],b=w.alliances[x.b]
 w.wars=w.wars.filter(y=>y!==x)
 if(!a||!b)return
 const [p,q]=[x.score[a.id]??0,x.score[b.id]??0],winner=p>q?a:q>p?b:null
 for(const [side,foe] of [[a,b],[b,a]])log(c,side,'event',{kind:winner?side===winner?'warWon':'warLost':'warDrawn',foe:foe.name})
 for(const side of [a,b]){
  const won=side===winner
  if(won){if(x.lost)gain(side,'war',A.season.points.victory);deposit(c,side,{coin:W.warCost},'victory')}
  const men=x.fought?.[side.id]??[],n=A.contribution.war[won?'win':winner?'lose':'draw']
  for(const id of Object.keys(side.roles)){
   const m=c.player(id),got=men.includes(id)?n:0;credit(c,side,id,got,'war',{id:x.id})
   c.mail(m,'盟战结束',`与${side===a?b.name:a.name}的盟战已结束，战绩${side===a?p:q}比${side===a?q:p}。${won?'本场获胜':winner?'本场战败':'本场平局'}，${got?`获得同盟贡献${got}。`:'你本场未参与交战，无同盟贡献。'}`)
  }
 }
 c.chronicle(winner?`${winner.name}在与${winner===a?b.name:a.name}的战争中胜出。`:`${a.name}与${b.name}的战争结束，未分胜负。`)
}
export function disband(w:Realm,id:string){
 w.pacts=w.pacts.filter(x=>x.a!==id&&x.b!==id);w.wars=w.wars.filter(x=>x.a!==id&&x.b!==id)
 for(const [k,b] of Object.entries(w.builds))if(b.allianceId===id)delete w.builds[k]
}
export function warTick(c:Context){
 const w=c.w
 for(const b of values(w.builds))if(b.end&&b.end<=c.now){
  if(b.kind==='farm'){tally(w,w.alliances[b.allianceId],c.now);b.level=(b.level??0)+1}
  if(A.territory.reach[b.kind])survey(c)
  b.end=0;deed(c,w.alliances[b.allianceId],'build');if(A.territory.reach[b.kind])c.push('land',{})
  c.local('map.update',{q:b.q,r:b.r,build:b},[b],Object.keys(w.alliances[b.allianceId].roles))
 }
 w.pacts=w.pacts.filter(x=>x.state!=='ending'||x.end>c.now)
 settleWars(c)
}
export function settleWars(c:Context){for(const x of [...c.w.wars])if(x.end<=c.now)endWar(c,x)}
// 各类工事的数量上限；旗帜随同盟等级
export const limits=(a:Alliance)=>Object.fromEntries(W.structures.map(k=>[k.id,k.id==='flag'?levelOf(a).flags:k.limit]))
export function siteFree(w:Realm,pt:Point){
 check(emptySite(w,pt),'请选择空地')
 const near=crowded(w,pt,false);check(!near,near??'')
}
export function checkBuild(w:Realm,p:Player,pt:Point,kind=''){
 siteFree(w,pt)
 const a=p.allianceId?w.alliances[p.allianceId]:undefined
 if(kind==='flag'||kind==='hq'){const holder=ownerAt(w,pt);check(!holder||holder===a!.id,'此处已是其他同盟的领土')}
 if(kind==='flag'&&A.territory.connect){check(borders(w,a!.id,pt,A.territory.reach.flag),'旗帜须与本盟领土相接');return}
 const range=W.buildRange
 check(p.home&&distance(p.home,pt)<=range||a&&(values(w.builds).some(b=>b.allianceId===a.id&&b.kind==='fort'&&!b.end&&distance(b,pt)<=range)||a.cities.some(id=>distance(byId(cfg.map.cities,id),pt)<=range)),'须在主城、本盟要塞或城池12格内建造')
}
export function strategy(c:Context,p:Player,type:string,d:Data){
 const w=c.w
 need(p,cfg.rules.gate.alliance)
 const a=guild(w,p),level=rank(a,p.id)
 const tell=()=>c.push('alliance.update',a,Object.keys(a.roles))
 switch(type){
 case 'war.info':{
  tally(w,a,c.now)
  const name=(id:string)=>w.alliances[id]?.name??'已解散同盟'
  return {pacts:w.pacts.filter(x=>A.diplomacy&&(x.a===a.id||x.b===a.id)).map(x=>({...x,names:{[x.a]:name(x.a),[x.b]:name(x.b)}})),
   limits:limits(a),area:areas(w)[a.id]??0,battles:a.battles,
   wars:w.wars.filter(x=>x.a===a.id||x.b===a.id).map(x=>({...x,names:{[x.a]:name(x.a),[x.b]:name(x.b)}})),
   builds:values(w.builds).filter(b=>b.allianceId===a.id),alliances:values(w.alliances).filter(x=>x.id!==a.id).map(x=>({id:x.id,name:x.name,tag:x.tag,badge:x.badge,level:x.level,count:Object.keys(x.roles).length,cities:x.cities.length})),
   grand:grand(w,c.now)}
 }
 // 分组
 case 'group.save':{
  allow(a,p,'group','请由盟主或副盟主编组')
  const name=clean(str(d.name,8)),leader=d.leader===null||d.leader===undefined?null:str(d.leader)
  check(Array.isArray(d.members)&&d.members.length<=60)
  const members=[...new Set(d.members.map(x=>str(x)))]
  check(members.every(id=>Object.hasOwn(a.roles,id))&&(!leader||members.includes(leader)),'编组名单有误')
  let g=a.groups.find(x=>x.id===d.groupId)
  if(!g){check(a.groups.length<W.groups,'编组已满');g={id:uid(),name,leader,members:[]};a.groups.push(g)}
  for(const x of a.groups)x.members=x.members.filter(id=>!members.includes(id))
  Object.assign(g,{name,leader,members})
  for(const x of a.groups)if(x.leader&&!x.members.includes(x.leader))x.leader=null
  break
 }
 case 'group.remove':
  check(can(a,p.id,'group')&&a.groups.some(g=>g.id===d.groupId),'无权解散此组')
  a.groups=a.groups.filter(g=>g.id!==d.groupId);a.orders=a.orders.filter(o=>o.group!==d.groupId) // 组既解散，其军令一并撤回，不转为全盟军令
  break
 // 军令
 case 'order.issue':{
  const group=d.group===null||d.group===undefined?null:byId(a.groups,d.group)
  check(can(a,p.id,'order')||!!group&&group.leader===p.id,'官员可号令全盟，组长可号令本组')
  // 指派到人：名单上的成员视同已领命
  let to:string[]|null=null
  if(d.members!==undefined&&d.members!==null){
   allow(a,p,'mission','请由官员以上指派任务')
   check(Array.isArray(d.members)&&d.members.length>0&&d.members.length<=cfg.map.realmCap)
   to=[...new Set(d.members.map(x=>str(x)))];check(to.every(id=>Object.hasOwn(a.roles,id)),'指派名单有误')
   check(!group||to.every(id=>group.members.includes(id)),'只能指派本组成员')
  }
  const pt=coordinate(d),kind=byId(W.orders,d.type)
  a.orders=a.orders.filter(o=>o.until>c.now)
  check(a.orders.length<W.maxOrders,'军令过多，请先撤回旧军令')
  const o={...pt,...(d.strike===undefined||d.strike===null?{}:{strike:integer(d.strike,c.now,c.now+ms(w,W.orderHours*3600))}),id:uid(),type:kind.id,group:group?.id??null,text:clean(str(d.text??'',48,0)),by:p.id,at:c.now,until:c.now+ms(w,W.orderHours*3600),...(to?{to}:{}),heeded:to??[p.id],done:[] as string[]}
  a.orders.unshift(o)
  if(to)for(const id of to){
   const mate=c.player(id);if(id!==p.id)heed(mate,o)
   if(id!==p.id)c.alert(mate,'{0}向你指派了作战任务',p.name)
  }
  c.push('order',{order:o,name:p.name},to??(group?group.members:Object.keys(a.roles)))
  break
 }
 case 'order.heed':{
  const o=byId(a.orders,d.orderId)
  check(o.until>c.now&&!o.heeded.includes(p.id),'军令已过期或已接取');check(!o.to||o.to.includes(p.id),'该任务已指派给其他成员')
  check(!o.group||a.groups.find(g=>g.id===o.group)?.members.includes(p.id),'该军令不属于本组')
  o.heeded.push(p.id);heed(p,o);break
 }
 case 'order.cancel':{
  const o=byId(a.orders,d.orderId)
  check(can(a,p.id,'order')||o.by===p.id,'无权撤回该军令');a.orders=a.orders.filter(x=>x!==o);break
 }
 // 作战路线：官员在舆图上落笔，全盟可见
 case 'route.draw':{
  allow(a,p,'route','请由官员以上绘制路线')
  a.routes=a.routes.filter(x=>x.until>c.now)
  check(a.routes.length<W.routes.limit,'路线数量已满，请先清除旧路线')
  check(Array.isArray(d.points)&&d.points.length>=2&&d.points.length<=W.routes.points,'路线须有二至十二个点')
  const points=d.points.map(x=>{object(x);return coordinate(x)})
  a.routes.unshift({id:uid(),by:p.id,name:p.name,text:clean(str(d.text??'',24,0)),color:integer(d.color??0,0,4),points,at:c.now,until:c.now+ms(w,W.routes.hours*3600)});break
 }
 case 'route.erase':{
  const x=byId(a.routes,d.routeId)
  check(level<=1||x.by===p.id,'无权清除此路线');a.routes=a.routes.filter(y=>y!==x);break
 }
 // 外交
 case 'pact.offer':{
  check(A.diplomacy,'同盟之间暂不开放结盟')
  const other=own(w.alliances,str(d.allianceId)),mine=(id:string)=>w.pacts.filter(x=>x.state!=='offer'&&(x.a===id||x.b===id)).length
  check(level<=1&&other.id!==a.id,'请由盟主或副盟主操作外交')
  check(!w.wars.some(x=>[x.a,x.b].includes(a.id)&&[x.a,x.b].includes(other.id)),'两盟正在交战')
  check(!w.pacts.some(x=>[x.a,x.b].includes(a.id)&&[x.a,x.b].includes(other.id)),'已结盟或已有结盟申请')
  check(mine(a.id)<W.maxPacts,'友盟数量已满')
  w.pacts.push({id:uid(),a:a.id,b:other.id,state:'offer',by:p.id,at:c.now,end:0})
  for(const [id,role] of Object.entries(other.roles))if(role==='leader'||role==='deputy')c.mail(c.player(id),'收到结盟申请',`${a.name}申请与本盟结为友盟，请在同盟外交中处理。`)
  break
 }
 case 'pact.accept':case 'pact.refuse':{
  check(A.diplomacy,'同盟之间暂不开放结盟')
  const x=byId(w.pacts,d.pactId)
  check(level<=1&&x.state==='offer'&&(x.b===a.id||type==='pact.refuse'&&x.a===a.id),'无权处理该结盟申请')
  if(type==='pact.refuse')w.pacts=w.pacts.filter(y=>y!==x)
  else{
   for(const id of [x.a,x.b])check(w.pacts.filter(y=>y.state!=='offer'&&(y.a===id||y.b===id)).length<W.maxPacts,'友盟数量已满')
   x.state='active';x.at=c.now
   c.chronicle(`${w.alliances[x.a].name}与${a.name}结为友盟。`)
   c.push('alliance.update',w.alliances[x.a],Object.keys(w.alliances[x.a].roles))
  }
  break
 }
 case 'pact.break':{
  check(A.diplomacy,'同盟之间暂不开放结盟')
  const x=byId(w.pacts,d.pactId)
  check(level<=1&&x.state==='active'&&(x.a===a.id||x.b===a.id),'无权解除此盟约')
  x.state='ending';x.end=c.now+ms(w,W.breakHours*3600)
  c.chronicle(`${a.name}宣布与${w.alliances[x.a===a.id?x.b:x.a].name}解盟，十二小时后生效。`)
  break
 }
 case 'war.declare':{
  const other=own(w.alliances,str(d.allianceId))
  check(can(a,p.id,'declare')&&other.id!==a.id,'请由盟主或副盟主宣战')
  check(w.phase>=1,'开荒期内不可宣战')
  check(!A.diplomacy||!w.pacts.some(x=>x.state!=='offer'&&[x.a,x.b].includes(a.id)&&[x.a,x.b].includes(other.id)),'友盟之间需先解盟')
  check(!w.wars.some(x=>[x.a,x.b].includes(a.id)&&[x.a,x.b].includes(other.id)),'两盟正在交战')
  check(w.wars.filter(x=>x.a===a.id).length<W.maxWars&&a.funds>=W.warCost,'同时宣战过多，或同盟资金不足')
  spend(c,a,{coin:W.warCost},'war',{by:p.id})
  log(c,a,'event',{kind:'declare',foe:other.name,by:p.id});log(c,other,'event',{kind:'declared',foe:a.name})
  const start=c.now+ms(w,W.warPrepHours*3600)
  if(A.diplomacy)w.pacts=w.pacts.filter(x=>!([x.a,x.b].includes(a.id)&&[x.a,x.b].includes(other.id)))
  w.wars.push({id:uid(),a:a.id,b:other.id,by:p.id,start,end:start+ms(w,W.warHours*3600),score:{[a.id]:0,[other.id]:0}})
  c.chronicle(`${a.name}向${other.name}宣战，一小时后开战。`)
  for(const id of Object.keys(other.roles))c.mail(c.player(id),'宣战通知',`${a.name}已向本盟宣战，一小时后开战，为期两日。`)
  c.push('alliance.update',other,Object.keys(other.roles))
  break
 }
 // 军事建筑
 case 'build.raise':{
  const pt=coordinate(d),kind=byId(W.structures,d.kind),k=key(pt)
  allow(a,p,kind.id==='hq'?'hq':'raise',kind.id==='hq'?'请由盟主或副盟主建造总部':'仅官员及以上可建造')
  check(kind.id!=='farm');checkBuild(w,p,pt,kind.id)
  const all=values(w.builds)
  check(all.filter(b=>b.allianceId===a.id&&b.kind===kind.id).length<limits(a)[kind.id],'此类建筑已达上限')
  check(a.funds>=kind.cost,'同盟资金不足')
  spend(c,a,{coin:kind.cost},'raise',{by:p.id,id:kind.id})
  const b:Build={...pt,id:uid(),kind:kind.id,allianceId:a.id,by:p.id,start:c.now,end:c.now+ms(w,kind.seconds),hp:kind.hp}
  w.builds[k]=b;clearing(c,b);record(p,'raise')
  c.local('map.update',{...pt,build:b},[pt],Object.keys(a.roles))
  break
 }
 case 'build.repair':case 'build.remove':{
  const b=own(w.builds,key(coordinate(d)))
  check(can(a,p.id,b.kind==='hq'?'hq':'raise')&&b.allianceId===a.id&&b.kind!=='farm','无权操作此建筑')
  if(type==='build.remove'){
   check(!values(w.marches).some(m=>m.base&&key(m.base)===key(b)),'仍有队伍驻扎于此')
   razed(c,b,null)
  }else{
   const missing=kindOf(b).hp-b.hp,cost=Math.ceil(missing*kindOf(b).cost/kindOf(b).hp/2)
   check(missing>0&&a.funds>=cost,'无需维修，或同盟资金不足')
   spend(c,a,{coin:cost},'repair',{by:p.id,id:b.kind});b.hp=kindOf(b).hp;c.local('map.update',{q:b.q,r:b.r,build:b},[b],Object.keys(a.roles))
  }
  break
 }
 }
 tell()
 return {alliance:a}
}

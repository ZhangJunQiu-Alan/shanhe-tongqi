// 城防、分城营寨、臣服、坚守、迁城与流浪：一人一家的根基。
import {byId,cfg,check,own,str,values,resources,type Data} from '../core/config.ts'
import {randomInt} from 'node:crypto'
import {disc,distance,index,key,point,type Point} from '../core/hex.ts'
import {ms,uid,type Hold,type Player,type Realm} from '../core/model.ts'
import {capacity,earn,need,pay,plunder,record,regrow,wallMax} from '../city/economy.ts'
export {wallMax,wallNow} from '../city/economy.ts'
import {clean} from '../core/moderation.ts'
import {returnHome} from './march.ts'
import {checkBuild,warOf} from '../alliance/war.ts'
import {deposit} from '../alliance/ledger.ts'
import {clearing,crowded,emptySite} from './nodes.ts'
import type {Context} from '../core/context.ts'

const W=cfg.war,HOUR=3600
export const holdKind=(id:string)=>byId(W.holds,id)
export const mineHolds=(w:Realm,id:string)=>values(w.holds).filter(h=>h.playerId===id)
export const built=(h:Hold|undefined):h is Hold=>!!h&&!h.end
export const holdMax=(h:Hold)=>holdKind(h.kind).hp*h.level
export const holdNow=(w:Realm,h:Hold,now:number)=>regrow(w,h.hp,h.at,holdMax(h),W.home.regen,now)
export function townNow(w:Realm,id:string,now:number){
 const x=w.cities[id],max=byId(cfg.map.cities,id).hp
 return {hp:regrow(w,x.hp,x.at,max,W.cityRegen,now),broken:now-x.brokenAt<ms(w,W.waveMinutes*60)?x.broken:0}
}
export const vassal=(p:Player,now:number)=>p.vassal&&p.vassal.until>now?p.vassal:null
export const braced=(p:Player,now:number)=>!!p.brace&&p.brace.from<=now&&p.brace.until>now
// ---- 免战：protectedUntil 兼管新手保护与免战牌，shield 记的是牌 ----
export const shielded=(p:Player,now:number)=>!!p.shield&&p.shield.from<=now&&p.shield.until>now
export const rookie=(p:Player,now:number)=>p.protectedUntil>now&&!shielded(p,now)
// 免战牌在两盟交战期间只护主城，不护城寨；新手保护则一概护住
export const guarded=(w:Realm,p:Player,target:Player,home:boolean,now:number)=>target.protectedUntil>now&&(home||!shielded(target,now)||!warOf(w,p.allianceId,target.allianceId,now))
export const refusal=(target:Player,now:number)=>shielded(target,now)?'对方处于免战状态':'对方尚在保护期'
// 主动进犯：庇护即刻作废，且一时不得再挂牌
export function provoke(c:Context,p:Player){
 p.truceAt=Math.max(p.truceAt,c.now+ms(c.w,W.truce.feud*HOUR))
 expose(c,p)
}
export function expose(c:Context,p:Player){
 if(p.protectedUntil<=c.now)return
 p.protectedUntil=c.now;p.shield=null
 if(p.home)c.local('map.update',{...p.home,shield:0},[p.home],[p.id])
}
// 臣服之人不得与宗主为敌
export function loyal(w:Realm,p:Player,foe:string|null|undefined,now:number){
 const v=vassal(p,now)
 return !!v&&!!foe&&(v.by===foe||!!v.allianceId&&w.roster[foe]?.allianceId===v.allianceId)
}
export function release(c:Context,p:Player){
 p.vassal=null;p.calm=c.now+ms(c.w,W.home.calmHours*HOUR)
 if(p.home)c.local('map.update',{...p.home,vassal:null},[p.home],[p.id])
}
// 主城失守：献出一成库存，暂奉对方为主；城池仍归自己
export function subdue(c:Context,p:Player,target:Player){
 const w=c.w,a=p.allianceId?w.alliances[p.allianceId]:null
 // 仓库装不下的不取
 const room=capacity(p,w),loot=Object.fromEntries(Object.entries(plunder(target,w)).map(([id,n])=>[id,Math.min(n,Math.max(0,Math.floor(room-p.resources[id])))]))
 for(const [id,n] of Object.entries(loot))target.resources[id]-=n
 earn(p,w,loot)
 if(a)deposit(c,a,{coin:W.home.tribute*target.buildings.keep},'tribute',{by:p.id})
 const until=c.now+ms(w,W.home.vassalHours*HOUR)
 target.vassal={by:p.id,allianceId:p.allianceId,name:a?.name??p.name,until}
 target.calm=until+ms(w,W.home.calmHours*HOUR)
 target.wall={hp:wallMax(target),at:c.now};target.truceAt=Math.max(target.truceAt,c.now+ms(w,W.truce.fall*HOUR))
 p.merit+=30;record(p,'subdue')
 c.mail(target,'主城失守',`${p.name}攻破了你的主城，掠夺了仓库保护以外10%的库存。你已臣服于${a?.name??p.name}，24小时后自动解除，期间主城处于免战状态，部队仍可正常调遣。也可资源赎回，或请盟友解围。`)
 c.alert(target,'主城被{0}攻破',p.name)
 c.chronicle(`${p.name}攻破了${target.name}的主城。`)
 c.local('map.update',{...target.home!,vassal:target.vassal.name},[target.home!],[target.id,p.id])
}
const calm=(w:Realm,id:string)=>!values(w.marches).some(m=>m.playerId===id)
// ---- 迁城：各种迁法共用 ----
// 此刻为何动不得身
export function stuck(c:Context,p:Player){
 const w=c.w
 return !calm(w,p.id)?'请先召回全部队伍':vassal(p,c.now)?'臣服期内不可迁城':
  values(w.marches).some(m=>m.action==='siege'&&m.status==='outbound'&&!m.hush&&key(m.to)===key(p.home!))?'敌军已在途中，此时不可迁城':null
}
export function landing(w:Realm,pt:Point,self=''):string|null{
 return emptySite(w,pt)?crowded(w,pt,true,self):'请选择空地'
}
export function berth(w:Realm,p:Player,ally:boolean,at:Point|null):{to:Point|null,why:string|null}{
 if(ally){
  const a=p.allianceId?w.alliances[p.allianceId]:null,seat=(id:string)=>{const k=Object.keys(w.homes).find(k=>w.homes[k]===id);if(!k)return null;const [q,r]=k.split(',').map(Number);return {q,r}}
  if(!a)return {to:null,why:'尚未加入同盟'}
  const mates=Object.keys(a.roles).filter(id=>id!==p.id),chief=mates.find(id=>a.roles[id]==='leader'),near=mates.map(seat).filter(x=>x!==null).sort((x,y)=>distance(x,p.home!)-distance(y,p.home!))
  if(at&&(w.homes[key(at)]===p.id||!mates.includes(w.homes[key(at)])))return {to:null,why:'此处并非盟友的主城'}
  const by=at??(chief&&seat(chief))??near[0]
  if(!by)return {to:null,why:'盟友尚未入驻大地图'}
  const list=disc(by,W.relocate.near).map(point).filter(t=>!landing(w,t,p.id)).sort((x,y)=>distance(x,by)-distance(y,by))
  return list[0]?{to:{q:list[0].q,r:list[0].r},why:null}:{to:null,why:'盟友城外已无空地'}
 }
 const region=cfg.map.tiles[index(p.home!)].region
 const pool=cfg.map.tiles.flatMap((t,i)=>t.region===region?[point(i)]:[]).filter(t=>distance(t,p.home!)>W.relocate.near&&!landing(w,t,p.id))
 const t=pool.length?pool[randomInt(pool.length)]:null
 return t?{to:t,why:null}:{to:null,why:'本州已无可迁城的空地'}
}
export function resettle(c:Context,p:Player,to:Point){
 const w=c.w,old=p.home!
 for(const m of values(w.marches))if(m.status==='stationed'&&key(m.to)===key(old))returnHome(c,m)
 delete w.homes[key(old)]
 w.homes[key(to)]=p.id;p.home=to
 clearing(c,to)
 c.local('map.update',{...old,home:null,shield:0},[old],[p.id])
 c.local('map.update',{...to,home:p.id,ownerName:p.name,keep:p.buildings.keep,shield:p.protectedUntil>c.now?p.protectedUntil:0},[to],[p.id])
}
export function holdOut(w:Realm,h:Hold){return {...h,ownerName:w.roster[h.playerId]?.name??'',allianceId:w.roster[h.playerId]?.allianceId??null}}
export function showHold(c:Context,h:Hold){c.local('map.update',{q:h.q,r:h.r,hold:holdOut(c.w,h)},[h],[h.playerId])}
export function estate(c:Context,p:Player,type:string,d:Data,at:Point|null,spawn:(c:Context,p:Player)=>Point|null){
 const w=c.w,k=at?key(at):''
 check(p.home,'请先迁入出生州')
 switch(type){
 case 'hold.raise':{
  const kind=holdKind(str(d.kind)),mine=mineHolds(w,p.id),n=mine.filter(h=>h.kind===kind.id).length
  need(p,kind.keep[0])
  check(n<kind.keep.length&&p.buildings.keep>=kind.keep[n],'此类建筑已达上限，升级主城可增加上限')
  checkBuild(w,p,at!)
  pay(p,kind.cost)
  const h:Hold={...at!,id:uid(),kind:kind.id,playerId:p.id,name:d.name?clean(str(d.name,8)):kind.name,level:1,start:c.now,end:c.now+ms(w,kind.seconds),hp:kind.hp,at:c.now,calm:0}
  w.holds[k]=h;clearing(c,h);record(p,'settle');showHold(c,h);break
 }
 case 'hold.upgrade':{
  const h=own(w.holds,k),kind=holdKind(h.kind)
  check(h.playerId===p.id&&built(h),'该建筑尚未建成，或不属于你')
  check(h.level<kind.maxLevel&&h.level*3+7<=p.buildings.keep,'已达上限，或主城等级不足')
  pay(p,Object.fromEntries(Object.entries(kind.cost).map(([x,n])=>[x,n*(h.level+1)])))
  h.level++;h.hp=holdMax(h);h.at=c.now;h.start=c.now;h.end=c.now+ms(w,kind.seconds*h.level);showHold(c,h);break
 }
 case 'hold.remove':{
  const h=own(w.holds,k)
  check(h.playerId===p.id&&!values(w.marches).some(m=>m.base&&key(m.base)===k||m.status!=='returning'&&key(m.to)===k),'仍有队伍驻扎于此')
  delete w.holds[k];c.local('map.update',{...at!,hold:null},[at!],[p.id]);break
 }
 case 'map.move':{
  const why=landing(w,at!,p.id);check(!why,why??'')
  const bar=stuck(c,p);check(!bar,bar??'')
  check(c.now>=p.moved+ms(w,W.move.hours*HOUR),'迁城须间隔一日')
  pay(p,{coin:W.move.coin*p.buildings.keep})
  resettle(c,p,at!);p.moved=c.now;break
 }
 case 'map.wander':{
  check(w.phase>=1,'开荒期内不可流浪')
  check(calm(w,p.id),'请先召回全部队伍')
  check(c.now>=p.wandered+ms(w,W.wander.days*24*HOUR)||!p.wandered,'七日之内只能流浪一次')
  const old=p.home
  for(const m of values(w.marches))if(m.status==='stationed'&&(key(m.to)===key(old)||w.holds[key(m.to)]?.playerId===p.id))returnHome(c,m)
  for(const h of mineHolds(w,p.id)){
   delete w.holds[key(h)];c.local('map.update',{q:h.q,r:h.r,hold:null},[h],[p.id])
  }
  delete w.homes[key(old)];p.home=null
  c.local('map.update',{...old,home:null,shield:0},[old],[p.id])
  check(spawn(c,p),'出生州暂无空地')
  p.vassal=null;p.brace=null;p.wall={hp:-1,at:0};p.wandered=c.now
  // 所余免战若更长，便接在新手保护之后
  const calmed=c.now+ms(w,cfg.map.protectionHours*HOUR)
  p.shield=p.shield&&p.shield.until>calmed?{from:calmed,until:p.shield.until}:null;p.protectedUntil=p.shield?.until??calmed
  c.local('map.update',{...p.home!,shield:p.protectedUntil},[p.home!],[p.id])
  for(const h of values(p.heroes))delete h.rest
  earn(p,w,Object.fromEntries(resources.map(r=>[r,W.wander.relief*p.buildings.keep])),true)
  c.chronicle(`${p.name}已放弃主城，开始流浪。`);break
 }
 case 'city.brace':{
  check(!values(w.marches).some(m=>m.playerId===p.id&&m.status!=='stationed'),'仍有队伍在途中')
  check(!p.brace||c.now>=p.brace.until+ms(w,W.brace.restHours*HOUR),'坚守冷却中，暂不可再次开启')
  const from=c.now+ms(w,W.brace.prepMinutes*60)
  p.brace={from,until:from+ms(w,W.brace.hours*HOUR)};break
 }
 case 'vassal.ransom':{
  const v=vassal(p,c.now);check(v,'当前无需赎回')
  pay(p,Object.fromEntries(resources.slice(0,4).map(r=>[r,W.home.ransom*p.buildings.keep])))
  if(v.allianceId&&w.alliances[v.allianceId])deposit(c,w.alliances[v.allianceId],{coin:W.home.ransom*p.buildings.keep},'ransom')
  release(c,p);break
 }
 }
 return {player:p}
}
// 分城营寨完工
export function holdTick(c:Context){
 for(const h of values(c.w.holds))if(h.end&&h.end<=c.now){h.end=0;h.at=c.now;showHold(c,h)}
}

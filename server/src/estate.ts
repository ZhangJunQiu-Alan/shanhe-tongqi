// 城防、分城营寨、臣服、坚守、迁城与流浪：一人一家的根基。
import {byId,cfg,check,own,str,values,resources,type Data} from './config.ts'
import {randomInt} from 'node:crypto'
import {N,disc,distance,index,key,neighbors,type Point} from './hex.ts'
import {ms,uid,type Hold,type Player,type Realm} from './model.ts'
import {earn,landCap,need,pay,record} from './economy.ts'
import {clean} from './moderation.ts'
import {returnHome} from './world.ts'
import {warOf} from './war.ts'
import type {Context} from './context.ts'

const W=cfg.war,HOUR=3600
export const holdKind=(id:string)=>byId(W.holds,id)
export const mineHolds=(w:Realm,id:string)=>values(w.holds).filter(h=>h.playerId===id)
export const built=(h:Hold|undefined):h is Hold=>!!h&&!h.end
const regrow=(w:Realm,hp:number,at:number,max:number,percent:number,now:number)=>Math.min(max,hp+Math.floor((now-at)*w.scale/3600000*max*percent/100))
// ---- 城防：随时间自行修复 ----
export const wallMax=(p:Player)=>W.home.base+p.buildings.wall*W.home.perLevel
export const wallNow=(w:Realm,p:Player,now:number)=>p.wall.hp<0?wallMax(p):regrow(w,p.wall.hp,p.wall.at,wallMax(p),W.home.regen,now)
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
// 免战牌在两盟交战期间只护主城，不护领地与城寨；新手保护则一概护住
export const guarded=(w:Realm,p:Player,target:Player,home:boolean,now:number)=>target.protectedUntil>now&&(home||!shielded(target,now)||!warOf(w,p.allianceId,target.allianceId,now))
export const refusal=(target:Player,now:number)=>shielded(target,now)?'对方高悬免战牌':'对方尚在保护期'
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
// 主城失守：献出一成库存，暂奉对方为主；领地与城池仍归自己
export function subdue(c:Context,p:Player,target:Player){
 const w=c.w,a=p.allianceId?w.alliances[p.allianceId]:null
 const loot=Object.fromEntries(Object.entries(target.resources).map(([id,n])=>[id,Math.floor(n*W.home.loot/100)]))
 for(const [id,n] of Object.entries(loot))target.resources[id]-=n
 earn(p,w,loot)
 if(a)a.funds+=W.home.tribute*target.buildings.keep
 const until=c.now+ms(w,W.home.vassalHours*HOUR)
 target.vassal={by:p.id,allianceId:p.allianceId,name:a?.name??p.name,until}
 target.calm=until+ms(w,W.home.calmHours*HOUR)
 target.wall={hp:wallMax(target),at:c.now};target.truceAt=Math.max(target.truceAt,c.now+ms(w,W.truce.fall*HOUR))
 p.merit+=30;record(p,'subdue')
 c.mail(target,'主城失守',`${p.name}攻破了城门，取走一成库存。你暂奉${a?.name??p.name}为主，二十四小时后自行解除，其间无人可再攻你的主城。领地与队伍仍归你调遣。也可献资赎回，或请盟友来解围。`)
 c.alert(target,'主城被{0}攻破',p.name)
 c.chronicle(`${p.name}攻破了${target.name}的主城。`)
 c.local('map.update',{...target.home!,vassal:target.vassal.name},[target.home!],[target.id,p.id])
}
const calm=(w:Realm,id:string)=>!values(w.marches).some(m=>m.playerId===id)
const usable=(w:Realm,p:Player,pt:Point)=>{
 const t=cfg.map.tiles[index(pt)],k=key(pt)
 check(w.owners[k]===p.id,'须选自己的领地')
 check(t.level>0&&!t.suburb&&!w.builds[k]&&!w.holds[k],'此地不宜营建')
 return t
}
// ---- 迁城：各种迁法共用 ----
// 此刻为何动不得身
export function stuck(c:Context,p:Player){
 const w=c.w
 return !calm(w,p.id)?'请先召回全部队伍':vassal(p,c.now)?'臣服期内不可迁城':
  values(w.marches).some(m=>m.action==='siege'&&m.status==='outbound'&&!m.hush&&key(m.to)===key(p.home!))?'敌军已在途中，此时不可迁城':null
}
// 凭令落城之处：平野空地、非城郊、不贴边、不与别家主城相邻，且本州已有自己人立足
export function landing(w:Realm,p:Player,pt:Point,footed=false):string|null{
 const L=W.relocate,t=cfg.map.tiles[index(pt)],k=key(pt),x=index(pt)%N,free=(q:Point)=>!w.homes[key(q)]
 return w.homes[k]||w.owners[k]||w.holds[k]||w.builds[k]||t.cityId?'此处已有归属':t.terrain!=='plain'||!t.level?'须落在平野之上':t.suburb?'城郊之地不可落城':
  t.level>L.level?`${L.level}级以上的肥地有守军盘踞，不可落城`:x<L.edge||x>N-1-L.edge||pt.r<L.edge||pt.r>N-1-L.edge?'此处太近天边':!neighbors(pt).every(free)?'离别家主城太近':
  byId(cfg.map.regions as {id:unknown,kind:string}[] as {id:string,kind:string}[],t.region as unknown as string).kind==='heart'?'王畿之地不可凭令落城':
  footed||footing(w,p).has(t.region)?null:'须是自己或盟友已有立足之地的州'
}
function footing(w:Realm,p:Player){
 const out=new Set<number>()
 for(const list of [w.owners,w.homes])for(const [k,id] of Object.entries(list))if(id===p.id||p.allianceId&&w.roster[id]?.allianceId===p.allianceId){const [q,r]=k.split(',').map(Number);out.add(cfg.map.tiles[index({q,r})].region)}
 return out
}
// 代为择地：依盟则在盟友（缺省为盟主）城外，否则在本州随处；优先旁有一级空地者
export function berth(w:Realm,p:Player,ally:boolean,at:Point|null):{to:Point|null,why:string|null}{
 const spot=(i:number)=>cfg.map.tiles[i],small=(t:Point)=>neighbors(t).some(n=>spot(index(n)).level===1&&!w.owners[key(n)])
 if(ally){
  const a=p.allianceId?w.alliances[p.allianceId]:null,seat=(id:string)=>{const k=Object.keys(w.homes).find(k=>w.homes[k]===id);if(!k)return null;const [q,r]=k.split(',').map(Number);return {q,r}}
  if(!a)return {to:null,why:'尚未加入同盟'}
  const mates=Object.keys(a.roles).filter(id=>id!==p.id),chief=mates.find(id=>a.roles[id]==='leader'),near=mates.map(seat).filter(x=>x!==null).sort((x,y)=>distance(x,p.home!)-distance(y,p.home!))
  if(at&&(w.homes[key(at)]===p.id||!mates.includes(w.homes[key(at)])))return {to:null,why:'此处并非盟友的主城'}
  const by=at??(chief&&seat(chief))??near[0]
  if(!by)return {to:null,why:'盟友尚未在天下落脚'}
  const list=disc(by,W.relocate.near).map(spot).filter(t=>!landing(w,p,t,true)).sort((x,y)=>distance(x,by)-distance(y,by))
  return list[0]?{to:{q:list[0].q,r:list[0].r},why:null}:{to:null,why:'盟友城外已无空地'}
 }
 const region=spot(index(p.home!)).region,list=cfg.map.tiles.filter(t=>t.region===region&&distance(t,p.home!)>W.relocate.near&&!landing(w,p,t,true)),good=list.filter(small),pool=good.length?good:list
 const t=pool.length?pool[randomInt(pool.length)]:null
 return t?{to:{q:t.q,r:t.r},why:null}:{to:null,why:'本州已无可落城的空地'}
}
// 旧址若是资源地则留作领地；凭令迁城者领地已满便不留
export function resettle(c:Context,p:Player,to:Point,swap=false){
 const w=c.w,old=p.home!,k=key(to),ground=cfg.map.tiles[index(old)].level>0&&(swap||p.lands.length<landCap(p,w))
 for(const m of values(w.marches))if(m.status==='stationed'&&key(m.to)===key(old))returnHome(c,m)
 if(swap)dropLand(c,p,to)
 delete w.homes[key(old)];delete w.camps[k]
 if(ground){w.owners[key(old)]=p.id;p.lands.push(old)}
 w.homes[k]=p.id;p.home=to
 c.local('map.update',{...old,home:null,owner:ground?p.id:null,ownerName:p.name,shield:0},[old],[p.id])
 c.local('map.update',{...to,home:p.id,ownerName:p.name,camp:null,shield:p.protectedUntil>c.now?p.protectedUntil:0},[to],[p.id])
}
export function dropLand(c:Context,p:Player,pt:Point){
 const w=c.w,k=key(pt)
 p.lands=p.lands.filter(x=>key(x)!==k);delete w.owners[k];delete w.truce[k];delete w.builds[k];delete w.holds[k]
 for(const m of values(w.marches))if((m.status==='stationed'||m.status==='working')&&key(m.to)===k)returnHome(c,m)
 c.local('map.update',{...pt,owner:null,build:null,hold:null},[pt],[p.id])
}
export function holdOut(w:Realm,h:Hold){return {...h,ownerName:w.roster[h.playerId]?.name??'',allianceId:w.roster[h.playerId]?.allianceId??null}}
export function showHold(c:Context,h:Hold){c.local('map.update',{q:h.q,r:h.r,hold:holdOut(c.w,h)},[h],[h.playerId])}
export function estate(c:Context,p:Player,type:string,d:Data,at:Point|null,spawn:(c:Context,p:Player)=>Point|null){
 const w=c.w,k=at?key(at):''
 check(p.home,'请先迁入出生州')
 switch(type){
 case 'hold.raise':{
  const kind=holdKind(str(d.kind)),t=usable(w,p,at!),mine=mineHolds(w,p.id),n=mine.filter(h=>h.kind===kind.id).length
  need(p,kind.keep[0])
  check(n<kind.keep.length&&p.buildings.keep>=kind.keep[n],'此类营建已达上限，提升主城可再建')
  check(t.level>=kind.level,'分城须建在三级以上的领地')
  if(kind.id==='branch')check(distance(p.home,at!)>=4&&mine.every(h=>h.kind!=='branch'||distance(h,at!)>=4),'分城须与主城、他处分城相隔四格以上')
  pay(p,kind.cost)
  const h:Hold={...at!,id:uid(),kind:kind.id,playerId:p.id,name:d.name?clean(str(d.name,8)):kind.name,level:1,start:c.now,end:c.now+ms(w,kind.seconds),hp:kind.hp,at:c.now,calm:0}
  w.holds[k]=h;record(p,'settle');showHold(c,h);break
 }
 case 'hold.upgrade':{
  const h=own(w.holds,k),kind=holdKind(h.kind)
  check(h.playerId===p.id&&built(h),'此处营建尚未完工，或不属于你')
  check(h.level<kind.maxLevel&&h.level*3+7<=p.buildings.keep,'已至上限，或主城等级不足')
  pay(p,Object.fromEntries(Object.entries(kind.cost).map(([x,n])=>[x,n*(h.level+1)])))
  h.level++;h.hp=holdMax(h);h.at=c.now;h.start=c.now;h.end=c.now+ms(w,kind.seconds*h.level);showHold(c,h);break
 }
 case 'hold.remove':{
  const h=own(w.holds,k)
  check(h.playerId===p.id&&!values(w.marches).some(m=>m.base&&key(m.base)===k||m.status!=='returning'&&key(m.to)===k),'仍有队伍以此为营')
  delete w.holds[k];c.local('map.update',{...at!,hold:null},[at!],[p.id]);break
 }
 case 'map.move':{
  usable(w,p,at!)
  const bar=stuck(c,p);check(!bar,bar??'')
  check(c.now>=p.moved+ms(w,W.move.hours*HOUR),'迁城须间隔一日')
  pay(p,{coin:W.move.coin*p.buildings.keep})
  resettle(c,p,at!,true);p.moved=c.now;break
 }
 case 'map.wander':{
  check(w.phase>=1,'开荒期内无须流浪')
  check(calm(w,p.id),'请先召回全部队伍')
  check(c.now>=p.wandered+ms(w,W.wander.days*24*HOUR)||!p.wandered,'七日之内只能流浪一次')
  const old=p.home
  // 盟友驻在此人领地上的队伍各自回营
  for(const pt of [...p.lands])dropLand(c,p,pt)
  for(const h of mineHolds(w,p.id))delete w.holds[key(h)]
  for(const m of values(w.marches))if(m.status==='stationed'&&key(m.to)===key(old))returnHome(c,m)
  delete w.homes[key(old)];p.home=null
  c.local('map.update',{...old,home:null,shield:0},[old],[p.id])
  check(spawn(c,p),'出生州暂无空地')
  p.vassal=null;p.brace=null;p.wall={hp:-1,at:0};p.wandered=c.now
  // 所余免战若更长，便接在新手保护之后
  const calmed=c.now+ms(w,cfg.map.protectionHours*HOUR)
  p.shield=p.shield&&p.shield.until>calmed?{from:calmed,until:p.shield.until}:null;p.protectedUntil=p.shield?.until??calmed
  c.local('map.update',{...p.home!,shield:p.protectedUntil},[p.home!],[p.id])
  for(const h of values(p.heroes))delete h.rest
  earn(p,w,Object.fromEntries(resources.map(r=>[r,W.wander.relief*p.buildings.keep])))
  c.chronicle(`${p.name}弃城而走，另觅山河。`);break
 }
 case 'city.brace':{
  check(!values(w.marches).some(m=>m.playerId===p.id&&m.status!=='stationed'),'仍有队伍在途中')
  check(!p.brace||c.now>=p.brace.until+ms(w,W.brace.restHours*HOUR),'将士尚在休整，不能再次坚守')
  const from=c.now+ms(w,W.brace.prepMinutes*60)
  p.brace={from,until:from+ms(w,W.brace.hours*HOUR)};break
 }
 case 'vassal.ransom':{
  const v=vassal(p,c.now);check(v,'眼下无须赎回')
  pay(p,Object.fromEntries(resources.slice(0,4).map(r=>[r,W.home.ransom*p.buildings.keep])))
  if(v.allianceId&&w.alliances[v.allianceId])w.alliances[v.allianceId].funds+=W.home.ransom*p.buildings.keep
  release(c,p);break
 }
 }
 return {player:p}
}
// 分城营寨完工
export function holdTick(c:Context){
 for(const h of values(c.w.holds))if(h.end&&h.end<=c.now){h.end=0;h.at=c.now;showHold(c,h)}
}

import {randomInt} from 'node:crypto'
import {cfg,byId,check,integer,own,str,sum,values,type Data} from './config.ts'
import {N,guardOf,disc,key,index,point,distance,neighbors,unkey,type Point} from './hex.ts'
import {uid,ms,type March,type Rally,type Player,type Realm,type Team} from './model.ts'
import {braced,built,estate,holdMax,holdNow,holdOut,holdTick,loyal,release,showHold,subdue,townNow,vassal,wallMax,wallNow} from './estate.ts'
import {openTier,tally as count,trendTick} from './trend.ts'
import {note} from './lab.ts'
import {army,battle,casualties,type Army,type Ground} from './battle.ts'
import {busy,ready,tire,vigor} from './heroes.ts'
import {guild,coordinate,rank,syncMembers} from './social.ts'
import {bonus,earn,effect,landCap,need,record} from './economy.ts'
import {allied,beacons,drag,fulfil,grand,honor,hunger,kindOf,near,pactOf,razed,score,starved,tally,warOf,warTick} from './war.ts'
import type {Context} from './context.ts'

const tile=(pt:Point)=>cfg.map.tiles[index(pt)]
const SIZE=N*N,beside=cfg.map.tiles.map(t=>neighbors(t).map(index)),open=cfg.map.tiles.map(t=>t.terrain!=='mountain')
const gates=cfg.map.cities.filter(c=>c.kind==='gate').map(c=>({id:c.id,at:index(c)}))
export function passable(pt:Point){return open[index(pt)]}
// 沿途各格，不含起点；无路可通时为 null。shut 为不肯放行的关隘
export function route(a:Point,b:Point,shut?:Set<number>){
 const from=new Int32Array(SIZE).fill(-1),start=index(a),end=index(b),queue=[start]
 from[start]=start
 for(let i=0;i<queue.length&&from[end]<0;i++){
  const here=queue[i]
  if(here!==start&&shut?.has(here))continue
  for(const n of beside[here])if(from[n]<0&&open[n]){from[n]=here;queue.push(n)}
 }
 if(from[end]<0)return null
 const path:Point[]=[]
 for(let i=end;i!==start;i=from[i])path.unshift(point(i))
 return path
}
// 有主之关只放行本盟与友盟
export function closed(w:Realm,p:Player){
 return new Set(gates.filter(g=>{const a=w.cities[g.id].allianceId;return a&&a!==p.allianceId&&!pactOf(w,a,p.allianceId)}).map(g=>g.at))
}
// 图上所见：途经的转折点、兵力与兵种
function trace(m:March,team:Team,p:Point[]){
 m.path=p.filter((x,i)=>!i||i===p.length-1||x.q-p[i-1].q!==p[i+1].q-x.q||x.r-p[i-1].r!==p[i+1].r-x.r).map(x=>[x.q,x.r])
 m.size=sum(team.troops);m.troops=team.heroIds.map(id=>byId(cfg.heroes,id).troop)
}
// 交锋示于图上：一次行军只发一条，此后诸战续记其中，随本次推送一并送出
function clash(c:Context,m:March,foe:string[]=[]){
 const w=c.w,k=key(m.to),id=m.id+m.end
 let x=c.clashes.get(id)
 if(!x){
  x={q:m.to.q,r:m.to.r,kind:tile(m.to).cityId?'city':w.homes[k]?'home':w.holds[k]||m.action==='raze'?'hold':m.action==='raid'?'camp':'land',
   marchId:m.id,playerId:m.playerId,win:false,fell:false,bouts:0,troops:m.troops??[],foe}
  c.clashes.set(id,x);c.local('clash',x,[m.to],[m.playerId])
 }
 return x
}
export const steps=(a:Point,b:Point)=>route(a,b)?.length??-1
// 行军用时（秒）：受科技与拒马影响
function pace(w:Realm,p:Player,path:Point[]){
 return Math.max(1,(path.length+drag(w,p,path))*cfg.map.secondsPerStep*100/(100+bonus(p,w,'march')))
}
function friendly(w:Realm,p:Player,id:string){
 return id===p.id||!!(id&&p.allianceId&&p.allianceId===w.roster[id]?.allianceId)
}
const titleOf=(w:Realm,p:Player)=>p.allianceId?`〔${w.alliances[p.allianceId].name}〕${p.name}`:p.name
export function adjacent(w:Realm,p:Player,pt:Point){
 return neighbors(pt).some(n=>friendly(w,p,w.owners[key(n)]??w.homes[key(n)])||
  !!(p.allianceId&&w.cities[tile(n).cityId??'']?.allianceId===p.allianceId))
}
// 出生州逐州填满，让新城主彼此为邻；四州皆满才安置到中州
function provinces(w:Realm){
 const homes=Object.keys(w.homes).map(k=>{const [q,r]=k.split(',').map(Number);return tile({q,r}).region})
 const count=(id:number)=>homes.filter(x=>x===id).length
 const open=cfg.map.birth.filter(id=>count(id)<40)
 const rest=cfg.map.birth.filter(id=>!open.includes(id)).sort((a,b)=>count(a)-count(b))
 return [...open,...rest,...cfg.map.regions.filter(x=>x.kind==='middle').map(x=>x.id)]
}
function spawn(c:Context,p:Player){
 const w=c.w,start=randomInt(SIZE),order=provinces(w)
 const empty=(n:Point)=>!w.homes[key(n)]&&!w.owners[key(n)]&&!tile(n).cityId
 // 先求不挤且三步之内有二级地；实在没有，退而求一块能落脚、旁边有一级地的平原
 for(const strict of [true,false])for(const region of order)for(let i=0;i<SIZE;i++){
  const t=cfg.map.tiles[(start+i)%SIZE],pos={q:t.q,r:t.r}
  if(t.region!==region||t.terrain!=='plain'||!empty(pos))continue
  const x=index(pos)%N,edge=strict?6:2
  if(x<edge||x>N-1-edge||pos.r<edge||pos.r>N-1-edge||t.suburb)continue
  if(!neighbors(pos).some(n=>empty(n)&&tile(n).level===1))continue
  if(strict&&(neighbors(pos).some(n=>w.homes[key(n)])||!disc(pos,3).some(n=>cfg.map.tiles[n].level===2)))continue
  w.homes[key(pos)]=p.id;p.home=pos;delete w.camps[key(pos)]
  c.local('map.update',{...pos,home:p.id,ownerName:p.name},[pos],[p.id])
  return pos
 }
 return null
}
function notify(c:Context,m:March){
 c.local('march.update',{...m},[m.from,m.to],[m.playerId])
}
function remove(c:Context,m:March){
 delete c.w.marches[m.id]
 c.local('march.update',{...m,status:'done',end:c.now},[m.from,m.to],[m.playerId])
}
// 可驻扎补员之处：主城、自家分城营寨、本盟要塞与城池
export function isBase(w:Realm,p:Player,pt:Point){
 const k=key(pt),b=w.builds[k],h=w.holds[k]
 return !!p.home&&key(p.home)===k||built(h)&&h.playerId===p.id||!!p.allianceId&&(!!b&&b.kind==='fort'&&!b.end&&b.allianceId===p.allianceId||w.cities[tile(pt).cityId??'']?.allianceId===p.allianceId)
}
const atHome=(p:Player,pt:Point)=>!!p.home&&key(p.home)===key(pt)
const guards=(m:March)=>m.status==='stationed'||m.status==='working'
export function returnHome(c:Context,m:March){
 const p=c.player(m.playerId),start=c.now,from=m.to
 // 营地若已失守，便直接回主城
 const to=m.base&&isBase(c.w,p,m.base)?m.base:p.home!
 if(!atHome(p,to))m.base=to;else delete m.base
 const back=route(from,to)??[],travel=pace(c.w,p,back)
 const duration=m.status==='outbound'?Math.max(0,Math.min(start-m.start,ms(c.w,travel))):ms(c.w,travel)
 // 半途召回，图上便从半途折返
 const out=m.status==='outbound'&&start<m.end?[m.from,...route(m.from,m.to)??[]]:[],here=out[Math.round((out.length-1)*(start-m.start)/(m.end-m.start))]
 trace(m,p.teams[m.teamId],here?[here,...route(here,to)??[]]:[from,...back])
 Object.assign(m,{from,to,start,end:start+Math.max(1,duration),status:'returning'})
 delete m.rallyId;delete m.hush;delete m.stay;delete m.times
 notify(c,m)
}
// 撤出驻地：若此处正是营地，便回主城去
function retire(c:Context,m:March){
 if(m.base&&key(m.base)===key(m.to))delete m.base
 returnHome(c,m)
}
// 就地扎营；所在若是营地，此后便以此为家
function settle(c:Context,m:March){
 const p=c.player(m.playerId)
 if(isBase(c.w,p,m.to)&&!atHome(p,m.to))m.base=m.to
 Object.assign(m,{status:'stationed',action:'garrison',from:m.to})
 delete m.path;delete m.rallyId;delete m.hush;delete m.stay;delete m.times
 notify(c,m)
}
// 事毕：愿留且粮道可及，便停在自己的地上待命，否则回营
function conclude(c:Context,m:March){
 const p=c.player(m.playerId),team=p.teams[m.teamId]
 if(m.stay&&c.w.owners[key(m.to)]===p.id&&sum(team.troops)>0&&!hunger(c.w,p,m.to))settle(c,m)
 else returnHome(c,m)
}
// 尚未动身便作罢：在外者留在原地，在家者解散
function standDown(c:Context,m:March){
 const p=c.player(m.playerId)
 if(atHome(p,m.from)){remove(c,m);return}
 m.to=m.from;settle(c,m)
}
function canTake(w:Realm,p:Player,pt:Point){
 return tile(pt).level>0&&!w.homes[key(pt)]&&!w.owners[key(pt)]&&adjacent(w,p,pt)&&p.lands.length<landCap(p,w)
}
// 争夺他人领地：须接壤、领地未满，且对方与该地都不在保护中
function canContest(c:Context,p:Player,pt:Point){
 const w=c.w,id=w.owners[key(pt)]
 return !!id&&!w.homes[key(pt)]&&!w.builds[key(pt)]&&!w.holds[key(pt)]&&!allied(w,p,id)&&adjacent(w,p,pt)&&p.lands.length<landCap(p,w)&&
  c.now>=c.player(id).protectedUntil&&c.now>=(w.truce[key(pt)]??0)
}
const HOSTILE=['contest','siege','raze']
const TIRING=['occupy','contest','sweep','siege','raid','raze','farm','drill','relieve']
const toll=(p:Player,now:number)=>p.protectedUntil>now?cfg.rules.vigor.rookie:cfg.rules.vigor.cost
// 队伍可从主城出发，也可由野外驻地接着走
function muster(c:Context,p:Player,id:unknown){
 const w=c.w,teamId=str(id),field=values(w.marches).find(m=>m.playerId===p.id&&m.teamId===teamId)
 if(!field)return {team:ready(p,w,teamId),from:p.home!,field}
 check(field.status==='stationed','队伍在外，尚不能听令')
 const team=own(p.teams,teamId)
 check(sum(team.troops)>0,'队伍已无可战之兵')
 return {team,from:field.to,field}
}
function makeMarch(c:Context,p:Player,d:Data,pt:Point,action:string,{times=1,arrive}:{times?:number,arrive?:number}={}){
 const w=c.w,{team,from,field}=muster(c,p,d.teamId)
 check(!braced(p,c.now)||action==='garrison'&&atHome(p,pt),'坚守期间不可出兵')
 const path=route(from,pt,closed(w,p))
 check(path&&(path.length||field&&['sweep','farm','drill'].includes(action)),'没有可通行的路线')
 if(TIRING.includes(action))tire(p,w,team,toll(p,c.now)*times,c.now)
 const travel=ms(w,path.length?pace(w,p,path):1)
 const start=arrive?arrive-travel:c.now
 check(start>=c.now,'行军来不及在此时抵达')
 check(start<=c.now+ms(w,cfg.war.maxDelayHours*3600),'定时出征至多提前十二小时')
 const m:March=field??{id:uid(),playerId:p.id,teamId:team.teamId,action,from,to:pt,start,end:start+travel,status:'outbound'}
 Object.assign(m,{action,from,to:pt,start,end:start+travel,status:'outbound'});trace(m,team,[from,...path])
 if(times>1)m.times=times
 if(start>c.now)m.hush=true
 w.marches[m.id]=m
 return m
}
// 出发之时才为外人所见
function setOff(c:Context,m:March){
 delete m.hush;notify(c,m);beacons(c,m)
 if(!HOSTILE.includes(m.action))return
 const w=c.w,k=key(m.to),id=w.homes[k]??w.holds[k]?.playerId??w.owners[k],who=w.roster[m.playerId].name
 if(id&&id!==m.playerId)c.alert(c.player(id),'{0}的队伍正向你的{1}进发',who,w.homes[k]?'主城':'领地')
}
const holderOf=(w:Realm,k:string)=>w.homes[k]??w.holds[k]?.playerId
// 攻打主城、分城、营寨之前的关节
function canStorm(c:Context,p:Player,pt:Point){
 const w=c.w,k=key(pt),id=holderOf(w,k)
 need(p,8)
 check(id,'此处没有可攻的城寨')
 check(!allied(w,p,id),'不可攻打友方')
 check(!loyal(w,p,id,c.now),'臣服期内不可与宗主为敌')
 const target=c.player(id)
 check(target.protectedUntil<=c.now,'对方尚在保护期')
 if(w.homes[k]){
  check(w.phase>=1,'开荒期内不可攻打主城')
  check(target.calm<=c.now,'此城新遭战事，尚在休养')
 }else check(w.holds[k].calm<=c.now,'此城新遭战事，尚在休养')
 check(adjacent(w,p,pt),'须先占得与之相接的领地')
}
export const suburbs=(w:Realm,allianceId:string,id:string)=>cfg.map.tiles.filter(t=>t.suburb===id&&w.roster[w.owners[key(t)]]?.allianceId===allianceId).length
function targetCity(c:Context,p:Player,pt:Point){
 const w=c.w,city=byId(cfg.map.cities,tile(pt).cityId)
 need(p,city.tier===1?8:9)
 check(w.cities[city.id].allianceId!==p.allianceId,'已为本盟城池')
 const holder=w.cities[city.id].allianceId
 check(!holder||!pactOf(w,holder,p.allianceId),'此城属于友盟')
 check(!holder||vassal(p,c.now)?.allianceId!==holder,'臣服期内不可与宗主为敌')
 check(city.tier<=openTier(w),'天下大势未到，此城尚未开放')
 if(city.kind==='gate')check(adjacent(w,p,pt),'须先占得与关隘相接的领地')
 else check(suburbs(w,p.allianceId!,city.id)>=cfg.war.suburbs[city.tier],'城门未开，本盟须先占得更多城郊之地')
 return city
}
const targetName=(w:Realm,pt:Point)=>{
 const id=tile(pt).cityId,k=key(pt)
 return id?byId(cfg.map.cities,id).name:w.homes[k]?w.roster[w.homes[k]]?.name??'':w.holds[k]?.name??''
}
function rally(c:Context,p:Player,type:string,d:Data){
 const w=c.w,a=guild(w,p)
 const aim=(p:Player,pt:Point)=>{if(tile(pt).cityId)targetCity(c,p,pt);else canStorm(c,p,pt)}
 const enlist=(p:Player,r:Rally,d:Data)=>{
  const m=makeMarch(c,p,d,r.target,'siege')
  Object.assign(m,{rallyId:r.id,status:'waiting',start:c.now,end:r.depart});delete m.hush
  r.marchIds.push(m.id);notify(c,m)
 }
 let r:Rally
 if(type==='rally.create'){
  check(rank(a,p.id)<=2,'请由官员以上发起集结')
  const target=coordinate(d)
  check(!values(w.rallies).some(r=>r.allianceId===a.id&&key(r.target)===key(target)),'已有集结前往此处')
  const engine=byId(cfg.war.engines,d.engine??'none'),wait=integer(d.wait??cfg.map.rallyWaits[0],1,7200)
  check(cfg.map.rallyWaits.includes(wait),'集结时限有误')
  aim(p,target)
  check(a.funds>=engine.cost,'同盟资金不足以置办器械')
  a.funds-=engine.cost
  const depart=c.now+ms(w,wait)
  r={id:uid(),leader:p.id,allianceId:a.id,target,at:c.now,depart,end:depart,marchIds:[],engine:engine.id,kind:tile(target).cityId?'city':w.homes[key(target)]?'home':'hold'}
  w.rallies[r.id]=r
  enlist(p,r,d)
  // 候补之师自动应召
  for(const id of Object.keys(a.roles)){
   if(id===p.id||r.marchIds.length>=cfg.war.rallyCap)continue
   const mate=c.player(id),teamId=mate.muster.find(x=>{const t=mate.teams[x];return t&&!busy(mate,w,x)&&t.troops.every(n=>n>0)&&t.heroIds.every(h=>vigor(w,mate.heroes[h],c.now)>=toll(mate,c.now))})
   if(!teamId||!mate.home||braced(mate,c.now)||mate.buildings.keep<9)continue
   if(!route(mate.home,target,closed(w,mate))?.length)continue
   enlist(mate,r,{teamId});c.mail(mate,'应召入列',`${teamId}队已应召集结，前往${targetName(w,target)}。`)
  }
  for(const id of Object.keys(a.roles))if(id!==p.id)c.alert(c.player(id),'{0}发起集结，目标{1}',p.name,targetName(w,target))
 }else{
  r=own(w.rallies,str(d.rallyId))
  check(r.allianceId===a.id&&c.now<r.depart&&r.marchIds.length<cfg.war.rallyCap&&!r.marchIds.some(id=>w.marches[id].playerId===p.id),'无法加入此集结')
  aim(p,r.target)
  enlist(p,r,d)
 }
 c.push('alliance.update',{alliance:a,rally:r},Object.keys(a.roles))
 return {rally:r,player:p}
}
function cancelRally(c:Context,r:Rally){
 for(const id of r.marchIds){
  const m=c.w.marches[id]
  if(!m)continue
  if(m.status==='waiting')standDown(c,m)
  else returnHome(c,m)
 }
 delete c.w.rallies[r.id]
}
export function world(c:Context,p:Player,type:string,d:Data){
 const w=c.w
 need(p,cfg.rules.gate.map)
 check(p.quests.length>=cfg.quests.filter(q=>q.chapter<=cfg.rules.gate.quest).length,'请先完成首章指引')
 if(type==='map.enter'){
  if(!p.home){check(spawn(c,p),'出生州暂无空地');record(p,'enter')}
  return {spawn:p.home,player:p}
 }
 check(p.home,'请先迁入出生州')
 if(type.startsWith('rally.'))return rally(c,p,type,d)
 if(type==='march.recall'){
  const m=own(w.marches,str(d.marchId))
  check(m.playerId===p.id&&m.status!=='returning','不能召回此队伍')
  if(m.rallyId){
   const r=w.rallies[m.rallyId]
   if(r.leader===p.id)cancelRally(c,r)
   else{
    r.marchIds=r.marchIds.filter(id=>id!==m.id)
    if(m.status==='waiting')standDown(c,m)
    else returnHome(c,m)
    if(r.marchIds.length<2&&c.now>=r.depart)cancelRally(c,r)
   }
  }else if(m.hush)standDown(c,m)
  else retire(c,m)
  return {march:w.marches[m.id]??{...m,status:'done',end:c.now},player:p}
 }
 if(type==='map.powers'){
  // 天下势力：每盟所占格子的下标，未入盟者另计
  const lands:Record<string,number[]>={}
  for(const [k,id] of [...Object.entries(w.owners),...Object.entries(w.homes)])(lands[w.roster[id]?.allianceId??'']??=[]).push(index(unkey(k)))
  return {lands,alliances:values(w.alliances).map(a=>({id:a.id,name:a.name,friend:a.id===p.allianceId||!!pactOf(w,a.id,p.allianceId)})),
   cities:Object.fromEntries(Object.entries(w.cities).filter(([,x])=>x.allianceId).map(([id,x])=>[id,x.allianceId])),tier:openTier(w)}
 }
 if(type==='troop.muster'){
  check(Array.isArray(d.teamIds)&&d.teamIds.length<=8)
  p.muster=[...new Set(d.teamIds.map(x=>str(x)))].filter(id=>p.teams[id])
  return {player:p}
 }
 if(/^(hold|vassal|city)\.|^map\.(move|wander)/.test(type))return estate(c,p,type,d,type.startsWith('hold.')||type==='map.move'?coordinate(d):null,spawn)
 const pt=coordinate(d),k=key(pt)
 if(type==='map.view'){
  const radius=integer(d.radius,0,18),near=(x:Point)=>distance(x,pt)<=radius
  const friend=(id:string|undefined)=>allied(w,p,id)
  return {tiles:disc(pt,radius).map(i=>{const t=cfg.map.tiles[i],x=key(t),id=w.owners[x]??w.homes[x];return {q:t.q,r:t.r,owner:w.owners[x]??null,ownerName:w.roster[id]?.name??null,truce:w.truce[x]??0,home:w.homes[x]??null,friend:friend(id)}}),
   cities:cfg.map.cities.filter(near).map(t=>({id:t.id,cityId:t.id,q:t.q,r:t.r,...w.cities[t.id],...townNow(w,t.id,c.now),holder:w.alliances[w.cities[t.id].allianceId??'']?.name??null,suburbs:p.allianceId&&t.kind==='city'?suburbs(w,p.allianceId,t.id):0})),
   builds:values(w.builds).filter(near).map(b=>({...b,allianceName:w.alliances[b.allianceId].name,foe:b.allianceId!==p.allianceId})),
   holds:values(w.holds).filter(near).map(h=>({...holdOut(w,h),hp:holdNow(w,h,c.now),friend:friend(h.playerId)})),
   camps:Object.entries(w.camps).map(([k,x])=>({...unkey(k),...x})).filter(near),
   marches:values(w.marches).filter(m=>(!m.hush||friend(m.playerId))&&(near(m.to)||near(m.from)||m.playerId===p.id||w.owners[key(m.to)]===p.id||w.homes[key(m.to)]===p.id))}
 }
 if(type==='map.home'){
  // 看一座主城：城防、臣服与休养
  const id=w.homes[k];check(id,'此处没有主城')
  const o=c.player(id),v=vassal(o,c.now)
  return {id,name:o.name,hp:wallNow(w,o,c.now),max:wallMax(o),vassal:v,calm:o.calm,protectedUntil:o.protectedUntil,brace:o.brace}
 }
 if(type==='march.plan'){
  // 出征前估算：路程用时与断粮减损
  const m=d.teamId?values(w.marches).find(m=>m.playerId===p.id&&m.teamId===d.teamId&&m.status==='stationed'):undefined
  const path=route(m?m.to:p.home,pt,closed(w,p))
  return {seconds:path?.length?pace(w,p,path):null,hunger:hunger(w,p,pt),cost:toll(p,c.now)}
 }
 if(type==='map.abandon'){
  check(!w.builds[k]&&!w.holds[k],'此地建有工事或城寨，不能放弃')
  check(w.owners[k]===p.id&&!values(w.marches).some(m=>key(m.to)===k&&guards(m)),'领地不属于你或仍有驻军')
  p.lands=p.lands.filter(x=>key(x)!==k);delete w.owners[k];delete w.truce[k]
  c.local('map.update',{...pt,owner:null},[pt],[p.id])
  return {player:p}
 }
 const action=str(d.action)
 check(passable(pt)&&[...TIRING,'garrison','scout'].includes(action),'行军目标无效')
 if(action==='occupy')check(canTake(w,p,pt),'须连接己方或盟友领地，且目标空闲、领地未满')
 if(action==='contest'){
  need(p,8)
  const id=w.owners[k]
  check(id&&!allied(w,p,id),'此地并非敌方领地')
  check(!loyal(w,p,id,c.now),'臣服期内不可与宗主为敌')
  check(!w.builds[k],'须先拔除此地的工事')
  check(!w.holds[k],'须先攻破此地的城寨')
  check(c.now>=c.player(id).protectedUntil,'对方尚在保护期')
  check(c.now>=(w.truce[k]??0),'此地刚经战事，正在安民')
  check(canContest(c,p,pt),'须连接己方或盟友领地，且领地未满')
 }
 if(action==='garrison')check(allied(w,p,w.owners[k]??w.homes[k])||isBase(w,p,pt),'仅可驻守己方或盟友领地')
 if(action==='raid'){check(w.camps[k],'此处据点已散');check(p.stamina>=cfg.war.campStamina,'体力不足');p.stamina-=cfg.war.campStamina}
 if(action==='raze'){
  need(p,8)
  const b=w.builds[k]
  check(b&&b.allianceId!==p.allianceId&&!pactOf(w,p.allianceId,b.allianceId),'此处没有敌方工事')
  check(vassal(p,c.now)?.allianceId!==b.allianceId,'臣服期内不可与宗主为敌')
 }
 if(['sweep','farm','drill'].includes(action))check(w.owners[k]===p.id,'只能在自己的领地上行事')
 if(action==='relieve')check(allied(w,p,w.homes[k])&&w.homes[k]!==p.id&&vassal(c.player(w.homes[k]),c.now),'此城并未臣服于人')
 if(action==='siege'){check(!tile(pt).cityId,'请选择敌方主城，中立城池需集结攻占');canStorm(c,p,pt)}
 const march=makeMarch(c,p,d,pt,action,{times:['farm','drill'].includes(action)?integer(d.times??1,1,cfg.war.work.maxTimes):1,...(d.arrive===undefined||d.arrive===null?{}:{arrive:integer(d.arrive,0,1e15)})})
 // 主动进犯即放弃新手保护
 if(HOSTILE.includes(action))p.protectedUntil=Math.min(p.protectedUntil,c.now)
 if(d.stay===true)march.stay=true;else delete march.stay
 if(march.hush)c.push('march.update',{...march},[p.id])
 else setOff(c,march)
 return {march,player:p}
}

// 城下、山前、林间、水畔、旱原、青野；旱州与舆图底色一致（见 art/build_map.py 的 dry）
const DRY=[3,5,7]
function scene(w:Realm,at:Point):Ground{
 const t=tile(at),k=key(at)
 if(t.cityId||t.suburb||w.homes[k]||w.holds[k])return 'wall'
 if(t.terrain==='river')return 'river'
 if(t.terrain==='forest')return 'wood'
 const near=neighbors(at).map(tile)
 return near.some(x=>x.terrain==='mountain')?'rock':near.some(x=>x.terrain==='river')?'river':DRY.includes(t.region)?'steppe':'plain'
}
type Terms={defender?:Player,wall?:number,own?:Record<string,number>,foe?:Record<string,number>,at?:Point,prize?:number}
function fight(c:Context,p:Player,team:Team,enemy:Army,title:string,{defender,wall=0,own={},foe={},at,prize=cfg.war.score.win}:Terms={}){
 const w=c.w,merge=(...list:Record<string,number>[])=>{const o:Record<string,number>={};for(const x of list)for(const [k,v] of Object.entries(x))o[k]=(o[k]??0)+v;return o}
 const mine=at?starved(hunger(w,p,at)):{},theirs=at&&defender?starved(hunger(w,defender,at)):{}
 if(!defender)enemy={...enemy,troops:[...enemy.troops]}
 let won=false
 const m=values(w.marches).find(m=>m.playerId===p.id&&m.teamId===team.teamId)
 // 胜负未分便整队再战，至多三合
 for(let bout=0;bout<3;bout++){
  const b=battle([army(team,w,p,0,merge(own,mine)),army(enemy,w,defender,wall,merge(foe,theirs))])
  if(at)b.ground=scene(w,at)
  if(m){const x=clash(c,m,b.sides[1].map(u=>u.troop));x.bouts++;x.win=b.result==='win'}
  casualties(p,team,b);c.report(p,title,b)
  won=b.result==='win'
  const killed=(s:number)=>sum(b.losses.slice(s*3,s*3+3).map(l=>l.lost))
  record(p,'kills',killed(1))
  if(defender){
   casualties(defender,enemy as Team,b,1);c.report(defender,title,b,1)
   record(defender,'kills',killed(0))
   record(p,'valor',Math.round(killed(1)/10+killed(0)/30));record(defender,'valor',Math.round(killed(0)/10+killed(1)/30))
   count(w,'kills',killed(0)+killed(1));note(c,b,p,defender)
   if(warOf(w,p.allianceId,defender.allianceId,c.now)){
    score(c,p,defender.allianceId,killed(1)/100+(won?prize:0));score(c,defender,p.allianceId,killed(0)/100+(b.result==='loss'?prize:0))
    if(won)p.merit+=10
   }
   if(b.result==='loss')record(defender,'defend')
  }else enemy.troops=enemy.troops.map((n,i)=>n-b.losses[i+3].lost)
  if(b.result!=='draw'||!sum(team.troops)||!sum(enemy.troops))break
 }
 if(won){p.merit+=10;honor(p,cfg.war.honor.win)}
 return won&&sum(team.troops)>0
}
// 驻军守本地，也策应相邻的友方领地；守得住便继续驻扎
function contest(c:Context,p:Player,team:Team,pt:Point){
 const w=c.w,k=key(pt)
 if(!canContest(c,p,pt))return
 const owner=c.player(w.owners[k]),level=tile(pt).level
 const place=`${cfg.map.regions[tile(pt).region-1].name}（${pt.q}，${pt.r}）`
 const line_=values(w.marches).filter(g=>guards(g)&&distance(g.to,pt)<=1&&allied(w,owner,g.playerId)&&(key(g.to)===k||allied(w,owner,w.owners[key(g.to)])))
  .sort((a,b)=>distance(a.to,pt)-distance(b.to,pt))
 for(const g of line_){
  const defender=c.player(g.playerId),line=defender.teams[g.teamId]
  if(!sum(line.troops)){retire(c,g);continue}
  const win=fight(c,p,team,line,'领地争夺战',{defender,wall:cfg.map.garrisonBonus,at:pt})
  if(!sum(line.troops)||win)retire(c,g)
  if(!win){
   defender.merit+=10
   if(owner.id!==defender.id)c.mail(owner,'盟友守土有功',`${defender.name}在${place}击退了${p.name}。`)
   return
  }
 }
 if(!fight(c,p,team,guardOf(cfg.map.guards[level-1],pt),'领地争夺战',{at:pt})){
  record(owner,'defend')
  c.mail(owner,'领地击退来敌',`${p.name}进犯${place}，被当地乡勇击退。`)
  return
 }
 owner.lands=owner.lands.filter(x=>key(x)!==k)
 const war=score(c,p,owner.allianceId,level*cfg.war.score.tile)
 w.owners[k]=p.id;w.truce[k]=c.now+ms(w,cfg.map.truceSeconds/(war?2:1))
 p.lands.push(pt);p.merit+=level*2;record(p,'occupy');record(p,'seize')
 c.alert(owner,'{0}级领地被{1}夺取',level,p.name)
 c.mail(owner,'领地失守',`${level}级领地${place}被${p.name}夺取。安民期过后可以夺回，派队驻守能护住本地与相邻领地。`)
 c.local('map.update',{...pt,owner:p.id,ownerName:p.name,truce:w.truce[k]},[pt],[owner.id,p.id])
}
// 攻打主城、分城、营寨：击退驻军与城中诸队，再毁城防；城防归零方告失守
function siege(c:Context,p:Player,m:March,team:Team,engine:Record<string,number>={}){
 const w=c.w,k=key(m.to),id=holderOf(w,k)
 if(!id||allied(w,p,id))return
 const target=c.player(id),home=!!w.homes[k],h=w.holds[k]
 if(target.protectedUntil>c.now||braced(target,c.now)||(home?target.calm:h.calm)>c.now){c.mail(p,'城门紧闭','对方正在坚守或休养，队伍无功而返。');return}
 const terms={own:engine,foe:(engine.crack?{guard:-engine.crack}:{}) as Record<string,number>,at:m.to}
 for(const g of values(w.marches)){
  if(!guards(g)||key(g.to)!==k||!allied(w,target,g.playerId))continue
  const defender=c.player(g.playerId),line=defender.teams[g.teamId]
  if(!sum(line.troops)){retire(c,g);continue}
  const win=fight(c,p,team,line,'城外遭遇战',{...terms,defender,wall:cfg.map.garrisonBonus})
  if(win||!sum(line.troops))retire(c,g)
  if(!win)return
 }
 const wall=home?effect(target,'wall').defense:cfg.map.garrisonBonus
 const inside=home?values(target.teams).filter(t=>sum(t.troops)>0&&!busy(target,w,t.teamId)):[]
 for(const t of inside)if(!fight(c,p,team,t,'城门攻防',{...terms,defender:target,wall}))return
 // 城中无兵，则由乡勇登城
 if(!inside.length&&!fight(c,p,team,cfg.map.guards[home?Math.min(7,Math.floor(target.buildings.wall/3)):Math.min(7,byId(cfg.war.holds,h.kind).guard+h.level-2)].enemy,'城门攻防',{...terms,wall}))return
 const blow=Math.round(sum(team.troops)*power(c,p,team,m.to,engine)),seen=clash(c,m)
 record(p,'batter')
 if(home){
  const left=wallNow(w,target,c.now)-blow
  seen.fell=left<=0
  target.wall={hp:Math.max(0,left),at:c.now}
  if(left>0){c.mail(target,'城防受损',`${p.name}攻打主城，城防尚余${left}。`);c.mail(p,'城防动摇',`此役毁去城防${blow}，尚余${left}。`);c.alert(target,'主城遭{0}攻打，城防尚余{1}',p.name,left);return}
  score(c,p,target.allianceId,cfg.war.score.raze);subdue(c,p,target);return
 }
 h.hp=holdNow(w,h,c.now)-blow;h.at=c.now;seen.fell=h.hp<=0
 if(h.hp>0){c.mail(p,'城防动摇',`此役毁去城防${blow}，尚余${h.hp}。`);showHold(c,h);return}
 score(c,p,target.allianceId,cfg.war.score.raze);p.merit+=20;record(p,'raze')
 c.alert(target,'{0}被{1}攻破',h.name,p.name)
 for(const g of values(w.marches))if(guards(g)&&key(g.to)===k)retire(c,g)
 if(--h.level<1){
  delete w.holds[k];c.local('map.update',{...m.to,hold:null},[m.to],[id])
  c.mail(target,'城寨被毁',`${h.name}（${m.to.q}，${m.to.r}）被${p.name}夷为平地，领地仍在。`)
 }else{
  h.hp=holdMax(h);h.calm=c.now+ms(w,cfg.war.home.calmHours*3600);showHold(c,h)
  c.mail(target,'城寨失守',`${h.name}（${m.to.q}，${m.to.r}）被${p.name}攻破，降为${h.level}级。`)
 }
}
// 拔寨：先破守军，再毁工事
function raze(c:Context,p:Player,m:March,team:Team){
 const w=c.w,b=w.builds[key(m.to)]
 if(!b||b.allianceId===p.allianceId||pactOf(w,p.allianceId,b.allianceId))return
 const line_=values(w.marches).filter(g=>guards(g)&&distance(g.to,m.to)<=1&&w.roster[g.playerId]?.allianceId===b.allianceId).sort((x,y)=>distance(x.to,m.to)-distance(y.to,m.to))
 for(const g of line_){
  const defender=c.player(g.playerId),line=defender.teams[g.teamId]
  if(!sum(line.troops)){retire(c,g);continue}
  const win=fight(c,p,team,line,'拔寨之战',{defender,wall:cfg.map.garrisonBonus,at:m.to})
  if(win||!sum(line.troops))retire(c,g)
  if(!win)return
 }
 b.hp-=Math.round(sum(team.troops)*power(c,p,team,m.to));Object.assign(clash(c,m),{win:true,fell:b.hp<=0})
 if(b.hp>0){c.local('map.update',{q:b.q,r:b.r,build:b},[b],Object.keys(w.alliances[b.allianceId].roles));return}
 score(c,p,b.allianceId,cfg.war.score.raze);honor(p,cfg.war.honor.rally);p.merit+=20;record(p,'raze')
 for(const id of Object.keys(w.alliances[b.allianceId].roles))c.mail(c.player(id),'工事被毁',`${titleOf(w,p)}拔除了我盟的${kindOf(b).name}（${b.q}，${b.r}）。`)
 razed(c,b,p)
}
// 攻城值倍率：科技、装备词条、器械与附近的器械营
function power(c:Context,p:Player,team:Team,pt:Point,engine:Record<string,number>={}){
 const units=army(team,c.w,p),gear=sum(units.map(u=>u.mods.siege??0))/3
 // 步卒善攻坚，骑兵拙于拆城
 const arms=sum(units.map(u=>byId(cfg.troops,u.troop).siege*u.troops))/Math.max(1,sum(units.map(u=>u.troops)))
 return arms*(1+(bonus(p,c.w,'siege')+gear+(engine.siege??0)+(near(c.w,p.allianceId,'works',pt)?40:0))/100)*(grand(c.w,c.now)?2:1)
}
function raid(c:Context,p:Player,m:March,team:Team){
 const w=c.w,k=key(m.to),site=w.camps[k]
 if(!site)return
 const kind=byId(cfg.war.camps,site.kind)
 if(!fight(c,p,team,cfg.map.guards[site.level-1].enemy,kind.name))return
 delete w.camps[k];record(p,'camp');count(w,'camps');honor(p,4)
 const gather=1+bonus(p,w,'gather')/100,loot:Record<string,number>={}
 for(const [id,n] of Object.entries(kind.loot)){
  const x=n*site.level*gather,whole=Math.floor(x)+(randomInt(1000)<x%1*1000?1:0)
  if(whole)loot[id]=whole
 }
 earn(p,w,loot)
 c.mail(p,'据点已清',kind.note)
 c.local('map.update',{...m.to,camp:null},[m.to],[p.id])
}
function pitch(c:Context){
 const w=c.w,W=cfg.war
 w.camps={}
 for(let i=0,n=0;i<4000&&n<W.campCount;i++){
  const t=cfg.map.tiles[randomInt(SIZE)],k=key(t)
  if(!t.level||t.suburb||w.holds[k]||w.owners[k]||w.homes[k]||w.camps[k])continue
  w.camps[k]={kind:W.camps[randomInt(W.camps.length)].id,level:t.level};n++
 }
 w.campsAt=c.now+ms(w,W.campHours*3600)
 c.push('camps',{})
}
function arrival(c:Context,m:March){
 const p=c.player(m.playerId),w=c.w,team=p.teams[m.teamId],pt=m.to,k=key(pt),t=tile(pt)
 if(m.hush){setOff(c,m);return}
 if(m.status==='returning'){if(atHome(p,pt)||!isBase(w,p,pt)){if(atHome(p,pt))remove(c,m);else{delete m.base;returnHome(c,m)}}else settle(c,m);return}
 if(m.status==='working'){harvest(c,p,m);return}
 fulfil(c,p,m)
 switch(m.action){
 case 'scout':{
  const id=w.homes[k]??w.owners[k]
  const info=id?`守方为${w.roster[id].name}，驻军${values(w.marches).filter(g=>guards(g)&&key(g.to)===k).length}队。`:
   t.cityId?`${byId(cfg.map.cities,t.cityId).name}，城防尚余${townNow(w,t.cityId,c.now).hp}。`:`资源地等级为${t.level}。`
  c.mail(p,'斥候回报',`（${pt.q}，${pt.r}）${info}`);record(p,'scout');break
 }
 case 'garrison':
  if(atHome(p,pt)){remove(c,m);return}
  if(allied(w,p,w.owners[k]??w.homes[k])||isBase(w,p,pt)){record(p,'garrison');settle(c,m);return}
  break
 case 'farm':case 'drill':
  if(w.owners[k]!==p.id)break
  Object.assign(m,{status:'working',start:c.now,end:c.now+ms(w,cfg.war.work[m.action].seconds*(m.times??1))});notify(c,m);return
 case 'relieve':{
  const mate=w.homes[k]?c.player(w.homes[k]):null
  if(!mate||!vassal(mate,c.now)||!allied(w,p,mate.id))break
  if(fight(c,p,team,cfg.map.guards[cfg.war.home.relieveLevel-1].enemy,'解围之战',{at:pt})){
   release(c,mate);honor(p,cfg.war.honor.rally);p.merit+=20;record(p,'relieve')
   c.mail(mate,'城围已解',`${p.name}率军解围，你已脱离臣服。`)
  }
  break
 }
 case 'occupy':case 'sweep':{
  const occupy=m.action==='occupy'
  if(occupy?!canTake(w,p,pt):w.owners[k]!==p.id)break
  const guard=cfg.map.guards[t.level-1]
  if(fight(c,p,team,guardOf(guard,pt),occupy?'拓土之战':'肃清游骑',{at:pt})){
   if(occupy){
    w.owners[k]=p.id;delete w.camps[k];p.lands.push(pt);record(p,'occupy')
    c.local('map.update',{...pt,owner:p.id,ownerName:p.name},[pt],[p.id])
   }else earn(p,w,{xp:t.level*80,[t.resource!]:guard.hourly})
  }
  break
 }
 case 'contest':contest(c,p,team,pt);break
 case 'siege':siege(c,p,m,team);break
 case 'raid':raid(c,p,m,team);break
 case 'raze':raze(c,p,m,team);break
 }
 conclude(c,m)
}
// 屯田得本地与相邻己方领地数个时辰的产出；练兵得将略
function harvest(c:Context,p:Player,m:March){
 const w=c.w,t=tile(m.to),n=m.times??1
 if(w.owners[key(m.to)]===p.id){
  const got:Record<string,number>={},gather=1+bonus(p,w,'gather')/100
  if(m.action==='farm'){
   for(const x of [t,...neighbors(m.to).filter(x=>w.owners[key(x)]===p.id).map(tile)])got[x.resource!]=(got[x.resource!]??0)+Math.round(cfg.map.guards[x.level-1].hourly*cfg.war.work.farm.hours*n*(x===t?1:.4)*gather)
  }else got.xp=Math.round(t.level*cfg.war.work.drill.xp*n*gather)
  earn(p,w,got);record(p,m.action,n)
  c.mail(p,m.action==='farm'?'屯田有成':'练兵有成',`${m.teamId}队在（${m.to.q}，${m.to.r}）事毕，所得已入库。`)
 }
 conclude(c,m)
}
function resolveRally(c:Context,r:Rally){
 const w=c.w,group=r.marchIds.map(id=>w.marches[id]).filter(Boolean)
 if(group.length<2){cancelRally(c,r);return}
 if(group[0].status==='waiting'){
  // 全军以最慢的一路为准，同时抵达
  r.end=c.now+Math.max(...group.map(m=>ms(w,pace(w,c.player(m.playerId),route(m.from,m.to)??[]))))
  for(const m of group){
   m.status='outbound';m.start=c.now;m.end=r.end;record(c.player(m.playerId),'rally');notify(c,m)
   const p=c.player(m.playerId);if(r.kind!=='city')p.protectedUntil=Math.min(p.protectedUntil,c.now)
  }
  beacons(c,group[0])
  const id=holderOf(w,key(r.target));if(id)c.alert(c.player(id),'{0}集结大军，正向你的城池进发',w.alliances[r.allianceId].name)
  return
 }
 const engine=byId(cfg.war.engines,r.engine??'none').mods as Record<string,number>
 if(r.kind&&r.kind!=='city'){
  for(const m of group){
   const p=c.player(m.playerId),team=p.teams[m.teamId]
   fulfil(c,p,m);honor(p,cfg.war.honor.rally)
   if(sum(team.troops))siege(c,p,m,team,engine)
  }
 }else storm(c,r,group,engine)
 for(const m of group)returnHome(c,m)
 delete w.rallies[r.id]
}
// 攻城三步：逐支击破守军（含驻军），守军尽没后城防才会受损，归零即易主。守军与城防会随时间复原
function storm(c:Context,r:Rally,group:March[],engine:Record<string,number>){
 const w=c.w,city=byId(cfg.map.cities,tile(r.target).cityId),state=w.cities[city.id],a=w.alliances[r.allianceId],holder=state.allianceId
 if(holder===a.id||holder&&pactOf(w,holder,a.id))return
 Object.assign(state,townNow(w,city.id,c.now),{at:c.now})
 const posts=()=>values(w.marches).filter(g=>g.status==='stationed'&&key(g.to)===key(r.target)&&w.roster[g.playerId]?.allianceId===holder)
 for(const m of group){
  const p=c.player(m.playerId),team=p.teams[m.teamId],terms={own:engine,foe:(engine.crack?{guard:-engine.crack}:{}) as Record<string,number>,at:r.target}
  fulfil(c,p,m);honor(p,cfg.war.honor.rally)
  let standing=sum(team.troops)>0
  if(holder)for(const g of posts()){
   if(!standing)break
   const defender=c.player(g.playerId),line=defender.teams[g.teamId]
   if(!sum(line.troops)){retire(c,g);continue}
   standing=fight(c,p,team,line,`${city.name}守城战`,{...terms,defender,wall:cfg.map.garrisonBonus})
   if(standing||!sum(line.troops))retire(c,g)
  }
  while(standing&&state.broken<city.waves.length){
   standing=fight(c,p,team,city.waves[state.broken],`${city.name}攻坚战`,terms)
   if(standing){state.broken++;state.brokenAt=c.now}
  }
  if(standing)state.hp-=Math.round(sum(team.troops)*power(c,p,team,r.target,engine))
  if(sum(team.troops))Object.assign(clash(c,m),{win:standing,fell:state.hp<=0})
  if(state.hp<=0)break
 }
 const members=[...Object.keys(a.roles),...holder?Object.keys(w.alliances[holder]?.roles??{}):[]]
 if(state.hp<=0){
  const big=grand(w,c.now)?2:1
  if(holder&&w.alliances[holder]){
   const old=w.alliances[holder];syncMembers(c,old);tally(w,old,c.now)
   old.cities=old.cities.filter(id=>id!==city.id)
   score(c,c.player(r.leader),old.id,cfg.war.score.city)
   for(const g of posts())retire(c,g)
   for(const id of Object.keys(old.roles))c.alert(c.player(id),'{0}被{1}夺取',city.name,a.name)
   c.push('alliance.update',old,Object.keys(old.roles))
  }
  syncMembers(c,a);tally(w,a,c.now);a.cities.push(city.id);a.points+=city.tier**2*20*big
  Object.assign(state,{hp:city.hp,at:c.now,broken:0,brokenAt:0,allianceId:a.id})
  for(const m of group){const p=c.player(m.playerId);record(p,'capture');honor(p,cfg.war.honor.capture);p.merit+=city.tier*15}
  c.chronicle(holder?`${a.name}从${w.alliances[holder]?.name??'旧主'}手中夺取了${city.name}。`:`${a.name}攻占了${city.name}。`)
  c.push('alliance.update',a,Object.keys(a.roles))
 }
 c.push('map.update',{...r.target,...state,holder:w.alliances[state.allianceId??'']?.name??null,cityId:city.id},[...new Set([...Object.keys(w.roster),...members])])
}
export function arrivals(c:Context){
 warTick(c);holdTick(c)
 if(c.w.campsAt<=c.now)pitch(c)
 for(const r of values(c.w.rallies))if(r.depart<=c.now&&r.end<=c.now)resolveRally(c,r)
 for(const m of values(c.w.marches))if(!m.rallyId&&m.status!=='stationed'&&m.status!=='waiting'&&(m.hush?m.start:m.end)<=c.now&&c.w.marches[m.id])arrival(c,m)
 trendTick(c)
}

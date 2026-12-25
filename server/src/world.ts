import {randomInt} from 'node:crypto'
import {cfg,byId,check,integer,own,str,sum,values,type Data} from './config.ts'
import {N,disc,key,index,point,distance,displayX,unkey,type Point} from './hex.ts'
import {uid,ms,type March,type Rally,type Player,type Realm,type Team} from './model.ts'
import {braced,built,estate,expose,guarded,holdMax,holdNow,holdOut,holdTick,loyal,provoke,refusal,release,rookie,shielded,showHold,subdue,townNow,vassal,wallMax,wallNow} from './estate.ts'
import {openTier,tally as count,trendTick} from './trend.ts'
import {note} from './lab.ts'
import {army,battle,casualties,terrain,type Army,type Ground} from './battle.ts'
import {busy,ready,refill,tire,vigor} from './heroes.ts'
import {guild,coordinate,rank,syncMembers} from './social.ts'
import {banner,lead,swift} from './corps.ts'
import {bonus,effect,need,record} from './economy.ts'
import {allied,beacons,fulfil,grand,honor,hunger,kindOf,near,pactOf,razed,score,snares,starved,tally,warOf,warTick} from './war.ts'
import type {Context} from './context.ts'
import {checkRaid,deliverGather,emptySite,gatherBlock,gathering,nodeView,raidWin,refreshSites,searchSites,seedStarter,showNode,starterRoom,stopGathering,work} from './nodes.ts'
import {scout,scoutTier,type Defending,type ScoutReport} from './scout.ts'

const tile=(pt:Point)=>cfg.map.tiles[index(pt)]
const SIZE=N*N
export function route(a:Point,b:Point){
 const n=distance(a,b),path:Point[]=[]
 for(let i=1;i<=n;i++){
  const f=i/n,q=a.q+(b.q-a.q)*f,r=a.r+(b.r-a.r)*f,s=-q-r
  const x=Math.round(q),y=Math.round(r),z=Math.round(s),dx=Math.abs(q-x),dy=Math.abs(r-y)
  path.push(dx>dy&&dx>Math.abs(s-z)?{q:-y-z,r:y}:dy>Math.abs(s-z)?{q:x,r:-x-z}:{q:x,r:y})
 }
 return path
}
// 图上只发直线起终点。
function trace(m:March,team:Team,from:Point,to:Point){
 m.path=[[from.q,from.r],[to.q,to.r]]
 m.size=sum(team.troops);m.troops=team.heroIds.map(id=>byId(cfg.heroes,id).troop)
}
// 交锋示于图上：一次行军只发一条，此后诸战续记其中，随本次推送一并送出
function flare(c:Context,m:March,foe:ReturnType<typeof army>=[]){
 const w=c.w,k=key(m.to),id=m.id+m.end
 let x=c.clashes.get(id)
 if(!x){
  x={q:m.to.q,r:m.to.r,kind:tile(m.to).cityId?'city':w.homes[k]?'home':w.holds[k]||m.action==='raze'?'hold':m.action==='raid'?'camp':'node',
   marchId:m.id,playerId:m.playerId,win:false,fell:false,bouts:0,troops:m.troops??[],foe:foe.map(u=>u.troop)}
  if(foe.length){const {rank,branch}=lead(foe);x.foeRank=rank;if(branch)x.foeBranch=branch}
  c.clashes.set(id,x);c.local('clash',x,[m.to],[m.playerId])
 }
 return x
}
function pace(w:Realm,p:Player,from:Point,to:Point,team?:Team){
 const slow=snares(w,p)
 const extra=slow.size?route(from,to).filter(pt=>slow.has(index(pt))).length*cfg.war.slow:0
 return Math.max(1,(distance(from,to)+extra)*cfg.map.secondsPerStep*100/(100+bonus(p,w,'march')+swift(p,team)))
}
const titleOf=(w:Realm,p:Player)=>p.allianceId?`〔${w.alliances[p.allianceId].name}〕${p.name}`:p.name
function spawn(c:Context,p:Player){
 const w=c.w,start=randomInt(SIZE)
 for(let i=0;i<SIZE;i++){
  const pos=point((start+i)%SIZE),t=tile(pos)
  if(t.level!==1||!disc(pos,1).every(i=>emptySite(w,point(i)))||!starterRoom(w,pos))continue
  if(disc(pos,3).some(i=>w.homes[key(point(i))]))continue
  w.homes[key(pos)]=p.id;p.home=pos
  for(const node of seedStarter(w,pos)){
   c.sitesChanged=true
   const camp=w.camps[key(node)]
   c.local('map.update',{...node,...camp?{camp}:{node:nodeView(w,node,c.now)}},[node],[p.id])
  }
  c.local('map.update',{...pos,home:p.id,ownerName:p.name,keep:p.buildings.keep,shield:p.protectedUntil},[pos],[p.id])
  return pos
 }
 return null
}
const publicMarch=({cargo,siteLost,...m}:March)=>m
function notify(c:Context,m:March){
 c.local('march.update',publicMarch(m),[m.from,m.to],[m.playerId])
}
function remove(c:Context,m:March){
 delete c.w.marches[m.id]
 c.local('march.update',{...publicMarch(m),status:'done',end:c.now},[m.from,m.to],[m.playerId])
}
// 可驻扎补员之处：主城、自家分城营寨、本盟要塞与城池
export function isBase(w:Realm,p:Player,pt:Point){
 const k=key(pt),b=w.builds[k],h=w.holds[k]
 return !!p.home&&key(p.home)===k||built(h)&&h.playerId===p.id||!!p.allianceId&&(!!b&&b.kind==='fort'&&!b.end&&b.allianceId===p.allianceId||w.cities[tile(pt).cityId??'']?.allianceId===p.allianceId)
}
const atHome=(p:Player,pt:Point)=>!!p.home&&key(p.home)===key(pt)
const guards=(m:March)=>m.status==='stationed'
const shed=(m:March)=>{for(const k of ['rallyId','hush','stay','siteLost','hurry'] as const)delete m[k]}
export function returnHome(c:Context,m:March){
 const p=c.player(m.playerId),start=c.now,from=m.to
 const collecting=m.action==='gather'&&m.status==='working'
 if(collecting)stopGathering(c,m)
 // 采集回主城入库。营地失守时也回主城。
 const to=m.action!=='gather'&&m.base&&isBase(c.w,p,m.base)?m.base:p.home!
 if(!atHome(p,to))m.base=to;else delete m.base
 const team=p.teams[m.teamId]
 const travel=ms(c.w,pace(c.w,p,from,to,team))
 const back=distance(m.from,to)?ms(c.w,pace(c.w,p,m.from,to,team)):0
 const duration=m.status==='outbound'?Math.min(travel,Math.max(0,start-m.start)+back):travel
 const out=m.status==='outbound'&&start<m.end?[m.from,...route(m.from,m.to)]:[],here=out[Math.round((out.length-1)*(start-m.start)/(m.end-m.start))]
 trace(m,team,here??from,to)
 Object.assign(m,{from,to,start,end:start+Math.max(1,duration),status:'returning'})
 shed(m)
 if(collecting)showNode(c,from,p.id)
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
 delete m.path;shed(m)
 notify(c,m)
}
function canPost(w:Realm,p:Player,pt:Point){
 const k=key(pt)
 return isBase(w,p,pt)||allied(w,p,w.homes[k]??w.holds[k]?.playerId)
}
function conclude(c:Context,m:March){
 const p=c.player(m.playerId)
 if(m.action!=='gather'&&m.stay&&canPost(c.w,p,m.to)&&sum(p.teams[m.teamId].troops)>0&&!hunger(c.w,p,m.to))settle(c,m)
 else returnHome(c,m)
}
// 尚未动身便作罢：在外者留在原地，在家者解散
function standDown(c:Context,m:March){
 const p=c.player(m.playerId)
 if(atHome(p,m.from)){remove(c,m);return}
 m.to=m.from;settle(c,m)
}
const HOSTILE=['siege','raze']
const TIRING=['siege','raid','raze','relieve']
const toll=(p:Player,now:number)=>rookie(p,now)?cfg.rules.vigor.rookie:cfg.rules.vigor.cost
// 队伍可从主城出发，也可由野外驻地接着走
function muster(c:Context,p:Player,id:unknown){
 const w=c.w,teamId=str(id),field=values(w.marches).find(m=>m.playerId===p.id&&m.teamId===teamId)
 if(!field)return {team:ready(p,w,teamId),from:p.home!,field}
 check(field.status==='stationed','队伍在外，暂无法操作')
 const team=own(p.teams,teamId)
 check(sum(team.troops)>0,'队伍无可用兵力')
 return {team,from:field.to,field}
}
function makeMarch(c:Context,p:Player,d:Data,pt:Point,action:string,arrive?:number){
 const w=c.w,{team,from,field}=muster(c,p,d.teamId)
 check(!braced(p,c.now)||action==='garrison'&&atHome(p,pt),'坚守期间不可出兵')
 check(distance(from,pt)>0,'队伍已在此处')
 if(TIRING.includes(action))tire(p,w,team,toll(p,c.now),c.now)
 const travel=ms(w,pace(w,p,from,pt,team))
 const start=arrive?arrive-travel:c.now
 check(start>=c.now,'无法在指定时间前抵达')
 check(start<=c.now+ms(w,cfg.war.maxDelayHours*3600),'定时出征至多提前十二小时')
 const m:March=field??{id:uid(),playerId:p.id,teamId:team.teamId,action,from,to:pt,start,end:start+travel,status:'outbound'}
 Object.assign(m,{action,...banner(p,team),from,to:pt,start,end:start+travel,status:'outbound'});trace(m,team,from,pt)
 delete m.hurry
 if(start>c.now)m.hush=true
 w.marches[m.id]=m
 return m
}
// 出发之时才为外人所见
function setOff(c:Context,m:March){
 delete m.hush;notify(c,m);beacons(c,m)
 if(!HOSTILE.includes(m.action))return
 const w=c.w,k=key(m.to),id=w.homes[k]??w.holds[k]?.playerId,who=w.roster[m.playerId].name
 if(id&&id!==m.playerId)c.alert(c.player(id),'{0}的队伍正向你的{1}进发',who,w.homes[k]?'主城':'城寨')
}
// 与人为敌的目的地。
const against=(w:Realm,p:Player,pt:Point)=>{
 const id=tile(pt).cityId,k=key(pt),o=w.homes[k]??w.holds[k]?.playerId??w.builds[k]?.by
 return id?!!w.cities[id].allianceId&&w.cities[id].allianceId!==p.allianceId:!!o&&!allied(w,p,o)
}
// 这支队伍可是去寻衅的
export const foul=(w:Realm,p:Player,m:March)=>(m.status==='outbound'||m.status==='waiting')&&(m.action==='gather'?!!gathering(w,m.to)&&!allied(w,p,gathering(w,m.to)?.playerId):(HOSTILE.includes(m.action)||m.action==='scout')&&against(w,p,m.to))
const holderOf=(w:Realm,k:string)=>w.homes[k]??w.holds[k]?.playerId
// 攻打主城、分城、营寨之前的关节
function canStorm(c:Context,p:Player,pt:Point){
 const w=c.w,k=key(pt),id=holderOf(w,k)
 need(p,8)
 check(id,'此处没有可攻的城寨')
 check(!allied(w,p,id),'不可攻打友方')
 check(!loyal(w,p,id,c.now),'臣服期内不可攻击宗主')
 const target=c.player(id)
 check(!guarded(w,p,target,!!w.homes[k],c.now),refusal(target,c.now))
 if(w.homes[k]){
  check(w.phase>=1,'开荒期内不可攻打主城')
  check(target.calm<=c.now,'此城处于保护期')
 }else check(w.holds[k].calm<=c.now,'此城处于保护期')
}
const cityReady=(w:Realm,id:string,city:typeof cfg.map.cities[number])=>Object.keys(w.alliances[id].roles).length>=cfg.war.cityMembers[city.tier]
function targetCity(c:Context,p:Player,pt:Point){
 const w=c.w,city=byId(cfg.map.cities,tile(pt).cityId)
 need(p,city.tier===1?8:9)
 check(w.cities[city.id].allianceId!==p.allianceId,'已为本盟城池')
 const holder=w.cities[city.id].allianceId
 check(!holder||!pactOf(w,holder,p.allianceId),'此城属于友盟')
 check(!holder||vassal(p,c.now)?.allianceId!==holder,'臣服期内不可攻击宗主')
 check(city.tier<=openTier(w),'天下大势未达成，此城尚未开放')
 if(!holder)check(cityReady(w,p.allianceId!,city),'同盟人数不足，暂不能攻打此城')
 return city
}
const targetName=(w:Realm,pt:Point)=>{
 const id=tile(pt).cityId,k=key(pt)
 return id?byId(cfg.map.cities,id).name:w.homes[k]?w.roster[w.homes[k]]?.name??'':w.holds[k]?.name??''
}
function enlist(c:Context,p:Player,r:Rally,d:Data){
 if(shielded(p,c.now)&&against(c.w,p,r.target))expose(c,p)
 const m=makeMarch(c,p,d,r.target,'siege')
 Object.assign(m,{rallyId:r.id,status:'waiting',start:c.now,end:r.depart});delete m.hush
 r.marchIds.push(m.id);notify(c,m)
}
// 候补之师自动应召：约定了此城的在先，未指明去处的在后；约了别处的不动。每人一队，自己召回过的不再强拉
function summon(c:Context,r:Rally,mate:Player){
 const w=c.w,city=tile(r.target).cityId
 if(r.depart<=c.now||mate.allianceId!==r.allianceId||r.marchIds.length>=cfg.war.rallyCap||r.passed?.includes(mate.id)||r.marchIds.some(id=>w.marches[id]?.playerId===mate.id))return false
 if(!mate.home||braced(mate,c.now)||shielded(mate,c.now)&&against(w,mate,r.target)||mate.buildings.keep<(city&&byId(cfg.map.cities,city).tier===1?8:9))return false
 const teamId=mate.muster.filter(x=>!mate.aims[x]||mate.aims[x]===city).sort((x,y)=>+!!mate.aims[y]-+!!mate.aims[x]).find(x=>{
  const t=mate.teams[x]
  if(!t||busy(mate,w,x)||!t.heroIds.every(h=>vigor(w,mate.heroes[h],c.now)>=toll(mate,c.now)))return false
  refill(mate,t);return t.troops.every(n=>n>0)
 })
 if(!teamId||!distance(mate.home,r.target))return false
 enlist(c,mate,r,{teamId});c.mail(mate,'已加入集结',`${teamId}队已加入集结，前往${targetName(w,r.target)}。`)
 return true
}
// 候补与预约。指明 cityId 则这几队专候此城，原先约了此城而不在列的作罢
function book(c:Context,p:Player,d:Data){
 const w=c.w
 check(Array.isArray(d.teamIds)&&d.teamIds.length<=8)
 const ids=[...new Set(d.teamIds.map(x=>str(x)))].filter(id=>p.teams[id])
 if(d.cityId===undefined)p.muster=ids
 else{
  const city=byId(cfg.map.cities,d.cityId),a=guild(w,p),holder=w.cities[city.id].allianceId
  if(ids.length){
   need(p,city.tier===1?8:9)
   check(holder!==a.id,'已为本盟城池')
   check(!holder||!pactOf(w,holder,a.id),'此城属于友盟')
   check(city.tier<=openTier(w),'天下大势未达成，此城尚未开放')
  }
  p.muster=[...p.muster.filter(x=>p.aims[x]!==city.id&&!ids.includes(x)),...ids]
  for(const id of ids)p.aims[id]=city.id
 }
 for(const id in p.aims)if(!p.muster.includes(id))delete p.aims[id]
 // 此刻若正有集结，当即入列
 return {player:p,joined:values(w.rallies).filter(r=>summon(c,r,p)).length>0}
}
function rally(c:Context,p:Player,type:string,d:Data){
 const w=c.w,a=guild(w,p)
 const aim=(p:Player,pt:Point)=>{if(tile(pt).cityId)targetCity(c,p,pt);else canStorm(c,p,pt)}
 let r:Rally
 if(type==='rally.create'){
  check(rank(a,p.id)<=2,'请由官员以上发起集结')
  const target=coordinate(d)
  check(!values(w.rallies).some(r=>r.allianceId===a.id&&key(r.target)===key(target)),'已有集结前往此处')
  const engine=byId(cfg.war.engines,d.engine??'none'),wait=integer(d.wait??cfg.map.rallyWaits[0],1,7200)
  check(cfg.map.rallyWaits.includes(wait),'集结时限有误')
  aim(p,target)
  check(a.funds>=engine.cost,'同盟资金不足，无法制造器械')
  a.funds-=engine.cost
  const depart=c.now+ms(w,wait)
  r={id:uid(),leader:p.id,allianceId:a.id,target,at:c.now,depart,end:depart,marchIds:[],engine:engine.id,kind:tile(target).cityId?'city':w.homes[key(target)]?'home':'hold'}
  w.rallies[r.id]=r
  enlist(c,p,r,d)
  for(const id of Object.keys(a.roles))if(id!==p.id)summon(c,r,c.player(id))
  for(const id of Object.keys(a.roles))if(id!==p.id)c.alert(c.player(id),'{0}发起集结，目标{1}',p.name,targetName(w,target))
 }else{
  r=own(w.rallies,str(d.rallyId))
  check(r.allianceId===a.id&&c.now<r.depart&&r.marchIds.length<cfg.war.rallyCap&&!r.marchIds.some(id=>w.marches[id].playerId===p.id),'无法加入此集结')
  aim(p,r.target)
  enlist(c,p,r,d)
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
 check(p.quests.length>=cfg.quests.filter(q=>q.chapter<=cfg.rules.gate.quest).length,'请先完成第一章引导')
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
    r.marchIds=r.marchIds.filter(id=>id!==m.id);(r.passed??=[]).push(p.id)
    if(m.status==='waiting')standDown(c,m)
    else returnHome(c,m)
    if(r.marchIds.length<2&&c.now>=r.depart)cancelRally(c,r)
   }
  }else if(m.hush)standDown(c,m)
  else retire(c,m)
  return {march:w.marches[m.id]?publicMarch(m):{...publicMarch(m),status:'done',end:c.now},player:p}
 }
 if(type==='map.powers'){
  const homes:Record<string,number[]>={}
  for(const [k,id] of Object.entries(w.homes))(homes[w.roster[id]?.allianceId??'']??=[]).push(index(unkey(k)))
  return {homes,alliances:values(w.alliances).map(a=>({id:a.id,name:a.name,friend:a.id===p.allianceId||!!pactOf(w,a.id,p.allianceId)})),
   cities:Object.fromEntries(Object.entries(w.cities).filter(([,x])=>x.allianceId).map(([id,x])=>[id,x.allianceId])),tier:openTier(w)}
 }
 if(type==='map.search')return searchSites(w,p.home,d)
 if(type==='troop.muster')return book(c,p,d)
 if(/^(hold|vassal|city)\.|^map\.(move|wander)/.test(type))return estate(c,p,type,d,type.startsWith('hold.')||type==='map.move'?coordinate(d):null,spawn)
 const pt=coordinate(d),k=key(pt)
 if(type==='map.view'){
  const radius=integer(d.radius,0,18),near=(x:Point)=>distance(x,pt)<=radius
  const friend=(id:string|undefined)=>allied(w,p,id)
  const tiles=[],nodes=[],camps=[]
  const working=new Map(values(w.marches).filter(m=>m.status==='working').map(m=>[key(m.to),m]))
  for(const i of disc(pt,radius)){
   const at=point(i),x=key(at),id=w.homes[x]
   if(id){
    const info=w.roster[id],old=info.keep===undefined?c.player(id):undefined,shield=info.shield??old?.protectedUntil??0
    tiles.push({...at,home:id,ownerName:info.name,keep:info.keep??old!.buildings.keep,skin:info.skin??(old as (Player&{skin?:string})|undefined)?.skin??'',
     shield:shield>c.now?shield:0,alliance:w.alliances[info.allianceId??'']?.name??null,power:c.might(id),friend:friend(id)})
   }else if(w.holds[x]||w.builds[x])tiles.push(at)
   if(w.nodes[x])nodes.push(nodeView(w,at,c.now,p,working.get(x)??null))
   if(w.camps[x])camps.push({...at,...w.camps[x]})
  }
  return {tiles,nodes,camps,
   cities:cfg.map.cities.filter(near).map(t=>({id:t.id,cityId:t.id,q:t.q,r:t.r,region:tile(t).region,...w.cities[t.id],...townNow(w,t.id,c.now),holder:w.alliances[w.cities[t.id].allianceId??'']?.name??null})),
   builds:values(w.builds).filter(near).map(b=>({...b,allianceName:w.alliances[b.allianceId].name,foe:b.allianceId!==p.allianceId})),
   holds:values(w.holds).filter(near).map(h=>({...holdOut(w,h),hp:holdNow(w,h,c.now),friend:friend(h.playerId)})),
   marches:values(w.marches).filter(m=>(!m.hush||friend(m.playerId))&&(near(m.to)||near(m.from)||m.playerId===p.id||w.homes[key(m.to)]===p.id)).map(publicMarch)}
 }
 if(type==='map.home'){
  // 看一座主城：城防、臣服与休养
  const id=w.homes[k];check(id,'此处没有主城')
  const o=c.player(id),v=vassal(o,c.now)
  const dim=(o.buffs.veil??0)>c.now&&!allied(w,p,id)
  return {id,name:o.name,power:c.might(id),hp:dim?null:wallNow(w,o,c.now),max:dim?null:wallMax(o),vassal:v,calm:o.calm,protectedUntil:o.protectedUntil,shield:o.shield&&o.shield.until>c.now?o.shield:null,brace:o.brace}
 }
 if(type==='march.plan'){
  // 出征前估算：路程用时、断粮减损与此地地利
  const m=d.teamId?values(w.marches).find(m=>m.playerId===p.id&&m.teamId===d.teamId&&m.status==='stationed'):undefined
  const from=m?m.to:p.home,team=typeof d.teamId==='string'&&Object.hasOwn(p.teams,d.teamId)?p.teams[d.teamId]:undefined
  return {seconds:distance(from,pt)?pace(w,p,from,pt,team):null,ground:scene(w,pt),hunger:hunger(w,p,pt),cost:toll(p,c.now)}
 }
 const action=str(d.action)
 check([...TIRING,'garrison','scout','gather'].includes(action),'行军目标无效')
 const collecting=action==='gather'?gathering(w,pt):undefined
 if(action==='gather'){
  check(w.nodes[k],'资源点已消失')
  const blocked=gatherBlock(c,p,collecting);check(!blocked,blocked)
 }
 if(action==='scout'){
  const id=holderOf(w,k),o=id&&!allied(w,p,id)?c.player(id):null
  check(!o||!shielded(o,c.now)||!guarded(w,p,o,!!w.homes[k],c.now),'对方处于免战状态')
 }
 if(action==='garrison')check(canPost(w,p,pt),'只能驻守己方或盟友的城池与城寨')
 if(action==='raid'){
  check(w.camps[k],'野怪已消失');checkRaid(p,w.camps[k].level)
  check(p.stamina>=cfg.war.campStamina,'体力不足');p.stamina-=cfg.war.campStamina
 }
 if(action==='raze'){
  need(p,8)
  const b=w.builds[k]
  check(b&&b.allianceId!==p.allianceId&&!pactOf(w,p.allianceId,b.allianceId),'此处没有敌方工事')
  check(vassal(p,c.now)?.allianceId!==b.allianceId,'臣服期内不可攻击宗主')
 }
 if(action==='relieve')check(allied(w,p,w.homes[k])&&w.homes[k]!==p.id&&vassal(c.player(w.homes[k]),c.now),'此城未处于臣服状态')
 if(action==='siege'){check(!tile(pt).cityId,'请选择敌方主城，中立城池需集结攻占');canStorm(c,p,pt)}
 const march=makeMarch(c,p,d,pt,action,d.arrive===undefined||d.arrive===null?undefined:integer(d.arrive,0,1e15))
 if(HOSTILE.includes(action)||collecting)provoke(c,p)
 else if(action==='scout'&&shielded(p,c.now)&&against(w,p,pt))expose(c,p)
 if(d.stay===true)march.stay=true;else delete march.stay
 if(march.hush)c.push('march.update',publicMarch(march),[p.id])
 else setOff(c,march)
 return {march:publicMarch(march),player:p}
}

// 山河仅作地图风景。
const DRY=[3,5,7]
export function scene(w:Realm,at:Point):Ground{
 const t=tile(at),k=key(at)
 if(t.cityId||w.homes[k]||w.holds[k])return 'wall'
 if(t.terrain==='forest')return 'wood'
 return DRY.includes(t.region)?'steppe':'plain'
}
type Terms={defender?:Player,wall?:number,own?:Record<string,number>,foe?:Record<string,number>,at?:Point,site?:Point,prize?:number}
// 胜负未分便整队再战，至多几合
const BOUTS=3
// 打一合。at 处计粮道与地利；只论地利者用 site
function clash(w:Realm,p:Player,team:Team,enemy:Army,{defender,wall=0,own={},foe={},at,site=at}:Terms){
 const merge=(...list:Record<string,number>[])=>{const o:Record<string,number>={};for(const x of list)for(const [k,v] of Object.entries(x))o[k]=(o[k]??0)+v;return o}
 const mine=at?starved(hunger(w,p,at)):{},theirs=at&&defender?starved(hunger(w,defender,at)):{}
 const ground=site?scene(w,site):'plain'
 const sides:Parameters<typeof battle>[0]=[army(team,w,p,0,merge(own,mine)),army(enemy,w,defender,wall,merge(foe,theirs))],edges=terrain(sides,ground)
 return Object.assign(battle(sides),{ground,terrain:edges})
}
function fight(c:Context,p:Player,team:Team,enemy:Army,title:string,terms:Terms={}){
 const w=c.w,{defender,prize=cfg.war.score.win}=terms
 if(!defender)enemy={...enemy,troops:[...enemy.troops]}
 let won=false
 const m=values(w.marches).find(m=>m.playerId===p.id&&m.teamId===team.teamId)
 for(let bout=0;bout<BOUTS;bout++){
  const b=clash(w,p,team,enemy,terms)
  if(m){const x=flare(c,m,b.sides[1]);x.bouts++;x.win=b.result==='win'}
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
// 抵达时对方已在庇护之下：不战而返
const rebuffed=(c:Context,p:Player,pt:Point,target:Player)=>c.mail(p,shielded(target,c.now)?'免战中':'未能交战',`（${displayX(pt)}，${pt.r}）归属${target.name}，${refusal(target,c.now)}，队伍已返回。`)
const castlePosts=(w:Realm,target:Player,k:string)=>values(w.marches).filter(g=>guards(g)&&key(g.to)===k&&allied(w,target,g.playerId))
const townPosts=(w:Realm,k:string,holder:string)=>values(w.marches).filter(g=>g.status==='stationed'&&key(g.to)===k&&w.roster[g.playerId]?.allianceId===holder)
const homeTeams=(w:Realm,target:Player)=>values(target.teams).filter(t=>sum(t.troops)>0&&!busy(target,w,t.teamId))
const militia=(target:Player,h?:Realm['holds'][string])=>cfg.map.guards[Math.min(7,h?byId(cfg.war.holds,h.kind).guard+h.level-2:Math.floor(target.buildings.wall/3))].enemy
function watch(c:Context,p:Player,pt:Point){
 const w=c.w,k=key(pt),t=tile(pt),home=w.homes[k],hold=w.holds[k],site=w.camps[k]
 const id=holderOf(w,k),o=id?c.player(id):undefined,city=t.cityId?byId(cfg.map.cities,t.cityId):undefined
 const holder=city?w.cities[city.id].allianceId:null
 const kind=home?'home':hold?'hold':city?city.kind as 'city'|'gate':site?'camp':'empty'
 const target=home?'主城':hold?hold.name:city?city.name:site?byId(cfg.war.camps,site.kind).name:'空地'
 const base=scoutTier(p.buildings.drill),wallGap=cfg.logistics.scout.wallGap
 const tier=o&&o.id!==p.id?Math.max(0,base-Number(o.buildings.wall-p.buildings.drill>=wallGap)):base
 const report:ScoutReport={...pt,at:c.now,by:p.name,target,owner:o?.name??(holder?w.alliances[holder]?.name:null)??null,kind,tier}
 const leader=holder?Object.keys(w.alliances[holder]?.roles??{}).find(id=>w.alliances[holder].roles[id]==='leader'):undefined
 const recipient=o??(leader?c.player(leader):undefined)
 if(recipient&&recipient.id!==p.id){
  c.mail(recipient,'侦察警报',`${p.name}侦察了${target}（${displayX(pt)}，${pt.r}）。`,{},'scout')
  c.alert(recipient,'{0}侦察了{1}（{2}，{3}）',p.name,target,displayX(pt),pt.r)
  c.push('scout.alert',{name:p.name,target,...pt,at:c.now},[recipient.id])
 }
 if(o&&o.id!==p.id&&!allied(w,p,o.id)&&shielded(o,c.now)&&guarded(w,p,o,!!home,c.now)){
  c.mail(p,'免战中','目标开启了免战牌，本次没有获得情报。',{},'scout',{...report,tier:0,blocked:'shield'});return
 }
 if(o&&o.id!==p.id&&(o.buffs.veil??0)>c.now){
  c.mail(p,'侦察报告','目标开启了遮烟幕，本次没有获得情报。',{},'scout',{...report,tier:0,blocked:'veil'});return
 }
 const lines:Defending[]=[],open:Defending[]=[]
 const posts=(marches:March[])=>{
  for(const g of marches){
   const defender=c.player(g.playerId),team=defender.teams[g.teamId]
   if(team&&sum(team.troops))lines.push({team,owner:defender,wall:cfg.map.garrisonBonus})
  }
 }
 if(o&&(home||hold)){
  const wall=home?effect(o,'wall').defense:cfg.map.garrisonBonus
  report.wall={hp:home?wallNow(w,o,c.now):holdNow(w,hold,c.now),max:home?wallMax(o):holdMax(hold),defense:wall}
  posts(castlePosts(w,o,k))
  const inside=home?homeTeams(w,o):[]
  if(inside.length)lines.push(...inside.map(team=>({team,owner:o,wall})))
  else lines.push({team:militia(o,hold),wall})
 }else if(city){
  const state=townNow(w,city.id,c.now)
  report.wall={hp:state.hp,max:city.hp}
  if(holder)posts(townPosts(w,k,holder))
  open.push(...city.waves.slice(state.broken).map(team=>({team})))
 }else if(site)open.push({team:cfg.map.guards[site.level-1].enemy})
 const loot=home&&o?Object.fromEntries(Object.entries(o.resources).map(([id,n])=>[id,Math.floor(n*cfg.war.home.loot/100)])):undefined
 c.mail(p,'侦察报告','打开报告查看侦察结果。',{},'scout',scout(c,p,report,lines,open,o?.id,loot))
}
// 攻打主城、分城、营寨：击退驻军与城中诸队，再毁城防；城防归零方告失守
function siege(c:Context,p:Player,m:March,team:Team,engine:Record<string,number>={}){
 const w=c.w,k=key(m.to),id=holderOf(w,k)
 if(!id){c.mail(p,'目标已消失',`（${displayX(m.to)}，${m.to.r}）已无城寨，队伍已返回。`);return}
 if(allied(w,p,id))return
 const target=c.player(id),home=!!w.homes[k],h=w.holds[k]
 if(guarded(w,p,target,home,c.now)){rebuffed(c,p,m.to,target);return}
 if(braced(target,c.now)||(home?target.calm:h.calm)>c.now){c.mail(p,'目标坚守中','对方处于坚守或保护期，队伍已返回。');return}
 const terms={own:engine,foe:(engine.crack?{guard:-engine.crack}:{}) as Record<string,number>,at:m.to}
 for(const g of castlePosts(w,target,k)){
  const defender=c.player(g.playerId),line=defender.teams[g.teamId]
  if(!sum(line.troops)){retire(c,g);continue}
  const win=fight(c,p,team,line,'城外遭遇战',{...terms,defender,wall:cfg.map.garrisonBonus})
  if(win||!sum(line.troops))retire(c,g)
  if(!win)return
 }
 const wall=home?effect(target,'wall').defense:cfg.map.garrisonBonus
 const inside=home?homeTeams(w,target):[]
 for(const t of inside)if(!fight(c,p,team,t,'城门攻防',{...terms,defender:target,wall}))return
 // 城中无兵，则由乡勇登城
 if(!inside.length&&!fight(c,p,team,militia(target,home?undefined:h),'城门攻防',{...terms,wall}))return
 const blow=Math.round(sum(team.troops)*power(c,p,team,m.to,engine)),seen=flare(c,m)
 record(p,'batter')
 if(home){
  const left=wallNow(w,target,c.now)-blow
  seen.fell=left<=0
  target.wall={hp:Math.max(0,left),at:c.now}
  if(left>0){c.mail(target,'城防受损',`${p.name}攻打主城，剩余城防${left}。`);c.mail(p,'削减城防',`本次攻击削减城防${blow}，剩余${left}。`);c.alert(target,'主城遭{0}攻打，剩余城防{1}',p.name,left);return}
  score(c,p,target.allianceId,cfg.war.score.raze);subdue(c,p,target);return
 }
 h.hp=holdNow(w,h,c.now)-blow;h.at=c.now;seen.fell=h.hp<=0
 if(h.hp>0){c.mail(p,'削减城防',`本次攻击削减城防${blow}，剩余${h.hp}。`);showHold(c,h);return}
 score(c,p,target.allianceId,cfg.war.score.raze);p.merit+=20;record(p,'raze')
 c.alert(target,'{0}被{1}攻破',h.name,p.name)
 for(const g of values(w.marches))if(guards(g)&&key(g.to)===k)retire(c,g)
 if(--h.level<1){
  delete w.holds[k];c.local('map.update',{...m.to,hold:null},[m.to],[id])
  c.mail(target,'城寨被毁',`${h.name}（${displayX(m.to)}，${m.to.r}）已被${p.name}摧毁。`)
 }else{
  h.hp=holdMax(h);h.calm=c.now+ms(w,cfg.war.home.calmHours*3600);showHold(c,h)
  c.mail(target,'城寨失守',`${h.name}（${displayX(m.to)}，${m.to.r}）被${p.name}攻破，降为${h.level}级。`)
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
 b.hp-=Math.round(sum(team.troops)*power(c,p,team,m.to));Object.assign(flare(c,m),{win:true,fell:b.hp<=0})
 if(b.hp>0){c.local('map.update',{q:b.q,r:b.r,build:b},[b],Object.keys(w.alliances[b.allianceId].roles));return}
 score(c,p,b.allianceId,cfg.war.score.raze);honor(p,cfg.war.honor.rally);p.merit+=20;record(p,'raze')
 for(const id of Object.keys(w.alliances[b.allianceId].roles))c.mail(c.player(id),'工事被毁',`${titleOf(w,p)}拆除了我盟的${kindOf(b).name}（${displayX(b)}，${b.r}）。`)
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
 const site=c.w.camps[key(m.to)]
 if(m.siteLost||!site||site.level>p.mobLevel+1)return
 if(fight(c,p,team,cfg.map.guards[site.level-1].enemy,byId(cfg.war.camps,site.kind).name,{site:m.to})){
  raidWin(c,p,m);honor(p,4)
 }
}
function gather(c:Context,p:Player,m:March,team:Team){
 const w=c.w,pt=m.to,site=w.nodes[key(pt)],other=gathering(w,pt)
 if(m.siteLost||!site)return false
 const blocked=gatherBlock(c,p,other)
 if(blocked){c.mail(p,'未能采集',blocked);return false}
 if(other){
  const defender=c.player(other.playerId),line=defender.teams[other.teamId]
  provoke(c,p);brawl(c,defender)
  const won=fight(c,p,team,line,'资源点争夺',{at:pt,defender})
  if(won||!sum(line.troops))returnHome(c,other)
  if(!won||!w.nodes[key(pt)])return false
  record(p,'gatherWin')
 }
 work(c,p,m,team);notify(c,m);return true
}
// 刚与人动过手，一时不得挂免战牌
const brawl=(c:Context,p:Player)=>{p.truceAt=Math.max(p.truceAt,c.now+ms(c.w,cfg.war.truce.feud*3600))}
function arrival(c:Context,m:March){
 const p=c.player(m.playerId),w=c.w,team=p.teams[m.teamId],pt=m.to,k=key(pt)
 if(m.hush){setOff(c,m);return}
 if(m.status==='returning'){if(atHome(p,pt)||!isBase(w,p,pt)){if(atHome(p,pt)){deliverGather(c,p,m);remove(c,m);for(const r of values(w.rallies))if(summon(c,r,p))break}else{delete m.base;returnHome(c,m)}}else settle(c,m);return}
 if(m.status==='working'){returnHome(c,m);return}
 fulfil(c,p,m)
 switch(m.action){
 case 'scout':record(p,'scout');watch(c,p,pt);break
 case 'garrison':
  if(atHome(p,pt)){remove(c,m);return}
  if(canPost(w,p,pt)){record(p,'garrison');settle(c,m);return}
  break
 case 'gather':if(gather(c,p,m,team))return;break
 case 'relieve':{
  const mate=w.homes[k]?c.player(w.homes[k]):null
  if(!mate||!vassal(mate,c.now)||!allied(w,p,mate.id))break
  if(fight(c,p,team,cfg.map.guards[cfg.war.home.relieveLevel-1].enemy,'解围之战',{at:pt})){
   release(c,mate);honor(p,cfg.war.honor.rally);p.merit+=20;record(p,'relieve')
   c.mail(mate,'解围成功',`${p.name}率军解围，你已脱离臣服。`)
  }
  break
 }
 case 'siege':brawl(c,p);siege(c,p,m,team);break
 case 'raid':raid(c,p,m,team);break
 case 'raze':brawl(c,p);raze(c,p,m,team);break
 }
 conclude(c,m)
}
// 急行：已走与未走的用时同减一半，队伍在图上不会忽然跳开
export function hasten(c:Context,p:Player,id:string){
 const w=c.w,m=own(w.marches,id),now=c.now
 check(m.playerId===p.id,'这不是你的队伍')
 check(!m.rallyId,'集结中的队伍无法单独加速')
 check((m.status==='outbound'||m.status==='returning')&&!m.hush,'队伍不在行军中')
 check((m.hurry??0)<cfg.war.hurry,`每次行军最多加速${cfg.war.hurry}次`)
 check(m.end-now>1,'即将到达，无需加速')
 Object.assign(m,{start:now-Math.floor((now-m.start)/2),end:now+Math.ceil((m.end-now)/2),hurry:(m.hurry??0)+1})
 notify(c,m);return publicMarch(m)
}
// 鸣金：即刻回到本来要回的营地
export function withdraw(c:Context,p:Player,id:string){
 const w=c.w,m=own(w.marches,id)
 check(m.playerId===p.id,'这不是你的队伍')
 check(!m.rallyId,'集结中的队伍无法单独回城')
 check(!m.hush,'队伍尚未出发，直接召回即可')
 if(m.status!=='returning')retire(c,m)
 m.end=c.now;arrival(c,m)
 return w.marches[m.id]?publicMarch(m):{...publicMarch(m),status:'done',end:c.now}
}
function resolveRally(c:Context,r:Rally){
 const w=c.w,group=r.marchIds.map(id=>w.marches[id]).filter(Boolean)
 if(group.length<2){cancelRally(c,r);return}
 if(group[0].status==='waiting'){
  // 全军以最慢的一路为准，同时抵达
  r.end=c.now+Math.max(...group.map(m=>{const p=c.player(m.playerId);return ms(w,pace(w,p,m.from,m.to,p.teams[m.teamId]))}))
  for(const m of group){
   m.status='outbound';m.start=c.now;m.end=r.end;record(c.player(m.playerId),'rally');notify(c,m)
   const p=c.player(m.playerId);if(r.kind!=='city')provoke(c,p)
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
 for(const m of group)if(against(w,c.player(m.playerId),r.target))brawl(c,c.player(m.playerId))
 for(const m of group)returnHome(c,m)
 delete w.rallies[r.id]
}
// 攻城三步：逐支击破守军（含驻军），守军尽没后城防才会受损，归零即易主。守军与城防会随时间复原
function storm(c:Context,r:Rally,group:March[],engine:Record<string,number>){
 const w=c.w,city=byId(cfg.map.cities,tile(r.target).cityId),state=w.cities[city.id],a=w.alliances[r.allianceId],holder=state.allianceId
 if(holder===a.id||holder&&pactOf(w,holder,a.id)||!holder&&!cityReady(w,a.id,city))return
 Object.assign(state,townNow(w,city.id,c.now),{at:c.now})
 const posts=()=>townPosts(w,key(r.target),holder!)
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
  if(sum(team.troops))Object.assign(flare(c,m),{win:standing,fell:state.hp<=0})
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
  for(const id of Object.keys(a.roles)){const p=c.player(id);for(const x of p.muster.filter(x=>p.aims[x]===city.id)){p.muster=p.muster.filter(y=>y!==x);delete p.aims[x]}}
  c.chronicle(holder?`${a.name}从${w.alliances[holder]?.name??'旧主'}手中夺取了${city.name}。`:`${a.name}攻占了${city.name}。`)
  c.push('alliance.update',a,Object.keys(a.roles))
 }
 c.push('map.update',{...r.target,...state,holder:w.alliances[state.allianceId??'']?.name??null,cityId:city.id},[...new Set([...Object.keys(w.roster),...members])])
}
export function arrivals(c:Context,through=c.now){
 warTick(c);holdTick(c)
 for(const r of values(c.w.rallies))if(r.depart<=c.now&&r.end<=c.now)resolveRally(c,r)
 const due=values(c.w.marches).filter(m=>!m.rallyId&&m.status!=='stationed'&&m.status!=='waiting'&&(m.hush?m.start:m.end)<=c.now)
 due.sort((a,b)=>Number(b.status==='working')-Number(a.status==='working'))
 for(const m of due)if(c.w.marches[m.id]&&(m.hush?m.start:m.end)<=c.now)arrival(c,m)
 refreshSites(c,through);trendTick(c)
}

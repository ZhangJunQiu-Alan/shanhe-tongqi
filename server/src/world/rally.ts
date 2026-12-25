import {guild,rank,syncMembers} from '../alliance/alliance.ts'
import {openTier} from '../alliance/trend.ts'
import {beacons,fulfil,grand,honor,pactOf,score,tally} from '../alliance/war.ts'
import {need,record} from '../city/economy.ts'
import {type Data,byId,cfg,check,integer,own,str,sum,values} from '../core/config.ts'
import type {Context} from '../core/context.ts'
import {type Point,distance,key} from '../core/hex.ts'
import {type March,type Player,type Rally,type Realm,ms,uid} from '../core/model.ts'
import {busy,refill,vigor} from '../heroes/heroes.ts'
import {coordinate} from '../social/social.ts'
import {braced,expose,provoke,shielded,townNow,vassal} from './estate.ts'
import {brawl,fight,power,siege,townPosts} from './combat.ts'
import {against,canStorm,flare,holderOf,makeMarch,notify,pace,retire,returnHome,standDown,tile,toll} from './march.ts'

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
export function summon(c:Context,r:Rally,mate:Player){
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
export function book(c:Context,p:Player,d:Data){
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
export function rally(c:Context,p:Player,type:string,d:Data){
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
export function cancelRally(c:Context,r:Rally){
 for(const id of r.marchIds){
  const m=c.w.marches[id]
  if(!m)continue
  if(m.status==='waiting')standDown(c,m)
  else returnHome(c,m)
 }
 delete c.w.rallies[r.id]
}
export function resolveRally(c:Context,r:Rally){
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

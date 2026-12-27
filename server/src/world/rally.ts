import {allow,chronicle as note,credit,deed,feat,gain,reckon,spend,toll0} from '../alliance/ledger.ts'
import {log} from '../alliance/log.ts'
import {warNote} from '../alliance/notice.ts'
import {borders} from '../alliance/land.ts'
import {refund} from '../alliance/town.ts'
import {guild,syncMembers} from '../alliance/alliance.ts'
import {openTier} from '../alliance/trend.ts'
import {beacons,fulfil,grand,pactOf,score,survey,tally} from '../alliance/war.ts'
import {bonus,need,record} from '../city/economy.ts'
import {type Data,byId,cfg,check,integer,own,str,sum,values} from '../core/config.ts'
import type {Context} from '../core/context.ts'
import {type Point,distance,key} from '../core/hex.ts'
import {type Alliance,type March,type Player,type Rally,type Realm,ms,uid} from '../core/model.ts'
import {busy,refill,vigor} from '../heroes/heroes.ts'
import {coordinate} from '../social/social.ts'
import {braced,expose,provoke,shielded,townNow,vassal} from './estate.ts'
import {brawl,fight,fought,power,siege,townPosts} from './combat.ts'
import {against,canStorm,flare,grounded,holderOf,makeMarch,notify,pace,retire,returnHome,standDown,tile,toll} from './march.ts'
import {chase,preyAt} from './hunt.ts'

const cityReady=(w:Realm,id:string,city:typeof cfg.map.cities[number])=>Object.keys(w.alliances[id].roles).length>=cfg.war.cityMembers[city.tier]
const A=cfg.alliance
export const assault=(cityId:string)=>A.capture.assault[byId(cfg.map.cities,cityId).kind]
export function targetCity(c:Context,p:Player,pt:Point){
 guild(c.w,p)
 const w=c.w,city=byId(cfg.map.cities,tile(pt).cityId)
 need(p,city.tier===1?8:9)
 check(w.cities[city.id].allianceId!==p.allianceId,'已为本盟城池')
 const holder=w.cities[city.id].allianceId
 check(!holder||!pactOf(w,holder,p.allianceId),'此城属于友盟')
 check(!holder||vassal(p,c.now)?.allianceId!==holder,'臣服期内不可攻击宗主')
 check(city.tier<=openTier(w),'天下大势未达成，此城尚未开放')
 check(w.cities[city.id].safe<=c.now,'此城处于占领保护期')
 if(A.capture.border[city.kind as 'city'|'gate'])check(borders(w,p.allianceId!,pt),'此城须与本盟领土相接方可攻打')
 if(!holder)check(cityReady(w,p.allianceId!,city),'同盟人数不足，暂不能攻打此城')
 return city
}
const targetName=(w:Realm,pt:Point)=>{
 const id=tile(pt).cityId,k=key(pt)
 return id?byId(cfg.map.cities,id).name:w.homes[k]?w.roster[w.homes[k]]?.name??'':w.holds[k]?.name??w.hunt.list[k]?.name??''
}
const mustered=(w:Realm,r:Rally)=>sum(r.marchIds.map(id=>w.marches[id]?.size??0))
function enlist(c:Context,p:Player,r:Rally,d:Data){
 if(shielded(p,c.now)&&against(c.w,p,r.target))expose(c,p)
 // 狩猎不设人数与兵力上限
 const m=makeMarch(c,p,d,r.target,r.kind==='hunt'?'hunt':'siege')
 if(A.rally.troops&&r.kind!=='hunt')check((m.size??0)+mustered(c.w,r)<=A.rally.troops,'已达集结兵力上限')
 Object.assign(m,{rallyId:r.id,status:'waiting',start:c.now,end:r.depart});delete m.hush
 r.marchIds.push(m.id);notify(c,m)
}
// 候补之师自动应召：约定了此城的在先，未指明去处的在后；约了别处的不动。每人一队，自己召回过的不再强拉
export function summon(c:Context,r:Rally,mate:Player){
 const w=c.w,city=tile(r.target).cityId
// 狩猎集结不拉候补
 if(r.kind==='hunt'||r.depart<=c.now||mate.allianceId!==r.allianceId||r.marchIds.length>=cfg.war.rallyCap||r.passed?.includes(mate.id)||r.marchIds.some(id=>w.marches[id]?.playerId===mate.id))return false
 if(!mate.home||braced(mate,c.now)||shielded(mate,c.now)&&against(w,mate,r.target)||mate.buildings.keep<(city&&byId(cfg.map.cities,city).tier===1?8:9))return false
 // 臣服者不得攻打宗主
 const lord=vassal(mate,c.now)?.allianceId,foe=city?w.cities[city].allianceId:w.roster[holderOf(w,key(r.target))??'']?.allianceId
 if(lord&&lord===foe)return false
 const teamId=mate.muster.filter(x=>!mate.aims[x]||mate.aims[x]===city).sort((x,y)=>+!!mate.aims[y]-+!!mate.aims[x]).find(x=>{
  const t=Object.hasOwn(mate.teams,x)?mate.teams[x]:null
  if(!t||busy(mate,w,x)||!t.heroIds.every(h=>vigor(w,mate.heroes[h],c.now)>=toll(mate,c.now)))return false
  refill(mate,t);return t.troops.every(n=>n>0)
 })
 if(!teamId||!distance(mate.home,r.target))return false
 // 兵力已满便不入列；此处由定时结算触发，不可抛错
 if(A.rally.troops&&sum(mate.teams[teamId].troops)+mustered(w,r)>A.rally.troops)return false
 enlist(c,mate,r,{teamId});c.mail(mate,'已加入集结',`${teamId}队已加入集结，前往${targetName(w,r.target)}。`)
 return true
}
// 候补与预约。指明 cityId 则这几队专候此城，原先约了此城而不在列的作罢
export function book(c:Context,p:Player,d:Data){
 const w=c.w
 check(Array.isArray(d.teamIds)&&d.teamIds.length<=8)
 const ids=[...new Set(d.teamIds.map(x=>str(x)))].filter(id=>Object.hasOwn(p.teams,id))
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
 // 出发之前退出；发起者只能解散
 if(type==='rally.leave'){
  r=own(w.rallies,str(d.rallyId))
  check(r.leader!==p.id,'发起者请直接解散集结')
  const m=r.marchIds.map(id=>w.marches[id]).find(m=>m?.playerId===p.id)
  check(m,'你不在此集结中');check(m.status==='waiting'&&c.now<r.depart,'集结已出发，无法退出')
  r.marchIds=r.marchIds.filter(id=>id!==m.id);(r.passed??=[]).push(p.id);standDown(c,m)
  c.push('alliance.update',{alliance:a,rally:r},Object.keys(a.roles));return {rally:r,player:p}
 }
 if(type==='rally.disband'){
  r=own(w.rallies,str(d.rallyId));check(r.leader===p.id,'只有发起者可以解散集结')
  cancelRally(c,r);c.push('alliance.update',a,Object.keys(a.roles));return {player:p}
 }
 if(type==='rally.create'){
  allow(a,p,'rally','职位权限不足')
  const target=coordinate(d)
  check(!values(w.rallies).some(r=>r.allianceId===a.id&&key(r.target)===key(target)),'已有集结前往此处')
  const engine=byId(cfg.war.engines,d.engine??'none'),wait=integer(d.wait??cfg.map.rallyWaits[0],1,7200),prey=preyAt(w,target)
  check(cfg.map.rallyWaits.includes(wait),'集结时限有误')
  if(prey){need(p,8);check(!engine.cost,'狩猎不可携带器械')}else aim(p,target)
  if(engine.cost)allow(a,p,'spend','制造器械须由官员以上动用同盟资金')
  check(a.funds>=engine.cost,'同盟资金不足，无法制造器械')
  spend(c,a,{coin:engine.cost},'engine',{by:p.id,id:engine.id})
  const depart=c.now+ms(w,wait)
  r={id:uid(),leader:p.id,allianceId:a.id,target,at:c.now,depart,end:depart,marchIds:[],engine:engine.id,kind:prey?'hunt':tile(target).cityId?'city':w.homes[key(target)]?'home':'hold',...prey?{huntId:prey.id}:{}}
  w.rallies[r.id]=r
  enlist(c,p,r,d)
  if(!prey)for(const id of Object.keys(a.roles))if(id!==p.id)summon(c,r,c.player(id))
  for(const id of Object.keys(a.roles))if(id!==p.id)c.alert(c.player(id),'{0}发起集结，目标{1}',p.name,targetName(w,target))
  warNote(c,a,`${p.name}发起集结，目标${targetName(w,target)}。`,target,r.id)
 }else{
  r=own(w.rallies,str(d.rallyId))
  check(r.allianceId===a.id&&c.now<r.depart&&(r.kind==='hunt'||r.marchIds.length<cfg.war.rallyCap)&&!r.marchIds.some(id=>w.marches[id].playerId===p.id),'无法加入此集结')
  if(r.kind==='hunt'){need(p,8);check(preyAt(w,r.target)?.id===r.huntId,'狩猎目标已消失')}else aim(p,r.target)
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
// 驻地已失或停用：尚未动身的队伍一律撤回主城。发起者撤走则集结作罢
export function uproot(c:Context,m:March){
 const r=m.rallyId?c.w.rallies[m.rallyId]:undefined
 delete m.base
 if(r?.leader===m.playerId){cancelRally(c,r);return}
 if(r){r.marchIds=r.marchIds.filter(id=>id!==m.id);(r.passed??=[]).push(m.playerId)}
 standDown(c,m)
}
export const pending=(m:March)=>!!m.hush||m.status==='waiting'
// 集结的任务计数与战功在实际交战后记，出发即撤的不计
export function engaged(c:Context,allianceId:string,p:Player){
 const a=c.w.alliances[allianceId]
 record(p,'rally');deed(c,a,'rally');feat(a,p.id,'rally')
}
export function resolveRally(c:Context,r:Rally){
 const w=c.w
 for(const m of r.marchIds.map(id=>w.marches[id]))if(m?.status==='waiting'&&grounded(c,m))uproot(c,m)
 if(!w.rallies[r.id])return
 const group=r.marchIds.map(id=>w.marches[id]).filter(Boolean)
 if(!group.length||r.kind!=='hunt'&&(group.length<A.rally.min||A.rally.needFull&&group[0].status==='waiting'&&group.length<cfg.war.rallyCap)){cancelRally(c,r);return}
 if(group[0].status==='waiting'){
  // 全军以最慢的一路为准，同时抵达
  r.end=c.now+Math.max(...group.map(m=>{const p=c.player(m.playerId);return ms(w,pace(w,p,m.from,m.to,p.teams[m.teamId])*100/(100+bonus(p,w,'rally')))}))
  for(const m of group){
   m.status='outbound';m.start=c.now;m.end=r.end;notify(c,m)
   const p=c.player(m.playerId);if(r.kind!=='city'&&r.kind!=='hunt')provoke(c,p)
  }
  beacons(c,group[0])
  const id=holderOf(w,key(r.target));if(id)c.alert(c.player(id),'{0}集结大军，正向你的城池进发',w.alliances[r.allianceId].name)
  warn(c,r.target,w.alliances[r.allianceId].name)
  return
 }
 const engine=byId(cfg.war.engines,r.engine??'none').mods as Record<string,number>
 if(r.kind==='hunt')chase(c,r,group)
 else if(r.kind&&r.kind!=='city'){
  const x=toll0(),foe=c.player(holderOf(w,key(r.target))??r.leader).allianceId;let squads=0
  for(const m of group){
   const p=c.player(m.playerId),team=p.teams[m.teamId]
   if(!sum(team.troops))continue
   const before=x.lost
   siege(c,p,m,team,engine,x);if(x.lost>before){squads++;credit(c,w.alliances[r.allianceId],p.id,A.contribution.rally,'rally',{id:r.id})}
   if(fought(c,m)){fulfil(c,p,m);engaged(c,r.allianceId,p)}
  }
  reckon(c,w.alliances[r.allianceId],w.alliances[foe??''],x,{squads})
 }else storm(c,{by:r.leader,allianceId:r.allianceId,target:r.target,rally:r.id},group,engine)
 for(const m of group)if(against(w,c.player(m.playerId),r.target))brawl(c,c.player(m.playerId))
 for(const m of group)returnHome(c,m)
 delete w.rallies[r.id]
}
// 城关归人所有时，敌军一动身便知会守方全盟
export function warn(c:Context,at:Point,name:string){
 const id=tile(at).cityId,a:Alliance|undefined=id?c.w.alliances[c.w.cities[id].allianceId??'']:undefined
 if(!a)return
 for(const x of Object.keys(a.roles))c.alert(c.player(x),'{0}的军队正向{1}进发',name,byId(cfg.map.cities,id).name)
 warNote(c,a,`${name}的军队正向${byId(cfg.map.cities,id).name}进发。`,at)
}
// 攻城三步：逐支击破守军（含驻军），守军尽没后城防才会受损，归零即易主。守军与城防会随时间复原
export function storm(c:Context,r:{by:string,allianceId:string,target:Point,rally?:string},group:March[],engine:Record<string,number>={}){
 const w=c.w,city=byId(cfg.map.cities,tile(r.target).cityId),state=w.cities[city.id],a=w.alliances[r.allianceId],holder=state.allianceId
 if(!a)return
 if(state.safe>c.now){for(const m of group)c.mail(c.player(m.playerId),'未能交战',`${city.name}处于占领保护期，队伍已返回。`);return}
 if(holder===a.id||holder&&pactOf(w,holder,a.id)||!holder&&!cityReady(w,a.id,city))return
 Object.assign(state,townNow(w,city.id,c.now),{at:c.now})
 const posts=()=>townPosts(w,key(r.target),holder!),toll=toll0(),stood=new Set<string>(),engagedIds=new Set<string>();let squads=0
 for(const m of group){
  const p=c.player(m.playerId),team=p.teams[m.teamId],terms={own:engine,foe:(engine.crack?{guard:-engine.crack}:{}) as Record<string,number>,at:r.target,toll},before=toll.lost
  const beforeBroken=state.broken,beforeHp=state.hp
  let standing=sum(team.troops)>0
  if(holder)for(const g of posts()){
   if(!standing)break
   const defender=c.player(g.playerId),line=defender.teams[g.teamId]
   if(!sum(line.troops)){retire(c,g);continue}
   stood.add(defender.id);standing=fight(c,p,team,line,`${city.name}守城战`,{...terms,defender,wall:cfg.map.garrisonBonus})
   if(standing||!sum(line.troops))retire(c,g)
  }
  while(standing&&state.broken<city.waves.length){
   standing=fight(c,p,team,city.waves[state.broken],`${city.name}攻坚战`,terms)
   if(standing){state.broken++;state.brokenAt=c.now}
  }
  if(standing)state.hp-=Math.round(sum(team.troops)*power(c,p,team,r.target,engine))
  if(sum(team.troops))Object.assign(flare(c,m),{win:standing,fell:state.hp<=0})
  if(toll.lost>before){squads++;if(r.rally)credit(c,a,p.id,A.contribution.rally,'rally',{id:r.rally})}
  // 交过手或打到城防方算行动生效
  if(fought(c,m)||standing||state.broken>beforeBroken||state.hp<beforeHp){engagedIds.add(p.id);fulfil(c,p,m);if(r.rally)engaged(c,a.id,p)}
  if(state.hp<=0)break
 }
 const fell=state.hp<=0,old=holder?w.alliances[holder]:undefined
 reckon(c,a,old,toll,{kind:city.kind,fell,squads:r.rally?squads:0})
 if(!fell)for(const id of stood)feat(old,id,'defend')
 const members=[...Object.keys(a.roles),...holder?Object.keys(w.alliances[holder]?.roles??{}):[]]
 const mine={at:c.now,kind:city.kind as 'city'|'gate',name:city.name,fell:state.hp<=0,q:city.q,r:city.r}
 note(a,{...mine,side:'attack',foe:holder?w.alliances[holder]?.name??'':''});if(holder)note(w.alliances[holder],{...mine,side:'defend',foe:a.name})
 if(state.hp<=0){
  const big=grand(w,c.now)?2:1,hours=city.kind==='gate'?A.protect.gateHours:A.protect.cityHours
  if(old){
   syncMembers(c,old);tally(w,old,c.now)
   old.cities=old.cities.filter(id=>id!==city.id)
   score(c,c.player(r.by),old.id,cfg.war.score.city)
   for(const g of posts())retire(c,g)
   for(const id of Object.keys(old.roles))c.alert(c.player(id),'{0}被{1}夺取',city.name,a.name)
   warNote(c,old,`${city.name}被${a.name}夺取。`,city)
   log(c,old,'event',{kind:'lost',id:city.id,foe:a.name})
   c.push('alliance.update',old,Object.keys(old.roles))
  }
  refund(c,state)
  survey(c)
  // 首次占领积分：每盟每据点每季一次；窗口内已在两盟间易手过的，这回不给，留待日后
  const flip=A.season.fair.flipHours,calm=!flip||!state.turned||c.now>=state.turned+ms(w,flip*3600),back=state.held.includes(a.id)
  syncMembers(c,a);tally(w,a,c.now);a.cities.push(city.id);if(calm&&!state.taken.includes(a.id)){state.taken.push(a.id);gain(a,'first',city.tier**2*A.season.points.first*big)}
  if(!back)state.held.push(a.id)
  if(old)state.turned=c.now
  deed(c,a,'capture');log(c,a,'event',{kind:back?'retake':'capture',id:city.id,foe:old?.name})
  Object.assign(state,{hp:city.hp,at:c.now,broken:0,brokenAt:0,allianceId:a.id,project:null,since:c.now,idle:false,safe:hours?c.now+ms(w,hours*3600):0})
  c.push('land',{})
  for(const m of group){
   const p=c.player(m.playerId)
   if(engagedIds.has(p.id)){record(p,'capture');p.merit+=city.tier*15;credit(c,a,p.id,A.contribution.capture,'capture',{id:city.id});feat(a,p.id,'capture')}
   else c.mail(p,'城池已攻下',`${city.name}已被前面的队伍攻下，你的队伍未参战，未获得个人攻城奖励。`)
  }
  for(const id of Object.keys(a.roles)){const p=c.player(id);for(const x of p.muster.filter(x=>p.aims[x]===city.id)){p.muster=p.muster.filter(y=>y!==x);delete p.aims[x]}}
  c.chronicle(holder?`${a.name}从${w.alliances[holder]?.name??'旧主'}手中夺取了${city.name}。`:`${a.name}攻占了${city.name}。`)
  warNote(c,a,`本盟攻占了${city.name}。`,city)
  c.push('alliance.update',a,Object.keys(a.roles))
 }
 c.push('map.update',{...r.target,...state,holder:w.alliances[state.allianceId??'']?.name??null,cityId:city.id},[...new Set([...Object.keys(w.roster),...members])])
}

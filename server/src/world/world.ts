import {decoration} from '../alliance/cosmetics.ts'
import {openTier,trendTick} from '../alliance/trend.ts'
import {allied,hunger,pactOf,warTick} from '../alliance/war.ts'
import {need,pay,record} from '../city/economy.ts'
import {type Amounts,type Data,cfg,check,integer,object,own,resources,str,sum,values} from '../core/config.ts'
import type {Context} from '../core/context.ts'
import {type Point,disc,distance,index,key,point,unkey} from '../core/hex.ts'
import type {Player} from '../core/model.ts'
import {coordinate} from '../social/social.ts'
import {estate,expose,guarded,holdNow,holdOut,holdTick,provoke,shielded,townNow,vassal,wallMax,wallNow} from './estate.ts'
import {checkRaid,gatherBlock,gathering,nodeView,refreshSites,searchSites} from './nodes.ts'
import {arrival,scene} from './combat.ts'
import {HOSTILE,TIRING,against,canPost,canStorm,holderOf,makeMarch,pace,publicMarch,roomFor,retire,returnHome,setOff,ours,spawn,standDown,tile,toll} from './march.ts'
import {assault,book,cancelRally,rally,resolveRally,targetCity} from './rally.ts'
import {lands} from '../alliance/land.ts'
import {bossTick,bossesNear} from './boss.ts'
import {huntTick,huntsNear} from './hunt.ts'
import {aidCap,townTick} from '../alliance/town.ts'
import {upkeepTick} from '../alliance/upkeep.ts'
import {studyTick} from '../alliance/alliance.ts'
import {leagueTick} from '../alliance/league.ts'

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
    if(r.kind!=='hunt'&&r.marchIds.length<cfg.alliance.rally.min&&c.now>=r.depart||!r.marchIds.length)cancelRally(c,r)
   }
  }else if(m.hush)standDown(c,m)
  else retire(c,m)
  return {march:w.marches[m.id]?publicMarch(m):{...publicMarch(m),status:'done',end:c.now},player:p}
 }
 if(type==='map.powers'){
  const homes:Record<string,number[]>={}
  for(const [k,id] of Object.entries(w.homes))(homes[w.roster[id]?.allianceId??'']??=[]).push(index(unkey(k)))
  return {homes,land:lands(w),alliances:values(w.alliances).map(a=>({id:a.id,name:a.name,tag:a.tag,badge:a.badge,friend:a.id===p.allianceId||!!pactOf(w,a.id,p.allianceId)})),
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
    tiles.push({...at,home:id,ownerName:info.name,keep:info.keep??old!.buildings.keep,skin:info.skin??old?.skin??'',...decoration(info,c.now),
     shield:shield>c.now?shield:0,alliance:w.alliances[info.allianceId??'']?.name??null,power:c.might(id),friend:friend(id)})
   }else if(w.holds[x]||w.builds[x])tiles.push(at)
   if(w.nodes[x])nodes.push(nodeView(w,at,c.now,p,working.get(x)??null))
   if(w.camps[x])camps.push({...at,...w.camps[x]})
  }
  const land=lands(w,{...pt,radius})
  return {tiles,nodes,camps,land,clans:Object.fromEntries(Object.keys(land).map(id=>[id,{name:w.alliances[id].name,tag:w.alliances[id].tag,badge:w.alliances[id].badge,mine:id===p.allianceId}])),
   cities:cfg.map.cities.filter(near).map(t=>({id:t.id,cityId:t.id,q:t.q,r:t.r,region:tile(t).region,...w.cities[t.id],...townNow(w,t.id,c.now),holder:w.alliances[w.cities[t.id].allianceId??'']?.name??null})),
   builds:values(w.builds).filter(near).map(b=>({...b,allianceName:w.alliances[b.allianceId].name,foe:b.allianceId!==p.allianceId})),
   holds:values(w.holds).filter(near).map(h=>({...holdOut(w,h),hp:holdNow(w,h,c.now),friend:friend(h.playerId)})),
   marches:values(w.marches).filter(m=>(!m.hush||friend(m.playerId))&&(near(m.to)||near(m.from)||m.playerId===p.id||w.homes[key(m.to)]===p.id)).map(publicMarch),
   bosses:bossesNear(w,c.now,near),hunts:huntsNear(w,near)}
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
 check([...TIRING,'garrison','scout','gather','aid'].includes(action)&&action!=='hunt','行军目标无效')
 const collecting=action==='gather'?gathering(w,pt):undefined
 if(action==='gather'){
  check(w.nodes[k],'资源点已消失')
  const blocked=gatherBlock(c,p,collecting);check(!blocked,blocked)
 }
 if(action==='scout'){
  const id=holderOf(w,k),o=id&&!allied(w,p,id)?c.player(id):null
  check(!o||!shielded(o,c.now)||!guarded(w,p,o,!!w.homes[k],c.now),'对方处于免战状态')
 }
 if(action==='garrison'){
  check(!ours(w,p,pt)?.idle,'此城欠缴维护，暂不能驻守')
  check(roomFor(w,{id:'',size:sum(own(p.teams,str(d.teamId)).troops)},pt),'该城驻军已满')
  check(canPost(w,p,pt),'只能驻守己方或盟友的城池与城寨')
 }
 if(action==='raid'){
  check(w.camps[k],'野怪已消失');checkRaid(p,w.camps[k].level)
  check(p.stamina>=cfg.war.campStamina,'体力不足');p.stamina-=cfg.war.campStamina
 }
 if(action==='raze'){
  need(p,8)
  const b=w.builds[k]
  check(b&&b.allianceId!==p.allianceId&&!pactOf(w,p.allianceId,b.allianceId),'此处没有敌方工事')
  check(b.kind!=='farm'||cfg.alliance.farm.raid,'农田攻防规则待定，暂不可攻击')
  check(vassal(p,c.now)?.allianceId!==b.allianceId,'臣服期内不可攻击宗主')
 }
 if(action==='relieve')check(allied(w,p,w.homes[k])&&w.homes[k]!==p.id&&vassal(c.player(w.homes[k]),c.now),'此城未处于臣服状态')
 if(action==='siege'){
  const id=tile(pt).cityId
  if(id){check(assault(id)==='instant','请选择敌方主城，中立城池需集结攻占');targetCity(c,p,pt)}else canStorm(c,p,pt)
 }
 let goods:Amounts|undefined
 if(action==='aid'){
  const id=w.homes[k];check(id&&id!==p.id&&p.allianceId&&w.roster[id]?.allianceId===p.allianceId,'只能援助本盟成员的主城')
  object(d.goods);goods=Object.fromEntries(Object.entries(d.goods).map(([x,n])=>{check(resources.includes(x));return [x,integer(n,1)]}))
  const total=sum(values(goods)),limit=cfg.alliance.aid.dailyLimit
  check(total>0&&total<=aidCap(p),`单次最多援助${aidCap(p)}`)
  check(!limit||(p.daily.aided??0)+total<=limit,'今日援助数量已达上限')
 }
 const march=makeMarch(c,p,d,pt,action,d.arrive===undefined||d.arrive===null?undefined:integer(d.arrive,0,1e15))
 if(goods){
  check(key(march.from)===key(p.home),'援助物资须由主城发出')
  pay(p,goods);march.goods=goods;march.mateId=w.homes[k];p.daily.aided=(p.daily.aided??0)+sum(values(goods))
 }
 if(HOSTILE.includes(action)||collecting)provoke(c,p)
 else if(action==='scout'&&shielded(p,c.now)&&against(w,p,pt))expose(c,p)
 if(d.stay===true)march.stay=true;else delete march.stay
 if(march.hush)c.push('march.update',publicMarch(march),[p.id])
 else setOff(c,march)
 return {march:publicMarch(march),player:p}
}

export function arrivals(c:Context,through=c.now){
 bossTick(c,through);huntTick(c,through)
 upkeepTick(c);warTick(c);holdTick(c);townTick(c);studyTick(c);leagueTick(c)
 for(const r of values(c.w.rallies))if(r.depart<=c.now&&r.end<=c.now)resolveRally(c,r)
 const due=values(c.w.marches).filter(m=>!m.rallyId&&m.status!=='stationed'&&m.status!=='waiting'&&(m.hush?m.start:m.end)<=c.now)
 due.sort((a,b)=>Number(b.status==='working')-Number(a.status==='working'))
 for(const m of due)if(c.w.marches[m.id]&&(m.hush?m.start:m.end)<=c.now)arrival(c,m)
 upkeepTick(c);refreshSites(c,through);trendTick(c)
}

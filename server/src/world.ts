import {randomInt} from 'node:crypto'
import {cfg,byId,check,integer,object,own,str,sum,values,type Data} from './config.ts'
import {key,index,point,distance,neighbors,type Point} from './hex.ts'
import {uid,ms,type March,type Rally,type Player,type Realm,type Team} from './model.ts'
import {army,battle,casualties,type Army} from './battle.ts'
import {busy,ready} from './heroes.ts'
import {guild,coordinate,rank,syncMembers} from './social.ts'
import {bonus,earn,effect,need,record} from './economy.ts'
import {allied,beacons,drag,fulfil,grand,honor,hunger,kindOf,near,pactOf,razed,score,starved,tally,warOf,warTick} from './war.ts'
import type {Context} from './context.ts'

const tile=(pt:Point)=>cfg.map.tiles[index(pt)]
function passable(pt:Point){return tile(pt).terrain!=='mountain'}
// 沿途各格，不含起点；无路可通时为 null
export function route(a:Point,b:Point){
 const from=new Int32Array(10000).fill(-1),queue=[a],start=index(a),end=index(b)
 from[start]=start
 for(let i=0;i<queue.length&&from[end]<0;i++){
  const here=index(queue[i])
  for(const next of neighbors(queue[i])){
   const n=index(next)
   if(from[n]<0&&passable(next)){from[n]=here;queue.push(next)}
  }
 }
 if(from[end]<0)return null
 const path:Point[]=[]
 for(let i=end;i!==start;i=from[i])path.unshift(point(i))
 return path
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
 const w=c.w,start=randomInt(10000),order=provinces(w)
 const empty=(n:Point)=>!w.homes[key(n)]&&!w.owners[key(n)]&&!tile(n).cityId
 // 先求不挤且三步之内有二级地；实在没有，退而求一块能落脚、旁边有一级地的平原
 for(const strict of [true,false])for(const region of order)for(let i=0;i<10000;i++){
  const t=cfg.map.tiles[(start+i)%10000],pos={q:t.q,r:t.r}
  if(t.region!==region||t.terrain!=='plain'||!empty(pos))continue
  const x=index(pos)%100,edge=strict?6:2
  if(x<edge||x>99-edge||pos.r<edge||pos.r>99-edge)continue
  if(!neighbors(pos).some(n=>empty(n)&&tile(n).level===1))continue
  if(strict&&(neighbors(pos).some(n=>w.homes[key(n)])||!cfg.map.tiles.some(n=>n.level===2&&distance(n,pos)<=3)))continue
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
export function returnHome(c:Context,m:March){
 const p=c.player(m.playerId),start=c.now,from=m.to
 // 要塞若已失守，便直接回主城
 const to=m.base&&c.w.builds[key(m.base)]?.allianceId===p.allianceId?m.base:p.home!
 const travel=pace(c.w,p,route(from,to)??[])
 const duration=m.status==='outbound'?Math.min(start-m.start,ms(c.w,travel)):ms(c.w,travel)
 Object.assign(m,{from,to,start,end:start+Math.max(1,duration),status:'returning'})
 delete m.rallyId
 notify(c,m)
}
function canTake(w:Realm,p:Player,pt:Point){
 return tile(pt).level>0&&!w.homes[key(pt)]&&!w.owners[key(pt)]&&adjacent(w,p,pt)&&p.lands.length<effect(p,'keep').landCap
}
// 争夺他人领地：须接壤、领地未满，且对方与该地都不在保护中
function canContest(c:Context,p:Player,pt:Point){
 const w=c.w,id=w.owners[key(pt)]
 return !!id&&!w.homes[key(pt)]&&!w.builds[key(pt)]&&!allied(w,p,id)&&adjacent(w,p,pt)&&p.lands.length<effect(p,'keep').landCap&&
  c.now>=c.player(id).protectedUntil&&c.now>=(w.truce[key(pt)]??0)
}
function makeMarch(c:Context,p:Player,team:Team,pt:Point,action:string,base?:Point){
 const w=c.w
 if(base){
  const b=w.builds[key(base)]
  check(b&&b.kind==='fort'&&!b.end&&b.allianceId===p.allianceId,'只能从本盟已建成的要塞出兵')
 }
 const from=base??p.home!,path=route(from,pt)
 check(path?.length,'没有可通行的路线')
 const m:March={id:uid(),playerId:p.id,teamId:team.teamId,action,from,to:pt,start:c.now,end:c.now+ms(w,pace(w,p,path)),status:'outbound',...(base?{base}:{})}
 w.marches[m.id]=m
 return m
}
// 可选的出兵之地
function camp(d:Data){
 if(d.from===undefined||d.from===null)return undefined
 object(d.from)
 return coordinate(d.from)
}
function targetCity(w:Realm,p:Player,pt:Point){
 const city=byId(cfg.map.cities,tile(pt).cityId)
 need(p,city.tier===1?8:9)
 check(w.cities[city.id].allianceId!==p.allianceId,'已为本盟城池')
 const holder=w.cities[city.id].allianceId
 check(!holder||!w.pacts.some(x=>x.state!=='offer'&&[x.a,x.b].includes(holder)&&[x.a,x.b].includes(p.allianceId!)),'此城属于友盟')
 check(city.tier===1||w.phase>=city.tier-1,'当前赛季阶段尚未开放此城')
 return city
}
function rally(c:Context,p:Player,type:string,d:Data){
 const w=c.w,a=guild(w,p),team=ready(p,w,d.teamId)
 let r:Rally
 if(type==='rally.create'){
  check(rank(a,p.id)<=2,'请由官员以上发起集结')
  const target=coordinate(d)
  check(!values(w.rallies).some(r=>r.allianceId===a.id&&key(r.target)===key(target)),'已有集结前往此处')
  const engine=byId(cfg.war.engines,d.engine??'none')
  targetCity(w,p,target)
  check(a.funds>=engine.cost,'同盟资金不足以置办器械')
  a.funds-=engine.cost
  const depart=c.now+ms(w,cfg.map.rallySeconds)
  r={id:uid(),leader:p.id,allianceId:a.id,target,depart,end:depart,marchIds:[],engine:engine.id}
  w.rallies[r.id]=r
 }else{
  r=own(w.rallies,str(d.rallyId))
  check(r.allianceId===a.id&&c.now<r.depart&&r.marchIds.length<cfg.war.rallyCap&&!r.marchIds.some(id=>w.marches[id].playerId===p.id),'无法加入此集结')
 }
 targetCity(w,p,r.target)
 const m=makeMarch(c,p,team,r.target,'siege',camp(d))
 m.rallyId=r.id;m.status='waiting';m.end=r.depart
 r.marchIds.push(m.id)
 notify(c,m);c.push('alliance.update',{alliance:a,rally:r},Object.keys(a.roles))
 return {rally:r}
}
function cancelRally(c:Context,r:Rally){
 for(const id of r.marchIds){
  const m=c.w.marches[id]
  if(m.status==='waiting')remove(c,m)
  else returnHome(c,m)
 }
 delete c.w.rallies[r.id]
}
export function world(c:Context,p:Player,type:string,d:Data){
 const w=c.w
 need(p,6)
 check(p.quests.length>=cfg.quests.filter(q=>q.chapter<=4).length,'请完成第四章指引')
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
    if(m.status==='waiting')remove(c,m)
    else returnHome(c,m)
    if(r.marchIds.length<2&&c.now>=r.depart)cancelRally(c,r)
   }
  }else returnHome(c,m)
  return {march:w.marches[m.id]??{...m,status:'done',end:c.now}}
 }
 const pt=coordinate(d),k=key(pt)
 if(type==='map.view'){
  const radius=integer(d.radius,0,14),near=(x:Point)=>distance(x,pt)<=radius
  return {tiles:cfg.map.tiles.filter(near).map(t=>({...t,owner:w.owners[key(t)]??null,ownerName:w.roster[w.owners[key(t)]??w.homes[key(t)]]?.name??null,truce:w.truce[key(t)]??0,home:w.homes[key(t)]??null,friend:allied(w,p,w.owners[key(t)]??w.homes[key(t)])})),
   cities:cfg.map.cities.filter(near).map(t=>({...t,...w.cities[t.id]})),
   builds:values(w.builds).filter(near).map(b=>({...b,allianceName:w.alliances[b.allianceId].name,foe:b.allianceId!==p.allianceId})),
   camps:Object.entries(w.camps).map(([k,x])=>{const [q,r]=k.split(',').map(Number);return {q,r,...x}}).filter(near),
   marches:values(w.marches).filter(m=>near(m.to)||near(m.from)||m.playerId===p.id||w.owners[key(m.to)]===p.id||w.homes[key(m.to)]===p.id)}
 }
 if(type==='march.plan'){
  // 出征前估算：路程用时与断粮减损
  const path=route(camp(d)??p.home,pt)
  return {seconds:path?.length?pace(w,p,path):null,hunger:hunger(w,p,pt)}
 }
 if(type==='map.abandon'){
  check(!w.builds[k],'此地建有同盟工事，不能放弃')
  check(w.owners[k]===p.id&&!values(w.marches).some(m=>key(m.to)===k&&m.status==='stationed'),'领地不属于你或仍有驻军')
  p.lands=p.lands.filter(x=>key(x)!==k);delete w.owners[k];delete w.truce[k]
  c.local('map.update',{...pt,owner:null},[pt],[p.id])
  return {player:p}
 }
 const action=str(d.action),team=ready(p,w,d.teamId)
 check(passable(pt)&&['occupy','contest','garrison','sweep','siege','scout','raid','raze'].includes(action),'行军目标无效')
 if(action==='occupy')check(canTake(w,p,pt),'须连接己方或盟友领地，且目标空闲、领地未满')
 if(action==='contest'){
  need(p,8)
  const id=w.owners[k]
  check(id&&!allied(w,p,id),'此地并非敌方领地')
  check(!w.builds[k],'须先拔除此地的工事')
  check(c.now>=c.player(id).protectedUntil,'对方尚在保护期')
  check(c.now>=(w.truce[k]??0),'此地刚经战事，正在安民')
  check(canContest(c,p,pt),'须连接己方或盟友领地，且领地未满')
  p.protectedUntil=Math.min(p.protectedUntil,c.now)
 }
 if(action==='garrison')check(allied(w,p,w.owners[k]??w.homes[k])||!!p.allianceId&&w.cities[tile(pt).cityId??'']?.allianceId===p.allianceId,'仅可驻守己方或盟友领地')
 if(action==='raid'){check(w.camps[k],'此处据点已散');check(p.stamina>=cfg.war.campStamina,'体力不足');p.stamina-=cfg.war.campStamina}
 if(action==='raze'){
  need(p,8)
  const b=w.builds[k]
  check(b&&b.allianceId!==p.allianceId&&!pactOf(w,p.allianceId,b.allianceId),'此处没有敌方工事')
  p.protectedUntil=Math.min(p.protectedUntil,c.now)
 }
 if(action==='sweep')check(w.owners[k]===p.id,'只能扫荡自己的资源地')
 if(action==='siege'){
  need(p,9)
  check(w.homes[k]&&!allied(w,p,w.homes[k]),'请选择敌方主城，中立城池需集结攻占')
  const target=c.player(w.homes[k])
  check(c.now>=target.protectedUntil,'对方尚在保护期')
  p.protectedUntil=Math.min(p.protectedUntil,c.now)
 }
 const march=makeMarch(c,p,team,pt,action,camp(d))
 notify(c,march);beacons(c,march)
 return {march}
}

type Terms={defender?:Player,wall?:number,own?:Record<string,number>,foe?:Record<string,number>,at?:Point,prize?:number}
function fight(c:Context,p:Player,team:Team,enemy:Army,title:string,{defender,wall=0,own={},foe={},at,prize=cfg.war.score.win}:Terms={}){
 const w=c.w,merge=(...list:Record<string,number>[])=>{const o:Record<string,number>={};for(const x of list)for(const [k,v] of Object.entries(x))o[k]=(o[k]??0)+v;return o}
 const mine=at?starved(hunger(w,p,at)):{},theirs=at&&defender?starved(hunger(w,defender,at)):{}
 const b=battle([army(team,w,p,0,merge(own,mine)),army(enemy,w,defender,wall,merge(foe,theirs))])
 casualties(p,team,b);c.report(p,title,b)
 const won=b.result==='win',killed=(s:number)=>sum(b.losses.slice(s*3,s*3+3).map(l=>l.lost))
 record(p,'kills',killed(1))
 if(defender){
  casualties(defender,enemy as Team,b,1);c.report(defender,title,b,1)
  record(defender,'kills',killed(0))
  const war=!!warOf(w,p.allianceId,defender.allianceId,c.now)
  if(war){
   score(c,p,defender.allianceId,killed(1)/100+(won?prize:0));score(c,defender,p.allianceId,killed(0)/100+(b.result==='loss'?prize:0))
   if(won)p.merit+=10
  }
  if(b.result==='loss')record(defender,'defend')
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
 const guards=values(w.marches).filter(g=>g.status==='stationed'&&distance(g.to,pt)<=1&&allied(w,owner,g.playerId)&&(key(g.to)===k||allied(w,owner,w.owners[key(g.to)])))
  .sort((a,b)=>distance(a.to,pt)-distance(b.to,pt))
 for(const g of guards){
  const defender=c.player(g.playerId),line=defender.teams[g.teamId]
  if(!sum(line.troops)){returnHome(c,g);continue}
  const win=fight(c,p,team,line,'领地争夺战',{defender,wall:cfg.map.garrisonBonus,at:pt})
  if(!sum(line.troops)||win)returnHome(c,g)
  if(!win){
   defender.merit+=10
   if(owner.id!==defender.id)c.mail(owner,'盟友守土有功',`${defender.name}在${place}击退了${p.name}。`)
   return
  }
 }
 if(!fight(c,p,team,cfg.map.guards[level-1].enemy,'领地争夺战',{at:pt})){
  record(owner,'defend')
  c.mail(owner,'领地击退来敌',`${p.name}进犯${place}，被当地乡勇击退。`)
  return
 }
 owner.lands=owner.lands.filter(x=>key(x)!==k)
 const war=score(c,p,owner.allianceId,level*cfg.war.score.tile)
 w.owners[k]=p.id;w.truce[k]=c.now+ms(w,cfg.map.truceSeconds/(war?2:1))
 p.lands.push(pt);p.merit+=level*2;record(p,'occupy');record(p,'seize')
 c.mail(owner,'领地失守',`${level}级领地${place}被${p.name}夺取。安民期过后可以夺回，派队驻守能护住本地与相邻领地。`)
 c.local('map.update',{...pt,owner:p.id,ownerName:p.name,truce:w.truce[k]},[pt],[owner.id,p.id])
}
function siege(c:Context,p:Player,m:March,team:Team){
 const w=c.w,k=key(m.to),id=w.homes[k]
 if(!id||allied(w,p,id))return
 const target=c.player(id)
 if(target.protectedUntil>c.now)return
 for(const g of values(w.marches)){
  if(g.status!=='stationed'||key(g.to)!==k||!allied(w,target,g.playerId))continue
  const defender=c.player(g.playerId)
  const win=fight(c,p,team,defender.teams[g.teamId],'城外遭遇战',{defender,at:m.to})
  returnHome(c,g)
  if(!win)return
 }
 const wall=effect(target,'wall').defense
 const guard=values(target.teams).find(t=>sum(t.troops)>0&&!busy(target,w,t.teamId))
 if(!fight(c,p,team,guard??cfg.map.guards[Math.min(7,Math.floor(target.buildings.wall/3))].enemy,'城门攻防',{defender:guard?target:undefined,wall,at:m.to}))return
 score(c,p,target.allianceId,cfg.war.score.raze)
 const old=target.home!
 if(!spawn(c,target))return
 delete w.homes[key(old)]
 const loot=Object.fromEntries(Object.entries(target.resources).map(([id,n])=>[id,Math.floor(n*.1)]))
 for(const [id,n] of Object.entries(loot))target.resources[id]-=n
 earn(p,w,loot)
 target.protectedUntil=c.now+ms(w,3600)
 c.mail(target,'城防失守','守军已护送百姓迁往新址，损失了一成库存。')
 c.local('map.update',{...old,home:null},[old],[target.id])
}
// 拔寨：先破守军，再毁工事
function raze(c:Context,p:Player,m:March,team:Team){
 const w=c.w,b=w.builds[key(m.to)]
 if(!b||b.allianceId===p.allianceId||pactOf(w,p.allianceId,b.allianceId))return
 const guards=values(w.marches).filter(g=>g.status==='stationed'&&distance(g.to,m.to)<=1&&w.roster[g.playerId]?.allianceId===b.allianceId).sort((x,y)=>distance(x.to,m.to)-distance(y.to,m.to))
 for(const g of guards){
  const defender=c.player(g.playerId),line=defender.teams[g.teamId]
  if(!sum(line.troops)){returnHome(c,g);continue}
  const win=fight(c,p,team,line,'拔寨之战',{defender,wall:cfg.map.garrisonBonus,at:m.to})
  if(win||!sum(line.troops))returnHome(c,g)
  if(!win)return
 }
 b.hp-=Math.round(sum(team.troops)*power(c,p,team,m.to))
 if(b.hp>0){c.local('map.update',{q:b.q,r:b.r,build:b},[b],Object.keys(w.alliances[b.allianceId].roles));return}
 score(c,p,b.allianceId,cfg.war.score.raze);honor(p,cfg.war.honor.rally);p.merit+=20;record(p,'raze')
 for(const id of Object.keys(w.alliances[b.allianceId].roles))c.mail(c.player(id),'工事被毁',`${titleOf(w,p)}拔除了我盟的${kindOf(b).name}（${b.q}，${b.r}）。`)
 razed(c,b,p)
}
// 攻城值倍率：科技、装备词条、器械与附近的器械营
function power(c:Context,p:Player,team:Team,pt:Point,engine:Record<string,number>={}){
 const gear=sum(army(team,c.w,p).map(u=>u.mods.siege??0))/3
 return (1+(bonus(p,c.w,'siege')+gear+(engine.siege??0)+(near(c.w,p.allianceId,'works',pt)?40:0))/100)*(grand(c.w,c.now)?2:1)
}
function raid(c:Context,p:Player,m:March,team:Team){
 const w=c.w,k=key(m.to),site=w.camps[k]
 if(!site)return
 const kind=byId(cfg.war.camps,site.kind)
 if(!fight(c,p,team,cfg.map.guards[site.level-1].enemy,kind.name))return
 delete w.camps[k];record(p,'camp');honor(p,4)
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
  const t=cfg.map.tiles[randomInt(cfg.map.tiles.length)],k=key(t)
  if(!t.level||t.cityId||w.owners[k]||w.homes[k]||w.camps[k])continue
  w.camps[k]={kind:W.camps[randomInt(W.camps.length)].id,level:t.level};n++
 }
 w.campsAt=c.now+ms(w,W.campHours*3600)
 c.push('camps',{})
}
function arrival(c:Context,m:March){
 const p=c.player(m.playerId),w=c.w,team=p.teams[m.teamId],pt=m.to,k=key(pt),t=tile(pt)
 if(m.status==='returning'){remove(c,m);return}
 fulfil(c,p,m)
 switch(m.action){
 case 'scout':{
  const id=w.homes[k]??w.owners[k]
  const info=id?`守方为${w.roster[id].name}，驻军${values(w.marches).filter(g=>g.status==='stationed'&&key(g.to)===k).length}队。`:
   t.cityId?`${byId(cfg.map.cities,t.cityId).name}，城防尚余${w.cities[t.cityId].hp}。`:`资源地等级为${t.level}。`
  c.mail(p,'斥候回报',`（${pt.q}，${pt.r}）${info}`);record(p,'scout');break
 }
 case 'garrison':
  if(allied(w,p,w.owners[k]??w.homes[k])||p.allianceId&&w.cities[t.cityId??'']?.allianceId===p.allianceId){
   m.status='stationed';record(p,'garrison');notify(c,m);return
  }
  break
 case 'occupy':case 'sweep':{
  const occupy=m.action==='occupy'
  if(occupy?!canTake(w,p,pt):w.owners[k]!==p.id)break
  const guard=cfg.map.guards[t.level-1]
  if(fight(c,p,team,guard.enemy,occupy?'拓土之战':'肃清游骑',{at:pt})){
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
 returnHome(c,m)
}
function resolveRally(c:Context,r:Rally){
 const w=c.w,group=r.marchIds.map(id=>w.marches[id])
 if(group.length<2){cancelRally(c,r);return}
 if(group[0].status==='waiting'){
  // 全军以最慢的一路为准，同时抵达
  r.end=c.now+Math.max(...group.map(m=>ms(w,pace(w,c.player(m.playerId),route(m.from,m.to)??[]))))
  for(const m of group){
   m.status='outbound';m.start=c.now;m.end=r.end;record(c.player(m.playerId),'rally');notify(c,m)
  }
  beacons(c,group[0])
  return
 }
 const city=byId(cfg.map.cities,tile(r.target).cityId)
 const state=w.cities[city.id],a=w.alliances[r.allianceId],engine=byId(cfg.war.engines,r.engine??'none').mods
 if(state.allianceId!==a.id){
  const holder=state.allianceId
  const guards=()=>values(w.marches).filter(g=>g.status==='stationed'&&key(g.to)===key(r.target)&&w.roster[g.playerId]?.allianceId===holder)
  for(const m of group){
   const p=c.player(m.playerId),team=p.teams[m.teamId],terms={own:engine,foe:(engine.crack?{guard:-engine.crack}:{}) as Record<string,number>,at:r.target}
   fulfil(c,p,m);honor(p,cfg.war.honor.rally)
   // 守城诸军轮番迎战，尽退之后城防才会受损
   let standing=true
   for(const g of guards()){
    const defender=c.player(g.playerId),line=defender.teams[g.teamId]
    if(!sum(line.troops)){returnHome(c,g);continue}
    standing=fight(c,p,team,line,`${city.name}守城战`,{...terms,defender,wall:cfg.map.garrisonBonus})
    if(standing||!sum(line.troops))returnHome(c,g)
    if(!standing)break
   }
   if(standing&&fight(c,p,team,city.enemy,`${city.name}攻坚战`,terms))state.hp-=Math.round(sum(team.troops)*power(c,p,team,r.target,engine))
  }
  if(state.hp<=0){
   const big=grand(w,c.now)?2:1
   if(holder){
    const old=w.alliances[holder];syncMembers(c,old);tally(w,old,c.now)
    old.cities=old.cities.filter(id=>id!==city.id)
    score(c,c.player(r.leader),old.id,cfg.war.score.city)
    c.push('alliance.update',old,Object.keys(old.roles))
   }
   syncMembers(c,a);tally(w,a,c.now);a.cities.push(city.id);a.points+=city.tier**2*20*big;state.hp=city.hp;state.allianceId=a.id
   for(const m of group){const p=c.player(m.playerId);record(p,'capture');honor(p,cfg.war.honor.capture);p.merit+=city.tier*15}
   c.chronicle(holder?`${a.name}从${w.alliances[holder].name}手中夺取了${city.name}。`:`${a.name}攻占了${city.name}。`)
   c.push('alliance.update',a,Object.keys(a.roles))
  }
  c.push('map.update',{...r.target,...state,cityId:city.id})
 }
 for(const m of group)returnHome(c,m)
 delete w.rallies[r.id]
}
export function arrivals(c:Context){
 warTick(c)
 if(c.w.campsAt<=c.now)pitch(c)
 for(const r of values(c.w.rallies))if(r.depart<=c.now&&r.end<=c.now)resolveRally(c,r)
 for(const m of values(c.w.marches))if(!m.rallyId&&m.status!=='stationed'&&m.end<=c.now)arrival(c,m)
}

import {randomInt} from 'node:crypto'
import {cfg,byId,check,Failure,integer,object,own,str,sum,values,type Data} from './config.ts'
import {N,guardOf,disc,key,index,point,distance,neighbors,unkey,type Point} from './hex.ts'
import {uid,ms,type March,type Rally,type Player,type Realm,type Team} from './model.ts'
import {braced,built,estate,expose,guarded,holdMax,holdNow,holdOut,holdTick,loyal,provoke,refusal,release,rookie,shielded,showHold,subdue,townNow,vassal,wallMax,wallNow} from './estate.ts'
import {openTier,tally as count,trendTick} from './trend.ts'
import {note} from './lab.ts'
import {army,battle,casualties,terrain,type Army,type Ground} from './battle.ts'
import {busy,ready,refill,tire,vigor} from './heroes.ts'
import {guild,coordinate,rank,syncMembers} from './social.ts'
import {banner,lead,swift} from './corps.ts'
import {bonus,earn,effect,landCap,need,record} from './economy.ts'
import {allied,beacons,fulfil,grand,honor,hunger,kindOf,near,pactOf,razed,score,snares,starved,tally,warOf,warTick} from './war.ts'
import type {Context} from './context.ts'
import {scout,scoutTier,type Defending,type ScoutReport} from './scout.ts'

const tile=(pt:Point)=>cfg.map.tiles[index(pt)]
const SIZE=N*N,beside=cfg.map.tiles.map(t=>neighbors(t).map(index)),open=cfg.map.tiles.map(t=>t.terrain!=='mountain')
const gates=cfg.map.cities.filter(c=>c.kind==='gate').map(c=>({id:c.id,at:index(c)}))
export function passable(pt:Point){return open[index(pt)]}
// 走进每格的用时，以十分之一步计：平地十，林与河更慢
const toil=cfg.map.tiles.map(t=>Math.round(10*(cfg.grounds.step[t.terrain]??1)))
// 用时最短的沿途各格，不含起点；无路可通时为 null。shut 为不肯放行的关隘，slow 为受拒马迟滞之格
export function route(a:Point,b:Point,shut?:Set<number>,slow?:Set<number>){
 const from=new Int32Array(SIZE).fill(-1),dist=new Int32Array(SIZE).fill(1e9),start=index(a),end=index(b),queue:number[][]=[[start]]
 from[start]=start;dist[start]=0
 // 用时皆为小整数，按时刻分桶即可，不必用堆
 for(let d=0;d<queue.length&&d<dist[end];d++)for(const here of queue[d]??[]){
  if(dist[here]!==d||here!==start&&shut?.has(here))continue
  for(const n of beside[here])if(open[n]){
   const at=d+toil[n]+(slow?.has(n)?cfg.war.slow*10:0)
   if(at<dist[n]){dist[n]=at;from[n]=here;(queue[at]??=[]).push(n)}
  }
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
function flare(c:Context,m:March,foe:ReturnType<typeof army>=[]){
 const w=c.w,k=key(m.to),id=m.id+m.end
 let x=c.clashes.get(id)
 if(!x){
  x={q:m.to.q,r:m.to.r,kind:tile(m.to).cityId?'city':w.homes[k]?'home':w.holds[k]||m.action==='raze'?'hold':m.action==='raid'?'camp':'land',
   marchId:m.id,playerId:m.playerId,win:false,fell:false,bouts:0,troops:m.troops??[],foe:foe.map(u=>u.troop)}
  if(foe.length){const {rank,branch}=lead(foe);x.foeRank=rank;if(branch)x.foeBranch=branch}
  c.clashes.set(id,x);c.local('clash',x,[m.to],[m.playerId])
 }
 return x
}
export const steps=(a:Point,b:Point)=>route(a,b)?.length??-1
const way=(w:Realm,p:Player,a:Point,b:Point,gated=true)=>route(a,b,gated?closed(w,p):undefined,snares(w,p))
// 行军用时（秒）：受地形、科技与拒马影响
function pace(w:Realm,p:Player,path:Point[],team?:Team){
 const slow=snares(w,p)
 return Math.max(1,sum(path.map(index).map(i=>toil[i]/10+(slow.has(i)?cfg.war.slow:0)))*cfg.map.secondsPerStep*100/(100+bonus(p,w,'march')+swift(p,team)))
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
  c.local('map.update',{...pos,home:p.id,ownerName:p.name,shield:p.protectedUntil},[pos],[p.id])
  return pos
 }
 return null
}
// 铺路的去向只有自己知道
const veil=({pave,...m}:March)=>m
function notify(c:Context,m:March){
 c.local('march.update',veil(m),[m.from,m.to],[m.playerId])
 if(m.pave)c.push('march.update',{...m},[m.playerId])
}
function remove(c:Context,m:March){
 delete c.w.marches[m.id]
 c.local('march.update',{...veil(m),status:'done',end:c.now},[m.from,m.to],[m.playerId])
}
// 可驻扎补员之处：主城、自家分城营寨、本盟要塞与城池
export function isBase(w:Realm,p:Player,pt:Point){
 const k=key(pt),b=w.builds[k],h=w.holds[k]
 return !!p.home&&key(p.home)===k||built(h)&&h.playerId===p.id||!!p.allianceId&&(!!b&&b.kind==='fort'&&!b.end&&b.allianceId===p.allianceId||w.cities[tile(pt).cityId??'']?.allianceId===p.allianceId)
}
const atHome=(p:Player,pt:Point)=>!!p.home&&key(p.home)===key(pt)
const guards=(m:March)=>m.status==='stationed'||m.status==='working'
const shed=(m:March)=>{for(const k of ['rallyId','hush','stay','times','pave','hurry'] as const)delete m[k]}
export function returnHome(c:Context,m:March){
 const p=c.player(m.playerId),start=c.now,from=m.to
 // 营地若已失守，便直接回主城
 const to=m.base&&isBase(c.w,p,m.base)?m.base:p.home!
 if(!atHome(p,to))m.base=to;else delete m.base
 const team=p.teams[m.teamId]
 const home=way(c.w,p,from,to,false)??[],travel=ms(c.w,pace(c.w,p,home,team))
 // 半途折返：已走多久便回多久；若是从野外动身，再加上从那里回营的路
 const back=m.status==='outbound'?way(c.w,p,m.from,to,false)??[]:[]
 const duration=m.status==='outbound'?Math.min(travel,Math.max(0,start-m.start)+(back.length?ms(c.w,pace(c.w,p,back,team)):0)):travel
 // 半途召回，图上便从半途折返
 const out=m.status==='outbound'&&start<m.end?[m.from,...way(c.w,p,m.from,m.to)??[]]:[],here=out[Math.round((out.length-1)*(start-m.start)/(m.end-m.start))]
 trace(m,team,here?[here,...way(c.w,p,here,to,false)??[]]:[from,...home])
 Object.assign(m,{from,to,start,end:start+Math.max(1,duration),status:'returning'})
 shed(m)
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
const vacant=(w:Realm,pt:Point)=>tile(pt).level>0&&!w.homes[key(pt)]&&!w.owners[key(pt)]
// 此地为何占不得；占得则无话
function barred(w:Realm,p:Player,pt:Point){
 return !vacant(w,pt)?'前路已归他人':!adjacent(w,p,pt)?'与己方领地断了相连':p.lands.length>=landCap(p,w)?'领地已满':undefined
}
// 争夺他人领地：须接壤、领地未满，且对方与该地都不在保护中
function canContest(c:Context,p:Player,pt:Point){
 const w=c.w,id=w.owners[key(pt)]
 return !!id&&!w.homes[key(pt)]&&!w.builds[key(pt)]&&!w.holds[key(pt)]&&!allied(w,p,id)&&adjacent(w,p,pt)&&p.lands.length<landCap(p,w)&&
  !guarded(w,p,c.player(id),false,c.now)&&c.now>=(w.truce[key(pt)]??0)
}
const HOSTILE=['contest','siege','raze']
const TIRING=['occupy','contest','sweep','siege','raid','raze','farm','drill','relieve']
const toll=(p:Player,now:number)=>rookie(p,now)?cfg.rules.vigor.rookie:cfg.rules.vigor.cost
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
 const path=way(w,p,from,pt)
 check(path&&(path.length||field&&['sweep','farm','drill'].includes(action)),'没有可通行的路线')
 if(TIRING.includes(action))tire(p,w,team,toll(p,c.now)*times,c.now)
 const travel=ms(w,path.length?pace(w,p,path,team):1)
 const start=arrive?arrive-travel:c.now
 check(start>=c.now,'行军来不及在此时抵达')
 check(start<=c.now+ms(w,cfg.war.maxDelayHours*3600),'定时出征至多提前十二小时')
 const m:March=field??{id:uid(),playerId:p.id,teamId:team.teamId,action,from,to:pt,start,end:start+travel,status:'outbound'}
 Object.assign(m,{action,...banner(p,team),from,to:pt,start,end:start+travel,status:'outbound'});trace(m,team,[from,...path])
 delete m.hurry
 if(times>1)m.times=times
 if(start>c.now)m.hush=true
 w.marches[m.id]=m
 return m
}
// ---- 铺路：一队逐格连占，每一格都与亲手去占同价同赏 ----
// 由目标倒推到己盟边上，守军越强越绕着走；至多 max 格，铺不到则为 null
export function pave(w:Realm,p:Player,to:Point){
 type Node={i:number,cost:number,next:Node|null}
 const P=cfg.war.pave,cost=(i:number)=>1+P.guard*cfg.map.tiles[i].level**2,seen=new Map<number,number>()
 let layer=new Map<number,Node>(),best:Node|null=null
 if(vacant(w,to))layer.set(index(to),{i:index(to),cost:cost(index(to)),next:null})
 for(let n=1;layer.size&&n<=P.max;n++){
  const after=new Map<number,Node>()
  for(const x of layer.values()){
   if(best&&x.cost>=best.cost||x.cost>=(seen.get(x.i)??Infinity))continue
   seen.set(x.i,x.cost)
   if(adjacent(w,p,point(x.i))){best=x;continue}
   for(const i of beside[x.i]){
    const sum=x.cost+cost(i)
    if(vacant(w,point(i))&&sum<(after.get(i)?.cost??Infinity))after.set(i,{i,cost:sum,next:x})
   }
  }
  layer=after
 }
 if(!best)return null
 const cells:Point[]=[]
 for(let x:Node|null=best;x;x=x.next)cells.push(point(x.i))
 return cells
}
// 占下一格之后，为何不能接着走
function halted(p:Player,w:Realm,team:Team,force:number,at:Point,now:number,{troops=team.troops,lands=p.lands.length,rest=(h:string)=>vigor(w,p.heroes[h],now)}:{troops?:number[],lands?:number,rest?:(h:string)=>number}={}){
 return sum(troops)<force*cfg.war.pave.least?'兵力不足':lands>=landCap(p,w)?'领地已满':hunger(w,p,at)?'粮道不继，不能久留':
  team.heroIds.some(h=>rest(h)<toll(p,now))?'武将体力不足':undefined
}
// 预演：用时、体力与各格拿下的把握，算法与实战同出一处
function rehearse(w:Realm,p:Player,team:Team,from:Point,cells:Point[],now:number){
 const P=cfg.war.pave,first=way(w,p,from,cells[0]),times=cells.map((x,i)=>i?pace(w,p,[x],team):first?.length?pace(w,p,first,team):0)
 const rest=Object.fromEntries(team.heroIds.map(h=>[h,p.heroes[h].rest??0])),force=sum(team.troops)
 let t=now,cost=0,stop:{at:number,text:string}|null=first?null:{at:0,text:'没有可通行的路线'}
 for(const i of cells.keys()){
  if(stop)break
  const have=(h:string)=>vigor(w,{rest:rest[h]},t)
  const text=halted(p,w,team,0,i?cells[i-1]:p.home!,t,{lands:p.lands.length+i,rest:have})
  if(text){stop={at:i,text};break}
  cost+=toll(p,t);for(const h in rest)rest[h]=Math.max(t,rest[h])+toll(p,t)*ms(w,cfg.rules.vigor.seconds)
  t+=ms(w,times[i])
 }
 const held=cells.map(()=>0);let left=0
 for(let n=0;n<P.trials;n++){
  const troops=[...team.troops];let i=0
  for(;i<(stop?.at??cells.length);i++){
   if(i&&sum(troops)<force*P.least)break
   const guard=guardOf(cfg.map.guards[tile(cells[i]).level-1],cells[i]),enemy={...guard,troops:[...guard.troops]}
   let won=false
   for(let bout=0;bout<BOUTS;bout++){
    const b=clash(w,p,{...team,troops},enemy,{at:cells[i]})
    won=b.result==='win'
    for(const k of [0,1,2]){troops[k]-=b.losses[k].lost;enemy.troops[k]-=b.losses[k+3].lost}
    if(b.result!=='draw'||!sum(troops)||!sum(enemy.troops))break
   }
   if(!won||!sum(troops))break
   held[i]++
  }
  left+=sum(troops)/force
 }
 return {odds:held.map(n=>n/P.trials),left:left/P.trials,cost,have:Math.min(...team.heroIds.map(h=>vigor(w,p.heroes[h],now))),seconds:sum(times),stop}
}
function lay(c:Context,p:Player,type:string,d:Data){
 const w=c.w,P=cfg.war.pave
 if(type==='pave.plan'){
  const cells=pave(w,p,coordinate(d))
  check(cells,`${P.max}格之内铺不到此处，或前路尽为山川、城池与他人领地`)
  const plan={cells:cells.map(x=>({...x,level:tile(x).level})),room:Math.max(0,landCap(p,w)-p.lands.length)}
  if(d.teamId===undefined)return plan
  const field=values(w.marches).find(m=>m.playerId===p.id&&m.teamId===d.teamId&&m.status==='stationed')
  return {...plan,...rehearse(w,p,own(p.teams,str(d.teamId)),field?field.to:p.home!,cells,c.now)}
 }
 check(Array.isArray(d.cells)&&d.cells.length>=2&&d.cells.length<=P.max,'铺路格数有误')
 const cells=d.cells.map(x=>{object(x);return coordinate(x)})
 check(new Set(cells.map(key)).size===cells.length&&cells.every((x,i)=>vacant(w,x)&&(!i||distance(x,cells[i-1])===1)),'前路有变，请重新铺路')
 const bar=barred(w,p,cells[0]);check(!bar,bar)
 const march=makeMarch(c,p,d,cells[0],'occupy')
 march.pave={cells,leg:0,won:0,force:sum(p.teams[march.teamId].troops)}
 if(d.stay===true)march.stay=true;else delete march.stay
 setOff(c,march)
 return {march,player:p}
}
// 拿下一格便向下一格；走不下去则止步，写明缘由
function onward(c:Context,p:Player,m:March,why?:string){
 const w=c.w,road=m.pave!,team=p.teams[m.teamId],{cells}=road,mine=(pt:Point)=>friendly(w,p,w.owners[key(pt)]??'')
 let next=road.leg+1
 // 盟友先占了的格子，借道即可
 while(!why&&next<cells.length&&mine(cells[next]))next++
 if(!why&&next<cells.length){
  why=halted(p,w,team,road.force,m.to,c.now)??barred(w,p,cells[next])
  if(!why)try{
   m.status='stationed';makeMarch(c,p,{teamId:m.teamId},cells[next],'occupy');road.leg=next;setOff(c,m);return
  }catch(e){if(!(e instanceof Failure))throw e;why=e.message}
 }
 delete m.pave
 const end=cells.at(-1)!
 if(why)c.mail(p,'铺路中止',`${m.teamId}队占得${road.won}地，未能铺到（${end.q}，${end.r}）。缘由：${why}。`)
 else c.mail(p,'铺路已成',`${m.teamId}队连占${road.won}地，已铺到（${end.q}，${end.r}）。`)
 conclude(c,m)
}
// 出发之时才为外人所见
function setOff(c:Context,m:March){
 delete m.hush;notify(c,m);beacons(c,m)
 if(!HOSTILE.includes(m.action))return
 const w=c.w,k=key(m.to),id=w.homes[k]??w.holds[k]?.playerId??w.owners[k],who=w.roster[m.playerId].name
 if(id&&id!==m.playerId)c.alert(c.player(id),'{0}的队伍正向你的{1}进发',who,w.homes[k]?'主城':'领地')
}
// 与人为敌的去处：他人的主城、领地与城寨，或已归别盟的城池；无主之城不在此列
const against=(w:Realm,p:Player,pt:Point)=>{
 const id=tile(pt).cityId,k=key(pt),o=w.homes[k]??w.holds[k]?.playerId??w.owners[k]
 return id?!!w.cities[id].allianceId&&w.cities[id].allianceId!==p.allianceId:!!o&&!allied(w,p,o)
}
// 这支队伍可是去寻衅的
export const foul=(w:Realm,p:Player,m:March)=>m.status!=='returning'&&(HOSTILE.includes(m.action)||m.action==='scout')&&against(w,p,m.to)
const holderOf=(w:Realm,k:string)=>w.homes[k]??w.holds[k]?.playerId
// 攻打主城、分城、营寨之前的关节
function canStorm(c:Context,p:Player,pt:Point){
 const w=c.w,k=key(pt),id=holderOf(w,k)
 need(p,8)
 check(id,'此处没有可攻的城寨')
 check(!allied(w,p,id),'不可攻打友方')
 check(!loyal(w,p,id,c.now),'臣服期内不可与宗主为敌')
 const target=c.player(id)
 check(!guarded(w,p,target,!!w.homes[k],c.now),refusal(target,c.now))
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
 if(!teamId||!way(w,mate,mate.home,r.target)?.length)return false
 enlist(c,mate,r,{teamId});c.mail(mate,'应召入列',`${teamId}队已应召集结，前往${targetName(w,r.target)}。`)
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
   check(city.tier<=openTier(w),'天下大势未到，此城尚未开放')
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
  check(a.funds>=engine.cost,'同盟资金不足以置办器械')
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
    r.marchIds=r.marchIds.filter(id=>id!==m.id);(r.passed??=[]).push(p.id)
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
 if(type==='troop.muster')return book(c,p,d)
 if(type.startsWith('pave.'))return lay(c,p,type,d)
 if(/^(hold|vassal|city)\.|^map\.(move|wander)/.test(type))return estate(c,p,type,d,type.startsWith('hold.')||type==='map.move'?coordinate(d):null,spawn)
 const pt=coordinate(d),k=key(pt)
 if(type==='map.view'){
  const radius=integer(d.radius,0,18),near=(x:Point)=>distance(x,pt)<=radius
  const friend=(id:string|undefined)=>allied(w,p,id)
  return {tiles:disc(pt,radius).map(i=>{const t=cfg.map.tiles[i],x=key(t),id=w.owners[x]??w.homes[x];return {q:t.q,r:t.r,owner:w.owners[x]??null,ownerName:w.roster[id]?.name??null,truce:w.truce[x]??0,home:w.homes[x]??null,shield:w.homes[x]&&(w.roster[id]?.shield??0)>c.now?w.roster[id].shield!:0,...(w.homes[x]?{power:c.might(w.homes[x])}:{}),friend:friend(id)}}),
   cities:cfg.map.cities.filter(near).map(t=>({id:t.id,cityId:t.id,q:t.q,r:t.r,...w.cities[t.id],...townNow(w,t.id,c.now),holder:w.alliances[w.cities[t.id].allianceId??'']?.name??null,suburbs:p.allianceId&&t.kind==='city'?suburbs(w,p.allianceId,t.id):0})),
   builds:values(w.builds).filter(near).map(b=>({...b,allianceName:w.alliances[b.allianceId].name,foe:b.allianceId!==p.allianceId})),
   holds:values(w.holds).filter(near).map(h=>({...holdOut(w,h),hp:holdNow(w,h,c.now),friend:friend(h.playerId)})),
   camps:Object.entries(w.camps).map(([k,x])=>({...unkey(k),...x})).filter(near),
   marches:values(w.marches).filter(m=>(!m.hush||friend(m.playerId))&&(near(m.to)||near(m.from)||m.playerId===p.id||w.owners[key(m.to)]===p.id||w.homes[key(m.to)]===p.id)).map(m=>m.playerId===p.id?m:veil(m))}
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
  const path=way(w,p,m?m.to:p.home,pt)
  return {seconds:path?.length?pace(w,p,path,typeof d.teamId==='string'&&Object.hasOwn(p.teams,d.teamId)?p.teams[d.teamId]:undefined):null,ground:scene(w,pt),hunger:hunger(w,p,pt),cost:toll(p,c.now)}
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
 if(action==='occupy')check(!barred(w,p,pt),'须连接己方或盟友领地，且目标空闲、领地未满')
 if(action==='contest'){
  need(p,8)
  const id=w.owners[k]
  check(id&&!allied(w,p,id),'此地并非敌方领地')
  check(!loyal(w,p,id,c.now),'臣服期内不可与宗主为敌')
  check(!w.builds[k],'须先拔除此地的工事')
  check(!w.holds[k],'须先攻破此地的城寨')
  check(!guarded(w,p,c.player(id),false,c.now),refusal(c.player(id),c.now))
  check(c.now>=(w.truce[k]??0),'此地刚经战事，正在安民')
  check(canContest(c,p,pt),'须连接己方或盟友领地，且领地未满')
 }
 if(action==='scout'){
  const id=holderOf(w,k)??w.owners[k],o=id&&!allied(w,p,id)?c.player(id):null
  check(!o||!shielded(o,c.now)||!guarded(w,p,o,!!w.homes[k],c.now),'对方高悬免战牌')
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
 if(HOSTILE.includes(action))provoke(c,p)
 else if(action==='scout'&&shielded(p,c.now)&&against(w,p,pt))expose(c,p)
 if(d.stay===true)march.stay=true;else delete march.stay
 if(march.hush)c.push('march.update',{...march},[p.id])
 else setOff(c,march)
 return {march,player:p}
}

// 城下、山前、林间、水畔、旱原、青野；旱州与舆图底色一致（见 art/build_map.py 的 dry）
const DRY=[3,5,7]
export function scene(w:Realm,at:Point):Ground{
 const t=tile(at),k=key(at)
 if(t.cityId||t.suburb||w.homes[k]||w.holds[k])return 'wall'
 if(t.terrain==='river')return 'river'
 if(t.terrain==='forest')return 'wood'
 const near=neighbors(at).map(tile)
 return near.some(x=>x.terrain==='mountain')?'rock':near.some(x=>x.terrain==='river')?'river':DRY.includes(t.region)?'steppe':'plain'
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
const rebuffed=(c:Context,p:Player,pt:Point,target:Player)=>c.mail(p,shielded(target,c.now)?'免战高悬':'无功而返',`（${pt.q}，${pt.r}）为${target.name}所有，${refusal(target,c.now)}，队伍不战而返。`)
function landPosts(w:Realm,owner:Player,pt:Point){
 const k=key(pt)
 return values(w.marches).filter(g=>guards(g)&&distance(g.to,pt)<=1&&allied(w,owner,g.playerId)&&(key(g.to)===k||allied(w,owner,w.owners[key(g.to)])))
  .sort((a,b)=>distance(a.to,pt)-distance(b.to,pt))
}
const castlePosts=(w:Realm,target:Player,k:string)=>values(w.marches).filter(g=>guards(g)&&key(g.to)===k&&allied(w,target,g.playerId))
const townPosts=(w:Realm,k:string,holder:string)=>values(w.marches).filter(g=>g.status==='stationed'&&key(g.to)===k&&w.roster[g.playerId]?.allianceId===holder)
const homeTeams=(w:Realm,target:Player)=>values(target.teams).filter(t=>sum(t.troops)>0&&!busy(target,w,t.teamId))
const militia=(target:Player,h?:Realm['holds'][string])=>cfg.map.guards[Math.min(7,h?byId(cfg.war.holds,h.kind).guard+h.level-2:Math.floor(target.buildings.wall/3))].enemy
function watch(c:Context,p:Player,pt:Point){
 const w=c.w,k=key(pt),t=tile(pt),home=w.homes[k],hold=w.holds[k],site=w.camps[k]
 const id=holderOf(w,k)??w.owners[k],o=id?c.player(id):undefined,city=t.cityId?byId(cfg.map.cities,t.cityId):undefined
 const holder=city?w.cities[city.id].allianceId:null
 const kind=home?'home':hold?'hold':city?city.kind as 'city'|'gate':site?'camp':'land'
 const target=home?'主城':hold?hold.name:city?city.name:site?byId(cfg.war.camps,site.kind).name:t.level?`${t.level}级${cfg.labels[t.resource!]}地`:'空地'
 const base=scoutTier(p.buildings.drill),wallGap=cfg.logistics.scout.wallGap
 const tier=o&&o.id!==p.id?Math.max(0,base-Number(o.buildings.wall-p.buildings.drill>=wallGap)):base
 const report:ScoutReport={...pt,at:c.now,by:p.name,target,owner:o?.name??(holder?w.alliances[holder]?.name:null)??null,kind,tier}
 const leader=holder?Object.keys(w.alliances[holder]?.roles??{}).find(id=>w.alliances[holder].roles[id]==='leader'):undefined
 const recipient=o??(leader?c.player(leader):undefined)
 if(recipient&&recipient.id!==p.id){
  c.mail(recipient,'侦察警报',`${p.name}侦察了${target}（${pt.q}，${pt.r}）。`,{},'scout')
  c.alert(recipient,'{0}侦察了{1}（{2}，{3}）',p.name,target,pt.q,pt.r)
  c.push('scout.alert',{name:p.name,target,...pt,at:c.now},[recipient.id])
 }
 if(o&&o.id!==p.id&&!allied(w,p,o.id)&&shielded(o,c.now)&&guarded(w,p,o,!!home,c.now)){
  c.mail(p,'免战高悬','目标开启了免战牌，本次没有获得情报。',{},'scout',{...report,tier:0,blocked:'shield'});return
 }
 if(o&&o.id!==p.id&&(o.buffs.veil??0)>c.now){
  c.mail(p,'斥候回报','目标开启了遮烟幕，本次没有获得情报。',{},'scout',{...report,tier:0,blocked:'veil'});return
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
 else if(t.level){
  if(o)posts(landPosts(w,o,pt))
  open.push({team:guardOf(cfg.map.guards[t.level-1],pt),wall:o?cfg.map.garrisonBonus:0})
 }
 const loot=home&&o?Object.fromEntries(Object.entries(o.resources).map(([id,n])=>[id,Math.floor(n*cfg.war.home.loot/100)])):undefined
 c.mail(p,'斥候回报','打开报告查看侦察结果。',{},'scout',scout(c,p,report,lines,open,o?.id,loot))
}
// 驻军守本地，也策应相邻的友方领地；守得住便继续驻扎
function contest(c:Context,p:Player,team:Team,pt:Point){
 const w=c.w,k=key(pt)
 if(!canContest(c,p,pt)){
  const id=w.owners[k]
  if(id&&!allied(w,p,id)&&guarded(w,p,c.player(id),false,c.now))rebuffed(c,p,pt,c.player(id))
  return
 }
 const owner=c.player(w.owners[k]),level=tile(pt).level
 const place=`${cfg.map.regions[tile(pt).region-1].name}（${pt.q}，${pt.r}）`
 const line_=landPosts(w,owner,pt)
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
 if(!id){c.mail(p,'扑了个空',`（${m.to.q}，${m.to.r}）已无城寨，队伍无功而返。`);return}
 if(allied(w,p,id))return
 const target=c.player(id),home=!!w.homes[k],h=w.holds[k]
 if(guarded(w,p,target,home,c.now)){rebuffed(c,p,m.to,target);return}
 if(braced(target,c.now)||(home?target.calm:h.calm)>c.now){c.mail(p,'城门紧闭','对方正在坚守或休养，队伍无功而返。');return}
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
 b.hp-=Math.round(sum(team.troops)*power(c,p,team,m.to));Object.assign(flare(c,m),{win:true,fell:b.hp<=0})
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
 if(!fight(c,p,team,cfg.map.guards[site.level-1].enemy,kind.name,{site:m.to}))return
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
// 刚与人动过手，一时不得挂免战牌
const brawl=(c:Context,p:Player)=>{p.truceAt=Math.max(p.truceAt,c.now+ms(c.w,cfg.war.truce.feud*3600))}
function arrival(c:Context,m:March){
 const p=c.player(m.playerId),w=c.w,team=p.teams[m.teamId],pt=m.to,k=key(pt),t=tile(pt)
 if(m.hush){setOff(c,m);return}
 if(m.status==='returning'){if(atHome(p,pt)||!isBase(w,p,pt)){if(atHome(p,pt)){remove(c,m);for(const r of values(w.rallies))if(summon(c,r,p))break}else{delete m.base;returnHome(c,m)}}else settle(c,m);return}
 if(m.status==='working'){harvest(c,p,m);return}
 fulfil(c,p,m)
 switch(m.action){
 case 'scout':record(p,'scout');watch(c,p,pt);break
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
  let why=occupy?barred(w,p,pt):undefined
  if(m.pave&&friendly(w,p,w.owners[k]??'')){onward(c,p,m);return}
  if(occupy?why:w.owners[k]!==p.id){if(m.pave){onward(c,p,m,why);return}break}
  const guard=cfg.map.guards[t.level-1]
  if(fight(c,p,team,guardOf(guard,pt),occupy?'拓土之战':'肃清游骑',{at:pt})){
   if(occupy){
    w.owners[k]=p.id;delete w.camps[k];p.lands.push(pt);record(p,'occupy');if(m.pave)m.pave.won++
    c.local('map.update',{...pt,owner:p.id,ownerName:p.name},[pt],[p.id])
   }else earn(p,w,{xp:t.level*80,[t.resource!]:guard.hourly})
  }else why='未能击破守军'
  if(m.pave){onward(c,p,m,why);return}
  break
 }
 case 'contest':brawl(c,p);contest(c,p,team,pt);break
 case 'siege':brawl(c,p);siege(c,p,m,team);break
 case 'raid':raid(c,p,m,team);break
 case 'raze':brawl(c,p);raze(c,p,m,team);break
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
// 急行：已走与未走的用时同减一半，队伍在图上不会忽然跳开
export function hasten(c:Context,p:Player,id:string){
 const w=c.w,m=own(w.marches,id),now=c.now
 check(m.playerId===p.id,'这不是你的队伍')
 check(!m.rallyId,'集结之师同进同退，不可独自急行')
 check((m.status==='outbound'||m.status==='returning')&&!m.hush,'队伍不在途中')
 check((m.hurry??0)<cfg.war.hurry,`每段行程至多急行${cfg.war.hurry}次`)
 check(m.end-now>1,'转眼即到，不必急行')
 Object.assign(m,{start:now-Math.floor((now-m.start)/2),end:now+Math.ceil((m.end-now)/2),hurry:(m.hurry??0)+1})
 notify(c,m);return m
}
// 鸣金：即刻回到本来要回的营地
export function withdraw(c:Context,p:Player,id:string){
 const w=c.w,m=own(w.marches,id)
 check(m.playerId===p.id,'这不是你的队伍')
 check(!m.rallyId,'集结之师同进同退，不听此令')
 check(!m.hush,'队伍尚未动身，直接召回即可')
 if(m.status!=='returning')retire(c,m)
 m.end=c.now;arrival(c,m)
 return w.marches[m.id]??{...m,status:'done',end:c.now}
}
function resolveRally(c:Context,r:Rally){
 const w=c.w,group=r.marchIds.map(id=>w.marches[id]).filter(Boolean)
 if(group.length<2){cancelRally(c,r);return}
 if(group[0].status==='waiting'){
  // 全军以最慢的一路为准，同时抵达
  r.end=c.now+Math.max(...group.map(m=>{const p=c.player(m.playerId);return ms(w,pace(w,p,way(w,p,m.from,m.to,false)??[],p.teams[m.teamId]))}))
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
 if(holder===a.id||holder&&pactOf(w,holder,a.id))return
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
export function arrivals(c:Context){
 warTick(c);holdTick(c)
 if(c.w.campsAt<=c.now)pitch(c)
 for(const r of values(c.w.rallies))if(r.depart<=c.now&&r.end<=c.now)resolveRally(c,r)
 for(const m of values(c.w.marches))if(!m.rallyId&&m.status!=='stationed'&&m.status!=='waiting'&&(m.hush?m.start:m.end)<=c.now&&c.w.marches[m.id])arrival(c,m)
 trendTick(c)
}

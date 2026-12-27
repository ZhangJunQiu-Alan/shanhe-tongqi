
import {allied,beacons,hunger,snares} from '../alliance/war.ts'
import {army} from '../battle/battle.ts'
import {armOf,banner,lead,speedOf} from '../city/corps.ts'
import {bonus,capacity,need} from '../city/economy.ts'
import {type Data,cfg,check,own,str,sum,values} from '../core/config.ts'
import type {Context} from '../core/context.ts'
import {N,type Point,disc,distance,index,key,point} from '../core/hex.ts'
import {type March,type Player,type Realm,type Team,ms,uid} from '../core/model.ts'
import {ready,tire} from '../heroes/heroes.ts'
import {braced,built,guarded,loyal,refusal,rookie} from './estate.ts'
import {crowded,emptySite,gathering,nodeView,seedStarter,showNode,starterRoom,stopGathering} from './nodes.ts'
import {randomInt} from 'node:crypto'
import {arrival} from './combat.ts'
import {warn} from './rally.ts'

export const tile=(pt:Point)=>cfg.map.tiles[index(pt)]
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
 m.size=sum(team.troops);m.troops=team.heroIds.map((_,i)=>armOf(team,i))
}
// 交锋示于图上：一次行军只发一条，此后诸战续记其中，随本次推送一并送出
export function flare(c:Context,m:March,foe:ReturnType<typeof army>=[]){
 const w=c.w,k=key(m.to),id=m.id+m.end
 let x=c.clashes.get(id)
 if(!x){
  x={q:m.to.q,r:m.to.r,kind:tile(m.to).cityId?'city':w.homes[k]?'home':w.holds[k]||m.action==='raze'?'hold':m.action==='raid'||m.action==='hunt'?'camp':'node',
   marchId:m.id,playerId:m.playerId,win:false,fell:false,bouts:0,troops:m.troops??[],foe:foe.map(u=>u.troop)}
  if(foe.length){x.foeRank=lead(foe).rank}
  c.clashes.set(id,x);c.local('clash',x,[m.to],[m.playerId])
 }
 return x
}
export function pace(w:Realm,p:Player,from:Point,to:Point,team?:Team){
 const slow=snares(w,p)
 const extra=slow.size?route(from,to).filter(pt=>slow.has(index(pt))).length*cfg.war.slow:0
 return Math.max(1,(distance(from,to)+extra)*cfg.map.secondsPerStep*100/(100+bonus(p,w,'march'))*100/speedOf(team))
}
export const titleOf=(w:Realm,p:Player)=>p.allianceId?`〔${w.alliances[p.allianceId].name}〕${p.name}`:p.name
export function spawn(c:Context,p:Player){
 const w=c.w,start=randomInt(SIZE)
 for(let i=0;i<SIZE;i++){
  const pos=point((start+i)%SIZE),t=tile(pos)
  if(t.level!==1||!disc(pos,1).every(i=>emptySite(w,point(i)))||crowded(w,pos,true)||!starterRoom(w,pos))continue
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
export const publicMarch=({cargo,siteLost,goods,mateId,...m}:March)=>m
export function notify(c:Context,m:March){
 c.local('march.update',publicMarch(m),[m.from,m.to],[m.playerId])
}
export function remove(c:Context,m:March){
 delete c.w.marches[m.id]
 c.local('march.update',{...publicMarch(m),status:'done',end:c.now},[m.from,m.to],[m.playerId])
}
// 可驻扎补员之处：主城、自家分城营寨、本盟要塞与城池
export function isBase(w:Realm,p:Player,pt:Point){
 const k=key(pt),b=w.builds[k],h=w.holds[k]
 return !!p.home&&key(p.home)===k||built(h)&&h.playerId===p.id||!!p.allianceId&&(!!b&&b.kind==='fort'&&!b.end&&b.allianceId===p.allianceId||ours(w,p,pt)?.idle===false)
}
// 驻军容量按总兵力计，未定则不限
export function roomFor(w:Realm,m:Pick<March,'id'|'size'>,pt:Point){
 const cap=cfg.alliance.garrison.capacity
 return !cap||!tile(pt).cityId||(m.size??0)+sum(values(w.marches).filter(x=>x.id!==m.id&&x.status==='stationed'&&key(x.to)===key(pt)).map(x=>x.size??0))<=cap
}
// 本盟所据的城关；欠缴维护的城不得驻守
export const ours=(w:Realm,p:Player,pt:Point)=>{const x=w.cities[tile(pt).cityId??''];return p.allianceId&&x?.allianceId===p.allianceId?x:undefined}
export const atHome=(p:Player,pt:Point)=>!!p.home&&key(p.home)===key(pt)
export const guards=(m:March)=>m.status==='stationed'
const shed=(m:March)=>{for(const k of ['rallyId','hush','stay','siteLost','hurry'] as const)delete m[k]}
export function returnHome(c:Context,m:March){
 const p=c.player(m.playerId),start=c.now,from=m.to
 const collecting=m.action==='gather'&&m.status==='working'
 if(collecting)stopGathering(c,m)
 // 采集回主城入库。营地失守时也回主城。
 const to=m.action!=='gather'&&!m.goods&&m.base&&isBase(c.w,p,m.base)?m.base:p.home!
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
export function retire(c:Context,m:March){
 if(m.base&&key(m.base)===key(m.to))delete m.base
 returnHome(c,m)
}
// 就地扎营；所在若是营地，此后便以此为家
export function settle(c:Context,m:March){
 const p=c.player(m.playerId)
 if(isBase(c.w,p,m.to)&&!atHome(p,m.to))m.base=m.to
 Object.assign(m,{status:'stationed',action:'garrison',from:m.to})
 delete m.path;shed(m)
 notify(c,m)
}
export function canPost(w:Realm,p:Player,pt:Point){
 const k=key(pt)
 return isBase(w,p,pt)||allied(w,p,w.homes[k]??w.holds[k]?.playerId)
}
export function conclude(c:Context,m:March){
 const p=c.player(m.playerId)
 // 物资未卸者不得留驻
 if(m.action!=='gather'&&!m.goods&&m.stay&&roomFor(c.w,m,m.to)&&canPost(c.w,p,m.to)&&sum(p.teams[m.teamId].troops)>0&&!hunger(c.w,p,m.to))settle(c,m)
 else returnHome(c,m)
}
// 援助物资落库，装不下的走邮件；对方收下或原物带回都由此
export function unload(c:Context,p:Player,m:March,title='援助物资返还'){
 if(!m.goods)return
 const room=capacity(p,c.w),rest:Record<string,number>={}
 for(const [k,n] of Object.entries(m.goods)){
  const x=Math.min(n,Math.max(0,Math.floor(room-p.resources[k])))
  p.resources[k]+=x;if(n>x)rest[k]=n-x
 }
 if(Object.keys(rest).length)c.mail(p,title,'仓库已满，剩余物资可在邮件领取。',rest)
 delete m.goods;delete m.mateId
}
// 尚未动身便作罢：在外者留在原地，在家者解散
export function standDown(c:Context,m:March){
 const p=c.player(m.playerId)
 if(atHome(p,m.from)){unload(c,p,m);remove(c,m);return}
 m.to=m.from
 // 原驻地若已易主，便回主城
 if(canPost(c.w,p,m.from))settle(c,m)
 else{m.status='stationed';delete m.base;returnHome(c,m)}
}
export const HOSTILE=['siege','raze']
export const TIRING=['siege','raid','raze','relieve','hunt']
export const toll=(p:Player,now:number)=>rookie(p,now)?cfg.rules.vigor.rookie:cfg.rules.vigor.cost
// 队伍可从主城出发，也可由野外驻地接着走
function muster(c:Context,p:Player,id:unknown){
 const w=c.w,teamId=str(id),field=values(w.marches).find(m=>m.playerId===p.id&&m.teamId===teamId)
 if(!field)return {team:ready(p,w,teamId),from:p.home!,field}
 check(field.status==='stationed','队伍在外，暂无法操作')
 const team=own(p.teams,teamId)
 check(sum(team.troops)>0,'队伍无可用兵力')
 return {team,from:field.to,field}
}
export function makeMarch(c:Context,p:Player,d:Data,pt:Point,action:string,arrive?:number){
 const w=c.w,{team,from,field}=muster(c,p,d.teamId)
 check(!braced(p,c.now)||action==='garrison'&&atHome(p,pt),'坚守期间不可出兵')
 check(distance(from,pt)>0,'队伍已在此处')
 if(TIRING.includes(action))tire(p,w,team,toll(p,c.now),c.now)
 const travel=ms(w,pace(w,p,from,pt,team))
 const start=arrive?arrive-travel:c.now
 check(start>=c.now,'无法在指定时间前抵达')
 check(start<=c.now+ms(w,cfg.war.maxDelayHours*3600),'定时出征至多提前十二小时')
 const m:March=field??{id:uid(),playerId:p.id,teamId:team.teamId,action,from,to:pt,start,end:start+travel,status:'outbound'}
 Object.assign(m,{action,...banner(team),from,to:pt,start,end:start+travel,status:'outbound'});trace(m,team,from,pt)
 delete m.hurry
 if(start>c.now)m.hush=true
 w.marches[m.id]=m
 return m
}
// 出发之时才为外人所见
// 出发地已失守，或主城正在坚守，便不得成行
export const grounded=(c:Context,m:March)=>{
 const p=c.player(m.playerId)
 return !atHome(p,m.from)&&!canPost(c.w,p,m.from)||braced(p,c.now)&&!(m.action==='garrison'&&atHome(p,m.to))
}
export function setOff(c:Context,m:March){
 if(grounded(c,m)){standDown(c,m);c.mail(c.player(m.playerId),'未能出征','出发地已失守或主城正在坚守，队伍已撤回。');return}
 delete m.hush;notify(c,m);beacons(c,m)
 if(!HOSTILE.includes(m.action))return
 const w=c.w,k=key(m.to),id=w.homes[k]??w.holds[k]?.playerId,who=w.roster[m.playerId].name
 warn(c,m.to,who)
 if(id&&id!==m.playerId)c.alert(c.player(id),'{0}的队伍正向你的{1}进发',who,w.homes[k]?'主城':'城寨')
}
// 与人为敌的目的地。
export const against=(w:Realm,p:Player,pt:Point)=>{
 const id=tile(pt).cityId,k=key(pt),o=w.homes[k]??w.holds[k]?.playerId??w.builds[k]?.by
 return id?!!w.cities[id].allianceId&&w.cities[id].allianceId!==p.allianceId:!!o&&!allied(w,p,o)
}
// 这支队伍可是去寻衅的
export const foul=(w:Realm,p:Player,m:March)=>(m.status==='outbound'||m.status==='waiting')&&(m.action==='gather'?!!gathering(w,m.to)&&!allied(w,p,gathering(w,m.to)?.playerId):(HOSTILE.includes(m.action)||m.action==='scout')&&against(w,p,m.to))
export const holderOf=(w:Realm,k:string)=>w.homes[k]??w.holds[k]?.playerId
// 攻打主城、分城、营寨之前的关节
export function canStorm(c:Context,p:Player,pt:Point){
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

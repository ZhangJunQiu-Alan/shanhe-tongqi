// 同盟狩猎：每三小时换一批叛军，外围普通、中部精英、中心首领。只可集结攻打，真实战损，批内余兵不复
import {randomInt} from 'node:crypto'
import {credit,deed} from '../alliance/ledger.ts'
import {record} from '../city/economy.ts'
import {type Amounts,type Data,cfg,check,sum,values} from '../core/config.ts'
import type {Context} from '../core/context.ts'
import {type Point,displayX,key,point} from '../core/hex.ts'
import {type March,type Player,type Rally,type Realm,uid} from '../core/model.ts'
import {type Prey,batchEnd,batchId as idOf,batchStart} from './clock.ts'
import {armyPower} from '../heroes/power.ts'
import {clearing,den} from './nodes.ts'
import {fight} from './combat.ts'
import {cancelRally,engaged} from './rally.ts'

const H=cfg.alliance.hunt
export {batchStart}
export const huntWake=(w:Realm)=>w.hunt.end
const zones=new Map<number,number[]>()
cfg.map.tiles.forEach((t,i)=>{if(!zones.has(t.region))zones.set(t.region,[]);zones.get(t.region)!.push(i)})
const camps=(id:string)=>cfg.camps.find(c=>c.id===id)!
function spawn(c:Context){
 const w=c.w
 for(const tier of H.tiers)for(const region of cfg.map.regions.filter(r=>r.kind===tier.region)){
  const cells=zones.get(region.id)??[]
  for(let n=0;n<tier.count;n++){
   let i=-1
   for(let k=0;k<200&&i<0;k++){const x=cells[randomInt(cells.length)];if(den(w,x))i=x}
   if(i<0)break
   const pt=point(i),kind=H.kinds[randomInt(H.kinds.length)]
   const waves=tier.waves.map(x=>({heroIds:[...kind.heroIds],arms:[...kind.arms],formation:'square',level:x.level,rank:x.rank,troops:[x.troops,x.troops,x.troops]}))
   const hp=sum(waves.flatMap(x=>x.troops))
   clearing(c,pt)
   w.hunt.list[key(pt)]={...pt,id:uid(),tier:tier.id,name:`${tier.name}·${kind.name}`,level:tier.level,weak:cfg.camps.find(x=>x.counter.includes(kind.camp))!.id,strong:camps(kind.camp).counter[0],waves,hp,max:hp,joined:[]}
  }
 }
}
// 目标已失：待发的集结解散，在途的折返，不损兵、不发奖
function abort(c:Context,r:Rally,why:string){
 const ids=[...new Set(r.marchIds.map(id=>c.w.marches[id]?.playerId).filter(Boolean))]
 cancelRally(c,r)
 for(const id of ids)c.mail(c.player(id),'同盟狩猎已取消',`${why}，集结已解散，队伍返回。`)
 const a=c.w.alliances[r.allianceId];if(a)c.push('alliance.update',a,Object.keys(a.roles))
}
// 换批：旧的全清。长期停机后一步空到当下这一批开始，不逐批空转
export function huntTick(c:Context,through=c.now){
 const w=c.w
 if(c.now<w.hunt.end)return
 for(const r of values(w.rallies))if(r.kind==='hunt')abort(c,r,'狩猎目标已刷新')
 const s=batchStart(c.now),last=batchStart(through)
 w.hunt={id:idOf(s),start:s,end:last>s?last:batchEnd(s),list:{}}
 if(last>s)return
 spawn(c);c.sitesChanged=true
 c.push('hunt.batch',{next:w.hunt.end})
}
export const preyAt=(w:Realm,pt:Point)=>w.hunt.list[key(pt)]
export const huntView=(w:Realm,x:Prey)=>({id:x.id,tier:x.tier,name:x.name,q:x.q,r:x.r,level:x.level,weak:x.weak,strong:x.strong,hp:x.hp,max:x.max,end:w.hunt.end,
 power:Math.max(0,...x.waves.filter(v=>sum(v.troops)).map(v=>armyPower(v)))})
export const huntsNear=(w:Realm,near:(pt:Point)=>boolean)=>values(w.hunt.list).filter(near).map(x=>huntView(w,x))
const tierOf=(x:Prey)=>H.tiers.find(t=>t.id===x.tier)!
const merge=(a:Amounts,b:Amounts)=>{const o={...a};for(const [k,n] of Object.entries(b))o[k]=(o[k]??0)+n;return o}
// 集结抵达：各队依次以真兵逐波攻打，余兵留在野怪身上
export function chase(c:Context,r:Rally,group:March[]){
 const w=c.w,k=key(r.target),x=w.hunt.list[k],a=w.alliances[r.allianceId]
 if(!x||x.id!==r.huntId){for(const m of group)c.mail(c.player(m.playerId),'目标已消失','狩猎目标已不在原处，队伍已返回。');return}
 const title=`同盟狩猎·${x.name}`,alive=()=>x.waves.find(v=>sum(v.troops)>0)
 for(const m of group){
  if(!alive())break
  const p=c.player(m.playerId),team=p.teams[m.teamId]
  if(!sum(team.troops))continue
  let standing=true
  for(let i=0;standing&&i<x.waves.length*3;i++){const wave=alive();if(!wave)break;standing=fight(c,p,team,wave,title,{site:r.target,wear:true})}
 }
 // 抵达的都算参与，出手与否只见于战报与伤亡
 const men=[...new Set(group.map(m=>m.playerId))]
 for(const id of men){const p=c.player(id);record(p,'hunt');engaged(c,r.allianceId,p);if(!x.joined.includes(id))x.joined.push(id)}
 deed(c,a,'hunt')
 x.hp=sum(x.waves.flatMap(v=>v.troops))
 if(x.hp>0){
  c.local('map.update',{...r.target,hunt:huntView(w,x)},[r.target])
  // 未击杀的参与奖励：onFail 未定（null）则不发
  if(H.onFail)for(const id of men)c.mail(c.player(id),'同盟狩猎参与奖励',`集结攻打了${x.name}，虽未击败，仍有参与奖励，请查收。`,H.onFail)
  return
 }
 delete w.hunt.list[k]
 c.local('map.update',{...r.target,hunt:null},[r.target])
 const tier=tierOf(x),where=`（${displayX(x)}，${x.r}）`
 for(const id of men){
  const lead=id===r.leader,p=c.player(id)
  c.mail(p,'同盟狩猎奖励',`集结击败了${x.name}${where}，${lead?'你作为发起者另得一份奖励，':''}请查收。`,lead?merge(tier.rewards,tier.leader):tier.rewards)
  credit(c,a,id,tier.contribution.base+(lead?tier.contribution.leader:0),'hunt',{id:x.id})
 }
 for(const o of values(w.rallies))if(o.id!==r.id&&o.huntId===x.id)abort(c,o,`${x.name}已被别的集结击败`)
}
export function hunt(c:Context,p:Player,type:string,_d:Data){
 check(type==='hunt.info','不支持的消息类型','UNKNOWN')
 const w=c.w
 return {end:w.hunt.end,list:values(w.hunt.list).map(x=>huntView(w,x)),rallies:values(w.rallies).filter(r=>r.kind==='hunt'&&r.allianceId===p.allianceId).map(r=>rallyView(w,r))}
}
// 集结一览：当前总兵力与参与者；狩猎集结附上目标
export const rallyView=(w:Realm,r:Rally)=>{
 const x=r.kind==='hunt'?values(w.hunt.list).find(x=>x.id===r.huntId):undefined
 return {...r,size:sum(r.marchIds.map(id=>w.marches[id]?.size??0)),participants:[...new Set(r.marchIds.map(id=>w.marches[id]?.playerId).filter(Boolean))],...x?{hunt:huntView(w,x)}:{}}
}

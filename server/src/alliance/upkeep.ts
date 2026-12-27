// 城池维护：到期由同盟仓库付粮。付不出者停产、撤军并不许驻守，付清即复。绝不动成员私库。
import {cfg,values} from '../core/config.ts'
import type {Context} from '../core/context.ts'
import {key} from '../core/hex.ts'
import {ms,type Alliance,type Realm} from '../core/model.ts'
import {returnHome} from '../world/march.ts'
import {pending,uproot} from '../world/rally.ts'
import {log} from './log.ts'
import {spend,stock} from './ledger.ts'
import {sites} from './perks.ts'
import {townPush} from './town.ts'
import {tally} from './war.ts'

const A=cfg.alliance
// 每周期应付的粮；规则未定全则为 null
export function fee(w:Realm,id:string){
 const U=A.upkeep,food=U.food?.[w.cities[id].level-1],rate=U.types[sites.get(id)!.type]
 return U.hours&&food!=null&&rate!=null?Math.ceil(food*rate*U.hours/24):null
}
// 驻军连同待发之师一并撤回各自主城，不回别处营地
function evict(c:Context,id:string){
 const w=c.w,at=key(sites.get(id)!),name=sites.get(id)!.name
 for(const m of values(w.marches)){
  const waiting=pending(m)&&key(m.from)===at
  if(!waiting&&!(m.status==='stationed'&&key(m.to)===at))continue
  if(!w.marches[m.id]||m.status==='returning')continue
  if(waiting)uproot(c,m);else{delete m.base;returnHome(c,m)}
  c.mail(c.player(m.playerId),'驻军撤回',`同盟仓库粮食不足，${name}停止维护，你的${m.teamId}队已撤回主城。`)
 }
}
export function payFor(c:Context,a:Alliance,id:string,due:number){
 const x=c.w.cities[id],ok=stock(a,'food')>=due,was=x.idle
 if(ok)spend(c,a,{food:due},'upkeep',{id})
 log(c,a,'upkeep',{kind:ok?'paid':'unpaid',id,goods:{food:ok?-due:0},ok,level:x.level})
 x.idle=!ok
 if(was===x.idle)return ok
 if(x.idle)evict(c,id)
 log(c,a,'event',{kind:x.idle?'idle':'resume',id});townPush(c,id)
 for(const mate of Object.keys(a.roles))c.alert(c.player(mate),x.idle?'同盟仓库粮食不足，{0}已停产':'{0}恢复产出与驻军',sites.get(id)!.name)
 return ok
}
const due=(w:Realm)=>!!A.upkeep.hours&&values(w.alliances).some(a=>a.cities.some(id=>fee(w,id)!==null))
// 配置只在开服时读入：新添维护规则自此起算一期，撤下的即刻了结。返回是否有改
export function syncUpkeep(w:Realm,now:number){
 if(due(w)===!!w.upkeepAt)return false
 w.upkeepAt=due(w)?now+ms(w,A.upkeep.hours!*3600):now
 return true
}
export function upkeepTick(c:Context){
 const w=c.w,hours=A.upkeep.hours
 if(!hours||!due(w)){
  w.upkeepAt=0
  // 规则撤下时，先前停产的城池一并放开
  for(const a of values(w.alliances))if(a.cities.some(id=>w.cities[id].idle)){tally(w,a,c.now);for(const id of a.cities)w.cities[id].idle=false}
  return
 }
 if(!w.upkeepAt){w.upkeepAt=c.now+ms(w,hours*3600);return}
 if(c.now<w.upkeepAt)return
 for(const a of values(w.alliances)){
  // 先把此前所产入库，再依占领先后逐城收取；无力付清的城停产，余者照付
  tally(w,a,c.now)
  for(const id of a.cities){const due=fee(w,id);if(due!==null)payFor(c,a,id,due);else if(w.cities[id].idle){w.cities[id].idle=false;townPush(c,id)}}
  if(a.cities.length)c.push('alliance.update',a,Object.keys(a.roles))
 }
 w.upkeepAt=c.now+ms(w,hours*3600)
}

// 同盟任务：personal 计个人，沿用角色的日、周计数；shared 计全盟所成（ledger 的 deed）。奖励待定者只计进度。
import {byId,cfg,check,str,type Amounts,type Data} from '../core/config.ts'
import type {Context} from '../core/context.ts'
import type {Alliance,Player,Realm} from '../core/model.ts'
import {earn} from '../city/economy.ts'
import {shared} from './ledger.ts'

const T=cfg.alliance.tasks
type Scope=keyof typeof T
type Period='daily'|'weekly'|'season'
const lists=(k:Scope)=>T[k] as Record<string,typeof T.shared.daily>
// 领取标记：个人任务 guild:<id>，全盟日、周任务 guild:shared:<id>，各记在角色当日、当周；赛季任务每人每季每项一次，换盟也不重领
const mark=(k:Scope,id:string)=>k==='shared'?'guild:shared:'+id:'guild:'+id
const mine=(w:Realm,p:Player)=>p.leagueClaims?.id===w.league.id?p.leagueClaims.got:[]
const count=(c:Context,a:Alliance,p:Player,k:Scope,period:Period):Amounts=>k==='personal'?p[period as 'daily'|'weekly']:period==='season'?a.deeds:shared(c,a)[period]
const taken=(w:Realm,p:Player,k:Scope,period:Period,id:string)=>period==='season'?mine(w,p).includes(id):!!p[period][mark(k,id)]
const view=(c:Context,a:Alliance,p:Player,k:Scope)=>Object.fromEntries(Object.entries(lists(k)).map(([period,list])=>[period,list.map(x=>({...x,
 value:Math.floor(count(c,a,p,k,period as Period)[x.metric]??0),claimed:taken(c.w,p,k,period as Period,x.id)}))]))
export function tasks(c:Context,a:Alliance,p:Player,type:string,d:Data){
 const w=c.w
 if(type==='alliance.tasks')return {personal:view(c,a,p,'personal'),shared:view(c,a,p,'shared')}
 // 旧请求不带 scope：赛季任务本是全盟的，日、周本是个人的
 const period=(['daily','weekly','season'] as const).find(x=>x===d.period);check(period)
 const k=d.scope===undefined?period==='season'?'shared':'personal':(['personal','shared'] as const).find(x=>x===d.scope)
 check(k&&lists(k)[period])
 const x=byId(lists(k)[period],str(d.id))
 check((count(c,a,p,k,period)[x.metric]??0)>=x.target,'任务尚未完成')
 check(x.rewards,'任务奖励待定');check(!taken(w,p,k,period,x.id),'奖励已领取')
 if(period==='season')p.leagueClaims={id:w.league.id,got:[...mine(w,p),x.id]};else p[period][mark(k,x.id)]=1
 earn(p,w,x.rewards,true)
 return {player:p,rewards:x.rewards}
}

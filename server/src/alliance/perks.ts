// 同盟给全员的加成：城池类型效果、特产与科技。只读存档，不牵动别处，故 economy、land 都可取用。
import {cfg,sum,type Amounts} from '../core/config.ts'
import type {Alliance,Realm} from '../core/model.ts'

const A=cfg.alliance
export const sites=new Map(cfg.map.cities.map(c=>[c.id,c]))
const types=new Map(A.cityTypes.map(t=>[t.id,t]))
const tenth=(n:number)=>Math.round(n*10)/10
const each=(x:Amounts,f:(n:number)=>number)=>Object.fromEntries(Object.entries(x).map(([k,n])=>[k,f(n)])) as Amounts
// 一城眼下的类型效果：等级按 grow 递增，本类设施再按 power 放大
export function effectOf(w:Realm,id:string){
 const c=sites.get(id)!,x=w.cities[id],type=types.get(c.type)
 if(!type)return {stats:{} as Amounts,daily:{} as Amounts,reach:0}
 const k=(1+A.city.grow/100*(x.level-1))*(1+sum(A.facilities.filter(f=>f.type===c.type).map(f=>f.power*(x.works[f.id]??0)))/100)
 return {stats:each(type.stats,n=>tenth(n*k)),daily:each(type.daily,n=>Math.floor(n*c.tier*k)),reach:Math.floor(type.reach*k)}
}
// 全员共享的加成：科技、城池特产与类型效果。类型效果合计有上限。
// 一次结算要为全盟逐人逐项地查，故按科技与城池现状记下结果
const known=new WeakMap<Alliance,{sign:string,sums:Amounts}>()
export function shared(w:Realm,a:Alliance,stat:string){
 const sign=JSON.stringify([a.techs,a.cities.map(id=>[id,w.cities[id].level,w.cities[id].works])]),old=known.get(a)
 if(old?.sign===sign)return old.sums[stat]??0
 const sums:Amounts={},typed:Amounts={},put=(o:Amounts,k:string,n:number)=>{o[k]=(o[k]??0)+n}
 for(const t of A.techs)put(sums,t.stat,(a.techs[t.id]??0)*t.bonus)
 for(const id of a.cities){
  const perk=sites.get(id)!.perk
  if(perk.stat)put(sums,perk.stat,tenth(perk.value*(1+A.city.grow/100*(w.cities[id].level-1))))
  for(const [k,n] of Object.entries(effectOf(w,id).stats))put(typed,k,n)
 }
 for(const [k,n] of Object.entries(typed))put(sums,k,Math.min(A.statCap,n))
 known.set(a,{sign,sums});return sums[stat]??0
}
// 每日入同盟仓库之数；欠缴维护的城不产
export function daily(w:Realm,a:Alliance){
 const out:Amounts={}
 for(const id of a.cities)if(!w.cities[id].idle)for(const [k,n] of Object.entries(effectOf(w,id).daily))out[k]=(out[k]??0)+n
 return out
}
// 同盟科技与太史院研究共用的提速
export const studySpeed=(w:Realm,a:Alliance)=>shared(w,a,'study')

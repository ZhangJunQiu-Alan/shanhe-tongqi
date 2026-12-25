// 天下大势：全区共同推进，逐一揭开；达成则人人可领赏，个别大势提前开放高档城池。
import {byId,cfg,check,str,type Data} from './config.ts'
import {index,unkey} from './hex.ts'
import {ms,type Player,type Realm} from './model.ts'
import {earn} from './economy.ts'
import type {Context} from './context.ts'

export const goalOf=(w:Realm,x:typeof cfg.trends[number])=>Math.max(x.least,Math.ceil(x.per*Object.keys(w.roster).length))
const held=(w:Realm,test:(c:typeof cfg.map.cities[number])=>boolean)=>cfg.map.cities.filter(c=>w.cities[c.id].allianceId&&test(c)).length
export function measure(w:Realm,metric:string){
 switch(metric){
 case 'lands':return Object.keys(w.owners).length
 case 'rich':return Object.keys(w.owners).filter(k=>cfg.map.tiles[index(unkey(k))].level>=6).length
 case 'cities':return held(w,c=>c.kind==='city')
 case 'gates':return held(w,c=>c.kind==='gate')
 case 'great':return held(w,c=>c.tier===4)
 case 'throne':return held(w,c=>c.tier===5)
 }
 return w.tally[metric]??0
}
export const deadline=(w:Realm)=>{const x=cfg.trends[w.trend.i];return x?w.start+ms(w,x.day*86400):Infinity}
export function trendTick(c:Context){
 const w=c.w
 for(let x=cfg.trends[w.trend.i];x;x=cfg.trends[w.trend.i]){
  const ok=measure(w,x.metric)>=goalOf(w,x)
  if(!ok&&c.now<deadline(w))return
  w.trend.done[x.id]={at:c.now,ok};w.trend.i++
  c.chronicle(ok?`天下大势「${x.name}」已达成，全区可领取奖励。`:`天下大势「${x.name}」未能如期达成。`)
  c.push('trend',{})
 }
}
// 当前可攻的最高城池档次
export const openTier=(w:Realm)=>Math.max([1,3,5,5][w.phase],...cfg.trends.filter(x=>w.trend.done[x.id]?.ok).map(x=>x.opens))
export function trends(c:Context,p:Player,type:string,d:Data){
 const w=c.w
 if(type==='trend.claim'){
  const x=byId(cfg.trends,str(d.id))
  check(w.trend.done[x.id]?.ok&&!p.trends.includes(x.id),'尚未达成或已领取')
  p.trends.push(x.id);earn(p,w,x.rewards)
  return {player:p,rewards:x.rewards}
 }
 return {index:w.trend.i,tier:openTier(w),rows:cfg.trends.map((x,i)=>({id:x.id,goal:goalOf(w,x),value:i<=w.trend.i?Math.floor(measure(w,x.metric)):0,end:w.start+ms(w,x.day*86400),done:w.trend.done[x.id]??null,claimed:p.trends.includes(x.id)}))}
}
export const tally=(w:Realm,id:string,n=1)=>{w.tally[id]=(w.tally[id]??0)+n}

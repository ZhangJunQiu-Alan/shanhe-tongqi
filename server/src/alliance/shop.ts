// 同盟商店：只收同盟贡献余额。每周整店换新，按周号与区服取样，同周恒定；不限购、无库存。
import {BEIJING_OFFSET,DAY,byId,cfg,check,integer,str,type Amounts,type Data} from '../core/config.ts'
import type {Context} from '../core/context.ts'
import type {Alliance,Player} from '../core/model.ts'
import {earn} from '../city/economy.ts'
import {debit} from './ledger.ts'

const S=cfg.alliance.shop,WEEK=7*DAY
type Ware=typeof S.pool[number]
// 现实时间、北京时区，不随区服倍率。纪元那天是周四，故补三天对齐到周一
const shift=()=>(S.refresh.weekday-1)*DAY+S.refresh.hour*3600000-3*DAY-BEIJING_OFFSET
export const weekAt=(t:number)=>Math.floor((t-shift())/WEEK)
export const nextWeek=(t:number)=>(weekAt(t)+1)*WEEK+shift()
const seed=(s:string)=>{let h=2166136261;for(const ch of s)h=Math.imul(h^ch.charCodeAt(0),16777619)>>>0;return h}
// 每类按 show 取件数，null 全上；所取者仍按池中次序陈列
export function catalog(realmId:string,week:number):Ware[]{
 return S.categories.flatMap(({id})=>{
  const pool=S.pool.filter(x=>x.cat===id),n=S.show[id]
  if(n===null||n===undefined||n>=pool.length)return pool
  let state=seed(`${realmId}:${week}:${id}`)
  const rank=new Map(pool.map(x=>[x.id,(state=(Math.imul(state,1664525)+1013904223)>>>0)]))
  const picked=new Set([...pool].sort((x,y)=>rank.get(x.id)!-rank.get(y.id)!).slice(0,Math.max(0,n)).map(x=>x.id))
  return pool.filter(x=>picked.has(x.id))
 })
}
// 唯一之物：已有则不可再换
const owned=(p:Player,x:Ware)=>x.tactic?p.library.includes(x.tactic):x.skin?p.skins.includes(x.skin):false
export function shop(c:Context,a:Alliance,p:Player,type:string,d:Data){
 const week=weekAt(c.now),goods=catalog(c.w.id,week),mine=a.ledger[p.id]
 if(type==='alliance.shop')return {week,next:nextWeek(c.now),balance:mine?.balance??0,total:mine?.total??0,
  goods:goods.map(x=>({...x,gives:x.gives??{},...(x.tactic||x.skin?{owned:owned(p,x)}:{})}))}
 check(integer(d.week,0,1e9)===week,'商品已刷新')
 const x=goods.find(x=>x.id===str(d.id));check(x,'商品已刷新')
 const n=integer(d.count??1,1,999),unique=!!(x.tactic||x.skin||x.title)
 check(!x.title,'规则待定')
 check(!unique||n===1&&!owned(p,x),'已拥有，无须重复兑换')
 debit(c,a,p.id,x.price*n,'buy',{id:x.id,count:n,price:x.price})
 const rewards:Amounts=Object.fromEntries(Object.entries(x.gives??{}).map(([k,v])=>[k,v*n]))
 earn(p,c.w,rewards,true)
 if(x.tactic)p.library.push(byId(cfg.tactics,x.tactic).id)
 if(x.skin)p.skins.push(x.skin)
 return {player:p,balance:a.ledger[p.id].balance,rewards}
}

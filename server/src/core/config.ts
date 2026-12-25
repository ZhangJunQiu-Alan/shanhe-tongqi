import {readFileSync,readdirSync} from 'node:fs'
import type {catalog} from '../../scripts/catalog.ts'
// 战力系数，由 scripts/power.ts 拟合而得，不经 catalog
// 战力 = unit × 合力^exponent；soldier、works、study 为兵、屋、学的 [系数, 随等级增长的次方]；verdicts 按战力比由高到低
type Scale={reserve:number,slope:number,exponent:number,unit:number,heroes:number,soldier:number[],rank:number,works:number[],keep:number,study:number[],
 verdicts:{id:string,name:string,ratio:number}[],training:number,stats:Record<string,number>,mods:Record<string,number>,tactics:Record<string,number>}
const root=new URL('../../../shared/',import.meta.url)
export const cfg=Object.fromEntries(readdirSync(root).filter(n=>n.endsWith('.json')).map(n=>[n.slice(0,-5),JSON.parse(readFileSync(new URL(n,root),'utf8'))])) as typeof catalog&{power:Scale}
export type Amounts=Record<string,number>
export const sum=(a:number[])=>a.reduce((n,v)=>n+v,0)
export const resources=['food','wood','stone','iron','coin']
export const DAY=86400000
export const BEIJING_OFFSET=8*3600000
export const beijingDay=(t:number)=>Math.floor((t+BEIJING_OFFSET)/DAY)
export class Failure extends Error {
  code:string
  constructor(message:string,code='INVALID'){super(message);this.code=code}
}
export function check(value:unknown,message='请求参数有误',code?:string):asserts value{
  if(!value)throw new Failure(message,code)
}
export function byId<T extends {id:string}>(list:T[],id:unknown):T{
  const item=list.find(x=>x.id===id)
  check(item,'未找到指定项目')
  return item
}
export function own<T>(dict:Record<string,T>,id:string){
  check(Object.hasOwn(dict,id),'未拥有该项目')
  return dict[id]
}
export function integer(x:unknown,min=0,max=1e6){
  check(typeof x==='number'&&Number.isSafeInteger(x)&&x>=min&&x<=max)
  return x
}
export function str(x:unknown,max=64,min=1){
  check(typeof x==='string'&&x.length>=min&&x.length<=max&&x===x.trim()&&!/[\p{Cc}\p{Cs}\u202a-\u202e\u2066-\u2069]/u.test(x))
  return x
}
export type Data=Record<string,unknown>
export function object(x:unknown):asserts x is Data{
  check(x!==null&&typeof x==='object'&&!Array.isArray(x))
}
export const values=Object.values

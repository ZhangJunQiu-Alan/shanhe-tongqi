// 客户端错误上报。与账号无关，不留来源地址；近况与按特征合并的计数各存一条，大小有上限。
import {createHash} from 'node:crypto'
import type {Storage} from './storage.ts'
import {check,object} from './config.ts'
import {VERSION} from './release.ts'

export const BODY=16384,BATCH=5,RECENT=60,SIGNS=120
const kinds=['script','engine','shader','exit']
type Device={version:string,model:string,os:string,screen:string,vram:number,mem:number,total:number}
export type Sighting=Device&{at:number,sign:string,n:number}
export type Sign={kind:string,text:string,stack:string,times:number,reports:number,first:number,last:number,versions:string[],screens:string[]}
export type Crashes={recent:Sighting[],signs:Record<string,Sign>}
export const crashes=(db:Storage)=>db.get<Crashes>('ops:crash')??{recent:[],signs:{}}

// 只收认得的几项；控制符、网络地址、长串凭据与汉字（多半是名号或言谈）一律抹去
const line=(x:unknown,max:number)=>(typeof x==='string'?x.slice(0,max*2):'').replace(/[\p{Cc}\p{Cf}\p{Cs}]/gu,' ').trim().slice(0,max)
const scrub=(x:unknown,max:number)=>(typeof x==='string'?x.slice(0,max*2):'').split('\n').map(l=>line(l,max)
 .replace(/\p{Script=Han}+/gu,'…').replace(/\b(?=[\w-]*\d)[\w-]{24,}/g,'…').replace(/\b\d{1,3}(\.\d{1,3}){3}(:\d+)?\b/g,'…')).join('\n').trim().slice(0,max)
const size=(x:unknown)=>typeof x==='number'&&x>=0&&x<1e6?Math.round(x):0

export function receive(db:Storage,body:unknown,at:number){
 object(body)
 const list=body.reports
 check(Array.isArray(list)&&list.length>0&&list.length<=BATCH)
 const rows=list.map((x:unknown)=>{
  object(x)
  check(typeof x.kind==='string'&&kinds.includes(x.kind)&&typeof x.version==='string'&&VERSION.test(x.version))
  const text=scrub(x.text,400),stack=scrub(x.stack,1500)
  check(text||x.kind==='exit')
  const screen=line(x.screen,16).replace(/[^a-z]/g,'')
  // 同一处错误，文中数字不同也算一种
  const sign=createHash('sha1').update([x.kind,x.kind==='exit'?screen:text.replace(/\d+/g,'#'),stack.split('\n')[0]].join('|')).digest('hex').slice(0,8)
  const device:Device={version:x.version,model:line(x.model,40),os:line(x.os,40),screen,vram:size(x.vram),mem:size(x.mem),total:size(x.total)}
  return {kind:x.kind,text,stack,sign,device,n:Math.max(1,Math.min(9999,size(x.n)))}
 })
 db.transaction(()=>{
  const c=crashes(db)
  for(const {kind,text,stack,sign,device,n} of rows){
   const s=c.signs[sign]??={kind,text,stack,times:0,reports:0,first:at,last:at,versions:[],screens:[]}
   s.times+=n;s.reports++;s.last=at;s.text=text;s.stack=stack
   const seen=(l:string[],v:string)=>v&&!l.includes(v)?[v,...l].slice(0,6):l
   s.versions=seen(s.versions,device.version);s.screens=seen(s.screens,device.screen)
   c.recent.unshift({at,sign,n,...device})
   // 满了先丢最少见、最久远的，灌进来的杂讯便挤不走常见的真错
   const all=Object.entries(c.signs)
   if(all.length>SIGNS)delete c.signs[all.filter(([k])=>k!==sign).sort(([,a],[,b])=>a.reports-b.reports||a.last-b.last)[0][0]]
  }
  c.recent=c.recent.slice(0,RECENT)
  db.put('ops:crash',c)
 })
}

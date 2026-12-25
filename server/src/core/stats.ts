// 留存与漏斗：每日一条汇总数，不记是谁。是否当日首次来、哪天建的城，都从角色已有的 seen 与 createdAt 推得，不另存明细。
import type {Storage} from './storage.ts'
import {DAY,type Amounts} from './config.ts'
import type {Player} from './model.ts'

export type Day={fresh:number,active:number,back1:number,back7:number,online:number,battles:number,draws:number,steps:Amounts}
export const KEEP=400
// 关键步骤，取终身计数首次由无到有；chapterN 为首个赛季里走到第 N 章
export const steps=['fixKeep','collect','chapter2','draw','team','stage','chapter3','enter','camp','gather','chapter4','chapter5','join','chapter6','rally','chapter9']
const index=(t:number)=>Math.floor((t+8*3600000)/DAY) // 以北京时间分日
export const dayKey=(t:number)=>new Date(index(t)*DAY).toISOString().slice(0,10)
export const chapter=(p:Player,quests:{id:string,chapter:number}[])=>quests[p.quests.length]?.chapter??0
export const blank=():Day=>({fresh:0,active:0,back1:0,back7:0,online:0,battles:0,draws:0,steps:{}})
export const day=(db:Storage,t:number)=>db.get<Day>('stats:'+dayKey(t))

export function tally(db:Storage,t:number,fn:(d:Day)=>void){
 const k='stats:'+dayKey(t),old=db.get<Day>(k),d=old??blank()
 if(!old){
  if(db.get('stats-since')===undefined)db.put('stats-since',t)
  const edge='stats:'+dayKey(t-KEEP*DAY)
  for(const x of db.keys('stats:'))if(x<edge)db.remove(x)
 }
 fn(d);db.put(k,d)
}
// 统计启用之前建的城不计入新增、留存与步骤，免得比例失真
const counted=(db:Storage,p:Player,t:number)=>p.createdAt>=(db.get<number>('stats-since')??t)

export function visit(db:Storage,p:Player,t:number,born:boolean){
 const gap=t-p.seen,first=born||index(p.seen)!==index(t)
 if(!first&&!(gap>0&&gap<=60000))return
 tally(db,t,d=>{
  if(first)d.active++
  if(born)d.fresh++
  else if(gap>0&&gap<=60000)d.online+=gap
 })
 if(!first||born||!counted(db,p,t))return
 const age=index(t)-index(p.createdAt)
 if(age===1||age===7)tally(db,p.createdAt,d=>{d[age===1?'back1':'back7']++})
}
// 行事前先记下各项有无，行事后比对
export function mark(p:Player,quests:{id:string,chapter:number}[]){
 const at=(k:string)=>k.startsWith('chapter')?p.season===1&&(chapter(p,quests)||99)>=Number(k.slice(7)):(p.lifetime[k]??0)>0
 const had=steps.filter(at),draws=p.lifetime.draw??0
 return (db:Storage,t:number)=>{
  const now=steps.filter(k=>at(k)&&!had.includes(k)&&counted(db,p,t)),n=(p.lifetime.draw??0)-draws
  if(now.length||n)tally(db,t,d=>{d.draws+=n;for(const k of now)d.steps[k]=(d.steps[k]??0)+1})
 }
}

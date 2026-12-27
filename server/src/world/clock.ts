// 世界BOSS与同盟狩猎的时刻：按北京时间的现实时刻，不随区服倍率。只依赖配置，供存档模型直接取用
import {BEIJING_OFFSET,DAY,beijingDay,cfg} from '../core/config.ts'
import type {Point} from '../core/hex.ts'
import type {Army} from '../battle/battle.ts'

const HOUR=3600000,B=cfg.alliance.boss,BOSS=B.hours*HOUR,HUNT=cfg.alliance.hunt.hours*HOUR
const midnight=(t:number)=>beijingDay(t)*DAY-BEIJING_OFFSET
// by 为攻击时所在同盟各自打出的伤害，joined 为攻击时所在同盟各自的攻击次数（零伤害也记）；at 为达到当前累计之时，名次并列时先到者在前
export type Hit={n:number,at:number,name:string,allianceId:string|null,alliance:string,times:number,by:Record<string,number>,joined?:Record<string,number>}
export type Boss=Point&{id:string,spot:string,name:string,level:number,hp:number,max:number,killedAt:number,settled:boolean,hits:Record<string,Hit>}
// over 为本轮已收场：此后图上不再有 BOSS，只留记录待查
export type BossCycle={id:string,start:number,end:number,list:Boss[],over?:boolean,awarded?:Record<string,string[]>}
// weak 为克制它的营，strong 为它所克的营
export type Prey=Point&{id:string,tier:string,name:string,level:number,weak:string,strong:string,waves:Army[],hp:number,max:number,joined:string[]}
export type HuntBatch={id:string,start:number,end:number,list:Record<string,Prey>}
export const dateOf=(t:number)=>new Date(t+BEIJING_OFFSET).toISOString().slice(0,10)
// 不晚于 t 的最近一次开场
export const cycleStart=(t:number)=>{const s=midnight(t)+B.start*HOUR;return s>t?s-DAY:s}
export const cycleSpan=BOSS
export const blankBoss=(now:number):BossCycle=>{const s=cycleStart(now)-DAY;return {id:'',start:s,end:s+BOSS,list:[],over:true}}
// 狩猎批次自北京时间零点起算；一日除不尽时，末一批到零点为止
export const batchStart=(t:number)=>{const m=midnight(t);return m+Math.floor((t-m)/HUNT)*HUNT}
export const batchEnd=(s:number)=>Math.min(s+HUNT,midnight(s)+DAY)
export const batchId=(s:number)=>new Date(s+BEIJING_OFFSET).toISOString().slice(0,13).replace('T','-')
export const blankHunt=(now:number):HuntBatch=>{const s=batchStart(now);return {id:'',start:s-HUNT,end:s,list:{}}}

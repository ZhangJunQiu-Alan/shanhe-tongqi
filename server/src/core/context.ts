import type {Storage} from './storage.ts'
import {cfg,values,check,type Amounts} from './config.ts'
import {uid,ms,helpJobs,refit,seasonEnd,type Realm,type Player,type Mail,type MailKind,type Clash} from './model.ts'
import {capacity,cityView,settle,teamCap} from '../city/economy.ts'
import type {Report} from '../battle/battle.ts'
import {code} from '../city/corps.ts'
import {key,type Point} from './hex.ts'
import {deadline} from '../alliance/trend.ts'
import {tally} from './stats.ts'
import {appraise,playerPower} from '../heroes/power.ts'
import {mailBadge,mailHeader,publicPlayer,trimMail} from '../social/mail.ts'
import {dayEnd} from '../alliance/league.ts'
import {drain} from '../alliance/log.ts'
import {aided,convert,drainPurse} from '../alliance/ledger.ts'
import {bossWake} from '../world/boss.ts'
import {huntWake} from '../world/hunt.ts'
import type {ScoutReport} from '../world/scout.ts'
import {appearance,expire as expireCosmetics,schedule} from '../alliance/cosmetics.ts'

// near 有值时，只发给 to 中的人和正在看这片地方的人
export type Push={push:string,data:unknown,to:string[],near?:Point[],mates?:string[]}
export function nextWake(w:Realm){
 const phase=cfg.season.phases[w.phase+1]
 let next=phase?w.start+ms(w,86400*(phase.day-1)):seasonEnd(w)
 for(const m of values(w.marches))if(m.status!=='stationed'&&m.status!=='waiting')next=Math.min(next,m.hush?m.start:m.end)
 for(const r of values(w.rallies))next=Math.min(next,r.end)
 for(const b of values(w.builds))if(b.end)next=Math.min(next,b.end)
 for(const h of values(w.holds))if(h.end)next=Math.min(next,h.end)
 for(const a of values(w.alliances))for(const x of values(a.research))next=Math.min(next,x.end)
 for(const x of values(w.cities))if(x.project?.end)next=Math.min(next,x.project.end)
 next=Math.min(next,dayEnd(w),w.upkeepAt||Infinity)
 for(const x of w.pacts)if(x.state==='ending')next=Math.min(next,x.end)
 for(const x of w.wars)next=Math.min(next,x.end)
 return Math.min(next,w.cosmeticDue?.[0]?.at??Infinity,w.sitesAt,deadline(w),bossWake(w),huntWake(w))
}
export class Context {
 db:Storage
 w:Realm
 now:number
 players=new Map<string,Player>()
 pushes:Push[]=[]
 battles=0
 sitesChanged=false
 clashes=new Map<string,Clash>()
 online:(realmId:string,id:string)=>boolean
 constructor(db:Storage,w:Realm,t:number,online:(realmId:string,id:string)=>boolean=()=>false){this.db=db;this.w=w;this.now=t;this.online=online}
 exists(id:string){return this.players.has(id)||!!this.db.get('player:'+id)}
 player(id:string){
  let p=this.players.get(id)
  if(!p){
   p=this.db.get<Player>('player:'+id)
   check(p&&p.realmId===this.w.id,'角色不存在')
   refit(p,this.w);trimMail(p);convert(this,p)
   this.players.set(id,p)
  }
  expireCosmetics(this,p)
  settle(p,this.w,this.now);aided(this,p)
  return p
 }
 // 他人战力只给总数，取最近一次结算；有战力之前就不再上线的，当场补算
 might(id:string){
  const r=this.w.roster[id]
  if(!r)return 0
  if(r.power===undefined){const p=this.players.get(id)??this.db.get<Player>('player:'+id);r.power=p?playerPower(refit(p,this.w),this.w).total:0}
  return r.power
 }
 push(push:string,data:unknown,to=Object.keys(this.w.roster)){
  this.pushes.push({push,data,to})
 }
 // 地图上的动静：当事人必达，其余只给看得见的人
 local(push:string,data:unknown,near:Point[],to:(string|null|undefined)[]=[],mates?:string[]){
  for(const pt of near)to.push(this.w.homes[key(pt)],this.w.holds[key(pt)]?.playerId)
  this.pushes.push({push,data,near,...(mates?{mates}:{}),to:[...new Set(to.filter(id=>typeof id==='string'))]})
 }
 // 天下大事：全区可见的大动静
 chronicle(text:string){
  const x={at:this.now,text}
  this.w.chronicle.unshift(x)
  if(this.w.chronicle.length>60)this.w.chronicle.length=60
  this.push('chronicle',x)
 }
 mail(p:Player,title:string,text:string,rewards:Amounts={},kind?:MailKind,payload?:ScoutReport){
  const mail:Mail={id:uid(),at:this.now,title,text,rewards:{...rewards},read:false,claimed:false,...(kind?{kind}:{}),...(payload?{payload}:{})}
  p.mail.unshift(mail)
  trimMail(p,true)
  this.push('mail.new',{...mailHeader(mail),badge:mailBadge(p),...(Object.keys(p.mailReserve).length?{reserve:true}:{})},[p.id])
  return mail
 }
 // 离线也要知道的急报，由手机在后台来取
 alert(p:Player,text:string,...args:(string|number)[]){
  p.alerts.unshift({at:this.now,text,args});p.alerts.length=Math.min(p.alerts.length,20)
 }
 // extra 并入战报摘要，如副本推演者标 sim
 report(p:Player,title:string,b:Report,side=0,extra:{sim?:true}={}){
  if(!side)this.battles++ // 守方另有一份，不重复计
  // result 为攻方视角；won 为收信人视角
  const won=side===0||b.result==='draw'?b.result:b.result==='win'?'loss':'win'
  const count=(s:number)=>b.losses.filter(l=>l.id.startsWith(s+'-')).reduce((n,l)=>n+l.lost,0)
  const meta={id:uid(),at:this.now,title,result:b.result,won,lost:count(side),killed:count(1-side),foe:b.sides[1-side][0]?.heroId??null,arms:[side,1-side].map(s=>b.sides[s].map(code).join()),...extra}
  const report={...b,...meta,side}
  this.db.put('report:'+p.id+':'+meta.id,report)
  p.reports.unshift(meta)
  if(p.reports.length>100)this.db.remove('report:'+p.id+':'+p.reports.pop()!.id)
  this.push('report.new',meta,[p.id])
  return report
 }
 flush(){
  if(this.battles)tally(this.db,this.now,d=>{d.battles+=this.battles})
  for(const [id,p] of this.players){
   p.caps={teams:teamCap(p,this.w),store:capacity(p,this.w)}
   p.away=values(this.w.marches).filter(m=>m.playerId===p.id).map(m=>m.teamId)
   p.city=cityView(p,this.w)
   appraise(p,this.w)
   this.db.put('player:'+id,p)
   const cosmeticAt=this.w.roster[id]?.cosmeticAt
   this.w.roster[id]={name:p.name,merit:p.merit,allianceId:p.allianceId,shield:p.protectedUntil,power:p.power!.total,seen:p.seen,keep:p.buildings.keep,skin:p.skin??'',help:helpJobs(p),hero:Object.keys(p.power!.heroes)[0],...appearance(p,this.now),cosmeticAt}
   schedule(this.w,p)
   this.push('player.update',publicPlayer(p,this.now),[id])
  }
  drain(this);drainPurse(this)
  this.db.put('realm:'+this.w.id,this.w,nextWake(this.w),!this.sitesChanged)
  return this.pushes
 }
}

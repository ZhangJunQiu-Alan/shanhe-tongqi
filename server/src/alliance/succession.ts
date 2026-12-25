import {cfg,values} from '../core/config.ts'
import {effect} from '../city/economy.ts'
import {ms,type Player,type Realm,type Alliance} from '../core/model.ts'
import type {Context} from '../core/context.ts'

const order=['deputy','officer','member'],S=cfg.logistics.succession
const delay=(w:Realm)=>Math.max(ms(w,S.gameHours*3600),S.realHours*3600000)
function vacancy(w:Realm,a:Alliance){
 const leader=Object.keys(a.roles).find(id=>a.roles[id]==='leader')
 if(!leader)return
 const seen=w.roster[leader]?.seen
 if(seen===undefined)return
 const active=Object.keys(a.roles).filter(id=>order.includes(a.roles[id])&&(w.roster[id]?.seen??-1)>seen)
 if(active.length)return {leader,at:seen+delay(w),active}
}
export function successionWake(w:Realm){
 let next=Infinity
 for(const a of values(w.alliances))next=Math.min(next,vacancy(w,a)?.at??Infinity)
 return next
}
export function succession(c:Context){
 const w=c.w
 for(const a of values(w.alliances)){
  for(const id of Object.keys(a.roles)){
   const entry=w.roster[id]
   if(entry&&entry.seen===undefined){
    const p=c.db.get<Player>('player:'+id)
    if(p)entry.seen=p.seen??p.updatedAt
   }
  }
  const x=vacancy(w,a)
  if(!x||x.at>c.now)continue
  const merit=(id:string)=>c.players.get(id)?.merit??w.roster[id].merit
  const id=x.active.sort((u,v)=>order.indexOf(a.roles[u])-order.indexOf(a.roles[v])||merit(v)-merit(u)||(w.roster[v].power??0)-(w.roster[u].power??0)||u.localeCompare(v))[0]
  const successor=c.player(id),former=c.player(x.leader)
  a.roles[former.id]='deputy';a.roles[id]='leader';a.capacity=effect(successor,'embassy').members
  const members=Object.keys(a.roles)
  for(const member of members)c.mail(c.player(member),'盟主继任',`${former.name}长时间未上线，${successor.name}已接任盟主，${former.name}改任副盟主。`)
  c.push('alliance.update',a,members)
 }
}

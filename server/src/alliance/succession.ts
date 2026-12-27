// 盟主继任：盟主连续不在线满期后，最先上线的副盟主即刻继任。上线时另起事务办完，不随其后请求成败，也不靠定时器
import {cfg} from '../core/config.ts'
import type {Alliance,Player} from '../core/model.ts'
import type {Context} from '../core/context.ts'
import {log} from './log.ts'

// 现实时长，不随区服倍率
const delay=cfg.logistics.succession.hours*3600000
// 最后在线：取最近一次请求与 seen:<角色> 所记（恢复会话、心跳、断线）中较晚者
function lastSeen(c:Context,id:string){
 const r=c.w.roster[id],p=r?.seen===undefined?c.players.get(id)??c.db.get<Player>('player:'+id):undefined
 const seen=r?.seen??(p?p.seen??p.updatedAt:undefined),beat=c.db.get<number>('seen:'+id)
 return seen===undefined?beat:Math.max(seen,beat??0)
}
export function succeed(c:Context,p:Player){
 const w=c.w,a=p.allianceId?w.alliances[p.allianceId]:undefined
 if(!a||a.roles[p.id]!=='deputy')return false
 const leader=Object.keys(a.roles).find(id=>a.roles[id]==='leader')
 if(!leader)return false
 const seen=lastSeen(c,leader)
 if(seen===undefined||c.now<seen+delay||c.online(w.id,leader))return false
 const former=c.player(leader),role=cfg.alliance.succession.former
 a.roles[p.id]='leader';a.roles[leader]=role
 a.stewards=a.stewards.filter(id=>id!==leader&&id!==p.id)
 log(c,a,'event',{kind:'succeed',by:p.id,to:leader,id:role})
 const members=Object.keys(a.roles),as=cfg.labels[role as keyof typeof cfg.labels]??role
 for(const id of members)c.mail(c.player(id),'盟主继任',`${former.name}长时间未上线，${p.name}接任盟主，${former.name}改任${as}。`)
 c.push('alliance.update',a,members)
 return true
}
// 盟主注销：副盟主先接，无副盟主者按 succession.erase 次序，同职取功勋高者
export function handover(c:Context,a:Alliance,from:Player){
 const w=c.w,order=['deputy',...cfg.alliance.succession.erase],at=(id:string)=>{const i=order.indexOf(a.roles[id]);return i<0?order.length:i}
 const heir=Object.keys(a.roles).filter(id=>id!==from.id).sort((x,y)=>at(x)-at(y)||(w.roster[y]?.merit??0)-(w.roster[x]?.merit??0))[0]
 if(!heir)return
 a.roles[heir]='leader';a.roles[from.id]='member'
 a.stewards=a.stewards.filter(id=>id!==heir&&id!==from.id)
 log(c,a,'event',{kind:'role',by:from.id,to:heir,id:'leader'})
 const name=c.player(heir).name
 for(const id of Object.keys(a.roles))if(id!==from.id)c.mail(c.player(id),'盟主继任',`${from.name}已注销角色，${name}接任盟主。`)
}

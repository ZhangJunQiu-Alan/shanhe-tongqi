import {unschedule} from '../alliance/cosmetics.ts'
// 登录凭据只存散列。
import {createHash,randomBytes,scrypt,timingSafeEqual} from 'node:crypto'
import type {Storage} from '../core/storage.ts'
import {cfg,check,values} from '../core/config.ts'
import {release} from '../world/estate.ts'
import type {Context} from '../core/context.ts'
import type {Player} from '../core/model.ts'
import {key} from '../core/hex.ts'
import {nameKey,wellNamed} from './names.ts'
import {leave} from '../alliance/alliance.ts'
import {dropPurse} from '../alliance/ledger.ts'
import {handover} from '../alliance/succession.ts'
import {wipeLetters} from '../social/social.ts'
import {showNode,stopGathering} from '../world/nodes.ts'
import {remove,returnHome} from '../world/march.ts'
import {cancelRally} from '../world/rally.ts'

export type Account={id:string,username?:string,password?:string,device?:string,secretHash?:string,tokenHash?:string,roles:Record<string,string>,last:string}
type Device={id:string,realmId:string,secretHash:string,tokenHash:string}
export const hash=(key:string)=>createHash('sha256').update(key).digest('hex')
export const random=()=>randomBytes(32).toString('base64url')
export const credentialsError='用户名或密码错误'

export function username(value:unknown){
 return wellNamed(value)
}
export const usernameKey=(name:string)=>'username:'+nameKey(name)
// 别人的用户名不可拿来作角色名
export function reserved(db:Storage,a:Account,name:string){
 const id=db.get<string>(usernameKey(name))
 check(!id||id===a.id,'该名称已被其他玩家使用','TAKEN')
}
export function password(value:unknown){
 check(typeof value==='string'&&value.isWellFormed()&&[...value].length>=8&&[...value].length<=64,'密码须为 8–64 个字符')
 return value
}
function derive(value:string,salt:string){
 return new Promise<Buffer>((resolve,reject)=>scrypt(value,salt,32,(error,key)=>error?reject(error):resolve(key)))
}
export async function seal(value:string){
 const salt=randomBytes(16).toString('hex')
 return salt+':'+(await derive(value,salt)).toString('hex')
}
const dummy='0'.repeat(32)+':'+'0'.repeat(64)
export async function verify(value:string,stored=dummy){
 const [salt,key]=stored.split(':')
 return timingSafeEqual(await derive(value,salt),Buffer.from(key,'hex'))&&stored!==dummy
}
export const load=(db:Storage,id:string)=>db.get<Account>('account:'+id)
export const save=(db:Storage,a:Account)=>db.put('account:'+a.id,a)
export function refitAccount(db:Storage,device:string){
 const entry=db.get<string|Device>(device)
 if(typeof entry==='string')return load(db,entry)
 if(!entry)return
 const a:Account={id:entry.id,device,secretHash:entry.secretHash,tokenHash:entry.tokenHash,roles:{[entry.realmId]:entry.id},last:entry.realmId}
 save(db,a);db.put(device,a.id)
 db.put('token:'+entry.tokenHash,a.id)
 const code=db.get<string>('codeof:'+entry.id)
 if(code)db.remove(code)
 db.remove('codeof:'+entry.id);db.remove('owner:'+entry.id)
 return a
}
export function byToken(db:Storage,tokenHash:string){
 const entry=db.get<string|Pick<Device,'id'|'realmId'>>('token:'+tokenHash)
 if(typeof entry==='string')return load(db,entry)
 if(entry){
  const device=db.get<string>('owner:'+entry.id)
  if(device)return refitAccount(db,device)
 }
}
export function rotate(db:Storage,a:Account){
 if(a.tokenHash)db.remove('token:'+a.tokenHash)
 const token=random()
 a.tokenHash=hash(token);db.put('token:'+a.tokenHash,a.id);save(db,a)
 return token
}
export function bind(db:Storage,a:Account,name:string,digest:string){
 const k=usernameKey(name)
 check(!db.get(k),'用户名已被使用','TAKEN')
 if(a.device)db.remove(a.device)
 delete a.device;delete a.secretHash
 a.username=name;a.password=digest;db.put(k,a.id)
 return rotate(db,a)
}
export function removeAccount(db:Storage,a:Account){
 for(const k of [a.device,a.username&&usernameKey(a.username),a.tokenHash&&'token:'+a.tokenHash,'account:'+a.id])if(k)db.remove(k)
}
// 注销：让出盟主之位，移除主城与城寨，抹去角色与战报，不可恢复
export function erase(c:Context,p:Player){
 const w=c.w
 const marches=values(w.marches).filter(m=>m.playerId===p.id)
 check(marches.every(m=>m.status!=='waiting'),'请先召回全部队伍')
 // 已出发的集结：发起者注销则全军折返，参与者注销只撤自己一路
 for(const r of values(w.rallies)){
  if(r.leader===p.id){cancelRally(c,r);continue}
  // 只动注销者在其中的集结；狩猎一人也成行
  if(!r.marchIds.some(id=>w.marches[id]?.playerId===p.id))continue
  r.marchIds=r.marchIds.filter(id=>w.marches[id]?.playerId!==p.id)
  if(r.marchIds.length<(r.kind==='hunt'?1:cfg.alliance.rally.min)&&r.depart<=c.now)cancelRally(c,r)
 }
 for(const m of marches){
  const working=m.status==='working'
  if(working)stopGathering(c,m)
  remove(c,m)
  if(working)showNode(c,m.to,p.id)
 }
 const a=p.allianceId?w.alliances[p.allianceId]:null
 if(a){
  const rest=Object.keys(a.roles).filter(id=>id!==p.id)
  if(a.roles[p.id]==='leader'&&rest.length)handover(c,a,p)
  leave(c,a,p.id)
 }
 for(const pt of [...values(w.holds).filter(h=>h.playerId===p.id),...(p.home?[p.home]:[])]){
  const k=key(pt)
  for(const m of values(w.marches))if(m.status==='stationed'&&key(m.to)===k)returnHome(c,m)
  delete w.homes[k];delete w.holds[k]
  c.local('map.update',{q:pt.q,r:pt.r,home:null,hold:null},[pt])
 }
 wipeLetters(c,p)
 for(const id of Object.keys(w.roster))if(id!==p.id&&c.exists(id)){
  const x=c.player(id)
  x.friends=x.friends.filter(y=>y!==p.id);if(x.blocked)x.blocked=x.blocked.filter(y=>y!==p.id)
  // 宗主已去，其盟也不在了，便解除臣服
  if(x.vassal?.by===p.id&&!w.alliances[x.vassal.allianceId??''])release(c,x)
 }
 for(const x of values(w.alliances)){x.applications=x.applications.filter(id=>id!==p.id);delete x.asked[p.id];delete x.ledger[p.id]}
 w.arena=w.arena.filter(id=>id!==p.id)
 for(const list of values(w.chat))for(let i=list.length-1;i>=0;i--)if(list[i].playerId===p.id)list.splice(i,1)
 for(const k of ['player:'+p.id,'seen:'+p.id,'op:'+p.id,...c.db.keys('op:'+p.id+':'),...c.db.keys('report:'+p.id+':')])c.db.remove(k)
 dropPurse(c,p.id)
 unschedule(w,p.id)
 if(w.boss.awarded)delete w.boss.awarded[p.id]
 c.players.delete(p.id);delete w.roster[p.id]
}

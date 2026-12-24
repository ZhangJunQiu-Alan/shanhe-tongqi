// 账号：换机迁移与注销。登录凭据只存散列。
import {createHash,randomBytes,randomInt} from 'node:crypto'
import type {Storage} from './storage.ts'
import {check,str,values} from './config.ts'
import type {Context} from './context.ts'
import type {Player} from './model.ts'
import {key} from './hex.ts'
import {leave,wipeLetters} from './social.ts'
import {returnHome} from './world.ts'

export type Account={id:string,realmId:string,secretHash:string,tokenHash:string}
export const hash=(key:string)=>createHash('sha256').update(key).digest('hex')
export const random=()=>randomBytes(32).toString('base64url')
const LETTERS='ABCDEFGHJKMNPQRSTUVWXYZ23456789',LIFE=15*60000
type Code={device:string,until:number}

// 迁移码：十二位，十五分钟内有效，只能用一次；再要一枚则旧码作废
export function issue(db:Storage,id:string,now:number){
 const device=db.get<string>('owner:'+id)
 check(device,'请重新登录后再试')
 const old=db.get<string>('codeof:'+id)
 if(old)db.remove(old)
 const code=Array.from({length:12},()=>LETTERS[randomInt(LETTERS.length)]).join(''),k='code:'+hash(code)
 db.put(k,{device,until:now+LIFE} satisfies Code);db.put('codeof:'+id,k)
 return {code:code.replace(/(.{4})(?=.)/g,'$1-'),seconds:LIFE/1000}
}
// 新设备凭码接管账号，旧设备的凭据随即失效
export function redeem(db:Storage,code:string,device:string,now:number){
 const k='code:'+hash(code.toUpperCase().replace(/[^A-Z0-9]/g,'')),found=db.get<Code>(k)
 check(found&&found.until>now,'迁移码无效或已过期','AUTH')
 const account=db.get<Account>(found.device)
 check(account,'迁移码无效或已过期','AUTH')
 const to='device:'+hash(device)
 check(!db.get(to),'此设备已有账号，请重试','AUTH')
 db.remove(k);db.remove('codeof:'+account.id);db.remove(found.device);db.remove('token:'+account.tokenHash)
 return {account,to}
}
// 注销：让出盟主之位，归还土地，抹去角色与战报，不可恢复
export function erase(c:Context,p:Player,name:unknown){
 const w=c.w
 check(str(name,16)===p.name,'请输入当前名号以确认')
 for(const m of values(w.marches).filter(m=>m.playerId===p.id)){
  check(m.status!=='waiting','请先召回全部队伍')
  delete w.marches[m.id]
  c.local('march.update',{...m,status:'done',end:c.now},[m.from,m.to])
 }
 const a=p.allianceId?w.alliances[p.allianceId]:null
 if(a){
  const rest=Object.keys(a.roles).filter(id=>id!==p.id)
  if(a.roles[p.id]==='leader'&&rest.length){
   const rank=['deputy','officer','member']
   a.roles[rest.sort((x,y)=>rank.indexOf(a.roles[x])-rank.indexOf(a.roles[y])||w.roster[y].merit-w.roster[x].merit)[0]]='leader'
   a.roles[p.id]='member'
  }
  leave(c,a,p.id)
 }
 for(const pt of [...p.lands,...(p.home?[p.home]:[])]){
  const k=key(pt)
  for(const m of values(w.marches))if((m.status==='stationed'||m.status==='working')&&key(m.to)===k)returnHome(c,m)
  delete w.owners[k];delete w.truce[k];delete w.homes[k];delete w.builds[k];delete w.holds[k]
  c.local('map.update',{...pt,owner:null,home:null,build:null,hold:null},[pt])
 }
 wipeLetters(c,p)
 for(const x of values(w.alliances))x.applications=x.applications.filter(id=>id!==p.id)
 w.arena=w.arena.filter(id=>id!==p.id)
 for(const list of values(w.chat))for(let i=list.length-1;i>=0;i--)if(list[i].playerId===p.id)list.splice(i,1)
 const device=c.db.get<string>('owner:'+p.id),account=device&&c.db.get<Account>(device)
 if(account)c.db.remove('token:'+account.tokenHash)
 const code=c.db.get<string>('codeof:'+p.id)
 for(const k of [device,code,'owner:'+p.id,'codeof:'+p.id,'player:'+p.id,...c.db.keys('report:'+p.id+':')])if(k)c.db.remove(k)
 c.players.delete(p.id);delete w.roster[p.id]
}

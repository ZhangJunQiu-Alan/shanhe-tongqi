// 行囊：道具的用法与预览。先逐条查验，再扣一份、生效；任何一条不合，整笔作罢。
import {byId,cfg,check,integer,own,str,values,type Amounts,type Data} from './config.ts'
import {ms,type Player,type Realm} from './model.ts'
import {capacity,earn} from './economy.ts'
import {vigor} from './heroes.ts'
import {clean} from './moderation.ts'
import {coordinate} from './social.ts'
import {berth,landing,resettle,shielded,stuck,wallMax,wallNow} from './estate.ts'
import {foul,hasten,withdraw} from './world.ts'
import type {Point} from './hex.ts'
import type {Context} from './context.ts'

const T=cfg.war.truce,HOUR=3600
type Item=typeof cfg.items[number]
// 初次定名无须更名帖
const unnamed=(p:Player)=>/^城主[0-9a-f]{6}$/.test(p.name)
function spend(p:Player,id:string,n=1){
 check((p.bag[id]??0)>=n,'行囊中此物不足','COST')
 p.bag[id]-=n
 if(!p.bag[id])delete p.bag[id]
}
export const nameKey=(name:string)=>name.normalize('NFKC').toLowerCase()
export function roleName(w:Realm,name:unknown){
 check(typeof name==='string','请输入 2–8 个汉字、字母或数字')
 const to=name.normalize('NFKC').trim()
 check([...to].length>=2&&[...to].length<=8,'请输入 2–8 个汉字、字母或数字')
 clean(to)
 check(/^[\p{L}\p{N}]+$/u.test(to),'请输入 2–8 个汉字、字母或数字')
 check(!/^城主[0-9a-f]{6}$/i.test(to)&&!values(w.roster).some(p=>nameKey(p.name)===nameKey(to)),'该区已有同名角色','TAKEN')
 return to
}
export function rename(w:Realm,p:Player,name:unknown,free=unnamed(p)){
 check(typeof name!=='string'||nameKey(name.trim())!==nameKey(p.name),'与原来的名号相同')
 const to=roleName(w,name)
 if(!free)spend(p,'rename')
 p.name=to
}
export const chest=(p:Player,x:Item)=>x.value!*(1+p.buildings.keep)
// 还差多少份方满；一份也用不上时不让白费
const fits=(lack:number,each:number,n:number,full:string)=>{check(lack>0,full);check(n<=Math.ceil(lack/each),'用不了这么多')}
function site(c:Context,p:Player,id:string,d:Data):{to:Point|null,why:string|null}{
 const at=d.q===undefined&&d.r===undefined?null:coordinate(d)
 if(id!=='move_any')return berth(c.w,p,id==='move_ally',at)
 check(at,'请先在舆图上择定一处')
 return {to:at,why:landing(c.w,p,at)}
}
export function item(c:Context,p:Player,type:string,d:Data){
 const w=c.w,now=c.now,x=byId(cfg.items,d.itemId),{id}=x
 if(type==='item.plan'){
  check(x.kind==='move'&&p.home,'请先迁入出生州')
  const {to,why}=site(c,p,id,d)
  // 寻野随缘而定，此刻只告知能否成行
  return {stuck:stuck(c,p),why,to:id==='move_wild'?null:to}
 }
 const n=integer(d.count??1,1,99)
 check(n===1||x.batch,'此物一次只能用一份')
 spend(p,id,n)
 const out:Data={}
 switch(x.kind){
 case 'truce':{
  check(p.home,'请先迁入出生州')
  check(!values(w.marches).some(m=>m.playerId===p.id&&foul(w,p,m)),'仍有队伍正在进犯或侦察他人，不可免战')
  check(now>=p.truceAt,'方经战事或刚刚止息，稍候方可再挂免战牌')
  const base=Math.max(now,p.protectedUntil),from=shielded(p,now)||p.shield&&p.shield.until>now?p.shield!.from:base,until=base+ms(w,x.hours!*HOUR)
  check(until-from<=ms(w,T.cap*HOUR),`连续免战至多${T.cap}小时`)
  p.shield={from,until};p.protectedUntil=until
  c.local('map.update',{...p.home,shield:until},[p.home],[p.id]);break
 }
 case 'move':{
  const {to,why}=site(c,p,id,d),bar=stuck(c,p)
  check(!bar,bar??'');check(to&&!why,why??'')
  resettle(c,p,to);out.home=to;break
 }
 case 'march':out.march=(id==='haste'?hasten:withdraw)(c,p,str(d.marchId));break
 case 'supply':{
  if(id==='stamina'){
   fits(cfg.rules.staminaCap-p.stamina,x.value!,n,'体力已满')
   p.stamina=Math.min(cfg.rules.staminaCap,p.stamina+x.value!*n);break
  }
  const V=cfg.rules.vigor,team=d.teamId===undefined?null:own(p.teams,str(d.teamId))
  check(team?d.heroId===undefined:d.heroId!==undefined,'请选一队或一将')
  const ids=team?team.heroIds:[str(d.heroId)],each=x.value!*(team?1:2)
  const lack=Math.max(...ids.map(h=>V.cap-vigor(w,own(p.heroes,h),now)))
  fits(lack,each,n,'武将体力已满')
  for(const h of ids){const o=p.heroes[h];if((o.rest??0)>now)o.rest=Math.max(now,o.rest!-each*n*ms(w,V.seconds))}
  break
 }
 case 'buff':{
  const k=id as 'yield'|'drill'|'veil',until=Math.max(now,p.buffs[k]??0)+n*ms(w,x.hours!*HOUR)
  check(until-now<=ms(w,cfg.war.buffCap*HOUR),`同一增益至多积存${cfg.war.buffCap}小时`)
  p.buffs[k]=until;break
 }
 case 'wall':{
  const max=wallMax(p),hp=wallNow(w,p,now),each=Math.ceil(max*x.percent!/100)
  fits(max-hp,each,n,'城防完好，无须修葺')
  p.wall={hp:Math.min(max,hp+each*n),at:now};out.wall=p.wall;break
 }
 default:{
  if(id==='rename'){p.bag.rename=(p.bag.rename??0)+1;rename(w,p,d.name,false);break}
  const each=chest(p,x),rewards:Amounts={[x.resource!]:each*n}
  fits(capacity(p,w)-p.resources[x.resource!],each,n,'仓库已满，先用去一些再开')
  earn(p,w,rewards);out.rewards=rewards
 }
 }
 return {player:p,...out}
}

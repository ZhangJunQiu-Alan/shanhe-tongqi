import {randomInt} from 'node:crypto'
import {byId,cfg,check,integer,own,str,sum,values,type Data,type Amounts} from '../core/config.ts'
import {ms,newHero,type Realm,type Player,type Team} from '../core/model.ts'
import {need,effect,pay,record,teamCap} from '../city/economy.ts'
import {choose} from '../city/corps.ts'
import {gear,talent,wear} from './gear.ts'
import {key} from '../core/hex.ts'

// roll 取 0–999。先看运气，再看保底：保底只抬到该品，不顶替更高的手气
const ranks=cfg.gacha.ranks.map(r=>r.id)
type Pool=typeof cfg.pools[number]
export function rarity(pity:Amounts,roll:number,{rates,pity:limits}:{rates:Amounts,pity:Amounts}=cfg.gacha){
 let rank=0,edge=0
 for(let i=ranks.length-1;i>0;i--){
  edge+=Math.round(rates[ranks[i]]*10)
  if(roll<edge){rank=i;break}
 }
 for(const q in limits)if((pity[q]??0)+1>=limits[q])rank=Math.max(rank,ranks.indexOf(q))
 for(const q in limits)pity[q]=rank>=ranks.indexOf(q)?0:(pity[q]??0)+1
 return ranks[rank]
}
export const fated=(week:number)=>cfg.gacha.fated[week%cfg.gacha.fated.length]
// 得一位武将：初见入册，重逢升星，星满化魂
export function recruit(p:Player,heroId:string){
 const {quality}=byId(cfg.heroes,heroId),old=p.heroes[heroId]
 if(!old){p.heroes[heroId]=newHero();return {heroId,quality,duplicate:false,stars:0,shards:0}}
 if(old.stars<cfg.rules.starCap){old.stars++;record(p,'star');return {heroId,quality,duplicate:true,stars:old.stars,shards:0}}
 const shards=cfg.gacha.overflow[quality]
 p.items.shards+=shards
 return {heroId,quality,duplicate:true,stars:old.stars,shards}
}
export function candidates(pool:Pool,quality:string,week:number,roll:number){
 const featured=pool.featured.filter(id=>byId(cfg.heroes,id).quality===quality)
 if(featured.length&&roll<pool.featuredRate)return {ids:featured,featured:true}
 const ids=quality==='天'&&pool.fated.length?pool.fated[week%pool.fated.length]:pool.regular.filter(id=>byId(cfg.heroes,id).quality===quality)
 return {ids,featured:false}
}
function draw(p:Player,d:Data,now:number){
 const n=integer(d.count)
 check((n===1||n===10)&&(d.free===undefined||typeof d.free==='boolean'))
 const pool=byId(cfg.pools,d.pool===undefined?'normal':str(d.pool))
 check(!pool.window||(now>=pool.window.start&&now<pool.window.end),'该招募池暂未开放')
 if(d.free){check(pool.dailyFree&&n===1&&!p.freeUsed,'今日免费招募已用或次数不符');p.freeUsed=true}
 else pay(p,{tokens:n===1?pool.single:pool.ten})
 const pity=pool.id==='normal'?p.pity:(p.poolPity[pool.id]??={})
 const results=Array.from({length:n},()=>{
  const quality=rarity(pity,randomInt(1000),pool)
  const {ids,featured}=candidates(pool,quality,p.week,randomInt(100))
  return {...recruit(p,ids[randomInt(ids.length)]),featured}
 })
 p.items.xp+=effect(p,'hall').drawXp*n
 record(p,'draw',n)
 return {player:p,pool:pool.id,results}
}
export function busy(p:Player,w:Realm,teamId:string){
 return values(w.marches).some(m=>m.playerId===p.id&&m.teamId===teamId)
}
// 武将体力：只记何时恢复满，随时可推算当前值
const V=cfg.rules.vigor
export const vigor=(w:Realm,h:{rest?:number},now:number)=>Math.max(0,Math.floor(V.cap-Math.max(0,(h.rest??0)-now)/ms(w,V.seconds)))
export function tire(p:Player,w:Realm,team:Team,cost:number,now:number){
 for(const id of team.heroIds){
  const h=p.heroes[id]
  check(vigor(w,h,now)>=cost,'武将体力不足')
  h.rest=Math.max(now,h.rest??0)+cost*ms(w,V.seconds)
 }
}
// 在外的队伍只有扎在可补给之处，才能就地补员
export const posted=(p:Player,w:Realm,teamId:string)=>values(w.marches).find(m=>m.playerId===p.id&&m.teamId===teamId&&m.status==='stationed'&&!!m.base&&key(m.base)===key(m.to))
export function ready(p:Player,w:Realm,id:unknown){
 const team=own(p.teams,str(id))
 check(!busy(p,w,team.teamId)&&team.troops.every(n=>n>0),'队伍在外或需要补兵')
 return team
}
// 从预备兵中补满一队，不动别队的人马；与客户端 fill_troops 同法
export function refill(p:Player,team:Team){
 const troop=(h:string)=>byId(cfg.heroes,h).troop,free={...p.troops},cap=effect(p,'keep').unitCap
 for(const t of values(p.teams))if(t!==team)t.heroIds.forEach((h,i)=>{free[troop(h)]-=t.troops[i]})
 team.troops=team.heroIds.map((h,i)=>Math.max(team.troops[i],Math.min(cap,Math.floor(free[troop(h)]/team.heroIds.filter(x=>troop(x)===troop(h)).length))))
}
export const heroBase=(id:string)=>byId(cfg.heroes,id).base
export function checkForms(ids:string[]){
 check(new Set(ids.map(heroBase)).size===ids.length,'同一人物的不同形态不可同队')
}
export function saveTeam(p:Player,w:Realm,d:Data){
 const teamId=typeof d.teamId==='number'?String(integer(d.teamId,1,6)):str(d.teamId,24)
 check(/^[a-zA-Z0-9-]+$/.test(teamId)&&!(teamId in Object.prototype)&&(!busy(p,w,teamId)||!!posted(p,w,teamId)),'队伍编号无效或正在出征')
 const drill=effect(p,'drill')
 const others=values(p.teams).filter(team=>team.teamId!==teamId)
 check(others.length<teamCap(p,w),'请先扩建校场')
 check(Array.isArray(d.heroIds)&&d.heroIds.length===3&&Array.isArray(d.troops)&&d.troops.length===3)
 const heroIds=d.heroIds.map(x=>str(x)),formation=byId(cfg.formations,d.formation).id
 check(new Set(heroIds).size===3&&!others.some(t=>t.heroIds.some(h=>heroIds.includes(h))),'武将不可重复上阵')
 check(!busy(p,w,teamId)||heroIds.join()===p.teams[teamId].heroIds.join(),'在外的队伍不可更换武将')
 checkForms(heroIds)
 const heroes=heroIds.map(id=>{own(p.heroes,id);return byId(cfg.heroes,id)})
 check(!values(p.stations).some(id=>heroIds.includes(id)),'请先在城内撤下驻守武将')
 check(sum(heroes.map(h=>h.command))<=drill.command,'超出统御上限')
 const troops=d.troops.map(n=>integer(n,1,effect(p,'keep').unitCap))
 const branches=choose(p,heroIds,d.branches,p.teams[teamId]),team:Team={teamId,heroIds,formation,troops,...(branches?{branches}:{})}
 const reserve={...p.troops}
 for(const t of [...others,team])t.heroIds.forEach((h,i)=>{
  const troop=byId(cfg.heroes,h).troop
  reserve[troop]-=t.troops[i]
  check(reserve[troop]>=0,'可用兵力不足')
 })
 p.teams[teamId]=team
 record(p,'team')
}
export function heroes(p:Player,w:Realm,type:string,d:Data,now:number){
 if(type==='recruit.draw')return draw(p,d,now)
 if(type==='team.save')saveTeam(p,w,d)
 else if(type.startsWith('equip.'))return gear(p,w,type,d)
 else if(type==='tactic.upgrade'){
  need(p,4)
  const s=byId(cfg.tactics,d.tacticId),level=p.tactics[s.id]??1
  const learned=values(p.heroes).some(h=>h.skills.includes(s.id))||cfg.heroes.some(h=>h.tacticId===s.id&&p.heroes[h.id])
  check(level<s.maxLevel&&learned,'未学习或已满级')
  pay(p,{manual:level*cfg.rules.upgradeManual,coin:level*cfg.rules.upgradeCoin});p.tactics[s.id]=level+1;record(p,'skill')
 }else{
  const id=str(d.heroId),hero=own(p.heroes,id)
  switch(type){
  case 'hero.levelup':{
   check(hero.level<Math.min(cfg.rules.levelCap,p.buildings.keep*5),'已达到当前等级上限')
   pay(p,{xp:hero.level*cfg.rules.levelXp});hero.level++;record(p,'level')
   return {player:p,talentPointsGained:Number(hero.level%cfg.rules.talentEvery===0)}
  }
  case 'hero.starup':{
   check(hero.stars<cfg.rules.starCap,'已满星')
   pay(p,{shards:cfg.rules.starShards*(hero.stars+1)});hero.stars++;record(p,'star');break
  }
  case 'hero.cultivate':
   check(hero.cultivation<cfg.rules.cultivationCap,'修为已满')
   pay(p,{elixir:cfg.rules.cultivationElixir+hero.cultivation});hero.cultivation++;record(p,'cultivate');break
  case 'hero.equip':wear(p,hero,d);break
  case 'hero.talent':talent(p,hero,d);break
  case 'hero.retalent':hero.talents={};break
  case 'tactic.learn':{
   need(p,4)
   const slot=integer(d.slot,0,1),s=byId(cfg.tactics,d.tacticId)
   check(!s.exclusive,'专属战法无法传授')
   check(p.library.includes(s.id),'尚未学习此战法')
   check(slot<=hero.skills.length&&!hero.skills.includes(s.id)&&byId(cfg.heroes,id).tacticId!==s.id,'请依次选择不同战法')
   pay(p,{manual:cfg.rules.learnManual});hero.skills[slot]=s.id;break
  }
  }
 }
 return {player:p}
}

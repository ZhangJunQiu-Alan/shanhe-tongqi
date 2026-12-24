import {randomInt} from 'node:crypto'
import {byId,cfg,check,integer,own,str,sum,values,type Data,type Amounts} from './config.ts'
import {uid,newHero,type Realm,type Player,type Team} from './model.ts'
import {need,effect,pay,record} from './economy.ts'

export function rarity(pity:Amounts,roll:number){
 const {rates,pity:limits}=cfg.gacha
 const top=pity.绝+1>=limits.绝||roll<rates.绝
 const middle=pity.优+1>=limits.优||roll<rates.绝+rates.优
 pity.绝=top?0:pity.绝+1
 pity.优=top||middle?0:pity.优+1
 return top?'绝':middle?'优':'良'
}
function draw(p:Player,d:Data){
 const n=integer(d.count)
 check((n===1||n===10)&&(d.free===undefined||typeof d.free==='boolean'))
 if(d.free){check(n===1&&!p.freeUsed,'今日免费招募已用或次数不符');p.freeUsed=true}
 else pay(p,{tokens:n===1?cfg.gacha.single:cfg.gacha.ten})
 const results=Array.from({length:n},()=>{
  const quality=rarity(p.pity,randomInt(100))
  const pool=cfg.heroes.filter(h=>h.quality===quality)
  const heroId=pool[randomInt(pool.length)].id,duplicate=!!p.heroes[heroId]
  if(duplicate)p.heroes[heroId].copies++
  else p.heroes[heroId]=newHero()
  return {heroId,quality,duplicate}
 })
 p.items.xp+=effect(p,'hall').drawXp*n
 record(p,'draw',n)
 return {player:p,results}
}
export function busy(p:Player,w:Realm,teamId:string){
 return values(w.marches).some(m=>m.playerId===p.id&&m.teamId===teamId)
}
export function ready(p:Player,w:Realm,id:unknown){
 const team=own(p.teams,str(id))
 check(!busy(p,w,team.teamId)&&team.troops.every(n=>n>0),'队伍在外或需要补兵')
 return team
}
export function saveTeam(p:Player,w:Realm,d:Data){
 const teamId=typeof d.teamId==='number'?String(integer(d.teamId,1,6)):str(d.teamId,24)
 check(/^[a-zA-Z0-9-]+$/.test(teamId)&&!(teamId in Object.prototype)&&!busy(p,w,teamId),'队伍编号无效或正在出征')
 const drill=effect(p,'drill')
 const others=values(p.teams).filter(team=>team.teamId!==teamId)
 check(others.length<drill.teams,'请先扩建校场')
 check(Array.isArray(d.heroIds)&&d.heroIds.length===3&&Array.isArray(d.troops)&&d.troops.length===3)
 const heroIds=d.heroIds.map(x=>str(x)),formation=byId(cfg.formations,d.formation).id
 check(new Set(heroIds).size===3&&!others.some(t=>t.heroIds.some(h=>heroIds.includes(h))),'武将不可重复上阵')
 const heroes=heroIds.map(id=>{own(p.heroes,id);return byId(cfg.heroes,id)})
 check(sum(heroes.map(h=>h.command))<=drill.command,'超出统御上限')
 const troops=d.troops.map(n=>integer(n,1,effect(p,'keep').unitCap))
 const team:Team={teamId,heroIds,formation,troops}
 const reserve={...p.troops}
 for(const t of [...others,team])t.heroIds.forEach((h,i)=>{
  const troop=byId(cfg.heroes,h).troop
  reserve[troop]-=t.troops[i]
  check(reserve[troop]>=0,'可用兵力不足')
 })
 p.teams[teamId]=team
 record(p,'team')
}
export function heroes(p:Player,w:Realm,type:string,d:Data){
 if(type==='recruit.draw')return draw(p,d)
 if(type==='team.save')saveTeam(p,w,d)
 else if(type==='equip.forge'){
  need(p,5)
  const recipe=byId(cfg.equipment,d.recipeId)
  check(p.buildings.forge>=recipe.level,'铁匠铺等级不足')
  pay(p,{...recipe.cost,coin:Math.ceil(recipe.cost.coin*(100-effect(p,'forge').forgeBonus)/100)})
  p.equipment.push({id:uid(),recipeId:recipe.id});record(p,'forgeCount')
 }else if(type==='tactic.upgrade'){
  need(p,4)
  const s=byId(cfg.tactics,d.tacticId),level=p.tactics[s.id]??1
  const learned=values(p.heroes).some(h=>h.skills.includes(s.id))||cfg.heroes.some(h=>h.tacticId===s.id&&p.heroes[h.id])
  check(level<s.maxLevel&&learned,'未习得或已满级')
  pay(p,{manual:level*cfg.rules.upgradeManual,coin:level*cfg.rules.upgradeCoin});p.tactics[s.id]=level+1;record(p,'skill')
 }else{
  const id=str(d.heroId),hero=own(p.heroes,id)
  switch(type){
  case 'hero.levelup':
   check(hero.level<Math.min(cfg.rules.levelCap,p.buildings.keep*5),'已达到当前等级上限')
   pay(p,{xp:hero.level*cfg.rules.levelXp});hero.level++;record(p,'level');break
  case 'hero.starup':{
   check(hero.stars<cfg.rules.starCap,'已满星')
   const n=hero.stars+1,used=Math.min(n,hero.copies)
   pay(p,{shards:cfg.rules.starShards*(n-used)});hero.copies-=used;hero.stars++;record(p,'star');break
  }
  case 'hero.cultivate':
   check(hero.cultivation<cfg.rules.cultivationCap,'修为已满')
   pay(p,{elixir:cfg.rules.cultivationElixir+hero.cultivation});hero.cultivation++;record(p,'cultivate');break
  case 'hero.equip':{
   need(p,5)
   const slot=integer(d.slot,0,1),item=byId(p.equipment,d.itemId)
   check(byId(cfg.equipment,item.recipeId).slot===slot&&!values(p.heroes).some(h=>h.equipment.includes(item.id)),'装备栏不符或装备已被占用')
   hero.equipment[slot]=item.id;break
  }
  case 'tactic.learn':{
   need(p,4)
   const slot=integer(d.slot,0,1),s=byId(cfg.tactics,d.tacticId)
   check(!s.exclusive,'专属战法无法传授')
   check(slot<=hero.skills.length&&!hero.skills.includes(s.id)&&byId(cfg.heroes,id).tacticId!==s.id,'请依次选择不同战法')
   pay(p,{manual:cfg.rules.learnManual});hero.skills[slot]=s.id;break
  }
  }
 }
 return {player:p}
}

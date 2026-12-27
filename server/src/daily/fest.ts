// 时令：外传、演武、极境。皆为演武性质，不计伤亡；敌军强弱随主城或阶数而定。
import {cfg,byId,check,integer,type Amounts,type Data} from '../core/config.ts'
import {effect,need,earn,record} from '../city/economy.ts'
import {recruit} from '../heroes/heroes.ts'
import {army,battle,grounds} from '../battle/battle.ts'
import {drill} from '../battle/campaign.ts'
import {foeRank,mean} from '../city/corps.ts'
import type {Context} from '../core/context.ts'
import type {Player} from '../core/model.ts'

const F=cfg.fest
const pick=<T>(list:T[],n:number)=>list[n%list.length]
export function foe(x:{heroIds:string[],formation:string},level:number,troops:number,cap=10){
 const n=Math.round(troops)
 return {heroIds:x.heroIds,formation:x.formation,level,rank:Math.min(cap,foeRank(n)),troops:[n,n+2,n+4]}
}
// 外传与演武随城主而定，品阶也不高过其四系均阶
export const strength=(p:Player,share:number)=>Math.min(cfg.rules.levelCap,Math.max(3,Math.round(p.buildings.keep*3.2*share)))
export const force=(p:Player,share:number)=>effect(p,'keep').unitCap*F.press*share
// 极境兵力随阶而长，与玩家等级无关
export const ladder=(level:number)=>(24+Math.min(level,72)*17+Math.max(0,level-72)*13)*F.trialPress
export const tales=(p:Player)=>pick(F.tale.list,p.fest.taleAt)
export function fest(c:Context,p:Player,type:string,d:Data){
 need(p,F.unlock)
 const f=p.fest,w=c.w
 const fight=(title:string,x:{heroIds:string[],formation:string},level:number,troops:number,cap?:number)=>{
  const b=battle([army(drill(p,d.teamId),w,p),army(foe(x,level,troops,cap))])
  record(p,'fight')
  b.ground=grounds[level%5]
  return {report:c.report(p,title,b),won:b.result==='win'}
 }
 const merge=(rewards:Amounts,more:Amounts)=>{for(const [k,n] of Object.entries(more))rewards[k]=(rewards[k]??0)+n}
 const rewards:Amounts={}
 if(type==='fest.drill'){
  const x=pick(F.drill.list,p.day-1),tier=integer(d.tier,1,F.drill.shares.length),i=tier-1
  check((p.daily.drillStage??0)<F.drill.entries,'今日演武次数已用完')
  let report,won=true
  if(d.teamId===undefined)check((f.drill[x.id]??0)>=tier,'该档须先手动通关1次')
  else ({report,won}=fight('演武·'+x.name,x,strength(p,F.drill.shares[i]),force(p,F.drill.shares[i]),mean(p)))
  if(won){
   // 只在取胜时计次，败了可以重来
   p.daily.drillStage=(p.daily.drillStage??0)+1
   f.drill[x.id]=Math.max(f.drill[x.id]??0,tier)
   for(const [k,n] of Object.entries(x.gives) as [string,number][])rewards[k]=Math.max(1,Math.round(n*p.buildings.keep*F.drill.times[i]))
   earn(p,w,rewards,true)
  }
  return {player:p,report,rewards}
 }
 if(type==='fest.trial'){
  const x=pick(F.trial.list,f.trialAt),rung=f.trial+1
  check(rung<=F.trial.rungs,'已通关本期极境')
  check(p.stamina>=F.trial.stamina,'体力不足')
  const level=Math.round(F.trial.base+rung*F.trial.step),{report,won}=fight(`极境第${rung}阶`,x,level,ladder(level))
  p.stamina-=F.trial.stamina
  let hero
  if(won){
   f.trial=rung;record(p,'trial');merge(rewards,F.trial.reward[rung-1])
   if(F.trial.gift.includes(rung))hero=recruit(p,x.hero)
   earn(p,w,rewards,true)
  }
  return {player:p,report,rewards,hero}
 }
 const tale=tales(p)
 if(type==='fest.tale'){
  const i=integer(d.stage,1,tale.stages.length)-1,x=tale.stages[i]
  check(i===0||f.tale>=i,'请先通过上一关')
  check(p.stamina>=F.tale.stamina,'体力不足')
  let report,won=true
  if(d.teamId===undefined)check(f.tale>i,'通关后才可扫荡')
  else ({report,won}=fight(tale.name+' · '+x.name,x,strength(p,x.share),force(p,x.share),mean(p)))
  p.stamina-=F.tale.stamina
  const first=won&&f.tale===i
  let relics=0
  if(won){
   relics=x.drop;f.relics+=relics
   if(first){f.tale=i+1;record(p,'tale');merge(rewards,F.tale.first)}
   merge(rewards,{xp:80+p.buildings.keep*25})
   earn(p,w,rewards,true)
  }
  return {player:p,report,rewards,relics,first}
 }
 // fest.buy
 const x=byId(F.tale.wares,d.wareId)
 check((f.bought[x.id]??0)<x.limit,'本期限购已满')
 check(f.relics>=x.cost,'信物不足')
 f.relics-=x.cost;f.bought[x.id]=(f.bought[x.id]??0)+1
 merge(rewards,x.gives as Amounts);earn(p,w,rewards,true)
 return {player:p,rewards,hero:x.hero?recruit(p,tale.hero):undefined}
}

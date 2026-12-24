import {cfg,byId,check,sum,type Data,type Amounts} from './config.ts'
import {need,earn,record} from './economy.ts'
import {ready} from './heroes.ts'
import {army,battle,casualties} from './battle.ts'
import type {Context} from './context.ts'
import type {Player} from './model.ts'

export function campaign(c:Context,p:Player,type:string,d:Data){
 const stage=byId(cfg.campaign,d.stageId),i=cfg.campaign.indexOf(stage)
 need(p,stage.unlock)
 check(i===0||p.stages[cfg.campaign[i-1].id]>0,'请先通过上一关')
 check(p.stamina>=stage.stamina,'体力不足')
 const first=!p.stages[stage.id]
 let report,stars=3
 if(type==='campaign.fight'){
  const team=ready(p,c.w,d.teamId)
  const b=battle([army(team,c.w,p),army(stage.enemy)])
  casualties(p,team,b)
  report=c.report(p,stage.chapterName+' · '+stage.name,b)
  const rate=sum(team.troops)/sum(b.sides[0].map(h=>h.troops))
  stars=b.result!=='win'?0:rate>=.7?3:rate>=.4?2:1
 }else check(p.stages[stage.id]===3,'三星通关后才可扫荡')
 p.stamina-=stage.stamina
 record(p,'fight')
 const rewards:Amounts={}
 if(stars){
  p.stages[stage.id]=Math.max(p.stages[stage.id]??0,stars)
  if(first)record(p,'stage')
  Object.assign(rewards,stage.rewards,first?stage.first:{})
  earn(p,c.w,rewards)
 }
 return {player:p,report,rewards,stars}
}

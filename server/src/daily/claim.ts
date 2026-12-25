import {type Amounts,type Data,byId,cfg,check} from '../core/config.ts'
import type {Player,Realm} from '../core/model.ts'
import {earn,need,pay,record} from '../city/economy.ts'

export function claim(p:Player,w:Realm,type:string,d:Data){
 let rewards:Amounts
 // 首章里「看过」一处即算办到，由客户端在玩家点开时报来
 if(type==='quest.look'){
  const metric=({stock:'lookStock',store:'lookStore'} as Record<string,string>)[String(d.id)]
  check(metric&&cfg.quests[p.quests.length]?.metric===metric,'当前没有这项任务')
  p.stats[metric]=1
  if(metric==='lookStore')p.ruined=p.ruined.filter(x=>x!=='store')
  return {player:p}
 }
 if(type==='quest.claim'){
  const q=cfg.quests[p.quests.length]
  check(q&&q.id===(d.questId??d.id),'请依次领取主线奖励')
  check((p.buildings[q.metric]??p.stats[q.metric]??0)>=q.target,'任务尚未完成')
  p.quests.push(q.id);rewards=q.rewards
 }else if(type==='achv.claim'){
  const a=byId(cfg.achievements,d.achievementId??d.achvId??d.id)
  check(!p.achievements.includes(a.id)&&p.lifetime[a.metric]>=a.target,'成就未达成或已领取')
  p.achievements.push(a.id);rewards=a.rewards
 }else if(type==='sign.claim'){
  const day=cfg.daily.sign[p.signDays%7]
  check(p.lastSign!==p.day&&(d.id??d.signId??day.id)===day.id,'签到日期有误或已领取')
  p.signDays++;p.lastSign=p.day;rewards=day.rewards
 }else if(type==='event.claim'){
  const event=cfg.events[p.eventIndex%cfg.events.length],tier=event.tiers[p.eventClaimed]
  check(event.id===(d.eventId??d.id)&&tier&&p.eventStats[event.metric]>=tier.target,'活动未达成或已结束')
  rewards=tier.rewards;p.eventClaimed++
 }else if(type==='online.claim'){
  const x=cfg.daily.online[p.daily.gifts??0]
  check(x&&(p.daily.online??0)>=x.minutes*60,'在线时长不足或已领完')
  p.daily.gifts=(p.daily.gifts??0)+1;rewards=x.rewards
 }else if(type==='week.claim'){
  need(p,4)
  const task=byId(cfg.weekly,d.id)
  check(!p.weekClaimed.includes(task.id)&&p.weekly[task.metric]>=task.target,'本周任务未达成或已领取')
  p.weekClaimed.push(task.id);p.pass.points+=task.points;rewards=task.rewards
 }else if(type==='valor.claim'){
  const x=cfg.war.valor[p.valorClaimed]
  check(x&&(p.weekly.valor??0)>=x.need,'武勋不足或已领完')
  p.valorClaimed++;rewards=x.rewards
 }else if(type==='pass.claim'){
  const next=cfg.pass.levels[p.pass.claimed]
  check(next&&p.pass.points>=next.level*cfg.pass.step,'活跃度未满')
  p.pass.claimed++;record(p,'passLevel');rewards=next.rewards
 }else if(type==='shop.buy'){
  need(p,5)
  const x=byId(cfg.shops.wares,d.wareId),at=x.period==='day'?p.day:p.week,had=p.bought[x.id]
  const n=had?.at===at?had.n:0
  check(n<x.limit,'本期限购已满')
  check(!x.tactic||!p.library.includes(x.tactic),'已学习此战法')
  pay(p,x.cost);p.bought[x.id]={at,n:n+1};rewards=x.gives
  if(x.tactic)p.library.push(x.tactic)
 }else{
  need(p,4)
  if(type==='daily.claim'){
   const task=byId(cfg.daily.tasks,d.dailyId??d.id)
   check(!p.claimed.includes(task.id)&&p.daily[task.metric]>=task.target,'今日任务未达成或已领取')
   p.claimed.push(task.id);p.daily.points=(p.daily.points??0)+task.points;p.pass.points+=task.points;rewards=task.rewards
  }else{
   const chest=byId(cfg.daily.chests,d.chestId??d.id)
   check(!p.claimed.includes(chest.id)&&p.daily.points>=chest.points,'活跃不足或已领取')
   p.claimed.push(chest.id);rewards=chest.rewards
  }
 }
 earn(p,w,rewards,type==='quest.claim')
 return {player:p,rewards}
}

import {cfg,values} from './config.ts'
import {ms,newPlayer,seasonEnd,seasonInfo,type Player} from './model.ts'
import {payday,resetLeague,settleLeague} from '../alliance/league.ts'
import {calendar} from '../city/economy.ts'
import type {Context} from './context.ts'

// 换季一次办完：同盟赛季结算与重置、个人功勋结算，再重开阶段与天下大势。两项结算各以记录判重，不会二次发奖
function rollover(c:Context){
 const w=c.w,k=`merit:${w.id}:${w.season}`
 const members=Object.keys(w.roster).map(id=>c.player(id))
 payday(c);settleLeague(c)
 if(!c.db.get(k)){
  for(const p of members)c.mail(p,`第${w.season}赛季结算`,`本赛季个人功勋${p.merit}。请查收本赛季奖励。`,{tokens:1+Math.floor(p.merit/cfg.season.meritPerToken)})
  c.db.put(k,{at:c.now})
 }
 w.season++;w.start=c.now;w.phase=0
 resetLeague(c)
 w.trend={i:0,done:{}};w.tally={}
 for(const p of members){p.merit=0;p.trends=[];p.season=w.season}
 if(cfg.season.wipe)wipe(c,members)
 // 各人已结到旧季末这一刻，日历须当即翻到新季第一日，同刻的签到、任务与到达才记入新季
 for(const p of members){p.lastSign=0;calendar(p,w,c.now)}
}
// 大区清档（season.wipe 为真时）：主城、兵力、行军、城寨等一并重来
function wipe(c:Context,members:Player[]){
 const w=c.w
 w.homes={};w.marches={};w.rallies={}
 w.pacts=[];w.camps={};w.nodes={};w.sitesAt=c.now;w.chronicle=[];w.arena=[];w.holds={}
 for(const a of values(w.alliances))a.applications=[]
 // 兵力清零，品阶亦随之归一：士卒既散，甲仗与操练无从依附；且满阶约强三成，留着便是老手碾压新人
 for(const p of members){
  for(const h of values(p.heroes)){h.level=1;h.talents={};delete h.rest;delete h.peak}
  const fresh=newPlayer(w,c.now)
  const kept:Partial<Player>={id:p.id,name:p.name,createdAt:p.createdAt,heroes:p.heroes,tactics:p.tactics,equipment:p.equipment,
   coupon:p.coupon,skins:p.skins,skin:p.skin,titles:p.titles,frames:p.frames,title:p.title,frame:p.frame,mallDailyDay:p.mallDailyDay,mallBought:p.mallBought,
   items:{...fresh.items,tokens:p.items.tokens,shards:p.items.shards,manual:p.items.manual,elixir:p.items.elixir,ore:p.items.ore,steel:p.items.steel,whet:p.items.whet,laurel:p.items.laurel},
   bag:p.bag,library:p.library,legends:p.legends,tower:p.tower,pity:p.pity,poolPity:p.poolPity,achievements:p.achievements,lifetime:p.lifetime,leagues:p.leagues,leagueClaims:p.leagueClaims,cosmetics:p.cosmetics,allianceId:p.allianceId,blocked:p.blocked,friends:p.friends,peers:p.peers,muster:p.muster.filter(x=>!p.aims[x]),wandered:0,mutedUntil:p.mutedUntil,mail:p.mail,mailReserve:p.mailReserve,supplyDay:p.supplyDay,seen:p.seen,quitAt:p.quitAt,reports:p.reports,signDays:p.signDays}
  Object.assign(p,fresh,kept)
  if(p.allianceId)p.stats.join=1
 }
}
export function phase(c:Context){
 const w=c.w
 const next=cfg.season.phases[w.phase+1]
 if(c.now>=(next?w.start+ms(w,86400*(next.day-1)):seasonEnd(w))){
  if(next){w.phase++;c.chronicle(`赛季进入「${next.name}」。`)}
  else rollover(c)
  c.push('season.update',seasonInfo(w,c.now))
 }
}

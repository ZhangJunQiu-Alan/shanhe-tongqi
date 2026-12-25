import {cfg,values} from './config.ts'
import {freshTowns,ms,newPlayer,seasonInfo,type Player} from './model.ts'
import {effect} from '../city/economy.ts'
import {tally} from '../alliance/war.ts'
import type {Context} from './context.ts'

function rollover(c:Context){
 const w=c.w
 const members=Object.keys(w.roster).map(id=>c.player(id))
 for(const a of values(w.alliances))tally(w,a,c.now)
 const places=values(w.alliances).filter(a=>a.points>0).sort((a,b)=>b.points-a.points).map(a=>a.id)
 for(const p of members){
  const cities=p.allianceId?w.alliances[p.allianceId].cities.length:0
  const at=p.allianceId?places.indexOf(p.allianceId)+1:0
  const tokens=(at?cfg.season.places.find(x=>at<=x.rank)!.tokens:0)+1+Math.floor(p.merit/cfg.season.meritPerToken)+cities*cfg.season.tokensPerCity
  c.mail(p,`第${w.season}赛季结算`,`个人功勋${p.merit}，同盟占城${cities}座，州郡积分第${at||'—'}位。请查收本赛季奖励。`,{tokens})
 }
 w.season++;w.start=c.now;w.phase=0;w.cities=freshTowns()
 w.homes={};w.marches={};w.rallies={}
 w.builds={};w.pacts=[];w.wars=[];w.camps={};w.nodes={};w.sitesAt=c.now;w.chronicle=[];w.arena=[];w.holds={};w.trend={i:0,done:{}};w.tally={}
 for(const a of values(w.alliances)){
  a.cities=[];a.marks=[];a.orders=[];a.routes=[];a.points=0;a.pointsAt=c.now;a.funds=0;a.applications=[]
  for(const id in a.techs)a.techs[id]=0
 }
 // 兵力清零，品阶亦随之归一：士卒既散，甲仗与操练无从依附；且满阶约强三成，留着便是老手碾压新人
 for(const p of members){
  for(const h of values(p.heroes)){h.level=1;h.talents={};delete h.rest}
  const fresh=newPlayer(w,c.now)
  const kept:Partial<Player>={id:p.id,name:p.name,createdAt:p.createdAt,heroes:p.heroes,tactics:p.tactics,equipment:p.equipment,
   coupon:p.coupon,skins:p.skins,skin:p.skin,mallDailyDay:p.mallDailyDay,mallBought:p.mallBought,
   items:{...fresh.items,tokens:p.items.tokens,shards:p.items.shards,manual:p.items.manual,elixir:p.items.elixir,ore:p.items.ore,steel:p.items.steel,whet:p.items.whet,honor:p.items.honor,laurel:p.items.laurel},
   bag:p.bag,library:p.library,legends:p.legends,tower:p.tower,pity:p.pity,poolPity:p.poolPity,achievements:p.achievements,lifetime:p.lifetime,cosmetics:p.cosmetics,allianceId:p.allianceId,blocked:p.blocked,friends:p.friends,peers:p.peers,muster:p.muster,wandered:0,mutedUntil:p.mutedUntil,mail:p.mail,mailReserve:p.mailReserve,supplyDay:p.supplyDay,seen:p.seen,reports:p.reports,signDays:p.signDays}
  Object.assign(p,fresh,kept)
  if(p.allianceId){
   p.stats.join=1
   const a=w.alliances[p.allianceId]
   if(a.roles[p.id]==='leader')a.capacity=effect(p,'embassy').members
  }
 }
}
export function phase(c:Context){
 const w=c.w
 const next=cfg.season.phases[w.phase+1]
 if(c.now>=w.start+ms(w,86400*(next?next.day-1:cfg.season.days))){
  if(next){w.phase++;c.chronicle(`赛季进入「${next.name}」。`)}
  else rollover(c)
  c.push('season.update',seasonInfo(w,c.now))
 }
}

import {cfg,values} from './config.ts'
import {ms,newPlayer,newRealm,seasonInfo,type Player} from './model.ts'
import {effect} from './economy.ts'
import type {Context} from './context.ts'

function rollover(c:Context){
 const w=c.w
 const members=Object.keys(w.roster).map(id=>c.player(id))
 for(const p of members){
  const cities=p.allianceId?w.alliances[p.allianceId].cities.length:0
  const tokens=1+Math.floor(p.merit/cfg.season.meritPerToken)+cities*cfg.season.tokensPerCity
  c.mail(p,`第${w.season}赛季战功簿`,`个人功勋${p.merit}，同盟占城${cities}座。请查收本季犒赏。`,{tokens})
 }
 w.season++;w.start=c.now;w.phase=0;w.cities=newRealm(c.now,w.scale).cities
 w.homes={};w.owners={};w.truce={};w.marches={};w.rallies={}
 for(const a of values(w.alliances)){
  a.cities=[];a.marks=[];a.funds=0;a.applications=[]
  for(const id in a.techs)a.techs[id]=0
 }
 for(const p of members){
  for(const h of values(p.heroes))h.level=1
  const fresh=newPlayer(w,c.now)
  const kept:Partial<Player>={id:p.id,name:p.name,createdAt:p.createdAt,heroes:p.heroes,tactics:p.tactics,equipment:p.equipment,
   items:{...fresh.items,tokens:p.items.tokens,shards:p.items.shards,manual:p.items.manual,elixir:p.items.elixir,ore:p.items.ore},
   pity:p.pity,achievements:p.achievements,lifetime:p.lifetime,cosmetics:p.cosmetics,allianceId:p.allianceId,blocked:p.blocked,mutedUntil:p.mutedUntil,mail:p.mail,reports:p.reports,signDays:p.signDays}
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
  if(next)w.phase++
  else rollover(c)
  c.push('season.update',seasonInfo(w,c.now))
 }
}

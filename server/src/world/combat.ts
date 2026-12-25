import {tally as count} from '../alliance/trend.ts'
import {allied,fulfil,grand,honor,hunger,kindOf,near,pactOf,razed,score,starved,warOf} from '../alliance/war.ts'
import {type Army,type Ground,army,battle,casualties,terrain} from '../battle/battle.ts'
import {note} from '../battle/lab.ts'
import {bonus,effect,record} from '../city/economy.ts'
import {byId,cfg,sum,values} from '../core/config.ts'
import type {Context} from '../core/context.ts'
import {type Point,displayX,distance,key} from '../core/hex.ts'
import {type March,type Player,type Realm,type Team,ms} from '../core/model.ts'
import {busy} from '../heroes/heroes.ts'
import {braced,guarded,holdMax,holdNow,provoke,refusal,release,shielded,showHold,subdue,townNow,vassal,wallMax,wallNow} from './estate.ts'
import {deliverGather,gatherBlock,gathering,raidWin,work} from './nodes.ts'
import {type Defending,type ScoutReport,scout,scoutTier} from './scout.ts'
import {atHome,canPost,conclude,flare,guards,holderOf,isBase,notify,remove,retire,returnHome,setOff,settle,tile,titleOf} from './march.ts'
import {summon} from './rally.ts'

// 山河仅作地图风景。
export type Terms={defender?:Player,wall?:number,own?:Record<string,number>,foe?:Record<string,number>,at?:Point,site?:Point,prize?:number}
const DRY=[3,5,7]
export function scene(w:Realm,at:Point):Ground{
 const t=tile(at),k=key(at)
 if(t.cityId||w.homes[k]||w.holds[k])return 'wall'
 if(t.terrain==='forest')return 'wood'
 return DRY.includes(t.region)?'steppe':'plain'
}
// 胜负未分便整队再战，至多几合
const BOUTS=3
// 打一合。at 处计粮道与地利；只论地利者用 site
function clash(w:Realm,p:Player,team:Team,enemy:Army,{defender,wall=0,own={},foe={},at,site=at}:Terms){
 const merge=(...list:Record<string,number>[])=>{const o:Record<string,number>={};for(const x of list)for(const [k,v] of Object.entries(x))o[k]=(o[k]??0)+v;return o}
 const mine=at?starved(hunger(w,p,at)):{},theirs=at&&defender?starved(hunger(w,defender,at)):{}
 const ground=site?scene(w,site):'plain'
 const sides:Parameters<typeof battle>[0]=[army(team,w,p,0,merge(own,mine)),army(enemy,w,defender,wall,merge(foe,theirs))],edges=terrain(sides,ground)
 return Object.assign(battle(sides),{ground,terrain:edges})
}
export function fight(c:Context,p:Player,team:Team,enemy:Army,title:string,terms:Terms={}){
 const w=c.w,{defender,prize=cfg.war.score.win}=terms
 if(!defender)enemy={...enemy,troops:[...enemy.troops]}
 let won=false
 const m=values(w.marches).find(m=>m.playerId===p.id&&m.teamId===team.teamId)
 for(let bout=0;bout<BOUTS;bout++){
  const b=clash(w,p,team,enemy,terms)
  if(m){const x=flare(c,m,b.sides[1]);x.bouts++;x.win=b.result==='win'}
  casualties(p,team,b);c.report(p,title,b)
  won=b.result==='win'
  const killed=(s:number)=>sum(b.losses.slice(s*3,s*3+3).map(l=>l.lost))
  record(p,'kills',killed(1))
  if(defender){
   casualties(defender,enemy as Team,b,1);c.report(defender,title,b,1)
   record(defender,'kills',killed(0))
   record(p,'valor',Math.round(killed(1)/10+killed(0)/30));record(defender,'valor',Math.round(killed(0)/10+killed(1)/30))
   count(w,'kills',killed(0)+killed(1));note(c,b,p,defender)
   if(warOf(w,p.allianceId,defender.allianceId,c.now)){
    score(c,p,defender.allianceId,killed(1)/100+(won?prize:0));score(c,defender,p.allianceId,killed(0)/100+(b.result==='loss'?prize:0))
    if(won)p.merit+=10
   }
   if(b.result==='loss')record(defender,'defend')
  }else enemy.troops=enemy.troops.map((n,i)=>n-b.losses[i+3].lost)
  if(b.result!=='draw'||!sum(team.troops)||!sum(enemy.troops))break
 }
 if(won){p.merit+=10;honor(p,cfg.war.honor.win)}
 return won&&sum(team.troops)>0
}
// 抵达时对方已在庇护之下：不战而返
const rebuffed=(c:Context,p:Player,pt:Point,target:Player)=>c.mail(p,shielded(target,c.now)?'免战中':'未能交战',`（${displayX(pt)}，${pt.r}）归属${target.name}，${refusal(target,c.now)}，队伍已返回。`)
const castlePosts=(w:Realm,target:Player,k:string)=>values(w.marches).filter(g=>guards(g)&&key(g.to)===k&&allied(w,target,g.playerId))
export const townPosts=(w:Realm,k:string,holder:string)=>values(w.marches).filter(g=>g.status==='stationed'&&key(g.to)===k&&w.roster[g.playerId]?.allianceId===holder)
const homeTeams=(w:Realm,target:Player)=>values(target.teams).filter(t=>sum(t.troops)>0&&!busy(target,w,t.teamId))
const militia=(target:Player,h?:Realm['holds'][string])=>cfg.map.guards[Math.min(7,h?byId(cfg.war.holds,h.kind).guard+h.level-2:Math.floor(target.buildings.wall/3))].enemy
function watch(c:Context,p:Player,pt:Point){
 const w=c.w,k=key(pt),t=tile(pt),home=w.homes[k],hold=w.holds[k],site=w.camps[k]
 const id=holderOf(w,k),o=id?c.player(id):undefined,city=t.cityId?byId(cfg.map.cities,t.cityId):undefined
 const holder=city?w.cities[city.id].allianceId:null
 const kind=home?'home':hold?'hold':city?city.kind as 'city'|'gate':site?'camp':'empty'
 const target=home?'主城':hold?hold.name:city?city.name:site?byId(cfg.war.camps,site.kind).name:'空地'
 const base=scoutTier(p.buildings.drill),wallGap=cfg.logistics.scout.wallGap
 const tier=o&&o.id!==p.id?Math.max(0,base-Number(o.buildings.wall-p.buildings.drill>=wallGap)):base
 const report:ScoutReport={...pt,at:c.now,by:p.name,target,owner:o?.name??(holder?w.alliances[holder]?.name:null)??null,kind,tier}
 const leader=holder?Object.keys(w.alliances[holder]?.roles??{}).find(id=>w.alliances[holder].roles[id]==='leader'):undefined
 const recipient=o??(leader?c.player(leader):undefined)
 if(recipient&&recipient.id!==p.id){
  c.mail(recipient,'侦察警报',`${p.name}侦察了${target}（${displayX(pt)}，${pt.r}）。`,{},'scout')
  c.alert(recipient,'{0}侦察了{1}（{2}，{3}）',p.name,target,displayX(pt),pt.r)
  c.push('scout.alert',{name:p.name,target,...pt,at:c.now},[recipient.id])
 }
 if(o&&o.id!==p.id&&!allied(w,p,o.id)&&shielded(o,c.now)&&guarded(w,p,o,!!home,c.now)){
  c.mail(p,'免战中','目标开启了免战牌，本次没有获得情报。',{},'scout',{...report,tier:0,blocked:'shield'});return
 }
 if(o&&o.id!==p.id&&(o.buffs.veil??0)>c.now){
  c.mail(p,'侦察报告','目标开启了遮烟幕，本次没有获得情报。',{},'scout',{...report,tier:0,blocked:'veil'});return
 }
 const lines:Defending[]=[],open:Defending[]=[]
 const posts=(marches:March[])=>{
  for(const g of marches){
   const defender=c.player(g.playerId),team=defender.teams[g.teamId]
   if(team&&sum(team.troops))lines.push({team,owner:defender,wall:cfg.map.garrisonBonus})
  }
 }
 if(o&&(home||hold)){
  const wall=home?effect(o,'wall').defense:cfg.map.garrisonBonus
  report.wall={hp:home?wallNow(w,o,c.now):holdNow(w,hold,c.now),max:home?wallMax(o):holdMax(hold),defense:wall}
  posts(castlePosts(w,o,k))
  const inside=home?homeTeams(w,o):[]
  if(inside.length)lines.push(...inside.map(team=>({team,owner:o,wall})))
  else lines.push({team:militia(o,hold),wall})
 }else if(city){
  const state=townNow(w,city.id,c.now)
  report.wall={hp:state.hp,max:city.hp}
  if(holder)posts(townPosts(w,k,holder))
  open.push(...city.waves.slice(state.broken).map(team=>({team})))
 }else if(site)open.push({team:cfg.map.guards[site.level-1].enemy})
 const loot=home&&o?Object.fromEntries(Object.entries(o.resources).map(([id,n])=>[id,Math.floor(n*cfg.war.home.loot/100)])):undefined
 c.mail(p,'侦察报告','打开报告查看侦察结果。',{},'scout',scout(c,p,report,lines,open,o?.id,loot))
}
// 攻打主城、分城、营寨：击退驻军与城中诸队，再毁城防；城防归零方告失守
export function siege(c:Context,p:Player,m:March,team:Team,engine:Record<string,number>={}){
 const w=c.w,k=key(m.to),id=holderOf(w,k)
 if(!id){c.mail(p,'目标已消失',`（${displayX(m.to)}，${m.to.r}）已无城寨，队伍已返回。`);return}
 if(allied(w,p,id))return
 const target=c.player(id),home=!!w.homes[k],h=w.holds[k]
 if(guarded(w,p,target,home,c.now)){rebuffed(c,p,m.to,target);return}
 if(braced(target,c.now)||(home?target.calm:h.calm)>c.now){c.mail(p,'目标坚守中','对方处于坚守或保护期，队伍已返回。');return}
 const terms={own:engine,foe:(engine.crack?{guard:-engine.crack}:{}) as Record<string,number>,at:m.to}
 for(const g of castlePosts(w,target,k)){
  const defender=c.player(g.playerId),line=defender.teams[g.teamId]
  if(!sum(line.troops)){retire(c,g);continue}
  const win=fight(c,p,team,line,'城外遭遇战',{...terms,defender,wall:cfg.map.garrisonBonus})
  if(win||!sum(line.troops))retire(c,g)
  if(!win)return
 }
 const wall=home?effect(target,'wall').defense:cfg.map.garrisonBonus
 const inside=home?homeTeams(w,target):[]
 for(const t of inside)if(!fight(c,p,team,t,'城门攻防',{...terms,defender:target,wall}))return
 // 城中无兵，则由乡勇登城
 if(!inside.length&&!fight(c,p,team,militia(target,home?undefined:h),'城门攻防',{...terms,wall}))return
 const blow=Math.round(sum(team.troops)*power(c,p,team,m.to,engine)),seen=flare(c,m)
 record(p,'batter')
 if(home){
  const left=wallNow(w,target,c.now)-blow
  seen.fell=left<=0
  target.wall={hp:Math.max(0,left),at:c.now}
  if(left>0){c.mail(target,'城防受损',`${p.name}攻打主城，剩余城防${left}。`);c.mail(p,'削减城防',`本次攻击削减城防${blow}，剩余${left}。`);c.alert(target,'主城遭{0}攻打，剩余城防{1}',p.name,left);return}
  score(c,p,target.allianceId,cfg.war.score.raze);subdue(c,p,target);return
 }
 h.hp=holdNow(w,h,c.now)-blow;h.at=c.now;seen.fell=h.hp<=0
 if(h.hp>0){c.mail(p,'削减城防',`本次攻击削减城防${blow}，剩余${h.hp}。`);showHold(c,h);return}
 score(c,p,target.allianceId,cfg.war.score.raze);p.merit+=20;record(p,'raze')
 c.alert(target,'{0}被{1}攻破',h.name,p.name)
 for(const g of values(w.marches))if(guards(g)&&key(g.to)===k)retire(c,g)
 if(--h.level<1){
  delete w.holds[k];c.local('map.update',{...m.to,hold:null},[m.to],[id])
  c.mail(target,'城寨被毁',`${h.name}（${displayX(m.to)}，${m.to.r}）已被${p.name}摧毁。`)
 }else{
  h.hp=holdMax(h);h.calm=c.now+ms(w,cfg.war.home.calmHours*3600);showHold(c,h)
  c.mail(target,'城寨失守',`${h.name}（${displayX(m.to)}，${m.to.r}）被${p.name}攻破，降为${h.level}级。`)
 }
}
// 拔寨：先破守军，再毁工事
function raze(c:Context,p:Player,m:March,team:Team){
 const w=c.w,b=w.builds[key(m.to)]
 if(!b||b.allianceId===p.allianceId||pactOf(w,p.allianceId,b.allianceId))return
 const line_=values(w.marches).filter(g=>guards(g)&&distance(g.to,m.to)<=1&&w.roster[g.playerId]?.allianceId===b.allianceId).sort((x,y)=>distance(x.to,m.to)-distance(y.to,m.to))
 for(const g of line_){
  const defender=c.player(g.playerId),line=defender.teams[g.teamId]
  if(!sum(line.troops)){retire(c,g);continue}
  const win=fight(c,p,team,line,'拔寨之战',{defender,wall:cfg.map.garrisonBonus,at:m.to})
  if(win||!sum(line.troops))retire(c,g)
  if(!win)return
 }
 b.hp-=Math.round(sum(team.troops)*power(c,p,team,m.to));Object.assign(flare(c,m),{win:true,fell:b.hp<=0})
 if(b.hp>0){c.local('map.update',{q:b.q,r:b.r,build:b},[b],Object.keys(w.alliances[b.allianceId].roles));return}
 score(c,p,b.allianceId,cfg.war.score.raze);honor(p,cfg.war.honor.rally);p.merit+=20;record(p,'raze')
 for(const id of Object.keys(w.alliances[b.allianceId].roles))c.mail(c.player(id),'工事被毁',`${titleOf(w,p)}拆除了我盟的${kindOf(b).name}（${displayX(b)}，${b.r}）。`)
 razed(c,b,p)
}
// 攻城值倍率：科技、装备词条、器械与附近的器械营
export function power(c:Context,p:Player,team:Team,pt:Point,engine:Record<string,number>={}){
 const units=army(team,c.w,p),gear=sum(units.map(u=>u.mods.siege??0))/3
 // 步卒善攻坚，骑兵拙于拆城
 const arms=sum(units.map(u=>byId(cfg.troops,u.troop).siege*u.troops))/Math.max(1,sum(units.map(u=>u.troops)))
 return arms*(1+(bonus(p,c.w,'siege')+gear+(engine.siege??0)+(near(c.w,p.allianceId,'works',pt)?40:0))/100)*(grand(c.w,c.now)?2:1)
}
function raid(c:Context,p:Player,m:March,team:Team){
 const site=c.w.camps[key(m.to)]
 if(m.siteLost||!site||site.level>p.mobLevel+1)return
 if(fight(c,p,team,cfg.map.guards[site.level-1].enemy,byId(cfg.war.camps,site.kind).name,{site:m.to})){
  raidWin(c,p,m);honor(p,4)
 }
}
function gather(c:Context,p:Player,m:March,team:Team){
 const w=c.w,pt=m.to,site=w.nodes[key(pt)],other=gathering(w,pt)
 if(m.siteLost||!site)return false
 const blocked=gatherBlock(c,p,other)
 if(blocked){c.mail(p,'未能采集',blocked);return false}
 if(other){
  const defender=c.player(other.playerId),line=defender.teams[other.teamId]
  provoke(c,p);brawl(c,defender)
  const won=fight(c,p,team,line,'资源点争夺',{at:pt,defender})
  if(won||!sum(line.troops))returnHome(c,other)
  if(!won||!w.nodes[key(pt)])return false
  record(p,'gatherWin')
 }
 work(c,p,m,team);notify(c,m);return true
}
// 刚与人动过手，一时不得挂免战牌
export const brawl=(c:Context,p:Player)=>{p.truceAt=Math.max(p.truceAt,c.now+ms(c.w,cfg.war.truce.feud*3600))}
export function arrival(c:Context,m:March){
 const p=c.player(m.playerId),w=c.w,team=p.teams[m.teamId],pt=m.to,k=key(pt)
 if(m.hush){setOff(c,m);return}
 if(m.status==='returning'){if(atHome(p,pt)||!isBase(w,p,pt)){if(atHome(p,pt)){deliverGather(c,p,m);remove(c,m);for(const r of values(w.rallies))if(summon(c,r,p))break}else{delete m.base;returnHome(c,m)}}else settle(c,m);return}
 if(m.status==='working'){returnHome(c,m);return}
 fulfil(c,p,m)
 switch(m.action){
 case 'scout':record(p,'scout');watch(c,p,pt);break
 case 'garrison':
  if(atHome(p,pt)){remove(c,m);return}
  if(canPost(w,p,pt)){record(p,'garrison');settle(c,m);return}
  break
 case 'gather':if(gather(c,p,m,team))return;break
 case 'relieve':{
  const mate=w.homes[k]?c.player(w.homes[k]):null
  if(!mate||!vassal(mate,c.now)||!allied(w,p,mate.id))break
  if(fight(c,p,team,cfg.map.guards[cfg.war.home.relieveLevel-1].enemy,'解围之战',{at:pt})){
   release(c,mate);honor(p,cfg.war.honor.rally);p.merit+=20;record(p,'relieve')
   c.mail(mate,'解围成功',`${p.name}率军解围，你已脱离臣服。`)
  }
  break
 }
 case 'siege':brawl(c,p);siege(c,p,m,team);break
 case 'raid':raid(c,p,m,team);break
 case 'raze':brawl(c,p);raze(c,p,m,team);break
 }
 conclude(c,m)
}

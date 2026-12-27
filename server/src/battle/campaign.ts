import {pickHeroes} from '../heroes/lineup.ts'
// 单人征途：战役、名战、百战台，以及擂台切磋。
import {cfg,byId,check,integer,own,sum,values,type Data,type Amounts} from '../core/config.ts'
import {need,earn,effect,enlighten,record} from '../city/economy.ts'
import {ready} from '../heroes/heroes.ts'
import {armOf,foeRank} from '../city/corps.ts'
import {army,battle,grounds,casualties,type Army,type Report} from './battle.ts'
import {armyPower,teamPower} from '../heroes/power.ts'
import type {Context} from '../core/context.ts'
import type {Player,Realm,Team} from '../core/model.ts'

export function campaign(c:Context,p:Player,type:string,d:Data){
 const stage=byId(cfg.campaign,d.stageId),i=cfg.campaign.indexOf(stage)
 need(p,stage.unlock)
 check(i===0||p.stages[cfg.campaign[i-1].id]>0,'请先通过上一关')
 const times=type==='campaign.sweep'?integer(d.count??1,1,10):1
 check(p.stamina>=stage.stamina*times,'体力不足')
 const first=!p.stages[stage.id]
 let report,stars=3,tactic=null
 if(type==='campaign.fight'){
  const team=ready(p,c.w,d.teamId)
  const b=battle([army(team,c.w,p),army(stage.enemy)])
  b.ground=grounds[(i+(i>>3))%5]
  casualties(p,team,b)
  report=c.report(p,stage.chapterName+' · '+stage.name,b)
  const rate=sum(team.troops)/sum(b.sides[0].map(h=>h.troops))
  stars=b.result!=='win'?0:rate>=.7?3:rate>=.4?2:1
 }else check(p.stages[stage.id]===3,'三星通关后才可扫荡')
 p.stamina-=stage.stamina*times
 record(p,'fight',times)
 const rewards:Amounts={}
 if(stars){
  p.stages[stage.id]=Math.max(p.stages[stage.id]??0,stars)
  if(first){record(p,'stage');tactic=enlighten(p,'s'+(i+1))}
  const merge=(x:Amounts,by=1)=>{for(const [k,n] of Object.entries(x))rewards[k]=(rewards[k]??0)+n*by}
  merge(stage.rewards,times)
  if(first)merge(stage.first)
  earn(p,c.w,rewards,true)
 }
 return {player:p,report,rewards,stars,tactic}
}
// 名战：胜一星，折损过半以内再一星，达成附加条件再一星
function met(goal:{type:string,value:string|number},team:Team,b:Report,lost:number){
 const heroes=team.heroIds.map(id=>byId(cfg.heroes,id))
 switch(goal.type){
 case 'hero':return team.heroIds.includes(String(goal.value))
 case 'rounds':return b.rounds.length<=Number(goal.value)
 case 'loss':return lost*100<=Number(goal.value)
 case 'troop':return team.heroIds.filter((_,i)=>armOf(team,i)===goal.value).length>=2
 case 'camp':return heroes.filter(h=>h.camp===goal.value).length>=2
 }
 return false
}
export function legend(c:Context,p:Player,d:Data){
 const x=byId(cfg.legends,d.legendId),i=cfg.legends.indexOf(x)
 need(p,x.unlock)
 check(i===0||p.legends[cfg.legends[i-1].id],'请先通关上一场名战')
 check(p.stamina>=x.stamina,'体力不足')
 const team=ready(p,c.w,d.teamId)
 const b=battle([army(team,c.w,p,0,x.own as Amounts),army(x.enemy,undefined,undefined,0,x.foe as Amounts)])
 const full=sum(team.troops)
 casualties(p,team,b)
 b.ground=grounds[cfg.legends.indexOf(x)%5]
 const report=c.report(p,x.name,b),lost=1-sum(team.troops)/full
 p.stamina-=x.stamina;record(p,'fight')
 const stars=b.result!=='win'?0:1+(lost<=.5?1:0)+(met(x.goal,team,b,lost)?1:0),first=!p.legends[x.id]
 const rewards:Amounts={}
 let tactic=null
 if(stars){
  p.legends[x.id]=Math.max(p.legends[x.id]??0,stars)
  for(const list of first?[x.rewards,x.first]:[x.rewards])for(const [k,n] of Object.entries(list))rewards[k]=(rewards[k]??0)+n
  if(first){record(p,'legend');tactic=enlighten(p,'l'+(i+1))}
  earn(p,c.w,rewards,true)
 }
 return {player:p,report,rewards,stars,tactic}
}
// 演武不计伤亡：以满编兵力出阵
export function drill(p:Player,teamId:unknown){
 const team=own(p.teams,String(teamId)),n=effect(p,'keep').unitCap
 return {...team,troops:[n,n,n],mix:undefined}
}
export function tower(c:Context,p:Player,d:Data){
 need(p,6)
 const floor=cfg.tower.floors[p.tower]
 check(floor,'已登顶百战台')
 check(p.stamina>=cfg.tower.stamina,'体力不足')
 const b=battle([army(drill(p,d.teamId),c.w,p),army(floor.enemy)])
 b.ground='wall'
 const report=c.report(p,`百战台第${floor.floor}层`,b)
 p.stamina-=cfg.tower.stamina;record(p,'fight')
 let rewards:Amounts={},tactic=null
 if(b.result==='win'){
  p.tower++;record(p,'tower');rewards=floor.rewards;earn(p,c.w,rewards,true);tactic=enlighten(p,'t'+floor.floor)
 }
 return {player:p,report,rewards,tactic}
}
// ---- 擂台：名次互换制。空缺由守擂队伍补足 ----
function ladder(w:Realm){
 for(let i=w.arena.length;i<cfg.arena.floorSize;i++)w.arena.push('guard'+i)
 return w.arena
}
function guard(id:string){
 const i=Number(id.slice(5)),strength=Math.max(4,46-Math.floor(i*.7)),pick=pickHeroes(cfg.heroes,[0,1,2].map(j=>i*31+j*37))
 const n=Math.min(1700,200+strength*30)
 return {heroIds:pick,formation:cfg.formations[i%4].id,level:strength,rank:foeRank(n),troops:[n,n,n]}
}
function rival(c:Context,id:string,rank:number){
 if(id.startsWith('guard')){const g=guard(id);return {id,rank,name:null,heroIds:g.heroIds,level:g.level,power:armyPower(g)}}
 const p=c.player(id),team=values(p.teams)[0]
 return {id,rank,name:p.name,heroIds:team?.heroIds??[],level:Math.max(1,...(team?.heroIds??[]).map(h=>p.heroes[h].level)),power:team?teamPower(p,c.w,drill(p,team.teamId)):0}
}
export function arena(c:Context,p:Player,type:string,d:Data){
 const w=c.w
 need(p,6)
 check(p.teams['1'],'请先编成第一队作为防守队伍')
 const list=ladder(w)
 if(!list.includes(p.id))list.push(p.id)
 const at=list.indexOf(p.id),A=cfg.arena
 const reward=()=>A.daily.find(x=>at+1<=x.rank)!.laurel
 if(type==='arena.info'){
  // 越靠前越要一步一步来：可挑战的范围随名次收窄
  const reach=Math.max(3,Math.ceil(at*.25)),spots=[...new Set([at-1,at-Math.ceil(reach*.4),at-Math.ceil(reach*.7),at-reach])].filter(i=>i>=0)
  return {rank:at+1,left:A.attempts-(p.daily.bout??0),claimed:!!p.daily.laurel,laurel:reward(),
   rivals:spots.map(i=>rival(c,list[i],i+1)),top:list.slice(0,10).map((id,i)=>rival(c,id,i+1))}
 }
 if(type==='arena.claim'){
  check(!p.daily.laurel,'今日擂勋已领取')
  const rewards={laurel:reward()}
  p.daily.laurel=1;earn(p,w,rewards,true)
  return {player:p,rewards}
 }
 const rank=integer(d.rank,1,1e6)-1,id=list[rank]
 check((p.daily.bout??0)<A.attempts,'今日挑战次数已用完')
 check(rank<at&&rank>=at-Math.max(3,Math.ceil(at*.25))&&id===d.rivalId,'名次已有变动，请重新选择对手')
 let foe:Army,foeP:Player|undefined
 if(id.startsWith('guard'))foe=guard(id)
 else{foeP=c.player(id);foe=drill(foeP,values(foeP.teams)[0]?.teamId)}
 const b=battle([army(drill(p,d.teamId),w,p),army(foe,w,foeP)])
 const report=c.report(p,'擂台切磋',b)
 p.daily.bout=(p.daily.bout??0)+1;record(p,'arena')
 const won=b.result==='win',rewards:Amounts={laurel:won?20:8}
 if(foeP)c.report(foeP,'擂台切磋',b,1)
 if(won){list[rank]=p.id;list[at]=id;if(foeP)c.mail(foeP,'擂台排名变动',`${p.name}在擂台上击败了你，你的名次变为第${at+1}位。`)}
 earn(p,w,rewards,true)
 return {player:p,report,rewards,rank:list.indexOf(p.id)+1}
}

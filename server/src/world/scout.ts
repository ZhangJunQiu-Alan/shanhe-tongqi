import {armOf,garrisoned} from '../city/corps.ts'
import {cfg,sum,values,type Amounts} from '../core/config.ts'
import {army,type Army} from '../battle/battle.ts'
import {forces,merit,sidePower,teamPowers} from '../heroes/power.ts'
import type {Context} from '../core/context.ts'
import type {Point} from '../core/hex.ts'
import type {Gear,Player} from '../core/model.ts'

export type Defending={team:Army,owner?:Player,wall?:number}
type Unit={heroId:string,troop:string,troops:number,level?:number,stars?:number,rank?:number,mix?:Amounts,skills?:{id:string,level:number}[],gear?:(Pick<Gear,'recipeId'|'level'|'affixes'>|null)[]}
export type ScoutReport=Point&{
 at:number,by:string,target:string,owner:string|null,kind:'home'|'hold'|'city'|'gate'|'camp'|'empty',tier:number,
 blocked?:'veil'|'shield',strength?:number|[number,number],reinforced?:boolean,teamCount?:number,composition?:Amounts,
 wall?:{hp:number,max:number,defense?:number},teams?:{units:Unit[],formation?:string,owner?:string}[],
 publicTeams?:{units:Unit[],formation?:string}[],loot?:Amounts,odds?:{teamId:string,power:number,verdict:string|null}[]
}
const S=cfg.logistics.scout
export const scoutTier=(level:number)=>S.levels.filter(min=>level>=min).length
function interval(n:number,error:number):[number,number]{
 if(!n)return [0,0]
 const ratio=(1+error)/(1-error),lo=ratio**Math.floor(Math.log(n)/Math.log(ratio))
 return [Math.max(0,Math.floor(lo)),Math.max(Math.floor(lo)+2,Math.ceil(lo*ratio))]
}
function composition(units:{troop:string,troops:number}[],total:number){
 const bands=cfg.troops.map(({id})=>{
  const exact=total?10*sum(units.filter(u=>u.troop===id).map(u=>u.troops))/total:0
  return {id,whole:Math.floor(exact),part:exact%1}
 }).sort((a,b)=>b.part-a.part)
 const rest=total?10-sum(bands.map(b=>b.whole)):0
 return Object.fromEntries(bands.map((b,i)=>[b.id,10*(b.whole+Number(i<rest))]))
}
function show({team,owner,wall}:Defending,c:Context,tier:number,reinforcement=false){
 const units=army(team,c.w,owner,wall).map(u=>{
  const h=owner?.heroes[u.heroId]
  return {heroId:u.heroId,troop:u.troop,troops:u.troops,
   ...(tier>=4?{level:h?.level??team.level??1,stars:h?.stars??0,rank:u.rank,mix:u.mix}:{}),
   ...(tier>=5?{skills:u.skills,gear:(h?.equipment??[]).map(id=>{
    const g=owner?.equipment.find(x=>x.id===id)
    return g?{recipeId:g.recipeId,level:g.level,affixes:g.affixes}:null
   })}:{})}
 })
 return {units,...(tier>=4?{formation:team.formation}:{}),...(tier>=5&&reinforcement&&owner?{owner:owner.name}:{})}
}
const reference=army({heroIds:cfg.rules.starters.slice(0,3),formation:'',troops:[1,1,1]}).map(merit)
export function scout(c:Context,p:Player,report:ScoutReport,lines:Defending[],open:Defending[],ownerId?:string,loot?:Amounts){
 const tier=report.tier
 const units=lines.flatMap(({team,owner})=>team.heroIds.map((id,i)=>({troop:owner?armOf(team,i):garrisoned(id),troops:team.troops[i]})))
 const total=sum(units.map(u=>u.troops)),range=tier>0&&tier<3?interval(total,S.error[tier-1]):null
 if(tier)Object.assign(report,{strength:range??total,reinforced:lines.some(x=>!!x.owner&&x.owner.id!==ownerId)})
 if(tier>=2)Object.assign(report,{teamCount:lines.length,composition:composition(units,total)})
 if(tier<2&&report.kind!=='city'&&report.kind!=='gate')delete report.wall
 if(tier>=3)report.teams=lines.map(x=>show(x,c,tier,x.owner?.id!==ownerId))
 if(tier>=4&&loot)report.loot=loot
 if(open.length)report.publicTeams=open.map(x=>show(x,c,5))
 if(tier>=2){
  // 低档按报告中的人数估算，隐藏的战法装备不会影响判断。
  const size=range?(range[0]+range[1])/2:total
  const rough=lines.length&&size?forces(reference,reference.map(()=>size/lines.length/reference.length)):0
  const power=(x:Defending)=>sidePower(army(x.team,c.w,x.owner,x.wall))
  const foe=Math.max(0,...open.map(power),...(tier>=5?lines.map(power):[rough]))
  const away=values(c.w.marches).filter(m=>m.playerId===p.id)
  report.odds=values(p.teams).map(t=>{
   const m=away.find(x=>x.teamId===t.teamId)
   const strength=m&&(!m.base||m.base.q!==m.to.q||m.base.r!==m.to.r)?sidePower(army(t,c.w,p)):teamPowers(p,c.w,t).ready
   return {teamId:t.teamId,power:Math.round(strength),verdict:strength>0?cfg.power.verdicts.find(v=>strength>=foe*v.ratio)!.id:null}
  })
 }
 return report
}

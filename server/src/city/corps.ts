// 兵种进阶：四系各八阶，五阶起分两支。一系一阶，全系现有士卒一并生效。
import {byId,cfg,check,values,type Amounts} from '../core/config.ts'
import type {Player,Team} from '../core/model.ts'

export type Corps={rank:number,branch?:string,both?:boolean} // branch 为先开的一支，未另选时即带它；both 为两支俱开
export const freshCorps=():Record<string,Corps>=>Object.fromEntries(cfg.troops.map(t=>[t.id,{rank:1}]))
export const lineOf=(troop:string)=>byId(cfg.corps.lines,troop)
const troopOf=(heroId:string)=>byId(cfg.heroes,heroId).troop
// 某将实际所带：所选之支未开则用本系先开的一支
export function fielded(p:Player,heroId:string,want?:string|null){
 const {rank,branch,both}=p.corps[troopOf(heroId)]
 return {rank,branch:rank<cfg.corps.split?undefined:both&&want?want:branch}
}
// 守军：两支由武将编号而定，同一处守军次次相同
export const garrisoned=(heroId:string,rank=1)=>({rank,branch:rank<cfg.corps.split?undefined:'ab'[Number(heroId.slice(1))%2]})
// 主城几级便应有几阶
export const dueRank=(keep:number)=>lineOf('shield').steps.filter(s=>s.keep<=keep).length
// 时令、擂台等临时敌军随带兵多寡配阶，与同等带兵上限的城主相当
export const foeRank=(n:number)=>Math.max(1,dueRank(byId(cfg.buildings,'keep').levels.filter(l=>l.effect.unitCap!<=n).length))
export const lift=(rank:number)=>1+cfg.corps.step*(rank-1)/100
export const traits=(troop:string,branch?:string)=>branch?byId(lineOf(troop).branches,branch):undefined
// 一军在图上的样子：以品阶最高的一部为准，旁人只见得到这些
export const lead=(units:{rank:number,branch?:string}[])=>{const {rank,branch}=units.reduce((a,b)=>b.rank>a.rank?b:a);return {rank,branch}}
export const banner=(p:Player,team:Team)=>lead(team.heroIds.map((h,i)=>fielded(p,h,team.branches?.[i])))
// 轻骑带得全队行军更快
export const swift=(p:Player,team?:Team)=>(team?.heroIds??[]).reduce((n,h,i)=>n+(traits(troopOf(h),fielded(p,h,team!.branches?.[i]).branch)?.march??0),0)
export const code=(u:{troop:string,rank:number,branch?:string})=>u.troop+u.rank+(u.branch??'')
// 编队所选分支：须已开；未提及则沿用该将原先所选
export function choose(p:Player,heroIds:string[],picks:unknown,old?:Team){
 check(picks===undefined||Array.isArray(picks)&&picks.length===3)
 const list=heroIds.map((h,i)=>{
  if(picks===undefined)return old?.branches?.[old.heroIds.indexOf(h)]??null
  const x=(picks as unknown[])[i]??null,c=p.corps[troopOf(h)]
  check(x===null||typeof x==='string'&&(c.both?lineOf(troopOf(h)).branches.some(b=>b.id===x):x===c.branch),'该分支尚未解锁')
  return x as string|null
 })
 return list.some(Boolean)?list:undefined
}
// 进一阶，或在分支之后另开一支；返回目标品阶、花费与工期
export function promotion(p:Player,troop:unknown,want:unknown){
 const {split,second}=cfg.corps,line=byId(cfg.corps.lines,troop),c=p.corps[line.id]
 const pick=want===undefined||want===null?undefined:byId(line.branches,want).id
 if(pick&&c.rank>=split){
  check(!c.both&&pick!==c.branch,'该分支已解锁')
  const step=line.steps[split-1]
  return {troop:line.id,rank:c.rank,branch:pick,seconds:step.seconds*second,cost:Object.fromEntries(Object.entries(step.cost).map(([k,n])=>[k,Math.ceil(n*second)])) as Amounts}
 }
 const step=line.steps[c.rank]
 check(c.rank<split||c.branch,'请先选择分支')
 check(step,'该兵种已满阶')
 check(p.buildings.keep>=step.keep,`主城达到${step.keep}级后可进阶`)
 check(p.buildings.barracks>=step.barracks,`兵营达到${step.barracks}级后可进阶`)
 check(!step.tech||p.techs.includes(step.tech),step.tech?`需先在书院研究「${byId(cfg.techs,step.tech).name}」`:'')
 check((step.rank===split)===!!pick,'请先选择分支')
 return {troop:line.id,rank:step.rank,branch:pick,seconds:step.seconds,cost:step.cost as Amounts}
}
// 旧档补来的五阶以上尚未择支：选定即成，不费分文
export function settled(p:Player,troop:unknown,want:unknown){
 const c=p.corps[byId(cfg.corps.lines,troop).id]
 if(c.rank<cfg.corps.split||c.branch||want==null)return false
 c.branch=byId(lineOf(String(troop)).branches,want).id
 return true
}
export function promoted(p:Player,troop:string,rank:number,branch?:string){
 const c=p.corps[troop]
 if(rank>c.rank){c.rank=rank;if(branch)c.branch=branch}
 else c.both=true
}
export const mean=(p:Player)=>Math.round(values(p.corps).reduce((n,c)=>n+c.rank,0)/values(p.corps).length)

// 战力：一把尺量所有兵马。系数由 scripts/power.ts 从大量对阵中拟合，故战力之比可直接换算成胜算。
import {byId,cfg,check,resources,str,sum,values,type Amounts,type Data} from '../core/config.ts'
import {army,type Army,type Side} from '../battle/battle.ts'
import {effect,garrisonSize,lacking,training} from '../city/economy.ts'
import {enhanceCost,gearBonus,recipe} from './gear.ts'
import {barred,choose,parse,spec,TIERS} from '../city/corps.ts'
import {checkForms,refill} from './heroes.ts'
import {foe,force,ladder,strength,tales} from '../daily/fest.ts'
import type {Player,Realm,Team} from '../core/model.ts'

const P=cfg.power
// 持续伤害、治疗、护盾之类的加成，只对身怀此类战法者有用
const has=(t:typeof cfg.tactics[number],...kinds:string[])=>t.fx.some(f=>kinds.includes(f.type))
const known=new Map(cfg.tactics.map(t=>[t.id,{growth:t.growth,exclusive:t.exclusive,burn:has(t,'burn','poison','bleed'),heal:t.kind==='heal'||has(t,'heal','regen','shield'),shield:has(t,'shield')}]))
export const idle=(u:Side[number],k:string)=>(k==='burn'||k==='heal'||k==='shield')&&!u.skills.some(s=>known.get(s.id)![k])
// 一卒之力：四维、加成与战法，兵力另计
export function merit(u:Side[number]){
 const S=P.stats
 let n=S.main*Math.log(Math.max(u.force,u.mind,1))+S.minor*Math.log(Math.max(1,Math.min(u.force,u.mind)))+S.guard*Math.log(80+Math.max(0,u.guard))+S.speed*Math.log(Math.max(1,u.speed))
 // 体魄与统率同理：都是让同样的打击倒下更少的人
 n+=S.guard*Math.log(u.hp)
 for(const k in u.mods)if(!idle(u,k))n+=(P.mods[k]??0)*u.mods[k]/100
 for(const s of u.skills){
  const {growth,exclusive}=known.get(s.id)!,weight=P.tactics[s.id]??0
  n+=weight+(s.level-1)*growth*(exclusive?(P.training??weight):weight)/100
 }
 return Math.exp(n)
}
const scaled=(x:number)=>x>0?Math.round(P.unit*x**P.exponent):0
// 诸部合力；倒下的一部不计
export const forces=(merits:number[],troops:number[])=>scaled(merits.reduce((n,m,i)=>n+(troops[i]>0?m*(troops[i]+P.reserve):0),0))
export const sidePower=(side:Side)=>forces(side.map(merit),side.map(u=>u.troops))
// 甲乙战力之比为 r 时甲的胜算
export const odds=(r:number)=>1/(1+r**(-P.slope/P.exponent))
// 守军、关卡、名战、百战台：mods 为该处的特殊加成
export const armyPower=(x:Army,mods:Amounts={})=>sidePower(army(x,undefined,undefined,0,mods))
// 各处敌军的战力随 /config 一并下发，客户端不必自算
export function marked(){
 const mark=<T extends Army>(x:T,mods?:Amounts)=>({...x,power:armyPower(x,mods)}),enemies=<T extends {enemy:Army}>(list:T[])=>list.map(x=>({...x,enemy:mark(x.enemy)}))
 return {...cfg,campaign:enemies(cfg.campaign),tower:{...cfg.tower,floors:enemies(cfg.tower.floors)},legends:cfg.legends.map(x=>({...x,enemy:mark(x.enemy,x.foe as Amounts)})),
  map:{...cfg.map,guards:enemies(cfg.map.guards).map(g=>({...g,foes:g.foes.map(x=>mark(x))})),cities:enemies(cfg.map.cities).map(c=>({...c,waves:c.waves.map(x=>mark(x))}))}}
}

// ---- 己方 ----
export type Power={total:number,parts:{heroes:number,troops:number,buildings:number,techs:number,gear:number}}
// 单论其人：科技、同盟与兵种品阶另计
const alone=(p:Player):Player=>({...p,techs:[],allianceId:null})
const cap=(p:Player)=>effect(p,'keep').unitCap
// 三员同样的将各领满兵，他所占的一份；故三将之和约等于满编的一队
function single(p:Player,w:Realm,id:string,bare=false){
 const n=cap(p),h=p.heroes[id],who=bare?{...p,heroes:{[id]:{...h,equipment:[]}}}:p
 return Math.round(scaled(3*merit(army({heroIds:[id],formation:'',troops:[n],rank:0},w,who)[0])*(n+P.reserve))/3)
}
export const heroPower=(p:Player,w:Realm,id:string)=>single(alone(p),w,id)
export const teamPower=(p:Player,w:Realm,team:Army)=>sidePower(army(team,w,p))
// 眼下、补员之后、满编三种兵力下的战力
export function teamPowers(p:Player,w:Realm,team:Team){
 const n=cap(p),ready=structuredClone(team);refill(p,ready)
 return {power:teamPower(p,w,team),ready:teamPower(p,w,ready),full:sidePower(army({...team,troops:[n,n,n],mix:undefined},w,p))}
}
const curve=([k,e]:number[],level:number)=>k*level**e
const works=(p:Player)=>sum(Object.entries(p.buildings).map(([id,n])=>curve(P.works,n)*(id==='keep'?P.keep:1)))
// 一卒之值随级增长，与该级解锁时的主城相当
const soldier=(id:string)=>{const {tier}=parse(id);return curve(P.soldier,tier*2)*(1+P.rank*(tier-1))}
// 武将只取最强的若干位，多养无益
export const strongest=(p:Player,w:Realm)=>{const who=alone(p);return Object.keys(p.heroes).map(id=>({id,n:single(who,w,id)})).sort((a,b)=>b.n-a.n)}
function assess(p:Player,w:Realm,rows:{id:string,n:number}[]):Power{
 const top=rows.slice(0,P.heroes),who=alone(p),bare=sum(top.map(x=>p.heroes[x.id].equipment.some(Boolean)?Math.min(x.n,single(who,w,x.id,true)):x.n))
 const parts={heroes:bare,troops:Math.round(sum(Object.entries(p.troops).map(([k,n])=>Math.max(0,n)*soldier(k)))),buildings:Math.round(works(p)),
  techs:Math.round(sum(p.techs.map(id=>curve(P.study,byId(cfg.techs,id).level)))),gear:sum(top.map(x=>x.n))-bare}
 return {total:sum(values(parts)),parts}
}
export const playerPower=(p:Player,w:Realm)=>assess(p,w,strongest(p,w))
// 随推送带给本人：总数、各将、各队
export function appraise(p:Player,w:Realm){
 const rows=strongest(p,w)
 p.power={...assess(p,w,rows),heroes:Object.fromEntries(rows.map(x=>[x.id,x.n]))}
 for(const t of values(p.teams))Object.assign(t,teamPowers(p,w,t))
}

// ---- 下一步怎样提升最划算 ----
// 所费按库存的占比论：同样涨战力，占用家底越少越靠前。每类只举一例
type Advice={kind:string,id:string,gain:number,ok:boolean,hero?:string,slot?:number}
export function advise(p:Player,w:Realm):Advice[]{
 const R=cfg.rules,keep=p.buildings.keep,rows=strongest(p,w),top=rows.slice(0,P.heroes),who=alone(p),pick=new Map<string,Advice&{worth:number}>()
 const offer=(a:Omit<Advice,'ok'>,cost:Amounts,free=true)=>{
  const price=Math.max(.01,...Object.entries(cost).map(([k,n])=>n/Math.max(1,resources.includes(k)?p.resources[k]:p.items[k]??0))),ok=free&&price<=1,worth=a.gain/price,old=pick.get(a.kind)
  if(a.gain>0&&(!old||(ok===old.ok?worth>old.worth:ok)))pick.set(a.kind,{...a,ok,worth})
 }
 const rise=(id:string,n:number,change:Partial<Player['heroes'][string]>,q:Player=who)=>single({...q,heroes:{[id]:{...p.heroes[id],...change}}},w,id)-n
 for(const {id,n} of top){
  const h=p.heroes[id]
  if(h.level<Math.min(R.levelCap,keep*5))offer({kind:'level',id,gain:rise(id,n,{level:h.level+1})},{xp:h.level*R.levelXp})
  if(h.stars<R.starCap)offer({kind:'star',id,gain:rise(id,n,{stars:h.stars+1})},{shards:R.starShards*(h.stars+1)})
  if(h.cultivation<R.cultivationCap)offer({kind:'cultivate',id,gain:rise(id,n,{cultivation:h.cultivation+1})},{elixir:R.cultivationElixir+h.cultivation})
  if(sum(values(h.talents))<Math.floor(h.level/R.talentEvery))for(const t of cfg.talents)if((h.talents[t.id]??0)<t.nodes.length)offer({kind:'talent',id,gain:rise(id,n,{talents:{...h.talents,[t.id]:(h.talents[t.id]??0)+1}})},{})
 }
 if(keep>=4)for(const s of new Set(top.flatMap(x=>[byId(cfg.heroes,x.id).tacticId,...p.heroes[x.id].skills]))){
  const lv=p.tactics[s]??1,users=top.filter(x=>byId(cfg.heroes,x.id).tacticId===s||p.heroes[x.id].skills.includes(s))
  if(lv<byId(cfg.tactics,s).maxLevel)offer({kind:'skill',id:s,hero:users[0].id,gain:sum(users.map(x=>rise(x.id,x.n,{},{...who,tactics:{...p.tactics,[s]:lv+1}})))},{manual:lv*R.upgradeManual,coin:lv*R.upgradeCoin})
 }
 if(keep>=5)for(const {id,n} of top){
  const worn=values(p.heroes).flatMap(h=>h.equipment),h=p.heroes[id]
  for(const slot of [0,1,2,3]){
   const g=p.equipment.find(x=>x.id===h.equipment[slot])
   if(g&&g.level<Math.min(cfg.gear.rules.maxLevel,p.buildings.forge))offer({kind:'enhance',id:g.id,hero:id,slot,gain:rise(id,n,{},{...who,equipment:p.equipment.map(x=>x===g?{...g,level:g.level+1}:x)})},enhanceCost(g))
   const spare=p.equipment.filter(x=>recipe(x).slot===slot&&!worn.includes(x.id)).sort((a,b)=>gearBonus(b)-gearBonus(a))[0]
   if(spare)offer({kind:'wear',id:spare.id,hero:id,slot,gain:rise(id,n,{equipment:h.equipment.map((x,i)=>i===slot?spare.id:x)})},{})
  }
 }
 const now=playerPower(p,w).total,building=p.queues.filter(j=>j.kind==='build')
 for(const b of cfg.buildings){
  const next=b.levels[p.buildings[b.id]]
  if(!next||keep<b.unlock||building.some(j=>j.target===b.id)||(b.id==='keep'?!!lacking(p,next):next.level>keep))continue
  const grown={...p,buildings:{...p.buildings,[b.id]:next.level}}
  offer({kind:'build',id:b.id,gain:b.id==='keep'?playerPower(grown,w).total-now:Math.round(works(grown)-works(p))},next.cost as Amounts,building.length<R.queues)
 }
 if(keep>=4){
  for(const t of cfg.techs)if(!p.techs.includes(t.id)&&p.buildings.academy>=t.level&&t.needs.every(x=>p.techs.includes(x)))offer({kind:'tech',id:t.id,gain:Math.round(curve(P.study,t.level))},t.cost as Amounts,!p.queues.some(j=>j.kind==='research'))
  const room=effect(p,'levy').reserveCap-garrisonSize(p)
  for(const c of cfg.camps){
   if(keep<byId(cfg.buildings,c.id).unlock)continue
   const free=!p.queues.some(j=>j.camp===c.id),e=training(p,w,c.id)
   for(const t of c.troops){
    let tier=1
    while(tier<TIERS&&!barred(p,c.id,tier+1))tier++
    const id=t+tier,cost=spec(id).cost,n=Math.floor(Math.min(e.batch,room,...Object.entries(cost).map(([k,x])=>p.resources[k]/x)))
    if(n>0&&c.id!=='workshop')offer({kind:'train',id,gain:Math.round(n*soldier(id))},Object.fromEntries(Object.entries(cost).map(([k,x])=>[k,x*n])),free)
    for(let k=1;k<tier;k++){
     const from=t+k,have=Math.min(e.batch,p.troops[from]??0),old=spec(from).cost
     if(have)offer({kind:'corps',id:from,gain:Math.round(have*(soldier(id)-soldier(from)))},Object.fromEntries(Object.entries(cost).map(([r,x])=>[r,(x-(old[r]??0))*have])),free)
    }
   }
  }
 }
 return [...pick.values()].sort((a,b)=>+b.ok-+a.ok||b.worth-a.worth).slice(0,3).map(({worth,...a})=>a)
}
export function power(p:Player,w:Realm,type:string,d:Data){
 if(type==='power.detail')return {power:p.power??playerPower(p,w),advice:advise(p,w)}
 // 时令敌军随主城而变，故当场来问
 if(type==='power.fest'){
  const x=cfg.fest.drill.list[(p.day-1)%cfg.fest.drill.list.length],t=cfg.fest.trial,level=Math.round(t.base+(p.fest.trial+1)*t.step)
  const at=(x:{heroIds:string[],formation:string},share:number)=>armyPower(foe(x,strength(p,share),force(p,share)))
  return {drill:cfg.fest.drill.shares.map(s=>at(x,s)),trial:p.fest.trial<t.rungs?armyPower(foe(t.list[p.fest.trialAt%t.list.length],level,ladder(level))):0,tale:tales(p).stages.map(x=>at(x,x.share))}
 }
 // 试排阵容：按保存时的补员之法估量
 check(Array.isArray(d.heroIds)&&d.heroIds.length===3&&new Set(d.heroIds).size===3)
 const team={teamId:str(d.teamId),heroIds:d.heroIds.map(x=>str(x)),formation:byId(cfg.formations,d.formation).id,arms:[] as string[],mix:[{},{},{}],troops:[0,0,0]}
 for(const id of team.heroIds)check(Object.hasOwn(p.heroes,id),'未拥有该项目')
 checkForms(team.heroIds)
 team.arms=choose(team.heroIds,d.arms,p.teams[team.teamId])
 const {ready,full}=teamPowers({...p,teams:Object.fromEntries(Object.entries(p.teams).filter(([k])=>k!==team.teamId))},w,team)
 return {power:ready,full}
}

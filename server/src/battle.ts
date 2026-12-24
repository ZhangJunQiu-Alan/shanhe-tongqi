import {randomInt} from 'node:crypto'
import {byId,cfg,sum} from './config.ts'
import {seasonInfo,type Realm,type Player,type Team} from './model.ts'
import {bonus} from './economy.ts'

export type Army=Pick<Team,'heroIds'|'formation'|'troops'>&{level?:number}
export function army(team:Army,w?:Realm,p?:Player,wall=0){
 const formation=byId(cfg.formations,team.formation)
 const bonds=cfg.bonds.filter(b=>team.heroIds.filter(id=>b.heroIds.includes(id)).length>=b.need)
 return team.heroIds.map((id,i)=>{
  const hero=byId(cfg.heroes,id),h=p?.heroes[id]
  const limits=w&&seasonInfo(w,w.start)
  const growth=2*((h?.level??team.level??1)-1)+(h&&limits?Math.min(h.stars,limits.starCap)*6+Math.min(h.cultivation,limits.cultivationCap):0)
  const stat=(k:'force'|'guard'|'mind'|'speed')=>{
   let v=hero[k]+growth
   if(h&&p)for(const item of h.equipment)if(item){
    const gear=byId(cfg.equipment,byId(p.equipment,item).recipeId)
    if(gear.stat===k)v+=gear.bonus
   }
   return Math.round(v*(100+(formation.stat===k?formation.bonus:0)+sum(bonds.filter(b=>b.stat===k).map(b=>b.bonus))+(w&&p?bonus(p,w,k):0)+(k==='guard'?wall:0))/100)
  }
  return {heroId:id,troop:hero.troop,troops:team.troops[i],force:stat('force'),mind:stat('mind'),guard:stat('guard'),speed:stat('speed'),
    skills:[hero.tacticId,...h?.skills??[]].map(id=>({id,level:p?.tactics[id]??1}))}
 })
}
export type Side=ReturnType<typeof army>
export function counter(a:string,b:string){
 const troop=byId(cfg.troops,a)
 return troop.counter===b?1+troop.bonus/100:1
}
type Target={id:string,damage:number,heal:number,shield:number,troopsLeft:number,morale:number,fx:string[]}
type Action={actor:string,type:'normal'|'tactic'|'burn'|'stunned',tacticId?:string,targets:Target[],moraleAfter:number}
type Status={type:string,source:string,value:number,left:number}
const clampMorale=(n:number)=>Math.max(0,Math.min(100,n))
export function battle(sides:[Side,Side],seed=randomInt(2**32)){
 let state=seed
 const random=()=>((state=(Math.imul(state,1664525)+1013904223)>>>0)/4294967296)
 const units=sides.flatMap((side,s)=>side.map((u,i)=>({...u,id:s+'-'+i,side:s,max:u.troops,morale:i===0?30:0,casts:0,shield:0,status:[] as Status[]})))
 type Unit=typeof units[number]
 const alive=(side:number)=>units.filter(u=>u.side===side&&u.troops>0)
 const stat=(u:Unit,k:'force'|'mind'|'guard'|'speed')=>u[k]*Math.max(.3,1+sum(u.status.filter(s=>s.type===k).map(s=>s.value))/100)
 const has=(u:Unit,type:string)=>u.status.some(s=>s.type===type)
 const strength=(u:Unit,k:'force'|'mind',percent:number)=>(u.troops*.13+9)*stat(u,k)/100*percent/100*(.92+.16*random())
 const rounds:{actions:Action[]}[]=[]
 for(let i=0;i<8&&alive(0).length&&alive(1).length;i++){
  const actions:Action[]=[]
  for(const actor of [...units].sort((a,b)=>stat(b,'speed')-stat(a,'speed'))){
   if(!actor.troops)continue
   if(!alive(1-actor.side).length)break
   const touched=new Map<string,Target>()
   const touch=(u:Unit)=>{
    let t=touched.get(u.id)
    if(!t){t={id:u.id,damage:0,heal:0,shield:0,troopsLeft:u.troops,morale:u.morale,fx:[]};touched.set(u.id,t)}
    return t
   }
   const hurt=(u:Unit,amount:number)=>{
    const absorbed=Math.min(u.shield,amount),lost=Math.min(u.troops,amount-absorbed)
    u.shield-=absorbed;u.troops-=lost
    const t=touch(u);t.damage+=lost;t.shield-=absorbed
    return lost
   }
   const mend=(u:Unit,amount:number)=>{
    const n=Math.min(u.max-u.troops,Math.round(amount))
    u.troops+=n;touch(u).heal+=n
   }
   const log=(type:Action['type'],tacticId?:string)=>{
    for(const [id,t] of touched){const u=units.find(u=>u.id===id)!;t.troopsLeft=u.troops;t.morale=u.morale}
    actions.push({actor:actor.id,type,...(tacticId?{tacticId}:{}),targets:[...touched.values()],moraleAfter:actor.morale})
    touched.clear()
   }
   const expire=()=>{for(const s of actor.status)s.left--;actor.status=actor.status.filter(s=>s.left>0)}
   const burn=sum(actor.status.filter(s=>s.type==='burn').map(s=>s.value))
   if(burn){
    hurt(actor,Math.round(burn));log('burn')
    if(!actor.troops)continue
   }
   if(has(actor,'stun')){log('stunned');expire();continue}
   const cast=actor.morale>=100&&!has(actor,'silence')?actor.skills[actor.casts++%actor.skills.length]:null
   const skill=cast?byId(cfg.tactics,cast.id):null
   const scale=cast&&skill?((cast.level-1)*skill.growth+100)/100:1
   const kind=skill?.kind??(actor.mind>actor.force?'mind':'force'),power=skill?skill.power*scale:100
   actor.morale=cast?0:clampMorale(actor.morale+25)
   touch(actor)
   const pool=kind==='heal'?alive(actor.side).sort((a,b)=>a.troops/a.max-b.troops/b.max):alive(1-actor.side)
   const targets:Unit[]=[]
   let dealt=0
   for(let j=0;j<(skill?.targets??1)&&pool.length&&power;j++){
    const [target]=pool.splice(kind==='heal'?0:Math.floor(random()*pool.length),1)
    targets.push(target)
    if(kind==='heal'){mend(target,strength(actor,'mind',power));continue}
    const amount=strength(actor,kind,power)*180/(80+stat(target,'guard'))*counter(actor.troop,target.troop)
    dealt+=hurt(target,Math.max(1,Math.round(amount)))
    target.morale=clampMorale(target.morale+15)
   }
   for(const f of skill?.fx??[]){
    const weakest=()=>alive(actor.side).sort((a,b)=>a.troops/a.max-b.troops/b.max).slice(0,1)
    const list=f.who==='target'?targets:f.who==='self'?[actor]:f.who==='allies'?alive(actor.side):f.who==='enemies'?alive(1-actor.side):weakest()
    for(const u of list){
     if(!u.troops)continue
     const t=touch(u)
     if(f.type==='morale')u.morale=clampMorale(u.morale+f.value)
     else if(f.type==='leech')mend(u,dealt*f.value/100)
     else if(f.type==='heal')mend(u,strength(actor,'mind',f.value*scale))
     else if(f.type==='shield'){
      const n=Math.round(strength(actor,actor.force>actor.mind?'force':'mind',f.value*scale))
      u.shield+=n;t.shield+=n
     }else{
      // 同一来源的同类状态只刷新，不叠加
      const value=f.type==='burn'?strength(actor,'mind',f.value*scale)*180/(80+stat(u,'guard')):f.value
      u.status=u.status.filter(s=>s.type!==f.type||s.source!==skill!.id)
      // 施加给自己的状态会在本次行动末尾扣一次，故补一回合
      u.status.push({type:f.type,source:skill!.id,value,left:f.rounds+(u===actor?1:0)})
     }
     t.fx.push(f.type+(f.value<0?'-':''))
    }
   }
   log(skill?'tactic':'normal',skill?.id)
   expire()
  }
  rounds.push({actions})
 }
 const totals=[0,1].map(i=>sum(alive(i).map(u=>u.troops)))
 const losses=units.map(u=>{
  const lost=u.max-u.troops,dead=Math.round(lost*.3)
  return {id:u.id,lost,dead,wounded:lost-dead}
 })
 return {seed,sides,rounds,result:totals[0]===totals[1]?'draw':totals[0]>totals[1]?'win':'loss',losses}
}
export type Report=ReturnType<typeof battle>
export function casualties(p:Player,team:Team,report:Report,side=0){
 team.heroIds.forEach((h,i)=>{
  const troop=byId(cfg.heroes,h).troop,loss=report.losses[i+side*3]
  team.troops[i]-=loss.lost;p.troops[troop]-=loss.lost;p.wounded[troop]+=loss.wounded
 })
}

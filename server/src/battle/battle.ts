import {randomInt} from 'node:crypto'
import {byId,cfg,sum,type Amounts} from '../core/config.ts'
import {seasonInfo,type Realm,type Player,type Team} from '../core/model.ts'
import {bonus,effect} from '../city/economy.ts'
import {gearStats} from '../heroes/gear.ts'
import {affinity,add as enlist,armOf,best,blend,garrisoned,key,lose,traits,troopOf} from '../city/corps.ts'

const STATS=['force','mind','guard','speed'] as const
type Stat=typeof STATS[number]
export type Army=Pick<Team,'heroIds'|'formation'|'troops'>&{arms?:string[],mix?:Amounts[],rank?:number,level?:number,skills?:string[][]}
// extra 为战场规则、断粮、器械等带来的百分比加成
export function army(team:Army,w?:Realm,p?:Player,wall=0,extra:Amounts={}){
 const formation=team.formation?byId(cfg.formations,team.formation):null // 单论一将时不列阵
 const bases=new Set(team.heroIds.map(id=>byId(cfg.heroes,id).base))
 const bonds=cfg.bonds.filter(b=>b.heroIds.filter(id=>bases.has(id)).length>=b.need)
 return team.heroIds.map((id,i)=>{
  const hero=byId(cfg.heroes,id),h=p?.heroes[id]
  const limits=w&&seasonInfo(w,w.start)
  const growth=2*((h?.level??team.level??1)-1)+(h&&limits?Math.min(h.stars,limits.starCap)*6+Math.min(h.cultivation,limits.cultivationCap):0)
  const flat:Amounts={},mods:Amounts={...extra}
  const add=(to:Amounts,k:string,v:number)=>{to[k]=(to[k]??0)+v}
  if(h&&p){
   const gear=gearStats(p,h)
   for(const [k,v] of Object.entries(gear.flat))add(flat,k,v)
   for(const [k,v] of Object.entries(gear.mods))add(mods,k,v)
   for(const x of cfg.talents)for(const n of x.nodes.slice(0,h.talents[x.id]??0))add(mods,n.stat,n.value)
  }
  // 演武推演不动真兵，按已解锁的最高级满编；守军用所配之级
  // 零级表示单论其人，不计所带兵种。兵阶另抄一份，战报里的初始阵容不随战损改动
  const bare=team.rank===0,troop=p||team.arms?armOf(team,i):garrisoned(id),mix=team.mix?.[i]?{...team.mix[i]}:{[team.rank||(p?best(p,troop):1)]:Math.max(1,team.troops[i])}
  const arm=bare?{atk:1,def:1,hp:1,rank:1}:blend(troop,mix),lift=bare?1:1+affinity(id,troop,h&&limits?Math.min(h.stars,limits.starCap):h?.stars)/100,rank=arm.rank
  if(!bare)for(const [k,v] of Object.entries(traits(troop,rank,wall>0)))add(mods,k,v)
  const stat=(k:Stat)=>Math.round((k==='speed'?1:k==='guard'?arm.def:arm.atk*lift)*(hero[k]+growth+(flat[k]??0))*
   (100+(formation?.stat===k?formation.bonus:0)+sum(bonds.filter(b=>b.stat===k).map(b=>b.bonus))+(w&&p?bonus(p,w,k):0)+(k==='guard'?wall:0)+(mods[k]??0))/100)
  const stats={force:stat('force'),mind:stat('mind'),guard:stat('guard'),speed:stat('speed')}
  if(flat.morale)add(mods,'morale',flat.morale)
  for(const k of STATS)delete mods[k]
  const known=[hero.tacticId,...h?.skills??team.skills?.[i]??[]],level=p?1:Math.min(10,1+Math.floor((team.level??1)/12))
  return {heroId:id,troop,rank,mix,hp:Math.round(arm.hp*lift*1000)/1000,troops:team.troops[i],...stats,mods,skills:known.map(id=>({id,level:p?.tactics[id]??level}))}
 })
}
export type Side=ReturnType<typeof army>
// 地利：按战场增减两军各部，返回生效的条目
export type Edge={side:number,id:string,text:string}
export function terrain(sides:[Side,Side],ground:Ground):Edge[]{
 return byId(cfg.grounds.list,ground).rules.flatMap(r=>sides.flatMap((units,side)=>{
  const hit=r.side===undefined||r.side===side?units.filter(u=>u.troops>0&&(!r.troop||u.troop===r.troop||kin[u.troop]===r.troop)):[]
  for(const u of hit)for(const [k,v] of Object.entries(r.mods))u.mods[k]=(u.mods[k]??0)+v
  return hit.length?[{side,id:r.id,text:r.text}]:[]
 }))
}
// 地利只分步、弓、骑
const kin:Record<string,string>={crossbow:'bow',horsebow:'horse'}
export function counter(a:string,b:string,more=0){
 const troop=troopOf(a)
 return byId(cfg.camps,troop.camp).counter.includes(troopOf(b).camp)?1+(troop.bonus+more)/100:1
}
type Target={id:string,damage:number,heal:number,shield:number,troopsLeft:number,morale:number,fx:string[]}
type Kind='normal'|'tactic'|'open'|'follow'|'riposte'|'tide'|'brink'|'slay'|'combo'|'burn'|'poison'|'bleed'|'regen'|'stunned'|'disarmed'
type Action={actor:string,type:Kind,tacticId?:string,chain?:number,targets:Target[],moraleAfter:number}
type Status={type:string,source:string,value:number,left:number}
type Tactic=typeof cfg.tactics[number]
const clampMorale=(n:number)=>Math.max(0,Math.min(100,n))
const HARM=['burn','poison','bleed','stun','silence','disarm','vulner']
const CONTROL=['stun','silence','disarm']
const DOT=['burn','poison','bleed']
const bad=(s:Status)=>HARM.includes(s.type)||s.value<0
export function battle(sides:[Side,Side],seed=randomInt(2**32)){
 let state=seed,round=0
 const random=()=>((state=(Math.imul(state,1664525)+1013904223)>>>0)/4294967296)
 const units=sides.flatMap((side,s)=>side.map((u,i)=>{
  const skills=u.skills.map(x=>({...x,def:byId(cfg.tactics,x.id)}))
  return {...u,id:s+'-'+i,side:s,max:u.troops,morale:clampMorale((i===0?30:0)+(u.mods.morale??0)),casts:0,hits:0,answered:0,swings:0,shield:0,spent:false,status:[] as Status[],
   skills,active:skills.filter(x=>x.def.mode==='active')}
 }))
 type Unit=typeof units[number]
 const alive=(side:number)=>units.filter(u=>u.side===side&&u.troops>0)
 const total=(u:Unit,type:string)=>sum(u.status.filter(s=>s.type===type).map(s=>s.value))
 const has=(u:Unit,type:string)=>u.status.some(s=>s.type===type)
 const stat=(u:Unit,k:Stat)=>u[k]*Math.max(.3,1+total(u,k)/100)
 const strength=(u:Unit,k:'force'|'mind',percent:number)=>(u.troops*.13+9)*stat(u,k)/100*percent/100*(.92+.16*random())
 const mod=(u:Unit,k:string)=>1+(u.mods[k]??0)/100
 const weakest=(side:number)=>alive(side).sort((a,b)=>a.troops/a.max-b.troops/b.max)
 const meets=(u:Unit,type:string)=>type==='low'?u.troops<u.max*.4:type==='high'?u.troops>u.max*.8:type==='slow'?u.status.some(s=>s.type==='speed'&&s.value<0):has(u,type)
 const rounds:{actions:Action[]}[]=[]
 // 合势：同一回合内己方连续放出战法，后发者强度递增
 let chain=[0,0],actions:Action[]=[]
 const touched=new Map<string,Target>()
 const touch=(u:Unit)=>{
  let t=touched.get(u.id)
  if(!t){t={id:u.id,damage:0,heal:0,shield:0,troopsLeft:u.troops,morale:u.morale,fx:[]};touched.set(u.id,t)}
  return t
 }
 const log=(actor:Unit,type:Kind,tacticId?:string,combo=0)=>{
  for(const [id,t] of touched){const u=units.find(u=>u.id===id)!;t.troopsLeft=u.troops;t.morale=u.morale}
  actions.push({actor:actor.id,type,...(tacticId?{tacticId}:{}),...(combo?{chain:combo}:{}),targets:[...touched.values()],moraleAfter:actor.morale})
  touched.clear()
 }
 const hurt=(u:Unit,amount:number)=>{
  // 体魄越厚，同样的打击倒下的人越少
  amount=amount&&Math.max(1,Math.round(amount/u.hp))
  const absorbed=Math.min(u.shield,amount),lost=Math.min(u.troops,amount-absorbed)
  u.shield-=absorbed;u.troops-=lost
  const t=touch(u);t.damage+=lost;t.shield-=absorbed
  return lost
 }
 const mend=(u:Unit,amount:number)=>{
  const n=Math.max(0,Math.min(u.max-u.troops,Math.round(amount/u.hp*(has(u,'poison')?.5:1))))
  u.troops+=n;touch(u).heal+=n
 }
 // 酣战：第四回合起，杀伤逐轮加剧，胜负不至久拖
 const heat=()=>cfg.rules.heat[0]+Math.max(0,round-2)*cfg.rules.heat[1]
 // 一次直接打击；返回实际歼敌数
 function strike(actor:Unit,target:Unit,kind:'force'|'mind',power:number,skill:Tactic|null){
  const dodge=total(target,'dodge')+(target.mods.dodge??0)
  if(dodge&&random()*100<dodge){touch(target).fx.push('evade');return 0}
  const more=(skill?mod(actor,'skill'):mod(actor,'normal'))*Math.max(.2,1+total(actor,'amp')/100)*(round?1:mod(actor,'first'))
  const taken=Math.max(.25,1+(total(target,'vulner')-total(target,'reduce')-(target.mods.reduce??0))/100)
  const cond=skill?.cond&&meets(target,skill.cond.type)?1+skill.cond.bonus/100:1
  const amount=strength(actor,kind,power)*180/(80+stat(target,'guard'))*counter(actor.troop,target.troop,actor.mods.counter)*more*taken*cond*heat()
  const lost=hurt(target,Math.max(1,Math.round(amount)))
  target.hits++
  const thorns=total(target,'thorns')+(target.mods.thorns??0)
  if(thorns&&lost&&target.troops&&actor.troops>1)hurt(actor,Math.min((actor.troops-1)*actor.hp,Math.round(lost*target.hp*thorns/100)))
  return lost
 }
 function pick(actor:Unit,n:number,prefer?:Unit){
  const pool=alive(1-actor.side),out:Unit[]=[]
  const first=pool.filter(u=>has(u,'taunt'))
  if(prefer?.troops)out.push(prefer)
  for(let i=out.length;i<n&&out.length<pool.length;i++){
   const rest=(first.some(u=>!out.includes(u))?first:pool).filter(u=>!out.includes(u))
   // 前排挡在前头，近战骑却专寻后排
   const odds=rest.map(u=>{const t=troopOf(u.troop);return actor.troop==='horse'?t.row==='back'?2.2:1:t.row==='front'?u.troop==='shield'?2.2:1.6:1})
   let at=random()*sum(odds),k=0
   while(k<rest.length-1&&(at-=odds[k])>=0)k++
   out.push(rest[k])
  }
  return out
 }
 function effects(actor:Unit,skill:Tactic,scale:number,targets:Unit[],dealt:number){
  const main=actor.force>actor.mind?'force':'mind'
  for(const f of skill.fx){
   const list=f.who==='target'?targets:f.who==='self'?[actor]:f.who==='allies'?alive(actor.side):f.who==='enemies'?alive(1-actor.side):weakest(actor.side).slice(0,1)
   for(const u of list){
    if(!u.troops)continue
    const t=touch(u)
    if(CONTROL.includes(f.type)&&has(u,'immune')){t.fx.push('resist');continue}
    if(f.type==='morale')u.morale=clampMorale(u.morale+f.value)
    else if(f.type==='steal'){const n=Math.min(u.morale,f.value);u.morale-=n;touch(actor);actor.morale=clampMorale(actor.morale+n)}
    else if(f.type==='leech')mend(u,dealt*u.hp*f.value/100)
    else if(f.type==='heal')mend(u,strength(actor,'mind',f.value*scale)*mod(actor,'heal'))
    else if(f.type==='cleanse')u.status=u.status.filter(s=>!bad(s))
    else if(f.type==='dispel'){u.status=u.status.filter(bad);t.shield-=u.shield;u.shield=0}
    else if(f.type==='shield'){
     const n=Math.round(strength(actor,main,f.value*scale)/u.hp*(1+((actor.mods.shield??0)+(actor.mods.heal??0))/100))
     u.shield+=n;t.shield+=n
    }else{
     // 同一来源的同类状态只刷新，不叠加
     const raw=()=>strength(actor,f.type==='bleed'?'force':f.type==='burn'||f.type==='poison'||f.type==='regen'?'mind':main,f.value*scale)
     const value=f.type==='bleed'?raw()*mod(actor,'burn'):DOT.includes(f.type)?raw()*180/(80+stat(u,'guard'))*mod(actor,'burn'):f.type==='regen'?raw()*mod(actor,'heal'):f.value
     u.status=u.status.filter(s=>s.type!==f.type||s.source!==skill.id)
     // 施加给自己的状态会在本次行动末尾扣一次，故补一回合
     u.status.push({type:f.type,source:skill.id,value,left:f.rounds+(u===actor&&skill.mode==='active'?1:0)})
    }
    t.fx.push(f.type+(f.value<0?'-':''))
   }
  }
 }
 function perform(actor:Unit,x:{level:number,def:Tactic},type:Kind,prefer?:Unit){
  const skill=x.def,combo=type==='tactic'?Math.min(2,chain[actor.side]++):0
  const scale=((x.level-1)*skill.growth+100)/100*(1+combo*cfg.rules.chainBonus/100)
  // 敌方以战法打断合势
  if(type==='tactic')chain[1-actor.side]=0
  touch(actor)
  let dealt=0,targets:Unit[]=[]
  if(skill.kind==='heal'){
   targets=weakest(actor.side).slice(0,skill.targets)
   if(skill.power)for(const u of targets)mend(u,strength(actor,'mind',skill.power*scale)*mod(actor,'heal'))
  }else if(skill.power){
   targets=pick(actor,skill.targets,prefer)
   for(const u of targets){
    dealt+=strike(actor,u,skill.kind as 'force',skill.power*scale,skill)
    if(!u.troops)continue
    // 断势：以战法击中蓄势将成之敌，令其战意受挫
    if(type==='tactic'&&u.morale>=cfg.rules.breakAt&&u.morale<100){u.morale=clampMorale(u.morale-cfg.rules.breakLoss);touch(u).fx.push('break')}
    else u.morale=clampMorale(u.morale+15)
   }
  }
  effects(actor,skill,scale,targets,dealt)
  log(actor,type,skill.id,combo)
  return targets
 }
 function swing(actor:Unit,type:'normal'|'combo'){
  if(type==='normal')actor.morale=clampMorale(actor.morale+25)
  touch(actor)
  const [target]=pick(actor,1)
  if(!target){log(actor,type);return null}
  const dealt=strike(actor,target,actor.mind>actor.force?'mind':'force',actor.troop==='catapult'?200:100,null)
  target.morale=clampMorale(target.morale+15)
  if(dealt&&actor.mods.leech)mend(actor,dealt*actor.hp*actor.mods.leech/100)
  log(actor,type);actor.swings++
  return target
 }
 // 每次出手前记下各人受击数，好辨认这一下是否打中
 const poise=()=>{for(const u of units)u.answered=u.hits}
 function answer(actor:Unit,targets:Unit[]){
  for(const u of targets){
   // 闪开的这一下不算受击
   if(u.hits===u.answered)continue
   for(const x of u.skills){
   if(x.def.mode==='riposte'&&u.troops&&actor.troops&&u.hits>0&&u.hits%x.def.every===0&&!has(u,'stun'))perform(u,x,'riposte',actor)
   }
  }
 }
 // 每次出手之后：折损过半者背水一搏，击溃敌队者乘胜追击
 function aftermath(actor:Unit,foes:number){
  for(const u of units)if(u.troops>0&&!u.spent&&u.troops<u.max*.5){
   u.spent=true
   if(alive(1-u.side).length)for(const x of u.skills)if(x.def.mode==='brink')perform(u,x,'brink')
  }
  if(actor.troops>0&&alive(1-actor.side).length&&alive(1-actor.side).length<foes)for(const u of alive(actor.side))for(const x of u.skills)if(x.def.mode==='slay'&&alive(1-u.side).length)perform(u,x,'slay')
 }
 for(;round<8&&alive(0).length&&alive(1).length;round++){
  actions=[];chain=[0,0]
  // 两军轮流出手：各自由快到慢，最快者所在一方先动。快者占先机，而不致一轮尽占
  const order=()=>{
   const [a,b]=[0,1].map(s=>units.filter(u=>u.side===s).sort((x,y)=>stat(y,'speed')-stat(x,'speed')))
   const [p,q]=stat(a[0],'speed')>=stat(b[0],'speed')?[a,b]:[b,a]
   return p.flatMap((u,i)=>[u,q[i]]).concat(q.slice(p.length)).filter(Boolean)
  }
  if(!round)for(const u of order())for(const x of u.skills)if(x.def.mode==='open'&&u.troops>0&&alive(1-u.side).length)perform(u,x,'open')
  if(round)for(const u of order())for(const x of u.skills)if(x.def.mode==='tide'&&(round+1)%x.def.every===0&&u.troops>0&&alive(1-u.side).length&&!has(u,'stun'))perform(u,x,'tide')
  for(const actor of order()){
   if(!actor.troops)continue
   const foes=alive(1-actor.side).length
   if(!alive(1-actor.side).length)break
   for(const type of [...DOT,'regen'] as ('burn'|'poison'|'bleed'|'regen')[]){
    const n=total(actor,type)
    if(!n||!actor.troops)continue
    if(type==='regen')mend(actor,n)
    else hurt(actor,Math.round(n))
    log(actor,type)
   }
   if(!actor.troops)continue
   const expire=()=>{for(const s of actor.status)s.left--;actor.status=actor.status.filter(s=>s.left>0)}
   if(has(actor,'stun')){log(actor,'stunned');expire();continue}
   if(actor.morale>=100&&!has(actor,'silence')&&actor.active.length){
    const x=actor.active[actor.casts++%actor.active.length]
    actor.morale=0;poise()
    const hit=perform(actor,x,'tactic')
    if(x.def.kind!=='heal')answer(actor,hit)
   }else if(has(actor,'disarm')){
    actor.morale=clampMorale(actor.morale+25);touch(actor);log(actor,'disarmed')
   }else if(actor.troop==='catapult'&&round%2){
    // 装填：隔一回合才发一轮
    actor.morale=clampMorale(actor.morale+25)
   }else{
    const swings=has(actor,'combo')?2:1
    for(let i=0;i<swings&&actor.troops&&alive(1-actor.side).length;i++){
     poise()
     const target=swing(actor,i?'combo':'normal')
     for(const x of actor.skills)if(x.def.mode==='follow'&&actor.swings%x.def.every===0&&actor.troops&&alive(1-actor.side).length)perform(actor,x,'follow',target??undefined)
     if(target)answer(actor,[target])
    }
   }
   aftermath(actor,foes)
   expire()
  }
  rounds.push({actions})
 }
 const totals=[0,1].map(i=>sum(alive(i).map(u=>u.troops)))
 const losses=units.map(u=>{
  const lost=u.max-u.troops,dead=Math.round(lost*.3)
  return {id:u.id,lost,dead,wounded:lost-dead}
 })
 return {seed,sides,rounds,ground:'plain' as Ground,terrain:[] as Edge[],result:totals[0]===totals[1]?'draw':totals[0]>totals[1]?'win':'loss',losses}
}
// 战场景致：回放取景与地利都看它
export type Ground='plain'|'steppe'|'wood'|'rock'|'river'|'wall'
export const grounds:Ground[]=['plain','wood','rock','river','wall']
export type Report=ReturnType<typeof battle>
// 伤亡入册：伤兵营装不下的重伤者不治；战报里的伤亡一并改准
export function casualties(p:Player,team:Team,report:Report,side=0){
 let room=Math.max(0,effect(p,'clinic').beds-sum(Object.values(p.wounded))-sum(p.queues.filter(j=>j.kind==='heal').map(j=>j.count)))
 team.heroIds.forEach((_,i)=>{
  const troop=armOf(team,i),loss=report.losses[i+side*3],gone=lose(team.mix[i],loss.lost)
  let hurt=Math.min(loss.wounded,room)
  room-=hurt;loss.wounded=hurt;loss.dead=loss.lost-hurt
  // 高级兵先救
  for(const t of Object.keys(gone).map(Number).sort((a,b)=>b-a)){
   const n=gone[t],saved=Math.min(hurt,n)
   enlist(team.mix[i],String(t),-n);enlist(p.troops,key(troop,t),-n);enlist(p.wounded,key(troop,t),saved);hurt-=saved
  }
  team.troops[i]-=loss.lost
 })
}

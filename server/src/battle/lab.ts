// 沙盘：阵容推演与全区对战统计。
import {byId,cfg,check,integer,object,own,str,type Data} from '../core/config.ts'
import {army,battle,terrain,type Army,type Ground,type Report} from './battle.ts'
import {checkForms} from '../heroes/heroes.ts'
import {foeRank} from '../city/corps.ts'
import {effect,need} from '../city/economy.ts'
import type {Player,Team} from '../core/model.ts'
import type {Context} from '../core/context.ts'

type Tab={n:number,win:number}
type Meta={heroes:Record<string,Tab>,squads:Record<string,Tab>}
const empty=():Meta=>({heroes:{},squads:{}})
const slot=(w:{id:string,season:number})=>`meta:${w.id}:${w.season}`
// 每场玩家之间的交战都记一笔
export function note(c:Context,b:Report,p:Player,foe:Player){
 if(b.result==='draw')return
 const k=slot(c.w),m=c.db.get<Meta>(k)??empty()
 for(const [s,who] of [p,foe].entries()){
  const ids=b.sides[s].map(u=>u.heroId),win=(b.result==='win')===(s===0)
  const add=(d:Record<string,Tab>,id:string)=>{const x=d[id]??={n:0,win:0};x.n++;if(win)x.win++}
  for(const id of ids)add(m.heroes,id)
  add(m.squads,[ids[0],...ids.slice(1).sort()].join())
  const own=who.lifetime
  own.duel=(own.duel??0)+1;if(win)own.duelWin=(own.duelWin??0)+1
 }
 // 阵容过多时舍去最冷门的
 const rows=Object.entries(m.squads)
 if(rows.length>400)m.squads=Object.fromEntries(rows.sort((x,y)=>y[1].n-x[1].n).slice(0,300))
 c.db.put(k,m)
}
function side(c:Context,p:Player,x:unknown){
 object(x)
 const n=effect(p,'keep').unitCap
 if(x.teamId!==undefined){const t=own(p.teams,str(x.teamId));return army({...t,troops:[n,n,n]} as Team,c.w,p)}
 check(Array.isArray(x.heroIds)&&x.heroIds.length===3,'请选满三名武将')
 const heroIds=x.heroIds.map(h=>byId(cfg.heroes,str(h)).id),formation=byId(cfg.formations,x.formation??'wedge').id
 check(new Set(heroIds).size===3,'武将不可重复上阵')
 checkForms(heroIds)
 // mine 为真则用自己养成的武将，否则按给定等级的白板推演
 if(x.mine===true){for(const id of heroIds)own(p.heroes,id);return army({heroIds,formation,troops:[n,n,n],teamId:''} as Team,c.w,p)}
 return army({heroIds,formation,troops:[n,n,n],rank:foeRank(n),level:integer(x.level??30,1,cfg.rules.levelCap)} as Army)
}
export function lab(c:Context,p:Player,type:string,d:Data){
 need(p,5)
 if(type==='lab.meta'){
  const m=c.db.get<Meta>(slot(c.w))??empty()
  const top=(x:Record<string,Tab>,least:number)=>Object.entries(x).filter(([,v])=>v.n>=least).sort((a,b)=>(b[1].win+2)/(b[1].n+4)-(a[1].win+2)/(a[1].n+4)).slice(0,30).map(([id,v])=>({id,...v}))
  return {heroes:top(m.heroes,3),squads:top(m.squads,2),duel:p.lifetime.duel??0,win:p.lifetime.duelWin??0}
 }
 const a=side(c,p,d.a),b=side(c,p,d.b),ground=byId(cfg.grounds.list,d.ground??'plain').id as Ground,edges=terrain([a,b],ground),tally={win:0,draw:0,loss:0},n=60
 let kept=0,left=0,rounds=0,sample:Report|null=null
 for(let i=0;i<n;i++){
  const r=battle([a,b]);tally[r.result as 'win']++;rounds+=r.rounds.length
  kept+=r.losses.slice(0,3).reduce((s,x)=>s+x.lost,0);left+=r.losses.slice(3).reduce((s,x)=>s+x.lost,0)
  sample??=Object.assign(r,{ground,terrain:edges})
 }
 const full=a.reduce((s,u)=>s+u.troops,0)
 return {...tally,n,rounds:rounds/n,lossRate:kept/n/full,killRate:left/n/full,report:{...sample!,side:0}}
}

// 兵种：四营九种，各十级。士卒按「兵种+级」入册（如 shield5），一支兵可混编数级。
import {byId,cfg,check,sum,values,type Amounts} from '../core/config.ts'
import type {Player,Realm,Team} from '../core/model.ts'

export const TIERS=cfg.troops[0].tiers.length
const troops=new Map(cfg.troops.map(t=>[t.id,t])),heroes=new Map(cfg.heroes.map(h=>[h.id,h]))
export const troopOf=(id:unknown)=>{const t=troops.get(String(id));check(t,'未找到指定项目');return t}
export const campOf=(troop:string)=>byId(cfg.camps,troopOf(troop).camp)
export const key=(troop:string,tier:number)=>troop+tier
export function parse(id:unknown){
 const m=/^([a-z]+)([1-9]\d*)$/.exec(typeof id==='string'?id:''),tier=Number(m?.[2])
 check(m&&troops.has(m[1])&&tier>=1&&tier<=TIERS,'未找到指定项目')
 return {troop:m[1],tier}
}
export const spec=(id:string)=>{const {troop,tier}=parse(id);return troopOf(troop).tiers[tier-1]}
export const count=(p:Amounts,troop:string)=>{let n=0;for(let i=1;i<=TIERS;i++)n+=p[troop+i]??0;return n}
export const fresh=(n:number):Amounts=>Object.fromEntries(['shield','spear','bow','horse'].map(t=>[key(t,1),n]))
export function add(d:Amounts,id:string,n:number){const x=(d[id]??0)+n;if(x>0)d[id]=x;else delete d[id]}
// 兵营开到几级兵；未到者说明所差
export const barred=(p:Player,camp:string,tier:number)=>{
 const c=byId(cfg.camps,camp),g=c.gates[tier-1],lack=c.gates.slice(0,tier).find(x=>x.tech&&!p.techs.includes(x.tech))
 return p.buildings.keep<byId(cfg.buildings,camp).unlock?`${c.name}尚未开放`:p.buildings[camp]<g.level?`${c.name}须达到${g.level}级`:lack?`需先在太史院研究「${byId(cfg.techs,lack.tech).name}」`:''
}
export function best(p:Player,troop:string){
 const c=campOf(troop)
 let n=1
 while(n<TIERS&&p.buildings[c.id]>=c.gates[n].level&&(!c.gates[n].tech||p.techs.includes(c.gates[n].tech!)))n++
 return n
}
// 各营随主城同步升级时，该有几级兵
export const dueRank=(keep:number)=>cfg.camps[0].gates.filter(g=>g.level<=keep).length
// 临时敌军按带兵多寡配级，与同等带兵上限的城主相当
export const foeRank=(n:number)=>Math.max(1,dueRank(byId(cfg.buildings,'keep').levels.filter(l=>l.effect.unitCap!<=n).length-2))
export const mean=(p:Player)=>Math.round(sum(cfg.camps.slice(0,3).map(c=>best(p,c.troops[0])))/3)

// ---- 武将带兵 ----
// 不指明时带本职兵种；守军的弓骑两系各分两种，由编号而定
export const native=(heroId:string)=>heroes.get(heroId)!.troop
export const garrisoned=(heroId:string)=>{const t=native(heroId),odd=Number(heroId.slice(1))%2;return odd&&t==='bow'?'crossbow':odd&&t==='horse'?'horsebow':t}
export const armOf=(team:{heroIds:string[],arms?:string[]},i:number)=>team.arms?.[i]??native(team.heroIds[i])
const engineers=new Set((cfg.rules.engineers as unknown as string[]).flat())
// 本将所带为擅长兵种时，攻击与生命的加成 %
export function affinity(heroId:string,troop:string,stars=0){
 const h=heroes.get(heroId)!,camp=troopOf(troop).camp
 return camp===campOf(h.troop).id||camp==='workshop'&&engineers.has(heroId)?cfg.rules.affinity.quality[h.quality]+stars*cfg.rules.affinity.star:0
}
// 一支兵合成一份属性：各级按人数加权
const base=cfg.troops.find(t=>t.id==='spear')!.tiers[0]
const REF={atk:base.atk,def:base.def,hp:base.hp}
export const skillAt=(rank:number)=>rank>=10?3:rank>=7?2:rank>=4?1:0
export function blend(troop:string,mix:Amounts){
 const t=troopOf(troop),rows=Object.entries(mix).filter(([,n])=>n>0),n=sum(rows.map(x=>x[1]))||1
 const avg=(k:'atk'|'def'|'hp'|'load'|'tier')=>sum(rows.map(([tier,x])=>t.tiers[+tier-1][k]*x))/n
 const rank=rows.length?Math.max(1,Math.round(avg('tier'))):1
 return rows.length?{atk:avg('atk')/REF.atk,def:avg('def')/REF.def,hp:avg('hp')/REF.hp,load:avg('load'),rank}:{atk:t.tiers[0].atk/REF.atk,def:t.tiers[0].def/REF.def,hp:t.tiers[0].hp/REF.hp,load:t.tiers[0].load,rank}
}
export const traits=(troop:string,rank:number,guard=false)=>{
 const s=troopOf(troop).skill,at=skillAt(rank),out:Amounts={}
 for(const list of guard?[s.mods,s.guard]:[s.mods])for(const [k,v] of Object.entries(list))out[k]=(out[k]??0)+v[at]
 return out
}
// 一队三支兵，战车至多一支
export function choose(heroIds:string[],picks:unknown,old?:Team){
 check(picks===undefined||Array.isArray(picks)&&picks.length===3)
 const arms=picks===undefined?heroIds.map(h=>{const i=old?.heroIds.indexOf(h)??-1;return i<0?native(h):armOf(old!,i)}):(picks as unknown[]).map(x=>troopOf(x).id)
 if(arms.filter(a=>troopOf(a).camp==='workshop').length>1){
  check(picks===undefined,'每队至多编入一种战车')
  let seen=false
  return arms.map((a,i)=>{const cart=troopOf(a).camp==='workshop';if(cart&&seen)return native(heroIds[i]);seen||=cart;return a})
 }
 return arms
}
// 配兵：先取高级，同种兵的几支平分；limits 为各支人数上限
export function draft(free:Amounts,arms:string[],limits:number[]):Amounts[]{
 const out:Amounts[]=arms.map(()=>({})),room=[...limits]
 for(const troop of new Set(arms)){
  const slots=arms.flatMap((a,i)=>a===troop?[i]:[])
  for(let tier=TIERS;tier;tier--){
   let left=free[key(troop,tier)]??0
   for(;left>0;){
    const open=slots.filter(i=>room[i]>0)
    if(!open.length)break
    const each=Math.max(1,Math.floor(left/open.length))
    for(const i of open){const n=Math.min(each,room[i],left);if(n){out[i][tier]=(out[i][tier]??0)+n;room[i]-=n;left-=n}}
   }
  }
 }
 return out
}
export function put(team:Team,mix:Amounts[]){team.mix=mix;team.troops=mix.map(m=>sum(values(m)))}
// 除却某些队伍所带，册上还剩多少
export function spare(p:Player,teams:Team[]):Amounts{
 const free={...p.troops}
 for(const t of teams)t.mix.forEach((m,i)=>{for(const [tier,n] of Object.entries(m))free[key(armOf(t,i),+tier)]=(free[key(armOf(t,i),+tier)]??0)-n})
 return free
}
// 某级兵在册少了：从在家的队伍里抽出，不致册外有兵
export function trim(p:Player,w:Realm){
 const away=new Set(values(w.marches).filter(m=>m.playerId===p.id).map(m=>m.teamId)),free=spare(p,values(p.teams))
 for(const [id,n] of Object.entries(free))if(n<0){
  let lack=-n
  const {troop,tier}=parse(id)
  for(const t of values(p.teams))if(!away.has(t.teamId))t.mix.forEach((m,i)=>{
   const x=armOf(t,i)===troop?Math.min(lack,m[tier]??0):0
   if(x){add(m,String(tier),-x);t.troops[i]-=x;lack-=x}
  })
 }
}
// 战损：自低级起按比例摊派，零头归低级
export function lose(mix:Amounts,lost:number){
 const all=sum(values(mix)),tiers=Object.keys(mix).map(Number).sort((a,b)=>a-b),out:Amounts={}
 let left=Math.min(lost,all)
 for(const [i,t] of tiers.entries()){
  const n=i===tiers.length-1?left:Math.min(left,mix[t],Math.ceil(lost*mix[t]/all))
  out[t]=n;left-=n
 }
 // 末级不够摊的，由其余各级补上
 for(const t of tiers)if(out[t]>mix[t]){let over=out[t]-mix[t];out[t]=mix[t];for(const k of tiers){const n=Math.min(over,mix[k]-out[k]);out[k]+=n;over-=n}}
 return out
}
export const speedOf=(team?:Team)=>team?Math.min(...team.heroIds.map((_,i)=>troopOf(armOf(team,i)).tiers[0].speed)):100
export const loadOf=(team:Team)=>sum(team.heroIds.map((_,i)=>blend(armOf(team,i),team.mix[i]).load*team.troops[i]))/100
export const lootOf=(team:Team)=>Math.max(0,...team.heroIds.map((_,i)=>team.troops[i]>0?traits(armOf(team,i),blend(armOf(team,i),team.mix[i]).rank).loot??0:0))
// 一军在图上的样子：以级数最高的一部为准
export const lead=(units:{rank:number}[])=>({rank:Math.max(...units.map(u=>u.rank))})
export const banner=(team:Team)=>lead(team.heroIds.map((_,i)=>blend(armOf(team,i),team.mix[i])))
export const code=(u:{troop:string,rank:number})=>u.troop+u.rank

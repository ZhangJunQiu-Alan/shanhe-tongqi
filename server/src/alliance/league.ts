// 同盟赛季：每日结产、积分结算、发奖与重置。长期成长一概不动。
import {cfg,check,integer,sum,values,type Amounts,type Data} from '../core/config.ts'
import type {Context} from '../core/context.ts'
import {key,type Point} from '../core/hex.ts'
import {dayOf,freshTowns,ms,newLeague,seasonEnd,type Player,type Realm} from '../core/model.ts'
import {returnHome,tile} from '../world/march.ts'
import {cancelRally,pending,uproot} from '../world/rally.ts'
import {guild,syncMembers} from './alliance.ts'
import {spend,stock} from './ledger.ts'
import {areas} from './land.ts'
import {refund} from './town.ts'
import {settleWars,tally} from './war.ts'
import {grant} from './cosmetics.ts'

const A=cfg.alliance,S=A.season
type Row={id:string,name:string,tag:string,badge:{form:number,color:number},level:number,points:number,score:Amounts,cities:number,area:number}
type Mate={id:string,name:string,season:number,total:number,feats:Amounts}
export type Closed={n:number,start:number,end:number,rows:Row[],people:Record<string,Mate[]>,deeds:Record<string,Amounts>}
const recordKey=(w:Realm,n:number)=>`league:${w.id}:${n}`
export const dayEnd=(w:Realm)=>w.start+ms(w,w.league.day*86400)
const people=(w:Realm,id:string):Mate[]=>{
 const a=w.alliances[id]
 return Object.keys(a.roles).map(id=>({id,name:w.roster[id]?.name??'',season:a.ledger[id]?.season??0,total:a.ledger[id]?.total??0,feats:a.ledger[id]?.now??{}})).sort((x,y)=>y.season-x.season||y.total-x.total)
}
function standings(c:Context):Row[]{
 const w=c.w,area=areas(w)
 for(const a of values(w.alliances))tally(w,a,c.now)
 return values(w.alliances).sort((x,y)=>y.points-x.points||x.id.localeCompare(y.id)).map(a=>{
  return {id:a.id,name:a.name,tag:a.tag,badge:a.badge,level:a.level,points:Math.floor(a.points),score:Object.fromEntries(S.scores.map(s=>[s.id,Math.floor(a.score[s.id]??0)])),cities:a.cities.length,area:area[a.id]??0}
 })
}
// 每日结一次产出，并收驻军口粮；口粮尚未定数时不收
export function payday(c:Context){
 const w=c.w,rate=A.garrison.foodPerThousandDay
 for(const a of values(w.alliances)){
  tally(w,a,c.now)
  if(!rate)continue
  const men=sum(values(w.marches).filter(m=>m.status==='stationed'&&w.cities[tile(m.to).cityId??'']?.allianceId===a.id).map(m=>sum(c.player(m.playerId).teams[m.teamId].troops)))
  spend(c,a,{food:Math.min(stock(a,'food'),Math.ceil(men/1000*rate))},'garrison')
 }
}
// 结算。整季存成一条记录，有此记录便不再发奖，重复调用无碍
export function settleLeague(c:Context){
 const w=c.w,{n,start}=w.league,k=recordKey(w,n)
 if(c.db.get(k))return false
 settleWars(c)
 const rows=standings(c),closed:Closed={n,start,end:c.now,rows,people:Object.fromEntries(rows.map(r=>[r.id,people(w,r.id)])),deeds:Object.fromEntries(rows.map(r=>[r.id,w.alliances[r.id].deeds]))}
 c.db.put(k,closed)
 const ranked=rows.filter(r=>r.points>0),everyone=rows.flatMap(r=>closed.people[r.id]).filter(m=>m.season>0).sort((x,y)=>y.season-x.season)
 for(const r of rows){
  const at=ranked.indexOf(r)+1
  w.alliances[r.id].honors.unshift({n,place:at,points:r.points,cities:r.cities})
  const tokens=(at?cfg.season.places.find(x=>at<=x.rank)!.tokens:0)+r.cities*cfg.season.tokensPerCity
  const title=at?S.titles.find(x=>at<=x.rank):undefined
  for(const m of closed.people[r.id]){
   const p=c.player(m.id);(p.leagues??=[]).unshift({n,alliance:r.name,place:at,season:m.season,valor:m.feats.valor??0})
   const place=everyone.findIndex(x=>x.id===m.id)+1
   const personal=place?S.personal.find(x=>place<=x.rank):undefined,extra=personal?.rewards??{}
   const ids=new Set([title?.id,title?.frameId,personal?.id,personal?.frameId])
   const got=[...ids].flatMap(id=>id?[grant(c,p,id)]:[]).filter(Boolean)
   c.mail(p,`同盟赛季第${n}季结算`,`${r.name}本季积分${r.points}，${at?`位列第${at}名`:'未进入排名'}，占有城关${r.cities}座。你的本季贡献为${m.season}。${got.length?`所得${got.join('、')}。`:''}`,{...extra,...(tokens?{tokens:(extra.tokens??0)+tokens}:{})})
  }
 }
 if(ranked.length)c.chronicle(`同盟赛季第${n}季结束，${ranked[0].name}位列第一。`)
 return true
}
// 只清赛季数据：城关、工事、积分与战事。等级、科技、仓库、累计贡献、战功与流水照旧
export function resetLeague(c:Context){
 const w=c.w
 for(const a of values(w.alliances))syncMembers(c,a)
 for(const r of values(w.rallies))if(r.kind==='city'||!r.kind)cancelRally(c,r)
 for(const x of values(w.cities))refund(c,x)
 const gone=new Set(Object.keys(w.builds))
 w.cities=freshTowns();w.builds={};w.wars=[]
 for(const a of values(w.alliances)){
  Object.assign(a,{cities:[],points:0,score:{},deeds:{},orders:[],routes:[],marks:[],pointsAt:c.now})
  for(const x of values(a.ledger)){x.season=0;delete x.now}
 }
 for(const m of values(w.marches)){
  if(m.base&&gone.has(key(m.base)))delete m.base
  const lost=(pt:Point)=>!!tile(pt).cityId||gone.has(key(pt))
  if(!w.marches[m.id]||m.status==='returning')continue
  // 未动身的，出发地已失便撤；往城关工事去的也作罢
  if(pending(m)&&(lost(m.from)||lost(m.to)))uproot(c,m)
  else if(lost(m.to)&&m.action!=='scout'&&!m.rallyId)returnHome(c,m)
 }
 // 集结往城寨的留着；其队伍若驻在已撤的要塞，归来时自会回主城
 w.league=newLeague(w,c.now,w.league.n+1,[...w.league.past,w.league.n])
 c.push('land',{});c.push('league',{n:w.league.n})
 for(const a of values(w.alliances))c.push('alliance.update',a,Object.keys(a.roles))
}
// 赛季到期的结算与重置由 core/season.ts 的换季一并办理
export function leagueTick(c:Context){
 const w=c.w
 if(c.now>=dayEnd(w)){payday(c);w.league.day=Math.max(w.league.day+1,dayOf(w,c.now))}
}
export function league(c:Context,p:Player,type:string,d:Data){
 const w=c.w
 if(type==='league.past'){
  const n=integer(d.n,1),x=c.db.get<Closed>(recordKey(w,n))
  check(x,'没有该季记录')
  return {season:{n:x.n,start:x.start,end:x.end,rows:x.rows.slice(0,50),people:x.people[p.allianceId??'']??[],deeds:x.deeds?.[p.allianceId??'']??{}}}
 }
 const a=p.allianceId?guild(w,p):null,{id,n,start,past}=w.league
 return {league:{id,n,start,end:seasonEnd(w)},rows:standings(c).slice(0,50),people:a?people(w,a.id):[],past,honors:a?.honors??[],mine:p.leagues??[]}
}

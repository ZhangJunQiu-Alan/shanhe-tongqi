// 世界BOSS：每日北京时间二十时起，中心与四角各一只，全区共打。一次攻击以副本推演，不动真兵
import {credit,deed} from '../alliance/ledger.ts'
import {army,battle,terrain,type Report} from '../battle/battle.ts'
import {record} from '../city/economy.ts'
import {type Amounts,type Data,DAY,cfg,check,str,sum} from '../core/config.ts'
import type {Context} from '../core/context.ts'
import {N,type Point,disc,distance,point} from '../core/hex.ts'
import type {Player,Realm} from '../core/model.ts'
import {type Boss,type BossCycle,cycleSpan as SPAN,cycleStart,dateOf} from './clock.ts'
import {ready} from '../heroes/heroes.ts'
import {clearing,den} from './nodes.ts'
import {scene} from './combat.ts'
import {appearance,grant} from '../alliance/cosmetics.ts'

const A=cfg.alliance.boss
export {cycleStart}
export const bossWake=(w:Realm)=>w.boss.over?w.boss.start+DAY:w.boss.end
const specOf=(b:Boss)=>A.list.find(x=>x.spot===b.spot)!
const statusOf=(B:BossCycle,b:Boss,now:number)=>b.hp<=0?'killed':B.over||now>=B.end?'expired':'alive'
// 锚点附近最近的空地；城寨不让位
function lair(w:Realm,at:number[]){
 const x=Math.round(at[0]*(cfg.map.width-1)),y=Math.round(at[1]*(cfg.map.height-1)),c=point(y*N+x)
 for(let n=0;n<N;n++){
  const i=disc(c,n).filter(i=>distance(point(i),c)===n&&den(w,i)).sort((a,b)=>a-b)[0]
  if(i!==undefined)return point(i)
 }
}
function open(c:Context,s:number){
 const w=c.w,id=dateOf(s)
 w.boss={id,start:s,end:s+SPAN,list:[]}
 for(const x of A.list){
  const pt=lair(w,x.at)
  if(!pt)continue
  clearing(c,pt)
  w.boss.list.push({...pt,id:`${id}:${x.spot}`,spot:x.spot,name:x.name,level:x.level,hp:x.hp,max:x.hp,killedAt:0,settled:false,hits:{}})
 }
 c.push('boss.cycle',{})
}
function close(c:Context){
 const w=c.w,B=w.boss
 for(const b of B.list)settle(c,b)
 B.over=true
 c.db.put(`boss:${w.id}:${B.id}`,B,c.now+A.keepDays*DAY)
 c.push('boss.cycle',{})
}
// 到点收场、开新一轮。长期停机后一步跳到当下这一轮：已过的记作空轮，未开的等到点再开，错过的不补
const blank=(s:number):BossCycle=>({id:dateOf(s),start:s,end:s+SPAN,list:[],over:true})
export function bossTick(c:Context,through=c.now){
 const w=c.w
 if(!w.boss.over&&(c.now>=w.boss.end||w.boss.start<cycleStart(c.now)))close(c)
 if(!w.boss.over)return
 const s=cycleStart(through)
 if(through>=s+SPAN){if(w.boss.start<s)w.boss=blank(s)}
 else if(s>c.now){if(w.boss.start<s-DAY)w.boss=blank(s-DAY)}
 else if(w.boss.start<s)open(c,s)
}
// 参战资格与伤害分记：clearZero 为真时零伤害者也算参战；旧档无 joined 者看 by
const joinedIn=(h:Boss['hits'][string],id:string)=>A.clearZero?(h.joined??h.by)[id]>0:h.by[id]>0
export const ranked=(b:Boss)=>Object.entries(b.hits).filter(([,h])=>h.n>0).sort(([,x],[,y])=>y.n-x.n||x.at-y.at)
const tierOf=(list:{top:number|null,rewards:Amounts}[],place:number)=>list.find(t=>t.top===null||place<=t.top)?.rewards
const merge=(...list:(Amounts|undefined)[])=>{const o:Amounts={};for(const x of list)for(const [k,n] of Object.entries(x??{}))o[k]=(o[k]??0)+n;return o}
// 结一只：击杀即结，时限到时补结；settled 判重
function settle(c:Context,b:Boss,killed=b.hp<=0){
 if(b.settled)return
 b.settled=true
 const x=specOf(b),live=(id:string)=>c.exists(id)
 const outcome=killed?'已击杀':'未击杀'
 if(!killed&&!A.rankOnExpire)return
 const rows=ranked(b),guilds=new Map<string,typeof rows>()
 for(const [i,[id,h]] of rows.entries()){
  if(!live(id))continue
  const place=i+1,rewards=merge(tierOf(x.rank,place),x.extra.find(t=>t.top!==null&&place<=t.top)?.rewards)
  const p=c.player(id),got=awards(c,p,x.spot,'all',place)
  c.mail(p,'世界BOSS名次奖励',`你在${b.name}的伤害排名第${place}，本轮${outcome}。${got.length?`所得${got.join('、')}。`:''}请查收奖励。`,rewards)
  for(const aid of Object.keys(h.by)){
   if(!h.by[aid]||!c.w.alliances[aid]?.roles[id])continue
   if(!guilds.has(aid))guilds.set(aid,[])
   guilds.get(aid)!.push([id,h])
  }
 }
 for(const [aid,list] of guilds){
  for(const [i,[id]] of guildRank(list,aid).entries()){
   const p=c.player(id),got=awards(c,p,x.spot,'guild',i+1)
   if(got.length)c.mail(p,'世界BOSS同盟榜奖励',`你在${b.name}的同盟伤害榜排名第${i+1}，本轮${outcome}。所得${got.join('、')}。`)
  }
 }
 if(!killed)return
 for(const [id,h] of Object.entries(b.hits)){
  // 攻击时在盟者方有通关资格；贡献记入其攻击时所在、眼下仍在的同盟
  if(!live(id)||A.clearFor!=='participants'||!Object.keys(h.joined??h.by).some(k=>joinedIn(h,k)))continue
  const p=c.player(id)
  c.mail(p,'世界BOSS通关奖励',`${b.name}已被击败，你参与了这场讨伐，请查收通关奖励。`,x.clear)
  const a=p.allianceId?c.w.alliances[p.allianceId]:undefined
  if(a&&joinedIn(h,a.id))credit(c,a,id,x.contribution,'boss',{id:b.id})
 }
}
function awards(c:Context,p:Player,spot:string,scope:'all'|'guild',place:number){
 const got:string[]=[]
 for(const x of A.titles){
  if(x.scope!==scope||place>x.rank||!(x.spot===spot||x.spot==='corner'&&spot!=='center'))continue
  const seen=(c.w.boss.awarded??={})[p.id]??=[]
  for(const id of [x.id,x.frameId]){
   if(!id||seen.includes(id))continue
   const note=grant(c,p,id)
   if(note){seen.push(id);got.push(note)}
  }
 }
 return got
}
const guildRank=(rows:ReturnType<typeof ranked>,aid:string)=>rows.sort(([,x],[,y])=>y.by[aid]-x.by[aid]||x.at-y.at)
export const bossView=(w:Realm,b:Boss,now:number)=>({id:b.id,name:b.name,spot:b.spot,q:b.q,r:b.r,level:b.level,hp:b.hp,max:b.max,end:w.boss.end,status:statusOf(w.boss,b,now)})
// 图上所见：本轮未收场者，存活与已击杀都标出
export const bossesNear=(w:Realm,now:number,near:(pt:Point)=>boolean)=>w.boss.over?[]:w.boss.list.filter(near).map(b=>bossView(w,b,now))
const usedOf=(p:Player,w:Realm)=>p.boss?.cycle===w.boss.id?p.boss.used:0
// 推演：以队伍此刻的兵力连战数合，折损只记在战报里
function trial(c:Context,p:Player,team:Player['teams'][string],b:Boss){
 const w=c.w,mine={...team,troops:[...team.troops]},foe={...specOf(b).foe,troops:[...specOf(b).foe.troops]},ground=scene(w,b)
 let report:Report|undefined,dealt=0
 for(let i=0;i<A.bouts&&sum(mine.troops)&&sum(foe.troops);i++){
  const sides:Parameters<typeof battle>[0]=[army(mine,w,p),army(foe)],edges=terrain(sides,ground),r=battle(sides),lost=r.losses.slice(3).map(l=>l.lost)
  mine.troops=mine.troops.map((n,j)=>n-r.losses[j].lost);foe.troops=foe.troops.map((n,j)=>n-lost[j]);dealt+=sum(lost)
  // 数合并作一份战报：首合的阵容，诸合的回合接续，伤亡累计
  if(!report)report=Object.assign(r,{ground,terrain:edges})
  else{report.rounds.push(...r.rounds);report.losses.forEach((l,j)=>{l.lost+=r.losses[j].lost;l.dead+=r.losses[j].dead;l.wounded+=r.losses[j].wounded});report.result=r.result}
 }
 return {report:report!,dealt}
}
function attack(c:Context,p:Player,d:Data){
 const w=c.w,B=w.boss,b=B.list.find(x=>x.id===str(d.bossId))
 check(b,'未找到该世界BOSS')
 check(!B.over&&c.now<B.end&&b.hp>0,b.hp>0?'本轮世界BOSS已结束':'该世界BOSS已被击败')
 const used=usedOf(p,w)
 check(used<A.times,'本轮挑战次数已用完')
 check(p.home,'请先迁入出生州')
 const team=ready(p,w,d.teamId)
 if(A.stamina){check(p.stamina>=A.stamina,'体力不足');p.stamina-=A.stamina}
 const {report,dealt}=trial(c,p,team,b),damage=Math.min(b.hp,dealt),a=p.allianceId?w.alliances[p.allianceId]:undefined
 b.hp-=damage
 const h=b.hits[p.id]??={n:0,at:c.now,name:p.name,allianceId:null,alliance:'',times:0,by:{}}
 Object.assign(h,{name:p.name,allianceId:a?.id??null,alliance:a?.name??'',times:h.times+1})
 if(a){const j=h.joined??={};j[a.id]=(j[a.id]??0)+1}
 if(damage){h.n+=damage;h.at=c.now;if(a)h.by[a.id]=(h.by[a.id]??0)+damage}
 p.boss={cycle:B.id,used:used+1}
 record(p,'boss');deed(c,a,'boss')
 const shown=c.report(p,`世界BOSS·${b.name}`,report,0,{sim:true})
 if(b.hp<=0){b.killedAt=c.now;settle(c,b,true);c.chronicle(`${b.name}已被讨平，${p.name}给出了最后一击。`)}
 const view=bossView(w,b,c.now)
 c.push('boss.update',{id:b.id,hp:b.hp,max:b.max,status:view.status})
 return {player:p,report:shown,damage,boss:view,left:A.times-used-1}
}
const placeOf=(b:Boss)=>new Map(ranked(b).map(([id],i)=>[id,i+1]))
export function boss(c:Context,p:Player,type:string,d:Data){
 const w=c.w,B=w.boss
 if(type==='boss.attack')return attack(c,p,d)
 if(type==='boss.info'){
  const next=B.over||c.now>=B.end?cycleStart(c.now)+DAY:B.start+DAY,live=!B.over&&c.now<B.end
  return {cycle:B.id?{id:B.id,start:B.start,end:B.end,next}:null,left:live?A.times-usedOf(p,w):A.times,limit:A.times,
   list:B.list.map(b=>({id:b.id,spot:b.spot,name:b.name,q:b.q,r:b.r,level:b.level,hp:b.hp,max:b.max,killedAt:b.killedAt,status:statusOf(B,b,c.now)}))}
 }
 check(type==='boss.detail','不支持的消息类型','UNKNOWN')
 const b=B.list.find(x=>x.id===str(d.bossId));check(b,'未找到该世界BOSS')
 const place=placeOf(b),a=p.allianceId?w.alliances[p.allianceId]:undefined,mine=b.hits[p.id],x=specOf(b)
 return {boss:bossView(w,b,c.now),
  all:ranked(b).slice(0,50).map(([id,h],i)=>({id,name:h.name,alliance:h.alliance,n:h.n,place:i+1,hero:w.roster[id]?.hero,...appearance(c.players.get(id)??w.roster[id],c.now)})),
  // 同盟榜只计为本盟打出的伤害，换盟者带不走旧盟所打
  guild:a?guildRank(ranked(b).filter(([id,h])=>Object.hasOwn(a.roles,id)&&h.by[a.id]>0),a.id).map(([id,h],i)=>({id,name:h.name,n:h.by[a.id],place:i+1,hero:w.roster[id]?.hero,...appearance(c.players.get(id)??w.roster[id],c.now)})):[],
  mine:mine?{n:mine.n,place:place.get(p.id)??null,times:mine.times}:null,
  rewards:{rank:x.rank,extra:x.extra,clear:x.clear,contribution:x.contribution,clearFor:A.clearFor,rankOnExpire:A.rankOnExpire,titles:A.titles}}
}

import {randomInt} from 'node:crypto'
import {byId,cfg,check,integer,resources,str,sum,values,type Amounts,type Data} from '../core/config.ts'
import {disc,distance,index,key,N,point,unkey,type Point} from '../core/hex.ts'
import {type March,type Player,type Realm,type Team} from '../core/model.ts'
import {bonus,capacity,earn,effect,record} from '../city/economy.ts'
import {loadOf,lootOf} from '../city/corps.ts'
import {allied} from '../alliance/war.ts'
import {loyal,refusal} from './estate.ts'
import {tally} from '../alliance/trend.ts'
import {mark} from '../core/stats.ts'
import type {Context} from '../core/context.ts'

const S=cfg.war.sites,HOUR=3600000
const kinds=cfg.war.camps.map(c=>c.id)
const marks=['food','wood','stone','iron','coin','mob']
const siteKeys=cfg.map.tiles.map((_,i)=>key(point(i)))
const hourAfter=(now:number)=>(Math.floor(now/HOUR)+1)*HOUR
// 世界BOSS与狩猎野怪所在之格，占地与城寨同论
export const beast=(w:Realm,k:string)=>!!w.hunt?.list[k]||!w.boss?.over&&!!w.boss?.list.some(b=>key(b)===k)
export function emptySite(w:Realm,pt:Point){
 const i=index(pt),k=key(pt)
 return i>=0&&!cfg.map.tiles[i].cityId&&!w.homes[k]&&!w.builds[k]&&!w.holds[k]&&!w.nodes[k]&&!w.camps[k]&&!beast(w,k)
}
// 江面与山岭上不生资源与野怪
const dry=(i:number)=>!['river','mountain'].includes(cfg.map.tiles[i].terrain)
function add(w:Realm,i:number,kind:string){
 const k=siteKeys[i],level=cfg.map.tiles[i].level
 if(kind==='mob')w.camps[k]={kind:kinds[randomInt(kinds.length)],level,mob:true}
 else w.nodes[k]={kind,level,left:S.total[level-1],total:S.total[level-1]}
}
// ---- 占地：图上物件都比一格大，彼此须留出余地，画面才不会叠在一起 ----
// 城池四周留空的圈数，大城更广
export const cityReach=(tier:number)=>tier>3?2:1
const cityLand=new Set(cfg.map.cities.flatMap(c=>disc(c,cityReach(c.tier))))
const cityYard=new Set(cfg.map.cities.flatMap(c=>disc(c,cityReach(c.tier)+1)))
const around=(pt:Point,n:number,hit:(k:string)=>unknown)=>disc(pt,n).some(i=>hit(siteKeys[i]))
// 点位：四邻不得有城寨或别的点位
const roomy=(w:Realm,i:number)=>dry(i)&&!cityLand.has(i)&&emptySite(w,point(i))&&!around(point(i),1,k=>w.homes[k]||w.holds[k]||w.builds[k]||w.nodes[k]||w.camps[k]||beast(w,k))
// BOSS与野怪的落点：四邻无城寨、无同类、无人采集，点位与野怪营地可以让开
export const den=(w:Realm,i:number)=>{const pt=point(i),k=siteKeys[i];return dry(i)&&!cityLand.has(i)&&!cfg.map.tiles[i].cityId&&!w.homes[k]&&!w.builds[k]&&!w.holds[k]&&!around(pt,1,k=>w.homes[k]||w.holds[k]||w.builds[k]||beast(w,k)||w.nodes[k]&&gathering(w,unkey(k)))}
// 主城与城寨落在何处不妥；四邻无人的点位可以让开
export function crowded(w:Realm,pt:Point,home:boolean,self=''){
 if((home?cityYard:cityLand).has(index(pt))||around(pt,1,k=>w.homes[k]&&w.homes[k]!==self||w.holds[k]||w.builds[k]||beast(w,k))||home&&around(pt,2,k=>w.homes[k]&&w.homes[k]!==self))return '离其他城寨太近，请换一处空地'
 if(around(pt,1,k=>w.nodes[k]&&gathering(w,unkey(k))))return '附近有队伍正在采集，请换一处空地'
 return null
}
export function clearing(c:Context,pt:Point){
 const w=c.w
 for(const i of disc(pt,1)){
  const k=siteKeys[i]
  if(!w.nodes[k]&&!w.camps[k])continue
  delete w.nodes[k];delete w.camps[k];c.sitesChanged=true
  for(const m of values(w.marches))if(m.status==='outbound'&&(m.action==='raid'||m.action==='gather')&&key(m.to)===k)m.siteLost=true
  c.local('map.update',{...point(i),node:null,camp:null},[point(i)])
 }
}
function starterSlots(home:Point){
 return disc(home,S.starterRange).filter(i=>dry(i)&&cfg.map.tiles[i].level===1&&distance(home,point(i))>1)
}
function starterLacks(w:Realm,slots:number[]){
 const missing=new Set(marks)
 for(const i of slots){
  const k=siteKeys[i],n=w.nodes[k]
  if(n)missing.delete(n.kind)
  if(w.camps[k])missing.delete('mob')
 }
 return missing
}
// 依次取用，取一处便划去其四邻
function pack(slots:number[]){
 const out:number[]=[],gone=new Set<number>()
 for(const i of slots)if(!gone.has(i)){out.push(i);for(const x of disc(point(i),1))gone.add(x)}
 return out
}
export function starterRoom(w:Realm,home:Point){
 const slots=starterSlots(home)
 return pack(slots.filter(i=>roomy(w,i))).length>=starterLacks(w,slots).size
}
export function seedStarter(w:Realm,home:Point){
 const slots=starterSlots(home),missing=starterLacks(w,slots),room=slots.filter(i=>roomy(w,i)),added:Point[]=[]
 // 随手摆放偶尔摆不下，多试几回；仍不成则按次序排
 let spots=pack(room)
 for(let n=0;n<8;n++){const other=pack(shuffled(room));if(other.length>=missing.size){spots=other;break}}
 for(const kind of missing){
  const i=spots.pop()
  if(i===undefined)break
  add(w,i,kind);added.push(point(i))
 }
 return added
}
function shuffled(a:number[]){
 const out=[...a]
 for(let i=out.length-1;i>0;i--){const j=randomInt(i+1);[out[i],out[j]]=[out[j],out[i]]}
 return out
}
const blocks:number[][]=[]
const [width,height]=S.block
for(let y=0;y<N;y+=height)for(let x=0;x<N;x+=width){
 const cells:number[]=[]
 for(let r=y;r<Math.min(y+height,N);r++)for(let c=x;c<Math.min(x+width,N);c++)cells.push(r*N+c)
 blocks.push(cells)
}
export function refreshSites(c:Context,through=c.now){
 const w=c.w
 if(w.sitesAt>c.now)return
 w.sitesAt=hourAfter(c.now)
 const marches=values(w.marches)
 const active=new Set(marches.filter(m=>m.status==='working'&&m.action==='gather').map(m=>key(m.to)))
 for(const m of marches)if(m.status==='outbound'&&(m.action==='raid'||m.action==='gather'&&!active.has(key(m.to))))m.siteLost=true
 // 回放离线期间的整点时，只需生成最后一张图。正在采的点仍保留。
 if(w.sitesAt<=through)return
 w.nodes=Object.fromEntries(Object.entries(w.nodes).filter(([k])=>active.has(k)))
 w.camps={}
 c.sitesChanged=true
 for(const k of Object.keys(w.homes)){
  const home=unkey(k)
  if(cfg.map.tiles[index(home)].level===1)seedStarter(w,home)
 }
 const taken=new Set([...cityLand,...[...[w.homes,w.holds,w.builds,w.nodes,w.camps,w.hunt?.list??{}].flatMap(x=>Object.keys(x)),...w.boss?.over?[]:w.boss?.list.map(key)??[]].flatMap(k=>disc(unkey(k),1))])
 for(const block of blocks){
  const pool=block.filter(i=>dry(i)&&!taken.has(i))
  const target=(n:number)=>Math.round(n*block.length/(width*height))
  const draw=(kind:string)=>{
   while(pool.length){
    const n=randomInt(pool.length),i=pool[n]
    pool[n]=pool[pool.length-1];pool.pop()
    if(taken.has(i))continue
    add(w,i,kind);for(const x of disc(point(i),1))taken.add(x)
    return
   }
  }
  const reserved=block.filter(i=>dry(i)&&w.nodes[siteKeys[i]]).length,mobs=block.filter(i=>dry(i)&&w.camps[siteKeys[i]]).length
  const first=randomInt(resources.length)
  for(let i=0;i<target(S.nodes)-reserved;i++)draw(resources[(first+i)%resources.length])
  for(let i=0;i<target(S.mobs)-mobs;i++)draw('mob')
 }
 c.push('camps',{next:w.sitesAt})
}
export const gathering=(w:Realm,at:Point)=>values(w.marches).find(m=>m.action==='gather'&&m.status==='working'&&key(m.to)===key(at))
export function gathered(m:March,now:number){
 return Math.floor((m.load??0)*Math.min(1,Math.max(0,(now-m.start)/(m.end-m.start))))
}
export function nodeView(w:Realm,pt:Point,now:number,p?:Player,m=gathering(w,pt)??null){
 const node=w.nodes[key(pt)]
 if(!node)return null
 return {...pt,...node,...m?{left:node.left-gathered(m,now),playerId:m.playerId,name:w.roster[m.playerId]?.name??'',end:m.end,...p?{ally:allied(w,p,m.playerId)}:{}}:{}}
}
export function showNode(c:Context,pt:Point,id:string){
 // 采集者是敌是友因人而异，由发送时按各人所属分别标明
 const a=c.w.roster[id]?.allianceId
 c.local('map.update',{...pt,node:nodeView(c.w,pt,c.now)},[pt],[id],a?Object.keys(c.w.alliances[a]?.roles??{}):[])
}
export function gatherBlock(c:Context,p:Player,m?:March){
 if(!m)return
 if(allied(c.w,p,m.playerId))return '此处已有自己或盟友的队伍采集'
 if(loyal(c.w,p,m.playerId,c.now))return '臣服期内不可攻击宗主'
 const defender=c.player(m.playerId)
 if(defender.protectedUntil>c.now)return refusal(defender,c.now)
}
export function work(c:Context,p:Player,m:March,team:Team){
 // 采集与整点刷新同按现实时间计，不随区服倍速；生平头一次采集从快
 const node=c.w.nodes[key(m.to)]
 const base=24*sum(cfg.rules.station.buildings.map(({id,resource})=>effect(p,id)[resource]))
 const carry=Math.max(1,Math.floor(base*S.carryShare*loadOf(team)/(3*effect(p,'keep').unitCap)))
 const load=Math.min(carry,node.left),seconds=S.seconds*load/carry/(1+bonus(p,c.w,'gather')/100)*(p.lifetime.gather?1:S.firstShare)
 Object.assign(m,{status:'working',load,cargo:{kind:node.kind,level:node.level},start:c.now,end:c.now+Math.max(1,Math.round(seconds*1000))})
 delete m.path
 showNode(c,m.to,p.id)
}
export function stopGathering(c:Context,m:March){
 const k=key(m.to),n=c.w.nodes[k]
 m.load=n?Math.min(n.left,gathered(m,c.now)):0
 if(!n||!m.load)return
 c.sitesChanged=true;n.left-=m.load
 if(!n.left)delete c.w.nodes[k]
}
export function deliverGather(c:Context,p:Player,m:March){
 if(!m.cargo||!m.load)return
 const {kind,level}=m.cargo
 const left=m.load-Math.max(0,Math.min(m.load,capacity(p,c.w)-p.resources[kind]))
 earn(p,c.w,{[kind]:m.load-left})
 if(left)c.mail(p,'采集物资','仓库已满，剩余采集物资可在邮件领取。',{[kind]:left})
 const milestone=mark(p,cfg.quests)
 record(p,'gather');tally(c.w,'gathers')
 if(level>=S.high){record(p,'gatherHigh');tally(c.w,'gathersHigh')}
 milestone(c.db,c.now)
}
export function searchSites(w:Realm,home:Point,d:Data){
 const kind=str(d.kind),level=integer(d.level,1,8),resource=resources.includes(kind)
 check(resource||kind==='mob'||kinds.includes(kind),'请选择资源或野怪')
 let best:Point|null=null,least=Infinity
 for(const [k,s] of Object.entries(resource?w.nodes:w.camps)){
  if((kind!=='mob'&&s.kind!==kind)||s.level!==level)continue
  const pt=unkey(k),far=distance(home,pt)
  if(far<least||far===least&&index(pt)<index(best!)){best=pt;least=far}
 }
 return best
}
export function checkRaid(p:Player,level:number){
 check(level<=p.mobLevel+1,'请先击败上一级野怪')
}
export function raidWin(c:Context,p:Player,m:March){
 const w=c.w,k=key(m.to),site=w.camps[k],kind=byId(cfg.war.camps,site.kind),loot:Amounts={}
 const milestone=mark(p,cfg.quests)
 c.sitesChanged=true;delete w.camps[k];record(p,'camp');tally(w,'camps')
 milestone(c.db,c.now)
 if(site.level>=S.high)record(p,'campHigh')
 for(const [id,n] of Object.entries(kind.loot)){
  const x=n*site.level*(1+lootOf(p.teams[m.teamId])/100),whole=Math.floor(x)+Number(randomInt(1000)<x%1*1000)
  if(whole)loot[id]=whole
 }
 earn(p,w,loot,true)
 if(site.level>p.mobLevel){
  p.mobLevel=site.level
  c.mail(p,'野怪首胜奖励','首次击败该等级野怪，点击领取奖励。',Object.fromEntries(Object.entries(S.firstWin).map(([id,n])=>[id,id==='tokens'?n:n*site.level])))
 }
 c.local('map.update',{...m.to,camp:null},[m.to],[p.id])
}

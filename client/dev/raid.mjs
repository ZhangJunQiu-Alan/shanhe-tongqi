// 世界BOSS与同盟狩猎巡览的布景服：内存库，见有名为「山河会」的同盟便开一轮世界BOSS（两榜有数、已击杀一只），并由盟友发起一支待发的狩猎集结。
// 用法：node client/dev/raid.mjs <端口>
import {listen} from '../../server/src/core/server.ts'
import {sqlite} from '../../server/src/core/storage.ts'
import {cfg} from '../../server/src/core/config.ts'
import {N,disc,distance,key,point} from '../../server/src/core/hex.ts'
import {den,emptySite} from '../../server/src/world/nodes.ts'
import {cycleStart,dateOf} from '../../server/src/world/clock.ts'
import {newPlayer,uid} from '../../server/src/core/model.ts'
import {appearance,schedule} from '../../server/src/alliance/cosmetics.ts'
const port=+process.argv[2],db=sqlite(':memory:')
await listen({port,dev:true,db,downloadRate:1e9})
const names=['沈砚','顾长川','陆听雪','萧寒','谢临渊']
function lair(w,at){
 const c=point(Math.round(at[1]*(cfg.map.height-1))*N+Math.round(at[0]*(cfg.map.width-1)))
 for(let n=0;n<N;n++){const i=disc(c,n).filter(i=>distance(point(i),c)===n&&den(w,i)).sort((a,b)=>a-b)[0];if(i!==undefined)return point(i)}
}
function seed(k){
 const w=db.get(k),a=Object.values(w.alliances).find(a=>a.name==='山河会')
 if(!a||a.raided)return
 const now=Date.now(),me=Object.keys(a.roles)[0],home=db.get('player:'+me).home
 if(!home||!Object.keys(w.hunt.list).length)return
 const mates=names.map((name,i)=>{
  const p=newPlayer(w,now);p.name=name;p.buildings.keep=12+i;p.allianceId=i<4?a.id:null
  const at=disc(home,7+i).map(point).find(x=>emptySite(w,x)&&distance(x,home)>2+i)
  p.home=at;w.homes[key(at)]=p.id;w.roster[p.id]={name,merit:0,allianceId:p.allianceId,keep:p.buildings.keep,seen:now}
  db.put('player:'+p.id,p);return p
 })
 const {titles,frames}=cfg.alliance.cosmetics
 const owner=db.get('player:'+me)
 ;[owner,...mates.slice(0,4)].forEach((p,i)=>{
  const title=titles[[0,1,2,4,5][i]],frame=frames[i]
  p.title=title.id;p.frame=frame.id
  p.titles[p.title]=title.days?now+title.days*86400000:0
  p.frames[p.frame]=frame.days?now+frame.days*86400000:0
  const hero=Object.keys(p.heroes)[i%Object.keys(p.heroes).length]
  Object.assign(w.roster[p.id],appearance(p,now),{hero})
  schedule(w,p)
  db.put('player:'+p.id,p)
  ;(w.chat.world??=[]).push({id:uid(),channel:'world',playerId:p.id,name:p.name,hero,keep:p.buildings.keep,alliance:a.name,at:now-(5-i)*10000,
   text:['今夜齐攻麒麟。','先锋已到，等候军令！','我率骑兵守住东侧。','弓手已就位。','预祝诸位旗开得胜！'][i]})
 })
 mates.slice(0,4).forEach((p,i)=>{a.roles[p.id]=i?'member':'deputy';a.ledger[p.id]??={total:0,season:0,balance:0}})
 // 本轮世界BOSS：已开场一小时，三小时后截止；西北那只已被击杀
 const start=Math.max(cycleStart(now),now-36e5),id=dateOf(start),foe={name:'临江阁',id:'foe'}
 w.boss={id,start,end:now+3*36e5,list:[]}
 for(const x of cfg.alliance.boss.list){
  const pt=lair(w,x.at);if(!pt)continue
  for(const i of disc(pt,1)){const k2=key(point(i));delete w.nodes[k2];delete w.camps[k2]}
  const hits={},hit=(p,n,al,j)=>{hits[p.id]={n,at:now-j*6e4,name:p.name,allianceId:al?.id??null,alliance:al?.name??'',times:1+j%2,by:al?{[al.id]:n}:{}}}
  mates.forEach((p,j)=>hit(p,Math.round(x.hp*(0.11-j*0.018)),j<4?a:j===4?foe:null,j))
  const dead=x.spot==='nw',dealt=Object.values(hits).reduce((s,h)=>s+h.n,0)
  w.boss.list.push({...pt,id:`${id}:${x.spot}`,spot:x.spot,name:x.name,level:x.level,hp:dead?0:x.hp-dealt,max:x.hp,killedAt:dead?now-9e5:0,settled:dead,hits})
 }
 // 盟友发起的狩猎集结，半小时后出发
 const prey=Object.values(w.hunt.list).filter(x=>x.tier==='elite').sort((x,y)=>distance(x,home)-distance(y,home))[0],lead=mates[1]
 const rid=uid(),mid=uid(),target={q:prey.q,r:prey.r},depart=now+18e5
 w.marches[mid]={id:mid,playerId:lead.id,teamId:'1',action:'hunt',from:lead.home,to:target,start:now,end:depart,status:'waiting',rallyId:rid,size:5400}
 w.rallies[rid]={id:rid,leader:lead.id,allianceId:a.id,target,at:now-3e5,depart,end:depart,marchIds:[mid],engine:'none',kind:'hunt',huntId:prey.id}
 a.raided=true
 db.put(k,w,now+1000);console.log('SEEDED')
}
setInterval(()=>{for(const k of db.keys('realm:'))try{seed(k)}catch(e){console.error(e)}},300)

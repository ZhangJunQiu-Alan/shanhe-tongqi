import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg,DAY,resources,sum} from '../src/core/config.ts'
import {disc,distance,index,key,N,point,unkey,type Point} from '../src/core/hex.ts'
import {ATLAS,type March,type Player,type Realm} from '../src/core/model.ts'
import {effect} from '../src/city/economy.ts'
import {nextWake} from '../src/core/context.ts'
import {Game} from '../src/core/game.ts'
import {emptySite,gathered} from '../src/world/nodes.ts'
import {ring,gates} from '../scripts/terrain.ts'
import {setup,rivals,team,type Seat} from './support.ts'

const HOUR=3600000,env=(t:Parameters<typeof setup>[0],scale=1)=>setup(t,true,scale)
type Env=ReturnType<typeof setup>
function player(e:Env,a:Seat,fn:(p:Player)=>void){
 const p=a.state();fn(p);e.db.put('player:'+p.id,p)
}
function world(e:Env,a:Seat,fn:(w:Realm)=>void){
 const w=a.realm();fn(w);e.db.put('realm:'+w.id,w,nextWake(w))
}
const start=(e:Env,a:Seat,action:string,pt:Point)=>{
 const m=a.call('march.start',{...pt,action,teamId:'1'}).march as March
 e.advance(m.end-e.now())
 return a.realm().marches[m.id]
}
const stage=(e:Env,m:March)=>e.advance(m.end-e.now())
const close=(a:Seat,level=1)=>disc(a.state().home!,6).map(point).find(p=>cfg.map.tiles[index(p)].level===level&&emptySite(a.realm(),p))!
function node(e:Env,a:Seat,at:Point,left:number,kind='food'){
 world(e,a,w=>{delete w.camps[key(at)];w.nodes[key(at)]={kind,level:cfg.map.tiles[index(at)].level,left,total:left}})
}
function mob(e:Env,a:Seat,at:Point,level:number){
 world(e,a,w=>{delete w.nodes[key(at)];w.camps[key(at)]={kind:'bandit',level,mob:true}})
}
function supplies(e:Env,a:Seat,n:number){
 player(e,a,p=>{
  for(const r of resources)p.resources[r]=0
  p.teams['1'].troops=[n,n,n]
 })
}

test('八级方环、九州、关隘旧址与直线行军',t=>{
 const e=env(t),a=e.join('ring');a.high()
 for(const [i,tile] of cfg.map.tiles.entries()){
  const x=i%N,y=Math.floor(i/N)
  assert.equal(tile.level,ring(x,y))
  assert.equal(tile.level,cfg.map.tiles[x*N+y].level)
  assert.ok(tile.region>=1&&tile.region<=9)
 }
 assert.equal(cfg.map.tiles[0].level,1);assert.equal(cfg.map.tiles[75*N+75].level,8)
 assert.deepEqual(cfg.map.cities.filter(c=>c.kind==='gate').map(index),gates)
 const home=a.state().home!
 for(const kind of ['mountain','river']){
  const at=point(cfg.map.tiles.findIndex(t=>t.terrain===kind))
  const plan=a.call('march.plan',at)
  assert.equal(plan.seconds,distance(home,at)*cfg.map.secondsPerStep)
  assert.ok(['plain','steppe'].includes(plan.ground))
 }
})

test('外圈出生与每屏密度，map.view 稀疏，map.search 按类型等级取最近',t=>{
 const e=env(t),a=e.join('atlas');a.high()
 const home=a.state().home!,w=a.realm(),v=a.call('map.view',{...home,radius:6})
 assert.equal(cfg.map.tiles[index(home)].level,1)
 assert.equal(v.tiles.length,1)
 assert.deepEqual(v.tiles[0],{...home,home:a.id,ownerName:a.state().name,keep:9,skin:'',shield:a.state().protectedUntil,alliance:null,power:a.state().power!.total,friend:true})
 assert.ok(v.nodes.every((n:Point)=>distance(n,home)>1))
 for(const kind of [...resources,'mob']){
  const at=a.call('map.search',{kind,level:1})
  assert.ok(distance(home,at)<=6)
  const sites=kind==='mob'?w.camps:w.nodes
  assert.equal(distance(home,at),Math.min(...Object.entries(sites).filter(([,s])=>s.level===1&&(kind==='mob'||s.kind===kind)).map(([k])=>distance(home,unkey(k)))))
 }
 assert.throws(()=>a.call('map.search',{kind:'bad',level:1}),/请选择资源或野怪/)
 assert.throws(()=>a.call('map.search',{kind:'food',level:9}))
 assert.throws(()=>a.call('map.view',{...home,radius:19}))
 const at=a.call('map.search',{kind:'mob',level:1}),kind=w.camps[key(at)].kind
 assert.deepEqual(a.call('map.search',{kind,level:1}),at)
 assert.equal(Object.keys(w.nodes).length>=1800,true)
 const counts=(sites:Realm['nodes']|Realm['camps'])=>Array.from({length:30},(_,i)=>{
  const x=9*(i%10+1)+3,y=13*(2+Math.floor(i/10))+2
  return Object.keys(sites).filter(k=>{const cell=index(unkey(k)),q=cell%N,r=Math.floor(cell/N);return q>=x&&q<x+9&&r>=y&&r<y+13}).length
 })
 const average=(ns:number[])=>sum(ns)/ns.length
 assert.ok(average(counts(w.nodes))>=8&&average(counts(w.nodes))<=12)
 assert.ok(average(counts(w.camps))>=3&&average(counts(w.camps))<=5)
 world(e,a,w=>{w.nodes={}})
 assert.equal(a.call('map.search',{kind:'food',level:1}),null)
})

for(const scale of [1,60])test('按现实整点刷新，保留正在采集的点 · '+scale,t=>{
 const e=env(t,scale),a=e.join('clock');a.high()
 const due=a.realm().sitesAt,sent:unknown[]=[]
 e.game.send=x=>{if(x.push==='camps')sent.push(x.data)}
 const near=close(a),travel=Math.ceil(distance(a.state().home!,near)*cfg.map.secondsPerStep*1000/scale)
 e.advance(due-e.now()-travel-2)
 supplies(e,a,800)
 node(e,a,near,80000)
 const m=start(e,a,'gather',near)
 assert.equal(m.status,'working')
 const before=a.realm()
 e.advance(1);assert.equal(a.realm().sitesAt,due)
 e.advance(1);const after=a.realm()
 assert.equal(after.sitesAt,due+HOUR);assert.deepEqual(sent,[{next:due+HOUR}])
 assert.deepEqual(after.nodes[key(near)],before.nodes[key(near)])
 assert.notDeepEqual(after.nodes,before.nodes);assert.notDeepEqual(after.camps,before.camps)
 assert.ok(Object.keys(after.nodes).every(k=>!after.homes[k]&&!after.camps[k]))
 stage(e,m);stage(e,a.realm().marches[m.id])
 assert.ok(a.state().resources.food>0)
})

test('满载、采空、召回、回城入库与溢出邮件',t=>{
 const e=env(t),a=e.join('gather');a.high()
 supplies(e,a,1000)
 const pt=close(a)
 node(e,a,pt,90000)
 const m=start(e,a,'gather',pt)
 assert.ok(m.load!>0&&m.load!<90000)
 const before=a.call('map.view',{...pt,radius:0}).nodes[0]
 assert.deepEqual([before.playerId,before.name,before.ally,before.end],[a.id,a.state().name,true,m.end])
 e.advance(Math.floor((m.end-e.now())/2))
 const partial=gathered(m,e.now())
 assert.equal(a.call('map.view',{...pt,radius:0}).nodes[0].left,90000-partial)
 assert.equal(a.state().resources.food,0)
 const back=a.call('march.recall',{marchId:m.id}).march as March
 assert.equal(back.load,partial);assert.equal(a.realm().nodes[key(pt)].left,90000-partial)
 assert.equal(a.state().resources.food,0);stage(e,back)
 assert.equal(a.state().resources.food,partial)
 const filled=start(e,a,'gather',pt);stage(e,filled)
 assert.equal(a.realm().nodes[key(pt)].left,90000-partial-filled.load!)
 assert.equal(a.state().resources.food,partial)
 stage(e,a.realm().marches[filled.id]);assert.equal(a.state().resources.food,partial+filled.load!)
 node(e,a,pt,137,'coin')
 player(e,a,p=>{p.resources.coin=effect(p,'store').capacity-10})
 const last=start(e,a,'gather',pt);assert.equal(last.load,137)
 stage(e,last);assert.equal(a.realm().nodes[key(pt)],undefined)
 stage(e,a.realm().marches[last.id])
 assert.equal(a.state().resources.coin,effect(a.state(),'store').capacity)
 assert.equal(a.state().mail.find(m=>m.title==='采集物资')?.rewards.coin,127)
 assert.equal(a.state().stats.gather,3)
})

test('新手保护、免战及同盟都禁止抢占；胜队续采，败队带货回城',t=>{
 const e=rivals(t),{a,b,c,ids}=e,pt=e.free(c.state().home!,2,4)
 supplies(e,a,1850);supplies(e,c,20)
 node(e,a,pt,90000)
 const old=start(e,c,'gather',pt)
 assert.equal(old.status,'working')
 const attack=()=>a.call('march.start',{...pt,teamId:'1',action:'gather'}).march as March
 assert.throws(attack,/保护期/)
 assert.throws(()=>e.d.call('march.start',{...pt,teamId:'1',action:'gather'}),/盟友/)
 c.call('dev.grant',{items:{truce8:1}});c.call('item.use',{itemId:'truce8'})
 world(e,a,w=>{w.wars=[{id:'w',a:ids[0],b:ids[1],start:e.now(),end:e.now()+HOUR,by:a.id,score:{}}]})
 player(e,c,p=>{p.shield!.from=e.now()})
 assert.throws(attack,/免战/)
 world(e,a,w=>{w.wars=[];w.pacts=[{id:'p',a:ids[0],b:ids[1],state:'active',at:e.now(),end:0,by:a.id}]})
 // 友盟停用，旧盟约不再当作盟友
 assert.notEqual(b.call('map.view',{...pt,radius:0}).nodes[0].ally,true)
 world(e,a,w=>{w.pacts=[]})
 player(e,c,p=>{p.shield=null;p.protectedUntil=0})
 // 将强队移动到附近，保证途中不会在守队采完后才抵达。
 const oldHome=a.state().home!,near=e.free(pt,1,2)
 player(e,a,p=>{p.home=near})
 world(e,a,w=>{delete w.homes[key(oldHome)];w.homes[key(near)]=a.id})
 const order=attack()
 assert.equal(a.state().protectedUntil,e.now())
 const carried=gathered(old,order.end)
 assert.ok(carried>0)
 stage(e,order)
 const w=a.realm()
 assert.equal(w.marches[order.id].status,'working')
 assert.equal(w.marches[old.id].status,'returning');assert.equal(w.marches[old.id].load,carried)
 assert.equal(w.nodes[key(pt)].left,90000-carried)
 assert.equal(c.state().resources.food,0);stage(e,w.marches[old.id])
 assert.equal(c.state().resources.food,carried)
})

test('后来到达的敌队若战败，原采集队继续；在途再次确认保护',t=>{
 const e=env(t),a=e.join('weak'),b=e.join('strong')
 a.high();b.high()
 const at=close(b),home=a.state().home!,near=disc(at,2).map(point).find(p=>emptySite(a.realm(),p))!
 player(e,a,p=>{p.home=near;p.teams['1'].troops=[1,1,1]})
 player(e,b,p=>{p.protectedUntil=0;p.lifetime.gather=1})
 world(e,a,w=>{delete w.homes[key(home)];w.homes[key(near)]=a.id})
 node(e,a,at,90000)
 const stronger=start(e,b,'gather',at),order={...at,action:'gather',teamId:'1'}
 let m=a.call('march.start',order).march as March
 player(e,b,p=>{p.protectedUntil=e.now()+HOUR})
 stage(e,m);assert.equal(a.state().reports.length,0)
 stage(e,a.realm().marches[m.id]);player(e,b,p=>{p.protectedUntil=0})
 m=a.call('march.start',order).march
 stage(e,m)
 assert.equal(a.realm().marches[stronger.id].status,'working')
 assert.equal(a.realm().marches[m.id].status,'returning')
 assert.equal(a.state().reports[0].won,'loss')
})

test('采集按现实时间计，头一次从快；江面不生点位',t=>{
 for(const scale of [1,60]){
  const e=env(t,scale),a=e.join('pace');a.high()
  const at=close(a);node(e,a,at,900000)
  const first=start(e,a,'gather',at)
  assert.equal(first.end-first.start,cfg.war.sites.seconds*cfg.war.sites.firstShare*1000)
  stage(e,first);stage(e,a.realm().marches[first.id])
  const second=start(e,a,'gather',at)
  assert.equal(second.end-second.start,cfg.war.sites.seconds*1000)
  const w=a.realm()
  for(const k of [...Object.keys(w.nodes),...Object.keys(w.camps)])if(k!==key(at))assert.notEqual(cfg.map.tiles[index(unkey(k))].terrain,'river')
 }
})

test('野怪逐级解锁，消耗体力，首胜奖每级一次',t=>{
 const e=env(t),a=e.join('raid');a.high()
 const at=close(a),raid=()=>start(e,a,'raid',at)
 mob(e,a,at,2)
 assert.throws(raid,/先击败上一级/)
 player(e,a,p=>{p.stamina=0})
 mob(e,a,at,1);assert.throws(raid,/体力不足/)
 player(e,a,p=>{p.stamina=100})
 for(const level of [1,1,2]){
  mob(e,a,at,level)
  const stamina=a.state().stamina,m=a.call('march.start',{...at,teamId:'1',action:'raid'}).march
  assert.equal(a.state().stamina,stamina-cfg.war.campStamina)
  stage(e,m);const back=a.realm().marches[m.id]
  assert.equal(a.realm().camps[key(at)],undefined)
  assert.equal(a.state().mobLevel,level)
  assert.equal(a.state().mail.filter(m=>m.title==='野怪首胜奖励').length,level)
  stage(e,back)
 }
 mob(e,a,at,4);assert.throws(raid,/先击败上一级/)
})

for(const state of ['working','returning'])test('换季清理采集与未入库负重 · '+state,t=>{
 cfg.season.wipe=true;t.after(()=>{cfg.season.wipe=false}) // V1.2 起换季默认不清档，此为清档路径
 const e=env(t),a=e.join('season');a.high()
 const pt=close(a),now=e.now(),travel=distance(a.state().home!,pt)*cfg.map.secondsPerStep*1000
 player(e,a,p=>{p.mobLevel=3;p.resources.food=0})
 node(e,a,pt,1800)
 const m=start(e,a,'gather',pt)
 assert.equal(m.status,'working')
 if(state==='returning')stage(e,m)
 const remaining=state==='returning'?Math.floor(travel/2):1
 world(e,a,w=>{w.start=e.now()-cfg.season.days*DAY+remaining;w.phase=3})
 assert.equal(a.realm().marches[m.id].status,state)
 e.advance(remaining)
 assert.equal(a.state().season,2);assert.equal(a.state().resources.food,3100);assert.equal(a.state().mobLevel,0)
 assert.deepEqual(a.realm().marches,{})
 assert.ok(Object.keys(a.realm().nodes).length>1800)
 assert.ok(e.now()>now)
})

test('旧舆图在启动时迁移，退回领地队伍，保留兵力、城址、城关、城寨和工事',t=>{
 const e=env(t),a=e.join('atlas2');a.high()
 const now=e.now(),pt=close(a),home=a.state().home!,city=cfg.map.cities[0],w=a.realm()
 const m:March={id:'old',playerId:a.id,teamId:'1',from:home,to:pt,action:'farm',status:'working',start:now,end:now+1}
 const fort=disc(home,4).map(point).find(n=>key(n)!==key(pt)&&emptySite(w,n))!
 const castle={...pt,id:'s',kind:'stockade',playerId:a.id,name:'营寨',level:1,start:0,end:0,hp:1000,at:now,calm:0}
 const build={...fort,id:'f',kind:'fort',allianceId:'a',by:a.id,start:0,end:0,hp:1000}
 const p=a.state();Object.assign(p,{lands:[pt]});delete (p as Partial<Player>).mobLevel
 e.db.put('player:'+p.id,p)
 Object.assign(w,{atlas:`${N}:${cfg.map.seed}:2`,marches:{old:m},owners:{[key(pt)]:p.id},truce:{[key(pt)]:now+HOUR},
  holds:{[key(pt)]:castle},builds:{[key(fort)]:build},campsAt:now+HOUR,nodes:undefined})
 w.cities[city.id].hp-=40
 e.db.put('realm:'+w.id,w,now+HOUR)
 const game=new Game(e.db,{dev:true,now:e.now});game.tick()
 const newW=a.realm(),newP=a.state()
 assert.equal(newW.atlas,ATLAS);assert.deepEqual(newW.marches,{})
 assert.ok(!('lands' in newP)&&!('owners' in newW)&&!('truce' in newW))
 assert.deepEqual(newP.teams['1'].troops,p.teams['1'].troops);assert.deepEqual(newP.troops,p.troops)
 assert.deepEqual(newP.home,home);assert.equal(newW.homes[key(home)],p.id)
 assert.deepEqual(newW.holds[key(pt)],castle);assert.deepEqual(newW.builds[key(fort)],build)
 assert.equal(newW.cities[city.id].hp,w.cities[city.id].hp)
 for(const k of [key(home),key(pt),key(fort)])assert.ok(!newW.nodes[k]&&!newW.camps[k])
})

test('出满编队采集4–6次，占对应城内基础日产40%–70%，一小时内能完成',t=>{
 const e=env(t),a=e.join('balance');a.high()
 const at=close(a)
 player(e,a,p=>{
  for(const {id} of cfg.rules.station.buildings)p.buildings[id]=5
  p.buildings.keep=5;p.buildings.store=5
  p.resources.food=0
  p.teams['1'].troops=team.troops.map(()=>effect(p,'keep').unitCap)
 })
 const daily=sum(cfg.rules.station.buildings.map(({id,resource})=>effect(a.state(),id)[resource]))*24
 const begin=e.now()
 for(let i=0;i<6;i++){
  node(e,a,at,cfg.war.sites.total[0])
  const m=start(e,a,'gather',at)
  stage(e,m);stage(e,a.realm().marches[m.id])
  if(i===3||i===5){
   const share=a.state().resources.food/daily
   assert.ok(share>=.4&&share<=.7,String(share))
  }
 }
 assert.ok(e.now()-begin<=HOUR)
})

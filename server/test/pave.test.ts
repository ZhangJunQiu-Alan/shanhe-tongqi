import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg,DAY,values} from '../src/config.ts'
import {disc,distance,index,key,neighbors,point,type Point} from '../src/hex.ts'
import {army,battle,terrain,type Ground} from '../src/battle.ts'
import {vigor} from '../src/heroes.ts'
import {pave,route,scene} from '../src/world.ts'
import {Game} from '../src/game.ts'
import type {March,Player} from '../src/model.ts'
import {rivals,team,type Seat} from './support.ts'

type Env={db:ReturnType<typeof rivals>['db']}
const tile=(p:Point)=>cfg.map.tiles[index(p)]
const full={...team,troops:[1500,1500,1500]}
const edit=(e:Env,p:Seat,f:(s:Player)=>void)=>{const s=p.state();f(s);e.db.put('player:'+p.id,s)}
const rested=(e:Env,p:Seat)=>edit(e,p,s=>{for(const h of values(s.heroes))delete h.rest})
// 出生之地随机，故把甲、乙安在同一处低地，好让每次都走同一条路
function field(t:Parameters<typeof rivals>[0]){
 const e=rivals(t),spot=cfg.map.tiles.find(x=>x.region===1&&x.terrain==='plain'&&x.level>0&&!x.suburb&&disc(x,8).every(i=>!cfg.map.tiles[i].cityId&&cfg.map.tiles[i].level<4&&cfg.map.tiles[i].terrain!=='river')&&disc(x,8).filter(i=>cfg.map.tiles[i].terrain==='mountain').length<14)!,home={q:spot.q,r:spot.r}
 const away=cfg.map.tiles.filter(x=>x.region===1&&x.terrain==='plain'&&x.level>0&&!x.suburb&&distance(x,spot)>12).map(({q,r})=>({q,r})),seats=[[e.a,home],[e.b,away[0]],[e.c,away[40]],[e.d,away[80]]] as const
 e.change(w=>{w.homes=Object.fromEntries(seats.map(([p,x])=>[key(x),p.id]));w.camps={}})
 for(const [p,x] of seats)edit(e,p,s=>{s.home=x;s.protectedUntil=0})
 rested(e,e.a)
 e.a.call('team.save',full)
 const goal=(n:number)=>disc(home,n+1).map(point).find(x=>{const c=pave(e.a.realm(),e.a.state(),x);return c?.length===n})!
 const run=()=>values(e.a.realm().marches).find(m=>m.playerId===e.a.id)
 const open=(n:number,more={})=>{const to=goal(n),plan=e.a.call('pave.plan',{...to,teamId:'1'}),cells:Point[]=plan.cells.map(({q,r}:Point)=>({q,r}));return {plan,cells,to,march:e.a.call('pave.start',{teamId:'1',cells,...more}).march as March}}
 // 走完 n 格
 const step=(n=1)=>{for(let i=0;i<n;i++)e.advance(run()!.end-e.now())}
 return {...e,home,goal,run,open,step}
}
const last=(p:Seat)=>p.state().mail[0]

test('铺路：选弱避强、绕开山川与他人领地，超过格数则铺不到',t=>{
 const e=field(t),{a,c}=e,to=e.goal(6),w=()=>a.realm(),cells=pave(w(),a.state(),to)!
 assert.equal(cells.length,6);assert.deepEqual(cells.at(-1),to);assert.equal(distance(cells[0],e.home),1)
 cells.forEach((x,i)=>{assert.ok(tile(x).level>0);if(i)assert.equal(distance(x,cells[i-1]),1)})
 // 穷举六步以内的走法，没有更省的
 const cost=(x:Point)=>1+cfg.war.pave.guard*tile(x).level**2,total=cells.reduce((s,x)=>s+cost(x),0)
 let best=new Map([[key(e.home),0]]),least=Infinity
 for(let n=0;n<cfg.war.pave.max;n++){
  const next=new Map<string,number>()
  for(const [k,v] of best){const [q,r]=k.split(',').map(Number);for(const x of neighbors({q,r}))if(tile(x).level>0&&key(x)!==key(e.home)){const s=v+cost(x);if(s<(next.get(key(x))??Infinity))next.set(key(x),s)}}
  best=next;least=Math.min(least,best.get(key(to))??Infinity)
 }
 assert.ok(Math.abs(total-least)<1e-9)
 // 中途一格归了别人，便绕着走
 e.own(c,cells[2]);const other=pave(w(),a.state(),to)
 assert.ok(!other||!other.some(x=>key(x)===key(cells[2])))
 // 盟友的地也可作起点
 const near=neighbors(to).find(x=>tile(x).level>0&&!w().owners[key(x)])!;e.own(e.b,near)
 assert.equal(pave(w(),a.state(),to)!.length,1)
 const far=cfg.map.tiles.find(x=>x.level>0&&distance(x,e.home)>40)!
 assert.throws(()=>a.call('pave.plan',{q:far.q,r:far.r}),/12格内无法铺路至此，或沿途被山川、城池与他人领地阻挡/)
 assert.throws(()=>a.call('pave.plan',e.home),/12格内无法铺路至此，或沿途被山川、城池与他人领地阻挡/)
})
test('铺路：预览与实走相符，体力、战功与逐格亲占一样',t=>{
 const e=field(t),{a}=e,cost=cfg.rules.vigor.cost,merit=a.state().merit
 const {plan,cells,march}=e.open(4)
 assert.equal(plan.cost,4*cost);assert.equal(plan.stop,null);assert.equal(plan.odds.length,4);assert.ok(plan.odds[3]>.9);assert.equal(plan.have,100)
 assert.equal(march.pave!.cells.length,4);assert.equal(vigor(a.realm(),a.state().heroes.h10,e.now()),100-cost)
 const t0=e.now()
 for(let i=0;i<3;i++){e.step();assert.equal(a.state().lands.length,i+1);assert.equal(e.run()!.pave!.leg,i+1);assert.deepEqual(e.run()!.from,cells[i])}
 e.step();assert.ok(Math.abs((e.now()-t0)/1000-plan.seconds)<1)
 assert.equal(e.run()!.status,'returning');assert.equal(e.run()!.pave,undefined)
 assert.equal(last(a).title,'铺路完成');assert.equal(a.state().stats.occupy,4)
 for(const x of cells)assert.equal(a.realm().owners[key(x)],a.id)
 // 归途须实打实走回去
 assert.ok(e.run()!.end-e.now()>=4*cfg.map.secondsPerStep*1000*.9)
 const spent=a.state().heroes.h10.rest!-t0,gain=a.state().merit-merit
 // 另起一局，照同一条路亲手逐格去占
 const f=field(t),had=f.a.state().merit,t1=f.now()
 for(const x of cells){f.a.call('march.start',{teamId:'1',action:'occupy',stay:true,...x});f.step()}
 assert.equal(f.a.state().heroes.h10.rest!-t1,spent);assert.equal(f.a.state().merit-had,gain);assert.equal(f.a.state().stats.occupy,4)
})
test('铺路：留驻、召回、离线与重启皆可续',t=>{
 const e=field(t),{a}=e,{cells}=e.open(5,{stay:true})
 assert.throws(()=>a.call('march.start',{teamId:'1',action:'occupy',...cells[1]}))
 e.step(2)
 // 服务器重启：换一个 Game 接着同一份库
 const later=e.run()!.end+DAY/24,again=new Game(e.db,{dev:true,now:()=>later});again.tick()
 const w=a.realm();for(const x of cells)assert.equal(w.owners[key(x)],a.id)
 assert.equal(values(w.marches)[0].status,'stationed');assert.deepEqual(values(w.marches)[0].to,cells[4])
 // 召回：不再往前，已占之地仍在
 const f=field(t),x=f.open(5);f.step(2);f.advance(3000)
 const m=f.a.call('march.recall',{marchId:x.march.id}).march
 assert.equal(m.status,'returning');assert.equal(m.pave,undefined);assert.ok(m.end-f.now()>2*cfg.map.secondsPerStep*1000)
 f.step();assert.equal(f.run(),undefined);assert.equal(f.a.state().lands.length,2)
})
test('铺路的去向不为外人所见',t=>{
 const e=field(t),{cells}=e.open(5)
 assert.ok(e.a.call('map.view',{...cells[0],radius:4}).marches[0].pave)
 const seen=e.c.call('map.view',{...cells[0],radius:4}).marches[0]
 assert.ok(seen);assert.equal(seen.pave,undefined);assert.ok(!('pave' in seen))
})
const halts:[string,RegExp,number,(e:ReturnType<typeof field>,cells:Point[])=>void][]=[
 ['战败',/未能击破守军/,1,e=>edit(e,e.a,s=>{s.teams['1'].troops=[1,1,1]})],
 ['兵力不足',/兵力不足/,2,e=>e.change(w=>{values(w.marches)[0].pave!.force=1e6})],
 ['体力不够',/体力不足/,2,e=>edit(e,e.a,s=>{for(const h of values(s.heroes))h.rest=e.now()+DAY})],
 ['领地已满',/领地已满/,2,e=>edit(e,e.a,s=>{s.buildings.keep=1;const n=cfg.buildings.find(b=>b.id==='keep')!.levels[0].effect as {landCap:number};while(s.lands.length<n.landCap-1)s.lands.push(s.lands[0])})],
 ['途中被占',/已被占领/,1,(e,cells)=>e.own(e.c,cells[1])],
 ['前路被占',/已被占领/,2,(e,cells)=>e.own(e.c,cells[2])],
 ['后路被断',/未与己方领地相连/,1,(e,cells)=>{e.change(w=>{delete w.owners[key(cells[0])]});edit(e,e.a,s=>{s.lands=[]})}],
 ['粮草不足',/粮草不足/,2,e=>edit(e,e.a,s=>{s.home={q:s.home!.q+30,r:s.home!.r};e.change(w=>{w.homes={[key(s.home!)]:e.a.id}})})]
]
for(const [name,why,won,spoil] of halts)test('铺路止步：'+name,t=>{
 const e=field(t),{cells}=e.open(4);e.step();spoil(e,cells);e.step()
 const m=last(e.a);assert.equal(m.title,'铺路中止');assert.match(m.text,why);assert.match(m.text,new RegExp(`占领${won}块地`))
 assert.equal(e.run()!.status,'returning');assert.equal(e.run()!.pave,undefined)
 for(let i=0;i<4&&e.run();i++)e.step();assert.equal(e.run(),undefined)
})
test('铺路：盟友先占的格子借道而过；预览说明会在何处止步；乱报的路线不认',t=>{
 const e=field(t),{a,b}=e,{cells}=e.open(4);e.own(b,cells[1]);e.step()
 assert.equal(e.run()!.pave!.leg,2);e.step(2)
 assert.equal(last(a).title,'铺路完成');assert.equal(a.state().stats.occupy,3);assert.equal(a.realm().owners[key(cells[1])],b.id)
 const f=field(t),to=f.goal(6)
 const p=f.a.call('pave.plan',{...to,teamId:'1'});assert.equal(p.stop.at,5);assert.match(p.stop.text,/体力/);assert.equal(p.odds[5],0)
 edit(f,f.a,s=>{s.teams['1'].troops=[1,1,1]});assert.equal(f.a.call('pave.plan',{...to,teamId:'1'}).odds[0],0)
 const good:Point[]=p.cells.map(({q,r}:Point)=>({q,r})),go=(cells:Point[])=>()=>f.a.call('pave.start',{teamId:'1',cells})
 assert.throws(go([good[0],good[2]]),/路径已变更/);assert.throws(go([good[0],good[0]]),/路径已变更/);assert.throws(go(good.slice(1)),/相连/)
 assert.throws(go([good[0]]),/格数/);assert.throws(go(Array(cfg.war.pave.max+1).fill(good[0])),/格数/)
 f.own(f.c,good[2]);assert.throws(go(good),/路径已变更/)
})

const city=cfg.map.cities.find(x=>x.kind==='city'&&x.tier===1)!,pt={q:city.q,r:city.r}
const other=cfg.map.cities.filter(x=>x.kind==='city'&&x.tier===1)[1]
function siege(t:Parameters<typeof rivals>[0]){
 const e=rivals(t);for(const p of [e.a,e.b]){rested(e,p);p.call('team.save',full)}
 e.own(e.a,neighbors(pt)[0]);e.own(e.a,neighbors(other)[0])
 const call=(at:Point=pt)=>e.a.call('rally.create',{q:at.q,r:at.r,teamId:'1',wait:600}).rally.id as string
 const size=(id:string)=>e.a.realm().rallies[id].marchIds.length
 return {...e,call,size}
}
test('预约攻城：只应本城的集结，折损自动补满；得城之后预约作罢',t=>{
 const e=siege(t),{b}=e
 b.call('troop.muster',{teamIds:['1'],cityId:city.id});assert.deepEqual(b.state().aims,{1:city.id})
 let id=e.call(other);assert.equal(e.size(id),1)
 e.a.call('march.recall',{marchId:e.a.realm().rallies[id].marchIds[0]});rested(e,e.a)
 edit(e,b,s=>{s.teams['1'].troops=[9,9,9]})
 id=e.call();assert.equal(e.size(id),2);assert.ok(b.state().teams['1'].troops.every(n=>n>1000));assert.equal(last(b).title,'已加入集结')
 e.change(w=>{Object.assign(w.cities[city.id],{hp:1,at:e.now(),broken:city.waves.length,brokenAt:e.now()})})
 e.advance(600000);e.advance(e.a.realm().rallies[id].end-e.now())
 assert.equal(e.a.realm().cities[city.id].allianceId,e.ids[0]);assert.deepEqual(b.state().muster,[]);assert.deepEqual(b.state().aims,{})
 assert.throws(()=>b.call('troop.muster',{teamIds:['1'],cityId:city.id}),/已为本盟/)
})
test('预约攻城：集结已起则当即入列，归营后补入，召回者不再强拉',t=>{
 const e=siege(t),{b}=e,id=e.call()
 assert.equal(b.call('troop.muster',{teamIds:['1'],cityId:city.id}).joined,true);assert.equal(e.size(id),2)
 b.call('march.recall',{marchId:e.a.realm().rallies[id].marchIds[1]});assert.equal(e.size(id),1)
 assert.equal(b.call('troop.muster',{teamIds:['1'],cityId:city.id}).joined,false)
 // 在外的队伍，赶在出发前回来便补入
 const f=siege(t),home=f.b.state().home!,near=neighbors(home).find(x=>tile(x).terrain!=='mountain')!
 f.b.call('troop.muster',{teamIds:['1'],cityId:city.id})
 const m=f.b.call('march.start',{teamId:'1',action:'scout',...near}).march,k=f.call()
 assert.equal(f.size(k),1);f.advance(m.end-f.now());f.advance(60000);assert.equal(f.size(k),2)
})
test('预约攻城：城未开放、无盟、改约与作罢',t=>{
 const e=siege(t),{b}=e,king=cfg.map.cities.find(x=>x.tier===5)!
 assert.throws(()=>b.call('troop.muster',{teamIds:['1'],cityId:king.id}),/尚未开放/)
 b.call('troop.muster',{teamIds:['1'],cityId:city.id});b.call('troop.muster',{teamIds:['1'],cityId:other.id});assert.deepEqual(b.state().aims,{1:other.id})
 b.call('troop.muster',{teamIds:[],cityId:other.id});assert.deepEqual(b.state().muster,[]);assert.deepEqual(b.state().aims,{})
 // 不指去处的候补照旧
 b.call('troop.muster',{teamIds:['1']});assert.deepEqual(b.state().aims,{});assert.equal(e.size(e.call(other)),2)
 b.call('march.recall',{marchId:values(b.realm().marches).find(m=>m.playerId===b.id)!.id})
 e.a.call('alliance.kick',{playerId:b.id});assert.throws(()=>b.call('troop.muster',{teamIds:['1'],cityId:city.id}))
})

test('地利：各条规则落在该落的一方与兵种上，数值在 5–12 之间',()=>{
 const squad=(troop:string)=>army({heroIds:cfg.heroes.filter(h=>h.troop===troop).slice(0,3).map(h=>h.id),formation:'wedge',troops:[900,900,900],level:20})
 const on=(ground:Ground,a='horse',b='bow')=>{const sides:[ReturnType<typeof squad>,ReturnType<typeof squad>]=[squad(a),squad(b)];return {sides,edges:terrain(sides,ground).map(x=>x.side+x.id)}}
 assert.deepEqual(on('plain').edges,[]);assert.deepEqual(on('steppe').edges,['0gallop']);assert.deepEqual(on('steppe','bow','bow').edges,[])
 assert.deepEqual(on('wood').edges,['1ambush','0tangle']);assert.deepEqual(on('rock').edges,['1height']);assert.deepEqual(on('river').edges,['0ford']);assert.deepEqual(on('wall').edges,['1rampart'])
 const plain=on('plain').sides,river=on('river').sides
 for(const i of [0,1,2]){assert.equal((river[0][i].mods.first??0)-(plain[0][i].mods.first??0),-8);assert.equal(river[1][i].mods.first,plain[1][i].mods.first)}
 for(const g of cfg.grounds.list)for(const r of g.rules)for(const v of Object.values(r.mods))assert.ok(Math.abs(v)>=5&&Math.abs(v)<=12)
 assert.deepEqual(battle(plain,5).terrain,[])
})
test('地利：战报写明生效条目，估算带上战场，沙盘可择地',t=>{
 const e=field(t),{a}=e,w=a.realm()
 const wood=cfg.map.tiles.find(x=>x.terrain==='forest'&&x.level===1&&!x.suburb&&!w.homes[key(x)])!
 assert.equal(scene(w,wood),'wood');const seat=neighbors(wood).find(x=>tile(x).terrain!=='mountain')!;e.change(w=>{w.homes={[key(seat)]:a.id}});edit(e,a,s=>{s.home=seat})
 const at={q:wood.q,r:wood.r};assert.equal(a.call('march.plan',at).ground,'wood')
 a.call('march.start',{teamId:'1',action:'occupy',...at});e.step()
 const r=a.call('report.get',{reportId:a.state().reports[0].id}).report
 assert.equal(r.ground,'wood');assert.ok(r.terrain.some((x:any)=>x.side===1&&x.id==='ambush'&&x.text.includes('守方')))
 const lab=a.call('lab.run',{a:{teamId:'1'},b:{heroIds:['h1','h2','h3'],formation:'wedge',level:30},ground:'river'}).report
 assert.equal(lab.ground,'river');assert.deepEqual(lab.terrain.map((x:any)=>x.id),['ford']);assert.throws(()=>a.call('lab.run',{a:{teamId:'1'},b:{teamId:'1'},ground:'moon'}))
})
test('行军：河与林更费时，路线取用时最短者',t=>{
 const e=rivals(t),{step}=cfg.grounds,load=(path:Point[])=>path.reduce((s,x)=>s+((step as Record<string,number>)[tile(x).terrain]??1),0)
 // 与逐点松弛的结果相比
 const from=cfg.map.cities[0],best=new Map([[index(from),0]]),queue=[index(from)]
 for(const i of queue){const v=best.get(i)!;for(const n of neighbors(point(i))){const k=index(n),s=v+load([n]);if(tile(n).terrain!=='mountain'&&s<(best.get(k)??Infinity)-1e-9){best.set(k,s);queue.push(k)}}}
 for(let i=0;i<cfg.map.tiles.length;i+=997)if(tile(point(i)).terrain!=='mountain'){
  const path=route(from,point(i))!
  assert.ok(Math.abs(load(path)-best.get(i)!)<1e-6)
  path.forEach((x,k)=>assert.equal(distance(x,k?path[k-1]:from),1))
 }
 assert.deepEqual(route(from,from),[])
 const home=e.a.state().home!,far=cfg.map.tiles.find(x=>x.region===tile(home).region&&distance(x,home)>12&&x.terrain!=='mountain'&&route(home,x)?.some(y=>tile(y).terrain==='forest'))!
 const plan=e.a.call('march.plan',{q:far.q,r:far.r})
 assert.ok(Math.abs(plan.seconds-load(route(home,far)!)*cfg.map.secondsPerStep)<1e-6)
 // 敌方拒马拦路，能绕则绕
 const path=route(home,far)!,mid=path[Math.floor(path.length/2)],slow=new Set(disc(mid,2))
 assert.ok(route(home,far,undefined,slow)!.filter(x=>slow.has(index(x))).length<=path.filter(x=>slow.has(index(x))).length)
})

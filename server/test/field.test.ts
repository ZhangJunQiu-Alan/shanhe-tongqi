import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg,values} from '../src/core/config.ts'
import {distance,index,key,neighbors,point,type Point} from '../src/core/hex.ts'
import {army,battle,terrain,type Ground} from '../src/battle/battle.ts'
import {scene} from '../src/world/combat.ts'
import {rivals,team,type Seat} from './support.ts'

type Env=ReturnType<typeof rivals>
const tile=(p:Point)=>cfg.map.tiles[index(p)]
const last=(p:Seat)=>p.state().mail[0]
const full={...team,troops:[1500,1500,1500]}
const edit=(e:Env,p:Seat,f:(s:ReturnType<Seat['state']>)=>void)=>{const s=p.state();f(s);e.db.put('player:'+p.id,s)}
const rested=(e:Env,p:Seat)=>edit(e,p,s=>{for(const h of values(s.heroes))delete h.rest})

const city=cfg.map.cities.find(x=>x.kind==='city'&&x.tier===1)!,pt={q:city.q,r:city.r}
const other=cfg.map.cities.filter(x=>x.kind==='city'&&x.tier===1)[1]
function siege(t:Parameters<typeof rivals>[0]){
 const e=rivals(t);for(const p of [e.a,e.b]){rested(e,p);p.call('team.save',full)}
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
 const e=rivals(t),{a}=e,w=a.realm(),home=a.state().home!
 const at=cfg.map.tiles.map((_,i)=>point(i)).filter(x=>tile(x).terrain==='forest'&&!tile(x).cityId&&!w.homes[key(x)]).sort((a,b)=>distance(a,home)-distance(b,home))[0]
 assert.equal(scene(w,at),'wood')
 assert.equal(a.call('march.plan',at).ground,'wood')
 e.change(w=>{delete w.nodes[key(at)];w.camps[key(at)]={kind:'bandit',level:1,mob:true}})
 const m=a.call('march.start',{teamId:'1',action:'raid',...at}).march
 e.advance(m.end-e.now())
 const r=a.call('report.get',{reportId:a.state().reports[0].id}).report
 assert.equal(r.ground,'wood');assert.ok(r.terrain.some((x:any)=>x.side===1&&x.id==='ambush'&&x.text.includes('守方')))
 const lab=a.call('lab.run',{a:{teamId:'1'},b:{heroIds:['h1','h2','h3'],formation:'wedge',level:30},ground:'river'}).report
 assert.equal(lab.ground,'river');assert.deepEqual(lab.terrain.map((x:any)=>x.id),['ford']);assert.throws(()=>a.call('lab.run',{a:{teamId:'1'},b:{teamId:'1'},ground:'moon'}))
})

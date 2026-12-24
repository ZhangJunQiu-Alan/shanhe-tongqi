import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg,DAY,values} from '../src/config.ts'
import {index,key,neighbors,distance} from '../src/hex.ts'
import {setup,team} from './support.ts'

function allies(t:Parameters<typeof setup>[0]){
 const env=setup(t,true)
 const a=env.join('a'),b=env.join('b')
 a.high();b.high()
 const id=a.call('alliance.create',{name:'长风渡'}).alliance.id
 b.call('alliance.apply',{allianceId:id})
 a.call('alliance.approve',{playerId:b.id})
 return {...env,a,b,id}
}
const city=cfg.map.cities[0]
const target={q:city.q,r:city.r,teamId:'1'}
test('occupation rechecks adjacency, handles recall, contest, abandon and garrison',t=>{
 const {join,advance,now}=setup(t,true)
 const a=join('a'),b=join('b')
 assert.throws(()=>a.call('map.enter'))
 a.high();b.high()
 const home=a.state().home!,w=a.realm()
 const pos=neighbors(home).find(n=>cfg.map.tiles[index(n)].level===1&&!w.homes[key(n)])!
 const far=cfg.map.tiles.find(n=>distance(n,home)>3&&n.level===1&&!w.homes[key(n)])!
 assert.throws(()=>a.call('march.start',{teamId:'1',action:'occupy',q:far.q,r:far.r}))
 assert.throws(()=>a.call('map.view',{...home,radius:15}))
 const order={teamId:'1',action:'occupy',...pos}
 const m=a.call('march.start',order).march
 assert.equal(m.end-now(),15000)
 assert.throws(()=>a.call('team.save',team))
 assert.throws(()=>b.call('march.recall',{marchId:m.id}))
 advance(5000)
 assert.equal(a.call('march.recall',{marchId:m.id}).march.status,'returning')
 advance(5000)
 assert.equal(a.state().lands.length,0)
 a.call('march.start',order);advance(15000)
 assert.equal(a.realm().owners[key(pos)],a.id)
 assert.deepEqual(a.state().lands,[pos])
 advance(15000)
 a.call('march.start',{...order,action:'garrison'});advance(15000)
 const g=values(a.realm().marches)[0]
 assert.equal(g.status,'stationed')
 assert.throws(()=>a.call('map.abandon',pos))
 a.call('march.recall',{marchId:g.id});advance(15000)
 a.call('map.abandon',pos)
 assert.equal(a.realm().owners[key(pos)],undefined)
})
test('alliance role hierarchy, help once, contributions, transfer and removal',t=>{
 const {a,b}=allies(t)
 assert.throws(()=>b.call('alliance.kick',{playerId:a.id}))
 assert.throws(()=>a.call('alliance.leave'))
 assert.throws(()=>b.call('alliance.mark',{q:0,r:0,text:'前哨'}))
 b.call('alliance.donate');a.call('alliance.donate')
 assert.throws(()=>b.call('alliance.tech',{techId:'guard'}))
 assert.equal(a.call('alliance.tech',{techId:'guard'}).alliance.techs.guard,1)
 a.call('city.upgrade',{building:'farm'})
 const job=a.state().queues[0]
 b.call('alliance.help',{queueId:job.id,playerId:a.id})
 assert.throws(()=>b.call('alliance.help',{queueId:job.id,playerId:a.id}))
 assert.equal(a.state().buildings.farm,2)
 a.call('alliance.setRole',{role:'leader',playerId:b.id})
 b.call('alliance.kick',{playerId:a.id})
 assert.equal(a.state().allianceId,null)
})
test('rally requires permission and multiple members, conquers a city, persists return',t=>{
 const {a,b,id,advance,now}=allies(t)
 assert.throws(()=>b.call('rally.create',target))
 assert.throws(()=>a.call('march.start',{...target,action:'siege'}))
 const king=cfg.map.cities.find(c=>c.tier===3)!
 assert.throws(()=>a.call('rally.create',{q:king.q,r:king.r,teamId:'1'}))
 a.call('rally.create',target);advance(120000)
 assert.equal(values(a.realm().marches).length,0)
 const r=a.call('rally.create',target).rally
 b.call('rally.join',{rallyId:r.id,teamId:'1'})
 assert.throws(()=>b.call('alliance.leave'))
 advance(120000)
 const army=a.realm().rallies[r.id]
 advance(army.end-now())
 const w=a.realm()
 assert.equal(w.cities[city.id].allianceId,id)
 assert.deepEqual(w.alliances[id].cities,[city.id])
 assert.ok(values(w.marches).every(m=>m.status==='returning'))
 assert.equal(a.state().reports.length,1)
 advance(DAY)
 assert.equal(values(a.realm().marches).length,0)
})
test('player protection, breach, relocation and loot',t=>{
 const {join,db,advance}=setup(t,true)
 const a=join('a'),b=join('b')
 a.high();b.high()
 const victim=b.state(),old=victim.home!
 const order={...old,teamId:'1',action:'siege'}
 assert.throws(()=>a.call('march.start',order))
 victim.protectedUntil=0;victim.teams={}
 db.put('player:'+b.id,victim)
 const m=a.call('march.start',order).march
 assert.equal(a.state().protectedUntil,m.start)
 advance(m.end-m.start)
 assert.notDeepEqual(b.state().home,old)
 assert.equal(b.state().id,victim.id)
 assert.equal(b.state().mail[0].title,'城防失守')
})
test('phase gates and season reset, keep list, newcomer isolation',t=>{
 const {join,a,b,advance,id,db}=allies(t)
 const p=a.state()
 p.heroes.h10.stars=4;p.heroes.h10.cultivation=22
 p.cosmetics=['青羽'];p.achievements=['a1'];p.tactics.skill3=2;p.merit=310
 p.techs=['tech1'];p.pity.绝=33;p.items.tokens=81
 p.equipment=[{id:'i1',recipeId:'gear1'}]
 p.heroes.h10.equipment[0]='i1'
 db.put('player:'+p.id,p)
 const w=a.realm()
 w.alliances[id].cities=[city.id];w.cities[city.id].allianceId=id
 db.put('realm:'+w.id,w,w.start+7*DAY)
 for(const [days,phase] of [[7,'争州'],[23,'逐鹿'],[25,'结算']] as const){
  advance(days*DAY)
  assert.equal(a.call('season.info').season.phase,phase)
 }
 advance(5*DAY)
 const next=a.state()
 assert.equal(next.season,2)
 assert.equal(next.heroes.h10.level,1)
 for(const k of ['stars','cultivation','equipment'] as const)assert.deepEqual(next.heroes.h10[k],p.heroes.h10[k])
 for(const k of ['cosmetics','achievements','equipment','tactics','pity','allianceId'] as const)assert.deepEqual(next[k],p[k])
 assert.equal(next.items.tokens,81)
 assert.equal(next.buildings.keep,1)
 assert.equal(next.troops.bow,1250)
 assert.equal(next.resources.wood,3100)
 assert.equal(next.home,null)
 assert.equal(next.mail[0].rewards.tokens,7)
 assert.equal(a.realm().cities[city.id].allianceId,null)
 assert.equal(b.state().allianceId,id)
 assert.equal(a.call('season.info').season.starCap,3)
 assert.notEqual(join('new').session.realmId,a.session.realmId)
})

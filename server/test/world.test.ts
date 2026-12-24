import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg,DAY,values} from '../src/config.ts'
import {index,key,neighbors,distance} from '../src/hex.ts'
import {setup,team} from './support.ts'
import {steps} from '../src/world.ts'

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
 p.equipment=[{id:'i1',recipeId:'gear1',level:3,affixes:[]}]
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
 assert.equal(next.mail[0].rewards.tokens,67)
 assert.equal(a.realm().cities[city.id].allianceId,null)
 assert.equal(b.state().allianceId,id)
 assert.equal(a.call('season.info').season.starCap,3)
 assert.notEqual(join('new').session.realmId,a.session.realmId)
})

test('舆图：四角低中原高，相邻地块等级平滑，处处可达',()=>{
 const {tiles,cities,regions,birth}=cfg.map
 const mean=(id:number)=>{const l=tiles.filter(t=>t.region===id&&t.level).map(t=>t.level);return l.reduce((a,b)=>a+b)/l.length}
 const of=(kind:string)=>regions.filter(r=>r.kind===kind).map(r=>mean(r.id))
 assert.equal(birth.length,4)
 assert.ok(Math.max(...of('birth'))<2.8&&Math.min(...of('middle'))>3&&of('heart')[0]>6,JSON.stringify([of('birth'),of('middle'),of('heart')]))
 assert.ok(Math.max(...of('birth'))-Math.min(...of('birth'))<.4)
 let close=0,all=0
 for(const t of tiles)if(t.level)for(const n of neighbors(t)){const o=tiles[index(n)];if(o.level){all++;if(Math.abs(o.level-t.level)<=1)close++}}
 assert.ok(close/all>.85)
 for(const c of cities)assert.ok(steps(cities[0],c)>=0)
 for(const id of birth)for(const res of ['food','wood','stone','iron'])assert.ok(tiles.filter(t=>t.region===id&&t.level===1&&t.resource===res).length>40)
})
test('领地争夺：保护、接壤、乡勇、驻军策应、安民与夺回',t=>{
 const {join,db,advance,now}=setup(t,true)
 const a=join('a'),b=join('b')
 a.high();b.high()
 // 在甲城旁摆一块乙的地，再在外侧相邻处摆乙的第二块
 const home=a.state().home!,w=a.realm()
 const free=(n:{q:number,r:number})=>cfg.map.tiles[index(n)].level>0&&!w.homes[key(n)]
 const pt=neighbors(home).find(n=>free(n)&&neighbors(n).some(m=>free(m)&&distance(m,home)===2))!
 const side=neighbors(pt).find(m=>free(m)&&distance(m,home)===2)!
 const put=(k:string,v:unknown)=>db.put(k,v)
 w.owners[key(pt)]=b.id;w.owners[key(side)]=b.id;put('realm:'+w.id,w)
 const edit=(who:typeof a,f:(p:ReturnType<typeof a.state>)=>void)=>{const p=who.state();f(p);put('player:'+who.id,p)}
 edit(b,p=>{p.lands=[pt,side]})
 const order={...pt,teamId:'1',action:'contest'}
 assert.throws(()=>a.call('march.start',order),/保护期/)
 edit(b,p=>{p.protectedUntil=0})
 assert.throws(()=>a.call('march.start',{...side,teamId:'1',action:'contest'}),/连接/)
 assert.throws(()=>a.call('march.start',{...order,action:'occupy'}))
 // 乙驻守相邻地块，策应守住：把甲的队伍削弱到必败
 edit(b,p=>{p.home=side;p.lands=[pt]});const r0=a.realm();delete r0.owners[key(side)];r0.homes[key(side)]=b.id;put('realm:'+r0.id,r0)
 b.call('march.start',{...pt,teamId:'1',action:'garrison'});advance(15000)
 edit(a,p=>{p.teams['1'].troops=[20,20,20]})
 a.call('march.start',order)
 assert.ok(a.state().protectedUntil<=now())
 advance(15000)
 assert.equal(a.realm().owners[key(pt)],b.id)
 assert.equal(values(a.realm().marches).filter(m=>m.status==='stationed').length,1)
 assert.equal(b.state().reports[0].title,'领地争夺战')
 advance(15000)
 // 驻军撤走后，满编队伍击败乡勇夺地
 b.call('march.recall',{marchId:values(b.realm().marches)[0].id});advance(15000)
 edit(a,p=>{p.teams['1'].troops=[1150,1150,1150]})
 a.call('march.start',order);advance(15000)
 assert.equal(a.realm().owners[key(pt)],a.id)
 assert.deepEqual(a.state().lands,[pt]);assert.deepEqual(b.state().lands,[])
 assert.equal(b.state().mail[0].title,'领地失守')
 // 安民期内不能夺回，期满可以
 edit(a,p=>{p.protectedUntil=0})
 assert.throws(()=>b.call('march.start',order),/安民/)
 advance(cfg.map.truceSeconds*1000)
 b.call('march.start',order);advance(15000)
 assert.equal(a.realm().owners[key(pt)],b.id)
})
test('新城主先填满同一出生州，彼此为邻',t=>{
 const {join}=setup(t,true)
 const regions=Array.from({length:6},(_,i)=>{const p=join('n'+i);p.high();return cfg.map.tiles[index(p.state().home!)].region})
 assert.deepEqual(new Set(regions),new Set([cfg.map.birth[0]]))
})

test('a full realm seats every player, and the next newcomer opens a new realm',t=>{
 const {db,game}=setup(t,true),realms=new Set<string>()
 for(let i=0;i<=cfg.map.realmCap;i++){
  const {session}=game.request(null,'auth.guest',{deviceId:'seat-'+i})
  realms.add(session.realmId)
  game.request(session,'dev.skipChapter',{chapter:7})
  assert.ok((game.request(session,'map.enter').data as any).spawn)
 }
 assert.equal(realms.size,2)
 const homes=Object.keys(db.get<any>('realm:'+[...realms][0]).homes)
 assert.equal(homes.length,cfg.map.realmCap)
})

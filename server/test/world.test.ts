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
 assert.throws(()=>a.call('map.view',{...home,radius:19}))
 const order={teamId:'1',action:'occupy',...pos}
 const m=a.call('march.start',order).march
 assert.equal(m.end-now(),15000*((cfg.grounds.step as Record<string,number>)[cfg.map.tiles[index(pos)].terrain]??1))
 assert.throws(()=>a.call('team.save',team))
 assert.throws(()=>b.call('march.recall',{marchId:m.id}))
 advance(5000)
 assert.equal(a.call('march.recall',{marchId:m.id}).march.status,'returning')
 advance(5000)
 assert.equal(a.state().lands.length,0)
 a.call('march.start',order);advance(24000)
 assert.equal(a.realm().owners[key(pos)],a.id)
 assert.deepEqual(a.state().lands,[pos])
 advance(24000)
 a.call('march.start',{...order,action:'garrison'});advance(24000)
 const g=values(a.realm().marches)[0]
 assert.equal(g.status,'stationed')
 assert.throws(()=>a.call('map.abandon',pos))
 a.call('march.recall',{marchId:g.id});advance(24000)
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
 const {a,b,id,advance,now,db}=allies(t)
 const suburb=neighbors(city)[0],p=a.state(),w0=a.realm()
 p.lands.push(suburb);w0.owners[key(suburb)]=a.id;db.put('player:'+a.id,p);db.put('realm:'+w0.id,w0,now()+1)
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
 assert.ok(a.state().reports.length+b.state().reports.length>=1)
 advance(DAY)
 assert.equal(values(a.realm().marches).length,0)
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
 assert.equal(next.mail.find(m=>m.title==='第1赛季战功簿')?.rewards.tokens,67)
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
 b.call('march.start',{...pt,teamId:'1',action:'garrison'});advance(24000)
 edit(a,p=>{p.teams['1'].troops=[20,20,20]})
 a.call('march.start',order)
 assert.ok(a.state().protectedUntil<=now())
 advance(24000)
 assert.equal(a.realm().owners[key(pt)],b.id)
 assert.equal(values(a.realm().marches).filter(m=>m.status==='stationed').length,1)
 assert.equal(b.state().reports[0].title,'领地争夺战')
 advance(24000)
 // 驻军撤走后，满编队伍击败乡勇夺地
 b.call('march.recall',{marchId:values(b.realm().marches)[0].id});advance(24000)
 edit(a,p=>{p.teams['1'].troops=[1150,1150,1150]})
 a.call('march.start',order);advance(24000)
 assert.equal(a.realm().owners[key(pt)],a.id)
 assert.deepEqual(a.state().lands,[pt]);assert.deepEqual(b.state().lands,[])
 assert.equal(b.state().mail[0].title,'领地失守')
 // 安民期内不能夺回，期满可以
 edit(a,p=>{p.protectedUntil=0})
 assert.throws(()=>b.call('march.start',order),/安民/)
 advance(cfg.map.truceSeconds*1000)
 b.call('march.start',order);advance(24000)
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

test('图上行军与交锋：带途经折点，同一次行军只发一条 clash，旁观者限视野内',t=>{
 const env=setup(t,true),{join,advance,game,now}=env,sent:{push:string,data:any,to:string[]}[]=[]
 game.send=e=>{if(['clash','march.update','map.update'].includes(e.push))sent.push({...e,data:structuredClone(e.data)})}
 const a=join('a'),b=join('b'),c=join('c')
 for(const p of [a,b,c])p.high()
 const home=a.state().home!,w=a.realm(),far=cfg.map.tiles.find(n=>distance(n,home)>60)!
 b.call('map.view',{...home,radius:5});c.call('map.view',{q:far.q,r:far.r,radius:5})
 const pos=neighbors(home).find(n=>cfg.map.tiles[index(n)].level===1&&!w.homes[key(n)])!
 const m=a.call('march.start',{teamId:'1',action:'occupy',...pos}).march
 assert.deepEqual(m.path,[[home.q,home.r],[pos.q,pos.r]]);assert.equal(m.size,3450);assert.equal(m.troops.length,3)
 sent.length=0;advance(m.end-now()) // 邻格或为林地，用时不一
 const seen=sent.filter(e=>e.push==='clash');assert.equal(seen.length,1)
 const {to,data:x}=seen[0]
 assert.deepEqual([x.q,x.r,x.kind,x.playerId,x.marchId,x.win,x.fell],[pos.q,pos.r,'land',a.id,m.id,true,false])
 assert.ok(x.bouts>=1&&x.foe.length===3);assert.deepEqual(x.troops,m.troops)
 assert.ok(to.includes(a.id)&&to.includes(b.id)&&!to.includes(c.id))
 assert.deepEqual(sent.map(e=>e.push),['clash','map.update','march.update'])
 const back=sent[2].data;assert.deepEqual(back.path,[[pos.q,pos.r],[home.q,home.r]])
 advance(back.end-now())
 // 远行：折点首尾相接，相邻两点同在一线；半途召回，自折返处起
 const goal=cfg.map.tiles.find(n=>distance(n,home)===9&&steps(home,n)>=9)!
 const s=a.call('march.start',{teamId:'1',action:'scout',q:goal.q,r:goal.r}).march
 assert.deepEqual([s.path[0],s.path.at(-1)],[[home.q,home.r],[goal.q,goal.r]])
 let n=0
 for(let i=1;i<s.path.length;i++){const [q,r]=s.path[i-1],[u,v]=s.path[i];assert.ok(u===q||v===r||u+v===q+r);n+=distance({q,r},{q:u,r:v})}
 assert.equal(n,steps(home,goal))
 advance(Math.floor((s.end-now())/3))
 const r=a.call('march.recall',{marchId:s.id}).march
 assert.deepEqual(r.path.at(-1),[home.q,home.r]);assert.notDeepEqual(r.path[0],[goal.q,goal.r])
 // 攻城：集结两队各发一条
 const ally=allies(t);sent.length=0
 ally.game.send=e=>{if(e.push==='clash')sent.push({...e,data:structuredClone(e.data)})}
 const suburb=neighbors(city)[0],p=ally.a.state(),w0=ally.a.realm()
 p.lands.push(suburb);w0.owners[key(suburb)]=ally.a.id;ally.db.put('player:'+p.id,p);ally.db.put('realm:'+w0.id,w0,ally.now()+1)
 const rally=ally.a.call('rally.create',target).rally
 ally.b.call('rally.join',{rallyId:rally.id,teamId:'1'});ally.advance(120000)
 ally.advance(ally.a.realm().rallies[rally.id].end-ally.now())
 assert.equal(ally.a.realm().cities[city.id].allianceId,ally.id)
 assert.ok(sent.length>=1&&sent.length<=2&&new Set(sent.map(e=>e.data.marchId)).size===sent.length)
 assert.ok(sent.every(e=>e.data.kind==='city')&&sent.at(-1)!.data.fell)
})

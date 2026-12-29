import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg,DAY,values} from '../src/core/config.ts'
import {point,distance} from '../src/core/hex.ts'
import {guest,setup} from './support.ts'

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
test('alliance role hierarchy, help once, contributions, transfer and removal',t=>{
 const {a,b,id,advance}=allies(t)
 assert.throws(()=>b.call('alliance.kick',{playerId:a.id}))
 assert.throws(()=>a.call('alliance.leave'))
 assert.throws(()=>b.call('alliance.mark',{q:0,r:0,text:'前哨'}))
 b.call('alliance.donate');a.call('alliance.donate')
 assert.throws(()=>b.call('alliance.fund',{techId:'guard'}))
 assert.throws(()=>a.call('alliance.fund',{techId:'guard'}),/物资不足/)
 b.call('alliance.donate',{kind:'stone'});a.call('alliance.donate',{kind:'stone'})
 assert.ok(a.call('alliance.fund',{techId:'guard'}).alliance.research.guard)
 advance(1800*1000);assert.equal(a.realm().alliances[id].techs.guard,1)
 a.call('city.upgrade',{building:'farm'})
 const job=a.state().queues[0];a.call('alliance.ask',{queueId:job.id})
 b.call('alliance.help',{queueId:job.id,playerId:a.id})
 assert.throws(()=>b.call('alliance.help',{queueId:job.id,playerId:a.id}))
 assert.equal(a.state().buildings.farm,2)
 a.call('alliance.setRole',{role:'leader',playerId:b.id})
 b.call('alliance.kick',{playerId:a.id})
 assert.equal(a.state().allianceId,null)
})
test('rally requires multiple members, conquers a city, persists return',t=>{
 const {a,b,id,advance,now}=allies(t)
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
test('phase gates and season reset, keep list, newcomers still join',t=>{
 cfg.season.wipe=true;t.after(()=>{cfg.season.wipe=false}) // V1.2 起换季默认不清档，此为清档路径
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
 db.put('realm:'+w.id,w,w.start+3*DAY)
 // V1.2：赛季 30 天，阶段日程折半
 for(const [days,phase] of [[3,'争州'],[12,'逐鹿'],[12,'结算']] as const){
  advance(days*DAY)
  assert.equal(a.call('season.info').season.phase,phase)
 }
 advance(3*DAY)
 const next=a.state()
 assert.equal(next.season,2)
 assert.equal(next.heroes.h10.level,1)
 for(const k of ['stars','cultivation','equipment'] as const)assert.deepEqual(next.heroes.h10[k],p.heroes.h10[k])
 for(const k of ['cosmetics','achievements','equipment','tactics','pity','allianceId'] as const)assert.deepEqual(next[k],p[k])
 assert.equal(next.items.tokens,81)
 assert.equal(next.buildings.keep,1)
 assert.equal(next.troops.bow1,1250)
 assert.equal(next.resources.wood,3100)
 assert.equal(next.home,null)
 assert.equal(next.mail.find(m=>m.title==='第1赛季结算')?.rewards.tokens,4)
 // 同盟赛季与大区同时结算，城池归属复原
 assert.equal(next.mail.some(m=>m.title.startsWith('同盟赛季')),true)
 assert.equal(a.realm().cities[city.id].allianceId,null)
 assert.equal(b.state().allianceId,id)
 assert.equal(a.call('season.info').season.starCap,3)
 assert.equal(join('new').session.realmId,a.session.realmId)
})

test('a full realm seats every player, and the next newcomer opens a new realm',t=>{
 const {db,game}=setup(t,true),realms=new Set<string>()
 for(let i=0;i<=cfg.map.realmCap;i++){
  const {session}=guest(game,'seat-'+i)
  realms.add(session.realmId)
  game.request(session,'dev.skipChapter',{chapter:8})
  assert.ok((game.request(session,'map.enter').data as any).spawn)
 }
 assert.equal(realms.size,2)
 const homes=Object.keys(db.get<any>('realm:'+[...realms][0]).homes)
 assert.equal(homes.length,cfg.map.realmCap)
})

test('图上行军与交锋：带直线起终点，同一次行军只发一条 clash，旁观者限视野内',t=>{
 const env=setup(t,true),{join,advance,game,now}=env,sent:{push:string,data:any,to:string[]}[]=[]
 game.send=e=>{if(['clash','march.update','map.update'].includes(e.push))sent.push({...e,data:structuredClone(e.data)})}
 const a=join('a'),b=join('b'),c=join('c')
 for(const p of [a,b,c])p.high()
 const home=a.state().home!,far=[point(0),point(cfg.map.tiles.length-1)].find(n=>distance(n,home)>60)!
 b.call('map.view',{...home,radius:8});c.call('map.view',{q:far.q,r:far.r,radius:5})
 const pos=a.call('map.search',{kind:'mob',level:1})
 const m=a.call('march.start',{teamId:'1',action:'raid',...pos}).march
 assert.deepEqual(m.path,[[home.q,home.r],[pos.q,pos.r]]);assert.equal(m.size,3450);assert.equal(m.troops.length,3)
 sent.length=0;advance(m.end-now()) // 邻格或为林地，用时不一
 const seen=sent.filter(e=>e.push==='clash');assert.equal(seen.length,1)
 const {to,data:x}=seen[0]
 assert.deepEqual([x.q,x.r,x.kind,x.playerId,x.marchId,x.win,x.fell],[pos.q,pos.r,'camp',a.id,m.id,true,false])
 assert.ok(x.bouts>=1&&x.foe.length===3);assert.deepEqual(x.troops,m.troops)
 assert.ok(to.includes(a.id)&&to.includes(b.id)&&!to.includes(c.id))
 assert.deepEqual(sent.map(e=>e.push),['clash','map.update','march.update'])
 const back=sent[2].data;assert.deepEqual(back.path,[[pos.q,pos.r],[home.q,home.r]])
 advance(back.end-now())
 const goal={q:home.q+(home.q<30?9:-9),r:home.r}
 const s=a.call('march.start',{teamId:'1',action:'scout',...goal}).march
 assert.deepEqual(s.path,[[home.q,home.r],[goal.q,goal.r]])
 assert.equal(s.end-s.start,distance(home,goal)*cfg.map.secondsPerStep*1000)
 advance(Math.floor((s.end-now())/3))
 const r=a.call('march.recall',{marchId:s.id}).march
 assert.deepEqual(r.path.at(-1),[home.q,home.r]);assert.notDeepEqual(r.path[0],[goal.q,goal.r])
 // 攻城：集结两队各发一条
 const ally=allies(t);sent.length=0
 ally.game.send=e=>{if(e.push==='clash')sent.push({...e,data:structuredClone(e.data)})}
 const rally=ally.a.call('rally.create',target).rally
 ally.b.call('rally.join',{rallyId:rally.id,teamId:'1'});ally.advance(120000)
 ally.advance(ally.a.realm().rallies[rally.id].end-ally.now())
 assert.equal(ally.a.realm().cities[city.id].allianceId,ally.id)
 assert.ok(sent.length>=1&&sent.length<=2&&new Set(sent.map(e=>e.data.marchId)).size===sent.length)
 assert.ok(sent.every(e=>e.data.kind==='city')&&sent.at(-1)!.data.fell)
})

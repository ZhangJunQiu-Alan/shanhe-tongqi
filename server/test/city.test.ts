import test from 'node:test'
import assert from 'node:assert/strict'
import {byId,cfg,DAY,resources} from '../src/config.ts'
import {capacity,effect,production,wallNow} from '../src/economy.ts'
import {newHero} from '../src/model.ts'
import {setup,strong,team} from './support.ts'

const HOUR=3600000

test('建筑积存，领地直接入库，收取受库存容量限制',t=>{
 const e=setup(t,true,60),a=e.join('collect')
 const tile=cfg.map.tiles.find(x=>x.resource==='food'&&x.level>0&&!x.cityId)!
 a.call('dev.land',{q:tile.q,r:tile.r})
 const before=a.state(),cap=capacity(before,a.realm())
 e.advance(HOUR/60)
 const after=a.state(),land=cfg.map.guards[tile.level-1].hourly
 assert.equal(after.resources.food,before.resources.food+land)
 assert.equal(after.resources.wood,before.resources.wood)
 assert.equal(after.pending.farm,420)
 assert.equal(after.pending.forest,420)
 after.resources.food=cap-30
 e.db.put('player:'+a.id,after)
 const single=a.call('city.collect',{building:'farm'})
 assert.deepEqual(single.collected,{farm:30})
 assert.equal(single.player.resources.food,cap)
 assert.equal(single.player.pending.farm,390)
 assert.equal(single.player.pending.forest,420)
 assert.deepEqual(a.call('city.collect',{building:'farm'}).collected,{})
 assert.throws(()=>a.call('city.collect',{building:'store'}))
 assert.throws(()=>a.call('city.collect',{building:null}))
 const all=a.call('city.collect')
 assert.deepEqual(all.collected,{forest:420,quarry:420,mine:420,houses:420})
 assert.equal(all.player.pending.farm,390)
 assert.equal(all.player.stats.collect,2)
 e.advance(3*DAY/60)
 assert.ok(Object.values(a.state().pending).every(n=>n===cap))
})

test('城内产出叠加驻守、科技、增产与臣服，按到期点分段',t=>{
 const e=setup(t,true),a=e.join('rates')
 const p=a.state(),id=team.heroIds[0]
 p.resources.food=0
 p.techs=[cfg.techs.find(x=>x.stat==='food')!.id]
 p.buffs.yield=e.now()+HOUR
 p.vassal={by:'other',allianceId:null,name:'other',until:e.now()+2*HOUR}
 e.db.put('player:'+a.id,p)
 const state=a.call('city.station',{building:'farm',heroId:id}).player
 const base=420*(1+state.city.candidates.farm[id].output/100)
 const tech=byId(cfg.techs,p.techs[0]).bonus,levy=1-cfg.war.home.levy/100
 const boosted=Math.floor(base*levy*(1+(tech+byId(cfg.items,'yield').percent!)/100))
 const taxed=Math.floor(base*levy*(1+tech/100)),plain=Math.floor(base*(1+tech/100))
 assert.equal(state.city.rates.farm,boosted)
 assert.equal(state.city.rateUntil,p.buffs.yield)
 e.advance(3*HOUR)
 const end=a.state()
 assert.equal(end.resources.food,0)
 assert.equal(end.pending.farm,boosted+taxed+plain)
 assert.equal(end.city!.rates.farm,plain)
 assert.throws(()=>a.call('city.upgrade',{building:'keep'}),/物资不足/)
})

test('驻守校验归属、编队与建筑，同一时刻撤下后可编队',t=>{
 const e=setup(t,true),a=e.join('station'),id=team.heroIds[0]
 const start=a.state()
 assert.throws(()=>a.call('city.station',{building:'store',heroId:id}))
 assert.throws(()=>a.call('city.station',{building:'farm'}))
 assert.throws(()=>a.call('city.station',{building:'farm',heroId:'__proto__'}))
 assert.throws(()=>a.call('city.station',{building:'houses',heroId:id}),/主城/)
 const set=a.call('city.station',{building:'farm',heroId:id}).player
 assert.deepEqual(set.stations,{farm:id})
 assert.equal(set.power.total,start.power!.total)
 assert.throws(()=>a.call('city.station',{building:'forest',heroId:id}),/原驻守/)
 assert.throws(()=>a.call('team.save',team),/撤下驻守/)
 a.call('city.station',{building:'farm',heroId:null})
 a.call('team.save',team)
 assert.throws(()=>a.call('city.station',{building:'farm',heroId:id}),/移出编队/)
 const fresh=a.state()
 assert.deepEqual(fresh.stations,{})
 assert.equal(fresh.city!.candidates.farm[id],undefined)
})

test('内政特长按建筑增产，升星生效，更换和撤下分段结算',t=>{
 const e=setup(t,true),a=e.join('civic')
 const p=a.state(),farmer=cfg.heroes.find(h=>h.name==='荀彧')!.id,replacement=team.heroIds[0]
 p.items.shards=cfg.rules.starShards
 p.stations={farm:farmer}
 Reflect.deleteProperty(p,'city')
 e.db.put('player:'+a.id,p)
 const old=a.state(),scores=old.city!.candidates
 assert.equal(old.stations.farm,farmer)
 assert.deepEqual(scores.farm[farmer],{output:20,civic:15,city:2})
 assert.deepEqual(scores.forest[farmer],{output:5,civic:0,city:2})
 assert.deepEqual(scores.farm[replacement],{output:5,civic:0,city:2})
 assert.equal(old.city!.rates.farm,504)
 assert.equal(old.city!.rates.forest,420)
 e.advance(HOUR)
 const raised=a.call('hero.starup',{heroId:farmer}).player as typeof old
 assert.deepEqual(raised.city!.candidates.farm[farmer],{output:23,civic:16,city:2})
 assert.equal(raised.pending.farm,504)
 assert.equal(raised.city!.rates.farm,516)
 e.advance(HOUR)
 const swapped=a.call('city.station',{building:'farm',heroId:replacement}).player as typeof old
 assert.equal(swapped.pending.farm,504+516)
 assert.equal(swapped.city!.rates.farm,441)
 assert.deepEqual(swapped.power,raised.power)
 e.advance(HOUR)
 const vacant=a.call('city.station',{building:'farm',heroId:null}).player as typeof old
 assert.equal(vacant.pending.farm,504+516+441)
 assert.equal(vacant.city!.rates.farm,420)
 e.advance(HOUR)
 assert.equal(a.state().pending.farm,504+516+441+420)
})

test('治政适用五座建筑，特长可超出基础产量上限',t=>{
 const e=setup(t,true),a=e.join('administration'),p=a.state()
 const governor=cfg.heroes.find(h=>h.name==='诸葛亮')!.id
 const farmer=cfg.heroes.find(h=>h.name==='曹操')!.id
 for(const id of [governor,farmer])p.heroes[id]={...newHero(),level:60,stars:5}
 e.db.put('player:'+a.id,p)
 const scores=a.state().city!.candidates
 for(const b of cfg.rules.station.buildings)assert.deepEqual(scores[b.id][governor],{output:58,civic:18,city:10})
 assert.deepEqual(scores.farm[farmer],{output:70,civic:30,city:10})
 assert.deepEqual(scores.forest[farmer],{output:40,civic:0,city:10})
 const stationed=a.call('city.station',{building:'farm',heroId:governor}).player
 assert.equal(stationed.city.rates.farm,663)
 assert.equal(stationed.city.rates.forest,420)
 assert.equal(stationed.city.bonuses.train,10)
 const wrong=a.call('city.station',{building:'forest',heroId:farmer}).player
 assert.equal(wrong.city.rates.forest,588)
})

test('每种资源至少有五名单项特长武将，其中至少三名为良或优',()=>{
 assert.ok(cfg.heroes.filter(h=>h.civic).length>=35&&cfg.heroes.filter(h=>h.civic).length<=45)
 for(const {resource} of cfg.rules.station.buildings){
  const matches=cfg.heroes.filter(h=>h.civic===resource)
  assert.ok(matches.length>=5,resource)
  assert.ok(matches.filter(h=>['良','优'].includes(h.quality)).length>=3,resource)
 }
})

test('五种驻守加成用于服务器队列、城防和锻造，并对旧存档和赛季生效',t=>{
 const e=setup(t,true),a=e.join('season')
 strong(e,a)
 const p=a.state(),w=a.realm()
 Reflect.deleteProperty(p,'pending')
 Reflect.deleteProperty(p,'stations')
 p.fractions.food=.75
 const ids=cfg.heroes.filter(h=>h.quality==='神').slice(0,5).map(h=>h.id)
 for(const id of ids)p.heroes[id]={...newHero(),level:60,stars:5}
 for(const troop in p.troops)p.troops[troop]=2000
 p.wounded.shield=500
 p.wall={hp:1000,at:e.now()}
 e.db.put('player:'+a.id,p)
 const old=a.state()
 assert.deepEqual(old.pending,{farm:.75})
 assert.deepEqual(old.fractions,{})
 assert.deepEqual(old.stations,{})
 const buildings=cfg.rules.station.buildings
 for(const [i,b] of buildings.entries())a.call('city.station',{building:b.id,heroId:ids[i]})
 const active=a.state(),s=active.city!
 const pct=(building:string)=>s.candidates[building][active.stations[building]].city
 const duration=(seconds:number,percent:number)=>Math.ceil(seconds*100/(100+percent))*1000
 assert.ok(Object.values(s.candidates.farm).some(x=>x.output===40&&x.city===10))
 assert.equal(a.call('city.upgrade',{building:'keep'}).player.queues[0].end-e.now(),duration(byId(cfg.buildings,'keep').levels[p.buildings.keep].seconds,pct('forest')))
 assert.equal(a.call('troop.train',{troop:'shield',count:100}).player.queues[1].end-e.now(),duration(Math.ceil(100/effect(p,'barracks').trainRate),pct('farm')))
 assert.equal(a.call('troop.heal').player.queues[2].end-e.now(),duration(Math.ceil(500/effect(p,'clinic').healRate),pct('houses')))
 assert.equal(s.wallMax,Math.floor(old.city!.wallMax*(100+pct('quarry'))/100))
 assert.equal(wallNow(w,active,e.now()),Math.floor(1000*s.wallMax/old.city!.wallMax))
 const before=a.state(),r=cfg.equipment[0],forged=a.call('equip.forge',{recipeId:r.id}).player
 for(const [k,n] of Object.entries(r.cost)){
  const pool=resources.includes(k)?'resources':'items'
  assert.equal(before[pool][k]-forged[pool][k],Math.ceil(n*(100-pct('mine')-(k==='coin'?effect(p,'forge').forgeBonus:0))/100))
 }
 assert.ok(production(active,w).pending.mine>production(old,w).pending.mine)
 e.advance(cfg.season.days*DAY)
 const next=a.state()
 assert.equal(next.season,2)
 assert.deepEqual(next.stations,{})
 assert.deepEqual(next.pending,{})
 assert.equal(next.heroes[ids[0]].level,1)
 next.stations={farm:'gone',forest:ids[0],mine:ids[0]}
 e.db.put('player:'+a.id,next)
 assert.deepEqual(a.state().stations,{forest:ids[0]})
 a.call('account.erase',{name:next.name})
 assert.equal(e.db.get('player:'+a.id),undefined)
})

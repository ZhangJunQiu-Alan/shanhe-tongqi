import test from 'node:test'
import assert from 'node:assert/strict'
import {byId,cfg,DAY} from '../src/core/config.ts'
import {army} from '../src/battle/battle.ts'
import {candidates,fated,rarity} from '../src/heroes/heroes.ts'
import {newHero} from '../src/core/model.ts'
import {setup,team} from './support.ts'

const normal=byId(cfg.pools,'normal'),beauty=byId(cfg.pools,'beauty')
const ranks=cfg.gacha.ranks.map(r=>r.id)
const forms=['h101','h102','h103'],people=['h104','h105','h106']
const base=(id:string)=>byId(cfg.heroes,id).base

test('两个池的基础概率一致，重点与常规切分覆盖所有品质',()=>{
 assert.deepEqual(beauty.rates,normal.rates)
 for(const pool of [normal,beauty]){
  const counts:Record<string,number>={}
  for(let n=0;n<1000;n++){
   const q=rarity({},n,pool); counts[q]=(counts[q]??0)+1
  }
  for(const q of ranks){
   assert.equal(counts[q],pool.rates[q as keyof typeof pool.rates]*10)
   const featured=pool.featured.filter(id=>byId(cfg.heroes,id).quality===q)
   let hits=0
   const all=new Set<string>()
   for(let roll=0;roll<100;roll++){
    const next=candidates(pool,q,0,roll); assert.ok(next.ids.length)
    assert.ok(next.ids.every(id=>byId(cfg.heroes,id).quality===q))
    if(next.featured){hits++;assert.deepEqual(next.ids,featured)}
    else assert.ok(next.ids.every(id=>!featured.includes(id)))
    for(const id of next.ids)all.add(id)
   }
   assert.equal(hits,featured.length?60:0)
   for(const id of [...forms,...people].filter(id=>byId(cfg.heroes,id).quality===q))
    assert.equal(all.has(id),people.includes(id)||pool===beauty)
  }
 }
 for(let week=0;week<8;week++)
  assert.deepEqual(candidates(normal,'天',week,0).ids,fated(week))
 assert.equal(candidates(beauty,'天',0,60).ids.length,8)
})

test('旧档计数、免费次数、时段与赛季结算',t=>{
 const e=setup(t),a=e.join('recruit')
 const old=a.state()
 delete (old as Partial<typeof old>).poolPity
 old.pity={优:9,绝:39,神:199}
 e.db.put('player:'+a.id,old)
 assert.deepEqual(a.state().poolPity,{})
 assert.throws(()=>a.call('recruit.draw',{pool:'missing',count:10}))
 assert.throws(()=>a.call('recruit.draw',{pool:'beauty',count:1,free:true}))
 assert.equal(a.state().items.tokens,old.items.tokens)
 assert.equal(a.state().freeUsed,false)
 const result=a.call('recruit.draw',{count:1,free:true})
 assert.equal(result.pool,'normal')
 assert.equal(result.results[0].quality,'神')
 assert.deepEqual(result.player.pity,{优:0,绝:0,神:0})
 result.player.pity={优:9,绝:39,神:199}
 result.player.poolPity={beauty:{优:9,绝:39,神:199}}
 e.db.put('player:'+a.id,result.player)
 beauty.window={start:e.now()+10,end:e.now()+20}
 t.after(()=>{beauty.window=null})
 assert.throws(()=>a.call('recruit.draw',{pool:'beauty',count:1}),/暂未开放/)
 e.advance(10)
 const b=a.call('recruit.draw',{pool:'beauty',count:1})
 assert.equal(b.results[0].quality,'神')
 assert.equal(b.player.items.tokens,old.items.tokens-beauty.single)
 assert.deepEqual(b.player.pity,{优:9,绝:39,神:199})
 assert.deepEqual(b.player.poolPity.beauty,{优:0,绝:0,神:0})
 e.advance(10)
 assert.throws(()=>a.call('recruit.draw',{pool:'beauty',count:1}),/暂未开放/)
 const p=a.state()
 p.poolPity.beauty={优:4,绝:12,神:81}
 e.db.put('player:'+a.id,p)
 e.advance(cfg.season.days*DAY)
 assert.equal(a.state().season,2)
 assert.deepEqual(a.state().pity,p.pity)
 assert.deepEqual(a.state().poolPity,p.poolPity)
})

test('形态不可同队，且继承原人物羁绊',t=>{
 const e=setup(t,true),a=e.join('forms')
 a.call('dev.skipChapter',{chapter:8})
 const p=a.state()
 for(const id of ['h53','h101'])p.heroes[id]=newHero()
 e.db.put('player:'+a.id,p)
 const bad={...team,heroIds:['h53','h101','h10'],troops:[80,80,80]}
 assert.throws(()=>a.call('team.save',bad),/不可同队/)
 assert.throws(()=>a.call('power.team',{teamId:bad.teamId,heroIds:bad.heroIds,formation:bad.formation}),/不可同队/)
 assert.throws(()=>a.call('lab.run',{a:{heroIds:bad.heroIds},b:{heroIds:team.heroIds}}),/不可同队/)
 const good={...bad,heroIds:['h53','h10','h11']}
 assert.deepEqual(a.call('team.save',good).player.teams['1'].heroIds,good.heroIds)
 assert.equal(base('h101'),'h53')
 const trio=(d:string)=>['吕布',d,'董卓'].map(n=>cfg.heroes.find(h=>h.name===n)!.id)
 const squad=(heroIds:string[])=>army({...good,heroIds})[0]
 assert.equal(squad(trio('貂蝉')).force,squad(trio('貂蝉·月下')).force)
 assert.ok(squad(trio('貂蝉·月下')).force>squad([...trio('貂蝉·月下').slice(0,2),'h10']).force)
 assert.notEqual(byId(cfg.heroes,'h53').tacticId,byId(cfg.heroes,'h101').tacticId)
 assert.equal(p.heroes.h53.stars,0)
 assert.equal(p.heroes.h101.stars,0)
 for(const enemy of [...cfg.map.guards.flatMap(g=>g.foes),...cfg.map.cities.flatMap(c=>c.waves),...cfg.tower.floors.map(f=>f.enemy)])
  assert.equal(new Set(enemy.heroIds.map(base)).size,3)
})

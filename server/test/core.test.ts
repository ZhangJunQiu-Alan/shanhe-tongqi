import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg,DAY,values} from '../src/config.ts'
import {army,battle,counter} from '../src/battle.ts'
import {fated,rarity} from '../src/heroes.ts'
import {setup,team} from './support.ts'
import {index,point} from '../src/hex.ts'
import {catalog} from '../scripts/catalog.ts'

test('catalog regeneration, coordinates, references and coverage',()=>{
 const {power,...rest}=cfg // 战力系数另由 scripts/power.ts 拟合
 assert.deepEqual(rest,catalog);assert.ok(power.exponent>0)
 assert.deepEqual([cfg.buildings.length,cfg.heroes.length,cfg.tactics.length,cfg.campaign.length,cfg.techs.length,cfg.map.tiles.length,cfg.map.cities.length],[15,106,213,96,48,22500,61])
 assert.ok(cfg.buildings.every(b=>b.levels.length===20))
 for(let n=1;n<=cfg.questChapters.length;n++){
  const qs=cfg.quests.filter(q=>q.chapter===n)
  assert.ok(qs.length>=4&&qs.length<=7&&qs.every(q=>q.goto))
 }
 cfg.map.tiles.forEach((t,i)=>{assert.equal(index(t),i);assert.equal(index(point(i)),i)})
 for(const stage of cfg.campaign)assert.equal(army(stage.enemy).length,3)
})
test('combat is deterministic and honors counters, morale, casualties',()=>{
 const s=army({...team,troops:[1000,1000,1000]})
 const b=battle([s,s],171)
 assert.deepEqual(b,battle([s,s],171))
 assert.notDeepEqual(b.rounds,battle([s,s],172).rounds)
 assert.ok(b.rounds.length<=8&&b.rounds.some(r=>r.actions.some(a=>a.tacticId)))
 const morale:Record<string,number>={}
 for(const round of b.rounds)for(const a of round.actions){
  const before=morale[a.actor]??(a.actor.endsWith('0')?30:0)
  if(a.type==='tactic')assert.equal(before,100)
  if(a.type==='normal')assert.equal(a.moraleAfter,Math.min(100,before+25))
  for(const v of a.targets){
   assert.ok(v.troopsLeft>=0&&v.troopsLeft<=1000&&v.morale>=0&&v.morale<=100)
   morale[v.id]=v.morale
  }
 }
 for(const l of b.losses){assert.equal(l.lost,l.dead+l.wounded);assert.equal(l.dead,Math.round(.3*l.lost))}
 for(const [a,b] of [['shield','bow'],['bow','spear'],['spear','horse'],['horse','shield']]){
  assert.equal(counter(a,b),1.15);assert.equal(counter(b,a),1)
 }
})
test('公示概率与逐点统计一致；十、四十、二百次保底',()=>{
 const counts:Record<string,number>={良:0,优:0,绝:0,天:0,神:0}
 for(let roll=0;roll<1000;roll++)counts[rarity({},roll)]+=.1
 for(const [q,n] of Object.entries(cfg.gacha.rates))assert.ok(Math.abs(counts[q]-n)<1e-6,q)
 const pity={优:0,绝:0,神:0}
 for(let i=1;i<=200;i++)assert.equal(rarity(pity,999),i===200?'神':i%40===0?'绝':i%10?'良':'优')
 assert.deepEqual(pity,{优:0,绝:0,神:0})
 // 保底不顶替更高的手气
 assert.equal(rarity({优:9,绝:39,神:0},0),'神')
})
test('天命按周轮值；重逢直接升星，满星化将魂',t=>{
 for(let w=0;w<8;w++)for(const id of fated(w))assert.equal(cfg.heroes.find(h=>h.id===id)!.quality,'天')
 assert.equal(new Set(cfg.gacha.fated.flat()).size,cfg.heroes.filter(h=>h.quality==='天'&&!h.form).length)
 const {db,join}=setup(t),{id,call,state}=join('again')
 const p=state();p.items.tokens=600;p.items.shards=0;db.put('player:'+id,p)
 let souls=0
 for(let i=0;i<60;i++){
  const before=structuredClone(state().heroes)
  const seen:Record<string,number>=Object.fromEntries(Object.entries(before).map(([k,h])=>[k,h.stars]))
  for(const r of call('recruit.draw',{count:10}).results){
   if(!(r.heroId in seen)){assert.ok(!r.duplicate);seen[r.heroId]=0;continue}
   assert.ok(r.duplicate)
   if(seen[r.heroId]<5){seen[r.heroId]++;assert.equal(r.shards,0)}else{assert.ok(r.shards>0);souls+=r.shards}
   assert.equal(r.stars,seen[r.heroId])
  }
 }
 assert.equal(state().items.shards,souls);assert.ok(souls>0)
})
test('daily free recruitment, spending and rollback',t=>{
 const {join,advance}=setup(t)
 const {call,state}=join('recruit')
 assert.equal(call('recruit.draw',{count:10}).results.length,10)
 assert.throws(()=>call('recruit.draw',{count:1}))
 call('recruit.draw',{count:1,free:true})
 assert.throws(()=>call('recruit.draw',{count:1,free:true}))
 advance(DAY)
 assert.equal(state().freeUsed,false)
 call('recruit.draw',{count:1,free:true})
 assert.equal(state().stats.draw,12)
})
test('queue limits, cancellation, invalid input, timed production at cap',t=>{
 const {join,advance}=setup(t)
 const {call,state}=join('builder')
 for(const building of ['farm','academy','__proto__'])assert.throws(()=>call('city.upgrade',{building}))
 assert.throws(()=>call('dev.grant'))
 assert.throws(()=>call('city.upgrade',{building:'keep',cost:0}))
 const start=state()
 call('city.upgrade',{building:'keep'})
 assert.throws(()=>call('city.upgrade',{building:'keep'}))
 call('city.cancel',{queueId:state().queues[0].id})
 assert.deepEqual(start.resources,state().resources)
 call('city.upgrade',{building:'keep'});advance(52000)
 call('city.upgrade',{building:'farm'});call('city.upgrade',{building:'forest'})
 assert.throws(()=>call('city.upgrade',{building:'mine'}))
 const snapshot=state(),duration=snapshot.queues[0].end-snapshot.updatedAt
 advance(3600000)
 assert.equal(state().resources.food,snapshot.resources.food+Math.floor(snapshot.fractions.food+420*duration/3600000+600*(1-duration/3600000)))
 advance(3*DAY)
 assert.deepEqual(values(state().resources),Array(5).fill(8400))
})
test('formation ownership and campaign replay, rewards, stamina',t=>{
 const {join,advance}=setup(t)
 const {call,state}=join('fighter')
 assert.throws(()=>call('team.save',{...team,heroIds:['h1','h2','h3']}))
 assert.throws(()=>call('team.save',{...team,troops:[-1,1,1]}))
 call('team.save',team)
 const data={teamId:'1',stageId:'stage1'}
 assert.throws(()=>call('campaign.fight',{teamId:'1',stageId:'stage9'}))
 call('city.upgrade',{building:'keep'});advance(52000)
 assert.throws(()=>call('campaign.sweep',{stageId:'stage1'}))
 const {stars,report,rewards}=call('campaign.fight',data)
 assert.equal(stars,3);assert.equal(rewards.tokens,1)
 assert.deepEqual(call('report.get',{id:report.id}).report.rounds,battle(report.sides,report.seed).rounds)
 assert.equal(call('campaign.sweep',{stageId:'stage1'}).rewards.tokens,undefined)
 assert.equal(state().stamina,112)
 advance(300000);assert.equal(state().stamina,113)
 const once=call('campaign.sweep',{stageId:'stage1'}).rewards.xp
 assert.equal(call('campaign.sweep',{stageId:'stage1',count:5}).rewards.xp,once*5);assert.equal(state().stamina,113-24)
 assert.throws(()=>call('campaign.sweep',{stageId:'stage1',count:11}));assert.throws(()=>call('campaign.sweep',{stageId:'stage1',count:0}))
})

test('战法状态：眩晕跳过行动、封技禁用战法、灼烧持续掉兵、护盾吸收伤害、羁绊生效',()=>{
 const foe=army({heroIds:['h16','h22','h24'],formation:'square',troops:[1500,1500,1500]})
 const run=(heroIds:string[],seed=9)=>battle([army({heroIds,formation:'wedge',troops:[1500,1500,1500]}),foe],seed).rounds.flatMap(r=>r.actions)
 for(let seed=0;seed<20;seed++){
  const acts=run(['h23','h5','h9'],seed),pending:Record<string,number>={}
  for(const a of acts){
   if(pending[a.actor]&&a.type!=='burn'){assert.equal(a.type,'stunned');pending[a.actor]=0}
   for(const t of a.targets)if(t.fx.includes('stun')&&t.troopsLeft)pending[t.id]=1
  }
  const muted:Record<string,boolean>={}
  for(const a of run(['h7','h9','h13'],seed)){
   if(muted[a.actor]&&a.type!=='burn'){assert.notEqual(a.type,'tactic');muted[a.actor]=false}
   for(const t of a.targets)if(t.fx.includes('silence')&&t.troopsLeft)muted[t.id]=true
  }
 }
 assert.ok(run(['h8','h18','h33']).some(a=>a.type==='burn'&&a.targets[0].damage>0))
 assert.ok(run(['h3','h10','h34']).some(a=>a.targets.some(t=>t.shield<0)))
 const trio=army({heroIds:['h2','h4','h5'],formation:'square',troops:[1,1,1]}),split=army({heroIds:['h2','h4','h9'],formation:'square',troops:[1,1,1]})
 assert.equal(trio[1].force,Math.round(split[1].force*1.12))
})
test('武将强度：各品质分层，无人胜率失衡',()=>{
 const bases=new Map(cfg.heroes.map(h=>[h.id,h.base]))
 const rate=(id:string)=>{
  let wins=0,n=0
  let seed=23567
  const pick=(ids:string[])=>{
   let h:typeof cfg.heroes[number]
   do {
    seed=(Math.imul(seed,1664525)+1013904223)>>>0
    h=cfg.heroes[Math.floor(seed/2**32*cfg.heroes.length)]
   }while(ids.some(id=>bases.get(id)===h.base))
   ids.push(h.id)
  }
  for(let i=0;i<360;i++){
   const a=[id],b:string[]=[]
   pick(a);pick(a);pick(b);pick(b);pick(b)
   const [x,y]=[a,b].map(heroIds=>army({heroIds,formation:'square',troops:[1500,1500,1500]}))
   n++;if(battle([x,y],i*7919).result==='win')wins++
  }
  return wins/n
 }
 const all=cfg.heroes.map(h=>({name:h.name,quality:h.quality,rate:rate(h.id)}))
 const mean=(q:string)=>{const r=all.filter(h=>h.quality===q).map(h=>h.rate);return r.reduce((a,b)=>a+b)/r.length}
 console.log('胜率 '+all.sort((a,b)=>b.rate-a.rate).map(h=>h.name+Math.round(h.rate*100)).join(' '))
 assert.ok(mean('神')>mean('绝')&&mean('天')>mean('优')&&mean('绝')>mean('优')&&mean('优')>mean('良'))
 // 良将统御消耗只有绝将一半，同等养成下胜率低是有意为之
 assert.ok(all.every(h=>h.rate>.15&&h.rate<.85))
})
test('研习之树：前置无环、等级不倒挂、处处可达',()=>{
 const known=new Set<string>()
 for(const x of cfg.techs){
  assert.ok(x.needs.length<=2&&['farm','works','arts','field'].includes(x.branch)&&x.at[0]>=0&&x.at[0]<=3)
  for(const id of x.needs){
   const n=cfg.techs.find(t=>t.id===id)!
   assert.ok(n.level<=x.level,`${n.name} 高于 ${x.name}`)
   if(n.branch===x.branch)assert.ok(n.at[1]<x.at[1])
  }
 }
 assert.deepEqual(cfg.techs[0].needs,[])
 for(let n=-1;n!==known.size;){n=known.size;for(const x of cfg.techs)if(x.needs.every(id=>known.has(id)))known.add(x.id)}
 assert.equal(known.size,cfg.techs.length)
 // 枝内各节互不相叠
 for(const a of cfg.techs)for(const b of cfg.techs)if(a.id<b.id&&a.branch===b.branch)assert.ok(Math.abs(a.at[0]-b.at[0])>=.75||Math.abs(a.at[1]-b.at[1])>=1,`${a.name} 与 ${b.name} 相叠`)
})
test('研习须先通晓前置，已得者不受影响',t=>{
 const env=setup(t,true),a=env.join('a')
 a.call('dev.skipChapter',{chapter:7})
 let p=a.state()
 p.buildings.academy=20;p.techs=['tech48']
 for(const k in p.resources)p.resources[k]=100000
 env.db.put('player:'+p.id,p)
 assert.throws(()=>a.call('tech.research',{techId:'tech11'}),/须先通晓「深沟引水」/)
 assert.throws(()=>a.call('tech.research',{techId:'tech21'}),/须先通晓「坡田蓄雨」、「分廪转运」/)
 a.call('tech.research',{techId:'tech1'});env.advance(120_000)
 assert.deepEqual(a.state().techs,['tech48','tech1'])
 a.call('tech.research',{techId:'tech11'})
})

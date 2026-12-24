import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg,DAY,values} from '../src/config.ts'
import {army,battle,counter} from '../src/battle.ts'
import {rarity} from '../src/heroes.ts'
import {setup,team} from './support.ts'
import {index,point} from '../src/hex.ts'
import {catalog} from '../scripts/catalog.ts'

test('catalog regeneration, coordinates, references and coverage',()=>{
 assert.deepEqual(cfg,catalog)
 assert.deepEqual([cfg.buildings.length,cfg.heroes.length,cfg.tactics.length,cfg.campaign.length,cfg.techs.length,cfg.map.tiles.length,cfg.map.cities.length],[15,100,165,96,48,10000,20])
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
test('base probabilities over all RNG buckets, guaranteed tenth and sixtieth',()=>{
 const counts:Record<string,number>={优:0,绝:0,良:0}
 for(let roll=0;roll<100;roll++)counts[rarity({优:0,绝:0},roll)]++
 assert.deepEqual(counts,cfg.gacha.rates)
 const pity={优:0,绝:0}
 for(let i=1;i<=60;i++)assert.equal(rarity(pity,99),i===60?'绝':i%10?'良':'优')
 assert.deepEqual(pity,{优:0,绝:0})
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
 assert.throws(()=>call('campaign.fight',data))
 call('city.upgrade',{building:'keep'});advance(52000)
 assert.throws(()=>call('campaign.sweep',{stageId:'stage1'}))
 const {stars,report,rewards}=call('campaign.fight',data)
 assert.equal(stars,3);assert.equal(rewards.tokens,1)
 assert.deepEqual(call('report.get',{id:report.id}).report.rounds,battle(report.sides,report.seed).rounds)
 assert.equal(call('campaign.sweep',{stageId:'stage1'}).rewards.tokens,undefined)
 assert.equal(state().stamina,112)
 advance(300000);assert.equal(state().stamina,113)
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
 const rate=(id:string)=>{
  let wins=0,n=0
  const mates=cfg.heroes.filter(h=>h.id!==id)
  for(let i=0;i<240;i++){
   const pick=(k:number)=>mates[(i*k+k)%mates.length].id
   const a=[id,pick(5),pick(11)],b=[pick(7),pick(13),pick(17)]
   if(new Set(a).size<3||new Set(b).size<3)continue
   const [x,y]=[a,b].map(heroIds=>army({heroIds,formation:'square',troops:[1500,1500,1500]}))
   n++;if(battle([x,y],i*7919).result==='win')wins++
  }
  return wins/n
 }
 const all=cfg.heroes.map(h=>({name:h.name,quality:h.quality,rate:rate(h.id)}))
 const mean=(q:string)=>{const r=all.filter(h=>h.quality===q).map(h=>h.rate);return r.reduce((a,b)=>a+b)/r.length}
 console.log('胜率 '+all.sort((a,b)=>b.rate-a.rate).map(h=>h.name+Math.round(h.rate*100)).join(' '))
 assert.ok(mean('绝')>mean('优')&&mean('优')>mean('良'))
 // 良将统御消耗只有绝将一半，同等养成下胜率低是有意为之
 assert.ok(all.every(h=>h.rate>.15&&h.rate<.85))
})

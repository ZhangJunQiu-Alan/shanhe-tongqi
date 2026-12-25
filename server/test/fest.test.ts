import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg,DAY} from '../src/core/config.ts'
import {effect} from '../src/city/economy.ts'
import {army,battle} from '../src/battle/battle.ts'
import {foe,force,strength} from '../src/daily/fest.ts'
import {setup,strong,team} from './support.ts'

const ready=(t:Parameters<typeof setup>[0])=>{
 const e=setup(t,true),a=e.join('fest');a.high();strong(e,a)
 a.call('team.save',{...team,troops:[1500,1500,1500]})
 return {e,a}
}
test('主城后期工期按天计，且各级递增',()=>{
 const s=cfg.buildings[0].levels.map(l=>l.seconds)
 assert.ok(s.every((n,i)=>!i||n>s[i-1]));assert.ok(s[13]>86400&&s[19]>5*86400)
})
test('加速令通用于各队列，可混用；不足五分钟免费完工',t=>{
 const {e,a}=ready(t)
 const s=a.state();s.buildings.keep=17;e.db.put('player:'+s.id,s)
 a.call('city.upgrade',{building:'hall'})
 let j=a.state().queues[0];const left=j.end-e.now()
 a.call('queue.speed',{queueId:j.id,items:{speedups:2,writ1:1}})
 j=a.state().queues[0]
 assert.equal(left-(j.end-e.now()),4200_000)
 assert.throws(()=>a.call('queue.finish',{queueId:j.id}))
 assert.throws(()=>a.call('queue.speed',{queueId:j.id,items:{tokens:1}}))
 assert.throws(()=>a.call('queue.speed',{queueId:j.id,items:{}}))
 e.advance(j.end-e.now()-299_000)
 const lv=a.state().buildings.hall
 a.call('queue.finish',{queueId:j.id});assert.equal(a.state().buildings.hall,lv+1)
 {const s=a.state();s.troops.bow1=0;e.db.put('player:'+s.id,s)}
 a.call('troop.train',{unit:'bow1',count:500})
 a.call('queue.speed',{queueId:a.state().queues[0].id,items:{writ8:1}});assert.equal(a.state().queues.length,0)
})
test('主城升级须前置建筑达标，先城墙，再轮番一座',t=>{
 const {e,a}=ready(t),p=a.state();p.buildings.keep=7;p.buildings.wall=6;p.buildings.academy=6
 const set=()=>e.db.put('player:'+p.id,p),up=()=>a.call('city.upgrade',{building:'keep'})
 set();assert.throws(up,/城墙升至 7 级/)
 p.buildings.wall=7;set();assert.throws(up,/太史院升至 7 级/)
 p.buildings.academy=7;set();up()
 // 前置都在当时的主城等级之内，不会互相卡死
 for(const l of cfg.buildings[0].levels)for(const x of l.needs){
  const b=cfg.buildings.find(b=>b.id===x.id)!
  assert.ok(x.level<l.level&&b.unlock<l.level)
 }
})
test('在线礼按时长累计，断线不计，次日重来；换外观、重登都不能再领',t=>{
 const {e,a}=ready(t),gifts=cfg.daily.online
 assert.throws(()=>a.call('online.claim'))
 for(let i=0;i<gifts[0].minutes*6;i++){e.advance(10_000);a.state()}
 assert.deepEqual(a.call('online.claim').rewards,gifts[0].rewards)
 e.advance(3600_000);a.state()
 assert.throws(()=>a.call('online.claim'))
 const got=a.state().daily.gifts;a.call('skin.wear',{skinId:''});e.game.request(null,'auth.resume',{token:a.auth.token})
 assert.equal(a.state().daily.gifts,got);assert.throws(()=>a.call('online.claim'))
 e.advance(DAY);assert.equal(a.state().daily.online??0,0)
})
test('演武每日三次，只计胜场，胜后可扫荡',t=>{
 const {e,a}=ready(t)
 assert.throws(()=>a.call('fest.drill',{tier:1}))
 const r=a.call('fest.drill',{tier:1,teamId:'1'});assert.equal(r.report.result,'win');assert.ok(Object.keys(r.rewards).length)
 a.call('fest.drill',{tier:1});a.call('fest.drill',{tier:1})
 assert.throws(()=>a.call('fest.drill',{tier:1}))
 e.advance(DAY);assert.throws(()=>a.call('fest.drill',{tier:1}),/该档须先手动通关1次/) // 次日换了材料
})
test('外传依次通关，信物换物，六日一换篇',t=>{
 const {e,a}=ready(t)
 assert.throws(()=>a.call('fest.tale',{stage:2,teamId:'1'}))
 const troops=a.state().teams['1'].troops
 for(let s=1;s<=4;s++){const r=a.call('fest.tale',{stage:s,teamId:'1'});assert.equal(r.report.result,'win');assert.ok(r.first)}
 assert.deepEqual(a.state().teams['1'].troops,troops) // 不计伤亡
 while(a.state().fest.relics<100)a.call('fest.tale',{stage:4})
 const had=a.state().items.writ8;a.call('fest.buy',{wareId:'relic1'});assert.equal(a.state().items.writ8,had+1)
 assert.throws(()=>a.call('fest.buy',{wareId:'relic7'}))
 e.advance(6*DAY);const f=a.state().fest;assert.deepEqual([f.tale,f.relics,f.taleAt],[0,0,1])
})
test('极境逐阶而上，十五阶得名将相助',t=>{
 const {a}=ready(t);let got
 while(a.state().fest.trial<15){const r=a.call('fest.trial',{teamId:'1'});assert.equal(r.report.result,'win');got=r.hero}
 assert.equal(got.heroId,cfg.fest.trial.list[0].hero);assert.ok(a.state().heroes[got.heroId])
})
test('时令难度：首关稳胜，末关须养成跟上',()=>{
 const rate=(level:number,i:number)=>{
  const p={buildings:{keep:11}} as any,x=cfg.fest.tale.list[0].stages[i],n=effect(p,'keep').unitCap
  let w=0;for(let k=0;k<60;k++)if(battle([army({heroIds:cfg.rules.starters,formation:'square',troops:[n,n,n],level} as any),army(foe(x,strength(p,x.share),force(p,x.share)) as any)],k*7).result==='win')w++
  return w/60
 }
 assert.ok(rate(33,0)>.8);assert.ok(rate(33,3)<.6);assert.ok(rate(55,3)>.6)
})

import test from 'node:test'
import assert from 'node:assert/strict'
import {mkdtempSync,rmSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {Worker} from 'node:worker_threads'
import {beijingDay,cfg,DAY} from '../src/core/config.ts'
import {Game} from '../src/core/game.ts'
import type {Player} from '../src/core/model.ts'
import {sqlite} from '../src/core/storage.ts'
import {guest,setup} from './support.ts'

test('每日领券与每日补给共用北京时间日界，不受试玩倍率影响',t=>{
 const e=setup(t,false,60),a=e.join('coupon-day')
 const info=a.call('mall.info')
 assert.equal(info.player.mallDaily,false)
 assert.deepEqual(a.call('mall.daily').rewards,{coupon:500})
 assert.throws(()=>a.call('mall.daily'),{code:'LIMIT'})
 e.advance(info.dailyResetAt-e.now()-1)
 assert.equal(a.call('state.get').player.mallDaily,true)
 assert.throws(()=>a.call('mall.daily'),{code:'LIMIT'})
 e.advance(1)
 assert.equal(a.call('mall.info').player.mallDaily,false)
 assert.equal(a.state().supplyDay,beijingDay(e.now()))
 assert.equal(a.state().mail.filter(m=>m.title==='每日补给').length,2)
 assert.equal(a.call('mall.daily').player.coupon,1000)
})

test('限购、余额及发货由服务器结算，充值请求全拒绝',t=>{
 const e=setup(t),a=e.join('mall-buy'),p={packId:'day_tokens'}
 assert.throws(()=>a.call('mall.buy',p),{code:'COST'})
 assert.equal(a.call('mall.info').packs.find((x:{id:string})=>x.id===p.packId).left,1)
 a.call('mall.daily')
 const before=a.state()
 assert.throws(()=>a.call('mall.buy',{...p,price:0}),{code:'INVALID'})
 const bought=a.call('mall.buy',p)
 assert.equal(bought.player.coupon,440)
 assert.equal(bought.player.items.tokens,before.items.tokens+2)
 assert.equal(bought.player.items.shards,before.items.shards+4)
 assert.equal(bought.left,0)
 assert.throws(()=>a.call('mall.buy',p),{code:'LIMIT'})
 for(const tier of [...cfg.mall.tiers.map(x=>x.id),'unknown',undefined])assert.throws(()=>a.call('mall.recharge',tier===undefined?{}:{tierId:tier}),{code:'FORBIDDEN'})
 assert.equal(a.state().coupon,440)
 e.advance(a.call('mall.info').dailyResetAt-e.now())
 assert.equal(a.call('mall.buy',p).left,0)
 const crate=a.call('mall.buy',{packId:'day_crates'})
 assert.equal(crate.player.bag.chest_food,4)
})

test('周限购在北京时间周一恢复',t=>{
 const e=setup(t),a=e.join('mall-week'),packId='week_tokens'
 const p=a.state();p.coupon=2000;e.db.put('player:'+a.id,p)
 assert.equal(a.call('mall.buy',{packId}).left,1)
 assert.equal(a.call('mall.buy',{packId}).left,0)
 assert.throws(()=>a.call('mall.buy',{packId}),{code:'LIMIT'})
 const {resetAt}=a.call('mall.info').packs.find((x:{id:string})=>x.id===packId)
 assert.equal((beijingDay(resetAt)+3)%7,0)
 e.advance(resetAt-e.now()-1)
 assert.throws(()=>a.call('mall.buy',{packId}),{code:'LIMIT'})
 e.advance(1)
 assert.equal(a.call('mall.buy',{packId}).left,1)
})

test('旧档可领券，外观归属由服务器校验，内测赠礼只发一次',t=>{
 const e=setup(t),a=e.join('mall-old')
 assert.deepEqual(a.auth.player.skins,['beta'])
 const p=a.state()
 for(const k of ['coupon','skins','skin','mallDailyDay','mallBought'])Reflect.deleteProperty(p,k)
 p.mail=p.mail.filter(m=>m.title!=='内测外观已发放')
 e.db.put('player:'+a.id,p)
 assert.throws(()=>a.call('skin.wear',{skinId:'beta'}),{code:'FORBIDDEN'})
 assert.throws(()=>a.call('skin.wear',{skinId:'unknown'}),{code:'INVALID'})
 assert.equal(a.call('mall.daily').player.coupon,500)
 const resumed=e.game.request(null,'auth.resume',{token:a.auth.token}).data as {player:Player}
 assert.deepEqual(resumed.player.skins,['beta'])
 assert.equal(a.call('realm.enter',{realmId:a.session.realmId}).player.skin,'')
 assert.equal(a.state().mail.filter(m=>m.title==='内测外观已发放').length,1)
 assert.equal(a.call('skin.wear',{skinId:'beta'}).player.skin,'beta')
 assert.equal(a.call('skin.wear',{skinId:''}).player.skin,'')
})

test('换季保留点券、外观、当日领奖及非赛季限购，刷新赛季礼包',t=>{
 const e=setup(t),a=e.join('mall-season')
 const p=a.state();p.coupon=3000;e.db.put('player:'+a.id,p)
 a.call('mall.daily');a.call('skin.wear',{skinId:'beta'})
 for(const packId of ['day_tokens','week_tokens','season_crates'])a.call('mall.buy',{packId})
 const before=a.state(),w=a.realm()
 w.phase=cfg.season.phases.length-1;w.start=e.now()+1-cfg.season.days*DAY/w.scale
 e.db.put('realm:'+w.id,w,e.now()+1)
 e.advance(1)
 const view=a.call('mall.info')
 assert.equal(view.player.season,2)
 assert.equal(view.player.coupon,before.coupon)
 assert.deepEqual(view.player.skins,['beta'])
 assert.equal(view.player.skin,'beta')
 assert.equal(view.player.mallDaily,true)
 for(const [id,left] of [['day_tokens',0],['week_tokens',1],['season_crates',1]])assert.equal(view.packs.find((x:{id:string})=>x.id===id).left,left)
 assert.throws(()=>a.call('mall.daily'),{code:'LIMIT'})
})

test('并发重复购买只扣款及发货一次',async t=>{
 const dir=mkdtempSync(join(tmpdir(),'slg-mall-')),file=join(dir,'mall.sqlite'),db=sqlite(file)
 t.after(()=>{db.close();rmSync(dir,{recursive:true,force:true})})
 const now=1800000000000,g=new Game(db,{guests:true,now:()=>now}),{session}=guest(g,'mall-race')
 g.request(session,'mall.daily')
 const before=db.get<Player>('player:'+session.id)!
 const gate=new SharedArrayBuffer(4)
 const script=`
 const {parentPort,workerData:d}=require('node:worker_threads')
 ;(async()=>{
  const {Game}=await import(d.game),{sqlite}=await import(d.storage),db=sqlite(d.file)
  try{
   const g=new Game(db,{guests:true,now:()=>d.now}),gate=new Int32Array(d.gate)
   if(Atomics.add(gate,0,1)===0)Atomics.wait(gate,0,1,8000)
   else Atomics.notify(gate,0)
   try{g.request(d.session,'mall.buy',{packId:'day_tokens'});parentPort.postMessage('ok')}
   catch(error){parentPort.postMessage(error.code)}
  }finally{db.close()}
 })()`
 const workerData={session,now,file,gate,game:new URL('../src/core/game.ts',import.meta.url).href,storage:new URL('../src/core/storage.ts',import.meta.url).href}
 const results=await Promise.all([0,1].map(()=>new Promise<string>((resolve,reject)=>{
  const worker=new Worker(script,{eval:true,workerData})
  worker.once('message',resolve);worker.once('error',reject)
 })))
 assert.deepEqual(results.sort(),['LIMIT','ok'])
 const after=db.get<Player>('player:'+session.id)!
 assert.equal(after.coupon,before.coupon-60)
 assert.equal(after.items.tokens,before.items.tokens+2)
 assert.equal(after.items.shards,before.items.shards+4)
})

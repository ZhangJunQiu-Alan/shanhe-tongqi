import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg,DAY} from '../src/core/config.ts'
import {refitRealm,type Player} from '../src/core/model.ts'
import {catalog,weekAt} from '../src/alliance/shop.ts'
import {rivals,setup} from './support.ts'

const A=cfg.alliance,S=A.shop
function tune<T extends object>(t:{after:(f:()=>void)=>void},o:T,x:Partial<T>){
 const old=Object.fromEntries(Object.keys(x).map(k=>[k,o[k as keyof T]]))
 Object.assign(o,x);t.after(()=>{Object.assign(o,old)})
}
type Env=ReturnType<typeof rivals>
// 直接给余额，免得反复捐献
const fund=(env:Env,id:string,n:number)=>env.change(w=>{const x=w.alliances[env.ids[0]].ledger[id];x.balance+=n;x.total+=n})
const ware=(env:Env,cat:string)=>env.b.call('alliance.shop').goods.find((x:any)=>x.cat===cat)

test('贡献：累计与余额同加，购买只扣余额；余额不足不扣；流水逐笔可查',t=>{
 const env=rivals(t),{a,b,ids}=env
 b.call('alliance.donate',{kind:'wood'})
 let shop=b.call('alliance.shop');assert.deepEqual([shop.balance,shop.total],[10,10])
 const x=shop.goods.find((g:any)=>g.cat==='goods'&&g.gives.food)
 assert.throws(()=>b.call('alliance.buy',{week:shop.week,id:x.id,count:1}),/同盟贡献不足/)
 assert.equal(b.call('alliance.shop').balance,10)
 fund(env,b.id,x.price*3)
 const food=b.state().resources.food,out=b.call('alliance.buy',{week:shop.week,id:x.id,count:3})
 assert.equal(out.balance,10);assert.deepEqual(out.rewards,{food:x.gives.food*3});assert.equal(b.state().resources.food,food+x.gives.food*3)
 const led=a.realm().alliances[ids[0]].ledger[b.id];assert.deepEqual([led.balance,led.total],[10,10+x.price*3])
 // 不限购：同周可一再兑换
 fund(env,b.id,x.price);b.call('alliance.buy',{week:shop.week,id:x.id})
 const rows=b.call('alliance.purse').rows
 assert.deepEqual(rows.map((r:any)=>[r.kind,r.n]),[['buy',-x.price],['buy',-x.price*3],['donate',10]])
 assert.equal(rows[0].balance,10);assert.equal(rows[0].id,x.id)
 for(const count of [0,1000,1.5])assert.throws(()=>b.call('alliance.buy',{week:shop.week,id:x.id,count}))
})

test('商店：每周一北京时间零点整店换新，同周恒定；旧周目录报已刷新；超仓照入',t=>{
 const env=rivals(t),{b,advance}=env
 const shop=b.call('alliance.shop'),next=new Date(shop.next+8*3600000)
 assert.deepEqual([next.getUTCDay(),next.getUTCHours(),next.getUTCMinutes()],[1,0,0])
 assert.ok(shop.next>env.now()&&shop.next-env.now()<=7*DAY)
 assert.deepEqual(b.call('alliance.shop').goods,shop.goods)
 // 稀有类按件数抽取，其余全上；外观、赛季眼下无货
 const rare=S.pool.filter(x=>x.cat==='rare').length
 assert.equal(shop.goods.filter((x:any)=>x.cat==='rare').length,Math.min(rare,S.show.rare!))
 assert.equal(shop.goods.filter((x:any)=>x.cat==='goods').length,S.pool.filter(x=>x.cat==='goods').length)
 assert.equal(shop.goods.filter((x:any)=>x.cat==='look'||x.cat==='season').length,0)
 // 不同周、不同区服所抽不尽相同
 const w=b.realm().id,picks=new Set(Array.from({length:8},(_,i)=>catalog(w,shop.week+i).map(x=>x.id).join()))
 assert.ok(picks.size>1);assert.ok(new Set(['x','y','z','u','v'].map(r=>catalog(r,shop.week).map(x=>x.id).join())).size>1)
 const item=shop.goods.find((x:any)=>x.cat==='goods')
 fund(env,b.id,item.price*999)
 // 物资超仓照入
 const before=b.state().resources[Object.keys(item.gives)[0]]
 b.call('alliance.buy',{week:shop.week,id:item.id,count:999})
 assert.equal(b.state().resources[Object.keys(item.gives)[0]],before+Object.values(item.gives as Record<string,number>)[0]*999)
 advance(shop.next-env.now())
 const now=b.call('alliance.shop');assert.equal(now.week,shop.week+1);assert.equal(weekAt(env.now()),now.week)
 assert.throws(()=>b.call('alliance.buy',{week:shop.week,id:item.id}),/商品已刷新/)
})

test('商店：战法书一人一册，已学会不再兑换；不在盟不可兑换；军需旧店撤去',t=>{
 const env=rivals(t),{b}=env
 tune(t,S.show,{rare:null})
 const book=ware(env,'rare'),shop=b.call('alliance.shop'),x=shop.goods.find((g:any)=>g.tactic)
 assert.ok(book&&x&&x.owned===false)
 fund(env,b.id,x.price*3)
 assert.throws(()=>b.call('alliance.buy',{week:shop.week,id:x.id,count:2}),/已拥有/)
 b.call('alliance.buy',{week:shop.week,id:x.id});assert.ok(b.state().library.includes(x.tactic))
 assert.throws(()=>b.call('alliance.buy',{week:shop.week,id:x.id}),/已拥有/)
 assert.equal(b.call('alliance.shop').goods.find((g:any)=>g.id===x.id).owned,true)
 for(const g of S.pool)if(g.tactic)assert.equal(cfg.tactics.find(y=>y.id===g.tactic)?.source,'shop')
 assert.ok(!cfg.shops.list.some(s=>s.id==='guild'));assert.ok(!cfg.shops.wares.some(w=>w.shop==='guild'||'honor' in w.cost))
 assert.throws(()=>b.call('shop.buy',{wareId:'guild1'}))
 b.call('alliance.leave');assert.throws(()=>b.call('alliance.shop'));assert.throws(()=>b.call('alliance.buy',{week:shop.week,id:x.id}))
})

test('离盟清零：主动退出、被移出、解散各按配置；重新入盟从零起；往届不动',t=>{
 const env=rivals(t),{a,b,c,d,ids}=env
 b.call('alliance.donate');fund(env,b.id,40)
 b.call('alliance.leave')
 assert.equal(a.realm().alliances[ids[0]].ledger[b.id],undefined)
 assert.equal(b.call('alliance.purse').rows[0].kind,'clear') // 离盟后流水仍可查
 b.call('alliance.apply',{allianceId:ids[1]});c.call('alliance.approve',{playerId:b.id})
 const rows=b.call('alliance.purse').rows;assert.deepEqual([rows[0].kind,rows[0].n,rows[0].balance],['clear',-50,0])
 assert.equal(b.call('alliance.shop').balance,0)
 // 被移出：按 clearOn.kick
 b.call('alliance.donate');tune(t,A.contribution.clearOn,{kick:false})
 c.call('alliance.kick',{playerId:b.id});assert.equal(a.realm().alliances[ids[1]].ledger[b.id].balance,10)
 tune(t,A.contribution.clearOn,{kick:true})
 c.call('alliance.kick',{playerId:d.id});assert.equal(a.realm().alliances[ids[1]].ledger[d.id],undefined)
 // 解散：盟主最后一人离去
 c.call('alliance.donate');c.call('alliance.leave');assert.equal(a.realm().alliances[ids[1]],undefined)
 assert.equal(c.call('alliance.purse').rows[0].kind,'clear')
})

test('帮助盟友不得贡献；旧盟勋在盟者并入余额、不在盟者作废，只并一次',t=>{
 const env=rivals(t),{a,b,ids}=env
 {const p=env.db.get<Player>('player:'+a.id)!;p.buildings.farm=1;env.db.put('player:'+a.id,p)}
 a.call('city.upgrade',{building:'farm'})
 const job=a.state().queues[0];a.call('alliance.ask',{queueId:job.id})
 b.call('alliance.help',{queueId:job.id,playerId:a.id})
 assert.equal(a.realm().alliances[ids[0]].ledger[b.id]?.balance??0,0)
 assert.equal(a.realm().alliances[ids[0]].deeds.help,1)
 for(const [id,n] of [[b.id,70],[env.c.id,30]] as const){const p=env.db.get<Player>('player:'+id)!;(p.items as Record<string,number>).honor=n;env.db.put('player:'+id,p)}
 // d 已退盟，其盟勋作废
 env.d.call('alliance.leave');const q=env.db.get<Player>('player:'+env.d.id)!;(q.items as Record<string,number>).honor=90;env.db.put('player:'+env.d.id,q)
 const before=a.realm().alliances[ids[0]].ledger[b.id]?.total??0
 assert.equal(b.call('alliance.shop').balance,70);assert.equal(b.call('alliance.shop').balance,70)
 assert.equal(a.realm().alliances[ids[0]].ledger[b.id].total,before)
 assert.ok(!('honor' in b.state().items));assert.ok(!('honor' in env.d.state().items))
 assert.equal(b.call('alliance.purse').rows[0].kind,'convert')
 assert.equal(env.c.call('alliance.shop').balance,30)
})

test('全盟共享任务：日、周、季分开计，按日界与周界重算；奖励待定只计进度；旧请求兼容',t=>{
 const env=rivals(t),{a,b,advance}=env
 for(let i=0;i<2;i++)b.call('alliance.donate');a.call('alliance.donate')
 let list=b.call('alliance.tasks')
 const pick=(l:any,scope:string,period:string,id:string)=>l[scope][period].find((x:any)=>x.id===id)
 assert.deepEqual([pick(list,'personal','daily','donate').value,pick(list,'shared','daily','donate').value,pick(list,'shared','weekly','donate').value],[2,3,3])
 assert.throws(()=>b.call('alliance.claim',{scope:'shared',period:'daily',id:'donate'}),/尚未完成|待定/)
 const x=A.tasks.shared.daily.find(x=>x.id==='donate')!
 tune(t,x,{target:3});assert.throws(()=>b.call('alliance.claim',{scope:'shared',period:'daily',id:'donate'}),/奖励待定/)
 tune(t,x,{rewards:{tokens:1}})
 const tokens=b.state().items.tokens;b.call('alliance.claim',{scope:'shared',period:'daily',id:'donate'})
 assert.equal(b.state().items.tokens,tokens+1);a.call('alliance.claim',{scope:'shared',period:'daily',id:'donate'})
 assert.throws(()=>b.call('alliance.claim',{scope:'shared',period:'daily',id:'donate'}),/已领取/)
 assert.throws(()=>b.call('alliance.claim',{scope:'personal',period:'season',id:'build'}))
 advance(DAY);list=b.call('alliance.tasks')
 assert.deepEqual([pick(list,'shared','daily','donate').value,pick(list,'shared','daily','donate').claimed,pick(list,'shared','weekly','donate').value],[0,false,3])
 // 旧请求：不带 scope，日、周即个人
 tune(t,A.tasks.personal.daily[0],{target:1,rewards:{tokens:1}});b.call('alliance.donate')
 b.call('alliance.claim',{period:'daily',id:A.tasks.personal.daily[0].id})
 assert.equal(b.call('alliance.tasks').personal.daily[0].claimed,true)
 advance(7*DAY);assert.equal(pick(b.call('alliance.tasks'),'shared','weekly','donate').value,0)
})

test('集结贡献在交战后才给，出发前解散的不给；占领另记一笔',t=>{
 const env=setup(t,true),a=env.join('a'),b=env.join('b');a.high();b.high()
 const id=a.call('alliance.create',{name:'长风渡'}).alliance.id
 b.call('alliance.apply',{allianceId:id});a.call('alliance.approve',{playerId:b.id})
 const city=cfg.map.cities[0],target={q:city.q,r:city.r,teamId:'1'},bal=(p:typeof a)=>a.realm().alliances[id].ledger[p.id]?.balance??0
 let r=a.call('rally.create',target).rally;b.call('rally.join',{rallyId:r.id,teamId:'1'});a.call('rally.disband',{rallyId:r.id})
 assert.deepEqual([bal(a),bal(b)],[0,0])
 r=a.call('rally.create',target).rally;b.call('rally.join',{rallyId:r.id,teamId:'1'})
 env.advance(120000);assert.deepEqual([bal(a),bal(b)],[0,0])
 env.advance(a.realm().rallies[r.id].end-env.now())
 assert.equal(a.realm().cities[city.id].allianceId,id)
 const kinds=a.call('alliance.purse').rows.map((x:any)=>x.kind)
 assert.ok(kinds.includes('rally')&&kinds.includes('capture'))
 assert.equal(bal(a),A.contribution.rally+A.contribution.capture)
})

test('旧档：贡献余额与全盟日周计数缺省补零，迁移可重复',t=>{
 const {a,ids}=rivals(t),w=a.realm(),x=w.alliances[ids[0]] as any
 x.ledger[a.id]={total:300,season:20};delete x.shared
 refitRealm(w,w.start);refitRealm(w,w.start)
 assert.deepEqual(x.ledger[a.id],{total:300,season:20,balance:0});assert.deepEqual(x.shared,{day:0,week:0,daily:{},weekly:{}})
})

test('操作号：兑换、捐献、科技捐献同号重发只算一次，回放带当前角色与同盟；换号照常；号过长报错',t=>{
 const env=rivals(t),{b,ids}=env,op=(type:string,d:Record<string,unknown>,o:string)=>env.game.request(b.session,type,d,o).data as any
 fund(env,b.id,100)
 const shop=b.call('alliance.shop'),x=ware(env,'haste'),buy={week:shop.week,id:x.id,count:1}
 const first=op('alliance.buy',buy,'buy-1'),again=op('alliance.buy',buy,'buy-1')
 assert.equal(again.balance,first.balance);assert.deepEqual(again.rewards,first.rewards);assert.ok(again.player)
 assert.equal(b.call('alliance.shop').balance,100-x.price)
 op('alliance.buy',buy,'buy-2');assert.equal(b.call('alliance.shop').balance,100-2*x.price)
 const wood=b.state().resources.wood
 op('alliance.donate',{kind:'wood'},'give-1');const r=op('alliance.donate',{kind:'wood'},'give-1')
 assert.equal(b.state().resources.wood,wood-A.donate.wood.amount);assert.equal(b.state().daily.donate,1);assert.equal(r.alliance.id,ids[0])
 op('alliance.study',{techId:'force',kind:'iron'},'learn-1');op('alliance.study',{techId:'force',kind:'iron'},'learn-1')
 assert.equal(b.realm().alliances[ids[0]].study.force.iron,A.donate.iron.amount)
 assert.throws(()=>op('alliance.donate',{kind:'wood'},'x'.repeat(65)))
 assert.equal(b.state().daily.donate,2)
})

test('流水：每笔有唯一事件号、所在同盟与前后余额，购买记数量与单价，清零记缘由，另存归档；注销后删净',t=>{
 const env=rivals(t),{b,d,ids}=env
 b.call('alliance.donate',{kind:'wood'});fund(env,b.id,100)
 const shop=b.call('alliance.shop'),x=ware(env,'haste')
 b.call('alliance.buy',{week:shop.week,id:x.id,count:2})
 b.call('alliance.leave')
 const rows=b.call('alliance.purse').rows
 assert.equal(new Set(rows.map((r:any)=>r.eid)).size,rows.length)
 assert.ok(rows.every((r:any)=>r.allianceId===ids[0]&&r.balance===r.before+r.n))
 const sold=rows.find((r:any)=>r.kind==='buy');assert.deepEqual([sold.count,sold.price,sold.n,sold.id],[2,x.price,-2*x.price,x.id])
 assert.deepEqual([rows[0].kind,rows[0].why],['clear','leave'])
 assert.equal(env.db.keys('flow:'+b.id+':').length,rows.length,'归档逐笔另存')
 // 在盟者注销：离盟清零的那笔也不留
 env.game.request(d.session,'alliance.donate',{kind:'wood'},'d-1')
 d.call('account.erase',{name:d.state().name})
 assert.equal(env.db.get('purse:'+d.id),undefined);assert.equal(env.db.keys('flow:'+d.id+':').length,0)
 assert.equal(env.db.get('op:'+d.id),undefined);assert.equal(env.db.keys('op:'+d.id+':').length,0)
})

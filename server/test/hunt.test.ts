import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg,sum,values} from '../src/core/config.ts'
import {index,key,type Point} from '../src/core/hex.ts'
import {batchStart} from '../src/world/hunt.ts'
import {emptySite} from '../src/world/nodes.ts'
import {rivals,type Seat} from './support.ts'

const H=cfg.alliance.hunt,HOUR=3600000
type Env=ReturnType<typeof rivals>
const tiers=new Map(H.tiers.map(t=>[t.id,t]))
const region=(pt:Point)=>cfg.map.regions.find(r=>r.id===cfg.map.tiles[index(pt)].region)!
// 在某人主城附近放一只狩猎野怪；troops 给定则每波每将此数
function plant(e:Env,p:Seat,tier='normal',troops?:number,min=3){
 const pt=e.free(p.state().home!,min,min+4),T=tiers.get(tier)!,K=H.kinds[0]
 const waves=T.waves.map(x=>({heroIds:[...K.heroIds],arms:[...K.arms],formation:'square',level:x.level,rank:x.rank,troops:[0,1,2].map(()=>troops??x.troops)}))
 const hp=sum(waves.flatMap(x=>x.troops)),id='prey-'+key(pt)
 e.change(w=>{w.hunt.list[key(pt)]={...pt,id,tier,name:`${T.name}·${K.name}`,level:T.level,weak:'range',strong:'stable',waves,hp,max:hp,joined:[]}})
 return pt
}
const prey=(e:Env,pt:Point)=>e.a.realm().hunt.list[key(pt)]
const troops=(p:Seat)=>sum(p.state().teams['1'].troops)
const mails=(p:Seat,title:string)=>p.state().mail.filter(m=>m.title===title)
// 集结到达：等出发，再等抵达
function land(e:Env,id:string){
 e.advance(e.a.realm().rallies[id].depart-e.now())
 const r=e.a.realm().rallies[id];if(r)e.advance(r.end-e.now())
}

test('同盟狩猎：三档野怪按分区刷新，每三小时一批，换批旧的全清；北京时间零点起算',t=>{
 const e=rivals(t),{a}=e
 a.call('hunt.info')
 const w=a.realm(),list=values(w.hunt.list)
 assert.equal(w.hunt.end-w.hunt.start,H.hours*HOUR);assert.equal(w.hunt.start,batchStart(e.now()))
 assert.equal(new Date(w.hunt.start+8*HOUR).getUTCHours()%H.hours,0)
 for(const t of H.tiers){
  const got=list.filter(x=>x.tier===t.id),zones=cfg.map.regions.filter(r=>r.kind===t.region).length
  assert.ok(got.length>0&&got.length<=t.count*zones,t.id)
  assert.ok(got.every(x=>region(x).kind===t.region),t.id+' 落在对应分区')
  assert.ok(got.every(x=>x.waves.length===t.waves.length&&x.hp===x.max&&x.hp===sum(x.waves.flatMap(v=>v.troops))))
 }
 // 克制：被克之营克它，所防之营为它所克
 for(const x of list){
  const camp=cfg.troops.find(u=>u.id===x.waves[0].arms![0])!.camp
  assert.ok(cfg.camps.find(c=>c.id===x.weak)!.counter.includes(camp));assert.ok(cfg.camps.find(c=>c.id===camp)!.counter.includes(x.strong))
 }
 assert.ok(list.every(x=>!emptySite(w,x)&&!cfg.map.tiles[index(x)].cityId))
 const info=a.call('hunt.info')
 assert.equal(info.list.length,list.length);assert.equal(info.end,w.hunt.end);assert.ok(info.list.every((x:{power:number})=>x.power>0))
 const x=list[0],seen=a.call('map.view',{q:x.q,r:x.r,radius:2}).hunts
 assert.ok(seen.some((y:{id:string})=>y.id===x.id))
 // 换批
 const old=new Set(list.map(x=>x.id))
 e.advance(w.hunt.end-e.now())
 const next=a.realm().hunt
 assert.equal(next.start,w.hunt.end);assert.ok(values(next.list).length>0)
 assert.ok(values(next.list).every(x=>!old.has(x.id)))
 // 长期停机：只刷当下一批
 e.advance(30*HOUR)
 assert.equal(a.realm().hunt.start,batchStart(e.now()))
})

test('同盟狩猎：一人也可发起，到点自动出发，真实战损，未击杀则余血保留、只记参与',t=>{
 const e=rivals(t),{a,b}=e
 const pt=plant(e,a,'chief',6000)
 assert.throws(()=>a.call('march.start',{teamId:'1',action:'hunt',...pt}),/目标无效/)
 assert.throws(()=>a.call('rally.create',{...pt,teamId:'1',engine:'ram'}),/器械/)
 b.call('troop.muster',{teamIds:['1']})
 const r=a.call('rally.create',{...pt,teamId:'1'}).rally
 assert.equal(r.kind,'hunt');assert.equal(r.huntId,prey(e,pt).id)
 assert.equal(a.realm().rallies[r.id].marchIds.length,1,'狩猎不拉候补')
 const view=a.call('alliance.info').rallies.find((x:{id:string})=>x.id===r.id)
 assert.equal(view.kind,'hunt');assert.equal(view.hunt.id,prey(e,pt).id);assert.ok(view.size>0);assert.deepEqual(view.participants,[a.id])
 assert.equal(a.call('hunt.info').rallies.length,1);assert.equal(e.c.call('hunt.info').rallies.length,0)
 const before=troops(a),hp=prey(e,pt).hp
 land(e,r.id)
 assert.equal(a.realm().rallies[r.id],undefined)
 assert.ok(troops(a)<before,'真实战损');assert.ok(a.state().reports[0].title.startsWith('同盟狩猎'))
 assert.ok(!a.state().reports[0].sim)
 const x=prey(e,pt)
 assert.ok(x.hp<hp&&x.hp>0,'余血保留');assert.equal(x.hp,sum(x.waves.flatMap(v=>v.troops)))
 assert.deepEqual(x.joined,[a.id]);assert.equal(mails(a,'同盟狩猎奖励').length,0)
 assert.equal(a.state().lifetime.hunt,1)
})

test('同盟狩猎：不受集结人数与兵力上限；出发前可退出，发起者只能解散',t=>{
 const e=rivals(t),{a,b}=e,cap=cfg.war.rallyCap,troopCap=cfg.alliance.rally.troops
 t.after(()=>{cfg.war.rallyCap=cap;cfg.alliance.rally.troops=troopCap})
 cfg.war.rallyCap=1;(cfg.alliance.rally as {troops:number|null}).troops=1
 const pt=plant(e,a)
 const r=a.call('rally.create',{...pt,teamId:'1',wait:600}).rally
 b.call('rally.join',{rallyId:r.id,teamId:'1'})
 assert.equal(a.realm().rallies[r.id].marchIds.length,2)
 assert.throws(()=>a.call('rally.leave',{rallyId:r.id}),/解散/)
 b.call('rally.leave',{rallyId:r.id})
 assert.equal(a.realm().rallies[r.id].marchIds.length,1)
 assert.equal(values(b.realm().marches).filter(m=>m.playerId===b.id).length,0,'退出者的队伍留在城中')
 assert.throws(()=>e.c.call('rally.join',{rallyId:r.id,teamId:'1'}),/无法加入/,'他盟不得加入')
})

test('同盟狩猎：击杀后参与者得基础奖励、发起者另得一份，贡献入账；他队同一目标解散',t=>{
 const e=rivals(t),{a,b,c}=e
 const pt=plant(e,a,'normal',3)
 const T=tiers.get('normal')!
 const r=a.call('rally.create',{...pt,teamId:'1',wait:600}).rally
 b.call('rally.join',{rallyId:r.id,teamId:'1'})
 const o=c.call('rally.create',{...pt,teamId:'1',wait:3600}).rally
 const ledger=(p:Seat)=>e.a.realm().alliances[e.ids[0]].ledger[p.id]?.total??0
 const before=[ledger(a),ledger(b)]
 land(e,r.id)
 assert.equal(prey(e,pt),undefined,'已击杀')
 const [ma]=mails(a,'同盟狩猎奖励'),[mb]=mails(b,'同盟狩猎奖励')
 assert.ok(ma&&mb)
 assert.deepEqual(mb.rewards,T.rewards)
 const both={...T.rewards};for(const [k,n] of Object.entries(T.leader))both[k]=(both[k]??0)+n
 assert.deepEqual(ma.rewards,both)
 assert.equal(ledger(a)-before[0],T.contribution.base+T.contribution.leader);assert.equal(ledger(b)-before[1],T.contribution.base)
 assert.equal(c.realm().rallies[o.id],undefined);assert.equal(mails(c,'同盟狩猎已取消').length,1)
 assert.equal(mails(c,'同盟狩猎奖励').length,0)
})

test('同盟狩猎：换批时待发的解散、在途的折返，不损兵不发奖',t=>{
 const e=rivals(t),{a,c}=e
 const far=plant(e,a,'normal',undefined,6),pt=plant(e,c,'normal',undefined,6)
 const r=a.call('rally.create',{...far,teamId:'1'}).rally
 e.advance(e.a.realm().rallies[r.id].depart-e.now())
 const m=e.a.realm().marches[e.a.realm().rallies[r.id].marchIds[0]]
 assert.equal(m.status,'outbound')
 const before=troops(a)
 // 行至半途换批
 e.advance(Math.floor((m.end-m.start)/2));e.change(w=>{w.hunt.end=e.now()+1})
 const o=c.call('rally.create',{...pt,teamId:'1',wait:3600}).rally
 e.advance(1000)
 assert.equal(e.a.realm().rallies[r.id],undefined);assert.equal(e.a.realm().rallies[o.id],undefined)
 assert.equal(e.a.realm().marches[m.id].status,'returning')
 assert.equal(values(c.realm().marches).filter(x=>x.playerId===c.id).length,0)
 for(const p of [a,c])assert.equal(mails(p,'同盟狩猎已取消').length,1)
 e.advance(HOUR)
 assert.equal(troops(a),before);assert.equal(mails(a,'同盟狩猎奖励').length,0)
})

test('同盟狩猎：抵达的参与者都记狩猎，首队即击杀时后队也记；战报初始兵阶不被战损改动',t=>{
 const e=rivals(t),{a,b}=e
 const pt=plant(e,a,'normal',3)
 const r=a.call('rally.create',{...pt,teamId:'1',wait:600}).rally
 b.call('rally.join',{rallyId:r.id,teamId:'1'})
 land(e,r.id)
 assert.equal(prey(e,pt),undefined)
 for(const p of [a,b]){assert.equal(p.state().lifetime.hunt,1);assert.equal(p.state().weekly.rally,1)}
 assert.equal(mails(b,'同盟狩猎奖励').length,1)
 // 战损重的一仗：战报里各将兵阶之和仍等于初始兵力
 e.advance(HOUR)
 const big=plant(e,a,'chief',6000,6),s=a.call('rally.create',{...big,teamId:'1',wait:600}).rally
 land(e,s.id)
 const meta=a.state().reports.find(x=>x.title.startsWith('同盟狩猎'))!,rep=a.call('report.get',{reportId:meta.id}).report
 for(const u of rep.sides[0])assert.equal(sum(values(u.mix as Record<string,number>)),u.troops)
})

test('同盟狩猎：出发即撤回者不计集结任务与战功；途中有人被移出、只剩一人时集结照行',t=>{
 const e=rivals(t),{a,b,ids}=e
 const pt=plant(e,a,'chief',6000,6)
 let r=a.call('rally.create',{...pt,teamId:'1',wait:600}).rally
 e.advance(e.a.realm().rallies[r.id].depart-e.now())
 const m=values(a.realm().marches).find(x=>x.playerId===a.id)!
 assert.equal(m.status,'outbound')
 a.call('march.recall',{marchId:m.id});e.advance(HOUR)
 const x=a.realm().alliances[ids[0]]
 assert.equal(a.state().weekly.rally??0,0);assert.equal(x.shared.weekly.rally??0,0);assert.equal(x.ledger[a.id].feats?.rally??0,0)
 // 两人同行，途中一人离盟。新批开场再布怪，随机出生较远的队伍也能在换批前到达。
 e.advance(e.a.realm().hunt.end-e.now())
 const q=plant(e,a,'chief',6000,6)
 r=a.call('rally.create',{...q,teamId:'1',wait:600}).rally
 b.call('rally.join',{rallyId:r.id,teamId:'1'})
 e.advance(e.a.realm().rallies[r.id].depart-e.now())
 a.call('alliance.kick',{playerId:b.id})
 const left=e.a.realm().rallies[r.id];assert.ok(left,'集结未解散');assert.equal(left.marchIds.length,1)
 assert.ok(left.end<e.a.realm().hunt.end)
 e.advance(left.end-e.now())
 assert.ok(prey(e,q).hp<prey(e,q).max,'余下一人照常交战')
 assert.deepEqual(prey(e,q).joined,[a.id])
})

test('同盟狩猎：未击杀的参与奖励按配置发放，未定时不发',t=>{
 const e=rivals(t),{a}=e,old=H.onFail
 t.after(()=>{H.onFail=old});(H as {onFail:unknown}).onFail={speedups:1}
 const pt=plant(e,a,'chief',6000)
 const r=a.call('rally.create',{...pt,teamId:'1'}).rally
 land(e,r.id)
 assert.ok(prey(e,pt).hp>0)
 const [got]=mails(a,'同盟狩猎参与奖励');assert.deepEqual(got.rewards,{speedups:1})
 assert.equal(mails(a,'同盟狩猎奖励').length,0)
})

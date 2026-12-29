import test from 'node:test'
import assert from 'node:assert/strict'
import {DAY,cfg,values} from '../src/core/config.ts'
import {disc,distance,key,point} from '../src/core/hex.ts'
import {Context,type Push} from '../src/core/context.ts'
import {Game} from '../src/core/game.ts'
import {dayOf,helpJobs,refit,type Player} from '../src/core/model.ts'
import {warNote} from '../src/alliance/notice.ts'
import {capacity} from '../src/city/economy.ts'
import {army,battle} from '../src/battle/battle.ts'
import {subdue} from '../src/world/estate.ts'
import {rivals,setup,strong,team} from './support.ts'

// 全面排查所得缺陷，逐条防其复发
const HOUR=3600000,gate=cfg.map.cities.find(c=>c.kind==='gate')!,at=(c:{q:number,r:number})=>({q:c.q,r:c.r})
const near=(c:{q:number,r:number})=>disc(c,2).map(point).find(x=>distance(x,c)===1)!

test('满仓时退料、领奖与购买照数入账，征兵办成才计数',t=>{
 const env=setup(t,true),a=env.join('a');a.high();strong(env,a)
 const full=()=>{const p=a.state(),cap=capacity(p,a.realm());for(const k in p.resources)p.resources[k]=cap;env.db.put('player:'+a.id,p);return cap}
 let cap=full()
 const p=a.state();for(const k in p.troops)p.troops[k]=0;p.weekly={};env.db.put('player:'+a.id,p)
 let j=a.call('troop.train',{unit:'shield1',count:100}).player.queues[0];const cost=j.cost
 cap=full();a.call('city.cancel',{queueId:j.id})
 for(const [k,n] of Object.entries(cost) as [string,number][])assert.equal(a.state().resources[k],cap+n)
 assert.equal(a.state().weekly.trainCount??0,0)
 j=a.call('troop.train',{unit:'shield1',count:100}).player.queues[0];env.advance(j.end-env.now());assert.equal(a.state().weekly.trainCount,100)
 assert.throws(()=>a.call('troop.train',{unit:'shield01',count:10}),/未找到/)
 cap=full();a.call('shop.buy',{wareId:'market1'});assert.ok(a.state().resources.wood>cap)
})
test('旧档带前导零的兵并回本级；名战与百战台计数跨季补回；重置天赋不重复计数',t=>{
 const env=setup(t,true),a=env.join('a');a.high();const p=a.state()
 p.troops.shield02=30;p.troops.shield2=5;p.legends={legend1:3,legend2:1};p.tower=7;p.stats.legend=0;p.stats.tower=0
 refit(p,a.realm());assert.equal(p.troops.shield2,35);assert.equal('shield02' in p.troops,false);assert.equal(p.stats.legend,2);assert.equal(p.stats.tower,7)
 const heroId=Object.keys(p.heroes)[0],was=a.state().lifetime.talent??0
 for(let i=0;i<3;i++){a.call('hero.talent',{heroId,talentId:'valor'});a.call('hero.retalent',{heroId})}
 assert.equal(a.state().lifetime.talent,was+1)
})
test('在线时长不跨日；断线重连也发当日补给',t=>{
 const env=setup(t,true),a=env.join('a'),w=a.realm(),end=w.start+86400000
 env.advance(end-env.now()-59000);a.state();env.advance(60000);a.state()
 assert.ok(a.state().daily.online<=1.001)
 const n=a.state().mail.length;env.advance(86400000);env.game.request(null,'auth.resume',{token:a.auth.token})
 assert.equal(env.db.get<any>('player:'+a.id).mail.length,n+1)
})
test('换时间倍率不重开当日名额，日序不倒退',t=>{
 const env=setup(t,true,2),a=env.join('a');a.high();strong(env,a);a.call('recruit.draw',{count:1,free:true})
 const p=a.state();for(const k in p.buildings)p.buildings[k]=k==='keep'?12:5;env.db.put('player:'+a.id,p)
 a.call('city.upgrade',{building:'farm'})
 const now=env.now()+11*HOUR,g=new Game(env.db,{scale:1,guests:true,dev:true,now:()=>now})
 const x=(g.request(a.session,'state.get').data as any).player
 const y=(g.request(a.session,'state.get').data as any).player;assert.equal(x.day,y.day)
 assert.equal(a.realm().scale,1)
})
test('闪避不触发反击，阵亡者不再开阵，攻守皆无空放',()=>{
 const T=new Map(cfg.tactics.map(x=>[x.id,x])),open=cfg.tactics.filter(x=>x.mode==='open').slice(0,6),rip=cfg.tactics.filter(x=>x.mode==='riposte').slice(0,3)
 const side=(n:number)=>army({heroIds:['h10','h21','h11'],troops:[380,380,n],formation:'wedge',arms:['shield','bow','horse'],mix:[{1:380},{1:380},{1:n}],skills:[[open[0].id,rip[0].id],[open[1].id,rip[1].id],[open[2].id,rip[2].id]]} as any)
 for(let seed=0;seed<400;seed++){
  const b=battle([side(1),side(1)],seed),left=new Map<string,number>()
  for(const r of b.rounds){
   let last:typeof r.actions[number]|null=null
   for(const x of r.actions){
    if(left.get(x.actor)===0&&x.type==='open')assert.fail('阵亡仍开阵')
    if(x.type==='riposte'&&last&&last.type!=='riposte'){const hit:typeof x.targets[number]|undefined=last.targets.find((q:typeof x.targets[number])=>q.id===x.actor);assert.ok(!hit||!(hit.fx.includes('evade')&&!hit.damage&&!hit.shield)||T.get(last.tacticId??'')?.targets!==1)}
    for(const q of x.targets)left.set(q.id,q.troopsLeft)
    if(x.type!=='riposte')last=x
   }
  }
 }
})
test('一次攻关只完成一条军令；关隘失守后，自此处出发的定时队伍撤回',t=>{
 const env=rivals(t),{a,c,ids,advance,change,now}=env
 change(w=>{w.phase=1;w.alliances[ids[1]].cities.push(gate.id);w.cities[gate.id].allianceId=ids[1]})
 for(const s of [a,c]){const p=s.state();p.protectedUntil=0;env.db.put('player:'+s.id,p)}
 for(const type of cfg.war.orders.filter(o=>o.actions.includes('siege')).slice(0,2))a.call('order.issue',{type:type.id,...at(gate)})
 const g=c.call('march.start',{teamId:'1',action:'garrison',...at(gate)}).march;advance(g.end-now())
 const s=c.call('march.start',{teamId:'1',action:'scout',...near(gate),arrive:now()+9*HOUR}).march
 const m=a.call('march.start',{teamId:'1',action:'siege',...at(gate)}).march
 change(w=>{Object.assign(w.cities[gate.id],{hp:1,at:m.end,broken:gate.waves.length,brokenAt:m.end})});advance(m.end-now())
 const w=a.realm();assert.equal(w.cities[gate.id].allianceId,ids[0]);assert.equal(w.alliances[ids[0]].orders.filter(o=>o.done.includes(a.id)).length,1)
 assert.ok(w.marches[s.id].hush);advance(s.start-now()+1)
 const x=a.realm().marches[s.id];assert.equal(x.status,'returning');assert.deepEqual(x.to,c.state().home)
})
test('坚守期间定时队伍不出城；盟主可移出在外的成员，其队伍回家，客军亦撤',t=>{
 const env=rivals(t),{a,b,ids,advance,now}=env
 a.call('city.brace');const s=a.call('march.start',{teamId:'1',action:'scout',...env.free(a.state().home!,2,5),arrive:now()+2*HOUR}).march
 advance(s.start-now()+1);assert.equal(a.realm().marches[s.id],undefined);advance(12*HOUR)
 const g=a.call('march.start',{teamId:'1',action:'garrison',...b.state().home!}).march;advance(g.end-now())
 const h=b.call('march.start',{teamId:'1',action:'garrison',...a.state().home!}).march;advance(h.end-now())
 a.call('alliance.kick',{playerId:b.id});const w=a.realm()
 assert.equal(w.alliances[ids[0]].roles[b.id],undefined)
 for(const m of values(w.marches))assert.equal(m.status,'returning')
 advance(24*HOUR);assert.equal(values(a.realm().marches).length,0)
})
test('掠夺不凭空损耗；宗主注销后臣服解除，好友与私信一并清理',t=>{
 const env=rivals(t),{a,b,c,d,db,now}=env
 const cap=capacity(a.state(),a.realm());for(const s of [a,c]){const p=s.state();for(const k in p.resources)p.resources[k]=cap;db.put('player:'+s.id,p)}
 const run=(x:typeof a,y:typeof a)=>{const ctx=new Context(db,a.realm(),now());subdue(ctx,ctx.player(x.id),ctx.player(y.id));ctx.flush()}
 run(a,c);assert.equal(c.state().resources.food,cap)
 a.call('friend.add',{playerId:d.id});a.call('player.block',{playerId:d.id});c.call('alliance.kick',{playerId:d.id})
 run(d,b);assert.equal(b.state().vassal?.by,d.id);d.call('account.erase',{name:d.state().name})
 assert.equal(b.state().vassal,null);assert.deepEqual([a.state().friends,a.state().blocked],[[],[]])
})
test('重复签发、指派同一军令不刷领命次数',t=>{
 const {a,b,free}=rivals(t),pt=free(a.state().home!,2,4),was=b.state().stats.heed??0
 for(let i=0;i<4;i++){const o=a.call('order.issue',{type:cfg.war.orders[0].id,...at(pt),members:[a.id,b.id]}).alliance.orders[0];a.call('order.cancel',{orderId:o.id})}
 assert.equal(b.state().stats.heed,was+1);assert.equal(a.state().stats.heed??0,0)
})
test('解散作战组连同其军令一并撤回；空收取不计日常',t=>{
 const {a,b,free}=rivals(t),pt=free(a.state().home!,2,4)
 const g=a.call('group.save',{name:'前军',members:[b.id],leader:b.id}).alliance.groups[0]
 a.call('order.issue',{type:cfg.war.orders[0].id,...at(pt),group:g.id})
 assert.equal(a.call('group.remove',{groupId:g.id}).alliance.orders.length,0)
 a.call('city.collect');const n=a.state().daily.collect??0;a.call('city.collect');assert.equal(a.state().daily.collect??0,n)
})
test('踢人后客军撤净，采集地块改标敌我；只向看得见的人推送',t=>{
 const env=rivals(t),{a,b,c,advance,now}=env
 const g=a.call('march.start',{teamId:'1',action:'garrison',...b.state().home!}).march;advance(g.end-now())
 a.call('march.start',{teamId:'1',action:'scout',...env.free(b.state().home!,2,5),arrive:now()+5*HOUR})
 const w0=b.realm(),spot=Object.keys(w0.nodes).map(k=>{const [q,r]=k.split(',').map(Number);return {q,r}}).sort((x,y)=>distance(x,b.state().home!)-distance(y,b.state().home!))[0]
 a.call('map.view',{...spot,radius:3})
 const sent:any[]=[];env.game.send=x=>{sent.push(structuredClone(x))}
 const m=b.call('march.start',{teamId:'1',action:'gather',...spot}).march;advance(m.end-now())
 const seen=(id:string)=>sent.filter(x=>x.push==='map.update'&&x.data.node?.playerId===b.id&&x.to.includes(id)).at(-1)?.data.node
 assert.equal(seen(a.id)?.ally,true);assert.equal(seen(c.id),undefined)
 a.call('alliance.kick',{playerId:b.id});assert.equal(seen(a.id)?.ally,undefined)
 assert.ok(values(a.realm().marches).filter(x=>x.playerId===a.id).every(x=>x.status==='returning'))
})
test('旧队列照旧结算；久离后零点登录不计在线；组外成员不可受指派',t=>{
 const env=rivals(t),{a,b,free,advance}=env,p=b.state();p.queues.push({id:'old',kind:'train',camp:'shield',target:['shield01'],count:100,cost:{},start:env.now(),end:env.now()+1000,helpers:[]} as any)
 const had=p.troops.shield1??0,n=p.stats.trainCount??0;env.db.put('player:'+b.id,p);advance(2000)
 assert.equal(b.state().troops.shield1,had+100);assert.equal(b.state().stats.trainCount??0,n)
 const g=a.call('group.save',{name:'前军',members:[a.id],leader:a.id}).alliance.groups[0]
 assert.throws(()=>a.call('order.issue',{type:cfg.war.orders[0].id,...free(a.state().home!,2,4),group:g.id,members:[b.id]}),/本组/)
 const w=a.realm();advance(w.start+(Math.floor((env.now()-w.start)*w.scale/86400000)+1)*86400000/w.scale+30000-env.now());assert.equal(a.state().daily.online??0,0)
})

// ---- 同盟 V1.2 复审 ----
const A=cfg.alliance
test('复审 H01：仓库分得之物再捐回，抵掉的部分不得贡献、经验与任务进度；跨成员同样',t=>{
 const env=rivals(t),{a,b,ids}=env,x=()=>a.realm().alliances[ids[0]]
 env.change(w=>{Object.assign(w.alliances[ids[0]].stores,{wood:9000,iron:9000})})
 const exp=x().exp
 a.call('alliance.grant',{playerId:a.id,goods:{coin:300}})
 a.call('alliance.donate',{kind:'coin'})
 assert.equal(x().ledger[a.id].total,0);assert.equal(x().exp,exp);assert.equal(a.state().daily.donate??0,0);assert.equal(x().shared.daily.donate??0,0)
 assert.equal(x().ledger[a.id].drawn?.coin??0,0,'已抵清')
 a.call('alliance.donate',{kind:'coin'})
 assert.equal(x().ledger[a.id].total,A.donate.coin.points);assert.equal(x().exp,exp+A.donate.coin.points*A.contribution.exp)
 // 分一半给他人，再捐：只算净投入那一半
 a.call('alliance.grant',{playerId:b.id,goods:{wood:1000}})
 b.call('alliance.donate',{kind:'wood'})
 assert.equal(x().ledger[b.id].total,Math.round(A.donate.wood.points/2))
 // 科技与城建捐献同样先抵
 a.call('alliance.grant',{playerId:b.id,goods:{iron:2000}})
 const was=x().ledger[b.id].total,days=b.state().daily.donate
 b.call('alliance.study',{techId:'force',kind:'iron'})
 assert.equal(x().ledger[b.id].total,was);assert.equal(b.state().daily.donate,days);assert.equal(x().shared.daily.study??0,0)
 assert.equal(x().study.force.iron,2000,'物资照收')
})

test('复审 H02：零交战的盟战不发贡献；只给本场实际交战者，平局按 draw',t=>{
 const env=rivals(t),{a,b,c,d,ids,advance,change,now}=env
 const total=(i:number,id:string)=>a.realm().alliances[ids[i]].ledger[id]?.total??0
 change(w=>{w.wars=[{id:'w1',a:ids[0],b:ids[1],by:a.id,start:now(),end:now()+HOUR,score:{}}]})
 advance(HOUR+1000)
 for(const [i,p] of [[0,a],[0,b],[1,c],[1,d]] as const)assert.equal(total(i,p.id),0)
 assert.ok(a.state().mail.some(m=>m.title==='盟战结束'))
 // 真打一场：a 攻 c 的主城
 change(w=>{w.phase=2;w.wars=[{id:'w2',a:ids[0],b:ids[1],by:a.id,start:now(),end:now()+6*HOUR,score:{}}];for(const id of Object.keys(w.roster))w.roster[id].shield=0})
 for(const s of [a,c]){const p=s.state();p.protectedUntil=0;env.db.put('player:'+s.id,p)}
 const m=a.call('march.start',{teamId:'1',action:'siege',...c.state().home!}).march
 advance(m.end-m.start+1000)
 const war=a.realm().wars[0];assert.ok(war.fought?.[ids[0]]?.includes(a.id)&&war.fought?.[ids[1]]?.includes(c.id))
 change(w=>{w.wars[0].score={}})
 advance(6*HOUR)
 assert.equal(total(0,a.id),A.contribution.war.draw);assert.equal(total(1,c.id),A.contribution.war.draw)
 assert.equal(total(0,b.id),0);assert.equal(total(1,d.id),0)
})

test('复审 M01：作战任务在行动生效后方计，驻防目标已离盟则不得',t=>{
 const env=rivals(t),{a,b,d,ids,advance}=env
 d.call('alliance.leave');d.call('alliance.apply',{allianceId:ids[0]});a.call('alliance.approve',{playerId:d.id})
 a.call('order.issue',{type:'support',...d.state().home!,members:[b.id]})
 const m=b.call('march.start',{...d.state().home!,teamId:'1',action:'garrison'}).march
 a.call('alliance.kick',{playerId:d.id})
 advance(m.end-m.start+1000)
 const x=a.realm().alliances[ids[0]]
 assert.equal(x.ledger[b.id].total,0);assert.deepEqual(x.orders[0].done,[])
})

test('复审 M02：援助贡献在日界按当日净送出结算，往返倒手不得',t=>{
 const env=rivals(t),{a,b,ids,advance,db}=env
 const rich=()=>{for(const s of [a,b]){const p=s.state();p.resources.wood=50000;db.put('player:'+s.id,p)}}
 const send=(x:typeof a,y:typeof a,n:number)=>{const m=x.call('march.start',{teamId:'1',action:'aid',...y.state().home!,goods:{wood:n}}).march;advance(2*(m.end-m.start)+1000)}
 const total=(s:typeof a)=>a.realm().alliances[ids[0]].ledger[s.id]?.total??0
 const day=()=>{const w=a.realm();advance(w.start+dayOf(w,env.now())*DAY-env.now()+1000);a.state();b.state()}
 rich();send(a,b,9000)
 assert.equal(total(a),0,'不即时发')
 send(b,a,9000);day()
 assert.equal(total(a),0);assert.equal(total(b),0)
 rich();send(a,b,5000);day()
 assert.equal(total(a),5);assert.equal(total(b),0)
 assert.equal(a.call('alliance.purse').rows[0].kind,'aid')
})

test('复审 R07 与 R11：旧档募齐未开工的科技自行开工；同盟工事受袭与被毁记战争通知',t=>{
 const env=rivals(t),{a,c,ids,advance,change,free}=env
 change(w=>{w.alliances[ids[0]].study.force={...A.techs.find(x=>x.id==='force')!.cost}})
 advance(HOUR) // 下一次醒来时补开
 assert.ok(a.realm().alliances[ids[0]].research.force);assert.equal(a.realm().alliances[ids[0]].study.force,undefined)
 const front=free(a.state().home!,2,5)
 change(w=>{w.builds[key(front)]={...front,id:'f',kind:'fort',allianceId:ids[0],by:a.id,start:0,end:0,hp:1e9}})
 c.call('team.save',{...team,troops:[1500,1500,1500]})
 let m=c.call('march.start',{teamId:'1',action:'raze',...front}).march;advance(m.end-m.start+1000)
 const notes=()=>a.call('alliance.notices').notices.filter((n:any)=>n.kind==='war')
 assert.equal(notes().length,1);assert.deepEqual(notes()[0].pos,{q:front.q,r:front.r})
 advance(2*HOUR);change(w=>{w.builds[key(front)].hp=1})
 const p=c.state();for(const h of values(p.heroes))delete h.rest;env.db.put('player:'+c.id,p)
 m=c.call('march.start',{teamId:'1',action:'raze',...front}).march;advance(m.end-m.start+1000)
 assert.equal(a.realm().builds[key(front)],undefined)
 assert.ok(notes().length>=2)
})

test('复审：战争通知 warRepeat 分钟内同文同地只记一次，过时再记',t=>{
 const env=rivals(t),{a,ids,advance}=env,pos=a.state().home!
 const say=()=>{const w=a.realm(),c=new Context(env.db,w,env.now());warNote(c,w.alliances[ids[0]],'敌军来犯。',pos);c.flush()}
 const war=()=>a.call('alliance.notices').notices.filter((n:any)=>n.kind==='war').length
 say();say();assert.equal(war(),1)
 advance(A.warRepeat*60000-2000);say();assert.equal(war(),1)
 advance(3000);say();assert.equal(war(),2)
})

test('攻城集结：前队攻下后，未参战后队不获个人占城奖励',t=>{
 const e=rivals(t),{a,b,ids,advance,now,change}=e
 const city=cfg.map.cities.find(x=>x.tier===1&&x.kind==='city')!
 change(w=>{w.phase=2;const s=w.cities[city.id];s.allianceId=null;s.hp=1;s.broken=city.waves.length;s.brokenAt=now()})
 const target={q:city.q,r:city.r}
 const rally=a.call('rally.create',{...target,teamId:'1',engine:'none',wait:120}).rally
 b.call('rally.join',{rallyId:rally.id,teamId:'1'})
 advance(120000);advance(a.realm().rallies[rally.id].end-now())
 assert.equal(a.realm().cities[city.id].allianceId,ids[0])
 assert.equal(a.state().stats.capture,1)
 assert.equal(b.state().stats.capture??0,0)
 assert.ok(b.state().mail.some(m=>m.title==='城池已攻下'&&m.text.includes('未参战')),JSON.stringify(b.state().mail.map(m=>[m.title,m.text])))
 const alliance=a.realm().alliances[ids[0]],rear=alliance.ledger[b.id]
 assert.deepEqual([rear?.total??0,rear?.balance??0,rear?.feats?.capture??0,rear?.now?.capture??0,b.state().merit,b.state().lifetime.capture??0],[0,0,0,0,0,0])
 assert.equal(alliance.ledger[a.id].feats?.capture,1)
 assert.ok(alliance.score.first>0)
})

test('外显：空背包不能佩戴或卸下，永久必须有键，普通请求清掉过期和无权佩戴',t=>{
 const {join,db,game,now}=setup(t),a=join('a')
 const info=a.call('cosmetic.info')
 assert.equal(info.items.length,11)
 for(const x of info.items){
  assert.equal(x.owned,false);assert.equal(x.worn,false)
  for(const op of ['wear','remove'])assert.throws(()=>a.call('cosmetic.'+op,{id:x.id}),/尚未获得/)
 }
 const p=a.state(),permanent='title_season_champion'
 p.titles[permanent]=0;p.title='title_boss_corner'
 p.frame='frame_boss_center';p.frames[p.frame]=now()
 db.put('player:'+a.id,p)
 const seen:string[]=[]
 game.send=x=>seen.push(x.push)
 const out=a.call('state.get').player
 assert.deepEqual([out.title,out.frame,out.frames],['','',{}])
 assert.equal(seen.filter(x=>x==='cosmetic.update').length,1)
 assert.deepEqual(a.call('cosmetic.info').items.filter((x:any)=>x.owned).map((x:any)=>x.id),[permanent])
 assert.equal(a.call('cosmetic.wear',{id:permanent}).title,permanent)
 assert.equal(a.call('cosmetic.remove',{id:permanent}).title,'')
 assert.throws(()=>a.call('cosmetic.wear',{id:permanent,until:0}))
})

test('外显：空旧档反复迁移、已有外显重建到期队列，注销彻底清理',t=>{
 const {join,db,now}=setup(t),a=join('a'),p=a.state(),w=a.realm()
 for(const key of ['titles','frames','title','frame'])Reflect.deleteProperty(p,key)
 refit(p,w);refit(p,w)
 assert.deepEqual([p.titles,p.frames,p.title,p.frame],[{}, {},'',''])
 p.title='title_boss_corner';p.titles[p.title]=now()+1000
 p.frame='frame_season_champion';p.frames[p.frame]=0
 db.put('player:'+p.id,p)
 Reflect.deleteProperty(w,'cosmeticDue')
 w.boss.awarded={[p.id]:[p.title]}
 db.put('realm:'+w.id,w)
 new Game(db,{now});new Game(db,{now})
 assert.deepEqual(a.realm().cosmeticDue,[{id:p.id,at:now()+1000}])
 assert.equal(a.realm().roster[p.id].frameUntil,0)
 a.call('account.erase',{name:p.name})
 assert.equal(db.get('player:'+p.id),undefined)
 const done=a.realm()
 assert.deepEqual(done.cosmeticDue,[]);assert.ok(!done.roster[p.id]&&!done.boss.awarded?.[p.id])
})
test('互助请求标明本人是否已助、次数是否已满，重登后仍知',t=>{
 const {a,b,change}=rivals(t);a.call('troop.promote',{from:'horse1',unit:'horse3',count:900});a.call('alliance.ask',{queueId:a.state().queues[0].id})
 const q=()=>b.call('alliance.info').requests.find((x:{playerId:string})=>x.playerId===a.id)
 assert.deepEqual([q().helped,q().full,'helpers' in q()],[false,false,false])
 b.call('alliance.help',{playerId:a.id,queueId:q().queueId});assert.equal(q().helped,true)
 const p=a.state();p.queues[0].helpers=Array.from({length:99},(_,i)=>'x'+i);change(w=>{w.roster[a.id].help=helpJobs(p)})
 assert.deepEqual([q().helped,q().full],[false,true])
})
test('互助须先求助；一键帮助一次帮完，求助与受助只推给同盟',t=>{
 const {a,b,c,ids,game,change,db}=rivals(t),sent:Push[]=[]
 game.send=x=>{if(x.push==='alliance.pleas')sent.push(x)}
 const list=()=>b.call('alliance.info').requests as {playerId:string,queueId:string,helped:boolean}[]
 const low=db.get<Player>('player:'+a.id)!;low.buildings.farm=low.buildings.forest=5;db.put('player:'+a.id,low)
 a.call('city.upgrade',{building:'farm'});a.call('troop.promote',{from:'horse1',unit:'horse3',count:900})
 const [farm,horse]=a.state().queues
 assert.equal(farm.asked,false);assert.equal(list().length,0)
 assert.throws(()=>b.call('alliance.help',{playerId:a.id,queueId:farm.id}),/已帮助/)
 assert.equal(b.call('alliance.helpAll').count,0)
 a.call('alliance.ask',{queueId:farm.id});assert.throws(()=>a.call('alliance.ask',{queueId:farm.id}),/已求助/)
 assert.deepEqual(sent.map(x=>x.to.includes(b.id)&&!x.to.includes(c.id)),[true])
 assert.deepEqual(list().map(x=>x.queueId),[farm.id])
 a.call('alliance.ask',{queueId:horse.id})
 const before=a.state().queues.map(j=>j.end),r=b.call('alliance.helpAll')
 assert.equal(r.count,2);assert.ok(r.requests.every((x:{helped:boolean})=>x.helped));assert.equal(b.state().daily.help,2)
 assert.equal(a.realm().alliances[ids[0]].deeds.help,2)
 a.state().queues.forEach((j,i)=>assert.ok(j.end<before[i]))
 assert.equal(b.call('alliance.helpAll').count,0);assert.equal(a.call('alliance.helpAll').count,0)
 // 训练不可求助；旧档没有 asked 的队列照旧可帮
 const thin=a.state();thin.teams={};thin.troops={};db.put('player:'+a.id,thin)
 a.call('troop.train',{unit:'bow1',count:10});const drill=a.state().queues.find(j=>j.kind==='train')!
 assert.throws(()=>a.call('alliance.ask',{queueId:drill.id}))
 const p=a.state(),j=p.queues.find(x=>x.id===horse.id)!;delete j.asked;j.helpers=[];db.put('player:'+a.id,p);change(w=>{w.roster[a.id].help=helpJobs(p)})
 assert.equal(b.call('alliance.helpAll').count,1)
})

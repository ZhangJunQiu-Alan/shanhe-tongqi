import test from 'node:test'
import assert from 'node:assert/strict'
import {byId,cfg,resources,sum,values,type Data} from '../src/core/config.ts'
import {distance,index,key,point,type Point} from '../src/core/hex.ts'
import {capacity,production} from '../src/city/economy.ts'
import {vigor} from '../src/heroes/heroes.ts'
import {landing,wallMax,wallNow} from '../src/world/estate.ts'
import {refit,type March,type Player} from '../src/core/model.ts'
import {rivals,setup,team,type Seat} from './support.ts'

const HOUR=3600000,T=cfg.war.truce
type Env={db:ReturnType<typeof rivals>['db']}
const tile=(p:Point)=>cfg.map.tiles[index(p)]
const edit=(e:Env,p:Seat,f:(s:Player)=>void)=>{const s=p.state();f(s);e.db.put('player:'+p.id,s)}
const ALL=Object.fromEntries(cfg.items.map(x=>[x.id,20]))
// 固定城址并解除初始保护。
function field(t:Parameters<typeof rivals>[0]){
 const e=rivals(t),{a,b,c,d}=e
 const home=point(48),foe=point(53),side=point(447)
 const seats=[[a,home],[c,foe],[b,side],[d,point(452)]] as const
 e.change(w=>{w.homes=Object.fromEntries(seats.map(([p,x])=>[key(x),p.id]));w.nodes={};w.camps={};w.phase=1;w.start-=9*24*HOUR})
 for(const [p,x] of seats)edit(e,p,s=>{s.home=x;s.protectedUntil=0;s.bag={...ALL};for(const h of values(s.heroes))delete h.rest})
 for(const p of [a,c])p.call('team.save',{...team,troops:[1500,1500,1500]})
 const use=(p:Seat,itemId:string,d:Data={})=>p.call('item.use',{itemId,...d}),bag=(p:Seat,id:string)=>p.state().bag[id]??0
 const go=(p:Seat,action:string,at:Point,more:Data={})=>p.call('march.start',{teamId:'1',action,...at,...more}).march as March
 const land=(m:March)=>e.advance(m.end-e.now()),of=(p:Seat)=>values(p.realm().marches).filter(m=>m.playerId===p.id)
 return {...e,home,foe,side,use,bag,go,land,of}
}
const last=(p:Seat)=>p.state().mail[0]

test('行囊：旧档补齐，新人有礼，所得入囊，换季不失',t=>{
 const e=setup(t,true),a=e.join('items-a'),s=a.state()
 const old=JSON.parse(JSON.stringify(s));for(const k of ['bag','buffs','shield','truceAt'])delete old[k]
 const p=refit(old,a.realm());assert.deepEqual([p.buffs,p.shield,p.truceAt,p.bag.rename,p.bag.truce8],[{},null,0,1,1])
 assert.equal(sum(values(s.bag)),0)
 a.call('mail.claim',{mailId:s.mail.find(m=>m.title==='欢迎补给')!.id});assert.deepEqual(a.state().bag,{...Object.fromEntries(cfg.items.filter(x=>x.resource).map(x=>[x.id,20])),truce8:1,move_wild:1,haste:2})
 a.call('dev.grant',{items:{haste:3}});assert.equal(a.state().bag.haste,5)
 // 所有奖励里的物件都有名有主
 const known=new Set([...resources,...Object.keys(s.items),...cfg.items.map(x=>x.id)])
 for(const x of [...cfg.daily.chests,...cfg.daily.sign,...cfg.weekly,...cfg.pass.levels,...cfg.achievements,...cfg.trends,...cfg.war.valor,...cfg.events.flatMap(x=>x.tiers)])for(const k of Object.keys(x.rewards))assert.ok(known.has(k),k)
 for(const x of cfg.shops.wares)for(const k of Object.keys(x.gives))assert.ok(known.has(k),k)
 for(const x of cfg.war.camps)for(const k of Object.keys(x.loot))assert.ok(known.has(k),k)
 e.advance(cfg.season.days*24*HOUR+1);assert.equal(a.state().season,2);assert.equal(a.state().bag.haste,5)
})
test('防漏洞：没有、负数、零、小数、过多、重复提交与错用他物',t=>{
 const e=field(t),{a,use,bag}=e
 for(const count of [-1,0,1.5,100,1e9,'2',null])assert.throws(()=>use(a,'stamina',{count}))
 assert.throws(()=>use(a,'nothing'));assert.throws(()=>use(a,'__proto__'));assert.throws(()=>use(a,'truce8',{count:2}),/该道具每次只能使用 1 个/)
 assert.throws(()=>use(a,'haste',{count:2,marchId:'x'}),/该道具每次只能使用 1 个/)
 assert.equal(bag(a,'stamina'),20)
 // 一份之物，连发两次只成一次
 edit(e,a,s=>{s.bag={yield:1,chest_food:2};s.resources.food=0})
 use(a,'yield');assert.throws(()=>use(a,'yield'),/该道具数量不足/);assert.equal(a.state().bag.yield,undefined)
 assert.throws(()=>use(a,'chest_food',{count:3}),/该道具数量不足/);assert.equal(bag(a,'chest_food'),2)
 // 用不成便不扣
 assert.throws(()=>use(a,'stamina'),/该道具数量不足/);edit(e,a,s=>{s.bag={stamina:3}});assert.throws(()=>use(a,'stamina'),/体力已满/);assert.equal(bag(a,'stamina'),3)
})
test('免战：主城不可攻打、侦察，图上可见，主动进犯即落牌',t=>{
 const e=field(t),{a,c,d,foe,use,bag,go,advance,now}=e
 use(c,'truce8');const until=c.state().shield!.until
 assert.equal(until,now()+8*HOUR);assert.equal(c.state().protectedUntil,until);assert.equal(bag(c,'truce8'),19)
 const seen=a.call('map.view',{...foe,radius:1}).tiles;assert.equal(seen.find((x:Point)=>key(x)===key(foe)).shield,until);assert.ok(seen.filter((x:Point)=>key(x)!==key(foe)).every((x:{shield:number})=>x.shield===0))
 for(const action of ['siege','scout'])assert.throws(()=>go(a,action,foe),/对方处于免战状态/)
 // 免战不等于新手：体力照旧
 assert.equal(c.call('march.plan',{...e.home,teamId:'1'}).cost,cfg.rules.vigor.cost)
 // 驻守盟友不解除保护。
 const m=go(c,'garrison',d.state().home!);assert.ok(c.state().shield);c.call('march.recall',{marchId:m.id});advance(HOUR)
 // 侦察他人，牌即落下
 const s=go(c,'scout',e.home);assert.equal(c.state().shield,null);assert.ok(c.state().protectedUntil<=now())
 assert.equal(a.call('map.view',{...foe,radius:0}).tiles[0].shield,0)
 assert.throws(()=>use(c,'truce8'),/有队伍正在进攻或侦察，无法开启免战/)
 e.land(s);advance(HOUR);use(c,'truce8')
 // 进犯：牌落，且须歇一阵
 const x=go(c,'siege',e.home);assert.equal(c.state().shield,null)
 assert.throws(()=>use(c,'truce8'),/有队伍正在进攻或侦察，无法开启免战/);c.call('march.recall',{marchId:x.id})
 assert.throws(()=>use(c,'truce8'),/刚经历战斗或免战刚结束，暂无法开启免战/);assert.equal(bag(c,'truce8'),18)
 advance(T.feud*HOUR);use(c,'truce8')
})
test('免战：来犯在途则抵达时折返，斥候亦然，来信说明',t=>{
 const e=field(t),{a,c,foe,use,go,land,advance}=e
 let m=go(a,'siege',foe)
 const troops=a.state().teams['1'].troops
  use(c,'truce24');land(m);assert.equal(last(a).title,'免战中');assert.equal(c.state().wall.hp,-1);assert.deepEqual(a.state().teams['1'].troops,troops);assert.equal(a.state().reports.length,0);advance(HOUR)
 edit(e,c,s=>{s.shield=null;s.protectedUntil=0})
 m=go(a,'scout',foe);use(c,'truce24');land(m);assert.equal(last(a).title,'免战中')
})
test('免战：可续而有上限，止息后须歇，失城后亦须歇',t=>{
 const e=field(t),{c,use,advance,now}=e
 use(c,'truce72');const {from,until}=c.state().shield!
 use(c,'truce24');assert.deepEqual(c.state().shield,{from,until:until+24*HOUR})
 assert.throws(()=>use(c,'truce8'),/连续免战/)
 advance(90*HOUR);assert.throws(()=>use(c,'truce8'),/连续免战/)
 advance(6*HOUR+1);assert.equal(c.state().shield,null);assert.throws(()=>use(c,'truce8'),/刚经历战斗或免战刚结束，暂无法开启免战/)
 advance(T.rest*HOUR);use(c,'truce8');assert.equal(c.state().shield!.from,now())
 // 新手保护未尽时挂牌，接在其后，期间仍算新手
 const d=e.d;edit(e,d,s=>{s.protectedUntil=now()+5*HOUR});use(d,'truce8')
 assert.deepEqual(d.state().shield,{from:now()+5*HOUR,until:now()+13*HOUR});assert.equal(d.call('march.plan',e.home).cost,cfg.rules.vigor.rookie)
 advance(6*HOUR);assert.equal(d.call('march.plan',e.home).cost,cfg.rules.vigor.cost)
 // 主城失守
 const a=e.a;edit(e,c,s=>{s.shield=null;s.protectedUntil=0;s.truceAt=0;s.wall={hp:1,at:now()};for(const k in s.troops)s.troops[k]=0;s.teams={}})
 e.land(e.go(a,'siege',e.foe));assert.ok(c.state().vassal);assert.throws(()=>use(c,'truce8'),/刚经历战斗或免战刚结束，暂无法开启免战/);advance(T.fall*HOUR);use(c,'truce8')
 // 攻方也须歇
 assert.ok(a.state().truceAt>now()-T.fall*HOUR)
})
test('免战：宣战期内只护主城；集结攻人即落牌，候补不会被强拉落牌',t=>{
 const e=field(t),{a,b,c,d,foe,use,go,advance,now}=e
 e.change(w=>{w.wars.push({id:'w',a:e.ids[0],b:e.ids[1],by:e.ids[0],start:now(),end:now()+48*HOUR,score:{}})})
 use(c,'truce24');assert.throws(()=>go(a,'siege',foe),/对方处于免战状态/);assert.throws(()=>go(a,'scout',foe),/对方处于免战状态/)
 // 中立城池的集结不受影响
 for(const p of [a,b]){edit(e,p,s=>{s.truceAt=0;for(const h of values(s.heroes))delete h.rest;for(const k in s.troops)s.troops[k]=9000});p.call('team.save',{...team,troops:[1500,1500,1500]})}
 use(a,'truce8');use(b,'truce8')
 const city=cfg.map.cities.filter(x=>x.kind==='city'&&x.tier===1&&tile(x).region===1)[0]
 a.call('rally.create',{q:city.q,r:city.r,teamId:'1'});assert.ok(a.state().shield)
 a.call('march.recall',{marchId:e.of(a)[0].id});advance(HOUR)
 // 对玩家的集结：发起者落牌，挂着牌的候补不动
 edit(e,d,s=>{s.protectedUntil=0});b.call('troop.muster',{teamIds:['1']})
 edit(e,c,s=>{s.shield=null;s.protectedUntil=0})
 const r=a.call('rally.create',{...foe,teamId:'1'}).rally;assert.equal(a.state().shield,null);assert.ok(b.state().shield);assert.equal(e.of(b).length,0)
 b.call('rally.join',{rallyId:r.id,teamId:'1'});assert.equal(b.state().shield,null)
 assert.throws(()=>use(b,'truce8'),/有队伍正在进攻或侦察，无法开启免战/)
})
test('迁城：寻野、依盟、定址；空地可选，旧址腾空',t=>{
 const e=field(t),{a,b,c,home,use,bag,advance,go,now}=e
 const at=(p:Seat)=>p.state().home!,one=(p:Seat)=>values(p.realm().homes).filter(id=>id===p.id).length
 use(a,'move_wild');const wild=at(a)
 assert.notDeepEqual(wild,home);assert.equal(tile(wild).region,tile(home).region)
 assert.equal(a.realm().homes[key(home)],undefined);assert.equal(one(a),1);assert.equal(a.state().moved,0)
 use(a,'truce8')
 use(a,'move_ally',at(b));assert.ok(distance(at(a),at(b))<=cfg.war.relocate.near)
 assert.equal(a.call('map.view',{...at(a),radius:0}).tiles[0].shield,a.state().shield!.until)
 assert.deepEqual(a.call('map.view',{...wild,radius:0}).tiles,[])
 assert.throws(()=>use(a,'move_ally',at(c)),/并非盟友/);assert.equal(bag(a,'move_ally'),19)
 const w=a.realm(),go_=point(cfg.map.tiles.findIndex((x,i)=>x.region===5&&x.level>=4&&x.terrain==='mountain'&&!landing(w,point(i))))
 for(const x of [at(c),cfg.map.cities[0]]){const {q,r}=x;assert.throws(()=>use(a,'move_any',{q,r}),/请选择空地/)}
 assert.throws(()=>use(a,'move_any'),/地图上选择/);assert.throws(()=>use(a,'move_any',{q:9999,r:0}));assert.equal(bag(a,'move_any'),20)
 const plan=a.call('item.plan',{itemId:'move_any',...go_});assert.deepEqual([plan.stuck,plan.why,plan.to],[null,null,go_])
 use(a,'move_any',go_);assert.deepEqual(at(a),go_);assert.equal(one(a),1)
 const m=go(a,'scout',e.side)
 assert.throws(()=>use(a,'move_wild'),/召回全部队伍/);a.call('march.recall',{marchId:m.id});advance(24*HOUR)
 edit(e,a,s=>{s.vassal={by:c.id,allianceId:null,name:'x',until:now()+HOUR}});assert.throws(()=>use(a,'move_wild'),/臣服/);assert.match(a.call('item.plan',{itemId:'move_wild'}).stuck,/臣服/)
 edit(e,a,s=>{s.vassal=null;s.protectedUntil=0;s.shield=null})
 go(c,'siege',at(a));assert.throws(()=>use(a,'move_wild'),/敌军已在途中/)
})
test('急行：余程减半、至多三次；他人之队、集结、驻扎、未动身皆不可',t=>{
 const e=field(t),{a,b,c,foe,side,use,bag,go,advance,now}=e
 let m=go(a,'siege',foe);const total=m.end-m.start;advance(Math.floor(total/2))
 const before=(now()-m.start)/(m.end-m.start);m=use(a,'haste',{marchId:m.id}).march
 assert.ok(Math.abs(m.end-now()-total/4)<=2);assert.ok(Math.abs((now()-m.start)/(m.end-m.start)-before)<.001);assert.ok(m.path!.length>1)
 assert.throws(()=>use(c,'haste',{marchId:m.id}),/不是你的队伍/);assert.throws(()=>use(c,'recall',{marchId:m.id}),/不是你的队伍/);assert.throws(()=>use(a,'haste',{marchId:'无'}));assert.throws(()=>use(a,'haste'))
 use(a,'haste',{marchId:m.id});m=use(a,'haste',{marchId:m.id}).march;assert.throws(()=>use(a,'haste',{marchId:m.id}),/每次行军最多加速3次/)
 assert.equal(bag(a,'haste'),17);assert.equal(bag(c,'haste'),20)
 e.land(m);assert.equal(e.of(a)[0].status,'returning');use(a,'haste',{marchId:m.id});advance(HOUR)
 // 驻扎与定时
 a.call('team.save',{...team,troops:[1500,1500,1500]})
 m=go(a,'garrison',side);e.land(m);assert.throws(()=>use(a,'haste',{marchId:m.id}),/队伍不在行军中/)
 a.call('march.recall',{marchId:m.id});advance(HOUR)
 m=go(a,'garrison',side,{arrive:now()+3*HOUR});assert.throws(()=>use(a,'haste',{marchId:m.id}),/队伍不在行军中/);assert.throws(()=>use(a,'recall',{marchId:m.id}),/队伍尚未出发，直接召回即可/);a.call('march.recall',{marchId:m.id})
 // 集结：待发与开拔后都不可
 for(const p of [a,b])edit(e,p,s=>{for(const h of values(s.heroes))delete h.rest});b.call('team.save',{...team,troops:[1500,1500,1500]})
 const r=a.call('rally.create',{...e.foe,teamId:'1'}).rally;b.call('rally.join',{rallyId:r.id,teamId:'1'})
 for(const _ of [0,1]){for(const id of ['haste','recall'])assert.throws(()=>use(a,id,{marchId:e.of(a)[0].id}),/集结中的队伍无法单独/);advance(r.depart-now()+1)}
})
test('鸣金：在途、驻扎、返程皆即刻归营，随即可再出征',t=>{
 const e=field(t),{a,side,foe,use,go,land}=e
 let m=go(a,'siege',foe);assert.equal(use(a,'recall',{marchId:m.id}).march.status,'done');assert.equal(e.of(a).length,0)
 m=go(a,'garrison',side);land(m);use(a,'recall',{marchId:m.id});assert.equal(e.of(a).length,0)
 m=go(a,'garrison',side);land(m);a.call('march.recall',{marchId:m.id});use(a,'recall',{marchId:m.id});assert.equal(e.of(a).length,0)
 assert.throws(()=>use(a,'recall',{marchId:m.id}));go(a,'garrison',side)
})
test('补给与城防：体力和城防受上限限制，物资箱可超仓',t=>{
 const e=field(t),{a,use,bag,now,advance}=e,V=cfg.rules.vigor,left=(h:string)=>vigor(a.realm(),a.state().heroes[h],now())
 const tire=(n:number)=>edit(e,a,s=>{for(const h of team.heroIds)s.heroes[h].rest=now()+n*V.seconds*1000})
 tire(90);use(a,'vigor',{teamId:'1'});assert.deepEqual(team.heroIds.map(left),[50,50,50])
 use(a,'vigor',{heroId:'h10'});assert.deepEqual(team.heroIds.map(left),[100,50,50])
 assert.throws(()=>use(a,'vigor',{heroId:'h10'}),/已满/);assert.throws(()=>use(a,'vigor',{teamId:'1',count:3}),/用不了/);assert.throws(()=>use(a,'vigor',{heroId:'h99'}));assert.throws(()=>use(a,'vigor'),/请选/);assert.throws(()=>use(a,'vigor',{teamId:'1',heroId:'h10'}),/请选/)
 use(a,'vigor',{teamId:'1',count:2});assert.deepEqual(team.heroIds.map(left),[100,100,100]);assert.equal(bag(a,'vigor'),16)
 edit(e,a,s=>{s.stamina=30;s.staminaAt=now()});assert.throws(()=>use(a,'stamina',{count:4}),/用不了/);use(a,'stamina',{count:3});assert.equal(a.state().stamina,120)
 const max=wallMax(a.state());assert.throws(()=>use(a,'mortar'),/城防完好/)
 edit(e,a,s=>{s.wall={hp:100,at:now()}});use(a,'mortar');assert.equal(wallNow(a.realm(),a.state(),now()),100+Math.ceil(max*.3));use(a,'mortar',{count:3});assert.equal(wallNow(a.realm(),a.state(),now()),max)
 edit(e,a,s=>{s.resources.iron=0});const got=use(a,'chest_iron',{count:2}).rewards.iron;assert.equal(got,2*900*(1+a.state().buildings.keep));assert.equal(a.state().resources.iron,got)
 edit(e,a,s=>{s.resources.iron=capacity(s,a.realm())});assert.equal(use(a,'chest_iron').rewards.iron,got/2)
 advance(HOUR);assert.equal(a.state().resources.iron,capacity(a.state(),a.realm())+got/2)
})
test('增益：增产中途到期分段计，征兵提速，烟幕挡斥候，积存有限',t=>{
 const e=field(t),{a,c,foe,use,advance,go,land,now}=e
 edit(e,a,s=>{for(const r of resources){s.resources[r]=0;s.fractions[r]=0}})
 const w=a.realm(),rate=production(a.state(),w).pending.farm;use(a,'yield');const more=production(a.state(),w).pending.farm;assert.ok(more>rate*1.05)
 advance(10*HOUR);const got=a.state().pending.farm,want=8*more+2*rate;assert.ok(Math.abs(got-want)<=2,`${got} ${want}`)
 const cost=(id:string)=>{edit(e,a,s=>{s.queues=[];s.troops={...s.troops,shield1:0};for(const r of resources)s.resources[r]=50000});if(id)use(a,id);return a.call('troop.train',{unit:'shield1',count:500}).player.queues[0]}
 const slow=cost(''),fast=cost('drill');assert.ok((fast.end-fast.start)/(slow.end-slow.start)<.85)
 use(c,'veil');assert.equal(a.call('map.home',foe).hp,null);assert.ok(c.call('map.home',foe).hp>0)
 land(go(a,'scout',foe));assert.match(last(a).text,/烟幕/);assert.equal(c.state().alerts[0].text,'{0}侦察了{1}（{2}，{3}）')
 use(c,'veil',{count:5});assert.throws(()=>use(c,'veil'),/同一增益最多叠加72小时/);assert.equal(c.state().buffs.veil!<=now()+cfg.war.buffCap*HOUR,true)
})
test('更名：创建角色免费，之后凭帖',t=>{
 const e=setup(t,true),a=e.join('items-n')
 assert.throws(()=>a.call('item.use',{itemId:'rename',name:'青山'}),/该道具数量不足/)
 assert.throws(()=>a.call('player.rename',{name:'白水'}),/该道具数量不足/)
 a.call('dev.grant',{items:{rename:2}});a.call('player.rename',{name:'白水'});assert.throws(()=>a.call('item.use',{itemId:'rename',name:'白水'}),/相同/);assert.throws(()=>a.call('item.use',{itemId:'rename'}))
 a.call('item.use',{itemId:'rename',name:'明月'});assert.equal(a.state().name,'明月');assert.equal(a.state().bag.rename,undefined)
 assert.ok(byId(cfg.items,'rename'))
})

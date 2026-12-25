import test from 'node:test'
import assert from 'node:assert/strict'
import {byId,cfg,resources,sum,values,type Data} from '../src/config.ts'
import {distance,index,key,neighbors,type Point} from '../src/hex.ts'
import {capacity,production} from '../src/economy.ts'
import {vigor} from '../src/heroes.ts'
import {landing,wallMax,wallNow} from '../src/estate.ts'
import {refit,type March,type Player} from '../src/model.ts'
import {rivals,setup,team,type Seat} from './support.ts'

const HOUR=3600000,T=cfg.war.truce
type Env={db:ReturnType<typeof rivals>['db']}
const tile=(p:Point)=>cfg.map.tiles[index(p)]
const edit=(e:Env,p:Seat,f:(s:Player)=>void)=>{const s=p.state();f(s);e.db.put('player:'+p.id,s)}
const ALL=Object.fromEntries(cfg.items.map(x=>[x.id,20]))
// 甲、丙两家各据一地，两地相邻；新手保护已过，各物二十份
function field(t:Parameters<typeof rivals>[0]){
 const e=rivals(t),{a,b,c,d}=e
 const calm=(x:Point)=>tile(x).level>0&&tile(x).terrain!=='mountain'&&!tile(x).suburb&&!tile(x).cityId
 const flat=cfg.map.tiles.filter(x=>x.region===1&&x.terrain==='plain'&&x.level<3&&neighbors(x).every(calm)).map(({q,r})=>({q,r}))
 const home=flat.find(x=>flat.some(y=>distance(x,y)===5))!,foe=flat.find(y=>distance(home,y)===5)!
 const rest=flat.filter(x=>distance(x,home)>14&&distance(x,foe)>14),seats=[[a,home],[c,foe],[b,rest[0]],[d,rest.find(x=>distance(x,rest[0])>4)!]] as const
 e.change(w=>{w.homes=Object.fromEntries(seats.map(([p,x])=>[key(x),p.id]));w.camps={};w.phase=1;w.start-=9*24*HOUR})
 for(const [p,x] of seats)edit(e,p,s=>{s.home=x;s.protectedUntil=0;s.bag={...ALL};for(const h of values(s.heroes))delete h.rest})
 for(const p of [a,c])p.call('team.save',{...team,troops:[1500,1500,1500]})
 const pt=neighbors(foe).filter(calm).sort((x,y)=>distance(x,home)-distance(y,home))[0];e.own(c,pt)
 const side=neighbors(pt).filter(x=>calm(x)&&!e.a.realm().owners[key(x)]&&!e.a.realm().homes[key(x)]).sort((x,y)=>distance(x,home)-distance(y,home))[0];e.own(a,side)
 e.own(a,neighbors(foe).find(x=>calm(x)&&key(x)!==key(pt)&&key(x)!==key(side)&&!e.a.realm().owners[key(x)])!)
 const use=(p:Seat,itemId:string,d:Data={})=>p.call('item.use',{itemId,...d}),bag=(p:Seat,id:string)=>p.state().bag[id]??0
 const go=(p:Seat,action:string,at:Point,more:Data={})=>p.call('march.start',{teamId:'1',action,...at,...more}).march as March
 const land=(m:March)=>e.advance(m.end-e.now()),of=(p:Seat)=>values(p.realm().marches).filter(m=>m.playerId===p.id)
 return {...e,home,foe,pt,side,use,bag,go,land,of}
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
test('免战：领地主城皆不可犯、不可探，图上可见，主动进犯即落牌',t=>{
 const e=field(t),{a,c,pt,foe,use,bag,go,advance,now}=e
 use(c,'truce8');const until=c.state().shield!.until
 assert.equal(until,now()+8*HOUR);assert.equal(c.state().protectedUntil,until);assert.equal(bag(c,'truce8'),19)
 const seen=a.call('map.view',{...foe,radius:1}).tiles;assert.equal(seen.find((x:Point)=>key(x)===key(foe)).shield,until);assert.ok(seen.filter((x:Point)=>key(x)!==key(foe)).every((x:{shield:number})=>x.shield===0))
 for(const [action,at] of [['contest',pt],['siege',foe],['scout',pt],['scout',foe]] as const)assert.throws(()=>go(a,action,at),/对方处于免战状态/)
 // 免战不等于新手：体力照旧
 assert.equal(c.call('march.plan',{...pt,teamId:'1'}).cost,cfg.rules.vigor.cost)
 // 守自己的地、占空地都不碍事
 const m=go(c,'garrison',pt);assert.ok(c.state().shield);c.call('march.recall',{marchId:m.id});advance(HOUR)
 // 侦察他人，牌即落下
 const s=go(c,'scout',e.side);assert.equal(c.state().shield,null);assert.ok(c.state().protectedUntil<=now())
 assert.equal(a.call('map.view',{...foe,radius:0}).tiles[0].shield,0)
 assert.throws(()=>use(c,'truce8'),/有队伍正在进攻或侦察，无法开启免战/)
 e.land(s);advance(HOUR);use(c,'truce8')
 // 进犯：牌落，且须歇一阵
 const x=go(c,'contest',e.side);assert.equal(c.state().shield,null)
 assert.throws(()=>use(c,'truce8'),/有队伍正在进攻或侦察，无法开启免战/);c.call('march.recall',{marchId:x.id})
 assert.throws(()=>use(c,'truce8'),/刚经历战斗或免战刚结束，暂无法开启免战/);assert.equal(bag(c,'truce8'),18)
 advance(T.feud*HOUR);use(c,'truce8')
})
test('免战：来犯在途则抵达时折返，斥候亦然，来信说明',t=>{
 const e=field(t),{a,c,pt,foe,use,go,land,advance}=e
 let m=go(a,'contest',pt);use(c,'truce24');const troops=a.state().teams['1'].troops
 land(m);assert.equal(a.realm().owners[key(pt)],c.id);assert.equal(last(a).title,'免战中');assert.deepEqual(a.state().teams['1'].troops,troops);assert.equal(a.state().reports.length,0)
 assert.equal(e.of(a)[0].status,'returning');advance(HOUR)
 edit(e,c,s=>{s.shield=null;s.protectedUntil=0})
 m=go(a,'siege',foe);use(c,'truce24');land(m);assert.equal(last(a).title,'免战中');assert.equal(c.state().wall.hp,-1);advance(HOUR)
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
 const e=field(t),{a,b,c,d,pt,foe,use,go,advance,now}=e
 e.change(w=>{w.wars.push({id:'w',a:e.ids[0],b:e.ids[1],by:e.ids[0],start:now(),end:now()+48*HOUR,score:{}})})
 use(c,'truce24');assert.throws(()=>go(a,'siege',foe),/对方处于免战状态/);assert.throws(()=>go(a,'scout',foe),/对方处于免战状态/)
 const m=go(a,'contest',pt);e.land(m);assert.equal(a.realm().owners[key(pt)],a.id);advance(HOUR)
 // 中立城池的集结不受影响
 for(const p of [a,b]){edit(e,p,s=>{s.truceAt=0;for(const h of values(s.heroes))delete h.rest;for(const k in s.troops)s.troops[k]=9000});p.call('team.save',{...team,troops:[1500,1500,1500]})}
 use(a,'truce8');use(b,'truce8')
 const city=cfg.map.cities.filter(x=>x.kind==='city'&&x.tier===1&&tile(x).region===1)[0]
 for(const x of cfg.map.tiles.filter(x=>x.suburb===city.id&&!a.realm().owners[key(x)]).slice(0,3))e.own(a,x)
 a.call('rally.create',{q:city.q,r:city.r,teamId:'1'});assert.ok(a.state().shield)
 a.call('march.recall',{marchId:e.of(a)[0].id});advance(HOUR)
 // 对玩家的集结：发起者落牌，挂着牌的候补不动
 edit(e,d,s=>{s.protectedUntil=0});b.call('troop.muster',{teamIds:['1']})
 edit(e,c,s=>{s.shield=null;s.protectedUntil=0})
 const r=a.call('rally.create',{...foe,teamId:'1'}).rally;assert.equal(a.state().shield,null);assert.ok(b.state().shield);assert.equal(e.of(b).length,0)
 b.call('rally.join',{rallyId:r.id,teamId:'1'});assert.equal(b.state().shield,null)
 assert.throws(()=>use(b,'truce8'),/有队伍正在进攻或侦察，无法开启免战/)
})
test('迁城：寻野、依盟、定址各合其规，旧址依例，不受一日之限',t=>{
 const e=field(t),{a,b,c,home,use,bag,advance,go,now}=e
 const at=(p:Seat)=>p.state().home!,one=(p:Seat)=>values(p.realm().homes).filter(id=>id===p.id).length
 use(a,'move_wild');const wild=at(a)
 assert.notDeepEqual(wild,home);assert.equal(tile(wild).region,1);assert.equal(tile(wild).terrain,'plain');assert.ok(tile(wild).level<=cfg.war.relocate.level&&!tile(wild).suburb)
 assert.ok(neighbors(wild).every(x=>!a.realm().homes[key(x)]));assert.equal(one(a),1);assert.equal(a.realm().homes[key(wild)],a.id)
 assert.equal(a.realm().owners[key(home)],a.id);assert.ok(a.state().lands.some(x=>key(x)===key(home)));assert.equal(a.state().moved,0)
 // 依盟：贴近盟友，免战随城而走
 edit(e,a,s=>{s.truceAt=0});use(a,'truce8')
 use(a,'move_ally',at(b));assert.ok(distance(at(a),at(b))<=cfg.war.relocate.near&&distance(at(a),at(b))>1)
 assert.equal(a.call('map.view',{...at(a),radius:0}).tiles[0].shield,a.state().shield!.until);assert.equal(a.call('map.view',{...wild,radius:0}).tiles[0].shield,0)
 assert.throws(()=>use(a,'move_ally',at(c)),/并非盟友/);assert.equal(bag(a,'move_ally'),19)
 // 定址：各种不合之处
 const w=a.realm(),ok=(x:Point)=>!landing(w,a.state(),x),spot=cfg.map.tiles.find(x=>x.region===1&&ok(x)&&distance(x,at(a))>5)!
 const bad=[[cfg.map.tiles.find(x=>x.region===1&&x.terrain==='forest'&&x.level)!,/只能迁城至平地/],[cfg.map.tiles.find(x=>x.region===1&&x.terrain==='plain'&&x.level>3&&!x.suburb&&!w.owners[key(x)])!,/有守军/],[cfg.map.tiles.find(x=>x.region===1&&x.suburb&&x.terrain==='plain'&&!w.owners[key(x)])!,/城郊/],
  [e.pt,/已被占领/],[at(c),/已被占领/],[cfg.map.tiles.find(x=>x.region===5&&x.terrain==='plain'&&!x.suburb)!,/王畿/],[cfg.map.tiles.find(x=>x.region===9&&x.terrain==='plain'&&x.level===1&&!x.suburb&&x.r<140)!,/已有领地的州/]] as [Point,RegExp][]
 for(const [x,why] of bad){assert.throws(()=>use(a,'move_any',{q:x.q,r:x.r}),why);assert.match(a.call('item.plan',{itemId:'move_any',q:x.q,r:x.r}).why,why)}
 assert.throws(()=>use(a,'move_any'),/地图上选择/);assert.throws(()=>use(a,'move_any',{q:9999,r:0}));assert.equal(bag(a,'move_any'),20)
 const go_={q:spot.q,r:spot.r},plan=a.call('item.plan',{itemId:'move_any',...go_});assert.deepEqual([plan.stuck,plan.why,plan.to],[null,null,go_])
 use(a,'move_any',go_);assert.deepEqual(at(a),go_);assert.equal(one(a),1)
 // 领地已满，旧址不留，不能借迁城超额占地
 edit(e,a,s=>{s.buildings.keep=1});const n=a.state().lands.length
 e.change(()=>{});const cap=cfg.buildings[0].levels[0].effect.landCap as number
 const pads=cfg.map.tiles.filter(x=>x.region===1&&x.level===1&&x.terrain==='forest'&&!a.realm().owners[key(x)]&&!x.suburb).slice(0,Math.max(0,cap-n));for(const x of pads)e.own(a,{q:x.q,r:x.r})
 use(a,'move_wild');assert.equal(a.state().lands.length,Math.max(cap,n));assert.equal(a.realm().owners[key(go_)],undefined)
 // 有队在外、臣服、敌军在途则不可
 edit(e,a,s=>{s.buildings.keep=15});const m=go(a,'garrison',e.side)
 assert.throws(()=>use(a,'move_wild'),/召回全部队伍/);a.call('march.recall',{marchId:m.id});advance(24*HOUR)
 edit(e,a,s=>{s.vassal={by:c.id,allianceId:null,name:'x',until:now()+HOUR}});assert.throws(()=>use(a,'move_wild'),/臣服/);assert.match(a.call('item.plan',{itemId:'move_wild'}).stuck,/臣服/)
 edit(e,a,s=>{s.vassal=null;s.protectedUntil=0;s.shield=null})
 edit(e,c,s=>{s.truceAt=0});const near=neighbors(at(a)).find(x=>tile(x).level>0&&!a.realm().owners[key(x)]&&tile(x).terrain!=='mountain');if(near){e.own(c,near);go(c,'siege',at(a));assert.throws(()=>use(a,'move_wild'),/敌军已在途中/)}
})
test('急行：余程减半、至多三次；他人之队、集结、驻扎、未动身皆不可',t=>{
 const e=field(t),{a,b,c,pt,side,use,bag,go,advance,now}=e
 let m=go(a,'contest',pt);const total=m.end-m.start;advance(Math.floor(total/2))
 const before=(now()-m.start)/(m.end-m.start);m=use(a,'haste',{marchId:m.id}).march
 assert.ok(Math.abs(m.end-now()-total/4)<=2);assert.ok(Math.abs((now()-m.start)/(m.end-m.start)-before)<.001);assert.ok(m.path!.length>1)
 assert.throws(()=>use(c,'haste',{marchId:m.id}),/不是你的队伍/);assert.throws(()=>use(c,'recall',{marchId:m.id}),/不是你的队伍/);assert.throws(()=>use(a,'haste',{marchId:'无'}));assert.throws(()=>use(a,'haste'))
 use(a,'haste',{marchId:m.id});m=use(a,'haste',{marchId:m.id}).march;assert.throws(()=>use(a,'haste',{marchId:m.id}),/每次行军最多加速3次/)
 assert.equal(bag(a,'haste'),17);assert.equal(bag(c,'haste'),20)
 e.land(m);assert.equal(e.of(a)[0].status,'returning');use(a,'haste',{marchId:m.id});advance(HOUR)
 // 驻扎与定时
 m=go(a,'garrison',side);e.land(m);assert.throws(()=>use(a,'haste',{marchId:m.id}),/队伍不在行军中/)
 a.call('march.recall',{marchId:m.id});advance(HOUR)
 m=go(a,'garrison',side,{arrive:now()+3*HOUR});assert.throws(()=>use(a,'haste',{marchId:m.id}),/队伍不在行军中/);assert.throws(()=>use(a,'recall',{marchId:m.id}),/队伍尚未出发，直接召回即可/);a.call('march.recall',{marchId:m.id})
 // 集结：待发与开拔后都不可
 for(const p of [a,b])edit(e,p,s=>{for(const h of values(s.heroes))delete h.rest});b.call('team.save',{...team,troops:[1500,1500,1500]})
 const r=a.call('rally.create',{...e.foe,teamId:'1'}).rally;b.call('rally.join',{rallyId:r.id,teamId:'1'})
 for(const _ of [0,1]){for(const id of ['haste','recall'])assert.throws(()=>use(a,id,{marchId:e.of(a)[0].id}),/集结中的队伍无法单独/);advance(r.depart-now()+1)}
})
test('鸣金：在途、驻扎、返程皆即刻归营，随即可再出征',t=>{
 const e=field(t),{a,side,pt,use,go,land}=e
 let m=go(a,'contest',pt);assert.equal(use(a,'recall',{marchId:m.id}).march.status,'done');assert.equal(e.of(a).length,0);assert.equal(a.realm().owners[key(pt)],e.c.id)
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
 const cost=(id:string)=>{edit(e,a,s=>{s.queues=[];s.troops={...s.troops,shield:0};for(const r of resources)s.resources[r]=50000});if(id)use(a,id);return a.call('troop.train',{troop:'shield',count:500}).player.queues[0]}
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

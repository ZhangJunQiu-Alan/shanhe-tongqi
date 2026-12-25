import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg,DAY,values} from '../src/config.ts'
import {index,key,neighbors,distance,type Point} from '../src/hex.ts'
import {vigor} from '../src/heroes.ts'
import {closed,route} from '../src/world.ts'
import {openTier} from '../src/trend.ts'
import {rivals,team,type Seat} from './support.ts'

const HOUR=3600000
type Env=ReturnType<typeof rivals>
const full={...team,troops:[1500,1500,1500]}
const edit=(e:{db:Env['db']},p:Seat,f:(s:ReturnType<Seat['state']>)=>void)=>{const s=p.state();f(s);e.db.put('player:'+p.id,s)}
const fresh=(e:{db:Env['db']},p:Seat)=>edit(e,p,s=>{for(const h of values(s.heroes))delete h.rest;s.protectedUntil=0})
const land=(e:Env,near:Point,from:Point)=>neighbors(near).find(n=>{const t=cfg.map.tiles[index(n)],w=e.a.realm(),k=key(n);return t.level>0&&!w.owners[k]&&!w.homes[k]&&route(from,n)})!
const march=(e:Env,p:Seat,d:object)=>{const m=p.call('march.start',{teamId:'1',...d}).march;e.advance(m.end-e.now());return m}

test('体力：出征扣减，随时间恢复，不足则不能再战',t=>{
 const e=rivals(t),{a,advance,now}=e;fresh(e,a)
 const pt=land(e,a.state().home!,a.state().home!);e.own(a,pt)
 const {seconds,cost}=cfg.rules.vigor
 const level=()=>vigor(a.realm(),a.state().heroes.h10,now())
 assert.equal(level(),100)
 const m=a.call('march.start',{teamId:'1',action:'farm',times:5,stay:true,...pt}).march
 assert.equal(level(),100-cost*5)
 a.call('march.recall',{marchId:m.id});advance(HOUR/60)
 assert.throws(()=>a.call('march.start',{teamId:'1',action:'sweep',...pt}),/体力/)
 a.call('march.start',{teamId:'1',action:'garrison',...pt})
 advance(seconds*1000*cost);assert.ok(level()>=cost)
})
test('屯田练兵与野外停留：事毕停在原地，可接着出发',t=>{
 const e=rivals(t),{a,advance,now}=e;fresh(e,a)
 const pt=land(e,a.state().home!,a.state().home!);e.own(a,pt)
 march(e,a,{action:'farm',times:2,stay:true,...pt})
 let m=values(a.realm().marches)[0];assert.equal(m.status,'working')
 assert.throws(()=>a.call('march.start',{teamId:'1',action:'scout',...pt}))
 const had=a.state().resources,res=cfg.map.tiles[index(pt)].resource!
 advance(m.end-now())
 m=values(a.realm().marches)[0];assert.equal(m.status,'stationed');assert.deepEqual(m.to,pt)
 assert.ok(a.state().resources[res]>had[res]);assert.equal(a.state().stats.farm,2)
 // 原地练兵
 const xp=a.state().items.xp
 march(e,a,{action:'drill',...pt});m=values(a.realm().marches)[0];advance(m.end-now())
 assert.ok(a.state().items.xp>xp)
 assert.equal(values(a.realm().marches)[0].status,'returning');advance(HOUR)
 assert.equal(values(a.realm().marches).length,0)
})
test('定时抵达：出发前不为外人所见，可作罢',t=>{
 const e=rivals(t),{a,c,advance,now}=e;fresh(e,a);fresh(e,c)
 const pt=land(e,c.state().home!,a.state().home!);e.own(c,pt)
 const side=neighbors(pt).find(n=>{const k=key(n),w=a.realm(),x=cfg.map.tiles[index(n)];return x.level>0&&!w.owners[k]&&!w.homes[k]});assert.ok(side);e.own(a,side)
 const arrive=now()+2*HOUR,order={teamId:'1',action:'contest',...pt}
 assert.throws(()=>a.call('march.start',{...order,arrive:now()+1}))
 assert.throws(()=>a.call('march.start',{...order,arrive:now()+40*HOUR}))
 let m=a.call('march.start',{...order,arrive}).march
 assert.equal(m.end,arrive);assert.ok(m.hush)
 assert.equal(c.call('map.view',{...pt,radius:5}).marches.length,0)
 a.call('march.recall',{marchId:m.id});assert.equal(values(a.realm().marches).length,0)
 fresh(e,a);m=a.call('march.start',{...order,arrive}).march
 advance(m.start-now());assert.equal(c.call('map.view',{...pt,radius:5}).marches.length,1)
 assert.equal(c.state().alerts.length,1)
 advance(arrive-now());assert.equal(a.realm().owners[key(pt)],a.id)
})
test('关隘：有主之关不放外人通行，友盟可过',t=>{
 const e=rivals(t),{a,c,ids,change}=e
 const g=cfg.map.cities.find(x=>x.kind==='gate')!
 const sides=cfg.map.tiles.filter(x=>x.terrain!=='mountain'&&distance(x,g)===1)
 const regions=cfg.map.tiles.filter(x=>x.level>0&&distance(x,g)<=3)
 assert.ok(sides.length>1&&regions.length)
 change(w=>{for(const x of cfg.map.cities)if(x.kind==='gate')w.cities[x.id].allianceId=ids[0]})
 const heart=cfg.map.cities.find(x=>x.tier===5)!,from=c.state().home!
 assert.ok(route(from,heart,closed(a.realm(),a.state())))
 assert.equal(route(from,heart,closed(c.realm(),c.state())),null)
 change(w=>{w.pacts.push({id:'x',a:ids[0],b:ids[1],from:ids[0],at:1,ends:0} as never)})
 assert.ok(route(from,heart,closed(c.realm(),c.state())))
})
test('主城：城防归零才算失守，臣服、赎回与解围，领地不失',t=>{
 const e=rivals(t),{a,b,c,d,own,change,advance,now}=e
 for(const p of [a,b,c,d])fresh(e,p)
 a.call('team.save',full);d.call('team.save',full)
 const home=c.state().home!,pt=land(e,home,a.state().home!),keep=land(e,d.state().home!,c.state().home!)
 own(a,pt);own(c,keep)
 const order={action:'siege',...home}
 assert.throws(()=>march(e,a,order),/开荒/)
 change(w=>{w.phase=1;w.start=now()-8*DAY})
 // 将领练足，免得偶尔输给登城的乡勇
 edit(e,c,s=>{s.teams={}});edit(e,a,s=>{for(const h of values(s.heroes))h.level=80})
 march(e,a,order)
 const hp=c.state().wall.hp
 assert.ok(hp>0&&!c.state().vassal);advance(HOUR)
 const seen=a.call('map.home',home);assert.ok(seen.hp>hp)
 edit(e,c,s=>{s.wall={hp:1,at:now()}});fresh(e,a);a.call('team.save',full)
 march(e,a,order)
 const v=c.state().vassal!;assert.equal(v.by,a.id)
 assert.deepEqual(c.state().home,home);assert.equal(c.realm().owners[key(keep)],c.id)
 assert.equal(c.state().mail[0].title,'主城失守')
 advance(HOUR);assert.throws(()=>a.call('march.start',{teamId:'1',...order}),/此城处于保护期/)
 // 臣服者不可攻打宗主之盟
 const mine=land(e,keep,c.state().home!)
 if(mine){own(b,mine);c.call('team.save',team);assert.throws(()=>c.call('march.start',{teamId:'1',action:'contest',...mine}),/宗主/)}
 edit(e,d,s=>{for(const h of values(s.heroes))h.level=80;s.buildings.keep=20;s.teams['1'].troops=[4000,4000,4000]})
 march(e,d,{action:'relieve',...home})
 assert.equal(c.state().vassal,null);assert.ok(c.state().calm>now())
 edit(e,c,s=>{s.vassal=v;v.until=now()+DAY;for(const k in s.resources)s.resources[k]=99999})
 c.call('vassal.ransom');assert.equal(c.state().vassal,null)
})
test('坚守、迁城与流浪',t=>{
 const e=rivals(t),{a,own,advance,now,change}=e;fresh(e,a)
 a.call('city.brace');advance(cfg.war.brace.prepMinutes*60000)
 const old=a.state().home!,pt=land(e,old,old);own(a,pt)
 assert.throws(()=>a.call('march.start',{teamId:'1',action:'farm',...pt}),/坚守/)
 advance(cfg.war.brace.hours*HOUR);assert.throws(()=>a.call('city.brace'),/坚守冷却中，暂不可再次开启/)
 a.call('map.move',pt);assert.deepEqual(a.state().home,pt);assert.equal(a.realm().homes[key(old)],undefined);assert.equal(a.realm().owners[key(old)],a.id)
 assert.throws(()=>a.call('map.wander'),/开荒/)
 change(w=>{w.phase=1;w.start=now()-8*DAY})
 a.call('map.wander')
 assert.equal(a.state().lands.length,0);assert.ok(a.state().home);assert.ok(a.state().protectedUntil>now());assert.equal(a.realm().owners[key(old)],undefined)
 assert.throws(()=>a.call('map.wander'),/七日/)
})
test('分城与营寨：完工生效，扩领地与队伍，可升级可拆除，可为营地',t=>{
 const e=rivals(t),{a,own,advance,change}=e;fresh(e,a)
 const home=a.state().home!,w=a.realm()
 const pt=cfg.map.tiles.find(x=>x.level>=3&&!x.suburb&&!x.cityId&&distance(x,home)>=4&&distance(x,home)<16&&!w.owners[key(x)]&&!w.homes[key(x)]&&route(home,x))!,spot={q:pt.q,r:pt.r}
 assert.throws(()=>a.call('hold.raise',{kind:'branch',...spot}))
 own(a,spot);a.call('hold.raise',{kind:'branch',...spot,name:'东皋'})
 assert.throws(()=>a.call('hold.upgrade',spot))
 advance(cfg.war.holds[0].seconds*1000);assert.equal(a.realm().holds[key(spot)].end,0)
 const m=march(e,a,{action:'garrison',...spot});a.call('team.save',full)
 assert.throws(()=>a.call('hold.remove',spot));assert.throws(()=>a.call('map.abandon',spot))
 a.call('march.recall',{marchId:m.id});advance(5*HOUR)
 a.call('hold.upgrade',spot);assert.equal(a.realm().holds[key(spot)].level,2)
 a.call('hold.remove',spot);assert.equal(a.realm().holds[key(spot)],undefined)
 // 敌人可以拔除
 const f=land(e,home,e.c.state().home!);own(a,f);fresh(e,a);fresh(e,e.c);a.call('hold.raise',{kind:'stockade',...f});advance(cfg.war.holds[1].seconds*1000)
 const near=neighbors(f).find(n=>{const x=cfg.map.tiles[index(n)],k=key(n);return x.level>0&&!a.realm().owners[k]&&!a.realm().homes[k]})!;own(e.c,near)
 change(w=>{w.holds[key(f)].hp=1;w.holds[key(f)].at=e.now()});e.c.call('team.save',full)
 assert.throws(()=>e.c.call('march.start',{teamId:'1',action:'contest',...f}),/城寨/)
 march(e,e.c,{action:'siege',...f});assert.equal(a.realm().holds[key(f)],undefined);assert.equal(a.realm().owners[key(f)],a.id)
})
test('大势：达成领赏、逾期作罢，提前开放高档城池；武勋按周领取',t=>{
 const e=rivals(t),{a,advance,change}=e
 assert.equal(openTier(a.realm()),1)
 const info=a.call('trend.list');assert.equal(info.rows.length,cfg.trends.length);assert.equal(info.index,0)
 change(w=>{for(const x of cfg.map.tiles.filter(x=>x.level===1).slice(0,2000))w.owners[key(x)]=a.id});advance(cfg.war.campHours*HOUR)
 const x=cfg.trends[0];assert.ok(a.realm().trend.done[x.id].ok)
 a.call('trend.claim',{id:x.id});assert.throws(()=>a.call('trend.claim',{id:x.id}))
 advance(35*DAY)
 assert.ok(a.realm())
 edit(e,a,s=>{s.weekly.valor=1e6;s.valorClaimed=0})
 for(const _ of cfg.war.valor)a.call('valor.claim')
 assert.throws(()=>a.call('valor.claim'))
})
test('攻城：守军分批、城防自复、候补应召与等待时限',t=>{
 const e=rivals(t),{a,b,ids,own,now,advance}=e
 const city=cfg.map.cities.find(x=>x.kind==='city'&&x.tier===1)!,pt={q:city.q,r:city.r}
 for(const p of [a,b]){fresh(e,p);p.call('team.save',full)}
 own(a,neighbors(pt)[0]);b.call('troop.muster',{teamIds:['1']})
 const {rally}=a.call('rally.create',{...pt,teamId:'1',wait:600})
 assert.equal(a.realm().rallies[rally.id].marchIds.length,2)
 assert.equal(b.state().mail[0].title,'已加入集结')
 assert.throws(()=>a.call('rally.create',{...pt,teamId:'1',wait:601}))
 advance(600000);advance(a.realm().rallies[rally.id].end-now())
 const s=a.realm().cities[city.id]
 if(s.allianceId!==ids[0]){
  assert.ok(s.hp<city.hp)
  const seen=()=>a.call('map.view',{...pt,radius:1}).cities[0]
  const hp=seen().hp;advance(3*HOUR);assert.ok(seen().hp>hp);assert.equal(seen().broken,0)
 }
})
test('私信、好友、分享战报与坐标，屏蔽后收不到',t=>{
 const e=rivals(t),{a,c}=e;fresh(e,a);fresh(e,c)
 const r=a.call('legend.fight',{legendId:'legend1',teamId:'1'}).report
 a.call('friend.add',{playerId:c.id});assert.deepEqual(a.state().friends,[c.id])
 const m=a.call('chat.send',{channel:'private',to:c.id,text:'且看此战',link:{kind:'report',id:r.id}}).message
 assert.equal(c.state().peers[a.id].unread,1)
 assert.equal(c.call('friend.list').rows[0].id,a.id)
 assert.equal(c.call('chat.history',{channel:'private',to:a.id}).messages.length,1);assert.equal(c.state().peers[a.id].unread,0)
 assert.ok(c.call('report.shared',{id:m.link.id}).report.rounds)
 assert.ok(a.call('chat.send',{channel:'world',text:'此地',link:{kind:'pos',q:3,r:9}}).message.link)
 assert.throws(()=>a.call('chat.send',{channel:'world',text:'此地',link:{kind:'pos',q:-300,r:9}}))
 c.call('player.block',{playerId:a.id});e.advance(5000)
 a.call('chat.send',{channel:'private',to:c.id,text:'在否'});assert.equal(c.state().peers[a.id].unread,0)
 assert.throws(()=>e.b.call('chat.history',{channel:'private',to:e.b.id}))
})
test('路线、势力图、急报与沙盘',t=>{
 const e=rivals(t),{a,b,c,ids,game}=e;fresh(e,a)
 const points=[a.state().home!,c.state().home!]
 assert.throws(()=>b.call('route.draw',{points,text:'东进'}))
 a.call('route.draw',{points,text:'东进',color:1})
 const x=a.realm().alliances[ids[0]].routes[0];a.call('route.erase',{routeId:x.id})
 assert.equal(a.realm().alliances[ids[0]].routes.length,0)
 const pt=land(e,a.state().home!,a.state().home!);e.own(a,pt)
 assert.ok(a.call('map.powers').lands[ids[0]].includes(index(pt)))
 edit(e,a,s=>{s.alerts=[{at:e.now(),text:'主城遭{0}攻打，剩余城防{1}',args:['丙',7]}]})
 const {alerts}=game.alerts(a.auth.token,0);assert.match(alerts[0].zh,/丙.*7/);assert.ok(!/攻打/.test(alerts[0].en))
 assert.throws(()=>game.alerts('no',0))
 const r=a.call('lab.run',{a:{teamId:'1'},b:{heroIds:['h1','h2','h3'],formation:'wedge',level:30}})
 assert.equal(r.win+r.draw+r.loss,r.n);assert.ok(r.report.rounds.length)
 assert.throws(()=>a.call('lab.run',{a:{teamId:'1'},b:{heroIds:['h1','h1','h3']}}))
 assert.ok(a.call('lab.meta').heroes)
})

test('全图各角的地块都可查看',t=>{
 const {a}=rivals(t)
 for(const i of [0,cfg.map.width-1,cfg.map.tiles.length-cfg.map.width,cfg.map.tiles.length-1]){
  const x=cfg.map.tiles[i]
  assert.ok(a.call('map.view',{q:x.q,r:x.r,radius:2}).tiles.some((y:any)=>y.q===x.q&&y.r===x.r))
 }
})

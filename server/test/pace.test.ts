import test from 'node:test'
import assert from 'node:assert/strict'
import {Game} from '../src/core/game.ts'
import {sqlite} from '../src/core/storage.ts'
import {cfg,DAY,values} from '../src/core/config.ts'
import {disc,distance,index,point,unkey} from '../src/core/hex.ts'
import {dayOf,type Player,type Realm} from '../src/core/model.ts'
import {cityReach} from '../src/world/nodes.ts'
import {guest,setup} from './support.ts'

test('六十倍的老区改回正常速度：所余游戏时间照旧，仍在同一天，奖励不能重领',t=>{
 const db=sqlite(':memory:');t.after(()=>db.close())
 let now=1800000000000
 const open=(scale:number)=>new Game(db,{scale,dev:true,guests:true,prologue:false,now:()=>now})
 let g=open(60)
 const {session}=guest(g,'pace'),call=(type:string,d={})=>g.request(session,type,d).data as any
 const p=()=>db.get<Player>('player:'+session.id)!,w=()=>db.get<Realm>('realm:'+session.realmId)!
 for(let i=0;i<9*24*6;i++){now+=10_000;if(i%60===0)g.tick()}
 for(let i=0;i<40;i++){now+=10_000;call('state.get')}
 const saved=call('state.get').player
 assert.ok(saved.daily.online>=385&&saved.daily.online<=410,'在线时长按现实秒累计，不乘倍率')
 call('online.claim')
 call('city.upgrade',{building:'keep'})
 const day=dayOf(w(),now),left=p().queues[0].end-now,guard=p().protectedUntil-now,food=p().resources.food,gifts=p().daily.gifts
 g=open(1)
 assert.equal(w().scale,1);assert.equal(dayOf(w(),now),day)
 assert.equal((w().start+8*3600000)%DAY,0,'日界在北京时间零点')
 assert.ok(Math.abs((p().queues[0].end-now)-left*60)<100)
 assert.ok(Math.abs((p().protectedUntil-now)-guard*60)<100)
 call('state.get')
 assert.equal(p().daily.gifts,gifts);assert.throws(()=>call('online.claim'))
 assert.ok(p().resources.food-food<5,'换倍率不凭空生出物资')
 const again=w().start;g=open(1);assert.equal(w().start,again)
 now+=left*60;g.tick();call('state.get');assert.equal(p().buildings.keep,2)
})
test('用户名可为中文、可单字，全服唯一；进区即用作角色名',async t=>{
 const {game,db}=setup(t,true),password='password 1'
 const register=(username:string)=>game.requestAccount(null,'auth.register',{username,password})
 const enter=(s:any,name?:string)=>{const {selected}=game.request(s,'realm.list').data as any;return game.request(s,'realm.enter',{realmId:selected,...name===undefined?{}:{name}})}
 for(const n of ['李','Al','山河同契','Charles'])assert.equal((enter((await register(n)).session).data as any).player.name,n)
 await assert.rejects(register('charles'),/已被使用/);await assert.rejects(register('Ｃharles'),/已被使用/);await assert.rejects(register('李'),/已被使用/)
 for(const n of ['','a b','一二三四五六七八九','城主abcdef','a'.repeat(17)])await assert.rejects(register(n))
 const login=await game.requestAccount(null,'auth.login',{username:'李',password});assert.ok(login.session.id)
 // 别人的用户名不能拿来作角色名；角色名已被占用时须另取
 const x=await register('青山'),{session}=enter(x.session)
 assert.throws(()=>game.request(session,'player.rename',{name:'charles'}),/已/)
 const p=db.get<Player>('player:'+session.id)!;p.bag.rename=1;db.put('player:'+p.id,p)
 game.request(session,'player.rename',{name:'白水'})
 assert.deepEqual(enter((await register('白水')).session).data,{needsName:true})
})
test('老角色仍顶着占位名者，进城即改用用户名，旧聊天一并更正',async t=>{
 const {game,db}=setup(t,true),a=await game.requestAccount(null,'auth.register',{username:'Charles',password:'password 1'})
 const {selected}=game.request(a.session,'realm.list').data as any,{session}=game.request(a.session,'realm.enter',{realmId:selected})
 game.request(session,'chat.send',{channel:'world',text:'有人吗'})
 const old='城主'+session.id.slice(0,6),p=db.get<Player>('player:'+session.id)!,w=db.get<Realm>('realm:'+selected)!
 p.name=old;w.roster[p.id].name=old;w.chat.world[0].name=old;db.put('player:'+p.id,p);db.put('realm:'+selected,w,db.dueAt('realm:'+selected))
 assert.equal((game.request(null,'auth.resume',{token:(a.data as any).token}).data as any).player.name,'Charles')
 const now=db.get<Realm>('realm:'+selected)!
 assert.equal(now.roster[p.id].name,'Charles');assert.equal(now.chat.world[0].name,'Charles')
})
test('地图物件互不相叠：点位、主城、城池之间都留有空格，刷新后亦然',t=>{
 const e=setup(t,true),seats=Array.from({length:12},(_,i)=>e.join('s'+i))
 for(const s of seats)s.high()
 const spaced=()=>{
  const w=seats[0].realm(),sites=[...Object.keys(w.nodes),...Object.keys(w.camps)].map(unkey),homes=Object.keys(w.homes).map(unkey)
  const at=new Set(sites.map(index))
  for(const s of sites)assert.equal(disc(s,1).filter(i=>at.has(i)).length,1)
  for(const h of homes){
   assert.ok(!disc(h,1).some(i=>at.has(i)))
   assert.ok(homes.every(x=>x===h||distance(x,h)>2))
  }
  for(const c of cfg.map.cities){
   assert.ok(!disc(c,cityReach(c.tier)).some(i=>at.has(i)))
   assert.ok(homes.every(h=>distance(h,c)>cityReach(c.tier)+1))
  }
  return sites.length
 }
 spaced();e.advance(3600_000)
 const n=spaced();assert.ok(n>150*150/117*14*.8,'密度不因留空而明显变稀：'+n)
 // 迁城落在野外点位旁，点位让开；落在别家近旁则不许
 const w=seats[0].realm(),mine=seats[0].state().home!,other=seats[1].state().home!
 const beside=disc(other,2).map(point).find(x=>distance(x,other)===2&&!w.nodes[`${x.q},${x.r}`]&&!w.camps[`${x.q},${x.r}`])!
 assert.throws(()=>seats[0].call('map.move',beside),/太近|空地/)
 const spot=Object.keys(w.nodes).map(unkey).flatMap(s=>disc(s,1).map(point).filter(x=>distance(x,s)===1)).find(x=>distance(x,mine)>3&&cfg.map.tiles[index(x)].terrain==='plain'&&!cfg.map.cities.some(c=>distance(c,x)<5)&&values(w.homes).length&&Object.keys(w.homes).every(h=>distance(unkey(h),x)>3))!
 seats[0].call('dev.grant',{});seats[0].call('map.move',spot);spaced()
})

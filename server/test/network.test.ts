import {fileURLToPath} from 'node:url'
import test from 'node:test'
import assert from 'node:assert/strict'
import {mkdirSync,mkdtempSync,rmSync} from 'node:fs'
import {once} from 'node:events'
import {WebSocket} from 'ws'
import {listen} from '../src/core/server.ts'
import {sqlite} from '../src/core/storage.ts'
import {Game} from '../src/core/game.ts'
import {DAY,type Data} from '../src/core/config.ts'
import type {Realm,Player} from '../src/core/model.ts'
import {guest,team} from './support.ts'

test('SQLite reopen catches up overdue march, queue, phase and auth state',t=>{
 const dir=new URL('../data/',import.meta.url)
 mkdirSync(dir,{recursive:true})
 const folder=mkdtempSync(fileURLToPath(new URL('restart-',dir)))
 t.after(()=>rmSync(folder,{recursive:true,force:true}))
 let time=1800000000000
 const open=()=>new Game(sqlite(folder+'/test.db'),{scale:60,dev:true,now:()=>time})
 let game=open()
 try{
  const {session,data}=guest(game,'persistent')
  const {token}=data as {token:string}
  const call=(name:string,d:Data={})=>game.request(session,name,d).data as any
  call('dev.skipChapter',{chapter:5})
  call('team.save',team)
  call('city.upgrade',{building:'farm'})
  call('map.enter')
  const dest=call('map.search',{kind:'mob',level:1})
  call('march.start',{...dest,action:'raid',teamId:'1'})
  game.db.close();time+=8*DAY/60;game=open()
  game.tick()
  const resumed=game.request(null,'auth.resume',{token}).data as {player:Player}
  assert.equal(resumed.player.id,session.id)
  assert.equal(resumed.player.buildings.farm,2)
  assert.equal(resumed.player.mobLevel,1)
  assert.equal(call('season.info').season.phase,'争州')
  assert.equal(call('report.list').reports.length,1)
  assert.deepEqual(game.db.get<Realm>('realm:'+session.realmId)?.marches,{})
  game.tick();assert.equal(call('report.list').reports.length,1)
 }finally{game.db.close()}
})

async function client(port:number){
 const ws=new WebSocket('ws://127.0.0.1:'+port+'/ws')
 await once(ws,'open')
 let serial=0
 const inbox:any[]=[]
 const handlers=new Map<number,(m:any)=>void>()
 ws.on('message',bytes=>{
  const msg=JSON.parse(bytes.toString())
  if(msg.push)inbox.push(msg)
  else{handlers.get(msg.id)?.(msg);handlers.delete(msg.id)}
 })
 function request(type:string,data:Data={},op?:string):Promise<any>{
  const id=++serial
  return new Promise(resolve=>{handlers.set(id,resolve);ws.send(JSON.stringify({id,type,data,...op===undefined?{}:{op}}))})
 }
 return {ws,inbox,request}
}
test('HTTP and two WebSocket clients, authorization, validation, private pushes and chat',{timeout:8000},async t=>{
 const app=await listen({host:'127.0.0.1',port:0,guests:true,db:sqlite(':memory:')})
 t.after(()=>app.close())
 const base='http://127.0.0.1:'+app.port
 assert.equal((await (await fetch(base+'/health')).json() as any).ok,true)
 assert.equal((await (await fetch(base+'/config')).json() as any).map.tiles.length,22500)
 const a=await client(app.port),b=await client(app.port)
 assert.equal((await b.request('state.get')).error.code,'AUTH')
 const login=await a.request('auth.guest',{deviceId:'alice'})
 const realmId=(await a.request('realm.list')).data.selected
 const alice=(await a.request('realm.enter',{realmId,name:'Alice'})).data.player
 assert.ok(login.ok)
 assert.equal((await b.request('auth.guest',{deviceId:'alice'})).error.code,'AUTH')
 await b.request('auth.guest',{deviceId:'bob'})
 const other=await b.request('realm.enter',{realmId,name:'Bob'})
 assert.notEqual(alice.id,other.data.player.id)
 assert.equal((await a.request('dev.grant')).error.code,'FORBIDDEN')
 assert.equal((await a.request('troop.train',{count:-2,unit:'bow1'})).ok,false)
 assert.equal((await a.request('state.get',{admin:true})).ok,false)
 assert.equal(alice.mail,undefined)
 assert.equal(alice.mailUnread,3)
 const mail=(await a.request('mail.list')).data.mails.find((m:any)=>m.attachment).id
 assert.equal((await b.request('mail.claim',{id:mail})).ok,false)
 assert.equal((await a.request('mail.claim',{id:mail})).ok,true)
 assert.equal((await a.request('mail.claim',{id:mail})).ok,false)
 await a.request('chat.send',{channel:'world',text:'渡口见！'})
 const history=await b.request('chat.history',{channel:'world'})
 assert.equal(history.data.messages[0].text,'渡口见！')
 assert.ok(b.inbox.some(m=>m.push==='chat.message'))
 assert.ok(!b.inbox.some(m=>m.push==='player.update'&&m.data.id===alice.id))
 assert.equal((await a.request('auth.resume',{token:login.data.token})).data.player.id,alice.id)
 const again=await a.request('auth.guest',{deviceId:'alice',secret:login.data.secret})
 assert.ok(again.ok)
 assert.equal((await a.request('realm.enter',{realmId})).data.player.id,alice.id)
 assert.equal((await a.request('auth.resume',{token:login.data.token})).ok,false)
 const lookup={playerId:alice.id}
 assert.equal((await b.request('player.card',lookup)).data.online,true)
 const disconnected=once(a.ws,'close')
 a.ws.close();await disconnected
 assert.equal((await b.request('player.card',lookup)).data.online,false)
 const burst=await Promise.all(Array.from({length:65},()=>b.request('state.get')))
 assert.ok(burst.some(r=>r.error?.code==='RATE'))
 b.ws.close()
})

test('新设备登录会向旧连接推送 kicked 并关闭连接',{timeout:8000},async t=>{
 const app=await listen({host:'127.0.0.1',port:0,db:sqlite(':memory:')})
 t.after(()=>app.close())
 const a=await client(app.port),b=await client(app.port),c=await client(app.port)
 const credentials={username:'phone_user',password:'phone password'}
 assert.equal((await a.request('auth.register',credentials)).ok,true)
 const {selected}= (await a.request('realm.list')).data
 const role=(await a.request('realm.enter',{realmId:selected,name:'青山'})).data.player
 const closed=once(a.ws,'close')
 const logged=await b.request('auth.login',credentials)
 assert.equal(logged.ok,true)
 assert.equal((await closed)[0],4001)
 assert.equal(a.inbox.find(m=>m.push==='kicked')?.data.message,'账号已在其他设备登录')
 assert.equal((await b.request('realm.enter',{realmId:selected})).data.player.id,role.id)
 const changed=await b.request('account.password',{current:credentials.password,password:'new phone password'})
 assert.equal(changed.ok,true)
 assert.equal((await c.request('auth.resume',{token:logged.data.token})).error.code,'AUTH')
 const dropped=once(b.ws,'close')
 assert.equal((await c.request('auth.resume',{token:changed.data.token})).data.player.id,role.id)
 await dropped
 assert.ok(b.inbox.some(m=>m.push==='kicked'))
})

test('请求外层可带操作号，原样交给游戏；过长的报错',{timeout:8000},async t=>{
 const app=await listen({host:'127.0.0.1',port:0,guests:true,db:sqlite(':memory:')})
 t.after(()=>app.close())
 const seen:unknown[]=[],raw=app.game.request.bind(app.game)
 app.game.request=(s,type,d,op)=>{seen.push(op);return raw(s,type,d,op)}
 const a=await client(app.port)
 await a.request('auth.guest',{deviceId:'op'})
 const realmId=(await a.request('realm.list')).data.selected
 await a.request('realm.enter',{realmId,name:'Op'})
 assert.equal((await a.request('state.get',{},'tap-9')).ok,true)
 assert.equal(seen.at(-1),'tap-9')
 assert.equal((await a.request('state.get',{},'x'.repeat(65))).ok,false)
 assert.equal((await a.request('state.get')).ok,true);assert.equal(seen.at(-1),undefined)
 a.ws.close()
})

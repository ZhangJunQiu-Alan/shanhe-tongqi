import {fileURLToPath} from 'node:url'
import test from 'node:test'
import assert from 'node:assert/strict'
import {mkdirSync,mkdtempSync,rmSync} from 'node:fs'
import {once} from 'node:events'
import {WebSocket} from 'ws'
import {listen} from '../src/server.ts'
import {sqlite} from '../src/storage.ts'
import {Game} from '../src/game.ts'
import {DAY,type Data} from '../src/config.ts'
import type {Realm,Player} from '../src/model.ts'
import {neighbors,index} from '../src/hex.ts'
import {cfg} from '../src/config.ts'
import {team} from './support.ts'

test('SQLite reopen catches up overdue march, queue, phase and auth state',t=>{
 const dir=new URL('../data/',import.meta.url)
 mkdirSync(dir,{recursive:true})
 const folder=mkdtempSync(fileURLToPath(new URL('restart-',dir)))
 t.after(()=>rmSync(folder,{recursive:true,force:true}))
 let time=1800000000000
 const open=()=>new Game(sqlite(folder+'/test.db'),{scale:60,dev:true,now:()=>time})
 let game=open()
 try{
  const {session,data}=game.request(null,'auth.guest',{deviceId:'persistent'})
  const {token}=data as {token:string}
  const call=(name:string,d:Data={})=>game.request(session,name,d).data as any
  call('dev.skipChapter',{chapter:4})
  call('team.save',team)
  call('city.upgrade',{building:'farm'})
  const {spawn}=call('map.enter')
  const dest=neighbors(spawn).find(p=>cfg.map.tiles[index(p)].level===1)!
  call('march.start',{...dest,action:'occupy',teamId:'1'})
  game.db.close();time+=8*DAY/60;game=open()
  game.tick()
  const resumed=game.request(null,'auth.resume',{token}).data as {player:Player}
  assert.equal(resumed.player.id,session.id)
  assert.equal(resumed.player.buildings.farm,2)
  assert.deepEqual(resumed.player.lands,[dest])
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
 function request(type:string,data:Data={}):Promise<any>{
  const id=++serial
  return new Promise(resolve=>{handlers.set(id,resolve);ws.send(JSON.stringify({id,type,data}))})
 }
 return {ws,inbox,request}
}
test('HTTP and two WebSocket clients, authorization, validation, private pushes and chat',{timeout:8000},async t=>{
 const app=await listen({host:'127.0.0.1',port:0,db:sqlite(':memory:')})
 t.after(()=>app.close())
 const base='http://127.0.0.1:'+app.port
 assert.equal((await (await fetch(base+'/health')).json() as any).ok,true)
 assert.equal((await (await fetch(base+'/config')).json() as any).map.tiles.length,22500)
 const a=await client(app.port),b=await client(app.port)
 assert.equal((await b.request('state.get')).error.code,'AUTH')
 const login=await a.request('auth.guest',{deviceId:'alice'})
 assert.ok(login.ok)
 assert.equal((await b.request('auth.guest',{deviceId:'alice'})).error.code,'AUTH')
 const other=await b.request('auth.guest',{deviceId:'bob'})
 assert.notEqual(login.data.player.id,other.data.player.id)
 assert.equal((await a.request('dev.grant')).error.code,'FORBIDDEN')
 assert.equal((await a.request('troop.train',{count:-2,troop:'bow'})).ok,false)
 assert.equal((await a.request('state.get',{admin:true})).ok,false)
 assert.equal(login.data.player.mail,undefined)
 assert.equal(login.data.player.mailUnread,2)
 const mail=(await a.request('mail.list')).data.mails[0].id
 assert.equal((await b.request('mail.claim',{id:mail})).ok,false)
 assert.equal((await a.request('mail.claim',{id:mail})).ok,true)
 assert.equal((await a.request('mail.claim',{id:mail})).ok,false)
 await a.request('chat.send',{channel:'world',text:'渡口见！'})
 const history=await b.request('chat.history',{channel:'world'})
 assert.equal(history.data.messages[0].text,'渡口见！')
 assert.ok(b.inbox.some(m=>m.push==='chat.message'))
 assert.ok(!b.inbox.some(m=>m.push==='player.update'&&m.data.id===login.data.player.id))
 assert.equal((await a.request('auth.resume',{token:login.data.token})).data.player.id,login.data.player.id)
 const again=await a.request('auth.guest',{deviceId:'alice',secret:login.data.secret})
 assert.equal(again.data.player.id,login.data.player.id)
 assert.equal((await a.request('auth.resume',{token:login.data.token})).ok,false)
 const burst=await Promise.all(Array.from({length:65},()=>b.request('state.get')))
 assert.ok(burst.some(r=>r.error?.code==='RATE'))
 a.ws.close();b.ws.close()
})

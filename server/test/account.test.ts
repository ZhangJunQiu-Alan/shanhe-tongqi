import test from 'node:test'
import assert from 'node:assert/strict'
import {Game,type Session} from '../src/core/game.ts'
import {hash} from '../src/account/account.ts'
import {newPlayer,newRealm,type Realm} from '../src/core/model.ts'
import {sqlite} from '../src/core/storage.ts'
import {cfg,DAY,Failure} from '../src/core/config.ts'
import {setup} from './support.ts'

const creds={username:'Settler_1',password:'first password'}
const matches=(code:string,message?:string)=>(e:unknown)=>e instanceof Failure&&e.code===code&&(!message||e.message===message)
const list=(g:Game,s:Session)=>g.request(s,'realm.list').data as {selected:string,realms:{id:string,count:number,cap:number,status:string,day:number,role:{name:string,keep:number}|null}[]}
const enter=(g:Game,s:Session,realmId:string,name?:string)=>g.request(s,'realm.enter',name===undefined?{realmId}:{realmId,name})

test('注册、大小写不敏感登录与重名，失败同时按用户名和来源限次',async t=>{
 const {db,game,advance}=setup(t)
 const register=(username:string,password=creds.password)=>game.requestAccount(null,'auth.register',{username,password})
 await assert.rejects(register('bad!'),/1–8 个汉字/)
 await assert.rejects(register('valid','short'),/密码/)
 const a=await register(creds.username)
 await assert.rejects(register('settler_1'),matches('TAKEN'))
 const raced=await Promise.allSettled([register('race_name'),register('RACE_NAME')])
 assert.deepEqual(raced.map(r=>r.status).sort(),['fulfilled','rejected'])
 assert.ok(!JSON.stringify(db.get('account:'+a.session.accountId)).includes(creds.password))
 const login=(username:string,password:string,source:string)=>game.requestAccount(null,'auth.login',{username,password},source)
 const mismatch=matches('AUTH','用户名或密码错误')
 await assert.rejects(login('nobody','wrong','first'),mismatch)
 for(let i=0;i<5;i++)await assert.rejects(login(i%2?'settler_1':creds.username,'wrong','from'+i),mismatch)
 await assert.rejects(login(creds.username,creds.password,'another'),matches('RATE'))
 for(let i=0;i<12;i++)await assert.rejects(login('missing'+i,'wrong','many'),mismatch)
 await assert.rejects(login(creds.username,creds.password,'many'),matches('RATE'))
 advance(5*60000+1)
 const b=await login('settler_1',creds.password,'many')
 assert.equal(b.session.accountId,a.session.accountId)
 assert.throws(()=>game.request(a.session,'realm.list'),matches('AUTH'))
 assert.throws(()=>game.request(null,'auth.resume',{token:(a.data as {token:string}).token}),matches('AUTH'))
})

test('选区、满员、同区名字唯一，过开荒仍可加入并领取补给',async t=>{
 const {db,game,advance,join,now}=setup(t,true,60)
 const first=join('started'),realmId=first.session.realmId
 advance(8*DAY/60)
 const late=await game.requestAccount(null,'auth.register',creds)
 assert.equal(list(game,late.session).selected,realmId)
 assert.equal(list(game,late.session).realms[0].day,9)
 assert.deepEqual(list(game,late.session).realms[0].role,null)
 assert.throws(()=>enter(game,late.session,realmId,'甲乙丙丁戊己庚辛壬'),/1–8/)
 assert.throws(()=>enter(game,late.session,realmId,'代练王'),/不当用语/)
 const a=enter(game,late.session,realmId,'青山')
 const player=(a.data as any).player
 assert.equal(player.bag.rename,undefined)
 assert.equal(player.protectedUntil-now(),48*3600000/60)
 assert.equal(db.get<any>('player:'+player.id).mail.find((m:any)=>m.title==='新手补给').rewards.speedups,2)
 const other=game.request(null,'auth.guest',{deviceId:'other'})
 assert.throws(()=>enter(game,other.session,realmId,'青山'),matches('TAKEN'))
 assert.throws(()=>game.request(first.session,'player.rename',{name:'青山'}),matches('TAKEN'))
 const w=db.get<Realm>('realm:'+realmId)!
 for(let i=Object.keys(w.roster).length;i<cfg.map.realmCap;i++)w.roster['fill'+i]={name:'fill'+i,merit:0,allianceId:null}
 db.put('realm:'+realmId,w,db.dueAt('realm:'+realmId))
 const opened=list(game,other.session)
 assert.equal(opened.realms.length,2)
 assert.equal(opened.realms[0].status,'full')
 assert.notEqual(opened.selected,realmId)
 assert.throws(()=>enter(game,other.session,realmId,'白水'),matches('FULL'))
 assert.equal(enter(game,a.session,realmId).session.id,a.session.id)
 const b=enter(game,a.session,opened.selected,'青山')
 assert.notEqual(b.session.id,a.session.id)
 const saved=list(game,b.session)
 assert.equal(saved.selected,opened.selected)
 assert.deepEqual(saved.realms.map(r=>r.role),[{name:'青山',keep:1},{name:'青山',keep:1}])
 game.request(b.session,'account.erase',{name:'青山'})
 assert.equal(db.get('player:'+a.session.id),undefined)
 assert.equal(db.get('player:'+b.session.id),undefined)
})

test('旧设备存档须先绑定账号，进度保留；不接受新游客，改密和注销撤销凭据',async t=>{
 const db=sqlite(':memory:');t.after(()=>db.close())
 const now=1800000000000,w=newRealm(now,1),p=newPlayer(w,now)
 p.buildings.keep=5;w.roster[p.id]={name:p.name,merit:p.merit,allianceId:p.allianceId}
 const token='old-session-token-abcdef',secret='old-device-secret-abcdef',deviceId='legacy-device'
 const old={id:p.id,realmId:w.id}
 db.put('realm:'+w.id,w);db.put('player:'+p.id,p)
 db.put('device:'+hash(deviceId),{...old,secretHash:hash(secret),tokenHash:hash(token)})
 db.put('owner:'+p.id,'device:'+hash(deviceId));db.put('token:'+hash(token),old)
 const game=new Game(db,{now:()=>now})
 assert.equal((game.request(null,'auth.resume',{token}).data as any).player,undefined)
 const guest=game.request(null,'auth.guest',{deviceId,secret})
 assert.equal(guest.session.id,p.id)
 for(const [type,d] of [['realm.list',{}],['realm.enter',{realmId:w.id}],['state.get',{}]] as const)assert.throws(()=>game.request(guest.session,type,d),matches('BIND'))
 assert.throws(()=>game.request(null,'auth.guest',{deviceId:'brand-new'}),matches('AUTH'))
 assert.throws(()=>game.request(null,'auth.resume',{token}),matches('AUTH'))
 const bound=await game.requestAccount(guest.session,'account.bind',creds)
 assert.equal(bound.session.id,p.id)
 assert.equal((game.request(bound.session,'state.get').data as any).player.buildings.keep,5)
 assert.throws(()=>game.request(null,'auth.guest',{deviceId,secret}),matches('AUTH'))
 const other=await game.requestAccount(null,'auth.login',creds)
 const oldToken=(other.data as {token:string}).token
 assert.throws(()=>game.request(bound.session,'state.get'),matches('AUTH'))
 await assert.rejects(game.requestAccount(other.session,'account.password',{current:'wrong',password:'new password'}),/当前密码错误/)
 const changed=await game.requestAccount(other.session,'account.password',{current:creds.password,password:'new password'})
 assert.throws(()=>game.request(null,'auth.resume',{token:oldToken}),matches('AUTH'))
 assert.throws(()=>game.request(other.session,'city.collect'),matches('AUTH'))
 await assert.rejects(game.requestAccount(null,'auth.login',creds),matches('AUTH'))
 const logged=await game.requestAccount(null,'auth.login',{...creds,password:'new password'})
 const current=(logged.data as {token:string}).token
 assert.equal(logged.session.id,changed.session.id)
 game.request(logged.session,'account.erase',{name:p.name})
 assert.equal(db.get('player:'+p.id),undefined)
 assert.throws(()=>game.request(null,'auth.resume',{token:current}),matches('AUTH'))
 await assert.rejects(game.requestAccount(null,'auth.login',{...creds,password:'new password'}),matches('AUTH'))
})

test('旧档有多个区时，人多的排第一；新人只见第一个未满的区，已有角色的区照常可见',async t=>{
 const db=sqlite(':memory:');t.after(()=>db.close())
 const now=1800000000000,small=newRealm(now-DAY,1),big=newRealm(now,1)
 for(const [w,n] of [[small,1],[big,2]] as const){
  for(let i=0;i<n;i++){const p=newPlayer(w,now);w.roster[p.id]={name:p.name,merit:0,allianceId:null};db.put('player:'+p.id,p)}
  db.put('realm:'+w.id,w)
 }
 const old=Object.keys(small.roster)[0];db.put('device:'+hash('legacy-device'),{id:old,realmId:small.id,secretHash:hash('old-device-secret-abcdef'),tokenHash:hash('old-session-token-abcdef')});db.put('owner:'+old,'device:'+hash('legacy-device'))
 const game=new Game(db,{now:()=>now})
 const fresh=await game.requestAccount(null,'auth.register',creds)
 assert.deepEqual(list(game,fresh.session).realms.map(r=>r.id),[big.id]);assert.equal(list(game,fresh.session).selected,big.id)
 const bound=await game.requestAccount(game.request(null,'auth.guest',{deviceId:'legacy-device',secret:'old-device-secret-abcdef'}).session,'account.bind',{username:'veteran',password:'veteran pass'})
 assert.deepEqual(list(game,bound.session).realms.map(r=>r.id),[big.id,small.id]);assert.equal(list(game,bound.session).selected,small.id)
})

test('开发服的游客绑定后可以在另一台设备登录，账号下的角色进度不丢',async t=>{
 const {game,join}=setup(t,true)
 const guest=join('guest')
 guest.call('dev.grant',{items:{tokens:20}})
 const tokens=guest.state().items.tokens
 await game.requestAccount(guest.session,'account.bind',creds)
 const other=await game.requestAccount(null,'auth.login',creds,'another device')
 assert.equal(other.session.id,guest.id)
 assert.equal((game.request(other.session,'state.get').data as any).player.items.tokens,tokens)
 assert.throws(()=>guest.call('state.get'),matches('AUTH'))
 assert.throws(()=>game.request(null,'auth.guest',{deviceId:'guest',secret:guest.auth.secret}),matches('AUTH'))
})

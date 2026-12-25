import test from 'node:test'
import assert from 'node:assert/strict'
import {execFileSync} from 'node:child_process'
import {copyFileSync,mkdtempSync,readFileSync,rmSync,writeFileSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {connect} from 'node:net'
import {fileURLToPath} from 'node:url'
import {listen} from '../src/server.ts'
import {sqlite} from '../src/storage.ts'
import {newer,release} from '../src/release.ts'
import {BODY,crashes,receive,RECENT,SIGNS} from '../src/crash.ts'
import {day,dayKey,KEEP} from '../src/stats.ts'
import {DAY} from '../src/config.ts'
import type {Player,Realm} from '../src/model.ts'
import {Game} from '../src/game.ts'
import {setup,team} from './support.ts'

const at=(f:string)=>fileURLToPath(new URL('../../'+f,import.meta.url))
const entry=(x={})=>({kind:'script',version:'0.2.0',model:'Pixel 7',os:'Android 15',screen:'city',vram:120,mem:900,total:3800,text:'Invalid access to key 5',stack:'res://scripts/a.gd:12 f\nres://scripts/main.gd:3 go',n:3,...x})
const folder=(t:{after:(f:()=>void)=>void})=>{const d=mkdtempSync(join(tmpdir(),'ops-'));t.after(()=>rmSync(d,{recursive:true,force:true}));return d}

test('版本公告：逐项覆盖、填错当没填、最低版不高过最新版',()=>{
 const base={latest:'0.2.0',min:'0.1.0',url:'',notes:{zh:'旧',en:'old'}}
 assert.deepEqual(release({},base),base)
 assert.deepEqual(release({latest:'0.3.0',url:'https://a.b/c.apk',notes:{zh:'新'}},base),{latest:'0.3.0',min:'0.1.0',url:'https://a.b/c.apk',notes:{zh:'新',en:'old'}})
 assert.deepEqual(release({latest:3,min:'abc',url:'javascript:alert(1)',notes:null},base),base)
 assert.equal(release({min:'9.0.0'},base).min,'0.2.0')
 assert.deepEqual(release(null,null),{latest:'0',min:'0',url:'',notes:{zh:'',en:''}})
 assert.ok(newer('0.10.0','0.9.9')&&newer('1.0','0.9.9')&&!newer('0.2','0.2.0')&&!newer('0.1.9','0.2.0'))
 // 仓库自带的公告不得领先于客户端，否则刚打的包就会催人更新
 const mine=/config\/version="([\d.]+)"/.exec(readFileSync(at('client/project.godot'),'utf8'))![1]
 assert.ok(!newer(JSON.parse(readFileSync(at('server/release.json'),'utf8')).latest,mine))
})
test('打包版本：名照抄，码递增，倒退则停',t=>{
 const d=folder(t),preset=d+'/p.cfg',project=d+'/g.godot'
 copyFileSync(at('client/export_presets.cfg'),preset)
 const run=(v:string)=>{writeFileSync(project,`config/version="${v}"\n`);execFileSync('python3',[at('native/version.py'),project,preset],{stdio:'pipe'});return readFileSync(preset,'utf8')}
 assert.match(run('0.12.3'),/version\/code=12003\nversion\/name="0.12.3"/)
 assert.match(run('1.0.0'),/version\/code=1000000\nversion\/name="1.0.0"/)
 assert.throws(()=>run('0.99.0'));assert.throws(()=>run('1.0'))
})
test('错误上报：合并、清洗、上限',t=>{
 const db=sqlite(':memory:');t.after(()=>db.close())
 receive(db,{reports:[entry(),entry({text:'Invalid access to key 77',n:2})]},1000)
 let c=crashes(db)
 assert.equal(Object.keys(c.signs).length,1)
 assert.deepEqual([c.recent.length,...Object.values(c.signs).map(s=>[s.times,s.reports])],[2,[5,2]])
 const token='aB3'+'x9_-Zk'.repeat(7)
 receive(db,{reports:[entry({text:`名号甲乙 ${token} 10.0.0.12:8787 \u001b[31m\u202e`,model:'M\u001b[2J',screen:'../x',name:'甲乙',token})]},2000)
 const raw=JSON.stringify(crashes(db))
 for(const bad of ['甲','aB3','10.0.0.12','\\u001b','\u202e','../'])assert.ok(!raw.includes(bad),bad)
 for(const bad of [null,{},{reports:[]},{reports:Array(6).fill(entry())},{reports:[entry({kind:'x'})]},{reports:[entry({version:'<b>'})]},{reports:[entry({text:''})]},{reports:[null]}])assert.throws(()=>receive(db,bad,1))
 receive(db,{reports:[entry({kind:'exit',text:'',stack:'',n:-5,vram:'x',mem:1e99})]},3000)
 assert.deepEqual([crashes(db).recent[0].n,crashes(db).recent[0].vram,crashes(db).recent[0].mem],[1,0,0])
 // 灌进大量互不相同的错误：总量有顶，常见的真错仍在
 const letters=(i:number)=>[...String(i)].map(x=>'abcdefghij'[+x]).join('')
 for(let i=0;i<400;i++)receive(db,{reports:[entry({text:letters(i)+'界'.repeat(300)+'y'.repeat(900),stack:letters(i)+'z'.repeat(5000)})]},4000+i)
 c=crashes(db)
 assert.equal(Object.keys(c.signs).length,SIGNS);assert.equal(c.recent.length,RECENT)
 assert.ok(Object.values(c.signs).some(s=>s.reports===2))
 assert.ok(JSON.stringify(c).length<350000)
})
test('公网接口：版本、上报的大小与频率，且无处可查看',{timeout:20000},async t=>{
 const db=sqlite(':memory:'),app=await listen({host:'127.0.0.1',port:0,db,notice:()=>release({latest:'0.5.0'},{})})
 t.after(()=>app.close())
 const base='http://127.0.0.1:'+app.port,post=(body:string)=>fetch(base+'/crash',{method:'POST',body})
 assert.equal((await (await fetch(base+'/version')).json() as any).latest,'0.5.0')
 const first=await fetch(base+'/config'),tag=first.headers.get('etag')!
 await first.arrayBuffer()
 assert.equal((await fetch(base+'/config',{headers:{'if-none-match':tag}})).status,304)
 assert.equal((await post(JSON.stringify({reports:[entry()]}))).status,200)
 assert.equal((await post('{')).status,400)
 assert.equal((await post('x'.repeat(BODY+1))).status,413)
 // 不报长度、分块硬灌的也在上限处截断
 const chunked=await new Promise<string>(resolve=>{
  let out=''
  const s=connect(app.port,'127.0.0.1',()=>{s.write('POST /crash HTTP/1.1\r\nHost: x\r\nTransfer-Encoding: chunked\r\n\r\n');for(let i=0;i<40;i++)s.write('400\r\n'+'x'.repeat(1024)+'\r\n')})
  s.on('data',b=>out+=b);s.on('error',()=>{});s.on('close',()=>resolve(out))
 })
 assert.match(chunked,/ 413 /)
 const codes=await Promise.all(Array.from({length:8},()=>post(JSON.stringify({reports:[entry()]})).then(r=>r.status)))
 assert.ok(codes.includes(429)&&codes.filter(c=>c===200).length<=6)
 for(const p of ['/crash','/crashes','/stats'])assert.equal((await fetch(base+p)).status,404)
 assert.ok(!JSON.stringify(crashes(db)).includes('127.0.0.1'))
})
test('留存：新增、活跃、次日、七日、在线、战斗、招募与步骤',t=>{
 const {db,join,advance,start,now}=setup(t,true)
 const a=join('a'),b=join('b'),zero=()=>day(db,start)!
 assert.deepEqual([zero().fresh,zero().active],[2,2])
 for(let i=0;i<3;i++){advance(30000);a.call('state.get')}
 advance(90000);a.call('state.get') // 隔得久了不算在线
 assert.equal(zero().online,90000)
 a.call('city.collect');a.call('recruit.draw',{count:10})
 a.call('team.save',team);a.call('campaign.fight',{stageId:'stage1',teamId:'1'});a.call('campaign.fight',{stageId:'stage1',teamId:'1'})
 assert.deepEqual([zero().draws,zero().battles],[10,2])
 assert.deepEqual([zero().steps.collect,zero().steps.draw,zero().steps.team],[1,1,1])
 // 失败的请求不计数
 assert.throws(()=>b.call('recruit.draw',{count:3}));assert.equal(zero().draws,10)
 advance(DAY);a.call('state.get');a.call('state.get');b.call('state.get')
 assert.deepEqual([zero().back1,day(db,now())!.active,day(db,now())!.fresh],[2,2,0])
 advance(6*DAY);a.call('state.get')
 assert.deepEqual([zero().back1,zero().back7],[2,1])
 // 只有汇总：统计里没有任何人的编号与名号；注销后也查不到
 const id=a.id,name=a.state().name
 a.call('account.erase',{name})
 const kept=[...db.keys('stats'),'ops:crash'].map(k=>k+JSON.stringify(db.get(k)??'')).join()
 assert.ok(!kept.includes(id)&&!kept.includes(name));assert.equal(db.get('player:'+id),undefined)
 advance((KEEP+2)*DAY);b.call('state.get')
 assert.ok(!db.keys('stats:').includes('stats:'+dayKey(start)))
})
test('旧存档：启用前建的城不混入新增与留存，照常启动；gm 能列出',t=>{
 const file=folder(t)+'/old.sqlite',yesterday=Date.now()-DAY
 const gm=(...a:string[])=>execFileSync('node',[at('server/scripts/gm.ts'),...a],{env:{...process.env,DB:file},encoding:'utf8'})
 let db=sqlite(file)
 db.close();assert.match(gm('stats'),/尚无统计/);assert.match(gm('crashes'),/没有收到/)
 db=sqlite(file)
 const game=(now:number)=>new Game(db,{now:()=>now})
 const {session}=game(yesterday).request(null,'auth.guest',{deviceId:'old'})
 for(const k of db.keys('stats'))db.remove(k) // 抹成升级前的样子
 const p=db.get<Player>('player:'+session.id)!;delete (p as Partial<Player>).seen;db.put('player:'+session.id,p)
 const w=db.get<Realm>('realm:'+session.realmId)!;db.put('realm:'+w.id,w,0)
 const g=game(Date.now());g.tick()
 g.request(session,'city.collect');g.request(null,'auth.guest',{deviceId:'new'})
 assert.equal(day(db,yesterday),undefined)
 const d=day(db,Date.now())!
 assert.deepEqual([d.fresh,d.active,d.steps.collect],[1,2,undefined])
 receive(db,{reports:[entry()]},Date.now());db.close()
 const s=gm('stats'),c=gm('crashes'),sign=/^([0-9a-f]{8}) /m.exec(c)![1]
 assert.match(s,/次日留存/);assert.match(s,/第1章 安家落户 +2/)
 assert.match(c,/Invalid access/);assert.match(gm('crashes',sign),/main\.gd:3 go/)
})

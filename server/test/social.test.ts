import test from 'node:test'
import assert from 'node:assert/strict'
import {mask} from '../src/moderation.ts'
import {Game} from '../src/game.ts'
import {sqlite} from '../src/storage.ts'
import type {Push} from '../src/context.ts'
import {setup} from './support.ts'
import {neighbors} from '../src/hex.ts'
import {passable} from '../src/world.ts'

test('sensitive words are masked through spacing, width and case, without harming normal words',()=>{
 assert.deepEqual(mask('今夜子时攻城'),{text:'今夜子时攻城',hit:false})
 assert.equal(mask('你个傻 逼。').text,'你个＊ ＊。')
 assert.equal(mask('傻-逼').hit,true)
 assert.equal(mask('ＦＵＣＫ you').text,'＊＊＊＊ you')
 assert.equal(mask('usb 线').hit,false)
 assert.equal(mask('𠮷傻逼').text,'𠮷＊＊')
})
test('names are refused, chat is masked, repeats are refused',t=>{
 const {join,advance}=setup(t,true),a=join('a')
 assert.throws(()=>a.call('player.rename',{name:'代 练王'}),/不当用语/)
 assert.equal(a.call('chat.send',{channel:'world',text:'找代练吗'}).message.text,'找＊＊吗')
 advance(2000)
 a.call('chat.send',{channel:'world',text:'共守白榆'});advance(2000)
 assert.throws(()=>a.call('chat.send',{channel:'world',text:'共守白榆'}),/重复/)
})
test('blocking hides history only for the blocker',t=>{
 const {join}=setup(t,true),a=join('a'),b=join('b')
 a.call('chat.send',{channel:'world',text:'借过'})
 b.call('player.block',{playerId:a.id})
 assert.equal(b.call('chat.history',{channel:'world'}).messages.length,0)
 assert.equal(a.call('chat.history',{channel:'world'}).messages.length,1)
 assert.throws(()=>b.call('player.block',{playerId:b.id}))
 b.call('player.unblock',{playerId:a.id})
 assert.equal(b.call('chat.history',{channel:'world'}).messages.length,1)
})
test('five separate reporters mute a speaker for an hour; duplicates and newcomers do not count',t=>{
 const {join,advance}=setup(t,true),a=join('a'),id=a.call('chat.send',{channel:'world',text:'某句恶言'}).message.id
 const say={channel:'world',messageId:id,reason:'辱骂'}
 assert.throws(()=>join('new').call('chat.report',say),/5级/)
 const crowd=Array.from({length:5},(_,i)=>join('r'+i))
 for(const [i,r] of crowd.entries()){
  r.call('dev.skipChapter',{chapter:7});r.call('chat.report',say)
  assert.throws(()=>r.call('chat.report',say),/已举报/)
  if(i===3){advance(1500);a.call('chat.send',{channel:'world',text:'还能说话'})}
 }
 advance(1500)
 assert.throws(()=>a.call('chat.send',{channel:'world',text:'再说一句'}),/禁言/)
 assert.equal(a.state().mail[0].title,'禁言告示')
 advance(3600000)
 a.call('chat.send',{channel:'world',text:'受教了'})
})
test('map movement reaches those involved or watching, and nobody else',t=>{
 const db=sqlite(':memory:');t.after(()=>db.close())
 const sent:Push[]=[],game=new Game(db,{dev:true,now:()=>1800000000000,send:e=>sent.push(e)})
 const join=(deviceId:string)=>{
  const s=game.request(null,'auth.guest',{deviceId}).session,call=(type:string,d={})=>game.request(s,type,d).data as any
  call('dev.skipChapter',{chapter:7})
  call('team.save',{teamId:'1',heroIds:['h10','h21','h11'],troops:[100,100,100],formation:'wedge'})
  return {id:s.id,call,home:call('map.enter').spawn}
 }
 const a=join('a'),b=join('b'),far=join('far')
 b.call('map.view',{...a.home,radius:5});sent.length=0
 a.call('march.start',{...neighbors(a.home).find(passable)!,teamId:'1',action:'scout'})
 const to=sent.filter(e=>e.push==='march.update').flatMap(e=>e.to)
 assert.ok(to.includes(a.id)&&to.includes(b.id)&&!to.includes(far.id))
 sent.length=0
 assert.ok(a.call('city.collect').player)
 assert.equal(sent.filter(e=>e.push==='player.update').length,0)
})

test('换机迁移：一次一码，过期作废，旧设备随即失效',t=>{
 const env=setup(t),a=env.join('old'),{code}=a.call('account.code')
 assert.match(code,/^[A-Z2-9]{4}-[A-Z2-9]{4}-[A-Z2-9]{4}$/)
 const redeem=(code:string,deviceId:string)=>env.game.request(null,'auth.redeem',{code,deviceId})
 assert.throws(()=>redeem('AAAA-AAAA-AAAA','new'),/无效/)
 const moved=redeem(code.toLowerCase(),'new')
 assert.equal(moved.session.id,a.id)
 assert.throws(()=>redeem(code,'third'),/无效/)
 assert.throws(()=>env.game.request(null,'auth.resume',{token:a.auth.token}),/登录/)
 const secret=(moved.data as any).secret
 assert.equal(env.game.request(null,'auth.guest',{deviceId:'new',secret}).session.id,a.id)
 const late=a.call('account.code').code
 env.advance(16*60000)
 assert.throws(()=>redeem(late,'fourth'),/过期/)
})
test('注销：让出盟主与土地，角色与战报一并抹去',t=>{
 const env=setup(t,true),a=env.join('a'),b=env.join('b')
 a.high();b.high()
 const id=a.call('alliance.create',{name:'长风'}).alliance.id
 b.call('alliance.apply',{allianceId:id});a.call('alliance.approve',{playerId:b.id})
 a.call('chat.send',{channel:'world',text:'后会有期'})
 const {name,home}=a.state()
 assert.throws(()=>a.call('account.erase',{name:'不是我'}),/确认/)
 a.call('account.erase',{name})
 const w=b.realm()
 assert.equal(w.alliances[id].roles[b.id],'leader')
 assert.ok(!w.roster[a.id]&&!w.homes[home!.q+','+home!.r]&&!w.arena.includes(a.id))
 assert.ok(!Object.values(w.chat).flat().some(m=>m.playerId===a.id))
 assert.deepEqual(env.db.keys('report:'+a.id),[])
 assert.throws(()=>a.call('state.get'),/不存在/)
 assert.notEqual(env.join('a').id,a.id)
 b.call('rank.list',{kind:'player'});b.call('alliance.info')
})
test('门户洞开之盟来者即入，关门后须批复',t=>{
 const {join}=setup(t,true),[a,b,c]=['a','b','c'].map(join)
 for(const p of [a,b,c])p.high()
 const id=a.call('alliance.create',{name:'长风盟',open:true}).alliance.id
 b.call('alliance.apply',{allianceId:id});assert.equal(b.state().allianceId,id)
 assert.throws(()=>b.call('alliance.door',{open:false}))
 a.call('alliance.door',{open:false});c.call('alliance.apply',{allianceId:id});assert.equal(c.state().allianceId,null)
 a.call('alliance.approve',{playerId:c.id});assert.equal(c.state().allianceId,id)
})

import test from 'node:test'
import assert from 'node:assert/strict'
import {mask} from '../src/core/moderation.ts'
import {Game} from '../src/core/game.ts'
import {sqlite} from '../src/core/storage.ts'
import type {Push} from '../src/core/context.ts'
import {guest,setup} from './support.ts'
import {neighbors} from '../src/core/hex.ts'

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
  r.call('dev.skipChapter',{chapter:8});r.call('chat.report',say)
  assert.throws(()=>r.call('chat.report',say),/已举报/)
  if(i===3){advance(1500);a.call('chat.send',{channel:'world',text:'还能说话'})}
 }
 advance(1500)
 assert.throws(()=>a.call('chat.send',{channel:'world',text:'再说一句'}),/禁言/)
 assert.equal(a.state().mail[0].title,'禁言通知')
 advance(3600000)
 a.call('chat.send',{channel:'world',text:'受教了'})
})
test('map movement reaches those involved or watching, and nobody else',t=>{
 const db=sqlite(':memory:');t.after(()=>db.close())
 const sent:Push[]=[],game=new Game(db,{dev:true,now:()=>1800000000000,send:e=>sent.push(e)})
 const join=(deviceId:string)=>{
  const s=guest(game,deviceId).session,call=(type:string,d={})=>game.request(s,type,d).data as any
  call('dev.skipChapter',{chapter:8})
  call('team.save',{teamId:'1',heroIds:['h10','h21','h11'],troops:[100,100,100],formation:'wedge'})
  return {id:s.id,call,home:call('map.enter').spawn}
 }
 const a=join('a'),b=join('b'),far=join('far')
 b.call('map.view',{...a.home,radius:5});sent.length=0
 a.call('march.start',{...neighbors(a.home)[0],teamId:'1',action:'scout'})
 const to=sent.filter(e=>e.push==='march.update').flatMap(e=>e.to)
 assert.ok(to.includes(a.id)&&to.includes(b.id)&&!to.includes(far.id))
 sent.length=0
 assert.ok(a.call('city.collect').player)
 assert.equal(sent.filter(e=>e.push==='player.update').length,0)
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
 assert.throws(()=>a.call('state.get'),/请先登录/)
 assert.notEqual(env.join('a').id,a.id)
 b.call('rank.list',{kind:'player'});b.call('alliance.info')
})
test('自由加入之盟来者即入，改为申请后须批复',t=>{
 const {join}=setup(t,true),[a,b,c]=['a','b','c'].map(join)
 for(const p of [a,b,c])p.high()
 const id=a.call('alliance.create',{name:'长风盟',mode:'open'}).alliance.id
 b.call('alliance.apply',{allianceId:id});assert.equal(b.state().allianceId,id)
 assert.throws(()=>b.call('alliance.recruit',{mode:'review'}))
 a.call('alliance.recruit',{mode:'review'});c.call('alliance.apply',{allianceId:id});assert.equal(c.state().allianceId,null)
 a.call('alliance.approve',{playerId:c.id});assert.equal(c.state().allianceId,id)
})

test('player cards show public values and chat captures the sender at send time',t=>{
 const {join,game,db}=setup(t,true),a=join('a'),b=join('b')
 a.high()
 const saved=a.state()
 game.online=(realm,id)=>realm===a.session.realmId&&id===a.id
 const card=b.call('player.card',{playerId:a.id})
 assert.deepEqual(Object.keys(card).sort(),['id','name','keep','power','merit','alliance','skin','online','seen','home','heroes','friend','blocked','sameAlliance','canInvite'].sort())
 assert.equal(card.online,true)
 assert.equal(card.seen,saved.seen)
 assert.equal(card.power,saved.power!.total)
 assert.equal(card.keep,saved.buildings.keep)
 assert.deepEqual(card.home,saved.home)
 assert.deepEqual(card.heroes.map((h:{id:string})=>h.id),Object.keys(saved.power!.heroes).slice(0,3))
 assert.equal(b.call('player.card',{playerId:b.id}).online,false)
 assert.throws(()=>b.call('player.card',{playerId:'__proto__'}),/未找到/)
 assert.throws(()=>b.call('player.card',{playerId:a.id,keep:20}))
 b.call('friend.add',{playerId:a.id})
 b.call('player.block',{playerId:a.id})
 const flags=b.call('player.card',{playerId:a.id})
 assert.equal(flags.friend,true);assert.equal(flags.blocked,true)
 const {id,name}=a.call('alliance.create',{name:'长风'}).alliance
 const message=a.call('chat.send',{channel:'world',text:'来聊天'}).message
 assert.deepEqual([message.keep,message.alliance,message.role,message.hero],[card.keep,name,'leader',card.heroes[0].id])
 assert.deepEqual(a.call('player.card',{playerId:a.id}).alliance,{id,name,role:'leader'})
 assert.equal(b.call('chat.history',{channel:'world'}).messages.length,0)
 b.call('player.unblock',{playerId:a.id})
 const w=a.realm(),legacy={id:'legacy',channel:'world',playerId:a.id,name:saved.name,text:'旧消息',at:saved.seen}
 w.chat.world.unshift(legacy);db.put('realm:'+w.id,w)
 assert.deepEqual(b.call('chat.history',{channel:'world'}).messages,[legacy,message])
})

test('direct history clears unread while honoring a subsequent block',t=>{
 const {join}=setup(t,true),a=join('a'),b=join('b')
 a.call('chat.send',{channel:'private',to:b.id,text:'你好'})
 b.call('player.block',{playerId:a.id})
 const history=b.call('chat.history',{channel:'private',to:a.id})
 assert.deepEqual(history.messages,[])
 assert.equal(history.player.peers[a.id].unread,0)
})

test('alliance invitations use mail, permissions, blocking and live capacity',t=>{
 const env=setup(t,true),[a,officer,member,target]=['a','officer','member','target'].map(env.join)
 for(const p of [a,officer,member,target])p.call('dev.skipChapter',{chapter:8})
 const allianceId=a.call('alliance.create',{name:'长风盟',mode:'open'}).alliance.id
 const to={playerId:target.id}
 for(const p of [officer,member])p.call('alliance.apply',{allianceId})
 a.call('alliance.setRole',{playerId:officer.id,role:'deputy'}) // V1.2：邀请归副盟主以上
 assert.throws(()=>member.call('alliance.invite',to),/无权/)
 target.call('player.block',{playerId:officer.id})
 assert.equal(officer.call('player.card',to).canInvite,false)
 assert.throws(()=>officer.call('alliance.invite',to),/无法邀请/)
 target.call('player.unblock',{playerId:officer.id})
 assert.equal(officer.call('player.card',to).canInvite,true)
 const pushes:Push[]=[]
 env.game.send=x=>pushes.push(x)
 const {invite}=officer.call('alliance.invite',to)
 assert.deepEqual(invite,{allianceId,until:env.now()+3*86400000})
 assert.ok(pushes.some(x=>x.push==='mail.new'&&x.to.includes(target.id)))
 const note=target.call('mail.list').mails.find((x:{title:string})=>x.title==='入盟邀请')
 assert.deepEqual(target.call('mail.read',{mailId:note.id}).mail.invite,invite)
 assert.throws(()=>officer.call('alliance.invite',to),/已发送/)
 target.call('player.block',{playerId:officer.id})
 assert.throws(()=>target.call('alliance.accept',{allianceId}),/失效/)
 target.call('player.unblock',{playerId:officer.id})
 const w=a.realm(),capacity=w.alliances[allianceId].capacity
 w.alliances[allianceId].capacity=3;env.db.put('realm:'+w.id,w)
 assert.throws(()=>target.call('alliance.accept',{allianceId}),/已满/)
 w.alliances[allianceId].capacity=capacity;env.db.put('realm:'+w.id,w)
 assert.equal(target.call('alliance.accept',{allianceId}).player.allianceId,allianceId)
 assert.throws(()=>target.call('alliance.accept',{allianceId}),/已加入/)
 target.call('alliance.leave')
 assert.throws(()=>target.call('alliance.accept',{allianceId}),/失效/)
 officer.call('alliance.invite',to)
 officer.call('alliance.leave')
 assert.throws(()=>target.call('alliance.accept',{allianceId}),/失效/)
})

test('invites expire at three real days and the quota resets at Beijing midnight',t=>{
 const env=setup(t,true,60),a=env.join('a')
 a.call('dev.skipChapter',{chapter:8})
 const allianceId=a.call('alliance.create',{name:'长风盟'}).alliance.id
 const targets=Array.from({length:31},(_,i)=>env.join('t'+i))
 const t0=env.now(),day=86400000
 for(const p of targets.slice(0,30))a.call('alliance.invite',{playerId:p.id})
 assert.throws(()=>a.call('alliance.invite',{playerId:targets[30].id}),/上限/)
 let clock=(Math.floor((t0+8*3600000)/day)+1)*day-8*3600000
 env.game.now=()=>clock
 a.call('alliance.invite',{playerId:targets[30].id})
 clock=t0+3*day
 targets[0].call('dev.skipChapter',{chapter:8})
 assert.throws(()=>targets[0].call('alliance.accept',{allianceId}),/失效/)
})

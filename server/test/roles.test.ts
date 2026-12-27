import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg,DAY,values} from '../src/core/config.ts'
import {dayOf,newAlliance,refitRealm,seasonEnd} from '../src/core/model.ts'
import {Context,nextWake} from '../src/core/context.ts'
import {Game} from '../src/core/game.ts'
import {warNote} from '../src/alliance/notice.ts'
import {key} from '../src/core/hex.ts'
import {reasons} from '../src/core/moderation.ts'
import {rivals,type Seat} from './support.ts'

// 同盟 V1.2 甲：职位、名额、招募、继任、科技、公告、聊天与赛季。待定之数由测试临时给出
const HOUR=3600000,A=cfg.alliance
type Env=ReturnType<typeof rivals>
function tune<T extends object>(t:{after:(f:()=>void)=>void},o:T,x:Partial<T>){
 const old=Object.fromEntries(Object.keys(x).map(k=>[k,o[k as keyof T]]))
 Object.assign(o,x);t.after(()=>{Object.assign(o,old)})
}
// 再拉几人入长风
function more(env:Env,...names:string[]){
 return names.map(n=>{const s=env.join(n);s.high();s.call('alliance.apply',{allianceId:env.ids[0]});env.a.call('alliance.approve',{playerId:s.id});return s})
}
const role=(env:Env,s:Seat)=>env.a.realm().alliances[env.ids[0]].roles[s.id]
const events=(s:Seat)=>s.call('alliance.log',{book:'event'}).rows.map((r:any)=>r.kind)

test('职位：战神同副盟主权限、精英同成员；邀请审批归副盟主以上；只有盟主任命',t=>{
 const env=rivals(t),{a,b}=env,[e,f,g]=more(env,'e','f','g')
 assert.deepEqual(A.permissions.champion,A.permissions.deputy);assert.deepEqual(A.permissions.elite,A.permissions.member)
 assert.ok(!A.permissions.officer.includes('invite')&&!A.permissions.officer.includes('approve'))
 a.call('alliance.setRole',{playerId:b.id,role:'champion'});a.call('alliance.setRole',{playerId:e.id,role:'officer'});a.call('alliance.setRole',{playerId:f.id,role:'elite'})
 assert.deepEqual(b.call('alliance.info').can,A.permissions.deputy)
 assert.throws(()=>b.call('alliance.setRole',{playerId:g.id,role:'officer'}),/无权/)
 const h=env.join('h');h.high()
 assert.throws(()=>e.call('alliance.invite',{playerId:h.id}),/无权/);b.call('alliance.invite',{playerId:h.id})
 h.call('alliance.apply',{allianceId:env.ids[0]})
 assert.throws(()=>e.call('alliance.approve',{playerId:h.id}),/无权/);b.call('alliance.approve',{playerId:h.id})
 // 品级须严格更低：战神可移出官员，不可移出副盟主
 a.call('alliance.setRole',{playerId:g.id,role:'deputy'})
 assert.throws(()=>b.call('alliance.kick',{playerId:g.id}),/无权/);assert.throws(()=>e.call('alliance.kick',{playerId:f.id}),/无权/)
 b.call('alliance.kick',{playerId:e.id});assert.equal(e.state().allianceId,null)
 assert.deepEqual(events(a).slice(0,2),['kick','role'])
 assert.ok(events(a).includes('join'))
})

test('名额：以等级成员上限为基数阶梯增长；超额不可任命，现任不动',t=>{
 const env=rivals(t),{a,change}=env,[e,f,g,h,i]=more(env,'e','f','g','h','i')
 const q=()=>a.call('alliance.info').quota
 assert.deepEqual([q().leader.max,q().deputy.max,q().champion.max,q().officer.max,q().elite.max,q().member.max],[1,1,1,3,null,null])
 for(const s of [e,f,g])a.call('alliance.setRole',{playerId:s.id,role:'officer'})
 assert.throws(()=>a.call('alliance.setRole',{playerId:h.id,role:'officer'}),/名额已满/)
 a.call('alliance.setRole',{playerId:h.id,role:'champion'});assert.throws(()=>a.call('alliance.setRole',{playerId:i.id,role:'champion'}),/名额已满/)
 a.call('alliance.setRole',{playerId:i.id,role:'deputy'});assert.throws(()=>a.call('alliance.setRole',{playerId:env.b.id,role:'deputy'}),/名额已满/)
 for(const [n,deputy,officer] of [[25,1,4],[30,1,5],[35,2,6],[50,3,9]]){
  change(w=>{w.alliances[env.ids[0]].capacity=n});assert.deepEqual([q().deputy.max,q().officer.max],[deputy,officer])
 }
 a.call('alliance.setRole',{playerId:env.b.id,role:'officer'})
 change(w=>{w.alliances[env.ids[0]].capacity=20})
 assert.deepEqual([q().officer.used,q().officer.max],[4,3]);assert.equal(role(env,env.b),'officer')
 a.call('alliance.setRole',{playerId:env.b.id,role:'elite'});assert.equal(q().elite.used,1)
})

test('转让盟主：副盟主有空缺则原盟主改任副盟主，否则接任对方原职',t=>{
 const env=rivals(t),{a,b}=env,[e]=more(env,'e')
 a.call('alliance.setRole',{playerId:b.id,role:'officer'});a.call('alliance.setRole',{playerId:b.id,role:'leader'})
 assert.deepEqual([role(env,a),role(env,b)],['deputy','leader'])
 b.call('alliance.setRole',{playerId:a.id,role:'member'});b.call('alliance.setRole',{playerId:e.id,role:'deputy'})
 b.call('alliance.setRole',{playerId:e.id,role:'leader'})
 assert.deepEqual([role(env,b),role(env,e)],['deputy','leader'])
 e.call('alliance.setRole',{playerId:a.id,role:'officer'});e.call('alliance.setRole',{playerId:a.id,role:'leader'})
 assert.deepEqual([role(env,e),role(env,a),role(env,b)],['officer','leader','deputy'])
 assert.equal(values(a.realm().alliances[env.ids[0]].roles).filter(r=>r==='leader').length,1)
})

test('招募：自由加入、达标直接加入、达标申请加入；留言可选；审批与接受邀请时重验',t=>{
 const env=rivals(t),{a,b,c,ids,change}=env,id=ids[0]
 const [e,f,g,h]=['e','f','g','h'].map(n=>{const s=env.join(n);s.high();return s})
 assert.throws(()=>b.call('alliance.recruit',{mode:'open'}),/无权/)
 assert.throws(()=>a.call('alliance.recruit',{mode:'free'}),/招募方式/)
 const far=1e9,info=()=>a.call('alliance.info')
 a.call('alliance.recruit',{mode:'open',power:far,keep:30});e.call('alliance.apply',{allianceId:id});assert.equal(e.state().allianceId,id)
 a.call('alliance.recruit',{mode:'direct'});assert.throws(()=>f.call('alliance.apply',{allianceId:id}),/入盟条件/)
 a.call('alliance.recruit',{power:0,keep:0});f.call('alliance.apply',{allianceId:id});assert.equal(f.state().allianceId,id)
 a.call('alliance.recruit',{mode:'review',keep:30});assert.throws(()=>g.call('alliance.apply',{allianceId:id}),/入盟条件/)
 a.call('alliance.recruit',{keep:0})
 assert.throws(()=>g.call('alliance.apply',{allianceId:id,note:'字'.repeat(41)}))
 g.call('alliance.apply',{allianceId:id,note:'愿效犬马'});h.call('alliance.apply',{allianceId:id})
 assert.throws(()=>g.call('alliance.apply',{allianceId:id}),/已提交/)
 const rows=info().applicants
 assert.deepEqual(rows.map((x:any)=>[x.id,x.note,x.fit]),[[g.id,'愿效犬马',true],[h.id,'',true]]);assert.ok(rows[0].at>0)
 assert.deepEqual(c.call('alliance.search',{query:'长风'}).alliances[0].recruit,{mode:'review',power:0,keep:0})
 a.call('alliance.recruit',{power:far});assert.equal(info().applicants[0].fit,false)
 assert.throws(()=>a.call('alliance.approve',{playerId:g.id}),/入盟条件/)
 a.call('alliance.recruit',{power:0})
 change(w=>{w.alliances[id].capacity=Object.keys(w.alliances[id].roles).length})
 assert.throws(()=>a.call('alliance.approve',{playerId:g.id}),/已满/)
 change(w=>{w.alliances[id].capacity=20});a.call('alliance.approve',{playerId:g.id})
 // 复审补定：非自由加入时，接受邀请也按最新条件重验；自由加入不看条件
 a.call('alliance.recruit',{power:far})
 const x=env.join('x');x.high();a.call('alliance.invite',{playerId:x.id})
 assert.throws(()=>x.call('alliance.accept',{allianceId:id}),/入盟条件/)
 a.call('alliance.recruit',{mode:'open'});x.call('alliance.accept',{allianceId:id});assert.equal(x.state().allianceId,id)
})

test('招募：切换为达标直接加入并提高条件后，旧申请审批照最新条件；邀请人失去邀请权则邀请作废',t=>{
 const env=rivals(t),{a,b,ids}=env,id=ids[0]
 const [g,h]=['g','h'].map(n=>{const s=env.join(n);s.high();return s})
 a.call('alliance.recruit',{mode:'review'});g.call('alliance.apply',{allianceId:id})
 a.call('alliance.recruit',{mode:'direct',keep:99})
 assert.throws(()=>a.call('alliance.approve',{playerId:g.id}),/入盟条件/)
 a.call('alliance.recruit',{keep:0});a.call('alliance.approve',{playerId:g.id});assert.equal(g.state().allianceId,id)
 a.call('alliance.setRole',{playerId:b.id,role:'deputy'});b.call('alliance.invite',{playerId:h.id})
 a.call('alliance.setRole',{playerId:b.id,role:'member'})
 assert.throws(()=>h.call('alliance.accept',{allianceId:id}),/失效/)
 a.call('alliance.setRole',{playerId:b.id,role:'deputy'});h.call('alliance.accept',{allianceId:id});assert.equal(h.state().allianceId,id)
})

test('继任：盟主连续不在线满期，期满后最先上线的副盟主即刻继任；战神官员不继任',t=>{
 const env=rivals(t),{a,b,advance,game}=env,[e,f,g]=more(env,'e','f','g')
 a.call('alliance.setRole',{playerId:b.id,role:'champion'});a.call('alliance.setRole',{playerId:e.id,role:'officer'})
 a.call('alliance.setRole',{playerId:f.id,role:'deputy'})
 const span=72*HOUR
 advance(span-1);f.call('state.get');assert.equal(role(env,a),'leader')
 advance(1);b.call('state.get');e.call('state.get');assert.equal(role(env,a),'leader')
 // 盟主虽未发请求但仍在线，不继任
 game.online=(_r,id)=>id===a.id;f.call('state.get');assert.equal(role(env,a),'leader')
 game.online=()=>false
 f.call('state.get');assert.deepEqual([role(env,f),role(env,a)],['leader',A.succession.former])
 assert.equal(values(a.realm().alliances[env.ids[0]].roles).filter(r=>r==='leader').length,1)
 assert.ok(g.state().mail.some(m=>m.title==='盟主继任'));assert.equal(events(f)[0],'succeed')
 // 原盟主回来后重算，不再翻转
 a.call('state.get');advance(span);f.call('state.get');a.call('state.get');assert.equal(role(env,f),'leader')
 assert.equal(nextWake(a.realm())<Infinity,true)
})

test('继任：恢复会话、心跳与断线都算在线；心跳每分钟至多落盘一次',t=>{
 const env=rivals(t),{a,b,advance,game,db}=env
 a.call('alliance.setRole',{playerId:b.id,role:'deputy'})
 advance(70*HOUR);game.request(null,'auth.resume',{token:a.auth.token})
 advance(2*HOUR);b.call('state.get');assert.equal(role(env,a),'leader')
 advance(69*HOUR);game.request(a.session,'net.ping');const beat=db.get<number>('seen:'+a.id)
 advance(30000);game.request(a.session,'net.ping');assert.equal(db.get('seen:'+a.id),beat)
 advance(HOUR);game.forget(a.session);assert.equal(db.get('seen:'+a.id),env.now())
 advance(72*HOUR-1);b.call('state.get');assert.equal(role(env,a),'leader')
 advance(60000);game.request(b.session,'net.ping');assert.equal(role(env,b),'leader')
})

test('继任：重新登录即算上线，副盟主登录即继任',t=>{
 const env=rivals(t),{a,b,advance,game}=env
 a.call('alliance.setRole',{playerId:b.id,role:'deputy'})
 advance(71*HOUR);game.request(null,'auth.guest',{deviceId:'a',secret:a.auth.secret})
 advance(2*HOUR);b.call('state.get');assert.equal(role(env,a),'leader')
 advance(70*HOUR);game.request(null,'auth.guest',{deviceId:'b',secret:b.auth.secret});assert.equal(role(env,b),'leader')
})

test('继任：最先上线的副盟主即使首个请求失败也已继任',t=>{
 const env=rivals(t),{a,b,advance,change}=env,[f]=more(env,'f')
 change(w=>{w.alliances[env.ids[0]].capacity=35})
 a.call('alliance.setRole',{playerId:b.id,role:'deputy'});a.call('alliance.setRole',{playerId:f.id,role:'deputy'})
 advance(72*HOUR)
 assert.throws(()=>f.call('alliance.setRole',{playerId:a.id,role:'nobody'}))
 b.call('state.get');assert.deepEqual([role(env,f),role(env,b)],['leader','deputy'])
})

test('盟主依次注销：副盟主、战神、官员、精英成员、成员',t=>{
 const env=rivals(t),{a,b}=env,[e,f,g,h]=more(env,'e','f','g','h')
 a.call('alliance.setRole',{playerId:e.id,role:'champion'});a.call('alliance.setRole',{playerId:f.id,role:'elite'})
 a.call('alliance.setRole',{playerId:g.id,role:'deputy'});a.call('alliance.setRole',{playerId:h.id,role:'officer'})
 a.call('account.erase',{name:a.state().name})
 assert.equal(role(env,g),'leader');assert.deepEqual([role(env,e),role(env,f),role(env,h)],['champion','elite','officer'])
 assert.ok(b.state().mail.some(m=>m.title==='盟主继任'));assert.ok(events(g).includes('role'))
 assert.deepEqual(A.succession.erase,['champion','officer','elite','member'])
 g.call('account.erase',{name:g.state().name});assert.equal(role(env,e),'leader')
 e.call('account.erase',{name:e.state().name});assert.equal(role(env,h),'leader')
 h.call('account.erase',{name:h.state().name});assert.equal(role(env,f),'leader')
 f.call('account.erase',{name:f.state().name});assert.equal(role(env,b),'leader')
 assert.equal(values(b.realm().alliances[env.ids[0]].roles).filter(r=>r==='leader').length,1)
})

test('盟主回来便重算：期满前上线，再等满期',t=>{
 const env=rivals(t),{a,b,advance}=env
 a.call('alliance.setRole',{playerId:b.id,role:'deputy'})
 advance(60*HOUR);a.call('state.get');advance(20*HOUR);b.call('state.get');assert.equal(role(env,a),'leader')
 advance(52*HOUR);b.call('state.get');assert.equal(role(env,b),'leader')
})

test('科技：已解锁者皆可捐，料齐自动开工，多项并行，各自完成',t=>{
 const env=rivals(t),{a,b,ids,advance,change}=env
 const x=()=>a.realm().alliances[ids[0]]
 assert.throws(()=>b.call('alliance.study',{techId:'build',kind:'wood'}),/2级/)
 change(w=>{w.alliances[ids[0]].stores={food:9e5,wood:9e5,stone:9e5,iron:9e5};w.alliances[ids[0]].level=2})
 assert.throws(()=>b.call('alliance.study',{techId:'gather',kind:'wood'}),/需先/)
 assert.throws(()=>b.call('alliance.fund',{techId:'guard'}),/官员/)
 a.call('alliance.fund',{techId:'guard'});a.call('alliance.fund',{techId:'march'})
 assert.deepEqual(Object.keys(x().research).sort(),['guard','march'])
 assert.throws(()=>b.call('alliance.study',{techId:'guard',kind:'stone'}),/正在研究/)
 const got=b.call('alliance.study',{techId:'force',kind:'iron'});assert.equal(got.points,10);assert.deepEqual(got.alliance.study.force,{iron:2000})
 b.call('alliance.study',{techId:'force',kind:'coin'});b.call('alliance.study',{techId:'force',kind:'coin'});b.call('alliance.study',{techId:'force',kind:'iron'})
 assert.ok(x().research.force);assert.equal(x().study.force,undefined)
 assert.ok(nextWake(a.realm())<=x().research.guard.end)
 advance(1800*1000);assert.deepEqual([x().techs.guard,x().techs.march,x().techs.force],[1,1,1]);assert.deepEqual(x().research,{})
 assert.throws(()=>a.call('alliance.tech',{techId:'guard'}),/不支持/);assert.throws(()=>a.call('alliance.shelve'),/不支持/)
 // 盟主推荐只作指引
 a.call('alliance.advise',{techId:'harvest',on:true});b.call('alliance.study',{techId:'guard',kind:'stone'})
})

test('旧档迁移：招募、申请、研究与公告，再迁一次不变',t=>{
 const env=rivals(t),{a,ids}=env,w=a.realm(),x=w.alliances[ids[0]] as any,y=w.alliances[ids[1]] as any
 Object.assign(x,{open:true,asked:{p1:123},research:{id:'guard',start:5,end:99},notice:'按时上线'});delete x.recruit
 Object.assign(y,{research:{id:'force',start:0,end:0},notice:''});delete y.recruit;delete w.notices
 refitRealm(w,w.start+HOUR)
 assert.deepEqual([x.recruit,x.asked,x.research,x.open,x.notice],[{mode:'open',power:0,keep:0},{p1:{at:123,note:''}},{guard:{start:5,end:99}},undefined,undefined])
 assert.deepEqual([y.recruit.mode,y.research,w.notices![ids[1]]],['review',{},undefined])
 const board=w.notices![ids[0]];assert.equal(board.length,1);assert.deepEqual([board[0].text,board[0].pin,board[0].kind],['按时上线',true,'notice'])
 refitRealm(w,w.start+2*HOUR);assert.equal(w.notices![ids[0]].length,1);assert.deepEqual(x.research,{guard:{start:5,end:99}})
 const fresh=newAlliance('n','新盟',w.start);assert.deepEqual([fresh.research,fresh.recruit.mode],[{},'review'])
})

test('公告：置顶、管理公告只给官员以上与战神、逐人已读；满额挤掉旧的未置顶者',t=>{
 const env=rivals(t),{a,b,c}=env,[e,f]=more(env,'e','f')
 a.call('alliance.setRole',{playerId:e.id,role:'officer'});a.call('alliance.setRole',{playerId:f.id,role:'champion'})
 assert.throws(()=>b.call('alliance.post',{text:'乱发'}),/无权/)
 const top=a.call('alliance.post',{text:'今晚八点集合',pin:true}).notice
 a.call('alliance.post',{text:'管理层开会',staff:true})
 assert.equal(b.call('alliance.notices').notices.length,1);assert.equal(e.call('alliance.notices').notices.length,2);assert.equal(f.call('alliance.notices').notices.length,2)
 assert.ok(!c.call('alliance.notices').notices.some((n:any)=>n.id===top.id))
 let info=b.call('alliance.info');assert.deepEqual([info.pinned.id,info.unread],[top.id,1]);assert.equal(info.alliance.notices,undefined)
 b.call('alliance.read',{ids:[top.id]});info=b.call('alliance.info');assert.deepEqual([info.pinned.read,info.unread],[true,0])
 const row=a.call('alliance.notices').notices.find((n:any)=>n.id===top.id);assert.deepEqual([row.seen,row.total,row.read],[1,4,false])
 for(let i=0;i<A.noticeKeep+5;i++)a.call('alliance.post',{text:'第'+i+'条'})
 const all=a.call('alliance.notices').notices;assert.equal(all.length,A.noticeKeep);assert.ok(all.some((n:any)=>n.id===top.id))
 a.call('alliance.pin',{id:top.id,on:false});assert.equal(b.call('alliance.info').pinned,null)
 a.call('alliance.unpost',{id:top.id});assert.ok(!a.call('alliance.notices').notices.some((n:any)=>n.id===top.id))
})

test('公告：置顶至多 pinMax，旧档满额置顶时新公告明确拒绝；战争通知另计，按坐标与对象去重；管理公告分母只计可见者',t=>{
 const env=rivals(t),{a,ids,change,db,now}=env,[e]=more(env,'e')
 a.call('alliance.setRole',{playerId:e.id,role:'officer'})
 assert.equal(A.pinMax,5)
 for(let i=0;i<A.pinMax;i++)a.call('alliance.post',{text:'置顶'+i,pin:true})
 assert.throws(()=>a.call('alliance.post',{text:'再顶',pin:true}),/置顶公告已满/)
 const free=a.call('alliance.post',{text:'普通'}).notice;assert.throws(()=>a.call('alliance.pin',{id:free.id,on:true}),/置顶公告已满/)
 const staff=a.call('alliance.post',{text:'管理',staff:true}).notice
 const row=a.call('alliance.notices').notices.find((n:any)=>n.id===staff.id);assert.equal(row.total,2)
 // 旧档里置顶已满 40 条：新公告不得发出即消失
 change(w=>{w.notices![ids[0]]=Array.from({length:A.noticeKeep},(_,i)=>({id:'old'+i,kind:'notice',scope:'all',text:'旧'+i,pin:true,by:a.id,at:0,read:[]}))})
 assert.throws(()=>a.call('alliance.post',{text:'新的'}),/已满/);assert.equal(a.call('alliance.notices').notices.length,A.noticeKeep)
 change(w=>{w.notices![ids[0]]=[]})
 const w=a.realm(),ctx=new Context(db,w,now()),x=w.alliances[ids[0]]
 // 同名目标按坐标与对象分开，同一对象短时间内只记一次
 warNote(ctx,x,'敌军来犯。',{q:1,r:1});warNote(ctx,x,'敌军来犯。',{q:1,r:1});warNote(ctx,x,'敌军来犯。',{q:2,r:1})
 warNote(ctx,x,'有人发起集结。',{q:3,r:3},'r1');warNote(ctx,x,'有人发起集结。',{q:3,r:3},'r2');warNote(ctx,x,'有人发起集结。',{q:3,r:3},'r2')
 const war=w.notices![ids[0]]
 assert.deepEqual([war.filter(n=>n.text==='敌军来犯。').length,war.filter(n=>n.text==='有人发起集结。').length],[2,2])
 for(let i=0;i<A.warKeep+5;i++)warNote(ctx,x,'战况'+i,{q:i,r:9})
 ctx.flush()
 assert.equal(a.call('alliance.notices').notices.filter((n:any)=>n.kind==='war').length,A.warKeep)
 a.call('alliance.post',{text:'战后'});assert.ok(a.call('alliance.notices').notices.some((n:any)=>n.text==='战后'))
})

test('分享：普通战报接口不得读取侦察报告；侦察报告只给原同盟现成员；普通战报公开',t=>{
 const env=rivals(t),{a,b,c,db,now}=env
 const p=a.state()
 p.mail.unshift({id:'scoutmail',at:now(),title:'侦察报告',text:'',rewards:{},read:false,claimed:false,kind:'scout',payload:{q:1,r:1,at:now(),by:a.id,target:'主城',owner:c.id,kind:'home',tier:0}} as any)
 p.reports.unshift({id:'fight1',at:now(),title:'战报',result:'win',won:'win',lost:0,killed:0,foe:null,arms:['','']} as any)
 db.put('player:'+a.id,p);db.put('report:'+a.id+':fight1',{rounds:[1]})
 const scout=a.call('chat.send',{channel:'alliance',text:'看看',link:{kind:'scout',id:'scoutmail'}}).message.link.id
 env.advance(1001)
 const fight=a.call('chat.send',{channel:'world',text:'此战',link:{kind:'report',id:'fight1'}}).message.link.id
 assert.ok(b.call('scout.shared',{id:scout}).report)
 for(const s of [b,c])assert.throws(()=>s.call('report.shared',{id:scout}),/已过期/)
 assert.throws(()=>c.call('scout.shared',{id:scout}),/不可查看/)
 assert.deepEqual(c.call('report.shared',{id:fight}).report,{rounds:[1]})
 assert.throws(()=>b.call('scout.shared',{id:fight}),/不可查看/)
 b.call('alliance.leave');assert.throws(()=>b.call('scout.shared',{id:scout}),/不可查看/)
})

test('同盟解散后其流水与大事记保留不删',t=>{
 const env=rivals(t),{c,d,ids,db}=env
 d.call('alliance.leave');c.call('alliance.leave')
 assert.equal(c.realm().alliances[ids[1]],undefined)
 const kept=db.keys('log:'+ids[1]+':');assert.ok(kept.length>0)
 const rows=db.get<{rows:{kind:string}[]}>('log:'+ids[1]+':event')!.rows.map(r=>r.kind);assert.ok(rows.includes('leave')&&rows.includes('join'))
})

test('全盟邮件复用邮件系统，每日限次；集结与据点受袭自动写战争通知并发到战争频道',t=>{
 const env=rivals(t),{a,b,c,d,advance}=env
 assert.throws(()=>b.call('alliance.mail',{title:'通知',text:'正文'}),/无权/)
 for(let i=0;i<A.mailDaily;i++)a.call('alliance.mail',{title:'通知',text:'正文'+i})
 assert.throws(()=>a.call('alliance.mail',{title:'通知',text:'再发'}),/次数/)
 assert.equal(b.state().mail.filter(m=>m.title==='通知').length,A.mailDaily);assert.equal(c.state().mail.some(m=>m.title==='通知'),false)
 advance(DAY);a.call('alliance.mail',{title:'通知',text:'次日'})
 const city=cfg.map.cities.find(x=>x.tier===1)!
 b.call('rally.create',{q:city.q,r:city.r,teamId:'1'})
 const war=a.call('alliance.notices').notices.filter((n:any)=>n.kind==='war');assert.equal(war.length,1);assert.deepEqual(war[0].pos,{q:city.q,r:city.r})
 const log=b.call('chat.history',{channel:'war'}).messages;assert.equal(log.length,1);assert.deepEqual([log[0].system,log[0].playerId],[true,''])
 assert.equal(c.call('chat.history',{channel:'war'}).messages.length,0)
 assert.throws(()=>b.call('chat.report',{channel:'war',messageId:log[0].id,reason:reasons[0]}))
 d.call('chat.send',{channel:'war',text:'集合'});assert.equal(c.call('chat.history',{channel:'war'}).messages.length,1)
})

test('聊天：战争频道限本盟；分享真实对象由服务端填名，对象消失时给出提示',t=>{
 const env=rivals(t),{a,b,c,ids,change,join}=env,city=cfg.map.cities[0]
 const out=join('out')
 assert.throws(()=>out.call('chat.send',{channel:'war',text:'你好'}),/请先加入同盟/)
 const m=a.call('chat.send',{channel:'alliance',text:'看他',link:{kind:'player',id:c.id,name:'假名'}}).message
 assert.deepEqual(m.link,{kind:'player',id:c.id,name:c.state().name})
 const n=a.call('chat.send',{channel:'war',text:'打这',link:{kind:'city',id:city.id}}).message;assert.equal(n.link.name,city.name)
 env.advance(1001)
 assert.throws(()=>a.call('chat.send',{channel:'war',text:'打那',link:{kind:'city',id:'nowhere'}}),/不存在/)
 assert.throws(()=>a.call('chat.send',{channel:'war',text:'坏的',link:{kind:'thing',id:'x'}}),/不支持/)
 change(w=>{w.builds['3,3']={q:3,r:3,id:'bx',kind:'fort',allianceId:ids[1],by:c.id,start:0,end:0,hp:9}})
 const k=a.call('chat.send',{channel:'world',text:'敌要塞',link:{kind:'build',id:'bx'}}).message;assert.deepEqual([k.link.q,k.link.r],[3,3])
 assert.deepEqual(b.call('link.open',{kind:'build',id:'bx'}),{gone:false,q:3,r:3,name:k.link.name,holder:'临江'})
 change(w=>{w.cities[city.id].allianceId=ids[0]})
 assert.equal(b.call('link.open',{kind:'city',id:city.id}).holder,'长风')
 const aim=cfg.map.cities.find(x=>x.tier===1&&x.id!==city.id)!,r=a.call('rally.create',{q:aim.q,r:aim.r,teamId:'1'}).rally
 const s=b.call('chat.send',{channel:'war',text:'跟上',link:{kind:'rally',id:r.id}}).message;assert.ok(s.link.name)
 a.call('rally.disband',{rallyId:r.id})
 assert.deepEqual(b.call('link.open',{kind:'rally',id:r.id}),{gone:true});assert.deepEqual(b.call('link.open',{kind:'build',id:'none'}),{gone:true})
 // 解散同盟清战争频道
 c.call('chat.send',{channel:'war',text:'撤'});env.d.call('alliance.leave');c.call('alliance.leave')
 assert.equal(a.realm().chat['war:'+ids[1]],undefined)
})

test('赛季三十天：到期一次结算同盟赛季与个人功勋，保留主城兵力与长期成长，阶段与大势重开',t=>{
 const env=rivals(t),{a,b,ids,advance,change,db}=env
 assert.equal(cfg.season.days,30);assert.equal(A.season.days,cfg.season.days);assert.equal(cfg.season.wipe,false)
 change(w=>{const x=w.alliances[ids[0]];x.techs.guard=3;x.level=2;w.trend.done.w1={at:1,ok:true}})
 const p=a.state();p.merit=250;db.put('player:'+a.id,p)
 const w0=a.realm();assert.equal(w0.league.end,w0.start+30*DAY);assert.equal(a.call('season.info').season.end,w0.league.end)
 const before=a.state(),home=before.home
 advance(29*DAY);assert.equal(a.realm().season,1);assert.equal(a.call('season.info').season.phase,cfg.season.phases[3].name)
 advance(DAY)
 const w=a.realm(),x=w.alliances[ids[0]],next=a.state()
 assert.deepEqual([w.season,w.league.n,w.league.past,w.phase,w.trend],[2,2,[1],0,{i:0,done:{}}])
 assert.equal(w.league.start,w.start);assert.equal(seasonEnd(w),w.start+30*DAY)
 assert.deepEqual([x.techs.guard,x.level,Object.keys(x.roles).length],[3,2,2])
 assert.deepEqual([next.home,next.merit,next.trends,next.buildings.keep],[home,0,[],before.buildings.keep])
 assert.ok(values(next.troops).reduce((s,n)=>s+n,0)>0);assert.equal(next.allianceId,ids[0])
 const mails=(s:Seat,head:string)=>s.state().mail.filter(m=>m.title.startsWith(head))
 assert.equal(mails(a,'第1赛季结算').length,1);assert.equal(mails(a,'第1赛季结算')[0].rewards.tokens,1+Math.floor(250/cfg.season.meritPerToken))
 assert.equal(mails(b,'同盟赛季第1季结算').length,1)
 // 又一季照样一次
 advance(30*DAY);assert.deepEqual([a.realm().season,a.realm().league.n],[3,3]);assert.equal(mails(b,'同盟赛季第1季结算').length,1);assert.equal(mails(b,'同盟赛季第2季结算').length,1)
})

test('换季清档开关：wipe 为真时走原清空路径',t=>{
 const env=rivals(t),{a,advance}=env;tune(t,cfg.season,{wipe:true})
 a.call('state.get');advance(30*DAY);const p=a.state()
 assert.equal(a.realm().season,2);assert.equal(p.home,null);assert.equal(p.buildings.keep,1);assert.equal(p.resources.wood,3100)
 assert.ok(p.mail.some(m=>m.title==='同盟赛季第1季结算'))
})

test('旧档换制：六十天赛季已过三十天者到下一日界结算；往届记录保留',t=>{
 const env=rivals(t),{a,advance,change,db,now}=env
 change(w=>{
  w.start=now()-40*DAY-HOUR;w.phase=2;w.league={id:w.id+':1',n:1,start:w.start,end:0,day:41,past:[],span:null};delete w.seasonSchema
 })
 db.put('league:'+a.realm().id+':0',{n:0})
 const w=a.realm();refitRealm(w,now())
 assert.equal(w.league.due,w.start+41*DAY);assert.equal(w.league.end,w.league.due);assert.equal(seasonEnd(w),w.league.due)
 refitRealm(w,now()+HOUR);assert.equal(w.league.due,w.start+41*DAY)
 db.put('realm:'+w.id,w,now()+1)
 advance(DAY-2*HOUR);assert.equal(a.realm().season,1)
 advance(2*HOUR);const x=a.realm()
 assert.deepEqual([x.season,x.league.n,x.league.past,x.league.due],[2,2,[1],undefined]);assert.ok(db.get('league:'+x.id+':0'))
 assert.ok(db.get('league:'+x.id+':1'))
})

test('旧档换制：旧同盟第二季已开在季中者，到迁移后的下一日界结算，不产生零长度赛季；反复启动与改倍率幂等',t=>{
 const env=rivals(t),{a,b,change,db,now,advance}=env
 change(w=>{
  w.start=now()-40*DAY-HOUR;w.phase=2
  w.league={id:w.id+':2',n:2,start:w.start+30*DAY,end:w.start+60*DAY,day:41,past:[1],span:30}
  delete (w as any).seasonSchema
 })
 const id=a.realm().id,boot=(scale=1)=>new Game(db,{now,scale,dev:true,guests:true})
 db.put('league:'+id+':1',{n:1})
 boot()
 let w=a.realm();const due=w.start+41*DAY
 assert.deepEqual([w.league.due,w.league.start,w.season],[due,w.start+30*DAY,1]);assert.ok(w.boss&&w.hunt)
 boot();assert.equal(a.realm().league.due,due)
 advance(HOUR);boot(2);w=a.realm()
 assert.ok(w.league.due!>now());assert.equal(dayOf(w,w.league.due!),dayOf(w,now())+1);assert.equal(dayOf(w,w.league.due!-1),dayOf(w,now()))
 const moved=w.league.due!;boot(2);assert.equal(a.realm().league.due,moved)
 boot(1);w=a.realm();assert.equal(dayOf(w,w.league.due!),dayOf(w,now())+1)
 advance(w.league.due!-now()-1);assert.equal(a.realm().season,1)
 advance(1);const x=a.realm(),rec=db.get<{start:number,end:number}>('league:'+id+':2')!
 assert.deepEqual([x.season,x.league.n,x.league.past],[2,3,[1,2]]);assert.ok(rec.end>rec.start&&rec.start>=x.start-41*DAY)
 assert.deepEqual(db.get('league:'+id+':1'),{n:1})
 assert.equal(b.state().mail.filter(m=>m.title==='同盟赛季第2季结算').length,1);assert.equal(b.state().mail.filter(m=>m.title==='第1赛季结算').length,1)
})

test('旧档换制：当季同盟记录已归档者，到期照常换季但不重发奖',t=>{
 const env=rivals(t),{b,change,db,now,advance}=env
 change(w=>{w.start=now()-40*DAY-HOUR;w.league={id:w.id+':2',n:2,start:w.start+30*DAY,end:0,day:41,past:[1],span:30};delete (w as any).seasonSchema})
 const id=b.realm().id;db.put('league:'+id+':2',{n:2,start:1,end:2})
 new Game(db,{now,dev:true,guests:true})
 advance(b.realm().league.due!-now())
 assert.deepEqual([b.realm().season,b.realm().league.n],[2,3]);assert.equal(b.state().mail.some(m=>m.title==='同盟赛季第2季结算'),false)
 assert.deepEqual(db.get('league:'+id+':2'),{n:2,start:1,end:2})
})

test('换季同刻：签到与捐献记入新季第一日，下一毫秒不可再签、进度不丢',t=>{
 const env=rivals(t),{a,b,advance,now}=env
 a.call('state.get');advance(seasonEnd(a.realm())-now());assert.equal(a.realm().season,2)
 b.call('sign.claim');b.call('alliance.donate',{kind:'coin'})
 advance(1)
 assert.throws(()=>b.call('sign.claim'),/已领取/)
 const p=b.state();assert.deepEqual([p.day,p.daily.donate],[1,1])
})

test('注销：只处理注销者所在的集结；单人狩猎不受旁人注销影响',t=>{
 const env=rivals(t),{a,c,free,change}=env,H=A.hunt,T=H.tiers[0],K=H.kinds[0]
 const pt=free(a.state().home!,3,7)
 const waves=T.waves.map(x=>({heroIds:[...K.heroIds],arms:[...K.arms],formation:'square',level:x.level,rank:x.rank,troops:[0,1,2].map(()=>x.troops)}))
 const hp=waves.flatMap(x=>x.troops).reduce((s,n)=>s+n,0)
 change(w=>{w.hunt.list[key(pt)]={...pt,id:'prey-x',tier:T.id,name:'野怪',level:T.level,weak:'range',strong:'stable',waves,hp,max:hp,joined:[]} as any})
 const r=a.call('rally.create',{...pt,teamId:'1'}).rally
 env.advance(r.depart-env.now())
 const m=()=>a.realm().marches[r.marchIds[0]]
 assert.equal(m().status,'outbound')
 c.call('account.erase',{name:c.state().name})
 assert.ok(a.realm().rallies[r.id]);assert.equal(m().status,'outbound')
})

test('换季：同盟冠军与二三名、全服贡献首名分档发永久外显，清档仍保留佩戴',t=>{
 const env=rivals(t),{a,b,c,d,ids,change,advance,db,now}=env
 tune(t,cfg.season,{wipe:true})
 change(w=>{
  const x=w.alliances[ids[0]],y=w.alliances[ids[1]]
  x.score.first=x.points=100;y.score.first=y.points=50;x.ledger[b.id]={season:99,total:99,balance:99}
 })
 const p=a.state()
 p.title='title_boss_corner';p.frame='frame_boss_corner'
 p.titles[p.title]=p.frames[p.frame]=now()+35*DAY;db.put('player:'+p.id,p)
 advance(seasonEnd(a.realm())-now())
 const q=a.state()
 assert.deepEqual([q.title,q.frame,q.titles[p.title],q.frames[p.frame]],[p.title,p.frame,env.start+35*DAY,env.start+35*DAY])
 assert.deepEqual([q.titles.title_season_champion,q.frames.frame_season_champion,q.titles.title_season_top3],[0,0,undefined])
 for(const s of [b,c,d]){
  const v=s.state()
  assert.deepEqual([v.titles.title_season_top3,v.frames.frame_season_top3],[0,0])
  const mails=v.mail.filter(m=>m.title==='同盟赛季第1季结算')
  assert.equal(mails.length,1);assert.match(mails[0].text,/逐鹿名列.*旌旗.*永久/)
 }
 assert.equal(b.state().titles.title_season_champion,0)
})

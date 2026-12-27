import test from 'node:test'
import assert from 'node:assert/strict'
import {DAY,cfg,values} from '../src/core/config.ts'
import {disc,distance,key,point} from '../src/core/hex.ts'
import {bossTick,bossWake,cycleStart} from '../src/world/boss.ts'
import {batchStart,huntTick,huntWake} from '../src/world/hunt.ts'
import {Context} from '../src/core/context.ts'
import {beast,emptySite} from '../src/world/nodes.ts'
import {rivals,setup,team} from './support.ts'

const B=cfg.alliance.boss,HOUR=3600000
type Env=ReturnType<typeof rivals>
// 推到下一次开场之后；rivals 存档时未记醒来时刻，先发一次请求
const opening=(e:Env)=>{e.a.call('boss.info');e.advance(cycleStart(e.now())+DAY-e.now()+1000);return e.a.realm().boss}
const boss=(e:Env,spot:string)=>e.a.realm().boss.list.find(b=>b.spot===spot)!

test('世界BOSS：每日二十时刷新中心与四角五只，四时截止；时刻按北京时间，不随区服倍率',t=>{
 const e=rivals(t)
 assert.equal(e.a.call('boss.info').cycle?.id??'',e.a.realm().boss.id)
 assert.ok(e.a.realm().boss.over)
 const w=opening(e),start=cycleStart(e.now())
 assert.equal(new Date(start+8*HOUR).getUTCHours(),B.start)
 assert.equal(w.list.length,5);assert.deepEqual(w.list.map(b=>b.spot).sort(),['center','ne','nw','se','sw'])
 assert.equal(w.end-w.start,B.hours*HOUR);assert.match(w.id,/^\d{4}-\d{2}-\d{2}$/)
 const centre=boss(e,'center'),mid=point(Math.round((cfg.map.height-1)/2)*cfg.map.width+Math.round((cfg.map.width-1)/2))
 assert.ok(distance(centre,mid)<=6,'中心那只在地图中央附近')
 assert.ok(distance(boss(e,'nw'),mid)>40&&distance(boss(e,'se'),mid)>40)
 // 占地：不压城池与主城，其上与四邻不得筑城寨
 const r=e.a.realm()
 for(const b of r.boss.list){
  assert.ok(!cfg.map.tiles[disc(b,0)[0]].cityId&&!r.homes[key(b)])
  assert.equal(emptySite(r,b),false)
 }
 assert.throws(()=>e.a.call('hold.raise',{kind:cfg.war.holds[0].id,q:centre.q,r:centre.r,name:'寨'}))
 const info=e.a.call('boss.info')
 assert.equal(info.left,2);assert.equal(info.limit,2);assert.ok(info.list.every((b:{status:string})=>b.status==='alive'))
 assert.equal(info.cycle.next,start+DAY)
 // 图上可见
 const seen=e.a.call('map.view',{q:centre.q,r:centre.r,radius:3}).bosses
 assert.equal(seen.length,1);assert.equal(seen[0].name,'麒麟')
 // 四时收场：图上消失，记录留存，可查过期
 e.advance(w.end-e.now())
 assert.ok(e.a.realm().boss.over)
 assert.equal(e.a.call('map.view',{q:centre.q,r:centre.r,radius:3}).bosses.length,0)
 assert.ok(e.a.call('boss.info').list.every((b:{status:string})=>b.status==='expired'))
 assert.ok(e.db.get(`boss:${e.a.realm().id}:${w.id}`))
 assert.equal(beast(e.a.realm(),key(centre)),!!e.a.realm().hunt.list[key(centre)],'收场后不再占地')
 // 次日另开一轮
 const next=opening(e)
 assert.notEqual(next.id,w.id);assert.equal(next.start,start+DAY);assert.ok(!next.over)
})

test('世界BOSS：真实编队出战，只推演伤亡；五只共用两次，跨日不增；已死或过期不扣次数',t=>{
 const e=rivals(t),{a}=e
 opening(e)
 const before=a.state(),troops=JSON.stringify([before.troops,before.wounded,before.teams['1'].troops]),merit=before.merit,stats=JSON.stringify(before.lifetime.kills??0)
 const nw=boss(e,'nw'),ne=boss(e,'ne')
 const res=a.call('boss.attack',{bossId:nw.id,teamId:'1'})
 assert.ok(res.damage>0);assert.equal(res.left,1);assert.equal(res.boss.hp,nw.max-res.damage)
 assert.equal(res.report.sim,true);assert.ok(res.report.lost>0,'战报里有推演的伤亡')
 const after=a.state()
 assert.equal(JSON.stringify([after.troops,after.wounded,after.teams['1'].troops]),troops,'真兵与伤兵不动')
 assert.equal(after.merit,merit);assert.equal(JSON.stringify(after.lifetime.kills??0),stats)
 assert.equal(after.reports[0].sim,true)
 assert.equal(after.lifetime.boss,1)
 assert.equal(values(a.realm().marches).filter(m=>m.playerId===a.id).length,0,'不走行军')
 // 已在外的编队不可出战
 const home=after.home!,spot=disc(home,2).map(point).find(x=>distance(x,home)===2&&cfg.map.tiles[disc(x,0)[0]].terrain!=='mountain')!
 a.call('march.start',{teamId:'1',action:'scout',...spot})
 assert.throws(()=>a.call('boss.attack',{bossId:ne.id,teamId:'1'}),/在外/)
 assert.equal(a.call('boss.info').left,1,'被拒的不扣次数')
 e.advance(10*60000)
 a.call('boss.attack',{bossId:ne.id,teamId:'1'})
 assert.equal(a.call('boss.info').left,0)
 assert.throws(()=>a.call('boss.attack',{bossId:nw.id,teamId:'1'}),/次数/)
 // 已被击败的目标：拒绝且不扣次数
 e.change(w=>{w.boss.list.find(b=>b.spot==='sw')!.hp=0})
 assert.throws(()=>e.b.call('boss.attack',{bossId:boss(e,'sw').id,teamId:'1'}),/击败/)
 assert.equal(e.b.call('boss.info').left,2)
 // 过午夜仍是同一轮，不另给次数
 e.advance(cycleStart(e.now())+B.hours*HOUR-HOUR-e.now())
 assert.equal(a.call('boss.info').left,0)
 assert.throws(()=>a.call('boss.attack',{bossId:nw.id,teamId:'1'}),/次数/)
 // 过期后拒绝
 e.advance(2*HOUR)
 assert.throws(()=>e.b.call('boss.attack',{bossId:nw.id,teamId:'1'}),/结束/)
 // 下一轮重给两次
 opening(e);assert.equal(a.call('boss.info').left,2)
})

test('世界BOSS：每只独立排行，全服榜与本盟榜各自隔离',t=>{
 const e=rivals(t),{a,b,c}=e
 opening(e)
 const nw=boss(e,'nw'),se=boss(e,'se')
 const x=a.call('boss.attack',{bossId:nw.id,teamId:'1'}).damage
 const y=a.call('boss.attack',{bossId:nw.id,teamId:'1'}).damage
 c.call('boss.attack',{bossId:nw.id,teamId:'1'});b.call('boss.attack',{bossId:se.id,teamId:'1'})
 const d=a.call('boss.detail',{bossId:nw.id})
 assert.equal(d.all.length,2,'别只的伤害不混入');assert.ok(d.all.every((r:{id:string})=>r.id!==b.id))
 assert.equal(d.mine.n,x+y);assert.equal(d.mine.times,2)
 assert.deepEqual(d.guild.map((r:{id:string})=>r.id),[a.id],'本盟榜只列本盟成员')
 assert.ok(d.all.every((r:{place:number},i:number)=>r.place===i+1))
 assert.equal(d.all.find((r:{id:string})=>r.id===a.id).alliance,'长风')
 assert.equal(c.call('boss.detail',{bossId:nw.id}).guild[0].id,c.id)
 assert.equal(b.call('boss.detail',{bossId:nw.id}).mine,null)
 assert.deepEqual(b.call('boss.detail',{bossId:se.id}).all.map((r:{id:string})=>r.id),[b.id])
 assert.deepEqual(d.rewards.rank,B.list.find(x=>x.spot==='nw')!.rank)
})

test('世界BOSS：击杀即结，名次与通关奖励按攻击记录发放，贡献只入攻击时所在之盟；判重不二发',t=>{
 const e=rivals(t),{a,b,c,d}=e
 opening(e)
 const nw=boss(e,'nw')
 a.call('boss.attack',{bossId:nw.id,teamId:'1'});c.call('boss.attack',{bossId:nw.id,teamId:'1'})
 // b 退盟后攻击：无通关资格，也不入任何同盟贡献
 b.call('alliance.leave');b.call('boss.attack',{bossId:nw.id,teamId:'1'})
 const ledger=(id:string,p:string)=>e.a.realm().alliances[id].ledger[p]?.total??0
 const before=[ledger(e.ids[0],a.id),ledger(e.ids[1],c.id)]
 e.change(w=>{w.boss.list.find(x=>x.id===nw.id)!.hp=1})
 const kill=a.call('boss.attack',{bossId:nw.id,teamId:'1'})
 assert.equal(kill.damage,1);assert.equal(kill.boss.status,'killed');assert.equal(kill.boss.hp,0)
 const w=e.a.realm(),x=w.boss.list.find(y=>y.id===nw.id)!
 assert.ok(x.settled&&x.killedAt)
 const mails=(p:typeof a,title:string)=>p.state().mail.filter(m=>m.title===title)
 for(const p of [a,b,c])assert.equal(mails(p,'世界BOSS名次奖励').length,1)
 assert.equal(mails(a,'世界BOSS通关奖励').length,1);assert.equal(mails(c,'世界BOSS通关奖励').length,1)
 assert.equal(mails(b,'世界BOSS通关奖励').length,0,'攻击时不在盟者无通关奖励')
 assert.equal(mails(d,'世界BOSS名次奖励').length+mails(d,'世界BOSS通关奖励').length,0,'未攻击者无奖')
 const spec=B.list.find(y=>y.spot==='nw')!
 assert.equal(ledger(e.ids[0],a.id)-before[0],spec.contribution);assert.equal(ledger(e.ids[1],c.id)-before[1],spec.contribution)
 assert.deepEqual(mails(c,'世界BOSS通关奖励')[0].rewards,spec.clear)
 // 头名得第一档并靠前加赏
 const top=x.hits,first=Object.entries(top).sort(([,p],[,q])=>q.n-p.n||p.at-q.at)[0][0]
 const winner=[a,b,c].find(p=>p.id===first)!,want={...spec.rank[0].rewards};for(const [k,n] of Object.entries(spec.extra[0].rewards))want[k]=(want[k]??0)+n
 assert.deepEqual(mails(winner,'世界BOSS名次奖励')[0].rewards,want)
 // 收场时不再重发；其余四只无人出战，不发名次奖
 e.advance(w.boss.end-e.now())
 for(const p of [a,b,c])assert.equal(mails(p,'世界BOSS名次奖励').length,1)
 assert.ok(e.a.realm().boss.list.every(y=>y.settled))
 assert.throws(()=>a.call('boss.attack',{bossId:nw.id,teamId:'1'}))
})

test('世界BOSS：并列时先达到者在前；长期停机后不补开错过的轮次',t=>{
 const e=rivals(t),{a,c}=e
 opening(e)
 const se=boss(e,'se')
 a.call('boss.attack',{bossId:se.id,teamId:'1'})
 e.advance(60000);c.call('boss.attack',{bossId:se.id,teamId:'1'})
 e.change(w=>{const x=w.boss.list.find(y=>y.id===se.id)!;x.hits[c.id].n=x.hits[a.id].n})
 assert.deepEqual(a.call('boss.detail',{bossId:se.id}).all.map((r:{id:string})=>r.id),[a.id,c.id])
 // 停机三日：直接到眼下，期间不开新轮
 const id=e.a.realm().boss.id
 e.advance(3*DAY+B.hours*HOUR)
 const w=e.a.realm().boss
 assert.notEqual(w.id,id);assert.ok(w.over);assert.equal(w.list.length,0)
 assert.ok(e.db.get(`boss:${e.a.realm().id}:${id}`))
 assert.equal(e.db.keys(`boss:${e.a.realm().id}:`).length,1)
 e.game.tick()
 for(const p of [a,c]){
  const letters=p.state().mail.filter(m=>m.title.startsWith('世界BOSS'))
  assert.deepEqual(letters.map(m=>m.title).sort(),['世界BOSS名次奖励','世界BOSS同盟榜奖励'].sort())
  assert.ok(letters.every(m=>m.text.includes('未击杀')))
 }
})

test('世界BOSS与狩猎：区服时间倍率不影响开场与换批',t=>{
 const e=setup(t,true,20),a=e.join('a')
 a.call('boss.info')
 const s=cycleStart(e.now())+DAY,w0=a.realm()
 assert.equal(w0.hunt.end-w0.hunt.start,cfg.alliance.hunt.hours*HOUR)
 e.advance(s-e.now()-1000);assert.ok(a.realm().boss.over)
 e.advance(2000);const w=a.realm().boss
 assert.equal(w.start,s);assert.equal(w.end,s+B.hours*HOUR);assert.equal(w.list.length,5)
})

test('世界BOSS：同一操作号重发只回原结果，不再扣次数、不多出战报；同号异请求报错',t=>{
 const e=rivals(t),{a}=e
 opening(e)
 const nw=boss(e,'nw'),hit=(op:string,bossId=nw.id)=>e.game.request(a.session,'boss.attack',{bossId,teamId:'1'},op).data as any
 const first=hit('tap-1'),reports=a.state().reports.length
 const again=hit('tap-1')
 assert.equal(again.damage,first.damage);assert.equal(again.left,1);assert.equal(again.report.id,first.report.id);assert.equal(again.boss.hp,first.boss.hp)
 assert.ok(again.player,'回放补上当前角色')
 assert.equal(a.call('boss.info').left,1);assert.equal(a.state().reports.length,reports)
 assert.equal(boss(e,'nw').hits[a.id].times,1);assert.equal(boss(e,'nw').hp,nw.max-first.damage)
 assert.throws(()=>e.game.request(a.session,'alliance.donate',{kind:'coin'},'tap-1'),/操作/)
 // 换号便是新的一次；不带号者照旧
 hit('tap-2');assert.equal(a.call('boss.info').left,0)
 assert.throws(()=>a.call('boss.attack',{bossId:nw.id,teamId:'1'}),/次数/)
})

test('世界BOSS：零伤害的攻击仍留参战资格（试行），名次只按伤害；同盟榜只计为本盟打出的伤害',t=>{
 const e=rivals(t),{a,b,c}=e
 opening(e)
 const nw=boss(e,'nw')
 // 合法攻击而零伤害（低兵力编队实测也打得出伤害，这里把这一击的伤害抹去）
 b.call('team.save',{...team,troops:[1,1,1]})
 b.call('boss.attack',{bossId:nw.id,teamId:'1'})
 e.change(w=>{const z=w.boss.list.find(y=>y.id===nw.id)!,h=z.hits[b.id];z.hp+=h.n;h.n=0;h.by={}})
 const h=boss(e,'nw').hits[b.id];assert.equal(h.times,1);assert.deepEqual(h.joined,{[e.ids[0]]:1})
 assert.ok(!b.call('boss.detail',{bossId:nw.id}).all.some((r:{id:string})=>r.id===b.id),'零伤害不入名次')
 // c 先在临江打一次，再转投长风打一次：长风榜只计后一次
 const x=c.call('boss.attack',{bossId:nw.id,teamId:'1'}).damage
 e.change(w=>{const A=w.alliances;delete A[e.ids[1]].roles[c.id];A[e.ids[1]].roles[e.d.id]='leader';A[e.ids[0]].roles[c.id]='member';A[e.ids[0]].ledger[c.id]={total:0,season:0,balance:0};w.roster[c.id].allianceId=e.ids[0]
  const p=e.db.get<any>('player:'+c.id);p.allianceId=e.ids[0];e.db.put('player:'+c.id,p)})
 e.advance(60000)
 const y=c.call('boss.attack',{bossId:nw.id,teamId:'1'}).damage
 const g=a.call('boss.detail',{bossId:nw.id}).guild.find((r:{id:string})=>r.id===c.id)
 assert.equal(g.n,y);assert.equal(a.call('boss.detail',{bossId:nw.id}).all.find((r:{id:string})=>r.id===c.id).n,x+y)
 // 击杀后零伤害者照得通关奖励与贡献
 e.change(w=>{w.boss.list.find(z=>z.id===nw.id)!.hp=1})
 a.call('boss.attack',{bossId:nw.id,teamId:'1'})
 const spec=B.list.find(z=>z.spot==='nw')!
 assert.equal(b.state().mail.filter(m=>m.title==='世界BOSS通关奖励').length,1)
 assert.equal(b.state().mail.filter(m=>m.title==='世界BOSS名次奖励').length,0)
 assert.equal(e.a.realm().alliances[e.ids[0]].ledger[b.id].total,spec.contribution)
})

test('世界BOSS关闭零伤害资格时，零伤害者无通关奖励',t=>{
 const e=rivals(t),{a,b}=e,old=B.clearZero
 t.after(()=>{B.clearZero=old});B.clearZero=false
 opening(e)
 const nw=boss(e,'nw')
 b.call('boss.attack',{bossId:nw.id,teamId:'1'})
 e.change(w=>{const z=w.boss.list.find(y=>y.id===nw.id)!,h=z.hits[b.id];z.hp+=h.n;h.n=0;h.by={}})
 e.change(w=>{w.boss.list.find(z=>z.id===nw.id)!.hp=1})
 a.call('boss.attack',{bossId:nw.id,teamId:'1'})
 assert.equal(b.state().mail.filter(m=>m.title==='世界BOSS通关奖励').length,0)
})

test('世界BOSS与狩猎：长期停机一次跳到当下的轮次与批次，不逐批空转',t=>{
 const e=rivals(t),{a}=e
 opening(e)
 const later=e.now()+9*DAY+3*HOUR
 for(const through of [later,cycleStart(later)+B.hours*HOUR+HOUR]){
  const w=a.realm(),c=new Context(e.db,w,w.boss.end)
  bossTick(c,through)
  const s=cycleStart(through),live=through<s+B.hours*HOUR
  assert.ok(w.boss.over);assert.equal(w.boss.list.length,0)
  // 当下一轮仍在进行：停在其开场之前，到点再开；否则直接记作当下这一轮
  assert.equal(bossWake(w),live?s:s+DAY)
  huntTick(c,through)
  assert.equal(huntWake(w),batchStart(through));assert.equal(values(w.hunt.list).length,0)
 }
 e.advance(9*DAY+3*HOUR)
 const w=a.realm()
 assert.equal(w.hunt.start,batchStart(e.now()));assert.ok(values(w.hunt.list).length>0)
})

test('世界BOSS：未击杀到期仍结两榜名次，邮件明写未击杀且只结一次',t=>{
 const e=rivals(t),{a}=e
 const w0=opening(e),b0=boss(e,'nw')
 a.call('boss.attack',{bossId:b0.id,teamId:'1'})
 const before=a.state().mail.length
 e.advance(w0.end-e.now())
 const p=a.state(),r=p.mail.filter(m=>m.title==='世界BOSS名次奖励')
 assert.equal(r.length,1);assert.match(r[0].text,/未击杀/)
 assert.equal(p.mail.filter(m=>m.title==='世界BOSS通关奖励').length,0)
 const settled=e.a.realm().boss.list.find(x=>x.id===b0.id)!.settled
 assert.equal(settled,true);assert.equal(a.state().mail.length,p.mail.length)
 assert.ok(a.call('boss.detail',{bossId:b0.id}).rewards.rankOnExpire)
 assert.ok(a.call('cosmetic.info').items.some((x:any)=>x.id==='title_boss_corner'&&x.owned))
 const guild=p.mail.filter(m=>m.title==='世界BOSS同盟榜奖励')
 assert.equal(guild.length,1);assert.match(guild[0].text,/未击杀.*同盟先锋.*同盟青铜/)
 assert.match(r[0].text,/四方先登.*四方赤羽/)
 assert.deepEqual([p.titles.title_boss_guild_corner,p.frames.frame_boss_guild],[w0.end+30*DAY,w0.end+30*DAY])
 assert.ok(before<p.mail.length)
})

test('称号与头像框：结算授予、查看佩戴卸下、重复获得顺延',t=>{
 const e=rivals(t),{a}=e
 opening(e)
 const b0=boss(e,'nw');a.call('boss.attack',{bossId:b0.id,teamId:'1'})
 e.change(w=>{w.boss.list.find(x=>x.id===b0.id)!.hp=1})
 a.call('boss.attack',{bossId:b0.id,teamId:'1'})
 const info=a.call('cosmetic.info'),title=info.items.find((x:any)=>x.id==='title_boss_corner'),frame=info.items.find((x:any)=>x.id==='frame_boss_corner')
 assert.equal(title.owned,true);assert.equal(frame.owned,true);assert.ok(title.until>e.now())
 a.call('cosmetic.wear',{id:'title_boss_corner'});a.call('cosmetic.wear',{id:'frame_boss_corner'})
 assert.deepEqual([a.state().title,a.state().frame],['title_boss_corner','frame_boss_corner'])
 a.call('cosmetic.remove',{id:'title_boss_corner'});assert.equal(a.state().title,'')
})

test('世界BOSS：同轮四角首名只续一次，跨轮再续，邮件日期为北京时间',t=>{
 const e=rivals(t),{a}=e,w=opening(e)
 e.change(x=>{x.boss.list.find(b=>b.spot==='nw')!.hp=1})
 e.advance(5*HOUR)
 a.call('boss.attack',{bossId:boss(e,'nw').id,teamId:'1'})
 const first=e.now()+30*DAY
 const date=new Date(first+8*HOUR).toISOString().slice(0,10)
 assert.notEqual(new Date(first).toISOString().slice(0,10),date)
 assert.ok(a.state().mail.some(m=>m.title==='世界BOSS名次奖励'&&m.text.includes(date)&&m.text.includes('北京时间')))
 e.change(x=>{
  const hits=x.boss.list.find(b=>b.spot==='nw')!.hits
  for(const b of x.boss.list)if(b.spot!=='center')b.hits=structuredClone(hits)
 })
 e.advance(w.end-e.now())
 const times=()=>{const p=a.state();return [p.titles.title_boss_corner,p.frames.frame_boss_corner,p.titles.title_boss_guild_corner,p.frames.frame_boss_guild]}
 assert.deepEqual(times(),Array(4).fill(first))
 assert.equal(a.state().mail.filter(m=>m.title==='世界BOSS名次奖励').length,4)
 const next=opening(e)
 a.call('boss.attack',{bossId:boss(e,'se').id,teamId:'1'})
 e.advance(next.end-e.now())
 assert.deepEqual(times(),Array(4).fill(first+30*DAY))
 assert.deepEqual(a.realm().cosmeticDue,[{id:a.id,at:first+30*DAY}])
})

test('外显：名片、历史消息、成员与两榜用当前佩戴，离线到期分别卸下并推送',t=>{
 const e=rivals(t),{a,b,db,game}=e
 opening(e)
 const bossId=boss(e,'center').id
 a.call('boss.attack',{bossId,teamId:'1'})
 const title='title_boss_center',frame='frame_boss_center',p=a.state()
 p.titles[title]=e.now()+3000;p.frames[frame]=e.now()+5000
 db.put('player:'+p.id,p)
 const channel='world'
 a.call('chat.send',{channel,text:'今日出征'})
 for(const id of [title,frame])a.call('cosmetic.wear',{id})
 const msg=a.call('chat.send',{channel:'alliance',text:'诸位请随我出战'}).message
 assert.deepEqual([msg.title,msg.frame],[title,frame])
 function check(tit:string,fr:string){
  const d=b.call('boss.detail',{bossId})
  const member=b.call('alliance.info').members.find((m:any)=>m.id===a.id)
  const messages=['world','alliance'].map(channel=>b.call('chat.history',{channel}).messages.find((m:any)=>m.playerId===a.id))
  for(const x of [member,...messages,d.all[0],d.guild[0],b.call('player.card',{playerId:a.id})]){
   assert.deepEqual([x.title??'',x.frame??''],[tit,fr])
  }
 }
 check(title,frame)
 assert.equal(db.dueAt('realm:'+p.realmId),e.now()+3000)
 const updates:unknown[]=[]
 game.send=x=>{if(x.push==='cosmetic.update'){assert.deepEqual(x.to,[a.id]);updates.push(x.data)}}
 e.advance(3000)
 assert.deepEqual(updates,[{title:'',frame,titleUntil:0,frameUntil:e.now()+2000}])
 check('',frame)
 e.advance(2000);game.tick()
 assert.equal(updates.length,2);assert.deepEqual(a.realm().cosmeticDue,[])
 check('','')
 assert.throws(()=>a.call('cosmetic.wear',{id:frame}),/已过期/)
})

test('外显：名册已过期而角色尚未清理时，列表和旧消息不读对方存档也不显示',t=>{
 const e=rivals(t),{a,b,db}=e
 opening(e)
 const bossId=boss(e,'se').id
 a.call('boss.attack',{bossId,teamId:'1'})
 a.call('chat.send',{channel:'world',text:'东南会合'})
 e.change(w=>{
  Object.assign(w.roster[a.id],{title:'title_boss_center',frame:'frame_boss_center',titleUntil:e.now(),frameUntil:e.now()-1})
  Object.assign(w.chat.world.at(-1)!,{title:'title_boss_center',frame:'frame_boss_center'})
 })
 const read=t.mock.method(db,'get')
 const detail=b.call('boss.detail',{bossId})
 const list=b.call('alliance.info').members
 const history=b.call('chat.history',{channel:'world'}).messages
 for(const row of [detail.all[0],detail.guild[0],list.find((x:any)=>x.id===a.id),history.at(-1)]){
  assert.deepEqual([row.title??'',row.frame??''],['',''])
 }
 assert.ok(!read.mock.calls.some(x=>x.arguments[0]==='player:'+a.id))
})

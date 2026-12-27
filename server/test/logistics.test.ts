import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg,DAY,sum,type Amounts} from '../src/core/config.ts'
import {capacity} from '../src/city/economy.ts'
import {disc,displayX,distance,key,neighbors,point,index} from '../src/core/hex.ts'
import {uid,type Mail,type March,type Player} from '../src/core/model.ts'
import type {ScoutReport} from '../src/world/scout.ts'
import {setup,rivals,team,type Seat} from './support.ts'

const HOUR=3600000
const edit=(e:ReturnType<typeof setup>,p:Seat,f:(s:Player)=>void)=>{
 const s=e.db.get<Player>('player:'+p.id)!
 f(s);e.db.put('player:'+p.id,s)
}

test('开服补给：欢迎礼只发一次，每日按北京时间，新档旧档与换季皆不重发',t=>{
 const e=setup(t,false,60),a=e.join('supply')
 const first=a.state(),welcome=first.mail.find(m=>m.title==='欢迎补给')!
 assert.deepEqual(welcome.rewards,cfg.logistics.supply.welcome)
 assert.deepEqual(first.mail.find(m=>m.title==='每日补给')!.rewards,cfg.logistics.supply.daily)
 assert.equal(a.call('mail.claimAll').rewards.chest_iron,28)
 assert.equal(a.state().bag.chest_iron,28)
 const midnight=DAY-(e.now()+8*HOUR)%DAY
 e.advance(midnight-1)
 assert.equal(a.state().mail.filter(m=>m.title==='每日补给').length,1)
 e.advance(1)
 assert.equal(e.db.get<Player>('player:'+a.id)!.mail.filter(m=>m.title==='每日补给').length,1)
 a.call('state.get');a.call('state.get')
 assert.equal(a.state().mail.filter(m=>m.title==='每日补给').length,2)
 const b=e.join('old-supply')
 edit(e,b,p=>{Reflect.deleteProperty(p,'supplyDay');Reflect.deleteProperty(p,'mailReserve');p.mail=[]})
 assert.deepEqual(b.state().mail.map(m=>m.title),['每日补给'])
 const w=a.realm()
 w.phase=cfg.season.phases.length-1;w.start=e.now()+1000-cfg.season.days*DAY/w.scale
 e.db.put('realm:'+w.id,w,e.now()+1000)
 e.advance(1000)
 assert.equal(a.state().season,2)
 assert.equal(a.state().mail.filter(m=>m.title==='每日补给').length,2)
 assert.equal(a.state().mail.filter(m=>m.title==='欢迎补给').length,1)
})

const letter=(at:number,rewards:Amounts={},read=false,kind:Mail['kind']='system'):Mail=>({id:uid(),at,title:'邮件',text:'正文',rewards,read,claimed:false,kind})
test('邮箱：只拉摘要、同刻游标分页、按类过滤，部分领取后保留余量',t=>{
 const e=setup(t),a=e.join('inbox')
 const rows=Array.from({length:80},(_,i)=>letter(e.now(),i===0?{food:200,tokens:1}:{},i!==0,i%2?'war':'system'))
 const cap=capacity(a.state(),a.realm())
 edit(e,a,p=>{p.mail=rows;p.resources.food=cap-30})
 const view=a.call('state.get').player
 assert.equal(view.mail,undefined);assert.equal(view.mailUnread,1)
 let before:string|undefined,all:string[]=[]
 do{
  const page=a.call('mail.list',before?{before}:{})
  assert.ok(page.mails.every((m:Mail)=>m.text===undefined&&m.rewards===undefined))
  all.push(...page.mails.map((m:Mail)=>m.id));before=page.next
 }while(before)
 assert.deepEqual(all,rows.map(m=>m.id))
 assert.equal(a.call('mail.list',{kind:'war'}).mails.every((m:Mail)=>m.kind==='war'),true)
 const m=rows[0],d=a.call('mail.claim',{mailId:m.id})
 assert.deepEqual(d.rewards,{food:30,tokens:1});assert.equal(d.left,true)
 assert.deepEqual(d.mail.rewards,{food:170})
 a.call('mail.deleteRead')
 assert.deepEqual(a.state().mail.map(m=>m.id),[m.id])
 assert.deepEqual(a.call('mail.claimAll').rewards,{})
 edit(e,a,p=>{p.resources.food-=170})
 assert.deepEqual(a.call('mail.claimAll').rewards,{food:170})
 assert.equal(a.state().resources.food,cap)
 assert.throws(()=>a.call('mail.claim',{mailId:m.id}),/附件已领取/)
 a.call('mail.deleteRead');assert.equal(a.state().mail.length,0)
})

test('邮箱上限：优先删已读，满箱时附件转存并可整领',t=>{
 const e=setup(t),a=e.join('inbox-limit')
 const read=letter(1,{},true)
 const rows=[...Array.from({length:199},()=>letter(1,{tokens:1})),read,letter(1,{},false)]
 edit(e,a,p=>p.mail=rows)
 assert.equal(a.state().mail.some(m=>m.id===read.id),false)
 assert.equal(a.state().mail.at(-1)?.id,rows.at(-1)?.id)
 edit(e,a,p=>p.mail=Array.from({length:205},()=>letter(1,{tokens:1})))
 const s=a.state()
 assert.equal(s.mail.length,200);assert.deepEqual(s.mailReserve,{tokens:5})
 assert.deepEqual(a.call('mail.list').reserve,{tokens:5})
 assert.equal(a.call('mail.claimAll').rewards.tokens,205)
 assert.equal(a.state().mailReserve.tokens,undefined)
})

// V1.2：不再由定时器按职位、功勋指派，期满后最先上线的副盟主继任
test('盟主继任：20 倍速与常速一样等现实 72 小时，期满后最先上线的副盟主继任，不看功勋',t=>{
 const e=setup(t,true,20),a=e.join('lead'),b=e.join('officer'),c=e.join('deputy'),idle=e.join('elite')
 for(const p of [a,b,c,idle])p.call('dev.skipChapter',{chapter:8})
 const id=a.call('alliance.create',{name:'继任测试',mode:'open'}).alliance.id
 for(const [p,role] of [[b,'officer'],[c,'deputy'],[idle,'elite']] as const){
  p.call('alliance.apply',{allianceId:id});a.call('alliance.setRole',{playerId:p.id,role})
 }
 e.advance(1000)
 edit(e,b,s=>s.merit=900)
 e.advance(DAY-1001);c.call('state.get')
 assert.equal(a.realm().alliances[id].roles[a.id],'leader')
 e.advance(2*DAY);c.call('state.get')
 assert.equal(a.realm().alliances[id].roles[a.id],'leader')
 e.advance(1);b.call('state.get');idle.call('state.get');assert.equal(a.realm().alliances[id].roles[a.id],'leader')
 c.call('state.get')
 const roles=a.realm().alliances[id].roles
 assert.equal(roles[c.id],'leader');assert.equal(roles[a.id],'deputy')
 for(const p of [a,b,c,idle])assert.equal(p.state().mail.filter(m=>m.title==='盟主继任').length,1)
})

test('盟主继任：常速满 72 小时，普通成员不继任，旧档补 seen',t=>{
 const e=setup(t,true),a=e.join('leader-72'),b=e.join('deputy-72'),c=e.join('member-72')
 for(const p of [a,b,c])p.call('dev.skipChapter',{chapter:8})
 const id=a.call('alliance.create',{name:'原盟',mode:'open'}).alliance.id
 for(const p of [b,c])p.call('alliance.apply',{allianceId:id})
 a.call('alliance.setRole',{playerId:b.id,role:'deputy'})
 const w=a.realm()
 for(const p of [a,b]){delete w.roster[p.id].seen;edit(e,p,s=>Reflect.deleteProperty(s,'seen'))}
 e.db.put('realm:'+w.id,w)
 e.advance(72*HOUR-1);b.call('state.get');assert.equal(a.realm().alliances[id].roles[a.id],'leader')
 e.advance(1);c.call('state.get');assert.equal(a.realm().alliances[id].roles[a.id],'leader')
 b.call('state.get');assert.equal(a.realm().alliances[id].roles[b.id],'leader')
})

test('侦察五档逐级显露，主城守军含城内空闲队伍，遮烟后仍实名急报',t=>{
 const e=rivals(t),{a,b,c,d}=e,origin=a.state().home!,at=disc(origin,4).map(point).find(p=>distance(p,origin)>0&&cfg.map.tiles[index(p)].terrain==='plain'&&!a.realm().homes[key(p)])!
 const stationed:March={id:uid(),playerId:d.id,teamId:'1',from:at,to:at,action:'garrison',status:'stationed',start:e.now(),end:e.now()}
 const away:March={...stationed,id:uid(),playerId:c.id,teamId:'2',to:origin}
 edit(e,c,p=>{
  p.home=at;p.protectedUntil=0;p.buildings.wall=1
  p.teams['1']={...p.teams['1'],troops:[400,600,800]}
  p.teams['2']={...p.teams['1'],teamId:'2',troops:[900,900,900]}
 })
 edit(e,d,p=>{p.teams['1'].troops=[100,200,300]})
 e.change(w=>{
  for(const k in w.homes)if(w.homes[k]===c.id)delete w.homes[k]
  w.homes[key(at)]=c.id;w.marches[stationed.id]=stationed;w.marches[away.id]=away
 })
 const sc=(level:number)=>{
  edit(e,a,p=>p.buildings.drill=level)
  const m=a.call('march.start',{...at,teamId:team.teamId,action:'scout'}).march as March
  e.advance(m.end-e.now())
  const header=a.call('mail.list',{kind:'scout'}).mails[0]
  assert.equal(header.payload,undefined)
  const report=a.call('mail.read',{mailId:header.id}).mail.payload as ScoutReport
  const back=a.realm().marches[m.id]
  if(back)e.advance(back.end-e.now())
  return {report,id:header.id}
 }
 for(const [i,level] of cfg.logistics.scout.levels.entries()){
  const {report}=sc(level)
  assert.equal(report.tier,i+1);assert.equal(report.reinforced,true);assert.equal(report.owner,c.state().name)
  if(i<2){
   assert.ok(Array.isArray(report.strength));assert.ok(report.strength[0]<2400&&report.strength[1]>2400)
   assert.equal(report.teams,undefined)
  }else{
   assert.equal(report.strength,2400)
   assert.deepEqual(report.teams?.map(x=>sum(x.units.map(u=>u.troops))),[600,1800])
   assert.equal(report.teams?.[0].units[0].heroId,d.state().teams['1'].heroIds[0])
  }
  assert.equal(!!report.odds,i>=1);assert.equal(!!report.wall,i>=1)
  assert.equal(!!report.loot,i>=3);assert.equal(!!report.teams?.[0].units[0].skills,i>=4)
  assert.equal(report.teams?.[0].owner,i===4?d.state().name:undefined)
  if(i===1){assert.equal(report.teamCount,2);assert.equal(sum(Object.values(report.composition!)),100)}
 }
 const snapshot=sc(17)
 edit(e,c,p=>p.teams['1'].troops[0]=50)
 assert.deepEqual(a.call('mail.read',{mailId:snapshot.id}).mail.payload,snapshot.report)
 const link={kind:'scout',id:snapshot.id}
 assert.throws(()=>a.call('chat.send',{channel:'world',text:'试探',link}),/只能分享给同盟/)
 const shared=a.call('chat.send',{channel:'alliance',text:'查看侦察报告',link}).message.link.id
 assert.deepEqual(b.call('scout.shared',{id:shared}).report,snapshot.report)
 assert.throws(()=>c.call('scout.shared',{id:shared}),/不可查看/)
 edit(e,c,p=>p.buildings.wall=9)
 assert.equal(sc(5).report.tier,1)
 assert.equal(sc(1).report.tier,0)
 edit(e,c,p=>p.buffs.veil=e.now()+HOUR)
 const dim=sc(17).report
 assert.equal(dim.blocked,'veil');assert.equal(dim.strength,undefined);assert.equal(dim.wall,undefined)
 const victim=c.state()
 assert.equal(victim.mail.find(m=>m.title==='侦察警报')?.text.includes(a.state().name),true)
 assert.deepEqual(victim.alerts[0].args,[a.state().name,'主城',displayX(at),at.r])
 e.advance(7*DAY)
 assert.throws(()=>b.call('scout.shared',{id:shared}),/已过期/)
})

test('低级斥候可看到中立城关与野怪的完整公开守军',t=>{
 const e=setup(t,true),a=e.join('public-guard');a.high()
 const town=cfg.map.cities.find(x=>x.kind==='city')!,gate=cfg.map.cities.find(x=>x.kind==='gate')!
 const home=a.state().home!,land=neighbors(home).find(p=>cfg.map.tiles[index(p)].level>0)!
 const camp=point(cfg.map.tiles.findIndex(p=>p.level===2&&!p.cityId))
 for(const [target,kind] of [[town,'city'],[gate,'gate'],[land,'empty'],[camp,'camp']] as const){
  const now=e.now(),w=a.realm()
  edit(e,a,p=>p.buildings.drill=1)
  w.sitesAt=now+HOUR;w.camps=kind==='camp'?{[key(camp)]:{kind:cfg.war.camps[0].id,level:2,mob:true}}:{}
  const to={q:target.q,r:target.r}
  const m:March={id:uid(),playerId:a.id,teamId:'1',from:home,to,action:'scout',status:'outbound',start:now,end:now+1}
  w.marches={[m.id]:m};e.db.put('realm:'+w.id,w,m.end)
  e.advance(1)
  const x=a.state().mail.find(x=>x.payload)!.payload!
  assert.equal(x.kind,kind);assert.equal(x.tier,1);assert.equal(x.odds,undefined)
  if(kind==='empty'){assert.ok(!x.publicTeams?.length);continue}
  assert.ok(x.publicTeams?.length)
  assert.ok(x.publicTeams.every(x=>x.formation&&x.units.every(u=>u.heroId&&u.rank&&u.skills?.length)))
 }
})

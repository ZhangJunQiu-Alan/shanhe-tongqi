import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg,DAY,values} from '../src/core/config.ts'
import {disc,distance,index,key,point} from '../src/core/hex.ts'
import {newAlliance,refitRealm,type Realm} from '../src/core/model.ts'
import {lands} from '../src/alliance/land.ts'
import {effectOf,shared} from '../src/alliance/perks.ts'
import {crowded,emptySite} from '../src/world/nodes.ts'
import {repace} from '../src/core/pace.ts'
import {rivals,setup} from './support.ts'

const HOUR=3600000,A=cfg.alliance
const at=(id:string)=>{const c=cfg.map.cities.find(c=>c.id===id)!;return {q:c.q,r:c.r}}
const kind=(type:string)=>cfg.map.cities.find(c=>c.type===type)!
const gate=cfg.map.cities.find(c=>c.kind==='gate')!
const own=(w:Realm,ally:string,...cities:string[])=>{for(const id of cities){w.alliances[ally].cities.push(id);w.cities[id].allianceId=ally}}
// 临时改动配置，测完复原
function tune<T extends object>(t:{after:(f:()=>void)=>void},o:T,x:Partial<T>){
 const old=Object.fromEntries(Object.keys(x).map(k=>[k,o[k as keyof T]]))
 Object.assign(o,x);t.after(()=>{Object.assign(o,old)})
}

test('同盟初始二十人；资料、徽章、权限与升级',t=>{
 const {a,b,c,ids,change}=rivals(t)
 let x=a.realm().alliances[ids[0]]
 assert.equal(x.capacity,20);assert.equal(x.level,1)
 x=a.call('alliance.profile',{tag:'风',badge:{form:2,color:3},intro:'以武会友'}).alliance
 assert.deepEqual([x.tag,x.badge,x.intro],['风',{form:2,color:3},'以武会友'])
 assert.throws(()=>a.call('alliance.profile',{badge:{form:99,color:0}}));assert.throws(()=>b.call('alliance.profile',{intro:'乱改'}),/无权/)
 assert.throws(()=>a.call('alliance.profile',{name:'临江'}),/名称已使用/)
 assert.deepEqual(b.call('alliance.info').can,A.permissions.member)
 assert.throws(()=>a.call('alliance.upgrade'),/经验不足/)
 change(w=>{w.alliances[ids[0]].exp=A.levels[0].exp+5})
 assert.throws(()=>b.call('alliance.upgrade'))
 const up=a.call('alliance.upgrade').alliance
 assert.deepEqual([up.level,up.exp,up.capacity,up.funds],[2,5,A.levels[1].members,90000-A.levels[0].cost.coin])
 const found=c.call('alliance.search',{query:'风'}).alliances[0]
 assert.equal(found.tag,'风');assert.equal(found.count,2);assert.ok(found.power>0)
})

test('寻盟先筛选排序再分页，旧查询仍取最初五十条',t=>{
 const {join,db,now}=setup(t,true),p=join('seek')
 p.call('dev.skipChapter',{chapter:8})
 const search=(args={})=>p.call('alliance.search',args)
 assert.deepEqual(search({by:'advice'}),{total:0,hasAlliances:false,alliances:[]})
 const w=p.realm()
 for(let i=0;i<56;i++){
  const id='seek'+i,leader='owner'+i,a=newAlliance(id,'渡口'+i,now()-i)
  w.roster[leader]={name:'守渡'+i,allianceId:id,merit:0,power:1000+i}
  a.roles[leader]='leader';a.tag=i===0?'长风万里':'渡口'
  a.recruit={mode:i%3===0?'open':i%3===1?'direct':'review',keep:i%3===1?99:0,power:0}
  if(i===55){a.capacity=1;a.recruit.mode='open'}
  if(i===53){a.applications.push(p.id);a.asked[p.id]={at:now(),note:'愿守城'}}
  w.alliances[id]=a
 }
 db.put('realm:'+w.id,w)
 const ids=(d:any)=>d.alliances.map((x:{id:string})=>x.id)
 const legacy=search()
 assert.deepEqual(Object.keys(legacy),['alliances'])
 assert.deepEqual(ids(legacy),Array.from({length:50},(_,i)=>'seek'+i))
 assert.equal(Object.hasOwn(legacy.alliances[0],'fit'),false)
 assert.deepEqual(ids(search({query:'长风万里'})),['seek0'])
 assert.deepEqual(ids(search({query:'seek53'})),['seek53'])
 const power=search({by:'power'}),all=search({by:'all',page:2})
 assert.equal(power.total,56)
 assert.deepEqual(ids(power),['seek55','seek54','seek53','seek52','seek51','seek50'])
 assert.deepEqual(power.alliances.slice(0,4).map((x:{fit:boolean,applied:boolean})=>[x.fit,x.applied]),[[true,false],[true,false],[true,true],[false,false]])
 assert.equal(all.total,56)
 assert.deepEqual(ids(all),['seek49','seek48','seek47','seek46','seek45','seek44'])
 const recommended=search({by:'advice'}),next=search({by:'advice',page:2})
 assert.equal(recommended.total,37)
 assert.deepEqual(ids(recommended),['seek54','seek53','seek51'])
 assert.deepEqual(ids(next),['seek50','seek48','seek47'])
 const filtered=search({by:'power',mode:'direct',vacant:true,fit:false})
 assert.equal(filtered.total,18)
 assert.equal(filtered.alliances[0].id,'seek52')
 assert.deepEqual(search({mode:'direct',vacant:true,fit:true}),{total:0,hasAlliances:true,alliances:[]})
 assert.equal(search({query:'渡口5',mode:'review'}).total,3)
 assert.deepEqual(search({by:'all',page:99}),{total:56,hasAlliances:true,alliances:[]})
 for(const args of [{by:'rank'},{by:null},{mode:''},{vacant:'false'},{fit:1},{page:'2'},{page:0},{page:1.5},{page:null}]){
  assert.throws(()=>search(args))
 }
})

test('申请名单带名字战力；有效期与冷却填数后生效',t=>{
 const {join,a,b,ids,advance}=rivals(t),e=join('e')
 e.high();e.call('alliance.apply',{allianceId:ids[0]})
 const who=a.call('alliance.info').applicants[0]
 assert.equal(who.id,e.id);assert.ok(who.power>0)
 tune(t,A.join,{applyHours:1,cooldownHours:24})
 advance(2*HOUR);assert.equal(a.call('alliance.info').applicants.length,0)
 b.call('alliance.leave');assert.throws(()=>b.call('alliance.apply',{allianceId:ids[1]}),/退盟不久/)
 advance(DAY);b.call('alliance.apply',{allianceId:ids[1]})
})

test('捐献入库并得贡献；研究计时；退盟贡献清零',t=>{
 const {a,b,ids,advance,change}=rivals(t)
 const wood=b.state().resources.wood,out=b.call('alliance.donate',{kind:'wood'})
 assert.equal(out.points,10);assert.equal(out.alliance.stores.wood,2000);assert.equal(b.state().resources.wood,wood-2000)
 assert.deepEqual(out.alliance.ledger[b.id],{total:10,season:10,balance:10});assert.equal(out.alliance.exp,10)
 assert.throws(()=>b.call('alliance.donate',{kind:'gem'}))
 change(w=>{const x=w.alliances[ids[0]];x.stores={food:99999,wood:99999,stone:99999,iron:99999};x.techs.harvest=2})
 // V1.2：不再先定研究项，由仓库补足即开工
 assert.throws(()=>a.call('alliance.fund',{techId:'build'}),/2级/)
 assert.throws(()=>b.call('alliance.fund',{techId:'harvest'}),/官员/);a.call('alliance.fund',{techId:'harvest'})
 assert.throws(()=>a.call('alliance.fund',{techId:'harvest'}),/正在研究/)
 advance(1800*3*1000-1);assert.equal(a.realm().alliances[ids[0]].techs.harvest,2)
 advance(1);const w=a.realm();assert.equal(w.alliances[ids[0]].techs.harvest,3);assert.deepEqual(w.alliances[ids[0]].research,{})
 assert.equal(shared(w,w.alliances[ids[0]],'harvest'),12)
 b.call('alliance.leave');assert.equal(a.realm().alliances[ids[0]].ledger[b.id],undefined)
})

test('五类城池效果各异；建设由官员定、全员捐，设施放大效果',t=>{
 const {a,b,c,ids,advance,change}=rivals(t),eco=kind('economy'),mil=kind('military')
 change(w=>own(w,ids[0],eco.id,mil.id))
 const seen=A.cityTypes.map(x=>JSON.stringify(effectOf(a.realm(),kind(x.id).id)))
 assert.equal(new Set(seen).size,5)
 assert.throws(()=>b.call('town.plan',{cityId:mil.id,target:'level'}),/官员/)
 assert.throws(()=>a.call('town.plan',{cityId:mil.id,target:'market'}));assert.throws(()=>a.call('town.plan',{cityId:mil.id,target:'wall'}))
 assert.throws(()=>c.call('town.plan',{cityId:mil.id,target:'level'}),/不归本盟/)
 a.call('town.plan',{cityId:mil.id,target:'parade'})
 const gave=b.call('town.donate',{cityId:mil.id,kind:'wood'})
 assert.equal(gave.town.project.have.wood,2000);assert.equal(gave.points,10)
 assert.throws(()=>b.call('town.donate',{cityId:mil.id,kind:'coin'}),/募足/)
 assert.throws(()=>a.call('town.fund',{cityId:mil.id}),/不足/)
 change(w=>{w.alliances[ids[0]].stores={food:20000,wood:20000,stone:20000,iron:20000}})
 const need=gave.town.project.need,done=a.call('town.fund',{cityId:mil.id})
 assert.equal(done.alliance.stores.wood,20000-need.wood+2000);assert.ok(done.town.project.end)
 assert.throws(()=>a.call('town.cancel',{cityId:mil.id}))
 const before=effectOf(a.realm(),mil.id).stats.force
 advance(1800*1000+1);assert.equal(a.realm().cities[mil.id].works.parade,1);assert.ok(effectOf(a.realm(),mil.id).stats.force>before)
 assert.throws(()=>a.call('town.plan',{cityId:mil.id,target:'parade'}),/不可高于城池等级/)
 const info=c.call('town.info',{cityId:mil.id});assert.deepEqual(info.garrison,[])
 // 撤销工程，已募之物转入同盟仓库
 a.call('town.plan',{cityId:eco.id,target:'level'});b.call('town.donate',{cityId:eco.id,kind:'iron'})
 const iron=a.realm().alliances[ids[0]].stores.iron
 assert.equal(a.call('town.cancel',{cityId:eco.id}).alliance.stores.iron,iron+2000)
})

test('城池与农田产出归同盟仓库，不分给个人',t=>{
 const {a,b,ids,advance,change,now}=rivals(t),eco=kind('economy')
 change(w=>{own(w,ids[0],eco.id);w.alliances[ids[0]].pointsAt=now()})
 const before=a.realm().alliances[ids[0]].stores.food
 advance(DAY);const x=(a.call('war.info'),a.realm().alliances[ids[0]]),day=effectOf(a.realm(),eco.id).daily
 assert.ok(Math.abs(x.stores.food-before-day.food)<=1);assert.ok(!('dues' in x))
 assert.throws(()=>b.call('alliance.harvest'),/不支持/)
 const rows=b.call('alliance.log',{book:'stock'}).rows.filter((r:any)=>r.kind==='crop')
 assert.ok(rows.length<=2);assert.ok(rows.some((r:any)=>r.goods.food>0&&r.goods.coin>0))
})

test('总部定界、旗帜相接，领土推算与先占',t=>{
 const {a,b,c,ids,advance,free,change}=rivals(t)
 const seat=free(a.state().home!,2,5)
 assert.throws(()=>a.call('build.raise',{kind:'flag',...seat}),/相接/)
 assert.throws(()=>b.call('build.raise',{kind:'hq',...seat}),/盟主/)
 a.call('build.raise',{kind:'hq',...seat});assert.deepEqual(lands(a.realm()),{})
 advance(cfg.war.structures.find(x=>x.id==='hq')!.seconds*1000)
 const land=lands(a.realm())[ids[0]];assert.equal(land.length,disc(seat,A.territory.reach.hq).length)
 assert.ok(a.call('map.view',{...seat,radius:4}).land[ids[0]].includes(index(seat)))
 assert.throws(()=>a.call('build.raise',{kind:'hq',...free(seat,2,5)}),/上限/)
 const rim=disc(seat,11).map(point).find(n=>distance(n,seat)>=10&&emptySite(a.realm(),n)&&!crowded(a.realm(),n,false))!
 a.call('build.raise',{kind:'flag',...rim});advance(HOUR)
 assert.ok(lands(a.realm())[ids[0]].length>land.length)
 // 后来者不得占先手
 change(w=>{w.builds['x']={...seat,id:'x',kind:'hq',allianceId:ids[1],by:c.id,start:w.start+9*DAY,end:0,hp:9}})
 assert.equal(lands(a.realm())[ids[0]].includes(index(seat)),true)
 assert.equal(a.call('war.info').limits.flag,A.levels[0].flags)
})

test('普通成员可发起与解散集结；关隘可即时攻取，城池不可',t=>{
 const {a,b,c,ids,advance,change}=rivals(t)
 const mil=kind('military'),r=b.call('rally.create',{...at(mil.id),teamId:'1'}).rally
 a.call('rally.join',{rallyId:r.id,teamId:'1'})
 assert.throws(()=>a.call('rally.disband',{rallyId:r.id}),/发起者/)
 b.call('rally.disband',{rallyId:r.id});assert.equal(values(a.realm().marches).length,0)
 assert.throws(()=>b.call('rally.create',{...at(mil.id),teamId:'1',engine:cfg.war.engines.find(e=>e.cost)!.id}),/官员/)
 assert.throws(()=>b.call('march.start',{...at(mil.id),teamId:'1',action:'siege'}),/集结/)
 // 他盟所据的关隘，一队便可破
 change(w=>{own(w,ids[1],gate.id);w.phase=2;w.cities[gate.id].broken=gate.waves.length;w.cities[gate.id].brokenAt=w.start+HOUR;w.cities[gate.id].at=w.start+HOUR;w.cities[gate.id].hp=1})
 const m=b.call('march.start',{...at(gate.id),teamId:'1',action:'siege'}).march
 change(w=>{const x=w.cities[gate.id];x.hp=1;x.at=m.end;x.brokenAt=m.end})
 advance(m.end-m.start)
 const w=a.realm();assert.equal(w.cities[gate.id].allianceId,ids[0]);assert.ok(!w.alliances[ids[1]].cities.includes(gate.id))
 assert.equal(w.alliances[ids[0]].score.first,gate.tier**2*A.season.points.first);assert.equal(w.alliances[ids[0]].ledger[b.id].total,A.contribution.capture)
 assert.equal(w.alliances[ids[1]].battles[0].side,'defend');assert.ok(c.state().alerts.length>=0)
})

test('保护期三小时，兵力上限填数即生效',t=>{
 const {a,b,ids,change}=rivals(t),mil=kind('military')
 tune(t,A.rally,{troops:5000})
 const r=a.call('rally.create',{...at(mil.id),teamId:'1'}).rally
 assert.throws(()=>b.call('rally.join',{rallyId:r.id,teamId:'1'}),/兵力上限/)
 a.call('rally.disband',{rallyId:r.id})
 change(w=>{own(w,ids[1],mil.id);w.cities[mil.id].safe=w.start+DAY})
 assert.throws(()=>a.call('rally.create',{...at(mil.id),teamId:'1'}),/保护期/)
})

test('资源援助：送达入库，召回原物带回，限本盟',t=>{
 const {a,b,c,ids,advance,db}=rivals(t)
 const set=(s:typeof a,n:number)=>{const p=s.state();p.resources.wood=n;db.put('player:'+s.id,p)}
 set(a,50000);set(b,100)
 const base={teamId:'1',action:'aid'}
 assert.throws(()=>a.call('march.start',{...base,...c.state().home!,goods:{wood:100}}),/本盟/)
 assert.throws(()=>a.call('march.start',{...base,...b.state().home!,goods:{wood:-5}}));assert.throws(()=>a.call('march.start',{...base,...b.state().home!,goods:{wood:49999999}}))
 assert.throws(()=>a.call('march.start',{...base,...b.state().home!}))
 const m=a.call('march.start',{...base,...b.state().home!,goods:{wood:9000}}).march
 assert.equal(m.goods,undefined);assert.ok(a.state().resources.wood<42000)
 advance(m.end-m.start);assert.ok(b.state().resources.wood>=9100)
 assert.equal(a.realm().alliances[ids[0]].ledger[a.id]?.total??0,0) // 援助贡献日界结算（V1.2 复审补定）
 advance(m.end-m.start);assert.equal(values(a.realm().marches).length,0)
 const have=a.state().resources.wood,n=a.call('march.start',{...base,...b.state().home!,goods:{wood:9000}}).march
 advance(1000);a.call('march.recall',{marchId:n.id});advance(HOUR)
 assert.ok(a.state().resources.wood>=have)
 advance(DAY);a.state();assert.equal(a.realm().alliances[ids[0]].ledger[a.id].total,9)
})

test('作战任务可指派到人，完成者得贡献',t=>{
 const {a,b,ids,advance}=rivals(t),to=a.state().home!
 assert.throws(()=>b.call('order.issue',{type:'support',...to,members:[b.id]}))
 assert.throws(()=>a.call('order.issue',{type:'support',...to,members:['nobody']}))
 a.call('order.issue',{type:'support',...to,members:[b.id]})
 let o=a.realm().alliances[ids[0]].orders[0];assert.deepEqual([o.to,o.heeded,o.done],[[b.id],[b.id],[]])
 assert.throws(()=>a.call('order.heed',{orderId:o.id}),/指派/)
 const m=b.call('march.start',{...to,teamId:'1',action:'garrison'}).march;advance(m.end-m.start)
 const x=a.realm().alliances[ids[0]];o=x.orders[0]
 assert.deepEqual(o.done,[b.id]);assert.equal(x.ledger[b.id].total,A.contribution.mission)
})

test('同盟赛季按所定周期结算：发奖一次，清赛季数据，留长期成长',t=>{
 tune(t,A.season,{days:30})
 const {a,b,c,ids,advance,change,db,now}=rivals(t),mil=kind('military')
 change(w=>{
  own(w,ids[0],mil.id);Object.assign(w.cities[mil.id],{level:3,works:{parade:2}})
  const x=w.alliances[ids[0]];x.level=3;x.exp=77;x.techs.guard=4;x.ledger={[a.id]:{total:500,season:40,balance:0}};x.pointsAt=w.start
  w.builds['1,1']={q:1,r:1,id:'x',kind:'hq',allianceId:ids[0],by:a.id,start:0,end:0,hp:9}
 })
 const league=a.call('league.info');assert.equal(league.league.n,1);assert.equal(league.people[0].season,40)
 advance(30*DAY)
 const w=a.realm(),x=w.alliances[ids[0]]
 assert.equal(w.season,2);assert.equal(w.league.n,2);assert.deepEqual(w.league.past,[1])
 assert.deepEqual([x.cities,x.points,x.score,x.ledger[a.id].season],[[],0,{},0]);assert.deepEqual(w.builds,{})
 assert.deepEqual([w.cities[mil.id].allianceId,w.cities[mil.id].level,w.cities[mil.id].works],[null,1,{}])
 assert.deepEqual([x.level,x.exp,x.techs.guard,x.ledger[a.id].total,Object.keys(x.roles).length],[3,77,4,500,2])
 const title='同盟赛季第1季结算',mails=()=>b.state().mail.filter(m=>m.title===title)
 assert.equal(mails().length,1);assert.equal(mails()[0].rewards.tokens,cfg.season.places[0].tokens+cfg.season.tokensPerCity)
 assert.equal(c.state().mail.find(m=>m.title===title)!.rewards.tokens,undefined)
 const past=a.call('league.past',{n:1}).season;assert.equal(past.rows[0].cities,1);assert.equal(past.people[0].season,40)
 // 结算途中重来：已有记录，不再发奖
 change(w=>{w.league.n=1;w.phase=cfg.season.phases.length-1;w.start=now()+DAY-30*DAY});advance(DAY)
 assert.equal(mails().length,1);assert.equal(a.realm().league.n,2)
 assert.ok(db.get('league:'+w.id+':1'))
})

test('积分来源填数后入账，分项之和即总分',t=>{
 const {a,ids,advance,change}=rivals(t),mil=kind('military')
 tune(t,A.season.points,{territoryHour:1,facility:7})
 change(w=>{own(w,ids[0],mil.id);w.alliances[ids[0]].pointsAt=w.start;w.cities[mil.id].project={target:'parade',need:{},have:{},start:w.start,end:w.start+HOUR}})
 advance(2*HOUR);const x=(a.call('war.info'),a.realm().alliances[ids[0]])
 assert.equal(x.score.build,7);assert.ok(x.score.territory>0)
 assert.ok(Math.abs(values(x.score).reduce((n,y)=>n+y,0)-x.points)<1e-6)
})

test('旧档：上限折成等级、积分与科技保留，赛季按区服日接续',t=>{
 const env=setup(t,true),a=env.join('a'),w=a.realm()
 const old=newAlliance('z','旧盟',w.start) as any
 for(const k of ['ledger','score','crop','stores','level','exp','badge','tag','intro','created','research','dues','battles','asked'])delete old[k]
 Object.assign(old,{capacity:33,points:88,funds:500,techs:{guard:6}})
 w.alliances={z:old};for(const x of values(w.cities)){delete (x as any).works;delete (x as any).level}
 delete (w as any).league
 refitRealm(w,w.start+40*DAY)
 const x=w.alliances.z
 assert.deepEqual([x.level,x.capacity,x.points,x.score.hold,x.funds,x.techs.guard,x.techs.rally],[5,36,88,88,500,6,0])
 assert.equal(w.league.n,1);assert.equal(w.league.end,w.start+41*DAY);assert.equal(w.cities.c1.level,1)
})

test('审查所得：查询不吞贡赋，升级前按旧产量结清，迁城后援助原物带回',t=>{
 const {a,b,ids,advance,change,db,now}=rivals(t),eco=kind('economy'),id=ids[0]
 change(w=>{own(w,id,eco.id);w.alliances[id].pointsAt=now()})
 const base=a.realm().alliances[id].funds,tribute=cfg.war.tributeHour[eco.tier]
 for(let i=0;i<60;i++){advance(60000);a.call('league.info')}
 assert.equal(a.realm().alliances[id].funds,base+tribute)
 change(w=>{const x=w.alliances[id];x.crop={};x.pointsAt=now();w.cities[eco.id].project={target:'level',need:{},have:{},start:0,end:now()+HOUR}})
 const old=effectOf(a.realm(),eco.id).daily.food,had=a.realm().alliances[id].stores.food
 advance(HOUR);assert.equal(a.realm().cities[eco.id].level,2);assert.equal(a.realm().alliances[id].stores.food,had+Math.floor(old/24))
 const p=a.state();p.resources.wood=20000;db.put('player:'+a.id,p)
 a.call('order.issue',{type:'support',...b.state().home!,members:[a.id]})
 const spot=b.state().home!,m=a.call('march.start',{teamId:'1',action:'aid',...spot,goods:{wood:3000}}).march,left=a.state().resources.wood
 change(w=>{w.homes[key(spot)]=a.id})
 advance(m.end-m.start);assert.deepEqual(a.realm().alliances[id].orders[0].done,[])
 change(w=>{w.homes[key(spot)]=b.id})
 advance(m.end-m.start);assert.ok(a.state().resources.wood>=left+3000)
})
test('审查所得：注销不留残局，原型键不入候补，驻地易主不得逗留',t=>{
 const {a,b,ids,advance,change,now}=rivals(t),mil=kind('military')
 a.call('troop.muster',{teamIds:['constructor','toString']});assert.deepEqual(a.state().muster,[])
 const r=a.call('rally.create',{...at(mil.id),teamId:'1'}).rally;b.call('rally.join',{rallyId:r.id,teamId:'1'})
 advance(120000);const end=a.realm().rallies[r.id].end
 change(w=>{const c=w.cities[mil.id];Object.assign(c,{broken:mil.waves.length,brokenAt:end,hp:1,at:end})})
 a.call('account.erase',{name:a.state().name});assert.equal(Object.keys(b.realm().rallies).length,0)
 advance(DAY);assert.equal(values(b.realm().marches).length,0)
 change(w=>{w.alliances[ids[0]].cities=[mil.id];w.cities[mil.id].allianceId=ids[0]})
 const g=b.call('march.start',{...at(mil.id),teamId:'1',action:'garrison'}).march;advance(g.end-g.start)
 assert.equal(values(b.realm().marches)[0].status,'stationed')
 change(w=>{w.phase=cfg.season.phases.length-1;w.start=now()+DAY-30*DAY});advance(DAY)
 assert.ok(values(b.realm().marches).every(m=>m.status==='returning'))
})
test('各种倍率下日界相合，同盟赛季随大区同时换季，盟战同刻结清',t=>{
 for(const scale of [1.4,.7,2.8,11]){
  const env=setup(t,true,scale),a=env.join('a');a.high()
  const w=()=>a.realm()
  for(let i=0;i<70;i++)env.advance(Math.ceil(DAY/scale))
  assert.equal(w().season,3);assert.equal(w().league.n,3);assert.deepEqual(w().league.past,[1,2])
 }
 const {a,ids,advance,change}=rivals(t)
 advance(DAY);change(w=>{w.wars=[{id:'w',a:ids[0],b:ids[1],by:a.id,start:w.start,end:w.league.end,lost:9,score:{[ids[0]]:9,[ids[1]]:0}}]})
 advance(30*DAY)
 assert.equal(a.call('league.past',{n:1}).season.rows[0].score.war,120)
 assert.ok(a.state().mail.some(m=>m.title==='盟战结束'))
 const w=a.realm();repace(w,[],11,w.start+31*DAY)
 assert.equal(w.league.end,w.start+Math.ceil(30*DAY/11))
})

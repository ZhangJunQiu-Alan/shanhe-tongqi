import {syncUpkeep} from '../src/alliance/upkeep.ts'
import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg,DAY,values} from '../src/core/config.ts'
import {distance,key,point,disc} from '../src/core/hex.ts'
import {refitRealm,type Realm} from '../src/core/model.ts'
import {ownerAt} from '../src/alliance/land.ts'
import {crowded,emptySite} from '../src/world/nodes.ts'
import {rivals} from './support.ts'

// 同盟 V1.1 验收。待定的数一律由测试临时给出，不代表定案
const HOUR=3600000,A=cfg.alliance
const site=(f:(c:typeof cfg.map.cities[number])=>boolean)=>cfg.map.cities.find(f)!
const eco=site(c=>c.type==='economy'),mil=site(c=>c.type==='military'),gate=site(c=>c.kind==='gate')
const at=(c:{q:number,r:number})=>({q:c.q,r:c.r})
const own=(w:Realm,ally:string,...ids:string[])=>{for(const id of ids){w.alliances[ally].cities.push(id);w.cities[id].allianceId=ally}}
function tune<T extends object>(t:{after:(f:()=>void)=>void},o:T,x:Partial<T>){
 const old=Object.fromEntries(Object.keys(x).map(k=>[k,o[k as keyof T]]))
 Object.assign(o,x);t.after(()=>{Object.assign(o,old)})
}
const upkeep=(t:Parameters<typeof tune>[0],resume:'cycle'|'manual'='cycle')=>tune(t,A.upkeep,{hours:6,food:Array.from({length:10},(_,i)=>4000*(i+1)),types:{military:1,economy:2,strategy:1,core:3,tech:1},resume})
const farms=(t:Parameters<typeof tune>[0],from:'member'|'store'='member')=>tune(t,A.farm,{limit:1,range:4,from,levels:[{cost:{wood:1000},seconds:600,daily:2400},{cost:{wood:2000},seconds:600,daily:4800}]})
type Env=ReturnType<typeof rivals>
// 让一城一触即破，由 who 单队夺取关隘
function seize({change,advance}:Env,who:Env['a'],city=gate){
 const m=who.call('march.start',{...at(city),teamId:'1',action:'siege'}).march
 change(w=>{Object.assign(w.cities[city.id],{hp:1,at:m.end,broken:city.waves.length,brokenAt:m.end})})
 advance(m.end-m.start);advance(m.end-m.start+HOUR/2)
}

test('待定规则一律不生效：不收维护、不开农田、不记战争分',t=>{
 const {a,b,ids,advance,change}=rivals(t)
 change(w=>{own(w,ids[0],mil.id);w.phase=2})
 assert.equal(a.realm().league.end,a.realm().start+30*DAY);assert.equal(a.realm().upkeepAt,0)
 assert.throws(()=>b.call('farm.raise',{...at(mil)}),/规则待定/)
 const info=a.call('town.info',{cityId:mil.id});assert.equal(info.upkeep,null)
 advance(25*DAY);const w=a.realm()
 assert.equal(w.season,1);assert.equal(w.league.n,1);assert.equal(w.cities[mil.id].allianceId,ids[0]);assert.equal(w.cities[mil.id].idle,false)
 assert.ok(w.alliances[ids[0]].score.hold>0);assert.equal(w.alliances[ids[0]].score.war,undefined)
})
test('占领后三小时内不可再攻；首次占领积分不重复，短期反复易手不给',t=>{
 const env=rivals(t),{a,c,ids,advance,change}=env
 tune(t,cfg.war,{cityMembers:cfg.war.cityMembers.map(()=>1)});change(w=>{w.phase=2});seize(env,a)
 const first=gate.tier**2*A.season.points.first
 let w=a.realm();const since=w.cities[gate.id].since
 assert.equal(w.cities[gate.id].allianceId,ids[0]);assert.equal(w.cities[gate.id].safe-since,3*HOUR)
 assert.equal(w.alliances[ids[0]].score.first,first)
 assert.throws(()=>c.call('march.start',{...at(gate),teamId:'1',action:'siege'}),/保护期/)
 // 已在途中而抵达时仍受保护的，不战而返
 change(w=>{w.cities[gate.id].safe=0})
 const m=c.call('march.start',{...at(gate),teamId:'1',action:'siege'}).march
 change(w=>{Object.assign(w.cities[gate.id],{safe:m.end+HOUR,hp:1,at:m.end,broken:gate.waves.length,brokenAt:m.end})})
 advance(m.end-m.start);assert.equal(a.realm().cities[gate.id].allianceId,ids[0]);advance(DAY)
 tune(t,A.season.fair,{flipHours:24*30})
 seize(env,c);w=a.realm();assert.equal(w.cities[gate.id].allianceId,ids[1]);assert.equal(w.alliances[ids[1]].score.first,first)
 advance(4*HOUR);seize(env,a);w=a.realm()
 assert.equal(w.cities[gate.id].allianceId,ids[0]);assert.equal(w.alliances[ids[0]].score.first,first)
 const kinds=a.call('alliance.log',{book:'event'}).rows.map((x:any)=>x.kind)
 assert.deepEqual(kinds.filter((k:string)=>['capture','lost','retake'].includes(k)),['retake','lost','capture'])
 // 窗口内第二次易手，来者即便从未占过也不得分，但名额留着
 change(w=>{const x=w.cities[gate.id];x.taken=[ids[0]];x.safe=0});seize(env,c);w=a.realm()
 assert.equal(w.cities[gate.id].allianceId,ids[1]);assert.equal(w.alliances[ids[1]].score.first,first);assert.ok(!w.cities[gate.id].taken.includes(ids[1]))
})
test('持续占领越久积分越高，权重只作用于总分',t=>{
 const {a,ids,advance,change,now}=rivals(t)
 change(w=>{own(w,ids[0],mil.id);w.alliances[ids[0]].pointsAt=now()})
 const read=()=>{a.call('war.info');return a.realm().alliances[ids[0]].score.hold??0}
 advance(5*HOUR);const x=read();advance(5*HOUR);const y=read()
 assert.ok(x>0&&Math.abs(y-2*x)<1e-6)
 const s=A.season.scores.find(s=>s.id==='hold')!;tune(t,s,{weight:2});advance(HOUR)
 const z=read();assert.ok(Math.abs(a.realm().alliances[ids[0]].points-2*z)<1e-6)
})
test('战争分按实损计：未过门槛一概不记，过则攻守各得',t=>{
 const env=rivals(t),{a,c,ids,advance,change}=env
 tune(t,A.season.points,{kill:10,gate:50,defend:30});tune(t,A.season.fair,{minLoss:1e9})
 change(w=>{w.phase=2;own(w,ids[1],gate.id)})
 const g=c.call('march.start',{...at(gate),teamId:'1',action:'garrison'}).march;advance(g.end-g.start)
 const arm=()=>{for(const s of [a,c]){const p=s.state();p.teams['1'].troops=[1000,1000,1000];p.teams['1'].mix=[{4:1000},{4:1000},{4:1000}];env.db.put('player:'+s.id,p)}}
 const strike=()=>{arm();const m=a.call('march.start',{...at(gate),teamId:'1',action:'siege'}).march;advance(m.end-m.start);advance(DAY)
  const w=a.realm();return ids.map(id=>[w.alliances[id].score.war??0,w.alliances[id].score.defend??0])}
 assert.deepEqual(strike(),[[0,0],[0,0]])
 const feats=a.realm().alliances[ids[0]].ledger[a.id];assert.ok(feats.feats!.kill>0&&feats.now!.valor>0)
 tune(t,A.season.fair,{minLoss:1})
 arm();change(w=>{w.cities[gate.id].allianceId=ids[1]})
 if(!values(c.realm().marches).length){const q=c.call('march.start',{...at(gate),teamId:'1',action:'garrison'}).march;advance(q.end-q.start)}
 const [mine,theirs]=strike()
 assert.ok(mine[0]>0||theirs[0]>0);assert.ok(theirs[1]===30||a.realm().cities[gate.id].allianceId===ids[0])
})
test('维护：付粮有记录；欠缴停产、撤军回主城、禁止驻守；付清即复',t=>{
 const env=rivals(t),{a,b,ids,advance,change,now}=env;upkeep(t)
 change(w=>{own(w,ids[0],mil.id);w.alliances[ids[0]].stores.food=1500;w.alliances[ids[0]].pointsAt=now()})
 a.call('war.info');advance(1)
 const g=b.call('march.start',{...at(mil),teamId:'1',action:'garrison'}).march;advance(g.end-g.start)
 assert.equal(values(a.realm().marches)[0].status,'stationed')
 // 另在野外要塞安过家，也须回主城
 const fort=env.free(b.state().home!,2,5)
 change(w=>{w.builds[key(fort)]={...fort,id:'f',kind:'fort',allianceId:ids[0],by:a.id,start:0,end:0,hp:9};values(w.marches)[0].base=fort})
 while(a.realm().upkeepAt===0)advance(HOUR)
 const troops=b.state().teams['1'].troops,wait=()=>advance(a.realm().upkeepAt-now())
 wait();let w=a.realm();assert.equal(w.alliances[ids[0]].stores.food,500);assert.equal(w.cities[mil.id].idle,false)
 const grain=b.state().resources.food
 wait();w=a.realm();assert.equal(w.cities[mil.id].idle,true);assert.equal(w.alliances[ids[0]].stores.food,500)
 const m=values(w.marches)[0];assert.equal(m.status,'returning');assert.deepEqual(m.to,b.state().home)
 assert.ok(b.state().resources.food>=grain);assert.deepEqual(b.state().teams['1'].troops,troops)
 advance(m.end-now());assert.equal(values(a.realm().marches).length,0)
 assert.throws(()=>b.call('march.start',{...at(mil),teamId:'1',action:'garrison'}),/欠缴维护/)
 // 停产：不再有铜钱入库
 const coin=a.realm().alliances[ids[0]].funds;advance(HOUR);a.call('war.info');assert.equal(a.realm().alliances[ids[0]].funds,coin)
 assert.throws(()=>a.call('town.restore',{cityId:mil.id}),/自动恢复/)
 change(w=>{w.alliances[ids[0]].stores.food=9000});wait()
 assert.equal(a.realm().cities[mil.id].idle,false);b.call('march.start',{...at(mil),teamId:'1',action:'garrison'})
 const log=b.call('alliance.log',{book:'upkeep'}).rows
 assert.deepEqual(log.map((x:any)=>x.kind),['paid','unpaid','paid']);assert.equal(log[0].goods.food,-1000)
})
test('维护按等级与类型计；许补缴时官员可当场恢复；规则撤下则放开',t=>{
 const {a,b,ids,advance,change,now}=rivals(t);upkeep(t,'manual')
 change(w=>{own(w,ids[0],mil.id,eco.id);w.cities[eco.id].level=3;w.cities[mil.id].idle=true;w.alliances[ids[0]].stores.food=100000})
 assert.equal(a.call('town.info',{cityId:mil.id}).upkeep.food,1000);assert.equal(a.call('town.info',{cityId:eco.id}).upkeep.food,6000)
 assert.throws(()=>b.call('town.restore',{cityId:mil.id}),/官员/)
 assert.equal(a.call('town.restore',{cityId:mil.id}).town.idle,false)
 change(w=>{w.cities[mil.id].idle=true});tune(t,A.upkeep,{hours:null});advance(DAY);advance(DAY)
 assert.equal(a.realm().cities[mil.id].idle,false);assert.equal(a.realm().upkeepAt,0);assert.ok(now())
})
test('农田：限领土与范围内，每城有上限，建成升级后产粮入仓',t=>{
 const {a,b,c,ids,advance,change,now}=rivals(t);farms(t)
 change(w=>{own(w,ids[0],eco.id)})
 const w=a.realm(),spots=disc(eco,4).map(point).filter(x=>emptySite(w,x)&&!crowded(w,x,false)&&ownerAt(w,x)===ids[0])
 const [spot]=spots,other=spots.find(x=>distance(x,spot)>2)!
 assert.throws(()=>c.call('farm.raise',spot),/领土/)
 assert.throws(()=>b.call('farm.raise',{...b.state().home!}))
 assert.throws(()=>a.call('build.raise',{...spot,kind:'farm'}))
 const wood=b.state().resources.wood;b.call('farm.raise',spot);assert.ok(b.state().resources.wood<=wood-1000+50)
 assert.throws(()=>b.call('farm.raise',other),/上限/)
 advance(600000);assert.equal(a.realm().builds[key(spot)].level,1)
 change(w=>{const x=w.alliances[ids[0]];x.pointsAt=now();x.crop={};x.stores.food=0})
 const grain=()=>a.call('alliance.log',{book:'stock'}).rows.filter((x:any)=>x.kind==='farmed').reduce((n:number,x:any)=>n+x.goods.food,0),had=grain()
 advance(HOUR);a.call('war.info');assert.equal(grain()-had,100);assert.ok(a.realm().alliances[ids[0]].stores.food>=100)
 assert.throws(()=>c.call('march.start',{...spot,teamId:'1',action:'raze'}),/规则待定/)
 a.call('farm.upgrade',spot);advance(600000);assert.equal(a.realm().builds[key(spot)].level,2)
 assert.throws(()=>a.call('farm.upgrade',spot),/满级/)
 assert.equal(a.call('town.info',{cityId:eco.id}).farms.length,1)
 b.call('farm.remove',spot);assert.equal(a.realm().builds[key(spot)],undefined)
 assert.ok(a.call('alliance.log',{book:'stock'}).rows.some((x:any)=>x.kind==='farmed'))
})
test('资源分配：盟主授权官员，成员不可自取，装不下走邮件，流水俱在',t=>{
 const {a,b,c,ids,change,db}=rivals(t)
 change(w=>{w.alliances[ids[0]].stores={food:9e5,wood:5000,stone:0,iron:0}})
 const give={playerId:b.id,goods:{food:800000,wood:1000}}
 assert.throws(()=>b.call('alliance.grant',give),/权限/)
 assert.throws(()=>a.call('alliance.entrust',{playerId:b.id,on:true}),/官员/)
 a.call('alliance.setRole',{playerId:b.id,role:'officer'});assert.throws(()=>b.call('alliance.grant',give),/权限/)
 a.call('alliance.entrust',{playerId:b.id,on:true});assert.ok(b.call('alliance.info').can.includes('grant'))
 assert.throws(()=>b.call('alliance.entrust',{playerId:b.id,on:true}));assert.throws(()=>b.call('alliance.grant',{...give,playerId:c.id}),/本盟成员/)
 for(const bad of [{food:-5},{food:1.5},{gem:5},{},{stone:1}])assert.throws(()=>b.call('alliance.grant',{playerId:b.id,goods:bad}))
 const p=b.state();p.resources.food=0;db.put('player:'+b.id,p)
 b.call('alliance.grant',give);const s=b.state(),mail=s.mail.find(m=>m.title==='同盟资源分配')!
 assert.ok(Math.abs(s.resources.food+(mail.rewards.food??0)-800000)<200);assert.equal(a.realm().alliances[ids[0]].stores.food,100000)
 const row=a.call('alliance.log',{book:'grant'}).rows[0]
 assert.deepEqual([row.by,row.to,row.goods],[b.id,b.id,{food:800000,wood:1000}]);assert.ok(row.at&&row.who&&row.whom)
 assert.equal(a.call('alliance.log',{book:'stock'}).rows.find((x:any)=>x.kind==='grant').goods.food,-800000)
 a.call('alliance.setRole',{playerId:b.id,role:'member'});a.call('alliance.setRole',{playerId:b.id,role:'officer'})
 assert.throws(()=>b.call('alliance.grant',give),/权限/)
})
test('科技：已解锁者皆可捐，捐献记在该科技名下，料齐自动开工；荐举只作指引',t=>{
 const {a,b,ids,advance}=rivals(t)
 assert.throws(()=>b.call('alliance.advise',{techId:'force',on:true}),/盟主/)
 assert.deepEqual(a.call('alliance.advise',{techId:'force',on:true}).alliance.advice,['force'])
 const got=b.call('alliance.study',{techId:'guard',kind:'stone'});assert.equal(got.points,10)
 assert.deepEqual(got.alliance.study.guard,{stone:2000});assert.deepEqual(got.alliance.research,{})
 b.call('alliance.study',{techId:'guard',kind:'stone'});assert.throws(()=>b.call('alliance.study',{techId:'guard',kind:'stone'}),/募足/)
 b.call('alliance.study',{techId:'guard',kind:'coin'});const x=b.call('alliance.study',{techId:'guard',kind:'coin'}).alliance
 assert.ok(x.research.guard.end);assert.equal(x.study.guard,undefined)
 b.call('alliance.study',{techId:'force',kind:'iron'})
 advance(1800*1000);const y=a.realm().alliances[ids[0]];assert.equal(y.techs.guard,1);assert.equal(y.techs.force,0);assert.deepEqual(y.study.force,{iron:2000})
 assert.equal(a.call('alliance.log',{book:'study'}).rows.length,5)
 assert.equal(a.call('alliance.log',{book:'event'}).rows[0].kind,'studied')
})
test('一城一项工程，各城并行；任务可查，奖励待定不可领，填数后各领一次',t=>{
 const {a,b,ids,change,advance}=rivals(t)
 change(w=>{own(w,ids[0],mil.id,eco.id);w.alliances[ids[0]].stores={food:9e5,wood:9e5,stone:9e5,iron:9e5}})
 for(const id of [mil.id,eco.id]){a.call('town.plan',{cityId:id,target:'level'});a.call('town.fund',{cityId:id})}
 assert.throws(()=>a.call('town.plan',{cityId:mil.id,target:'parade'}),/已有工程/)
 assert.ok(a.realm().cities[eco.id].project!.end&&a.realm().cities[mil.id].project!.end);advance(DAY)
 const list=()=>b.call('alliance.tasks')
 assert.equal(list().shared.season.find((x:any)=>x.id==='build').value,2)
 for(let i=0;i<3;i++)b.call('alliance.donate')
 assert.equal(list().personal.daily[0].value,3);assert.throws(()=>b.call('alliance.claim',{period:'daily',id:'donate'}),/奖励待定/)
 tune(t,A.tasks.personal.daily[0],{rewards:{tokens:1}});b.call('alliance.claim',{period:'daily',id:'donate'})
 assert.throws(()=>b.call('alliance.claim',{period:'daily',id:'donate'}),/已领取/);advance(DAY);assert.equal(list().personal.daily[0].claimed,false)
 tune(t,A.tasks.shared.season.find(x=>x.id==='build')!,{target:2,rewards:{tokens:1}});b.call('alliance.claim',{period:'season',id:'build'})
 assert.throws(()=>b.call('alliance.claim',{period:'season',id:'build'}),/已领取/);a.call('alliance.claim',{period:'season',id:'build'})
})
test('换季只清赛季数据：流水、荣誉、战功、科技与农粮仓库都在；流水翻页不丢',t=>{
 const {a,b,ids,change,advance}=rivals(t);tune(t,A.season,{days:30})
 for(let day=0;day<14;day++){for(let i=0;i<10;i++)b.call('alliance.donate');advance(DAY)}
 change(w=>{const x=w.alliances[ids[0]];own(w,ids[0],mil.id);x.ledger[b.id].feats={kill:9};x.ledger[b.id].now={kill:9,valor:4};x.deeds={capture:3};x.study={guard:{stone:5}};x.techs.guard=2;x.stores.iron=77})
 advance(16*DAY);const w=a.realm(),x=w.alliances[ids[0]]
 assert.equal(w.league.n,2);assert.deepEqual([x.deeds,x.ledger[b.id].now],[{},undefined])
 assert.deepEqual([x.ledger[b.id].feats,x.study.guard,x.techs.guard,x.ledger[b.id].total],[{kill:9},{stone:5},2,1400]);assert.ok(x.stores.iron>=77)
 assert.equal(x.honors[0].place,1);const info=b.call('league.info');assert.deepEqual([info.honors[0].n,info.mine[0].valor],[1,4])
 const past=a.call('league.past',{n:1}).season;assert.equal(past.deeds.capture,3);assert.equal(past.people.find((m:any)=>m.id===b.id).feats.kill,9)
 const top=a.call('alliance.log',{book:'stock'});assert.ok(top.pages>1);let n=0
 for(let i=0;i<top.pages;i++)n+=a.call('alliance.log',{book:'stock',page:i}).rows.filter((r:any)=>r.kind==='donate').length
 assert.equal(n,140);assert.throws(()=>a.call('alliance.log',{book:'stock',page:top.pages}))
})
test('V1 旧档：占领分并入持续，未领分红与待结产出归仓，无终点的赛季照常进行',t=>{
 const {a,ids}=rivals(t),w=a.realm(),x=w.alliances[ids[0]] as any
 for(const k of ['study','advice','stewards','honors','deeds'])delete x[k]
 Object.assign(x,{score:{occupy:50,war:120},points:170,dues:{[a.id]:{food:10.5}},crop:{food:7.9},spare:.4,stores:{food:1,wood:0,stone:0,iron:0}})
 for(const c of values(w.cities) as any[]){delete c.idle;delete c.held;delete c.taken;delete c.turned}
 delete (w as any).upkeepAt;delete (w.league as any).span;w.league.end=w.start+30*DAY
 refitRealm(w,w.start+DAY)
 assert.deepEqual(x.score,{war:120,hold:50});assert.equal(x.stores.food,19);assert.ok(Math.abs(x.crop.food-.4)<1e-6&&x.crop.coin===.4);assert.equal(w.logs![ids[0]].stock[0].goods!.food,18);assert.equal(x.dues,undefined)
 assert.equal(w.league.end,w.start+30*DAY);assert.equal(w.cities[mil.id].idle,false);assert.equal(w.upkeepAt,0)
})
test('审查所得：兵力上限不卡结算；援助不刷贡献、物资不丢；军令不重复领赏',t=>{
 const env=rivals(t),{a,b,ids,advance,change,db}=env
 b.call('troop.muster',{teamIds:['1']});tune(t,A.rally,{troops:3500})
 const r=a.call('rally.create',{...at(mil),teamId:'1'}).rally;assert.equal(a.realm().rallies[r.id].marchIds.length,1);a.call('rally.disband',{rallyId:r.id})
 b.call('troop.muster',{teamIds:[]})
 const rich=()=>{for(const s of [a,b]){const p=s.state();p.resources.wood=20000;db.put('player:'+s.id,p)}}
 rich();const send=(x:typeof a,y:typeof a,more={})=>{const m=x.call('march.start',{teamId:'1',action:'aid',...y.state().home!,goods:{wood:5000},...more}).march;advance(2*(m.end-m.start)+1000);return m}
 for(let i=0;i<2;i++){send(a,b);send(b,a)}
 const led=a.realm().alliances[ids[0]].ledger;assert.equal(led[a.id]?.total??0,0);assert.equal(led[b.id]?.total??0,0) // 援助贡献改在日界按净送出结算（V1.2 复审补定）
 rich();const spot=b.state().home!,m=a.call('march.start',{teamId:'1',action:'aid',...spot,goods:{wood:5000},stay:true}).march,left=a.state().resources.wood
 change(w=>{values(w.marches)[0].mateId='gone'});advance(2*(m.end-m.start)+1000)
 assert.equal(values(a.realm().marches).length,0);assert.ok(a.state().resources.wood>=left+5000)
 // 援助来回耗时随出生点而变。日界后再测同日重复领赏。
 advance(DAY-(env.now()+8*HOUR)%DAY)
 const near=env.free(a.state().home!,2,4),before=a.realm().alliances[ids[0]].ledger[a.id].total
 for(let i=0;i<3;i++)a.call('order.issue',{type:cfg.war.orders.find(o=>o.actions.includes('scout'))!.id,...near})
 for(let i=0;i<2;i++){const s=a.call('march.start',{teamId:'1',action:'scout',...near}).march;advance(s.end-s.start);advance(HOUR)}
 assert.equal(a.realm().alliances[ids[0]].ledger[a.id].total-before,A.contribution.mission)
})
test('审查所得：待发与集结队伍一并撤回；口粮不重复扣；动用仓库前先入账',t=>{
 const env=rivals(t),{a,b,ids,advance,change,now}=env;upkeep(t)
 change(w=>{own(w,ids[0],mil.id,eco.id);w.phase=2;w.alliances[ids[0]].pointsAt=now();w.alliances[ids[0]].funds=0})
 advance(HOUR/2);a.call('alliance.grant',{playerId:b.id,goods:{coin:1}})
 const g=[a,b].map(s=>s.call('march.start',{...at(mil),teamId:'1',action:'garrison'}).march);advance(Math.max(...g.map(m=>m.end))-now())
 const foe=env.c.state().home!;change(w=>{for(const id of Object.keys(w.roster)){w.roster[id].shield=0}})
 for(const s of [a,b,env.c]){const p=s.state();p.protectedUntil=0;env.db.put('player:'+s.id,p)}
 const r=a.call('rally.create',{...foe,teamId:'1',wait:cfg.map.rallyWaits.at(-1)}).rally;b.call('rally.join',{rallyId:r.id,teamId:'1'})
 change(w=>{w.alliances[ids[0]].stores.food=0;w.upkeepAt=now()+1000;w.cities[eco.id].allianceId=null;w.alliances[ids[0]].cities=[mil.id]})
 advance(1000);const w=a.realm();assert.equal(w.cities[mil.id].idle,true);assert.deepEqual(w.rallies,{})
 for(const m of values(w.marches)){assert.equal(m.status,'returning');assert.deepEqual(m.to,m.playerId===a.id?a.state().home:b.state().home)}
})
test('审查所得：换季扣口粮只一次，城中待发者撤回；驻军容量填数即生效',t=>{
 const env=rivals(t),{a,b,ids,advance,change,now}=env
 change(w=>{own(w,ids[0],gate.id);w.alliances[ids[0]].stores.food=10000})
 const g=a.call('march.start',{...at(gate),teamId:'1',action:'garrison'}).march;advance(g.end-now())
 tune(t,A.garrison,{capacity:1});assert.throws(()=>b.call('march.start',{...at(gate),teamId:'1',action:'garrison'}),/已满/)
 tune(t,A.garrison,{foodPerThousandDay:100,capacity:null})
 const end=now()+DAY;change(w=>{w.phase=cfg.season.phases.length-1;w.start=end-30*DAY;w.league.day=30})
 advance(1);const men=a.state().teams['1'].troops.reduce((x,y)=>x+y,0)
 const spot=env.free(a.state().home!,2,4)
 advance(end-now()-HOUR);a.call('march.start',{teamId:'1',action:'scout',...spot,arrive:now()+8*HOUR})
 change(w=>{const m=values(w.marches)[0];assert.ok(m.hush)});advance(HOUR)
 const x=a.realm();assert.equal(x.league.n,2);const m=values(x.marches)[0];assert.ok(!m||m.status==='returning')
 assert.ok(x.alliances[ids[0]].stores.food>=10000-Math.ceil(men/10));assert.equal(a.realm().upkeepAt,0)
})
test('开服时维护规则有增撤，立即起算或放开',t=>{
 const env=rivals(t),{ids,change,now,advance,a}=env
 change(w=>{own(w,ids[0],mil.id);w.upkeepAt=0;assert.equal(syncUpkeep(w,now()),false)})
 const U={...A.upkeep};upkeep(t);const set={...A.upkeep}
 change(w=>{assert.ok(syncUpkeep(w,now()));assert.ok(w.upkeepAt>now());assert.equal(syncUpkeep(w,now()),false);w.cities[mil.id].idle=true})
 Object.assign(A.upkeep,U);change(w=>{assert.ok(syncUpkeep(w,now()))});advance(1)
 assert.equal(a.realm().cities[mil.id].idle,false);assert.equal(a.realm().upkeepAt,0);Object.assign(A.upkeep,set)
})

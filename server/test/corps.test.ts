import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg,byId,sum,values,type Amounts} from '../src/core/config.ts'
import {army,battle} from '../src/battle/battle.ts'
import {affinity,count,draft,dueRank,foeRank,lose,loadOf,spec,spare} from '../src/city/corps.ts'
import {garrisonSize,training} from '../src/city/economy.ts'
import {newHero,refit,newRealm,newPlayer,type Player} from '../src/core/model.ts'
import {rivals,setup,strong,team} from './support.ts'
import {advise,armyPower,heroPower,teamPower} from '../src/heroes/power.ts'
import {key,neighbors,index} from '../src/core/hex.ts'

const HOUR=3_600_000,CAMPS=['barracks','stable','range','workshop']
function ready(t:Parameters<typeof setup>[0]){
 const env=setup(t,true),a=env.join('corps');a.high();strong(env,a)
 const edit=(f:(p:Player)=>void)=>{const p=a.state();f(p);env.db.put('player:'+a.id,p)}
 edit(p=>{p.techs=cfg.techs.filter(x=>x.branch!=='drill').map(x=>x.id);p.teams={};for(const k in p.troops)p.troops[k]=3000})
 return {...env,a,edit}
}
test('兵种表：四营九种各十级，逐级见长；兵营按级开放，所需科技届时可研',()=>{
 assert.deepEqual(cfg.camps.map(c=>c.id),CAMPS)
 assert.deepEqual(cfg.camps.flatMap(c=>c.troops).sort(),cfg.troops.map(t=>t.id).sort());assert.equal(cfg.troops.length,9)
 for(const t of cfg.troops){
  assert.equal(t.tiers.length,10)
  t.tiers.forEach((x,i)=>{const last=t.tiers[i-1];assert.equal(x.tier,i+1);if(last)for(const k of ['atk','def','hp','load','seconds'] as const)assert.ok(x[k]>last[k],t.id+k+i)})
  assert.ok(t.name&&t.skill.name&&t.skill.text)
 }
 for(const c of cfg.camps){
  assert.equal(c.gates.length,10)
  c.gates.forEach((g,i)=>{assert.ok(!i||g.level>c.gates[i-1].level);if(g.tech)assert.ok(byId(cfg.techs,g.tech).level<=g.level,c.id+g.tier)})
 }
 assert.ok(byId(cfg.buildings,'workshop').unlock>byId(cfg.buildings,'stable').unlock)
})
test('四营各有一条队列，互不相扰；同营训练与晋升共用',t=>{
 const {a,advance}=ready(t)
 for(const unit of ['shield1','horse1','bow1','cart1'])a.call('troop.train',{unit,count:200})
 assert.deepEqual(a.state().queues.map(j=>j.camp),CAMPS)
 assert.throws(()=>a.call('troop.train',{unit:'spear1',count:10}),/队列正在使用/)
 assert.throws(()=>a.call('troop.promote',{from:'shield1',unit:'shield2',count:10}),/队列正在使用/)
 const was=a.state().troops;advance(20*HOUR);const now=a.state()
 for(const id of ['shield1','horse1','bow1','cart1'])assert.equal((now.troops[id]??0)-(was[id]??0),200)
})
test('训练校验：兵种等级、科技、单次上限、兵员上限；取消退料',t=>{
 const {a,edit}=ready(t),train=(unit:string,count=10)=>a.call('troop.train',{unit,count})
 edit(p=>{p.buildings.barracks=6})
 assert.throws(()=>train('shield4'),/步兵营须达到7级/);assert.throws(()=>train('shield11'));assert.throws(()=>train('nobody1'));assert.throws(()=>train('shield'))
 edit(p=>{p.buildings.barracks=15;p.techs=p.techs.filter(x=>x!=='tech9')});assert.throws(()=>train('shield5'),/太史院研究/);assert.doesNotThrow(()=>train('shield3'))
 edit(p=>{p.techs.push('tech9');p.queues=[]})
 const batch=a.state().city!.camps.barracks.batch
 assert.throws(()=>train('shield5',batch+1),/单次最多/)
 const before=a.state();train('shield5',100);const now=a.state()
 for(const [k,n] of Object.entries(spec('shield5').cost))assert.equal(before.resources[k]-now.resources[k],n*100)
 const back=a.call('city.cancel',{queueId:now.queues[0].id}).player as Player
 assert.equal(back.queues.length,0);assert.ok(Object.entries(spec('shield5').cost).every(([k])=>back.resources[k]>now.resources[k]))
 edit(p=>{p.troops.shield1=1e6});assert.throws(()=>train('shield1'),/兵员已达上限/)
})
test('委任、征兵处与科技加速加量；启动时锁定，换将不改在练之兵',t=>{
 const {a,edit}=ready(t),camp=()=>a.state().city!.camps.stable,h='h1'
 edit(p=>{p.heroes[h]={...newHero(),level:60,stars:3};for(const x of values(p.teams))if(x.heroIds.includes(h))p.teams={}})
 const bare=camp();a.call('city.station',{building:'stable',heroId:h});const led=camp()
 assert.ok(led.haste>bare.haste&&led.batch>bare.batch)
 edit(p=>{p.techs=cfg.techs.map(x=>x.id)});const learned=camp();assert.ok(learned.haste>led.haste&&learned.batch>led.batch&&learned.thrift>0&&learned.elite>0)
 a.call('troop.train',{unit:'horse1',count:300});const end=a.state().queues[0].end
 a.call('city.station',{building:'stable',heroId:null});assert.equal(a.state().queues[0].end,end)
 edit(p=>{p.buildings.levy=16});assert.ok(camp().batch>learned.batch*.8)
 const p=a.state();p.buildings.levy=1;const low=training(p,a.realm(),'stable');p.buildings.levy=20;const high=training(p,a.realm(),'stable');assert.ok(high.batch>low.batch&&high.haste>low.haste)
 assert.throws(()=>a.call('city.station',{building:'stable',heroId:a.state().teams['1']?.heroIds[0]??'none'}))
})
test('晋升：同兵种低升高，期间不在册；只补差价，取消还兵',t=>{
 const {a,edit,advance}=ready(t),up=(from:string,unit:string,count=500)=>a.call('troop.promote',{from,unit,count})
 edit(p=>{p.teams={};p.troops={shield1:3000}})
 assert.throws(()=>up('shield1','spear3'),/同兵种/);assert.throws(()=>up('shield3','shield1'),/同兵种/);assert.throws(()=>up('shield1','shield10'),/19级/);assert.throws(()=>up('shield2','shield3'),/可用兵力不足/)
 const was=a.state();up('shield1','shield3');const s=a.state()
 assert.equal(s.troops.shield1,2500);assert.equal(garrisonSize(s),garrisonSize(was))
 const gap=spec('shield3').cost,old=spec('shield1').cost as Amounts
 for(const [k,n] of Object.entries(gap))assert.equal(was.resources[k]-s.resources[k],Math.ceil((n-(old[k]??0))*500))
 a.call('city.cancel',{queueId:s.queues[0].id});assert.equal(a.state().troops.shield1,3000)
 up('shield1','shield3');advance(48*HOUR);const now=a.state();assert.equal(now.troops.shield3,500);assert.equal(now.troops.shield1,2500);assert.equal(now.stats.corps,1)
 // 编在队中的兵也可晋升：队伍随即减员，不致册外有兵
 a.call('team.save',{...team,troops:undefined,arms:['shield','shield','shield']});up('shield1','shield2',2000);const x=a.state()
 assert.ok(values(spare(x,values(x.teams))).every(n=>n>=0))
})
test('编队：武将可带任意兵种，战车至多一种，先带高级，总数封顶',t=>{
 const {a,edit}=ready(t),save=(arms?:string[],troops?:number[])=>a.call('team.save',{...team,troops,...(arms?{arms}:{})}).player.teams['1']
 edit(p=>{p.teams={};p.troops={shield1:3000,shield5:400,bow3:900,cart1:5000,ram1:5000,horse2:5000}})
 assert.throws(()=>save(['cart','ram','bow']),/一种战车/);assert.throws(()=>save(['cart','cart','bow']),/一种战车/);assert.throws(()=>save(['x','ram','bow']));assert.throws(()=>save(['shield','bow']))
 const cap=byId(cfg.buildings,'keep').levels[14].effect.unitCap!,x=save(['shield','bow','cart'])
 assert.deepEqual(x.mix[0],{5:400,1:cap-400});assert.deepEqual(x.troops,[cap,900,cap]);assert.deepEqual(x.arms,['shield','bow','cart'])
 assert.deepEqual(save().arms,['shield','bow','cart'])
 assert.throws(()=>save(['spear','bow','cart']),/可用兵力不足/)
 // 同种兵两支平分
 assert.deepEqual(draft({bow3:100,bow1:1000},['bow','bow','horse'],[300,300,300]),[{3:50,1:250},{3:50,1:250},{}])
 const r=a.call('campaign.fight',{teamId:'1',stageId:'stage1'}).report
 assert.deepEqual(r.sides[0].map((u:{troop:string})=>u.troop),['shield','bow','cart']);assert.match(a.state().reports[0].arms![0],/^shield\d+,bow3,cart1$/)
})
test('擅长：关羽带骑兵加攻加血，带别的兵没有；品质越高越多',()=>{
 const g=cfg.heroes.find(h=>h.name==='关羽')!.id
 assert.ok(affinity(g,'horse')>0&&affinity(g,'horsebow')>0);assert.equal(affinity(g,'bow'),0);assert.ok(affinity(g,'horse',5)>affinity(g,'horse'))
 const one=(arm:string)=>army({heroIds:[g],arms:[arm],formation:'',troops:[900],rank:5})[0],plain=spec('horse5').hp/spec('spear1').hp
 assert.ok(one('horse').hp>plain*1.05);assert.ok(Math.abs(one('bow').hp-spec('bow5').hp/spec('spear1').hp)<.01)
 assert.ok(affinity(cfg.heroes.find(h=>h.name==='诸葛亮')!.id,'ram')>0)
})
test('战损：先失低级，伤兵按级入营，营满则亡；治好各归其级',t=>{
 assert.deepEqual(lose({1:100,5:300},200),{1:50,5:150});for(const n of [0,1,7,399,400,900])assert.equal(sum(values(lose({1:100,3:1,5:299},n))),Math.min(n,400))
 const {a,edit,advance}=ready(t)
 edit(p=>{p.teams={};p.wounded={shield3:200,bow1:100};p.troops={}})
 a.call('troop.heal',{units:{shield3:150}});assert.deepEqual(a.state().wounded,{shield3:50,bow1:100})
 assert.throws(()=>a.call('troop.heal'),/队列正在使用/);advance(HOUR);assert.equal(a.state().troops.shield3,150)
 assert.throws(()=>a.call('troop.heal',{units:{bow1:101}}));a.call('troop.heal');advance(HOUR);assert.equal(a.state().troops.bow1,100);assert.deepEqual(a.state().wounded,{})
 edit(p=>{p.troops={shield1:90,spear1:90,bow1:90,horse1:90};p.wounded={shield1:1e6};for(const h of values(p.heroes)){h.level=1;h.stars=0}p.equipment=[]});a.call('team.save',{...team,troops:undefined})
 const was=a.state(),r=a.call('campaign.fight',{teamId:'1',stageId:'stage1'}).report,lost=sum(r.losses.slice(0,3).map((l:{lost:number})=>l.lost)),now=a.state()
 assert.ok(lost>0&&r.losses.slice(0,3).every((l:{wounded:number,dead:number,lost:number})=>l.wounded===0&&l.dead===l.lost))
 assert.equal(sum(values(was.troops))-sum(values(now.troops)),lost);assert.deepEqual(now.wounded,{shield1:1e6})
 assert.ok(values(spare(now,values(now.teams))).every(n=>n>=0))
})
test('行军随最慢的一支；运粮车载得多',t=>{
 const {a,edit}=ready(t);edit(p=>{p.teams={};for(const x of cfg.troops)p.troops[x.id+'1']=5000})
 const home=a.state().home!,go=(arms:string[])=>{a.call('team.save',{...team,arms,troops:[500,500,500]});return a.call('march.plan',{q:home.q+(index({q:home.q+6,r:home.r})<0?-6:6),r:home.r,teamId:'1'}).seconds as number}
 const riders=go(['horse','horse','horse']),foot=go(['horse','horse','spear']),load=loadOf(a.state().teams['1']),carts=go(['horse','horse','cart'])
 assert.ok(riders<foot&&foot<carts);assert.ok(loadOf(a.state().teams['1'])>load*1.5)
})
test('同盟可助训练与晋升',t=>{
 const {a,b}=rivals(t);a.call('troop.promote',{from:'horse1',unit:'horse3',count:900});a.call('alliance.ask',{queueId:a.state().queues[0].id})
 const q=b.call('alliance.info').requests.find((x:{playerId:string})=>x.playerId===a.id)
 assert.deepEqual([q.kind,q.target],['corps','horse3'])
 const end=a.state().queues[0].end;b.call('alliance.help',{playerId:a.id,queueId:q.queueId});assert.ok(a.state().queues[0].end<end)
 assert.equal(b.call('alliance.info').requests[0].end,a.state().queues[0].end)
 a.call('city.cancel',{queueId:q.queueId})
 assert.equal(b.call('alliance.info').requests.length,0)
})
test('高级兵能以少胜多，仍怕数量悬殊；各兵种同级相当',()=>{
 const ids=['h10','h21','h11'],side=(rank:number,n=1500,arms?:string[])=>army({heroIds:ids,formation:'square',troops:[n,n,n],level:30,rank,...(arms?{arms}:{})})
 const rate=(f:()=>ReturnType<typeof side>,g:()=>ReturnType<typeof side>)=>{let w=0;for(let i=0;i<200;i++)w+=+(battle(i%2?[g(),f()]:[f(),g()],i*7919).result===(i%2?'loss':'win'));return w/200}
 assert.ok(rate(()=>side(5),()=>side(4))>.55);assert.ok(rate(()=>side(10),()=>side(1,2100))>.6);assert.ok(rate(()=>side(10),()=>side(1,4500))<.2)
})
test('守军配级：低地与前两章仍是一级，渐次而升，不高过届时城主所能训练',()=>{
 for(const g of cfg.map.guards.slice(0,4))for(const f of g.foes)assert.equal(f.rank,1)
 for(const s of cfg.campaign.slice(0,16))assert.equal(s.enemy.rank,1)
 for(const list of [cfg.campaign.map(s=>s.enemy.rank),cfg.tower.floors.map(f=>f.enemy.rank),cfg.map.guards.map(g=>g.enemy.rank)])assert.ok(list.every((r,i)=>!i||r>=list[i-1]))
 for(const s of cfg.campaign)assert.ok(s.enemy.rank<=dueRank(Math.min(20,s.unlock+1)),s.id)
 assert.ok(foeRank(380)===1&&foeRank(1980)>=8)
})
test('旧档：整系品阶折成带级士卒，队伍沿用，在办的进阶退料；新号从一级起',()=>{
 const w=newRealm(0,1),p=newPlayer(w,0) as any
 assert.deepEqual(p.troops,{shield1:1250,spear1:1250,bow1:1250,horse1:1250})
 Object.assign(p,{troops:{shield:1000,spear:800,bow:600,horse:0},wounded:{shield:50,spear:0,bow:0,horse:0},corps:{shield:{rank:5,branch:'a'},spear:{rank:1},bow:{rank:8,branch:'a',both:true},horse:{rank:1}}})
 for(const id of ['stable','range','workshop','levy'])delete p.buildings[id]
 Object.assign(p.buildings,{keep:20,barracks:20});p.techs=cfg.techs.map(x=>x.id)
 p.teams={1:{teamId:'1',heroIds:['h10','h21','h11'],troops:[300,200,100],formation:'wedge',branches:['a',null,null]}}
 const iron=p.resources.iron,steel=p.items.steel??0
 p.queues=[{id:'x',kind:'corps',target:'horse',count:2,cost:{iron:500,steel:3},start:0,end:9e15,helpers:[]},{id:'y',kind:'train',target:'bow',count:70,cost:{},start:0,end:9e15,helpers:[]},{id:'z',kind:'heal',target:'shield',count:9,cost:{},start:0,end:9e15,helpers:[]}]
 const q=refit(p,w) as Player&{corps?:unknown}
 assert.equal(q.corps,undefined);assert.deepEqual(q.troops,{shield6:1000,spear1:800,crossbow10:600});assert.deepEqual(q.wounded,{shield6:50})
 assert.deepEqual([q.buildings.stable,q.buildings.range,q.buildings.workshop,q.buildings.levy],[20,20,20,20])
 assert.equal(q.resources.iron,iron+500);assert.equal(q.items.steel,steel+3);assert.deepEqual(q.queues.map(j=>[j.kind,j.target,j.camp]),[['train','crossbow10','range'],['heal','heal',undefined]]);assert.deepEqual(q.queues[1].units,{shield6:9})
 assert.deepEqual(q.teams['1'].troops,[300,200,100]);assert.equal(q.teams['1'].arms.length,3);assert.ok(!('branches' in q.teams['1']))
 const again=structuredClone(q);assert.deepEqual(refit(again,w),q)
})
test('旁人所见：行军与交锋只多出最高兵级，守方是守军或玩家都有',t=>{
 const e=rivals(t),{a,c}=e,set=(p:typeof a,tier:number)=>{const s=p.state();s.teams={};s.troops={};for(const x of ['shield','spear','bow','horse'])s.troops[x+tier]=9000;e.db.put('player:'+p.id,s);p.call('team.save',{...team,troops:[1150,1150,1150]})}
 set(a,8);set(c,6)
 const sent:{push:string,data:any,to:string[]}[]=[];e.game.send=x=>{sent.push({...x,data:structuredClone(x.data)} as typeof sent[number])}
 const home=a.state().home!,land=e.free(home,1,1);c.call('map.view',{...land,radius:5})
 e.change(w=>{w.camps[key(land)]={kind:'bandit',level:1,mob:true}})
 const m=a.call('march.start',{teamId:'1',action:'raid',...land}).march
 assert.equal(m.rank,8)
 const seen=c.call('map.view',{...land,radius:3}).marches.find((x:{id:string})=>x.id===m.id)
 assert.deepEqual(Object.keys(seen).sort(),['id','playerId','teamId','action','from','to','start','end','status','path','size','troops','rank'].sort())
 e.advance(m.end-e.now())
 const x=sent.find(y=>y.push==='clash')!;assert.ok(x.to.includes(c.id));assert.equal(x.data.foeRank,1)
 e.change(w=>{w.phase=1;w.start=e.now()-8*24*HOUR});for(const p of [a,c]){const s=p.state();s.protectedUntil=0;s.calm=0;e.db.put('player:'+p.id,s)}
 e.advance(HOUR);sent.length=0
 const s=a.call('march.start',{teamId:'1',action:'siege',...c.state().home!}).march;e.advance(s.end-e.now())
 assert.equal(sent.find(z=>z.push==='clash'&&z.data.kind==='home')!.data.foeRank,6)
 void neighbors
})
test('战力：兵级计入队伍与总数，单将不计；建言会劝晋升，所涨属实',t=>{
 const {a,edit}=ready(t);edit(p=>{p.teams={};p.troops={shield1:9000,spear1:9000,bow1:9000,horse1:9000}});a.call('team.save',{...team,troops:[900,900,900]})
 const was=a.state(),w=a.realm()
 edit(p=>{p.teams={};p.troops={shield6:9000,spear6:9000,bow6:9000,horse6:9000}});a.call('team.save',{...team,troops:[900,900,900]})
 const now=a.state(),id=team.heroIds[0];assert.ok(teamPower(now,w,now.teams['1'])>teamPower(was,w,was.teams['1'])&&now.power!.total>was.power!.total);assert.equal(heroPower(now,w,id),heroPower(was,w,id))
 assert.ok(armyPower({heroIds:['h10'],formation:'',troops:[900],rank:8})>armyPower({heroIds:['h10'],formation:'',troops:[900]}))
 edit(p=>{p.teams={};p.troops={shield1:4000}})
 const s=a.state(),tip=advise({...s,techs:cfg.techs.map(t=>t.id)},w).find(x=>x.kind==='corps');assert.ok(tip?.ok);assert.equal(tip!.id,'shield1')
 assert.equal(count(s.troops,'shield'),4000)
})

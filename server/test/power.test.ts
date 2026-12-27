import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg,DAY,values} from '../src/core/config.ts'
import {advise,appraise,armyPower,heroPower,marked,odds,playerPower,teamPower} from '../src/heroes/power.ts'
import {newHero,newPlayer,newRealm,type Player} from '../src/core/model.ts'
import {digest,grown,survey} from '../scripts/power.ts'
import {rivals,setup,strong} from './support.ts'

test('战力高者胜率高，且比值与胜率的对应属实',()=>{
 for(const kind of ['pvp','pve'] as const){
  const d=digest(survey(8000,kind))
  assert.ok(d.high>.83,`${kind} 高者胜率 ${d.high}`);assert.ok(d.auc>.91,`${kind} 判别力 ${d.auc}`)
  for(const b of d.bins)if(b.n>250)assert.ok(Math.abs(b.rate-b.want)<.16,`${kind} ${b.from}–${b.to} 实测 ${b.rate} 预计 ${b.want}`)
 }
 for(const v of cfg.power.verdicts)assert.ok((cfg.lang.en as Record<string,string>)[v.name],v.name+'缺译')
 assert.equal(odds(1),.5);assert.ok(Math.abs(odds(1.2)-.84)<.03)
})
test('每一样养成都使单将战力上升，战法与装备也算在内',()=>{
 const w=newRealm(0,1);w.season=5
 const p=newPlayer(w,0),id='h10',at=()=>heroPower(p,w,id);let last=at()
 const up=(what:string,f:()=>void)=>{f();const n=at();assert.ok(n>last,what+` ${last}→${n}`);last=n}
 up('等级',()=>p.heroes[id].level=20);up('星级',()=>p.heroes[id].stars=2);up('修为',()=>p.heroes[id].cultivation=20)
 up('战法等级',()=>p.tactics[cfg.heroes.find(h=>h.id===id)!.tacticId]=5);up('新战法',()=>p.heroes[id].skills=[cfg.tactics.find(t=>!t.exclusive)!.id])
 up('装备',()=>{p.equipment=[{id:'g',recipeId:'gear1',level:0,affixes:[]}];p.heroes[id].equipment[0]='g'});up('强化',()=>p.equipment[0].level=5)
 up('天赋',()=>p.heroes[id].talents={valor:1,bastion:1})
 for(const t of cfg.tactics)assert.ok(cfg.power.tactics[t.id]>0,t.name+'未拟合，请运行 scripts/power.ts fit')
})
test('相同养成的裸装武将分品战力不倒挂',()=>{
 const w=newRealm(0,1),p=newPlayer(w,0),tiers=['良','优','绝','天','神']
 w.season=10;p.buildings.keep=12
 p.heroes=Object.fromEntries(cfg.heroes.map(h=>[h.id,newHero()]))
 for(const [level,stars,cultivation,tacticLevel] of [[1,0,0,1],[30,2,0,1],[60,5,0,1],[60,5,100,10]]){
  for(const h of cfg.heroes){
   Object.assign(p.heroes[h.id],{level,stars,cultivation})
   p.tactics[h.tacticId]=tacticLevel
  }
  const groups=tiers.map(q=>cfg.heroes.filter(h=>h.quality===q).map(h=>heroPower(p,w,h.id)).sort((a,b)=>a-b))
  const med=(a:number[])=>(a[Math.floor((a.length-1)/2)]+a[Math.floor(a.length/2)])/2
  groups.forEach((g,i)=>{
   const label=`${level}级/${stars}星/${cultivation}修为/${tacticLevel}战法 ${tiers[i]}`,ratio=g.at(-1)!/g[0]
   assert.ok(ratio<=1.105,`${label} 品内差 ${ratio}`)
   if(!i)return
   assert.ok(g[0]>groups[i-1].at(-1)!,`${label} 品质倒挂`)
   const gap=med(g)/med(groups[i-1])
   assert.ok(gap>=1.08&&gap<=1.12,`${label} 中位战力比 ${gap}`)
  })
 }
})
test('越往后的守军战力越高，关卡、土地、百战台同一把尺',()=>{
 const rising=(list:number[],what:string)=>list.forEach((n,i)=>assert.ok(!i||n>list[i-1],what+(i+1)))
 rising(cfg.map.guards.map(g=>Math.min(...g.foes.map(x=>armyPower(x)))),'土地')
 const avg=(l:number[])=>l.reduce((a,b)=>a+b,0)/l.length
 rising(Array.from({length:12},(_,i)=>avg(cfg.campaign.slice(i*8,i*8+8).map(x=>armyPower(x.enemy)))),'章')
 assert.ok(marked().campaign.every(x=>x.enemy.power===armyPower(x.enemy)))
 const m=marked();assert.ok(m.map.guards[7].foes[5].power>0&&m.map.cities.every(c=>c.waves.every(x=>x.power>0))&&m.tower.floors[99].enemy.power>m.tower.floors[0].enemy.power)
})
test('推送带总战力、构成与各队战力；损兵则降，养成则升',t=>{
 const e=setup(t,true),a=e.join('p');a.high()
 const p=a.state(),{total,parts}=p.power!
 assert.equal(total,values(parts).reduce((x,y)=>x+y,0));assert.deepEqual(Object.keys(parts),['heroes','troops','buildings','techs','gear'])
 assert.equal(p.teams['1'].power,teamPower(p,a.realm(),p.teams['1']))
 assert.ok(p.teams['1'].ready!>=p.teams['1'].power!&&p.teams['1'].full!>=p.teams['1'].ready!)
 // 三将之和约等于满编一队（阵型与羁绊另有加成）
 const three=p.teams['1'].heroIds.reduce((n,id)=>n+p.power!.heroes[id],0),ratio=p.teams['1'].full!/three;assert.ok(ratio>.9&&ratio<2,String(ratio))
 p.items.shards=999;e.db.put('player:'+p.id,p)
 const after=a.call('hero.starup',{heroId:'h10'}).player as Player;assert.ok(after.power!.parts.heroes>parts.heroes)
 after.troops.bow1-=500;const less=playerPower(after,a.realm());assert.ok(less.parts.troops<parts.troops&&less.parts.heroes===after.power!.parts.heroes)
})
test('多养弱将不能虚涨：只计最强的若干位',()=>{
 const w=newRealm(0,1),p=newPlayer(w,0);p.heroes={}
 for(const h of cfg.heroes.slice(0,cfg.power.heroes))p.heroes[h.id]={...newHero(),level:40}
 const n=playerPower(p,w).total
 for(const h of cfg.heroes.slice(cfg.power.heroes))p.heroes[h.id]=newHero()
 assert.equal(playerPower(p,w).total,n)
})
test('他人只见总数；榜单有个人与同盟',t=>{
 const e=rivals(t),mine=e.a.state().power!.total
 const home=e.a.state().home!,seen=e.c.call('map.view',{q:home.q,r:home.r,radius:0}).tiles[0]
 assert.equal(seen.power,mine);assert.equal(e.c.call('map.home',{q:home.q,r:home.r}).power,mine)
 const row=e.c.call('player.find',{name:e.a.state().name}).rows[0];assert.equal(typeof row.power,'number')
 const rows=e.c.call('rank.list',{kind:'power'}).rows;assert.equal(rows.find((x:{id:string})=>x.id===e.a.id).score,mine)
 assert.ok(rows.every((x:object)=>!('parts' in x)))
 const might=e.c.call('rank.list',{kind:'might'}).rows.find((x:{id:string})=>x.id===e.ids[0]);assert.equal(might.score,mine+e.b.state().power!.total)
 // 旧存档的名册没有战力，查榜时补算
 e.change(w=>{for(const r of values(w.roster))delete r.power});assert.equal(e.c.call('rank.list',{kind:'power'}).rows.find((x:{id:string})=>x.id===e.a.id).score,mine)
})
test('建言三条，做得到的在前，照做之后所涨属实',t=>{
 const e=setup(t,true),a=e.join('adv');a.high();strong(e,a)
 const {advice}=a.call('power.detail');assert.equal(advice.length,3);assert.equal(new Set(advice.map((x:{kind:string})=>x.kind)).size,3);assert.ok(advice[0].ok)
 const p=a.state();p.items.elixir=0;p.items.shards=0;p.items.ore=0;p.resources.coin=p.resources.wood=p.resources.stone=0;p.heroes.h10.talents={};e.db.put('player:'+p.id,p)
 for(const h of values(p.heroes)){h.level=20;h.talents={valor:4}}
 e.db.put('player:'+p.id,p)
 const tip=advise(a.state(),a.realm()).find(x=>x.kind==='level')!;assert.ok(tip.ok)
 const was=a.state().power!.total,now=(a.call('hero.levelup',{heroId:tip.id}).player as Player).power!.total;assert.ok(Math.abs(now-was-tip.gain)<=2,`${now-was} ${tip.gain}`)
 assert.ok(advise(newPlayer(newRealm(0,1),0),newRealm(0,1)).length===3)
})
test('试排、时令敌军与擂台对手皆有战力',t=>{
 const e=setup(t,true),a=e.join('x');a.high();strong(e,a)
 const x=a.call('power.team',{teamId:'2',heroIds:['h10','h21','h11'],formation:'wedge'});assert.ok(x.full>=x.power&&x.power>0)
 assert.throws(()=>a.call('power.team',{teamId:'2',heroIds:['h10','h10','h11'],formation:'wedge'}));assert.throws(()=>a.call('power.team',{teamId:'2',heroIds:['h10','h1','h2'],formation:'wedge'}))
 const f=a.call('power.fest');assert.ok(f.drill.length===3&&f.drill[2]>f.drill[0]&&f.trial>0&&f.tale.length===4)
 assert.ok(a.call('arena.info').top.every((r:{power:number})=>r.power>0))
})
test('旧存档与赛季重置照常',t=>{
 cfg.season.wipe=true;t.after(()=>{cfg.season.wipe=false}) // V1.2：赛季 30 天、默认不清档，此为清档路径
 const e=setup(t,true),a=e.join('old');a.high();strong(e,a)
 const p=a.state(),before=p.power!.total;delete p.power;for(const x of values(p.teams)){delete x.power;delete x.ready;delete x.full}
 e.db.put('player:'+p.id,p);assert.equal(a.state().power!.total,before)
 e.advance(DAY*31);const q=a.state();assert.ok(q.season===2&&q.power!.total>0&&q.power!.total<before);assert.equal(a.realm().roster[a.id].power,q.power!.total)
})
test('一次评定不过数毫秒：百将俱全、装备三百',()=>{
 const w=newRealm(0,1),p=grown(1).p
 for(const h of cfg.heroes)p.heroes[h.id]??={...newHero(),level:60,skills:cfg.tactics.filter(t=>!t.exclusive).slice(0,2).map(t=>t.id)}
 const gear=p.equipment[0];while(p.equipment.length<300)p.equipment.unshift({...gear,id:'x'+p.equipment.length})
 for(let i=0;i<5;i++)p.teams[i+1]={teamId:String(i+1),heroIds:cfg.heroes.slice(i*3,i*3+3).map(h=>h.id),arms:cfg.heroes.slice(i*3,i*3+3).map(h=>h.troop),mix:[{1:900},{1:900},{1:900}],troops:[900,900,900],formation:'wedge'}
 for(let i=0;i<20;i++)appraise(p,w)
 const t=performance.now();for(let i=0;i<100;i++)appraise(p,w);const each=(performance.now()-t)/100
 const s=performance.now();for(let i=0;i<20;i++)advise(p,w);console.log('评定一次',each.toFixed(2),'ms；建言一次',((performance.now()-s)/20).toFixed(2),'ms')
 assert.ok(each<8)
})

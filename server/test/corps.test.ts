import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg,byId,type Amounts} from '../src/config.ts'
import {army,battle} from '../src/battle.ts'
import {foeRank,mean} from '../src/corps.ts'
import {refit,newRealm,newPlayer,type Player} from '../src/model.ts'
import {rivals,setup,strong,team} from './support.ts'
import {advise,armyPower,heroPower,teamPower} from '../src/power.ts'
import {key,neighbors,index} from '../src/hex.ts'

const HOUR=3_600_000
function ready(t:Parameters<typeof setup>[0]){
 const env=setup(t,true),a=env.join('corps');a.high();strong(env,a)
 const edit=(f:(p:Player)=>void)=>{const p=a.state();f(p);env.db.put('player:'+a.id,p)}
 edit(p=>{p.techs=['tech7','tech8','tech9','tech10','tech17','tech18','tech19','tech20'];p.buildings.keep=15})
 return {...env,a,edit}
}
test('谱系：四系各八阶，五阶起两支，门槛与花费逐阶而升，名号不重',()=>{
 const names:string[]=[]
 assert.deepEqual(cfg.corps.lines.map(l=>l.id),cfg.troops.map(t=>t.id))
 for(const l of cfg.corps.lines){
  assert.equal(l.ranks.length,4);assert.deepEqual(l.branches.map(b=>[b.id,b.ranks.length]),[['a',4],['b',4]]);assert.equal(l.steps.length,8)
  names.push(...l.ranks.map(r=>r.name),...l.branches.flatMap(b=>b.ranks.map(r=>r.name)))
  for(const [i,s] of l.steps.entries()){
   const last=l.steps[i-1]
   if(last)assert.ok(s.keep>last.keep&&s.barracks>last.barracks||i===1&&s.barracks>1);if(i>1)assert.ok(s.seconds>last.seconds&&s.cost.iron>last.cost.iron)
   if(s.tech)assert.ok(byId(cfg.techs,s.tech).level<=s.keep)
   // 当时的仓库装得下
   assert.ok(Object.entries(s.cost).every(([k,n])=>['ore','steel'].includes(k)||n<=byId(cfg.buildings,'store').levels[s.keep-2>0?s.keep-2:0].effect.capacity!))
  }
  // 分支特性每项不过一成
  for(const b of l.branches)assert.ok(Object.values(b.mods).every(v=>v>0&&v<=10))
 }
 assert.equal(new Set(names).size,48)
})
test('进阶：查门槛、扣物资、按工期而成，全系生效；五阶须择支，另一支可后开',t=>{
 const {a,edit,advance}=ready(t)
 edit(p=>{p.buildings.barracks=2})
 assert.throws(()=>a.call('corps.promote',{troop:'shield'}),/兵营达到3级/)
 edit(p=>{p.buildings.barracks=15})
 const before=a.state().resources.iron
 a.call('corps.promote',{troop:'shield'})
 const s=a.state(),j=s.queues[0]
 assert.equal(before-s.resources.iron,byId(cfg.corps.lines,'shield').steps[1].cost.iron)
 assert.deepEqual([j.kind,j.target,j.count],['corps','shield',2])
 assert.throws(()=>a.call('corps.promote',{troop:'bow'}),/队列正在使用/)
 assert.equal(a.state().corps.shield.rank,1)
 advance(600_000);assert.equal(a.state().corps.shield.rank,2);assert.equal(a.state().stats.corps,1)
 // 加速令通用
 a.call('corps.promote',{troop:'shield'});a.call('queue.speed',{queueId:a.state().queues[0].id,items:{writ8:9}})
 assert.equal(a.state().corps.shield.rank,3)
 edit(p=>{p.techs=p.techs.filter(x=>x!=='tech19')})
 a.call('corps.promote',{troop:'shield'});advance(4*HOUR)
 assert.throws(()=>a.call('corps.promote',{troop:'shield',branch:'b'}),/牛皮覆盾/)
 edit(p=>{p.techs.push('tech19')})
 assert.throws(()=>a.call('corps.promote',{troop:'shield'}),/请先选定一支/)
 assert.throws(()=>a.call('corps.promote',{troop:'shield',branch:'c'}))
 a.call('corps.promote',{troop:'shield',branch:'b'});advance(9*HOUR)
 assert.deepEqual(a.state().corps.shield,{rank:5,branch:'b'})
 assert.throws(()=>a.call('corps.promote',{troop:'shield',branch:'b'}),/此支已开/)
 a.call('corps.promote',{troop:'shield',branch:'a'});advance(5*HOUR)
 assert.deepEqual(a.state().corps.shield,{rank:5,branch:'b',both:true})
 a.call('corps.promote',{troop:'shield'});advance(17*HOUR)
 assert.equal(a.state().corps.shield.rank,6)
 edit(p=>{p.corps.shield.rank=8});assert.throws(()=>a.call('corps.promote',{troop:'shield'}),/极品/)
})
test('编队选支：未开者不可选，两支俱开方可换，补兵时沿用原选；战报与行军带品阶',t=>{
 const {a,edit}=ready(t),save=(d:object={})=>a.call('team.save',{...team,troops:[900,900,900],...d})
 const at=team.heroIds.findIndex(h=>byId(cfg.heroes,h).troop==='shield'),pick=(x:string|null)=>[0,1,2].map(i=>i===at?x:null)
 assert.throws(()=>save({branches:pick('a')}),/尚未开设/)
 edit(p=>{p.corps.shield={rank:6,branch:'a'}})
 assert.throws(()=>save({branches:pick('b')}),/尚未开设/)
 edit(p=>{p.corps.shield.both=true})
 save({branches:pick('b')});assert.equal(a.state().teams['1'].branches![at],'b')
 save();assert.equal(a.state().teams['1'].branches![at],'b')
 assert.throws(()=>save({branches:['a']}));assert.throws(()=>save({branches:pick('x')}))
 const r=a.call('campaign.fight',{teamId:'1',stageId:'stage1'}).report
 assert.deepEqual([r.sides[0][at].rank,r.sides[0][at].branch],[6,'b']);assert.equal(r.sides[1][0].rank,1)
 assert.match(a.state().reports[0].arms![0],/shield6b/)
 save({branches:[null,null,null]});assert.equal(a.state().teams['1'].branches,undefined)
 save();const home=a.state().home!,spot=neighbors(home).find(n=>cfg.map.tiles[index(n)].level>0&&!a.realm().homes[key(n)])!
 assert.equal(a.call('march.start',{teamId:'1',...spot,action:'scout'}).march.rank,6)
})
test('轻骑带得全队行军更快',t=>{
 const {a,edit,game}=ready(t);void game
 const ids=cfg.heroes.filter(h=>h.troop==='horse').sort((x,y)=>x.command-y.command).slice(0,3).map(h=>h.id)
 edit(p=>{for(const id of ids)p.heroes[id]??=structuredClone(p.heroes.h10);p.corps.horse={rank:5,branch:'a',both:true}})
 const home=a.state().home!,plan=(b:string)=>{a.call('team.save',{...team,heroIds:ids,troops:[500,500,500],branches:[b,b,b]});return a.call('march.plan',{q:home.q+6,r:home.r,teamId:'1'}).seconds??a.call('march.plan',{q:home.q-6,r:home.r,teamId:'1'}).seconds}
 const heavy=plan('a'),light=plan('b')
 assert.ok(Math.abs(heavy/light-1.12)<.04,`${heavy} ${light}`)
})
test('同盟可助进阶',t=>{
 const {a,b}=rivals(t);a.call('corps.promote',{troop:'horse'})
 const q=b.call('alliance.info').requests.find((x:{playerId:string})=>x.playerId===a.id)
 assert.deepEqual([q.kind,q.target],['corps','horse'])
 const end=a.state().queues[0].end;b.call('alliance.help',{playerId:a.id,queueId:q.queueId})
 assert.equal(end-a.state().queues[0].end,60_000)
})
test('满阶约强三成：可敌多一成半之兵，再多便不敌；分支约值一两阶',()=>{
 const ids=['h10','h21','h11'],side=(rank:number,n=1500)=>army({heroIds:ids,formation:'square',troops:[n,n,n],level:30,rank})
 const rate=(f:()=>ReturnType<typeof side>,g:()=>ReturnType<typeof side>)=>{let w=0;for(let i=0;i<200;i++)w+=+(battle(i%2?[g(),f()]:[f(),g()],i*7919).result===(i%2?'loss':'win'));return w/200}
 assert.ok(rate(()=>side(4),()=>side(1))>.7)
 assert.ok(rate(()=>side(8),()=>side(1,1650))>.5);assert.ok(rate(()=>side(8),()=>side(1,1950))<.2)
})
test('守军配阶：随带兵多寡而升，低地与前几章仍是一阶',()=>{
 assert.deepEqual([380,780,1380,1980].map(foeRank),[1,2,5,8])
 for(const g of cfg.map.guards.slice(0,4))for(const f of g.foes)assert.equal(f.rank,1)
 for(const s of cfg.campaign.slice(0,16))assert.equal(s.enemy.rank,1)
 for(const list of [cfg.campaign.map(s=>s.enemy.rank),cfg.tower.floors.map(f=>f.enemy.rank),cfg.map.guards.map(g=>g.enemy.rank)])assert.ok(list.every((r,i)=>!i||r>=list[i-1]))
 assert.equal(cfg.campaign.at(-1)!.enemy.rank,7)
})
test('旧存档补作一阶；赛季更替随兵力一并归一',t=>{
 const w=newRealm(0,1),p=newPlayer(w,0);delete (p as Partial<Player>).corps
 refit(p,w);assert.deepEqual(p.corps.bow,{rank:1});assert.equal(mean(p),1)
 const {a,edit,advance}=ready(t)
 edit(p=>{p.corps.bow={rank:7,branch:'a'}})
 advance(61*24*HOUR);assert.deepEqual(a.state().corps.bow,{rank:1})
 assert.deepEqual((a.state().items as Amounts).writ8,0)
})
test('战力：进阶与分支计入队伍与总数，单将不计；建言会劝进阶，所涨属实',t=>{
 const {a,edit}=ready(t);a.call('team.save',{...team,troops:[900,900,900]})
 const was=a.state(),w=a.realm(),x=was.teams['1'],id=team.heroIds.find(h=>byId(cfg.heroes,h).troop==='shield')!
 edit(p=>{p.corps.shield={rank:6,branch:'a'}})
 const now=a.state();assert.ok(teamPower(now,w,x)>teamPower(was,w,x)&&now.power!.total>was.power!.total)
 assert.equal(heroPower(now,w,id),heroPower(was,w,id))
 for(const l of cfg.corps.lines)for(const b of l.branches){
  const p=structuredClone(now);p.corps[l.id]={rank:6};const hero=cfg.heroes.find(h=>h.troop===l.id)!.id;p.heroes[hero]??=structuredClone(p.heroes.h10)
  const one={teamId:'1',heroIds:[hero],formation:'',troops:[900]},bare=teamPower(p,w,one);p.corps[l.id].branch=b.id;assert.ok(teamPower(p,w,one)>bare,l.id+b.id)
 }
 assert.ok(armyPower({heroIds:['h10'],formation:'',troops:[900],rank:8})>armyPower({heroIds:['h10'],formation:'',troops:[900]}))
 // 别处俱满，只剩进阶可行
 edit(p=>{p.items.steel=999;p.items.ore=999})
 const poor=a.state(),tip=advise({...poor,techs:cfg.techs.map(t=>t.id),items:{...poor.items,xp:0,shards:0,elixir:0,manual:0},heroes:{h10:{...poor.heroes.h10,talents:{valor:5,bastion:5}}},equipment:[]},w).find(x=>x.kind==='corps')
 assert.ok(tip?.ok)
 const before=a.state().power!.total;edit(p=>{p.corps[tip!.id].rank++});assert.ok(Math.abs(a.state().power!.total-before-tip!.gain)<=2)
})

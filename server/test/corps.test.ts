import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg,byId} from '../src/core/config.ts'
import {army,battle} from '../src/battle/battle.ts'
import {dueRank,foeRank} from '../src/city/corps.ts'
import {refit,newRealm,newPlayer,type Player} from '../src/core/model.ts'
import {rivals,setup,strong,team} from './support.ts'
import {advise,armyPower,heroPower,teamPower} from '../src/heroes/power.ts'
import {key,neighbors,index} from '../src/core/hex.ts'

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
 assert.throws(()=>a.call('corps.promote',{troop:'shield'}),/请先选择分支/)
 assert.throws(()=>a.call('corps.promote',{troop:'shield',branch:'c'}))
 a.call('corps.promote',{troop:'shield',branch:'b'});advance(9*HOUR)
 assert.deepEqual(a.state().corps.shield,{rank:5,branch:'b'})
 assert.throws(()=>a.call('corps.promote',{troop:'shield',branch:'b'}),/该分支已解锁/)
 a.call('corps.promote',{troop:'shield',branch:'a'});advance(5*HOUR)
 assert.deepEqual(a.state().corps.shield,{rank:5,branch:'b',both:true})
 a.call('corps.promote',{troop:'shield'});advance(17*HOUR)
 assert.equal(a.state().corps.shield.rank,6)
 edit(p=>{p.corps.shield.rank=8});assert.throws(()=>a.call('corps.promote',{troop:'shield'}),/该兵种已满阶/)
})
test('编队选支：未开者不可选，两支俱开方可换，补兵时沿用原选；战报与行军带品阶',t=>{
 const {a,edit}=ready(t),save=(d:object={})=>a.call('team.save',{...team,troops:[900,900,900],...d})
 const at=team.heroIds.findIndex(h=>byId(cfg.heroes,h).troop==='shield'),pick=(x:string|null)=>[0,1,2].map(i=>i===at?x:null)
 assert.throws(()=>save({branches:pick('a')}),/该分支尚未解锁/)
 edit(p=>{p.corps.shield={rank:6,branch:'a'}})
 assert.throws(()=>save({branches:pick('b')}),/该分支尚未解锁/)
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
 const home=a.state().home!,plan=(b:string)=>{a.call('team.save',{...team,heroIds:ids,troops:[500,500,500],branches:[b,b,b]});return a.call('march.plan',{q:home.q+(index({q:home.q+6,r:home.r})<0?-6:6),r:home.r,teamId:'1'}).seconds??a.call('march.plan',{q:home.q-6,r:home.r,teamId:'1'}).seconds}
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
test('守军配阶：低地与前两章仍是一阶，渐次而升；守军不带分支特性',()=>{
 assert.deepEqual([380,780,1380,1980].map(foeRank),[1,2,5,8])
 for(const g of cfg.map.guards.slice(0,5))for(const f of g.foes)assert.equal(f.rank,1)
 for(const s of cfg.campaign.slice(0,16))assert.equal(s.enemy.rank,1)
 const lists=[cfg.campaign.map(s=>s.enemy.rank),cfg.tower.floors.map(f=>f.enemy.rank),cfg.map.guards.map(g=>g.enemy.rank)]
 for(const list of lists)assert.ok(list.every((r,i)=>!i||r>=list[i-1]))
 assert.deepEqual(lists.map(l=>l.at(-1)),[8,8,6]);assert.equal(cfg.tower.floors[49].enemy.rank,6)
 // 关卡守军不高过届时城主按期应有的品阶
 for(const s of cfg.campaign)assert.ok(s.enemy.rank<=dueRank(Math.min(20,s.unlock+1)),s.id)
 const u=army({heroIds:['h10'],formation:'',troops:[900],rank:8})[0];assert.ok(u.branch);assert.deepEqual(u.mods,{})
})
test('旧存档按主城一次补足品阶，分支待选；择支不费分文，此后照常；新号从一阶起',t=>{
 const w=newRealm(0,1),old=(keep:number)=>{const p=newPlayer(w,0);p.buildings.keep=keep;delete (p as Partial<Player>).corps;return refit(p,w)}
 assert.deepEqual([1,5,10,13,20].map(k=>old(k).corps.bow),[1,2,4,6,8].map(rank=>({rank})))
 assert.equal(newPlayer(w,0).corps.bow.rank,1)
 const p=old(13);p.buildings.keep=20;refit(p,w);assert.equal(p.corps.bow.rank,6)
 const {a,edit,advance}=ready(t)
 edit(p=>{delete (p as Partial<Player>).corps})
 assert.deepEqual(a.state().corps.shield,{rank:7})
 a.call('team.save',{...team,troops:[900,900,900]});assert.equal(a.call('campaign.fight',{teamId:'1',stageId:'stage1'}).report.sides[0].every((u:{branch?:string})=>u.branch===undefined),true)
 assert.throws(()=>a.call('corps.promote',{troop:'shield'}),/请先选择分支/)
 const iron=a.state().resources.iron;a.call('corps.promote',{troop:'shield',branch:'b'})
 assert.deepEqual(a.state().corps.shield,{rank:7,branch:'b'});assert.equal(a.state().resources.iron,iron);assert.equal(a.state().queues.length,0)
 a.call('corps.promote',{troop:'shield',branch:'a'});assert.equal(a.state().queues[0].kind,'corps')
 // 赛季更替归一
 advance(61*24*HOUR);assert.deepEqual(a.state().corps.shield,{rank:1})
})
test('旁人所见：行军与交锋只多出品阶与分支，守方是守军或玩家都有',t=>{
 const e=rivals(t),{a,c}=e,set=(p:typeof a,rank:number,branch:string)=>{const s=p.state();for(const k in s.corps)s.corps[k]={rank,branch};e.db.put('player:'+p.id,s)}
 set(a,8,'b');set(c,6,'a')
 const sent:{push:string,data:any,to:string[]}[]=[];e.game.send=x=>{sent.push({...x,data:structuredClone(x.data)} as typeof sent[number])}
 const home=a.state().home!,land=e.free(home,1,1);c.call('map.view',{...land,radius:5})
 e.change(w=>{w.camps[key(land)]={kind:'bandit',level:1,mob:true}})
 const m=a.call('march.start',{teamId:'1',action:'raid',...land}).march
 assert.deepEqual([m.rank,m.branch],[8,'b'])
 const seen=c.call('map.view',{...land,radius:3}).marches.find((x:{id:string})=>x.id===m.id)
 assert.deepEqual(Object.keys(seen).sort(),['id','playerId','teamId','action','from','to','start','end','status','path','size','troops','rank','branch'].sort())
 // 急行与立刻回营之后，推送仍带品阶与分支
 a.call('dev.grant',{items:{haste:1,recall:1}})
 const fast=a.call('item.use',{itemId:'haste',marchId:m.id}).march,push=sent.filter(y=>y.push==='march.update').at(-1)!
 assert.deepEqual([push.data.rank,push.data.branch,push.to.includes(c.id)],[8,'b',true])
 e.advance(fast.end-e.now())
 const x=sent.find(y=>y.push==='clash')!;assert.ok(x.to.includes(c.id))
 assert.deepEqual(Object.keys(x.data).sort(),['q','r','kind','marchId','playerId','win','fell','bouts','troops','foe','foeRank',...(x.data.foeRank>=5?['foeBranch']:[])].sort());assert.equal(x.data.foeRank,1)
 // 守方是玩家：攻其主城
 e.change(w=>{w.phase=1;w.start=e.now()-8*24*HOUR});for(const p of [a,c]){const s=p.state();s.protectedUntil=0;s.calm=0;e.db.put('player:'+p.id,s)}
 e.advance(HOUR);sent.length=0
 const to=c.state().home!
 const s=a.call('march.start',{teamId:'1',action:'siege',...to}).march;e.advance(s.end-e.now())
 const y=sent.find(z=>z.push==='clash'&&z.data.kind==='home')!.data;assert.deepEqual([y.foeRank,y.foeBranch],[6,'a'])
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

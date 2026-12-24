import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg,DAY,values} from '../src/config.ts'
import {distance,key,type Point} from '../src/hex.ts'
import {hunger} from '../src/war.ts'
import {refit,refitRealm,type Player,type Realm} from '../src/model.ts'
import {catalog} from '../scripts/catalog.ts'
import {setup,team} from './support.ts'

const HOUR=3600000,en=catalog.lang.en as Record<string,string>
type Env=ReturnType<typeof setup>
type Seat=ReturnType<Env['join']>
const strong=(env:Env,p:Seat)=>{
 const s=p.state()
 for(const h of values(s.heroes)){h.level=60;h.stars=3}
 for(const k in s.troops)s.troops[k]=9000
 for(const k in s.items)s.items[k]=9999
 for(const k in s.buildings)s.buildings[k]=15
 for(const k in s.resources)s.resources[k]=200000
 s.stamina=120
 env.db.put('player:'+p.id,s)
}
// 两个同盟，各两人；领地直接指派
function rivals(t:Parameters<typeof setup>[0]){
 const env=setup(t,true),seats=['a','b','c','d'].map(env.join),[a,b,c,d]=seats
 for(const p of seats)p.high()
 for(const p of seats)strong(env,p)
 const ids=[[a,b,'长风'],[c,d,'临江']].map(([x,y,name])=>{
  const id=(x as Seat).call('alliance.create',{name}).alliance.id
  ;(y as Seat).call('alliance.apply',{allianceId:id});(x as Seat).call('alliance.approve',{playerId:(y as Seat).id})
  return id as string
 })
 const w=a.realm()
 for(const id of ids)w.alliances[id].funds=90000
 env.db.put('realm:'+w.id,w)
 const change=(f:(w:Realm)=>void)=>{const w=a.realm();f(w);env.db.put('realm:'+w.id,w,env.now()+1)}
 const own=(p:Seat,pt:Point)=>{
  const s=p.state();s.lands.push(pt);env.db.put('player:'+p.id,s);change(w=>{w.owners[key(pt)]=p.id;delete w.camps[key(pt)]})
 }
 const free=(near:Point,min=1,max=4)=>{const w=a.realm();return cfg.map.tiles.filter(n=>n.level>0&&!n.cityId&&n.terrain!=='mountain'&&distance(n,near)>=min&&distance(n,near)<=max&&!w.owners[key(n)]&&!w.homes[key(n)]).sort((x,y)=>distance(x,near)-distance(y,near)).map(n=>({q:n.q,r:n.r}))[0]}
 return {...env,a,b,c,d,ids,own,free,change}
}
test('装备：词条、强化、洗练、四件换穿与熔炼',t=>{
 const env=setup(t,true),a=env.join('a');a.high();strong(env,a)
 const item=a.call('equip.forge',{recipeId:'gear49'}).item
 assert.equal(item.affixes.length,cfg.gear.rules.affixSlots[cfg.equipment[48].grade])
 for(let i=0;i<15;i++)a.call('equip.enhance',{itemId:item.id})
 assert.throws(()=>a.call('equip.enhance',{itemId:item.id}))
 a.call('equip.reforge',{itemId:item.id})
 const slot=cfg.equipment[48].slot
 a.call('hero.equip',{heroId:'h10',slot,itemId:item.id})
 a.call('hero.equip',{heroId:'h11',slot,itemId:item.id})
 assert.equal(a.state().heroes.h10.equipment[slot],null)
 assert.throws(()=>a.call('hero.equip',{heroId:'h10',slot:(slot+1)%4,itemId:item.id}))
 assert.throws(()=>a.call('equip.salvage',{itemIds:[item.id]}))
 a.call('hero.equip',{heroId:'h11',slot,itemId:null})
 a.call('equip.lock',{itemId:item.id});assert.throws(()=>a.call('equip.salvage',{itemIds:[item.id]}));a.call('equip.lock',{itemId:item.id})
 assert.ok(a.call('equip.salvage',{itemIds:[item.id,item.id]}).rewards.ore>0)
 assert.equal(a.state().equipment.length,0)
})
test('将路与战法研习：点数受等级约束，未悟得的战法不能传授',t=>{
 const env=setup(t,true),a=env.join('a');a.high();strong(env,a)
 for(let i=0;i<5;i++)a.call('hero.talent',{heroId:'h10',talentId:cfg.talents[0].id})
 assert.throws(()=>a.call('hero.talent',{heroId:'h10',talentId:cfg.talents[0].id}))
 a.call('hero.retalent',{heroId:'h10'});assert.deepEqual(a.state().heroes.h10.talents,{})
 const locked=cfg.tactics.find(x=>x.source==='shop')!
 assert.throws(()=>a.call('tactic.learn',{heroId:'h10',slot:0,tacticId:locked.id}))
 a.call('shop.buy',{wareId:'book'+locked.id})
 assert.throws(()=>a.call('shop.buy',{wareId:'book'+locked.id}))
 a.call('tactic.learn',{heroId:'h10',slot:0,tacticId:locked.id})
 for(const x of cfg.tactics)if(!x.exclusive)assert.match(x.source,/^(start|shop|arena|[slt]\d+)$/)
})
test('名战、百战台与擂台：依次解锁，演武不伤兵，名次互换',t=>{
 const env=setup(t,true),a=env.join('a'),b=env.join('b');for(const p of [a,b]){p.high();strong(env,p)}
 assert.throws(()=>a.call('legend.fight',{legendId:'legend2',teamId:'1'}))
 const r=a.call('legend.fight',{legendId:'legend1',teamId:'1'})
 assert.ok(r.stars>=1,String(r.stars));assert.ok(a.state().legends.legend1)
 const before=a.state().troops
 assert.equal(a.call('tower.fight',{teamId:'1'}).report.result,'win')
 assert.deepEqual(a.state().troops,before);assert.equal(a.state().tower,1)
 const info=a.call('arena.info'),foe=info.rivals.at(-1)
 assert.throws(()=>a.call('arena.fight',{rank:1,rivalId:'guard0',teamId:'1'}))
 const bout=a.call('arena.fight',{rank:foe.rank,rivalId:foe.id,teamId:'1'})
 assert.equal(bout.rank,bout.report.result==='win'?foe.rank:info.rank)
 a.call('arena.claim');assert.throws(()=>a.call('arena.claim'))
 for(let i=0;i<4;i++){const x=a.call('arena.info').rivals[0];a.call('arena.fight',{rank:x.rank,rivalId:x.id,teamId:'1'})}
 const x=a.call('arena.info');assert.equal(x.left,0)
 assert.throws(()=>a.call('arena.fight',{rank:x.rivals[0].rank,rivalId:x.rivals[0].id,teamId:'1'}))
 assert.equal(new Set(a.realm().arena).size,a.realm().arena.length)
})
test('周任务、岁功册与限购在换周换日后刷新',t=>{
 const env=setup(t,true),a=env.join('a');a.high();strong(env,a)
 const p=a.state();p.weekly.fight=25;p.pass.points=250;env.db.put('player:'+a.id,p)
 a.call('week.claim',{id:'w2'});assert.throws(()=>a.call('week.claim',{id:'w2'}))
 for(let i=0;i<3;i++)a.call('pass.claim')
 assert.throws(()=>a.call('pass.claim'))
 for(let i=0;i<3;i++)a.call('shop.buy',{wareId:'market1'})
 assert.throws(()=>a.call('shop.buy',{wareId:'market1'}))
 env.advance(DAY);a.call('shop.buy',{wareId:'market1'})
 env.advance(7*DAY);assert.deepEqual(a.state().weekClaimed,[])
})
test('据点：清剿得物资并从地图上移除，定时重布',t=>{
 const env=setup(t,true),a=env.join('a');a.high();strong(env,a)
 a.call('team.save',{...team,troops:[1500,1500,1500]});env.advance(1)
 const w=a.realm(),home=a.state().home!
 assert.equal(values(w.camps).length,cfg.war.campCount)
 const [k,camp]=Object.entries(w.camps).filter(([,x])=>x.level<=3).sort(([x],[y])=>{const at=(k:string)=>{const [q,r]=k.split(',').map(Number);return distance({q,r},home)};return at(x)-at(y)})[0],[q,r]=k.split(',').map(Number)
 const had=a.state().items.xp+a.state().items.shards+a.state().resources.coin
 const m=a.call('march.start',{teamId:'1',action:'raid',q,r}).march
 env.advance(m.end-env.now())
 assert.equal(a.realm().camps[k],undefined,camp.kind);assert.equal(a.state().stats.camp,1)
 assert.notEqual(a.state().items.xp+a.state().items.shards+a.state().resources.coin,had)
 env.advance(cfg.war.campHours*HOUR);assert.equal(values(a.realm().camps).length,cfg.war.campCount)
})
test('外交：宣战、友盟互斥，战争按战绩分胜负，盟约须提前解除',t=>{
 const {a,b,c,ids,advance,change,own,free}=rivals(t)
 assert.throws(()=>a.call('war.declare',{allianceId:ids[1]}))
 b.call('march.start',{teamId:'1',action:'scout',...a.state().home!})
 advance(7*DAY)
 a.call('pact.offer',{allianceId:ids[1]})
 const pact=a.realm().pacts[0]
 assert.throws(()=>a.call('pact.accept',{pactId:pact.id}))
 c.call('pact.accept',{pactId:pact.id})
 assert.throws(()=>a.call('war.declare',{allianceId:ids[1]}))
 // 友盟之地可驻守，不可争夺
 const land=free(c.state().home!);own(c,land)
 assert.throws(()=>a.call('march.start',{teamId:'1',action:'contest',...land}))
 a.call('pact.break',{pactId:pact.id});advance(cfg.war.breakHours*HOUR)
 assert.equal(a.realm().pacts.length,0)
 a.call('war.declare',{allianceId:ids[1]})
 advance(cfg.war.warPrepHours*HOUR+1)
 const war=a.realm().wars[0]
 change(w=>{w.wars[0].score[ids[0]]=9})
 advance(war.end-war.start)
 assert.equal(a.realm().wars.length,0)
 assert.ok(a.realm().alliances[ids[0]].points>a.realm().alliances[ids[1]].points)
 assert.ok(a.call('chronicle.list').rows.length>=4)
})
test('工事：要塞出兵、粮道、拒马迟滞、拔寨',t=>{
 const {a,b,c,ids,advance,own,free,change}=rivals(t)
 const front=free(c.state().home!,2,5);own(a,front)
 assert.throws(()=>b.call('build.raise',{kind:'fort',...front}))
 const far=hunger(a.realm(),a.state(),front)
 a.call('build.raise',{kind:'fort',...front})
 const next=cfg.map.tiles.filter(n=>distance(n,front)<=3&&distance(n,front)>0&&n.terrain!=='mountain')[0]
 assert.throws(()=>b.call('march.start',{teamId:'1',action:'scout',q:next.q,r:next.r,from:front}))
 advance(cfg.war.structures[0].seconds*1000)
 assert.equal(hunger(a.realm(),a.state(),front),0);assert.ok(far>=0)
 const m=b.call('march.start',{teamId:'1',action:'scout',q:next.q,r:next.r,from:front}).march
 assert.deepEqual(m.from,front)
 advance(m.end-m.start);assert.deepEqual(values(b.realm().marches)[0].to,front);advance(m.end-m.start)
 // 拒马只迟滞外人
 const trip=()=>{const m=c.call('march.start',{teamId:'1',action:'raze',...front}).march;c.call('march.recall',{marchId:m.id});advance(2);return m.end-m.start}
 const plain=trip()
 change(w=>{w.builds['x']={...front,id:'x',kind:'barricade',allianceId:ids[0],by:a.id,start:0,end:0,hp:99}})
 assert.ok(trip()>plain)
 change(w=>{delete w.builds['x'];w.builds[key(front)].hp=1})
 c.call('team.save',{...team,troops:[1500,1500,1500]})
 const raid=c.call('march.start',{teamId:'1',action:'raze',...front}).march
 advance(raid.end-raid.start)
 assert.equal(a.realm().builds[key(front)],undefined);assert.equal(c.state().stats.raze,1)
})
test('军令与分组：组长号令本组，按令行事记盟勋',t=>{
 const {a,b,ids,advance}=rivals(t)
 a.call('group.save',{name:'先锋',leader:b.id,members:[b.id]})
 const g=a.realm().alliances[ids[0]].groups[0],home=a.state().home!
 assert.throws(()=>b.call('order.issue',{type:'scout',...home,group:null,text:'探'}))
 b.call('order.issue',{type:'scout',...home,group:g.id,text:'先探虚实'})
 const o=a.realm().alliances[ids[0]].orders[0]
 assert.throws(()=>a.call('order.heed',{orderId:o.id}))
 const had=b.state().items.honor,m=b.call('march.start',{teamId:'1',action:'scout',...home}).march
 advance(m.end-m.start)
 assert.equal(b.state().items.honor,had+cfg.war.orderHonor)
 assert.ok(a.realm().alliances[ids[0]].orders[0].done.includes(b.id))
})
test('城池：器械加成、守城驻军、贡赋与州郡积分随时间累积',t=>{
 const {a,b,ids,advance,change}=rivals(t)
 const city=cfg.map.cities[0],pt={q:city.q,r:city.r}
 a.call('team.save',{...team,troops:[1500,1500,1500]});b.call('team.save',{...team,troops:[1500,1500,1500]})
 change(w=>{w.cities[city.id].hp=1})
 const funds=a.realm().alliances[ids[0]].funds
 const {rally}=a.call('rally.create',{...pt,teamId:'1',engine:'ram'})
 assert.equal(a.realm().alliances[ids[0]].funds,funds-900)
 b.call('rally.join',{rallyId:rally.id,teamId:'1'})
 advance(cfg.map.rallySeconds*1000);advance(values(a.realm().rallies)[0].end-a.realm().start-(cfg.map.rallySeconds*1000)-1+1)
 assert.equal(a.realm().cities[city.id].allianceId,ids[0])
 const {points}=a.call('alliance.info').alliance
 advance(10*HOUR)
 const after=a.call('alliance.info').alliance
 assert.ok(after.points>=points+9.9*cfg.war.pointsHour[city.tier]);assert.ok(after.funds>funds-900)
 const m=b.call('state.get').player;assert.equal(m.stats.capture,1)
})
test('旧存档补齐新字段',t=>{
 const env=setup(t,true),a=env.join('a');a.high()
 const p=a.state() as any,w=a.realm() as any
 for(const k of ['library','tower','legends','week','weekly','weekClaimed','pass','bought'])delete p[k]
 p.eventClaimed=true;p.stages={stage3:3};p.heroes.h10={level:9,stars:1,cultivation:0,copies:0,skills:['skill40'],equipment:['i1',null]};p.equipment=[{id:'i1',recipeId:'gear1'}]
 delete p.items.steel
 for(const k of ['builds','pacts','wars','camps','campsAt','arena','chronicle'])delete w[k]
 const x=refit(refitRealm(w)&&p as Player,w)
 assert.ok(x.library.includes('skill40'));assert.equal(x.eventClaimed,3);assert.equal(x.heroes.h10.equipment.length,4)
 assert.equal(x.items.steel,0);assert.deepEqual(x.equipment[0].affixes,[]);assert.deepEqual(w.wars,[])
})
test('配置中的中文都有英文译文，英文里不残留汉字',()=>{
 const missing=new Set<string>(),skip=new Set(['quality','grade'])
 const walk=(v:unknown,k='')=>{
  if(typeof v==='string'){if(/\p{Script=Han}/u.test(v)&&!skip.has(k)&&!en[v])missing.add(v)}
  else if(v&&typeof v==='object')for(const [k,x] of Object.entries(v))walk(x,k)
 }
 const {lang:_,...rest}=cfg;walk(rest)
 assert.deepEqual([...missing],[])
 assert.deepEqual(Object.values(en).filter(x=>/\p{Script=Han}/u.test(x)),[])
})

test('界面与消息的英文齐备',async()=>{
 const {extract}=await import('../scripts/extract.ts')
 const {catalog}=await import('../scripts/catalog.ts')
 const en=catalog.lang.en as Record<string,string>
 assert.deepEqual(extract().filter(s=>!en[s]),[])
 // 译文与原文的占位须一致
 const holes=(s:string)=>[...new Set(s.match(/\{\d\}/g))].sort().join()
 assert.deepEqual(Object.keys(en).filter(k=>holes(k)!==holes(en[k])),[])
})

import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg} from '../src/core/config.ts'
import {setup,team} from './support.ts'
import {index,neighbors} from '../src/core/hex.ts'
import {newPlayer,newRealm,refit} from '../src/core/model.ts'
import {production} from '../src/city/economy.ts'

test('照指引而行：片刻即出城、打野、采集，四级入盟，一个时辰内主城六级',t=>{
 const {join,start,now,advance}=setup(t,false,1,true)
 const {call,state,realm}=join('settler')
 const wait=()=>{
  const jobs=state().queues
  assert.ok(jobs.length)
  // 照玩家的做法：余工五分钟内即点完工，再长则用加速令
  for(const j of jobs){
   const left=j.end-now()-300_000,use=Math.min(state().items.speedups,Math.max(0,Math.ceil(left/300_000)))
   if(use)call('queue.speed',{queueId:j.id,items:{speedups:use}})
  }
  const end=Math.max(0,...state().queues.map(j=>j.end))
  if(end-now()>300_000)advance(end-now()-300_000)
  for(const j of state().queues)call('queue.finish',{queueId:j.id})
 }
 // 出战前照例升将补员
 const ready=()=>{
  call('city.collect')
  const p=state()
  for(const h of team.heroIds)while(state().heroes[h].level<Math.min(5*p.buildings.keep,60)&&state().items.xp>=65*state().heroes[h].level)call('hero.levelup',{heroId:h})
  call('team.save',{...team,troops:undefined})
 }
 // 照面板所列，先补齐前置
 const raise=(id:string,to:number)=>{
  while(state().buildings[id]<to){
   const next=cfg.buildings.find(b=>b.id===id)!.levels[state().buildings[id]]
   for(const x of next.needs)raise(x.id,x.level)
   call('city.collect');call('city.upgrade',{building:id});wait()
  }
 }
 const marks:Record<string,number>={}
 const minutes=()=>(now()-start)/60000
 for(const q of cfg.quests.filter(q=>q.chapter<=6)){
  advance(4000)
  if(q.metric in state().buildings){
   if(q.chapter===1)assert.ok(state().resources.wood>=524,'重建章不缺木料')
   raise(q.metric,q.target)
  }else switch(q.metric){
  case 'fixKeep':assert.throws(()=>call('city.upgrade',{building:'keep'}),/请先修复/);call('city.repair',{building:'keep'});break
  case 'farmIn':case 'forestIn':{
   const id=q.metric.slice(0,-2),before=state()
   assert.equal(before.city?.rates[id]??0,0);call('city.repair',{building:id});call('city.collect',{building:id})
   assert.throws(()=>call('city.repair',{building:id}),/无须修复/)
   break
  }
  case 'lookStock':case 'lookStore':assert.throws(()=>call('quest.look',{id:q.metric==='lookStock'?'store':'stock'}));call('quest.look',{id:q.metric.slice(4).toLowerCase()});break
  case 'draw':call('recruit.draw',{count:1,free:true});break
  case 'team':call('team.save',team);break
  case 'stage':
   while((state().stats.stage??0)<q.target){
    ready();const i=(state().stats.stage??0)+1,r=call('campaign.fight',{teamId:'1',stageId:'stage'+i}).report
    assert.equal(r.result,'win')
   }
   break
  case 'enter':assert.ok(call('map.enter').spawn);marks.map=minutes();break
  case 'camp':case 'gather':{
   const spot=call('map.search',{kind:q.metric==='camp'?'mob':'food',level:1})
   ready();const m=call('march.start',{teamId:'1',...spot,action:q.metric==='camp'?'raid':'gather'}).march
   while(realm().marches[m.id])advance(realm().marches[m.id].end-now())
   marks[q.metric]=minutes()
   break
  }
  case 'scout':call('map.view',{...state().home,radius:3});{
    const spot=neighbors(state().home!).find(n=>cfg.map.tiles[index(n)].terrain!=='mountain')!
    call('march.start',{teamId:'1',...spot,action:'scout'});advance(120_000)}
   break
  case 'join':call('alliance.create',{name:'初旗'});marks.join=minutes();break
  case 'donate':call('alliance.donate',{});break
  case 'forgeCount':call('equip.forge',{recipeId:cfg.equipment[0].id});break
  case 'level':if(!state().stats.level)call('hero.levelup',{heroId:'h10'});break
  case 'train':call('troop.train',{unit:'bow1',count:120});wait();break
  case 'research':call('tech.research',{techId:'tech1'});wait();break
  default:assert.fail(q.name)
  }
  call('quest.claim',{id:q.id})
 }
 console.log('出城、打野、采集、入盟、六级（分钟）',marks,minutes())
 assert.equal(state().buildings.keep,6)
 assert.ok(marks.map<2&&marks.camp<6&&marks.gather<18&&marks.join<22&&minutes()<60)
})
test('新角色从残城起步，主城二级时全城复原；旧存档不重走重建一章',t=>{
 const {db,join}=setup(t,false,1,true),{id,call,state}=join('ruin')
 const p=state()
 assert.deepEqual(p.ruined,['keep','farm','forest','store','city']);assert.deepEqual(p.quests,[])
 assert.equal(production(p,newRealm(0,1)).pending.farm,0);assert.ok(production(p,newRealm(0,1)).pending.houses>0)
 p.ruined=['store','city'];p.resources.wood=p.resources.stone=p.resources.iron=p.resources.food=2000;db.put('player:'+id,p)
 call('city.upgrade',{building:'keep'});call('queue.finish',{queueId:state().queues[0].id})
 assert.deepEqual(state().ruined,[])
 // 0.5 的存档：没有 ruined，主线从旧 q1-1 数起
 const old=(keep:number,quests:string[])=>{const o=newPlayer(newRealm(0,1),0) as any;delete o.ruined;o.quests=quests;o.buildings.keep=keep;return refit(o,newRealm(0,1)).quests}
 assert.deepEqual(old(1,['q1-1','q1-2']),['q0-1','q0-2','q0-3','q0-4','q0-5'])
 const kept=old(3,['q1-1','q1-2','q1-3','q1-4','q1-5','q2-1'])
 assert.deepEqual(kept,cfg.quests.slice(0,kept.length).map(q=>q.id));assert.equal(kept.at(-1),'q2-1')
})

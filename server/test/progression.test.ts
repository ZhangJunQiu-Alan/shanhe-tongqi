import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg} from '../src/config.ts'
import {setup,team} from './support.ts'
import {index,key,neighbors,type Point} from '../src/hex.ts'

test('照指引而行：片刻即出城占地，四级入盟，一个时辰内主城六级',t=>{
 const {join,start,now,advance}=setup(t)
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
  const cap=280+100*p.buildings.keep,kinds=team.heroIds.map(h=>cfg.heroes.find(x=>x.id===h)!.troop)
  const troops=kinds.map(k=>Math.min(cap,Math.floor(p.troops[k]/kinds.filter(x=>x===k).length)))
  call('team.save',{...team,troops})
 }
 const marks:Record<string,number>={}
 const minutes=()=>(now()-start)/60000
 for(const q of cfg.quests.filter(q=>q.chapter<=5)){
  advance(4000)
  if(q.metric in state().buildings){
   while(state().buildings[q.metric]<q.target){call('city.upgrade',{building:q.metric});wait()}
  }else switch(q.metric){
  case 'collect':call('city.collect');break
  case 'draw':call('recruit.draw',{count:1,free:true});break
  case 'team':call('team.save',team);break
  case 'stage':
   while((state().stats.stage??0)<q.target){
    ready();const i=(state().stats.stage??0)+1,r=call('campaign.fight',{teamId:'1',stageId:'stage'+i}).report
    assert.equal(r.result,'win')
   }
   break
  case 'enter':assert.ok(call('map.enter').spawn);marks.map=minutes();break
  case 'occupy':
   for(let tries=0;state().lands.length<q.target&&tries<6;tries++){
    const w=realm(),level=(n:Point)=>cfg.map.tiles[index(n)].level
    const spot=[state().home!,...state().lands].flatMap(neighbors).filter(n=>level(n)>0&&!w.owners[key(n)]&&!w.homes[key(n)]&&!cfg.map.tiles[index(n)].cityId).sort((x,y)=>level(x)-level(y))[0]
    ready();call('march.start',{teamId:'1',...spot,action:'occupy'})
    advance(120_000)
   }
   marks.land??=minutes();break
  case 'scout':call('map.view',{...state().home,radius:3});{
    const spot=neighbors(state().home!).find(n=>cfg.map.tiles[index(n)].terrain!=='mountain')!
    call('march.start',{teamId:'1',...spot,action:'scout'});advance(120_000)}
   break
  case 'join':call('alliance.create',{name:'初旗'});marks.join=minutes();break
  case 'donate':call('alliance.donate',{});break
  case 'forgeCount':call('equip.forge',{recipeId:cfg.equipment[0].id});break
  case 'level':if(!state().stats.level)call('hero.levelup',{heroId:'h10'});break
  case 'train':call('troop.train',{troop:'bow',count:120});wait();break
  case 'research':call('tech.research',{techId:'tech1'});wait();break
  default:assert.fail(q.name)
  }
  call('quest.claim',{id:q.id})
 }
 console.log('出城、占地、入盟、六级（分钟）',marks,minutes())
 assert.equal(state().buildings.keep,6)
 assert.ok(marks.map<2&&marks.land<6&&marks.join<15&&minutes()<60)
})

import test from 'node:test'
import assert from 'node:assert/strict'
import {cfg} from '../src/config.ts'
import {setup,team} from './support.ts'

test('新城按顺序完成前四章，无资源等待，30 至 60 分钟进图',t=>{
 const {join,start,now,advance}=setup(t)
 const {call,state}=join('settler')
 const wait=()=>{
  const jobs=state().queues
  assert.ok(jobs.length)
  advance(Math.max(...jobs.map(j=>j.end))-now())
 }
 let actions=0
 const work=()=>{
  const p=state()
  const stage=Object.keys(p.stages).length
  if(stage<8&&p.stamina>=4&&p.buildings.keep>=2&&p.teams['1']?.troops.every(n=>n>220)){
   call('campaign.fight',{teamId:'1',stageId:'stage'+(stage+1)})
  }else if(p.heroes.h21.level<5*p.buildings.keep&&p.items.xp>=65*p.heroes.h21.level){
   call('hero.levelup',{heroId:'h21'})
  }else if(p.items.tokens)call('recruit.draw',{count:1})
  else return
  actions++
 }
 for(const q of cfg.quests.filter(q=>q.chapter<=4)){
  if(q.metric in state().buildings){
   while(state().buildings[q.metric]<q.target){
    call('city.upgrade',{building:q.metric})
    if(q.metric==='keep'&&q.target>=4){
     const end=state().queues[0].end
     while(now()+90_000<end){advance(90_000);work()}
    }
    wait()
   }
  }else switch(q.metric){
  case 'collect':call('city.collect');break
  case 'draw':call('recruit.draw',{count:1,free:true});break
  case 'team':call('team.save',team);break
  case 'stage':
   while((state().stats.stage??0)<q.target){
    const i=(state().stats.stage??0)+1
    assert.equal(call('campaign.fight',{teamId:'1',stageId:'stage'+i}).report.result,'win')
   }
   break
  case 'level':call('hero.levelup',{heroId:'h10'});break
  case 'train':call('troop.train',{troop:'bow',count:120});wait();break
  case 'research':call('tech.research',{techId:'tech1'});wait();break
  default:assert.fail(q.name)
  }
  call('quest.claim',{id:q.id})
 }
 const minutes=(now()-start)/60000
 assert.equal(state().buildings.keep,6)
 assert.ok(call('map.enter').spawn)
 console.log(`TIME_SCALE=1 • Level 6 and map entry: ${minutes.toFixed(2)} minutes, ${state().quests.length} quests, ${actions} side actions`)
 assert.ok(minutes>=30&&minutes<=60)
})

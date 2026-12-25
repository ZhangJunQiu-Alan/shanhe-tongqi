// 地利平衡：各战场上，纯一兵种之队对随机混编的胜率。用法：node scripts/grounds.ts [场数]
import {cfg} from '../src/core/config.ts'
import {army,battle,terrain,type Ground} from '../src/battle/battle.ts'
const N=Number(process.argv[2]??4000)
let seed=7
const roll=(n:number)=>((seed=(Math.imul(seed,1664525)+1013904223)>>>0)>>>8)%n
const draw=(pool:typeof cfg.heroes)=>{const out:string[]=[];while(out.length<3){const h=pool[roll(pool.length)].id;if(!out.includes(h))out.push(h)}return out}
const squad=(pool:typeof cfg.heroes)=>army({heroIds:draw(pool),formation:cfg.formations[roll(4)].id,troops:[1500,1500,1500],level:30})
// 名将池里各兵种强弱不一，故只看同一批对阵在平野与该地之差
function rate(ground:Ground,troop:string|null,side:number){
 seed=7;let win=0
 for(let i=0;i<N;i++){
  const mine=squad(troop?cfg.heroes.filter(h=>h.troop===troop):cfg.heroes),foe=squad(cfg.heroes),sides:[typeof mine,typeof foe]=side?[foe,mine]:[mine,foe]
  terrain(sides,ground)
  const r=battle(sides,i*7919).result
  win+=r==='draw'?.5:(r==='win')===!side?1:0
 }
 return win/N*100
}
const cols=[...cfg.troops.filter(t=>cfg.heroes.some(h=>h.troop===t.id)).map(t=>[t.name,t.id] as const),['混编',null] as const]
const base=cols.map(([,t])=>[0,1].map(s=>rate('plain',t,s)))
console.log('战场   攻/守胜率%（括号为较平野之差）')
for(const g of cfg.grounds.list)console.log(g.name.padEnd(3,'　'),cols.map(([n,t],i)=>n+[0,1].map(s=>{const x=rate(g.id as Ground,t,s),d=x-base[i][s];return `${x.toFixed(1)}(${d>=0?'+':''}${d.toFixed(1)})`}).join('/')).join('  '))

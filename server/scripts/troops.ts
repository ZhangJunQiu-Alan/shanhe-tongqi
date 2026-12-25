// 兵种体检：九种同级混编的胜率、各级差距、克制与战车的作用。用法：node scripts/troops.ts [每项场数]
import {cfg} from '../src/core/config.ts'
import {army,battle} from '../src/battle/battle.ts'
const N=Number(process.argv[2]??1500),ids=['shield','spear','horse','horsebow','bow','crossbow'],carts=['cart','ram','catapult']
let seed=7
const roll=(n:number)=>((seed=(Math.imul(seed,1664525)+1013904223)>>>0)>>>8)%n
const heroes=()=>{const out:string[]=[];while(out.length<3){const h=cfg.heroes[roll(cfg.heroes.length)];if(!out.includes(h.id))out.push(h.id)}return out}
const side=(arms:string[],rank=5,n=1500)=>army({heroIds:heroes(),arms,formation:cfg.formations[roll(4)].id,troops:[n,n,n],level:30,rank})
const any=()=>[0,1,2].map(()=>ids[roll(6)])
const duel=(a:()=>ReturnType<typeof side>,b:()=>ReturnType<typeof side>)=>{seed=7;let w=0;for(let i=0;i<N;i++){const x=a(),y=b(),r=battle(i%2?[y,x]:[x,y],i*7919).result;w+=r==='draw'?.5:(r==='win')===!(i%2)?1:0}return (w/N*100).toFixed(1).padStart(6)}
console.log('同级，队中带一支该兵种，对随机混编'),[...ids,...carts].forEach(t=>console.log(' ',cfg.troops.find(x=>x.id===t)!.name.padEnd(4,'　'),duel(()=>side([t,ids[roll(6)],ids[roll(6)]]),()=>side(any())),'  三支俱是',duel(()=>side([t,t,t]),()=>side(any()))))
console.log('步、骑、弓两两相对');for(const [a,b] of [['spear','horse'],['horse','bow'],['bow','spear']])console.log(' ',a,'对',b,duel(()=>side([a,a,a]),()=>side([b,b,b])))
console.log('高一级、二级、三级、九级对低级（同兵力）',...[1,2,3].map(k=>duel(()=>side(any(),4+k),()=>side(any(),4))),duel(()=>side(any(),10),()=>side(any(),1)))
console.log('T10 对 T1，敌兵 ×',...[1.5,2,2.5,3].map(k=>k+':'+duel(()=>side(any(),10),()=>side(any(),1,1500*k))))

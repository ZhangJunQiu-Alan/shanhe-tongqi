// 兵种进阶体检：阶差、分支与守军配阶前后的胜率。用法：node scripts/ranks.ts [每项场数]
import {byId,cfg,sum} from '../src/core/config.ts'
import {army,battle,type Army} from '../src/battle/battle.ts'
import {lineOf} from '../src/city/corps.ts'
const N=Number(process.argv[2]??600)
let seed=7
const roll=(n:number)=>((seed=(Math.imul(seed,1664525)+1013904223)>>>0)>>>8)%n
const draw=(pool:typeof cfg.heroes)=>{const out:string[]=[];while(out.length<3){const h=pool[roll(pool.length)].id;if(!out.includes(h))out.push(h)}return out}
type Side=ReturnType<typeof army>
// 直接在成军之后改阶与分支：shape(u) 返回该将的阶与支
type Shape=(u:Side[number])=>{rank:number,branch?:string}
const outfit=(units:Side,shape:Shape)=>units.map(u=>{
 const {rank,branch}=shape(u),k=(1+cfg.corps.step*(rank-1)/100)/(1+cfg.corps.step*(u.rank-1)/100),mods:Record<string,number>={...u.mods}
 const trait=(b:string|undefined)=>{if(b)for(const [m,v] of Object.entries(byId(lineOf(u.troop).branches,b).mods))mods[m]=(mods[m]??0)+v}
 trait(branch)
 const {speed=0,...rest}=mods
 return {...u,rank,branch,force:u.force*k,mind:u.mind*k,guard:u.guard*k,speed:u.speed*(1+speed/100),mods:rest} as Side[number]
})
const rate=(f:(i:number)=>[Side,Side],n=N)=>{let w=0;for(let i=0;i<n;i++){const r=battle(f(i),i*7919).result;w+=r==='win'?1:r==='draw'?.5:0}return w/n*100}
const mix=(n=1500)=>army({heroIds:draw(cfg.heroes),formation:cfg.formations[roll(4)].id,troops:[n,n,n],level:30})
const plain:Shape=()=>({rank:1})
// 己方每换一次先后手，免得阵次左右结果
const duel=(mine:()=>Side,foe:()=>Side)=>{seed=7;let w=0;for(let i=0;i<N*4;i++){const a=mine(),b=foe(),r=battle(i%2?[b,a]:[a,b],i*7919).result;w+=r==='draw'?.5:(r==='win')===!(i%2)?1:0}return w/N/4*100}
const f=(n:number)=>n.toFixed(1).padStart(5)
console.log('一、混编对混编，我方各阶（无分支）对一阶的胜率%，及须多少兵力方可匹敌')
for(const rank of [1,2,3,5,8])console.log(` ${rank}阶`,f(duel(()=>outfit(mix(),()=>({rank})),()=>mix())),...rank===8?[1.05,1.1,1.15,1.2,1.3].map(k=>` 敌兵×${k}:${f(duel(()=>outfit(mix(),()=>({rank})),()=>mix(Math.round(1500*k))))}`):[])
console.log('二、同为八阶，纯一支之队对混编（混编不带分支）的胜率%，括号为较不带分支之增')
for(const l of cfg.corps.lines){
 const pool=cfg.heroes.filter(h=>h.troop===l.id),mine=()=>army({heroIds:draw(pool),formation:cfg.formations[roll(4)].id,troops:[1500,1500,1500],level:30}),foe=()=>outfit(mix(),()=>({rank:8}))
 const base=duel(()=>outfit(mine(),()=>({rank:8})),foe)
 console.log(' '+byId(cfg.troops,l.id).name,f(base),...l.branches.map(b=>{const x=duel(()=>outfit(mine(),()=>({rank:8,branch:b.id})),foe);return `${b.name}${f(x)}(${(x-base).toFixed(1)})`}))
}
// 与关卡相称的城主：武将五倍主城等级，带兵满额。先求出改前恰为胜负各半所需的养成（四维加成），再在同一处看改后
const trios=[['h10','h21','h11'],['h2','h4','h5'],['h1','h6','h17'],['h28','h9','h30']]
const at=(keep:number)=>lineOf('shield').steps.filter(s=>s.keep<=keep).length
const lord=(keep:number,ids:string[],grown:number)=>{
 const n=byId(cfg.buildings,'keep').levels[keep-1].effect.unitCap!
 return army({heroIds:ids,formation:'wedge',troops:[n,n,n],level:Math.min(60,keep*5)},undefined,undefined,0,{force:grown,mind:grown,guard:grown})
}
const ranked=(rank:number):Shape=>u=>({rank,branch:rank<cfg.corps.split?undefined:'ab'[Number(u.heroId.slice(1))%2]})
const own:Shape=u=>({rank:u.rank})
function row(name:string,foes:Army[],keep:number,anchor?:number[]){
 const each=(mine:Shape,theirs:Shape,grown:number[],n=N)=>trios.map((ids,k)=>rate(i=>[outfit(lord(keep,ids,grown[k]),mine),outfit(army(foes[i%foes.length]),theirs)],n))
 let lo=trios.map(()=>-80),hi=trios.map(()=>400)
 for(let i=0;!anchor&&i<11;i++){const mid=lo.map((x,k)=>(x+hi[k])/2);each(plain,plain,mid,120).forEach((x,k)=>{if(x<50)lo[k]=mid[k];else hi[k]=mid[k]})}
 hi=anchor??hi
 const mean=(mine:Shape,theirs:Shape,more=0)=>f(sum(each(mine,theirs,hi.map(x=>x+more)))/trios.length),r=at(keep)
 console.log(' '+name.padEnd(5,'　'),`主城${String(keep).padStart(2)} 我${r}阶 敌${foes[0].rank}阶 养成${f(sum(hi)/hi.length)}%`,'改前',mean(plain,plain),' 按期',mean(ranked(r),own),' 落后一阶',mean(ranked(Math.max(1,r-1)),own),' 落后两阶',mean(ranked(Math.max(1,r-2)),own),' 从未进阶',mean(plain,own),' 从未进阶而养成多一成',mean(plain,own,10))
}
console.log('三、守军配阶前后的胜率%：取无品阶加成时胜负各半之处')
console.log('    第64关、名战12、百战台70层沿用微调兵力前的四队养成基准')
// 固定三处调整前的养成，避免兵力变动后重新拉回五成。
const anchors=[
 [57.109375,32.5,36.71875,41.40625],
 [-9.6875,-21.875,-17.1875,-16.015625],
 [58.046875,32.96875,38.359375,43.046875],
]
for(const g of cfg.map.guards)row(`${g.level}级野怪`,g.foes,[2,3,5,7,8,10,12,14][g.level-1])
for(const i of [1,8,16,24,32,40,48,56,64,72,80,88,96])row(`第${i}关`,[cfg.campaign[i-1].enemy],Math.min(20,Math.max(cfg.campaign[i-1].unlock,2)+1),i===64?anchors[0]:undefined)
for(const i of [1,6,12,18,24])row('名战'+i,[cfg.legends[i-1].enemy],cfg.legends[i-1].unlock,i===12?anchors[1]:undefined)
for(const i of [10,30,50,70,100])row(`台${i}层`,[cfg.tower.floors[i-1].enemy],Math.min(20,6+Math.round(i/7)),i===70?anchors[2]:undefined)
for(const id of ['c1','c4','c6','c17','c37']){const c=byId(cfg.map.cities,id);row(`${c.tier}档城`,c.waves,[8,9,12,15,18][c.tier-1])}

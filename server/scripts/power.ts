// 战力系数：随机对阵二十余万场，以逻辑回归求出四维、兵力、各类加成与每门战法在胜负中的分量，写入 shared/power.json。
// 用法：node scripts/power.ts fit [场数]   重新拟合（战法、武将或战斗规则改动之后）
//       node scripts/power.ts              只验证：战力比与胜率的对应
import {writeFileSync} from 'node:fs'
import {cfg,type Amounts} from '../src/core/config.ts'
import {army,battle,terrain,type Army,type Ground,type Side} from '../src/battle/battle.ts'
import {effect} from '../src/city/economy.ts'
import {forged} from '../src/heroes/gear.ts'
import {newHero,newPlayer,newRealm,type Player,type Team} from '../src/core/model.ts'
import {idle,odds,sidePower} from '../src/heroes/power.ts'

const MODS=['normal','skill','reduce','burn','heal','shield','morale','leech','first','thorns','dodge','counter'] as const
const TOP:Amounts={normal:40,skill:35,reduce:25,burn:50,heal:45,shield:30,morale:45,leech:20,first:35,thorns:10,dodge:12,counter:25}
let seed=20261225
const rnd=()=>((seed=(Math.imul(seed,1664525)+1013904223)>>>0)/4294967296)
const int=(a:number,b:number)=>a+Math.floor(rnd()*(b-a+1))
const normal=()=>Math.sqrt(-2*Math.log(rnd()+1e-9))*Math.cos(rnd()*6.283185)
const free=cfg.tactics.filter(t=>!t.exclusive)
// 一队随机的兵马：养成深浅不一，加成与战法各异
function squad(troops:number,rich:number):Side{
 const picked:typeof cfg.heroes=[]
 while(picked.length<3){const h=cfg.heroes[int(0,cfg.heroes.length-1)];if(!picked.some(x=>x.base===h.base))picked.push(h)}
 const base=2*int(0,Math.round(59*rich)),level=int(1,1+Math.round(9*rich)),pct=[0,1,2,3].map(()=>rnd()<.5?0:int(0,30)*rich)
 return picked.map(h=>{
  const growth=base+int(0,Math.round(60*rich)),stat=(k:'force'|'mind'|'guard'|'speed',i:number)=>Math.round((h[k]+growth+(rnd()<.4?int(0,100)*rich:0))*(100+pct[i])/100)
  const mods:Amounts={};for(const k of MODS)if(rnd()<.35)mods[k]=Math.round(rnd()*TOP[k])
  const known=[h.tacticId];for(let i=int(0,2);i;i--){const t=free[int(0,free.length-1)];if(!known.includes(t.id))known.push(t.id)}
  return {heroId:h.id,troop:h.troop,rank:1,mix:{},hp:1,troops:Math.max(20,Math.round(troops*(rnd()<.6?1:.5+rnd()*.7))),force:stat('force',0),mind:stat('mind',1),guard:stat('guard',2),speed:stat('speed',3),mods,skills:known.map(id=>({id,level:Math.max(1,level-int(0,2))}))}
 })
}
const crude=(s:Side)=>s.reduce((n,u)=>n+(u.troops+69)*Math.sqrt(Math.max(u.force,u.mind)*(80+u.guard)),0)
// 势均力敌的对阵最能分辨高下，故先粗调兵力使两边相近
function pair():[Side,Side]{
 for(;;){
  const t=Math.exp(Math.log(60)+rnd()*Math.log(40)),rich=rnd(),a=squad(t,rich),b=squad(t,Math.min(1,Math.max(0,rich+normal()*.2)))
  const f=crude(a)/crude(b)*Math.exp(normal()*.25)
  if(f<.35||f>2.8)continue
  for(const u of b)u.troops=Math.max(20,Math.round(u.troops*f))
  return rnd()<.5?[a,b]:[b,a]
 }
}
export function heroWinRate(id:string,samples=320){
 let score=0,n=0,seed=19867
 const pick=()=>cfg.heroes[((seed=(Math.imul(seed,1664525)+1013904223)>>>0)>>>8)%cfg.heroes.length].id
 for(let i=0;i<samples;i++){
  const a=[id,pick(),pick()],b=[pick(),pick(),pick()]
  if(new Set([...a,...b]).size<6)continue
  if(Math.floor(i/3)%3===0)a.push(a.shift()!)
  if(Math.floor(i/3)%3===1)a.unshift(a.pop()!)
  const level=[5,30,60][i%3],troops=[1500,1500,1500],formation=cfg.formations[i%4].id
  const [x,y]=[a,b].map(heroIds=>army({heroIds,formation,troops,level}))
  const result=battle(i%2?[y,x]:[x,y],i*7919).result
  score+=result==='draw'?.5:(result==='win')!==Boolean(i%2)?1:0;n++
 }
 return score/n
}
const won=(r:string)=>r==='win'?1:r==='loss'?0:.5
export function fit(n:number, log=false){
 seed=20261225
 const names=['troops','main','minor','guard','speed','training',...MODS,...cfg.tactics.map(t=>t.id)],at=new Map(names.map((k,i)=>[k,i])),skills=new Map(cfg.tactics.map(t=>[t.id,t]))
 const feats=(u:Side[number])=>{
  const x:[number,number][]=[[0,Math.log(u.troops+cfg.power.reserve)],[1,Math.log(Math.max(u.force,u.mind))],[2,Math.log(Math.min(u.force,u.mind))],[3,Math.log(80+u.guard)],[4,Math.log(u.speed)]]
  for(const [k,v] of Object.entries(u.mods))if(!idle(u,k))x.push([at.get(k)!,v/100])
  for(const s of u.skills){
   const t=skills.get(s.id)!,growth=(s.level-1)*t.growth/100
   x.push([at.get(s.id)!,t.exclusive?1:1+growth])
   if(t.exclusive&&growth)x.push([at.get('training')!,growth])
  }
  return x
 }
 const data=Array.from({length:n},()=>{const s=pair();return {x:s.map(side=>side.map(feats)),y:won(battle(s,int(0,2**31)).result)}})
 const w:number[]=names.map((_,i)=>i===0||i===1?1:i===3?.8:i<5?.05:i<6+MODS.length?.5:.1),m=w.map(()=>0),v=w.map(()=>0);let k=8,mk=0,vk=0,bias=0,step=0
 for(let epoch=0;epoch<14;epoch++){
  const lr=.012*.72**epoch
  let loss=0
  for(let i=0;i<n;i+=64){
   const g=w.map(()=>0);let gk=0,gb=0
   for(const d of data.slice(i,i+64)){
    const s=d.x.map(side=>{const l=side.map(u=>Math.exp(u.reduce((n,[j,x])=>n+w[j]*x,0))),t=l[0]+l[1]+l[2];return {l,t}})
    const diff=Math.log(s[0].t/s[1].t),p=1/(1+Math.exp(-k*diff-bias)),e=p-d.y
    loss-=d.y*Math.log(p+1e-9)+(1-d.y)*Math.log(1-p+1e-9)
    gk+=e*diff;gb+=e
    d.x.forEach((side,q)=>side.forEach((u,r)=>{const c=e*k*(q?-1:1)*s[q].l[r]/s[q].t;for(const [j,x] of u)g[j]+=c*x}))
   }
   step++
   const adam=(g:number,m:number,v:number)=>{const a=.9*m+.1*g,b=.999*v+.001*g*g;return [a,b,lr*(a/(1-.9**step))/(Math.sqrt(b/(1-.999**step))+1e-8)]}
   // 兵力一项定为一次方，其余相对于它
   for(let j=1;j<w.length;j++){const [a,b,d]=adam(g[j]/64,m[j],v[j]);m[j]=a;v[j]=b;w[j]=Math.max(j===5||j>=6+MODS.length?.004:0,w[j]-d)}
   {const [a,b,d]=adam(gk/64,mk,vk);mk=a;vk=b;k-=d*30}
   bias-=lr*gb/64
  }
  if(log)console.log('第',epoch+1,'轮 损失',(loss/n).toFixed(4),'斜率',k.toFixed(2),'先手',bias.toFixed(3))
 }
 const r=(x:number)=>Math.round(x*1e4)/1e4,c=(k:string)=>r(w[at.get(k)!])
 return {...cfg.power,slope:r(k),training:c('training'),stats:Object.fromEntries(names.slice(1,5).map(k=>[k,c(k)])),mods:Object.fromEntries(MODS.map(k=>[k,c(k)])),tactics:Object.fromEntries(cfg.tactics.map(t=>[t.id,c(t.id)]))}
}
if(import.meta.main&&process.argv[2]==='fit'){
 const made=fit(Number(process.argv[3]??250000),true)
 Object.assign(cfg.power,made)
 writeFileSync(new URL('../../shared/power.json',import.meta.url),JSON.stringify(made,null,1)+'\n')
 console.log(made.stats,made.mods)
}
// ---- 验证：真实养成的队伍（建筑、科技、装备、天赋、羁绊俱全），对阵玩家与各处守军，战场随机 ----
export function grown(depth:number):{p:Player,team:Team}{
 const p=newPlayer(realm,0),keep=Math.max(1,Math.round(depth*20)),near=(n:number)=>Math.max(0,Math.round(n*depth*(.6+rnd()*.5)))
 for(const b in p.buildings)p.buildings[b]=keep
 p.techs=cfg.techs.filter(t=>t.level<=keep&&rnd()<.8).map(t=>t.id)
 const ids:string[]=[],bases=new Set<string>()
 while(ids.length<3){const h=cfg.heroes[int(0,cfg.heroes.length-1)];if(!bases.has(h.base)){bases.add(h.base);ids.push(h.id)}}
 for(const id of ids){
  const h=p.heroes[id]=newHero();h.level=Math.min(60,Math.max(1,near(60)));h.stars=int(0,Math.round(5*depth));h.cultivation=near(100)
  for(let i=0;i<4;i++)if(rnd()<depth*1.2){
   const pool=cfg.equipment.filter(e=>e.slot===i&&e.level<=keep),g=forged(pool[int(0,pool.length-1)].id);g.level=Math.min(15,near(15));p.equipment.push(g);h.equipment[i]=g.id
  }
  for(let i=int(0,2);i;i--){const t=free[int(0,free.length-1)].id;if(!h.skills.includes(t))h.skills.push(t);p.tactics[t]=1+Math.min(9,near(9))}
  p.tactics[cfg.heroes.find(x=>x.id===id)!.tacticId]=1+Math.min(9,near(9))
  for(let n=Math.floor(h.level/5);n;n--){const t=cfg.talents[int(0,2)];h.talents[t.id]=Math.min(5,(h.talents[t.id]??0)+1)}
 }
 const cap=effect(p,'keep').unitCap,reach=Math.max(1,Math.min(10,1+near(9)))
 const arms=(h:string[])=>h.map(x=>{const camp=cfg.camps.find(c=>c.troops.includes(cfg.heroes.find(y=>y.id===x)!.troop))!;return rnd()<.8?camp.troops[int(0,1)]:cfg.camps[int(0,2)].troops[int(0,1)]})
 const mixes=()=>[0,1,2].map(()=>({[reach]:cap}))
 return {p,team:{teamId:'1',heroIds:ids,formation:cfg.formations[int(0,3)].id,arms:arms(ids),mix:mixes(),troops:[cap,cap,cap]}}
}
const realm=newRealm(0,1);realm.season=6
const foes:Army[]=[...cfg.map.guards.flatMap(g=>g.foes),...cfg.campaign.map(x=>x.enemy),...cfg.tower.floors.map(x=>x.enemy),...cfg.legends.map(x=>x.enemy),...cfg.map.cities.flatMap(c=>c.waves)]
export function survey(n:number,kind:'pvp'|'pve'){
 const rows:{r:number,y:number}[]=[],E=cfg.power.exponent
 while(rows.length<n){
  const a=grown(.08+rnd()*.92),mine=army(a.team,realm,a.p),b=kind==='pvp'?grown(Math.min(1,Math.max(.08,a.p.buildings.keep/20+normal()*.12))):null
  const foe=b?army(b.team,realm,b.p):army(foes[int(0,foes.length-1)])
  // 调我方兵力，使两边战力相近；相差悬殊者不必打
  const f=(sidePower(foe)/sidePower(mine)*Math.exp(normal()*.45))**(1/E)
  if(f>1.6||f<.25)continue
  for(const u of mine)u.troops=Math.round(u.troops*f)
  const r=sidePower(mine)/sidePower(foe),sides:[Side,Side]=rnd()<.5?[mine,foe]:[foe,mine],flip=sides[0]!==mine
  terrain(sides,cfg.grounds.list[int(0,cfg.grounds.list.length-1)].id as Ground)
  const y=won(battle(sides,int(0,2**31)).result);rows.push({r,y:flip?1-y:y})
 }
 return rows
}
export function digest(rows:{r:number,y:number}[]){
 const mean=(a:number[])=>a.reduce((n,x)=>n+x,0)/a.length
 // 高者胜率、判别力（随机取一胜一负，胜者战力比更高的概率）、实测斜率
 const high=mean(rows.map(x=>x.r>=1?x.y:1-x.y)),win=rows.filter(x=>x.y===1),lose=rows.filter(x=>x.y===0)
 let auc=0;for(let i=0;i<20000;i++){const a=win[int(0,win.length-1)].r,b=lose[int(0,lose.length-1)].r;auc+=a>b?1:a===b?.5:0}
 let k=5;for(let i=0;i<60;i++){let g=0,h=0;for(const x of rows){const l=Math.log(x.r),p=1/(1+Math.exp(-k*l));g+=(p-x.y)*l;h+=p*(1-p)*l*l}k-=g/h}
 const edges=[0,.6,.7,.8,.9,.97,1.03,1.1,1.2,1.3,1.5,1.8,9]
 return {high,auc:auc/20000,slope:k,bins:edges.slice(1).map((hi,i)=>{const b=rows.filter(x=>x.r>=edges[i]&&x.r<hi);return {from:edges[i],to:hi,n:b.length,rate:b.length?mean(b.map(x=>x.y)):NaN,want:b.length?mean(b.map(x=>odds(x.r))):NaN}})}
}
if(import.meta.main)for(const kind of ['pvp','pve'] as const){
 const d=digest(survey(20000,kind))
 console.log(kind,'高者胜率',d.high.toFixed(3),'判别力',d.auc.toFixed(3),'实测斜率',d.slope.toFixed(2),'预期',(cfg.power.slope/cfg.power.exponent).toFixed(2))
 for(const b of d.bins)console.log(`  ${b.from}–${b.to}`.padEnd(12),String(b.n).padStart(6),'场  实测',(b.rate*100).toFixed(1).padStart(5)+'%  预计',(b.want*100).toFixed(1)+'%')
}

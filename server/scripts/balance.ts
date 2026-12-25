// node scripts/balance.ts [迭代次数] [拟合场数]：平衡名册、重新拟合、导出配置
import {readFileSync,writeFileSync} from 'node:fs'
import {execFileSync} from 'node:child_process'
import {fileURLToPath} from 'node:url'
const path=new URL('./heroes.ts',import.meta.url),source=readFileSync(path,'utf8')
const start=source.indexOf('export const roster=`')+'export const roster=`'.length,end=source.indexOf('`',start)
const rows=source.slice(start,end).split('\n').map(l=>l.split('|'))
const cli=(file:string)=>execFileSync(process.execPath,[fileURLToPath(new URL(file,import.meta.url))],{stdio:'inherit'})
const rounds=Number(process.argv[2]??5),games=Number(process.argv[3]??110000)
if(!Number.isInteger(rounds)||rounds<1||!Number.isInteger(games)||games<50000)throw new Error('用法：node scripts/balance.ts [迭代次数] [拟合场数 ≥ 50000]')
cli('./catalog.ts')
const {byId,cfg}=await import('../src/core/config.ts')
const {merit}=await import('../src/heroes/power.ts')
const {fit,heroWinRate}=await import('./power.ts')
const tiers=['良','优','绝','天','神'],stats=['force','mind','guard','speed'] as const
const roster=cfg.heroes.map((h,i)=>({h,t:byId(cfg.tactics,h.tacticId),r:rows[i],main:h.force>h.mind?'force' as const:'mind' as const}))
const step=Math.log(1.1)/cfg.power.exponent,clamp=(n:number,lo:number,hi:number)=>Math.min(hi,Math.max(lo,n))
const middle=(nums:number[])=>{const a=[...nums].sort((a,b)=>a-b);return (a[Math.floor((a.length-1)/2)]+a[Math.floor(a.length/2)])/2}
const builds=[[0,1],[58,1],[148,1],[248,1]]
const rating=({h,t}:typeof roster[number],[growth,level]:number[])=>Math.log(merit({...h,heroId:h.id,troops:1500,rank:1,mix:{1:1500},hp:1,mods:{},skills:[{id:t.id,level}],force:h.force+growth,mind:h.mind+growth,guard:h.guard+growth,speed:h.speed+growth}))
const tier=(h:typeof cfg.heroes[number])=>tiers.indexOf(h.quality)
const offsets=()=>builds.map(b=>middle(roster.map(x=>rating(x,b)-tier(x.h)*step)))
// 只调真实四维，保留主副属性排序；对初始、中期和满养成的误差共同求解。
function place(x:typeof roster[number],centers:number[]){
 const {h,main}=x,minor=main==='mind'?'force':'mind',initial=stats.map(k=>h[k])
 const loss=()=>builds.reduce((n,b,i)=>n+(i===0||i===3?2:1)*(rating(x,b)-centers[i]-tier(h)*step)**2,0)+stats.reduce((n,k,i)=>n+((h[k]-initial[i])*.00008)**2,0)
 let best=loss()
 for(const delta of [12,6,3,1])for(let pass=0;pass<6;pass++){
  let changed=false
  for(const key of [main,'guard','speed',minor] as const){
   const old=h[key]
   for(const d of [-delta,delta]){
    h[key]=clamp(old+d,key===minor?35:50,key===main?115:108)
    const gap=Math.min(5,initial[stats.indexOf(main)]-initial[stats.indexOf(minor)])
    const cost=h[main]>=h[minor]+gap?loss():Infinity
    if(cost<best){best=cost;changed=true;break}
    h[key]=old
   }
  }
  if(!changed)break
 }
}
function adjust(x:typeof roster[number],factor:number){
 const {t}=x
 if(t.power)t.power=clamp(Math.round(t.power*factor),12,245)
 for(const f of t.fx)if(f.value){
  const max=['shield','heal'].includes(f.type)?135:f.type==='morale'?35:60
  f.value=Math.sign(f.value)*clamp(Math.round(Math.abs(f.value)*factor),1,max)
 }
}
const goal=[.45,.50,.57,.65,.72]
const bands=(b:number[])=>tiers.map((_,i)=>{
 const a=roster.filter(x=>tier(x.h)===i).map(x=>Math.exp(cfg.power.exponent*rating(x,b)))
 return {low:Math.min(...a),mid:middle(a),high:Math.max(...a)}
})
const miss=()=>{
 const distance=(n:number,lo:number,hi:number)=>Math.max(0,lo-n,n-hi)
 return builds.reduce((n,b)=>n+bands(b).reduce((penalty,x,i,g)=>penalty
  +distance(x.high/x.low,1,1.105)+(i?distance(x.mid/g[i-1].mid,1.08,1.12)+Math.max(0,1.001*g[i-1].high/x.low-1):0),0),0)
}
let rates=roster.map(({h})=>heroWinRate(h.id))
let best=Infinity,saved:undefined|{power:typeof cfg.power,heroes:typeof cfg.heroes,tactics:typeof cfg.tactics}
for(let k=0;k<=rounds;k++){
 const quality=miss(),wins=rates.reduce((n,v,i)=>n+(v-goal[tier(roster[i].h)])**2,0)/rates.length
 const score=(quality>0?1+quality:0)+wins
 if(score<best&&roster.every(({t})=>cfg.power.tactics[t.id]>0)){
  best=score;saved=structuredClone({power:cfg.power,heroes:cfg.heroes,tactics:roster.map(x=>x.t)})
 }
 if(k===rounds)break
 const centers=offsets()
 roster.forEach((x,i)=>{
  const powerGap=centers[3]+tier(x.h)*step-rating(x,builds[3]),winGap=goal[tier(x.h)]-rates[i]
  adjust(x,Math.exp(clamp(22*powerGap+1.4*winGap,-.45,.45)))
 })
 Object.assign(cfg.power,fit(games))
 const fitted=offsets()
 for(const x of roster)place(x,fitted)
 rates=roster.map(({h})=>heroWinRate(h.id))
 console.log('平衡',k+1,'分品胜率',tiers.map((_,i)=>middle(rates.filter((_,j)=>tier(roster[j].h)===i)).toFixed(3)).join(' '))
}
if(!saved)throw new Error('未获得有效拟合')
Object.assign(cfg.power,saved.power)
roster.forEach(({h,t},i)=>{Object.assign(h,saved.heroes[i]);Object.assign(t,saved.tactics[i])})
for(const b of builds)console.log('养成',b.join('/'),bands(b).map(x=>Object.values(x).map(n=>n.toFixed(1)).join('/')).join('  '))
if(miss()>0)throw new Error('战力区间未收敛，请增加迭代次数')
for(const {h,t,r} of roster){
 stats.forEach((key,i)=>r[5+i]=String(h[key]));r[12]=String(t.power)
 let i=0
 r[14]=r[14].split(' ').map(s=>{
  if(!s||s.startsWith('if:'))return s
  const f=t.fx[i++],a=s.split(':');if(f.value)a[2]=String(f.value);return a.join(':')
 }).join(' ')
}
writeFileSync(path,source.slice(0,start)+rows.map(r=>r.join('|')).join('\n')+source.slice(end))
writeFileSync(new URL('../../shared/power.json',import.meta.url),JSON.stringify(cfg.power,null,1)+'\n')
cli('./catalog.ts')

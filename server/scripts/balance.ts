// 武将平衡：以胜率反推专属战法强度与四维，写回 heroes.ts。用法：node scripts/balance.ts [轮数]
import {readFileSync,writeFileSync} from 'node:fs'
import {byId,cfg} from '../src/config.ts'
import {army,battle} from '../src/battle.ts'
const goal={良:.4,优:.51,绝:.6,天:.67,神:.71} as Record<string,number>,slack=.04
const rate=(id:string)=>{
 let wins=0,n=0
 const mates=cfg.heroes.filter(h=>h.id!==id)
 for(let i=0;i<400;i++){
  const pick=(k:number)=>mates[(i*k+k)%mates.length].id
  const a=[id,pick(5),pick(11)],b=[pick(7),pick(13),pick(17)]
  if(new Set(a).size<3||new Set(b).size<3)continue
  const [x,y]=[a,b].map(heroIds=>army({heroIds,formation:'square',troops:[1500,1500,1500],level:30}))
  // 先后手各打一半，免得阵次左右结果
  n++;if(i%2?battle([x,y],i*7919).result==='win':battle([y,x],i*7919).result==='loss')wins++
 }
 return wins/n
}
const base=new Map(cfg.heroes.map(h=>[h.id,{...h,power:byId(cfg.tactics,h.tacticId).power}]))
for(let k=0;k<Number(process.argv[2]??8);k++){
 const rates=cfg.heroes.map(h=>rate(h.id))
 cfg.heroes.forEach((h,i)=>{
  const off=rates[i]-goal[h.quality]
  if(Math.abs(off)<slack)return
  const s=byId(cfg.tactics,h.tacticId),b=base.get(h.id)!,main=h.force>h.mind?'force':'mind'
  const move=off-Math.sign(off)*slack*.6
  if(s.power)s.power=Math.round(Math.max(b.power*.65,Math.min(b.power*1.5,s.power*(1-move*.7)))/5)*5
  for(const key of [main,'guard'] as const)h[key]=Math.round(Math.max(b[key]-12,Math.min(b[key]+12,h[key]-move*22)))
 })
 console.log(k,'最高',Math.max(...rates).toFixed(2),'最低',Math.min(...rates).toFixed(2))
}
const path=new URL('./heroes.ts',import.meta.url),text=readFileSync(path,'utf8').split('\n')
for(const h of cfg.heroes){
 const i=text.findIndex(l=>l.replace('export const roster=`','').startsWith(h.name+'|')&&l.split('|').length>12),r=text[i].split('|')
 r[5]=String(h.force);r[6]=String(h.mind);r[7]=String(h.guard);r[8]=String(h.speed);r[12]=String(byId(cfg.tactics,h.tacticId).power)
 text[i]=r.join('|')
}
writeFileSync(path,text.join('\n'))

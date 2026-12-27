// 世界BOSS与同盟狩猎的强度估算：以主城 8、14、20 级的典型白板编队（不计星级、装备、科技），按现行配置推演。
// 用法：node scripts/prey.ts [每项场数]。BOSS 列每次攻击的平均伤害与击杀所需次数；狩猎列单队打掉的兵力、自损与击杀约需几队
import {cfg,sum} from '../src/core/config.ts'
import {army,battle,type Army} from '../src/battle/battle.ts'
const N=Number(process.argv[2]??200),B=cfg.alliance.boss,H=cfg.alliance.hunt
const rank=(keep:number)=>cfg.camps[0].gates.filter(g=>g.level<=keep).length
const squads=[[8,30,'h19 h20 h3','shield spear bow'],[14,45,'h5 h12 h8','spear horse bow'],[20,60,'h1 h6 h7','horse horse bow']] as const
const mine=([keep,level,heroes,arms]:typeof squads[number]):Army=>({heroIds:heroes.split(' '),arms:arms.split(' '),formation:'wedge',troops:[0,1,2].map(()=>280+100*keep),level,rank:rank(keep)})
const copy=(x:Army)=>({...x,troops:[...x.troops]})
function attack(foe:Army,me:Army){
 let dealt=0
 for(let i=0;i<N;i++){
  const a=copy(me),b=copy(foe)
  for(let k=0;k<B.bouts&&sum(a.troops)&&sum(b.troops);k++){const r=battle([army(a),army(b)]);a.troops=a.troops.map((x,j)=>x-r.losses[j].lost);const l=r.losses.slice(3).map(x=>x.lost);dealt+=sum(l);b.troops=b.troops.map((x,j)=>x-l[j])}
 }
 return dealt/N
}
function chase(waves:Army[],me:Army){
 let dealt=0,lost=0
 for(let i=0;i<N;i++){
  const a=copy(me),ws=waves.map(copy)
  for(const w of ws){let won=false;for(let k=0;k<3;k++){const r=battle([army(a),army(w)]);a.troops=a.troops.map((x,j)=>x-r.losses[j].lost);const l=r.losses.slice(3).map(x=>x.lost);dealt+=sum(l);w.troops=w.troops.map((x,j)=>x-l[j]);won=r.result==='win';if(r.result!=='draw'||!sum(a.troops)||!sum(w.troops))break}if(!won||!sum(a.troops))break}
  lost+=sum(me.troops)-sum(a.troops)
 }
 return [dealt/N,lost/N]
}
for(const x of B.list){
 console.log(`${x.name}（${x.spot}）血量 ${x.hp}`)
 for(const s of squads){const n=attack(x.foe,mine(s));console.log(`  主城${s[0]}：每次 ${Math.round(n)}，独力约需 ${Math.ceil(x.hp/Math.max(1,n))} 次`)}
}
for(const t of H.tiers)for(const k of H.kinds){
 const waves=t.waves.map(w=>({heroIds:k.heroIds,arms:k.arms,formation:'square',level:w.level,rank:w.rank,troops:[w.troops,w.troops,w.troops]})),hp=sum(waves.flatMap(w=>w.troops))
 console.log(`${t.name}·${k.name} 兵力 ${hp}`)
 for(const s of squads){const [n,lost]=chase(waves,mine(s));console.log(`  主城${s[0]}：打掉 ${Math.round(n)}，自损 ${Math.round(lost)}，约需 ${Math.ceil(hp/Math.max(1,n))} 队`)}
}

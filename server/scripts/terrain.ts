// 天下舆图：四角为出生州，四边为中州，正中为王畿；越近中原地越肥、守军越强。
import {N,index,neighbors,point} from '../src/hex.ts'

export const birth=[1,9,3,7]
const mid=N/2,resources=['food','wood','stone','iron']
export function chart(seed:number,cities:{id:string,q:number,r:number,tier:number}[]){
  const rand=()=>(seed=(Math.imul(seed,1664525)+1013904223)>>>0)/4294967296
  // 平滑噪声，取值 0-1
  const noise=(scale:number)=>{
    const w=Math.ceil(N/scale)+2,grid=Array.from({length:w*w},rand)
    const ease=(t:number)=>t*t*(3-2*t)
    return (x:number,y:number)=>{
      const i=Math.floor(x/scale),j=Math.floor(y/scale),u=ease(x/scale-i),v=ease(y/scale-j)
      const top=grid[j*w+i]*(1-u)+grid[j*w+i+1]*u,low=grid[(j+1)*w+i]*(1-u)+grid[(j+1)*w+i+1]*u
      return top*(1-v)+low*v
    }
  }
  const warpX=noise(9),warpY=noise(9),ridge=noise(6),wood=noise(6),rich=noise(5),kindA=noise(4),kindB=noise(4)
  const cell=(i:number)=>({x:i%N,y:Math.floor(i/N)})
  const all=Array.from({length:N*N},(_,i)=>i)
  const near=all.map(i=>neighbors(point(i)).map(index))
  const third=(v:number)=>Math.max(0,Math.min(2,Math.floor(v*3/N)))
  const region=all.map(i=>{
    const {x,y}=cell(i)
    return 1+third(x+9*(warpX(x,y)-.5))+3*third(y+9*(warpY(x,y)-.5))
  })
  const town=new Map(cities.map(c=>[index(c),c.id]))
  const open=new Set([...town.keys()].flatMap(i=>[i,...near[i]]))
  const river=(x:number,y:number)=>Math.abs(x-72-18*Math.sin(y/13))<1.2||Math.abs(y-81-12*Math.sin(x/15))<1
  const border=(i:number)=>near[i].some(j=>region[j]>region[i])
  const terrain=all.map(i=>{
    const {x,y}=cell(i)
    if(town.has(i))return 'pass'
    if(border(i))return 'mountain'
    if(open.has(i))return 'plain'
    if(river(x,y))return 'river'
    if(Math.abs(ridge(x,y)-.5)<.012||rand()<.012)return 'mountain'
    return wood(x,y)>.66?'forest':'plain'
  })
  // 相邻两州之间设两处关隘，此外皆为绝壁。关隘有守军，可由同盟占据
  const edges=new Map<string,number[]>(),gates:{q:number,r:number,between:[number,number]}[]=[]
  for(const i of all)if(border(i)&&!town.has(i)){
    const inside=near[i].some(j=>region[j]===region[i]&&terrain[j]!=='mountain')
    for(const to of new Set(near[i].filter(j=>region[j]>region[i]&&terrain[j]!=='mountain').map(j=>region[j]))){
      if(inside){const k=region[i]+'-'+to;edges.set(k,[...edges.get(k)??[],i])}
    }
  }
  for(const [k,list] of edges){
    const [a,b]=k.split('-').map(Number)
    // 只有相邻的州设关，斜对角不直通
    if(Math.abs(a-b)!==3&&(b-a!==1||a%3===0))continue
    for(const f of [.27,.73]){const i=list[Math.floor(list.length*f)];terrain[i]='pass';gates.push({...point(i),between:[a,b]})}
  }
  // 走不到的死角并入群山
  const seen=new Set([index(cities.find(c=>c.tier===5)??cities[0])]),queue=[...seen]
  for(const i of queue)for(const j of near[i])if(!seen.has(j)&&terrain[j]!=='mountain'){seen.add(j);queue.push(j)}
  for(const i of all)if(!seen.has(i))terrain[i]='mountain'
  const keep=new Set(gates.map(index)),ring=new Map(cities.flatMap(c=>near[index(c)].map(i=>[i,c] as const)))
  const stock:Record<string,number[]>={}
  const tiles=all.map(i=>{
    const suburb=ring.get(i),{x,y}=cell(i),far=Math.hypot(x-mid,y-mid)
    const level=terrain[i]==='mountain'||town.has(i)||keep.has(i)?0:suburb?Math.min(8,suburb.tier+2):
      Math.max(1,Math.min(8,Math.round(8.4-far*.092+(rich(x,y)-.5)*2.6+(rand()-.5)*1.1)))
    // 林地产木；其余半数成片分布，半数补给本州同级最缺的一种，保证各州公平
    const count=stock[region[i]+'-'+level]??=[0,0,0,0]
    const type=terrain[i]==='forest'?1:rand()<.5?(kindA(x,y)>.5?2:0)+(kindB(x,y)>.5?1:0):count.indexOf(Math.min(...count))
    if(level&&!suburb)count[type]++
    return {...point(i),region:region[i],terrain:terrain[i],level,resource:level?suburb?'coin':resources[type]:null,cityId:town.get(i)??null as string|null,...(suburb&&level?{suburb:suburb.id}:{})}
  })
  // 物产成片：同州同级之间两两对调，各州各级的四种数目分毫不动。依山多石铁，近水多粟，林边伐木
  const slots=all.filter(i=>terrain[i]!=='forest'&&tiles[i].level&&!tiles[i].suburb)
  const what=all.map(i=>terrain[i]==='forest'?1:tiles[i].resource&&tiles[i].resource!=='coin'?resources.indexOf(tiles[i].resource!):-1)
  const lure=all.map(i=>{
    const by=(kind:string)=>near[i].filter(j=>terrain[j]===kind).length,hill=by('mountain'),wet=by('river')
    return [wet*.5-hill*.5,by('forest')*.15,hill*.5-wet*.4,hill*.5-wet*.4]
  })
  const peers=new Map<string,number[]>()
  for(const i of slots){const k=region[i]+'-'+tiles[i].level;peers.set(k,[...peers.get(k)??[],i])}
  // 先按疏密不一的中心分片，再逐步降温磨合边缘
  let dice=20877
  const roll=()=>(dice=(Math.imul(dice,1664525)+1013904223)>>>0)/4294967296
  const seeds=all.filter(()=>roll()<.045).map(i=>({...cell(i),kind:Math.floor(roll()*4)}))
  const patch=all.map(i=>{const {x,y}=cell(i);return seeds.reduce((a,b)=>Math.hypot(a.x-x,a.y-y)<=Math.hypot(b.x-x,b.y-y)?a:b).kind})
  const pull=(i:number,k:number,not:number)=>near[i].reduce((n,j)=>n+(j!==not&&what[j]===k?1:0),0)+lure[i][k]+(patch[i]===k?1.6:0)
  const rounds=140
  for(let n=0;n<rounds;n++)for(const i of slots){
    const list=peers.get(region[i]+'-'+tiles[i].level)!,j=list[Math.floor(roll()*list.length)],a=what[i],b=what[j],luck=roll()
    if(a===b)continue
    const gain=pull(i,b,j)+pull(j,a,i)-pull(i,a,j)-pull(j,b,i)
    if(gain>0||luck<Math.exp(gain/(.9*(1-n/rounds)+.01))){what[i]=b;what[j]=a}
  }
  for(const i of slots)tiles[i].resource=resources[what[i]]
  // 官道：每座城池通往更靠近中原的邻城，已有道路优先复用
  const paved=new Set<number>(),spots=[...town.keys()],heart=(i:number)=>Math.hypot(cell(i).x-mid,cell(i).y-mid)
  const roads=spots.sort((a,b)=>heart(a)-heart(b)).slice(1).map((from,n)=>{
    const goals=new Set(spots.slice(0,n+1))
    const cost=new Map([[from,0]]),prev=new Map<number,number>(),todo=new Set([from])
    let end=-1
    while(todo.size){
      let i=-1
      for(const j of todo)if(i<0||cost.get(j)!<cost.get(i)!)i=j
      todo.delete(i)
      if(goals.has(i)||(paved.has(i)&&i!==from)){end=i;break}
      for(const j of near[i]){
        if(terrain[j]==='mountain')continue
        const c=cost.get(i)!+({plain:1,pass:1,forest:1.8,river:2.6} as Record<string,number>)[terrain[j]]
        if(c<(cost.get(j)??Infinity)){cost.set(j,c);prev.set(j,i);todo.add(j)}
      }
    }
    const path=[end]
    while(path[0]!==from)path.unshift(prev.get(path[0])!)
    for(const i of path)paved.add(i)
    return path.map(i=>{const p=point(i);return [p.q,p.r]})
  })
  return {tiles:tiles as (typeof tiles[number]&{suburb?:string})[],roads,gates}
}

import {N,index} from '../src/core/hex.ts'

export const birth=[1,9,3,7]
// 沿用旧舆图的关隘编号和位置。
export const gates=[2048,5198,1846,5149,6964,7442,7211,7806,7452,7498,9347,13250,9552,12851,14767,15086,14882,15306,14828,15269,16900,20201,17299,20449]
export const gateTiers=[2,2,2,2,3,3,2,2,2,2,3,3,3,3,3,3,2,2,2,2,2,2,2,2]
const mid=(N-1)/2
export const ring=(x:number,y:number)=>8-Math.floor(8*Math.max(Math.abs(x-mid),Math.abs(y-mid))/(mid+1))
export function chart(seed:number,cities:{id:string,q:number,r:number}[]){
 const rand=()=>(seed=(Math.imul(seed,1664525)+1013904223)>>>0)/4294967296
 const noise=(scale:number)=>{
  const w=Math.ceil(N/scale)+2,grid=Array.from({length:w*w},rand)
  const ease=(t:number)=>t*t*(3-2*t)
  return (x:number,y:number)=>{
   const i=Math.floor(x/scale),j=Math.floor(y/scale),u=ease(x/scale-i),v=ease(y/scale-j)
   const top=grid[j*w+i]*(1-u)+grid[j*w+i+1]*u,low=grid[(j+1)*w+i]*(1-u)+grid[(j+1)*w+i+1]*u
   return top*(1-v)+low*v
  }
 }
 const warpX=noise(9),warpY=noise(9),ridge=noise(6),wood=noise(6)
 const third=(v:number)=>Math.max(0,Math.min(2,Math.floor(v*3/N)))
 const town=new Map(cities.map(c=>[index(c),c.id]))
 const river=(x:number,y:number)=>Math.abs(x-72-18*Math.sin(y/13))<1.2||Math.abs(y-81-12*Math.sin(x/15))<1
 return Array.from({length:N*N},(_,i)=>{
  const x=i%N,y=Math.floor(i/N),cityId=town.get(i)??null
  const region=1+third(x+9*(warpX(x,y)-.5))+3*third(y+9*(warpY(x,y)-.5))
  const terrain=cityId?'pass':river(x,y)?'river':Math.abs(ridge(x,y)-.5)<.012||rand()<.012?'mountain':wood(x,y)>.66?'forest':'plain'
  return {terrain,region,level:ring(x,y),cityId}
 })
}

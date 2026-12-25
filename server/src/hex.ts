export type Point = { q: number, r: number }
// 天下为 N×N 格，按 odd-r 偏移存储
export const N=150
export const key = ({q,r}:Point) => q + ',' + r
export const unkey = (k:string):Point => {const [q,r]=k.split(',').map(Number);return {q,r}}
export const index = ({q,r}:Point) => {
  const x=q+Math.floor(r/2)
  return x>=0 && x<N && r>=0 && r<N ? r*N+x : -1
}
export const point = (i:number) => ({q:i%N-Math.floor(Math.floor(i/N)/2),r:Math.floor(i/N)})
export const neighbors = ({q,r}:Point) => [[1,0],[0,1],[-1,1],[-1,0],[0,-1],[1,-1]].map(([x,y])=>({q:q+x,r:r+y})).filter(p=>index(p)>=0)
export function distance(a:Point,b:Point){
  const q=a.q-b.q,r=a.r-b.r
  return Math.max(Math.abs(q),Math.abs(r),Math.abs(q+r))
}
// 以 c 为心、半径 n 之内的格子下标
export function disc(c:Point,n:number){
  const out:number[]=[]
  for(let r=-n;r<=n;r++)for(let q=Math.max(-n,-n-r);q<=Math.min(n,n-r);q++){
    const i=index({q:c.q+q,r:c.r+r})
    if(i>=0)out.push(i)
  }
  return out
}
// 每块地的守军各不相同，由坐标定
export const guardOf=<T>(g:{foes:T[]},p:Point)=>g.foes[Math.abs(p.q*7+p.r*13)%g.foes.length]

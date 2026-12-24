export type Point = { q: number, r: number }
export const key = ({q,r}:Point) => q + ',' + r
export const index = ({q,r}:Point) => {
  const x=q+Math.floor(r/2)
  return x>=0 && x<100 && r>=0 && r<100 ? r*100+x : -1
}
export const point = (i:number) => ({q:i%100-Math.floor(i/200),r:Math.floor(i/100)})
export const neighbors = ({q,r}:Point) => [[1,0],[0,1],[-1,1],[-1,0],[0,-1],[1,-1]].map(([x,y])=>({q:q+x,r:r+y})).filter(p=>index(p)>=0)
export function distance(a:Point,b:Point){
  const q=a.q-b.q,r=a.r-b.r
  return Math.max(Math.abs(q),Math.abs(r),Math.abs(q+r))
}

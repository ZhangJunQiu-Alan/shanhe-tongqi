// 同盟领土：由总部、旗帜、要塞与城关推算，不另存格子。重叠之处归先占者。
import {cfg} from '../core/config.ts'
import {disc,distance,index,point,type Point} from '../core/hex.ts'
import type {Realm} from '../core/model.ts'
import {effectOf} from './perks.ts'

const T=cfg.alliance.territory
type Seat=Point&{reach:number,allianceId:string,since:number}
export function seats(w:Realm):Seat[]{
 const out:Seat[]=[]
 for(const b of Object.values(w.builds)){
  const reach=T.reach[b.kind]
  if(reach&&!b.end)out.push({q:b.q,r:b.r,reach,allianceId:b.allianceId,since:b.start})
 }
 for(const c of cfg.map.cities){
  const x=w.cities[c.id]
  if(x.allianceId)out.push({q:c.q,r:c.r,reach:c.kind==='gate'?T.gate:T.city[c.tier]+effectOf(w,c.id).reach,allianceId:x.allianceId,since:x.since})
 }
 return out.sort((a,b)=>a.since-b.since)
}
// 格子下标 → 同盟；near 给出时只算这片视野
export function domain(w:Realm,near?:Point&{radius:number}){
 const out=new Map<number,string>()
 for(const s of seats(w)){
  if(near&&distance(s,near)>near.radius+s.reach)continue
  for(const i of disc(s,s.reach))if(!out.has(i))out.set(i,s.allianceId)
 }
 return out
}
export function lands(w:Realm,near?:Point&{radius:number}){
 const out:Record<string,number[]>={},view=near&&new Set(disc(near,near.radius))
 for(const [i,id] of domain(w,near))if(!view||view.has(i))(out[id]??=[]).push(i)
 return out
}
export function areas(w:Realm){
 const out:Record<string,number>={}
 for(const id of domain(w).values())out[id]=(out[id]??0)+1
 return out
}
export const ownerAt=(w:Realm,pt:Point)=>domain(w,{...pt,radius:0}).get(index(pt))??null
// 半径 reach 的据点落在 pt，所得之地可与本盟现有领土相接；为他盟先占的格子不算
export function borders(w:Realm,allianceId:string,pt:Point,reach=0){
 const held=domain(w,{...pt,radius:reach+1})
 return disc(pt,reach).some(i=>(held.get(i)??allianceId)===allianceId&&disc(point(i),1).some(x=>held.get(x)===allianceId))
}

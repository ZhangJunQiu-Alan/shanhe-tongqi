// 同盟农田：建在本盟城池周边的领土上，产粮入同盟仓库。与玩家主城里的农田无涉。
import {cfg,check,integer,own,str,sum,values,type Data} from '../core/config.ts'
import type {Context} from '../core/context.ts'
import {distance,key,type Point} from '../core/hex.ts'
import {ms,uid,type Alliance,type Build,type Player,type Realm} from '../core/model.ts'
import {pay,record} from '../city/economy.ts'
import {clearing} from '../world/nodes.ts'
import {coordinate} from '../social/social.ts'
import {allow,scale,spend} from './ledger.ts'
import {guild} from './alliance.ts'
import {ownerAt} from './land.ts'
import {sites} from './perks.ts'
import {razed,siteFree} from './war.ts'

const F=cfg.alliance.farm
export const farmsOpen=()=>!!(F.limit&&F.range&&F.levels?.length&&F.from)
export const farmsOf=(w:Realm,a:Alliance,city?:string)=>values(w.builds).filter(b=>b.kind==='farm'&&b.allianceId===a.id&&(!city||b.city===city))
// 每日产粮。所属城池易主后停产；城池欠费停产时农田照常，否则无从补缴
export const farmDaily=(w:Realm,a:Alliance)=>F.levels?sum(farmsOf(w,a).filter(b=>w.cities[b.city!]?.allianceId===a.id).map(b=>F.levels![(b.level??0)-1]?.daily??0)):0
function seat(w:Realm,a:Alliance,pt:Point,city?:string){
 const near=a.cities.map(id=>sites.get(id)!).filter(x=>x.type&&distance(x,pt)<=F.range!).sort((x,y)=>distance(x,pt)-distance(y,pt))
 check(near.length,`须建在本盟城池${F.range}格之内`)
 const open=near.filter(x=>(!city||x.id===city)&&farmsOf(w,a,x.id).length<F.limit!)
 check(open.length,'该城周边的农田已达上限')
 return open[0].id
}
export function farm(c:Context,p:Player,type:string,d:Data){
 const w=c.w,a=guild(w,p),pt=coordinate(d),k=key(pt)
 allow(a,p,'farm')
 const work=(b:Build)=>{
  if(F.from==='store')allow(a,p,'spend','由同盟仓库出料的农田，请官员以上建造')
  const next=F.levels![b.level!],cost=scale(next.cost,1)
  if(F.from==='member')pay(p,cost);else spend(c,a,cost,'farm',{by:p.id,id:b.city})
  b.start=c.now;b.end=c.now+ms(w,next.seconds)
 }
 let b:Build
 if(type==='farm.remove'){
  b=own(w.builds,k)
  check(b.kind==='farm'&&b.allianceId===a.id,'此处没有本盟农田')
  if(b.by!==p.id)allow(a,p,'raise','只有建造者与官员可以拆除')
  razed(c,b,null)
 }else{
  check(farmsOpen(),'同盟农田规则待定，暂未开放')
  if(type==='farm.raise'){
   siteFree(w,pt)
   check(ownerAt(w,pt)===a.id,'农田须建在本盟领土内')
   const city=seat(w,a,pt,d.cityId===undefined?undefined:str(d.cityId))
   b={...pt,id:uid(),kind:'farm',allianceId:a.id,by:p.id,start:0,end:0,hp:F.raid??1,city,level:0}
   work(b);w.builds[k]=b;clearing(c,b);record(p,'farm')
  }else{
   b=own(w.builds,k)
   check(b.kind==='farm'&&b.allianceId===a.id,'此处没有本盟农田')
   check(!b.end,'农田正在施工');check(integer(b.level)<F.levels!.length,'农田已满级')
   work(b)
  }
  c.local('map.update',{...pt,build:b},[pt],Object.keys(a.roles))
 }
 c.push('alliance.update',a,Object.keys(a.roles))
 return {alliance:a,player:p}
}

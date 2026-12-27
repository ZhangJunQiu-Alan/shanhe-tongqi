import {sqlite} from '../src/core/storage.ts'
import {Game} from '../src/core/game.ts'
import {values} from '../src/core/config.ts'
import {disc,distance,point,type Point} from '../src/core/hex.ts'
import {crowded,emptySite} from '../src/world/nodes.ts'
import type {Player,Realm} from '../src/core/model.ts'
import type {Data} from '../src/core/config.ts'
import type {TestContext} from 'node:test'

export const team={teamId:'1',heroIds:['h10','h21','h11'],troops:[360,360,360],formation:'wedge'}
let serial=0
export function guest(game:Game,deviceId:string){
 const signed=game.request(null,'auth.guest',{deviceId})
 const {selected}=game.request(signed.session,'realm.list').data as {selected:string}
 const entered=game.request(signed.session,'realm.enter',{realmId:selected,name:'P'+(++serial).toString(36)})
 return {...entered,data:{...signed.data as {token:string,secret:string},...entered.data as {player:Player}}}
}
export function setup(t:TestContext,dev=false,scale=1,prologue=false){
 const db=sqlite(':memory:')
 t.after(()=>db.close())
 const start=1800000000000
 let time=start
 const game=new Game(db,{dev,scale,prologue,guests:true,now:()=>time})
 function join(deviceId:string){
  const {session,data}=guest(game,deviceId)
  const {id,realmId}=session
  const call=(type:string,d:Data={})=>game.request(session,type,d).data as any
  const state=()=>{call('state.get');return db.get<Player>('player:'+id)!}
  function high(){
   call('dev.skipChapter',{chapter:8})
   const p=state()
   for(const h of Object.values(p.heroes))h.level=40
   for(const key in p.troops)p.troops[key]=3000
   for(const id of ['barracks','stable','range'])p.buildings[id]=9
   db.put('player:'+id,p)
   call('team.save',{...team,troops:[1150,1150,1150]})
   call('map.enter')
  }
  return {id,session,call,state,high,auth:data as {player:Player,secret:string,token:string},realm:()=>db.get<Realm>('realm:'+realmId)!}
 }
 const advance=(ms:number)=>{time+=ms;game.tick()}
 return {db,game,join,start,now:()=>time,advance}
}

type Env=ReturnType<typeof setup>
export type Seat=ReturnType<Env['join']>
export const strong=(env:Env,p:Seat)=>{
 const s=p.state()
 for(const h of values(s.heroes)){h.level=60;h.stars=3}
 for(const k in s.troops)s.troops[k]=9000
 for(const k in s.items)s.items[k]=9999
 for(const k in s.buildings)s.buildings[k]=15
 for(const k in s.resources)s.resources[k]=200000
 s.stamina=120
 env.db.put('player:'+p.id,s)
}
// 两个同盟，各两人。
export function rivals(t:Parameters<typeof setup>[0]){
 const env=setup(t,true),seats=['a','b','c','d'].map(env.join),[a,b,c,d]=seats
 for(const p of seats)p.high()
 for(const p of seats)strong(env,p)
 const ids=[[a,b,'长风'],[c,d,'临江']].map(([x,y,name])=>{
  const id=(x as Seat).call('alliance.create',{name}).alliance.id
  ;(y as Seat).call('alliance.apply',{allianceId:id});(x as Seat).call('alliance.approve',{playerId:(y as Seat).id})
  return id as string
 })
 const w=a.realm()
 for(const id of ids)w.alliances[id].funds=90000
 env.db.put('realm:'+w.id,w)
 const change=(f:(w:Realm)=>void)=>{const w=a.realm();f(w);env.db.put('realm:'+w.id,w,env.now()+1)}
 const free=(near:Point,min=1,max=4,home=false)=>{
  const w=a.realm() // 先取可以筑城寨的空地
  return disc(near,max).map(point).filter(n=>distance(n,near)>=min&&emptySite(w,n)).sort((x,y)=>+!!crowded(w,x,home)-+!!crowded(w,y,home)||distance(x,near)-distance(y,near))[0]
 }
 return {...env,a,b,c,d,ids,free,change}
}

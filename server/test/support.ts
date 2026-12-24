import {sqlite} from '../src/storage.ts'
import {Game} from '../src/game.ts'
import type {Player,Realm} from '../src/model.ts'
import type {Data} from '../src/config.ts'
import type {TestContext} from 'node:test'

export const team={teamId:'1',heroIds:['h10','h21','h11'],troops:[360,360,360],formation:'wedge'}
export function setup(t:TestContext,dev=false,scale=1){
 const db=sqlite(':memory:')
 t.after(()=>db.close())
 const start=1800000000000
 let time=start
 const game=new Game(db,{dev,scale,now:()=>time})
 function join(deviceId:string){
  const {session,data}=game.request(null,'auth.guest',{deviceId})
  const {id,realmId}=session
  const call=(type:string,d:Data={})=>game.request(session,type,d).data as any
  const state=()=>call('state.get').player as Player
  function high(){
   call('dev.skipChapter',{chapter:7})
   const p=state()
   for(const h of Object.values(p.heroes))h.level=40
   for(const key in p.troops)p.troops[key]=3000
   p.buildings.barracks=9
   db.put('player:'+id,p)
   call('team.save',{...team,troops:[1150,1150,1150]})
   call('map.enter')
  }
  return {id,session,call,state,high,auth:data as {player:Player,secret:string,token:string},realm:()=>db.get<Realm>('realm:'+realmId)!}
 }
 const advance=(ms:number)=>{time+=ms;game.tick()}
 return {db,game,join,start,now:()=>time,advance}
}

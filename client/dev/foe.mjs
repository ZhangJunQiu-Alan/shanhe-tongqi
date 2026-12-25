// 巡览里的对手：连上本机的测试服，照 cmd 文件里的话行事（near 迁到近旁、siege 来攻、truce 挂牌、away 迁走），办完把结果写进 .ack。
// 用法：node foe.mjs <端口> <cmd 文件>
import {createRequire} from 'node:module'
import {existsSync,readFileSync,unlinkSync,writeFileSync} from 'node:fs'
const {WebSocket}=createRequire(new URL('../../server/package.json',import.meta.url))('ws')
const [port,file]=process.argv.slice(2),sleep=t=>new Promise(r=>setTimeout(r,t))
let ws,n=0,me,at,p
const wait=new Map()
for(;;)try{ws=new WebSocket(`ws://127.0.0.1:${port}/ws`);await new Promise((a,b)=>{ws.on('open',a);ws.on('error',b)});break}catch{await sleep(300)}
ws.on('message',m=>{const d=JSON.parse(m);if(wait.has(d.id)){wait.get(d.id)(d);wait.delete(d.id)}})
ws.on('close',()=>process.exit())
const raw=(type,data={})=>new Promise(r=>{wait.set(++n,r);ws.send(JSON.stringify({id:n,type,data}))})
const call=async(type,data)=>{const d=await raw(type,data);if(!d.ok)throw Error(type+' '+JSON.stringify(d.error));if(d.data.player)p=d.data.player;return d.data}
await call('auth.guest',{deviceId:'foe-'+Date.now()})
await call('realm.enter',{realmId:(await call('realm.list')).selected,name:'F'+Date.now().toString(36).slice(-7)})
await call('dev.skipChapter',{chapter:11});await call('dev.grant',{});await call('map.enter',{})
const dist=(a,b)=>Math.max(Math.abs(a.q-b.q),Math.abs(a.r-b.r),Math.abs(a.q+a.r-b.q-b.r))
const near=async(lo,hi)=>{
 const d=await call('map.view',{...at,radius:18}),x=d.tiles.filter(t=>!t.owner&&!t.home&&dist(t,at)>=lo&&dist(t,at)<=hi)
 for(const t of x){
  if(!(await raw('dev.land',{q:t.q,r:t.r})).ok)continue
  const r=await raw('item.use',{itemId:'move_any',q:t.q+1,r:t.r})
  if(r.ok){p=r.data.player;return p.home}
 }
 throw Error('无处可迁')
}
const acts={
 near:()=>near(5,6),away:()=>near(2,4),
 async siege(){
  for(const [q,r] of [[1,0],[0,1],[-1,0],[0,-1],[1,-1],[-1,1]])if((await raw('dev.land',{q:at.q+q,r:at.r+r})).ok)break
  await call('troop.train',{unit:'shield1',count:1}).catch(()=>{})
  await call('team.save',{teamId:'1',heroIds:Object.keys(p.heroes).slice(0,3),formation:'wedge',troops:[600,600,600]})
  return (await call('march.start',{teamId:'1',action:'siege',q:at.q,r:at.r})).march
 },
 truce:async()=>(await call('item.use',{itemId:'truce24'})).player.shield,
}
for(;;){
 if(existsSync(file)){
  const [act,q,r]=readFileSync(file,'utf8').trim().split(' ');unlinkSync(file);at={q:+q,r:+r}
  let out;try{out=JSON.stringify(await acts[act]())}catch(e){out='ERR '+e.message}
  console.log(act,out);writeFileSync(file+'.ack',out)
 }
 await sleep(60)
}

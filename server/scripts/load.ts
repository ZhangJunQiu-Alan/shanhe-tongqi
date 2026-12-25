// 压力测试：独立进程跑服务器，N 名玩家同时在线混合操作。node scripts/load.ts 人数 秒数
import {fork} from 'node:child_process'
import {mkdtempSync,rmSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {WebSocket} from 'ws'
import {listen} from '../src/server.ts'
import {sqlite} from '../src/storage.ts'
import {cfg} from '../src/config.ts'
import {index} from '../src/hex.ts'
if(process.env.LOAD_DIR){
 const app=await listen({port:0,host:'127.0.0.1',scale:60,dev:true,trust:true,db:sqlite(join(process.env.LOAD_DIR,'load.sqlite'))})
 process.send!({port:app.port})
 let cpu=process.cpuUsage(),worst=0,last=performance.now()
 setInterval(()=>{const t=performance.now();worst=Math.max(worst,t-last-20);last=t},20)
 process.on('disconnect',()=>process.exit())
 process.on('message',m=>{
  if(m==='mark'){cpu=process.cpuUsage();worst=0}
  else{const u=process.cpuUsage(cpu);process.send!({cpu:(u.user+u.system)/1e6,rss:Math.round(process.memoryUsage().rss/1e6),stall:Math.round(worst)})}
 })
}else{
 const N=Number(process.argv[2]??200),S=Number(process.argv[3]??20),dir=mkdtempSync(join(tmpdir(),'slg-load-'))
 const child=fork(import.meta.filename,[],{env:{...process.env,LOAD_DIR:dir}})
 const say=()=>new Promise<any>(r=>child.once('message',r)),{port}=await say()
 const times:Record<string,number[]>={},errors:Record<string,number>={};let bytes=0,pushes=0,lost=0,on=false
 class Bot{
  ws!:WebSocket;n=0;wait=new Map<number,(m:any)=>void>();lead=false;home:any
  open(){return new Promise<void>((ok,no)=>{
   this.ws=new WebSocket(`ws://127.0.0.1:${port}/ws`)
   this.ws.on('open',()=>ok());this.ws.on('error',no)
   this.ws.on('close',()=>{if(on)lost++})
   this.ws.on('message',b=>{const m=JSON.parse(b.toString());if(on)bytes+=(b as Buffer).length;if(m.id==null){if(on)pushes++;return}this.wait.get(m.id)?.(m);this.wait.delete(m.id)})
  })}
  call(type:string,data={}){
   const id=++this.n,t=performance.now()
   return new Promise<any>(r=>{this.wait.set(id,m=>{
    if(!m.ok&&!on)console.log('进场失败',type,m.error.message)
    if(on){(times[type]??=[]).push(performance.now()-t);if(!m.ok)errors[type+' '+m.error.message]=(errors[type+' '+m.error.message]??0)+1}
    r(m.data)});this.ws.send(JSON.stringify({id,type,data}))})
  }
 }
 const bots=Array.from({length:N},()=>new Bot()),t0=performance.now()
 for(let i=0;i<N;i+=20)await Promise.all(bots.slice(i,i+20).map(async(b,j)=>{
  await b.open();await b.call('auth.guest',{deviceId:'load-'+(i+j)})
  const {selected}=await b.call('realm.list')
  await b.call('realm.enter',{realmId:selected,name:'Load'+(i+j).toString(36)})
  await b.call('dev.skipChapter',{chapter:7});await b.call('dev.grant')
  b.home=(await b.call('map.enter'))?.spawn
  const p=(await b.call('state.get')).player,ids=Object.keys(p.heroes).slice(0,3)
  await b.call('team.save',{teamId:'1',heroIds:ids,troops:ids.map(()=>300),formation:'wedge'})
 }))
 console.log(`${N} 人进场 ${((performance.now()-t0)/1000).toFixed(1)} 秒`)
 child.send('mark');on=true
 const stop=performance.now()+S*1000,pick=(a:any[])=>a[Math.random()*a.length|0]
 await Promise.all(bots.map(async(b,i)=>{
  await new Promise(r=>setTimeout(r,Math.random()*2000))
  while(performance.now()<stop){
   const x=Math.random()
   if(x<.3)await b.call('map.view',{q:b.home.q,r:b.home.r,radius:12})
   else if(x<.5)await b.call('city.collect')
   else if(x<.62)await b.call('state.get')
   else if(x<.74){const v=await b.call('map.view',{q:b.home.q,r:b.home.r,radius:2});const t=v&&pick(v.tiles.filter((t:any)=>!t.owner&&!t.home&&cfg.map.tiles[index(t)].level));if(t)await b.call('march.start',{q:t.q,r:t.r,teamId:'1',action:'occupy',stay:true})}
   else if(x<.8)await b.call('chat.send',{channel:'world',text:'第'+i+'路斥候报平安'+b.n})
   else if(x<.9)await b.call('rank.list',{kind:'player'})
   else await b.call('troop.train',{troop:'spear',count:10})
   await new Promise(r=>setTimeout(r,1000+Math.random()*2000)) // 真人约两秒一次操作
  }
 }))
 on=false
 child.send('stat');const s=await say(),all=Object.values(times).flat().sort((a,b)=>a-b),q=(a:number[],k:number)=>a[Math.min(a.length-1,a.length*k|0)].toFixed(1)
 console.log(`请求 ${all.length}（${(all.length/S).toFixed(0)}/秒） 中位 ${q(all,.5)}ms  P95 ${q(all,.95)}ms  P99 ${q(all,.99)}ms  最慢 ${q(all,1)}ms`)
 for(const [k,v] of Object.entries(times)){v.sort((a,b)=>a-b);console.log(' ',k.padEnd(14),String(v.length).padStart(6),'次  中位',q(v,.5),' P99',q(v,.99))}
 console.log(`推送 ${pushes}，下行 ${(bytes/1e6/S).toFixed(2)} MB/秒，每人 ${(bytes/1e3/S/N).toFixed(1)} KB/秒；CPU 占单核 ${(s.cpu/S*100).toFixed(0)}%，内存 ${s.rss} MB，最长卡顿 ${s.stall}ms，掉线 ${lost}`)
 console.log('被拒：',errors)
 for(const b of bots)b.ws.terminate()
 child.kill();rmSync(dir,{recursive:true,force:true});process.exit()
}

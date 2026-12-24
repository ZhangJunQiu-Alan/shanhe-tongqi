import {createServer} from 'node:http'
import {WebSocket,WebSocketServer} from 'ws'
import {cfg,check,Failure,str,object} from './config.ts'
import {Game,type Session} from './game.ts'
import {sqlite,type Storage} from './storage.ts'

function limiter(capacity:number,rate:number){
 let left=capacity,last=Date.now()
 return ()=>{
  const now=Date.now()
  left=Math.min(capacity,left+(now-last)*rate/1000);last=now
  if(left<1)return false
  left--;return true
 }
}
export async function listen({port=8787,host='0.0.0.0',scale=1,dev=false,db=sqlite(),now=Date.now,trust=false}:{port?:number,host?:string,scale?:number,dev?:boolean,db?:Storage,now?:()=>number,trust?:boolean}={}){
 const sockets=new Map<WebSocket,Session|null>()
 function send(ws:WebSocket,msg:unknown){
  if(ws.readyState!==WebSocket.OPEN)return
  if(ws.bufferedAmount>2**21){ws.terminate();return}
  ws.send(typeof msg==='string'?msg:JSON.stringify(msg))
 }
 const game=new Game(db,{scale,dev,now,send:e=>{
  const to=new Set(e.to),text=JSON.stringify({push:e.push,data:e.data}) // 群发只序列化一次
  for(const [ws,s] of sockets)if(s&&to.has(s.id))send(ws,text)
 }})
 const config=JSON.stringify({...cfg,lang:undefined})
 const limits=new Map<string,{http:()=>boolean,auth:()=>boolean,requests:()=>boolean,at:number}>()
 function ip(addr=''){
  let l=limits.get(addr)
  if(!l){l={http:limiter(30,4),auth:limiter(12,1),requests:limiter(180,50),at:0};limits.set(addr,l)}
  l.at=Date.now();return l
 }
 const http=createServer((req,res)=>{
  res.setHeader('Content-Type','application/json; charset=utf-8')
  res.setHeader('Access-Control-Allow-Origin','*')
  if(!ip(req.socket.remoteAddress).http()){res.writeHead(429);res.end('{}');return}
  if(req.method==='GET'&&req.url==='/config')res.end(config)
  else if(req.method==='GET'&&req.url==='/health')res.end(JSON.stringify({ok:true,now:now(),timeScale:scale}))
  else{res.writeHead(404);res.end('{}')}
 })
 const wss=new WebSocketServer({noServer:true,maxPayload:16384,perMessageDeflate:false})
 http.on('upgrade',(req,socket,head)=>{
  if(req.url!=='/ws'||!trust&&!ip(req.socket.remoteAddress).http()){socket.destroy();return}
  wss.handleUpgrade(req,socket,head,ws=>wss.emit('connection',ws,req))
 })
 const pending=new Set<WebSocket>()
 wss.on('connection',(ws,req)=>{
  const allow=limiter(45,12)
  sockets.set(ws,null)
  ws.on('error',()=>ws.terminate())
  ws.on('close',()=>{const s=sockets.get(ws);if(s)game.forget(s);sockets.delete(ws);pending.delete(ws)})
  ws.on('pong',()=>pending.delete(ws))
  ws.on('message',(bytes,binary)=>{
   let id:unknown=null
   try{
    const l=ip(req.socket.remoteAddress)
    const allowed=trust||allow()&&l.requests() // trust 只供压力测试：众多玩家共用一个地址
    check(!binary)
    let msg:unknown
    try{msg=JSON.parse(bytes.toString())}catch{throw new Failure('消息格式有误')}
    object(msg)
    check(Object.keys(msg).every(k=>['id','type','data'].includes(k)))
    id=Number.isSafeInteger(msg.id)?msg.id:str(msg.id,64)
    check(allowed,'请求过于频繁','RATE')
    const type=str(msg.type)
    if(type.startsWith('auth.')&&!trust)check(l.auth(),'登录过于频繁','RATE')
    const result=game.request(sockets.get(ws)??null,type,msg.data)
    sockets.set(ws,result.session)
    send(ws,{id,ok:true,data:result.data})
   }catch(e){
    if(!(e instanceof Failure))console.error(e)
    const error=e instanceof Failure?{code:e.code,message:e.message}:{code:'INTERNAL',message:'服务器暂时繁忙'}
    send(ws,{id,ok:false,error})
   }
  })
 })
 game.tick()
 await new Promise<void>((resolve,reject)=>{http.once('error',reject);http.listen(port,host,resolve)})
 const address=http.address()
 check(address&&typeof address!=='string')
 const scheduler=setInterval(()=>{try{game.tick()}catch(e){console.error(e)}},250)
 const heartbeat=setInterval(()=>{
  for(const ws of sockets.keys()){
   if(pending.has(ws))ws.terminate()
   else if(ws.readyState===WebSocket.OPEN){pending.add(ws);ws.ping()}
  }
  for(const [addr,l] of limits)if(Date.now()-l.at>120000)limits.delete(addr)
 },30000)
 return {port:address.port,game,async close(){
  clearInterval(scheduler);clearInterval(heartbeat)
  for(const ws of sockets.keys())ws.terminate()
  await Promise.all([new Promise<void>(resolve=>wss.close(()=>resolve())),new Promise<void>(resolve=>http.close(()=>resolve()))])
  db.close()
 }}
}

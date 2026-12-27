import {createServer,type IncomingMessage,type ServerResponse} from 'node:http'
import {createHash} from 'node:crypto'
import {gzipSync} from 'node:zlib'
import {WebSocket,WebSocketServer} from 'ws'
import {check,Failure,str,object} from './config.ts'
import {Game,type Session} from './game.ts'
import {sqlite,type Storage} from './storage.ts'
import {marked} from '../heroes/power.ts'
import {release,type Release} from './release.ts'
import {BODY,receive} from './crash.ts'
import {download} from './download.ts'

function limiter(capacity:number,rate:number){
 let left=capacity,last=Date.now()
 return ()=>{
  const now=Date.now()
  left=Math.min(capacity,left+(now-last)*rate/1000);last=now
  if(left<1)return false
  left--;return true
 }
}
export async function listen({port=8787,host='0.0.0.0',scale=1,dev=false,guests=dev,db=sqlite(),now=Date.now,trust=false,proxy=false,notice=release,downloadRate=1.2e6}:{port?:number,host?:string,scale?:number,dev?:boolean,guests?:boolean,db?:Storage,now?:()=>number,trust?:boolean,proxy?:boolean,notice?:()=>Release,downloadRate?:number}={}){
 const sockets=new Map<WebSocket,Session|null>()
 function send(ws:WebSocket,msg:unknown){
  if(ws.readyState!==WebSocket.OPEN)return
  if(ws.bufferedAmount>2**21){ws.terminate();return}
  ws.send(typeof msg==='string'?msg:JSON.stringify(msg))
 }
 const game=new Game(db,{scale,dev,guests,now,online:(realmId,id)=>{
  for(const [ws,s] of sockets)if(s?.id===id&&s.realmId===realmId&&ws.readyState===WebSocket.OPEN)return true
  return false
 },send:e=>{
  const to=new Set(e.to),text=JSON.stringify({push:e.push,data:e.data}) // 群发只序列化一次
  for(const [ws,s] of sockets)if(s&&to.has(s.id))send(ws,text)
 }})
 const config=JSON.stringify({...marked(),lang:undefined}),packed=gzipSync(config),tag='"'+createHash('sha1').update(config).digest('hex')+'"'
 // 置于反向代理之后时，真实来源是代理添上的最后一段
 const from=(req:IncomingMessage)=>proxy&&String(req.headers['x-forwarded-for']??'').split(',').at(-1)!.trim()||req.socket.remoteAddress
 const limits=new Map<string,{http:()=>boolean,auth:()=>boolean,requests:()=>boolean,crash:()=>boolean,at:number}>()
 function ip(addr=''){
  let l=limits.get(addr)
  if(!l){l={http:limiter(30,4),auth:limiter(12,1),requests:limiter(180,50),crash:limiter(6,.05),at:0};limits.set(addr,l)}
  l.at=Date.now();return l
 }
 const flood=limiter(30,.2) // 全服错误上报的总闸，灌数据也只到这个速度
 function report(req:IncomingMessage,res:ServerResponse){
  const reply=(code:number)=>{if(!res.headersSent)res.writeHead(code,{Connection:'close'}).end('{}')}
  if(Number(req.headers['content-length'])>BODY){reply(413);req.resume();return}
  if(!ip(from(req)).crash()||!flood()){reply(429);req.resume();return}
  const parts:Buffer[]=[];let size=0
  const late=setTimeout(()=>req.destroy(),10000)
  req.on('error',()=>{});req.on('close',()=>clearTimeout(late))
  req.on('data',(b:Buffer)=>{
   size+=b.length
   if(size>BODY){parts.length=0;reply(413);res.once('finish',()=>req.destroy())}else parts.push(b)
  })
  req.on('end',()=>{
   if(size>BODY)return
   try{receive(db,JSON.parse(Buffer.concat(parts).toString()),now());reply(200)}
   catch(e){if(e instanceof Failure||e instanceof SyntaxError)reply(400);else{console.error(e);reply(500)}}
  })
 }
 const http=createServer((req,res)=>{
  res.setHeader('Content-Type','application/json; charset=utf-8')
  res.setHeader('Access-Control-Allow-Origin','*')
  if(!ip(from(req)).http()){res.writeHead(429);res.end('{}');return}
  if(req.method==='GET'&&req.url==='/config'){
   res.setHeader('ETag',tag);res.setHeader('Cache-Control','no-cache');res.setHeader('Vary','Accept-Encoding')
   if(req.headers['if-none-match']===tag){res.writeHead(304);res.end()}
   else if(/\bgzip\b/.test(String(req.headers['accept-encoding'])))res.setHeader('Content-Encoding','gzip').end(packed)
   else res.end(config)
  }
  else if(req.method==='GET'&&req.url==='/health')res.end(JSON.stringify({ok:true,now:now(),timeScale:scale,dev}))
  else if(req.method==='GET'&&req.url==='/version')res.setHeader('Cache-Control','no-store').end(JSON.stringify(notice()))
  else if(req.method==='POST'&&req.url==='/crash')report(req,res)
  else if(req.method==='GET'&&req.url?.startsWith('/alerts')){
   try{res.end(JSON.stringify(game.alerts(String(req.headers.authorization??'').replace(/^Bearer /,''),Number(new URL(req.url,'http://x').searchParams.get('since'))||0)))}
   catch{res.writeHead(401);res.end('{}')}
  }
  else if(!download(req,res,notice,downloadRate)){res.writeHead(404);res.end('{}')}
 })
 const wss=new WebSocketServer({noServer:true,maxPayload:16384,perMessageDeflate:false})
 http.on('upgrade',(req,socket,head)=>{
  if(req.url!=='/ws'||!trust&&!ip(from(req)).http()){socket.destroy();return}
  wss.handleUpgrade(req,socket,head,ws=>wss.emit('connection',ws,req))
 })
 const pending=new Set<WebSocket>()
 wss.on('connection',(ws,req)=>{
  const allow=limiter(45,12),source=from(req)
  sockets.set(ws,null)
  ws.on('error',()=>ws.terminate())
  ws.on('close',()=>{const s=sockets.get(ws);if(s)game.forget(s);sockets.delete(ws);pending.delete(ws)})
  ws.on('pong',()=>pending.delete(ws))
  let checking=false
  ws.on('message',async(bytes,binary)=>{
   let id:unknown=null
   try{
    const l=ip(source)
    const allowed=trust||allow()&&l.requests() // trust 只供压力测试：众多玩家共用一个地址
    check(!binary)
    let msg:unknown
    try{msg=JSON.parse(bytes.toString())}catch{throw new Failure('消息格式有误')}
    object(msg)
    check(Object.keys(msg).every(k=>['id','type','data','op'].includes(k)))
    id=Number.isSafeInteger(msg.id)?msg.id:str(msg.id,64)
    const op=msg.op===undefined?undefined:str(msg.op,64) // 操作号：断线重发时不变，见 game.ts 的 once
    check(allowed,'请求过于频繁','RATE')
    const type=str(msg.type)
    check(!checking,'请求过于频繁','RATE')
    if(/^(auth\.|account\.(bind|password)$)/.test(type)&&!trust)check(l.auth(),'登录过于频繁','RATE')
    const old=sockets.get(ws)??null
    let result
    if(/^(auth\.(login|register)|account\.(bind|password))$/.test(type)){
     checking=true
     try{result=await game.requestAccount(old,type,msg.data===undefined?{}:msg.data,source,()=>ws.readyState===WebSocket.OPEN)}
     finally{checking=false}
    }else result=game.request(old,type,msg.data,op)
    const s=result.session
    if(type.startsWith('auth.')||type==='account.password'||type==='account.bind'){
     for(const [other,prior] of sockets)if(other!==ws&&prior?.accountId===s.accountId){
      game.forget(prior);sockets.set(other,null)
      send(other,{push:'kicked',data:{message:type==='account.password'?'密码已修改，请重新登录':'账号已在其他设备登录'}})
      other.close(4001)
     }
    }
    const out=type==='account.erase'||type==='account.logout'
    if(old&&(old.id!==s.id||out))game.forget(old)
    sockets.set(ws,out?null:s)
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
 },10000)
 return {port:address.port,game,async close(){
  clearInterval(scheduler);clearInterval(heartbeat)
  for(const ws of sockets.keys())ws.terminate()
  await Promise.all([new Promise<void>(resolve=>wss.close(()=>resolve())),new Promise<void>(resolve=>http.close(()=>resolve()))])
  db.close()
 }}
}

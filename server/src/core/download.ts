// 安装包下载页与安装包本身。包放在 data/download/shanhe.apk，由 native/publish.sh 上传；支持断点续传。
import {createReadStream,statSync} from 'node:fs'
import {setTimeout as sleep} from 'node:timers/promises'
import {fileURLToPath} from 'node:url'
import type {IncomingMessage,ServerResponse} from 'node:http'
import type {Release} from './release.ts'

const APK=fileURLToPath(new URL('../../data/download/shanhe.apk',import.meta.url))
const CROWD=40
let free=0,active=0
/** 所有下载合用一份带宽，给游戏留出余量：排队领取发送时刻。 */
async function pace(bytes:number,rate:number){
 const now=Date.now(),at=Math.max(free,now)
 free=at+bytes/rate*1000
 if(at>now)await sleep(at-now)
}
/** 解析 Range；无则整份，无法满足则 null。 */
export function range(header:string|undefined,size:number):[number,number]|null{
 const m=/^bytes=(\d*)-(\d*)$/.exec(header??'')
 if(!m||!m[1]&&!m[2])return [0,size-1]
 const from=m[1]?Number(m[1]):Math.max(0,size-Number(m[2])),to=m[1]&&m[2]?Math.min(Number(m[2]),size-1):size-1
 return from>to||from>=size?null:[from,to]
}
const escape=(s:string)=>s.replace(/[&<>"]/g,c=>`&#${c.charCodeAt(0)};`)
function page(r:Release,size:number){
 return `<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>山河同契 · 下载</title>
<style>body{margin:0;min-height:100vh;background:#17130f;color:#e9dcc0;font:16px/1.7 system-ui,sans-serif;display:flex;justify-content:center}main{max-width:480px;padding:48px 24px;width:100%;box-sizing:border-box}h1{font:700 40px/1.3 serif;color:#f3dfae;margin:0 0 8px}a.go{display:block;margin:28px 0 16px;padding:16px;text-align:center;background:#8f1f18;color:#fff3d6;border:1px solid #c99b55;border-radius:6px;text-decoration:none;font-size:20px}p{margin:8px 0;color:#c0b294}pre{white-space:pre-wrap;font:inherit;border-top:1px solid #4a3a28;padding-top:16px}#wx{display:none;background:#f3dfae;color:#2e2118;padding:12px 16px;border-radius:6px}</style>
<main><h1>山河同契</h1><p>安卓 ${escape(r.latest)} 版${size?` · ${Math.round(size/1e6)} MB`:''}</p><p id="wx">微信和 QQ 里不能直接下载。请点右上角「…」，选择「在浏览器打开」。</p>
${size?'<a class="go" href="/shanhe.apk">下载安装包</a>':'<p>安装包正在更新，请稍后再来。</p>'}
<p>安装时如有提示，请允许浏览器安装应用。已装旧版的直接覆盖安装，进度保留。</p><pre>${escape(r.notes.zh)}</pre></main>
<script>if(/MicroMessenger|QQ\\//i.test(navigator.userAgent))document.getElementById('wx').style.display='block'</script></html>`
}
/** 处理下载相关的请求；不归这里管则返回 false。rate 为全部下载合计的每秒字节数。 */
export function download(req:IncomingMessage,res:ServerResponse,notice:()=>Release,rate:number,file=APK){
 const path=req.url?.split('?')[0]
 if(req.method!=='GET'&&req.method!=='HEAD'||path!=='/'&&path!=='/shanhe.apk')return false
 const stat=statSync(file,{throwIfNoEntry:false})
 if(path==='/'){
  res.setHeader('Content-Type','text/html; charset=utf-8').setHeader('Cache-Control','no-store')
  res.end(req.method==='HEAD'?undefined:page(notice(),stat?.size??0));return true
 }
 if(!stat){res.writeHead(404).end('{}');return true}
 const tag=`"${stat.size.toString(36)}-${Math.floor(stat.mtimeMs).toString(36)}"`
 // 续传到一半换了新包，须从头来，否则拼出坏包
 const span=range(req.headers['if-range']&&req.headers['if-range']!==tag?undefined:req.headers.range,stat.size)
 res.setHeader('Accept-Ranges','bytes').setHeader('ETag',tag).setHeader('Cache-Control','no-cache')
 if(!span){res.writeHead(416,{'Content-Range':'bytes */'+stat.size}).end();return true}
 const [start,end]=span,part=start>0||end<stat.size-1
 if(req.method==='GET'&&active>=CROWD){res.writeHead(503,{'Retry-After':'30'}).end('{}');return true}
 res.writeHead(part?206:200,{'Content-Type':'application/vnd.android.package-archive','Content-Disposition':'attachment; filename="shanhe.apk"',
  'Content-Length':end-start+1,...part?{'Content-Range':`bytes ${start}-${end}/${stat.size}`}:{}})
 if(req.method==='HEAD'){res.end();return true}
 active++
 void (async()=>{
  const from=createReadStream(file,{start,end,highWaterMark:32768})
  try{
   for await(const chunk of from){
    await pace(chunk.length,rate)
    if(res.destroyed)return
    if(!res.write(chunk))await new Promise<void>(r=>{
     const go=()=>{res.off('drain',go);res.off('close',go);r()}
     res.on('drain',go);res.on('close',go)
    })
   }
   res.end()
  }catch{res.destroy()}finally{from.destroy();active--}
 })()
 return true
}

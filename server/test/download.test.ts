import test from 'node:test'
import assert from 'node:assert/strict'
import {createServer} from 'node:http'
import {mkdtempSync,rmSync,writeFileSync} from 'node:fs'
import {randomBytes} from 'node:crypto'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import type {AddressInfo} from 'node:net'
import {download,range} from '../src/core/download.ts'

test('下载：整包、断点续传、换包重来、限速与页面',async t=>{
 const dir=mkdtempSync(join(tmpdir(),'slg-')),file=join(dir,'a.apk'),body=randomBytes(300_000)
 writeFileSync(file,body)
 const notice=()=>({latest:'9.9.9',min:'0',url:'',notes:{zh:'<b>新</b>',en:''}})
 const http=createServer((q,s)=>{if(!download(q,s,notice,1e6,file))s.writeHead(404).end()}).listen(0)
 t.after(()=>{http.close();http.closeAllConnections();rmSync(dir,{recursive:true})})
 const url=`http://127.0.0.1:${(http.address() as AddressInfo).port}`
 const get=async(h={},path='/shanhe.apk')=>{const r=await fetch(url+path,{headers:h});return {r,b:Buffer.from(await r.arrayBuffer())}}
 const began=Date.now(),all=await get()
 assert.equal(all.r.status,200);assert.ok(all.b.equals(body))
 assert.ok(Date.now()-began>200,'合计速率受限')
 const tag=all.r.headers.get('etag')!
 const rest=await get({Range:'bytes=100000-','If-Range':tag})
 assert.equal(rest.r.status,206);assert.ok(rest.b.equals(body.subarray(100000)))
 assert.equal(rest.r.headers.get('content-range'),'bytes 100000-299999/300000')
 assert.equal((await get({Range:'bytes=100000-','If-Range':'"old"'})).r.status,200)
 assert.equal((await get({Range:'bytes=300000-'})).r.status,416)
 const page=(await get({},'/')).b.toString()
 assert.ok(page.includes('9.9.9')&&page.includes('/shanhe.apk')&&!page.includes('<b>新'))
 assert.equal((await get({},'/../x')).r.status,404)
 assert.deepEqual(range('bytes=-10',100),[90,99])
})

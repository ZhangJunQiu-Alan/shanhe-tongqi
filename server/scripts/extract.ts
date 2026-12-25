// 找出客户端与服务器源码里所有面向玩家的中文，化成 {0} 占位的模板。直接运行则列出缺译者。下载网页只有中文，不在其列。
import {readFileSync,readdirSync} from 'node:fs'
const SKIP=['语言 / Language','中文','中文 / English','SLG 服务已启动，端口 {0}']
const HAN=/\p{Script=Han}/u
const read=(dir:string,ext:string)=>readdirSync(new URL(dir,import.meta.url),{recursive:true}).map(String).filter(f=>f.endsWith(ext)&&!f.endsWith('download.ts')).map(f=>readFileSync(new URL(dir+f,import.meta.url),'utf8'))
export function extract(){
 const out=new Set<string>()
 const add=(s:string)=>{s=s.replace(/^[\s·]+|\s+$/g,'');if(HAN.test(s)&&!SKIP.includes(s))out.add(s)}
 for(const text of read('../../client/scripts/','.gd'))for(const line of text.split('\n')){
  if(/^\s*#/.test(line)||/print\(/.test(line))continue
  for(const [,raw] of line.matchAll(/"((?:[^"\\]|\\.)*)"/g)){
   let n=0
   add(raw.replaceAll('\\n','\n').replace(/%(%|[0-9.]*[sdf])/g,(_,x)=>x==='%'?'%':`{${n++}}`))
  }
 }
 for(const text of read('../src/','.ts')){
  const code=text.split('\n').filter(l=>!/^\s*\/\//.test(l)).join('\n')
  // 模板串先行：内层表达式以括号配对取出，其中的中文单独登记
  const scan=(s:string)=>{
   for(let i=0;i<s.length;i++){
    const q=s[i]
    if(q==="'"){let j=i+1;while(j<s.length&&s[j]!=="'"){if(s[j]==='\\')j++;j++}add(s.slice(i+1,j));i=j}
    else if(q==='`'){
     let j=i+1,n=0,t=''
     while(j<s.length&&s[j]!=='`'){
      if(s[j]==='$'&&s[j+1]==='{'){
       let depth=1,k=j+2
       while(depth){if(s[k]==='{')depth++;if(s[k]==='}')depth--;k++}
       scan(s.slice(j+2,k-1));t+=`{${n++}}`;j=k
      }else t+=s[j++]
     }
     add(t);i=j
    }else if(q==='/'&&s[i+1]==='/'){while(i<s.length&&s[i]!=='\n')i++}
   }
  }
  scan(code)
 }
 return [...out]
}
if(import.meta.main){
 const {catalog}=await import('./catalog.ts')
 for(const s of extract())if(!(catalog.lang.en as Record<string,string>)[s])console.log(s.replaceAll('\n','\\n')+'=')
}

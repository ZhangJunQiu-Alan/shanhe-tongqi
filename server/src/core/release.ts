// 版本公告。server/release.json 随代码走；data/release.json 为本服自填，逐项覆盖，改了即时生效，不必重启。
import {readFileSync} from 'node:fs'
export type Release={latest:string,min:string,url:string,notes:{zh:string,en:string}}
const read=(f:string)=>{
 let text
 try{text=readFileSync(new URL(f,import.meta.url),'utf8')}catch{return {}}
 try{return JSON.parse(text)}catch{console.error('release.json is not valid JSON, ignored: '+f);return {}}
}
export const VERSION=/^\d{1,4}(\.\d{1,3}){0,3}$/
export function newer(a:string,b:string){
 const x=a.split('.'),y=b.split('.')
 for(let i=0;i<4;i++){const d=Number(x[i]??0)-Number(y[i]??0);if(d)return d>0}
 return false
}
// 填错的一项当没填，绝不因手误把人都拦在门外
export function release(own:any=read('../../data/release.json'),base:any=read('../../release.json')):Release{
 const pick=(k:string,ok:(v:string)=>boolean,other:string)=>[own?.[k],base?.[k]].find(v=>typeof v==='string'&&ok(v))??other
 const latest=pick('latest',v=>VERSION.test(v),'0'),min=pick('min',v=>VERSION.test(v),'0')
 const note=(k:string)=>String(own?.notes?.[k]??base?.notes?.[k]??'').slice(0,600)
 return {latest,min:newer(min,latest)?latest:min,url:pick('url',v=>v===''||/^https?:\/\/\S{1,400}$/.test(v),''),notes:{zh:note('zh'),en:note('en')}}
}

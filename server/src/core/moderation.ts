import {readFileSync} from 'node:fs'
import {check,Failure} from './config.ts'
import type {Message} from './model.ts'
/* 词表 server/words.txt，一行一词，# 为注释；data/words.txt 为运营私有词表，不入库。
 先归一（全角、大小写、夹在字间的空格与符号），再比对。上线前还须接入有资质的内容安全服务。 */
const read=(f:string)=>{try{return readFileSync(new URL(f,import.meta.url),'utf8')}catch{return ''}}
const words=(read('../../words.txt')+'\n'+read('../../data/words.txt')).split('\n').map(w=>w.trim()).filter(w=>w&&!w.startsWith('#')).map(w=>[...fold(w)].join(''))
function fold(s:string){return s.normalize('NFKC').toLowerCase().replace(/[^\p{L}\p{N}]/gu,'')}
export function mask(text:string){
 const chars=[...text],flat:string[]=[],from:number[]=[]
 chars.forEach((ch,i)=>{for(const x of fold(ch)){flat.push(x);from.push(i)}})
 const line=flat.join(''),units:number[]=[];flat.forEach((x,i)=>{for(let k=0;k<x.length;k++)units.push(i)})
 let hit=false
 for(const w of words)for(let i=line.indexOf(w);i>=0;i=line.indexOf(w,i+1)){
  // 纯字母词须独立成词，免得误伤正常单词
  const start=from[units[i]],end=from[units[i+w.length-1]],letter=(k:number)=>/[a-z0-9]/.test(fold(chars[k]??''))
  if(/^[a-z0-9]+$/.test(w)&&(letter(start-1)||letter(end+1)))continue
  hit=true
  for(let k=start;k<=end;k++)if(chars[k]!==' ')chars[k]='＊'
 }
 return {text:chars.join(''),hit}
}
export function clean(name:string){
 check(!mask(name).hit,'名称含有不当用语，请另取一个')
 return name
}
export const reasons=['辱骂','广告','诈骗','色情','其他']
export type Complaint={message:Message,by:Record<string,string>,at:number,state:'open'|'muted'|'dismissed'}
export const MUTE=3600000,REPORTERS=5
export function speak(until:number|undefined,now:number){
 if(until&&now<until)throw new Failure(`已被禁言，${Math.ceil((until-now)/60000)} 分钟后恢复`,'MUTED')
}

// 中英对照表。内容文件里写「中文」时用 t(中, 英) 登记译文，最后一并导出到 shared/lang.json。
export const en:Record<string,string>={}
export function t(zh:string,text:string){
  if(!text)throw new Error('缺少译文 '+zh)
  if(en[zh]!==undefined&&en[zh]!==text)throw new Error(`译文冲突 ${zh}：${en[zh]} / ${text}`)
  en[zh]=text
  return zh
}
// 形如「中文=English」的条目
export const pair=(s:string)=>{const i=s.indexOf('=');return t(s.slice(0,i),s.slice(i+1))}
// 每行一条；行内 \\n 表示换行。先切分再还原，故条目可含换行
export const table=(s:string)=>s.trim().split('\n').forEach(l=>pair(l.replaceAll('\\n','\n')))

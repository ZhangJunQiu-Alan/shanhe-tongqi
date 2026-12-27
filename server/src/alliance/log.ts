// 同盟流水：仓库收支、资源分配、城池维护、科技捐献与大事记。只增不删，换季与解散都不动。
// 存档与同盟对象分开，免得随每次推送外发：log:<同盟>:<簿> 为近页，满后旧条整页归入 log:<同盟>:<簿>:<页>。
import {cfg,check,integer,type Amounts,type Data} from '../core/config.ts'
import type {Context} from '../core/context.ts'
import {dayOf,type Alliance,type Realm} from '../core/model.ts'

export const books=['stock','grant','upkeep','study','event'] as const
export type Book=typeof books[number]
// goods 有正负；by、to 为角色 ID，who、whom 为当时的名字；id 为城池、科技或工事，part 为所建设施；day 相同者并作一条
export type Entry={at:number,kind:string,goods?:Amounts,by?:string,who?:string,to?:string,whom?:string,id?:string,part?:string,foe?:string,level?:number,ok?:boolean,day?:number}
export type When={w:Realm,now:number}
type Head={pages:number,rows:Entry[]}
const PAGE=50
export const today=({w,now}:When)=>w.season*1000+dayOf(w,now)
export function log({w,now}:When,a:Alliance,book:Book,e:Omit<Entry,'at'>){
 const {by,to}=e
 ;((w.logs??={})[a.id]??={} as Record<Book,Entry[]>)[book]??=[]
 w.logs[a.id][book].push({at:now,...e,...(by?{who:w.roster[by]?.name??''}:{}),...(to?{whom:w.roster[to]?.name??''}:{})})
}
export function drain(c:Context){
 for(const [id,all] of Object.entries(c.w.logs??{}))for(const [book,list] of Object.entries(all)){
  const k=`log:${id}:${book}`,head=c.db.get<Head>(k)??{pages:0,rows:[]}
  for(const e of list){
   const old=e.day===undefined?undefined:head.rows.find(x=>x.day===e.day&&x.kind===e.kind)
   if(!old){head.rows.unshift(e);continue}
   old.at=e.at
   for(const [g,n] of Object.entries(e.goods??{}))(old.goods??={})[g]=(old.goods[g]??0)+n
  }
  while(head.rows.length>=2*PAGE)c.db.put(`${k}:${head.pages++}`,head.rows.splice(-PAGE))
  c.db.put(k,head)
 }
 delete c.w.logs
}
// page 0 为最近一页，往后愈旧
export function readLog(c:Context,a:Alliance,d:Data){
 const book=books.find(b=>b===d.book);check(book)
 drain(c)
 const k=`log:${a.id}:${book}`,head=c.db.get<Head>(k)??{pages:0,rows:[]},page=integer(d.page??0,0,head.pages)
 return {book,page,pages:head.pages+1,rows:page?c.db.get<Entry[]>(`${k}:${head.pages-page}`)??[]:head.rows}
}
// 物资名目之和，供报文用
export const wares=(goods:Amounts)=>Object.entries(goods).map(([k,n])=>`${cfg.labels[k]}${n}`).join('、')

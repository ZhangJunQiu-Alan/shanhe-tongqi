// 同盟公告、战争通知与全盟邮件。公告存于 w.notices，不随同盟对象外发，免得管理公告漏给普通成员。
import {byId,cfg,check,str,type Data} from '../core/config.ts'
import type {Context} from '../core/context.ts'
import type {Point} from '../core/hex.ts'
import {type Alliance,type Message,type Notice,type Player,type Realm,uid} from '../core/model.ts'
import {clean} from '../core/moderation.ts'
import {allow,can} from './ledger.ts'
import {today} from './log.ts'

const A=cfg.alliance
const list=(w:Realm,id:string)=>(w.notices??={})[id]??=[]
const seen=(a:Alliance,id:string,x:Notice)=>x.scope==='all'||can(a,id,'staff')
export const dropBoard=(w:Realm,id:string)=>{delete w.notices?.[id]}
// 新的在前；公告与战争通知各自限额，满时先挤掉同类中最旧的未置顶者，无可挤者不发
function put(w:Realm,a:Alliance,x:Omit<Notice,'id'|'read'>){
 const all=list(w,a.id),keep=x.kind==='war'?A.warKeep:A.noticeKeep
 for(let n=all.filter(y=>y.kind===x.kind).length;n>=keep;n--){
  const i=all.findLastIndex(y=>y.kind===x.kind&&!y.pin)
  check(i>=0,'公告已满，请先删除或取消置顶')
  all.splice(i,1)
 }
 const made:Notice={id:uid(),...x,read:[]}
 all.unshift(made)
 return made
}
// 战争通知：写入公告并在战争频道发一条系统消息。ref 为事件对象（如集结 ID）
export function warNote(c:Context,a:Alliance|null|undefined,text:string,pos?:Point,ref?:string){
 if(!a||!Object.hasOwn(c.w.alliances,a.id))return
 // 同一对象的同一战况短时间内反复出现的，只记一次；同名而坐标或对象不同者各记
 if(list(c.w,a.id).some(x=>x.kind==='war'&&x.text===text&&x.ref===ref&&x.pos?.q===pos?.q&&x.pos?.r===pos?.r&&x.at>c.now-A.warRepeat*60000))return
 put(c.w,a,{kind:'war',scope:'all',text,pin:false,by:'',at:c.now,...(pos?{pos:{q:pos.q,r:pos.r}}:{}),...(ref?{ref}:{})})
 const k='war:'+a.id,history=c.w.chat[k]??=[]
 const m:Message={id:uid(),channel:'war',playerId:'',name:'',text,at:c.now,system:true,...(pos?{link:{kind:'pos',q:pos.q,r:pos.r}}:{})}
 history.push(m);if(history.length>100)history.shift()
 c.push('chat.message',m,Object.keys(a.roles))
}
// 首页所需：最新一条置顶公告与未读数
export function brief(w:Realm,a:Alliance,id:string){
 const mine=(w.notices?.[a.id]??[]).filter(x=>seen(a,id,x)),top=mine.find(x=>x.pin&&x.kind==='notice')
 return {pinned:top?view(a,id,top):null,unread:mine.filter(x=>!x.read.includes(id)).length}
}
// 已读人数与分母只计看得见此条的现成员
const view=(a:Alliance,id:string,x:Notice)=>{
 const {read,...rest}=x,who=Object.keys(a.roles).filter(r=>seen(a,r,x))
 return {...rest,read:read.includes(id),seen:read.filter(r=>who.includes(r)).length,total:who.length}
}
export function board(c:Context,a:Alliance,p:Player,type:string,d:Data){
 const w=c.w,all=list(w,a.id)
 switch(type){
 case 'alliance.notices':{
  return {notices:all.filter(x=>seen(a,p.id,x)).map(x=>view(a,p.id,x))}
 }
 case 'alliance.read':{
  check(Array.isArray(d.ids)&&d.ids.length<=A.noticeKeep+A.warKeep)
  const ids=new Set(d.ids.map(x=>str(x)))
  for(const x of all)if(ids.has(x.id)&&seen(a,p.id,x)&&!x.read.includes(p.id))x.read.push(p.id)
  return brief(w,a,p.id)
 }
 case 'alliance.post':{
  allow(a,p,'notice','无权发布公告')
  const text=clean(str(d.text,A.notice)),pin=d.pin===true
  if(pin)check(all.filter(x=>x.pin).length<A.pinMax,'置顶公告已满')
  return {notice:put(w,a,{kind:'notice',scope:d.staff===true?'staff':'all',text,pin,by:p.id,at:c.now})}
 }
 case 'alliance.unpost':{
  allow(a,p,'notice','无权删除公告')
  const x=byId(all,d.id);all.splice(all.indexOf(x),1);return {}
 }
 case 'alliance.pin':{
  allow(a,p,'notice','无权置顶公告')
  const x=byId(all,d.id);check(x.kind==='notice','战争通知不可置顶')
  if(d.on===true&&!x.pin)check(all.filter(x=>x.pin).length<A.pinMax,'置顶公告已满')
  x.pin=d.on===true;return {notice:x}
 }
 case 'alliance.mail':{
  allow(a,p,'notice','无权发送同盟邮件')
  const title=clean(str(d.title,A.mailTitle)),text=clean(str(d.text,A.mailText)),day=today(c)
  const sent=a.mailed?.day===day?a.mailed.n:0
  check(sent<A.mailDaily,'今日同盟邮件次数已用完')
  a.mailed={day,n:sent+1}
  const by=`${cfg.labels[a.roles[p.id] as keyof typeof cfg.labels]??''}${p.name}`
  for(const id of Object.keys(a.roles))c.mail(c.player(id),title,`${text}\n\n——${a.name} ${by}`)
  return {left:A.mailDaily-sent-1}
 }
 }
 return {}
}

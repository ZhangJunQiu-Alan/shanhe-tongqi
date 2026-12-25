import {beijingDay,byId,cfg,check,resources,str,type Amounts,type Data} from '../core/config.ts'
import {capacity,earn} from '../city/economy.ts'
import type {Context} from '../core/context.ts'
import type {Mail,MailKind,Player,Realm} from '../core/model.ts'

const M=cfg.logistics.mail
const warTitles=new Set([
 '铺路中止','铺路完成','已加入集结','免战中','未能交战','盟友协防成功','领地击退来敌','领地失守','目标已消失',
 '目标坚守中','城防受损','削减城防','城寨被毁','城寨失守','工事被毁','据点已清除','解围成功','主城失守','盟战结束','收到结盟申请','宣战通知','擂台排名变动','军令已完成'
])
export const mailKind=(m:Mail):MailKind=>m.kind??(m.title==='侦察报告'?'scout':warTitles.has(m.title)?'war':'system')
const has=(a:Amounts)=>Object.keys(a).length>0
const pending=(m:Mail)=>!m.claimed&&has(m.rewards)
const add=(to:Amounts,from:Amounts)=>{for(const [id,n] of Object.entries(from))to[id]=(to[id]??0)+n}
export function trimMail(p:Player,keepNewest=false){
 while(p.mail.length>M.limit){
  const read=p.mail.findLastIndex((m,i)=>(!keepNewest||i>0)&&m.read&&!pending(m)),empty=p.mail.findLastIndex((m,i)=>(!keepNewest||i>0)&&!pending(m))
  const [m]=p.mail.splice(read>=0?read:empty>=0?empty:p.mail.length-1,1)
  if(pending(m))add(p.mailReserve,m.rewards)
 }
}
export const mailHeader=(m:Mail)=>({id:m.id,at:m.at,title:m.title,kind:mailKind(m),read:m.read,attachment:!!m.payload||(m.attached??has(m.rewards)),hasReport:!!m.payload,pending:pending(m)})
const unread=(mail:Mail[])=>mail.filter(m=>!m.read).length
const badge=(mail:Mail[],reserve:Amounts)=>mail.filter(m=>!m.read||pending(m)).length+Number(has(reserve))
export const mailBadge=(p:Player)=>badge(p.mail,p.mailReserve)
export function publicPlayer({mail,mailReserve,supplyDay,mallDailyDay,mallBought,...p}:Player,now:number){
 return {...p,mallDaily:mallDailyDay>=beijingDay(now),mailUnread:unread(mail),mailBadge:badge(mail,mailReserve)}
}
function claimPart(p:Player,w:Realm,left:Amounts){
 const got:Amounts={},cap=capacity(p,w)
 for(const [id,n] of Object.entries(left)){
  const take=resources.includes(id)?Math.min(n,Math.max(0,cap-p.resources[id])):n
  if(take>0)got[id]=take
  if(take===n)delete left[id];else left[id]-=take
 }
 earn(p,w,got)
 return got
}
export function mailAction(c:Context,p:Player,type:string,d:Data){
 if(type==='mail.list'){
  const kind=d.kind??'all'
  check(['all','war','scout','system'].includes(kind as string))
  const rows=p.mail.filter(m=>kind==='all'||kind===mailKind(m))
  const before=d.before===undefined?null:str(d.before)
  const at=before===null?-1:rows.findIndex(m=>m.id===before)
  const page=rows.slice(at+1,at+1+M.page)
  return {mails:page.map(mailHeader),next:at+1+M.page<rows.length?page.at(-1)!.id:null,reset:before!==null&&at<0,unread:unread(p.mail),reserve:p.mailReserve}
 }
 if(type==='mail.deleteRead'){
  p.mail=p.mail.filter(m=>!m.read||pending(m))
  return {player:p}
 }
 if(type==='mail.claimAll'){
  const rewards:Amounts={}
  for(const m of [...p.mail].reverse())if(pending(m)){
   m.attached=true;m.read=true;add(rewards,claimPart(p,c.w,m.rewards));m.claimed=!has(m.rewards)
  }
  add(rewards,claimPart(p,c.w,p.mailReserve))
  return {player:p,rewards,left:has(p.mailReserve)||p.mail.some(pending)}
 }
 const mail=byId(p.mail,d.mailId??d.id)
 mail.read=true
 if(type==='mail.read')return {mail,player:p}
 check(pending(mail),'附件已领取')
 mail.attached=true
 const rewards=claimPart(p,c.w,mail.rewards)
 mail.claimed=!has(mail.rewards)
 return {mail,player:p,rewards,left:!mail.claimed}
}
export function supplies(c:Context,p:Player,born:boolean){
 if(born)c.mail(p,'欢迎补给','领取求贤令、物资箱和养成材料。',cfg.logistics.supply.welcome)
 const day=beijingDay(c.now)
 if(day<=p.supplyDay)return
 p.supplyDay=day
 c.mail(p,'每日补给','领取今天的求贤令、物资箱和养成材料。',cfg.logistics.supply.daily)
}

import {decoration} from '../alliance/cosmetics.ts'
import {tally} from '../alliance/war.ts'
import {need} from '../city/economy.ts'
import {DAY,type Data,byId,cfg,check,integer,object,str,sum,values} from '../core/config.ts'
import type {Context} from '../core/context.ts'
import {N,index} from '../core/hex.ts'
import {type Link,type Message,type Player,type Realm,uid} from '../core/model.ts'
import {type Complaint,MUTE,REPORTERS,mask,reasons,speak} from '../core/moderation.ts'
import {appraise,strongest} from '../heroes/power.ts'
import {canInvite,guild,inviteKey,room} from '../alliance/alliance.ts'
import {kindOf} from '../alliance/war.ts'

export function coordinate(d:Data){
 const pt={q:integer(d.q,-N,N),r:integer(d.r,0,N-1)}
 check(index(pt)>=0,'坐标超出地图')
 return pt
}
export const blocked=(a:Player,b:Player)=>a.blocked?.includes(b.id)||b.blocked?.includes(a.id)
// 屏蔽只对自己生效，对方不会得知
export function block(c:Context,p:Player,type:string,id:string){
 p.blocked??=[]
 if(type==='player.block'){
  check(id!==p.id&&Object.hasOwn(c.w.roster,id),'无法屏蔽该玩家')
  p.blocked=p.blocked.filter(x=>Object.hasOwn(c.w.roster,x));check(p.blocked.length<100,'屏蔽名单已满')
  if(!p.blocked.includes(id))p.blocked.push(id)
 }else p.blocked=p.blocked.filter(x=>x!==id)
 return {player:p}
}
// 私信另存，不随区服整体读写
const dmKey=(w:Realm,a:string,b:string)=>`dm:${w.id}:${[a,b].sort().join(':')}`
export function wipeLetters(c:Context,p:Player){
 // 联系人名单只留最近五十人，故按名册逐一清理
 for(const id of new Set([...Object.keys(p.peers),...Object.keys(c.w.roster)]))if(id!==p.id){
  c.db.remove(dmKey(c.w,p.id,id))
  if(Object.hasOwn(c.w.roster,id)&&c.exists(id))delete c.player(id).peers[p.id]
 }
}
function remember(p:Player,id:string,at:number,unread:number){
 p.peers[id]={at,unread:unread?(p.peers[id]?.unread??0)+unread:0}
 const ids=Object.keys(p.peers)
 if(ids.length>50)delete p.peers[ids.sort((a,b)=>p.peers[a].at-p.peers[b].at)[0]]
}
// 分享对象的现状：已消失者 gone 为真；holder 为现属同盟
type Seen={gone:true}|{gone:false,q?:number,r?:number,name:string,holder?:string|null}
export function look(c:Context,kind:string,id:string):Seen{
 const w=c.w,gone={gone:true} as const,ally=(x?:string|null)=>x?w.alliances[x]?.name??null:null
 switch(kind){
 case 'player':{
  if(!Object.hasOwn(w.roster,id)||!c.exists(id))return gone
  const home=c.player(id).home
  return {gone:false,name:w.roster[id].name,...(home?{q:home.q,r:home.r}:{}),holder:ally(w.roster[id].allianceId)}
 }
 case 'city':{
  const x=cfg.map.cities.find(x=>x.id===id)
  return x?{gone:false,q:x.q,r:x.r,name:x.name,holder:ally(w.cities[id]?.allianceId)}:gone
 }
 case 'build':{
  const b=values(w.builds).find(b=>b.id===id)
  return b?{gone:false,q:b.q,r:b.r,name:b.kind==='farm'?'同盟农田':kindOf(b).name,holder:ally(b.allianceId)}:gone
 }
 case 'rally':{
  const r=Object.hasOwn(w.rallies,id)?w.rallies[id]:undefined
  return r?{gone:false,q:r.target.q,r:r.target.r,name:`${w.roster[r.leader]?.name??''}发起的集结`,holder:ally(r.allianceId)}:gone
 }
 case 'boss':{
  const x=w.boss.list.find(x=>x.id===id)
  return x&&!x.killedAt&&!w.boss.over&&c.now<w.boss.end?{gone:false,q:x.q,r:x.r,name:x.name}:gone
 }
 case 'hunt':{
  const x=values(w.hunt.list).find(x=>x.id===id)
  return x&&x.hp>0&&c.now<w.hunt.end?{gone:false,q:x.q,r:x.r,name:x.name}:gone
 }
 }
 check(false,'不支持的分享对象');return gone
}
const placed=['build','boss','hunt']
// 随话附上的坐标、战报或真实对象；对象由服务端核对并填名
function attach(c:Context,p:Player,d:Data):Link|undefined{
 if(d.link===undefined||d.link===null)return
 object(d.link)
 if(d.link.kind==='pos'){const pt=coordinate(d.link);return {kind:'pos',...pt}}
 if(d.link.kind!=='report'){
  const kind=str(d.link.kind),id=str(d.link.id),x=look(c,kind,id)
  check(!x.gone,'分享的对象已不存在')
  return (placed.includes(kind)?{kind,id,q:x.q,r:x.r,name:x.name}:{kind,id,name:x.name}) as Link
 }
 const meta=byId(p.reports,d.link.id),id=uid()
 // 另存一份，原主删去战报后旁人仍可看
 c.db.put('shared:'+id,{kind:'report',realmId:c.w.id,at:c.now,report:c.db.get('report:'+p.id+':'+meta.id)},c.now+7*86400000)
 return {kind:'report',id,title:meta.title,won:meta.won}
}
// 分享的战报与侦察报告同存于 shared:，按类别分读：战报本区公开，侦察报告只给原分享同盟的现成员。旧档无类别者以有无 allianceId 区分
function sharedOf(c:Context,p:Player,id:string,kind:'report'|'scout'){
 const k='shared:'+id,x=c.db.get<{kind?:string,realmId?:string,allianceId?:string,report:unknown}>(k)
 const live=!!x&&(c.db.dueAt(k)??Infinity)>c.now&&(x.kind??(x.allianceId===undefined?'report':'scout'))===kind&&(x.realmId??c.w.id)===c.w.id
 if(kind==='report')check(live,'此战报已过期')
 else check(live&&!!p.allianceId&&p.allianceId===x.allianceId&&Object.hasOwn(c.w.alliances[p.allianceId]?.roles??{},p.id),'侦察报告已过期或不可查看')
 return x!.report
}
export function social(c:Context,p:Player,type:string,d:Data){
 const w=c.w
 switch(type){
 case 'player.card':{
  const id=str(d.playerId)
  check(Object.hasOwn(w.roster,id),'未找到该玩家')
  const target=c.player(id),a=target.allianceId?w.alliances[target.allianceId]:undefined
  const own=p.allianceId?w.alliances[p.allianceId]:undefined
  appraise(target,w)
  const power=target.power!
  const heroes=Object.keys(power.heroes).slice(0,3).map(id=>({id,level:target.heroes[id].level,stars:target.heroes[id].stars}))
  const quota=p.inviteQuota,day=Math.floor((c.now+8*3600000)/DAY)
  return {id,name:target.name,keep:target.buildings.keep,power:power.total,merit:target.merit,
   alliance:a?{id:a.id,name:a.name,role:a.roles[id]}:null,skin:target.skin??'',...decoration(target,c.now),online:c.online(w.id,id),seen:target.seen,home:target.home,heroes,
   friend:p.friends.includes(id),blocked:p.blocked?.includes(id)??false,sameAlliance:!!a&&a.id===p.allianceId,
   canInvite:!!own&&id!==p.id&&!a&&p.buildings.keep>=cfg.rules.gate.alliance&&canInvite(own,p)&&room(own)&&!blocked(p,target)&&
    (quota?.day!==day||quota.count<30)&&(w.invites?.[inviteKey(own.id,id)]?.until??0)<=c.now}
 }
 case 'scout.shared':return {report:sharedOf(c,p,str(d.id),'scout')}
 case 'report.shared':return {report:sharedOf(c,p,str(d.id),'report')}
 case 'friend.add':case 'friend.remove':{
  const id=str(d.playerId)
  if(type==='friend.add'){
   check(id!==p.id&&Object.hasOwn(w.roster,id),'未找到该玩家');p.friends=p.friends.filter(x=>Object.hasOwn(w.roster,x));check(p.friends.length<50,'好友已满')
   if(!p.friends.includes(id))p.friends.push(id)
  }else p.friends=p.friends.filter(x=>x!==id)
  return {player:p}
 }
 case 'friend.list':{
  // 好友与近来通信之人
  const ids=[...new Set([...Object.keys(p.peers).sort((a,b)=>p.peers[b].at-p.peers[a].at),...p.friends])].filter(id=>Object.hasOwn(w.roster,id))
  return {rows:ids.map(id=>({id,name:w.roster[id].name,merit:w.roster[id].merit,power:c.might(id),alliance:w.alliances[w.roster[id].allianceId??'']?.name??null,friend:p.friends.includes(id),unread:p.peers[id]?.unread??0}))}
 }
 case 'player.find':{
  const q=str(d.name,16)
  return {rows:Object.entries(w.roster).filter(([id,r])=>id!==p.id&&r.name.includes(q)).slice(0,20).map(([id,r])=>({id,name:r.name,merit:r.merit,power:c.might(id),alliance:w.alliances[r.allianceId??'']?.name??null}))}
 }
 case 'chat.history':case 'chat.send':case 'chat.report':{
  const channel=str(d.channel)
  check(channel==='world'||channel==='alliance'||channel==='war'||channel==='private')
  const peer=channel==='private'?str(d.to):null
  if(peer)check(peer!==p.id&&Object.hasOwn(w.roster,peer),'未找到该玩家')
  // 战争频道：同盟全员可读写，另有集结、攻城与据点受袭的系统消息
  const a=channel==='alliance'||channel==='war'?guild(w,p):null
  const history=peer?c.db.get<Message[]>(dmKey(w,p.id,peer))??[]:w.chat[a?(channel==='war'?'war:':'')+a.id:'world']??=[]
  if(type==='chat.history'){
   const messages=history.filter(m=>!p.blocked?.includes(m.playerId)).map(({title,frame,titleUntil,frameUntil,...m})=>
    m.system?m:{...m,...decoration(c.players.get(m.playerId)??w.roster[m.playerId],c.now)})
   if(peer&&p.peers[peer]?.unread){p.peers[peer].unread=0;return {messages,player:p}}
   return {messages}
  }
  if(type==='chat.report'){
   const message=byId(history,d.messageId),reason=str(d.reason)
   need(p,5);check(!message.system&&message.playerId!==p.id&&reasons.includes(reason),'无法举报该消息')
   check((p.daily.complain??0)<10,'今日举报次数已用完')
   const k='complaints:'+w.id,list=c.db.get<Complaint[]>(k)??[]
   let x=list.find(x=>x.message.id===message.id)
   if(!x)list.push(x={message,by:{},at:c.now,state:'open'})
   check(!x.by[p.id],'已举报过该消息')
   x.by[p.id]=reason;p.daily.complain=(p.daily.complain??0)+1
   // 多人举报同一句话，先禁言一小时，再由管理员复核
   if(x.state==='open'&&Object.keys(x.by).length>=REPORTERS){
    x.state='muted'
    const target=c.player(message.playerId)
    target.mutedUntil=Math.max(target.mutedUntil??0,c.now+MUTE)
    c.mail(target,'禁言通知','因多人举报发言不当，暂停聊天一小时。管理员将复核此事。')
   }
   c.db.put(k,list.slice(-300))
   return {player:p}
  }
  speak(p.mutedUntil,c.now)
  check(!history.some(m=>m.playerId===p.id&&c.now-m.at<1000),'发言过快')
  const text=mask(str(d.text,180)).text
  check(!history.some(m=>m.playerId===p.id&&m.text===text&&c.now-m.at<30000),'请勿重复发言')
  let link:Link|undefined
  const attachment=d.link
  if(attachment!=null)object(attachment)
  if(attachment?.kind==='scout'){
   check(a,'只能分享给同盟')
   const mail=byId(p.mail,attachment.id),id=uid()
   check(mail.payload,'这封邮件没有侦察报告')
   c.db.put('shared:'+id,{kind:'scout',realmId:w.id,allianceId:a.id,report:mail.payload},c.now+DAY*cfg.logistics.scout.shareDays)
   link={kind:'scout',id,title:mail.title}
  }else link=attach(c,p,d)
  const member=p.allianceId?w.alliances[p.allianceId]:undefined
  const message:Message={id:uid(),channel,playerId:p.id,name:p.name,text,at:c.now,keep:p.buildings.keep,...decoration(p,c.now),
   alliance:member?.name??null,role:member?.roles[p.id]??null,hero:strongest(p,w)[0]?.id??null,...(link?{link}:{})}
  history.push(message);if(history.length>100)history.shift()
  if(peer){
   const mate=c.player(peer)
   // 被对方屏蔽时照常发出，只是对方收不到
   c.db.put(dmKey(w,p.id,peer),history);remember(p,peer,c.now,0)
   if(!mate.blocked?.includes(p.id)){remember(mate,p.id,c.now,1);c.push('chat.message',{...message,to:peer},[p.id,peer])}
   return {message,player:p}
  }
  c.push('chat.message',message,a?Object.keys(a.roles):undefined)
  return {message}
 }
 case 'link.open':return look(c,str(d.kind),str(d.id))
 case 'chronicle.list':return {rows:w.chronicle}
 case 'report.list':return {reports:p.reports}
 case 'report.get':{
  const meta=byId(p.reports,d.reportId??d.id)
  return {report:c.db.get('report:'+p.id+':'+meta.id)}
 }
 case 'rank.list':{
  check(['player','alliance','power','might'].includes(d.kind as string))
  const rows=d.kind==='power'?Object.entries(w.roster).map(([id,r])=>({id,name:r.name,score:c.might(id)})):
   d.kind==='might'?values(w.alliances).map(a=>({id:a.id,name:a.name,score:sum(Object.keys(a.roles).map(id=>c.might(id))),cities:a.cities.length})):
   d.kind==='player'?Object.entries(w.roster).map(([id,r])=>({id,name:r.name,score:r.merit})):
   values(w.alliances).map(a=>{tally(w,a,c.now);return {id:a.id,name:a.name,score:Math.floor(a.points),cities:a.cities.length}})
  return {rows:rows.sort((a,b)=>b.score-a.score||a.id.localeCompare(b.id)).slice(0,100)}
 }
 }
}

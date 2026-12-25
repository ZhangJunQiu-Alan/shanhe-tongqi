import {cfg,check,own,byId,str,sum,values,integer,object,DAY,type Data} from './config.ts'
import {uid,newAlliance,type Job,type Link,type Player,type Realm,type Alliance,type Message} from './model.ts'
import {need,pay,accelerate,record,effect} from './economy.ts'
import {N,index} from './hex.ts'
import type {Context} from './context.ts'
import type {ScoutReport} from './scout.ts'
import {disband,honor,tally} from './war.ts'
import {clean,mask,reasons,speak,MUTE,REPORTERS,type Complaint} from './moderation.ts'
import {appraise,strongest} from './power.ts'

// 盟友可助之事：营造与兵种进阶
const aided=(j:Job)=>j.kind==='build'||j.kind==='corps'
export function coordinate(d:Data){
 const pt={q:integer(d.q,-N,N),r:integer(d.r,0,N-1)}
 check(index(pt)>=0,'坐标超出地图')
 return pt
}
export function guild(w:Realm,p:Player){
 check(p.allianceId,'请先加入同盟')
 return own(w.alliances,p.allianceId)
}
export const roles=['leader','deputy','officer','member']
export const rank=(a:Alliance,id:string)=>roles.indexOf(own(a.roles,id))
const canInvite=(a:Alliance|undefined,p:Player)=>!!a&&roles.slice(0,3).includes(a.roles[p.id])
const room=(a:Alliance)=>Object.keys(a.roles).length<a.capacity
const blocked=(a:Player,b:Player)=>a.blocked?.includes(b.id)||b.blocked?.includes(a.id)
const inviteKey=(allianceId:string,playerId:string)=>allianceId+':'+playerId
export function syncMembers(c:Context,a:Alliance){
 for(const id of Object.keys(a.roles))c.player(id)
}
function applyMembership(c:Context,p:Player,a:Alliance,role:string){
 p.allianceId=a.id;a.roles[p.id]=role;record(p,'join')
 for(const other of values(c.w.alliances))other.applications=other.applications.filter(id=>id!==p.id)
 for(const [k,x] of Object.entries(c.w.invites??{}))if(x.to===p.id)delete c.w.invites![k]
}
export function leave(c:Context,a:Alliance,id:string){
 const p=c.player(id)
 check(!values(c.w.marches).some(m=>m.playerId===id),'请先召回全部队伍')
 if(a.roles[id]==='leader'){
  check(Object.keys(a.roles).length===1,'请先移交盟主')
  for(const city of a.cities)c.w.cities[city].allianceId=null
  delete c.w.alliances[a.id];disband(c.w,a.id)
  delete c.w.chat[a.id]
 }
 delete a.roles[id];p.allianceId=null
 for(const [k,x] of Object.entries(c.w.invites??{}))if(x.from===id||!Object.hasOwn(c.w.alliances,x.allianceId))delete c.w.invites![k]
 for(const g of a.groups){g.members=g.members.filter(x=>x!==id);if(g.leader===id)g.leader=null}
 c.push('alliance.update',null,[id])
}
export function alliance(c:Context,p:Player,type:string,d:Data){
 const w=c.w
 need(p,cfg.rules.gate.alliance)
 let a:Alliance
 switch(type){
 case 'alliance.search':{
  const query=d.query===undefined?'':str(d.query,24,0)
  return {alliances:values(w.alliances).filter(a=>a.name.includes(query)||a.id===query).slice(0,50).map(({id,name,roles,cities,capacity,open})=>({id,name,count:Object.keys(roles).length,cities,capacity,open:!!open}))}
 }
 case 'alliance.create':{
  const name=clean(str(d.name,16))
  check(!p.allianceId&&!values(w.alliances).some(a=>a.name===name),'已有同盟或名称已使用')
  pay(p,{coin:cfg.rules.allianceCost})
  a=newAlliance(uid(),name,effect(p,'embassy').members,c.now)
  a.open=d.open===true
  w.alliances[a.id]=a;applyMembership(c,p,a,'leader')
  break
 }
 case 'alliance.apply':{
  a=own(w.alliances,str(d.allianceId))
  check(!p.allianceId&&!a.applications.includes(p.id)&&Object.keys(a.roles).length<a.capacity,'无法重复申请或同盟已满')
  // 门户洞开之盟，来者即入，不必等人批复
  if(a.open)applyMembership(c,p,a,'member');else a.applications.push(p.id)
  break
 }
 case 'alliance.invite':{
  a=guild(w,p)
  check(canInvite(a,p),'无权邀请入盟')
  const id=str(d.playerId)
  check(Object.hasOwn(w.roster,id),'未找到该玩家')
  const target=c.player(id)
  check(!target.allianceId&&room(a),'同盟已满或对方已有同盟')
  check(!blocked(p,target),'无法邀请该玩家')
  const day=Math.floor((c.now+8*3600000)/DAY),quota=p.inviteQuota
  const count=quota?.day===day?quota.count:0
  check(count<30,'今日邀请次数已达上限')
  const invites=w.invites??={},k=inviteKey(a.id,id)
  for(const [key,x] of Object.entries(invites))if(x.until<=c.now||!Object.hasOwn(w.roster,x.to))delete invites[key]
  check(!invites[k],'入盟邀请已发送')
  const invite={allianceId:a.id,until:c.now+3*DAY}
  invites[k]={...invite,from:p.id,to:id}
  p.inviteQuota={day,count:count+1}
  c.mail(target,'入盟邀请',`${p.name}邀请你加入${a.name}。邀请有效期为3天。`).invite=invite
  return {invite}
 }
 case 'alliance.accept':{
  const id=str(d.allianceId),x=w.invites?.[inviteKey(id,p.id)]
  check(!p.allianceId,'你已加入同盟')
  check(x&&x.until>c.now&&Object.hasOwn(w.alliances,id),'入盟邀请已失效')
  a=w.alliances[id]
  check(p.id!==x.from&&Object.hasOwn(w.roster,x.from)&&Object.hasOwn(a.roles,x.from),'入盟邀请已失效')
  check(room(a),'同盟人数已满')
  check(!blocked(p,c.player(x.from)),'入盟邀请已失效')
  applyMembership(c,p,a,'member')
  break
 }
 default:{
  a=guild(w,p)
  const level=rank(a,p.id)
  switch(type){
  case 'alliance.info':tally(w,a,c.now);return {alliance:a,members:Object.keys(a.roles).map(id=>({id,...w.roster[id]})),rallies:values(w.rallies).filter(r=>r.allianceId===a.id).map(r=>({...r,participants:[...new Set(r.marchIds.map(id=>w.marches[id]?.playerId).filter(Boolean))]})),
   requests:Object.keys(a.roles).flatMap(id=>c.player(id).queues.filter(aided).map(j=>({playerId:id,queueId:j.id,kind:j.kind,target:j.target,end:j.end})))}
  case 'alliance.approve':case 'alliance.reject':{
   const id=str(d.playerId)
   check(level<=2&&a.applications.includes(id),'无权审批或申请已失效')
   if(type==='alliance.approve'){
    const target=c.player(id)
    check(!target.allianceId&&Object.keys(a.roles).length<a.capacity,'同盟已满或对方已有同盟')
    applyMembership(c,target,a,'member')
   }else a.applications.splice(a.applications.indexOf(id),1)
   break
  }
  case 'alliance.leave':leave(c,a,p.id);break
  case 'alliance.door':check(level<=1,'无权调整职位');a.open=d.open===true;break
  case 'alliance.kick':{
   const id=str(d.playerId)
   check(level<=1&&level<rank(a,id),'无权移除该成员')
   leave(c,a,id);break
  }
  case 'alliance.setRole':{
   const id=str(d.playerId),role=str(d.role)
   check(level===0&&id!==p.id&&Object.hasOwn(a.roles,id)&&roles.includes(role),'无权调整职位')
   if(role==='leader'){a.roles[p.id]='deputy';a.capacity=effect(c.player(id),'embassy').members}
   a.roles[id]=role;break
  }
  case 'alliance.donate':{
   check((p.daily.donate??0)<cfg.rules.donationLimit,'今日捐献已达上限')
   pay(p,{coin:cfg.rules.donation});a.funds+=cfg.rules.donation;honor(p,cfg.war.honor.donate);record(p,'donate');break
  }
  case 'alliance.tech':{
   const tech=byId(cfg.season.allianceTechs,d.techId),n=a.techs[tech.id]??0,cost=(1+n)*cfg.rules.allianceResearch
   check(level<=1&&n<tech.maxLevel&&a.funds>=cost,'权限或同盟资金不足，或已满级')
   syncMembers(c,a);a.funds-=cost;a.techs[tech.id]=n+1;break
  }
  case 'alliance.help':{
   const id=str(d.playerId)
   check(id!==p.id&&Object.hasOwn(a.roles,id),'只能帮助其他盟友')
   const target=c.player(id),j=byId(target.queues,d.queueId)
   check(aided(j)&&!j.helpers.includes(p.id)&&j.helpers.length<cfg.rules.helpLimit,'已帮助或次数已满')
   j.helpers.push(p.id);accelerate(target,w,j,c.now,Math.max(cfg.rules.helpSeconds,(j.end-j.start)*w.scale/1000*cfg.rules.helpShare));break
  }
  case 'alliance.mark':{
   check(level<=2,'无权设置标记')
   a.marks.unshift({...coordinate(d),text:clean(str(d.text,48))});a.marks.length=Math.min(20,a.marks.length);break
  }
  }
 }
 }
 c.push('alliance.update',a,Object.keys(a.roles))
 return {alliance:p.allianceId?a:null,...(type==='alliance.accept'?{player:p}:{})}
}
// 屏蔽只对自己生效，对方不会得知
export function block(c:Context,p:Player,type:string,id:string){
 p.blocked??=[]
 if(type==='player.block'){
  check(id!==p.id&&Object.hasOwn(c.w.roster,id),'无法屏蔽该玩家')
  check(p.blocked.length<100,'屏蔽名单已满')
  if(!p.blocked.includes(id))p.blocked.push(id)
 }else p.blocked=p.blocked.filter(x=>x!==id)
 return {player:p}
}
// 私信另存，不随区服整体读写
const dmKey=(w:Realm,a:string,b:string)=>`dm:${w.id}:${[a,b].sort().join(':')}`
export function wipeLetters(c:Context,p:Player){
 for(const id of Object.keys(p.peers)){
  c.db.remove(dmKey(c.w,p.id,id))
  if(Object.hasOwn(c.w.roster,id))delete c.player(id).peers[p.id]
 }
}
function remember(p:Player,id:string,at:number,unread:number){
 p.peers[id]={at,unread:unread?(p.peers[id]?.unread??0)+unread:0}
 const ids=Object.keys(p.peers)
 if(ids.length>50)delete p.peers[ids.sort((a,b)=>p.peers[a].at-p.peers[b].at)[0]]
}
// 随话附上的坐标或战报
function attach(c:Context,p:Player,d:Data):Link|undefined{
 if(d.link===undefined||d.link===null)return
 object(d.link)
 if(d.link.kind==='pos'){const pt=coordinate(d.link);return {kind:'pos',...pt}}
 check(d.link.kind==='report')
 const meta=byId(p.reports,d.link.id),id=uid()
 // 另存一份，原主删去战报后旁人仍可看
 c.db.put('shared:'+id,{at:c.now,report:c.db.get('report:'+p.id+':'+meta.id)},c.now+7*86400000)
 return {kind:'report',id,title:meta.title,won:meta.won}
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
   alliance:a?{id:a.id,name:a.name,role:a.roles[id]}:null,skin:target.skin??'',online:c.online(w.id,id),seen:target.seen,home:target.home,heroes,
   friend:p.friends.includes(id),blocked:p.blocked?.includes(id)??false,sameAlliance:!!a&&a.id===p.allianceId,
   canInvite:!!own&&id!==p.id&&!a&&p.buildings.keep>=cfg.rules.gate.alliance&&canInvite(own,p)&&room(own)&&!blocked(p,target)&&
    (quota?.day!==day||quota.count<30)&&(w.invites?.[inviteKey(own.id,id)]?.until??0)<=c.now}
 }
 case 'scout.shared':{
  const id=str(d.id),x=c.db.get<{allianceId:string,report:ScoutReport}>('shared:'+id)
  check(x&&p.allianceId===x.allianceId&&Object.hasOwn(guild(w,p).roles,p.id),'侦察报告已过期或不可查看')
  return {report:x.report}
 }
 case 'report.shared':{
  const x=c.db.get<{report:unknown}>('shared:'+str(d.id));check(x,'此战报已过期')
  return {report:x.report}
 }
 case 'friend.add':case 'friend.remove':{
  const id=str(d.playerId)
  if(type==='friend.add'){
   check(id!==p.id&&Object.hasOwn(w.roster,id),'未找到该玩家');check(p.friends.length<50,'好友已满')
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
  check(channel==='world'||channel==='alliance'||channel==='private')
  const peer=channel==='private'?str(d.to):null
  if(peer)check(peer!==p.id&&Object.hasOwn(w.roster,peer),'未找到该玩家')
  const a=channel==='alliance'?guild(w,p):null
  const history=peer?c.db.get<Message[]>(dmKey(w,p.id,peer))??[]:w.chat[a?.id??'world']??=[]
  if(type==='chat.history'){
   const messages=history.filter(m=>!p.blocked?.includes(m.playerId))
   if(peer&&p.peers[peer]?.unread){p.peers[peer].unread=0;return {messages,player:p}}
   return {messages}
  }
  if(type==='chat.report'){
   const message=byId(history,d.messageId),reason=str(d.reason)
   need(p,5);check(message.playerId!==p.id&&reasons.includes(reason),'无法举报该消息')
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
   c.db.put('shared:'+id,{allianceId:a.id,report:mail.payload},c.now+DAY*cfg.logistics.scout.shareDays)
   link={kind:'scout',id,title:mail.title}
  }else link=attach(c,p,d)
  const member=p.allianceId?w.alliances[p.allianceId]:undefined
  const message:Message={id:uid(),channel,playerId:p.id,name:p.name,text,at:c.now,keep:p.buildings.keep,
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

import {disband,honor,tally} from './war.ts'
import {accelerate,effect,need,pay,record} from '../city/economy.ts'
import {DAY,type Data,byId,cfg,check,own,str,values} from '../core/config.ts'
import type {Context} from '../core/context.ts'
import {type Alliance,type Job,type Player,type Realm,newAlliance,uid} from '../core/model.ts'
import {clean} from '../core/moderation.ts'
import {blocked,coordinate} from '../social/social.ts'

// 盟友可助之事：营造与兵种进阶
const aided=(j:Job)=>j.kind==='build'||j.kind==='corps'
export function guild(w:Realm,p:Player){
 check(p.allianceId,'请先加入同盟')
 return own(w.alliances,p.allianceId)
}
export const roles=['leader','deputy','officer','member']
export const rank=(a:Alliance,id:string)=>roles.indexOf(own(a.roles,id))
export const canInvite=(a:Alliance|undefined,p:Player)=>!!a&&roles.slice(0,3).includes(a.roles[p.id])
export const room=(a:Alliance)=>Object.keys(a.roles).length<a.capacity
export const inviteKey=(allianceId:string,playerId:string)=>allianceId+':'+playerId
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

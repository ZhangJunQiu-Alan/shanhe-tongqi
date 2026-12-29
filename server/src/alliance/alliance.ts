import {appearance} from './cosmetics.ts'
import {disband,survey,tally} from './war.ts'
import {allow,can,clear,credit,deed,deposit,draw,levelOf,net,powers,readPurse,scale,spend} from './ledger.ts'
import {log,readLog,wares} from './log.ts'
import {board,brief,dropBoard} from './notice.ts'
import {tasks} from './tasks.ts'
import {shop} from './shop.ts'
import {studySpeed} from './perks.ts'
import {accelerate,capacity,effect,need,pay,record} from '../city/economy.ts'
import {DAY,type Data,Failure,byId,cfg,check,integer,object,own,str,sum,values,type Amounts} from '../core/config.ts'
import type {Context} from '../core/context.ts'
import {type Alliance,canHelp,helpJobs,type Job,type Player,type Realm,type Recruit,ms,newAlliance,uid} from '../core/model.ts'
import {key} from '../core/hex.ts'
import {showNode} from '../world/nodes.ts'
import {returnHome} from '../world/march.ts'
import {cancelRally,uproot} from '../world/rally.ts'
import {rallyView} from '../world/hunt.ts'
import {clean} from '../core/moderation.ts'
import {blocked,coordinate} from '../social/social.ts'

const A=cfg.alliance
const pleas=({w,now}:Context,a:Alliance,me:string)=>Object.keys(a.roles).flatMap(id=>(w.roster[id].help??[]).filter(j=>j.end>now).map(({helpers,cap,...j})=>({playerId:id,...j,helped:!!helpers?.includes(me),full:!!helpers&&helpers.length>=cap})))
const helpable=(p:Player,target:Player,j:Job)=>canHelp(j)&&j.asked!==false&&!j.helpers.includes(p.id)&&j.helpers.length<effect(target,'embassy').helps
function lend(c:Context,a:Alliance,p:Player,target:Player,j:Job){
 j.helpers.push(p.id);record(p,'help');deed(c,a,'help')
 accelerate(target,c.w,j,c.now,Math.max(cfg.rules.helpSeconds,(j.end-j.start)*c.w.scale/1000*cfg.rules.helpShare))
}
// 求助与受助只推此人的几条，免得全盟每次都重取同盟资料；by 为出手或求助之人
function tellPleas(c:Context,a:Alliance,target:Player,by:string){
 const help=helpJobs(target);c.w.roster[target.id].help=help
 c.push('alliance.pleas',{playerId:target.id,by,requests:help.map(({helpers,cap,...j})=>({playerId:target.id,...j,full:helpers.length>=cap}))},Object.keys(a.roles))
}
export function guild(w:Realm,p:Player){
 check(p.allianceId,'请先加入同盟')
 return own(w.alliances,p.allianceId)
}
export const roles=Object.keys(A.ranks)
export const rank=(a:Alliance,id:string)=>A.ranks[own(a.roles,id)]
// 各职位名额：基数取同盟等级对应的成员上限，人数减少时现任不动；max 为 null 即不限
export const quota=(a:Alliance)=>Object.fromEntries(roles.map(r=>{
 const q=A.quota[r]??null
 return [r,{used:values(a.roles).filter(x=>x===r).length,max:q&&q.base+(q.per?Math.floor(Math.max(0,a.capacity-A.quotaFrom)/q.per):0)}]
}))
const vacant=(a:Alliance,role:string)=>{const x=quota(a)[role];return x.max===null||x.used<x.max}
// 可受托分配资源的管理职位
const staffed=(role:string|undefined)=>!!role&&role!=='member'&&role!=='elite'
const modes=['open','direct','review']
const modeOf=(x:unknown)=>{check(modes.includes(x as string),'招募方式有误');return x as Recruit['mode']}
// 招募条件，0 为不设
export function fit(c:Context,a:Alliance,id:string){
 const {power,keep}=a.recruit
 return (!power||c.might(id)>=power)&&(!keep||(c.players.get(id)?.buildings.keep??c.w.roster[id]?.keep??1)>=keep)
}
export const canInvite=(a:Alliance|undefined,p:Player)=>!!a&&can(a,p.id,'invite')
export const room=(a:Alliance)=>Object.keys(a.roles).length<a.capacity
export const inviteKey=(allianceId:string,playerId:string)=>allianceId+':'+playerId
export function syncMembers(c:Context,a:Alliance){
 for(const id of Object.keys(a.roles))c.player(id)
}
const withdraw=(a:Alliance,id:string)=>{a.applications=a.applications.filter(x=>x!==id);delete a.asked[id]}
// 过期的申请随查随清；期限待定时长期有效
function expire(c:Context,a:Alliance){
 const hours=A.join.applyHours
 if(hours)for(const id of a.applications)if((a.asked[id]?.at??0)+ms(c.w,hours*3600)<=c.now)withdraw(a,id)
}
function rested(c:Context,p:Player){
 const hours=A.join.cooldownHours
 check(!hours||!p.quitAt||p.quitAt+ms(c.w,hours*3600)<=c.now,'退盟不久，暂时不能加入新的同盟')
}
// 名称、简称与旗徽
function dress(w:Realm,a:Alliance,d:Data){
 if(d.name!==undefined){
  const name=clean(str(d.name,16))
  check(!values(w.alliances).some(x=>x!==a&&x.name===name),'已有同盟或名称已使用');a.name=name
 }
 if(d.tag!==undefined){
  const tag=clean(str(d.tag))
  check([...tag].length>=A.tag.min&&[...tag].length<=A.tag.max,`简称须为${A.tag.min}至${A.tag.max}字`);a.tag=tag
 }
 if(d.badge!==undefined){
  object(d.badge)
  a.badge={form:integer(d.badge.form,0,A.badge.forms-1),color:integer(d.badge.color,0,A.badge.colors.length-1)}
 }
 if(d.intro!==undefined)a.intro=clean(str(d.intro,A.intro,0))
}
// 同盟科技到时即成，各项各计
export function studyTick(c:Context){
 for(const a of values(c.w.alliances))for(const [id,x] of Object.entries(a.research))if(x.end<=c.now){
  syncMembers(c,a);a.techs[id]=(a.techs[id]??0)+1;delete a.research[id]
  log(c,a,'event',{kind:'studied',id,level:a.techs[id]})
  c.push('alliance.update',a,Object.keys(a.roles))
 }
 // 旧档里募齐而未开工的，补开一次
 for(const a of values(c.w.alliances))for(const id of Object.keys(a.study))if(!a.research[id])try{begin(c,a,id)}catch(e){if(!(e instanceof Failure))throw e}
}
// 科技下一级的门槛与用料；所捐之物按科技各记各的
function lesson(a:Alliance,id:unknown){
 const tech=byId(A.techs,id),n=a.techs[tech.id]??0
 check(n<tech.maxLevel,'该科技已满级')
 check(!a.research[tech.id],'该科技正在研究，无须再捐')
 check(a.level>=tech.level,`同盟达到${tech.level}级后可研究`)
 const lack=tech.needs.find(x=>(a.techs[x.id]??0)<x.level)
 if(lack)check(false,`需先将「${byId(A.techs,lack.id).name}」研究至${lack.level}级`)
 return {tech,cost:scale(tech.cost,n+1),seconds:tech.seconds*(n+1)}
}
// 料齐即开工，多项可并行
function begin(c:Context,a:Alliance,id:string){
 const {tech,cost,seconds}=lesson(a,id),have=a.study[tech.id]??{}
 if(Object.entries(cost).some(([k,n])=>(have[k]??0)<n))return
 delete a.study[tech.id]
 a.research[tech.id]={start:c.now,end:c.now+ms(c.w,Math.ceil(seconds*100/(100+studySpeed(c.w,a))))}
}
function applyMembership(c:Context,p:Player,a:Alliance,role:string){
 p.allianceId=a.id;a.roles[p.id]=role;a.ledger[p.id]??={total:0,season:0,balance:0};record(p,'join')
 if(role!=='leader')log(c,a,'event',{kind:'join',by:p.id})
 for(const other of values(c.w.alliances))if(other.applications.includes(p.id))withdraw(other,p.id)
 for(const [k,x] of Object.entries(c.w.invites??{}))if(x.to===p.id)delete c.w.invites![k]
}
export function leave(c:Context,a:Alliance,id:string,why:'leave'|'kick'='leave',by=id){
 const p=c.player(id),last=a.roles[id]==='leader'
 if(last){
  check(Object.keys(a.roles).length===1,'请先移交盟主')
  survey(c)
  for(const city of a.cities)Object.assign(c.w.cities[city],{allianceId:null,project:null,safe:0,idle:false})
  c.push('land',{})
  delete c.w.alliances[a.id];disband(c.w,a.id)
  delete c.w.chat[a.id];delete c.w.chat['war:'+a.id];dropBoard(c.w,a.id)
 }else log(c,a,'event',why==='kick'?{kind:'kick',by,to:id}:{kind:'leave',by:id})
 clear(c,a,id,last?'disband':why)
 a.stewards=a.stewards.filter(x=>x!==id);delete a.roles[id];p.allianceId=null;p.quitAt=c.now
 if(c.w.roster[id])c.w.roster[id].allianceId=null // 名册随即改准，下面撤军方认得敌友
 for(const o of a.orders)if(o.to)o.to=o.to.filter(x=>x!==id)
 for(const [k,x] of Object.entries(c.w.invites??{}))if(x.from===id||!Object.hasOwn(c.w.alliances,x.allianceId))delete c.w.invites![k]
 for(const g of a.groups){g.members=g.members.filter(x=>x!==id);if(g.leader===id)g.leader=null}
 // 被移出者的队伍与客居其城的盟友各自回家
 const seats=new Set([...(p.home?[key(p.home)]:[]),...values(c.w.holds).filter(h=>h.playerId===id).map(h=>key(h))])
 for(const m of values(c.w.marches)){
  if(!c.w.marches[m.id]||m.status==='returning')continue
  if(m.playerId===id){
   if(m.status==='waiting'||m.hush)uproot(c,m)
   else{
    const r=m.rallyId?c.w.rallies[m.rallyId]:undefined
    if(r?.leader===id)cancelRally(c,r)
    else{
     if(r){r.marchIds=r.marchIds.filter(x=>x!==m.id);if(r.marchIds.length<(r.kind==='hunt'?1:A.rally.min))cancelRally(c,r)}
     if(m.action!=='gather'||m.status!=='working')returnHome(c,m)
    }
   }
  }else if(seats.has(key(m.from))&&(m.status==='waiting'||m.hush))uproot(c,m)
  else if(m.status==='stationed'&&seats.has(key(m.to)))returnHome(c,m)
 }
 // 双方仍在采集的地块，敌友标记重发一遍
 for(const m of values(c.w.marches))if(m.action==='gather'&&m.status==='working'&&(m.playerId===id||Object.hasOwn(a.roles,m.playerId)))showNode(c,m.to,m.playerId)
 c.push('alliance.update',null,[id])
}
export function alliance(c:Context,p:Player,type:string,d:Data){
 const w=c.w
 need(p,cfg.rules.gate.alliance)
 let a:Alliance
 switch(type){
 case 'alliance.search':{
  const query=d.query===undefined?'':str(d.query,24,0)
  const alliances=values(w.alliances),hasAlliances=alliances.length>0
  const matches=alliances.filter(a=>a.name.includes(query)||a.tag.includes(query)||a.id===query)
  const checkedPower=new Map<string,number>()
  const might=(id:string)=>{
   if(!checkedPower.has(id))checkedPower.set(id,c.might(id))
   return checkedPower.get(id)!
  }
  const row=({id,name,tag,badge,level,intro,roles,cities,capacity,recruit}:Alliance)=>{
   const members=Object.keys(roles)
   return {id,name,tag,badge,level,intro,count:members.length,cities,capacity,recruit,
    power:sum(members.map(might)),leader:w.roster[members.find(id=>roles[id]==='leader')??'']?.name??''}
  }
  if(['by','mode','vacant','fit','page'].every(k=>d[k]===undefined))return {alliances:matches.slice(0,50).map(row)}
  const by=d.by===undefined?'all':d.by
  check(by==='advice'||by==='power'||by==='all','同盟排序有误')
  const mode=d.mode===undefined?undefined:modeOf(d.mode)
  check(d.vacant===undefined||typeof d.vacant==='boolean','未满员筛选有误')
  check(d.fit===undefined||typeof d.fit==='boolean','招募条件筛选有误')
  const page=d.page===undefined?1:integer(d.page,1),size=by==='advice'?3:6,offset=(page-1)*size
  const fits=({recruit:r}:Alliance)=>r.mode==='open'||((!r.keep||p.buildings.keep>=r.keep)&&(!r.power||might(p.id)>=r.power))
  const eligible=matches.filter(a=>(mode===undefined||a.recruit.mode===mode)&&
   (!(d.vacant||by==='advice')||room(a))).map(a=>({a,fit:fits(a)})).filter(x=>!(d.fit||by==='advice')||x.fit)
  const total=eligible.length
  const result=({a,fit}:typeof eligible[number],entry:ReturnType<typeof row>)=>{
   const hours=A.join.applyHours
   const applied=a.applications.includes(p.id)&&(!hours||(a.asked[p.id]?.at??0)+ms(c.w,hours*3600)>c.now)
   return {...entry,fit,applied}
  }
  const created=(x:typeof eligible[number],y:typeof eligible[number])=>x.a.created-y.a.created
  eligible.sort(created)
  if(by==='all')return {total,hasAlliances,alliances:eligible.slice(offset,offset+size).map(x=>result(x,row(x.a)))}
  const ranked=eligible.map(x=>({...x,row:row(x.a)})).sort((x,y)=>y.row.power-x.row.power)
  return {total,hasAlliances,alliances:ranked.slice(offset,offset+size).map(x=>result(x,x.row))}
 }
 case 'alliance.create':{
  const name=clean(str(d.name,16))
  check(!p.allianceId,'已有同盟或名称已使用');rested(c,p)
  a=newAlliance(uid(),name,c.now);dress(w,a,d)
  pay(p,{coin:cfg.rules.allianceCost})
  if(d.mode!==undefined)a.recruit.mode=modeOf(d.mode)
  w.alliances[a.id]=a;applyMembership(c,p,a,'leader')
  break
 }
 case 'alliance.apply':{
  a=own(w.alliances,str(d.allianceId));expire(c,a);rested(c,p)
  const note=d.note===undefined?'':clean(str(d.note,A.join.note,0)),{mode}=a.recruit
  check(!p.allianceId,'你已加入同盟');check(!a.applications.includes(p.id),'已提交申请，请等候审批');check(room(a),'同盟人数已满')
  // 自由加入不看条件；达标直接加入；达标申请加入须等审批
  if(mode!=='open')check(fit(c,a,p.id),'未达到该同盟的入盟条件')
  if(mode==='review'){a.applications.push(p.id);a.asked[p.id]={at:c.now,note}}else applyMembership(c,p,a,'member')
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
  // 邀请人已无邀请权的，邀请作废；非自由加入按最新条件重验
  const from=c.player(x.from);check(canInvite(a,from)&&!blocked(p,from),'入盟邀请已失效');rested(c,p)
  if(a.recruit.mode!=='open')check(fit(c,a,p.id),'未达到该同盟的入盟条件')
  applyMembership(c,p,a,'member')
  break
 }
 // 个人贡献流水离盟后仍可查
 case 'alliance.purse':return readPurse(c,p,d)
 default:{
  a=guild(w,p)
  const level=rank(a,p.id)
  switch(type){
  case 'alliance.info':tally(w,a,c.now);expire(c,a);return {alliance:a,can:powers(a,p.id),quota:quota(a),...brief(w,a,p.id),
   members:Object.keys(a.roles).map(id=>{
    const {cosmeticAt,help,...r}=w.roster[id]
    return {id,...r,...appearance(c.players.get(id)??r,c.now),role:a.roles[id],online:id===p.id||c.online(w.id,id),...a.ledger[id]??{total:0,season:0,balance:0}}}),
   applicants:a.applications.filter(id=>w.roster[id]).map(id=>({id,name:w.roster[id].name,power:c.might(id),keep:w.roster[id].keep??1,note:a.asked[id]?.note??'',at:a.asked[id]?.at??0,fit:fit(c,a,id)})),
   rallies:values(w.rallies).filter(r=>r.allianceId===a.id).map(r=>rallyView(w,r)),
   requests:pleas(c,a,p.id)}
  case 'alliance.approve':case 'alliance.reject':{
   const id=str(d.playerId)
   expire(c,a);check(can(a,p.id,'approve')&&a.applications.includes(id),'无权审批或申请已失效')
   if(type==='alliance.approve'){
    const target=c.player(id)
    check(!target.allianceId,'对方已加入其他同盟');check(room(a),'同盟人数已满')
    if(a.recruit.mode!=='open')check(fit(c,a,id),'对方未达到入盟条件')
    applyMembership(c,target,a,'member')
   }else withdraw(a,id)
   break
  }
  case 'alliance.leave':check(!values(w.marches).some(m=>m.playerId===p.id),'请先召回全部队伍');leave(c,a,p.id);break
  case 'alliance.recruit':{
   allow(a,p,'door','无权更改招募设置')
   const x=a.recruit
   a.recruit={mode:d.mode===undefined?x.mode:modeOf(d.mode),power:d.power===undefined?x.power:integer(d.power,0,1e12),keep:d.keep===undefined?x.keep:integer(d.keep,0,99)}
   break
  }
  case 'alliance.kick':{
   const id=str(d.playerId)
   check(can(a,p.id,'kick')&&level<rank(a,id),'无权移除该成员')
   leave(c,a,id,'kick',p.id);break
  }
  case 'alliance.setRole':{
   const id=str(d.playerId),role=str(d.role)
   check(can(a,p.id,'role')&&id!==p.id&&Object.hasOwn(a.roles,id)&&roles.includes(role),'无权调整职位')
   const was=a.roles[id];check(was!==role,'已是该职位')
   // 转让盟主：原盟主有副盟主空缺则任副盟主，否则接任对方原职
   if(role==='leader'){a.roles[id]=role;a.roles[p.id]=vacant(a,'deputy')?'deputy':was;log(c,a,'event',{kind:'role',by:p.id,to:p.id,id:a.roles[p.id]})}
   else{check(vacant(a,role),`${cfg.labels[role as keyof typeof cfg.labels]??role}名额已满`);a.roles[id]=role}
   log(c,a,'event',{kind:'role',by:p.id,to:id,id:role})
   a.stewards=a.stewards.filter(x=>staffed(a.roles[x]))
   break
  }
  case 'alliance.donate':{
   check((p.daily.donate??0)<cfg.rules.donationLimit,'今日捐献已达上限')
   const kind=d.kind===undefined?'coin':str(d.kind),{amount,points}=own(A.donate,kind)
   // 先抵从仓库分得之数，抵掉的部分不计贡献与进度
   const got=net(a,p.id,kind,amount),gain=Math.round(points*got/amount)
   pay(p,{[kind]:amount});deposit(c,a,{[kind]:amount},'donate',{by:p.id})
   if(got){credit(c,a,p.id,gain,'donate');record(p,'donate');deed(c,a,'donate')}
   c.push('alliance.update',a,Object.keys(a.roles));return {alliance:a,player:p,points:gain}
  }
  // 由仓库补足某项科技所缺，即刻开工
  case 'alliance.fund':{
   allow(a,p,'spend','请由官员以上动用同盟仓库')
   const {tech,cost}=lesson(a,d.techId),have=a.study[tech.id]??{}
   spend(c,a,Object.fromEntries(Object.entries(cost).map(([k,n])=>[k,n-(have[k]??0)])),'research',{by:p.id,id:tech.id})
   a.study[tech.id]=cost;begin(c,a,tech.id);break
  }
  case 'alliance.study':{
   allow(a,p,'donate')
   const {tech,cost}=lesson(a,d.techId),kind=str(d.kind),gift=own(A.donate,kind)
   const have=a.study[tech.id]??={},n=Math.min((cost[kind]??0)-(have[kind]??0),gift.amount)
   check(n>0,'该项物资已募足');check((p.daily.donate??0)<cfg.rules.donationLimit,'今日捐献已达上限')
   const got=net(a,p.id,kind,n),points=got?Math.max(1,Math.round(gift.points*got/gift.amount)):0
   pay(p,{[kind]:n});have[kind]=(have[kind]??0)+n
   if(got){credit(c,a,p.id,points,'donate',{id:tech.id});record(p,'donate');deed(c,a,'donate');deed(c,a,'study')}
   log(c,a,'study',{kind:'study',by:p.id,id:tech.id,goods:{[kind]:n}})
   begin(c,a,tech.id);c.push('alliance.update',a,Object.keys(a.roles));return {alliance:a,player:p,points}
  }
  // 盟主荐举：只作指引，不限制捐献去向
  case 'alliance.advise':{
   allow(a,p,'advise','只有盟主可以推荐科技')
   const id=byId(A.techs,d.techId).id
   a.advice=a.advice.filter(x=>x!==id);if(d.on===true)a.advice.push(id)
   break
  }
  case 'alliance.entrust':{
   const id=str(d.playerId)
   check(can(a,p.id,'entrust'),'只有盟主可以授予资源分配权限')
   check(id!==p.id&&Object.hasOwn(a.roles,id)&&staffed(a.roles[id]),'只能授予副盟主、战神或官员')
   a.stewards=a.stewards.filter(x=>x!==id);if(d.on===true)a.stewards.push(id)
   log(c,a,'grant',{kind:d.on===true?'entrust':'revoke',by:p.id,to:id});break
  }
  // 分配资源：入对方仓库，装不下的走邮件
  case 'alliance.grant':{
   allow(a,p,'grant','没有资源分配权限')
   const id=str(d.playerId);check(Object.hasOwn(a.roles,id),'只能分配给本盟成员')
   object(d.goods);const goods=Object.fromEntries(Object.entries(d.goods).map(([k,n])=>{own(A.donate,k);return [k,integer(n,1,1e9)]}))
   check(Object.keys(goods).length,'请填写分配数量')
   spend(c,a,goods,'grant',{by:p.id,to:id});draw(a,id,goods);log(c,a,'grant',{kind:'grant',by:p.id,to:id,goods})
   const mate=c.player(id),room=capacity(mate,w),rest:Amounts={}
   for(const [k,n] of Object.entries(goods)){
    const x=Math.min(n,Math.max(0,Math.floor(room-mate.resources[k])))
    mate.resources[k]+=x;if(n>x)rest[k]=n-x
   }
   c.mail(mate,'同盟资源分配',`${p.name}从同盟仓库分配给你${wares(goods)}。${Object.keys(rest).length?'仓库已满，剩余物资可在此领取。':''}`,rest)
   c.push('alliance.update',a,Object.keys(a.roles));return {alliance:a,player:p}
  }
  case 'alliance.log':return readLog(c,a,d)
  case 'alliance.notices':case 'alliance.read':return board(c,a,p,type,d)
  case 'alliance.post':case 'alliance.unpost':case 'alliance.pin':case 'alliance.mail':{
   const out=board(c,a,p,type,d);c.push('alliance.update',a,Object.keys(a.roles));return out
  }
  case 'alliance.tasks':case 'alliance.claim':return tasks(c,a,p,type,d)
  case 'alliance.shop':case 'alliance.buy':return shop(c,a,p,type,d)
  case 'alliance.profile':allow(a,p,'profile','无权修改同盟资料');dress(w,a,d);c.push('land',{});break
  case 'alliance.upgrade':{
   allow(a,p,'upgrade','请由盟主或副盟主升级同盟')
   const now=levelOf(a);check(now.exp,'同盟已达最高等级');check(a.exp>=now.exp,'同盟经验不足')
   spend(c,a,now.cost,'upgrade',{by:p.id});a.exp-=now.exp;a.level++;a.capacity=Math.max(a.capacity,levelOf(a).members)
   log(c,a,'event',{kind:'level',level:a.level});c.chronicle(`${a.name}升至${a.level}级。`);break
  }
  case 'alliance.help':{
   const id=str(d.playerId)
   check(id!==p.id&&Object.hasOwn(a.roles,id),'只能帮助其他盟友')
   const target=c.player(id),j=byId(target.queues,d.queueId)
   check(helpable(p,target,j),'已帮助或次数已满')
   lend(c,a,p,target,j);tellPleas(c,a,target,p.id);return {player:p}
  }
  case 'alliance.ask':{
   const j=byId(p.queues,d.queueId)
   check(canHelp(j)&&j.asked===false,'此项已求助或不可求助')
   j.asked=true;tellPleas(c,a,p,p.id);return {player:p}
  }
  // 一键帮完所有能帮的；没有可帮的不算错，count 为零
  case 'alliance.helpAll':{
   let count=0
   for(const id of Object.keys(a.roles)){
    if(id===p.id||!w.roster[id].help?.some(j=>!j.helpers?.includes(p.id)&&j.end>c.now))continue
    const target=c.player(id)
    let some=false
    for(const j of [...target.queues])if(helpable(p,target,j)){lend(c,a,p,target,j);count++;some=true}
    if(some)tellPleas(c,a,target,p.id)
   }
   return {player:p,count,requests:pleas(c,a,p.id)}
  }
  case 'alliance.mark':{
   allow(a,p,'mark','无权设置标记')
   a.marks.unshift({...coordinate(d),text:clean(str(d.text,48))});a.marks.length=Math.min(20,a.marks.length);break
  }
  }
 }
 }
 c.push('alliance.update',a,Object.keys(a.roles))
 return {alliance:p.allianceId?a:null,...(type==='alliance.accept'?{player:p}:{})}
}

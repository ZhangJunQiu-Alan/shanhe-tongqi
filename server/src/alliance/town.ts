// 同盟城池的经营：类型效果、等级、设施与工程。与玩家主城无涉。
import {byId,cfg,check,own,str,sum,values,type Data} from '../core/config.ts'
import type {Context} from '../core/context.ts'
import {key} from '../core/hex.ts'
import {ms,type Player,type Realm,type Town} from '../core/model.ts'
import {effect,pay,record} from '../city/economy.ts'
import {allow,award,credit,deed,deposit,net,scale,spend} from './ledger.ts'
import {log,type When} from './log.ts'
import {fee,payFor} from './upkeep.ts'
import {farmsOf} from './farm.ts'
import {guild,syncMembers} from './alliance.ts'
import {effectOf,sites} from './perks.ts'
import {survey,tally} from './war.ts'

const A=cfg.alliance
function price(w:Realm,id:string,target:string){
 const c=sites.get(id)!,x=w.cities[id]
 if(target==='level')return x.level<A.city.maxLevel?{cost:scale(A.city.cost,c.tier*x.level),seconds:A.city.seconds*x.level}:null
 const f=byId(A.facilities,target),n=x.works[f.id]??0
 return f.open&&f.type===c.type&&n<f.maxLevel?{cost:scale(A.city.facilityCost,c.tier*(n+1)),seconds:A.city.facilitySeconds*(n+1)}:null
}
export const townPush=(c:Context,id:string)=>{
 const s=sites.get(id)!,x=c.w.cities[id]
 c.push('map.update',{q:s.q,r:s.r,...x,holder:c.w.alliances[x.allianceId??'']?.name??null,cityId:id})
}
// 尚未动工的工程：已募物资退回同盟仓库
export function refund(c:When,x:Town){
 const a=c.w.alliances[x.allianceId??'']
 if(a&&x.project&&!x.project.end)deposit(c,a,x.project.have,'refund')
 x.project=null
}
function begin(c:Context,id:string){
 const w=c.w,p=w.cities[id].project!
 if(Object.entries(p.need).some(([k,n])=>(p.have[k]??0)<n))return
 p.start=c.now;p.end=c.now+ms(w,price(w,id,p.target)!.seconds)
}
export function townTick(c:Context){
 for(const [id,x] of Object.entries(c.w.cities)){
  const p=x.project
  if(!p?.end||p.end>c.now)continue
  const a=c.w.alliances[x.allianceId??'']
  // 先按原有等级结清此前所产
  if(a){syncMembers(c,a);tally(c.w,a,c.now)}
  survey(c);x.project=null
  if(p.target==='level'){x.level++;award(a,'build','cityLevel',x.level)}
  else{x.works[p.target]=(x.works[p.target]??0)+1;award(a,'build','facility',x.works[p.target])}
  townPush(c,id);c.push('land',{})
  if(a){deed(c,a,'build');log(c,a,'event',{kind:'built',id,part:p.target,level:p.target==='level'?x.level:x.works[p.target]})}
  if(a)c.push('alliance.update',a,Object.keys(a.roles))
 }
}
export function town(c:Context,p:Player,type:string,d:Data){
 const w=c.w,a=guild(w,p),id=str(d.cityId),x=own(w.cities,id),site=sites.get(id)!,k=key(site)
 const view=()=>({...x,id})
 if(type==='town.info'){
  const ours=x.allianceId===a.id
  const due=ours?fee(w,id):null
  return {town:view(),upkeep:due===null?null:{food:due,next:w.upkeepAt},farms:ours?farmsOf(w,a,id):[],effect:effectOf(w,id),left:Math.max(0,A.cityDonations-(p.daily.townDonate??0)),
   garrison:ours?values(w.marches).filter(m=>m.status==='stationed'&&key(m.to)===k).map(m=>({marchId:m.id,playerId:m.playerId,name:w.roster[m.playerId]?.name??'',troops:sum(c.player(m.playerId).teams[m.teamId].troops)})):[],
   next:{level:site.type?price(w,id,'level'):null,facilities:Object.fromEntries(A.facilities.filter(f=>f.open&&f.type===site.type).map(f=>[f.id,price(w,id,f.id)]))}}
 }
 check(x.allianceId===a.id,'此城不归本盟所有')
 check(site.type,'关隘暂不可建设')
 if(type==='town.restore'){
  allow(a,p,'spend','请由官员以上动用同盟仓库')
  const due=fee(w,id)
  check(x.idle&&due!==null&&A.upkeep.resume==='manual','此城无须补缴，或将在下次维护时自动恢复')
  tally(w,a,c.now);check(payFor(c,a,id,due),'同盟仓库粮食不足')
 }
 let points=0
 switch(type){
 case 'town.plan':{
  allow(a,p,'plan','请由官员以上规划建设')
  check(!x.project,'该城已有工程，请先完成或撤销')
  const target=str(d.target),next=price(w,id,target)
  check(next,'已达上限，或此城不可建造该设施')
  if(target!=='level')check((x.works[target]??0)<x.level,'设施等级不可高于城池等级')
  x.project={target,need:next.cost,have:{},start:0,end:0};break
 }
 case 'town.cancel':{
  allow(a,p,'plan','请由官员以上规划建设')
  check(x.project&&!x.project.end,'没有可撤销的工程')
  refund(c,x);break
 }
 case 'town.donate':{
  const kind=str(d.kind),gift=own(A.donate,kind),j=x.project
  check(j&&!j.end,'该城目前没有募集中的工程')
  const lack=(j.need[kind]??0)-(j.have[kind]??0),n=Math.min(lack,gift.amount)
  check(n>0,'该项物资已募足')
  check((p.daily.townDonate??0)<A.cityDonations,'今日建设捐献已达上限')
  pay(p,{[kind]:n});j.have[kind]=(j.have[kind]??0)+n
  const got=net(a,p.id,kind,n);points=got?Math.max(1,Math.round(gift.points*got/gift.amount)):0
  if(got){credit(c,a,p.id,points,'build',{id});record(p,'townDonate');deed(c,a,'townDonate')}
  begin(c,id);break
 }
 case 'town.fund':{
  allow(a,p,'spend','请由官员以上动用同盟仓库')
  const j=x.project
  check(j&&!j.end,'该城目前没有募集中的工程')
  spend(c,a,Object.fromEntries(Object.entries(j.need).map(([k,n])=>[k,n-(j.have[k]??0)])),'build',{by:p.id,id})
  j.have={...j.need};begin(c,id);break
 }
 }
 townPush(c,id);c.push('alliance.update',a,Object.keys(a.roles))
 return {alliance:a,town:view(),...(type==='town.donate'?{player:p,points}:{})}
}
export const aidCap=(p:Player)=>effect(p,'embassy').aid

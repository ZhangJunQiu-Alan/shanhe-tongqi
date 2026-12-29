import type {Storage} from './storage.ts'
import {cfg,check,integer,object,resources,str,type Data} from './config.ts'
import {ATLAS,SEASON_SCHEMA,helpJobs,dayOf,ms,newRealm,newPlayer,raze,refit,refitRealm,seasonInfo,uid,type Player,type Realm} from './model.ts'
import {Context,nextWake,type Push} from './context.ts'
import {syncUpkeep} from '../alliance/upkeep.ts'
import {city,earn,settle} from '../city/economy.ts'
import {claim} from '../daily/claim.ts'
import {fest} from '../daily/fest.ts'
import {heroes} from '../heroes/heroes.ts'
import {arena,campaign,legend,tower} from '../battle/campaign.ts'
import {alliance} from '../alliance/alliance.ts'
import {block,social} from '../social/social.ts'
import {world,arrivals} from '../world/world.ts'
import {item,rename} from '../shop/items.ts'
import {fromUsername,nameKey,placeholder,roleName} from '../account/names.ts'
import {strategy,tally} from '../alliance/war.ts'
import {town} from '../alliance/town.ts'
import {league} from '../alliance/league.ts'
import {farm} from '../alliance/farm.ts'
import {trends} from '../alliance/trend.ts'
import {lab} from '../battle/lab.ts'
import {power} from '../heroes/power.ts'
import {distance,type Point} from './hex.ts'
import {phase} from './season.ts'
import {midnight,repace} from './pace.ts'
import {mark,visit} from './stats.ts'
import {bind,byToken,credentialsError,erase,hash,load,password,random,refitAccount,removeAccount,reserved,rotate,save,seal,username,usernameKey,verify,type Account} from '../account/account.ts'
import {mailAction,publicPlayer,supplies} from '../social/mail.ts'
import {betaSkin,mall} from '../shop/mall.ts'
import {succeed} from '../alliance/succession.ts'
import {boss} from '../world/boss.ts'
import {hunt} from '../world/hunt.ts'
import {appearance,cosmetic,cosmeticTick,schedule} from '../alliance/cosmetics.ts'

export type Session={id:string,realmId:string,accountId:string,tokenHash:string}
const shapes:Record<string,string>={
 'auth.guest':'deviceId secret','auth.resume':'token','auth.register':'username password','auth.login':'username password','account.bind':'username password','account.password':'current password','account.logout':'','net.ping':'','realm.list':'','realm.enter':'realmId name','account.erase':'name','player.rename':'name','state.get':'',
 'city.upgrade':'building','city.repair':'building','quest.look':'id','city.cancel':'queueId','queue.speed':'queueId items','queue.finish':'queueId','online.claim':'','fest.drill':'tier teamId','fest.trial':'teamId','fest.tale':'stage teamId','fest.buy':'wareId','city.collect':'building','city.station':'building heroId',
 'troop.train':'unit count','troop.promote':'from unit count','troop.heal':'units','hero.levelup':'heroId','hero.starup':'heroId',
 'hero.cultivate':'heroId','hero.equip':'heroId slot itemId','equip.forge':'recipeId','equip.enhance':'itemId','equip.reforge':'itemId','equip.lock':'itemId','equip.salvage':'itemIds','hero.talent':'heroId talentId','hero.retalent':'heroId',
 'tactic.learn':'heroId slot tacticId','tactic.upgrade':'tacticId','recruit.draw':'count free pool',
 'team.save':'teamId heroIds formation troops arms','campaign.fight':'stageId teamId','campaign.sweep':'stageId count','legend.fight':'legendId teamId','tower.fight':'teamId','arena.info':'','arena.fight':'rank rivalId teamId','arena.claim':'',
 'tech.research':'techId','quest.claim':'questId id','daily.claim':'dailyId id','daily.chest':'chestId id',
 'sign.claim':'signId id','achv.claim':'achievementId achvId id','event.claim':'eventId id','week.claim':'id','pass.claim':'','shop.buy':'wareId',
 'mall.info':'','mall.daily':'','mall.buy':'packId','mall.recharge':'tierId','skin.wear':'skinId','cosmetic.info':'','cosmetic.wear':'id','cosmetic.remove':'id',
 'item.use':'itemId count q r marchId heroId teamId name','item.plan':'itemId q r','map.enter':'','map.view':'q r radius','map.search':'kind level','map.powers':'','map.home':'q r','map.move':'q r','map.wander':'','march.start':'teamId q r action stay arrive goods','march.recall':'marchId','march.plan':'q r teamId','troop.muster':'teamIds cityId',
 'hold.raise':'kind q r name','hold.upgrade':'q r','hold.remove':'q r','city.brace':'','vassal.ransom':'','trend.list':'','trend.claim':'id','valor.claim':'','lab.run':'a b ground','lab.meta':'','power.detail':'','power.fest':'','power.team':'teamId heroIds formation arms',
 'friend.add':'playerId','friend.remove':'playerId','friend.list':'','player.find':'name','player.card':'playerId','report.shared':'id','scout.shared':'id','route.draw':'points text color','route.erase':'routeId',
 'alliance.create':'name mode tag badge intro','alliance.profile':'name tag badge intro','alliance.upgrade':'','alliance.grant':'playerId goods','alliance.entrust':'playerId on','alliance.log':'book page','alliance.study':'techId kind','alliance.fund':'techId','alliance.advise':'techId on','alliance.tasks':'','alliance.claim':'scope period id','alliance.shop':'','alliance.buy':'week id count','alliance.purse':'page','farm.raise':'q r cityId','farm.upgrade':'q r','farm.remove':'q r','town.restore':'cityId','town.info':'cityId','town.plan':'cityId target','town.cancel':'cityId','town.donate':'cityId kind','town.fund':'cityId','league.info':'','league.past':'n','alliance.recruit':'mode power keep','alliance.post':'text pin staff','alliance.unpost':'id','alliance.pin':'id on','alliance.read':'ids','alliance.notices':'','alliance.mail':'title text','link.open':'kind id','alliance.search':'query by mode vacant fit page','alliance.apply':'allianceId note','alliance.approve':'playerId',
 'alliance.reject':'playerId','alliance.invite':'playerId','alliance.accept':'allianceId','alliance.leave':'','alliance.kick':'playerId','alliance.setRole':'playerId role',
 'alliance.donate':'kind','alliance.help':'playerId queueId','alliance.ask':'queueId','alliance.helpAll':'','alliance.info':'','alliance.mark':'q r text','war.info':'','war.declare':'allianceId','group.save':'groupId name leader members','group.remove':'groupId','order.issue':'type q r group text strike members','order.heed':'orderId','order.cancel':'orderId',
 'pact.offer':'allianceId','pact.accept':'pactId','pact.refuse':'pactId','pact.break':'pactId','build.raise':'kind q r','build.repair':'q r','build.remove':'q r','chronicle.list':'',
 'rally.create':'q r teamId engine wait','rally.join':'rallyId teamId','rally.disband':'rallyId','rally.leave':'rallyId','boss.info':'','boss.detail':'bossId','boss.attack':'bossId teamId','hunt.info':'','chat.send':'channel text to link','chat.history':'channel to','chat.report':'channel messageId reason to','player.block':'playerId','player.unblock':'playerId',
 'mail.list':'kind before','mail.read':'mailId id','mail.claim':'mailId id','mail.claimAll':'','mail.deleteRead':'','report.list':'','report.get':'reportId id','rank.list':'kind','season.info':'',
 'dev.grant':'resources items','dev.skipChapter':'chapter','dev.troops':'tier count'
}
function route(c:Context,p:Player,type:string,d:Data,dev:boolean){
 // 同盟产出随时长累积，凡动用仓库之前先入账
 const a=p.allianceId?c.w.alliances[p.allianceId]:undefined
 if(a&&/^(alliance|town|farm|war|build|rally)\./.test(type))tally(c.w,a,c.now)
 switch(type.split('.')[0]){
 case 'player':
  {
   if(type==='player.find'||type==='player.card')return social(c,p,type,d)
   if(type==='player.block'||type==='player.unblock')return block(c,p,type,str(d.playerId))
   rename(c.w,p,d.name);if(p.home)c.local('map.update',{...p.home,ownerName:p.name},[p.home],[p.id]);return {player:p}
  }
 case 'item':return item(c,p,type,d)
 case 'mail':return mailAction(c,p,type,d)
 case 'mall':case 'skin':return mall(c,p,type,d)
 case 'cosmetic':return cosmetic(c,p,type,d)
 case 'state':return {player:p}
 case 'hold':case 'vassal':return world(c,p,type,d)
 case 'trend':return trends(c,p,type,d)
 case 'lab':return lab(c,p,type,d)
 case 'power':return power(p,c.w,type,d)
 case 'fest':return fest(c,p,type,d)
 case 'city':case 'troop':case 'tech':case 'queue':
  if(type==='city.brace'||type==='troop.muster')return world(c,p,type,d)
  return city(p,c.w,c.now,type,d)
 case 'hero':case 'team':case 'equip':case 'tactic':case 'recruit':return heroes(p,c.w,type,d,c.now)
 case 'campaign':return campaign(c,p,type,d)
 case 'legend':return legend(c,p,d)
 case 'tower':return tower(c,p,d)
 case 'arena':return arena(c,p,type,d)
 case 'war':case 'group':case 'order':case 'pact':case 'build':case 'route':return strategy(c,p,type,d)
 case 'quest':case 'daily':case 'sign':case 'achv':case 'event':case 'week':case 'pass':case 'shop':case 'valor':case 'online':return claim(p,c.w,type,d)
 case 'alliance':return alliance(c,p,type,d)
 case 'town':return town(c,p,type,d)
 case 'farm':return farm(c,p,type,d)
 case 'league':return league(c,p,type,d)
 case 'map':case 'march':case 'rally':return world(c,p,type,d)
 case 'boss':return boss(c,p,type,d)
 case 'hunt':return hunt(c,p,type,d)
 case 'season':return {season:seasonInfo(c.w,c.now)}
 case 'dev':{
  check(dev,'测试接口未开启','FORBIDDEN')
  if(type==='dev.grant'){
   if(!Object.keys(d).length)earn(p,c.w,Object.fromEntries([...resources,...Object.keys(p.items)].map(k=>[k,10000]).concat(cfg.items.map(x=>[x.id,10]))))
   for(const [kind,entries] of Object.entries(d)){
    object(entries)
    for(const [key,n] of Object.entries(entries)){
     check(Object.hasOwn(kind==='items'?p.items:p.resources,key)||kind==='items'&&cfg.items.some(x=>x.id===key))
     earn(p,c.w,{[key]:integer(n,1)})
    }
   }
  }else if(type==='dev.troops'){
   for(const t of cfg.troops)p.troops[t.id+integer(d.tier,1,10)]=integer(d.count,1)
  }else{
   const n=integer(d.chapter,1,cfg.questChapters.length)
   p.quests=cfg.quests.filter(q=>q.chapter<=n||p.quests.includes(q.id)).map(q=>q.id)
   p.buildings.keep=Math.max(p.buildings.keep,[2,2,3,4,6,7,8,9,10,12,15,15,16,17,18,19,20][n-1])
   p.queues=p.queues.filter(j=>j.target!=='keep');p.ruined=[]
  }
  return {player:p}
 }
 default:return social(c,p,type,d)
 }
}
function inputOf(type:string,d:unknown):Data{
 object(d)
 check(Object.hasOwn(shapes,type),'不支持的消息类型','UNKNOWN')
 check(Object.keys(d).every(k=>k.length&&shapes[type].split(' ').includes(k)))
 return typeof d.teamId==='number'?{...d,teamId:String(integer(d.teamId,1,6))}:d
}
// 操作号：花费次数或物资的请求可带 op，同一角色同号只办一次，再来只回原结果（角色、同盟取当下，战报按号取回）。记最近 100 个：op:<角色> 为号表，op:<角色>:<号> 为结果
const OPS=new Set(['boss.attack','alliance.buy','alliance.donate','alliance.study','alliance.fund','town.donate','town.fund'])
type Done={type:string,data:Data,player:boolean,alliance:boolean,report?:string}
function once<T>(c:Context,p:Player,type:string,op:string|undefined,run:()=>T):T{
 if(op===undefined||!OPS.has(type))return run()
 const k=`op:${p.id}:${op}`,old=c.db.get<Done>(k),a=p.allianceId?c.w.alliances[p.allianceId]:undefined
 if(old){
  check(old.type===type,'操作号已用于别的操作')
  return {...old.data,...old.player?{player:p}:{},...old.alliance?{alliance:a??null}:{},...old.report?{report:c.db.get('report:'+p.id+':'+old.report)??null}:{}} as T
 }
 const data=run() as Data,{player,alliance,...rest}=data,report=(rest.report as {id?:string}|undefined)?.id
 if(report)delete rest.report
 c.db.put(k,{type,data:rest,player:player!==undefined,alliance:alliance!==undefined,...report?{report}:{}})
 const list=[op,...(c.db.get<string[]>('op:'+p.id)??[])]
 for(const x of list.splice(100))c.db.remove(`op:${p.id}:${x}`)
 c.db.put('op:'+p.id,list)
 return data as T
}
const madeSession=(a:Account,realmId=a.last):Session=>({accountId:a.id,tokenHash:a.tokenHash!,realmId,id:a.roles[realmId]??''})
type Result={session:Session,data:unknown}
type Limit={until:number,used:number}
const WINDOW=5*60000

export class Game {
 db:Storage
 scale:number
 dev:boolean
 prologue:boolean // 新角色从残城起步；测试里可免
 guests:boolean // 未注册也可进入，只供开发与测试
 now:()=>number
 online:(realmId:string,id:string)=>boolean
 send:(push:Push)=>void
 constructor(db:Storage,{scale=1,dev=false,guests=dev,prologue=true,now=Date.now,send=(_push:Push)=>{},online=(_realmId:string,_id:string)=>false}:{scale?:number,dev?:boolean,guests?:boolean,prologue?:boolean,now?:()=>number,send?:(push:Push)=>void,online?:(realmId:string,id:string)=>boolean}={}){
  check(Number.isFinite(scale)&&scale>=.001&&scale<=100000,'时间倍率超出范围')
  this.db=db;this.scale=scale;this.dev=dev;this.guests=guests;this.prologue=prologue;this.now=now;this.send=send;this.online=online
  const t=now()
  // 维护规则先行对齐，停服期间不追收
  this.db.transaction(()=>{
   for(const k of this.db.keys('realm:')){
    const old=this.db.get<Realm>(k)!,migrate=!old.cosmeticDue,stale=migrate||old.atlas!==ATLAS||old.seasonSchema!==SEASON_SCHEMA||!old.boss||!old.hunt,w=refitRealm(old,t) // 赛季换制须当即落盘，免得结算日界随每次读档后移
    if(migrate)for(const [id,r] of Object.entries(w.roster)){
     const p=this.db.get<Player>('player:'+id)
     if(!p)continue
     refit(p,w)
     Object.assign(r,appearance(p,t),{help:helpJobs(p),hero:Object.keys(p.power?.heroes??{})[0]})
     schedule(w,p)
    }
    if(syncUpkeep(w,t)||stale)this.db.put(k,w,nextWake(w))
   }
  })
  if(this.db.keys('realm:').some(k=>this.db.get<Realm>(k)!.scale!==scale)){
   this.tick(t) // 先按旧倍率把到期的事了结，再换倍率
   this.db.transaction(()=>{
    for(const k of this.db.keys('realm:')){
     const w=refitRealm(this.db.get<Realm>(k)!,t)
     if(w.scale===scale)continue
     const players=Object.keys(w.roster).map(id=>this.db.get<Player>('player:'+id)).filter(p=>!!p)
     for(const p of players)settle(refit(p,w),w,t) // 先按旧倍率结到此刻，旧队列才不致把日序带回前一日
     repace(w,players,scale,t)
     for(const p of players){w.roster[p.id].help=helpJobs(p);this.db.put('player:'+p.id,p)}
     this.db.put(k,w,nextWake(w))
    }
   })
  }
 }
 private deliver(e:Push,realmId:string){
  if(e.near){
   const to=new Set(e.to)
   for(const [id,v] of this.watchers(realmId))if(!to.has(id)&&e.near.some(pt=>distance(pt,v)<=v.radius))to.add(id)
   if(e.mates){
    const data=e.data as {node?:{playerId?:string}|null},kin=[...to].filter(id=>e.mates!.includes(id))
    if(kin.length&&data.node?.playerId){
     for(const id of kin)to.delete(id)
     this.send({push:e.push,data:{...data,node:{...data.node,ally:true}},to:kin})
    }
   }
   e={push:e.push,data:e.data,to:[...to]}
  }
  if(e.to.length)this.send(e)
 }
 // 各区中每人正在看的地图范围
 // 手机在后台凭令牌来取的急报；中文原文与英文译文都带上
 alerts(token:string,since:number){
  const k=hash(token),a=this.db.transaction(()=>byToken(this.db,k))
  const p=a?.tokenHash===k&&a.last&&this.db.get<Player>('player:'+a.roles[a.last])
  check(p,'请先登录','AUTH')
  const en=cfg.lang.en as Record<string,string>
  const fill=(text:string,args:(string|number)[],f=(x:string)=>x)=>f(text).replace(/\{(\d)\}/g,(_,i)=>f(String(args[+i])))
  return {now:this.now(),alerts:(p.alerts??[]).filter(a=>a.at>since).map(a=>({at:a.at,zh:fill(a.text,a.args),en:fill(a.text,a.args,x=>en[x]??x.replace(/^城主(?=[0-9a-f]{6}$)/,'Lord'))}))}
 }
 private rooms=new Map<string,Map<string,Point&{radius:number}>>()
 private watchers(realmId:string){
  let r=this.rooms.get(realmId)
  if(!r)this.rooms.set(realmId,r=new Map())
  return r
 }
 // 掉线后不再为其计算视野
 forget(s:Session){this.watchers(s.realmId).delete(s.id);this.alive(s,this.now(),true)}
 private beats=new Map<string,number>()
 // 在线时刻按现实时间记于 seen:<角色>：恢复会话、心跳、断线与未成的请求都算，心跳每分钟至多落盘一次。副盟主一上线即可继任，不随其后请求成败
 private alive(s:{realmId:string,id:string},t:number,force=false){
  if(!s.id||!force&&t-(this.beats.get(s.id)??-Infinity)<60000)return
  this.beats.set(s.id,t)
  const events=this.db.transaction(()=>{
   const w=this.db.get<Realm>('realm:'+s.realmId),r=w?.roster[s.id]
   if(!w||!r)return []
   this.db.put('seen:'+s.id,t)
   if(w.alliances[r.allianceId??'']?.roles[s.id]!=='deputy')return []
   const c=new Context(this.db,refitRealm(w,t),t,this.online)
   return succeed(c,c.player(s.id))?c.flush():[]
  })
  for(const e of events)this.deliver(e,s.realmId)
 }
 private attend<T>(s:Session|null,t:number,run:()=>T):T{
  try{return run()}
  catch(e){if(s?.id)try{this.alive(s,t,true)}catch{};throw e}
 }
 tick(t=this.now()){
  if(t>=this.nextLoginSweep){
   this.nextLoginSweep=t+60000
   for(const [k,v] of this.loginLimits)if(v.until<=t)this.loginLimits.delete(k)
  }
  for(const key of this.db.due(t)){
   if(!key.startsWith('realm:')){this.db.remove(key);continue} // 到期的分享战报
   const events=this.db.transaction(()=>{
    const w=refitRealm(this.db.get<Realm>(key)!,t)
    const c=new Context(this.db,w,t)
    while(nextWake(w)<=t){
     c.now=nextWake(w)
     cosmeticTick(c)
     phase(c)
     arrivals(c,t)
    }
    return c.flush()
   })
   for(const e of events)this.deliver(e,key.slice(6))
  }
 }
 private account(s:Session|null){
  const a=s&&load(this.db,s.accountId)
  check(a&&a.tokenHash===s!.tokenHash,'请先登录','AUTH')
  return a
 }
 private loginLimits=new Map<string,Limit>()
 private nextLoginSweep=0
 async requestAccount(session:Session|null,type:string,d:unknown,source='',connected=()=>true):Promise<Result>{
  const input=inputOf(type,d)
  if(type==='auth.login'){
   const name=typeof input.username==='string'&&input.username.length<=64&&input.username.isWellFormed()?nameKey(input.username):''
   const value=typeof input.password==='string'&&input.password.length<=128&&input.password.isWellFormed()?input.password:''
   const at=this.now()
   const limits=([['name:'+name,5],['source:'+source,12]] as const).map(([k,max])=>{
    const old=this.loginLimits.get(k)
    return {k,max,slot:old&&old.until>at?old:{until:at+WINDOW,used:0}}
   })
   for(const {max,slot} of limits)check(slot.used<max,'登录过于频繁','RATE')
   for(const {k,slot} of limits){slot.used++;this.loginLimits.set(k,slot)}
   const id=this.db.get<string>(usernameKey(name)),a=id&&load(this.db,id)
   const digest=a?a.password:undefined
   const valid=await verify(value,digest)
   const signed=this.db.transaction(()=>{
    const current=id&&load(this.db,id)
    check(valid&&current&&current.password===digest,credentialsError,'AUTH')
    for(const {slot} of limits)slot.used--
    check(connected(),'连接已断开','NET')
    return this.signed(current,rotate(this.db,current))
   })
   this.alive(signed.session,this.now(),true)
   return signed
  }
  if(type==='account.password'){
   const a=this.account(session)
   check(a.password,'请先绑定账号','AUTH')
   const next=password(input.password)
   const current=typeof input.current==='string'&&input.current.length<=128&&input.current.isWellFormed()?input.current:''
   check(await verify(current,a.password),'当前密码错误','AUTH')
   const digest=await seal(next)
   return this.db.transaction(()=>{
    check(connected(),'连接已断开','NET')
    const live=this.account(session)
    live.password=digest
    return this.signed(live,rotate(this.db,live),session!.realmId)
   })
  }
  check(type==='auth.register'||type==='account.bind','不支持的消息类型','UNKNOWN')
  const name=username(input.username),value=password(input.password)
  if(type==='account.bind')check(!this.account(session).username,'账号已绑定')
  check(!this.db.get(usernameKey(name)),'用户名已被使用','TAKEN')
  const digest=await seal(value)
  return this.db.transaction(()=>{
   check(connected(),'连接已断开','NET')
   const a:Account=type==='account.bind'?this.account(session):{id:uid(),last:'',roles:{}}
   check(!a.username,'账号已绑定')
   return this.signed(a,bind(this.db,a,name,digest),type==='account.bind'?session!.realmId:a.last)
  })
 }
 // 早先只取了用户名的老角色，仍顶着「城主xxxxxx」；进城时改用用户名
 private christen(c:Context,p:Player,a:Account){
  const name=placeholder(p.name)&&fromUsername(c.w,a.username,p.id)
  if(!name)return
  p.name=name
  for(const list of Object.values(c.w.chat))for(const m of list)if(m.playerId===p.id)m.name=name
 }
 private signed(a:Account,token?:string,realmId=a.last,secret?:string):Result{
  return {session:madeSession(a,realmId),data:{username:a.username??'',realmId,dev:this.dev,token,secret}}
 }
 private realms(t:number){
  let order=this.db.get<string[]>('realmOrder') // 旧档未记开区次序：人多的为一区
  if(!order){
   const list=this.db.keys('realm:').map(k=>this.db.get<Realm>(k)!)
   const first=(w:Realm)=>Math.min(...Object.keys(w.roster).map(id=>this.db.get<Player>('player:'+id)?.createdAt??Infinity),w.start)
   order=list.map(w=>({id:w.id,size:Object.keys(w.roster).length,at:first(w)})).sort((a,b)=>b.size-a.size||a.at-b.at||a.id.localeCompare(b.id)).map(w=>w.id)
   this.db.put('realmOrder',order)
  }
  const worlds=order.map(id=>this.db.get<Realm>('realm:'+id)!)
  if(worlds.every(w=>Object.keys(w.roster).length>=cfg.map.realmCap)){
   const w=newRealm(this.scale===1?midnight(t):t,this.scale);w.sitesAt=t
   this.db.put('realm:'+w.id,w,nextWake(w));this.db.put('realmOrder',[...order,w.id]);worlds.push(w)
  }
  return worlds
 }
 request(session:Session|null,type:string,d:unknown={},op?:string):Result{
  const input=inputOf(type,d),t=this.now()
  if(op!==undefined)str(op,64)
  this.tick(t)
  const result=this.attend(session,t,()=>this.db.transaction<Result&{pushes?:Push[],events?:{realmId:string,pushes:Push[]}[]}>(()=>{
   if(type==='auth.guest'){
    const device='device:'+hash(str(input.deviceId,128)),old=refitAccount(this.db,device)
    const secret=input.secret===undefined?random():str(input.secret,128,16)
    check(old||this.guests,'请先注册账号','AUTH')
    check(old?old.secretHash===hash(secret):input.secret===undefined,'设备凭据无效','AUTH')
    const a:Account=old??{id:uid(),device,secretHash:hash(secret),last:'',roles:{}}
    this.db.put(device,a.id)
    return this.signed(a,rotate(this.db,a),a.last,secret)
   }
   if(type==='auth.resume'){
    check(typeof input.token==='string'&&/^[\w-]{16,128}$/.test(input.token),'请先登录','AUTH')
    const digest=hash(input.token),a=byToken(this.db,digest)
    check(a?.tokenHash===digest,'请先登录','AUTH')
    const s=madeSession(a),w=this.db.get<Realm>('realm:'+s.realmId)
    if(!s.id||!w||!this.guests&&!a.username)return this.signed(a)
    const c=new Context(this.db,refitRealm(w,t),t),p=c.player(s.id)
    supplies(c,p,false);betaSkin(c,p);this.christen(c,p,a)
    const pushes=c.flush()
    return {session:s,pushes,data:{...this.signed(a).data as Data,player:publicPlayer(p,t),season:seasonInfo(w,t)}}
   }
   const a=this.account(session)
   if(type==='net.ping')return {session:session!,data:{now:t}}
   if(type==='account.logout'){
    this.db.remove('token:'+a.tokenHash);delete a.tokenHash;save(this.db,a)
    return {session:session!,data:{loggedOut:true}}
   }
   check(this.guests||a.username,'请先绑定账号','BIND')
   if(type==='realm.list'){
    const realms=this.realms(t).map((w,i)=>{
     const count=Object.keys(w.roster).length,cap=cfg.map.realmCap,p=this.db.get<Player>('player:'+a.roles[w.id])
     const season=seasonInfo(w,t)
     return {id:w.id,number:i+1,count,cap,status:count>=cap?'full':count>=cap*.8?'busy':'open',season:season.number,day:season.day,role:p?{name:p.name,keep:p.buildings.keep}:null}
    })
    // 逐区填满：前面的区还有空位时，后面的区只给已有角色的人看
    const open=realms.findIndex(r=>r.status!=='full'),shown=realms.filter((r,i)=>i<=open||r.role)
    const selected=shown.find(r=>r.id===a.last)??realms[open]
    return {session:session!,data:{realms:shown,selected:selected?.id}}
   }
   if(type==='account.erase'){
    const p=this.db.get<Player>('player:'+session!.id)
    check(p&&str(input.name,32)===p.name,'请输入当前角色名以确认')
    const events=[]
    for(const [id,role] of Object.entries(a.roles)){
     const w=this.db.get<Realm>('realm:'+id)!
     const c=new Context(this.db,refitRealm(w,t),t),p=c.player(role)
     erase(c,p);events.push({realmId:id,pushes:c.flush()})
    }
    removeAccount(this.db,a)
    return {session:session!,data:{erased:true},events}
   }
   let fresh:Player|undefined,w:Realm|undefined
   if(type==='realm.enter'){
    const realmId=str(input.realmId),role=a.roles[realmId]
    w=this.db.get<Realm>('realm:'+realmId)
    check(w,'未找到所在赛区')
    if(!role){
     check(Object.keys(w.roster).length<cfg.map.realmCap,'该区已满，请选择其他区','FULL')
     // 用户名即角色名；重名时才另取
     const name=input.name===undefined?fromUsername(w,a.username):roleName(w,input.name)
     if(!name)return {session:session!,data:{needsName:true}}
     reserved(this.db,a,name)
     fresh=newPlayer(w,t);fresh.name=name;if(this.prologue)raze(fresh);a.roles[realmId]=fresh.id
    }
    a.last=realmId;save(this.db,a);session=madeSession(a)
   }else w=this.db.get<Realm>('realm:'+session!.realmId)
   check(w&&session!.id,'请先选择区服','AUTH')
   refitRealm(w,t)
   const c=new Context(this.db,w,t,this.online),p=fresh??c.player(session!.id)
   if(fresh){
    c.players.set(p.id,p)
    const weeks=Math.min(3,Math.floor((seasonInfo(w,t).day-1)/7))
    if(weeks)c.mail(p,'新手补给','领取物资和加速令，加快主城建设。',{wood:500*weeks,food:500*weeks,stone:500*weeks,iron:500*weeks,speedups:2*weeks})
   }
   supplies(c,p,!!fresh)
   if(type==='realm.enter'){betaSkin(c,p);this.christen(c,p,a)}
   if(type==='player.rename'||type==='item.use'&&input.itemId==='rename')reserved(this.db,a,String(input.name??''))
   // 在线时长按现实计，不随区服倍率；两次来信相隔不过一分钟，便算一直在线
   // 跨日者只计当日这一截
   const gap=t-p.seen,today=t-w.start-ms(w,(dayOf(w,t)-1)*86400)
   if(gap>0&&gap<=60000)p.daily.online=(p.daily.online??0)+Math.min(gap,today)/1000
   visit(this.db,p,t,!!fresh)
   p.seen=t
   if(w.roster[p.id])w.roster[p.id].seen=t
   succeed(c,p)
   const done=mark(p,cfg.quests)
   const data=type==='realm.enter'?{player:p,season:seasonInfo(w,t)}:once(c,p,type,op,()=>route(c,p,type,input,this.dev))
   done(this.db,t)
   const pushes=c.flush()
   return {session:session!,data:data&&'player' in data?{...data,player:publicPlayer(p,t)}:data,pushes}
  }))
  if(/^(net\.ping|auth\.(resume|guest))$/.test(type))this.alive(result.session,t,type!=='net.ping')
  // 回应里已带本人最新数据，不再重复推送
  const own=result.data!==null&&typeof result.data==='object'&&'player' in result.data
  if(type==='map.view'){
   const v=d as {q:number,r:number,radius:number}
   this.watchers(result.session.realmId).set(result.session.id,{q:v.q,r:v.r,radius:v.radius})
  }
  // 只是查看，不必回推自己的近况，免得界面因此反复重画
  const mute=own||/^(map\.(view|home|powers)|(march|item)\.plan|lab\.|power\.|report\.|friend\.list|player\.(find|card)|[a-z]+\.(info|list|search|history|log|tasks)$)/.test(type)
  for(const group of result.events??[])for(const e of group.pushes)this.deliver(e,group.realmId)
  for(const e of result.pushes??[])if(!(mute&&e.push==='player.update'&&e.to[0]===result.session.id))this.deliver(e,result.session.realmId)
  return {session:result.session,data:result.data}
 }
}

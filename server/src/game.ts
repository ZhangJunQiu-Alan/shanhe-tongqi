import type {Storage} from './storage.ts'
import {byId,cfg,check,integer,object,resources,str,type Data} from './config.ts'
import {newRealm,newPlayer,refitRealm,seasonInfo,type Player,type Realm} from './model.ts'
import {Context,nextWake,type Push} from './context.ts'
import {city,claim,earn} from './economy.ts'
import {fest} from './fest.ts'
import {heroes} from './heroes.ts'
import {arena,campaign,legend,tower} from './campaign.ts'
import {alliance,block,coordinate,social} from './social.ts'
import {world,arrivals} from './world.ts'
import {item,rename} from './items.ts'
import {strategy} from './war.ts'
import {trends} from './trend.ts'
import {lab} from './lab.ts'
import {power} from './power.ts'
import {distance,key,type Point} from './hex.ts'
import {phase} from './season.ts'
import {mark,visit} from './stats.ts'
import {mailAction,publicPlayer,supplies} from './mail.ts'
import {succession} from './succession.ts'
import {erase,hash,issue,random,redeem,type Account} from './account.ts'

export type Session={id:string,realmId:string}
const shapes:Record<string,string>={
 'auth.guest':'deviceId secret','auth.resume':'token','auth.redeem':'code deviceId','account.code':'','account.erase':'name','player.rename':'name','state.get':'',
 'city.upgrade':'building','city.cancel':'queueId','queue.speed':'queueId items','queue.finish':'queueId','online.claim':'','fest.drill':'tier teamId','fest.trial':'teamId','fest.tale':'stage teamId','fest.buy':'wareId','city.collect':'',
 'troop.train':'troop count','corps.promote':'troop branch','troop.heal':'','hero.levelup':'heroId','hero.starup':'heroId',
 'hero.cultivate':'heroId','hero.equip':'heroId slot itemId','equip.forge':'recipeId','equip.enhance':'itemId','equip.reforge':'itemId','equip.lock':'itemId','equip.salvage':'itemIds','hero.talent':'heroId talentId','hero.retalent':'heroId',
 'tactic.learn':'heroId slot tacticId','tactic.upgrade':'tacticId','recruit.draw':'count free',
 'team.save':'teamId heroIds formation troops branches','campaign.fight':'stageId teamId','campaign.sweep':'stageId count','legend.fight':'legendId teamId','tower.fight':'teamId','arena.info':'','arena.fight':'rank rivalId teamId','arena.claim':'',
 'tech.research':'techId','quest.claim':'questId id','daily.claim':'dailyId id','daily.chest':'chestId id',
 'sign.claim':'signId id','achv.claim':'achievementId achvId id','event.claim':'eventId id','week.claim':'id','pass.claim':'','shop.buy':'wareId',
 'item.use':'itemId count q r marchId heroId teamId name','item.plan':'itemId q r','map.enter':'','map.view':'q r radius','map.abandon':'q r','map.powers':'','map.home':'q r','map.move':'q r','map.wander':'','march.start':'teamId q r action stay times arrive','march.recall':'marchId','march.plan':'q r teamId','troop.muster':'teamIds cityId','pave.plan':'q r teamId','pave.start':'teamId cells stay',
 'hold.raise':'kind q r name','hold.upgrade':'q r','hold.remove':'q r','city.brace':'','vassal.ransom':'','trend.list':'','trend.claim':'id','valor.claim':'','lab.run':'a b ground','lab.meta':'','power.detail':'','power.fest':'','power.team':'teamId heroIds formation branches',
 'friend.add':'playerId','friend.remove':'playerId','friend.list':'','player.find':'name','report.shared':'id','scout.shared':'id','route.draw':'points text color','route.erase':'routeId',
 'alliance.create':'name open','alliance.door':'open','alliance.search':'query','alliance.apply':'allianceId','alliance.approve':'playerId',
 'alliance.reject':'playerId','alliance.leave':'','alliance.kick':'playerId','alliance.setRole':'playerId role',
 'alliance.donate':'','alliance.tech':'techId','alliance.help':'playerId queueId','alliance.info':'','alliance.mark':'q r text','war.info':'','war.notice':'text','war.declare':'allianceId','group.save':'groupId name leader members','group.remove':'groupId','order.issue':'type q r group text strike','order.heed':'orderId','order.cancel':'orderId',
 'pact.offer':'allianceId','pact.accept':'pactId','pact.refuse':'pactId','pact.break':'pactId','build.raise':'kind q r','build.repair':'q r','build.remove':'q r','chronicle.list':'',
 'rally.create':'q r teamId engine wait','rally.join':'rallyId teamId','chat.send':'channel text to link','chat.history':'channel to','chat.report':'channel messageId reason to','player.block':'playerId','player.unblock':'playerId',
 'mail.list':'kind before','mail.read':'mailId id','mail.claim':'mailId id','mail.claimAll':'','mail.deleteRead':'','report.list':'','report.get':'reportId id','rank.list':'kind','season.info':'',
 'dev.grant':'resources items','dev.skipChapter':'chapter','dev.land':'q r','dev.corps':'rank branch'
}
function route(c:Context,p:Player,type:string,d:Data,dev:boolean){
 switch(type.split('.')[0]){
 case 'player':
  {
   if(type==='player.find')return social(c,p,type,d)
   if(type==='player.block'||type==='player.unblock')return block(c,p,type,str(d.playerId))
   rename(p,d.name);return {player:p}
  }
 case 'account':
  if(type==='account.code')return issue(c.db,p.id,c.now)
  erase(c,p,d.name);return {erased:true}
 case 'item':return item(c,p,type,d)
 case 'mail':return mailAction(c,p,type,d)
 case 'state':return {player:p}
 case 'hold':case 'vassal':return world(c,p,type,d)
 case 'trend':return trends(c,p,type,d)
 case 'lab':return lab(c,p,type,d)
 case 'power':return power(p,c.w,type,d)
 case 'fest':return fest(c,p,type,d)
 case 'city':case 'troop':case 'corps':case 'tech':case 'queue':
  if(type==='city.brace'||type==='troop.muster')return world(c,p,type,d)
  return city(p,c.w,c.now,type,d)
 case 'hero':case 'team':case 'equip':case 'tactic':case 'recruit':return heroes(p,c.w,type,d)
 case 'campaign':return campaign(c,p,type,d)
 case 'legend':return legend(c,p,d)
 case 'tower':return tower(c,p,d)
 case 'arena':return arena(c,p,type,d)
 case 'war':case 'group':case 'order':case 'pact':case 'build':case 'route':return strategy(c,p,type,d)
 case 'quest':case 'daily':case 'sign':case 'achv':case 'event':case 'week':case 'pass':case 'shop':case 'valor':case 'online':return claim(p,c.w,type,d)
 case 'alliance':return alliance(c,p,type,d)
 case 'map':case 'march':case 'rally':case 'pave':return world(c,p,type,d)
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
  }else if(type==='dev.corps'){
   for(const l of cfg.corps.lines)p.corps[l.id]={rank:integer(d.rank,1,8),...(d.branch?{branch:byId(l.branches,d.branch).id,both:true}:{})}
  }else if(type==='dev.land'){
   const pt=coordinate(d)
   check(!c.w.owners[key(pt)]&&!c.w.homes[key(pt)])
   c.w.owners[key(pt)]=p.id;delete c.w.camps[key(pt)];p.lands.push(pt)
   c.local('map.update',{...pt,owner:p.id,ownerName:p.name},[pt],[p.id])
  }else{
   const n=integer(d.chapter,1,cfg.questChapters.length)
   p.quests=cfg.quests.filter(q=>q.chapter<=n||p.quests.includes(q.id)).map(q=>q.id)
   p.buildings.keep=Math.max(p.buildings.keep,[2,3,4,6,7,8,9,10,12,15,15,16,17,18,19,20][n-1])
   p.queues=p.queues.filter(j=>j.target!=='keep')
  }
  return {player:p}
 }
 default:return social(c,p,type,d)
 }
}
export class Game {
 db:Storage
 scale:number
 dev:boolean
 now:()=>number
 send:(push:Push)=>void
 constructor(db:Storage,{scale=1,dev=false,now=Date.now,send=(_push:Push)=>{}}={}){
  check(Number.isFinite(scale)&&scale>=.001&&scale<=100000,'时间倍率超出范围')
  this.db=db;this.scale=scale;this.dev=dev;this.now=now;this.send=send
 }
 private deliver(e:Push,realmId:string){
  if(e.near){
   const to=new Set(e.to)
   for(const [id,v] of this.watchers(realmId))if(!to.has(id)&&e.near.some(pt=>distance(pt,v)<=v.radius))to.add(id)
   e={push:e.push,data:e.data,to:[...to]}
  }
  if(e.to.length)this.send(e)
 }
 // 各区中每人正在看的地图范围
 // 手机在后台凭令牌来取的急报；中文原文与英文译文都带上
 alerts(token:string,since:number){
  const s=this.db.get<Session>('token:'+hash(token)),p=s&&this.db.get<Player>('player:'+s.id)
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
 forget(s:Session){this.watchers(s.realmId).delete(s.id)}
 tick(t=this.now()){
  for(const key of this.db.due(t)){
   if(!key.startsWith('realm:')){this.db.remove(key);continue} // 到期的分享战报
   const events=this.db.transaction(()=>{
    const w=refitRealm(this.db.get<Realm>(key)!)
    const c=new Context(this.db,w,t)
    while(nextWake(w)<=t){
     c.now=nextWake(w)
     phase(c)
     arrivals(c)
     succession(c)
    }
    return c.flush()
   })
   for(const e of events)this.deliver(e,key.slice(6))
  }
 }
 request(session:Session|null,type:string,d:unknown={}):{session:Session,data:unknown}{
  object(d)
  check(Object.hasOwn(shapes,type),'不支持的消息类型','UNKNOWN')
  check(Object.keys(d).every(k=>k.length&&shapes[type].split(' ').includes(k)))
  if(typeof d.teamId==='number')d={...d,teamId:String(integer(d.teamId,1,6))}
  const input=d as Data
  const t=this.now()
  this.tick(t)
  const result=this.db.transaction(()=>{
   let auth:Data={},p:Player|undefined,w:Realm|undefined
   const enter=(k:string,secret:string,token:string)=>{
    this.db.put(k,{...session!,secretHash:hash(secret),tokenHash:hash(token)} satisfies Account)
    this.db.put('token:'+hash(token),session);this.db.put('owner:'+session!.id,k)
    auth={secret,token}
   }
   if(type==='auth.guest'){
    const device=str(input.deviceId,128)
    const k='device:'+hash(device)
    const account=this.db.get<Account>(k)
    const secret=input.secret===undefined?random():str(input.secret,128,16)
    if(account){
     check(account.secretHash===hash(secret),'设备凭据无效','AUTH')
     session={id:account.id,realmId:account.realmId}
     this.db.remove('token:'+account.tokenHash)
    }else{
     check(input.secret===undefined,'首次登录请省略凭据','AUTH')
     const realmId=this.db.get<string>('newcomers')
     w=this.db.get<Realm>('realm:'+realmId)
     if(!w||w.season!==1||w.phase!==0||w.scale!==this.scale||Object.keys(w.roster).length>=cfg.map.realmCap){
      w=newRealm(t,this.scale);this.db.put('newcomers',w.id)
     }
     p=newPlayer(w,t);session={id:p.id,realmId:w.id}
    }
    const token=random()
    enter(k,secret,token)
   }else if(type==='auth.redeem'){
    const {account,to}=redeem(this.db,str(input.code,24),str(input.deviceId,128),t)
    session={id:account.id,realmId:account.realmId}
    enter(to,random(),random())
   }else if(type==='auth.resume'){
    session=this.db.get<Session>('token:'+hash(str(input.token,128,16)))??null
   }
   check(session,'请先登录','AUTH')
   w??=this.db.get<Realm>('realm:'+session.realmId)
   check(w,'未找到所在赛区')
   refitRealm(w)
   const c=new Context(this.db,w,t),born=!!p
   if(p)c.players.set(p.id,p)
   else p=c.player(session.id)
   supplies(c,p,born)
   // 在线时长：两次来信相隔不过一分钟，便算一直在线
   const gap=t-p.seen
   if(gap>0&&gap<=60000)p.daily.online=(p.daily.online??0)+gap*w.scale/1000
   visit(this.db,p,t,born)
   p.seen=t
   if(w.roster[p.id])w.roster[p.id].seen=t
   succession(c)
   const done=mark(p,cfg.quests)
   const data=type.startsWith('auth.')?{...auth,player:p}:route(c,p,type,input,this.dev)
   done(this.db,t)
   const pushes=c.flush()
   return {session,data:data&&'player' in data?{...data,player:publicPlayer(p)}:data,pushes}
  })
  // 回应里已带本人最新数据，不再重复推送
  const own=result.data!==null&&typeof result.data==='object'&&'player' in result.data
  if(type==='map.view'){
   const v=d as {q:number,r:number,radius:number}
   this.watchers(result.session.realmId).set(result.session.id,{q:v.q,r:v.r,radius:v.radius})
  }
  // 只是查看，不必回推自己的近况，免得界面因此反复重画
  const mute=own||/^(map\.(view|home|powers)|(march|pave|item)\.plan|lab\.|power\.|report\.|friend\.list|player\.find|[a-z]+\.(info|list|search|history)$)/.test(type)
  for(const e of result.pushes)if(!(mute&&e.push==='player.update'&&e.to[0]===result.session.id))this.deliver(e,result.session.realmId)
  return {session:result.session,data:result.data}
 }
}

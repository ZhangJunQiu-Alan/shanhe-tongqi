// 同盟的账：职位权限、贡献、经验、仓库与赛季积分。别处只经由这里改动。
import {cfg,check,integer,sum,type Amounts,type Data} from '../core/config.ts'
import type {Context} from '../core/context.ts'
import {uid,weekOf,type Alliance,type Player} from '../core/model.ts'
import {warOf} from './war.ts'
import {log,today,type Entry,type When} from './log.ts'

const A=cfg.alliance
export type Source=typeof A.season.scores[number]['id']
// 资源分配之权归盟主，另可授予指定的官员
export const can=(a:Alliance,id:string,act:string)=>!!A.permissions[a.roles[id]]?.includes(act)||act==='grant'&&a.roles[id]!=='member'&&a.stewards.includes(id)
export function allow(a:Alliance,p:Player,act:string,message='职位权限不足'){check(can(a,p.id,act),message)}
export const powers=(a:Alliance,id:string)=>[...new Set([...A.permissions[a.roles[id]],...(can(a,id,'grant')?['grant']:[])])]
export const levelOf=(a:Alliance)=>A.levels[a.level-1]
// 贡献：total 为在盟期间累计，season 一栏换季清零，balance 为同盟商店可用之数；得贡献同时化为同盟经验。
// 不在盟者不记。每笔另记个人流水：eid 唯一，allianceId 为所在同盟，before 与 balance 为前后余额；购买另记 count、price，清零记 why
export type Flow={eid:string,at:number,allianceId:string,kind:string,before:number,n:number,balance:number,id?:string,count?:number,price?:number,why?:string}
type Book=Alliance['ledger'][string]
type Extra={id?:string,count?:number,price?:number,why?:string}
const book=(a:Alliance,id:string):Book=>a.ledger[id]??={total:0,season:0,balance:0}
const purse=({w,now}:When,a:Alliance,id:string,x:Omit<Flow,'eid'|'at'|'allianceId'|'before'>)=>{((w.purses??={})[id]??=[]).push({eid:uid(),at:now,allianceId:a.id,before:x.balance-x.n,...x})}
export function credit(c:When,a:Alliance|null|undefined,id:string,n:number,kind:string,extra:Extra={}){
 n=Math.floor(n)
 if(!a||n<=0||!Object.hasOwn(a.roles,id))return
 const x=book(a,id)
 x.total+=n;x.season+=n;x.balance+=n;a.exp+=n*A.contribution.exp
 purse(c,a,id,{kind,n,balance:x.balance,...extra})
}
// 只扣可用余额，不动累计；先验后扣
export function debit(c:When,a:Alliance,id:string,n:number,kind:string,extra:Extra={}){
 const x=a.ledger[id]
 check(Object.hasOwn(a.roles,id)&&x&&Number.isSafeInteger(n)&&n>0&&x.balance>=n,'同盟贡献不足')
 x.balance-=n
 purse(c,a,id,{kind,n:-n,balance:x.balance,...extra})
}
// 离盟：按 clearOn 清去本盟所记，流水留一笔清零
export function clear(c:When,a:Alliance,id:string,why:'leave'|'kick'|'disband'){
 const x=a.ledger[id]
 if(!x||!A.contribution.clearOn[why])return
 purse(c,a,id,{kind:'clear',n:-x.balance,balance:0,why})
 delete a.ledger[id]
}
// 从仓库分得之物记作 drawn，其后所捐先抵此数；返回抵后的净投入
export function draw(a:Alliance,id:string,goods:Amounts){
 const x=book(a,id),d=x.drawn??={}
 for(const [k,n] of Object.entries(goods))if(n>0)d[k]=(d[k]??0)+n
}
export function net(a:Alliance,id:string,kind:string,n:number){
 const d=a.ledger[id]?.drawn,o=Math.min(n,d?.[kind]??0)
 if(o){d![kind]-=o;if(!d![kind])delete d![kind]}
 return n-o
}
// 援助贡献：日界折算的 aidDue（见 economy 的 owing）在此入账；届时已不在盟者作废
export function aided(c:When,p:Player){
 const n=p.daily.aidDue
 if(!n)return
 delete p.daily.aidDue
 credit(c,p.allianceId?c.w.alliances[p.allianceId]:undefined,p.id,n,'aid')
}
// 旧档的盟勋：在盟者 1:1 并入余额，累计不变；不在盟者作废
export function convert(c:When,p:Player){
 const items=p.items as Amounts
 if(!Object.hasOwn(items,'honor'))return
 const n=Math.floor(items.honor??0),a=p.allianceId?c.w.alliances[p.allianceId]:undefined
 delete items.honor
 if(n<=0||!a||!Object.hasOwn(a.roles,p.id))return
 const x=book(a,p.id);x.balance+=n
 purse(c,a,p.id,{kind:'convert',n,balance:x.balance})
}
// 查询窗留最近 200 条；另逐笔存 flow:<角色>:<eid> 作归档，不截断。已注销者不再落盘
const PURSE=200,PAGE=50
export function drainPurse(c:Context){
 for(const [id,rows] of Object.entries(c.w.purses??{})){
  if(!c.exists(id))continue
  const k='purse:'+id,old=c.db.get<Flow[]>(k)??[]
  for(const x of rows)c.db.put(`flow:${id}:${x.eid}`,x)
  c.db.put(k,[...rows.reverse(),...old].slice(0,PURSE))
 }
 delete c.w.purses
}
export const dropPurse=(c:Context,id:string)=>{for(const k of ['purse:'+id,...c.db.keys(`flow:${id}:`)])c.db.remove(k);delete c.w.purses?.[id]}
// page 0 为最近一页
export function readPurse(c:Context,p:Player,d:Data){
 drainPurse(c)
 const rows=c.db.get<Flow[]>('purse:'+p.id)??[],pages=Math.max(1,Math.ceil(rows.length/PAGE)),page=integer(d.page??0,0,pages-1)
 return {rows:rows.slice(page*PAGE,(page+1)*PAGE),page,pages}
}
const add=(o:Amounts,k:string,n:number)=>{o[k]=(o[k]??0)+n}
// 战功：feats 长期累计，now 为本季
export function feat(a:Alliance|null|undefined,id:string,k:string,n=1){
 if(!a||!n||!Object.hasOwn(a.roles,id))return
 const x=book(a,id)
 add(x.feats??={},k,n);add(x.now??={},k,n)
}
// 全盟所成：deeds 计本季，shared 计本日、本周，供全盟任务计数
export const week=({w,now}:When)=>w.season*1000+weekOf(w,now)
export function shared(c:When,a:Alliance){
 const s=a.shared??={day:0,week:0,daily:{},weekly:{}},day=today(c),wk=week(c)
 if(s.day!==day){s.day=day;s.daily={}}
 if(s.week!==wk){s.week=wk;s.weekly={}}
 return s
}
export function deed(c:When,a:Alliance|null|undefined,k:string,n=1){
 if(!a||!n)return
 const s=shared(c,a)
 add(a.deeds,k,n);add(s.daily,k,n);add(s.weekly,k,n)
}
const weights=()=>new Map(A.season.scores.map(s=>[s.id,s.weight]))
// 各项分别记账，总分按权重合计
export function gain(a:Alliance,source:Source,n:number){
 if(!n)return
 add(a.score,source,n);total(a)
}
export const total=(a:Alliance)=>{const w=weights();return a.points=sum(Object.entries(a.score).map(([k,n])=>n*(w.get(k)??1)))}
// 按配置记分；数值待定者不记
export const award=(a:Alliance|null|undefined,source:Source,key:keyof typeof A.season.points,times=1)=>{if(a)gain(a,source,(A.season.points[key]??0)*times)}
export const stock=(a:Alliance,k:string)=>k==='coin'?a.funds:a.stores[k]??0
type Why=Omit<Entry,'at'|'kind'|'goods'>
function post(c:When,a:Alliance,kind:string,goods:Amounts,why:Why){
 if(Object.keys(goods).length)log(c,a,'stock',{kind,goods,...why})
}
// 仓库每笔收支都留流水；merge 者同日同类并作一条
export function deposit(c:When,a:Alliance,goods:Amounts,kind:string,why:Why&{merge?:boolean}={}){
 const {merge,...rest}=why,got=Object.fromEntries(Object.entries(goods).filter(([,n])=>n>0))
 for(const [k,n] of Object.entries(got))if(k==='coin')a.funds+=n;else add(a.stores,k,n)
 post(c,a,kind,got,merge?{...rest,day:today(c)}:rest)
}
export function spend(c:When,a:Alliance,cost:Amounts,kind:string,why:Why={}){
 const due=Object.entries(cost).filter(([,n])=>n>0)
 for(const [k,n] of due)check(stock(a,k)>=n,'同盟仓库物资不足')
 for(const [k,n] of due)if(k==='coin')a.funds-=n;else a.stores[k]-=n
 post(c,a,kind,Object.fromEntries(due.map(([k,n])=>[k,-n])),why)
}
export const scale=(cost:Amounts,n:number)=>Object.fromEntries(Object.entries(cost).map(([k,x])=>[k,Math.round(x*n)])) as Amounts
// 战事留痕，双方各记一笔
export type Fray={at:number,kind:'city'|'gate'|'build',name:string,side:'attack'|'defend',foe:string,fell:boolean,q:number,r:number}
export function chronicle(a:Alliance|null|undefined,x:Fray){
 if(a){a.battles.unshift(x);a.battles.length=Math.min(30,a.battles.length)}
}
// 一次交战的实损：lost 为双方玩家折损之和，slain、felled 为攻守两方各自击败的敌盟兵力
export type Toll={lost:number,slain:number,felled:number}
export const toll0=():Toll=>({lost:0,slain:0,felled:0})
const counted=(lost:number)=>lost>=Math.max(1,A.season.fair.minLoss??1)
// 交战了结后记战争分：实损不足门槛者一概不计。中立守军只见于攻占，不算击败与防守
export function reckon(c:When,a:Alliance|null|undefined,foe:Alliance|null|undefined,x:Toll,{kind='',fell=false,squads=0}:{kind?:string,fell?:boolean,squads?:number}){
 if(a===foe||!counted(x.lost))return
 const P=A.season.points,war=warOf(c.w,a?.id,foe?.id,c.now)
 // 盟战胜负能否得分，只看过了门槛的交战
 if(war)war.lost=(war.lost??0)+x.lost
 if(foe){
  if(a)gain(a,'war',(P.kill??0)*x.slain/1000)
  gain(foe,'war',(P.kill??0)*x.felled/1000)
 }
 if(fell){
  if(kind==='gate')award(a,'war','gate')
  else if(kind==='city'&&foe)award(a,'war','siege')
  else if(kind==='build')award(a,'war','raze')
 }else if(foe&&['city','gate','build'].includes(kind)){award(foe,'defend','defend');if(kind!=='build')deed(c,foe,'defend')}
 award(a,'war','rally',squads)
}

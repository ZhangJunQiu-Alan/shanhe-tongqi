// 管理员工具，可在服务器运行时使用。
// node scripts/gm.ts list | mute 玩家ID 小时 | unmute 玩家ID | rename 玩家ID 新名 | dismiss 消息ID
//   | stats [天数] | crashes [条数或特征]
import {sqlite} from '../src/core/storage.ts'
import type {Player,Realm} from '../src/core/model.ts'
import type {Complaint} from '../src/core/moderation.ts'
import {cfg,DAY} from '../src/core/config.ts'
import {blank,chapter,day,dayKey,steps} from '../src/core/stats.ts'
import {crashes} from '../src/core/crash.ts'
const db=sqlite(process.env.DB),[,,cmd,id,arg]=process.argv
const edit=(fn:(p:Player)=>void)=>db.transaction(()=>{
 const p=db.get<Player>('player:'+id)
 if(!p)throw new Error('没有这名玩家')
 fn(p);db.put('player:'+id,p);console.log('已处理：'+p.name)
})
const lists=()=>db.keys('complaints:')
// 汉字占两格，按格数补齐；末列不补
const wide=(s:string)=>[...s].reduce((n,c)=>n+(/[\u2e80-\u9fff\uff00-\uff60]/.test(c)?2:1),0)
function table(head:string[],rows:(string|number)[][]){
 const all=[head,...rows.map(r=>r.map(String))],w=head.map((_,i)=>Math.max(...all.map(r=>wide(r[i]))))
 all.forEach((r,n)=>{
  console.log(r.map((x,i)=>i===r.length-1?x:x+' '.repeat(w[i]-wide(x))).join('  '))
  if(!n)console.log(w.map(k=>'-'.repeat(k)).join('  '))
 })
}
const when=(t:number)=>new Date(t+8*3600000).toISOString().slice(5,16).replace('T',' ')
const share=(n:number,of:number)=>of?Math.round(n/of*100)+'%':'-'
const STEPS:Record<string,string>={fixKeep:'修复主城',collect:'收取物资',chapter2:'完成第一章',draw:'首次招募',team:'编成队伍',stage:'首次过关',chapter3:'完成第二章',enter:'迁入大地图',camp:'首次击败野怪',gather:'首次采集',chapter4:'完成第三章',chapter5:'完成第四章',join:'加入同盟',chapter6:'完成第五章',rally:'参与集结',chapter9:'完成第八章'}
function daily(days:number,now:number,since:number){
 console.log(`逐日（北京时间，自 ${dayKey(since)} 起计）`)
 table(['日期','新增','活跃','次日留存','七日留存','人均在线','战斗','招募'],Array.from({length:days},(_,i)=>now-i*DAY).filter(t=>dayKey(t)>=dayKey(since)).map(t=>{
  const d=day(db,t)??blank(),old=(n:number)=>dayKey(t+n*DAY)<=dayKey(now)
  return [dayKey(t),d.fresh,d.active,old(1)?`${d.back1}（${share(d.back1,d.fresh)}）`:'未到',old(7)?`${d.back7}（${share(d.back7,d.fresh)}）`:'未到',d.active?(d.online/60000/d.active).toFixed(1)+' 分':'-',d.battles,d.draws]
 }))
 const every=db.keys('stats:').map(k=>db.get<ReturnType<typeof blank>>(k)!),fresh=every.reduce((n,d)=>n+d.fresh,0)
 console.log(`\n关键步骤（自启用统计以来建城的 ${fresh} 人中，曾到达者）`)
 table(['步骤','人数','占新增'],steps.map(k=>{const n=every.reduce((n,d)=>n+(d.steps[k]??0),0);return [STEPS[k],n,share(n,fresh)]}))
}
function stats(days:number){
 const now=Date.now(),since=db.get<number>('stats-since')
 if(since===undefined)console.log('尚无统计，待有人登录后便有')
 else daily(days,now,since)
 // 现存角色当场点一遍，不落存档，注销者自然不在其中
 const at=new Map<number,{n:number,gone:number}>()
 for(const k of db.keys('player:')){
  const p=db.get<Player>(k)
  if(!p)continue
  const c=chapter(p,cfg.quests)||999,x=at.get(c)??{n:0,gone:0}
  x.n++;if(now-p.seen>3*DAY)x.gone++
  at.set(c,x)
 }
 console.log('\n现停在哪一章（赛季重开者从头计）')
 table(['章','人数','其中三日未来'],[...at].sort(([a],[b])=>a-b).map(([c,x])=>[c===999?'主线已成':`第${c}章 ${cfg.quests.find(q=>q.chapter===c)!.chapterName}`,x.n,x.gone]))
}
const KINDS:Record<string,string>={script:'脚本',engine:'引擎',shader:'着色',exit:'闪退'}
function faults(arg='20'){
 const {recent,signs}=crashes(db),one=Object.hasOwn(signs,arg)?signs[arg]:null
 const mem=(x:{vram:number,mem:number,total:number})=>`${x.vram} / ${x.mem} / ${x.total}`
 if(one){
  console.log(`${KINDS[one.kind]}　${one.text||'上次未正常退出'}\n${one.stack}\n发生 ${one.times} 次，上报 ${one.reports} 回，${when(one.first)} 至 ${when(one.last)}\n版本 ${one.versions.join('、')}　界面 ${one.screens.join('、')||'-'}\n`)
  table(['时间','版本','机型','系统','界面','次数','显存/可用/总内存 MB'],recent.filter(x=>x.sign===arg).map(x=>[when(x.at),x.version,x.model,x.os,x.screen,x.n,mem(x)]))
  return
 }
 if(!recent.length){console.log('没有收到错误上报');return}
 if(!(Number(arg)>0)){console.log('没有这个特征，或已被挤出');return}
 console.log('按特征合并（看详情：crashes 特征）')
 table(['特征','类别','次数','上报','最近','版本','界面','说明'],Object.entries(signs).sort(([,a],[,b])=>b.reports-a.reports||b.last-a.last).slice(0,Number(arg)).map(([k,s])=>[k,KINDS[s.kind],s.times,s.reports,when(s.last),s.versions[0],s.screens[0]??'-',(s.text||'上次未正常退出').split('\n')[0].slice(0,90)]))
 console.log('\n最近收到')
 table(['时间','特征','版本','机型','系统','界面','次数','显存/可用/总内存 MB'],recent.slice(0,Number(arg)).map(x=>[when(x.at),x.sign,x.version,x.model,x.os,x.screen,x.n,mem(x)]))
}
if(cmd==='stats')stats(Math.max(1,Math.min(400,Number(id)||14)))
else if(cmd==='crashes')faults(id)
else if(cmd==='list')for(const k of lists())for(const x of db.get<Complaint[]>(k)!.filter(x=>x.state!=='dismissed'))
 console.log(`[${x.state==='muted'?'已自动禁言':'待处理'}] ${x.message.name}（${x.message.playerId}）：${x.message.text}\n  消息 ${x.message.id}，举报 ${Object.values(x.by).join('、')}`)
else if(cmd==='mute'&&Number(arg)>0)edit(p=>{p.mutedUntil=Date.now()+Number(arg)*3600000})
else if(cmd==='unmute')edit(p=>{p.mutedUntil=0})
else if(cmd==='rename'&&arg)edit(p=>{
 p.name=arg
 const w=db.get<Realm>('realm:'+p.realmId)!;w.roster[p.id].name=arg;db.put('realm:'+w.id,w,db.dueAt('realm:'+w.id))
})
else if(cmd==='dismiss')db.transaction(()=>{for(const k of lists()){const l=db.get<Complaint[]>(k)!;for(const x of l)if(x.message.id===id)x.state='dismissed';db.put(k,l)}})
else console.log('用法：list | mute 玩家ID 小时 | unmute 玩家ID | rename 玩家ID 新名 | dismiss 消息ID | stats [天数] | crashes [条数或特征]')
db.close()

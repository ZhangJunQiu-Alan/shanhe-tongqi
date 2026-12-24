// 管理员工具，可在服务器运行时使用。
// node scripts/gm.ts list | mute 玩家ID 小时 | unmute 玩家ID | rename 玩家ID 新名 | dismiss 消息ID
import {sqlite} from '../src/storage.ts'
import type {Player,Realm} from '../src/model.ts'
import type {Complaint} from '../src/moderation.ts'
const db=sqlite(process.env.DB),[,,cmd,id,arg]=process.argv
const edit=(fn:(p:Player)=>void)=>db.transaction(()=>{
 const p=db.get<Player>('player:'+id)
 if(!p)throw new Error('没有这名玩家')
 fn(p);db.put('player:'+id,p);console.log('已处理：'+p.name)
})
const lists=()=>db.keys('complaints:')
if(cmd==='list')for(const k of lists())for(const x of db.get<Complaint[]>(k)!.filter(x=>x.state!=='dismissed'))
 console.log(`[${x.state==='muted'?'已自动禁言':'待处理'}] ${x.message.name}（${x.message.playerId}）：${x.message.text}\n  消息 ${x.message.id}，举报 ${Object.values(x.by).join('、')}`)
else if(cmd==='mute'&&Number(arg)>0)edit(p=>{p.mutedUntil=Date.now()+Number(arg)*3600000})
else if(cmd==='unmute')edit(p=>{p.mutedUntil=0})
else if(cmd==='rename'&&arg)edit(p=>{
 p.name=arg
 const w=db.get<Realm>('realm:'+p.realmId)!;w.roster[p.id].name=arg;db.put('realm:'+w.id,w,db.dueAt('realm:'+w.id))
})
else if(cmd==='dismiss')db.transaction(()=>{for(const k of lists()){const l=db.get<Complaint[]>(k)!;for(const x of l)if(x.message.id===id)x.state='dismissed';db.put(k,l)}})
else console.log('用法：list | mute 玩家ID 小时 | unmute 玩家ID | rename 玩家ID 新名 | dismiss 消息ID')
db.close()

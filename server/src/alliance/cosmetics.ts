import {cfg,check,str,DAY,type Data} from '../core/config.ts'
import type {Context} from '../core/context.ts'
import type {Player,Realm} from '../core/model.ts'
import {dateOf} from '../world/clock.ts'

const items=[
 ...cfg.alliance.cosmetics.titles.map(x=>({...x,kind:'title' as const})),
 ...cfg.alliance.cosmetics.frames.map(x=>({...x,kind:'frame' as const}))
]
const active=(owned:Record<string,number>,id:string,now:number)=>Object.hasOwn(owned,id)&&(owned[id]===0||owned[id]>now)

// 名册只缓存佩戴项与截止时刻。旧名册缺截止时刻时不推定永久。
export function appearance(source:Player|Realm['roster'][string]|undefined,now:number){
 const title=source?.title??'',frame=source?.frame??''
 const t=(source&&'titles' in source?source.titles[title]:source?.titleUntil)??-1
 const f=(source&&'frames' in source?source.frames[frame]:source?.frameUntil)??-1
 return {title:t===0||t>now?title:'',frame:f===0||f>now?frame:'',
  titleUntil:t>now?t:0,frameUntil:f>now?f:0}
}

// 名片、聊天与地图沿用稀疏字段，未佩戴时省略。
export function decoration(source:Parameters<typeof appearance>[0],now:number){
 const {title,frame,titleUntil,frameUntil}=appearance(source,now)
 return {...title?{title,titleUntil}:{},...frame?{frame,frameUntil}:{}}
}

// 每人只排最近一项。普通请求只比较自己的时刻，tick 只取队首。
export function schedule(w:Realm,p:Player){
 const at=Math.min(...Object.values(p.titles).filter(Boolean),...Object.values(p.frames).filter(Boolean))
 const r=w.roster[p.id],due=w.cosmeticDue
 if((r?.cosmeticAt??Infinity)===at)return
 if(r?.cosmeticAt)unschedule(w,p.id)
 if(!r)return
 if(!Number.isFinite(at)){delete r.cosmeticAt;return}
 r.cosmeticAt=at
 let lo=0,hi=due.length
 while(lo<hi){const mid=(lo+hi)>>>1;if(due[mid].at<=at)lo=mid+1;else hi=mid}
 due.splice(lo,0,{at,id:p.id})
}
export function unschedule(w:Realm,id:string){
 const i=w.cosmeticDue.findIndex(x=>x.id===id)
 if(i>=0)w.cosmeticDue.splice(i,1)
}
export function cosmeticTick(c:Context){
 const {cosmeticDue:due,roster}=c.w
 while(due.length&&due[0].at<=c.now){
  const {id}=due.shift()!
  if(!roster[id])continue
  delete roster[id].cosmeticAt
  const p=c.player(id)
  schedule(c.w,p)
 }
}
export function expire(c:Context,p:Player){
 let changed=false
 for(const owned of [p.titles,p.frames]){
  for(const id in owned)if(!active(owned,id,c.now)){delete owned[id];changed=true}
 }
 const view=appearance(p,c.now)
 if(changed||p.title!==view.title||p.frame!==view.frame){
  p.title=view.title;p.frame=view.frame
  c.push('cosmetic.update',view,[p.id])
 }
}

export function grant(c:Context,p:Player,id:string){
 const x=items.find(x=>x.id===id);if(!x)return ''
 const owned=x.kind==='title'?p.titles:p.frames
 const until=x.days&&owned[id]!==0?Math.max(c.now,owned[id]??0)+x.days*DAY:0
 owned[id]=until
 schedule(c.w,p)
 return `${x.kind==='title'?'称号':'头像框'}「${x.name}」${until?`（有效至${dateOf(until)}，北京时间）`:'（永久）'}`
}

export function cosmetic(c:Context,p:Player,type:string,d:Data){
 if(type==='cosmetic.info')return {items:items.map(x=>{
  const owned=x.kind==='title'?p.titles:p.frames
  return {...x,owned:active(owned,x.id,c.now),until:owned[x.id]??0,worn:p[x.kind]===x.id}
 }),...appearance(p,c.now)}
 const id=str(d.id,64),x=items.find(x=>x.id===id);check(x,'未找到该外显')
 check(active(x.kind==='title'?p.titles:p.frames,id,c.now),'尚未获得或已过期')
 if(type==='cosmetic.wear')p[x.kind]=id
 else if(p[x.kind]===id)p[x.kind]=''
 return {player:p,...appearance(p,c.now)}
}

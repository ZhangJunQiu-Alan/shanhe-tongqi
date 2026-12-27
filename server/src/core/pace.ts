// 换时间倍率：老区服按新倍率接着走。凡按游戏时间计的时刻，距今多远就按新旧倍率折算多远，
// 于是工期、免战、行军所余的游戏时间不变，赛季也仍在同一天，已领过的日常与奖励不会重来。
import {beijingDay,BEIJING_OFFSET,DAY,values} from './config.ts'
import {dayOf,ms,seasonEnd,type Player,type Realm} from './model.ts'

// 正常速度下，一日以北京时间零点为界
export const midnight=(t:number)=>beijingDay(t)*DAY-BEIJING_OFFSET
function shift(o:object|null|undefined,ks:string[],to:(x:number)=>number){
 if(o)for(const k of ks){const x=(o as Record<string,unknown>)[k];if(typeof x==='number'&&x>0)(o as Record<string,unknown>)[k]=to(x)}
}
export function repace(w:Realm,players:Player[],scale:number,now:number){
 const ratio=w.scale/scale,to=(x:number)=>Math.round(now+(x-now)*ratio),move=(o:object|null|undefined,...ks:string[])=>shift(o,ks,to)
 const day=dayOf(w,now),start=w.start,days=(t:number)=>Math.round((t-start)*w.scale/DAY),begins=days(w.league.start),due=w.league.due&&days(w.league.due)
 w.start=scale===1?midnight(now)-(day-1)*DAY:to(w.start)
 w.scale=scale
 // 倍率除不尽时，日界上的零头不可让日序倒退
 while(dayOf(w,now)<day)w.start--
 while(dayOf(w,now)>day)w.start++
 // 采集本就按现实时间计，不动
 for(const m of values(w.marches))if(m.status!=='working')move(m,'start','end')
 for(const r of values(w.rallies))move(r,'depart','end','at')
 for(const x of [...values(w.builds),...values(w.holds)])move(x,'start','end','at','calm')
 for(const x of values(w.cities)){move(x,'at','brokenAt','since','safe','turned');move(x.project,'start','end')}
 // 同盟赛季与大区赛季同止，随开区时刻一并折算
 // 旧档延到的结算日界仍落在新倍率下同一日的日界上，反复改倍率不漂移
 if(due)w.league.due=w.start+ms(w,due*86400)
 w.league.end=seasonEnd(w)
 w.league.start=w.start+Math.round(begins*DAY/scale);w.league.day=day;move(w,'upkeepAt')
 for(const x of [...w.pacts,...w.wars])move(x,'start','end')
 for(const x of values(w.roster))move(x,'shield')
 for(const a of values(w.alliances)){
  move(a,'pointsAt');for(const x of values(a.research))move(x,'start','end');for(const x of values(a.asked))move(x,'at')
  for(const o of [...a.orders,...a.routes??[]])move(o,'strike','until')
 }
 for(const p of players){
  move(p,'updatedAt','staminaAt','protectedUntil','truceAt','calm','moved','wandered','quitAt')
  for(const j of p.queues)move(j,'start','end')
  for(const h of values(p.heroes))move(h,'rest')
  move(p.buffs,...Object.keys(p.buffs??{}));move(p.shield,'from','until');move(p.brace,'from','until');move(p.vassal,'until');move(p.wall,'at')
 }
 w.sitesAt=Math.min(w.sitesAt,now)
}

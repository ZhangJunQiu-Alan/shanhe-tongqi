import { randomUUID } from 'node:crypto'
import type {Point} from './hex.ts'
import {cfg,DAY,type Amounts} from './config.ts'
export const uid=()=>randomUUID()
export type Team={teamId:string,heroIds:string[],troops:number[],formation:string}
export type Hero={level:number,stars:number,cultivation:number,copies:number,skills:string[],equipment:(string|null)[]}
export const newHero=():Hero=>({level:1,stars:0,cultivation:0,copies:0,skills:[],equipment:[null,null]})
export type Job={id:string,kind:'build'|'train'|'heal'|'research',target:string,count:number,cost:Amounts,start:number,end:number,helpers:string[]}
export type Mail={id:string,title:string,text:string,rewards:Amounts,read:boolean,claimed:boolean,at:number}
export type Player={
 id:string,name:string,realmId:string,createdAt:number,season:number,updatedAt:number,
 resources:Amounts,fractions:Amounts,items:Amounts,buildings:Amounts,queues:Job[],techs:string[],
 troops:Amounts,wounded:Amounts,heroes:Record<string,Hero>,tactics:Amounts,equipment:{id:string,recipeId:string}[],
 teams:Record<string,Team>,pity:Amounts,stamina:number,staminaAt:number,stages:Amounts,
 quests:string[],stats:Amounts,lifetime:Amounts,achievements:string[],cosmetics:string[],
 day:number,daily:Amounts,claimed:string[],signDays:number,lastSign:number,freeUsed:boolean,
 eventIndex:number,eventStats:Amounts,eventClaimed:boolean,
 home:Point|null,protectedUntil:number,lands:Point[],allianceId:string|null,merit:number,
 blocked?:string[],mutedUntil?:number,
 mail:Mail[],reports:{id:string,title:string,at:number,result:string,won:string,lost:number,killed:number,foe:string|null}[]
}
export type March={id:string,playerId:string,teamId:string,action:string,from:Point,to:Point,start:number,end:number,status:'outbound'|'returning'|'stationed'|'waiting',rallyId?:string}
export type Rally={id:string,leader:string,allianceId:string,target:Point,depart:number,end:number,marchIds:string[]}
export type Message={id:string,channel:string,playerId:string,name:string,text:string,at:number}
export type Alliance={id:string,name:string,roles:Record<string,string>,applications:string[],funds:number,techs:Amounts,cities:string[],marks:(Point&{text:string})[],capacity:number}
export type Realm={
 id:string,start:number,season:number,scale:number,phase:number,roster:Record<string,{name:string,merit:number,allianceId:string|null}>,
 alliances:Record<string,Alliance>,owners:Record<string,string>,truce:Record<string,number>,homes:Record<string,string>,
 marches:Record<string,March>,rallies:Record<string,Rally>,chat:Record<string,Message[]>,cities:Record<string,{allianceId:string|null,hp:number}>
}
export function newRealm(start:number,scale:number):Realm{
 return {id:uid(),start,scale,season:1,phase:0,roster:{},alliances:{},owners:{},truce:{},homes:{},marches:{},rallies:{},chat:{},
 cities:Object.fromEntries(cfg.map.cities.map(c=>[c.id,{allianceId:null,hp:c.hp}]))}
}
export const ms=(w:Realm,seconds:number)=>Math.ceil(seconds*1000/w.scale)
export const dayOf=(w:Realm,t:number)=>Math.floor((t-w.start)*w.scale/DAY)+1
export function seasonInfo(w:Realm,t:number){
 return {number:w.season,start:w.start,end:w.start+ms(w,86400*cfg.season.days),day:dayOf(w,t),phase:cfg.season.phases[w.phase].name,
 starCap:Math.min(cfg.rules.starCap,cfg.season.starBase+w.season-1),cultivationCap:Math.min(cfg.rules.cultivationCap,cfg.season.cultivationBase*w.season),timeScale:w.scale}
}
export function newPlayer(w:Realm,t:number):Player{
 const id=uid()
 return {id,name:'城主'+id.slice(0,6),realmId:w.id,season:w.season,createdAt:t,updatedAt:t,
 resources:{wood:3100,food:3100,iron:3100,stone:3100,coin:3100},fractions:{},
 items:{tokens:10,manual:12,shards:0,xp:300,ore:4,elixir:0,speedups:0},
 buildings:Object.fromEntries(cfg.buildings.map(b=>[b.id,1])),queues:[],techs:[],
 troops:Object.fromEntries(cfg.troops.map(t=>[t.id,1250])),wounded:Object.fromEntries(cfg.troops.map(t=>[t.id,0])),
 heroes:Object.fromEntries(cfg.rules.starters.map(id=>[id,newHero()])),tactics:{},equipment:[],teams:{},pity:{优:0,绝:0},
 stamina:cfg.rules.staminaCap,staminaAt:t,stages:{},quests:[],stats:{},lifetime:{},achievements:[],cosmetics:[],
 day:dayOf(w,t),daily:{},claimed:[],signDays:0,lastSign:0,freeUsed:false,eventIndex:Math.floor((dayOf(w,t)-1)/3),eventStats:{},eventClaimed:false,
 home:null,protectedUntil:t+ms(w,cfg.map.protectionHours*3600),lands:[],allianceId:null,merit:0,mail:[],reports:[]}
}

import {BEIJING_OFFSET,DAY,beijingDay,byId,cfg,check,str,type Data} from '../core/config.ts'
import {earn} from '../city/economy.ts'
import {seasonInfo,type Player} from '../core/model.ts'
import type {Context} from '../core/context.ts'

type Pack=typeof cfg.mall.packs[number]
function period(c:Context,pack:Pack){
 const day=beijingDay(c.now)
 switch(pack.period){
 case 'day':return {at:day,resetAt:(day+1)*DAY-BEIJING_OFFSET}
 case 'week':{
  const week=Math.floor((day+3)/7)
  return {at:week,resetAt:((week+1)*7-3)*DAY-BEIJING_OFFSET}
 }
 case 'season':return {at:c.w.season,resetAt:seasonInfo(c.w,c.now).end}
 case 'lifetime':return {at:0,resetAt:null}
 }
}
function stock(c:Context,p:Player,pack:Pack){
 const {at,resetAt}=period(c,pack),bought=p.mallBought[pack.id]
 return {at,resetAt,left:pack.limit-(bought?.at===at?bought.n:0)}
}
export function betaSkin(c:Context,p:Player){
 if(p.skins.includes('beta'))return
 p.skins.push('beta')
 c.mail(p,'内测外观已发放','已获得内测限定外观「花涧飞瀑」，可前往商城换上。')
}
export function mall(c:Context,p:Player,type:string,d:Data){
 switch(type){
 case 'mall.info':return {player:p,dailyResetAt:(beijingDay(c.now)+1)*DAY-BEIJING_OFFSET,packs:cfg.mall.packs.map(pack=>{
  const {left,resetAt}=stock(c,p,pack)
  return {id:pack.id,left,resetAt}
 })}
 case 'mall.daily':{
  const day=beijingDay(c.now)
  check(p.mallDailyDay<day,'今日点券已领取','LIMIT')
  p.mallDailyDay=day;p.coupon+=cfg.mall.daily
  return {player:p,rewards:{coupon:cfg.mall.daily}}
 }
 case 'mall.recharge':check(false,'内测期暂未开放','FORBIDDEN');break
 case 'mall.buy':{
  const pack=byId(cfg.mall.packs,str(d.packId)),{at,left}=stock(c,p,pack)
  check(left>0,'已达到限购次数','LIMIT')
  check(p.coupon>=pack.price,'点券不足','COST')
  p.coupon-=pack.price;p.mallBought[pack.id]={at,n:pack.limit-left+1}
  earn(p,c.w,pack.gives)
  return {player:p,rewards:pack.gives,left:left-1}
 }
 case 'skin.wear':{
  const skin=byId(cfg.skins,str(d.skinId,64,0))
  check(!skin.id||p.skins.includes(skin.id),'未拥有此外观','FORBIDDEN')
  p.skin=skin.id
  return {player:p}
 }
 }
}

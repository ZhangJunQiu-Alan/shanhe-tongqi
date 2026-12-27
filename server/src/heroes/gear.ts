import {randomInt} from 'node:crypto'
import {byId,cfg,check,integer,str,sum,values,type Amounts,type Data} from '../core/config.ts'
import {uid,type Gear,type Hero,type Player} from '../core/model.ts'
import {effect,earn,need,pay,record,stationBonus} from '../city/economy.ts'
import type {Realm} from '../core/model.ts'

const PERCENT=(id:string)=>!byId(cfg.gear.affixes,id).flat
export const recipe=(g:Gear)=>byId(cfg.equipment,g.recipeId)
export const gearBonus=(g:Gear)=>Math.round(recipe(g).bonus*(100+g.level*cfg.gear.rules.perLevel)/100)
// 一位武将全部穿戴的加成：flat 为点数，mods 为百分比
export function gearStats(p:Player,h:Hero){
 const flat:Amounts={},mods:Amounts={},worn:Record<string,number>={}
 const add=(to:Amounts,k:string,v:number)=>{to[k]=(to[k]??0)+v}
 for(const id of h.equipment){
  const g=id&&p.equipment.find(x=>x.id===id)
  if(!g)continue
  const r=recipe(g)
  add(flat,r.stat,gearBonus(g))
  for(const a of g.affixes)add(PERCENT(a.id)?mods:flat,a.id,a.value)
  if(r.set)worn[r.set]=(worn[r.set]??0)+1
 }
 for(const [id,n] of Object.entries(worn)){
  const set=byId(cfg.gear.sets,id)
  if(n>=2)for(const [k,v] of Object.entries(set.two))add(mods,k,v)
  if(n>=4)for(const [k,v] of Object.entries(set.four))add(mods,k,v)
 }
 return {flat,mods}
}
function roll(grade:string){
 const pool=[...cfg.gear.affixes],scale=cfg.gear.rules.scale[grade]
 return Array.from({length:cfg.gear.rules.affixSlots[grade]},()=>{
  const [a]=pool.splice(randomInt(pool.length),1)
  return {id:a.id,value:Math.max(1,Math.round((a.min+(a.max-a.min)*randomInt(1001)/1000)*scale))}
 })
}
export function forged(recipeId:string):Gear{
 return {id:uid(),recipeId,level:0,affixes:roll(byId(cfg.equipment,recipeId).grade)}
}
export const enhanceCost=(g:Gear)=>({ore:cfg.gear.rules.enhance.ore*(g.level+1),coin:cfg.gear.rules.enhance.coin*(g.level+1)})
export function gear(p:Player,w:Realm,type:string,d:Data){
 need(p,5)
 if(type==='equip.forge'){
  const r=byId(cfg.equipment,d.recipeId),cut=stationBonus(p,'forge'),coinCut=effect(p,'forge').forgeBonus
  check(p.buildings.forge>=r.level,'铁匠铺等级不足')
  check(p.equipment.length<300,'装备库已满，请先熔炼')
  pay(p,Object.fromEntries(Object.entries(r.cost).map(([id,n])=>[id,Math.ceil(n*(100-cut-(id==='coin'?coinCut:0))/100)])))
  const item=forged(r.id)
  p.equipment.push(item);record(p,'forgeCount')
  return {player:p,item}
 }
 const worn=(id:string)=>values(p.heroes).some(h=>h.equipment.includes(id))
 if(type==='equip.salvage'){
  check(Array.isArray(d.itemIds)&&d.itemIds.length>0&&d.itemIds.length<=50)
  const ids=new Set(d.itemIds.map(x=>str(x))),gain:Amounts={ore:0,steel:0}
  for(const id of ids){
   const g=byId(p.equipment,id),cost=recipe(g).cost as Amounts
   check(!worn(id)&&!g.locked,'已佩戴或已锁定的装备不能熔炼')
   gain.ore+=Math.floor(cost.ore*cfg.gear.rules.salvage.ore)+sum(Array.from({length:g.level},(_,i)=>i+1))
   gain.steel+=Math.floor((cost.steel??0)*cfg.gear.rules.salvage.steel)
  }
  p.equipment=p.equipment.filter(g=>!ids.has(g.id));earn(p,w,gain);record(p,'salvage',ids.size)
  return {player:p,rewards:gain}
 }
 const g=byId(p.equipment,d.itemId)
 if(type==='equip.enhance'){
  check(g.level<Math.min(cfg.gear.rules.maxLevel,p.buildings.forge),'强化等级不能超过铁匠铺等级')
  pay(p,enhanceCost(g));g.level++;record(p,'enhance')
 }else if(type==='equip.reforge'){
  pay(p,cfg.gear.rules.reforge);g.affixes=roll(recipe(g).grade);record(p,'reforge')
 }else if(type==='equip.lock')g.locked=!g.locked
 return {player:p,item:g}
}
export function wear(p:Player,hero:Hero,d:Data){
 need(p,5)
 const slot=integer(d.slot,0,3)
 if(d.itemId===null){hero.equipment[slot]=null;return}
 const item=byId(p.equipment,d.itemId)
 check(recipe(item).slot===slot,'装备栏不符')
 // 从别人身上换下来，不必先去卸下
 for(const h of values(p.heroes))h.equipment=h.equipment.map(x=>x===item.id?null:x)
 hero.equipment[slot]=item.id
}
export function talent(p:Player,hero:Hero,d:Data){
 const path=byId(cfg.talents,d.talentId),used=sum(values(hero.talents))
 check((hero.talents[path.id]??0)<path.nodes.length,'天赋已满级')
 check(used<Math.floor(hero.level/cfg.rules.talentEvery),'天赋点不足')
 hero.talents[path.id]=(hero.talents[path.id]??0)+1
 // 只计该将历来最高点数的增量，重置再点不重复计
 if(used+1>(hero.peak??0)){hero.peak=used+1;record(p,'talent')}
}

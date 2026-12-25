// 武将、战法、羁绊的汇编。
import {pair,t} from './lang.ts'
import {bondLines,roster} from './heroes.ts'
import {civic} from './civic.ts'
import {lore} from './lore.ts'
import {general,tactic} from './tactics.ts'
const rows=roster.split('\n').map(l=>l.split('|'))
for(const name of civic.keys())if(!rows.some(r=>r[0]===name))throw new Error('未知内政武将 '+name)
const bios=new Map(lore.split('\n').map(l=>{const [n,...x]=l.split('|');return [n,x]}))
// 前三十六位的专属战法占 skill1-36，其后可传授战法占 37-52，新增内容依次续编
const original=100 // 旧战法编号须与存档一致
const shared=general.split('\n')
const own=(i:number)=>'skill'+(i<36?i+1:i<original?i+17:i+shared.length+1)
const taught=(i:number)=>'skill'+(i<16?i+37:i+original+1)
export const heroes=rows.map((r,i)=>{
  const [bio,bioEn,line,lineEn]=bios.get(r[0])??[]
  if(!lineEn)throw new Error('缺少小传 '+r[0])
  const base=r[15]?rows.findIndex(x=>x[0]===r[15]):i
  if(base<0)throw new Error('未知形态人物 '+r[15])
  const specialty=civic.get(r[0])
  return {id:'h'+(i+1),base:'h'+(base+1),form:r[16]??'',name:t(r[0],r[1]),camp:r[2],quality:r[3],command:({良:2,优:3} as Record<string,number>)[r[3]]??4,troop:r[4],
    force:+r[5],mind:+r[6],guard:+r[7],speed:+r[8],tacticId:own(i),bio:t(bio,bioEn),line:t(line,lineEn),...(specialty?{civic:specialty}:{})}
})
export const tactics=[
  ...rows.map((r,i)=>tactic(own(i),r[9],r[10],r[11] as 'force',+r[12],+r[13],r[14],{exclusive:true,grade:'天神'.includes(r[3])?'绝':r[3]})),
  ...shared.map((l,i)=>{const r=l.split('|');return tactic(taught(i),r[0],r[1],r[2] as 'force',+r[3],+r[4],r[5],{exclusive:false,grade:r[6],mode:r[7],source:r[8]})})
].sort((a,b)=>+a.id.slice(5)-+b.id.slice(5))
export const id=(names:string)=>names.split(' ').map(n=>{
  const h=heroes.find(h=>h.name===n)
  if(!h)throw new Error('未知武将 '+n)
  return h.id
})
export const bonds=bondLines.split('\n').map((l,i)=>{
  const [name,english,need,stat,bonus,members]=l.split('|')
  return {id:'bond'+(i+1),name:t(name,english),need:+need,stat,bonus:+bonus,heroIds:id(members)}
})
export const starters=id('曹仁 太史慈 荀彧')
// 天赋：每五级得一点，三条路各五层，换季随等级重置
export const talents=[
  {id:'valor',name:pair('骁勇=Valour'),nodes:[['force',4],['normal',8],['first',12],['leech',6],['skill',10]]},
  {id:'bastion',name:pair('坚城=Bastion'),nodes:[['guard',4],['reduce',4],['shield',12],['thorns',8],['reduce',7]]},
  {id:'insight',name:pair('奇谋=Insight'),nodes:[['mind',4],['skill',5],['burn',14],['heal',14],['morale',20]]}
].map(x=>({...x,nodes:x.nodes.map(([stat,value])=>({stat:stat as string,value:value as number}))}))

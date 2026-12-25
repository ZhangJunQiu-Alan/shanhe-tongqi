// 起名：用户名与角色名同一套规矩。一字即可，至多八个汉字或十六个字母数字。
import {check} from '../core/config.ts'
import type {Realm} from '../core/model.ts'
import {clean} from '../core/moderation.ts'

export const NAME_RULE='请输入 1–8 个汉字，或 1–16 个字母、数字'
export const nameKey=(name:string)=>name.normalize('NFKC').trim().toLowerCase()
// 建号时的占位名，等同未取名
export const placeholder=(name:string)=>/^城主[0-9a-f]{6}$/i.test(name)
const width=(s:string)=>[...s].reduce((n,ch)=>n+(/[a-z0-9_]/i.test(ch)?1:2),0)
export function wellNamed(value:unknown){
 check(typeof value==='string'&&value.length<=64&&value.isWellFormed(),NAME_RULE)
 const name=clean(value.normalize('NFKC').trim())
 check(/^[\p{L}\p{N}_]+$/u.test(name)&&width(name)<=16,NAME_RULE)
 check(!placeholder(name),'该名称不可使用，请另取一个')
 return name
}
export const nameTaken=(w:Realm,name:string,self='')=>Object.entries(w.roster).some(([id,p])=>id!==self&&nameKey(p.name)===nameKey(name))
export function roleName(w:Realm,value:unknown,self=''){
 const name=wellNamed(value)
 check(!nameTaken(w,name,self),'该区已有同名角色','TAKEN')
 return name
}
// 用户名可直接作角色名时返回它；重名或不合规矩则为空，由玩家另取
export function fromUsername(w:Realm,username:string|undefined,self=''){
 if(!username)return
 try{return roleName(w,username,self)}catch{return}
}

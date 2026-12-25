import {DatabaseSync} from 'node:sqlite'
import {mkdirSync} from 'node:fs'
import {fileURLToPath} from 'node:url'
import {index,key,point,unkey} from './hex.ts'
import type {Realm} from './model.ts'

export interface Storage {
 get<T>(key:string):T|undefined
 put(key:string,data:unknown,due?:number,keepSites?:boolean):void
 remove(key:string):void
 due(now:number):string[]
 dueAt(key:string):number|undefined
 keys(prefix:string):string[]
 transaction<T>(fn:()=>T):T
 close():void
}
export function sqlite(file?:string):Storage{
 if(!file){
  const dir=new URL('../../data/',import.meta.url)
  mkdirSync(dir,{recursive:true})
  file=fileURLToPath(new URL('game.sqlite',dir))
 }
 const db=new DatabaseSync(file)
 db.exec(`PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL; PRAGMA busy_timeout=3000;
 CREATE TABLE IF NOT EXISTS records(k TEXT PRIMARY KEY,v TEXT NOT NULL,due INTEGER);
 CREATE INDEX IF NOT EXISTS pending ON records(due) WHERE due IS NOT NULL`)
 const get=db.prepare('SELECT v FROM records WHERE k=?'),put=db.prepare('INSERT OR REPLACE INTO records VALUES(?,?,?)'),
 del=db.prepare('DELETE FROM records WHERE k=?'),due=db.prepare('SELECT k FROM records WHERE due<=?'),
 when=db.prepare('SELECT due FROM records WHERE k=?'),list=db.prepare('SELECT k FROM records WHERE k>=? AND k<?')
 const sitesKey=(k:string)=>'sites:'+k.slice(6)
 const snapshots=new WeakMap<object,{raw:string,nodes:Realm['nodes'],camps:Realm['camps']}>()
 type Sites=[number,string,number,number?,number?][]
 return {
  get<T>(k:string):T|undefined{
   const row=get.get(k)
   if(!row)return
   const data=JSON.parse(String(row.v))
   if(k.startsWith('realm:')){
    const row=get.get(sitesKey(k)),raw=row?String(row.v):undefined
    if(raw){
     data.nodes={};data.camps={}
     for(const [i,kind,level,left,total] of JSON.parse(raw) as Sites){
      const at=key(point(i))
      if(left===undefined)data.camps[at]={kind,level,mob:true}
      else data.nodes[at]={kind,level,left,total}
     }
     snapshots.set(data,{raw,nodes:data.nodes,camps:data.camps})
    }
   }
   return data as T
  },
  put(k,data,time,keepSites){
   if(k.startsWith('realm:')){
    const {nodes,camps,...realm}=data as Realm
    if(nodes&&camps){
     const saved=snapshots.get(data as object)
     if(keepSites&&saved?.nodes===nodes&&saved.camps===camps){
      put.run(k,JSON.stringify(realm),time??null);return
     }
     const sites:Sites=[
      ...Object.entries(nodes).map(([at,n]):Sites[number]=>[index(unkey(at)),n.kind,n.level,n.left,n.total]),
      ...Object.entries(camps).map(([at,m]):Sites[number]=>[index(unkey(at)),m.kind,m.level])
     ]
     const raw=JSON.stringify(sites)
     if(raw!==saved?.raw)put.run(sitesKey(k),raw,null)
     put.run(k,JSON.stringify(realm),time??null);return
    }
    del.run(sitesKey(k))
   }
   put.run(k,JSON.stringify(data),time??null)
  },
  remove(k){del.run(k);if(k.startsWith('realm:'))del.run(sitesKey(k))},
  dueAt(key){const row=when.get(key);return row?.due==null?undefined:Number(row.due)},
  keys(prefix){return list.all(prefix,prefix+'\uffff').map(r=>String(r.k))},
  due(now){return due.all(now).map(r=>String(r.k))},
  transaction(fn){
   db.exec('BEGIN IMMEDIATE')
   try{const result=fn();db.exec('COMMIT');return result}
   catch(error){db.exec('ROLLBACK');throw error}
  },
  close(){db.close()}
 }
}

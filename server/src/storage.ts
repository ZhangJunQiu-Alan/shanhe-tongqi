import {DatabaseSync} from 'node:sqlite'
import {mkdirSync} from 'node:fs'
import {fileURLToPath} from 'node:url'

export interface Storage {
 get<T>(key:string):T|undefined
 put(key:string,data:unknown,due?:number):void
 remove(key:string):void
 due(now:number):string[]
 dueAt(key:string):number|undefined
 keys(prefix:string):string[]
 transaction<T>(fn:()=>T):T
 close():void
}
export function sqlite(file?:string):Storage{
 if(!file){
  const dir=new URL('../data/',import.meta.url)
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
 return {
  get(key){const row=get.get(key);return row?JSON.parse(String(row.v)):undefined},
  put(key,data,time){put.run(key,JSON.stringify(data),time??null)},
  remove(key){del.run(key)},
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

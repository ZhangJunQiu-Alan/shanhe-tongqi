// 热备份：node scripts/backup.ts 目录 保留份数。运行中可用；备份后即时校验，坏档不留。
import {DatabaseSync} from 'node:sqlite'
import {existsSync,readdirSync,rmSync,statSync} from 'node:fs'
import {join} from 'node:path'
import {fileURLToPath} from 'node:url'
const [,,dir,keep='48']=process.argv
if(!dir||!(Number(keep)>0))throw new Error('用法：backup.ts 目录 保留份数')
const source=process.env.DB??fileURLToPath(new URL('../data/game.sqlite',import.meta.url))
if(!existsSync(source)){console.log('尚无存档，跳过');process.exit()}
const file=join(dir,`game-${new Date().toISOString().slice(0,19).replaceAll(':','')}.sqlite`)
const db=new DatabaseSync(source,{readOnly:true})
db.exec(`PRAGMA busy_timeout=10000`)
db.prepare('VACUUM INTO ?').run(file)
db.close()
const copy=new DatabaseSync(file,{readOnly:true})
const state=copy.prepare('PRAGMA integrity_check').get()!.integrity_check
copy.close()
if(state!=='ok'){rmSync(file);throw new Error('备份校验未通过：'+state)}
const all=readdirSync(dir).filter(f=>/^game-[\dT-]+\.sqlite$/.test(f)).sort()
for(const f of all.slice(0,-Number(keep)))rmSync(join(dir,f))
console.log(`已备份 ${file}（${Math.round(statSync(file).size/1024)} KB），现存 ${Math.min(all.length,Number(keep))} 份`)

// 寻盟和建盟巡览布景服。用法：node client/dev/seek.mjs <端口>
import {listen} from '../../server/src/core/server.ts'
import {sqlite} from '../../server/src/core/storage.ts'
import {newAlliance,newPlayer} from '../../server/src/core/model.ts'

const port=Number(process.argv[2]),db=sqlite(':memory:')
if(!Number.isInteger(port)||port<1||port>65535)throw Error('请指定有效端口')
await listen({port,host:'127.0.0.1',dev:true,db,downloadRate:1e9})

const scenes=[
 ['听涛会','听涛',0,5,2,24,1,390000,'direct',1000,4,'不争一时，只求长久。新人也欢迎。'],
 ['长风盟','长风',0,0,5,40,5,2865000,'review',0,0,'浩气长风，共图天下。活跃优先，久战同心。'],
 ['山河无恙','山河',0,3,3,30,4,1286000,'direct',50000,6,'山河同守，兄弟同心。稳定发展，共谋霸业。'],
 ['青崖社','青崖',1,2,3,30,2,310000,'open',0,0,'行至青崖，休整再出发。'],
 ['临江阁','临江',2,4,2,24,3,500000,'review',1000,4,'常驻江岸，欢迎并肩。'],
 ['孤城','孤',3,7,4,3,3,3400000,'open',0,0,'粮草充足，静待来日。'],
 ['关山万里飞雪连营共守山河','关山飞雪',4,6,4,35,2,3300000,'direct',100000000,19,'万里雪落关山，身在塞外也可遥望故园。盟友同守关隘，往来见旗便知是故人。每晚戌时集结，共守山河。'],
 ['河梁会','河梁',5,1,1,20,2,285000,'open',0,0,'过河梁来，一起安营。'],
 ['南风','南风',1,0,1,20,2,235000,'open',0,0,'行军不误农时。'],
 ['照夜堂','照夜',2,6,1,20,2,190000,'review',0,0,'长夜可共守。'],
 ['观沧海','沧海',3,4,1,20,2,145000,'direct',1000,4,'潮生时议事。'],
 ['渡鸦营','渡鸦',5,7,1,20,2,99000,'open',0,0,'故人多在此间。'],
]
function seed(k){
 const w=db.get(k)
 if(!w||w.alliances['seek-0'])return
 const now=Date.now()
 scenes.forEach(([name,tag,form,color,level,capacity,count,power,mode,need,keep,intro],i)=>{
  const a=newAlliance('seek-'+i,name,now-scenes.length*1000+i*1000,level)
  Object.assign(a,{tag,badge:{form,color},capacity,intro,recruit:{mode,power:need,keep}})
  for(let j=0;j<count;j++){
   const p=newPlayer(w,now)
   p.name=tag+'将'+(j+1);p.allianceId=a.id;p.buildings.keep=9
   a.roles[p.id]=j===0?'leader':'member'
   w.roster[p.id]={name:p.name,allianceId:a.id,merit:0,power:Math.floor(power/count),keep:9,seen:now}
   db.put('player:'+p.id,p)
  }
  w.alliances[a.id]=a
 })
 db.put(k,w,db.dueAt(k)??now+1000,true)
 console.log('寻盟布景已就绪')
}
setInterval(()=>{for(const k of db.keys('realm:'))seed(k)},300)

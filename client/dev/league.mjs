// 同盟巡览的布景服：内存库，见有名为「山河会」的同盟便补上盟友、城池、工事、任务与贡献。
// 用法：node client/dev/league.mjs <端口>
import {listen} from '../../server/src/core/server.ts'
import {sqlite} from '../../server/src/core/storage.ts'
import {cfg} from '../../server/src/core/config.ts'
import {disc,distance,index,key,point} from '../../server/src/core/hex.ts'
import {emptySite} from '../../server/src/world/nodes.ts'
import {helpJobs,newAlliance,newPlayer} from '../../server/src/core/model.ts'
const port=+process.argv[2],db=sqlite(':memory:')
// 待定规则在此填一组演示用的数，好看清各页有内容时的样子；加参数 --bare 则保留待定；--member 则以普通成员身份看。绝不进正式配置
const A=cfg.alliance
if(!process.argv.includes('--bare')){
 Object.assign(A.season.points,{kill:10,siege:200,gate:60,raze:40,rally:5,defend:80});Object.assign(A.season.fair,{minLoss:500,flipHours:24})
 Object.assign(A.upkeep,{hours:6,food:Array.from({length:10},(_,i)=>4000*(i+1)),types:{military:1,economy:.8,strategy:1,core:1.5,tech:1},resume:'manual'})
 Object.assign(A.farm,{limit:4,range:5,from:'member',levels:[1,2,3].map(n=>({cost:{wood:2000*n,stone:1000*n},seconds:900*n,daily:3000*n}))})
 for(const x of [...A.tasks.personal.daily,...A.tasks.personal.weekly])x.rewards={tokens:1}
}
await listen({port,dev:true,db,downloadRate:1e9})
const names=['沈砚','顾长川','陆听雪','萧寒','谢临渊','白芷','裴照','宋怀瑾','温如玉']
function seed(k){
 const w=db.get(k),a=Object.values(w.alliances).find(a=>a.name==='山河会')
 if(!a||a.battles.length)return
 const now=Date.now(),me=Object.keys(a.roles)[0],home=db.get('player:'+me).home
 if(!home)return
 const mates=names.map((name,i)=>{
  const p=newPlayer(w,now);p.name=name;p.buildings.keep=8+i%4;p.buildings.embassy=9;p.allianceId=i<6?a.id:null;if(i===8)p.buildings.keep=5
  const at=disc(home,8+i).map(point).find(x=>emptySite(w,x)&&distance(x,home)>2+i)
  p.home=at;w.homes[key(at)]=p.id;p.seen=now-[3e6,9e6,5e7,1.5e8,4e8,7e5,2e7,1e6,6e6][i];w.roster[p.id]={name,merit:120*i,allianceId:p.allianceId,keep:p.buildings.keep,seen:p.seen}
  db.put('player:'+p.id,p);return p
 })
 mates.slice(0,6).forEach((p,i)=>{a.roles[p.id]=['deputy','champion','officer','elite','member','member'][i];a.ledger[p.id]={total:2600-i*310,season:900-i*120,balance:1400-i*200}})
 a.ledger[me]={total:1880,season:640,balance:1250,feats:{kill:21400,valor:3120,capture:4,defend:2,rally:18,raze:1},now:{kill:8200,valor:1040,capture:2,rally:6}}
 mates.slice(0,6).forEach((p,i)=>Object.assign(a.ledger[p.id],{feats:{kill:30000-4e3*i,valor:4000-500*i,capture:5-i%3,rally:20-i},now:{kill:9000-900*i,valor:1200-150*i}}));a.applications=mates.slice(6).map(p=>p.id)
 const own=(al,ids)=>{for(const id of ids){al.cities.push(id);Object.assign(w.cities[id],{allianceId:al.id,since:now})}}
 const by=[...cfg.map.cities].sort((x,y)=>distance(x,home)-distance(y,home)),pick=t=>by.find(c=>c.type===t).id
 own(a,['military','economy','strategy','core','tech'].map(pick));own(a,[by.find(c=>c.kind==='gate').id])
 const m=pick('military');Object.assign(w.cities[m],{level:3,works:{parade:2},project:{target:'level',need:{wood:24000,stone:24000,food:15000,iron:15000},have:{wood:16000,food:15000},start:0,end:0}})
 w.cities[pick('economy')].project={target:'market',need:{wood:4000},have:{wood:4000},start:now-6e5,end:now+12e5}
 Object.assign(a,{tag:'山河',badge:{form:2,color:4},intro:'同守山河，共逐天下。每晚八点集结。',recruit:{mode:'review',power:3000,keep:8},level:4,exp:9200,capacity:32,funds:86000,
  stores:{food:152000,wood:98000,stone:120500,iron:76000},techs:{...a.techs,harvest:4,gather:2,force:3,guard:1,march:3},research:{force:{start:now-6e5,end:now+36e5},rally:{start:now-3e6,end:now+9e5}},
  points:4210,score:{first:420,hold:3170,defend:300,war:320},deeds:{capture:6,kill:48200,build:3,help:126,defend:2},study:{gather:{coin:1200,wood:4000},siege:{iron:2000}},advice:['force','siege'],stewards:[mates[1].id],honors:[{n:2,place:1,points:9120,cities:7},{n:1,place:3,points:5230,cities:4}],
  battles:[{at:now-36e5,kind:'city',name:'白榆',side:'attack',foe:'',fell:true,q:home.q,r:home.r},{at:now-72e5,kind:'gate',name:'石门关',side:'defend',foe:'临江阁',fell:false,q:home.q,r:home.r}]})
 const spot=(lo,hi)=>disc(home,hi).map(point).find(x=>distance(x,home)>=lo&&emptySite(w,x))
 for(const [kind,lo,hi] of [['hq',2,5],['flag',9,11],['beacon',4,7],['depot',6,8],['fort',7,9]]){
  const at=spot(lo,hi),x=cfg.war.structures.find(s=>s.id===kind);w.builds[key(at)]={...at,id:kind,kind,allianceId:a.id,by:me,start:now-1e6,end:0,hp:Math.round(x.hp*(kind==='fort'?.6:1))}
 }
 const o=spot(5,8);a.orders=[{...o,id:'o1',type:'attack',group:null,text:'先破西门',by:me,at:now,until:now+8e7,heeded:[me,mates[0].id],done:[mates[0].id]},{...home,id:'o2',type:'support',group:null,text:'',by:mates[0].id,at:now,until:now+8e7,to:[me,mates[1].id],heeded:[me,mates[1].id],done:[]}]
 // 邻近一盟，好看边界
 const foe=structuredClone(a);Object.assign(foe,{id:'foe',name:'临江阁',tag:'临江',badge:{form:0,color:0},level:3,cities:[],roles:{[mates[7].id]:'leader'},ledger:{},applications:[],orders:[],points:2980,score:{hold:2980},stewards:[],honors:[]})
 w.alliances.foe=foe;w.roster[mates[7].id].allianceId='foe';a.applications=[mates[6].id,mates[8].id]
 a.asked={[mates[6].id]:{at:now-36e5,note:'每晚在线，愿随盟出征，听从指挥。'},[mates[8].id]:{at:now-6e5,note:''}}
 {const p=db.get('player:'+mates[7].id);p.allianceId='foe';db.put('player:'+p.id,p)}
 own(foe,by.filter(c=>c.kind==='city'&&!w.cities[c.id].allianceId).slice(0,3).map(c=>c.id))
 const e=disc(home,16).map(point).find(x=>distance(x,home)>=13&&emptySite(w,x));w.builds[key(e)]={...e,id:'fh',kind:'hq',allianceId:'foe',by:mates[7].id,start:now,end:0,hp:9000}
 // 农田与流水
 const farmland=by.find(c=>c.type==='economy');let n=0
 if(A.farm.levels)for(const i of disc(farmland,5)){const x=point(i);if(n<3&&emptySite(w,x)&&distance(x,farmland)>2&&disc(x,1).every(j=>!w.builds[key(point(j))])){w.builds[key(x)]={...x,id:'farm'+n,kind:'farm',allianceId:a.id,by:mates[n].id,start:now-1e6,end:n===2?now+6e5:0,hp:1,city:farmland.id,level:n===2?0:n+1};n++}}
 w.cities[pick('strategy')].idle=true
 const L=(book,rows)=>db.put(`log:${a.id}:${book}`,{pages:0,rows:rows.map((x,i)=>({at:now-i*36e5,...x}))})
 const [p0,p1,p2]=mates,who=p=>({by:p.id,who:p.name}),to=p=>({to:p.id,whom:p.name})
 L('stock',[{kind:'crop',goods:{food:12000,wood:12000,stone:9000,iron:9000,coin:640}},{kind:'farmed',goods:{food:4200}},{kind:'donate',goods:{wood:2000},...who(p0)},{kind:'grant',goods:{food:-8000,wood:-5000},...who(p1),...to(p2)},{kind:'upkeep',goods:{food:-1000},id:m},{kind:'raise',goods:{coin:-3000},id:'hq',...who(p0)},{kind:'build',goods:{stone:-8000},id:m,...who(p1)}])
 L('grant',[{kind:'grant',goods:{food:8000,wood:5000},...who(p1),...to(p2)},{kind:'entrust',by:me,who:w.roster[me]?.name??'',...to(p1)}])
 L('upkeep',[{kind:'paid',id:m,goods:{food:-3000},ok:true,level:3},{kind:'unpaid',id:pick('strategy'),goods:{food:0},ok:false,level:1}])
 L('study',[{kind:'study',id:'force',goods:{iron:2000},...who(p0)},{kind:'study',id:'force',goods:{coin:300},...who(p2)}])
 const boss={by:me,who:w.roster[me]?.name??''}
 L('event',[{kind:'join',...who(p2)},{kind:'role',id:'champion',...boss,...to(p1)},{kind:'kick',...who(p0),to:'x',whom:'林舟'},{kind:'leave',by:'y',who:'孟川'},{kind:'succeed',...who(p0),to:'z',whom:'旧主',id:'deputy'},{kind:'capture',id:m},{kind:'lost',id:pick('tech'),foe:'临江阁'},{kind:'retake',id:pick('tech'),foe:'临江阁'},{kind:'built',id:m,part:'parade',level:2},{kind:'built',id:m,part:'level',level:3},{kind:'studied',id:'march',level:3},{kind:'declare',foe:'临江阁',...who(p0)},{kind:'warWon',foe:'临江阁'},{kind:'razed',id:'beacon',foe:'临江阁'},{kind:'idle',id:pick('strategy')},{kind:'level',level:4}])
 if(A.upkeep.hours)w.upkeepAt=now+A.upkeep.hours*36e5
 v12(w,a,me,mates,home,now,by)
 v13(w,a,mates,now)
 if(process.argv.includes('--member')){a.roles[me]='member';a.roles[mates[0].id]='leader';a.stewards=[]}
 db.put(k,w,now+1000);console.log('SEEDED')
}
// V1.2：公告、战争频道、分享卡片、贡献流水
function v12(w,a,me,mates,home,now,by){
 const [p0,p1,p2]=mates,N=(x,i)=>({id:'n'+i,read:[],scope:'all',pin:false,by:me,at:now-i*36e5,...x})
 const city=by.find(c=>c.kind==='city'),gate=by.find(c=>c.kind==='gate')
 w.notices={...w.notices,[a.id]:[
  N({kind:'notice',pin:true,text:'今晚二十点全盟集结攻打城池，请提前补满兵力、备好器械。迟到者跟随第二波出发。',read:[p0.id,p1.id]},0),
  N({kind:'war',by:'',text:`敌军正在攻击${city.name}`,pos:{q:city.q,r:city.r}},1),
  N({kind:'notice',scope:'staff',by:p0.id,text:'官员注意：本周科技优先捐「合刃齐攻」，仓库粮食留作城池维护。'},2),
  N({kind:'notice',pin:true,text:'新成员入盟后请先读同盟简介，并在同盟频道报到。',read:[me]},3),
  N({kind:'war',by:'',text:`${w.roster[p0.id].name}发起集结，目标${gate.name}`,pos:{q:gate.q,r:gate.r},read:[me]},4),
  N({kind:'notice',text:'本季目标：拿下两座三档城池，守住石门关。'},5)]}
 const M=(x,i)=>({id:'m'+i,channel:'alliance',playerId:p0.id,name:w.roster[p0.id].name,at:now-(9-i)*6e4,keep:9,alliance:a.name,role:'deputy',hero:null,...x})
 w.chat[a.id]=[M({text:'集合点在这座城',link:{kind:'city',id:city.id,name:city.name}},0),M({playerId:p1.id,name:w.roster[p1.id].name,role:'champion',text:'看看这位',link:{kind:'player',id:p2.id,name:w.roster[p2.id].name}},1),
  M({text:'这处工事已拆',link:{kind:'build',id:'gone',q:home.q,r:home.r,name:'军事要塞'}},2)]
 w.chat['war:'+a.id]=[{id:'s1',channel:'war',playerId:'',name:'',system:true,at:now-6e5,text:`敌军正在攻击${city.name}`,link:{kind:'pos',q:city.q,r:city.r}},
  {id:'s2',channel:'war',playerId:'',name:'',system:true,at:now-3e5,text:`${w.roster[p0.id].name}发起集结，目标${gate.name}`,link:{kind:'pos',q:gate.q,r:gate.r}},
  M({channel:'war',text:'集结已开，都来',link:{kind:'rally',id:'old',name:'沈砚发起的集结'}},3)]
 const F=[['buy',-60,'food'],['donate',10],['rally',20],['task',20],['capture',50],['buy',-25,'quick'],['donate',10],['boss',30],['hunt',20],['donate',10]]
 let bal=1250;db.put('purse:'+me,F.map(([kind,n,id],i)=>{const row={at:now-i*72e5,kind,n,balance:bal,...(id?{id}:{})};bal-=n;return row}))
}
// V1.3：互助、集结、天下大事与往届存档
function v13(w,a,mates,now){
 const job=(i,kind,target,min)=>({id:'help'+i,kind,target,count:1,cost:{},start:now-6e5*(i+1),end:now+6e4*min,helpers:[]})
 mates.slice(0,3).forEach((m,i)=>{
  const p=db.get('player:'+m.id);p.queues.push(job(i,...[['build','keep',90],['research','tech1',240],['build','embassy',35]][i]))
  db.put('player:'+m.id,p);w.roster[m.id].help=helpJobs(p)
 })
 const t=cfg.map.cities.find(c=>!a.cities.includes(c.id)&&c.kind!=='gate')
 w.rallies.show={id:'show',leader:mates[0].id,allianceId:a.id,target:{q:t.q,r:t.r},at:now-6e5,depart:now+36e5,end:now+54e5,marchIds:[],kind:'city'}
 w.chronicle=['「临江阁」夺取了流萤。','「山河会」攻占了玉衡。','「山河会」向「临江阁」宣战。','天下大势「资源采集」已开启。','赛季进入「开荒」。'].map((text,i)=>({at:now-i*96e5,text}))
 const row=(id,name,tag,badge,points,cities)=>({id,name,tag,badge,level:4,points,cities,area:cities*90})
 for(const n of [1,2])db.put(`league:${w.id}:${n}`,{n,start:now-(3-n)*2592e6-864e5,end:now-(2-n)*2592e6-864e5,rows:[row(a.id,a.name,a.tag,a.badge,9120,7),row('foe','临江阁','临江',{form:0,color:0},7400,5)],people:{[a.id]:mates.slice(0,5).map((m,i)=>({id:m.id,name:m.name,role:'member',season:900-i*130}))},deeds:{[a.id]:{capture:6,kill:48200}}})
 w.league.past=[1,2];w.league.n=3
}
function early(k){
 const w=db.get(k)
 if(!w||w.alliances.pre)return
 const now=Date.now(),p=newPlayer(w,now);p.name='听涛';p.buildings.keep=12;p.allianceId='pre'
 w.roster[p.id]={name:p.name,merit:0,allianceId:'pre',keep:12,seen:now};db.put('player:'+p.id,p)
 const al=newAlliance('pre','听涛会',now);w.alliances.pre=al
 Object.assign(al,{tag:'听涛',badge:{form:3,color:5},level:2,capacity:24,intro:'不争一时，只求长久。新人也欢迎，活跃即可。',roles:{[p.id]:'leader'},ledger:{[p.id]:{total:0,season:0,balance:0}},recruit:{mode:'direct',power:1000,keep:4}})
 db.put(k,w,now+1000)
}
setInterval(()=>{for(const k of db.keys('realm:'))try{early(k);seed(k)}catch(e){console.error(e)}},300)

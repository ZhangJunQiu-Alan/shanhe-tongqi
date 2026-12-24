import { writeFileSync } from 'node:fs'
import { point } from '../src/hex.ts'
import { heroes, tactics, bonds, equipment, achievements, stageHeroes, starters } from './content.ts'

const range = <T>(n:number,f:(i:number)=>T)=>Array.from({length:n},(_,i)=>f(i+1))
const words=(s:string)=>s.split(' ')
const ids=words('keep farm forest quarry mine store houses barracks drill hall academy forge clinic wall embassy')
const resources=words('food wood stone iron coin')
const titles=words('主城 农田 林场 石矿 铁矿 仓库 民居 兵营 校场 招贤馆 书院 铁匠铺 医馆 城墙 鸿胪寺')
const effect=(id:string,n:number)=>{
  const output:Record<string,number>={}
  const resource=resources[[1,2,3,4,6].indexOf(ids.indexOf(id))]
  if(resource) output[resource]=240+180*n
  else Object.assign(output,({
    keep:{landCap:4+3*n,unitCap:280+100*n},store:{capacity:6000+2400*n*n},
    barracks:{trainRate:5+n,reserveCap:4000+n*2000},drill:{teams:1+Math.floor(n/4),command:12+n},
    hall:{drawXp:5*n},academy:{researchBonus:3*n},forge:{forgeBonus:2*n},
    clinic:{healRate:4+n},wall:{defense:3*n},embassy:{members:15+2*n}
  } as Record<string,object>)[id])
  return output
}
const buildings=ids.map((id,i)=>({id,name:titles[i],unlock:[1,1,1,1,1,1,2,4,4,1,4,5,4,3,7][i],
  levels:range(20,n=>{
    const base=Math.round((i===0?114:52)*n**2.2)
    const seconds=n<=10?[12,52,196,552,1090,2300,3360,4860,6720,9360][n-1]:3600*(n-7)
    return {level:n,cost:{wood:base,stone:Math.ceil(base*.83),food:Math.ceil(base*.51),iron:Math.ceil(base*.32)},
      seconds:i===0?seconds:Math.ceil(seconds*(.13+i*.009)),effect:effect(id,n)}
  })}))
const troops=words('shield spear bow horse').map((id,i)=>({id,name:words('盾兵 枪兵 弓兵 骑兵')[i],counter:words('bow horse spear shield')[i],bonus:15,
  cost:{food:2,iron:i===0?2:1,wood:i===2?2:1}}))
const formations=words('wedge square wing line').map((id,i)=>({id,name:words('锋矢 方圆 鹤翼 雁行')[i],stat:words('force guard mind speed')[i],bonus:[14,16,17,19][i]}))
const techs=words('深沟引水 林班轮采 岩层勘验 炉火控温 廊市通商 夹仓防潮 分队合练 行军算筹 方盾并列 疾行换马 坡田蓄雨 水碓解木 索桥运石 双炉鼓风 盐道互市 分廪转运 短兵对练 星图定位 牛皮覆盾 驿道传骑 秋耕留种 林苗套植 滚木移山 淘砂选矿').map((name,i)=>({
  id:'tech'+(i+1),name,stat:[...resources,'capacity','force','mind','guard','speed'][i%10],bonus:6+i%3,level:1+Math.floor(i/2),
  seconds:45+i*75,cost:{coin:180+110*i,wood:215+130*i,iron:95+i*100}
}))
function enemy(level:number,i:number){
  return {heroIds:range(3,j=>heroes[(i*7+j*5)%36].id),formation:formations[i%4].id,level,troops:range(3,j=>24+level*17+j*2)}
}
const campaign=range(40,i=>{
  const chapter=Math.ceil(i/8),stage=(i-1)%8+1
  return {id:'stage'+i,chapter,stage,chapterName:words('渡口初烽 北麓疑兵 危城听雨 江心夜渡 雁塞长歌')[chapter-1],
    name:words('查探前哨 护送辎重 抢占高坡 清剿游骑 截断粮道 解救友军 夹击中军 拔除主寨')[stage-1],
    unlock:[2,4,5,6,8][chapter-1],enemy:{...enemy(Math.ceil(i*1.7),i),heroIds:stageHeroes(chapter,stage)},stamina:4,
    rewards:{xp:125+i*21,shards:2+i%3,ore:1+i%2,food:100+i*12,coin:50+i*7},first:{tokens:stage===8?5:1,manual:3,wood:170+i*35,stone:160+i*35}}
})
const questLines=[
 ['安家落户','收取城中物资|collect|1|city','改建主城至二级|keep|2|city','在招贤馆招募一次|draw|1|recruit','编成第一支队伍|team|1|team','修整农田|farm|2|city'],
 ['渡口试锋','扩建林场|forest|2|city','通过渡口第一关|stage|1|campaign','为武将提升等级|level|1|hero','扩建仓库|store|2|city','将主城升至三级|keep|3|city'],
 ['备粮修垒','扩建石矿|quarry|2|city','扩建铁矿|mine|2|city','通过渡口第三关|stage|3|campaign','修筑三级城墙|wall|3|city','将主城升至四级|keep|4|city'],
 ['整军出关','扩建兵营至二级|barracks|2|city','完成一次征兵|train|1|troop','在书院完成一项研究|research|1|tech','将主城升至五级|keep|5|city','扩建四级校场|drill|4|city','将主城升至六级|keep|6|city'],
 ['山河初见','迁入出生州|enter|1|map','派出斥候|scout|1|map','占领一块资源地|occupy|1|map','锻造一件装备|forgeCount|1|equip','将主城升至七级|keep|7|city'],
 ['歃盟守望','加入或创建同盟|join|1|alliance','为同盟捐献一次|donate|1|alliance','累计占领三块地|occupy|3|map','通过渡口第八关|stage|8|campaign','将主城升至八级|keep|8|city'],
 ['旌旗相望','在己方领地驻守|garrison|1|map','累计完成三项研究|research|3|tech','提升一次战法等级|skill|1|tactic','通过北麓第四关|stage|12|campaign','将主城升至九级|keep|9|city'],
 ['城下会师','参与一次集结|rally|1|alliance','累计捐献五次|donate|5|alliance','累计锻造三件装备|forgeCount|3|equip','通过北麓第八关|stage|16|campaign','将主城升至十级|keep|10|city'],
 ['百战砺兵','累计占领八块地|occupy|8|map','完成一次武将修为提升|cultivate|1|hero','累计完成六项研究|research|6|tech','通过危城第八关|stage|24|campaign','将主城升至十二级|keep|12|city'],
 ['万里同风','累计征兵十次|train|10|troop','累计招募三十次|draw|30|recruit','通过江心第八关|stage|32|campaign','将主城升至十五级|keep|15|city','通过雁塞第八关|stage|40|campaign']
]
const quests=questLines.flatMap(([chapterName,...tasks],c)=>tasks.map((task,i)=>{
  const [name,metric,target,goto]=task.split('|'),amount=400+(c+1)**2*135
  return {id:`q${c+1}-${i+1}`,chapter:c+1,chapterName,name,metric,target:Number(target),goto,
    rewards:{wood:amount,food:amount,iron:amount,stone:amount,coin:220+c*100,xp:200,tokens:1,manual:2,speedups:1}}
}))
const daily={
  tasks:words('收取物资 招募武将 完成征兵 升级建筑 挑战战役 提升武将 研究科技 锻造装备 捐献物资 占领土地').map((name,i)=>({
    id:'d'+(i+1),name,metric:words('collect draw train build fight level research forgeCount donate occupy')[i],target:1,points:20,rewards:{coin:180,elixir:2,manual:2}})),
  chests:range(5,i=>({id:'chest'+i,points:20*i,rewards:{tokens:i,elixir:3*i,speedups:2*i}})),
  sign:range(7,i=>({id:'day'+i,rewards:{tokens:i,shards:5*i,elixir:3*i}}))
}
const events=words('鼓角连营 匠心筑城 访贤山野').map((name,i)=>({id:'event'+(i+1),name,metric:words('fight build draw')[i],target:[4,3,2][i],days:3,rewards:{elixir:15,tokens:4,manual:10}}))
const gacha={rates:{良:75,优:22,绝:3},pity:{优:10,绝:60},dailyFree:1,single:1,ten:10}
const season={days:60,phases:[{day:1,name:'开荒'},{day:8,name:'争州'},{day:31,name:'逐鹿'},{day:56,name:'结算'}],
  starBase:2,cultivationBase:10,meritPerToken:100,tokensPerCity:3,allianceTechs:words('仓廪有余 连营互保 合刃齐攻').map((name,i)=>({id:words('harvest guard force')[i],name,bonus:4,maxLevel:10})),cityBonus:3}
const regions=words('霁原 苍陂 云岫 临川 星野 鹤浦 青崖 镜泽 南陵').map((name,i)=>({id:i+1,name}))
const cities=words('白榆 砚关 千帆 铜梁 风鸣 东沚 石渠 凌霄 晴滩 临渚 天衡 明阙 柳汀 惊涛 远岑 谷雨 长亭 月潭 落霞 海棠').map((name,i)=>{
  const [x,y]=[[9,11],[24,25],[45,13],[57,23],[78,12],[89,27],[12,42],[22,55],[37,39],[61,58],[50,50],[51,35],[75,43],[92,52],[11,76],[23,90],[39,81],[56,91],[77,75],[91,88]][i]
  const tier=i===10?3:i%2?2:1
  return {id:'c'+(i+1),name,...point(y*100+x),tier,enemy:enemy(tier*13,i),hp:1100*tier*tier}
})
const terrain=words('plain forest mountain river pass')
let seed=731563
const rand=()=> (seed=(Math.imul(seed,1664525)+1013904223)>>>0)/4294967296
const tiles=range(10000,i=>{
  const p=point(i-1),x=(i-1)%100,y=p.r,region=1+Math.floor(x*3/100)+3*Math.floor(y*3/100)
  const city=cities.find(c=>c.q===p.q&&c.r===y)
  const roll=rand(),river=Math.abs(x-48-12*Math.sin(y/9))<1.1
  const t=city||((x===33||x===66)&&y%13===4)?4:river?3:roll<.077?2:roll<.31?1:0
  const level=t===2||city?0:1+Math.floor(8*rand()**2)
  return {...p,region,terrain:terrain[t],level,resource:level?resources[Math.floor(rand()*4)]:null,cityId:city?.id??null}
})
const map={width:100,height:100,seed:731563,regions,terrain:words('平原 森林 山岭 河流 关隘').map((name,i)=>({id:terrain[i],name})),cities,tiles,
  guards:range(8,i=>({level:i,enemy:enemy(i*7-5,i),hourly:i*90})),secondsPerStep:15,protectionHours:48,rallySeconds:120}
export const catalog={buildings,heroes,tactics,bonds,formations,troops,equipment,techs,campaign,quests,daily,achievements,events,gacha,map,season,
  labels:{food:'粮食',wood:'木材',stone:'石料',iron:'铁矿',coin:'铜钱',tokens:'求贤令',shards:'通用将魂',manual:'兵书残页',xp:'阅历',elixir:'砺心丹',ore:'锻钢',speedups:'督造令',force:'武力',mind:'谋略',guard:'统率',speed:'速度',leader:'盟主',deputy:'副盟主',officer:'官员',member:'成员'},
  rules:{starters,militiaFloor:240,levelXp:65,starShards:30,cultivationElixir:3,learnManual:5,upgradeManual:3,upgradeCoin:75,allianceCost:500,donationLimit:10,allianceResearch:600,staminaCap:120,staminaSeconds:300,queues:2,speedupSeconds:60,healFood:1,levelCap:60,starCap:5,cultivationCap:100,donation:300,helpSeconds:60,helpLimit:10}}
if(import.meta.main) for(const [id,value] of Object.entries(catalog)){
  writeFileSync(new URL('../../shared/'+id+'.json',import.meta.url),JSON.stringify(value,null,id==='map'?0:2)+'\n')
}

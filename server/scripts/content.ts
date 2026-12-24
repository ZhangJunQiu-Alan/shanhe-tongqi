// 手工设计的武将、战法与羁绊。战法说明由数据生成，保证文字与实际效果一致。
export type Fx={type:'burn'|'stun'|'silence'|'shield'|'heal'|'morale'|'leech'|'force'|'mind'|'guard'|'speed',who:'target'|'self'|'allies'|'enemies'|'weakest',value:number,rounds:number}
const who={t:'target',s:'self',a:'allies',e:'enemies',w:'weakest'} as const
const fxOf=(s:string):Fx=>{
  const [type,w,value,rounds]=s.split(':')
  return {type:type as Fx['type'],who:who[w as keyof typeof who],value:Number(value??0),rounds:Number(rounds??0)}
}
const people={target:'目标',self:'自身',allies:'全体友军',enemies:'全体敌军',weakest:'兵力最少的友军'}
const stats:Record<string,string>={force:'武力',mind:'谋略',guard:'统率',speed:'速度'}
function say(f:Fx){
  const p=people[f.who]
  switch(f.type){
  case 'burn':return `${p}灼烧${f.rounds}回合，每回合强度${f.value}%`
  case 'stun':return `${p}无法行动${f.rounds}次`
  case 'silence':return `${p}${f.rounds}次行动内无法发动战法`
  case 'shield':return `${p}获得护盾，强度${f.value}%`
  case 'heal':return `${p}恢复兵力，强度${f.value}%`
  case 'morale':return `${p}战意${f.value>0?'+':''}${f.value}`
  case 'leech':return `将造成伤害的${f.value}%转为自身兵力`
  default:return `${p}${stats[f.type]}${f.value>0?'+':''}${f.value}%，持续${f.rounds}回合`
  }
}
function tactic(id:string,name:string,kind:'force'|'mind'|'heal',power:number,targets:number,fx:string[],exclusive:boolean){
  const list=fx.map(fxOf)
  const main=!power?'':kind==='heal'?`为兵力最少的${targets}支友军恢复兵力，强度${power}%`:`以${stats[kind]}打击${targets}支敌军，强度${power}%`
  return {id,name,kind,power,targets,fx:list,exclusive,growth:7,maxLevel:10,description:[main,...list.map(say)].filter(Boolean).join('；')+'。'}
}
// 名字|品质|兵种|武力|谋略|统率|速度|战法|类型|强度|目标数|附加效果
const roster=`曹操|绝|horse|84|98|88|82|令行千军|mind|110|2|force:a:15:2
刘备|绝|shield|78|88|96|80|携民渡水|heal|90|2|guard:a:15:2
孙权|优|bow|76|84|88|74|坐断江声|heal|0|0|shield:a:55 morale:a:10
关羽|绝|spear|99|78|90|80|单刀赴约|force|215|1|guard:t:-20:2
张飞|优|spear|94|55|84|88|当桥一喝|force|150|1|stun:t:0:1
赵云|绝|horse|93|76|88|91|长坂往还|force|98|3|shield:s:50
诸葛亮|绝|bow|52|108|86|94|石阵疑云|mind|112|2|silence:t:0:1
周瑜|绝|bow|72|101|84|90|东风纵火|mind|72|3|burn:t:22:2
黄忠|优|bow|96|62|76|84|落日强弓|force|200|1|force:s:12:3
曹仁|良|shield|78|66|94|58|铁壁据守|force|0|0|shield:s:130 guard:a:15:2
荀彧|良|shield|50|94|82|66|居中持重|heal|125|1|morale:w:20
马超|优|horse|97|48|76|97|西凉突骑|force|125|2|speed:t:-15:2
孙尚香|良|bow|84|64|66|82|弓腰飞矢|force|120|2|speed:s:15:2
吕布|绝|horse|108|42|88|102|辕门画戟|force|215|1|leech:s:20
郭嘉|优|horse|48|100|66|100|遗策定北|mind|150|1|morale:e:-12
徐晃|良|spear|88|64|84|60|长驱破围|force|195|1|guard:t:-15:2
张辽|优|horse|90|70|76|86|逍遥突阵|force|140|2|morale:t:-15
陆逊|优|spear|64|96|78|82|连营火计|mind|75|3|burn:t:35:2
典韦|优|shield|96|44|98|78|舍身护主|force|180|1|shield:w:100
姜维|优|spear|84|88|78|72|九伐不辍|mind|135|2|mind:t:-15:2
太史慈|良|bow|88|58|74|78|神亭酣战|force|190|1|leech:s:15
夏侯惇|良|shield|86|52|86|70|拔矢裹创|force|185|1|guard:s:20:2
贾诩|优|bow|46|102|76|96|洞烛机先|mind|115|1|stun:t:0:1
甘宁|良|horse|88|50|66|92|百铃夜袭|force|120|2|morale:s:20
织田信长|绝|bow|88|90|78|92|三段轮射|force|112|3|guard:t:-12:2
亚历山大|绝|horse|98|82|78|96|伙伴铁骑|force|155|2|morale:s:20
凯撒|绝|shield|82|92|94|80|临河一掷|mind|185|1|force:a:15:2 guard:a:15:2
拿破仑|绝|bow|84|97|74|93|集群炮火|mind|112|3|speed:t:-12:2
贞德|优|spear|76|82|88|74|白旗在前|heal|105|2|morale:a:10
汉尼拔|绝|horse|84|100|82|84|雪岭合围|mind|130|2|guard:t:-18:2
萨拉丁|优|horse|82|80|82|78|沙海仁心|force|122|2|heal:w:60
李舜臣|优|shield|70|90|94|66|龟船截浪|mind|112|2|shield:s:70
阿基米德|良|bow|40|98|78|76|聚镜焚帆|mind|125|1|burn:t:50:2
莱昂尼达|优|spear|92|52|102|70|狭关死守|force|110|1|shield:s:80 guard:a:10:2
特米斯托克利|良|spear|62|88|76|70|诱敌入湾|mind|108|2|speed:t:-15:2
贝利撒留|良|shield|78|76|86|58|以寡御众|force|120|1|shield:a:48`.split('\n').map(l=>l.split('|'))
const general=`暮鼓分营|force|140|1|
横槊望川|force|90|2|guard:t:-10:2
霜刃回锋|force|130|1|leech:s:20
背水鸣金|force|0|0|force:s:25:3 guard:s:-10:3
燕掠平畴|force|75|3|
挑灯问策|mind|140|1|
伏火藏锋|mind|80|1|burn:t:40:2
骤雪封关|mind|70|2|speed:t:-20:2
霜笛退潮|mind|90|1|morale:t:-25
断粮焚桥|mind|80|1|silence:t:0:1
飞书定计|mind|0|0|morale:a:12
竹哨传令|mind|0|0|speed:a:15:2
叠甲听潮|heal|0|0|shield:a:40
荒渡藏舟|heal|0|0|shield:s:80
帷中布雨|heal|60|2|
清泉濯甲|heal|100|1|`.split('\n').map(l=>l.split('|'))

export const heroes=roster.map((r,i)=>({id:'h'+(i+1),name:r[0],quality:r[1],command:2+['良','优','绝'].indexOf(r[1]),troop:r[2],
  force:+r[3],mind:+r[4],guard:+r[5],speed:+r[6],tacticId:'skill'+(i+1)}))
const effects=(s:string)=>s.split(' ').filter(Boolean)
export const tactics=[
  ...roster.map((r,i)=>tactic('skill'+(i+1),r[7],r[8] as 'force',+r[9],+r[10],effects(r[11]),true)),
  ...general.map((r,i)=>tactic('skill'+(roster.length+i+1),r[0],r[1] as 'force',+r[2],+r[3],effects(r[4]),false))]
const id=(names:string)=>names.split(' ').map(n=>{
  const h=heroes.find(h=>h.name===n)
  if(!h)throw new Error('未知武将 '+n)
  return h.id
})
export const bonds=`桃园旧誓|3|force|12|刘备 关羽 张飞
虎臣列阵|3|force|10|关羽 张飞 赵云 黄忠 马超
江东同舟|3|mind|10|孙权 周瑜 陆逊 孙尚香 甘宁 太史慈
魏武旧部|3|guard|10|曹操 曹仁 徐晃 张辽 典韦 夏侯惇
运筹帷幄|3|mind|10|诸葛亮 荀彧 郭嘉 贾诩 周瑜 陆逊
隆中遗志|3|mind|12|刘备 诸葛亮 姜维
越海争锋|3|speed|12|织田信长 李舜臣 特米斯托克利 甘宁
孤胆守关|3|guard|12|莱昂尼达 典韦 曹仁 贝利撒留
远征之主|3|force|12|亚历山大 凯撒 拿破仑 汉尼拔
巾帼旌旗|2|speed|10|孙尚香 贞德
铁骑如风|3|speed|10|赵云 马超 张辽 吕布 亚历山大 萨拉丁
焚天之计|3|mind|12|周瑜 陆逊 阿基米德`.split('\n').map((l,i)=>{
  const [name,need,stat,bonus,members]=l.split('|')
  return {id:'bond'+(i+1),name,need:+need,stat,bonus:+bonus,heroIds:id(members)}
})
export const starters=id('曹仁 太史慈 荀彧')
const pools=['甘宁 孙尚香 太史慈 特米斯托克利|周瑜','徐晃 曹仁 夏侯惇 张辽 典韦|曹操','李舜臣 阿基米德 贞德 贝利撒留|织田信长','黄忠 陆逊 姜维 马超|诸葛亮','莱昂尼达 萨拉丁 汉尼拔 凯撒 亚历山大|拿破仑'].map(s=>s.split('|').map(id))
/** 每章有自己的守将，末关由名将坐镇。 */
export function stageHeroes(chapter:number,stage:number){
  const [pool,boss]=pools[chapter-1]
  const pick=[0,1,2].map(j=>pool[(stage+j)%pool.length])
  return stage===8?[boss[0],...pick.slice(0,2)]:pick
}
export const equipment=[
  ['桐木短戟|force','竹骨羽扇|mind','青麻袍|guard','牛皮护腕|speed'],
  ['雁翎刀|force','铜匣弩机|mind','柳叶甲|guard','鹿皮鞶带|speed'],
  ['乌梢长枪|force','朱绳兵简|mind','山纹铠|guard','赤缨马具|speed'],
  ['断岳重刃|force','星野图卷|mind','玄鳞衣|guard','踏雪鞍|speed']
].flatMap((row,t)=>row.map((s,i)=>{
  const [name,stat]=s.split('|')
  return {id:`gear${t*4+i+1}`,name,slot:i<2?0:1,stat,bonus:[8,16,26,38][t],level:[1,5,10,15][t],cost:{ore:[3,8,18,36][t],coin:[120,480,1500,4200][t]}}
}))
export const achievements=`初营新筑|build|5
百堵皆兴|build|60
千门万户|build|180
初访贤士|draw|10
群英荟萃|draw|100
天下归心|draw|300
初试锋芒|stage|8
帷幄之间|stage|20
尽阅关山|stage|40
初辟田土|occupy|3
开疆之志|occupy|20
阡陌相连|occupy|60
炉火初燃|forgeCount|1
锻火不息|forgeCount|12
将星初升|star|1
群星在野|star|20
砺心如磨|cultivate|30
通晓百家|research|24
兵临城下|rally|1
同舟共济|donate|50`.split('\n').map((l,i)=>{
  const [name,metric,target]=l.split('|')
  return {id:'a'+(i+1),name,metric,target:+target,rewards:{tokens:2+i%3*2,shards:15+i%3*15}}
})

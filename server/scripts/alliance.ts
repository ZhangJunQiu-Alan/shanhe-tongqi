// 同盟配置总表。改数值只动这里，再跑 node scripts/catalog.ts。
// 两类数要分清：
//   待定（null 或空表）——规则尚未拍板，机制已接好但不生效，界面写「规则待定」；
//   试行——机制要跑起来必须有数，先放一组可用的，日后可调。
type Amounts=Record<string,number>
const range=<T>(n:number,f:(i:number)=>T)=>Array.from({length:n},(_,i)=>f(i+1))
const rows=(s:string)=>s.trim().split('\n').map(l=>l.split('|'))
const amounts=(s:string)=>Object.fromEntries(s.split(' ').filter(Boolean).map(x=>{const [k,n]=x.split(':');return [k,+n]})) as Amounts

// ---- 职位权限：谁能做什么，只在此处写 ----
// 职位（已定）：战神与副盟主同一份权限，精英成员同普通成员。staff 为可看管理公告
const member=['donate','rally','help','farm']
const officer=[...member,'mark','order','mission','route','raise','plan','spend','staff']
const deputy=[...officer,'invite','approve','kick','door','notice','profile','group','declare','upgrade','hq']
export const permissions:Record<string,string[]>={leader:[...deputy,'role','advise','entrust','grant'],deputy,champion:deputy,officer,elite:member,member}
// 品级：移出成员须品级严格更低
export const ranks:Record<string,number>={leader:0,deputy:1,champion:1,officer:2,elite:3,member:4}
// 名额（试行，待数值验收）：以同盟等级的成员上限 N 为基数，max = base + floor(max(0,N-from)/per)；per 为 0 即恒定，null 不限
const quota:Record<string,{base:number,per:number}|null>={leader:{base:1,per:0},deputy:{base:1,per:15},champion:{base:1,per:0},officer:{base:3,per:5},elite:null}

// ---- 等级（试行）----
const levels=range(10,n=>({level:n,members:[20,24,28,32,36,40,45,50,55,60][n-1],flags:4+2*n,
 exp:n<10?Math.round(1500*n**1.8/100)*100:0,cost:(n<10?{coin:3000*n}:{}) as Amounts}))

// ---- 科技（试行）：stat 即全员加成项，cost 与 seconds 乘以目标等级 ----
const branches=rows(`economy|资源发展
build|建设效率
attack|军事攻击
defend|军事防御
march|行军能力
rally|集结能力`).map(([id,name])=>({id,name}))
const techs=rows(`harvest|仓廪有余|economy|harvest|4|10|1||coin:600 food:3000
gather|分工采运|economy|gather|3|10|2|harvest:3|coin:600 wood:3000
capacity|连仓储备|economy|capacity|3|10|3|gather:3|coin:600 stone:3000
build|协力营造|build|build|2|10|2|harvest:2|coin:600 wood:3000 stone:3000
clinic|随营医官|build|clinic|3|10|3|build:3|coin:600 food:3000
force|合刃齐攻|attack|force|4|10|1||coin:600 iron:3000
siege|百工攻城|attack|siege|4|10|2|force:3|coin:600 iron:3000 wood:3000
guard|连营互保|defend|guard|4|10|1||coin:600 stone:3000
march|轻车熟路|march|march|4|10|1||coin:600 food:3000
rally|会师有期|rally|rally|3|10|3|march:3|coin:600 food:3000 iron:3000`).map(([id,name,branch,stat,bonus,maxLevel,level,needs,cost])=>
 ({id,name,branch,stat,bonus:+bonus,maxLevel:+maxLevel,level:+level,needs:Object.entries(amounts(needs)).map(([id,level])=>({id,level})),cost:amounts(cost),seconds:1800}))

// ---- 城池（试行）----
// stats 为全盟加成百分点，直接作用于成员主城；daily 为每日产出（乘档次），进同盟仓库；reach 为多控制的领土圈数
const cityTypes=rows(`military|军事城池|提升全盟攻击、防御与行军。|force:2 guard:2 march:1||0
economy|经济城池|产出粮、木、石、铁，存入同盟仓库。||food:12000 wood:12000 stone:9000 iron:9000|0
strategy|战略城池|控制更大范围的领土，并提升行军速度。|march:2||3
core|核心城池|四项战斗属性同时提升，是赛季争夺的中心。|force:2 mind:2 guard:2 speed:2||1
tech|科技城池|加快同盟科技与全员太史院的研究。|study:5||0`).map(([id,name,note,stats,daily,reach])=>({id,name,note,stats:amounts(stats),daily:amounts(daily),reach:+reach}))
// 设施：power 为每级对本城类型效果的增幅（%）。open 为假者只占位，构成与规则待定
const facilities=rows(`parade|演武场|military|10|1|提升本城的军事加成。
market|市集|economy|10|1|提升本城每日产出。
relay|驿站|strategy|10|1|提升本城的行军加成与领土范围。
palace|行宫|core|10|1|提升本城的核心加成。
library|书阁|tech|10|1|提升本城的研究加成。
wall|城墙||0|0|规则待定。
gate|城门||0|0|规则待定。
tower|箭塔||0|0|规则待定。
trap|陷阱||0|0|规则待定。`).map(([id,name,type,power,open,note])=>({id,name,type,power:+power,open:open==='1',maxLevel:5,note}))
const works:Amounts={wood:8000,stone:8000,food:5000,iron:5000}

// ---- 世界BOSS（需求第 5 节）----
// 时刻按北京时间、现实时间：每日 start 时开，持续 hours 小时；每轮 times 次、五只共用（已定）。
// at 为锚点，按地图宽、高的比例；刷新时取锚点附近最近的空地。level、hp、foe（推演所用敌军）与各档奖励为试行。
// 一次攻击以副本推演，连战至多 bouts 合（试行），伤害为敌军折损之和；stamina 为每次所耗体力（试行 0，不耗）。
// rank 为个人伤害名次奖励，top 为至第几名、null 为其余参与者；extra 为靠前者另得；clear 为击杀后的通关奖励，contribution 为通关所得同盟贡献（试行）。
// clearFor 通关奖励发给谁（试行 participants：攻击过该只、且攻击时在盟者）；rankOnExpire 正式规则：未击杀到期也发两榜名次奖励。
// 名次并列时先达到者在前（试行）；titles 为按榜别、方位和名次配置的称号与头像框（试行）；keepDays 为每轮记录留存天数。
// clearZero 为攻击而零伤害者是否仍有通关资格（试行 true：参战即算，名次仍只按伤害）
type Foe={heroIds:string[],arms:string[],formation:string,level:number,rank:number,troops:number[]}
type Tier={top:number|null,rewards:Amounts}
const corner=(spot:string,name:string,at:[number,number],heroIds:string[])=>({spot,name,at,level:45,hp:40000,
 foe:{heroIds,arms:['shield','horse','crossbow'],formation:'square',level:45,rank:6,troops:[3500,3500,3500]} as Foe,
 rank:[{top:1,rewards:amounts('tokens:3 writ1:2 elixir:30')},{top:3,rewards:amounts('tokens:2 writ1:1 elixir:20')},{top:10,rewards:amounts('tokens:1 speedups:6 elixir:12')},{top:null,rewards:amounts('speedups:3 elixir:6 xp:600')}] as Tier[],
 extra:[{top:3,rewards:amounts('manual:10 chest_iron:1')}] as Tier[],clear:amounts('speedups:4 xp:800 chest_food:1'),contribution:30})
const boss={start:20,hours:8,times:2,bouts:5,stamina:0,keepDays:30,clearFor:'participants' as 'participants'|null,clearZero:true as boolean,rankOnExpire:true,
 titles:[
  {scope:'all',spot:'center',rank:1,id:'title_boss_center',frameId:'frame_boss_center'},
  {scope:'all',spot:'corner',rank:1,id:'title_boss_corner',frameId:'frame_boss_corner'},
  {scope:'guild',spot:'center',rank:1,id:'title_boss_guild_center',frameId:'frame_boss_guild'},
  {scope:'guild',spot:'corner',rank:1,id:'title_boss_guild_corner',frameId:'frame_boss_guild'}
 ] as {scope:'all'|'guild',spot:string,rank:number,id?:string,frameId?:string}[],
 list:[{spot:'center',name:'麒麟',at:[.5,.5],level:60,hp:200000,
  foe:{heroIds:['h37','h14','h28'],arms:['shield','horse','crossbow'],formation:'square',level:55,rank:7,troops:[5000,5000,5000]} as Foe,
  rank:[{top:1,rewards:amounts('tokens:8 writ8:1 elixir:80')},{top:3,rewards:amounts('tokens:5 writ1:3 elixir:50')},{top:10,rewards:amounts('tokens:3 writ1:2 elixir:30')},{top:50,rewards:amounts('tokens:1 writ1:1 elixir:15')},{top:null,rewards:amounts('speedups:4 elixir:8 xp:800')}] as Tier[],
  extra:[{top:3,rewards:amounts('manual:20 steel:3')},{top:10,rewards:amounts('manual:8')}] as Tier[],clear:amounts('tokens:1 speedups:6 xp:1500 chest_coin:1'),contribution:60},
  corner('nw','白虎',[.17,.17],['h27','h4','h25']),corner('ne','朱雀',[.83,.17],['h2','h6','h8']),
  corner('sw','青龙',[.17,.83],['h32','h30','h28']),corner('se','玄武',[.83,.83],['h37','h12','h7'])]}
// ---- 同盟狩猎（需求第 6 节）----
// 每 hours 小时一批，自北京时间 0 点起（试行）；换批时旧的全清。各档按地图分区出现：birth 外围→普通，middle 中部→精英，heart 中心→首领。
// count 为每个分区的数量，waves 为逐波守军（level、rank、每将兵力），level 为显示的等级，均为试行。
// kinds 为兵种编成：camp 即其本营，被克的营（weak）与所防的营（strong）由兵种克制推出。
// rewards 为击杀后每位参与者所得，leader 为发起者另得；contribution 同理（试行）。onFail 为未击杀时每位参与者的参与奖励（待定，null 不发）
const hunt={hours:3,onFail:null as Amounts|null,
 kinds:rows(`barracks|步阵|shield spear shield|h10 h22 h36
stable|骑阵|horse horsebow horse|h24 h59 h68
range|弓阵|bow crossbow bow|h13 h21 h61`).map(([camp,name,arms,heroIds])=>({camp,name,arms:arms.split(' '),heroIds:heroIds.split(' ')})),
 tiers:[{id:'normal',name:'叛军',region:'birth',count:6,level:30,waves:[{level:30,rank:3,troops:1300},{level:32,rank:3,troops:1300}],
   rewards:amounts('speedups:2 xp:400 chest_food:1'),leader:amounts('speedups:2 elixir:4'),contribution:{base:10,leader:10}},
  {id:'elite',name:'精英叛军',region:'middle',count:4,level:46,waves:[{level:45,rank:6,troops:2200},{level:46,rank:6,troops:2200},{level:48,rank:6,troops:2200}],
   rewards:amounts('speedups:4 elixir:8 chest_iron:1'),leader:amounts('writ1:1 manual:4'),contribution:{base:20,leader:20}},
  {id:'chief',name:'叛军首领',region:'heart',count:3,level:60,waves:[{level:58,rank:8,troops:3000},{level:59,rank:8,troops:3000},{level:60,rank:8,troops:3000},{level:60,rank:9,troops:3000}],
   rewards:amounts('writ1:1 elixir:15 manual:6 chest_coin:1'),leader:amounts('tokens:1 writ1:1'),contribution:{base:40,leader:40}}]}

const tasks=(s:string)=>rows(s).map(([id,name,metric,target])=>({id,name,metric,target:+target,rewards:null as Amounts|null}))

export const alliance={
 permissions,ranks,quota,quotaFrom:20,levels,branches,techs,
 tag:{min:1,max:4},intro:120,notice:120,
 // 公告：至多保留 noticeKeep 条，置顶者不挤掉，置顶至多 pinMax 条、满则拒绝（试行）；战争通知另计 warKeep 条（已定）。全盟邮件每盟每日 mailDaily 封（试行），标题与正文字数
 warRepeat:10,noticeKeep:40,pinMax:5,warKeep:40,mailDaily:5,mailTitle:16,mailText:300,
 // 盟主连续不在线满期（时长见 logistics.succession）后由最先上线的副盟主继任；former 为原盟主改任之职（试行）
 // 盟主注销：副盟主先接，无副盟主者按 erase 次序，同职取功勋高者
 succession:{former:'deputy',erase:['champion','officer','elite','member']},
 badge:{forms:6,colors:['8f2f25','b06a2c','8c7a32','4e7350','35697a','3e4f86','6f4a80','4b443d']},
 // note 为申请留言字数（已定）
 join:{applyHours:null as number|null,cooldownHours:null as number|null,note:40},
 // 捐献：每次 amount，得 points 贡献。每日次数：入库沿用 rules.donationLimit，城建另计
 donate:{coin:{amount:300,points:10},food:{amount:2000,points:10},wood:{amount:2000,points:10},stone:{amount:2000,points:10},iron:{amount:2000,points:10}} as Record<string,{amount:number,points:number}>,
 cityDonations:10,
 // 同盟贡献：唯一的同盟货币，无每日上限。捐献所得见 donate 与城建的 points；帮助盟友不得贡献（需求 7.1，已定）。
 // 各项数额试行：rally 集结交战后每人，capture 参与交战或攻打城防的占领者每人，mission 任务，raze 拆敌工事，relieve 解围，war 盟战结束时本场实际交战者每人（胜/负/平，平局试行同负），aidPer 当日净送出每此数资源得 1、日界结算。
 // 每得一点贡献，同盟经验加 exp。clearOn 离盟时清零：主动退出已定，被移出与解散试行
 contribution:{rally:20,capture:50,mission:20,raze:20,relieve:20,war:{win:100,lose:40,draw:40},aidPer:1000,exp:1,clearOn:{leave:true,kick:true,disband:true}},
 cityTypes,facilities,statCap:30,
 city:{maxLevel:10,grow:20,cost:works,seconds:3600,facilityCost:Object.fromEntries(Object.entries(works).map(([k,n])=>[k,n/2])) as Amounts,facilitySeconds:1800},
 // 占领条件。members 沿用 war.cityMembers；border 为真则须与本盟领土相接
 capture:{border:{city:false,gate:false},assault:{city:'rally',gate:'instant'} as Record<string,'rally'|'instant'>},
 // 占领保护期：用户 2026-12-26 定为三小时
 protect:{cityHours:3 as number|null,gateHours:3 as number|null},
 garrison:{capacity:null as number|null,foodPerThousandDay:null as number|null},
 // 城池维护（待定）：只收粮。每次收取 = food[城池等级-1]（每日粮）× types[类型] × hours/24，由同盟仓库扣。
 // 三项有一项为 null 即不收。resume：cycle 下个周期付清即恢复，manual 另许官员当场补缴；null 按 cycle
 upkeep:{hours:null as number|null,food:null as number[]|null,types:Object.fromEntries(cityTypes.map(t=>[t.id,null])) as Record<string,number|null>,resume:null as 'cycle'|'manual'|null},
 // 同盟农田（待定）：limit 每城上限；range 距城格数；levels 逐级造价、工期与每日粮；from 由谁出料。
 // 四项有一项为 null 即不开放。raid 为可被敌方拆除时的耐久，null 则不可攻击
 farm:{limit:null as number|null,range:null as number|null,levels:null as {cost:Amounts,seconds:number,daily:number}[]|null,from:null as 'member'|'store'|null,raid:null as number|null},
 // 同盟任务。personal 计个人（沿用角色的日、周计数），shared 计全盟所成（deed）：daily、weekly 为本日、本周，season 为本季。
 // 目标数为试行，rewards 为 null 即奖励待定，只计进度、不可领取。build 含城池工程、农田与工事完工；study 为科技捐献
 tasks:{personal:{daily:tasks(`donate|捐献同盟物资|donate|3
build|捐献城池建设|townDonate|1
help|帮助盟友|help|3`),weekly:tasks(`donate|累计捐献同盟物资|donate|15
build|累计捐献城池建设|townDonate|5
rally|参与集结|rally|5
garrison|驻守盟友或同盟城池|garrison|3`)},
  shared:{daily:tasks(`donate|全盟捐献|donate|30
study|全盟科技捐献|study|10
rally|全盟参与集结|rally|5
hunt|同盟狩猎|hunt|3
boss|挑战世界BOSS|boss|10`),weekly:tasks(`donate|全盟累计捐献|donate|200
build|完成同盟建设|build|3
town|全盟城池建设捐献|townDonate|50
rally|全盟累计参与集结|rally|30
hunt|同盟狩猎|hunt|20
boss|挑战世界BOSS|boss|60`),season:tasks(`capture|占领据点|capture|10
defend|成功防守据点|defend|10
kill|击败敌盟士兵|kill|100000
build|完成同盟建设|build|10
help|成员互助|help|500`)}},
 // 集结：现行规则（至少 2 队、至多 rallyCap 队、不满员也出发）；troops 为总兵力上限
 rally:{min:2,needFull:false,troops:null as number|null},
 aid:{dailyLimit:null as number|null},
 boss,hunt,
 // 领土：各类据点控制的圈数。旗帜须与已有领土相接
 territory:{connect:true,reach:{hq:7,flag:4,fort:3} as Amounts,city:[0,4,5,6,7,8],gate:3},
 // 附属据点对应的地图物件；open 为假者种类与功能待定
 outposts:rows(`gate|关隘|1
beacon|瞭望塔|1
depot|资源据点|1
fort|军事要塞|1
bridge|战略桥梁|0
special|特殊建筑|0`).map(([id,name,open])=>({id,name,open:open==='1'})),
 diplomacy:false,
 // 同盟赛季即大区赛季（已定，需求 1.1）：同起同止，catalog 的 season.days 取此数
 season:{days:30,
  // weight 为各项计入总分的权重
  scores:rows(`first|首次占领|首次占领城池或关隘
hold|持续占领|占领越久，累计越多
defend|防守积分|击退来犯的敌盟
war|战争表现|击败敌军、攻占据点与盟战获胜
territory|领土积分|控制更多领土
build|建设积分|建设和升级城池设施
mission|任务积分|完成作战任务`).map(([id,name,note])=>({id,name,note,weight:1})),
  // first 乘以档次的平方，每盟每据点每季只记一次；持续占领按 war.pointsHour；victory 为盟战得胜。这三项为现行数
  // 其余待定：kill 每击败一千敌军，siege 攻破敌城，gate 占领关隘，raze 拆毁敌方工事，rally 每支完成攻击的集结队伍，defend 每次守住据点
  points:{first:20,victory:120,kill:null as number|null,siege:null as number|null,gate:null as number|null,raze:null as number|null,rally:null as number|null,defend:null as number|null,
   territoryHour:null as number|null,cityLevel:null as number|null,facility:null as number|null,mission:null as number|null},
  // 防刷（待定）：minLoss 为一次交战双方玩家兵力损失的门槛，未定时至少须有损失；
  // flipHours 内据点已在两盟间易手过一次，再易手不给首次占领积分
  fair:{minLoss:null as number|null,flipHours:null as number|null},
  // 名次与占城奖励沿用 season.places、season.tokensPerCity；称号、头像框及全服个人贡献首名奖励为试行
  personal:[{rank:1,id:'title_season_top3',frameId:'frame_season_top3',rewards:{}}] as {rank:number,id?:string,frameId?:string,rewards:Amounts}[],titles:[
   {rank:1,id:'title_season_champion',frameId:'frame_season_champion'},
   {rank:3,id:'title_season_top3',frameId:'frame_season_top3'}
  ] as {rank:number,id?:string,frameId?:string}[]},
 // 同盟商店：只收同盟贡献，不限购、无库存、无职位门槛（已定）。每周一北京时间 0 点整店换新（试行），按周号与区服取样，同周恒定。
 // show 为每类每周上架件数，null 为全上（试行）。价格试行：旧同盟军需之半；资源与加速为新增，约为捐献所换贡献的两倍半以上，免得捐了再买回来。
 // 装备养成材料不入此店（需求 8.1）。外观、赛季眼下无现成内容，池为空，界面写「暂无商品」
 shop:{refresh:{weekday:1,hour:0},
  categories:rows(`goods|资源
haste|加速
hero|武将
item|道具
rare|稀有
look|外观
season|赛季`).map(([id,name])=>({id,name})),
  pool:rows(`food|goods|food:5000|60
wood|goods|wood:5000|60
stone|goods|stone:5000|60
iron|goods|iron:5000|60
coin|goods|coin:1000|60
quick|haste|speedups:6|25
hour|haste|writ1:1|45
eight|haste|writ8:1|240
shards|hero|shards:10|60
manual|hero|manual:10|40
elixir|hero|elixir:10|30
truce8|item|truce8:1|150
wild|item|move_wild:1|100
ally|item|move_ally:1|175
march|item|haste:1|30
recall|item|recall:1|45
yield|item|yield:1|40
mortar|item|mortar:1|35
veil|item|veil:1|45
tokens|rare|tokens:1|75
truce24|rare|truce24:1|375
any|rare|move_any:1|400
book163|rare|tactic:skill163|500
book164|rare|tactic:skill164|900
book206|rare|tactic:skill206|900
book207|rare|tactic:skill207|900`).map(([id,cat,gives,price])=>{
   const [k,v]=gives.split(':')
   return {id,cat,price:+price,...(k==='tactic'||k==='skin'||k==='title'?{[k]:v}:{gives:amounts(gives)})} as {id:string,cat:string,price:number,gives?:Amounts,tactic?:string,skin?:string,title?:string}
  }),
  show:{goods:null,haste:null,hero:null,item:null,rare:4,look:null,season:null} as Record<string,number|null>},
 // 外显条目。画件位于 client/art/cosmetics，均为试行内容。
 cosmetics:{
  titles:[
   {id:'title_boss_center',name:'麒麟首功',desc:'本轮中心世界BOSS全服伤害榜第一。',category:'BOSS',days:30,art:'title_boss_center'},
   {id:'title_boss_corner',name:'四方先登',desc:'本轮四角世界BOSS全服伤害榜第一。',category:'BOSS',days:30,art:'title_boss_corner'},
   {id:'title_boss_guild_center',name:'同盟破阵',desc:'本轮中心世界BOSS同盟伤害榜第一。',category:'BOSS',days:30,art:'title_boss_guild_center'},
   {id:'title_boss_guild_corner',name:'同盟先锋',desc:'本轮四角世界BOSS同盟伤害榜第一。',category:'BOSS',days:30,art:'title_boss_guild_corner'},
   {id:'title_season_champion',name:'赛季魁首',desc:'同盟赛季积分榜第一。',category:'赛季',days:0,art:'title_season_champion'},
   {id:'title_season_top3',name:'逐鹿名列',desc:'同盟赛季积分榜第2至3名或全服个人贡献第1名。',category:'赛季',days:0,art:'title_season_top3'}
  ],
  frames:[
   {id:'frame_boss_center',name:'麒麟鎏金',desc:'中心世界BOSS全服伤害榜第一。',category:'BOSS',days:30,art:'frame_boss_center'},
   {id:'frame_boss_corner',name:'四方赤羽',desc:'四角世界BOSS全服伤害榜第一。',category:'BOSS',days:30,art:'frame_boss_corner'},
   {id:'frame_boss_guild',name:'同盟青铜',desc:'同盟世界BOSS榜首头像框。',category:'BOSS',days:30,art:'frame_boss_guild'},
   {id:'frame_season_champion',name:'王旗',desc:'同盟赛季积分榜第一头像框。',category:'赛季',days:0,art:'frame_season_champion'},
   {id:'frame_season_top3',name:'旌旗',desc:'同盟赛季积分榜第2至3名或全服个人贡献第1名。',category:'赛季',days:0,art:'frame_season_top3'}
  ]
}
}
// 城池类型：四、五档为核心；余者看本城特产
const kind:Record<string,string>={force:'military',guard:'military',mind:'military',speed:'military',train:'military',siege:'military',clinic:'tech',build:'tech',capacity:'tech',march:'strategy',gather:'strategy'}
export const typeOf=(tier:number,stat:string)=>tier>3?'core':kind[stat]??'economy'

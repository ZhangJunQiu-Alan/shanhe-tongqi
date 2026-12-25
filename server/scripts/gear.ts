// 装备：四个部位、散件与八组套装，另有词条。图标次序与 art/paint_more.py 的图表一致。
import {pair,t} from './lang.ts'
export const slots=[['兵器','Weapon'],['甲胄','Armour'],['坐骑','Mount'],['信物','Token']].map(([a,b])=>t(a,b))
type Mods=Record<string,number>
const LV=[1,5,10,15],BONUS=[8,16,26,38],G=['凡','良','优','绝']
const cost=(k:number,set=false)=>({ore:[3,8,18,36][k]+(set?20:0),coin:[120,480,1500,4200][k]*(set?2:1),...(set?{steel:k===3?12:6}:{})})
const item=(n:number,s:string,stat:string,slot:number,k:number,set='')=>({id:'gear'+n,name:pair(s),slot,stat,bonus:Math.round(BONUS[k]*(set?1.2:1)),level:LV[k],grade:G[k],set,cost:cost(k,!!set)})
const base=`桐木短戟=Paulownia Halberd|force|0
竹骨羽扇=Bamboo Fan|mind|0
青麻袍=Hemp Robe|guard|1
牛皮护腕=Oxhide Bracers|speed|1
雁翎刀=Goose-Feather Sabre|force|0
铜匣弩机=Bronze Crossbow|mind|0
柳叶甲=Willow-Leaf Mail|guard|1
鹿皮鞶带=Deerskin Belt|speed|1
乌梢长枪=Blacktail Spear|force|0
朱绳兵简=Red-Cord Treatise|mind|0
山纹铠=Mountain-Scale Armour|guard|1
赤缨马具=Red-Tassel Harness|speed|1
断岳重刃=Cliffsplitter|force|0
星野图卷=Star Chart|mind|0
玄鳞衣=Black Scale Coat|guard|1
踏雪鞍=Snowtread Saddle|speed|1`
const more=`河曲青骢=River-Bend Grey|speed|2
山地驮马=Hill Pony|guard|2
黄骠=Yellow Racer|speed|2
披甲辕马=Barded Draught Horse|guard|2
塞北铁骊=Northern Black|speed|2
沙漠单峰驼=Desert Camel|guard|2
照夜白=Night-Shining White|speed|2
重甲战象=Armoured Elephant|guard|2
木刻兵符=Wooden Tally|force|3
龟甲卜辞=Oracle Shell|mind|3
铁铸军牌=Iron Army Tag|force|3
铜漏壶=Bronze Water Clock|mind|3
错金腰牌=Gold-Inlaid Badge|force|3
浑仪小样=Small Armillary|mind|3
断戟令=Broken Halberd Baton|force|3
玉琮=Jade Cong|mind|3`
export const sets=([
  ['tiger','虎牢=Tiger Gate',{force:8},{normal:22},'兽面铠为吕布守关时所制，江湖上仿品极多。=Made for the defence of Hulao Pass. Copies are everywhere.'],
  ['longzhong','隆中=Longzhong',{mind:8},{skill:14},'草庐中的旧物，灯油还剩半盏。=Things from a thatched hut. The lamp is still half full.'],
  ['redcliff','赤壁=Red Cliffs',{burn:20},{burn:25,skill:8},'江底捞起，仍带焦痕。=Raised from the riverbed, still scorched.'],
  ['trapbreaker','陷阵=Trap-Breaker',{guard:8},{reduce:12},'七百人用过，每一处皮带都换过新的。=Seven hundred men used them. Every strap has been replaced.'],
  ['snowridge','雪岭=Snow Ridge',{speed:8},{first:20,normal:8},'翻过雪山的人，回来时少了一半。=Half the men who crossed that ridge never came back.'],
  ['eagle','鹰旗=Eagle Standard',{shield:15},{reduce:7,guard:7},'丢了鹰旗的军团，番号从此不再使用。=A legion that lost its eagle lost its number for ever.'],
  ['steppe','朔漠=Steppe',{normal:10},{leech:10,speed:6},'弓弦用马筋绞成，雨天须揣在怀里。=The bowstring is horse sinew. In rain you carry it against your chest.'],
  ['satchel','青囊=Blue Satchel',{heal:12},{heal:15,morale:12},'医卷残破，末页写着“先救近的”。=The scroll is torn. The last page reads: treat the nearest first.'],
] as [string,string,Mods,Mods,string][]).map(([id,name,two,four,note])=>({id,name:pair(name),two,four,note:pair(note)}))
const pieces=`虎牢长戟=Hulao Halberd|虎牢兽面铠=Hulao Beast Plate|虎牢赤骥=Hulao Red Stallion|虎牢金环=Hulao Gold Ring
隆中羽扇=Longzhong Feather Fan|隆中鹤氅=Longzhong Crane Cloak|隆中木牛=Longzhong Wooden Ox|隆中七星灯=Longzhong Seven-Star Lamp
赤壁火弩=Red Cliffs Fire Crossbow|赤壁舟师甲=Red Cliffs Boatman's Mail|赤壁艨艟=Red Cliffs Warship|赤壁风乌=Red Cliffs Wind Vane
陷阵大橹=Trap-Breaker Tower Shield|陷阵重铠=Trap-Breaker Heavy Plate|陷阵甲骑=Trap-Breaker Barded Horse|陷阵战鼓=Trap-Breaker War Drum
雪岭弯刀=Snow Ridge Falcata|雪岭狼裘=Snow Ridge Wolf Mantle|雪岭战象=Snow Ridge Elephant|雪岭铜号=Snow Ridge Horn
鹰旗短剑=Eagle Gladius|鹰旗胸甲=Eagle Cuirass|鹰旗辎车=Eagle Supply Wagon|鹰旗军徽=Eagle Finial
朔漠角弓=Steppe Horn Bow|朔漠皮甲=Steppe Hide Coat|朔漠铁蹄=Steppe Ironhoof|朔漠苏鲁锭=Steppe Spirit Banner
青囊铜针=Satchel Bronze Needles|青囊葛衣=Satchel Hemp Robe|青囊药驴=Satchel Herb Donkey|青囊医卷=Satchel Medical Scroll`.split('\n').map(l=>l.split('|'))
const setStat=[['force','guard','speed','force'],['mind','guard','guard','mind'],['mind','guard','speed','mind'],['force','guard','guard','force'],['force','speed','guard','speed'],['force','guard','guard','mind'],['force','speed','speed','force'],['mind','guard','speed','mind']]
const line=(l:string,n:number,k:number)=>{const [s,stat,slot]=l.split('|');return item(n,s,stat,+slot,k)}
export const equipment=[
  ...base.split('\n').map((l,i)=>line(l,i+1,Math.floor(i/4))),
  ...more.split('\n').map((l,i)=>line(l,i+17,i<8?Math.floor(i/2):Math.floor((i-8)/2))),
  ...pieces.flatMap((row,s)=>row.map((name,i)=>item(33+s*4+i,name,setStat[s][i],i,s%2?3:2,sets[s].id)))
]
// 词条：锻造时按品阶随机赋予，可洗练；数值区间为最高品阶时
export const affixes=([
  ['force','武力=Might',4,12],['mind','谋略=Wit',4,12],['guard','统率=Command',4,12],['speed','速度=Speed',4,12],
  ['normal','普攻伤害=Normal attack',3,9],['skill','战法伤害=Tactic damage',3,8],['reduce','受伤减免=Damage reduction',2,6],['burn','持续伤害=Damage over time',5,14],
  ['heal','治疗与护盾=Healing and shields',4,12],['morale','初始战意=Opening Morale',4,12],['leech','攻击回复=Attack recovery',2,6],['siege','攻城值=Siege power',5,15]
] as [string,string,number,number][]).map(([id,name,min,max])=>({id,name:pair(name),min,max,flat:['force','mind','guard','speed','morale'].includes(id)}))
export const gearRules={maxLevel:15,perLevel:8,affixSlots:{凡:1,良:2,优:3,绝:4} as Record<string,number>,scale:{凡:.4,良:.6,优:.8,绝:1} as Record<string,number>,enhance:{ore:3,coin:160},reforge:{whet:2,coin:400},salvage:{ore:.4,steel:.5}}

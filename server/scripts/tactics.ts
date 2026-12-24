// 战法：说明文字由数据生成，保证所见与实际效果一致。
import {en,t} from './lang.ts'
export type FxType='burn'|'poison'|'bleed'|'stun'|'silence'|'disarm'|'taunt'|'dodge'|'reduce'|'vulner'|'amp'|'regen'|'thorns'|'combo'|'immune'|'shield'|'heal'|'morale'|'steal'|'leech'|'cleanse'|'dispel'|'force'|'mind'|'guard'|'speed'
export type Fx={type:FxType,who:'target'|'self'|'allies'|'enemies'|'weakest',value:number,rounds:number}
export type Cond={type:'low'|'high'|'burn'|'bleed'|'poison'|'slow'|'stun',bonus:number}
const who={t:'target',s:'self',a:'allies',e:'enemies',w:'weakest'} as const
const people={target:['目标','the target'],self:['自身','self'],allies:['全体友军','all allies'],enemies:['全体敌军','all enemies'],weakest:['兵力最少的友军','the weakest ally']}
const stats={force:['武力','Might'],mind:['谋略','Wit'],guard:['统率','Command'],speed:['速度','Speed']} as Record<string,string[]>
const conds={low:['兵力不足四成的','below 40% troops'],high:['兵力高于八成的','above 80% troops'],burn:['灼烧中的','that is burning'],bleed:['流血中的','that is bleeding'],poison:['中毒的','that is poisoned'],slow:['被减速的','that is slowed'],stun:['无法行动的','that is stunned']}
const turns=(n:number)=>[`${n}回合`,`${n} round${n>1?'s':''}`]
// 每种效果一句中文、一句英文
function say(f:Fx):[string,string]{
  const [p,q]=people[f.who],v=f.value,[r,s]=turns(f.rounds),up=v>0
  switch(f.type){
  case 'burn':return [`${p}灼烧${r}，每回合强度${v}%`,`burn ${q} for ${s} (${v}% each)`]
  case 'poison':return [`${p}中毒${r}，每回合强度${v}%，所受治疗减半`,`poison ${q} for ${s} (${v}% each, healing halved)`]
  case 'bleed':return [`${p}流血${r}，每回合强度${v}%，无视统率`,`bleed ${q} for ${s} (${v}% each, ignores Command)`]
  case 'stun':return [`${p}无法行动${f.rounds}次`,`stun ${q} for ${f.rounds} action${f.rounds>1?'s':''}`]
  case 'silence':return [`${p}${f.rounds}次行动内无法发动战法`,`silence ${q} for ${f.rounds} action${f.rounds>1?'s':''}`]
  case 'disarm':return [`${p}${f.rounds}次行动内无法普攻`,`disarm ${q} for ${f.rounds} action${f.rounds>1?'s':''}`]
  case 'taunt':return [`${p}嘲讽敌军${r}，令其优先攻击自己`,`taunt enemies for ${s}`]
  case 'dodge':return [`${p}有${v}%机会避开攻击，持续${r}`,`give ${q} ${v}% evasion for ${s}`]
  case 'reduce':return [`${p}受到伤害-${v}%，持续${r}`,`${q} take${f.who==='self'||f.who==='weakest'?'s':''} ${v}% less damage for ${s}`]
  case 'vulner':return [`${p}受到伤害+${v}%，持续${r}`,`${q} take${f.who==='target'||f.who==='self'?'s':''} ${v}% more damage for ${s}`]
  case 'amp':return [`${p}造成伤害${up?'+':''}${v}%，持续${r}`,`${q} deal${f.who==='allies'||f.who==='enemies'?'':'s'} ${up?'+':''}${v}% damage for ${s}`]
  case 'regen':return [`${p}每回合恢复兵力，强度${v}%，持续${r}`,`${q} recover${f.who==='allies'?'':'s'} troops each round (${v}%) for ${s}`]
  case 'thorns':return [`${p}反弹${v}%所受伤害，持续${r}`,`${q} reflect${f.who==='allies'?'':'s'} ${v}% of damage for ${s}`]
  case 'combo':return [`${p}普攻可连击两次，持续${r}`,`${q} attack${f.who==='allies'?'':'s'} twice for ${s}`]
  case 'immune':return [`${p}不受控制，持续${r}`,`${q} cannot be controlled for ${s}`]
  case 'shield':return [`${p}获得护盾，强度${v}%`,`shield ${q} (${v}%)`]
  case 'heal':return [`${p}恢复兵力，强度${v}%`,`heal ${q} (${v}%)`]
  case 'morale':return [`${p}战意${up?'+':''}${v}`,`${q} ${up?'gain':'lose'}${f.who==='allies'||f.who==='enemies'?'':'s'} ${Math.abs(v)} Morale`]
  case 'steal':return [`夺取${p}${v}点战意`,`steal ${v} Morale from ${q}`]
  case 'leech':return [`将造成伤害的${v}%转为自身兵力`,`recover ${v}% of the damage dealt`]
  case 'cleanse':return [`清除${p}的不利状态`,`cleanse ${q}`]
  case 'dispel':return [`驱散${p}的增益与护盾`,`strip buffs and shields from ${q}`]
  default:return [`${p}${stats[f.type][0]}${up?'+':''}${v}%，持续${r}`,`${q} ${up?'+':''}${v}% ${stats[f.type][1]} for ${s}`]
  }
}
const parse=(s:string):Fx=>{const [type,w,value,rounds]=s.split(':');return {type:type as FxType,who:who[w as 't'],value:+(value??0),rounds:+(rounds??0)}}
// 发动时机：战意满、开阵、普攻数次后、受击数次后、每逢数回合、兵力首次过半折损、击溃敌队
export type Mode='active'|'open'|'follow'|'riposte'|'tide'|'brink'|'slay'
const cap=(s:string)=>s[0].toUpperCase()+s.slice(1)
export function tactic(id:string,name:string,english:string,kind:'force'|'mind'|'heal',power:number,targets:number,list:string,more:{exclusive:boolean,mode?:string,grade?:string,source?:string}){
  t(name,english)
  const tokens=list.split(' ').filter(Boolean),c=tokens.find(x=>x.startsWith('if:'))?.split(':')
  const cond:Cond|null=c?{type:c[1] as Cond['type'],bonus:+c[2]}:null
  const fx=tokens.filter(x=>!x.startsWith('if:')).map(parse)
  const [mode,every]=(more.mode||'active').split(':') as [Mode,string]
  const s=stats[kind]
  const parts:[string,string][]=[]
  if(power)parts.push(kind==='heal'?[`为兵力最少的${targets}支友军恢复兵力，强度${power}%`,`heal the ${targets>1?targets+' weakest allies':'weakest ally'} (${power}%)`]:
    [`以${s[0]}打击${targets}支敌军，强度${power}%`,`strike ${targets} ${targets>1?'enemies':'enemy'} with ${s[1]} (${power}%)`])
  if(cond)parts.push([`对${conds[cond.type][0]}目标伤害+${cond.bonus}%`,`+${cond.bonus}% damage to a target ${conds[cond.type][1]}`])
  parts.push(...fx.map(say))
  const lead=({active:['',''],open:['开战时发动：','At the start of battle: '],follow:[`每普攻${every}次后追击：`,`After every ${every} normal attacks: `],riposte:[`每受击${every}次后反制：`,`After being hit ${every} times: `],
    tide:[`每逢${every}回合：`,`Every ${every} rounds: `],brink:['兵力首次不足半数时：','The first time troops fall below half: '],slay:['我军每击溃一支敌军：','Whenever your side routs an enemy: ']} as Record<string,string[]>)[mode]
  const zh=lead[0]+parts.map(p=>p[0]).join('；')+'。'
  const text=lead[1]?lead[1]+parts.map(p=>p[1]).join('; ')+'.':cap(parts.map(p=>p[1]).join('; '))+'.'
  if(en[zh]===undefined)t(zh,text)
  return {id,name,kind,power,targets,fx,cond,mode,every:+(every??0),exclusive:more.exclusive,grade:more.grade??'绝',source:more.source??'',growth:7,maxLevel:10,description:zh}
}
// 可传授的战法。末两列：发动方式、来源。来源 start 开局即得；s战役关卡；l名战；t百战台层数；shop 同盟军需；arena 演武场
export const general=`暮鼓分营|Dusk Drums|force|140|1||良||start
横槊望川|Lance Across the Plain|force|90|2|guard:t:-10:2|良||start
霜刃回锋|Frostblade Return|force|130|1|leech:s:20|良||start
背水鸣金|Backs to the River|force|0|0|force:s:25:3 guard:s:-10:3|良||start
燕掠平畴|Swallows Over Wheat|force|75|3||良||start
挑灯问策|Counsel by Lamplight|mind|140|1||良||start
伏火藏锋|Hidden Embers|mind|80|1|burn:t:40:2|良||start
骤雪封关|Snow Shuts the Pass|mind|70|2|speed:t:-20:2|良||start
霜笛退潮|Flute of the Ebb|mind|90|1|morale:t:-25|良||start
断粮焚桥|Burn the Bridges|mind|80|1|silence:t:0:1|良||start
飞书定计|Letter by Night|mind|0|0|morale:a:12|良||start
竹哨传令|Bamboo Whistle|mind|0|0|speed:a:15:2|良||start
叠甲听潮|Shields to the Tide|heal|0|0|shield:a:40|良||start
荒渡藏舟|Boat in the Reeds|heal|0|0|shield:s:80|良||start
帷中布雨|Rain Behind the Curtain|heal|60|2||良||start
清泉濯甲|Clear Spring|heal|100|1||良||start
乘隙|Seize the Gap|force|70|1||良|follow:2|s2
还刀|Answering Blade|force|65|1||良|riposte:3|s5
先声|Opening Cry|force|0|0|morale:a:10|良|open|s8
扎营设鹿角|Stakes and Ditches|heal|0|0|reduce:a:10:2|良|open|s11
裂甲|Rend Armour|force|120|1|guard:t:-24:2|优||s13
血勒|Bloodletting|force|85|1|bleed:t:34:2|优||s16
毒泉|Fouled Wells|mind|60|2|poison:t:22:2|优||s19
缴刃|Strip Their Arms|force|95|1|disarm:t:0:1|优||s22
以身为饵|Myself as Bait|force|0|0|taunt:s:0:2 reduce:s:18:2|优||s24
迷踪|False Tracks|mind|0|0|dodge:s:35:3|优||s27
添薪|Feed the Flames|mind|105|2|if:burn:45|优||s30
落井下石|Stones Down the Well|force|150|1|if:low:50|优||s32
解围檄|Writ of Relief|heal|45|2|cleanse:a:0|优||s35
破幕|Tear the Curtain|mind|100|1|dispel:t:0|优||s38
同仇|Shared Anger|force|0|0|amp:a:14:2|优||s40
回春散|Spring Powder|heal|0|0|regen:a:24:3|优||s44
连环马|Chained Horse|force|66|2|speed:t:-12:2 if:slow:30|优||s48
夺气|Break Their Nerve|mind|85|1|steal:t:30|优||s52
荆棘阵|Hedge of Thorns|heal|0|0|thorns:a:14:2|优||s56
追亡逐北|Run Them Down|force|95|1|if:low:40|优|follow:2|s60
以逸待劳|Rested Against Weary|heal|0|0|shield:a:34 morale:s:10|优|open|s64
怒涛|Breaking Wave|force|88|3|if:bleed:35|绝||s72
焚营|Camps Afire|mind|68|3|burn:t:24:2|绝||s80
天下为棋|The World a Board|mind|125|2|vulner:t:12:2|绝||s88
旌旗蔽空|Banners Hide the Sky|force|0|0|amp:a:12:3 speed:a:10:3|绝|open|s96
借东风|Borrow the Wind|mind|0|0|morale:a:18|绝|open|l3
拒水断桥|Hold the Broken Bridge|force|80|1|taunt:s:0:1 guard:s:20:2|绝|riposte:3|l1
火船|Fireships|mind|95|2|burn:t:30:2 if:slow:25|绝||l6
空城|Empty City|mind|0|0|dodge:a:18:2 morale:e:-8|绝|open|l8
木牛流马|Wooden Oxen|heal|0|0|regen:a:20:3 cleanse:w:0|绝||l9
盾墙|Shield Wall|heal|0|0|reduce:a:20:2|绝||l11
斜线阵|Refused Flank|force|175|1|if:high:35|绝||l12
双重包围|Double Envelopment|mind|96|3|guard:t:-14:2|绝||l13
环形壁垒|Ring Within Ring|heal|0|0|shield:a:62|绝||l15
三段击|Three-Rank Fire|force|64|2||绝|follow:2|l16
啄木鸟|Woodpecker|mind|110|2|if:stun:60 speed:t:-12:2|绝||l17
倒戈|Turned Coats|mind|80|1|disarm:t:0:1 vulner:t:18:2|绝||l18
潮汐|Turn of the Tide|mind|82|3|if:slow:35|绝||l19
举旗|Raise the Standard|heal|70|2|morale:a:8|绝||l20
沙尘|Dust and Thirst|mind|58|3|poison:t:18:2|绝||l21
沉桩|Iron Stakes|force|82|2|bleed:t:26:2|绝||l22
拦腰|Break the Line|mind|135|2|dispel:t:0|绝||l23
雾中高地|Heights in the Mist|force|140|2|amp:s:15:2|绝||l24
百炼|Hundredfold Tempered|force|0|0|force:s:22:3 combo:s:0:2|绝||t30
不动|Unmoved|heal|0|0|immune:a:0:2 reduce:a:8:2|绝||t60
万夫|Match for Ten Thousand|force|235|1||绝||t100
合纵|Vertical Alliance|heal|50|3|amp:a:8:2|优||shop
连横|Horizontal Alliance|mind|75|2|silence:t:0:1|绝||shop
胜负手|Winning Move|mind|175|1|if:low:40|绝||arena
先登|First Over the Wall|force|0|0|force:s:20:3 speed:s:15:3|良|open|s4
结营|Pitched Camp|heal|0|0|shield:a:12|良|open|s7
望气|Reading the Sky|mind|0|0|mind:a:12:3|优|open|s10
衔枚|Gags Between Teeth|force|0|0|speed:a:18:2 dodge:a:8:2|优|open|s14
斩旗|Cut Down the Flag|force|60|1|morale:t:-20|优|open|s18
死志|Resolved to Die|force|0|0|amp:s:26:4 guard:s:-12:4|优|open|s21
伏路|Men in the Grass|mind|40|2|speed:e:-10:2|优|open|s26
铁壁|Iron Ramparts|heal|0|0|reduce:s:22:4 taunt:s:0:2|绝|open|l2
檄文|Call to Arms|mind|0|0|amp:a:8:4 morale:a:6|绝|open|l4
金城汤池|Metal Walls, Boiling Moat|heal|0|0|guard:a:16:4|绝|open|t25
补射|Second Volley|force|42|2||良|follow:2|s29
截喉|To the Throat|force|58|1|silence:t:0:1|优|follow:3|s34
啮足|Hamstring|force|50|1|speed:t:-18:2 bleed:t:12:2|优|follow:2|s37
借势|Ride the Momentum|force|48|1|morale:s:16|优|follow:2|s42
夜火|Fires After Dark|mind|34|2|burn:t:14:2|优|follow:2|s46
离间|Seeds of Doubt|mind|46|1|steal:t:10|优|follow:2|s50
饮马|Water the Horses|force|62|1|leech:s:35|绝|follow:2|l5
穿云|Through the Clouds|force|92|1|if:high:35|绝|follow:3|t40
以牙还牙|Tooth for Tooth|force|58|1|bleed:t:18:2|良|riposte:3|s54
避锋|Give Ground|heal|0|0|dodge:s:30:2|优|riposte:3|s58
裹创|Bind the Wound|heal|62|1||优|riposte:3|s62
激将|Goad|mind|0|0|morale:s:14 force:s:10:2|优|riposte:2|s68
逆鳞|Reversed Scale|force|84|1|vulner:t:10:2|绝|riposte:3|l7
回火|Backfire|mind|54|2|burn:t:20:2|绝|riposte:3|l10
玄甲|Black Armour|heal|0|0|shield:s:58|绝|riposte:3|t15
金蝉|Shed the Shell|mind|0|0|cleanse:s:0 dodge:s:32:2|绝|riposte:3|t50
击鼓|Beat the Drums|force|0|0|morale:a:9|良|tide:2|s76
轮戍|Changing the Watch|heal|30|1||良|tide:2|s84
潮头|Crest of the Tide|force|62|2||优|tide:3|s92
天时|The Hour of Heaven|mind|56|3||绝|tide:3|l14
星火|Sparks on the Plain|mind|0|0|burn:e:20:2|绝|tide:2|t20
更漏|Water Clock|mind|0|0|cleanse:a:0 morale:a:5|绝|tide:3|t70
困兽|Cornered Beast|force|0|0|amp:s:38:3 combo:s:0:1|优|brink|t5
断后|Rearguard|heal|0|0|shield:a:52 taunt:s:0:1|优|brink|t10
破釜|Smash the Cauldrons|force|150|1|morale:s:30|绝|brink|t45
还魂|Called Back|heal|185|1|immune:s:0:1|绝|brink|t75
玉碎|Jade Broken|mind|95|3||绝|brink|t85
乘胜|Press the Victory|force|165|2||优|slay|t80
枭首|Heads on Poles|force|110|3|morale:e:-30|绝|slay|t90
论功|Honours Read Aloud|force|0|0|morale:a:40 amp:a:45:4|绝|slay|t95
收兵|Gather the Fallen|heal|170|3||绝|slay|shop
长驱|Drive Deep|force|0|0|amp:s:75:4 speed:s:40:3 combo:s:0:2|绝|slay|shop`

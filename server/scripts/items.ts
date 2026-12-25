// 道具：全部于玩耍中得来。kind 为类别；batch 可一次用多份；其余为各自的数值（hours 为小时，percent 为百分数）
import {pair} from './lang.ts'
type Item={id:string,name:string,desc:string,kind:string,icon:string,batch?:boolean,hours?:number,percent?:number,value?:number,resource?:string}
const more:Record<string,Partial<Item>>={
  truce8:{hours:8},truce24:{hours:24},truce72:{hours:72},
  vigor:{batch:true,value:40},stamina:{batch:true,value:40},
  yield:{batch:true,hours:8,percent:25},drill:{batch:true,hours:8,percent:40},veil:{batch:true,hours:12},
  mortar:{batch:true,percent:30},
  chest_food:{batch:true,resource:'food',value:900},chest_wood:{batch:true,resource:'wood',value:900},chest_stone:{batch:true,resource:'stone',value:900},chest_iron:{batch:true,resource:'iron',value:900},chest_coin:{batch:true,resource:'coin',value:500}
}
export const items:Item[]=`truce8|truce|shield|免战牌·八时=Truce Banner (8h)|高悬免战，八小时内主城、领地与城寨不受侵犯。主动进犯或侦察他人，牌即落下。=Hang it high. For 8 hours no one may attack your Keep, land or strongholds. It falls the moment you attack or scout another lord.
truce24|truce|shield|免战牌·一日=Truce Banner (1 day)|高悬免战，一日之内主城、领地与城寨不受侵犯。主动进犯或侦察他人，牌即落下。=Hang it high. For a full day no one may attack your Keep, land or strongholds. It falls the moment you attack or scout another lord.
truce72|truce|shield|免战牌·三日=Truce Banner (3 days)|高悬免战，三日之内主城、领地与城寨不受侵犯。主动进犯或侦察他人，牌即落下。=Hang it high. For three days no one may attack your Keep, land or strongholds. It falls the moment you attack or scout another lord.
move_wild|move|plan|迁城令·寻野=Relocation Order: Wilds|由向导带路，在本州随处寻一块平野落城。=A guide leads the way to open ground somewhere in your province.
move_ally|move|pact|迁城令·依盟=Relocation Order: Allies|投奔盟友，在其城外近处落城。=Move in beside an ally and raise your walls near theirs.
move_any|move|key|迁城令·定址=Relocation Order: Chosen Ground|亲自择址。在舆图上点一块平野空地，举城迁往。=Choose the ground yourself. Tap an empty plain on the map and move the whole city there.
haste|march|horse|急行令=Forced March Order|队伍倍道兼行，在途余程减半。每段行程至多三次。=The team doubles its pace and halves the road left. Up to three times on each leg.
recall|march|war|鸣金令=Recall Gong|鸣金收兵，一队即刻回营。集结中的队伍不听此令。=Sound the gong and one team is back in camp at once. Teams in a rally cannot hear it.
vigor|supply|elixir|壮行酒=Marching Wine|全队三将各复体力 40；只敬一将，则复 80。=Restores 40 Vigour to each hero in a team, or 80 to a single hero.
stamina|supply|food|干粮袋=Ration Bag|行动体力 +40，可用于战役与清剿。=Stamina +40, for campaigns and clearing camps.
yield|buff|chart|劝农榜=Harvest Notice|八小时内，五种物资产出 +25%。=All five goods are produced 25% faster for 8 hours.
drill|buff|spear|募兵檄=Muster Call|八小时内，新开的征兵快四成。=New training orders go 40% faster for 8 hours.
veil|buff|hourglass|遮烟幕=Smoke Screen|十二小时内，外人的斥候看不出你的虚实。=For 12 hours, outside scouts learn nothing about you.
mortar|wall|stone|夯土灰浆=Rammed-Earth Mortar|即刻修复主城城防三成。=Repairs 30% of your Keep's walls at once.
rename|misc|book|更名帖=Name Slip|改换名号一次。初次定名无须此帖。=Change your name once. Your first choice of name does not need one.
chest_food|misc|food|粮箱=Grain Crate|开箱得粮食，主城越高所得越多。=Holds Grain. The higher your Keep, the more it holds.
chest_wood|misc|wood|木料箱=Timber Crate|开箱得木材，主城越高所得越多。=Holds Timber. The higher your Keep, the more it holds.
chest_stone|misc|stone|石料箱=Stone Crate|开箱得石料，主城越高所得越多。=Holds Stone. The higher your Keep, the more it holds.
chest_iron|misc|iron|铁料箱=Iron Crate|开箱得铁矿，主城越高所得越多。=Holds Iron. The higher your Keep, the more it holds.
chest_coin|misc|coin|铜钱箱=Coin Crate|开箱得铜钱，主城越高所得越多。=Holds Coin. The higher your Keep, the more it holds.`.split('\n').map(l=>{
  const [id,kind,icon,name,desc]=l.split('|')
  return {id,name:pair(name),desc:pair(desc),kind,icon,...more[id]}
})
// 免战：连续至多几时、止息后歇几时、进犯与失城后几时不得再挂。迁城：可落几级以下之地、距边几格、依盟几格之内。
export const truce={cap:96,rest:4,feud:2,fall:4}
export const relocate={level:3,edge:2,near:8}
export const hurry=3,buffCap=72
export const parting={truce8:1,move_wild:1,haste:2,chest_food:2}

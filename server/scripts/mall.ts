type Period='day'|'week'|'season'|'lifetime'
type Pack={id:string,name:string,period:Period,price:number,limit:number,gives:Record<string,number>}
const pack=(id:string,name:string,period:Period,price:number,limit:number,gives:Record<string,number>):Pack=>({id,name,period,price,limit,gives})
export const skins=[{id:'',name:'寻常'},{id:'beta',name:'花涧飞瀑',from:'内测限定'}]
export const mall={
 daily:500,couponsPerYuan:10,
 tiers:[6,30,68,128,328,648].map(yuan=>({id:String(yuan),yuan,coupon:yuan*10,enabled:false})),
 packs:[
  pack('day_tokens','每日招募礼包','day',60,1,{tokens:2,shards:4}),
  pack('day_crates','每日物资礼包','day',120,1,{chest_food:4,chest_wood:4,chest_stone:4,chest_iron:3}),
  pack('day_training','每日养成礼包','day',180,1,{shards:28,elixir:24,manual:14}),
  pack('day_forge','每日锻造礼包','day',300,1,{ore:28,steel:20,whet:15}),
  pack('week_tokens','每周招募礼包','week',480,2,{tokens:20,shards:35}),
  pack('week_crates','每周物资礼包','week',680,2,{chest_food:24,chest_wood:24,chest_stone:24,chest_iron:24,chest_coin:18}),
  pack('week_training','每周养成礼包','week',880,2,{shards:220,elixir:125,manual:80}),
  pack('week_forge','每周锻造礼包','week',980,2,{ore:104,steel:92,whet:65}),
  pack('season_crates','赛季物资礼包','season',1280,1,{chest_food:50,chest_wood:50,chest_stone:50,chest_iron:50,chest_coin:40}),
  pack('season_tokens','赛季招募礼包','season',1680,1,{tokens:85,shards:200}),
  pack('season_training','赛季养成礼包','season',2280,1,{shards:660,elixir:425,manual:235}),
  pack('season_forge','赛季锻造礼包','season',3280,1,{ore:440,steel:370,whet:295})
 ]
}

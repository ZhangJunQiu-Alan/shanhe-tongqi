const crates=(n:number)=>({chest_food:n,chest_wood:n,chest_stone:n,chest_iron:n,chest_coin:n})
export const logistics={
 scout:{levels:[1,5,9,13,17],wallGap:4,error:[.30,.10],shareDays:7},
 mail:{limit:200,page:25},
 // 盟主继任：连续不在线满 hours 个现实小时，不随区服倍率（已定）
 succession:{hours:72},
 supply:{welcome:{tokens:60,...crates(20),speedups:20,writ1:20,writ8:10,shards:60,xp:20000,truce8:1,move_wild:1,haste:2},
  daily:{tokens:20,...crates(8),writ1:8,writ8:3,xp:5000}}
}

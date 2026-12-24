# 通信协议 v1
WebSocket，JSON。端口 8787，路径 /ws。时间均为服务器毫秒时间戳。
请求 `{id,type,data}`；响应 `{id,ok:true,data}` 或 `{id,ok:false,error:{code,message}}`（message 为中文）；推送 `{push,data}`。
静态配置：`GET /config` 返回 shared/*.json 合并结果，客户端不得硬编码数值。`GET /health`。

| type | data | 返回 |
|---|---|---|
| auth.guest | deviceId, secret? | token, secret, player |
| auth.resume | token | player |
| player.rename | name | player |
| state.get | - | player 全量 |
| city.upgrade / city.speedup / city.cancel | building / queueId / queueId | player |
| city.collect | - | player |
| troop.train | troop, count | player |
| troop.heal | - | player |
| hero.levelup / hero.starup / hero.cultivate | heroId | player |
| hero.equip | heroId, slot, itemId | player |
| tactic.learn / tactic.upgrade | heroId, slot, tacticId / tacticId | player |
| equip.forge | recipeId | player |
| recruit.draw | count(1/10), free? | results[], player |
| team.save | teamId, heroIds[3], formation, troops[3] | player |
| campaign.fight / campaign.sweep | stageId, teamId / stageId | report?, rewards, player |
| tech.research | techId | player |
| quest.claim / daily.claim / daily.chest / sign.claim / achv.claim / event.claim | 对应 id | rewards, player |
| map.enter | - | 出生点, player |
| map.view | q, r, radius(<=14) | tiles[], cities[], marches[] |
| march.start | teamId, q, r, action(occupy/garrison/sweep/siege/scout) | march |
| march.recall | marchId | march |
| map.abandon | q, r | player |
| alliance.create/search/apply/approve/reject/leave/kick/setRole/donate/tech/help/info/mark | … | alliance |
| rally.create / rally.join | q, r, teamId / rallyId, teamId | rally |
| chat.send / chat.history | channel(world/alliance), text | message(s) |
| mail.list / mail.read / mail.claim / report.list / report.get | … | … |
| rank.list | kind | rows |
| season.info | - | season |
| dev.grant / dev.skipChapter | 仅 DEV=1 | player |

推送：player.update、march.update、map.update、chat.message、mail.new、report.new、alliance.update、season.update。
战报：`{seed, sides[2], rounds:[{actions:[{actor,type,tacticId?,targets:[{id,damage,heal,shield,troopsLeft,morale,fx[]}],moraleAfter}]}], result, losses}`。
type 取 normal / tactic / burn / stunned；单位 id 为 `边-位`（如 0-1）；shield 为正是获得护盾，为负是护盾吸收；fx 为施加的状态，减益带 `-` 后缀。
武将、战法、羁绊、装备、成就在 server/scripts/content.ts 手工维护，改后运行 `node scripts/catalog.ts` 重新生成 shared/。
坐标：轴向六边形 (q,r)，地图存储为 odd-r 偏移，换算写在 shared/hex 说明中。
player 对象结构由服务器定义，写入 docs/PLAYER_SCHEMA.md，并附一份真实样例 docs/player.sample.json。

# 通信协议 v1
WebSocket，JSON。端口 8787，路径 /ws。时间均为服务器毫秒时间戳。
请求 `{id,type,data}`；响应 `{id,ok:true,data}` 或 `{id,ok:false,error:{code,message}}`（message 为中文，客户端按 lang.json 翻译）；推送 `{push,data}`。
静态配置：`GET /config` 返回 shared/*.json 合并结果，客户端不得硬编码数值。`GET /health`。

| type | data | 返回 |
|---|---|---|
| auth.guest | deviceId, secret? | token, secret, player |
| auth.resume | token | player |
| auth.redeem | code, deviceId | token, secret, player；旧设备随即失效 |
| account.code | - | code, seconds；一次性迁移码 |
| account.erase | name（须与当前名号一致） | erased |
| player.rename | name | player |
| state.get | - | player 全量 |
| city.upgrade / city.speedup / city.cancel | building / queueId / queueId | player |
| city.collect | - | player |
| troop.train | troop, count | player |
| troop.heal | - | player |
| hero.levelup / hero.starup / hero.cultivate | heroId | player |
| hero.equip | heroId, slot, itemId | player |
| tactic.learn / tactic.upgrade | heroId, slot, tacticId / tacticId | player |
| equip.forge / equip.enhance / equip.reforge / equip.lock | recipeId / itemId | player |
| equip.salvage | itemIds[] | player |
| hero.talent / hero.retalent | heroId, talentId / heroId | player |
| legend.fight / tower.fight | legendId, teamId / teamId | report, rewards, stars?, tactic?, player |
| arena.info / arena.fight / arena.claim | - / rank, rivalId, teamId / - | … |
| week.claim / pass.claim / shop.buy | id / - / wareId | rewards, player |
| recruit.draw | count(1/10), free? | results[]（heroId, quality, duplicate, stars, shards）, player |
| team.save | teamId, heroIds[3], formation, troops[3] | player |
| campaign.fight / campaign.sweep | stageId, teamId / stageId | report?, rewards, player |
| tech.research | techId | player |
| quest.claim / daily.claim / daily.chest / sign.claim / achv.claim / event.claim | 对应 id | rewards, player |
| map.enter | - | 出生点, player |
| map.view | q, r, radius(<=14) | tiles[]（含 owner、home、ownerName、truce 安民截止时刻）, cities[], marches[] |
| march.plan | q, r, from? | seconds（无路则 null）, hunger |
| march.start | teamId, q, r, action(occupy/contest/garrison/sweep/siege/scout/raid/raze), from?（要塞） | march |
| march.recall | marchId | march |
| map.abandon | q, r | player |
| alliance.create/search/apply/approve/reject/leave/kick/setRole/donate/tech/help/info/mark | … | alliance |
| rally.create / rally.join | q, r, teamId, engine(none/ram/ladder/catapult), from? / rallyId, teamId, from? | rally |
| war.info / war.notice / war.declare | - / text / allianceId | … |
| group.save / group.remove | groupId?, name, leader, members[] / groupId | … |
| order.issue / order.heed / order.cancel | type, q, r, group, text / orderId | … |
| pact.offer / pact.accept / pact.refuse / pact.break | allianceId / pactId | … |
| build.raise / build.repair / build.remove | kind(fort/depot/beacon/barricade/works), q, r / q, r | … |
| chronicle.list | - | rows |
| chat.send / chat.history | channel(world/alliance), text | message(s) |
| mail.list / mail.read / mail.claim / report.list / report.get | … | … |
| rank.list | kind | rows |
| season.info | - | season |
| dev.grant / dev.skipChapter | 仅 DEV=1 | player |

| chat.report | channel, messageId, reason(辱骂/广告/诈骗/色情/其他) | player；主城 5 级起，每日 10 次；5 人举报同一句自动禁言一小时 |
| player.block / player.unblock | playerId | player |

聊天命中词表以＊代替，名称、盟名、标记命中则拒绝。march.update、map.update 只发给当事人和 map.view 视野内的玩家；回应已带 player 时不再推送 player.update。管理员工具：`node scripts/gm.ts`。

推送：player.update、march.update、map.update、chat.message、mail.new、report.new、alliance.update、season.update、beacon（敌军近烽燧）、order、chronicle、camps（全图据点重布）。map.update 可带 build、camp，null 表示移除。
战报：`{seed, sides[2], rounds:[{actions:[{actor,type,tacticId?,targets:[{id,damage,heal,shield,troopsLeft,morale,fx[]}],moraleAfter}]}], result, losses}`。
type 取 normal / tactic / open / follow / riposte / combo / burn / poison / bleed / regen / stunned / disarmed，战法类带 tacticId；chain 为合势层数；单位 id 为 `边-位`（如 0-1）；shield 为正是获得护盾，为负是护盾吸收；fx 为施加的状态，减益带 `-` 后缀。
武将、战法、羁绊、装备、成就在 server/scripts/content.ts 手工维护，改后运行 `node scripts/catalog.ts` 重新生成 shared/。
坐标：轴向六边形 (q,r)，地图存储为 odd-r 偏移，换算写在 shared/hex 说明中。

# 通信协议 v1
WebSocket，JSON。端口 8787，路径 /ws。时间均为服务器毫秒时间戳。
请求 `{id,type,data}`；响应 `{id,ok:true,data}` 或 `{id,ok:false,error:{code,message}}`（message 为中文，客户端按 lang.json 翻译）；推送 `{push,data}`。
静态配置：`GET /config` 返回 shared/*.json 合并结果，客户端不得硬编码数值。`GET /health` 返回 `{ok,now,timeScale,dev}`，仅 `dev:true` 时显示试玩工具。

| type | data | 返回 |
|---|---|---|
| auth.register / auth.login | username, password | token, username, realmId, dev |
| auth.guest | deviceId, secret? | token, secret, username（空串）, realmId, dev；只供旧设备存档登录后绑定，新设备仅开发服可用 |
| auth.resume | token | username, realmId, dev；已有角色时另带 player、season |
| account.bind | username, password | token, username, realmId, dev；旧设备存档绑定并撤销原设备凭据 |
| account.password | current, password | token, username, realmId, dev；验证当前密码并撤销旧令牌 |
| account.logout | - | loggedOut；撤销当前令牌 |
| account.erase | name（须与当前角色名一致） | erased；删除账号和所有区的角色 |
| realm.list | - | realms[]{id, number, count, cap, status(open/busy/full), season, day, role:null 或 {name,keep}}, selected（默认选中的区 ID）；只列到第一个未满的区为止，另加已有角色的区 |
| realm.enter | realmId, name? | player, season；该区尚无角色且未给 name 时返回 needsName:true，未创建角色 |
| net.ping | - | now；不改变游戏进度 |
| player.rename | name | player（已定名角色耗更名帖一张，旧档默认名首次修改免费） |
| item.use | itemId, count?, q?, r?, marchId?, heroId?, teamId?, name? | player，另视道具带 march / home / wall / rewards |
| item.plan | itemId（限迁城令）, q?, r? | {stuck, why, to}：此刻为何动不得身、此处为何落不得城（可行则皆为 null）、将落于何处（寻野为 null） |
| state.get | - | player（邮件单拉） |
| city.upgrade / city.cancel | building / queueId（建造、训练、晋升可取消，全额退料，晋升退还原兵） | player |
| queue.speed / queue.finish | queueId, items{speedups,writ1,writ8} / queueId（余工五分钟内免费） | player |
| online.claim | — | player, rewards |
| fest.drill / fest.trial / fest.tale / fest.buy | tier,teamId? / teamId / stage,teamId? / wareId（省 teamId 为扫荡） | player, report?, rewards, relics?, hero? |
| city.collect | building?（farm/forest/quarry/mine/houses；省略为全部收取，并沿用主线收取流程） | player，collected{建筑编号:实际入库量}，仅列入库量大于 0 的建筑 |
| city.station | building（同 city.collect，或四营编号），heroId（已拥有且未编队、未在别处驻守，null 为撤下） | player |
| troop.train | unit（兵种+等级，如 bow3）, count | player（队列 kind=train, target=unit, camp；四营各一条） |
| troop.promote | from（如 shield1）, unit（如 shield3）, count | player（队列 kind=corps, target=目标, from=原兵, camp） |
| troop.heal | units?{unit:人数}（省略为全部） | player（队列 kind=heal, units） |
| hero.levelup | heroId | player, talentPointsGained（升至 5 的倍数级时为 1，其余为 0） |
| hero.starup / hero.cultivate | heroId | player |
| hero.equip | heroId, slot, itemId | player |
| tactic.learn / tactic.upgrade | heroId, slot, tacticId / tacticId | player |
| equip.forge / equip.enhance / equip.reforge / equip.lock | recipeId / itemId | player |
| equip.salvage | itemIds[] | player |
| hero.talent / hero.retalent | heroId, talentId / heroId | player；升级消耗 1 点，重置清空各项等级并返还点数 |
| legend.fight / tower.fight | legendId, teamId / teamId | report, rewards, stars?, tactic?, player |
| arena.info / arena.fight / arena.claim | - / rank, rivalId, teamId / - | … |
| week.claim / pass.claim / shop.buy | id / - / wareId | rewards, player |
| mall.info | - | player, dailyResetAt, packs[]{id,left,resetAt} |
| mall.daily | - | player, rewards{coupon}；同一北京时间自然日重复领取返回 LIMIT |
| mall.buy | packId | player, rewards, left（购买后本期剩余次数）；限购返回 LIMIT，点券不足返回 COST |
| mall.recharge | tierId | 内测一律返回 FORBIDDEN，无支付或发货 |
| skin.wear | skinId（空串为寻常） | player；配置中存在但未拥有的外观返回 FORBIDDEN |
| cosmetic.info / cosmetic.wear / cosmetic.remove | - / id / id | 查看返回 `items[]{kind,id,name,desc,category,days,art,owned,until,worn}`，kind 为 title 或 frame。佩戴、卸下返回 player。三者均含 `title,frame,titleUntil,frameUntil` |
| recruit.draw | count(1/10), free?, pool?（缺省 normal） | pool, results[]（heroId, quality, duplicate, stars, shards, featured）, player |
| team.save | teamId, heroIds[3], formation, arms?[3]（兵种，每队至多一种战车；省略则沿用或带本职）, troops?[3]（省略则自动补满，高级优先） | player |
| campaign.fight / campaign.sweep | stageId, teamId / stageId | report?, rewards, player |
| tech.research | techId | player |
| city.repair | building（keep/farm/forest，限第一章残损时） | player |
| quest.look | id: stock/store（看过资源栏、仓库） | player |
| quest.claim / daily.claim / daily.chest / sign.claim / achv.claim / event.claim | 对应 id | rewards, player |
| map.enter | - | spawn:{q,r}, player |
| map.view | q, r, radius(0–18) | tiles[]（仅主城、工事、城寨所在格）, nodes[], camps[], cities[], builds[], holds[], marches[]（视野内及自己的行军） |
| map.search | kind（food/wood/stone/iron/coin、mob 或具体野怪种类）, level(1–8) | 距自己的主城最近的 `{q,r}`，同距按格子下标取先，无结果时为 null |
| march.plan | q, r, teamId? | seconds（同格为 null）, hunger, cost 武将体力, ground 战场 |
| march.start | teamId, q, r, action(gather/raid/garrison/siege/scout/raze/relieve), stay?（驻守有效地点）, arrive?（约定抵达时刻，毫秒整数） | march, player |
| march.recall | marchId | march, player |
| map.powers / map.home | - / q, r | `{homes:{同盟ID:主城格子下标[]},alliances,cities:{城关ID:同盟ID},tier}`（未入盟键为空串） / 主城城防与臣服状态，shield {from,until}；对方燃着遮烟幕时 hp、max 为 null |
| map.move / map.wander | q, r / - | player |
| hold.raise / hold.upgrade / hold.remove | kind(branch/stockade), q, r, name / q, r | … |
| city.brace / vassal.ransom / valor.claim | - | player |
| troop.muster | teamIds[]（候补队伍）, cityId?（给出则这几队专候此城，空数组为撤约） | player（muster, aims{队:城}）, joined 是否当即入列 |
| trend.list / trend.claim | - / id | … |
| lab.run / lab.meta | a, b, ground?（缺省 plain） / - | 胜率、战损、战报 / 武将与阵容统计 |
| power.detail / power.fest | - / - | power{total,parts}, advice[3]{kind,id,hero?,slot?,gain,ok}（kind：level/star/cultivate/talent/skill/enhance/wear/build/tech/train/corps） / drill[3], trial, tale[4] 时令敌军战力 |
| power.team | teamId, heroIds[3], formation, arms?[3] | power（按保存时补员）, full（满编）；试排用 |
| player.card | playerId | {id,name,keep,power,merit,alliance:{id,name,role} 或 null,skin,title?,frame?,titleUntil?,frameUntil?,online,seen,home:{q,r} 或 null,heroes[]:{id,level,stars},friend,blocked,sameAlliance,canInvite} |
| friend.add/remove/list、player.find | playerId / name | … |
| route.draw / route.erase | points[], text, color / routeId | alliance |
| report.shared | id | report（分享后留存 7 天） |
| alliance.* / boss.* / hunt.* / link.open / rally.leave / town.* / farm.* / league.* / order.issue / rally.disband | 见 `docs/ALLIANCE.md` 第 4 节 | alliance 等 |
| alliance.invite / alliance.accept | playerId / allianceId | {invite:{allianceId,until}} / {alliance,player} |
| rally.create / rally.join | q, r, teamId, engine(none/ram/ladder/catapult), wait(120/600/1800/3600) / rallyId, teamId | rally |
| war.info / war.declare | - / allianceId | … |
| group.save / group.remove | groupId?, name, leader, members[] / groupId | … |
| order.issue / order.heed / order.cancel | type, q, r, group, text, strike?（约定时刻）, members[]?（指派名单） / orderId | … |
| pact.offer / pact.accept / pact.refuse / pact.break | allianceId / pactId （眼下停用，一律拒绝） | … |
| build.raise / build.repair / build.remove | kind(fort/depot/beacon/barricade/works), q, r / q, r | … |
| chronicle.list | - | rows |
| chat.send / chat.history | channel(world/alliance/war/private), text, to?, link?（坐标、战报、侦察报告、玩家、城关、工事、集结、BOSS、狩猎） / channel, to? | {message,player?} / {messages,player?}；历史消息按当前佩戴补全外显 |
| mail.list | kind?(all/war/scout/system，默认 all), before?（上页 next） | mails[] 摘要、next（游标，无则 null）、reset（游标失效时返回首页）、unread、reserve 转存附件 |
| mail.read / mail.claim | mailId（兼容 id） | mail（点开即已读）、player；领取时另带 rewards 本次实领、left 是否仍有余量 |
| mail.claimAll / mail.deleteRead | - | player；一键领取另带 rewards 本次实领、left 是否仍有余量，含转存附件；删除保留待领邮件 |
| scout.shared | id | report（仅原分享同盟成员可查看，留存 7 个现实日） |
| report.list / report.get | - / reportId | reports / report |
| rank.list | kind(player 功勋/alliance 积分/power 个人战力/might 同盟战力) | rows |
| season.info | - | season |
| dev.grant / dev.skipChapter / dev.troops{tier,count} | 仅 DEV=1 | player |

| chat.report | channel, messageId, reason(辱骂/广告/诈骗/色情/其他) | player；主城 5 级起，每日 10 次；5 人举报同一句自动禁言一小时 |
| player.block / player.unblock | playerId | player |

认证响应中的 `realmId` 为上次所在区，尚未建角为空串。注册、密码登录、游客登录、绑定与改密都会签发新令牌，上一枚立即失效。认证成功后处理旧在线连接，推送 `{push:"kicked",data:{message}}` 后以 4001 关闭。未绑定的旧设备账号只能调用 account.bind、account.logout、net.ping，其余返回 `BIND`。错误码 `AUTH` 表示认证未通过，`RATE` 表示限流，`TAKEN` 表示用户名或区内角色名已使用，`FULL` 表示区已满。密码错误与用户名不存在共用一条提示。

服务器每 10 秒发送 WebSocket ping，下一次心跳前未收到 pong 即关闭连接。客户端在城内每 10 秒发 `net.ping`，手机侧 5 秒未收到回应即重连。重连认证失败返回登录，连接失败、超时或限流关闭本次连接，按 2/4/8 秒退避，之后每 8 秒重试。
**邮件**：`player`（含 `player.update`）带 `mailUnread` 和 `mailBadge`。后者含未读、待领及转存提示。`mail.new` 推送 `{id,title,at,kind,read,attachment,hasReport,pending,badge,reserve?}`。点开的 `mail` 包含正文 `text`、待领 `rewards`、`claimed`、`attached?` 及可选 `payload`。物资装不下时保留余量。每页至多 25 封，邮箱主体上限 200 封。

**商城**：`/config` 的 `mall` 带 `daily,couponsPerYuan,tiers[]{id,yuan,coupon,enabled},packs[]{id,name,period,price,limit,gives}`。客户端按礼包 ID 合并配置与 `mall.info` 的限购数据。周期 `day/week/season/lifetime` 对应北京时间每日零点、周一零点、区服换季和终身。刷新时刻是服务器毫秒时间戳，终身礼包的 `resetAt` 为 null。玩家快照带整数 `coupon`、已拥有的非默认外观 ID 数组 `skins`、当前外观 ID `skin` 和布尔值 `mallDaily`（今日已领）。`/config` 的 `skins[]` 为 `{id,name,from?}`，默认 ID 为 `''`。`beta` 在角色进区或恢复会话时自动入账，并发一次系统邮件。旧档补字段，点券与外观跨赛季保留。

**侦察报告**：`payload:{q,r,at,by,target,owner,kind,tier,blocked?}`。`kind` 为 home/hold/city/gate/camp/empty，历史报告可保留旧的 land。被遮烟或免战牌阻挡时 `blocked` 为 veil/shield，只含基础字段。一档起有 `strength:[min,max]` 与 `reinforced`；二档起有 `teamCount`、`composition`（四系百分比）、适用目标的 `wall:{hp,max,defense?}` 与 `odds:[{teamId,power,verdict}]`（verdict 为战力档 ID，无兵时为 null）；三档起 `strength` 改为准确整数，并有 `teams:[{units:[{heroId,troop,troops}]}]`。四档追加适用的 `loot`、`formation`，各将追加 `level,stars,rank,branch?`；五档追加援军队伍的 `owner` 和各将的 `skills,gear`。公开守军放在 `publicTeams`，照实提供完整阵容。城关的城防公开。收件人收到 `scout.alert:{name,target,q,r,at}`，同一事件另写入急报及邮件。

分享时 `chat.send` 只允许 `channel:'alliance'`，并带 `link:{kind:'scout',id:mailId}`。聊天消息中的链接改为分享 ID，使用 `scout.shared` 读取原报告快照。
**天赋**：`player.heroes[heroId].talents` 仍按 `valor`、`bastion`、`insight` 记录等级，缺字段的旧档补空对象。可用点数为等级除以 `rules.talentEvery` 向下取整，再减去已用点数。服务器校验武将归属、点数和每项上限。
**招募**：`/config` 的 `pools[]` 中每池有 `id,name,desc,featured[],featuredRate,single,ten,rates,pity,window,scene,regular[],dailyFree,fated[][]`。概率用百分数。名单为武将 ID，`fated` 非空时按 `player.week` 轮换天命常规名单。`window` 为 null 或 `{start,end}`，用实际服务器时间，含开始时刻，不含结束时刻。当前仅普通池接受 `free:true` 单抽。`player.pity` 为普通池进度，`player.poolPity[poolId]` 为其他池进度，缺省 0。`featured` 表示本次结果来自该池重点名单。武将配置的 `base` 为人物 ID，`form` 为空串或形态名。羁绊的 `heroIds` 为人物 ID；编队、战力试排、沙盘所用的 `heroIds` 仍为武将 ID，同一队不得有相同 `base`。

**战力**：player 带 `power:{total,parts:{heroes,troops,buildings,techs,gear},heroes:{武将:战力}}`，teams 各带 `power`（眼下）、`ready`（补员后）、`full`（满编）。/config 里战役、名战、百战台、地图守军（guards[].enemy、foes[]）、城池 waves 的敌军各带 `power`；胜算分档在 `power.verdicts`（我方战力不低于敌方的 ratio 倍即属此档）。map.view 中有主城的格、map.home、friend.list、player.find、alliance.info 的成员、arena.info 的对手带 `power`，他人只给总数。

城内资源：`player.pending{建筑编号:存量}` 可含小数，收取只入库整数；`player.stations{建筑编号:武将编号}` 缺键表示空置。`player.city` 含 `rates{建筑编号:每游戏小时产量}`、`rateUntil`（下一处可能改变产速的时刻，0 为无）、`candidates{建筑编号:{武将编号:{output,civic,city}}}`、`bonuses{build,train,clinic,wall,forge}`（建造、训练、疗伤的合计速度加成，以及驻守的城防上限与锻造减免百分比）、`wallMax`。候选名单列出未编队武将，客户端排除其他建筑已驻守的武将。`output` 为该建筑的基础和特长产量加成之和，`civic` 为其中的特长贡献，无特长或不对口为 0，`city` 为按基础产量加成计算的全城加成，三项均用百分数。气泡从 `player.updatedAt` 快照估算，最多推算到 `rateUntil`，实际收取以回复为准。`team.save` 拒绝尚未撤下驻守的武将。

`/config` 的 `heroes[].civic` 可省略，有特长时为 `food/wood/stone/iron/coin/all`，按武将形态配置。`rules.station.civic` 含特长名称 `names`、按良至神排列的 `single` 和 `all` 基础加成及每星加成 `starStep`。服务器由配置和武将现有星级生成候选分数，旧档无需保存特长字段。

**称号与头像框** 角色快照 `titles,frames` 各为 ID 到到期毫秒的映射，缺键表示未拥有，有键且值为 0 才是永久。`cosmetic.info` 须按 owned 判断。未获得或已到期不能佩戴、卸下。区服按到期队列唤醒，角色请求也检查，清理后向本人推送 `cosmetic.update {title,frame,titleUntil,frameUntil}`。名片、聊天与地图主城只带生效的项目，空项省略。`alliance.info.members` 与 `boss.detail.all/guild` 带 `hero?,title,frame,titleUntil,frameUntil`，空 ID 为空串，未佩戴和永久项的截止值均为 0。榜单结算与试行档位见 [同盟协议](ALLIANCE.md)。

**玩家名片**：`player.card` 仅查同区玩家。战力由服务器结算，武将按单将战力降序列至多 3 名。空外观为 `''`。在线状态来自当前角色的 WebSocket 连接，`seen` 为最近一次写入的活跃时间（毫秒）。`friend` 与 `blocked` 是查询方对该玩家的状态。`alliance.info` 中每个集结的 `participants` 是参与者的玩家 ID 去重数组。

**入盟邀请**：成功发送时向受邀人推送 `mail.new`，邮件标题为「入盟邀请」。`mail.read` 的 `mail.invite` 为 `{allianceId,until}`。用 `alliance.accept` 接受，服务器复核期限、双方成员状态、同盟解锁等级、屏蔽与容量。期限为三个现实日，每位发送人每个北京时间自然日最多成功发送 30 次。

**聊天消息**：`{id,channel,playerId,name,text,at,link?,keep?,alliance?,role?,hero?,title?,frame?,titleUntil?,frameUntil?}`。新增消息带发言时的主城等级、同盟名、职位 ID、最强武将 ID。未入盟或没有武将时相应字段为 null，旧消息可缺少四个字段。私信的 `chat.message` 推送带 `to`（收件人 ID），私信请求也须带 `to`（会话对方 ID）。读私信历史会清除该会话的未读数，变化时响应带 `player`。聊天命中词表以＊代替，名称、盟名、标记命中则拒绝。march.update、map.update 只发给当事人和 map.view 视野内的玩家；回应已带 player 时不再推送 player.update。管理员工具：`node scripts/gm.ts`。

`GET /alerts?since=毫秒`，请求头 `Authorization: Bearer 登录令牌`，返回 `{now, alerts:[{at, zh, en}]}`，供手机离线查问战事。

`GET /version` 返回 `{latest, min, url, notes:{zh,en}}`，取自 server/release.json，由 server/data/release.json 逐项覆盖。客户端登录前查询，限三秒；低于 min 则拦下，低于 latest 每个新版提示一次，查不到一律放行。

`POST /crash`，正文 `{reports:[{kind(script/engine/shader/exit), version, model, os, screen, vram, mem, total, text, stack, n}]}`，内存以 MB 计，每次至多 5 条、16 KB；不带任何凭据。返回 200 收下，400/413 内容不合用（客户端丢弃），429 过于频繁（稍后再送）。没有查看接口，只能在服务器上用 `node scripts/gm.ts crashes`。

**世界**：`map.view.tiles` 每项含 `q,r`，主城格另含 `home`（角色 ID）、`ownerName`、`keep`、`skin`（默认空串）、`shield`（保护截止时刻，0 为无）、`alliance`（同盟名或 null）、`power`、`friend`。工事和城寨详细数据分别在 `builds` 与 `holds`。城关带 `region`、`hp`、`broken`、`allianceId` 与 `holder`。
- `nodes:[{q,r,kind,level,left,total,playerId?,name?,ally?,end?}]`，采集时带队主、友方关系与结束时刻，`left` 按当前采集进度更新。`camps:[{q,r,kind,level,mob:true}]`，种类见 `war.camps`。角色 `mobLevel` 为本季已击败的最高等级，0 表示尚未首胜。
- `march.status` 为 `outbound`、`returning`、`waiting`、`stationed` 或 `working`。采集时 `load` 为当前这次预计负重，返程时为实际负重，到主城才入库。召回可带部分物资。行军在途以 `path:[[q,r],[q,r]]` 给出直线起终点，半途召回从折返处起。行军带出发兵力 `size` 和三将兵种 `troops`。
- 推送有 player.update、cosmetic.update、march.update、map.update、chat.message、mail.new、report.new、alliance.update、season.update、beacon（敌军近烽燧）、order、chronicle、land（领土有变，重拉 map.view）、league（同盟赛季更替）。每个现实整点，`camps:{next}` 通知已刷新资源点和野怪并给下次刷新时刻，地图用原视野重拉 `map.view`。单点变化以 `map.update:{q,r,node?,camp?,build?,hold?}` 推送，对应字段为 null 表示移除。节点推送的 `ally` 通过 `map.view` 取得。迁城先推旧址（`home:null`），再推新址。主城保护变化带 `shield`。
- `clash`：图上交锋，`{q,r,kind,marchId,playerId,win,fell,bouts,troops,foe,foeRank?}`。kind 为 node/city/home/hold/camp。发给当事人与看得见该格的人。一次行军一条，先于同时的 map.update、march.update 送达。win 为攻方得胜，fell 为城寨或工事失守，bouts 为交战合数，foe 为守方兵种。无人守御时 bouts 为 0、foe 为空。foeRank 为首战守方等级最高的一部，无人守御时省略。
兵种等级：数据见 shared/camps.json、shared/troops.json。`player.troops`、`player.wounded` 为 {unit:人数}，unit 为兵种加 1–10 级；`player.teams` 含 arms[3]（兵种）、mix[3]{等级:人数}、troops[3]（合计）；`player.away` 为在外的队伍；`player.city.camps{营:{batch,haste,elite,thrift}}` 为单次上限与速度、高级兵提速、减费百分比，`candidates{营:{武将:{speed,batch}}}` 为委任加成。战报 sides[s][i] 带 troop、rank、mix；战报摘要 arms[我军, 敌军] 形如 "horse3,bow1,shield10"（旧战报末尾或带 a/b）；march 带 rank（全队最高的一部）与 troops（兵种）；守军 enemy.rank 为其等级。同盟 requests 带 kind(build/train/corps) 与 target。

战报：`{seed, sides[2], rounds:[{actions:[{actor,type,tacticId?,targets:[{id,damage,heal,shield,troopsLeft,morale,fx[]}],moraleAfter}]}], result, losses, ground, terrain:[{side,id,text}]}`。ground 为战场；terrain 为生效的地利，side 0 攻 1 守，text 为中文键。
type 取 normal / tactic / open / follow / riposte / combo / burn / poison / bleed / regen / stunned / disarmed，战法类带 tacticId；chain 为合势层数；单位 id 为 `边-位`（如 0-1）；shield 为正是获得护盾，为负是护盾吸收；fx 为施加的状态，减益带 `-` 后缀。
武将、战法、羁绊、装备、成就在 server/scripts/content.ts 手工维护，改后运行 `node scripts/catalog.ts` 重新生成 shared/。
坐标请求和响应使用轴向六边形 `q,r`。显示 `x=q+floor(r/2), y=r`，静态 `map.tiles` 按 `y*150+x` 索引，各格含 `terrain,region,level,cityId`。

道具：`shared/items.json`，每项 {id, name, desc, kind, icon, batch?, hours?, percent?, value?, resource?}；规则数值在 `war.truce / relocate / hurry / buffCap / parting`。角色字段 bag（道具与份数）、buffs（yield/drill/veil 的截止时刻）、shield（免战牌 {from,until}，无则 null；protectedUntil 恒为庇护的总截止时刻，新手保护与免战牌共用）、truceAt（此前不得再挂牌）。奖励里的道具 id 与物资混写，入账时自归行囊。march.hurry 为本段已急行次数。

`player.ruined`：尚未修复的建筑，新角色为 `[keep, farm, forest, store, city]`，主城升到 2 级后清空；残损建筑不产出、不能升级。

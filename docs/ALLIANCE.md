# 同盟系统 V1.2

同盟 = 社交 + 发展 + 战争 + 领土经营。同盟城池是全盟共有的战略资产，与玩家主城（`w.homes`、`p.buildings`）是两套互不混用的对象，只经由资源、武将、兵种、行军、战斗相连。

配置一律在 `server/scripts/alliance.ts`（导出为 `/config` 的 `alliance`），地图工事与器械仍在 `extras.ts` 的 `war`。

## 1. 与原有系统的关系

| 需求 | 做法 | 位置 |
|---|---|---|
| 账号、武将、兵种、编队、行军、战斗 | 原样复用，集结与驻军用的就是玩家自己的队伍 | `heroes/` `world/march.ts` `combat.ts` |
| 集结 AllianceRally / RallyMember | 原 `w.rallies`，`marchIds` 即参与者 | `world/rally.ts` |
| 驻军 AllianceGarrison | 原驻扎行军（`status:'stationed'`），不另建表 | `world/combat.ts` `townPosts` |
| 作战任务 AllianceMission | 原军令扩充 `to`（指派名单）与三种类型 | `alliance/war.ts` |
| 附属据点 AllianceOutpost | 关隘为 `kind:'gate'` 的城关；瞭望塔、资源据点、军事要塞即烽燧、粮台、要塞 | `alliance/war.ts` |
| 联盟科技、互助、捐献、职位、招募 | 重做 | `alliance/alliance.ts` |
| 公告、战争通知、全员邮件 | V1.2 新增，存 `w.notices`，不随同盟对象外发 | `alliance/notice.ts` |
| 同盟贡献商店 | V1.2 新增，取代旧同盟军需与盟勋 | `alliance/shop.ts` |
| 世界BOSS、同盟狩猎 | V1.2 新增，时刻在 `world/clock.ts` | `world/boss.ts` `hunt.ts` |
| 盟主继任 | 副盟主上线时即刻办理，不靠定时器 | `alliance/succession.ts` |
| 同盟城池 AllianceCity / Building | 原 `w.cities` 扩充等级、设施、工程 | `alliance/town.ts`，加成算法 `alliance/perks.ts` |
| 领土 AllianceTerritory | 新增。由总部、旗帜、要塞、城关推算，不存格子 | `alliance/land.ts` |
| 贡献、战功、积分、权限、仓库收支 | 新增 | `alliance/ledger.ts` |
| 仓库、分配、维护、科技捐献流水与大事记 | V1.1 新增，存在同盟对象之外 | `alliance/log.ts` |
| 城池维护 | V1.1 新增，按周期扣同盟仓库的粮 | `alliance/upkeep.ts` |
| 同盟农田 | V1.1 新增。是 `w.builds` 中 `kind:'farm'` 的一种，与主城农田（`p.buildings.farm`）无涉 | `alliance/farm.ts` |
| 每日、每周、赛季任务 | V1.1 新增，日、周沿用角色计数 | `alliance/tasks.ts` |
| 同盟赛季、积分、奖励 | 新增 | `alliance/league.ts` |
| 正式友盟 | 停用（`diplomacy:false`），旧代码与存档保留 | `alliance/war.ts` |

## 2. 赛季隔离

- 长期数据（换季不动）：`level, exp, techs, research, study, advice, funds, stores, ledger[].total, ledger[].feats, honors, stewards, roles`，全部流水与大事记，往届记录，以及角色的 `leagues`（历届个人成绩）。
- 赛季数据（换季清空）：`cities, points, score, deeds, orders, routes, marks, ledger[].season, ledger[].now`，以及 `w.cities`（归属、等级、设施、工程、停产与占领记录）、`w.builds`（含农田）、`w.wars`。
- 当季记在 `w.league{id,n,start,end,day,past,span}`。结算时整季写成独立记录 `league:<区>:<季>`，写成即为已结算；再次结算见到记录便跳过，不会重复发奖。
- 全区只有一种赛季，30 天一季（`season.days`，大区与同盟同源，已定）。到期由 `core/season.ts` 一次办完：同盟赛季结算、个人功勋结算（记录 `merit:<区>:<季>` 判重）、清赛季数据、重开阶段与天下大势。
- 换季是否清空各人主城、资源与兵力：`season.wipe`，待定，眼下 `false` 不清。
- 旧档以 `w.seasonSchema` 辨认。当季已过 30 天者，到迁移后的下一日界结算，不回溯。

## 3. 规则

**积分**：各项分别记在 `score`，总分 `points` = 各项 × `scores[].weight` 之和。

| 项 | 来源 |
|---|---|
| first 首次占领 | 档次² × `points.first`（逐鹿总攻日双倍）。每盟每据点每季一次 |
| hold 持续占领 | 每小时按 `war.pointsHour[档次]` 累计，占多久得多久。一处据点每小时的总分固定，来回易手不会多出 |
| defend 防守 | 有实损且未失守，得 `points.defend` |
| war 战争表现 | `kill` 每击败一千敌军，`siege` 攻破敌城，`gate` 占领关隘，`raze` 拆毁敌方工事，`rally` 每支实际交战的集结队伍，`victory` 盟战得胜 |

**防刷**：同盟重占同一据点不再得首次占领积分。`fair.flipHours` 内据点已在两盟间易手过一次的，再易手也不给，名额留待日后。一次交战双方玩家兵力损失合计不足 `fair.minLoss` 的，不计任何防守与战争积分；门槛未定时至少须有损失。中立守军的损失不算。

**保护期**：据点易主后 3 小时内不可再攻，已在途中的敌军抵达时不战而返。

**维护**：每 `upkeep.hours` 向仓库收一次粮，每城 = `food[等级-1]`（每日）× `types[类型]` × hours/24，关隘不收。依占领先后逐城收；付不出的城停止产出、不许驻守，城中驻军及待发队伍直接撤回各自主城。下周期付清即复；`resume:'manual'` 时官员可当场补缴。停产不影响加成、持续占领积分与周边农田。绝不扣成员私库。

**同盟贡献**：唯一的同盟货币。`ledger[id].total` 为历史总值，`balance` 为可用余额，得时同加，兑换只扣余额，没有每日上限，帮助盟友不给。主动退盟清零（已定）；被移出、解散也清（`clearOn`，试行）。出入一律走 `ledger.ts` 的 `credit/debit`，每笔带唯一 `eid`，近 200 条供查询，另存不删的归档；注销角色时连同个人流水、操作号一并删除。
- 捐献看净投入：从仓库分得之物记在 `drawn`，其后所捐先抵此数，抵掉的部分不得贡献、经验与任务进度。
- 盟战只给本场交过战的成员；集结只给实际交战者；作战任务在行动生效后才计；援助在日界按当日净送出结算。
- 攻城集结按到达顺序逐支交战。前队打下城池后，后续未交手、未打到城防的队伍不计 `capture` 贡献、功勋、战功 `feat` 与个人记录，并收一封写明「城池已攻下、本队未参战」的邮件。同盟首次占领与持续占领积分仍归整个同盟。
- 一次出征只完成一条任务，同一目标同类任务每人每日只奖一次。赛季任务奖励每人每季每项一次，换盟不重领。

**商店**：每周一北京时间 0 点整店换新，由区服与周号算出，同周恒定。不限购、不限职位。价格与商品池不随周冻结，改配置宜在换店时进行。

**职位**：盟主、副盟主、战神、官员、精英成员、成员。战神 1 席，权限同副盟主，只有盟主可任免，不占副盟主名额，盟主长期离线时不自动继任。名额：副盟主 1+⌊(N−20)/15⌋，官员 3+⌊(N−20)/5⌋，N 为该等级的成员上限；超额的现任不降。

**招募**：自由加入、达标直接加入、达标申请加入、主动邀请。条件为战力与主城等级，可不设。除自由加入外，审批与接受邀请都按最新条件重验。

**继任**：盟主连续 72 个现实小时不在线后，最先上线的副盟主即刻接任。登录、恢复会话、心跳、断线都算在线（`seen:<角色>`）。盟主注销时副盟主接任，无副盟主按战神、官员、精英成员、成员的次序继任，同职取功勋高者。

**世界BOSS**：每日北京时间 20:00 至次日 04:00，中心与四角各一只，击杀即止，当晚不再刷。每轮每人 2 次，五只共用。以真实编队的副本推演，至多连战 `bouts` 合，不损真兵，不计战争积分。每只各有血量、全服榜与同盟榜（只计为本盟打出的伤害），全服榜显示最近一次攻击时所在的同盟。击杀当刻结算，时限到未击杀也结算全服榜与同盟榜名次，并在邮件写明「未击杀」。通关奖励仍只在击杀时发给攻击时在盟的参战者。结算以 `settled` 判重，停机跨轮由到期唤醒补办。

**同盟狩猎**：每 3 小时一批（北京时间 0 点起），外围普通、中部精英、中心首领，换批全清，批内余兵保留。只可集结攻打，到点自动出发，不限人数与兵力，一人也可成行；真实战损。击杀后参与者各得基础奖励，发起者另得一份。换批或目标已失时，未出发的解散，在途的折返，不损兵。

**改数值**：产出按改后的配置结算到上次入账之时，一日内至少入账一次，故改产量类配置宜在日界后停服更换。

**产出**：城池资源、贡赋与农田粮实时进同盟仓库，不再分红。城池的成员加成（类型效果、特产，如全员粮食产能）作用于各人主城，与入仓产出是两回事。

**农田**：成员可在本盟领土内、距本盟城池 `farm.range` 格内的空地上建，归属最近且未满的城。由仓库出料时须有 `spend` 权限。城池易主后停产。换季随工事清空。

**科技**：`research{科技id:{start,end}}` 只记正在研究者，可多项并行；`study` 为各科技已捐之物。成员可捐任何已解锁、未满级、未在研究的科技，料齐自动开工。盟主荐举只作指引。

**待定**：值为 `null` 或空表的机制已接好，填数即生效；界面写「规则待定」，不得自拟数值。

| 项 | 配置 | 眼下 |
|---|---|---|
| 换季是否清空主城与兵力 | `season.wipe` | 待定，眼下不清 |
| 狩猎未击杀的参与奖励 | `hunt.onFail` | 待定，不发 |
| 商店外观类、赛季类商品 | `shop.pool` | 待定，显示「暂无商品」 |
| 被移出、解散时贡献是否清零 | `contribution.clearOn` | 试行，清 |
| BOSS 血量强度、狩猎数量强度、各项奖励、商店价格 | `boss` `hunt` `shop` | 试行 |
| 战争、防守、领土、建设、任务积分 | `season.points` 中的 `null` | 待定，不计 |
| 实损门槛、易手时间窗 | `season.fair` | 待定 |
| 维护周期、成本、类型系数、恢复方式 | `upkeep` | 待定，不收 |
| 农田上限、范围、逐级成本工期产量、由谁出料、攻防 | `farm` | 待定，不开放 |
| 同盟任务奖励 | `tasks.*[].rewards` | 待定，只计进度（目标数为试行） |
| 未满员出发、最低人数 | `rally.needFull` `rally.min` | 现行：可出发，至少 2 队 |
| 集结总兵力上限 | `rally.troops` | 待定，不限 |
| 城池战斗轮次、耐久与攻破 | `war.waveMinutes` `cityRegen`，`map.cities[].hp` | 现行：先破守军，再毁城防，归零即易主 |
| 城墙、城门、箭塔、陷阱 | `facilities` 中 `open:false` | 待定 |
| 战略桥梁、特殊建筑 | `outposts` 中 `open:false` | 待定 |
| 驻军容量（按总兵力）与口粮 | `garrison` | 待定 |
| 申请有效期、入盟冷却 | `join` | 待定，不限 |

名次奖励与占城奖励沿用原 `season.places`、`season.tokensPerCity`，不是新定的数。

称号与头像框配置在 `alliance.cosmetics.titles/frames`，每项记录 `id,name,desc,category,days,art`。BOSS 的 `boss.titles` 按 `scope`（全服榜或同盟榜）、`spot`（中心或四角）、`rank` 指定条目，赛季的 `season.titles` 同时指定称号与头像框。均为试行内容。角色存 `titles`、`frames` 的到期时刻与 `title`、`frame` 当前佩戴，重复获得从当前或旧到期时刻顺延。查看、佩戴、卸下分别为 `cosmetic.info`、`cosmetic.wear`、`cosmetic.remove`。以持有表中存在键为准，值 0 表示永久。区服 `cosmeticDue` 按每人最早到期时间唤醒，读取角色时也会清理，到期自动卸下并向本人推送 `cosmetic.update`。换季保留，注销随角色删除，旧档迁移可重复执行。

| 试行来源 | 称号 | 头像框 | 有效期 |
|---|---|---|---|
| 中心全服榜第一 | 麒麟首功 | 麒麟鎏金 | 30 天 |
| 四角全服榜第一 | 四方先登 | 四方赤羽 | 30 天 |
| 中心同盟榜第一 | 同盟破阵 | 同盟青铜 | 30 天 |
| 四角同盟榜第一 | 同盟先锋 | 同盟青铜 | 30 天 |
| 同盟赛季积分第一 | 赛季魁首 | 王旗 | 永久 |
| 同盟赛季积分第二、三名或全服本季个人贡献第一 | 逐鹿名列 | 旌旗 | 永久 |

同盟榜按结算时仍在本盟的玩家为本盟造成的伤害排名。每只 BOSS 分别发名次奖励。同轮 `boss.awarded` 按角色和外显 ID 去重，击杀与到期补结共用一份记录。跨轮续期按现实日计算，邮件日期为北京时间。赛季排名只计正积分与正贡献，`season.personal` 个人档与同盟档同物只发一次。名片、聊天历史、成员列表与两榜按查看时有效的佩戴展示。

## 4. 协议

`A` 指同盟对象。凡下表未注明返回者，返回 `{alliance:A}`；带走个人资源的另带 `player`。所有写操作都向全盟推 `alliance.update`。

**A**：`{id,name,tag,badge:{form,color},intro,created,recruit:{mode(open/direct/review),power,keep},level,exp,capacity,roles{id:职位},applications[],funds（铜钱）,stores{food,wood,stone,iron},techs{id:级},research{科技id:{start,end}},study{科技id:{已捐资源}},advice[科技id],stewards[角色id],honors[]{n,place（0 为未上榜）,points,cities},cities[],ledger{id:{total,season,balance,drawn?,feats?,now?}},shared{day,week,daily{},weekly{}},points,score{first,hold,defend,war,territory,build,mission},deeds{},battles[],groups[],orders[],routes[],marks[]}`

权限：`G.cfg.alliance.permissions[职位]` 为可行之事的名单，服务器同此判断。界面按 `alliance.info.can`（本人名单）决定按钮可用与否。集结配器械须有 `spend`。

| 请求 | 参数 | 返回 |
|---|---|---|
| alliance.create | name, tag?, badge?, intro?, mode? | |
| alliance.search | query?（名、简称或 ID），by?（advice/power/all，默认 all），mode?（open/direct/review），vacant?、fit?（布尔值），page?（正整数，从 1 起，默认 1） | 仅传 query 或无参数时沿用原顺序，最多 50 条，返回 `alliances[]{id,name,tag,badge,level,intro,count,capacity,cities[],recruit,power,leader}`。传任一新参数时返回 `total`、本区是否有同盟 `hasAlliances` 和本页 `alliances`，每行另含 `fit`、`applied`。advice 仅取达标且未满员者，按战力降序每页 3 条；power 按战力降序，all 按创建时间升序，每页 6 条。筛选先于分页，战力相同按创建时间升序 |
| alliance.info | - | `{alliance,members[],applicants[],rallies[],requests[],can[],quota{职位:{used,max|null}},pinned|null,unread}`。rallies 每项增 `kind,size（总兵力）,participants[],hunt?`。members：`{id,name,power,merit,keep,online,seen,role,total,season,hero?,title,frame,titleUntil,frameUntil}`；applicants：`{id,name,power,keep,note,at,fit}`；requests 增 kind `research`、`helped`（本人已助）、`full`（次数已满） |
| alliance.profile | name?, tag?, badge?, intro? | |
| alliance.upgrade | - | 经验与费用足够时升一级 |
| alliance.donate | kind?（coin/food/wood/stone/iron，缺省 coin） | 含 `player, points` |
| alliance.fund | techId | 以同盟仓库补足该科技所缺，即刻开工（`spend` 权限） |
| alliance.study | techId, kind | 科技捐献，与普通捐献共用每日次数。含 `player, points` |
| alliance.advise | techId, on | 盟主荐举或取消（`advise` 权限） |
| alliance.entrust | playerId, on | 盟主授予或收回官员的资源分配权（`entrust` 权限） |
| alliance.grant | playerId, goods{资源:数} | 分配仓库资源（`grant` 权限），装不下的走邮件。含 `player` |
| alliance.log | book, page? | `{book,page,pages,rows[]}`，page 0 最近。见下 |
| alliance.tasks | - | `{personal:{daily[],weekly[]},shared:{daily[],weekly[],season[]}}`，每项 `{id,name,metric,target,rewards|null,value,claimed}` |
| alliance.claim | scope?(personal/shared), period, id | 领任务奖励 `{player,rewards}` |
| farm.raise | q, r, cityId? | 建农田 `{alliance,player}` |
| farm.upgrade / farm.remove | q, r | 同上。拆除限建造者与官员 |
| town.restore | cityId | 当场补缴恢复，仅 `upkeep.resume` 为 `manual` 时可用 |
| alliance.recruit | mode?, power?, keep? | 招募设置（`door` 权限） |
| alliance.apply | allianceId, note? | 留言至多 40 字 |
| alliance.approve/reject/invite/accept/leave/kick/setRole/help/mark | 同旧 | 审批与邀请须副盟主以上；任命只归盟主 |
| alliance.ask | queueId | 为自己的建造、研究、晋升求助，盟友才看得到；每条队列一次。返回 `player`。旧档没有 `asked` 的队列视作已求助 |
| alliance.helpAll | - | 一键帮完所有能帮的，`{player,count,requests[]}`；没有可帮的 count 为 0 |
| 推送 alliance.pleas | - | 求助或受助时只推此人的几条 `{playerId,by,requests[]}` 给全盟 |
| alliance.notices | - | `{notices[]{id,kind(notice/war),scope(all/staff),text,pin,by,at,pos?,read,seen,total}}` |
| alliance.post / unpost / pin | text, pin?, staff? / id / id, on | 置顶至多 `pinMax` 条 |
| alliance.read | ids[] | `{pinned,unread}` |
| alliance.mail | title, text | 全员邮件，每盟每日 `mailDaily` 封，`{left}` |
| alliance.shop | - | `{week,next,balance,total,goods[]{id,cat,gives,price,tactic?,skin?,owned?}}` |
| alliance.buy | week, id, count（1–999） | `{player,balance,rewards}`；换周后旧目录报「商品已刷新」 |
| alliance.purse | page? | `{rows[]{eid,at,kind,n,before,balance,allianceId,id?,count?,price?,why?},page,pages}`，离盟后仍可查 |
| boss.info | - | `{cycle{id,start,end,next}|null,left,limit,list[]{id,spot,name,q,r,level,hp,max,killedAt,status(alive/killed/expired)}}` |
| boss.detail | bossId | `{boss,all[]{id,name,alliance,n,place,hero?,title,frame,titleUntil,frameUntil},guild[]{id,name,n,place,hero?,title,frame,titleUntil,frameUntil},mine{n,place,times}|null,rewards}` |
| boss.attack | bossId, teamId | `{player,report（sim:true）,damage,boss,left}` |
| hunt.info | - | `{end,list[]{id,tier,name,q,r,level,weak,strong,hp,max,end,power（余下最强一波）},rallies[]}` |
| rally.leave | rallyId | 出发前退出集结，发起者须用 rally.disband |
| link.open | kind, id | 分享对象的现状 `{gone,name,q?,r?,holder?}`；聊天 `link.kind` 增 player/city/build/rally/boss/hunt |
| war.info | - | 旧字段外增 `limits{工事种类:上限}, area（领土格数）, battles[]`；`pacts` 恒空 |
| town.info | cityId | `{town,upkeep:{food（每周期）,next（下次收取时刻）}|null,farms[]（本盟在此城的农田）,effect:{stats{},daily{},reach},garrison[]{marchId,playerId,name,troops},next:{level:{cost,seconds}|null,facilities:{id:{cost,seconds}|null}},left（今日还可捐几次）}` |
| town.plan / town.cancel | cityId, target（`level` 或设施 id） / cityId | `{alliance,town}`。撤销时已集物资转入同盟仓库 |
| town.donate | cityId, kind（工程所缺的资源） | `{alliance,town,player,points}` |
| town.fund | cityId | 以同盟仓库补足所缺，`{alliance,town}` |
| order.issue | 旧参数外加 members[]?（指派名单） | 指派者视同已领命；`order.to` 为名单，`order.done` 为已完成者 |
| rally.create | 同旧，任何成员可发起 | |
| rally.disband | rallyId | 发起者解散 `{player}` |
| march.start | action `siege` 可直接指向敌方或中立关隘；action `aid` 指向盟友主城，另带 goods{资源:数} | |
| league.info | - | `{league{id,n,start,end},rows[]{id,name,tag,badge,level,points,score,cities,area},people[]{id,name,season,total,feats{}（本季战功）}（本盟）,past[]（往届季号）,honors[]（本盟历届名次）,mine[]{n,alliance,place,season,valor}（本人历届成绩）}`。`league.end` 为 0 即周期待定 |
| league.past | n | `{season:{n,start,end,rows[],people[]（本盟或空）,deeds{}（本盟该季所成）}}` |

**操作号**：消息外层可带 `op`（至多 64 字）。花费次数或物资的请求（boss.attack、alliance.buy、alliance.donate、alliance.study、alliance.fund、town.donate、town.fund）带同一 `op` 重发，只执行一次并回原结果；每人记最近 100 个。失败的请求不改动任何数据，也不记号，同号再发按当时情形重新判断。

**地图与推送**：`map.view` 增 `bosses[]`、`hunts[]`；推送增 `boss.update{id,hp,max,status}`、`boss.cycle{}`、`hunt.batch{next}`，`map.update` 可带 `hunt`。聊天增 `war` 频道，系统消息 `system:true`、`playerId` 为空串。

**城池**：`map.view.cities[]` 与 `map.update` 增 `level, works{设施:级}, project, safe, idle（欠缴维护停产）`。`project:{target,need{资源:数},have{资源:数},start,end}|null`，`end` 为 0 表示还在集资，大于 0 表示已动工。`map.cities[]` 配置增 `type`（military/economy/strategy/core/tech，关隘为空串）。

**领土**：`map.view.land` 与 `map.powers.land` 为 `{同盟ID:格子下标[]}`（下标 = r*150+q+floor(r/2)）。`map.view.clans` 为 `{同盟ID:{name,tag,badge,mine}}`。领土变化时推 `land:{}`，客户端按原视野重拉 `map.view`。

**工事**新增 `hq`（总部，限 1，盟主与副盟主可建）与 `flag`（旗帜，须与本盟领土相接，上限随同盟等级 `levels[].flags`），两者也是粮源；`structures[].limit` 为 0 者以 `war.info.limits` 为准。

**资源援助**：须由主城出发，物资当即扣除，所运内容不对外显示。抵达后入对方仓库，装不下的走邮件；中途召回或目标已失则原物带回。单次上限 `G.effect("embassy").aid`。鸿胪寺另定每条队列可受助的次数 `helps`。

**战功** `ledger[].feats / now`：`kill` 击败敌盟兵力，`valor` 武勋（杀敌十分之一加折损三十分之一），`capture` 占领，`defend` 守住，`rally` 集结，`raze` 拆工事。前者累计，后者本季。

**农田**：`builds[]` 中 `kind:'farm'`，另带 `city, level`（0 为初建未成）。`G.cfg.alliance.farm` 四项俱全才开放。

**流水** 每条 `{at,kind,goods?{资源:±数},by?,who?,to?,whom?,id?,part?,foe?,level?,ok?}`，who、whom 为当时名字：

| book | kind |
|---|---|
| stock 仓库收支 | opening 旧档期初，donate 成员捐献，crop 城池产出（每日合并一条），farmed 农田产粮（每日合并），refund 工程退料，tribute 攻破主城所得，ransom 赎城所得，victory 盟战奖励，grant 分配，upkeep 城池维护，garrison 驻军口粮，research 科技补料，build 城建补料，upgrade 同盟升级，war 宣战，raise 建造工事，repair 修缮，engine 制造器械，farm 农田用料 |
| grant 资源分配 | grant 分配，entrust 授权，revoke 收回授权 |
| upkeep 城池维护 | paid 已付，unpaid 欠缴（id 为城池） |
| study 科技捐献 | study（id 为科技） |
| event 大事记 | join 入盟，leave 退盟，kick 移出，role 职位变更（id 为新职位），succeed 继任，capture 首次占领，retake 夺回，lost 失守，built 城建完成（part 为 `level` 或设施），studied 科技完成，level 同盟升级，declare 宣战，declared 被宣战，warWon/warLost/warDrawn 盟战结果，raze 拆毁敌方工事，razed 工事被毁（id 为工事），idle 城池停产，resume 城池恢复 |

## 5. 界面路由

同盟入口 `main.panels.guild.open()`。未入盟用 `seek.gd` 寻盟、`profile.gd` 建盟。已入盟用 `guild.gd` 的固定五导航，一级切换共用一层窗口。军事三段各记滚动位置；打开二级整页后返回原页。各二级页由 `guild.pages.<文件名>.open()` 打开，天下大势仍由 `main.panels.trend.open()` 提供给全局入口。

| 原入口 | V1.3 入口与文件 |
|---|---|
| 首页 | 首页 `home`（`home.gd`） |
| 成员 | 成员 `people`（`people.gd`），成员详情及职位管理（`member.gd`） |
| 科技 | 发展 `grow`（`grow.gd`）→ 科技树、科技详情（`tech.gd`）；旧 `tech` 进发展 |
| 资源 | 发展 → 资源仓库、资源分配（`resources.gd`）；旧 `resources`／`warehouse` 直达仓库 |
| 领土、工事 | 军事 `arms` → 领土（`land.gd`）；旧 `land`／`build` 定位领土 |
| 城池 | 军事 → 城池（`cities.gd`）→ 城池详情（`town.gd`）；旧 `cities` 定位城池 |
| 战争、作战任务 | 军事 → 战争（`war.gd`）；旧 `war` 定位集结，`order` 定位作战任务 |
| 赛季 | 赛季 `season`（`season.gd`），首页赛季条可直切 |
| 公告、通知、战争通知、管理公告 | 首页公告行 → 同盟消息（`notice.gd`），按权限分栏并显示未读 |
| 全员邮件 | 成员 → 全员邮件（`mail.gd`），消息中心保留交叉入口 |
| 同盟任务、同盟商店、同盟狩猎、世界 BOSS | 首页六宫格（`tasks.gd`、`shop.gd`、`hunt.gd`、`boss.gd`）；地图可直开目标详情 |
| 同盟捐献 | 首页六宫格或发展快捷入口 → 同盟捐献（`donate.gd`），与科技捐献共用既有次数 |
| 贡献流水 | 发展 → 贡献流水（`purse.gd`）；商店保留交叉入口 |
| 同盟大事记、仓库流水 | 赛季或资料 → 同盟大事记；仓库 → 仓库流水（`logs.gd`） |
| 天下大势、天下大事、往届记录 | 赛季 → 天下大势（`trend.gd`）、天下大事（`chronicle.gd`）、历史赛季（`history.gd`） |
| 简介、创建时间、招募方式、编辑资料、退出同盟 | 首页旗帜或设置 → 同盟资料（`about.gd`）；编辑复用 `profile.gd`，末位成员退出时沿用原解散规则 |
| 升级 | 发展页顶部 |
| 招募设置、申请、邀请 | 成员 → 招募管理（`recruit.gd`）；资料页也可查看招募方式 |
| 互助 | 首页六宫格 → 同盟互助（`help.gd`）；城内施工建筑的「求助」气泡、鸿胪寺的「帮助」气泡（`city/city.gd`） |
| 同盟／战争聊天、私聊、地图分享 | 沿用全局聊天、玩家名片、分享与邮件入口；榜单及更多的天下大事转到同一页面 |

无窗口巡览使用 `res://dev/guild_smoke.tscn`。业务回包仅在测试场景中模拟。

## 6. V1.2 旧档迁移

- 盟勋（`items.honor`）：在盟者 1:1 并入可用余额，历史总值不变；不在盟者作废。
- 旧单项研究：在研的迁入并行表，筹备中的去掉，已捐之物保留；料已募齐而未开工的自动开工。
- `open:true`→自由加入，其余→达标申请加入；旧公告→一条置顶公告。
- 赛季：见第 2 节。迁移均可重复执行。
- 工具：`node scripts/prey.ts` 估算 BOSS 与狩猎强度，改数值后重跑。

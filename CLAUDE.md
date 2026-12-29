# 山河同契 · 改代码先看这里

Godot 4.7 客户端（`client/`）+ Node 26 / TypeScript 权威服务器（`server/`）。**按任务只读下表对应的几份文件**，不要通读全库；一行不够时再用 grep 顺着函数名找。

## 分区表

| 要改什么 | 客户端 `client/scripts/` | 服务器 `server/src/` | 数值与文案 `server/scripts/` | 测试 `server/test/` |
|---|---|---|---|---|
| 登录、注册、改名、设置 | `account/` | `account/` | | account, network |
| 城内建筑、升级、前置、加速令 | `city/city.gd` `building.gd` `haste.gd` | `city/economy.ts` | `catalog.ts` 建筑表 | city, progression |
| 太史院（书院） | `city/academy.gd` | `city/` | `civic.ts` `catalog.ts` 科技树 | city |
| 四营兵种、训练、晋升、伤兵、委任 | `city/corps.gd` `building.gd` 的 `post`；画像与甲色 `battle/crest.gd` | `city/corps.ts` `economy.ts` | `corps.ts`；平衡校验 `troops.ts` | corps |
| 武将、天赋、编队、装备、战力 | `heroes/` | `heroes/` | `heroes.ts` `tactics.ts` `gear.ts` `power.ts` | power |
| 招募与演出 | `recruit/` | `heroes/heroes.ts` | `pools.ts` | recruit |
| 大地图：绘制 | `world/map.gd` `terrain.gd` `host.gd` `aura.gd`；入画与地影 `shaders/environs.gdshaderinc` `prop` `footing` | | `terrain.ts`；城池图 `art/city3d/build.py`（Blender 底稿）`paint.py`（上画、去底） | |
| 大地图：点选、菜单、详情 | `world/world.gd` | | | |
| 资源点、野怪、落点间距 | `world/map.gd` 的 `roomy` | `world/nodes.ts` | `catalog.ts` | nodes |
| 行军、集结、攻城、侦察 | `world/world.gd` | `world/march.ts` `rally.ts` `combat.ts` `scout.ts` | `logistics.ts` | world, siege, field, logistics |
| 世界BOSS、同盟狩猎（时刻 `world/clock.ts`） | `alliance/boss.gd` `hunt.gd`；标记 `world/map.gd` | `world/boss.ts` `hunt.ts` | `alliance.ts` 的 `boss` `hunt`；强度估算 `prey.ts` | boss, hunt |
| 迁城、营寨、小地图 | `world/estate.gd` `atlas.gd` | `world/estate.ts` | | world |
| 战斗演算与战场画面 | `battle/` | `battle/battle.ts` | `grounds.ts` `balance.ts` | core, depth |
| 战役、远征、沙盘、剧情 | `campaign/` | `battle/campaign.ts` `lab.ts` | `story.ts` `lore.ts` | progression |
| 同盟（设计与协议 `docs/ALLIANCE.md`）、天下大势 | `alliance/`：外壳 `guild.gd`，五导航 `home.gd` `people.gd` `grow.gd` `arms.gd` `season.gd`，军事分 `land.gd` `cities.gd` `war.gd`，寻盟与建盟 `seek.gd` `profile.gd`，资料 `about.gd`，共用皮肤 `look.gd` `badge.gd`；二级页见界面路由 | `alliance/`：成员科技 `alliance.ts`，任务工事宣战 `war.ts`，城池 `town.ts`，领土 `land.ts`，权限贡献积分仓库 `ledger.ts`，流水大事记 `log.ts`，公告通知 `notice.ts`，贡献商店 `shop.ts`，继任 `succession.ts`，维护 `upkeep.ts`，农田 `farm.ts`，任务 `tasks.ts`，赛季 `league.ts`，加成 `perks.ts` | `alliance.ts`；工事器械 `extras.ts` | alliance, roles, shop, upkeep, social, siege, depth |
| 聊天、名片、邮件、战报 | `social/`；全员邮件 `alliance/mail.gd`，天下大事 `alliance/chronicle.gd` | `social/` | | social |
| 序章、新手引导（台词与配音 `opening/lines.gd`，第一章带路 `rebuild.gd`） | `opening/` `ui/guide.gd` | `city/economy.ts` 的 `city.repair` | `catalog.ts` 主线；画 `art/paint_opening.py`，音 `art/voice.py` | progression |
| 日常、签到、在线礼、活动 | `daily/` | `daily/` | `fest.ts` | fest |
| 行囊、商城、外观 | `shop/` | `shop/` | `items.ts` `mall.ts` | items, mall |
| 称号、头像框与外显管理 | `shop/mall.gd` `ui/ui.gd` `ui/hud.gd` `social/card.gd` `social/letters.gd` `alliance/people.gd` `alliance/boss.gd` | `alliance/cosmetics.ts` `alliance/league.ts` `world/boss.ts` `social/social.ts` `core/context.ts` `core/game.ts` | `alliance.ts` 的 `cosmetics`、`boss.titles`、`season.titles/personal` | boss, roles, regress, corps |
| 弹窗、页签、通用控件、顶底栏 | `ui/` | | | |
| 启动、联网、音效、语言 | `core/` | `core/` | `lang.ts` `phrases.ts` | ops |
| 时间倍率、日界、赛季 | | `core/pace.ts` `season.ts` | | pace |

- 客户端各面板由 `core/main.gd` 的 `PARTS`、`PAGES` 登记，别处以 `main.panels.<面板>` 取用；`ui/panels.gd` 只作转发。
- 服务器各区以 `core/context.ts`、`core/model.ts` 相通，请求在 `core/game.ts` 分发。
- 协议 `docs/PROTOCOL.md`，玩法 `docs/GDD.md`，上线 `docs/DEPLOY.md`：各按标题查，不必通读。

## 规矩

- **凡动界面，先读 `docs/UI.md`**（用户定的全局 UI/UX 规范）：一页只突出一件主要的事，低频操作收纳；要有真实反馈与动态；做完须实际运行、截图审查、修好再验，不得只凭编译通过就算完成。设计图是参考，可为更好的设计而改。
- `shared/`、`client/lang.json` 是生成物：改 `server/scripts/`，再 `cd server && node scripts/catalog.ts`。
- 只做中文：新增文案不必补英文，也不录英文配音（用户 2026-12-26 定）。旧有英文留着不维护。
- **版面不许跳动**：选中、加减、刷新都不能让别的控件挪位。随选择而变的详情放 `UI.foot()`；主要操作固定在页底，用 `UI.dock()`（主界面各屏用 `foot()`）；会迟到或时有时无的内容用 `UI.slot()` 占好高度；已选的条目留在原位做记号，不从列表里抽走。
- **不按某张图写死坐标**：施工用圆牌进度环表示，地图点选与描边按图块自身透明度计算，换皮肤无需另配。
- 新增一区或挪动文件时更新上表。
- 修过的零散缺陷在 `server/test/regress.test.ts` 留有防复发测试，新修的也加在这里。

## 检查

```bash
cd server && npm run typecheck && npm test
cd client && godot --headless res://dev/parse.tscn      # 逐个编译脚本，应得 PARSE OK
# 序章与第一章走一遍（服务器须 DEV=1）：--auto --opening --drive=<输出目录> [--from=city|--only=pro|--skip] [--lang=en]
# 寻盟与建盟巡览：node client/dev/seek.mjs 8798，再跑 --auto --seek --drive=<输出目录> --host=127.0.0.1:8798
godot --headless --path client res://dev/guild_smoke.tscn   # 五导航及二级页，应得 GUILD OK
# 同盟巡览截图：node client/dev/league.mjs 8799 起布景服，再跑 --auto --league [--more] --drive=<输出目录> --host=127.0.0.1:8799
godot --headless --path client res://dev/cosmetics.tscn  # PNG、透明中心、佩戴与留位，应得 COSMETICS OK
# 单看几页（@ 开头为详情与弹窗，见 look.gd）：--auto --look --pages=home,@town --drive=<输出目录>；普通成员视角给 league.mjs 加 --member
# 主要操作逐项真点并核对数字：--auto --flow，应得 FLOW OK（每次须重起 league.mjs）
# 城内互助气泡与武将排序：重起 league.mjs 后跑 --auto --pleas，应得 PLEAS OK
# BOSS 与狩猎巡览（含佩戴页、名片、聊天、成员、两榜及断线重发联调）：node client/dev/raid.mjs 8832，再跑 --auto --raid，余同上
# 大地图遮挡与入画巡查：--auto --clip --names=天衡,白马关,54:139:beta（城关名，或 q:r[:外观] 摆一座试城）
# 版面巡检与截图：先起开发服，再跑（--part=0/1/2 可并行）
godot --path client -- --auto --drive=<输出目录> --still --part=0 --host=127.0.0.1:8787
```

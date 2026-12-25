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
| 大地图：绘制 | `world/map.gd` `terrain.gd` `host.gd` `aura.gd` | | `terrain.ts` | |
| 大地图：点选、菜单、详情 | `world/world.gd` | | | |
| 资源点、野怪、落点间距 | `world/map.gd` 的 `roomy` | `world/nodes.ts` | `catalog.ts` | nodes |
| 行军、集结、攻城、侦察 | `world/world.gd` | `world/march.ts` `rally.ts` `combat.ts` `scout.ts` | `logistics.ts` | world, siege, field, logistics |
| 迁城、营寨、小地图 | `world/estate.gd` `atlas.gd` | `world/estate.ts` | | world |
| 战斗演算与战场画面 | `battle/` | `battle/battle.ts` | `grounds.ts` `balance.ts` | core, depth |
| 战役、远征、沙盘、剧情 | `campaign/` | `battle/campaign.ts` `lab.ts` | `story.ts` `lore.ts` | progression |
| 同盟、天下大势 | `alliance/` | `alliance/` | `extras.ts` | social, siege |
| 聊天、名片、邮件、战报 | `social/` | `social/` | | social |
| 序章、新手引导（台词与配音 `opening/lines.gd`，第一章带路 `rebuild.gd`） | `opening/` `ui/guide.gd` | `city/economy.ts` 的 `city.repair` | `catalog.ts` 主线；画 `art/paint_opening.py`，音 `art/voice.py` | progression |
| 日常、签到、在线礼、活动 | `daily/` | `daily/` | `fest.ts` | fest |
| 行囊、商城、外观 | `shop/` | `shop/` | `items.ts` `mall.ts` | items, mall |
| 弹窗、页签、通用控件、顶底栏 | `ui/` | | | |
| 启动、联网、音效、语言 | `core/` | `core/` | `lang.ts` `phrases.ts` | ops |
| 时间倍率、日界、赛季 | | `core/pace.ts` `season.ts` | | pace |

- 客户端各面板由 `core/main.gd` 的 `PARTS`、`PAGES` 登记，别处以 `main.panels.<面板>` 取用；`ui/panels.gd` 只作转发。
- 服务器各区以 `core/context.ts`、`core/model.ts` 相通，请求在 `core/game.ts` 分发。
- 协议 `docs/PROTOCOL.md`，玩法 `docs/GDD.md`，上线 `docs/DEPLOY.md`：各按标题查，不必通读。

## 规矩

- `shared/`、`client/lang.json` 是生成物：改 `server/scripts/`，再 `cd server && node scripts/catalog.ts`。
- 新增中文须在 `phrases.ts` 补英文；`node scripts/extract.ts` 列缺译。
- **版面不许跳动**：选中、加减、刷新都不能让别的控件挪位。随选择而变的详情放 `UI.foot()`；会迟到或时有时无的内容用 `UI.slot()` 占好高度；已选的条目留在原位做记号，不从列表里抽走。
- **不按某张图写死坐标**：施工用圆牌进度环表示，地图点选与描边按图块自身透明度计算，换皮肤无需另配。
- 新增一区或挪动文件时更新上表。

## 检查

```bash
cd server && npm run typecheck && npm test
cd client && godot --headless res://dev/parse.tscn      # 逐个编译脚本，应得 PARSE OK
# 序章与第一章走一遍（服务器须 DEV=1）：--auto --opening --drive=<输出目录> [--from=city|--only=pro|--skip] [--lang=en]
# 版面巡检与截图：先起开发服，再跑（--part=0/1/2 可并行）
godot --path client -- --auto --drive=<输出目录> --still --part=0 --host=127.0.0.1:8787
```

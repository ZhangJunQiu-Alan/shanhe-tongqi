# 山河同契

安卓竖屏多人 SLG：先经营一座城，再走向天下。三国人物与各国名将同台，养成为主，不卖数值。开发中。

| 目录 | 内容 |
|---|---|
| `client/` | Godot 4.7 客户端 |
| `server/` | Node + TypeScript 权威服务器（所有数值由服务器结算） |
| `native/` | 安卓离线提醒与打包脚本 |
| `shared/` | 游戏数据，由 `server/scripts/catalog.ts` 生成，请勿手改 |
| `art/` | 原画与贴图裁切脚本 |
| `docs/` | [策划案](docs/GDD.md) · [通信协议](docs/PROTOCOL.md) · [品质标准](docs/QUALITY.md) · [上线部署](docs/DEPLOY.md) · [隐私与条款](docs/PRIVACY.md) |
| `deploy/` | 服务器一键安装脚本 |

改代码先看 [CLAUDE.md](CLAUDE.md) 的分区表，只读与任务有关的几份文件。

## 运行
```bash
cd server && npm install
npm run dev      # 测试服：正常时间，开放试玩工具；TIME_SCALE=60 npm run dev 可加速调试
npm test         # 自动化测试
node scripts/load.ts 200 15   # 压力测试：人数 秒数
node scripts/gm.ts list       # 管理员：举报、禁言、改名
node scripts/extract.ts       # 列出缺英文的文字
godot --path ../client
bash ../native/apk.sh         # 打安卓包到 build/shanhe.apk，首次需联网
bash ../native/publish.sh     # 把安装包发布到 GitHub Releases，下载地址不变；先推送代码，再更新服务器
```
手机与电脑需在同一网络，登录页填写 `电脑IP:8787`。

## 版权
代码与美术保留所有权利，未授权不得商用或再分发。字体为 Noto CJK 与马善政楷书（均 SIL OFL 1.1，见 `client/fonts/`）。战场音效的实录素材均为 CC0，出处见 `art/audio_src/CREDITS.md`。

## 配乐音色

三首配乐与胜利、升级、奖励、升星、传奇登场、营建、出征、结算、神龙九条短音，由 OpenAI Sound（ChatGPT / Codex）按文字描述生成，经 `art/audio_gen.py` 剪辑、接环并对齐响度，内含听不见的人工智能水印。其余界面音效由 `art/audio.py` 合成。旧版自作曲的曲谱仍在 `art/score.py`，重跑它或 `art/audio.py` 会盖掉新音频。

名将语音由本机运行的 [Qwen3-TTS](https://github.com/QwenLM/Qwen3-TTS)（Apache 2.0）合成，见 `art/voice.py`；声线全部虚构，不模仿任何真人，游戏设置里已注明为人工智能合成。

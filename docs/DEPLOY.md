# 上线部署

## 现用：腾讯云（试玩服）
面向海外的事暂不考虑，先用已有的腾讯云轻量服务器（广州，4 核 4 GB，Ubuntu 24.04）。没有域名，用 IP 加 80 端口直连，未加密。

```bash
bash deploy/push.sh ubuntu@地址        # 推送当前提交；重复执行即为更新，更新前自动备份
```
- 只推已提交的版本。程序在 `/srv/slg`（上一版留在 `/srv/slg.old`），存档在 `/var/lib/slg`，每小时备份到 `/var/backups/slg`，留 48 份。
- 首次使用前，须在 `/opt/node26` 放好 Node 26。
- 默认正常时间（1 倍）。改变倍率时，老区的工期、行军与赛季进度按剩余量换算，见 `server/src/core/pace.ts`。测试接口始终关闭。
- 客户端：把 `地址:80` 写进 `client/server.txt` 再打包。

以下是以后换到有域名的新机器时的做法。

首选 Oracle Cloud Always Free 的 Ampere A1（目前为 2 核 12 GB，长期免费）。服务器是单进程加一个 SQLite 文件，这个规格绰绰有余。

## 需要本人做的
1. 在 oracle.com/cloud/free 注册，需验证手机与信用卡（不扣费）。主区域选定后不能改：面向东南亚选新加坡，面向欧美选阿什本或法兰克福。
2. 建一台 VM.Standard.A1.Flex，2 核 12 GB，Ubuntu 24.04，下载私钥。
3. 在该实例的安全列表里放行 TCP 80、443。
4. 准备一个域名，A 记录指向实例公网 IP。没有域名可先用免费的 DuckDNS。

## 一键安装与更新
```bash
curl -fsSLO https://raw.githubusercontent.com/ZhangJunQiu-Alan/shanhe-tongqi/main/deploy/setup.sh
sudo bash setup.sh game.example.com   # 重复执行即为更新，更新前自动备份
```
脚本装好 Node、Caddy（自动申请 HTTPS 证书）、游戏服务与每小时备份。

## 客户端
把 `https://game.example.com` 写进 `client/server.txt` 再运行 `bash native/apk.sh` 导出安装包，玩家便无须填写地址。

## 发新版
1. 改 `client/project.godot` 的 `config/version`（形如 1.2.3），再运行 `bash native/apk.sh`；版本名与版本码由它写进 `client/export_presets.cfg`，一并提交。版本倒退会停下不打。
2. 包发出去之后，再改服务器上的 `data/release.json`（腾讯云为 `/var/lib/slg/release.json`），存盘即生效，不必重启。只写要改的几项，其余取自 `server/release.json`：
```bash
echo '{"latest":"0.3.0","min":"0.2.0","url":"","notes":{"zh":"更新说明","en":"What is new"}}' | sudo -u slg tee /var/lib/slg/release.json
```
- `min` 是仍可进入的最低版，低于它的会被拦下，只在旧包确已不能用时才提高。`url` 留空则提示玩家向发包人索取。
- 填错的项按没填处理，不会把人拦在门外。0.1.0 的旧包不会查询版本，须另行通知更换。

## 日常
| 事项 | 命令 |
|---|---|
| 状态与日志 | `systemctl status slg`、`journalctl -u slg -f` |
| 立即备份 | `sudo systemctl start slg-backup` |
| 恢复备份 | `sudo systemctl stop slg`，删去 `data/game.sqlite-wal` 与 `-shm`，把备份拷回 `data/game.sqlite` 并改属主为 slg，再启动 |
| 举报与禁言 | `cd /srv/slg/server && sudo -u slg node scripts/gm.ts list` |
| 留存与漏斗 | `cd /srv/slg/server && sudo -u slg node scripts/gm.ts stats 14` |
| 错误与闪退 | 同上，`scripts/gm.ts crashes`；看某一类的堆栈：`crashes 特征` |

腾讯云上的 Node 不在默认路径，上面的 `node` 须写作 `/opt/node26/bin/node`。统计与上报只存在存档里，不对公网开放查看。

备份与服务器在同一块盘上，应再定期拉一份到别处：`scp 'ubuntu@地址:/var/backups/slg/*' .`

## 注意
- Oracle 会回收长期空闲的免费实例。七日内 CPU、网络、内存都低于两成才算空闲；升级为按量付费账号后不会被回收，免费额度内仍不收费。
- 正式服不要设 `DEV=1`，`TIME_SCALE` 保持 1。

## 安装包下载
- 游戏服务器自带下载页 `/` 与安装包 `/shanhe.apk`（`server/src/core/download.ts`），支持断点续传。`bash native/publish.sh` 上传到 `/var/lib/slg/download/`，核对无误后换上；不再发布到 GitHub Releases。
- 所有下载合计限速 1.2 MB/s，给游戏留出余量。服务器总出口约 1.5 MB/s，同时下载的人多时会变慢。
- 要更快：另购一台大带宽轻量服务器专放安装包，或用对象存储加 CDN（须有已备案的自定义域名，存储桶默认域名不许下载 apk）。换地址只需改 `server/release.json` 的 `url`。
- 图片以高质量有损格式打包（遮罩、地形权重、界面件除外）；标题字体为子集，新增文案后运行 `art/title_font.sh`。

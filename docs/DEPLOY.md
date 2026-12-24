# 上线部署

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

## 日常
| 事项 | 命令 |
|---|---|
| 状态与日志 | `systemctl status slg`、`journalctl -u slg -f` |
| 立即备份 | `sudo systemctl start slg-backup` |
| 恢复备份 | `sudo systemctl stop slg`，删去 `data/game.sqlite-wal` 与 `-shm`，把备份拷回 `data/game.sqlite` 并改属主为 slg，再启动 |
| 举报与禁言 | `cd /srv/slg/server && sudo -u slg node scripts/gm.ts list` |

备份与服务器在同一块盘上，应再定期拉一份到别处：`scp 'ubuntu@地址:/var/backups/slg/*' .`

## 注意
- Oracle 会回收长期空闲的免费实例。七日内 CPU、网络、内存都低于两成才算空闲；升级为按量付费账号后不会被回收，免费额度内仍不收费。
- 正式服不要设 `DEV=1` 与 `TIME_SCALE`。

#!/usr/bin/env bash
# 从本机把已提交的版本推到一台没有域名的 Ubuntu 服务器（现用腾讯云），重复执行即为更新。
# 用法：bash deploy/push.sh ubuntu@地址 [私钥] [版本]；时间倍率用 TIME_SCALE=60 指定，默认 60（试玩）。
set -euo pipefail
cd "$(dirname "$0")/.."
host=${1:?请给出 用户@地址}; key=${2:-$HOME/.ssh/lumina_tencent_ed25519}; rev=${3:-HEAD}; scale=${TIME_SCALE:-60}
[[ $scale =~ ^[0-9]+$ ]] || { echo TIME_SCALE 须为整数; exit 1; }
ssh=(ssh -i "$key" -o IdentitiesOnly=yes -o BatchMode=yes "$host")
git archive --format=tar.gz "$rev" server shared deploy | "${ssh[@]}" 'cat > /tmp/slg.tgz'
"${ssh[@]}" bash -s "$scale" "$(git rev-parse --short "$rev")" <<'R'
set -euo pipefail
scale=$1; rev=$2; node=/opt/node26/bin
[ -x $node/node ] || { echo "缺少 $node/node（需 Node 26）"; exit 1; }
id slg >/dev/null 2>&1 || sudo useradd --system --home /srv/slg --shell /usr/sbin/nologin slg
# 新版本先在旁边装好依赖，再停服切换
new=/srv/slg.new; sudo rm -rf $new; sudo install -d -o "$USER" $new
tar -xzf /tmp/slg.tgz -C $new; rm /tmp/slg.tgz; echo "$rev" > $new/REVISION
(cd $new/server && PATH=$node:$PATH npm ci --omit=dev --no-audit --no-fund)
sudo install -d -o slg -g slg -m 700 /var/backups/slg /var/lib/slg
ln -s /var/lib/slg $new/server/data
sudo chown -R root:root $new
sudo install -m 644 $new/deploy/slg.service $new/deploy/slg-backup.service $new/deploy/slg-backup.timer /etc/systemd/system/
sudo mkdir -p /etc/systemd/system/slg.service.d /etc/systemd/system/slg-backup.service.d
sudo tee /etc/systemd/system/slg.service.d/direct.conf >/dev/null <<C
[Service]
Environment=HOST=0.0.0.0 PORT=80 PROXY=0 TIME_SCALE=$scale
ExecStart=
ExecStart=$node/node src/main.ts
AmbientCapabilities=CAP_NET_BIND_SERVICE
ReadWritePaths=
ReadWritePaths=/var/lib/slg
C
sudo tee /etc/systemd/system/slg-backup.service.d/direct.conf >/dev/null <<C
[Service]
ExecStart=
ExecStart=$node/node scripts/backup.ts /var/backups/slg 48
C
sudo systemctl daemon-reload
if [ -d /srv/slg ]; then sudo systemctl start slg-backup.service; sudo systemctl stop slg; sudo rm -rf /srv/slg.old; sudo mv /srv/slg /srv/slg.old; fi
sudo mv $new /srv/slg
sudo ufw allow 80/tcp >/dev/null
sudo systemctl enable -q slg slg-backup.timer
sudo systemctl start slg-backup.timer; sudo systemctl restart slg
for i in $(seq 1 20); do curl -fsS http://127.0.0.1/health && exit 0; sleep 1; done
sudo journalctl -u slg -n 30 --no-pager; exit 1
R
echo

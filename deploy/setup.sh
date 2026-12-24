#!/usr/bin/env bash
# 在一台全新的 Ubuntu 24.04（ARM 或 x86 均可）上部署或更新服务器。
# 用法：sudo bash setup.sh game.example.com
set -euo pipefail
domain=${1:?请给出域名，例如 game.example.com}
repo=https://github.com/ZhangJunQiu-Alan/shanhe-tongqi.git
[ "$(id -u)" = 0 ] || { echo 请用 sudo 运行; exit 1; }

apt-get update -q
apt-get install -yq git curl gnupg iptables-persistent debian-keyring debian-archive-keyring apt-transport-https
if ! command -v node >/dev/null || [ "$(node -p 'process.versions.node.split(".")[0]')" -lt 26 ]; then
  curl -fsSL https://deb.nodesource.com/setup_26.x | bash -
  apt-get install -yq nodejs
fi
if ! command -v caddy >/dev/null; then
  curl -fsSL https://dl.cloudsmith.io/public/caddy/stable/gpg.key | gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
  curl -fsSL https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt > /etc/apt/sources.list.d/caddy-stable.list
  apt-get update -q && apt-get install -yq caddy
fi

id slg >/dev/null 2>&1 || useradd --system --home /srv/slg --shell /usr/sbin/nologin slg
if [ -d /srv/slg/.git ]; then
  systemctl start slg-backup.service || true # 更新前先留一份存档
  git -C /srv/slg pull --ff-only
else
  git clone --depth 1 --filter=blob:none --sparse "$repo" /srv/slg
  git -C /srv/slg sparse-checkout set server shared deploy
fi
(cd /srv/slg/server && npm ci --omit=dev)
install -d -o slg -g slg -m 700 /srv/slg/server/data /var/backups/slg

install -m 644 /srv/slg/deploy/slg.service /srv/slg/deploy/slg-backup.service /srv/slg/deploy/slg-backup.timer /etc/systemd/system/
sed "s/{{DOMAIN}}/$domain/" /srv/slg/deploy/Caddyfile > /etc/caddy/Caddyfile

# Oracle 的 Ubuntu 镜像自带一条拒绝规则，须把 80、443 放在它前面
for port in 80 443; do
  iptables -C INPUT -p tcp --dport $port -j ACCEPT 2>/dev/null || iptables -I INPUT 1 -p tcp --dport $port -j ACCEPT
done
netfilter-persistent save

systemctl daemon-reload
systemctl enable --now slg-backup.timer
systemctl enable slg && systemctl restart slg
systemctl reload-or-restart caddy
for i in $(seq 1 20); do curl -fsS http://127.0.0.1:8787/health && break; sleep 1; done
echo; echo "本机已就绪。请从外面访问 https://$domain/health 确认。"

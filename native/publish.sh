#!/bin/bash
# 把 build/shanhe.apk 传到试玩服，供国内直接下载；先打包，再运行，重复执行即替换旧包。
# 用法：bash native/publish.sh [ubuntu@地址] [私钥]    下载页 http://<地址>/ ，安装包 http://<地址>/shanhe.apk
set -euo pipefail
cd "$(dirname "$0")/.."
apk=build/shanhe.apk; host=${1:-ubuntu@1.12.208.242}; key=${2:-$HOME/.ssh/lumina_tencent_ed25519}
v=$(sed -nE 's/^config\/version="(.*)"$/\1/p' client/project.godot)
tool=$(ls -d "$HOME"/Library/Android/sdk/build-tools/* | sort -V | tail -1)
"$tool/aapt" dump badging $apk | grep -q "versionName='$v'" || { echo "安装包不是 $v 版，请先运行 native/apk.sh"; exit 1; }
"$tool/apksigner" verify $apk || { echo 安装包签名有误; exit 1; }
python3 -c "import json,sys;sys.exit(json.load(open('server/release.json'))['latest']!='$v')" || { echo "server/release.json 的 latest 与安装包版本不一致"; exit 1; }
sum=$(shasum -a 256 $apk | cut -d' ' -f1); ssh="ssh -i $key -o IdentitiesOnly=yes -o BatchMode=yes"
# 断线可续传；传完核对无误才换上，下载中的人不受影响
rsync --partial --inplace -e "$ssh" $apk "$host:shanhe.apk.part"
$ssh "$host" "set -e; echo '$sum  shanhe.apk.part' | sha256sum -c --quiet; d=/var/lib/slg/download; sudo install -d -o slg -g slg -m 755 \$d
sudo install -o slg -g slg -m 644 shanhe.apk.part \$d/new.apk; sudo mv \$d/new.apk \$d/shanhe.apk; rm shanhe.apk.part"
size=$(curl -fsSI "http://${host#*@}/shanhe.apk" | tr -d '\r' | awk 'tolower($1)=="content-length:"{print $2}')
[ "$size" = "$(stat -f %z $apk)" ] || { echo "服务器上的安装包大小不对（$size）"; exit 1; }
echo "http://${host#*@}/"

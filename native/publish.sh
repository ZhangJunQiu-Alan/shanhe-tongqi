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
# 跨境线路单条连接只有几十 KB/s，切成小块十二路并行传；断了重跑，已传好的块不再传
parts=build/parts; rm -rf $parts; mkdir -p $parts; split -b 2m $apk $parts/p.
(cd $parts && shasum -a 256 p.*) > build/parts.sum
$ssh "$host" "mkdir -p apk.$sum"
push() {
	for try in 1 2 3 4 5 6; do
		$ssh -o ConnectTimeout=20 -o ServerAliveInterval=10 -o ServerAliveCountMax=3 "$host" "cat > apk.$sum/$1.tmp && [ \$(stat -c %s apk.$sum/$1.tmp) = $(stat -f %z $parts/$1) ] && mv apk.$sum/$1.tmp apk.$sum/$1" < $parts/$1 2>/dev/null && return
		sleep $((RANDOM % 4 + 1))
	done
	echo "$1 未传成"; return 1
}
export -f push; export ssh host sum parts
have=$($ssh "$host" "ls apk.$sum")
{ (cd $parts && ls) | grep -vxF "${have:-无}" || true; } | xargs -P 12 -I{} bash -c 'push {}'
$ssh "$host" "cd apk.$sum && sha256sum -c --quiet" < build/parts.sum
# 核对无误才换上；正在下载的人读的是旧文件，不受影响
$ssh "$host" "set -e; cat apk.$sum/p.?? > shanhe.apk.part; echo '$sum  shanhe.apk.part' | sha256sum -c --quiet; d=/var/lib/slg/download; sudo install -d -o slg -g slg -m 755 \$d
sudo install -o slg -g slg -m 644 shanhe.apk.part \$d/new.apk; sudo mv \$d/new.apk \$d/shanhe.apk; rm -r shanhe.apk.part apk.$sum"
rm -rf $parts build/parts.sum
size=$(curl -fsSI "http://${host#*@}/shanhe.apk" | tr -d '\r' | awk 'tolower($1)=="content-length:"{print $2}')
[ "$size" = "$(stat -f %z $apk)" ] || { echo "服务器上的安装包大小不对（$size）"; exit 1; }
echo "http://${host#*@}/"

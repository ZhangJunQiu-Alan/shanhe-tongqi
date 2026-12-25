#!/bin/bash
# 把 build/shanhe.apk 发布到 GitHub Releases，供人下载。先打包、推送代码，再运行；同一版本重复执行即替换旧包。
# 用法：bash native/publish.sh    下载地址恒为 <仓库>/releases/latest/download/shanhe.apk
set -euo pipefail
cd "$(dirname "$0")/.."
apk=build/shanhe.apk; repo=$(git remote get-url origin | sed -E 's#.*github.com[:/]##; s#\.git$##')
v=$(sed -nE 's/^config\/version="(.*)"$/\1/p' client/project.godot); rev=$(git rev-parse HEAD)
export GH_TOKEN=${GH_TOKEN:-$(gh auth token --user "${repo%%/*}")}
tool=$(ls -d "$HOME"/Library/Android/sdk/build-tools/* | sort -V | tail -1)
"$tool/aapt" dump badging $apk | grep -q "versionName='$v'" || { echo "安装包不是 $v 版，请先运行 native/apk.sh"; exit 1; }
"$tool/apksigner" verify $apk || { echo 安装包签名有误; exit 1; }
gh api "repos/$repo/commits/$rev" --silent || { echo 当前提交尚未推送; exit 1; }
notes=$(python3 - "$v" "$(shasum -a 256 $apk | cut -d' ' -f1)" <<'P'
import json, sys
r = json.load(open("server/release.json", encoding="utf8"))
if r["latest"] != sys.argv[1]:
    sys.exit("server/release.json 的 latest 与安装包版本不一致")
print(f"""{r['notes']['zh']}

{r['notes']['en']}

安卓 arm64 手机：下载 shanhe.apk，允许浏览器安装未知应用；已装旧版的直接覆盖安装。
Android arm64: download shanhe.apk and allow installs from your browser. Install over the old version to update.

SHA-256: `{sys.argv[2]}`""")
P
)
if gh release view "v$v" -R "$repo" >/dev/null 2>&1; then
	gh release upload "v$v" $apk -R "$repo" --clobber
	gh release edit "v$v" -R "$repo" --notes "$notes" --latest
else
	gh release create "v$v" $apk -R "$repo" --target "$rev" --title "山河同契 $v" --notes "$notes" --latest
fi
echo "https://github.com/$repo/releases/latest/download/shanhe.apk"

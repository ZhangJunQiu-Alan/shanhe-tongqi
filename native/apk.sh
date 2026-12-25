#!/bin/bash
# 打安卓包。首次运行需联网取得 Godot 的 Gradle 工程（约 200 MB）。
set -euo pipefail
cd "$(dirname "$0")/.."
[ -s client/server.txt ] || { echo "缺少 client/server.txt（默认服务器地址），装上会连不到试玩服"; exit 1; }
V=$(godot --version | cut -d. -f1-4); V=${V%.official*}
SRC=build/android_source_$V.zip; T=client/android/build
if [ ! -f "$SRC" ]; then
	mkdir -p build
	N=${V%.stable}
	python3 native/template.py "https://github.com/godotengine/godot/releases/download/$N-stable/Godot_v$N-stable_export_templates.tpz" "$SRC"
fi
if [ "$(cat client/android/.build_version 2>/dev/null)" != "$V" ]; then
	mkdir -p $T && unzip -qo "$SRC" -d $T && chmod +x $T/gradlew && touch $T/.gdignore
	printf %s "$V" > client/android/.build_version
fi
mkdir -p $T/src/main/java/com/shanhe/tongqi $T/res/drawable
cp native/Herald.java $T/src/main/java/com/shanhe/tongqi/
cp native/herald.xml $T/res/drawable/
python3 - $T/src/main/AndroidManifest.xml <<'P'
import sys
p=sys.argv[1];s=open(p).read()
if 'Herald' not in s:
    s=s.replace('    <application\n','''    <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />

    <application
        android:usesCleartextTraffic="true"
''',1).replace('    </application>','''        <service
            android:name="com.shanhe.tongqi.Herald"
            android:permission="android.permission.BIND_JOB_SERVICE"
            android:exported="false" />
        <receiver
            android:name="com.shanhe.tongqi.Herald$Bell"
            android:exported="false" />
    </application>''',1)
    open(p,'w').write(s)
P
python3 native/version.py
(cd client && godot --headless --path . --export-${1:-debug} Android ../build/shanhe.apk)

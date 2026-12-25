# 把 client/project.godot 的版本号写进安卓导出预设：版本名照抄，版本码由其推得，只增不减。
# 用法：python3 native/version.py [project.godot] [export_presets.cfg]
import re, sys
project, preset = (sys.argv[1:] + ["client/project.godot", "client/export_presets.cfg"][len(sys.argv) - 1:])[:2]
m = re.search(r'^config/version="(\d+)\.(\d+)\.(\d+)"$', open(project, encoding="utf8").read(), re.M)
if not m or int(m[2]) > 999 or int(m[3]) > 999:
    sys.exit("client/project.godot 的 config/version 须形如 1.2.3")
name, code = ".".join(m.groups()), int(m[1]) * 1000000 + int(m[2]) * 1000 + int(m[3])
s = open(preset, encoding="utf8").read()
old = int(re.search(r"^version/code=(\d+)$", s, re.M)[1])
if code < old:
    sys.exit(f"版本 {name}（{code}）比上次打包的（{old}）还旧，手机会拒绝覆盖安装")
s = re.sub(r"^version/code=\d+$", f"version/code={code}", s, flags=re.M)
s = re.sub(r'^version/name=".*"$', f'version/name="{name}"', s, flags=re.M)
open(preset, "w", encoding="utf8").write(s)
print(f"版本 {name}，版本码 {code}")

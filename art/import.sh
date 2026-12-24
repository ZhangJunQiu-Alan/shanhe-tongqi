#!/bin/bash
# 导入贴图；为会缩小显示的图开启 mipmap，避免闪烁和锯齿
cd "$(dirname "$0")/../client"
godot --headless --import 2>&1 | grep -E "ERROR|Parse" | head
if grep -lq "mipmaps/generate=false" art/{masks,map,icons,heroes,battle,gear,techs,troops,orn,posters}/*.import; then
  sed -i '' 's/mipmaps\/generate=false/mipmaps\/generate=true/' art/{masks,map,icons,heroes,battle,gear,techs,troops,orn,posters}/*.import
  godot --headless --import 2>&1 | grep -E "ERROR|Parse" | head
fi

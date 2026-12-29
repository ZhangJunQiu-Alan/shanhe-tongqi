#!/bin/bash
# 导入贴图；为会缩小显示的图开启 mipmap，避免闪烁和锯齿
cd "$(dirname "$0")/../client"
godot --headless --import 2>&1 | grep -E "ERROR|Parse" | head
if grep -lq "mipmaps/generate=false" art/{masks,map,map2,nav,icons,heroes,heroes_s,battle,gear,items,techs,troops,corps,orn,posters}/*.import art/terrain/*.jpg.import; then
  sed -i '' 's/mipmaps\/generate=false/mipmaps\/generate=true/' art/{masks,map,map2,nav,icons,heroes,heroes_s,battle,gear,items,techs,troops,corps,orn,posters}/*.import art/terrain/*.jpg.import
  godot --headless --import 2>&1 | grep -E "ERROR|Parse" | head
fi
# 地貌分布图的透明通道存的是数值，不许按透明边修补颜色
if grep -q "fix_alpha_border=true" art/terrain/*.png.import; then
  sed -i '' 's/process\/fix_alpha_border=true/process\/fix_alpha_border=false/' art/terrain/*.png.import
  godot --headless --import 2>&1 | grep -E "ERROR|Parse" | head
fi
# 照片类原图本就是 JPEG，按有损存放，免得安装包虚胖
if grep -q "compress/mode=0" art/{heroes,heroes_s,posters,scenes}/*.jpg.import; then
  sed -i '' 's/compress\/mode=0/compress\/mode=1/; s/compress\/lossy_quality=.*/compress\/lossy_quality=0.92/' art/{heroes,heroes_s,posters,scenes}/*.jpg.import
  godot --headless --import 2>&1 | grep -E "ERROR|Parse" | head
fi
# 兵种画像幅大张多，也按有损存放
if grep -q "compress/mode=0" art/corps/*.png.import; then
  sed -i '' 's/compress\/mode=0/compress\/mode=1/; s/compress\/lossy_quality=.*/compress\/lossy_quality=0.9/' art/corps/*.png.import
  godot --headless --import 2>&1 | grep -E "ERROR|Parse" | head
fi
# 舆图合图与云影也要缩小显示；分布图则不可
if grep -q "mipmaps/generate=false" art/terrain/{land,cloud}.png.import; then
  sed -i '' 's/mipmaps\/generate=false/mipmaps\/generate=true/' art/terrain/{land,cloud}.png.import
  godot --headless --import 2>&1 | grep -E "ERROR|Parse" | head
fi
if grep -q "mipmaps/generate=false" art/fx/aura.png.import; then
  sed -i '' 's/mipmaps\/generate=false/mipmaps\/generate=true/' art/fx/aura.png.import
  godot --headless --import 2>&1 | grep -E "ERROR|Parse" | head
fi
# 序章的画景与前景同按有损存放；手指图要缩小显示
if grep -q "compress/mode=0" art/opening/*.import; then
  sed -i '' 's/compress\/mode=0/compress\/mode=1/; s/compress\/lossy_quality=.*/compress\/lossy_quality=0.9/' art/opening/*.import
  sed -i '' 's/mipmaps\/generate=false/mipmaps\/generate=true/' art/opening/hand.png.import
  godot --headless --import 2>&1 | grep -E "ERROR|Parse" | head
fi

#!/bin/bash
# 书法字体子集：保留现有字，补上参数里的新字。用法：art/brush_font.sh 新字…
cd "$(dirname "$0")/.."
old=$(/opt/anaconda3/bin/python3 -c "from fontTools.ttLib import TTFont;print(''.join(map(chr,TTFont('client/fonts/brush.ttf').getBestCmap())))")
pyftsubset art/MaShanZheng-Regular.ttf --text="$old$*" --output-file=client/fonts/brush.ttf

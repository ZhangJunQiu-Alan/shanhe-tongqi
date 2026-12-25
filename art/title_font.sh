#!/bin/bash
# 标题字体子集：国标一二级汉字，加上游戏文案里出现的全部字符；此外的生僻字由正文字体补上。新增文案后重跑即可。
set -euo pipefail
cd "$(dirname "$0")/.."
python3 - > build/title_chars.txt <<'P'
import glob
s=set(map(chr,[*range(0x20,0x250),*range(0x2000,0x2070),*range(0x2190,0x21ff),*range(0x3000,0x3040),*range(0xff00,0xfff0)]))|set('★☆●○■□▲▼◆◇×·…—＋－')
for a in range(0xb0,0xf8):
    for b in range(0xa1,0xff):
        try:s.add(bytes([a,b]).decode('gb2312'))
        except UnicodeDecodeError:pass
for f in glob.glob('client/scripts/**/*.gd',recursive=True)+glob.glob('shared/**/*.json',recursive=True)+['client/lang.json']:s|=set(open(f,encoding='utf8').read())
print(''.join(sorted(c for c in s if c.isprintable())),end='')
P
pyftsubset art/NotoSerifSC-Bold.otf --text-file=build/title_chars.txt --layout-features='*' --output-file=client/fonts/title.otf

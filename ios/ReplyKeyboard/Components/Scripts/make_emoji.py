"""emoji-test.txt를 이모지 패널의 목록(emoji.txt)으로 바꿉니다.

https://www.unicode.org/Public/emoji/latest/emoji-test.txt 를 내려받아 실행합니다.
    python3 make_emoji.py emoji-test.txt > ../Sources/ReplyKeyboardUI/Resources/emoji.txt

한 줄이 한 카테고리이고 순서는 EmojiCategory와 같습니다. iOS 15.0에 없거나 기기 지역에 따라
빠지는 이모지에는 앞에 +를 붙입니다.
"""

import re
import sys

CATEGORIES = [
    ["Smileys & Emotion", "People & Body"],
    ["Animals & Nature"],
    ["Food & Drink"],
    ["Activities"],
    ["Travel & Places"],
    ["Objects"],
    ["Symbols"],
    ["Flags"],
]
IOS_15_EMOJI = 13.1
REGIONAL = {"\U0001F1F9\U0001F1FC"}  # 일부 지역에서 판매한 iPhone에 없는 국기
SKIN_TONES = range(0x1F3FB, 0x1F400)

groups = {}
with open(sys.argv[1], encoding="utf-8") as source:
    for line in source:
        if line.startswith("# group:"):
            group = groups.setdefault(line.split(":", 1)[1].strip(), [])
        match = re.match(r"([0-9A-F ]+); fully-qualified .* E(\d+\.\d+) ", line)
        if not match:
            continue
        codes = [int(code, 16) for code in match[1].split()]
        if any(code in SKIN_TONES for code in codes):
            continue
        emoji = "".join(map(chr, codes))
        needs_check = float(match[2]) > IOS_15_EMOJI or emoji in REGIONAL
        group.append("+" * needs_check + emoji)

for names in CATEGORIES:
    print(*(emoji for name in names for emoji in groups[name]))

"""이모지 패널의 목록(emoji.txt)에 emoji-test.txt의 새 이모지를 넣습니다.

https://www.unicode.org/Public/emoji/latest/emoji-test.txt 를 내려받아 실행합니다.
    python3 make_emoji.py emoji-test.txt ../Sources/ReplyKeyboardUI/Resources/emoji.txt

한 줄이 한 카테고리이고 순서는 EmojiCategory와 같습니다. 카테고리와 순서는 iOS 27 기본 이모지
자판을 따른 것이라 유니코드 순서와 다릅니다. 이미 있는 이모지는 자리를 그대로 두고, 새 이모지는
유니코드 순서에서 바로 앞에 있는 이모지 뒤에 넣습니다. 넣은 이모지를 출력하니 기본 자판과 비교해
자리를 고칩니다. iOS 15.0에 없거나 기기 지역에 따라 빠지는 이모지에는 앞에 +를 붙입니다.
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

with open(sys.argv[2], encoding="utf-8") as current:
    lines = [[item.lstrip("+") for item in line.split()] for line in current]
placed = {emoji for line in lines for emoji in line}
marked = {}
for line, names in zip(lines, CATEGORIES):
    after = 0
    for item in (item for name in names for item in groups[name]):
        emoji = item.lstrip("+")
        marked[emoji] = item
        if emoji in line:
            after = line.index(emoji) + 1
        elif emoji not in placed:
            line.insert(after, emoji)
            after += 1
            print(emoji)

with open(sys.argv[2], "w", encoding="utf-8") as output:
    for line in lines:
        print(*(marked[emoji] for emoji in line), file=output)

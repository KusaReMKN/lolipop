#! /usr/bin/env python3
"""base64 バックエンドのデモ動画を作る。"""
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import ImageDraw
import common as C

WORK = sys.argv[1]
F = json.load(open(os.path.join(WORK, "facts.json")))["small"]
ARMOR = F["armor"]

TOP    = (44, 112, 1192, 236)
BOTTOM = (44, 444, 1192, 236)
GAPY   = 396


def colour(line):
    if line.startswith("-----"):
        return C.AMBER
    if line.startswith("V="):
        return C.DIM
    return C.FG


def frame(top_rows, bottom_rows, mail=None, caption=""):
    img = C.canvas()
    d = ImageDraw.Draw(img)
    C.header(d, "LoLLIPoP — 郵便物に印刷したテキストで IP パケットを運ぶ",
             "%d バイトの ICMP echo request を base64 バックエンドで送る" % F["bytes"])
    C.panel(d, TOP, "送信側  192.0.2.1   lollipop send", C.BLUE)
    C.panel(d, BOTTOM, "受信側  192.0.2.2   lollipop recv", C.GREEN)
    C.lines(d, TOP, list(top_rows), size=15, lh=23)
    C.lines(d, BOTTOM, list(bottom_rows), size=15, lh=23)
    if mail is not None:
        C.envelope(d, 180 + int(900 * mail), GAPY)
        d.text((60, GAPY - 14), "郵便", font=C.jp(20), fill=C.AMBER)
    if caption:
        d.text((44, 690), caption, font=C.jp(16), fill=C.DIM)
    return img


m = C.Movie(os.path.join(WORK, "frames-base64"))

top = [("$ lollipop send %s" % F["ident"], C.FG)]
bottom = [("$ lollipop recv", C.FG)]
m.add(frame(top, bottom, caption="送信待ちのパケットを取り出す"), 1.6)

for line in ARMOR:
    top = top + [(line, colour(line))]
    m.add(frame(top, bottom, caption="ASCII armor に変換して標準出力へ"), 0.45)

m.add(frame(top, bottom,
            caption="この %d 行を郵便物に印刷して投函する" % len(ARMOR)), 1.4)

for k in range(14):
    m.add(frame(top, bottom, mail=k / 13.0, caption="郵便として運ぶ（数日）"), 0.12)

for line in ARMOR:
    bottom = bottom + [(line, colour(line))]
    m.add(frame(top, bottom, caption="届いた郵便物から書き写す"), 0.35)

bottom = bottom + [
    ("", C.FG),
    ("armor: V=1 L=%d C=%d" % (F["length"], F["crc"]), C.DIM),
    ("armor: CRC 照合 OK", C.GREEN),
    ("→ post0 へ入力しました", C.GREEN),
]
m.add(frame(top, bottom,
            caption="長さと CRC が一致した。転記ミスがあればここで判る"), 3.0)

m.encode(os.path.join(WORK, "lollipop-base64.mp4"),
         gif=os.path.join(WORK, "lollipop-base64.gif"))
print("base64:", m.n, "frames")

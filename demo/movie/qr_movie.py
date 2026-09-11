#! /usr/bin/env python3
"""qr バックエンドのデモ動画を作る。"""
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw
import common as C

WORK = sys.argv[1]
F = json.load(open(os.path.join(WORK, "facts.json")))["large"]
SYMS, HEADS = F["symbols"], F["heads"]
N = len(SYMS)

LEFT  = (44, 120, 580, 560)
RIGHT = (656, 120, 580, 560)


def frame(sym=None, caption="", left_rows=(), right_rows=(), done=0):
    img = C.canvas()
    d = ImageDraw.Draw(img)
    C.header(d, "LoLLIPoP — QR コードで IP パケットを運ぶ",
             "%d バイトの ICMP echo request を %d 枚の QR コードに分けて送る"
             % (F["bytes"], N))
    C.panel(d, LEFT, "送信側   lollipop send -b qr", C.BLUE)
    C.panel(d, RIGHT, "受信側   lollipop recv -b qr", C.GREEN)

    C.lines(d, LEFT, list(left_rows)[:6] if sym is not None else list(left_rows))
    if sym is not None:
        C.paste_fit(img, Image.open(os.path.join(WORK, SYMS[sym])),
                    (LEFT[0] + 40, LEFT[1] + 210, LEFT[2] - 80, 300))
        d.text((LEFT[0] + 16, LEFT[1] + 522), caption, font=C.mono(18), fill=C.AMBER)

    C.lines(d, RIGHT, list(right_rows))
    C.progress(d, (RIGHT[0] + 16, RIGHT[1] + 520, RIGHT[2] - 32, 10), done, N)
    d.text((RIGHT[0] + 16, RIGHT[1] + 492), "%d / %d シンボル" % (done, N),
           font=C.jp(16), fill=C.DIM)
    return img


m = C.Movie(os.path.join(WORK, "frames-qr"))
command = "$ lollipop send -b qr %s -o sym" % F["ident"]

left = [("$ lollipop ls", C.FG),
        (F["ident"], C.DIM),
        ("", C.FG),
        (command, C.FG)]
right = [("$ lollipop recv -b qr", C.FG),
         ("qr: /dev/video0 から読み取ります", C.DIM)]
m.add(frame(left_rows=left, right_rows=right), 2.2)

left = left + [(s, C.GREEN) for s in SYMS]
m.add(frame(left_rows=left, right_rows=right), 1.2)

shown = [(command, C.FG), ("  ".join(SYMS), C.GREEN)]
for i in range(N):
    caption = "%s   (%d / %d)" % (SYMS[i], i + 1, N)
    m.add(frame(i, caption, shown, right, i), 0.7)
    right = right + [("%-13s 認識" % HEADS[i], C.GREEN)]
    m.add(frame(i, caption, shown, right, i + 1), 1.0)

right = right + [
    ("", C.FG),
    ("armor: V=1 L=%d C=%d" % (F["length"], F["crc"]), C.DIM),
    ("armor: CRC 照合 OK", C.GREEN),
    ("→ post0 へ入力しました", C.GREEN),
]
m.add(frame(left_rows=shown + [("", C.FG),
                               ("送信完了。%d 枚を郵便物に印刷する" % N, C.AMBER)],
            right_rows=right, done=N), 3.2)

m.encode(os.path.join(WORK, "lollipop-qr.mp4"),
         gif=os.path.join(WORK, "lollipop-qr.gif"))
print("qr:", m.n, "frames")

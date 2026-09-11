#! /usr/bin/env python3
"""audio バックエンドのデモ動画を作る。音声つき。"""
import sys, os, json, wave, array, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import ImageDraw
import common as C

WORK = sys.argv[1]
FACTS = json.load(open(os.path.join(WORK, "facts.json")))
F, A = FACTS["small"], FACTS["audio"]

LEAD, BODY, TAIL = 1.5, A["seconds"], 4.2
TOP    = (44, 112, 1192, 252)
WAVE   = (192, 162, 1028, 186)
BOTTOM = (44, 396, 1192, 282)


def goertzel(chunk, freq, rate):
    coeff = 2 * math.cos(2 * math.pi * freq / rate)
    s1 = s2 = 0.0
    for x in chunk:
        s0 = x + coeff * s1 - s2
        s2, s1 = s1, s0
    return abs(s1 * s1 + s2 * s2 - coeff * s1 * s2) / (len(chunk) ** 2)


def tonemap(path, columns, mark, space):
    """各列でどちらの音が優勢かを調べる。"""
    w = wave.open(path)
    rate = w.getframerate()
    data = array.array("h", w.readframes(w.getnframes()))
    step = max(1, len(data) // columns)
    out = []
    for i in range(columns):
        chunk = data[i * step:(i + 1) * step]
        out.append((goertzel(chunk, mark, rate), goertzel(chunk, space, rate))
                   if chunk else (0.0, 0.0))
    top = max(max(a, b) for a, b in out) or 1.0
    return [(a / top, b / top) for a, b in out]


TONES = tonemap(os.path.join(WORK, A["wav"]), 580, A["mark"], A["space"])
TABLE = open(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                          "opus-results.txt")).read().splitlines()


def frame(t, rows, caption=""):
    """t は音声の再生位置(秒)。負なら未再生。"""
    img = C.canvas()
    d = ImageDraw.Draw(img)
    C.header(d, "LoLLIPoP — 音でも IP パケットを運ぶ",
             "%d バイトの ICMP echo request を FSK に変調し、"
             "Opus %s を通して復調する" % (F["bytes"], A["bitrate"]))
    C.panel(d, TOP, "送信側   lollipop send -b audio    mark %d Hz / space %d Hz "
                    "/ %d baud" % (A["mark"], A["space"], A["baud"]), C.BLUE)
    C.panel(d, BOTTOM, "受信側   lollipop recv -b audio", C.GREEN)

    x, y, w, h = WAVE
    d.rectangle([x, y, x + w, y + h], fill=(16, 19, 26), outline=C.BORDER)
    played = 0.0 if t < 0 else min(1.0, t / BODY)
    band = (h - 30) // 2
    for i in range(w - 2):
        mk, sp = TONES[int(i * len(TONES) / (w - 2))]
        lit = i / (w - 2) <= played
        for value, top, colour in ((mk, y + 8, C.AMBER), (sp, y + 18 + band, C.BLUE)):
            a = max(1, int(value * band))
            c = colour if lit else tuple(int(v * 0.25) for v in colour)
            d.line([(x + 1 + i, top + band - a), (x + 1 + i, top + band)], fill=c)
    d.text((60, y + 8 + band // 2 - 8), "mark  %d Hz" % A["mark"],
           font=C.mono(13), fill=C.AMBER)
    d.text((60, y + 18 + band + band // 2 - 8), "space  %d Hz" % A["space"],
           font=C.mono(13), fill=C.BLUE)
    if 0 <= t <= BODY:
        px = x + int(w * played)
        d.line([(px, y), (px, y + h)], fill=C.FG, width=2)
        d.text((x + w - 150, y + h - 22), "%4.1f / %.1f 秒" % (t, BODY),
               font=C.monojp(13), fill=C.FG)

    C.lines(d, BOTTOM, list(rows), size=15, lh=21)
    if caption:
        d.text((44, 690), caption, font=C.jp(16), fill=C.DIM)
    return img


m = C.Movie(os.path.join(WORK, "frames-audio"))

rows = [("$ lollipop recv -b audio", C.FG),
        ("audio: 音声を待ち受けます", C.DIM)]
m.add(frame(-1, rows, "ボイスチャットの音声出力を待ち受けている"), LEAD)

steps = int(BODY * m.fps)
for i in range(steps):
    m.add(frame(i * BODY / steps, rows,
                "FSK の音が流れる。Opus %s を通っても二つの音は残る" % A["bitrate"]),
          1.0 / m.fps)

rows = rows + [
    ("armor: V=1 L=%d C=%d" % (F["length"], F["crc"]), C.DIM),
    ("armor: CRC 照合 OK", C.GREEN),
    ("→ post0 へ入力しました", C.GREEN),
    ("", C.FG),
] + [(line, C.GREEN if line.startswith("%d/%d" % (A["space"], A["mark"]))
      else (C.RED if line[:1].isdigit() else C.DIM)) for line in TABLE]
m.add(frame(BODY + 1, rows,
            "既定を %d/%d Hz にしているのは、間隔の狭い音が"
            "低ビットレートの Opus で潰れるため" % (A["space"], A["mark"])), TAIL)

m.encode(os.path.join(WORK, "lollipop-audio.mp4"),
         audio=os.path.join(WORK, A["track"]),
         gif=os.path.join(WORK, "lollipop-audio.gif"))
print("audio:", m.n, "frames")

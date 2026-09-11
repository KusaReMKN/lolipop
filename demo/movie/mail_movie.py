#! /usr/bin/env python3
"""mail バックエンドのデモ動画を作る。record-mail.sh が撮ったものを並べる。"""
import sys, os, glob
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw
import common as C

WORK = sys.argv[1]
SHOTS = os.path.join(WORK, "shots")

LEFT  = (44, 112, 540, 568)
RIGHT = (604, 112, 632, 568)


def colour(line):
    if line.startswith("[postman]"):          return C.AMBER
    if line.startswith("[a]"):                return C.BLUE
    if line.startswith("[b]"):                return C.GREEN
    if line.startswith("---"):                return C.DIM
    if "icmp_seq" in line or "rtt " in line:  return C.GREEN
    return C.FG


def frame(shot, log, caption):
    img = C.canvas()
    d = ImageDraw.Draw(img)
    C.header(d, "LoLLIPoP — 電子メールを物理層として ping を通す",
             "互いに隔離された二つのノードの間には経路がなく、"
             "電子メールだけが繋いでいる")
    C.panel(d, LEFT, "端末   demo/mail-demo.sh", C.FG)
    C.panel(d, RIGHT, "Mailpit   http://127.0.0.1:8025", C.AMBER)

    C.lines(d, LEFT, [(l[:64], colour(l)) for l in log if l.strip()],
            size=13, lh=19)

    if shot:
        s = Image.open(shot).convert("RGB")
        s = s.resize((RIGHT[2] - 24, int(s.height * (RIGHT[2] - 24) / s.width)),
                     Image.LANCZOS)
        s = s.crop((0, 0, s.width, min(s.height, RIGHT[3] - 62)))
        img.paste(s, (RIGHT[0] + 12, RIGHT[1] + 50))
    d.text((44, 690), caption, font=C.jp(16), fill=C.DIM)
    return img


def caption_for(log):
    if any("icmp_seq" in l for l in log):
        return "ping の応答が返った。RTT は郵便局の巡回ぶんだけ伸びる"
    if any("[postman]" in l for l in log):
        return "パケットが ASCII armor のまま電子メールとして行き来する"
    return "二つのノードを立ち上げている"


shots = sorted(glob.glob(os.path.join(SHOTS, "shot-*.png")))
if not shots:
    raise SystemExit("mail_movie.py: %s に記録がありません" % SHOTS)

m = C.Movie(os.path.join(WORK, "frames-mail"))
for shot in shots:
    logfile = shot.replace("shot-", "log-").replace(".png", ".txt")
    log = open(logfile).read().splitlines() if os.path.exists(logfile) else []
    m.add(frame(shot, log, caption_for(log)), 0.9)

log = open(sorted(glob.glob(os.path.join(SHOTS, "log-*.txt")))[-1]).read().splitlines()
summary = next((l for l in log if "packets transmitted" in l), "")
m.add(frame(shots[-1], log, summary.strip()), 2.5)

# 画面の写しが続くだけなので、GIF は間引いても伝わる
m.encode(os.path.join(WORK, "lollipop-mail.mp4"),
         gif=os.path.join(WORK, "lollipop-mail.gif"),
         gif_fps=5, gif_width=760, gif_colors=64)
print("mail:", m.n, "frames")

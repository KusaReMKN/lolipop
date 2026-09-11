"""デモ動画のフレームを組み立てる共通部分。"""
import os, shutil, subprocess
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
FONTDIR = os.path.join(HERE, ".fonts")   # make.sh がコンテナから取り出す

W, H = 1280, 720
BG      = (13, 15, 20)
PANEL   = (21, 24, 32)
BORDER  = (44, 50, 64)
FG      = (219, 224, 234)
DIM     = (126, 136, 157)
GREEN   = (126, 211, 158)
AMBER   = (232, 186, 106)
BLUE    = (122, 172, 235)
RED     = (226, 125, 125)

def _pick(candidates, what):
    """使える書体を順に探す。/mnt/c/... は WSL でだけ見つかる。"""
    for path, index in candidates:
        if path and os.path.exists(path):
            return path, index
    raise SystemExit("common.py: %s に使える書体がありません。"
                     "make.sh を実行するか LOLLIPOP_FONT_* を指定してください。" % what)


NOTO = "NotoSansCJK-Regular.ttc"

# 見出し用の和文
JP, JP_INDEX = _pick([
    (os.environ.get("LOLLIPOP_FONT_JP"), 0),
    (os.path.join(FONTDIR, NOTO), 0),
    ("/usr/share/fonts/opentype/noto/" + NOTO, 0),
    ("/usr/share/fonts/truetype/noto/" + NOTO, 0),
    ("/mnt/c/Windows/Fonts/YuGothM.ttc", 0),
], "見出し")

# 端末の行のうち和文を含むもの。等幅であること
MONOJP, MONOJP_INDEX = _pick([
    (os.environ.get("LOLLIPOP_FONT_MONO_JP"), 0),
    (os.path.join(FONTDIR, NOTO), 5),           # Noto Sans Mono CJK JP
    ("/usr/share/fonts/opentype/noto/" + NOTO, 5),
    ("/usr/share/fonts/truetype/noto/" + NOTO, 5),
    ("/mnt/c/Windows/Fonts/BIZ-UDGothicR.ttc", 0),
    ("/mnt/c/Windows/Fonts/msgothic.ttc", 0),
], "和文等幅")

# 端末の行のうち ASCII だけのもの
MONO, MONO_INDEX = _pick([
    (os.environ.get("LOLLIPOP_FONT_MONO"), 0),
    (os.path.join(FONTDIR, "DejaVuSansMono.ttf"), 0),
    ("/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf", 0),
    (MONOJP, MONOJP_INDEX),
], "等幅")

_cache = {}
def font(path, size, index=0, weight=None):
    key = (path, size, index, weight)
    if key not in _cache:
        f = ImageFont.truetype(path, size, index=index)
        if weight:
            try:
                f.set_variation_by_axes([weight])
            except Exception:
                pass                        # 可変書体でなければそのまま
        _cache[key] = f
    return _cache[key]

def jp(size, weight=500):   return font(JP, size, JP_INDEX, weight)
def mono(size): return font(MONO, size, MONO_INDEX)
def monojp(size): return font(MONOJP, size, MONOJP_INDEX)

def rowfont(text, size):
    """和文を含む行だけ和文等幅にする。ASCII は DejaVu のほうが読みやすい。"""
    return monojp(size) if any(ord(ch) > 0x7F for ch in text) else mono(size)


def canvas():
    return Image.new("RGB", (W, H), BG)


def header(d, title, subtitle=""):
    d.text((44, 30), title, font=jp(27), fill=FG)
    if subtitle:
        d.text((44, 68), subtitle, font=jp(17), fill=DIM)
    d.line([(44, 100), (W - 44, 100)], fill=BORDER, width=1)


def panel(d, box, label, accent=DIM):
    x, y, w, h = box
    d.rounded_rectangle([x, y, x + w, y + h], radius=10, fill=PANEL, outline=BORDER)
    d.rounded_rectangle([x, y, x + w, y + 38], radius=10, fill=(27, 31, 41))
    d.rectangle([x, y + 28, x + w, y + 38], fill=(27, 31, 41))
    d.line([(x, y + 38), (x + w, y + 38)], fill=BORDER)
    d.text((x + 16, y + 9), label, font=jp(17), fill=accent)


def lines(d, box, rows, size=17, lh=25, pad=(16, 52)):
    """rows は (文字列, 色) の並び。パネル内に等幅で流し込む。"""
    x, y, w, h = box
    cx, cy = x + pad[0], y + pad[1]
    limit = (h - pad[1] - 10) // lh
    for text, color in rows[-limit:]:
        d.text((cx, cy), text, font=rowfont(text, size), fill=color)
        cy += lh


def paste_fit(img, src, box, bg=(255, 255, 255), pad=14):
    """src を box に収まるよう拡大縮小して貼る。"""
    x, y, w, h = box
    side = min(w, h) - pad * 2
    s = src.convert("RGB").resize((side, side), Image.NEAREST)
    plate = Image.new("RGB", (side + pad * 2, side + pad * 2), bg)
    plate.paste(s, (pad, pad))
    img.paste(plate, (x + (w - plate.width) // 2, y + (h - plate.height) // 2))


def progress(d, box, done, total, color=GREEN):
    x, y, w, h = box
    d.rounded_rectangle([x, y, x + w, y + h], radius=h // 2, fill=(34, 39, 51))
    if done:
        d.rounded_rectangle([x, y, x + int(w * done / total), y + h],
                            radius=h // 2, fill=color)


class Movie:
    def __init__(self, workdir, fps=12):
        self.dir = workdir
        self.fps = fps
        self.n = 0
        shutil.rmtree(workdir, ignore_errors=True)
        os.makedirs(workdir)

    def add(self, img, seconds=1.0):
        for _ in range(max(1, round(seconds * self.fps))):
            img.save(os.path.join(self.dir, "f%05d.png" % self.n))
            self.n += 1

    def encode(self, out, audio=None, gif=None,
               gif_fps=10, gif_width=880, gif_colors=128):
        """frames を mp4 に、必要なら GIF にも変換する。"""
        cwd = os.path.dirname(os.path.abspath(out)) or "."
        frames = os.path.relpath(self.dir, cwd)
        cmd = ["ffmpeg", "-y", "-loglevel", "error",
               "-framerate", str(self.fps), "-i", frames + "/f%05d.png"]
        if audio:
            cmd += ["-i", os.path.relpath(audio, cwd), "-c:a", "aac", "-b:a", "128k",
                    "-shortest"]
        cmd += ["-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20",
                os.path.relpath(out, cwd)]
        subprocess.run(cmd, cwd=cwd, check=True)
        if gif:
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error",
                "-framerate", str(self.fps), "-i", frames + "/f%05d.png",
                "-vf", "fps=%d,scale=%d:-1:flags=lanczos,split[a][b];"
                       "[a]palettegen=max_colors=%d[p];[b][p]paletteuse"
                       % (gif_fps, gif_width, gif_colors),
                os.path.relpath(gif, cwd)], cwd=cwd, check=True)
        return out


def envelope(d, cx, cy, w=132, h=84):
    """封筒を描く。"""
    x0, y0 = cx - w // 2, cy - h // 2
    d.rounded_rectangle([x0, y0, x0 + w, y0 + h], radius=5,
                        fill=(240, 236, 226), outline=(168, 164, 154))
    d.line([(x0 + 2, y0 + 4), (cx, cy + 10), (x0 + w - 2, y0 + 4)],
           fill=(168, 164, 154), width=2)
    d.rectangle([x0 + w - 34, y0 + 8, x0 + w - 10, y0 + 30],
                fill=(226, 206, 160), outline=(168, 164, 154))
    for i in range(3):
        d.line([(x0 + 12, y0 + h - 26 + i * 7), (x0 + 62, y0 + h - 26 + i * 7)],
               fill=(196, 192, 182), width=2)

#! /bin/sh
#
# make.sh -- デモ動画を作り直す
#
# 動画に映る内容はすべて実際の実行から採る。パケットは名前空間の中で
# ping を打って捕まえ、QR は qrencode と zbarimg に通し、音は minimodem で
# 変調してから Opus を通す。
#
# 必要なもの: docker, python3 (Pillow), unshare, curl
#
# usage: demo/movie/make.sh [base64|qr|audio|noise|mail]...

set -e

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
work=${LOLLIPOP_MOVIE_WORK:-$here/work}
out=$root/demo
image=${LOLLIPOP_TOOLS_IMAGE:-lollipop-movie-tools}
LOLLIPOP_TOOLS_IMAGE=$image
export LOLLIPOP_TOOLS_IMAGE

targets=${*:-base64 qr audio noise mail}

echo '--- 道具を用意します'
docker build -q -t "$image" "$here" >/dev/null

# 和文の書体。手元に無ければコンテナから貰う
if [ ! -f "$here/.fonts/NotoSansCJK-Regular.ttc" ]
then
	mkdir -p "$here/.fonts"
	docker run --rm -v "$here/.fonts:/out" -u "$(id -u):$(id -g)" "$image" \
		sh -c 'cp /usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc \
			/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf /out/'
fi

make -C "$root" >/dev/null

mkdir -p "$work/bin"
for command in "$root"/lollipopd/lollipopd "$root"/lollipop/*/lollipop \
		"$root"/lollipop/*/lollipop-*
do
	case "$command" in
	*.sh|*.1|*.7)	continue ;;
	esac
	[ -x "$command" ] && ln -sf "$command" "$work/bin/."
done
PATH="$work/bin:$here/tools:$PATH"
LOLLIPOP_BACKEND_PATH="$root/lollipop/backends"
export PATH LOLLIPOP_BACKEND_PATH

echo '--- パケットを捕まえます'
small=$(unshare -rnm "$here/capture-packet.sh" 56 "$work/small.bin" \
	"$root/lollipopd/lollipopd")
large=$(unshare -rnm "$here/capture-packet.sh" 1400 "$work/large.bin" \
	"$root/lollipopd/lollipopd")
echo "    $small ($(stat -c%s "$work/small.bin") バイト)"
echo "    $large ($(stat -c%s "$work/large.bin") バイト)"

cd "$work"

echo '--- QR コードを作って読み取ります'
lollipop armor <small.bin >small.txt
LOLLIPOP_IDENTIFIER=$large "$LOLLIPOP_BACKEND_PATH/qr" encode -o sym <large.bin \
	>/dev/null
for symbol in sym-*.png
do
	zbarimg --raw -q --nodbus "$symbol" 2>/dev/null | head -1
done >heads.txt
"$LOLLIPOP_BACKEND_PATH/qr" decode sym-*.png 2>/dev/null | cmp - large.bin \
	&& echo '    読み取った内容はもとのパケットと一致しました'

echo '--- 音に変調して Opus を通します'
bitrate=${LOLLIPOP_MOVIE_BITRATE:-24k}
"$LOLLIPOP_BACKEND_PATH/audio" encode -f tone.wav <small.bin
ffmpeg -y -loglevel error -i tone.wav -c:a libopus -b:a "$bitrate" \
	-ar 48000 -ac 1 tone.opus
ffmpeg -y -loglevel error -i tone.opus -ar 48000 -ac 1 tone-opus.wav
"$LOLLIPOP_BACKEND_PATH/audio" decode -f tone-opus.wav 2>/dev/null \
	| cmp - small.bin \
	&& echo "    Opus $bitrate を通しても復調できました"
ffmpeg -y -loglevel error -i tone-opus.wav \
	-af "adelay=1500|1500,apad=pad_dur=4.3" track.wav

echo '--- 雑踏を被せます'
snr=${LOLLIPOP_MOVIE_SNR:-10}
if [ -n "${LOLLIPOP_NOISE_FILE:-}" ]
then
	"$here/noise.sh" -f "$LOLLIPOP_NOISE_FILE" noise.wav
else
	"$here/noise.sh" noise.wav
fi

# RMS を dB で調べ、狙った信号対雑音比になるよう背景音を絞る
rms()
{
	ffmpeg -hide_banner -i "$1" \
		-af astats=metadata=1,ametadata=print:key=lavfi.astats.Overall.RMS_level \
		-f null - 2>&1 | grep RMS_level | tail -1 | sed 's/.*=//'
}
gain=$(python3 -c "print('%.2f' % ($(rms tone.wav) - ($(rms noise.wav)) - $snr))")
ffmpeg -y -loglevel error -i tone.wav -i noise.wav \
	-filter_complex "[1]volume=${gain}dB[n]; \
		[0][n]amix=inputs=2:duration=shortest:normalize=0[o]" \
	-map "[o]" -ac 1 -ar 48000 noisy.wav
ffmpeg -y -loglevel error -i noisy.wav -c:a libopus -b:a "$bitrate" \
	-ar 48000 -ac 1 noisy.opus
ffmpeg -y -loglevel error -i noisy.opus -ar 48000 -ac 1 noisy-opus.wav
"$LOLLIPOP_BACKEND_PATH/audio" decode -f noisy-opus.wav 2>/dev/null \
	| cmp - small.bin \
	&& echo "    SNR $snr dB の雑踏と Opus $bitrate を通しても復調できました"
ffmpeg -y -loglevel error -i noisy-opus.wav \
	-af "adelay=1500|1500,apad=pad_dur=4.5" noise-track.wav

python3 - "$work" "$small" "$large" "$bitrate" "$snr" <<'PYTHON'
import json, os, subprocess, sys, wave

work, small, large, bitrate, snr = sys.argv[1:6]


def armor_facts(path):
    lines = open(os.path.join(work, path)).read().splitlines()
    header = dict(field.split("=") for field in lines[1].split())
    return lines, int(header["L"]), int(header["C"])


small_lines, small_len, small_crc = armor_facts("small.txt")
large_out = subprocess.run(["cksum"], stdin=open(os.path.join(work, "large.bin"), "rb"),
                           capture_output=True, text=True).stdout.split()
tone = wave.open(os.path.join(work, "tone-opus.wav"))

facts = {
    "small": {"ident": small, "bytes": os.path.getsize(os.path.join(work, "small.bin")),
              "armor": small_lines, "length": small_len, "crc": small_crc},
    "large": {"ident": large, "bytes": int(large_out[1]),
              "symbols": sorted(f for f in os.listdir(work) if f.startswith("sym-")),
              "heads": open(os.path.join(work, "heads.txt")).read().split("\n")[:-1],
              "length": int(large_out[1]), "crc": int(large_out[0])},
    "audio": {"baud": int(os.environ.get("LOLLIPOP_AUDIO_BAUD", 300)),
              "mark": int(os.environ.get("LOLLIPOP_AUDIO_MARK", 2400)),
              "space": int(os.environ.get("LOLLIPOP_AUDIO_SPACE", 600)),
              "bitrate": bitrate, "wav": "tone-opus.wav", "track": "track.wav",
              "seconds": round(tone.getnframes() / tone.getframerate(), 2)},
    "noise": {"snr": int(snr), "wav": "noisy-opus.wav", "track": "noise-track.wav"},
}
json.dump(facts, open(os.path.join(work, "facts.json"), "w"),
          ensure_ascii=False, indent=1)
print("    facts.json を書きました")
PYTHON

for target in $targets
do
	case "$target" in
	mail)
		echo '--- メールのデモを記録します（数分かかります）'
		"$here/record-mail.sh" "$work"
		;;
	esac
done

for target in $targets
do
	echo "--- $target の動画を作ります"
	python3 "$here/${target}_movie.py" "$work"
	cp "$work/lollipop-$target.gif" "$out/."
done

echo '--- できました'
ls -l "$out"/lollipop-*.gif "$work"/lollipop-*.mp4

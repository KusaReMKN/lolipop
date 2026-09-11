#! /bin/sh
#
# measure-opus.sh -- 変調周波数と Opus のビットレートごとの復調成功数を測る
#
# 音声通話の経路は音声符号化を通る。低いビットレートの Opus は音声の模型に
# 当て嵌めて符号化するため、間隔の狭い二つの音は潰れてしまう。
# どの組み合せなら通るのかを、パケットを変えながら数える。
#
# usage: demo/movie/measure-opus.sh [回数]

set -e

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
times=${1:-5}
work=$(mktemp -d "${TMPDIR:-/tmp}/lollipop-measure.XXXXXX")
trap 'rm -rf "$work"' EXIT HUP INT TERM

PATH="$here/tools:$PATH"
export PATH
armor=$root/lollipop/armor/lollipop-armor

cd "$work"
i=1
while [ "$i" -le "$times" ]
do
	head -c 88 /dev/urandom >"p$i.bin"
	"$armor" <"p$i.bin" >"a$i.txt"
	i=$((i + 1))
done

printf 'Opus を通した %d 通のパケットの復調成功数\n' "$times"
printf '%-10s' ''
for bitrate in 12k 16k 24k 32k 48k 64k
do
	printf '%-6s' "$bitrate"
done
echo

for tones in "600 2400" "1070 1270"
do
	set -- $tones
	space=$1
	mark=$2
	printf '%-10s' "$space/$mark"
	for bitrate in 12k 16k 24k 32k 48k 64k
	do
		ok=0
		i=1
		while [ "$i" -le "$times" ]
		do
			minimodem --tx --quiet -S "$space" -M "$mark" \
				--file x.wav 300 <"a$i.txt" 2>/dev/null
			ffmpeg -y -loglevel error -i x.wav -c:a libopus \
				-b:a "$bitrate" -ar 48000 -ac 1 x.opus
			ffmpeg -y -loglevel error -i x.opus -ar 48000 -ac 1 xr.wav
			minimodem --rx-one --quiet -S "$space" -M "$mark" \
				--file xr.wav 300 2>/dev/null \
				| "$armor" -d 2>/dev/null \
				| cmp -s - "p$i.bin" && ok=$((ok + 1))
			i=$((i + 1))
		done
		printf '%-6s' "$ok/$times"
	done
	echo
done

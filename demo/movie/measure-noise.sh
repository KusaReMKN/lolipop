#! /bin/sh
#
# measure-noise.sh -- 背景音に埋もれた音をどこまで復調できるかを測る
#
# 雑踏の中で音を鳴らす、あるいはボイスチャットに他の音が混じる状況を
# 想定して、信号対雑音比を変えながら復調できた数を数える。
# 実録を使う場合は -f で渡す。
#
# usage: demo/movie/measure-noise.sh [-f 音源] [回数]

set -e

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)

source=
while getopts 'f:' c
do
	case "$c" in
	f)	source=$OPTARG ;;
	*)	echo 'usage: measure-noise.sh [-f file] [times]' >&2; exit 1 ;;
	esac
done
shift $((OPTIND - 1))
times=${1:-5}

work=$(mktemp -d "${TMPDIR:-/tmp}/lollipop-noise.XXXXXX")
trap 'rm -rf "$work"' EXIT HUP INT TERM

mkdir "$work/bin"
for command in "$root"/lollipop/*/lollipop "$root"/lollipop/*/lollipop-*
do
	case "$command" in
	*.sh|*.1|*.7)	continue ;;
	esac
	[ -x "$command" ] && ln -sf "$command" "$work/bin/."
done
PATH="$work/bin:$here/tools:$PATH"
export PATH
audio=$root/lollipop/backends/audio

# RMS を dB で調べる
rms()
{
	ffmpeg -hide_banner -i "$1" \
		-af astats=metadata=1,ametadata=print:key=lavfi.astats.Overall.RMS_level \
		-f null - 2>&1 | grep RMS_level | tail -1 | sed 's/.*=//'
}

cd "$work"
if [ -n "$source" ]
then
	"$here/noise.sh" -f "$source" noise.wav
else
	"$here/noise.sh" noise.wav
fi
noise=$(rms noise.wav)

i=1
while [ "$i" -le "$times" ]
do
	head -c 88 /dev/urandom >"p$i.bin"
	"$audio" encode -f "s$i.wav" <"p$i.bin"
	rms "s$i.wav" >"r$i.txt"
	i=$((i + 1))
done

printf '背景音に埋めた %d 通のパケットの復調成功数\n' "$times"
printf '%-10s' 'SNR'
for level in 20 10 5 3 0
do
	printf '%-8s' "${level}dB"
done
echo

for path in raw opus24k
do
	printf '%-10s' "$path"
	for level in 20 10 5 3 0
	do
		ok=0
		i=1
		while [ "$i" -le "$times" ]
		do
			gain=$(python3 -c "print('%.2f' % ($(cat "r$i.txt") - ($noise) - $level))")
			ffmpeg -y -loglevel error -i "s$i.wav" -i noise.wav \
				-filter_complex "[1]volume=${gain}dB[n]; \
					[0][n]amix=inputs=2:duration=shortest:normalize=0[o]" \
				-map "[o]" -ac 1 -ar 48000 mix.wav
			if [ "$path" = opus24k ]
			then
				ffmpeg -y -loglevel error -i mix.wav -c:a libopus \
					-b:a 24k -ar 48000 -ac 1 m.opus
				ffmpeg -y -loglevel error -i m.opus -ar 48000 -ac 1 final.wav
			else
				cp mix.wav final.wav
			fi
			"$audio" decode -f final.wav 2>/dev/null | cmp -s - "p$i.bin" \
				&& ok=$((ok + 1))
			i=$((i + 1))
		done
		printf '%-8s' "$ok/$times"
	done
	echo
done

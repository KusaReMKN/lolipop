#! /bin/sh
#
# noise.sh -- 雑踏を模した背景音を作る
#
# 実際の録音を持ち込むこともできるが、その場合は出典と利用条件が
# ついて回る。既定では ffmpeg で合成することにして、`make.sh` が
# 何も取りに行かなくても済むようにしている。
#
# 帯域を声の範囲に絞った桃色雑音を、揺らぎの周期を変えながら
# 何本も重ねたもので、人の話し声が混じり合った唸りに似せている。
# 実録を使う場合は -f で渡す。
#
# usage: demo/movie/noise.sh [-d 秒] [-f 音源] 出力先

set -e

seconds=12
source=

while getopts 'd:f:' c
do
	case "$c" in
	d)	seconds=$OPTARG ;;
	f)	source=$OPTARG ;;
	*)	echo 'usage: noise.sh [-d seconds] [-f file] out.wav' >&2; exit 1 ;;
	esac
done
shift $((OPTIND - 1))

out=$1
if [ -z "$out" ]
then
	echo 'usage: noise.sh [-d seconds] [-f file] out.wav' >&2
	exit 1
fi

if [ -n "$source" ]
then
	# 持ち込まれた録音は、長さと形式だけ揃える
	ffmpeg -y -loglevel error -stream_loop -1 -i "$source" \
		-t "$seconds" -ac 1 -ar 48000 "$out"
	exit 0
fi

ffmpeg -y -loglevel error \
	-f lavfi -i "anoisesrc=c=pink:r=48000:d=$seconds:a=0.7:s=11" \
	-f lavfi -i "anoisesrc=c=pink:r=48000:d=$seconds:a=0.7:s=22" \
	-f lavfi -i "anoisesrc=c=pink:r=48000:d=$seconds:a=0.7:s=33" \
	-f lavfi -i "anoisesrc=c=pink:r=48000:d=$seconds:a=0.7:s=44" \
	-f lavfi -i "anoisesrc=c=white:r=48000:d=$seconds:a=0.25:s=55" \
	-filter_complex \
	"[0]highpass=f=180,lowpass=f=3400,tremolo=f=2.7:d=0.85[a]; \
	 [1]highpass=f=240,lowpass=f=3000,tremolo=f=1.9:d=0.80[b]; \
	 [2]highpass=f=150,lowpass=f=2600,tremolo=f=3.4:d=0.90[c]; \
	 [3]highpass=f=300,lowpass=f=3400,tremolo=f=1.3:d=0.75[d]; \
	 [4]highpass=f=1000,lowpass=f=6000,tremolo=f=0.7:d=0.60[e]; \
	 [a][b][c][d][e]amix=inputs=5:normalize=1,alimiter=limit=0.9[out]" \
	-map "[out]" -ac 1 -ar 48000 "$out"

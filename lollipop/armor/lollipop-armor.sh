#! /bin/sh
#
# lollipop-armor -- パケットと ASCII armor 形式との相互変換

BEGINMARK='-----BEGIN LOLLIPOP PACKET-----'
ENDMARK='-----END LOLLIPOP PACKET-----'
VERSION=1

usage()
{
	echo 'usage: lollipop armor [-dh]'
}

decode=
while getopts 'dh' c
do
	case "$c" in
	d)
		decode=1
		;;
	h)
		usage
		exit 0
		;;
	*)
		usage >&2
		exit 1
		;;
	esac
done
shift $((OPTIND - 1))

if [ $# -ne 0 ]
then
	usage >&2
	exit 1
fi

tmp=$(mktemp "${TMPDIR:-/tmp}/lollipop-armor.XXXXXX") || exit 1
trap 'rm -f "$tmp" "$tmp.d"' EXIT HUP INT TERM

if [ -z "$decode" ]
then
	cat >"$tmp" || exit 1

	# cksum(1) は CRC とバイト数を表示する
	set -- $(cksum <"$tmp") || exit 1

	echo "$BEGINMARK"
	echo "V=$VERSION L=$2 C=$1"
	base64 -w 76 <"$tmp" || exit 1
	echo "$ENDMARK"
	exit 0
fi

# 電子メールなど CRLF を用いる搬送手段を経ても marker を見失わないよう、
# CR を落としてから armor 部分だけを取り出す
tr -d '\015' | sed -n "/^$BEGINMARK\$/,/^$ENDMARK\$/p" >"$tmp" || exit 1
if [ ! -s "$tmp" ]
then
	echo 'lollipop armor: no armored packet found' >&2
	exit 1
fi
if [ "$(tail -n 1 "$tmp")" != "$ENDMARK" ]
then
	echo 'lollipop armor: unterminated armored packet' >&2
	exit 1
fi

version= length= crc=
for field in $(sed -n '2p' "$tmp")
do
	case "$field" in
	V=*)	version=${field#V=} ;;
	L=*)	length=${field#L=} ;;
	C=*)	crc=${field#C=} ;;
	esac
done
if [ "$version" != "$VERSION" ]
then
	echo "lollipop armor: unsupported version: ${version:-(none)}" >&2
	exit 1
fi

# 1 行目と 2 行目は marker と header、最終行は marker
sed -e '1,2d' -e '$d' "$tmp" | tr -d '[:space:]' | base64 -d >"$tmp.d"
if [ $? -ne 0 ]
then
	echo 'lollipop armor: broken base64 payload' >&2
	exit 1
fi

set -- $(cksum <"$tmp.d") || exit 1
if [ "$1" != "$crc" ] || [ "$2" != "$length" ]
then
	echo "lollipop armor: corrupted packet:" \
		"expected L=$length C=$crc, got L=$2 C=$1" >&2
	exit 1
fi

cat "$tmp.d"

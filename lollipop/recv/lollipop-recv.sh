#! /bin/sh
#
# lollipop-recv -- バックエンドを利用してパケットを受信する

BACKENDDIR=${LOLLIPOP_BACKEND_PATH:-@BACKENDDIR@}

usage()
{
	echo 'usage: lollipop recv [-hln] [-b backend] [-i interface] [args...]'
}

# バックエンドを探して、その実行ファイルのパスを標準出力に書き出す
find_backend()
{
	oifs=$IFS
	IFS=:
	for dir in $BACKENDDIR
	do
		IFS=$oifs
		if [ -x "$dir/$1" ]
		then
			echo "$dir/$1"
			return 0
		fi
		IFS=:
	done
	IFS=$oifs
	return 1
}

# 利用できるバックエンドの一覧を表示する
list_backends()
{
	oifs=$IFS
	IFS=:
	for dir in $BACKENDDIR
	do
		IFS=$oifs
		for backend in "$dir"/*
		do
			[ -x "$backend" ] || continue
			printf '%-12s%s\n' "${backend##*/}" \
				"$("$backend" describe 2>/dev/null)"
		done
		IFS=:
	done
	IFS=$oifs
}

backend=${LOLLIPOP_BACKEND:-base64}
interface=post0
dryrun=
while getopts 'b:hi:ln' c
do
	case "$c" in
	b)
		backend=$OPTARG
		;;
	h)
		usage
		exit 0
		;;
	i)
		interface=$OPTARG
		;;
	l)
		list_backends
		exit 0
		;;
	n)
		dryrun=1
		;;
	*)
		usage >&2
		exit 1
		;;
	esac
done
shift $((OPTIND - 1))

backendcmd=$(find_backend "$backend")
if [ $? -ne 0 ]
then
	echo "lollipop recv: no such backend: $backend" >&2
	exit 1
fi

tmp=$(mktemp "${TMPDIR:-/tmp}/lollipop-recv.XXXXXX") || exit 1
trap 'rm -f "$tmp"' EXIT HUP INT TERM

"$backendcmd" decode "$@" >"$tmp" || exit 1

if [ ! -s "$tmp" ]
then
	echo 'lollipop recv: no packet received' >&2
	exit 1
fi

if [ -n "$dryrun" ]
then
	cat "$tmp"
else
	lollipop in -i "$interface" <"$tmp" || exit 1
fi

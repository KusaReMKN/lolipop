#! /bin/sh
#
# lollipop-send -- バックエンドを利用してパケットを送信する

BACKENDDIR=${LOLLIPOP_BACKEND_PATH:-@BACKENDDIR@}

usage()
{
	echo 'usage: lollipop send [-hln] [-b backend] identifier [args...]'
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
dryrun=
while getopts 'b:hln' c
do
	case "$c" in
	b)
		backend=$OPTARG
		;;
	h)
		usage
		exit 0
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

if [ $# -lt 1 ]
then
	usage >&2
	exit 1
fi
identifier=$1
shift

backendcmd=$(find_backend "$backend")
if [ $? -ne 0 ]
then
	echo "lollipop send: no such backend: $backend" >&2
	exit 1
fi

tmp=$(mktemp "${TMPDIR:-/tmp}/lollipop-send.XXXXXX") || exit 1
trap 'rm -f "$tmp"' EXIT HUP INT TERM

# 搬送に失敗したパケットを送信済にしてしまわないよう、
# まず `-n` で取り出しておき、バックエンドの成功後に改めて送信済とする
lollipop out -n "$identifier" >"$tmp" || exit 1

LOLLIPOP_IDENTIFIER=$identifier
LOLLIPOP_PACKET=$tmp
export LOLLIPOP_IDENTIFIER LOLLIPOP_PACKET

"$backendcmd" encode "$@" <"$tmp" || exit 1

if [ -z "$dryrun" ]
then
	lollipop out "$identifier" >/dev/null || exit 1
fi

#! /bin/sh
#
# mail-demo.sh -- 電子メールを物理層として IP 疎通を実演する
#
# 一台の計算機の中に、互いに隔離された二つのノードを立てます。
# 二つのノードの間には経路がなく、電子メールだけが両者を繋ぎます。
# その上で ping を通します。
#
# usage: demo/mail-demo.sh [count]
#
# 必要なもの: docker, python3, unshare (特権は要りません)

set -e

count=${1:-3}
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/.." && pwd)

MAILPIT=${LOLLIPOP_MAILPIT:-http://127.0.0.1:8025}
CONTAINER=lollipop-mailpit

if [ ! -x "$root/lollipopd/lollipopd" ]
then
	echo 'mail-demo: まず make を実行してください' >&2
	exit 1
fi

work=$(mktemp -d "${TMPDIR:-/tmp}/lollipop-demo.XXXXXX")
started=
postman_pid=
node_pid=

cleanup()
{
	kill $postman_pid $node_pid 2>/dev/null || true
	[ -z "$started" ] || docker stop "$CONTAINER" >/dev/null 2>&1 || true
	rm -rf "$work"
}
trap cleanup EXIT HUP INT TERM

# 実行ファイルを一箇所に集めて PATH を通す
mkdir "$work/bin"
for command in "$root"/lollipopd/lollipopd "$root"/lollipop/*/lollipop \
		"$root"/lollipop/*/lollipop-*
do
	case "$command" in
	*.sh|*.1|*.7)	continue ;;
	esac
	[ -x "$command" ] && ln -sf "$command" "$work/bin/."
done
PATH="$work/bin:$PATH"
LOLLIPOP_BACKEND_PATH="$root/lollipop/backends"
LOLLIPOP_SENDMAIL="$here/sendmail.sh"
export PATH LOLLIPOP_BACKEND_PATH LOLLIPOP_SENDMAIL

for node in a b
do
	mkdir -p "$work/$node/spool/lollipop/waiting" \
		"$work/$node/spool/lollipop/sending" \
		"$work/$node/spool/lollipop/sent" \
		"$work/$node/spool/lollipop/removed" \
		"$work/$node/inbox" "$work/$node/outbox"
done

# 郵便局が用いる SMTP サーバを用意する
if ! curl -fs -m 2 "$MAILPIT/api/v1/info" >/dev/null 2>&1
then
	echo '--- Mailpit を起動します'
	docker run -d --rm --name "$CONTAINER" \
		-p 127.0.0.1:1025:1025 -p 127.0.0.1:8025:8025 \
		axllent/mailpit >/dev/null
	started=1
	until curl -fs -m 2 "$MAILPIT/api/v1/info" >/dev/null 2>&1
	do
		sleep 1
	done
fi
echo "--- Mailpit: $MAILPIT (web UI でメールを覗けます)"

echo '--- 郵便局とノードを起動します'
"$here/postman.py" "$work" a b &
postman_pid=$!
unshare -rnm "$here/node.sh" b 192.0.2.2 a 192.0.2.1 "$work" &
node_pid=$!

echo "--- a から b へ ping を $count 回"
echo
unshare -rnm "$here/node.sh" a 192.0.2.1 b 192.0.2.2 "$work" "$count"

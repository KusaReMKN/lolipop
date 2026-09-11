#! /bin/sh
#
# node.sh -- 名前空間の中で一つの LoLLIPoP ノードを動かす
#
# usage: unshare -rnm demo/node.sh name address peer peeraddress work [count]

set -e

name=$1
address=$2
peer=$3
peeraddress=$4
work=$5
count=$6

LOLLIPOP_OUTBOX="$work/$name/outbox"
export LOLLIPOP_OUTBOX

# スプールと UNIX ソケットはコンパイル時に決まった絶対パスを使うため、
# ノードごとに別の実体を被せて衝突を避ける。
# /var/spool は束ねた先をホストからも覗けるようにしておく。
mount -t tmpfs tmpfs /run
mount --bind "$work/$name/spool" /var/spool

lollipopd -i post0 >"$work/$name/lollipopd.log" 2>&1 &
lollipopd_pid=$!
exchange_pid=

# 名前空間の中の子は親を道連れにしないため、明示的に始末する
trap 'kill $lollipopd_pid $exchange_pid 2>/dev/null; exit' EXIT HUP INT TERM

sleep 1

ip link set post0 up
ip address add dev post0 "$address/24"

echo "[$name] post0 = $address" >&2

# 郵便局に出しに行き、届いていれば受け取る、を繰り返す
exchange()
{
	while :
	do
		for id in $(lollipop ls)
		do
			lollipop send -b mail "$id" \
				-t "$peer@example.com" \
				-f "$name@example.com" \
				&& echo "[$name] send $id" >&2
		done

		for message in "$work/$name/inbox"/*.eml
		do
			[ -e "$message" ] || continue
			lollipop recv -b mail -- "$message" \
				&& echo "[$name] recv ${message##*/}" >&2
			rm -f "$message"
		done

		sleep 1
	done
}

if [ -z "$count" ]
then
	exchange
	exit 0
fi

exchange &
exchange_pid=$!

# 相手が立ち上がるのを待ってから疎通を試す
sleep 3
echo "[$name] ping $peeraddress" >&2
ping -c "$count" -i 3 -W 120 "$peeraddress"

#! /bin/sh
#
# capture-packet.sh -- 本物の ICMP echo request を一つ捕まえる
#
# 動画に映すパケットを作り物にしないため、名前空間の中に lollipopd を
# 立てて ping を打ち、スプールに現れたものをそのまま取り出す。
#
# usage: unshare -rnm demo/movie/capture-packet.sh size outfile lollipopd

set -e

size=$1
out=$2
lollipopd=$3

mount -t tmpfs tmpfs /run
mount -t tmpfs tmpfs /var/spool
mkdir -p /var/spool/lollipop/waiting /var/spool/lollipop/sending \
	/var/spool/lollipop/sent /var/spool/lollipop/removed

"$lollipopd" -i post0 >/dev/null 2>&1 &
daemon=$!
sleep 1

ip link set post0 up
ip address add dev post0 192.0.2.1/24
ping -c 1 -W 1 -s "$size" 192.0.2.2 >/dev/null 2>&1 || true
sleep 1

for f in /var/spool/lollipop/waiting/*
do
	# TUN の header が IPv4 (0x0800) のものを選ぶ
	if [ "$(od -An -tx1 -N4 "$f" | tr -d ' ')" = "00000800" ]
	then
		cp "$f" "$out"
		echo "${f##*/}"
		break
	fi
done

kill "$daemon" 2>/dev/null || true

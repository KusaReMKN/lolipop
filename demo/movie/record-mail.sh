#! /bin/sh
#
# record-mail.sh -- mail-demo.sh を走らせながら記録する
#
# 端末の出力と、Mailpit の web UI の見た目を一定間隔で撮る。
# 撮ったものは mail_movie.py が並べる。
#
# usage: demo/movie/record-mail.sh workdir [count]

set -e

work=$1
count=${2:-3}
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
shots=$work/shots
mailpit=${LOLLIPOP_MAILPIT:-http://127.0.0.1:8025}
chrome=${LOLLIPOP_CHROME_IMAGE:-zenika/alpine-chrome}

rm -rf "$shots"
mkdir -p "$shots"
: >"$work/mail.log"

# 前回の記録が残っていると紛らわしい
curl -s -X DELETE "$mailpit/api/v1/messages" \
	-H 'Content-Type: application/json' -d '{}' >/dev/null 2>&1 || true

# 録画のあいだはメールを消さずに残す
LOLLIPOP_KEEP_MAIL=1 "$root/demo/mail-demo.sh" "$count" >>"$work/mail.log" 2>&1 &
demo=$!

i=0
while kill -0 "$demo" 2>/dev/null && [ "$i" -lt 30 ]
do
	n=$(printf '%03d' "$i")
	cp "$work/mail.log" "$shots/log-$n.txt" 2>/dev/null || true
	(
		cd "$shots"
		docker run --rm --network host -v "$PWD:/w" -w /w \
			-u "$(id -u):$(id -g)" "$chrome" \
			--no-sandbox --headless --disable-gpu --hide-scrollbars \
			--window-size=1100,760 --screenshot=/w/shot-$n.png \
			"$mailpit" >/dev/null 2>&1
	) || true
	i=$((i + 1))
done

wait "$demo" 2>/dev/null || true
echo "record-mail: $i 枚"

#! /bin/sh
#
# sendmail.sh -- sendmail(8) の代わりにメッセージを outbox へ積む
#
# ノードは自分の名前空間に閉じており、SMTP サーバに届かない。
# 実際の配送は、ホスト側の postman.py が outbox から引き取って行う。

exec cat >"$LOLLIPOP_OUTBOX/$(date +%s%N).eml"

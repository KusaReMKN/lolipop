#! /usr/bin/env python3
"""postman.py -- 郵便局。outbox のメッセージを SMTP で送り、届いたものを inbox へ配る。

ノードは自分の名前空間に閉じているため、SMTP サーバと直接やり取りできない。
この郵便局がホスト側でその間を取り持つ。
"""

import email
import json
import os
import smtplib
import sys
import time
import urllib.request

WORK = sys.argv[1]
NODES = sys.argv[2:]

SMTP_HOST = os.environ.get("LOLLIPOP_SMTP_HOST", "127.0.0.1")
SMTP_PORT = int(os.environ.get("LOLLIPOP_SMTP_PORT", "1025"))
MAILPIT = os.environ.get("LOLLIPOP_MAILPIT", "http://127.0.0.1:8025")

# 配り終えたメッセージは消すが、LOLLIPOP_KEEP_MAIL を指定すると残す。
# 録画の際に、やり取りされたメールを web UI で見せるために用いる。
KEEP = bool(os.environ.get("LOLLIPOP_KEEP_MAIL"))
delivered = set()


def api(path, method="GET", body=None):
    request = urllib.request.Request(
        MAILPIT + path,
        method=method,
        data=json.dumps(body).encode() if body is not None else None,
        headers={"Content-Type": "application/json"} if body is not None else {},
    )
    return urllib.request.urlopen(request, timeout=10).read()


def collect(node):
    """outbox に積まれたメッセージを SMTP サーバへ送る。"""
    outbox = os.path.join(WORK, node, "outbox")
    for name in sorted(os.listdir(outbox)):
        path = os.path.join(outbox, name)
        with open(path) as f:
            message = email.message_from_string(f.read())
        recipients = [a.strip() for header in message.get_all("To", [])
                      for a in header.split(",")]
        with smtplib.SMTP(SMTP_HOST, SMTP_PORT, timeout=10) as smtp:
            smtp.sendmail(message.get("From", "lollipop@example.com"),
                          recipients, message.as_string())
        os.remove(path)
        print("[postman] %s -> %s" % (node, ", ".join(recipients)),
              file=sys.stderr)


def deliver():
    """SMTP サーバに届いているメッセージを宛先の inbox へ配る。"""
    for message in reversed(json.loads(api("/api/v1/messages?limit=200"))["messages"]):
        if message["ID"] in delivered:
            continue
        for to in message.get("To", []):
            node = to["Address"].split("@")[0]
            if node not in NODES:
                continue
            inbox = os.path.join(WORK, node, "inbox", message["ID"] + ".eml")
            with open(inbox, "wb") as f:
                f.write(api("/api/v1/message/%s/raw" % message["ID"]))
            if KEEP:
                delivered.add(message["ID"])
            else:
                api("/api/v1/messages", "DELETE", {"IDs": [message["ID"]]})
            print("[postman] %s -> %s" % (to["Address"], node), file=sys.stderr)


while True:
    try:
        for node in NODES:
            collect(node)
        deliver()
    except Exception as error:                      # 郵便事故は握り潰して続ける
        print("[postman] %s" % error, file=sys.stderr)
    time.sleep(1)
